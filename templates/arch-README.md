# `<ProjectName>` 架構藍圖（Architecture Blueprint）

> 本文件為 `<ProjectName>` 的系統架構總覽與模組快查表（四大支柱之二：**【目前怎樣】**）。
> 當功能開發新增、刪除或修改了模組職責、公開介面、資料表或目錄結構時，請透過 `rb-arch-update` 同步更新本文件。

---

## 一、系統概觀與技術棧

- **專案名稱**：`<ProjectName>`
- **核心技術棧**：`<TechStack>`（例如：TypeScript / React / Node.js / .NET / Python 等）
- **主要進入點**：`<EntryPoints>`
- **自動化測試指令**：`<TestCommand>`（詳見 `.opencode/skills/rb-iron-rules/SKILL.md`）

---

## 二、目錄結構與模組職責快查表

| 目錄 / 模組路徑 | 核心職責說明 | 公開介面 / 關鍵檔案 |
| :--- | :--- | :--- |
| `src/` | 核心業務邏輯與應用程式碼 | 依專案實際結構填寫 |
| `tests/` | 自動化測試與整合測試 | 依專案實際結構填寫 |
| `specs/` | `redbean-flow` 正式實作規格 (`YYYY-MM-DD-<摘要>-a.md`) | 各次任務之目標與 Testing Seams |
| `doc/arch/` | 系統架構藍圖與子模組文件 | `README.md`、`adr/` |
| `.opencode/skills/rb-iron-rules/` | 專案開發鐵則與自動化測試指令 | `SKILL.md` |

---

## 三、核心資料流與關鍵邊界（Seams）

- **外部依賴與邊界**：記錄資料庫、第三方 API、認證授權機制與核心模組間的呼叫邊界。
- **架構決策紀錄（ADR）**：重大的技術取捨請存放於 `doc/arch/adr/NNNN-<決策標題>.md`，並於下方列表索引：
  - *(尚無 ADR 紀錄)*
