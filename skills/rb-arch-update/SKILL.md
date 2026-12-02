---
name: rb-arch-update
description: 當標準開發通道的所有子單（-a, -b...）皆已完成並歸檔、由派工工頭（Coordinator）在啟動最終審核前統一執行一次時使用；或於 rb-quick 快速通道的收尾守門員階段使用。負責比對 git diff <BaseBranch>...HEAD 是否改變了模組職責、公開介面、資料表或目錄結構，按需同步更新 doc/arch/ 藍圖並 Commit，若無影響則明確輸出無需更新聲明。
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

# `rb-arch-update`：架構藍圖同步技能（階段 4b）

本技能確保程式碼專案的 `doc/arch/` 架構藍圖永遠與最新程式碼保持同步，同時避免在多代理拆單開發中途由小模型反覆翻修藍圖。

- **執行者與時機**：
  1. **標準通道（`rb-implement`）**：由**派工工頭（Coordinator）**在所有子單（`-a`, `-b`...）皆實作完成並移入 `待派工/結束/` 後、啟動 `rb-code-review` 獨立審核員之前，**統一親自執行一次**。
  2. **快速通道（`rb-quick`）**：由當前執行修改的 AI 於收尾三守門員階段（Gatekeeper 2）執行。

---

## Step 1：檢視任務分支變更並判定是否影響架構藍圖

1. **檢視完整變更範圍**：
   比對當前任務分支相對於來源基準分支（`<BaseBranch>`，或在快速通道中相對於修改前狀態）的差異：
   ```bash
   git diff <BaseBranch>...HEAD --stat
   git diff <BaseBranch>...HEAD
   ```
2. **架構影響四項判準**：
   檢查本次變更是否涉及以下任一項架構層級異動：
   - **目錄或檔案結構異動**：新增、搬移或刪除了核心目錄、技能、範本或主要模組檔案。
   - **模組職責邊界異動**：既有模組承擔了新職責，或將職責拆分至新模組。
   - **公開介面與契約異動**：新增、修改或廢棄了跨模組呼叫的公開 API、CLI 指令參數、標準佔位符契約或事件格式。
   - **核心資料結構或儲存綱要異動**：新增或修改了資料庫資料表（Schema）、設定檔格式或核心狀態機。

- **完成條件（Completion Criterion）**：已執行 `git diff` 檢視本次任務的所有變更，並依據四項判準明確判定本次變更「需更新 `doc/arch/` 藍圖」或「無需更新藍圖」。

---

## Step 2：同步更新 `doc/arch/` 藍圖並 Commit（或輸出免更新聲明）

依據 Step 1 的判定結果，擇一執行以下路徑：

### 路徑 A：有影響架構藍圖（需同步更新）
1. 讀取 `doc/arch/README.md`（以及相關的 `doc/arch/<模組>.md`）。
2. 同步更新目錄樹快查表、模組職責說明或公開介面契約（保持精煉準確，不貼冗長實作細節）。
3. 執行專案自動化驗證（如 `powershell -NoProfile -File ./tests/validate-skills.ps1`）確認未破壞任何檢查。
4. 將藍圖更新 Commit 入當前分支（依專案 Commit 語言配置，預設使用繁體中文）：
   ```bash
   git add doc/arch/
   git commit -m "doc: 同步更新 doc/arch 架構藍圖"
   ```

### 路徑 B：不影響架構藍圖（純內部實作或局部微調）
1. 若本次修改純屬函數內部實作優化、Bug 修復、測試案例補充或局部文案/樣式微調，未改變任何模組邊界與公開介面：
2. **不要製造無意義的排版修改**，直接在對話中明確輸出以下檢查結論：
   > 「**經檢查無需更新 `doc/arch/` 藍圖**（本次變更僅涉及內部實作細節，未改變目錄結構、模組職責、公開介面或資料模型）。」

- **完成條件（Completion Criterion）**：若影響架構，已更新 `doc/arch/README.md`（或對應模組文件）並完成 Git Commit（`git status --porcelain` 為空）；若不影響架構，已明確輸出「經檢查無需更新 `doc/arch/` 藍圖」聲明。
