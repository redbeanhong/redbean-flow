# Spec (-b)：redbean-flow 前期思考與拆單技能（`rb-draft`、`rb-grill`、`rb-to-spec`）

- **規格編號**：`2026-11-28-redbean-flow架構設計-b`
- **子單定位**：實作標準開發通道的前三階段技能——需求草稿（`rb-draft`）、批次多輪邊界拷問（`rb-grill`）、公私文件分流與 Flash 友善拆單（`rb-to-spec`）。

---

## Problem Statement

在使用 AI 開發複雜功能時，若沒有明確的前期思考與規格轉換關卡：
1. AI 容易在需求未確認前就擅自進入拷問或直接寫程式碼。
2. 單題零碎問答耗時，或者邊界條件未釐清就開工；且私人思考過程若直接寫進團隊 Repo 會造成雜訊外洩。
3. 產出的單一大規格（Monolithic Spec）交給平價高速模型（如 `deepseek-v4.1-flash`）時，常因範圍過大而失焦，且缺少「來源基準分支（Base Branch）」紀錄導致多長期分支專案在派工與合併時合錯分支。

## Solution

建立 `skills/rb-draft/SKILL.md`、`skills/rb-grill/SKILL.md` 與 `skills/rb-to-spec/SKILL.md` 三支技能，將「個人工作區思考（草稿 + 拷問）」與「團隊 Repo 正式規格（`specs/` + `待派工/` 交接檔）」徹底分流，並內建硬性確認關卡（Approval Gates）、視覺化大綱燈號與基準分支自動記錄機制。

## User Stories

1. As a product builder, I want `rb-draft` to start every draft with a "⚡ 30 秒心智圖" and a Mermaid diagram (when flows/states are involved) in `<WorkspaceRoot>/<ProjectName>_Doc/草稿/YYYY-MM-DD-<摘要>.md`, and wait at a hard Draft Approval Gate before moving to `rb-grill` or `rb-quick`.
2. As a product builder, I want `rb-grill` to generate a batch round of edge-case questions with codebase-backed AI recommendations in `<WorkspaceRoot>/<ProjectName>_Doc/拷問/YYYY-MM-DD-<摘要>.md`, putting status icons (`❓`, `✅`, `🔄`, `⏭️`) directly before `Q1.` so my outline sidebar shows progress at a glance.
3. As a developer working with multiple long-lived branches (e.g. `master`, `rel/2.0/master`), I want `rb-to-spec` to record the current discussion worktree's branch (or my explicitly specified branch) as the `來源基準分支 (Base Branch)` in each handoff file under `待派工/`.
4. As a developer optimizing for `deepseek-v4.1-flash`, I want `rb-to-spec` to split large features into vertical tracer-bullet sub-specs (`-a`, `-b`, `-c`) with pre-agreed testing Seams, confirm the split list with me first, and automatically archive the finished draft and grill files into `結束/`.

## Implementation Decisions

### 1. `skills/rb-draft/SKILL.md` 核心規範
- **輸入**：使用者需求口述或文件 + 個人工作區 `README.md` + 專案 `doc/arch/` 藍圖。
- **輸出位置**：`<WorkspaceRoot>/<ProjectName>_Doc/草稿/YYYY-MM-DD-<摘要>.md`。
- **格式強制要求**：
  1. 開頭必有 **「⚡ 30 秒心智圖」**（條列核心目標與架構影響）。
  2. 涉及狀態流轉、資料流或多模組互動時，必畫 **Mermaid 流程圖（` ```mermaid `）**。
  3. 若草稿中有待確認事項，使用統一燈號（`❓ 待回答` / `✅ 已確認`）。
- **硬性關卡（Draft Approval Gate）**：
  - 完成草稿後，明確詢問使用者並等待拍板，未獲明確指令前不得跳入拷問或實作：
    - 使用者說「**草稿確認，進入拷問**」➔ 將草稿狀態標為 `✅ 草稿已確認`，轉入 `rb-grill`。
    - 使用者說「**草稿確認，走快速通道**」➔ 將草稿狀態標為 `✅ 草稿已確認`，轉入 `rb-quick`。
- **Step 完成條件（Completion Criterion）**：每個步驟皆定義可檢查的完成條件。

### 2. `skills/rb-grill/SKILL.md` 核心規範
- **輸入**：已確認的 `草稿/YYYY-MM-DD-<摘要>.md` + `doc/arch/` 藍圖 + 實際程式碼（以程式碼為唯一事實準則 Single Source of Truth）。
- **輸出位置**：`<WorkspaceRoot>/<ProjectName>_Doc/拷問/YYYY-MM-DD-<摘要>.md`。
- **批次多輪問答與視覺化燈號規範**：
  1. **第一輪完整出題（Round 1）**：一次盤點所有未釐清的邊界條件、架構衝突、資料流、權限與錯誤處理，每題附上 AI 查證程式碼後的**推薦方案（💡 AI 推薦方案）**。
  2. **大綱燈號格式**：檔案開頭具備 `狀態圖例與進度：✅ 已確認 (X) ｜ ❓ 待回答 (Y) ｜ 🔄 需追問 (Z) ｜ ⏭️ 略過 (W)`；題目統一寫為 `### ❓ Q1. <問題標題>`（狀態 Icon 直接放在 `Q1.` 前方，方便編輯器 Outline 一眼辨識）。
  3. **多輪延伸追問（Round 2, 3...）**：使用者批次回覆後，將已定案題目更新為 `✅` 並填入「使用者拍板」；若衍生新問題，於檔案下方新增 `## 第二輪延伸拷問 (Round 2)` 繼續追問，若與原草稿有差異則同步修訂草稿。
  4. **退回機制**：若發現草稿核心假設根本錯誤，退回 `rb-draft` 修訂並重取確認。
  5. **完成條件**：當所有題目皆為 `✅` 或 `⏭️`（`❓ 待回答 (0)` 且 `🔄 需追問 (0)`）時，詢問使用者是否進入 `rb-to-spec`。

### 3. `skills/rb-to-spec/SKILL.md` 核心規範
- **輸入**：已確認的 `草稿` + 全數確認（0 待回答）的 `拷問` 紀錄。
- **步驟與規範（吸收 Matt Pocock `to-spec` 與 `tdd` Seams 原則）**：
  1. **決定來源基準分支（Base Branch）**：
     - 若使用者有特別指定分支，以**使用者指定分支**為準。
     - 若未特別交代，自動執行 `git branch --show-current` 以**當前討論基地所在的分支**為準（若無法取得才 fallback 至個人工作區 `README.md` 的預設主分支）。
  2. **Flash 友善拆單提案與 Seams 確認（寫檔前必先經過使用者點頭）**：
     - 依垂直切片（Tracer-bullet vertical slices）將大功能拆為 `-a`、`-b`、`-c` 多張子單（單一小功能可維持 `-a` 或單檔），確保每張子單修改範圍集中、可獨立通過測試。
     - 為每張子單規劃最少且最高層級的公開測試邊界（Testing Seams）。
     - 先向使用者展示「拆單清單 + 各單 Seams + 相依順序（Blocked by） + 來源基準分支」，使用者確認後才寫入檔案。
  3. **產出三類文件**：
     - **團隊 Repo 正式規格**：`specs/YYYY-MM-DD-<摘要>-a.md`（包含 `Problem Statement`、`Solution`、`User Stories`、`Implementation Decisions`、`Testing Decisions`、`Out of Scope`；不搬移私人問答過程，且除非是關鍵型別/狀態機，不寫易過期的行號或碎程式碼）。
     - **個人工作區待派工交接檔**：`<WorkspaceRoot>/<ProjectName>_Doc/待派工/YYYY-MM-DD-<摘要>-a.md`（一對一對應 Spec，必填：**對應 Spec 路徑**、**來源基準分支 Base Branch**、**任務重點與驗收條件**、**與其他子單的先後相依性**）。
     - **ADR 架構決策紀錄（選配）**：若有重大且難逆轉的技術取捨，寫入 `doc/arch/adr/NNNN-<決策標題>.md`。
  4. **自動歸檔**：將已轉為 Spec 的 `草稿/YYYY-MM-DD-<摘要>.md` 移至 `草稿/結束/`，將 `拷問/YYYY-MM-DD-<摘要>.md` 移至 `拷問/結束/`。

### 4. 更新自動化驗證腳本 `tests/validate-skills.ps1`
- 擴充 `tests/validate-skills.ps1`，加入對 `rb-draft`、`rb-grill`、`rb-to-spec` 三支技能檔案存在性、YAML frontmatter 與必要關鍵字（如 `30 秒心智圖`、`❓`、`來源基準分支`、`Completion Criterion` / `完成條件`）的驗證。

## Testing Decisions

- **Testing Seam**：執行 `powershell -NoProfile -File ./tests/validate-skills.ps1` 驗證 `rb-draft`、`rb-grill`、`rb-to-spec` 的 `SKILL.md` 結構與關鍵規範。
- **必測行為**：
  1. 三支技能的 `SKILL.md` 皆存在且 YAML frontmatter 合法。
  2. `rb-draft/SKILL.md` 包含 30 秒心智圖、Mermaid 規範與硬性確認關卡（Draft Approval Gate）。
  3. `rb-grill/SKILL.md` 包含批次多輪出題、題號前四種狀態燈號（`❓`、`✅`、`🔄`、`⏭️`）與退回機制。
  4. `rb-to-spec/SKILL.md` 包含來源基準分支（Base Branch）判定規則、Seams 預先確認、公私分流產出與 `結束/` 自動歸檔步驟。

## Out of Scope

- 階段 4 實作、TDD、藍圖同步與獨立審核技能（屬於子單 `-c`）。
- 快速通道與合併/回收技能（屬於子單 `-d`）。
