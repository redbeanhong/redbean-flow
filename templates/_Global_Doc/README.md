# 全域工作區規範與 Orca 多代理開發 SOP

> 📌 **WorkFlow Template Version**: `redbean-flow v2.0.0` (Compatible with `Orca >= 1.4.271`)
> 本檔案是 `<WorkspaceRoot>/_Global_Doc` 的全域規範，也是「非 Git 專案工作」的工作區。
> 口令的詳細步驟以各 skill 的 `SKILL.md` 為唯一來源；本檔只保留口令對照表與全域規範。各專案只在自己的 `<ProjectName>_Doc/README.md` 寫「本專案補充」。

---

## 一、全域設定（`rb-flow.yml`）

- 全域設定檔：`<WorkspaceRoot>/_Global_Doc/rb-flow.yml`（包含全部鍵，是所有專案的預設值）。
- 專案設定檔：`<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml`（只寫要覆蓋的鍵）。
- 合併順序：**專案 > 全域 > 內建預設**；`roles`、`skills` 以子鍵為單位覆蓋。
- 四大角色（架構師 Architect、派工工頭 Coordinator、實作工程師 Worker、獨立審核員 Reviewer）的 Orca 調度參數（`--agent`、`--model`）一律**見 `rb-flow.yml` 的 `roles`**，本文件不再嵌入實際模型值。
- 其餘設定（`git_naming_language`、`default_base_branch`、`vcs_mode`、`iron_rules`、`spec_dir`、`arch_maintain`、`arch_dir`、`skills`）的說明與預設值也以 `rb-flow.yml` 為準。

---

## 二、資料夾結構與生命週期管理

各專案工作區（`<WorkspaceRoot>/<ProjectName>_Doc/`）與本全域工作區（`_Global_Doc`）皆採用全中文資料夾管理（以下以專案工作區為例），每個分類皆有 `結束/` 與 `廢棄/` 子資料夾：

```text
<ProjectName>_Doc/
├── README.md        (本專案補充)
├── rb-flow.yml      (只寫要覆蓋全域的鍵)
├── 草稿/
│   ├── 結束/
│   └── 廢棄/
├── 拷問/
│   ├── 結束/
│   └── 廢棄/
├── 待派工/
│   ├── 結束/
│   └── 廢棄/
├── 審核/
│   ├── 結束/
│   └── 廢棄/
└── 備註紀錄/
    ├── 結束/
    └── 廢棄/
```

### 檔案分流與歸檔規則：
1. **草稿 (`草稿/`)**：存放初步想法、架構討論草稿（`YYYY-MM-DD-<摘要>.md`）。定案並轉為 Spec（或經 `rb-quick` 完成）後移至 `草稿/結束/`；放棄的方案移至 `草稿/廢棄/`。
2. **拷問 (`拷問/`)**：存放需求拷問（`rb-grill`）、邊界條件釐清、批次多輪 QA 問答紀錄（`YYYY-MM-DD-<摘要>.md`）。拷問完畢並產出 Spec 後移至 `拷問/結束/`；作廢移至 `拷問/廢棄/`。
3. **備註紀錄 (`備註紀錄/`)**：存放補充筆記、踩坑紀錄或參考資料。過期或結案可移至 `結束/` 或 `廢棄/`。
4. **待派工 (`待派工/`) 與實作 Spec (`<MainRepoPath>/<spec_dir>`)**：
   - 當拷問完畢執行 `rb-to-spec` 產出 Spec 時：
     1. **實作 Spec** 寫入**程式碼專案**的規格目錄（預設 `specs/`，見 `rb-flow.yml` 的 `spec_dir`），例如 `specs/YYYY-MM-DD-<摘要>-a.md`、`specs/YYYY-MM-DD-<摘要>-b.md`。
     2. 同時在**個人工作區**的 `待派工/` 產出對應的**派工交接檔**，**一個 Spec 對應一個交接檔**。
   - **派工交接檔必填內容**：
     - 對應的程式碼專案 Spec 路徑
     - **來源基準分支 (`Base Branch`)**（未特別指定時為當前討論基地所在分支，如 `master` 或 `rel/2.0/master`）
     - **分支類型**（`feat`／`fix`／`refactor`……，供 `rb-implement` 套 `rb-flow.yml` 的 `branch_pattern` 組任務分支名稱）
     - 任務重點摘要與驗收條件（Completion Criteria）
     - 與其他待派工任務的先後相依性（可平行同時開發 / 需等待哪個子單先完成）
5. **審核 (`審核/`)**：存放最終唯讀三軸總審核（`rb-code-review`）產出的雙層審查報告（`審核/YYYY-MM-DD-<摘要>-review.md`）。驗收無誤並執行口令「合併回主分支」（`rb-merge`）完成合併時，自動移至 `審核/結束/`；若任務作廢則移至 `審核/廢棄/`。
6. **作廢一律手動歸檔**：作廢的草稿、拷問、交接檔、審查報告一律由使用者手動移到對應分類的 `廢棄/`，skill 不自動作廢。

---

## 三、Orca 開發流程口令對照表

各口令的詳細步驟以對應 skill 的 `SKILL.md` 為唯一來源，本表只提供「這句口令要叫哪支 skill」的快速索引。

| 口令 | skill | 說明（一句） |
| --- | --- | --- |
| 草稿確認，進入拷問 | `rb-grill` | 對已確認草稿做批次多輪邊界拷問，榨出隱藏決策。 |
| 草稿確認，走快速通道 | `rb-quick` | 小微調直接動工，完工前強制通過收尾三守門員。 |
| 派工 | `rb-implement` | 建立隔離 Worktree、依序派發實作 AI、收尾審核。 |
| 合併回主分支／合併 | `rb-merge` | 反向同步主分支、解衝突後合併回主分支。 |
| 收掉工作區／任務結束 | `rb-cleanup` | 安全檢查通過後移除 Worktree 與已合併任務分支。 |

詳細步驟以各 skill 的 `SKILL.md` 為準。
