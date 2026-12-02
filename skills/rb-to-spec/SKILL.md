---
name: rb-to-spec
description: 當需求草稿與邊界拷問皆已全數確認（0 待回答）、進入標準開發通道階段 3 時使用。自動判定並記錄「來源基準分支 (Base Branch)」，依垂直切片（Tracer-bullet vertical slices）與 Testing Seams 向使用者提案 Flash 友善拆單（-a, -b, -c），確認後產出團隊 Repo 正式規格（`<SpecDir>`）與個人工作區 待派工/ 交接檔，最後將草稿與拷問檔自動歸檔至 結束/。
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

# `rb-to-spec`：公私分流、基準分支記錄與 Flash 友善拆單技能（階段 3）

本技能吸收高品質規格轉換（`to-spec`）與公開介面測試邊界（`tdd` Seams）精神，負責將個人工作區已定案的「草稿 + 拷問」提煉為乾淨、無私人問答雜訊的正式實作規格（`<SpecDir>`），並針對平價高速實作模型（如 `deepseek-v4.1-flash`）進行垂直切片拆單（`-a`、`-b`、`-c`），同時在個人工作區 `待派工/` 記錄精確的「來源基準分支（Base Branch）」與相依順序，最後自動完成草稿與拷問檔歸檔。

---

## Step 1：驗證前置狀態與決定「來源基準分支（Base Branch）」

1. **驗證前置文件皆已收斂**：
   - 讀取 `<WorkspaceRoot>/<ProjectName>_Doc/草稿/YYYY-MM-DD-<摘要>.md`，確認狀態為 `✅ 草稿已確認`。
   - 讀取 `<WorkspaceRoot>/<ProjectName>_Doc/拷問/YYYY-MM-DD-<摘要>.md`，確認 `❓ 待回答 (0)` 且 `🔄 需追問 (0)`。
2. **決定來源基準分支（Base Branch / `<BaseBranch>`）**：
   為支援擁有 `master`、`rel/2.0/master`、`develop` 等多個長期分支的專案，避免後續派工開錯分支或合併時合錯目標，依以下優先順序判定 `<BaseBranch>`：
   - **優先權 1（使用者明確指定）**：若使用者在對話、草稿或拷問中有特別指定要基於哪個分支開發，一律以**使用者指定分支**為準。
   - **優先權 2（自動偵測當前討論基地所在分支）**：若使用者未特別交代，在當前討論基地 Worktree 執行：
     ```bash
     git branch --show-current
     ```
     以輸出的**當前討論基地所在分支**作為 `<BaseBranch>`。
   - **優先權 3（Fallback 預設值）**：僅當上述指令無法取得有效分支（例如處於 detached HEAD 且未指定）時，才 Fallback 至 Step 0 解析出的 `<DefaultBaseBranch>`（全域設定 `default_base_branch`，如 `master`），不再讀取 `<ProjectName>_Doc/README.md`。

- **完成條件（Completion Criterion）**：已確認草稿與拷問皆無未決問題，並已依規則判定出明確的 `來源基準分支 (Base Branch)`。

---

## Step 2：規劃 Flash 友善垂直拆單（`-a`, `-b`...）與 Testing Seams 並向使用者確認

在寫入任何 `<SpecDir>` 或 `待派工/` 檔案前，**必須先完成拆單與 Seams 提案並取得使用者點頭確認**：

1. **垂直切片拆單原則（Tracer-Bullet Vertical Slices for Flash Models）**：
   - 針對 `deepseek-v4.1-flash` 等高速實作模型的特性，避免產出包山包海的單一巨型規格（Monolithic Spec）。
   - 將大型功能依**垂直切片（端到端可獨立驗證的功能切面）**拆分為 `-a`、`-b`、`-c` 多張子單（若本身就是單純的小功能，可維持單一 `-a` 子單）。
   - **每張子單的黃金準則**：修改檔案範圍集中、具備獨立的驗收測試、完成後即可獨立通過專案自動化測試並 Commit，嚴禁按「水平分層（例如 -a 只寫全部介面卻無實作、-b 只寫全部測試）」拆單。
2. **規劃每張子單的公開測試邊界（Testing Seams）**：
   - 為每張子單預先指定最少且最高層級的**公開介面測試邊界（Testing Seams）**（例如某個 CLI 指令、API Endpoint、公開 Service 方法或驗證腳本），作為後續 `rb-tdd` 實作 AI 唯一允許撰寫測試的錨點，防止實作 AI 測試內部私有細節。
3. **向使用者展示拆單提案（寫檔前確認關卡）**：
   向使用者清晰列出以下摘要並等待確認：
   - **來源基準分支 (`Base Branch`)**：`<BaseBranch>`
   - **分支類型**：`feat`／`fix`／`refactor`／`doc`……（整個任務一個值，供 `rb-implement` 套 `branch_pattern` 組任務分支名稱）
   - **子單清單與相依順序（Blocked by）**：
     - `YYYY-MM-DD-<摘要>-a`：子單定位、預計修改範圍、**Testing Seam**、相依性（無，可立即開始）
     - `YYYY-MM-DD-<摘要>-b`：子單定位、預計修改範圍、**Testing Seam**、相依性（需等待 `-a` 完成）
   - **是否需要同步產出 ADR（`<ArchDir>adr/NNNN-<標題>.md`）**：若有重大且難逆轉的架構取捨則一併列出；`<ArchMaintain>` 為 `false` 時不列此項。

- **完成條件（Completion Criterion）**：已向使用者展示「來源基準分支 + 分支類型 + 垂直子單清單（`-a`, `-b`...）+ 各單 Testing Seams + 相依順序」，並取得使用者明確同意。

---

## Step 3：公私分流產出三類文件（`<SpecDir>`、`待派工/`、選配 `ADR`）

使用者確認拆單清單後，依序產出以下檔案：

### 1. 團隊程式碼專案正式規格：`<SpecDir>/YYYY-MM-DD-<摘要>-<子單代號>.md`
每一張子單在程式碼專案的 `<SpecDir>` 底下建立對應的 Markdown 檔案（例如 `<SpecDir>/YYYY-MM-DD-<摘要>-a.md`、`<SpecDir>/YYYY-MM-DD-<摘要>-b.md`）。`<SpecDir>` 只代表規格根目錄：若 `extend` 規則規定子資料夾（例如 `doc/specs/<層級>/`），就照規則放到對應子資料夾，否則直接放在 `<SpecDir>` 根目錄。

- **內容淨化與抗腐敗規範**：
  - **公私分流**：只寫最終定案的規格與決策，**嚴禁將個人工作區的 QA 問答過程、糾結歷史或私人筆記搬進 `<SpecDir>`**。
  - **不寫易過期的行號與碎程式碼**：除非是關鍵的公開型別定義（Type Signatures）、狀態機或設定檔契約，否則不要貼大段實作程式碼或寫死「第 42 行」，避免前一張子單修改後導致後一張子單行號失效。
- **必填六大章節結構**：
  1. `## Problem Statement`：本子單要解決的核心問題與痛點。
  2. `## Solution`：本子單的解決方案總覽。
  3. `## User Stories`：`As a ..., I want ..., so that ...` 使用者故事清單。
  4. `## Implementation Decisions`：具體架構、模組職責、介面契約、檔案路徑與邊界行為決策。
  5. `## Testing Decisions`：明確列出本子單預先約定的 **Testing Seam**（驗證指令或公開測試入口）與必測行為（Required Behaviors）。
  6. `## Out of Scope`：本子單明確不做、或屬於其他子單（如 `-b`、`-c`）的項目。

### 2. 個人工作區待派工交接檔：`<WorkspaceRoot>/<ProjectName>_Doc/待派工/YYYY-MM-DD-<摘要>-<子單代號>.md`
在個人工作區 `待派工/` 目錄下，為每一張 Spec **一對一**建立對應的派工交接檔（供階段 4 工頭 `rb-implement` 讀取調度）。

每份交接檔**必填以下五大欄位**：

```markdown
# 派工交接單：YYYY-MM-DD-<摘要>-a

- **對應 Spec 路徑**：`<SpecDir>/YYYY-MM-DD-<摘要>-a.md`（相對於 repo 根目錄的完整路徑，含子資料夾；此欄位是下游技能定位規格的唯一來源）
- **來源基準分支 (Base Branch)**：`<BaseBranch>`
- **分支類型**：`feat`（同一任務的各子單填同一個值）
- **與其他子單的先後相依性**：無（第一張子單，可立即派工） / 需等待 `YYYY-MM-DD-<摘要>-a` 完成後執行

---

## 任務重點摘要

1. ...
2. ...

## 驗收條件（Completion Criteria）

- [ ] 完成 `對應 Spec 路徑` 所列規格的所有實作要求
- [ ] 約定之 Testing Seam 與專案自動化測試（`<TestCommand>`）全數通過（Exit Code 0）
- [ ] 所有變更已在任務 Worktree 分支 Commit 乾淨（`git status --porcelain` 為空）
```

### 3. 架構決策紀錄（選配）：`<ArchDir>adr/NNNN-<決策標題>.md`
- 若本次拷問中有拍板「重大且難逆轉的技術選型或架構取捨」，在 `<ArchDir>adr/` 下建立編號遞增的 ADR 文件（包含 `Status`、`Context`、`Decision`、`Consequences`）。若屬一般功能開發則略過。
- `<ArchMaintain>` 為 `false` 時略過，不寫 ADR。

- **完成條件（Completion Criterion）**：所有子單的 `<SpecDir>` 規格檔與一對一對應的 `<WorkspaceRoot>/<ProjectName>_Doc/待派工/YYYY-MM-DD-<摘要>-*.md` 皆已寫入磁碟，且每份交接檔皆正確填寫 `對應 Spec 路徑`（相對於 repo 根目錄的完整路徑）、`來源基準分支 (Base Branch)`、`分支類型`、`任務重點與驗收條件` 與 `先後相依性`。

---

## Step 4：自動歸檔已完成的草稿與拷問檔至 `結束/`

當正式 Spec 與待派工交接檔皆確認寫入成功後，立即清理個人工作區第一層，將已完成階段任務的思考文件歸檔：

1. 將 `<WorkspaceRoot>/<ProjectName>_Doc/草稿/YYYY-MM-DD-<摘要>.md` 移動至 `<WorkspaceRoot>/<ProjectName>_Doc/草稿/結束/YYYY-MM-DD-<摘要>.md`。
2. 將 `<WorkspaceRoot>/<ProjectName>_Doc/拷問/YYYY-MM-DD-<摘要>.md` 移動至 `<WorkspaceRoot>/<ProjectName>_Doc/拷問/結束/YYYY-MM-DD-<摘要>.md`。
3. 向使用者回報產出的 `<SpecDir>` 清單、`待派工/` 交接檔清單、已歸檔路徑，並提示使用者：「**正式規格與派工交接檔已就緒！您隨時可下達口令『派工』啟動 `rb-implement` 多代理開發流程。**」

- **完成條件（Completion Criterion）**：原 `草稿/YYYY-MM-DD-<摘要>.md` 與 `拷問/YYYY-MM-DD-<摘要>.md` 皆已移入各自的 `結束/` 子目錄（第一層不再殘留該草稿與拷問檔），並已向使用者輸出完整產出清單與「派工」口令提示。
