---
name: rb-project-init
description: 當開發者要將一個現有或新建立的 Git 程式碼儲存庫接入 redbean-flow 工作流時使用。自動從 git worktree list 第一行偵測主專案名稱 <ProjectName>，支援模式 A（團隊共享）與模式 B（.git/info/exclude 本地隱身），並冪等初始化個人工作區與專案四大支柱檔案。
---

<!-- rb-config:start -->
## Step 0：解析 redbean-flow 設定（rb-flow.yml）

1. 以 `git worktree list` 第一行資料夾名稱為 `<ProjectName>`；不在 Git 專案內則為 `_Global`。
2. 讀全域設定 `<WorkspaceRoot>/_Global_Doc/rb-flow.yml`。檔案不存在時：本技能是 `rb-root-init` 則跳過 Step 0；否則停止並回報「找不到全域設定，請先執行 rb-root-init」。
3. `<ProjectName>` 不是 `_Global` 時，讀專案設定 `<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml`，逐鍵覆蓋全域值（`roles`、`skills` 以子鍵為單位）。檔案不存在視為全部繼承全域。
   - 例外：專案 `README.md` 仍含四大角色設定表、卻沒有 `rb-flow.yml`（舊格式工作區）時，本技能是 `rb-project-init` 則進入其遷移流程；否則停止並回報「舊格式工作區，請先執行 rb-project-init 遷移」。
4. 查 `skills.<本技能名稱>`：
   - 未設定或 `mode: default`：照本技能原文執行。
   - `mode: extend`：讀取 `use:` 指向的檔案（相對於專案 repo 根目錄），之後每一步都同時遵守；規則衝突以該檔為準，但步驟順序、產出物與檔案位置一律照本技能。
   - `mode` 是其他值，或 `use:` 檔案不存在：停止並回報，不得退回 default。
5. 本技能後文的 `<IronRules>`（`iron_rules`）、`<SpecDir>`（`spec_dir`）、`<DefaultBaseBranch>`（`default_base_branch`）、`<GitNamingLanguage>`（`git_naming_language`）、`<VcsMode>`（`vcs_mode`）、`<CoordinatorAgentArgs>`／`<WorkerAgentArgs>`／`<ReviewerAgentArgs>`（`roles.*`）皆取自解析結果。

- **完成條件（Completion Criterion）**：已得到合併後的設定與本技能的 mode；若為 `extend` 已讀畢 `use:` 檔案；任何停止條件成立時已回報並停止。
<!-- rb-config:end -->

# `rb-project-init`：單一專案初始化技能

本技能負責將單一程式碼專案接入 `redbean-flow`，自動完成主 Repo 名稱偵測、技術棧與測試指令探測、專案版控模式（模式 A 團隊共享 / 模式 B 本地隱身）設定，以及個人工作區與專案四大支柱檔案的冪等建立。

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
     - 當前所在分支與預設主分支 (`<BaseBranch>`)

- **完成條件（Completion Criterion）**：已從 `git worktree list` 第一行確認 `<MainRepoPath>` 與 `<ProjectName>`，並整理出 `<TechStack>`、`<TestCommand>` 與 `<BaseBranch>` 探測摘要。

---

## Step 2：向使用者確認專案版控模式（模式 A / 模式 B）與角色模型配置

將 Step 1 的探測結果展示給使用者，並詢問以下兩項關鍵決策：

1. **專案版控模式（決定 AI 輔助文件是否進入遠端 Git）**：
   - **模式 A：團隊共享模式（預設推薦）**
     - 將 `doc/arch/`、`specs/`、`.opencode/skills/rb-iron-rules/`、`AGENTS.md` 放在程式碼專案內並納入正常 Git 版控，讓團隊成員共享架構藍圖、鐵則與正式規格。
   - **模式 B：本地隱身模式（適合禁止 Commit AI 設定檔的公司專案）**
     - 上述四項路徑依然建立於程式碼專案目錄內（確保各 Worktree 與 Coding Agent 皆能原生讀取），但自動將 `specs/`、`doc/arch/`、`.opencode/`、`AGENTS.md` 寫入該 Repo 的 **`.git/info/exclude`**（Git 本地忽略清單），既不出現在 `git status` 也不會修改團隊的 `.gitignore`。
2. **本專案四大角色 AI 模型配置、Worktree / Commit 語言與測試指令確認**：
   - 是否沿用 `<WorkspaceRoot>/_模板_Doc/README.md` 的全域預設角色配置（工頭 Coordinator、實作 Worker、獨立審核員 Reviewer），或針對本專案客製化覆蓋？
   - **本專案 Worktree 命名與 Git Commit 訊息語言 (`<GitNamingLanguage>`)**：是否沿用全域預設（預設推薦：**繁體中文**，如 `feat: 中文說明`、`doc: 中文說明`；若選中文則自動確認 `git config core.quotepath false`），或針對本專案改為英文？
   - 探測到的自動化測試指令 `<TestCommand>` 是否正確？

- **完成條件（Completion Criterion）**：使用者已明確拍板「模式 A 或模式 B」、「本專案角色模型配置」、「Worktree 與 Commit 訊息語言（繁體中文或英文）」以及「自動化測試指令 `<TestCommand>`」。

---

## Step 3：冪等初始化個人工作區 `<WorkspaceRoot>/<ProjectName>_Doc`

1. 檢查 `<WorkspaceRoot>/<ProjectName>_Doc` 是否存在：
   - **若不存在**：將 `<WorkspaceRoot>/_模板_Doc`（或 `<RedbeanFlowRepoPath>/templates/_模板_Doc`）完整複製為 `<WorkspaceRoot>/<ProjectName>_Doc`。
   - **若已存在**：僅檢查並補齊缺少的中文子資料夾（`草稿/結束`、`草稿/廢棄`、`拷問/結束`、`拷問/廢棄`、`待派工/結束`、`待派工/廢棄`、`審核/結束`、`審核/廢棄`、`備註紀錄/結束`、`備註紀錄/廢棄`），**絕不覆蓋或刪除裡面已有的任何文件**。
2. 更新 `<WorkspaceRoot>/<ProjectName>_Doc/README.md`：
   - 將專案名稱 `<ProjectName>`、版控模式（模式 A 或模式 B）、預設基準分支與四大角色 Agent/Model 配置寫入 `<WorkspaceRoot>/<ProjectName>_Doc/README.md`（若該 `README.md` 已有使用者自訂內容，先展示 Diff 確認後再更新）。

- **完成條件（Completion Criterion）**：`<WorkspaceRoot>/<ProjectName>_Doc` 五大中文分類（`草稿`、`拷問`、`待派工`、`審核`、`備註紀錄`，皆含 `結束/` 與 `廢棄/`）與 `README.md` 皆已就緒且記錄了本專案選擇的模式 A/B 與模型配置。

---

## Step 4：冪等建立專案內四大支柱檔案與配置 `.git/info/exclude`（若選模式 B）

1. **從 `templates/` 冪等建立專案四大支柱骨架**（將 `<ProjectName>`、`<WorkspaceRoot>`、`<MainRepoPath>`、`<TechStack>`、`<TestCommand>` 替換為本專案實際值）：
   - `AGENTS.md`（源自 `templates/project-AGENTS.md`）
   - `doc/arch/README.md`（源自 `templates/arch-README.md`）與 `doc/arch/adr/.gitkeep`
   - `.opencode/skills/rb-iron-rules/SKILL.md`（源自 `templates/rb-iron-rules-SKILL.md`）
   - `specs/.gitkeep`（確保正式規格目錄存在）
   - **安全護欄**：若上述任一檔案在專案中**已經存在**，必須先展示預計修改的 Diff 並詢問使用者是否合併或保留原檔，**嚴禁未經確認直接覆蓋既有檔案**。
2. **若使用者於 Step 2 選擇「模式 B（本地隱身模式）」**：
   - 透過 `git rev-parse --git-common-dir` 定位主 Git 目錄下的 `info/exclude` 檔案（即 `<GitCommonDir>/info/exclude`，所有 Worktree 共用同一份 exclude）。
   - 冪等檢查並附加以下忽略規則（若尚未包含才附加，避免重複寫入）：
     ```gitignore
     # redbean-flow local stealth mode (Mode B)
     /AGENTS.md
     /.opencode/
     /doc/arch/
     /specs/
     ```
   - 執行 `git status --short` 驗證上述未受版控的新增檔案已被本地忽略，且 `.gitignore` 完全未被更動。

- **完成條件（Completion Criterion）**：專案四大支柱檔案（`AGENTS.md`、`doc/arch/README.md`、`.opencode/skills/rb-iron-rules/SKILL.md`、`specs/`）皆已建立；若為模式 B 則 `.git/info/exclude` 已生效且不污染 `git status`，並向使用者回報初始化完成摘要。
