---
name: rb-root-init
description: 當開發者在新電腦或新工作站首次設定 redbean-flow，或需要重新配置全域個人工作區 (<WorkspaceRoot>)、四大角色預設 AI Agent/模型與跨 Agent 全域技能目錄連結 (Junction/Symlink) 時使用。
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

# `rb-root-init`：全域工作站初始化技能

本技能引導使用者完成 `redbean-flow` 的全域工作站初始化，包含設定個人工作區根目錄、四大角色預設模型、建立 `_Global_Doc`（含 `rb-flow.yml` 全域設定與口令 SOP）、掛載跨 Agent 全域技能目錄連結，以及更新全域 `AGENTS.md` / `CLAUDE.md`。所有操作皆為**冪等（Idempotent）**，絕不粗暴覆蓋使用者既有檔案。

---

## Step 1：詢問並確認全域工作站配置

在動手建立任何目錄或連結前，先向使用者詢問並確認以下兩組設定：

1. **個人工作站根目錄與 Worktree 目錄**：
   - **個人工作站根目錄 (`<WorkspaceRoot>`)**：用來存放各專案的私人思考區（`<WorkspaceRoot>/<ProjectName>_Doc`）與全域設定／SOP 工作區（`<WorkspaceRoot>/_Global_Doc`）。
   - **預設 Worktree 目錄 (`<WorktreeRoot>`)**：Orca 建立分支 worktree 的預設根目錄。
   - **本 `redbean-flow` Repo 路徑 (`<RedbeanFlowRepoPath>`)**：自動偵測當前 `redbean-flow` 所在絕對路徑並請使用者確認。
2. **四大角色預設 AI Agent 與模型配置（必須單獨列出三個調度角色向使用者確認，禁止將所有設定打包成單一「全部使用預設值」選項帶過）**：
   請向使用者清楚列出以下角色在 Orca 中的預計調度參數（`--agent`、`--model`），讓使用者逐一確認或自訂（**注意：在 Orca 中使用 `--agent opencode` 指定 `--model` 時，不支援加 `--effort`，請勿附加 `--effort` 參數**）：
   - **1. 架構師 (Architect)**：主 Repo / 討論基地負責 `rb-draft`、`rb-grill`、`rb-to-spec`（預設為使用者開啟的對話 Session）。
   - **2. 派工工頭 (Coordinator / `<CoordinatorAgentArgs>`)**：負責 `rb-implement`、`rb-arch-update`、`rb-merge`、`rb-cleanup`（推薦預設：`--agent opencode --model opencode-go/gemini-4-argon`）。
   - **3. 實作工程師 (Worker / `<WorkerAgentArgs>`)**：負責 `rb-tdd` 紅綠燈開發（推薦預設：`--agent opencode --model opencode-go/deepseek-v4.1-flash`）。
   - **4. 獨立審核員 (Reviewer / `<ReviewerAgentArgs>`)**：另開獨立唯讀 Worker Session 執行 `rb-code-review`（推薦預設：`--agent opencode --model opencode-go/gemini-4-argon`）。
3. **要掛載全域技能連結的目標 Agent 目錄清單**：
   - 預設勾選：`~/.config/opencode/skills`、`~/.agents/skills`
   - 可選勾選：`~/.claude/skills`
4. **預設 Worktree 命名與 Git Commit 訊息語言 (`<GitNamingLanguage>`)**：
   - **選項 A：繁體中文（預設推薦）**——Worktree 名稱使用中文任務摘要，Commit 訊息格式為 `feat: 中文說明`、`doc: 中文說明`、`fix: 中文說明`（並自動執行 `git config --global core.quotepath false` 防止終端機中文路徑轉義亂碼）。
   - **選項 B：英文（English）**——Worktree 分支與 Commit 訊息使用英文（適合有強制全英文 Git 規範的團隊）。

- **完成條件（Completion Criterion）**：已取得使用者明確確認的 `<WorkspaceRoot>`、四大角色參數配置（`<CoordinatorAgentArgs>`、`<WorkerAgentArgs>`、`<ReviewerAgentArgs>`）、預設 Worktree / Commit 語言配置（`<GitNamingLanguage>`）與要掛載的全域技能目錄清單。

---

## Step 2：冪等建立 `<WorkspaceRoot>/_Global_Doc` 與寫入 `rb-flow.yml` 全域設定

1. 確認 `<WorkspaceRoot>` 目錄存在（若不存在則建立）。
2. 冪等建立 `<WorkspaceRoot>/_Global_Doc`（全域設定所在地，同時是非 Git 工作的工作區）：
   - 確保五大中文分類資料夾與子目錄皆存在：
     - `草稿/結束`、`草稿/廢棄`
     - `拷問/結束`、`拷問/廢棄`
     - `待派工/結束`、`待派工/廢棄`
     - `審核/結束`、`審核/廢棄`
     - `備註紀錄/結束`、`備註紀錄/廢棄`
   - `README.md`（口令 SOP）取自 `<RedbeanFlowRepoPath>/templates/_Global_Doc/README.md`：
     - 若 `<WorkspaceRoot>/_Global_Doc/README.md` **尚不存在**：直接寫入。
     - 若**已存在**：先比對新舊內容並展示 Diff，詢問使用者要「更新覆寫」或「保留既有檔案」。
3. 將 Step 1 確認的四大角色參數與 Commit 語言寫入 `<WorkspaceRoot>/_Global_Doc/rb-flow.yml`（以 `<RedbeanFlowRepoPath>/templates/_Global_Doc/rb-flow.yml` 為骨架，替換 `roles` 與 `git_naming_language` 的佔位符為實際值）：
   - 若 `rb-flow.yml` **尚不存在**：直接寫入。
   - 若**已存在**：先展示預計變更的 Diff 並詢問使用者要「更新覆寫」或「保留既有檔案」；缺少的鍵才補齊，不粗暴覆蓋既有自訂值。
4. 缺少的子目錄一律補齊，但**已存在的檔案絕不強制覆蓋**。

- **完成條件（Completion Criterion）**：`<WorkspaceRoot>/_Global_Doc` 已存在，底下包含 `草稿`、`拷問`、`待派工`、`審核`、`備註紀錄`（含 `結束/` 與 `廢棄/`）、`README.md` 與 `rb-flow.yml`，且 `rb-flow.yml` 的 `roles` 與 `git_naming_language` 已填入 Step 1 確認的實際值。

---

## Step 3：建立跨 Agent 全域技能目錄連結（Directory Junction / Symlink）

為了讓 `<RedbeanFlowRepoPath>/skills` 內的 12 支 `rb-*` 技能在更新時全域即時生效，針對 Step 1 勾選的每個全域技能目錄（如 `~/.config/opencode/skills`、`~/.agents/skills`、`~/.claude/skills`）執行冪等連結：

1. **檢查目標目錄狀態**：
   - **情況 A（目標路徑不存在）**：確保其父目錄存在，直接建立指向 `<RedbeanFlowRepoPath>/skills` 的目錄連結：
     - **Windows (PowerShell)**：
       ```powershell
       New-Item -ItemType Junction -Path "<TargetSkillsDir>" -Target "<RedbeanFlowRepoPath>\skills"
       ```
     - **macOS / Linux**：
       ```bash
       ln -s "<RedbeanFlowRepoPath>/skills" "<TargetSkillsDir>"
       ```
   - **情況 B（目標路徑已是實質資料夾，且裡面已有其他非 `rb-*` 技能）**：
     - 不要刪除使用者的既有技能資料夾！改為針對 `<RedbeanFlowRepoPath>/skills/rb-*` 逐一在 `<TargetSkillsDir>/rb-*` 建立子目錄 Junction / Symlink：
       ```powershell
       Get-ChildItem -Path "<RedbeanFlowRepoPath>\skills" -Directory -Filter "rb-*" | ForEach-Object {
           $linkPath = Join-Path "<TargetSkillsDir>" $_.Name
           if (-not (Test-Path -LiteralPath $linkPath)) {
               New-Item -ItemType Junction -Path $linkPath -Target $_.FullName | Out-Null
           }
       }
       ```
   - **情況 C（連結已存在且指向正確路徑）**：跳過並標記為已就緒。

- **完成條件（Completion Criterion）**：所有勾選的全域技能目錄皆可透過目錄連結讀取到 `rb-*` 技能目錄，且未誤刪任何既有第三方技能。

---

## Step 4：冪等安裝專案 README 自動載入（Claude Code hook / opencode plugin）

為了讓每個新 Session 自動載入 `<WorkspaceRoot>/<ProjectName>_Doc/README.md`，安裝共用腳本 `<RedbeanFlowRepoPath>/hooks/project-readme.mjs`（CLI／Claude Code hook）與 `<RedbeanFlowRepoPath>/hooks/opencode-plugin.mjs`（opencode plugin）。本步驟需冪等：修改既有設定檔前先展示 Diff 並取得使用者同意，其他既有設定一律保留不動。

1. **Claude Code（SessionStart hook）**：
   - 讀取 `~/.claude/settings.json`（不存在就建立 `{}`）。
   - 在 `hooks.SessionStart` 陣列新增一筆（Claude Code 規定每筆外層要包 `{"hooks":[...]}`，直接放 `{"type":"command",...}` 不會被執行）：
     ```json
     {"hooks":[{"type":"command","command":"node \"<RedbeanFlowRepoPath>/hooks/project-readme.mjs\" --workspace-root \"<WorkspaceRoot>\"","timeout":10}]}
     ```
   - 掃描既有 `SessionStart` 項目，若已有指令指向同一支 `hooks/project-readme.mjs` 就跳過，不重複新增；其他既有 hook（例如 Orca 的）保留不動。
2. **opencode（plugin 薄殼）**：
   - 冪等建立 `~/.config/opencode/plugins/rb-project-readme.js`，內容只有匯入 `<RedbeanFlowRepoPath>/hooks/opencode-plugin.mjs`（以 `file:///` 絕對路徑）並匯出 `createProjectReadmePlugin({ workspaceRoot: "<WorkspaceRoot>" })` 的回傳結果：
     ```js
     import { createProjectReadmePlugin } from "file:///<RedbeanFlowRepoPath>/hooks/opencode-plugin.mjs";
     export default createProjectReadmePlugin({ workspaceRoot: "<WorkspaceRoot>" });
     ```
   - 目的目錄不存在時先建立；檔案內容相同就跳過。
   - **路徑一律寫正斜線**（例：`D:/Workspace`）：上面兩處的 `<RedbeanFlowRepoPath>`、`<WorkspaceRoot>` 都在 JSON／JS 字串裡，寫反斜線會被當成跳脫字元吃掉（`D:\Workspace` 會變成 `D:Workspace`）。
3. **掛點自我檢查**：
   - 先看 `opencode --version` 的主版號（同一支 plugin 同時支援 v1 與 v2）。
   - **v2**：執行 `opencode api plugin.list --param "location[directory]=<RedbeanFlowRepoPath>"`，確認 `redbean-flow.project-readme` 的 `state.status` 為 `active`。
   - **v1**：檢查 `~/.config/opencode/node_modules/@opencode-ai/plugin/dist/index.d.ts` 是否仍含 `experimental.chat.system.transform`。
   - 檢查不通過時提醒使用者「opencode 升版後 plugin 介面可能改變，目前不會注入」，但不中斷流程。
4. **完成清單**：向使用者列出 Claude Code 與 opencode 兩邊的安裝結果（已安裝／已存在／提醒）。

- **完成條件（Completion Criterion）**：`~/.claude/settings.json` 的 `hooks.SessionStart` 已含指向 `hooks/project-readme.mjs` 的項目（或已回報無法寫入），`~/.config/opencode/plugins/rb-project-readme.js` 已建立且指向正確腳本，且已輸出兩邊安裝結果。

---

## Step 5：冪等更新全域 `AGENTS.md` / `CLAUDE.md`

檢查全域設定檔（例如 `~/.config/opencode/AGENTS.md` 與選配的 `~/.claude/CLAUDE.md`）是否已包含「個人工作區與專案規範引導」區塊，內容需涵蓋：
- 透過 `git worktree list` 第一行判斷 `<ProjectName>`。
- 個人工作區 `<WorkspaceRoot>/<ProjectName>_Doc` 不存在時，執行 `rb-project-init` 建立（不再用複製範本的方式）；專案 README 由 redbean-flow 的 hook／plugin 自動載入，context 裡沒有它時才手動讀，並提醒使用者執行 `rb-root-init` 檢查安裝。
- 全域設定在 `<WorkspaceRoot>/_Global_Doc/rb-flow.yml`。
- 不在 Git 專案內的工作，使用 `<WorkspaceRoot>/_Global_Doc` 作為工作區。

1. 若目標檔案**不存在**：建立檔案並寫入標準引導區塊（含 `<WorkspaceRoot>` 實際路徑）。
2. 若目標檔案**已存在**：
   - 先讀取現有內容，展示預計新增或更新的 Diff 區塊。
   - 取得使用者同意後才透過 `edit` 更新，保留使用者原有的其他全域指令。

- **完成條件（Completion Criterion）**：全域 `AGENTS.md`（及選配的 `CLAUDE.md`）已包含正確的 `<WorkspaceRoot>` 引導規則，並向使用者輸出全域初始化完成清單。
