---
name: rb-iron-rules
description: <ProjectName> 專案開發鐵則、命名與架構規範、禁止事項與自動化測試指令。修改本專案程式碼前必讀。
---

# `<ProjectName>` 專案鐵則（Iron Rules）

本文件定義 `<ProjectName>` 的最高開發規範（四大支柱之一：**【怎麼寫】**）。所有參與本專案的 AI Agent 必須優先遵守本鐵則；當通用程式碼壞味道建議與本專案鐵則衝突時，**以本專案鐵則為最高準則（The repo overrides）**。

---

## 一、語言與程式碼風格規範

1. **溝通與文件語言**：所有文件、註解、Spec 與討論一律使用**繁體中文**。
2. **Worktree 命名與 Git Commit 訊息語言（`<GitNamingLanguage>`，預設：繁體中文）**：
   - 依據 `<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml` 的 `git_naming_language`（預設為**繁體中文**），建立 Orca Worktree（`orca worktree create --name <任務名稱>`）與撰寫 Git Commit 訊息時，優先使用指定的語言。
   - **繁體中文 Commit 格式規範**：`<type>: <繁體中文簡明描述>`（例如：`feat: 實作快速通道與收尾技能`、`doc: 新增架構設計規格檔`、`fix: 修正路徑驗證問題`）。
3. **既有慣例優先**：修改或新增程式碼時，保持與周圍程式碼一致的目錄結構、命名風格（Naming Convention）、錯誤處理與型別定義。
4. **保護既有變更**：遇到不熟悉的檔案或未提交變更，先查明脈絡，禁止未經確認直接刪除或覆寫。

---

## 二、架構與測試邊界（Testing Seams）鐵律

1. **僅在約定 Seams 撰寫測試**：遵循 `rb-tdd` 規範，針對公開介面與 Spec 約定的 Testing Seams 進行垂直切片（Red ➔ Green）測試驅動開發。
2. **禁止三大測試反模式**：
   - 不寫綁死內部私有實作的測試（Implementation-coupled）
   - 不寫同義反覆、永遠不會失敗的假測試（Tautological）
   - 不採用先寫完所有測試才寫程式的水平切片（Horizontal slicing）
3. **安全與機密保護**：禁止在程式碼或設定檔中硬編碼任何 API Key、密碼、Token 或個人敏感路徑。

---

## 三、專案自動化檢查與測試指令

在完成任何子單（`rb-tdd`）、快速通道微調（`rb-quick`）或合併解衝突（`rb-merge`）前，必須執行以下自動化測試指令：

```bash
<TestCommand>
```

- **完成條件（Completion Criterion）**：上述自動化測試與型別/語法檢查指令執行結果必須全數通過（Exit Code `0`），且工作區變更已依規範完成 Git Commit。
