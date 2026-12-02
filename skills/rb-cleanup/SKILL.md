---
name: rb-cleanup
description: 當使用者在主分支檢查並自行 git push 完畢後，下達口令「收掉工作區 / 任務結束」時使用（階段 6）。負責執行兩項硬性安全防呆檢查（目標 Worktree 無未 commit 修改、且 <TaskBranch> 所有變更皆已合併進本地 <BaseBranch>），並在本地 <BaseBranch> 尚未 push 時給予不阻擋的貼心提醒；接著強制先執行 Set-Location "<MainRepoPath>" 切換目錄以避開 Windows 資料夾佔用鎖定，最後執行 orca worktree rm --worktree "path:<TargetWorktreePath>" --delete-branch 安全移除工作區與任務分支。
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

本技能為 `redbean-flow` 開發生命週期的最後一站（階段 6）。在刪除任何 Orca Worktree 與任務分支前，強制執行未提交變更與已合併狀態的雙重防呆檢查，並針對 Windows 檔案系統特性強制先切換工作目錄回主 Repo，徹底解決 Windows 資料夾鎖定導致刪除失敗的問題。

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

## Step 2：避開 Windows 資料夾鎖定並刪除 Worktree 與分支

通過 Step 1 兩項硬性防呆檢查後，依序執行目錄切換與移除指令：

1. **強制先切換當前工作目錄回 `<MainRepoPath>`（防止 Windows Directory Lock）**：
   - 在 Windows 環境下，若 PowerShell / 終端機的當前工作目錄（Current Working Directory）仍停留在 `<TargetWorktreePath>` 內，Windows 作業系統會鎖定該資料夾控制代碼，導致 `orca worktree rm` 或 `git worktree remove` 拋出 `Permission denied / Directory in use` 並殘留半毀目錄。
   - 因此，**必須在同一個 Shell 執行緒中，先執行 `Set-Location "<MainRepoPath>"` 離開目標 Worktree**，緊接著執行 `orca worktree rm`：
     ```powershell
     Set-Location "<MainRepoPath>"
     orca worktree rm --worktree "path:<TargetWorktreePath>" --delete-branch
     ```
2. **確認移除結果**：
   - 上述 `orca worktree rm --worktree "path:<TargetWorktreePath>" --delete-branch` 會一併完成三件事：
     1. 安全移除 `<TargetWorktreePath>` 實體資料夾與 Git worktree 註冊紀錄。
     2. 刪除已合併的本地任務分支 `<TaskBranch>`。
     3. 自動關閉附屬於該 Worktree 的所有 Orca Agent Sessions。

- **完成條件（Completion Criterion）**：已先執行 `Set-Location "<MainRepoPath>"` 避開 Windows 資料夾鎖定，並成功執行 `orca worktree rm --worktree "path:<TargetWorktreePath>" --delete-branch` 移除目標 Worktree 與任務分支（`git -C "<MainRepoPath>" worktree list` 已不再包含 `<TargetWorktreePath>`）。
