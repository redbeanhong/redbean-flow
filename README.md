# redbean-flow：Orca 多代理工作流與跨 Agent 技能包

> 📌 **Version**: `v2.0.0` | **Orca Compatibility**: `Orca >= 1.4.271` | **License**: MIT

一套建立於 **Orca 多代理調度平台**之上的 AI 軟體工程工作流 Plugin。

透過標準化 Skills 與多 Agent 協作機制，將**需求分析、規格確認、任務拆解、測試驅動實作、獨立審查與 Git 整合**串接成完整的開發生命週期。

`redbean-flow` 專注於定義**「如何與 AI 協作開發軟體」**，Orca 則負責**「如何調度與管理不同的 Coding Agent」**。

讓工程師保有決策權，同時將可重複的工程流程交由 AI 協作執行。

---

## ⚡ 30 秒心智圖（核心概念一眼看懂）

1. **Orca 原生調度 + 跨 Agent 自由混搭**：
   - 原生整合 `orca worktree`（工作區隔離與看板狀態）、`orca agent launch`（啟動派工工頭）與 `orca orchestration`（多代理派工與事件喚醒）。
   - 四大角色（架構師 Architect、派工工頭 Coordinator、實作工程師 Worker、獨立審核員 Reviewer）可自由指定不同的 `--agent`、`--model` 與 `--effort`。
2. **公私分流與平價高速模型（Flash）最佳化**：
   - 將「人類與架構師 AI 的前期思考過程（個人工作區 `<WorkspaceRoot>/<ProjectName>_Doc`）」與「團隊 Repo 的正式規格與架構（`specs/`、`doc/arch/`）」徹底分流。
   - 同時支援 **模式 A（團隊共享模式）** 與 **模式 B（`.git/info/exclude` 本地隱身模式，不污染公司遠端 Git）**。
   - 針對平價高速模型（如 `deepseek-v4.1-flash`）最佳化垂直切片拆單粒度（`-a`、`-b`）、3 次連續失敗熔斷機制，以及「球員 / 裁判分離」的獨立唯讀雙層審查報告。
3. **四大專案支柱**：
   - **鐵則（Iron Rules）** ➔ **【怎麼寫】**（開發規範、禁忌、自動化測試指令）
   - **藍圖（Architecture）** ➔ **【目前怎樣】**（模組現況快查表、ADR 架構決策）
   - **程式碼（Code）** ➔ **【實際是怎樣】**（唯一事實準則 Single Source of Truth）
   - **規格（Spec）** ➔ **【這次要完成什麼】**（單次任務目標、User Stories 與測試邊界 Seams）
4. **雙軌彈性開發流水線（標準通道 + `rb-quick` 快速通道）**：
   - **標準通道（大功能 / 複雜變更）**：`rb-draft`（草稿確認）➔ `rb-grill`（批次多輪拷問）➔ `rb-to-spec`（公私轉換與拆單 `-a/-b`）➔ `rb-implement`（工頭開 Worktree 依序派發 `rb-tdd`，全部完成後執行 rb-arch-update，再由獨立審核員 `rb-code-review` 總審）➔ `rb-merge` ➔ `rb-cleanup`。
   - **快速通道 `rb-quick`（小微調 / 多個小修改）**：支援「草稿確認後直通 `rb-quick`」、「In-Review 驗收微調」或「日常單一小修」，免拷問與免拆單，但強制綁定**收尾三守門員（鐵則核對 + 自動化測試全綠 + `rb-arch-update` 藍圖同步檢查）**。

---

## 🚀 快速安裝與啟動（Quick Start）

### 環境需求
- **Orca 多代理調度平台**：`Orca >= 1.4.271`（可透過 `orca --version` 確認）
- **支援的 Coding Agent**：OpenCode、Claude Code、Codex、Cursor 等

### 安裝與初始化步驟
1. **Clone 本專案**：
   ```powershell
   git clone https://github.com/redbeanhong/redbean-flow.git
   cd redbean-flow
   ```
2. **執行全域工作站初始化（首次設定電腦時執行一次）**：
   在 AI Agent 對話中載入或指向 `skills/rb-root-init/SKILL.md`（或對 AI 說「執行 `rb-root-init`」），依引導完成個人工作區 `<WorkspaceRoot>` 與跨 Agent 全域技能目錄連結（Junction / Symlink）設定。
3. **自動載入專案 README（由 `rb-root-init` 安裝）**：
   `rb-root-init` 會安裝 Claude Code 的 `SessionStart` hook 與 opencode plugin，讓每個新 Session 自動把 `<WorkspaceRoot>/<ProjectName>_Doc/README.md` 注入 context；若 context 裡沒有它，才需要手動讀取，並可執行 `rb-root-init` 檢查安裝。
4. **將任意專案接入工作流**：
   切換至目標程式碼專案目錄，對 AI 說「執行 `rb-project-init`」，即可自動選擇 **模式 A（團隊共享）** 或 **模式 B（本地隱身）** 完成初始化。
5. **執行本專案結構與技能契約自動化測試**：
   ```powershell
   powershell -NoProfile -File ./tests/validate-skills.ps1
   ```

---

## 🗺️ 整體工作流 Mermaid 流程圖

```mermaid
flowchart TD
    subgraph 階段1與2_個人工作區思考 ["個人工作區 (&lt;WorkspaceRoot&gt;/&lt;ProjectName&gt;_Doc)"]
        U[使用者提出需求] -->|"一般需求 / 多個小修改"| D["1. rb-draft<br/>產出草稿 (含30秒心智圖+Mermaid流程圖)<br/>草稿/YYYY-MM-DD-摘要.md"]
        D --> DA{使用者確認草稿?<br/>Draft Approval Gate}
        DA -- 修改 --> D
        DA -- "草稿確認，進入拷問" --> G["2. rb-grill<br/>批次多輪邊界拷問 (❓/✅/🔄/⏭️)<br/>拷問/YYYY-MM-DD-摘要.md"]
        G -- 發現核心假設錯誤 --> D
    end

    subgraph 快速通道_小修與微調 ["⚡ 快速通道 rb-quick (免拷問 / 免正式拆單)"]
        U -->|"單一小微調 / In-Review 修補"| Q["rb-quick 快速實作<br/>(直接依口述、已確認草稿或 review.md 行號修改)"]
        DA -- "草稿確認，走快速通道" --> Q
    end

    subgraph 階段3_公私文件轉換 ["3. rb-to-spec (公私分流與 Flash 友善拆單)"]
        G -- "所有問題已確認 (0 待回答)" --> S["垂直切片拆單 (-a, -b...) + 約定 Seams"]
        S --> P_SPEC["團隊 Repo: specs/<br/>YYYY-MM-DD-摘要-a.md<br/>YYYY-MM-DD-摘要-b.md"]
        S --> P_HAND["個人工作區: 待派工/<br/>YYYY-MM-DD-摘要-a.md (含 Base Branch & 相依性)<br/>YYYY-MM-DD-摘要-b.md"]
        S -. 重大技術取捨 .-> P_ADR["團隊 Repo: &lt;arch_dir&gt;/adr/<br/>NNNN-決策名稱.md"]
    end

    subgraph 階段4至6_Orca多代理派工與收尾 ["4~6. 實作、強制收尾守門員與合併回收"]
        P_HAND --> M["4. 派工工頭 (rb-implement)<br/>基於 Base Branch 建新 Worktree & Commit Specs"]
        M --> W["4a. 實作 AI (rb-tdd)<br/>依序開發子單 -a, -b (僅在約定 Seams 寫測試)<br/>單一子單連敗 3 次熔斷；工頭退回 2 次設 needs-you"]
        W --> ARCH["4b. 工頭執行 rb-arch-update<br/>依 arch_dir 更新藍圖（arch_maintain: false 時略過）"]
        Q --> ARCH
        ARCH --> AUDIT["4c. 另開獨立審核員 AI (rb-code-review)<br/>對 git diff BaseBranch...HEAD 唯讀三軸快篩:<br/>1. 規格 (Spec) 2. 鐵則與壞味道 (smells.md) 3. 資安風險<br/>產出雙層審查報告 (400字極簡摘要 + 詳細問題清單)<br/>不自動退回重派"]
        AUDIT --> REV["對話窗貼出 400 字摘要 & 完整明細存於 審核/review.md<br/>更新看板為 in-review 由人類裁決"]
        REV -- "人類決定依 review.md 明細微調" --> Q
        REV -- "人類驗收通過: 合併" --> MERGE["5. rb-merge (合併回基準分支)<br/>先 pull --ff-only 同步遠端 Base ➔ 任務 Worktree merge Base + 解衝突 + 跑測試<br/>➔ Base Worktree 執行 git merge --no-ff 任務分支<br/>(設為 completed，絕不自動 git push)"]
        MERGE -- "人類 push 後下令收掉工作區" --> CLEAN["6. rb-cleanup (收掉工作區)<br/>防呆檢查已合併且乾淨 ➔ 主 Repo 開分頁 ➔ orca worktree rm --delete-branch"]
    end
```

---

## 一、四大支柱與公私檔案分流表

| 支柱 / 文件類型 | 定位與回答的問題 | 存放位置 | 檔名規範 |
| :--- | :--- | :--- | :--- |
| **需求草稿 (Draft)** | 初步方案、30 秒心智圖、Mermaid 流程圖 | **個人工作區** `<WorkspaceRoot>/<ProjectName>_Doc/草稿/` | `YYYY-MM-DD-<摘要>.md` |
| **拷問紀錄 (Grill)** | 邊界條件、例外處理、批次多輪 QA 問答過程 | **個人工作區** `<WorkspaceRoot>/<ProjectName>_Doc/拷問/` | `YYYY-MM-DD-<摘要>.md` |
| **待派工交接 (Handoff)** | 對應 Spec 路徑、來源基準分支 (Base Branch)、相依性 | **個人工作區** `<WorkspaceRoot>/<ProjectName>_Doc/待派工/` | `YYYY-MM-DD-<摘要>-a.md` |
| **總審審查報告 (Review)** | 獨立審核員雙層報告（上半部 400 字三軸摘要 + 下半部詳細問題清單，合併時歸檔至 `審核/結束/`） | **個人工作區** `<WorkspaceRoot>/<ProjectName>_Doc/審核/` | `YYYY-MM-DD-<摘要>-review.md` |
| **1. 鐵則 (Iron Rules)** | **【怎麼寫】** 開發規範、命名、自動化測試指令 | **團隊 Repo** `.opencode/skills/rb-iron-rules/SKILL.md`（預設值，可由 `rb-flow.yml` 的 `iron_rules` 覆蓋） | `SKILL.md` |
| **2. 藍圖 (Architecture)** | **【目前怎樣】** 模組功能快查表、架構用法、ADR | **團隊 Repo** `doc/arch/`（預設值，可由 `rb-flow.yml` 的 `arch_dir` 覆蓋；`arch_maintain: false` 時 rb 不建立、不維護）與 `doc/arch/adr/` | `README.md` / `<模組>.md` |
| **3. 程式碼 (Code)** | **【實際是怎樣】** 唯一事實準則 (Single Source of Truth) | **團隊 Repo** 專案程式碼目錄 | 依專案語言規範 |
| **4. 正式規格 (Spec)** | **【這次要完成什麼】** 問題、User Stories、實作與 Testing Seams | **團隊 Repo** `specs/`（預設值，可由 `rb-flow.yml` 的 `spec_dir` 覆蓋） | `YYYY-MM-DD-<摘要>-a.md` |

---

## 二、Orca 多代理調度四大角色表

全域預設在 `<WorkspaceRoot>/_Global_Doc/rb-flow.yml`，各專案在 `<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml` 只寫要覆蓋的差異：

| 角色名稱 | 負責階段與技能 | Orca 調度參數範例（預設配置） | 可替換配置範例 |
| :--- | :--- | :--- | :--- |
| **1. 架構師 (Architect)** | 主 Repo / 討論基地：`rb-draft`、`rb-grill`、`rb-to-spec` | 使用者當前開啟的對話 Session（如 `opencode` 或 `claude`） | 任意主力推理模型（Claude Opus / Sonnet、GPT-5.4、Gemini Pro） |
| **2. 派工工頭 (Coordinator)** | 新 Worktree 控場：`rb-implement`、`rb-arch-update`、`rb-merge`、`rb-cleanup` | `--agent opencode --model opencode-go/gemini-4-argon` | `--agent claude --model claude-sonnet-4-6` |
| **3. 實作工程師 (Worker)** | 寫程式與測試：`rb-tdd`（單一子單連敗 3 次熔斷回報） | `--agent opencode --model opencode-go/deepseek-v4.1-flash` | `--agent codex` 或其他高性價比 Coding 模型 |
| **4. 獨立審核員 (Reviewer)** | 最終唯讀總審：`rb-code-review`（對話窗貼 400 字摘要，`審核/` 存完整問題明細交人類裁決） | **一律另開獨立 Worker Session**（`--agent opencode --model opencode-go/gemini-4-argon`） | 指定高階模型獨立唯讀審查 Diff 與測試結果 |

---

## 三、設定與專案覆蓋（`rb-flow.yml` 契約）

- **全域設定**：`<WorkspaceRoot>/_Global_Doc/rb-flow.yml`，包含全部鍵，是所有專案的預設值。
- **專案設定**：`<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml`，**只寫要覆蓋全域的鍵**；沒寫的鍵一律沿用全域值。
- **合併順序**：專案 > 全域 > 內建預設；`roles`、`skills` 以子鍵為單位覆蓋。
- **主要鍵**：
  - `roles.coordinator` / `roles.worker` / `roles.reviewer`：各角色 Session 的 Orca 參數（`--agent`、`--model`）。
  - `git_naming_language`：Worktree 命名與 Commit 訊息語言（`zh-TW` / `en`）。
  - `default_base_branch`：`rb-to-spec` 偵測不到分支時的 fallback。
  - `branch_pattern` / `version_from_base`：`rb-implement` 組派工分支名稱的格式（預設 `<Type>/<Version>/<TaskName>`）與從 BaseBranch 擷取版本段的 regex（預設 `^rel/([^/]+)/`）；BaseBranch 是 `default_base_branch` 時不帶版本段。
  - `vcs_mode`：`A`（團隊共享）或 `B`（`.git/info/exclude` 本地隱身），一律寫在專案設定。
  - `iron_rules` / `spec_dir`：鐵則與正式規格的位置，相對於專案 repo 根目錄。
  - `arch_maintain` / `arch_dir`：是否由 rb 建立並維護藍圖（預設 `true`）與藍圖目錄（預設 `doc/arch/`，相對於專案 repo 根目錄、以 `/` 結尾）；索引固定 `<arch_dir>/README.md`、ADR 固定 `<arch_dir>/adr/`；`arch_maintain: false` 時 rb 只讀不寫（不建立、不更新、不寫 ADR）。
- **`skills.*` 的 `default` 與 `extend`**：
  - `mode: default`：照技能原文執行。
  - `mode: extend`：用 `use:` 指向單一規則檔（預設相對於專案 repo 根目錄；以 `<ProjectName>_Doc/` 開頭時相對於 `<WorkspaceRoot>`，給不進共用 repo 的個人規則用；也可寫絕對路徑），該檔**只能加規則，不能改技能步驟、產出物與檔案位置**；規則衝突以該檔為準。
  - `mode` 其他值或 `use:` 檔案不存在時，一律停止並回報，不退回預設值。

---

## 四、v1 → v2 遷移

v2 把設定從 README 移到 `rb-flow.yml`、範本拆成 `_Global_Doc` 與 `_Project_Doc`，並改成「只寫差異」。從 v1 升級時依序執行：

1. 更新 redbean-flow 到 `v2.0.0`。
2. 執行 `rb-root-init`，建立 `<WorkspaceRoot>/_Global_Doc/rb-flow.yml` 全域設定。
3. 到各專案執行 `rb-project-init`。偵測到舊格式工作區（`README.md` 有四大角色設定表、卻沒有 `rb-flow.yml`）時會進入遷移：把與全域不同的值抽進 `rb-flow.yml` 並標註 `# v1 遷移`，README 只留專案補充段落，展示 Diff 經同意後才寫入。
4. 遷移後再跑一次 Step 0，確認不再被舊格式檢查擋下。
5. 確認無誤後，手動刪除舊的 `<WorkspaceRoot>/_模板_Doc`（v2 不再使用）。

---

## 五、12 支 `rb-*` 核心技能總覽

| 技能名稱 | 階段定位 | 核心職責與安全護欄 |
| :--- | :--- | :--- |
| **`rb-root-init`** | 0. 全域工作站初始化 | 設定 `<WorkspaceRoot>` 與四大角色模型配置；冪等建立 `_Global_Doc`（含 `rb-flow.yml` 與口令對照表）；建立跨 Agent 全域技能目錄連結（Junction / Symlink）。 |
| **`rb-project-init`** | 0. 單一專案初始化 | 以 `git worktree list` 第一行偵測 `<ProjectName>`；從 `_Project_Doc` 建骨架、只把差異寫進專案 `rb-flow.yml`、只建立沒被覆蓋的四大支柱；偵測 v1 舊工作區時進入遷移流程；支援 **模式 A（團隊共享）** 與 **模式 B（`.git/info/exclude` 本地隱身）**。 |
| **`rb-draft`** | 1. 需求草稿 | 產出含「⚡ 30 秒心智圖」與 Mermaid 流程圖的草稿；設硬性確認關卡（Draft Approval Gate）。 |
| **`rb-grill`** | 2. 邊界拷問 | 批次多輪出題，題號前放置狀態燈號（`❓`、`✅`、`🔄`、`⏭️`）與程式碼查證後的 AI 推薦方案；支援核心假設錯誤時退回草稿。 |
| **`rb-to-spec`** | 3. 公私轉換與拆單 | 記錄來源基準分支（Base Branch）；依垂直切片拆分為 Flash 友善的 `-a`、`-b` 子單並預先確認 Testing Seams；自動歸檔草稿與拷問至 `結束/`。 |
| **`rb-implement`** | 4. 工頭派工編排 | 建立新 Worktree 並 Commit Specs；啟動工頭依序派發子單給實作 AI（嚴守 Orca 事件喚醒鐵律）；工頭驗收退回 2 次失敗即設 `needs-you` 熔斷。 |
| **`rb-tdd`** | 4a. 紅綠燈實作 | 實作 AI 僅在約定 Seams 採垂直切片（Red ➔ Green）寫測試與實作；禁止三大測試反模式；單一子單連續 3 次測試失敗即熔斷回報。 |
| **`rb-arch-update`** | 4b. 架構藍圖同步 | 所有子單完成後由工頭執行 `git diff <BaseBranch>...HEAD`，依 `arch_dir` 更新藍圖；`arch_maintain: false` 時略過（未啟用藍圖維護）。 |
| **`rb-code-review`** | 4c. 獨立唯讀總審 | 另開獨立審核員 Session，針對 `git diff <BaseBranch>...HEAD` 與 `smells.md`（Fowler 12 項壞味道基線）做唯讀三軸快篩；**對話窗維持 400 字內極簡摘要，完整詳細問題清單（含嚴重度、檔案位置、行號、建議）寫入 `審核/YYYY-MM-DD-<摘要>-review.md`**，交人類裁決（不自動退回重派）。 |
| **`rb-quick`** | ⚡ 快速微調通道 | 支援草稿直通車、In-Review 微調（可對照 `review.md` 行號精準修補）、日常小修三種入口；免拷問與免拆單，強制綁定「鐵則 + 自動化測試全綠 + `rb-arch-update` 藍圖同步（`arch_maintain: false` 時略過）」三守門員。 |
| **`rb-merge`** | 5. 合併回基準分支 | 先 `pull --ff-only` 同步遠端 `<BaseBranch>`（失敗即停下回報），再在任務 Worktree merge `<BaseBranch>` 並依五步法解衝突與重跑測試；再到 `<BaseBranch>` 執行 `git merge --no-ff <TaskBranch>`；絕不自動 `git push`。 |
| **`rb-cleanup`** | 6. 收掉工作區 | 硬性防呆檢查已合併且工作區乾淨；用 `orca terminal create` 在主 Repo 開「收掉工作區」分頁，由 `remove-worktree.ps1` 執行 `orca worktree rm --delete-branch` 並顯示進度（Orca 1.4.287 起禁止從目標 Worktree 自己的 session 刪除自己）。 |

---

## 六、授權與致謝 (License & Credits)

本專案採用 [MIT License](./LICENSE) 開源授權。

- **靈感與改寫來源**：本專案中部分技能（如 `rb-grill`、`rb-to-spec`、`rb-tdd`、`rb-code-review`、`rb-merge` 等）之設計概念與流程框架，參考並改寫自 [Matt Pocock](https://github.com/mattpocock) 的開源專案 [`mattpocock/skills`](https://github.com/mattpocock/skills)（MIT License）。
- **本專案改造範圍**：針對 **Orca 多代理 IDE 調度**、**公私工作區分流**、**平價高速模型（Flash）拆單與熔斷機制** 進行架構重組，並以繁體中文重新設計所有技能指令與自動化測試。
