---
name: rb-draft
description: 當開發者提出新需求、新功能想法或需要整理架構草案時使用（標準開發通道階段 1）。在個人工作區 <WorkspaceRoot>/<ProjectName>_Doc/草稿/YYYY-MM-DD-<摘要>.md 產出包含「⚡ 30 秒心智圖」與 Mermaid 流程圖的需求草稿，並於硬性確認關卡（Draft Approval Gate）等待使用者拍板後才可轉入 rb-grill 或 rb-quick。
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

# `rb-draft`：需求草稿與架構心智圖技能（階段 1）

本技能負責將使用者口述或初步文件轉化為結構清晰的需求草稿，強制先在個人工作區建立包含「⚡ 30 秒心智圖」與 Mermaid 視覺化流程的草稿文件，並透過硬性確認關卡（Draft Approval Gate）防止 AI 在需求未定案前擅自跳入拷問或直接寫程式碼。

---

## Step 1：讀取個人工作區規範與專案架構藍圖

1. **定位主專案名稱 (`<ProjectName>`)**：
   - 執行 `git worktree list`，取**第一行（Main Worktree / 主 Repo）**資料夾名稱作為 `<ProjectName>`（非 Git 專案則為 `_Global`）。
2. **讀取前置背景文件**：
   - 讀取個人工作區規範：`<WorkspaceRoot>/<ProjectName>_Doc/README.md`（由 redbean-flow 的 hook／plugin 自動載入，context 已有其內容就不重讀；context 沒有才讀）
   - 讀取專案架構藍圖：讀 `<ArchDir>README.md`，再依索引讀相關模組藍圖；檔案不存在就略過，並在對話中提一句「本專案沒有藍圖索引，已直接檢視程式碼」。
   - 讀取專案開發鐵則：`<IronRules>`
3. **快速盤點現有程式碼結構**：
   - 針對使用者提及的功能範圍，以唯讀方式快速檢視相關模組與目錄，確保草稿方向符合現有架構事實。

- **完成條件（Completion Criterion）**：已確認 `<ProjectName>`，且 context 已有 `<WorkspaceRoot>/<ProjectName>_Doc/README.md` 內容（沒有時才手動讀取），並已讀取 `<ArchDir>README.md` 或已說明本專案沒有藍圖索引，掌握本次需求涉及的核心模組。

---

## Step 2：撰寫需求草稿（強制包含「⚡ 30 秒心智圖」與 Mermaid 圖表）

將整理後的需求草稿寫入個人工作區：`<WorkspaceRoot>/<ProjectName>_Doc/草稿/YYYY-MM-DD-<摘要>.md`（嚴禁寫入團隊程式碼 Repo 內）。

草稿內容必須遵循以下標準結構與格式規範：

1. **文件標頭與狀態欄位**：
   - 標註草稿日期、需求名稱，以及當前草稿狀態（初始為 `📝 草稿討論中`，待使用者拍板後更新為 `✅ 草稿已確認`）。
2. **⚡ 30 秒心智圖（必填開頭區塊）**：
   - 開頭第一個區塊固定為 `## ⚡ 30 秒心智圖`。
   - 用精煉條列在 30 秒內讓讀者看懂：
     - **核心目標（Why & What）**：一句話說明要解決什麼問題、達成什麼效果。
     - **架構與模組影響範圍（Where）**：列出預計新增或修改的模組、介面或資料層。
     - **關鍵設計取捨（Key Decisions）**：本次方案的核心策略與不做的邊界。
3. **Mermaid 流程圖 / 狀態圖（涉及流程或互動時必填）**：
   - 凡涉及狀態流轉、資料流向、跨模組呼叫或使用者操作步驟，必須使用 ```` ```mermaid ```` 繪製視覺化圖表（如 `flowchart TD`、`sequenceDiagram` 或 `stateDiagram-v2`）。
4. **需求細節與待確認事項燈號**：
   - 條列功能細節與預期行為。
   - 若草稿階段已有初步待使用者選擇的方向，統一使用狀態燈號標示：
     - `❓ 待回答`：尚待使用者決定的大方向。
     - `✅ 已確認`：已在草稿討論中拍板的方向。

### 草稿範本結構

```markdown
# 需求草稿：<需求標題>

- **建立日期**：YYYY-MM-DD
- **草稿狀態**：📝 草稿討論中

---

## ⚡ 30 秒心智圖

- **核心目標**：...
- **架構影響範圍**：...
- **關鍵設計原則**：...

---

## 視覺化流程圖

```mermaid
flowchart TD
    A[起點] --> B[核心處理]
    B --> C[預期結果]
```

---

## 功能需求與設計重點

1. ...
2. ...

## 初步方向確認（選填）

- ✅ 已確認：...
- ❓ 待回答：...
```

- **完成條件（Completion Criterion）**：`<WorkspaceRoot>/<ProjectName>_Doc/草稿/YYYY-MM-DD-<摘要>.md` 已寫入磁碟，檔案開頭具備 `## ⚡ 30 秒心智圖`，且流程/狀態互動已附上 `mermaid` 圖表。

---

## Step 3：硬性確認關卡（Draft Approval Gate）

草稿寫入完成後，向使用者展示草稿路徑與核心重點，並停在**硬性確認關卡（Draft Approval Gate）**等待使用者明確指令。

1. **護欄規則**：
   - 在使用者明確說出通關口令前，**停留在草稿修訂階段**，依使用者回饋更新草稿文件。
   - 未獲明確拍板前，**不得自動建立拷問檔（`rb-grill`）、不得產出正式 Spec（`rb-to-spec`），亦不得直接修改專案程式碼**。
2. **向使用者提示兩條後續通道口令**：
   - **路線 A（標準深度通道）**：「**草稿確認，進入拷問**」
     - 動作：將草稿檔案內的狀態更新為 `✅ 草稿已確認`，接著載入並執行 `rb-grill` 技能。
   - **路線 B（快速微調通道）**：「**草稿確認，走快速通道**」
     - 動作：將草稿檔案內的狀態更新為 `✅ 草稿已確認`，接著載入並執行 `rb-quick` 技能（入口 A：草稿直通車）。

- **完成條件（Completion Criterion）**：已向使用者呈現草稿摘要與兩條通關口令；待收到使用者明確拍板口令後，已將草稿狀態更新為 `✅ 草稿已確認` 並轉入對應技能（`rb-grill` 或 `rb-quick`）。
