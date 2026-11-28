---
name: rb-code-review
description: 當所有子單實作與藍圖同步（rb-arch-update）完成後，由派工工頭另開獨立唯讀審核員 AI Session 時使用；或於 rb-quick 快速通道的收尾守門員階段使用。吸收 Matt Pocock code-review 與漸進式揭露（Progressive Disclosure）精神，強制唯讀（嚴禁改檔或 commit），針對 git diff <BaseBranch>...HEAD 執行三軸快篩（規格達成度 Spec / 專案鐵則與 smells.md 12 項壞味道 / 資安與致命風險 Security & Crash），產出 400 字以內「一頁式極簡審查包」，不自動退回重派，直接交由人類裁決。
---

# `rb-code-review`：獨立唯讀三軸總審核技能（階段 4c）

本技能吸收高品質代碼審查（Matt Pocock `code-review`）與漸進式揭露（`writing-great-skills` Progressive Disclosure）設計，由**獨立審核員 AI（Reviewer）**執行客觀的最終品質把關。

---

## 核心護欄：強制唯讀與「不自動退回重派」鐵律

1. **對程式碼專案強制唯讀（Strictly Read-Only on Code Repo）**：
   - 獨立審核員在整個執行過程中**嚴禁修改、新增或刪除程式碼專案（Git Worktree）內的任何檔案**，也**嚴禁執行 `git commit`、`git reset` 或任何改變程式碼工作區狀態的寫入操作**。
2. **只產出客觀報告（存至個人工作區 `審核/`），不自動退回重派（Human Decides）**：
   - 審核員**只負責產出 400 字以內的「一頁式極簡審查包」**，可寫入個人工作區的 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md` 並回傳給工頭（或由工頭收到後寫入該路徑並呈現給使用者）。
   - **嚴禁自行觸發重派或要求實作 AI 立刻重改**。因為邊界認定問題（例如某項改動究竟是 Scope Creep 還是合理的順手防呆、某個壞味道是否值得現在重構）必須由**人類架構師**看了審查包後最終拍板裁決。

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
   - 本次任務的所有正式規格：`specs/YYYY-MM-DD-<摘要>-*.md`
   - 專案鐵則：`.opencode/skills/rb-iron-rules/SKILL.md`
   - 架構藍圖：`doc/arch/README.md`
   - **漸進式揭露壞味道基線（Context Pointer）**：讀取本技能同目錄下的 [`smells.md`](smells.md)，載入 **Fowler 12 項程式碼壞味道基線** 與兩大審核鐵律（1. 專案鐵則優先 `The repo overrides`；2. 壞味道屬於判斷建議 `Judgement call`）。

- **完成條件（Completion Criterion）**：已執行 `git diff <BaseBranch>...HEAD` 與 `git log <BaseBranch>..HEAD --oneline` 取得完整變更內容，且已讀取 `specs/`、`rb-iron-rules`、`doc/arch/README.md` 與同目錄的 [`smells.md`](smells.md)。

---

## Step 2：執行三軸快篩（3-Axis Triage Check）

針對 `git diff <BaseBranch>...HEAD` 的實際變更內容，依序執行以下三個維度的快篩：

### 軸 1：規格達成度（Spec Axis）
核對 `specs/YYYY-MM-DD-<摘要>-*.md` 的每一項要求：
- **有無漏做（Missing Requirements）**：`Implementation Decisions` 與 `Testing Decisions` 列出的必測行為是否皆已實作並有對應的 Seam 測試覆蓋？
- **有無做錯（Incorrect Behavior）**：實作邏輯、指令參數或邊界處理是否與 Spec 規定相悖？
- **有無超出規格範圍（Scope Creep）**：是否夾帶了屬於 `Out of Scope` 或未經要求的額外功能変更？（若有，客觀標出檔案與行號供人類裁決）。

### 軸 2：專案鐵則與壞味道（Iron Rules & Smells Axis）
核對 `.opencode/skills/rb-iron-rules/SKILL.md`、`doc/arch/` 與 [`smells.md`](smells.md)：
- **專案鐵則與藍圖同步**：是否違反專案鐵則（如硬編碼個人路徑、漏寫 Completion Criterion、未通過自動化測試）？`doc/arch/` 藍圖是否已與新結構同步？
- **Fowler 12 項壞味道掃描**：依據 [`smells.md`](smells.md) 檢查本次新增/修改的程式碼是否存在明顯壞味道（如 `Duplicated Code`、`Feature Envy`、`Shotgun Surgery`、`Primitive Obsession`、`Speculative Generality` 等），並遵守「專案鐵則優先」與「判斷建議」原則。

### 軸 3：資安與致命風險（Security & Crash Axis）
針對生產環境安全性與穩定度進行高優先級掃描：
- **機密外洩（Hardcoded Secrets）**：是否寫死了 API Key、Token、密碼或個人敏感路徑？
- **權限與注入風險（Auth & Injection / XSS）**：是否有未驗證權限的入口、Command Injection、SQL Injection、Path Traversal 或 XSS 漏洞？
- **致命崩潰與資源洩漏（Crash & Leak）**：是否有明顯的 Null / Undefined Crash、未處理的例外、死迴圈風險或檔案/連線資源未釋放？

- **完成條件（Completion Criterion）**：已完成軸 1（規格達成度）、軸 2（專案鐵則與 `smells.md` 12 項壞味道）、軸 3（資安與致命風險）的三軸交叉檢核，且全程未修改任何專案檔案。

---

## Step 3：產出 400 字以內「一頁式極簡審查包」並交還（不自動觸發重派）

將三軸快篩結果濃縮為 **400 字以內** 的「一頁式極簡審查包」（讓使用者能在 15 秒內掃描完畢並做出決策），格式如下：

```markdown
## 📋 一頁式極簡審查包（`rb-code-review`）

- **比較基準**：`<BaseBranch>...HEAD`（共 N 個 Commits，測試狀態：全綠通過 / 異常）
- **總評建議燈號**：🟢 綠燈（建議直接合併） / 🟡 黃燈（有非阻斷建議，由人類裁決是否微調） / 🔴 紅燈（發現明確缺失或風險，建議人類確認後指示修正）

### 1. 規格達成度（Spec Axis）
- [簡述是否100%符合 specs/、有無漏做或疑似 Scope Creep 之檔案位置]

### 2. 專案鐵則與壞味道（Iron Rules & Smells Axis）
- [簡述鐵則與 doc/arch/ 同步狀態；若有 Fowler 壞味道，標註檔案與 smells.md 對應名稱，無則寫「無顯著壞味道」]

### 3. 資安與致命風險（Security & Crash Axis）
- [簡述有無寫死機密、未驗權限、Injection/XSS 或 Crash 風險，無則寫「無資安與崩潰風險」]

### 💡 供人類裁決之建議事項（Human Decision Items）
- [最多列 1~3 點最關鍵的具體檔案/位置建議；若全綠則寫「無，可隨時下達『合併回主分支』口令」]
```

### 回報與收尾動作
- **審查包落地存檔（個人工作區 `審核/`）**：
  - 將上述 **400 字以內的一頁式極簡審查包** 寫入個人工作區的 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`（不會影響程式碼專案的 `git status`）。
- 若當前為工頭透過 `orca orchestration worker-start` 啟動的獨立審核員 Worker Session：
  - 將審查包寫入 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md` 並同時在 `orca orchestration send --type worker_done --outcome succeeded` 的訊息內回傳給派工工頭，由工頭確認該審查包已存於 `審核/`、貼在對話窗並將看板設為 `in-review --unread` 交由人類裁決（**不自動退回重派**）。

- **完成條件（Completion Criterion）**：已產出 **400 字以內**、包含三軸快篩結果與總評燈號的「一頁式極簡審查包」並存於 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`，確認程式碼專案工作區零檔案被審核員修改（`git status --porcelain` 為空），並已將審查包回傳交由人類最終裁決（未自動觸發重派）。
