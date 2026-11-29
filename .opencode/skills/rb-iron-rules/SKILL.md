---
name: rb-iron-rules
description: redbean-flow 專案自身的開發鐵則、技能撰寫規範、範本佔位符限制與自動化測試指令。修改本專案任何檔案前必讀。
---

# `redbean-flow` 專案鐵則（Iron Rules）

本文件定義 `redbean-flow` 儲存庫的最高開發規範。所有在本專案工作的 AI Agent（架構師、派工工頭、實作工程師、獨立審核員）皆須嚴格遵守。

---

## 一、語言與排版規範

1. **全面使用繁體中文**：所有 Markdown 文件、技能說明、範本與腳本註解一律使用**繁體中文**撰寫，語氣白話簡潔。
2. **Worktree 與 Git Commit 訊息語言（繁體中文）**：
   - 建立任務 Worktree（`orca worktree create --name <任務名稱>`）與撰写 Git Commit 訊息時，預設使用**繁體中文**（例如 `feat: 建立專案四大支柱與初始化技能 (-a)`、`doc: 新增架構設計規格檔`、`doc: 同步更新 doc/arch 架構藍圖`）。
   - 為避免 Git 在終端機將中文檔名或分支顯示為八進位轉義碼（`\346\236...`），建議啟用 `git config core.quotepath false`。
3. **UTF-8 編碼安全**：所有檔案一律以 UTF-8 儲存；PowerShell 測試腳本處理中文路徑或關鍵字時，確保在 Windows PowerShell 5.1 與 PowerShell 7 (`pwsh`) 下皆能正確解析執行。

---

## 二、`SKILL.md` 技能撰寫規範（遵循 `writing-great-skills` 原則）

1. **合法 YAML Frontmatter**：
   - 每一支技能的 `SKILL.md` 開頭第一行必須是 `---` 包夾的 YAML frontmatter，且必填 `name` 與 `description` 欄位。
   - `description` 清楚說明**觸發條件（When to use）**與**核心職責**。
2. **每個步驟具備可檢查的完成條件（Completion Criterion）**：
   - 技能中的每個主要步驟（Step）結尾必須標明 **`完成條件（Completion Criterion）`**：定義一個具體、可觀測的檢查點，確認達標後才可進入下一步，防止 AI 提早收工（Premature Completion）。
3. **精簡無廢話（No-op Pruning）與正向指令**：
   - 刪除模型本來就會做的空泛廢話，保留具體的架構決策、命令格式與邊界護欄。
   - 優先使用明確的正向行動指令取代模糊的禁止句；需要載入長篇參考清單（如 Fowler 12 項壞味道基線）時，採用漸進式揭露（Progressive Disclosure）拆至同目錄附檔（如 `smells.md`）。

---

## 三、`templates/` 標準範本佔位符鐵律

1. **禁止硬編碼特定個人電腦路徑**：
   - `templates/` 目錄內的所有檔案，必須保持跨機器通用性，**不可出現任何特定使用者的個人路徑**（例如不可出現特定使用者帳號路徑或個人特定磁碟路徑）。
2. **標準佔位符清單**：
   - `<WorkspaceRoot>`：個人工作站根目錄（例如使用者設定的 MyWorkspace 路徑）
   - `<ProjectName>`：透過 `git worktree list` 第一行取得的主 Repo 資料夾名稱
   - `<MainRepoPath>`：主 Repo 絕對路徑
   - `<BaseBranch>`：來源基準分支（如 `master` 或 `rel/2.0/master`）
   - `<TaskBranch>`：任務分支名稱
   - `<NewWorktreePath>` / `<TargetWorktreePath>`：任務 Worktree 路徑

---

## 四、自動化測試與收尾驗證（Completion Criterion）

任何修改完成並準備 Commit 前，必須在專案根目錄執行以下自動化驗證指令：

```powershell
powershell -NoProfile -File ./tests/validate-skills.ps1
```
（若環境安裝了 PowerShell 7，亦可執行 `pwsh -NoProfile -File ./tests/validate-skills.ps1`）

- **完成條件（Completion Criterion）**：上述驗證腳本執行結果必須為 **0 失敗（Exit Code `0`）**，且 `git status --porcelain` 在 Commit 後保持乾淨。
