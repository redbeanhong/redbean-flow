# `redbean-flow` 架構藍圖（Architecture Blueprint）

> 本文件記錄 `redbean-flow` 自身的目錄架構、模組職責與檔案快查表。當專案新增或調整範本與技能時，需同步更新本藍圖。

---

## 一、系統概觀

`redbean-flow` 是一套專為 **Orca 多代理 IDE** 設計的標準化開發工作流與技能包（統一前綴 `rb-`）。本專案自身即遵循「四大支柱（鐵則、藍圖、程式碼、規格）」進行自我驗證（Dogfooding）：

1. **鐵則（Iron Rules）**：`.opencode/skills/rb-iron-rules/SKILL.md`
2. **藍圖（Architecture）**：`doc/arch/README.md`（本文件）與 `doc/arch/adr/`
3. **程式碼與技能定義（Code & Skills）**：`templates/`、`skills/rb-*/`、`hooks/`
4. **正式規格（Specs）**：`specs/`
5. **自動化驗證（Automated Verification）**：`tests/validate-skills.ps1`

---

## 二、目錄結構與模組職責快查表

```text
redbean-flow/
├── LICENSE                                # MIT 開源授權條款 (含原作者 Matt Pocock 版權聲明)
├── VERSION                                # redbean-flow 自身版本號 (v2.0.0) 與 Orca 相容基準版本紀錄
├── README.md                              # 開源/團隊安裝、快速啟動與雙軌開發工作流總覽
├── .opencode/
│   └── skills/
│       └── rb-iron-rules/
│           └── SKILL.md                   # 本專案自身的開發鐵則與自動化測試指令
├── doc/
│   └── arch/
│       ├── README.md                      # 本專案架構藍圖與模組快查表
│       └── adr/
│           ├── 0001-全域設定繼承與專案覆蓋.md  # ADR：rb-flow.yml 全域設定繼承與專案覆蓋
│           ├── 0002-藍圖維護收斂與設定原則.md  # ADR：arch_maintain/arch_dir 開關、藍圖只由 rb-arch-update 寫入
│           └── 0003-專案規則以注入取代文字指示.md  # ADR：專案 README 由 hook／plugin 注入 context
├── hooks/                                 # 專案 README 自動注入腳本 (由 rb-root-init 安裝，僅用 Node 內建模組)
│   ├── project-readme.mjs                 # CLI + 可 import：依 git worktree list 第一行讀 <ProjectName>_Doc/README.md 產出注入文字 (Claude Code SessionStart hook)
│   └── opencode-plugin.mjs                # opencode plugin 工廠：同時支援 v2（setup + session.hook）與 v1（experimental.chat.system.transform），mtime 變更才重讀
├── specs/                                 # 本 repo 自身的正式實作規格 (YYYY-MM-DD-<摘要>-a.md)；目標專案位置由 rb-flow.yml 的 spec_dir 決定
├── templates/                             # 供 rb-root-init / rb-project-init 複製的標準範本庫 (嚴禁硬編碼個人路徑)
│   ├── _Global_Doc/                       # rb-root-init 建立 <WorkspaceRoot>/_Global_Doc 的範本 (全域設定 + 非 Git 工作區)
│   │   ├── README.md                      # 通用規範與「口令 → skill」對照表 (唯一一份；步驟細節在各 SKILL.md，角色值見 rb-flow.yml)
│   │   ├── rb-flow.yml                    # 全域設定 (schema v1，包含全部鍵)
│   │   └── 草稿/ 拷問/ 待派工/ 審核/ 備註紀錄/ (各含 結束/ 與 廢棄/)
│   ├── _Project_Doc/                      # rb-project-init 建立 <WorkspaceRoot>/<ProjectName>_Doc 的範本
│   │   ├── README.md                      # 只有「本專案補充」標題，通用口令對照表指回 _Global_Doc
│   │   ├── rb-flow.yml                    # 專案設定 (只有註解示範，只寫要覆蓋的鍵)
│   │   └── 草稿/ 拷問/ 待派工/ 審核/ 備註紀錄/ (各含 結束/ 與 廢棄/)
│   ├── project-AGENTS.md                  # 目標專案 AGENTS.md 範本
│   ├── arch-README.md                     # 目標專案 <ArchDir>README.md 藍圖範本 (arch_maintain: true 時才建立)
│   └── rb-iron-rules-SKILL.md             # 目標專案 .opencode/skills/rb-iron-rules/SKILL.md 鐵則範本
├── skills/                                # 12 支 rb-* 核心技能目錄 (供全域 Junction / Symlink 掛載)
│   ├── rb-root-init/SKILL.md              # [階段0] 全域工作站與跨 Agent 技能連結初始化
│   ├── rb-project-init/SKILL.md           # [階段0] 單一專案初始化 (支援模式 A 團隊共享 / 模式 B 本地隱身)
│   ├── rb-draft/SKILL.md                  # [階段1] 需求草稿 (30秒心智圖 + Mermaid + 確認關卡)
│   ├── rb-grill/SKILL.md                  # [階段2] 批次多輪邊界拷問 (題號前燈號 ❓/✅/🔄/⏭️)
│   ├── rb-to-spec/SKILL.md                # [階段3] 公私分流、Base Branch 記錄與 Flash 友善拆單 (-a/-b)
│   ├── rb-implement/SKILL.md              # [階段4] 工頭派工編排、事件喚醒鐵律與 2 次退回熔斷
│   ├── rb-tdd/SKILL.md                    # [階段4a] 實作 AI 紅綠燈開發 (僅測約定 Seams + 3 次失敗熔斷)
│   ├── rb-arch-update/SKILL.md            # [階段4b] 架構藍圖同步更新 (唯一可寫藍圖的技能；arch_maintain: false 時略過)
│   ├── rb-code-review/                    # [階段4c] 獨立唯讀審核員 (三軸快篩 + 雙層審查報告: 400字摘要 & 完整問題明細)
│   │   ├── SKILL.md
│   │   └── smells.md                      # Fowler 12 項程式碼壞味道基線 (漸進式揭露附檔)
│   ├── rb-quick/SKILL.md                  # [快速通道] 三種輕量入口 + 強制收尾三守門員
│   ├── rb-merge/SKILL.md                  # [階段5] 先 pull --ff-only 同步遠端 Base，任務 Worktree merge Base 解衝突測試，再 --no-ff 合併
│   └── rb-cleanup/                        # [階段6] 安全防呆檢查後，於主 Repo 終端機分頁移除 Worktree
│       ├── SKILL.md
│       └── remove-worktree.ps1            #   刪除並顯示進度（等待 Orca 背景刪除完成）
└── tests/
    ├── validate-skills.ps1                # PowerShell 自動化結構與技能契約驗證腳本 (結尾呼叫 test-project-readme.ps1)
    └── test-project-readme.ps1            # hooks/ 兩支腳本的 CLI 與 plugin 行為測試 (暫存假 WorkspaceRoot + git worktree)
```

---

## 三、核心模組介面與設計契約

### 1. 標準範本模組（`templates/`）
- **職責**：提供 `rb-root-init` 與 `rb-project-init` 冪等複製的標準骨架。
- **核心契約**：
  - 範本內嚴禁出現特定使用者的個人路徑（如 `C:\Users\abcd4`、`D:\orca\MyWorkspace`）。
  - 統一使用標準佔位符：`<WorkspaceRoot>`（個人工作站根目錄）、`<ProjectName>`（主 Repo 名稱）、`<MainRepoPath>`（主 Repo 路徑）、`<BaseBranch>`（來源基準分支）、`<TaskBranch>`（任務分支）、`<NewWorktreePath>` / `<TargetWorktreePath>`（任務 Worktree 路徑）；支柱範本（`project-AGENTS.md`、`arch-README.md`）的鐵則、規格與藍圖位置一律用 `<IronRules>`、`<SpecDir>`、`<ArchDir>`，由 `rb-project-init` 帶入合併後的設定值。
  - 全域與專案範本分開：`_Global_Doc/` 放通用規範、口令對照表與全鍵設定（口令的步驟細節只寫在對應 `SKILL.md`，不在 README 重複），`_Project_Doc/` 只放骨架與差異設定；不再有整份複製的 `_模板_Doc`。

### 2. 設定契約（`rb-flow.yml`，schema v1；決策見 `doc/arch/adr/0001-全域設定繼承與專案覆蓋.md`）
- **位置**：全域 `<WorkspaceRoot>/_Global_Doc/rb-flow.yml`（全部鍵）；專案 `<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml`（只寫要覆蓋的鍵）。
- **鍵**：`roles.coordinator|worker|reviewer`、`git_naming_language`、`default_base_branch`、`branch_pattern`、`version_from_base`、`vcs_mode`、`iron_rules`、`spec_dir`、`arch_maintain`、`arch_dir`、`skills.<rb-技能>: { mode: default | extend, use: <路徑> }`。
- **合併規則**：專案逐鍵覆蓋全域；`roles`、`skills` 以子鍵為單位覆蓋。結構維持「每支技能一行」，驗證腳本以 regex 檢查、不引入 YAML 解析模組。
- **設計原則（決策見 `doc/arch/adr/0002-藍圖維護收斂與設定原則.md`）**：專案之間不同的東西一律經由 `rb-flow.yml` 設定；yml 只放位置和開關，規範內容放在它指向的檔案；技能本文不得寫死專案可能不同的路徑。
- **`use:` 路徑解析**：以 `<ProjectName>_Doc/` 開頭時相對於 `<WorkspaceRoot>`（個人規則，不進共用 repo）；絕對路徑照用；其他相對於專案 repo 根目錄。
- **`extend` 語意**：`use:` 檔案的規則在每一步都要遵守、衝突時以該檔為準，但步驟順序、產出物與檔案位置一律照原技能（只能加，不能改）。
- **藍圖開關（`arch_maintain`／`arch_dir`）**：`arch_dir` 為相對於 repo 根目錄、以 `/` 結尾的子目錄，索引固定 `<ArchDir>README.md`、ADR 固定 `<ArchDir>adr/`；Step 0 只在後文用到時檢查，缺鍵或值不合法即停止（缺鍵提示執行 `rb-root-init` 補齊）。
- **技能端解析（Step 0）**：12 支 `SKILL.md` 開頭以 `<!-- rb-config:start -->`／`<!-- rb-config:end -->` 包住**逐字相同**的 Step 0 區塊，解析出 `<IronRules>`、`<SpecDir>`、`<ArchMaintain>`、`<ArchDir>`、`<DefaultBaseBranch>`、`<GitNamingLanguage>`、`<VcsMode>`、`<CoordinatorAgentArgs>`／`<WorkerAgentArgs>`／`<ReviewerAgentArgs>` 供後文使用。找不到全域設定、`mode` 不合法、`use:` 檔案不存在、或遇到 v1 舊格式工作區時一律停止回報，不退回 default。
- **派工分支與範圍**：`rb-to-spec` 在交接檔記錄「分支類型」；`rb-implement` 以 `branch_pattern`／`version_from_base` 組出 `<TaskBranch>`，一律以 `orca worktree create --base-branch <BaseBranch> --branch <TaskBranch> --no-parent` 建立獨立 Worktree（版本歸屬由分支名稱表達，不用 Orca 父子關係），並在工頭 prompt 明列本次交接檔清單，工頭只處理清單內的交接檔。
- **規格路徑傳遞**：`rb-to-spec` 把規格寫在 `<SpecDir>` 底下，交接檔「對應 Spec 路徑」記錄 repo 相對完整路徑；下游 `rb-implement`、`rb-tdd`、`rb-code-review`、`rb-merge`、`rb-quick` 一律以交接檔路徑定位規格，不自行用 `specs/` 推導。

### 3. 全域與專案初始化技能（`skills/rb-root-init`、`skills/rb-project-init`）
- **職責**：將新機器或新專案一鍵接入 `redbean-flow` 雙軌開發工作流。
- **核心契約**：
  - **冪等保護**：任何已存在的目錄或檔案皆不得直接強制覆蓋；若檔案已存在，必須先展示 Diff 並取得使用者確認。
  - **全域設定**：`rb-root-init` 建立 `<WorkspaceRoot>/_Global_Doc`，把確認的角色與 Commit 語言寫入其 `rb-flow.yml`。
  - **主 Repo 名稱偵測**：`rb-project-init` 一律透過 `git worktree list` 第一行（Main Worktree）取得 `<ProjectName>`，避免誤用分支 worktree 資料夾名稱。
  - **只寫差異**：`rb-project-init` 先問「全部跟全域，還是逐項設定」，只把和全域不同的值寫進專案 `rb-flow.yml`（`vcs_mode` 一律寫入）；`iron_rules`／`spec_dir` 被覆蓋時不建對應支柱，改檢查目標存在。
  - **v1 → v2 遷移**：偵測到 README 含角色表卻無 `rb-flow.yml` 的舊工作區時，讀舊值、只寫差異（註解 `# v1 遷移`），展示 Diff 取得同意後才改寫 README。
  - **藍圖支柱依開關建立**：`arch_maintain: true` 時建立 `<ArchDir>README.md` 與 `<ArchDir>adr/.gitkeep`；`false` 時不建任何藍圖檔，並把 `AGENTS.md` 的藍圖項改寫為「本專案未由 redbean-flow 維護藍圖」。
  - **專案 README 自動載入（決策見 `doc/arch/adr/0003-專案規則以注入取代文字指示.md`）**：`rb-root-init` 冪等安裝 Claude Code `SessionStart` hook（`node hooks/project-readme.mjs --workspace-root <WorkspaceRoot>`）與 opencode 薄殼 plugin `~/.config/opencode/plugins/rb-project-readme.js`，並檢查 opencode plugin 是否能載入（v2 查 `plugin.list` 狀態，v1 查掛點 `experimental.chat.system.transform`）；全域引導區塊與 `rb-draft` 改為「context 已有 README 就不重讀，沒有才手動讀」。
  - **雙模式版控支援**：模式 A 納入 Git 版控；模式 B 依實際 `<SpecDir>`、`<ArchDir>`（僅開關為 true 時）等值寫入 `.git/info/exclude` 達成跨 Worktree 本地隱身。

### 4. 全流程 12 支核心開發技能（`skills/rb-*/`）
- **職責**：涵蓋雙軌開發工作流的所有階段（階段 0 初始化、階段 1~3 思考拆單、階段 4 多代理派工與 TDD 審核、快速微調通道、階段 5~6 合併與收尾）。
- **核心契約**：
  - 每支 `SKILL.md` 皆具備合法 YAML Frontmatter（`name`、`description`）與每個步驟明確的 **`完成條件（Completion Criterion）`**。
  - `rb-code-review` 採用漸進式揭露（Progressive Disclosure）將 Fowler 12 項程式碼壞味道基線拆分至同目錄附檔 `smells.md`，並強制唯讀、產出雙層審查報告（對話窗貼 400 字內三軸摘要，`審核/YYYY-MM-DD-<摘要>-review.md` 存完整詳細問題清單含檔案位置、行號、嚴重程度與修改建議）交由人類裁決（不自動退回重派）。
  - **藍圖讀寫分工**：只有 `rb-arch-update` 可修改藍圖內容與索引（`arch_maintain: false` 時輸出略過聲明；索引不存在時停止並請使用者執行 `rb-project-init`）；`rb-implement` B4、`rb-quick` 守門員 3 只呼叫它。讀取端（`rb-draft`、`rb-grill`、`rb-tdd`、`rb-code-review`）不看開關，`<ArchDir>README.md` 存在就讀、不存在就略過並提一句；`rb-code-review` 只在開關為 true 時檢查藍圖同步；`rb-to-spec` 只在開關為 true 時提案並寫 ADR 至 `<ArchDir>adr/`。
  - `rb-implement` 強制遵守 **Orca 事件喚醒鐵律**（啟動 Worker 後立刻結束回合，禁止輪詢/sleep）與 **3 次 / 2 次失敗熔斷機制**。

### 5. 專案 README 注入腳本（`hooks/`）
- **職責**：開 Session 時把 `<WorkspaceRoot>/<ProjectName>_Doc/README.md` 注入 context，取代只靠文字指示「先讀 README」。
- **核心契約**：`<ProjectName>` 一律取 `git worktree list` 第一行（主 worktree 與 Orca worktree 結果相同）；不在 Git 內或沒有 `_Doc/README.md` 時不輸出；README 超過 200 行附警告；任何錯誤一律吞掉、不阻擋 Session；不引入 npm 依賴。

### 6. 自動化驗證模組（`tests/validate-skills.ps1`）
- **職責**：在零外部相依的 PowerShell 環境下，驗證檔案結構、12 支技能 YAML frontmatter、步驟完成條件（Completion Criterion）、`smells.md` 基線、無硬編碼路徑契約，以及 `rb-flow.yml` 鍵、12 支 Step 0 區塊逐字一致、Step 0 區塊外不再寫死鐵則／規格路徑，以及所有 `skills/*/SKILL.md` 與 `smells.md` 在 Step 0 區塊外不得出現 `doc/arch`；範本 README 口令對照表完整且不含 SOP 步驟、`hooks/` 安裝說明存在，並於結尾呼叫 `tests/test-project-readme.ps1`（失敗計入總結果）。
- **執行方式**：`powershell -NoProfile -File ./tests/validate-skills.ps1`（退出碼 `0` 代表全綠通過）。
