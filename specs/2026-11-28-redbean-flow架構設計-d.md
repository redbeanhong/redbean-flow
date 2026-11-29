# Spec (-d)：redbean-flow 快速通道與收尾技能（`rb-quick`、`rb-merge`、`rb-cleanup`）及全專案總驗證

- **規格編號**：`2026-11-28-redbean-flow架構設計-d`
- **子單定位**：實作快速微調通道（`rb-quick`）、先反向同步再 `--no-ff` 合併回主分支技能（`rb-merge`）、安全防呆收掉工作區技能（`rb-cleanup`），並完成全專案 12 支技能與範本的自動化總驗證。

---

## Problem Statement

在日常開發與任務收尾階段，常見以下問題：
1. 小微調或 In-Review 驗收後的 UI/邏輯小調整，若每次都要重走「拷問 ➔ 正式拆單 ➔ 開新工頭」會過於笨重；但若直接隨手改，又常忘記跑自動化測試、違反專案鐵則或漏更新 `doc/arch/` 藍圖。
2. 任務完成要合併回主分支（Base Branch）時，若直接在主分支硬合任務分支，遇到衝突會在主分支上弄髒環境；且使用者需要先在本地檢查沒問題才自己 `git push`，不能在合併時就自動把工作區刪掉或自動 push。
3. 在 Windows 環境下刪除 Orca Worktree 時，若終端機當前目錄還停留在該 Worktree 內，會導致 Windows 資料夾佔用鎖定而刪除失敗。

## Solution

建立 `rb-quick`、`rb-merge` 與 `rb-cleanup` 三支技能：
1. **`rb-quick`**：支援三種輕量入口（草稿直通車、In-Review 驗收微調、Master 日常小修），免拷問與免拆單，但**強制綁定收尾三守門員（鐵則檢查 + 自動化測試必全綠 + `rb-arch-update` 藍圖同步檢查）**。
2. **`rb-merge`**：先在**任務 Worktree** merge 最新的本地 Base Branch ➔ 若有衝突依 Matt Pocock 五步法解衝突並重跑自動化測試 ➔ 確認全綠後，才切換到 Base Branch 執行 `git merge --no-ff <TaskBranch>` ➔ 設看板為 `completed`，**絕不自動 `git push`**。
3. **`rb-cleanup`**：待使用者檢查並 push 完畢、下令「收掉工作區」時，先執行防呆檢查（已合併進本地 Base Branch 且無未提交修改）➔ 強制先 `Set-Location "<MainRepoPath>"` 避開 Windows 資料夾鎖定 ➔ 執行 `orca worktree rm --worktree "path:<TargetWorktreePath>" --delete-branch`。

## User Stories

1. As a developer making small adjustments or reviewing an `in-review` worktree, I want `rb-quick` to let me skip grilling and sub-spec splitting while still enforcing the 3 Exit Gates (Iron Rules, Automated Tests, Architecture Blueprint Check).
2. As a developer merging a finished task worktree back to its base branch, I want `rb-merge` to first merge the latest `<BaseBranch>` into my `<TaskBranch>` worktree, resolve any conflicts and run automated tests there, and only then run `git merge --no-ff <TaskBranch>` on `<BaseBranch>` without auto-pushing.
3. As a developer on Windows who has verified and pushed the merged base branch, I want `rb-cleanup` to verify that `<TaskBranch>` is cleanly merged, `Set-Location` back to the main repo first to prevent Windows directory locking, and remove the worktree and branch via `orca worktree rm --delete-branch`.
4. As a maintainer of `redbean-flow`, I want `./tests/validate-skills.ps1` to validate all 12 `rb-*` skills, all `templates/`, and all project pillars in a single command.

## Implementation Decisions

### 1. `skills/rb-quick/SKILL.md`（快速微調通道 + 強制收尾三守門員）
- **三種進入點（Branches）**：
  - **入口 A（草稿直通車）**：使用者已透過 `rb-draft` 寫好小修改清單並確認草稿，下令「草稿確認，走快速通道」。完成並 Commit 後，自動將該份草稿移入 `草稿/結束/`。
  - **入口 B（In-Review 驗收微調）**：在任務 Worktree 驗收測試時（或看完獨立審核員的審查包後，人類決定調整），直接在該任務 Worktree 內修改，並在原 `specs/YYYY-MM-DD-<摘要>-x.md` 底部追加 `## Review 微調紀錄`。
  - **入口 C（Master / 日常單一小修）**：使用者直接口述小問題，先詢問要「開輕量 Worktree 隔離修」或「在當前分支直接修」。
- **🛡️ 強制收尾三守門員（Exit Gates - 完工作業前必過，不得跳過）**：
  1. **守門員 1（鐵則核對）**：讀取並確認修改符合專案 `.opencode/skills/rb-iron-rules/SKILL.md`。
  2. **守門員 2（自動化測試全綠）**：執行專案自動化測試指令，測試未全綠前不得宣稱完成。
  3. **守門員 3（藍圖同步檢查 `rb-arch-update`）**：檢查是否影響 `doc/arch/` 藍圖，有影響則同步更新，無影響則明確回報「經檢查無需更新藍圖」。

### 2. `skills/rb-merge/SKILL.md`（階段 5：先反向同步解衝突，再 `--no-ff` 合併回基準分支）
- **觸發時機**：使用者測試完成，下令「合併回主分支 / 合併」。
- **標準步驟**：
  1. **確認基準分支與乾淨狀態**：
     - 從 `待派工/結束/` 交接檔（或使用者指定 / `README.md` 預設）取得 `<BaseBranch>`（如 `master` 或 `rel/2.0/master`），並透過 `git worktree list` 定位 `<BaseWorktreePath>` 與當前 `<TaskWorktreePath>`（`<TaskBranch>`）。
     - 檢查兩邊工作區皆無未 commit 的髒檔案（`git status --porcelain` 為空）。
  2. **第一步：在任務 Worktree 先 merge 最新 `<BaseBranch>`**：
     - 在 `<TaskWorktreePath>` 執行 `git merge <BaseBranch>`。
     - **衝突處理規範（吸收 Matt Pocock `resolving-merge-conflicts` 五步法）**：
       1. 檢視衝突狀態與雙方 `git log` 提交歷史，理解雙方修改的原始意圖。
       2. 逐塊解衝突：優先同時保留雙方意圖；若不相容則以本次任務目標為準並註明取捨，**禁止擅自發明新行為，嚴禁執行 `git merge --abort`**。
       3. **執行專案自動化檢查與測試**：只要有合入新 commit 或解過衝突，必須在任務 Worktree 重新執行專案自動化測試，修復任何因合併破壞的測試，直到全綠並完成 Merge Commit。
  3. **第二步：切換到 `<BaseBranch>` 執行 `--no-ff` 合併**：
     - 在 `<BaseWorktreePath>` 確認位於 `<BaseBranch>`，執行：
       ```bash
       git -C "<BaseWorktreePath>" merge --no-ff "<TaskBranch>"
       ```
  4. **更新看板並停下交給人類檢查與 Push**：
     - 執行 `orca worktree set --worktree current --workspace-status completed`。
     - **嚴禁自動執行 `git push`**，在對話中回報合併完成，請使用者在主分支做最後檢查並自行 push，之後再下令「收掉工作區」。

### 3. `skills/rb-cleanup/SKILL.md`（階段 6：防呆檢查與安全收掉工作區）
- **觸發時機**：使用者確認並 push 完畢後，下令「收掉工作區 / 任務結束」。
- **標準步驟**：
  1. **前置安全防呆檢查**：
     - 定位要移除的 `<TargetWorktreePath>`（`<TaskBranch>`）與主 Repo `<MainRepoPath>`（及 `<BaseBranch>`）。
     - **硬性檢查 1**：`<TargetWorktreePath>` 內無未 commit 的變更（`git -C "<TargetWorktreePath>" status --porcelain` 必須為空）。
     - **硬性檢查 2**：`<TaskBranch>` 的所有 commit 皆已合併進本地 `<BaseBranch>`（例如 `git -C "<MainRepoPath>" branch --merged "<BaseBranch>"` 包含 `<TaskBranch>`）。若任一硬性檢查未過，**立刻停止並警告使用者，絕不刪除**。
     - **貼心提醒（不阻擋）**：若偵測到本地 `<BaseBranch>` 領先 `origin/<BaseBranch>` 尚未 push，僅提醒一句，不阻擋收掉任務工作區。
  2. **避開 Windows 資料夾鎖定並刪除 Worktree 與分支**：
     - 強制先將當前程序工作目錄切換回 `<MainRepoPath>`，再執行 Orca 移除指令：
       ```powershell
       Set-Location "<MainRepoPath>"
       orca worktree rm --worktree "path:<TargetWorktreePath>" --delete-branch
       ```

### 4. 完成全專案總驗證腳本 `tests/validate-skills.ps1` 與同步更新 `templates/_模板_Doc/README.md`
- 確認 `templates/_模板_Doc/README.md` 內的口令 SOP 已同步反映最新的 `rb-implement`（獨立審核員只產報告交人類裁決）、`rb-merge`（先在任務 Worktree merge Base + 解衝突測試 ➔ 再到 Base 執行 `git merge --no-ff`）與 `rb-cleanup`（防呆檢查 + 切回主 Repo + `orca worktree rm --delete-branch`）。
- 擴充 `tests/validate-skills.ps1` 完整檢查全部 12 支 `rb-*` 技能、`smells.md` 附檔、`templates/` 範本與 `doc/arch/README.md` 藍圖一致性。

## Testing Decisions

- **Testing Seam**：執行 `powershell -NoProfile -File ./tests/validate-skills.ps1` 執行全專案端到端結構與規格契約測試。
- **必測行為**：
  1. 全部 12 支技能（`rb-root-init`、`rb-project-init`、`rb-draft`、`rb-grill`、`rb-to-spec`、`rb-implement`、`rb-tdd`、`rb-arch-update`、`rb-code-review`、`rb-quick`、`rb-merge`、`rb-cleanup`）的 `SKILL.md` 皆存在且 YAML frontmatter 合法。
  2. `rb-quick/SKILL.md` 包含三種入口與強制收尾三守門員。
  3. `rb-merge/SKILL.md` 包含先在任務 Worktree merge `<BaseBranch>`、Matt 五步解衝突與重跑測試、`git merge --no-ff`、以及禁止自動 `git push`。
  4. `rb-cleanup/SKILL.md` 包含已合併與乾淨狀態防呆檢查、`Set-Location "<MainRepoPath>"` 與 `orca worktree rm --worktree "path:<TargetWorktreePath>" --delete-branch`。

## Out of Scope

- 不在本專案實作遠端 CI/CD 或 GitHub Actions（本地 PowerShell 驗證腳本即可在任何 Windows / PowerShell 環境零相依執行）。

## Review 微調紀錄
- **微調項目 1**：新增個人工作區 `審核/`（含 `結束/` 與 `廢棄/`）目錄規範，將 `rb-code-review` 產出的 400 字一頁式極簡審查包落地存於 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`（不污染程式碼 Repo Git 狀態），並在人類驗收通過執行 `rb-merge` 合併回主分支時，自動將該審查包歸檔至 `審核/結束/`。
- **微調項目 2**：新增「Worktree 命名與 Git Commit 訊息語言 (`<GitNamingLanguage>`)」配置（於 `rb-root-init` 與 `rb-project-init` 可選，預設推薦為**繁體中文**，Commit 格式如 `feat: 中文說明`、`doc: 中文說明`，並自動設定 `git config core.quotepath false`）。
- **變更檔案**：`.opencode/skills/rb-iron-rules/SKILL.md`、`templates/rb-iron-rules-SKILL.md`、`templates/_模板_Doc/審核/`、`templates/_模板_Doc/README.md`、`skills/rb-root-init/SKILL.md`、`skills/rb-project-init/SKILL.md`、`skills/rb-implement/SKILL.md`、`skills/rb-tdd/SKILL.md`、`skills/rb-arch-update/SKILL.md`、`skills/rb-code-review/SKILL.md`、`skills/rb-merge/SKILL.md`、`doc/arch/README.md`、`README.md`、`tests/validate-skills.ps1`
