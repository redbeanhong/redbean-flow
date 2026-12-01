# Spec (-c)：redbean-flow 多代理派工、TDD、藍圖同步與獨立審核技能（階段 4）

- **規格編號**：`2026-11-28-redbean-flow架構設計-c`
- **子單定位**：實作階段 4 的四支核心開發與品管技能——工頭派工編排（`rb-implement`）、紅綠燈測試驅動開發（`rb-tdd`）、架構藍圖同步（`rb-arch-update`）、以及獨立唯讀總審核（`rb-code-review` + `smells.md`）。

---

## Problem Statement

在多代理派工開發階段，常見以下痛點：
1. 平價實作模型（`deepseek-v4.1-flash`）遇到複雜測試失敗時，容易陷入「改 A 壞 B、無限重試」的死迴圈；或者測試綁死內部私有實作、寫出同義反覆的假測試。
2. 若讓小模型在每張子單結束時順手改 `doc/arch/` 藍圖，容易因半成品視野不足而反覆翻修、品質不佳。
3. 若由工頭自己兼任最終 Code Review，既加重工頭負擔又缺乏獨立客觀視角；而若審核員標了紅燈就自動退回重派，遇到「邊界認定差異（審核員覺得超界，但人類覺得合理）」時反而會把好程式碼改壞或浪費時間。

## Solution

建立 `rb-implement`、`rb-tdd`、`rb-arch-update` 與 `rb-code-review`（含 `smells.md` 漸進式揭露附檔），落實：
1. **3 次失敗熔斷機制**：實作 AI 單一子單連敗 3 次即停手回報；工頭退回達 2 次仍失敗則設看板為 `needs-you` 請人類裁決。
2. **分工明確**：實作 AI（Flash）專注 `rb-tdd` 寫程式與測試；所有子單完成後，由工頭（Argon）統一執行一次 `rb-arch-update` 更新藍圖並 Commit。
3. **獨立唯讀審核員 + 交人類裁決**：工頭透過 `orca orchestration worker-start` 另開獨立的審核員 AI Session 執行 `rb-code-review`，強制唯讀、產出 400 字內三軸極簡審查包，**不自動退回重派**，直接貼出報告並切 `in-review` 由人類決定是否需要微調或重派。

## User Stories

1. As a coordinator agent (工頭) running `rb-implement`, I want to create an isolated worktree from the handoff file's `來源基準分支 (Base Branch)`, move and commit `specs/YYYY-MM-DD-<摘要>-*.md`, and dispatch worker sessions sequentially for `-a`, `-b` while archiving completed handoff files to `待派工/結束/`.
2. As a worker agent (實作 AI) running `rb-tdd`, I want to write tests strictly at pre-agreed Seams in vertical red-green slices, avoid the 3 testing anti-patterns, and trigger a circuit breaker if tests still fail after 3 consecutive fix attempts.
3. As a coordinator agent, after all sub-specs (`-a`, `-b`...) are committed, I want to run `rb-arch-update` once to sync `doc/arch/` with any module/interface changes before launching the final code review.
4. As an independent reviewer agent running `rb-code-review`, I want to perform a read-only 3-axis check (`Spec`, `Iron Rules + Fowler Smells`, `Security & Crash`) on `git diff <BaseBranch>...HEAD`, consult `smells.md` via progressive disclosure, and output a <400-word review package for the human without modifying any files or auto-triggering re-dispatch.

## Implementation Decisions

### 1. `skills/rb-implement/SKILL.md`（階段 4-工頭派工與編排）
- **雙階段角色觸發**：
  - **步驟 A（在討論基地對架構師 AI 喊「派工」時）**：
    1. 讀取 `<WorkspaceRoot>/<ProjectName>_Doc/待派工/` 第一層交接檔，確認 `來源基準分支 (Base Branch)`（若無則取當前分支）。
    2. 基於該基準分支執行 `orca worktree create --name <任務名稱> --base-branch <BaseBranch> --branch <TaskBranch> --no-parent --json` 取得 `<NewWorktreePath>`（`<TaskBranch>` 依 `rb-flow.yml` 的 `branch_pattern` 組成）。
    3. 將 `specs/YYYY-MM-DD-<摘要>-*.md` 移入 `<NewWorktreePath>/specs/`（保持討論基地乾淨）並 Commit（若為模式 B 隱身模式則保留於新 Worktree 不強制推遠端）。
    4. 依 `<ProjectName>_Doc/README.md` 配置啟動派工工頭 Session（`orca agent launch --worktree "path:<NewWorktreePath>" ...`）。
  - **步驟 B（派工工頭 Session 啟動後自動執行）**：
    1. 更新看板狀態：`orca worktree set --worktree current --workspace-status in-progress`。
    2. 讀取 `待派工/` 第一層交接檔，依相依順序（`-a` ➔ `-b`...）透過 `orca orchestration worker-start --environment local --worktree current --agent <agent>` 啟動實作 AI（不加 `--keep-open`；若 `--agent opencode2` 不支援啟動時帶 `--model`/`--effort` 則省略之）執行 `rb-tdd`。
    3. **Orca 事件喚醒鐵律（Event-driven Wake）**：
       - 工頭執行 `worker-start` 成功啟動實作 AI 後，**必須立刻結束當前對話回合（End your turn），嚴禁在 Shell 裡寫迴圈輪詢（Poll / sleep）或自行呼叫 plain `check` 搶走信箱訊息**。當實作 AI 完成並呼叫 `worker_done`（或異常觸發 `escalation`）時，Orca 會自動發送訊息喚醒工頭。
    4. **被喚醒後的驗收與 2 次退回熔斷**：
       - 每當工頭被 Orca 的 `worker_done` 喚醒後，工頭檢查「自動化測試是否全綠」與「Git 是否已 Commit 乾淨」。
       - 若通過：將該張交接檔移入 `待派工/結束/`，緊接著啟動下一張子單（並再次結束回合等待喚醒）。
       - 若實作 AI 觸發 3 次失敗熔斷或驗收未過：工頭最多退回重派 **2 次**；若達 2 次仍失敗，立刻停止派工，執行 `orca worktree set --worktree current --workspace-status needs-you --unread` 並附上失敗摘要請人類裁決。
    5. **工頭統一更新藍圖**：當所有子單皆完成並歸檔至 `待派工/結束/` 後，由**工頭親自執行一次 `rb-arch-update`** 更新 `doc/arch/` 並 Commit。
    6. **啟動獨立審核員 AI**：工頭透過 `orca orchestration worker-start --environment local --worktree current` 啟動**全新的獨立審核員 Session** 執行 `rb-code-review`（啟動後同樣結束回合等待 Orca 喚醒）。
    7. **貼出審查包並通知人類**：工頭被喚醒並取得獨立審核員產出的 400 字審查包後，**不論審查包內是綠燈、黃燈或紅燈，皆不自動退回重派**，直接將審查包貼在工頭對話窗，並執行 `orca worktree set --worktree current --workspace-status in-review --unread`，交由人類測試與決定是否要微調或重新派工。

### 2. `skills/rb-tdd/SKILL.md`（階段 4a-實作 AI 紅綠燈開發，吸收 Matt Pocock `tdd`）
- **角色定位**：由實作 AI（Worker）執行，**只負責依子單 Spec 寫程式與測試，不負責改 `doc/arch/` 藍圖**。
- **核心規則**：
  1. **事前必讀**：專案 `rb-iron-rules`、`doc/arch/README.md` 與本次指定的子單 `specs/YYYY-MM-DD-<摘要>-x.md`。
  2. **僅在預先約定的 Seams 寫測試（Test only at pre-agreed seams）**：只測試 Spec 約定的公開介面行為，不測內部私有實作。
  3. **禁止三大測試反模式（Anti-patterns）**：
     - **Implementation-coupled**：綁死內部細節或私有方法，重構即壞。
     - **Tautological**：同義反覆（把實作算式照抄一遍當 expect），永遠不會紅燈的假測試。
     - **Horizontal slicing**：先一口氣寫完所有測試才寫實作。強制採用**垂直切片（Vertical slices / Tracer bullet）**：`一個失敗測試 (Red) ➔ 最小實作通過 (Green) ➔ 重複`。
  4. **3 次連續失敗熔斷機制（Circuit Breaker）**：在同一張子單中，若連續修改 **3 次** 仍無法讓自動化測試通過，必須立刻停止盲目修改，保留錯誤訊息與原因回報給工頭。
  5. **完成條件**：該子單所有約定 Seams 測試與專案自動化測試全綠，且工作區變更已 Commit 乾淨。

### 3. `skills/rb-arch-update/SKILL.md`（階段 4b-架構藍圖同步）
- **執行者**：在標準通道由**派工工頭（Coordinator）**於所有子單完成後統一執行一次；在 `rb-quick` 快速通道由當前執行修改的 AI 於收尾守門員階段執行。
- **步驟**：
  1. 檢查本次變更（`git diff <BaseBranch>...HEAD`）是否新增、刪除或修改了模組職責、公開介面、資料表或目錄結構。
  2. 若有影響：同步更新 `doc/arch/README.md` 或對應的 `doc/arch/<模組>.md` 並執行 Git Commit。
  3. 若純屬內部實作或局部樣式微調、不影響架構藍圖：明確輸出「經檢查無需更新 `doc/arch/` 藍圖」。

### 4. `skills/rb-code-review/SKILL.md` 與 `skills/rb-code-review/smells.md`（階段 4c-獨立唯讀審核員）
- **吸收 Matt Pocock `code-review` 與 `writing-great-skills` 漸進式揭露（Progressive Disclosure）**：
  - **`skills/rb-code-review/smells.md`**：存放 **Fowler 12 項程式碼壞味道基線（Code Smells Baseline）** 完整判準與修正方向（Mysterious Name、Duplicated Code、Feature Envy、Data Clumps、Primitive Obsession、Repeated Switches、Shotgun Surgery、Divergent Change、Speculative Generality、Message Chains、Middle Man、Refused Bequest），並聲明兩條鐵律：1. **專案鐵則優先（The repo overrides）**；2. **壞味道屬於判斷建議（Judgement call）**。
  - **`skills/rb-code-review/SKILL.md`**：
    1. **強制唯讀（Read-Only）**：審核員嚴禁修改任何專案檔案或執行 git commit。
    2. **鎖定比較基準**：對整個任務分支執行 `git diff <BaseBranch>...HEAD` 與 `git log <BaseBranch>..HEAD --oneline`。
    3. **三軸快篩**：
       - **軸 1：規格達成度（Spec Axis）**——核對 `specs/YYYY-MM-DD-<摘要>-*.md`，檢查是否有漏做、做錯、或超出規格範圍（Scope Creep）。
       - **軸 2：專案鐵則與壞味道（Iron Rules & Smells Axis）**——核對 `.opencode/skills/rb-iron-rules/SKILL.md`、`doc/arch/` 藍圖是否已同步，並透過 Context Pointer 讀取同目錄的 [`smells.md`](smells.md) 檢查 12 項壞味道。
       - **軸 3：資安與致命風險（Security & Crash Axis）**——檢查寫死機密/Token、未驗權限 Auth、Injection/XSS、明顯 Null Crash 或資源未釋放。
    4. **產出 400 字以內「一頁式極簡審查包」並直接交還（不自動觸發重派）**：
       - 明確規定審核員**只負責產出客觀報告**，不負責派工或要求重改；因為邊界問題（如 Scope Creep 認定）需由人類最終拍板。

### 5. 更新自動化驗證腳本 `tests/validate-skills.ps1`
- 擴充 `tests/validate-skills.ps1`，驗證 `rb-implement`、`rb-tdd`、`rb-arch-update`、`rb-code-review` 的 `SKILL.md` 以及 `skills/rb-code-review/smells.md` 皆存在且符合上述規範。

## Testing Decisions

- **Testing Seam**：執行 `powershell -NoProfile -File ./tests/validate-skills.ps1` 驗證階段 4 所有技能檔與 `smells.md` 附檔。
- **必測行為**：
  1. `rb-implement/SKILL.md`、`rb-tdd/SKILL.md`、`rb-arch-update/SKILL.md`、`rb-code-review/SKILL.md`、`rb-code-review/smells.md` 皆存在且格式合法。
  2. `rb-tdd/SKILL.md` 包含 Seams、三大反模式（Implementation-coupled、Tautological、Horizontal slicing）與 3 次失敗熔斷規則。
  3. `rb-code-review/SKILL.md` 包含唯讀限制、三軸快篩、400 字審查包格式、指向 `smells.md` 的連結，以及「不自動退回重派，交由人類裁決」規範。
  4. `rb-code-review/smells.md` 完整包含 Fowler 12 項壞味道基線。

## Out of Scope

- 快速通道（`rb-quick`）與合併/回收技能（`rb-merge`、`rb-cleanup`）屬於子單 `-d`。
