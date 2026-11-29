# Spec (-a)：redbean-flow 專案骨架、標準範本與初始化技能

- **規格編號**：`2026-11-28-redbean-flow架構設計-a`
- **子單定位**：建立 `redbean-flow` 的核心骨架、本專案自身的鐵則與藍圖、供其他專案複製的標準範本（`templates/`），以及兩支初始化技能（`rb-root-init`、`rb-project-init`）。

---

## Problem Statement

開發團隊在使用 Orca 進行多代理協作時，缺乏一套標準化的安裝入口與專案初始化機制，導致：
1. 每個新工作站與新專案都要手動複製個人工作區資料夾（`草稿/`、`拷問/`、`待派工/`、`備註紀錄/`）與 `README.md`。
2. 跨 Agent（OpenCode、Claude Code、Codex 等）的全域技能目錄連結與角色模型配置沒有統一引導。
3. 遇到「禁止將 AI 輔助文件 Commit 進遠端 Git」的公司專案時，缺乏本地隱身機制（`.git/info/exclude`）。

## Solution

建立 `redbean-flow` 的專案基礎文件、`templates/` 標準範本庫（不硬編碼特定個人路徑，改用佔位符如 `<WorkspaceRoot>`、`<ProjectName>`），並實作 `rb-root-init`（全域工作站初始化）與 `rb-project-init`（單一專案初始化，支援團隊共享模式 A 與本地隱身模式 B），同時提供結構自動化測試腳本以供驗證。

## User Stories

1. As a developer setting up a new machine, I want to invoke `rb-root-init`, so that my personal workspace root, `_模板_Doc`, `_Global_Doc`, role AI agent/model defaults, and global skill directory junctions are configured idempotently.
2. As a developer onboarding a repository to `redbean-flow`, I want to invoke `rb-project-init`, so that `<ProjectName>` is auto-detected from the main worktree in `git worktree list` and the project's personal workspace `<WorkspaceRoot>/<ProjectName>_Doc` is initialized without overwriting existing files.
3. As a developer working on a company repository that forbids committing AI configs, I want `rb-project-init` to offer "Mode B (Local Stealth Mode)" using `.git/info/exclude`, so that `specs/`, `doc/arch/`, `.opencode/`, and `AGENTS.md` work locally across worktrees without polluting `git status` or `.gitignore`.
4. As an AI agent working on `redbean-flow` itself, I want `doc/arch/README.md` and `.opencode/skills/rb-iron-rules/SKILL.md` to exist in this repository, so that `redbean-flow` dogfoods its own four pillars (Iron Rules, Architecture, Code, Spec).

## Implementation Decisions

### 1. 本子單需建立的目錄與檔案清單
- `README.md`：`redbean-flow` 開源/團隊安裝與雙軌開發工作流總覽（含四大支柱、12 支 `rb-*` 技能清單、Orca 調度角色表、Mermaid 流程圖）。
- `doc/arch/README.md`：`redbean-flow` 自身的架構藍圖（記錄 `templates/`、`skills/rb-*` 模組職責與檔案結構快查表）。
- `doc/arch/adr/.gitkeep`：保留 ADR 目錄。
- `.opencode/skills/rb-iron-rules/SKILL.md`：`redbean-flow` 自身的專案鐵則：
  - 所有文件與註解一律使用繁體中文。
  - 所有 `SKILL.md` 必須包含合法 YAML frontmatter（`name`、`description`）。
  - 技能撰寫遵循 Matt Pocock `writing-great-skills` 原則：區分觸發條件、每個步驟（Step）結尾必須具備**可檢查的完成條件（Completion Criterion）**、刪除無效廢話（No-op pruning）、以正向指令取代負向禁止。
  - `templates/` 內嚴禁硬編碼特定使用者的個人路徑，必須使用 `<WorkspaceRoot>`、`<ProjectName>`、`<MainRepoPath>` 等清晰佔位符。
  - 自動化測試指令：`pwsh -NoProfile -File ./tests/validate-skills.ps1`（或 `powershell -NoProfile -File ./tests/validate-skills.ps1`）。
- `templates/` 標準範本目錄：
  - `templates/_模板_Doc/README.md`：個人工作區 SOP 範本（包含資料夾結構、`草稿/拷問/待派工/備註紀錄` 與各自的 `結束/`、`廢棄/` 規則、四大角色 Agent/Model 配置表、專案模式 A/B 標記、口令 SOP）。
  - `templates/_模板_Doc/草稿/結束/.gitkeep`、`templates/_模板_Doc/草稿/廢棄/.gitkeep`
  - `templates/_模板_Doc/拷問/結束/.gitkeep`、`templates/_模板_Doc/拷問/廢棄/.gitkeep`
  - `templates/_模板_Doc/待派工/結束/.gitkeep`、`templates/_模板_Doc/待派工/廢棄/.gitkeep`
  - `templates/_模板_Doc/備註紀錄/結束/.gitkeep`、`templates/_模板_Doc/備註紀錄/廢棄/.gitkeep`
  - `templates/project-AGENTS.md`：專案 `AGENTS.md` 範本（引導 AI 讀取個人工作區 `<WorkspaceRoot>/<ProjectName>_Doc/README.md`、專案鐵則與 `doc/arch/README.md`）。
  - `templates/arch-README.md`：新專案 `doc/arch/README.md` 藍圖範本。
  - `templates/rb-iron-rules-SKILL.md`：新專案 `.opencode/skills/rb-iron-rules/SKILL.md` 鐵則範本。
- `skills/rb-root-init/SKILL.md`：全域工作站初始化技能：
  - 詢問使用者：1. 個人工作站根目錄（`<WorkspaceRoot>`）與預設 Worktree 目錄；2. 四大角色預設 AI Agent 與模型配置（Architect、Coordinator 工頭、Worker 實作、Reviewer 獨立審核員的 `--agent`、`--model`、`--effort`）。
  - 冪等建立 `<WorkspaceRoot>/_模板_Doc` 與 `<WorkspaceRoot>/_Global_Doc`（含四大中文分類資料夾與 `結束/`、`廢棄/`）。
  - 建立跨 Agent 全域技能目錄連結（Windows Directory Junction `New-Item -ItemType Junction` 或 macOS/Linux Symlink），將 `~/.config/opencode/skills`、`~/.agents/skills`（及可選 `~/.claude/skills`）指向 `<redbean-flow-repo>/skills`。
  - 冪等更新全域 `AGENTS.md` / `CLAUDE.md`（若已存在先展示 Diff 確認，不直接覆蓋）。
- `skills/rb-project-init/SKILL.md`：單一專案初始化技能：
  - 透過 `git worktree list` 第一行自動偵測主 Repo 名稱 `<ProjectName>`（嚴禁使用分支 worktree 資料夾名）。
  - 自動探測專案技術棧、現有測試指令與預設基準分支。
  - 詢問使用者兩項關鍵設定並寫入 `<WorkspaceRoot>/<ProjectName>_Doc/README.md`：
    1. **專案版控模式**：**模式 A（團隊共享模式，預設）** 將 `doc/arch/`、`specs/`、`.opencode/skills/rb-iron-rules/`、`AGENTS.md` 納入 Git 版控；**模式 B（本地隱身模式）** 自動將上述路徑寫入 `.git/info/exclude`（不污染遠端 Git 與 `.gitignore`）。
    2. **本專案角色模型配置**：是否沿用全域預設或針對本專案覆蓋。
  - 冪等複製 `templates/` 範本至個人工作區與專案目錄（既有檔案先展示 Diff 確認，絕不強制覆蓋）。
- `tests/validate-skills.ps1`：PowerShell 自動化驗證腳本（本子單先驗證 `-a` 產出的檔案、YAML frontmatter、無硬編碼個人路徑 `C:\Users\abcd4` 等；後續子單 `-b/-c/-d` 可擴充此腳本）。

## Testing Decisions

- **Testing Seam**：透過執行 `powershell -NoProfile -File ./tests/validate-skills.ps1` 檢查檔案系統結構與 Markdown / YAML 契約（外部可觀測行為）。
- **本子單必測項目**：
  1. `README.md`、`doc/arch/README.md`、`.opencode/skills/rb-iron-rules/SKILL.md` 皆存在且非空。
  2. `templates/_模板_Doc` 下四大中文分類（`草稿`、`拷問`、`待派工`、`備註紀錄`）與各自的 `結束`、`廢棄` 子目錄皆存在。
  3. `templates/` 內所有檔案不包含個人電腦硬編碼路徑（如 `C:\Users\abcd4`）。
  4. `skills/rb-root-init/SKILL.md` 與 `skills/rb-project-init/SKILL.md` 皆具備合法 YAML frontmatter（`name` 與 `description`），且內文包含 Completion Criterion（完成條件）。

## Out of Scope

- 階段 1~3 技能（`rb-draft`、`rb-grill`、`rb-to-spec`）屬於子單 `-b`。
- 階段 4 技能（`rb-implement`、`rb-tdd`、`rb-arch-update`、`rb-code-review`）屬於子單 `-c`。
- 快速通道與收尾技能（`rb-quick`、`rb-merge`、`rb-cleanup`）屬於子單 `-d`。
