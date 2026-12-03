---
name: rb-cleanup
description: 當使用者在主分支檢查並自行 git push 完畢後，下達口令「收掉工作區 / 任務結束」時使用（階段 6）。負責執行兩項硬性安全防呆檢查（目標 Worktree 無未 commit 修改、且 <TaskBranch> 所有變更皆已合併進本地 <BaseBranch>），並在本地 <BaseBranch> 尚未 push 時給予不阻擋的貼心提醒；接著以 orca terminal create 在主 Repo 開「收掉工作區」終端機分頁，由同目錄 remove-worktree.ps1 執行 orca worktree rm --delete-branch 並顯示進度，避開 Orca 禁止從目標 Worktree 自己的 session 刪除自己的保護。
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

# `rb-cleanup`：安全防呆檢查與收掉工作區技能（階段 6）

本技能為 `redbean-flow` 開發生命週期的最後一站（階段 6）。在刪除任何 Orca Worktree 與任務分支前，強制執行未提交變更與已合併狀態的雙重防呆檢查，再把刪除交給主 Repo 的終端機分頁執行。

---

## Step 1：定位目標 Worktree 與執行前置安全防呆檢查

當使用者下達口令「**收掉工作區 / 任務結束**」時，先透過 `git worktree list` 定位路徑並執行安全檢查：

1. **定位路徑與分支資訊**：
   執行 `git worktree list`，確認：
   - `<MainRepoPath>`：第一行主 Repo（Main Worktree）的絕對路徑，以及基準分支 `<BaseBranch>`（如 `master` 或 `rel/2.0/master`）。
   - `<TargetWorktreePath>` 與 `<TaskBranch>`：本次要收掉的任務 Worktree 絕對路徑與其分支名稱。
2. **硬性檢查 1：目標 Worktree 內無未 Commit 的變更**：
   執行以下指令檢查 `<TargetWorktreePath>` 是否有未提交的修改或未追蹤檔案：
   ```bash
   git -C "<TargetWorktreePath>" status --porcelain
   ```
   - **阻擋條件**：若輸出**不為空**，代表仍有未提交的心血，**立刻停止並警告使用者**，絕不執行刪除！
3. **硬性檢查 2：`<TaskBranch>` 的所有 Commit 皆已合併進本地 `<BaseBranch>`**：
   執行以下指令確認 `<TaskBranch>` 是否已完整出現在 `<BaseBranch>` 的已合併分支清單中：
   ```bash
   git -C "<MainRepoPath>" branch --merged "<BaseBranch>"
   ```
   - **阻擋條件**：若 `<TaskBranch>` **未包含**在 `branch --merged "<BaseBranch>"` 的結果中，代表任務分支尚未透過 `rb-merge` 合併回主分支，**立刻停止並警告使用者先執行 `rb-merge`，絕不刪除**！
4. **貼心提醒（不阻擋刪除）**：
   檢查本地 `<BaseBranch>` 是否領先遠端 `origin/<BaseBranch>` 尚未 push（例如 `git -C "<MainRepoPath>" status -sb` 顯示 `[ahead N]`）：
   - 若偵測到尚未 push，**僅貼心提醒一句**：「💡 提醒您：本地 `<BaseBranch>` 尚有未推送至 `origin/<BaseBranch>` 的 Commit，稍後別忘了去主 Repo 執行 `git push`。」，**不阻擋**本次收掉任務工作區的操作。

- **完成條件（Completion Criterion）**：已確認 `<TargetWorktreePath>` 的 `status --porcelain` 為空，且 `git -C "<MainRepoPath>" branch --merged "<BaseBranch>"` 確認包含 `<TaskBranch>`（若任一項未過則已立即中止並警告使用者）。

---

## Step 2：在主 Repo 終端機分頁刪除 Worktree 與分支

**為什麼不能直接執行 `orca worktree rm`**：`orca worktree rm` 會先關掉目標 Worktree 底下所有 terminal 與 agent session 再刪資料夾。Orca 1.4.287 起，發出指令的 terminal／session 若屬於目標 Worktree 就直接拒絕（`caller_terminal_in_target_workspace`／`caller_session_in_target_workspace`，Nothing was removed）。判斷依據是 Orca 注入的環境變數，不是目前目錄，`Set-Location` 與 `--force` 都無效。因此刪除一律交給主 Repo 的終端機分頁執行；本技能從主 Repo session 被喊時也用同一做法。

1. **先在對話輸出說明**（執行指令後，若本 session 屬於目標 Worktree 會被 Orca 關掉，之後的訊息送不出去）：
   「安全檢查已通過。接下來會在主 Repo 開『收掉工作區』分頁執行刪除，本對話可能隨即被關閉，請到該分頁看結果（✅ 完成／❌ 失敗／⚠️ 逾時）。」
2. **開分頁執行刪除**：`<SkillDir>` 為本 `SKILL.md` 所在資料夾的絕對路徑。
   ```powershell
   orca terminal create --worktree "path:<MainRepoPath>" --title "收掉工作區" --focus --shell powershell.exe --json --command 'powershell -NoProfile -ExecutionPolicy Bypass -File "<SkillDir>\remove-worktree.ps1" -Path "<TargetWorktreePath>" -Branch "<TaskBranch>" -RepoPath "<MainRepoPath>"'
   ```
   `remove-worktree.ps1` 依序：印出要刪的路徑與分支 → `orca worktree rm --worktree "path:<TargetWorktreePath>" --delete-branch` → 每 5 秒檢查資料夾與分支是否消失（最多 15 分鐘）→ 印出 ✅／❌／⚠️。
   - `orca worktree rm` 只等 180 秒，node_modules 多時會回 `worktree_removal_in_progress`（Stopped waiting…），但 Orca 仍在背景刪除；腳本會繼續等，不視為失敗。
   - 其他錯誤碼腳本直接印 ❌ 結束，不會空等。
3. **回報**：`orca terminal create` 回傳 `ok: false` 時，回報錯誤並停止。成功時若本 session 仍存活（從主 Repo 被喊），可用 `orca terminal read --terminal <handle>` 讀分頁結果後回報。

- **完成條件（Completion Criterion）**：已在對話輸出說明，並以 `orca terminal create` 在 `<MainRepoPath>` 開出「收掉工作區」分頁執行 `remove-worktree.ps1`（回傳 `ok: true`）；分頁最終顯示 ✅ 代表 `<TargetWorktreePath>` 與 `<TaskBranch>` 都已刪除。
