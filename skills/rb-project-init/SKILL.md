---
name: rb-project-init
description: 當開發者要將一個現有或新建立的 Git 程式碼儲存庫接入 redbean-flow 工作流時使用。自動從 git worktree list 第一行偵測主專案名稱 <ProjectName>，從 _Project_Doc 建立工作區骨架、只把差異寫進專案 rb-flow.yml、只建立沒被覆蓋的四大支柱，並支援 v1 舊工作區遷移與模式 A／模式 B 版控。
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

# `rb-project-init`：單一專案初始化技能

本技能負責將單一程式碼專案接入 `redbean-flow`：自動偵測主 Repo 名稱與技術棧，先問「全部跟全域或逐項設定」並只把差異寫進專案 `rb-flow.yml`，再從 `templates/_Project_Doc/` 冪等建立個人工作區骨架，最後只建立沒被覆蓋的四大支柱。偵測到 v1 舊格式工作區時，改走遷移流程。

---

## Step 1：透過 `git worktree list` 偵測主專案名稱與探測技術棧

1. **自動偵測主 Repo 名稱 (`<ProjectName>`) 與路徑 (`<MainRepoPath>`)**：
   - 在專案目錄執行：
     ```bash
     git worktree list
     ```
   - 取輸出結果的**第一行（Main Worktree / 主 Repo）**路徑作為 `<MainRepoPath>`，並取該路徑的資料夾名稱作為 `<ProjectName>`。
   - **鐵律**：即使當前位於分支 worktree（如 `D:/orca/GitWorkspace/MyApp/feat-login`），也**必須**使用第一行主 Repo 的資料夾名稱（如 `MyApp`）作為 `<ProjectName>`，嚴禁使用分支 worktree 資料夾名。
2. **自動探測專案技術棧、自動化測試指令與基準分支**：
   - 檢查專案根目錄設定檔（如 `package.json`、`*.sln` / `*.csproj`、`pyproject.toml`、`Cargo.toml`、`go.mod`、`tests/` 等），推斷：
     - 核心技術棧 (`<TechStack>`)
     - 自動化測試指令 (`<TestCommand>`)
     - 當前所在分支 (`<BaseBranch>`)

- **完成條件（Completion Criterion）**：已從 `git worktree list` 第一行確認 `<MainRepoPath>` 與 `<ProjectName>`，並整理出 `<TechStack>`、`<TestCommand>` 與 `<BaseBranch>` 探測摘要。

---

## Step 2：決定專案設定（全部跟全域或逐項）與 v1 遷移

### 2A. v1 舊格式工作區遷移（Step 0 判定舊格式時）

1. 讀取 v1 工作區的四大角色表（`<WorkspaceRoot>/<ProjectName>_Doc/README.md`）、版控模式、預設基準分支與 Commit 訊息語言。
2. 與全域 `<WorkspaceRoot>/_Global_Doc/rb-flow.yml` 逐鍵比較，**只寫差異**：只把和全域不同的值寫入專案 `<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml`，每個覆蓋值旁加註解 `# v1 遷移`。
3. 向使用者展示新的 `rb-flow.yml` 與改寫後 README 的 Diff：README 移除通用 SOP 與四大角色表，只保留專案自訂段落（例如「本專案補充」）。取得同意後才寫入。
4. 寫入後再跑一次 Step 0，確認不再被判定為舊格式工作區。

### 2B. 新專案或 v2 工作區設定

1. 詢問使用者：「**全部跟全域，還是逐項設定？**」
   - **全部跟全域**：專案 `rb-flow.yml` 只寫專案層級的 `vcs_mode`。
   - **逐項設定**：依序詢問 `roles.*`、`git_naming_language`、`default_base_branch`、`branch_pattern`、`version_from_base`、`vcs_mode`、`iron_rules`、`spec_dir`、`arch_maintain`、`arch_dir`、`skills.*`；每個值先顯示全域目前值，使用者沒改就略過。`arch_maintain` 回答 `false` 時跳過 `arch_dir`。**只寫差異**：只把和全域不同的值寫進 `<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml`（`roles`、`skills` 以子鍵為單位），`vcs_mode` 為專案層級一律寫入。
2. 覆蓋值旁用 `#` 註解寫明原因；未覆蓋的鍵不寫入，代表一律沿用全域值。

- **完成條件（Completion Criterion）**：已確認工作區是 v1 遷移或 v2 新設定；專案 `rb-flow.yml` 只含與全域不同的鍵（`vcs_mode` 一律寫入），且遷移情境已展示 Diff 並取得使用者同意。

---

## Step 3：從 `templates/_Project_Doc/` 冪等建立個人工作區 `<WorkspaceRoot>/<ProjectName>_Doc`

1. 檢查 `<WorkspaceRoot>/<ProjectName>_Doc` 是否存在：
   - **若不存在**：將 `<RedbeanFlowRepoPath>/templates/_Project_Doc/` 完整複製為 `<WorkspaceRoot>/<ProjectName>_Doc`（含五大中文分類與 `結束/`、`廢棄/`）。
   - **若已存在**：僅補齊缺少的中文子資料夾（`草稿/結束`、`草稿/廢棄`、`拷問/結束`、`拷問/廢棄`、`待派工/結束`、`待派工/廢棄`、`審核/結束`、`審核/廢棄`、`備註紀錄/結束`、`備註紀錄/廢棄`），**絕不覆蓋或刪除裡面已有的任何文件**。
2. 依 Step 2 結果建立或更新 `<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml`；`<WorkspaceRoot>/<ProjectName>_Doc/README.md` 若已存在，先展示 Diff 再詢問，不直接覆蓋使用者自訂內容。

- **完成條件（Completion Criterion）**：`<WorkspaceRoot>/<ProjectName>_Doc` 五大中文分類（`草稿`、`拷問`、`待派工`、`審核`、`備註紀錄`，皆含 `結束/` 與 `廢棄/`）、`rb-flow.yml` 與 `README.md` 皆已就緒，且既有文件未被覆蓋。

---

## Step 4：建立沒被覆蓋的四大支柱與設定 `.git/info/exclude`（模式 B）

1. **照舊冪等建立的支柱**（將 `<ProjectName>`、`<WorkspaceRoot>`、`<MainRepoPath>`、`<TechStack>`、`<TestCommand>`、`<EntryPoints>`、`<ArchDir>`，以及 Step 2 合併後的 `<IronRules>`、`<SpecDir>` 替換為實際值；範本不得寫死鐵則、規格與藍圖的預設路徑）：
   - `AGENTS.md`（源自 `templates/project-AGENTS.md`）
   - **安全護欄**：若上述檔案已存在，先展示預計修改的 Diff 並詢問是否合併或保留原檔，**嚴禁未經確認直接覆蓋**。
2. **藍圖支柱（`<ArchDir>`）**：
   - `<ArchMaintain>` 為 `true`：建立 `<ArchDir>README.md`（源自 `templates/arch-README.md`）與 `<ArchDir>adr/.gitkeep`，並把範本內的 `<ProjectName>`、`<TechStack>`、`<EntryPoints>`、`<TestCommand>`、`<IronRules>`、`<SpecDir>`、`<ArchDir>` 替換為實際值；檔案已存在時照安全護欄先展示 Diff 再詢問。
   - `<ArchMaintain>` 為 `false`：不建立任何藍圖檔案。
   - `AGENTS.md` 條件改寫（`<ArchMaintain>` 為 `false` 時）：把「2. 藍圖」那一項換成「**2. 藍圖（Architecture）**：本專案未由 redbean-flow 維護藍圖」，快速通道守門員 3 寫成「執行 `rb-arch-update`」（`rb-arch-update` 會自己判斷略過）。
3. **鐵則支柱（`<IronRules>`）**：
   - `iron_rules` 等於內建預設 `.opencode/skills/rb-iron-rules/SKILL.md` 時，從 `templates/rb-iron-rules-SKILL.md` 建立該檔。
   - `iron_rules` 被覆蓋成其他路徑時，**被覆蓋時不建立對應支柱**：不建立 `.opencode/skills/rb-iron-rules/SKILL.md`，改為檢查 `<IronRules>` 指向的檔案存在；不存在就停止並回報。
4. **正式規格支柱（`<SpecDir>`）**：
   - `spec_dir` 等於內建預設 `specs/` 時，建立 `specs/.gitkeep`。
   - `spec_dir` 被覆蓋成其他目錄時，**被覆蓋時不建立對應支柱**：不建立 `specs/`，改為檢查 `<SpecDir>` 目錄存在；不存在就停止並回報。
5. **`skills.*` 的 `extend`**：所有 `mode: extend` 的 `use:` 指向檔案皆須存在（路徑解析同 Step 0：`<ProjectName>_Doc/` 開頭相對於 `<WorkspaceRoot>`、絕對路徑照用、其他相對於專案 repo 根目錄）；任一不存在就停止並回報。
6. **模式 B（本地隱身模式）**：
   - 透過 `git rev-parse --git-common-dir` 定位主 Git 目錄下的 `info/exclude`（所有 Worktree 共用同一份）。
   - 冪等附加以下忽略規則（用實際值；尚未包含才附加）。`<SpecDir>` 請帶入實際值（例如 `specs/` 時寫成 `/specs/`）；`<ArchDir>` 規則只在 `<ArchMaintain>` 為 `true` 時附加，並帶入實際值（於 `<ArchDir>` 前補上開頭的 `/`）：
     ```gitignore
     # redbean-flow local stealth mode (Mode B)
     /AGENTS.md
     /<ArchDir>
     /<SpecDir>
     ```
   - 只有本步驟**實際建立了** `.opencode/skills/rb-iron-rules/` 時，才額外附加 `/.opencode/`。
   - 執行 `git status --short` 驗證新增的 AI 檔案已被本地忽略，且 `.gitignore` 完全未被更動。

- **完成條件（Completion Criterion）**：`AGENTS.md` 已建立；`<ArchMaintain>` 為 `true` 時 `<ArchDir>README.md`、`<ArchDir>adr/.gitkeep` 已建立，為 `false` 時未建立任何藍圖檔；鐵則與規格支柱只在未被覆蓋時建立、被覆蓋時已驗證目標存在；所有 `extend` 的 `use:` 檔案皆存在；若為模式 B，`.git/info/exclude` 已依實際值生效且不污染 `git status`，並向使用者回報初始化完成摘要。
