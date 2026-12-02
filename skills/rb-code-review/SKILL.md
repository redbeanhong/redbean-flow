---
name: rb-code-review
description: 當所有子單實作與藍圖同步（rb-arch-update）完成後，由派工工頭另開獨立唯讀審核員 AI Session 時使用；或於 rb-quick 快速通道的收尾守門員階段使用。吸收 Matt Pocock code-review 與漸進式揭露（Progressive Disclosure）精神，強制唯讀（嚴禁改檔或 commit），針對 git diff <BaseBranch>...HEAD 執行三軸快篩（規格達成度 Spec / 專案鐵則與 smells.md 12 項壞味道 / 資安與致命風險 Security & Crash），採雙層審查報告設計：對話窗維持 400 字以內「一頁式極簡審查包（摘要）」，完整詳細問題清單（含檔案位置、行號、嚴重程度及具體建議）輸出至個人工作區 審核/YYYY-MM-DD-<摘要>-review.md，不自動退回重派，直接交由人類裁決。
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

# `rb-code-review`：獨立唯讀三軸總審核技能（階段 4c）

本技能吸收高品質代碼審查（Matt Pocock `code-review`）與漸進式揭露（`writing-great-skills` Progressive Disclosure）設計，由**獨立審核員 AI（Reviewer）**執行客觀的最終品質把關。

---

## 核心護欄：強制唯讀、「雙層漸進式審查報告」與「不自動退回重派」鐵律

1. **對程式碼專案強制唯讀（Strictly Read-Only on Code Repo）**：
   - 獨立審核員在整個執行過程中**嚴禁修改、新增或刪除程式碼專案（Git Worktree）內的任何檔案**，也**嚴禁執行 `git commit`、`git reset` 或任何改變程式碼工作區狀態的寫入操作**。
2. **雙層漸進式審查報告（400 字對話窗摘要 + 不限字數完整明細檔）**：
   - 為了兼顧「降低人類掃描成本」與「不因字數限制犧牲審查品質（不遺漏大型任務的多項問題）」，審查報告分為兩層：
     - **第一層（貼於對話窗的「一頁式極簡審查包 / 摘要」）**：維持 **400 字以內**，供人類在 15 秒內掌握總評燈號、三軸結論與關鍵裁決項。
     - **第二層（寫入 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md` 的完整審查文件）**：包含**上半部（400 字內一頁式極簡審查摘要）**與**下半部（不限字數的「詳細問題清單 Detailed Findings」，逐項列出嚴重程度、檔案位置、行號、問題描述與修改建議）**。
3. **只產出客觀報告，不自動退回重派（Human Decides）**：
   - **嚴禁自行觸發重派或要求實作 AI 立刻重改**。邊界認定問題（例如某項改動究竟是 Scope Creep 還是合理的順手防呆、某個壞味道是否值得現在重構）必須由**人類架構師**看了審查摘要與明細後最終拍板裁決。

---

## Step 1：鎖定比較基準與載入審查上下文

審核開始時，先確認唯讀環境並收集本次任務的完整變更上下文：

1. **檢查工作區狀態與分支差異**：
   執行以下唯讀 Git 指令，鎖定整個任務分支相對於來源基準分支（`<BaseBranch>`）的所有提交與差異：
   ```bash
   git status --porcelain
   git log <BaseBranch>..HEAD --oneline
   git diff <BaseBranch>...HEAD
   ```
   *(若於 `rb-quick` 快速通道尚未開立獨立分支時，則檢視本次任務相關的 Commit 或變更範圍)*
2. **讀取四大審查基準文件**：
   - 本次任務的所有正式規格：交接檔列出的各「對應 Spec 路徑」
   - 專案鐵則：`<IronRules>`
   - 架構藍圖：讀 `<ArchDir>README.md`，再依索引讀相關模組藍圖；檔案不存在就略過，並在對話中提一句「本專案沒有藍圖索引，已直接檢視程式碼」。
   - **漸進式揭露壞味道基線（Context Pointer）**：讀取本技能同目錄下的 [`smells.md`](smells.md)，載入 **Fowler 12 項程式碼壞味道基線** 與兩大審核鐵律（1. 專案鐵則優先 `The repo overrides`；2. 壞味道屬於判斷建議 `Judgement call`）。

- **完成條件（Completion Criterion）**：已執行 `git diff <BaseBranch>...HEAD` 與 `git log <BaseBranch>..HEAD --oneline` 取得完整變更內容，且已讀取交接檔列出的各對應 Spec、`<IronRules>`、`<ArchDir>README.md`（或已說明本專案沒有藍圖索引）與同目錄的 [`smells.md`](smells.md)。

---

## Step 2：執行三軸快篩（3-Axis Triage Check）

針對 `git diff <BaseBranch>...HEAD` 的實際變更內容，依序執行以下三個維度的快篩（大型任務請完整找出所有問題，不得因摘要字數限制而減少檢查深度或省略問題數量）：

### 軸 1：規格達成度（Spec Axis）
核對交接檔列出的各對應 Spec 的每一項要求：
- **有無漏做（Missing Requirements）**：`Implementation Decisions` 與 `Testing Decisions` 列出的必測行為是否皆已實作並有對應的 Seam 測試覆蓋？
- **有無做錯（Incorrect Behavior）**：實作邏輯、指令參數或邊界處理是否與 Spec 規定相悖？
- **有無超出規格範圍（Scope Creep）**：是否夾帶了屬於 `Out of Scope` 或未經要求的額外功能變更？（若有，客觀標出檔案與行號供人類裁決）。

### 軸 2：專案鐵則與壞味道（Iron Rules & Smells Axis）
核對 `<IronRules>`、專案藍圖（`<ArchDir>`）與 [`smells.md`](smells.md)：
- **專案鐵則與藍圖同步**：是否違反專案鐵則（如硬編碼個人路徑、漏寫 Completion Criterion、未通過自動化測試）？`<ArchMaintain>` 為 `true` 時檢查藍圖（`<ArchDir>`）是否已與新結構同步；為 `false` 時不檢查，並在審查包寫「本專案未啟用藍圖維護」。
- **Fowler 12 項壞味道掃描**：依據 [`smells.md`](smells.md) 檢查本次新增/修改的程式碼是否存在明顯壞味道（如 `Duplicated Code`、`Feature Envy`、`Shotgun Surgery`、`Primitive Obsession`、`Speculative Generality` 等），並遵守「專案鐵則優先」與「判斷建議」原則。

### 軸 3：資安與致命風險（Security & Crash Axis）
針對生產環境安全性與穩定度進行高優先級掃描：
- **機密外洩（Hardcoded Secrets）**：是否寫死了 API Key、Token、密碼或個人敏感路徑？
- **權限與注入風險（Auth & Injection / XSS）**：是否有未驗證權限的入口、Command Injection、SQL Injection、Path Traversal 或 XSS 漏洞？
- **致命崩潰與資源洩漏（Crash & Leak）**：是否有明顯的 Null / Undefined Crash、未處理的例外、死迴圈風險或檔案/連線資源未釋放？

- **完成條件（Completion Criterion）**：已完成軸 1（規格達成度）、軸 2（專案鐵則與 `smells.md` 12 項壞味道）、軸 3（資安與致命風險）的三軸交叉檢核，且全程未修改任何專案檔案。

---

## Step 3：產出雙層審查報告（400 字極簡摘要 + 詳細問題清單）並交還（不自動觸發重派）

將審查結果寫入個人工作區的 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`。該文件採用**雙層結構（Part 1 極簡摘要 + Part 2 詳細問題清單）**：

```markdown
# 獨立唯讀三軸審查報告：YYYY-MM-DD-<摘要>

## 📋 Part 1：一頁式極簡審查包（400 字內摘要 — 同步貼於對話窗）

- **比較基準**：`<BaseBranch>...HEAD`（共 N 個 Commits，測試狀態：全綠通過 / 異常）
- **總評建議燈號**：🟢 綠燈（建議直接合併） / 🟡 黃燈（有非阻斷建議，由人類裁決是否微調） / 🔴 紅燈（發現明確缺失或風險，建議人類確認後指示修正）
- **完整報告路徑**：`<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`

### 1. 規格達成度（Spec Axis）
- [一句話總結是否符合各對應 Spec、有無漏做或 Scope Creep，並標註對應的 Finding 編號如 #1]

### 2. 專案鐵則與壞味道（Iron Rules & Smells Axis）
- [一句話總結鐵則與藍圖同步狀態；若有 Fowler 壞味道，簡述數量與 smells.md 對應名稱，無則寫「無顯著壞味道」]

### 3. 資安與致命風險（Security & Crash Axis）
- [一句話總結有無機密外洩、未驗權限、Injection/XSS 或 Crash 風險，無則寫「無資安與崩潰風險」]

### 💡 供人類裁決之關鍵事項摘要（Human Decision Summary）
- [最多列 1~3 點最關鍵裁決項的精簡標題與 Finding 編號；若全綠則寫「無，可隨時下達『合併回主分支』口令」]

---

## 🔍 Part 2：詳細問題清單（Detailed Findings — 不限字數，完整記錄所有問題）

> 若總評為 🟢 全綠且零問題，本區僅需填寫「本次審查無發現具體問題明細。」
> 若發現任何問題（無論有幾項，不因摘要字數限制而刪減），請依編號 `#1`, `#2`, `#3`... 完整列出，每項必填以下 4 個欄位，方便人類或後續 `rb-quick` 直接定位修補：

### Finding #1：[<問題簡短標題>]
- **嚴重程度與維度**：`🔴 Critical（阻斷必改）` | `🟡 Warning（建議修改）` | `🔵 Nit（風格/微調）` — 維度：`Spec` / `Iron Rules & Smells (<smells.md 名稱>)` / `Security & Crash`
- **檔案位置與行號**：`<相對檔案路徑>:<起始行號>-<結束行號>`（例如 `src/auth/login.ts:42-58`）
- **問題具體描述**：[清楚說明該處程式碼為何與規格落差、違反哪條鐵則/壞味道，或存在何種邊界/資安風險]
- **具體修改建議**：[給出明確可執行的修改方向或應補齊的測試案例]

### Finding #2：[<問題簡短標題>]
- **嚴重程度與維度**：...
- **檔案位置與行號**：...
- **問題具體描述**：...
- **具體修改建議**：...
```

### 回報與收尾動作
1. **完整雙層報告落地存檔（個人工作區 `審核/`）**：
   - 將包含 **Part 1（400 字內極簡審查包摘要）** 與 **Part 2（不限字數詳細問題清單）** 的完整 Markdown 寫入個人工作區的 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`（不會影響程式碼專案的 `git status`）。
2. **對話窗呈現（僅貼出 400 字內 Part 1 摘要）**：
   - 若當前為工頭透過 `orca orchestration worker-start` 啟動的獨立審核員 Worker Session：
     - 先將完整雙層報告寫入 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`，接著在 `orca orchestration send --type worker_done --outcome succeeded` 的訊息中回傳 **Part 1（400 字內一頁式極簡審查包摘要）** 與完整檔案路徑給派工工頭。
     - 由工頭在對話窗貼出 **400 字內的 Part 1 極簡審查摘要**（並提示詳細問題位置與行號已存於 `審核/YYYY-MM-DD-<摘要>-review.md`），將看板設為 `in-review --unread` 交由人類裁決（**不自動退回重派**）。

- **完成條件（Completion Criterion）**：已將包含「Part 1：400 字以內一頁式極簡審查包（摘要）」與「Part 2：詳細問題清單（含檔案位置、行號、嚴重程度與具體建議）」的完整報告存於 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`，確認程式碼專案工作區零檔案被審核員修改（`git status --porcelain` 為空），並已將 400 字內摘要回傳交由人類最終裁決（未自動觸發重派）。
