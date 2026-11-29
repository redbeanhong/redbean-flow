# `redbean-flow` 架構藍圖（Architecture Blueprint）

> 本文件記錄 `redbean-flow` 自身的目錄架構、模組職責與檔案快查表。當專案新增或調整範本與技能時，需同步更新本藍圖。

---

## 一、系統概觀

`redbean-flow` 是一套專為 **Orca 多代理 IDE** 設計的標準化開發工作流與技能包（統一前綴 `rb-`）。本專案自身即遵循「四大支柱（鐵則、藍圖、程式碼、規格）」進行自我驗證（Dogfooding）：

1. **鐵則（Iron Rules）**：`.opencode/skills/rb-iron-rules/SKILL.md`
2. **藍圖（Architecture）**：`doc/arch/README.md`（本文件）與 `doc/arch/adr/`
3. **程式碼與技能定義（Code & Skills）**：`templates/`、`skills/rb-*/`
4. **正式規格（Specs）**：`specs/`
5. **自動化驗證（Automated Verification）**：`tests/validate-skills.ps1`

---

## 二、目錄結構與模組職責快查表

```text
redbean-flow/
├── LICENSE                                # MIT 開源授權條款 (含原作者 Matt Pocock 版權聲明)
├── VERSION                                # redbean-flow 自身版本號 (v1.0.0) 與 Orca 相容基準版本紀錄
├── README.md                              # 開源/團隊安裝、快速啟動與雙軌開發工作流總覽
├── .opencode/
│   └── skills/
│       └── rb-iron-rules/
│           └── SKILL.md                   # 本專案自身的開發鐵則與自動化測試指令
├── doc/
│   └── arch/
│       ├── README.md                      # 本專案架構藍圖與模組快查表
│       └── adr/
│           └── .gitkeep                   # 架構決策紀錄 (ADR) 存放目錄
├── specs/                                 # 正式實作規格 (YYYY-MM-DD-<摘要>-a.md)
├── templates/                             # 供 rb-root-init / rb-project-init 複製的標準範本庫 (嚴禁硬編碼個人路徑)
│   ├── _模板_Doc/
│   │   ├── README.md                      # 個人工作區規範與 Orca 多代理口令 SOP 範本
│   │   ├── 草稿/ (含 結束/ 與 廢棄/)
│   │   ├── 拷問/ (含 結束/ 與 廢棄/)
│   │   ├── 待派工/ (含 結束/ 與 廢棄/)
│   │   ├── 審核/ (含 結束/ 與 廢棄/)
│   │   └── 備註紀錄/ (含 結束/ 與 廢棄/)
│   ├── project-AGENTS.md                  # 目標專案 AGENTS.md 範本
│   ├── arch-README.md                     # 目標專案 doc/arch/README.md 藍圖範本
│   └── rb-iron-rules-SKILL.md             # 目標專案 .opencode/skills/rb-iron-rules/SKILL.md 鐵則範本
├── skills/                                # 12 支 rb-* 核心技能目錄 (供全域 Junction / Symlink 掛載)
│   ├── rb-root-init/SKILL.md              # [階段0] 全域工作站與跨 Agent 技能連結初始化
│   ├── rb-project-init/SKILL.md           # [階段0] 單一專案初始化 (支援模式 A 團隊共享 / 模式 B 本地隱身)
│   ├── rb-draft/SKILL.md                  # [階段1] 需求草稿 (30秒心智圖 + Mermaid + 確認關卡)
│   ├── rb-grill/SKILL.md                  # [階段2] 批次多輪邊界拷問 (題號前燈號 ❓/✅/🔄/⏭️)
│   ├── rb-to-spec/SKILL.md                # [階段3] 公私分流、Base Branch 記錄與 Flash 友善拆單 (-a/-b)
│   ├── rb-implement/SKILL.md              # [階段4] 工頭派工編排、事件喚醒鐵律與 2 次退回熔斷
│   ├── rb-tdd/SKILL.md                    # [階段4a] 實作 AI 紅綠燈開發 (僅測約定 Seams + 3 次失敗熔斷)
│   ├── rb-arch-update/SKILL.md            # [階段4b] 架構藍圖同步更新
│   ├── rb-code-review/                    # [階段4c] 獨立唯讀審核員 (三軸快篩 + 雙層審查報告: 400字摘要 & 完整問題明細)
│   │   ├── SKILL.md
│   │   └── smells.md                      # Fowler 12 項程式碼壞味道基線 (漸進式揭露附檔)
│   ├── rb-quick/SKILL.md                  # [快速通道] 三種輕量入口 + 強制收尾三守門員
│   ├── rb-merge/SKILL.md                  # [階段5] 先在任務 Worktree merge Base 解衝突測試，再 --no-ff 合併
│   └── rb-cleanup/SKILL.md                # [階段6] 安全防呆檢查、切回主 Repo 與移除 Worktree
└── tests/
    └── validate-skills.ps1                # PowerShell 自動化結構與技能契約驗證腳本
```

---

## 三、核心模組介面與設計契約

### 1. 標準範本模組（`templates/`）
- **職責**：提供 `rb-root-init` 與 `rb-project-init` 冪等複製的標準骨架。
- **核心契約**：
  - 範本內嚴禁出現特定使用者的個人路徑（如 `C:\Users\abcd4`、`D:\orca\MyWorkspace`）。
  - 統一使用標準佔位符：`<WorkspaceRoot>`（個人工作站根目錄）、`<ProjectName>`（主 Repo 名稱）、`<MainRepoPath>`（主 Repo 路徑）、`<BaseBranch>`（來源基準分支）、`<TaskBranch>`（任務分支）、`<NewWorktreePath>` / `<TargetWorktreePath>`（任務 Worktree 路徑）。

### 2. 全域與專案初始化技能（`skills/rb-root-init`、`skills/rb-project-init`）
- **職責**：將新機器或新專案一鍵接入 `redbean-flow` 雙軌開發工作流。
- **核心契約**：
  - **冪等保護**：任何已存在的目錄或檔案皆不得直接強制覆蓋；若檔案已存在，必須先展示 Diff 並取得使用者確認。
  - **主 Repo 名稱偵測**：`rb-project-init` 一律透過 `git worktree list` 第一行（Main Worktree）取得 `<ProjectName>`，避免誤用分支 worktree 資料夾名稱。
  - **雙模式版控支援**：模式 A 納入 Git 版控；模式 B 寫入 `.git/info/exclude` 達成跨 Worktree 本地隱身。

### 3. 全流程 12 支核心開發技能（`skills/rb-*/`）
- **職責**：涵蓋雙軌開發工作流的所有階段（階段 0 初始化、階段 1~3 思考拆單、階段 4 多代理派工與 TDD 審核、快速微調通道、階段 5~6 合併與收尾）。
- **核心契約**：
  - 每支 `SKILL.md` 皆具備合法 YAML Frontmatter（`name`、`description`）與每個步驟明確的 **`完成條件（Completion Criterion）`**。
  - `rb-code-review` 採用漸進式揭露（Progressive Disclosure）將 Fowler 12 項程式碼壞味道基線拆分至同目錄附檔 `smells.md`，並強制唯讀、產出雙層審查報告（對話窗貼 400 字內三軸摘要，`審核/YYYY-MM-DD-<摘要>-review.md` 存完整詳細問題清單含檔案位置、行號、嚴重程度與修改建議）交由人類裁決（不自動退回重派）。
  - `rb-implement` 強制遵守 **Orca 事件喚醒鐵律**（啟動 Worker 後立刻結束回合，禁止輪詢/sleep）與 **3 次 / 2 次失敗熔斷機制**。

### 4. 自動化驗證模組（`tests/validate-skills.ps1`）
- **職責**：在零外部相依的 PowerShell 環境下，驗證檔案結構、12 支技能 YAML frontmatter、步驟完成條件（Completion Criterion）、`smells.md` 基線與無硬編碼路徑契約。
- **執行方式**：`powershell -NoProfile -File ./tests/validate-skills.ps1`（退出碼 `0` 代表全綠通過）。
