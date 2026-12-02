---
name: rb-tdd
description: 當實作 AI（Worker）被工頭派發子單（交接檔記載的「對應 Spec 路徑」）進行程式碼與測試開發時使用。吸收 Matt Pocock tdd 精神，強制僅在預先約定的公開介面（Testing Seams）撰寫測試、採用垂直紅綠燈切片（Vertical slices：Red -> Green -> Refactor）、嚴禁三大測試反模式（Implementation-coupled、Tautological、Horizontal slicing），並落實「單一子單連續 3 次測試失敗熔斷機制（Circuit Breaker）」。只負責寫程式與測試，不負責修改藍圖。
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

# `rb-tdd`：實作 AI 紅綠燈測試驅動開發與 3 次失敗熔斷技能（階段 4a）

本技能吸收高品質測試驅動開發（Matt Pocock `tdd`）核心原則，專供**實作 AI（Worker）**在執行單一子單（交接檔記載的「對應 Spec 路徑」）時使用。

- **角色邊界鐵律**：實作 AI **只負責依照被指派的子單 Spec 撰寫程式碼與自動化測試，嚴禁自行修改藍圖（`<ArchDir>`）**（架構藍圖由派工工頭在所有子單完成後統一透過 `rb-arch-update` 更新）。

---

## Step 1：事前必讀與鎖定預先約定的測試邊界（Testing Seams）

在動手寫任何一行測試或產品程式碼前，必須先讀取以下三份文件：

1. **專案鐵則**：`<IronRules>`（Step 0 解析出的鐵則路徑；掌握語言规范、命名慣例與專案自動化測試指令）。
2. **架構藍圖**：讀 `<ArchDir>README.md`，再依索引讀相關模組藍圖；檔案不存在就略過，並在對話中提一句「本專案沒有藍圖索引，已直接檢視程式碼」。（掌握現有目錄結構與模組邊界，避免重複造輪子或放錯目錄）。
3. **本次被指派的子單規格**：`<對應 Spec 路徑>`（交接檔或工頭 prompt 指定的路徑，不得自行以 `specs/` 推導；確認 `Implementation Decisions`、`Testing Decisions` 中的 **Testing Seam** 與 `Out of Scope`）。

### 僅在預先約定的 Seams 寫測試（Test Only at Pre-agreed Seams）
- **Testing Seam** 是指子單 Spec 中明確指定的**公開介面測試邊界**（例如：公開 CLI 指令、HTTP Endpoint、公開模組/Service 入口函式、或自動化驗證腳本）。
- 所有自動化測試**只能透過這些預先約定的公開 Seams 驗證外部可觀測行為（Observable Behavior）**，讓內部結構保有自由重構的彈性。

- **完成條件（Completion Criterion）**：已讀取 `<IronRules>` 與本次子單 Spec，並已讀取 `<ArchDir>README.md` 或已說明本專案沒有藍圖索引，且能明確指出本子單的預定 **Testing Seam**、自動化測試執行指令與 `Out of Scope` 邊界。

---

## Step 2：遵循垂直紅綠燈循環（Vertical Slices）並嚴禁三大測試反模式

開發過程強制採用**垂直切片（Vertical Slices / Tracer Bullet）**的紅綠燈循環，每一次循環只推進一個最小可驗證行為：

```text
[Red] 寫一個針對約定 Seam 的失敗測試 ➔ [Green] 寫最小實作讓測試通過 ➔ [Refactor] 在綠燈下清潔結構 ➔ 重複下一個切片
```

### 嚴禁三大測試反模式（3 Testing Anti-patterns Prohibited）

1. **禁止 `Implementation-coupled`（綁死內部實作細節）**：
   - **反模式表現**：直接測試私有方法（Private helpers）、Mock 內部協作小函式、斷言內部暫存變數或特定呼叫順序，導致只要重構內部寫法測試就全壞。
   - **正向做法**：只對 Spec 約定的公開 **Seam** 輸入參數並斷言最終輸出或副作用狀態。
2. **禁止 `Tautological`（同義反覆的假測試）**：
   - **反模式表現**：把產品程式碼的實作邏輯或算式一字不差照抄一遍放進 `expect(...)` 中，或者斷言 Mock 自己回傳的固定假資料，寫出「永遠不會紅燈」的無效測試。
   - **正向做法**：使用獨立推導的具體輸入與明確的預期常數結果，且在寫實作前必須先親眼看到該測試失敗（Red）。
3. **禁止 `Horizontal slicing`（水平切片：先一口氣寫完所有測試才寫實作）**：
   - **反模式表現**：第一階段一口氣寫完 10 個失敗測試，第二階段才開始寫全部實作，容易在實作中途發現介面設計不良而大規模返工。
   - **正向做法**：堅持 **Vertical slicing（垂直切片）**——一次只寫 **1 個** 行為的失敗測試（Red），立刻寫最小實作讓它變綠燈（Green），通過後再寫下一個行為的測試。

- **完成條件（Completion Criterion）**：子單要求的所有必測行為（Required Behaviors）皆已透過垂直切片（Red ➔ Green ➔ Refactor）在預定 Testing Seams 完成實作，且未出現 `Implementation-coupled`、`Tautological` 或 `Horizontal slicing` 三大反模式。

---

## Step 3：3 次連續失敗熔斷機制（3-Strike Circuit Breaker）

為防止高速實作模型在遇到環境異常、規格矛盾或複雜 Bug 時陷入「改 A 壞 B、無限盲試」的死迴圈，嚴格執行 **3 次連續失敗熔斷機制**：

1. **熔斷計數規則**：
   - 在同一張子單、針對同一個測試失敗或編譯錯誤進行修復時，若**連續修改嘗試達 3 次（3 Consecutive Fix Attempts）** 仍無法讓自動化測試全數通過：
2. **觸發熔斷後的強制動作（Stop & Report）**：
   - **立刻停手**：嚴禁進行第 4 次盲目猜測修改，也嚴禁為了湊綠燈而刪除斷言、跳過測試（`skip`）或竄改測試預期值。
   - **保留現場與結構化回報**：整理以下三項資訊立即回報給派工工頭（若在 Orca 子代理環境中，透過 `orca orchestration send --type worker_done --outcome failed` 或 `escalation` 回報）：
     1. **失敗的測試指令與完整錯誤訊息**。
     2. **前 3 次嘗試過哪些修改方向及其結果**。
     3. **推測的根本原因或規格阻礙點**（供工頭判斷是否提供指引重派，或上升請人類裁決）。

- **完成條件（Completion Criterion）**：所有測試在 3 次嘗試內順利通過；或一旦連續失敗達 3 次，已立即停止盲改並帶著完整錯誤訊息與 3 次嘗試紀錄向工頭觸發熔斷回報。

---

## Step 4：全套測試驗證、Git Commit 與向工頭回報完成

當子單所有垂直切片皆開發完畢後，執行收尾驗證：

1. **執行專案自動化測試**：
   - 執行子單 Testing Seam 與 `<IronRules>` 規定的自動化測試指令（例如 `powershell -NoProfile -File ./tests/validate-skills.ps1`），確認 **0 失敗（Exit Code `0`）**。
2. **檢查變更範圍（Scope Check）**：
   - 執行 `git status` 與 `git diff`，確認沒有修改到 `Out of Scope` 的檔案，也沒有誤改藍圖（`<ArchDir>`）。
3. **執行 Git Commit**：
   - 依據專案設定的 Commit 語言（預設為**繁體中文**，格式如 `feat: <繁體中文簡明描述> (-a)`、`fix: <繁體中文簡明描述>`），將本子單的程式碼與測試變更 Commit 至當前任務分支，並確認 `git status --porcelain` 為空（乾淨狀態）。
4. **向工頭發送完成通知**：
   - 若為 Orca 派工的 Worker Session，執行 `orca orchestration send --type worker_done --outcome succeeded`（包含 3 句話摘要：完成了什麼、驗證結果為何、是否有剩餘事項），並立刻結束回合。

- **完成條件（Completion Criterion）**：該子單所有約定 Seams 測試與專案自動化測試全綠（Exit Code `0`），工作區變更已全數 Commit 乾淨（`git status --porcelain` 為空），且已向派工工頭送出完成回報。
