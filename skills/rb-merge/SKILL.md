---
name: rb-merge
description: 當使用者在任務 Worktree 驗收測試完成並下達口令「合併回主分支 / 合併」時使用（階段 5）。負責確認來源基準分支（<BaseBranch>）與兩邊工作區乾淨狀態，先在「任務 Worktree」執行 git merge <BaseBranch> 反向同步最新主分支，若有衝突依 Matt Pocock resolving-merge-conflicts 五步法解衝突並重新執行專案自動化測試至全綠；確認無誤後才切換至 <BaseWorktreePath> 的 <BaseBranch> 執行 git merge --no-ff <TaskBranch>，最後將看板設為 completed，並嚴禁自動執行 git push（交由人類做最後檢查並自行 push）。
---

<!-- rb-config:start -->
## Step 0：解析 redbean-flow 設定（rb-flow.yml）

1. 以 `git worktree list` 第一行資料夾名稱為 `<ProjectName>`；不在 Git 專案內則為 `_Global`。
2. 讀全域設定 `<WorkspaceRoot>/_Global_Doc/rb-flow.yml`。檔案不存在時：本技能是 `rb-root-init` 則跳過 Step 0；否則停止並回報「找不到全域設定，請先執行 rb-root-init」。
3. `<ProjectName>` 不是 `_Global` 時，讀專案設定 `<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml`，逐鍵覆蓋全域值（`roles`、`skills` 以子鍵為單位）。檔案不存在視為全部繼承全域。
   - 例外：專案 `README.md` 仍含四大角色設定表、卻沒有 `rb-flow.yml`（舊格式工作區）時，本技能是 `rb-project-init` 則進入其遷移流程；否則停止並回報「舊格式工作區，請先執行 rb-project-init 遷移」。
4. 查 `skills.<本技能名稱>`：
   - 未設定或 `mode: default`：照本技能原文執行。
   - `mode: extend`：讀取 `use:` 指向的檔案（以 `<ProjectName>_Doc/` 開頭時相對於 `<WorkspaceRoot>`，供不進共用 repo 的個人規則使用；絕對路徑照用；其他一律相對於專案 repo 根目錄），之後每一步都同時遵守；規則衝突以該檔為準，但步驟順序、產出物與檔案位置一律照本技能。
   - `mode` 是其他值，或 `use:` 檔案不存在：停止並回報，不得退回 default。
5. 本技能後文的 `<IronRules>`（`iron_rules`）、`<SpecDir>`（`spec_dir`）、`<ArchMaintain>`（`arch_maintain`）、`<ArchDir>`（`arch_dir`）、`<DefaultBaseBranch>`（`default_base_branch`）、`<GitNamingLanguage>`（`git_naming_language`）、`<VcsMode>`（`vcs_mode`）、`<CoordinatorAgentArgs>`／`<WorkerAgentArgs>`／`<ReviewerAgentArgs>`（`roles.*`）皆取自解析結果。
6. `<ArchMaintain>`、`<ArchDir>` 只在本技能後文用到時才檢查：鍵不存在就停止並回報「全域設定缺少 `arch_maintain`／`arch_dir`，請執行 `rb-root-init` 補齊」；`arch_maintain` 不是 `true`／`false`，或 `arch_dir` 不是相對於 repo 根目錄、以 `/` 結尾的子目錄（不可為 `./`、`/` 或空字串），就停止並回報，不自動修正或退回預設值。

- **完成條件（Completion Criterion）**：已得到合併後的設定與本技能的 mode；若為 `extend` 已讀畢 `use:` 檔案；任何停止條件成立時已回報並停止。
<!-- rb-config:end -->

# `rb-merge`：先反向同步解衝突、再 `--no-ff` 合併回基準分支技能（階段 5）

本技能吸收 Matt Pocock `resolving-merge-conflicts` 五步解衝突精神，採用**「先在任務 Worktree 合入最新 `<BaseBranch>` 解衝突並跑測試 ➔ 再到 `<BaseBranch>` 執行 `--no-ff` 合併」**的雙向安全合併流程，確保主分支（Base Branch）永遠不會成為解衝突的試驗場，且保留清晰的任務合併軌跡。

---

## Step 1：確認基準分支（`<BaseBranch>`）與雙邊工作區乾淨狀態

當使用者下達口令「**合併回主分支 / 合併**」時，先執行前置定位與乾淨度檢查：

1. **定位 `<BaseBranch>`、`<BaseWorktreePath>` 與 `<TaskWorktreePath>`（`<TaskBranch>`）**：
   - 讀取 `<WorkspaceRoot>/<ProjectName>_Doc/待派工/結束/` 中本次任務的交接檔（交接檔沒寫時依使用者指定；仍無法確定才用 Step 0 解析出的 `<DefaultBaseBranch>`），確認 `來源基準分支 (Base Branch)`（例如 `master` 或 `rel/2.0/master`）。
   - 執行 `git worktree list`，找出：
     - `<BaseWorktreePath>`：檢出（Checkout）在 `<BaseBranch>` 的主 Repo（或討論基地）路徑。
     - `<TaskWorktreePath>` 與 `<TaskBranch>`：當前任務 Worktree 的路徑與分支名稱（`git branch --show-current`）。
2. **雙邊工作區乾淨度硬性檢查**：
   - 分別檢查任務 Worktree 與基準分支 Worktree 是否皆無未 commit 的髒檔案：
     ```bash
     git -C "<TaskWorktreePath>" status --porcelain
     git -C "<BaseWorktreePath>" status --porcelain
     ```
   - 若 `<TaskWorktreePath>` 有未提交的微調，先依 `rb-quick` 收尾三守門員確認測試全綠並 Commit；若 `<BaseWorktreePath>` 有未提交的變更，立刻暫停並提醒使用者先清理或 Stash `<BaseWorktreePath>`。
3. **先把本地 `<BaseBranch>` 與遠端同步（pull，不 push）**：
   - 檢查 `<BaseBranch>` 是否有 upstream：
     ```bash
     git -C "<BaseWorktreePath>" rev-parse --abbrev-ref "<BaseBranch>@{upstream}"
     ```
   - **有 upstream**：執行 `git -C "<BaseWorktreePath>" pull --ff-only`，把遠端新的 commit 拉進本地 `<BaseBranch>`，讓 Step 2 合進任務分支的是「含遠端最新變更」的版本，遠端衝突在任務 Worktree 就會浮現。
   - **`pull --ff-only` 失敗**：代表本地 `<BaseBranch>` 有尚未 push 的 commit，或已與遠端分岔。**立刻停止並回報**，列出 `git -C "<BaseWorktreePath>" log --oneline "<BaseBranch>@{upstream}"..."<BaseBranch>"` 的雙邊差異，交由使用者決定，不自動 rebase、merge 或強推。
   - **沒有 upstream**（純本地分支）：跳過本步驟，並在回報中註明「`<BaseBranch>` 無 upstream，未同步遠端」。
   - 本步驟只讀取遠端，不違反 Step 4「嚴禁自動 `git push`」鐵律。

- **完成條件（Completion Criterion）**：已確認 `<BaseBranch>`、`<BaseWorktreePath>`、`<TaskWorktreePath>` 與 `<TaskBranch>`，雙邊工作區的 `git status --porcelain` 皆為空（乾淨無未提交修改），且本地 `<BaseBranch>` 已 `pull --ff-only` 同步遠端（無 upstream 時已註明跳過；pull 失敗時已停止回報）。

---

## Step 2：第一步——在任務 Worktree 先 merge 最新 `<BaseBranch>`（含 Matt 五步法解衝突與重跑測試）

為了不在主分支上直接硬解衝突弄髒環境，**一律先在任務 Worktree (`<TaskWorktreePath>`) 將 Step 1 已與遠端同步的本地 `<BaseBranch>` 合入 `<TaskBranch>`**：

1. **在任務 Worktree 執行反向同步合併**：
   ```bash
   git -C "<TaskWorktreePath>" merge "<BaseBranch>"
   ```
2. **衝突處理規範（吸收 Matt Pocock `resolving-merge-conflicts` 五步法）**：
   若 `git merge "<BaseBranch>"` 發生衝突（Conflict），嚴格依序執行以下五步法：
   - **第 1 步（檢視衝突與雙方歷史意圖）**：執行 `git status` 列出所有衝突檔案，並透過 `git log --merge -p` 檢視 `<BaseBranch>` 與 `<TaskBranch>` 雙方提交的原始設計意圖與對應各 Spec。
   - **第 2 步（逐塊解衝突並保留雙方意圖）**：逐一打開衝突檔案比對 `<<<<<<<`、`=======`、`>>>>>>>` 區塊。**優先同時整合並保留雙方的有效變更**；若雙方邏輯互斥不相容，以本次任務規格目標為準並在對話中清楚註明取捨理由。
   - **第 3 步（嚴禁發明新行為與嚴禁 `--abort`）**：解衝突期間**禁止順手重構或發明雙方皆未定義的新行為**，且**嚴禁執行 `git merge --abort` 逃避衝突**（除非遭遇不可逆的環境損毀需請人類介入）。
   - **第 4 步（確認無殘留衝突標記並完成索引暫存）**：確認所有檔案皆已無 `<<<<<<<` / `=======` / `>>>>>>>` 殘留標記，執行 `git add` 標記已解決。
   - **第 5 步（強制重跑專案自動化檢查與測試）**：**只要本次 merge 有合入 `<BaseBranch>` 的新 commit 或解過任何衝突**，必須在 `<TaskWorktreePath>` **重新執行專案自動化測試指令**（如 `powershell -NoProfile -File ./tests/validate-skills.ps1`），修復任何因合併造成的語意或測試損壞，直到測試 **100% 全綠** 並完成 Merge Commit。

- **完成條件（Completion Criterion）**：`<TaskWorktreePath>` 已成功執行 `git merge "<BaseBranch>"`，所有衝突（若有）皆已依五步法解決並完成 Merge Commit，且在任務 Worktree 重新執行專案自動化測試為 **0 失敗（全綠通過）**。

---

## Step 3：第二步——切換到 `<BaseBranch>` 執行 `--no-ff` 合併

當任務分支 `<TaskBranch>` 已在 Step 2 吸收了最新 `<BaseBranch>` 並驗證測試全綠後，此時合併回 `<BaseBranch>` 保證為零衝突的乾淨狀態：

1. 確認 `<BaseWorktreePath>` 位於 `<BaseBranch>` 分支，並執行 `--no-ff`（No Fast-Forward）合併以保留清晰的任務分支合併節點（依專案 Commit 語言配置，預設繁體中文）：
   ```bash
   git -C "<BaseWorktreePath>" checkout "<BaseBranch>"
   git -C "<BaseWorktreePath>" merge --no-ff "<TaskBranch>" -m "merge: 合併任務分支 '<TaskBranch>' 至 <BaseBranch>"
   ```
2. 執行 `git -C "<BaseWorktreePath>" log -1 --oneline` 與 `git -C "<BaseWorktreePath>" status --porcelain`，確認 `<BaseBranch>` 已成功產生 Merge Commit 且工作區乾淨。

- **完成條件（Completion Criterion）**：已在 `<BaseWorktreePath>` 的 `<BaseBranch>` 上成功執行 `git merge --no-ff "<TaskBranch>"`，且 `<BaseWorktreePath>` 的 `git status --porcelain` 為空。

---

## Step 4：歸檔 `審核/` 審查包、更新看板為 `completed` 並停下交給人類檢查與 Push（嚴禁自動 `git push`）

1. **歸檔個人工作區的審查包（`審核/` ➔ `審核/結束/`）**：
   - 檢查 `<WorkspaceRoot>/<ProjectName>_Doc/審核/` 第一層是否有本次任務對應的審查包檔案（`YYYY-MM-DD-<摘要>-review.md`）。
   - 若有，將該份審查包移動歸檔至 `<WorkspaceRoot>/<ProjectName>_Doc/審核/結束/`（代表人類已驗收完畢並合併結案）。
2. **更新任務 Worktree 看板狀態為已完成（`completed`）**：
   ```bash
   orca worktree set --worktree current --workspace-status completed
   ```
3. **🛑 嚴禁自動執行 `git push` 鐵律**：
   - **絕對禁止 AI 自動執行 `git push` 將 `<BaseBranch>` 推送至遠端伺服器！**
   - 必須保留給使用者在本地主分支（`<BaseWorktreePath>`）做最後的檢視與手動 `git push`。
4. **向使用者回報並引導下一步口令**：
   - 在對話中清楚回報：「**已先在任務分支同步最新 `<BaseBranch>` 並確認測試全綠，隨後已透過 `git merge --no-ff <TaskBranch>` 合併回 `<BaseBranch>`，審查包已歸檔至 `審核/結束/`，看板狀態已設為 `completed`。請您在主分支做最後檢查並自行執行 `git push`；確認無誤後，請下達口令『收掉工作區』（觸發 `rb-cleanup`）。**」

- **完成條件（Completion Criterion）**：本次任務位於 `<WorkspaceRoot>/<ProjectName>_Doc/審核/` 的審查包已歸檔至 `審核/結束/`，已執行 `orca worktree set --worktree current --workspace-status completed`，**全程未執行 `git push`**，且已提示使用者自行檢查 push 後再下令「收掉工作區」。
