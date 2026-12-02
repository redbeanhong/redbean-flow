---
name: rb-implement
description: 當使用者在討論基地說出「派工」，或當新 Worktree 的派工工頭（Coordinator）Session 被啟動時使用。負責基於交接檔的「來源基準分支 (Base Branch)」建立隔離 Worktree、依交接檔的「對應 Spec 路徑」搬移並 Commit 規格、啟動工頭 Session；工頭依相依順序（-a -> -b...）派發 rb-tdd 給實作 AI，嚴守「Orca 事件喚醒鐵律（禁止輪詢/sleep）」與「2 次退回熔斷機制」，全部子單完成並歸檔至 待派工/結束/ 後，由工頭統一執行一次 rb-arch-update 更新藍圖，最後另開獨立審核員 Session 執行 rb-code-review 並將 400 字審查包直接交由人類裁決（in-review）。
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

# `rb-implement`：多代理工頭派工與編排技能（階段 4）

本技能採用**雙階段角色觸發**設計，串聯「討論基地架構師 AI」與「新 Worktree 派工工頭 AI（Coordinator）」，確保多代理開發過程具備嚴格的分支隔離、事件驅動喚醒、失敗熔斷保護與獨立客觀審核。

---

## 階段一（步驟 A）：在討論基地對架構師 AI 喊「派工」時執行

當使用者在討論基地完成 `rb-to-spec` 並說出「**派工**」時，討論基地的 AI 依序執行以下 4 個動作：

### 1. 確定本次的交接檔清單並確認 `來源基準分支 (Base Branch)`
- **確定交接檔清單 `<HandoffList>`**：以這次 `rb-to-spec` 產出的 `YYYY-MM-DD-<摘要>-*.md`（`<WorkspaceRoot>/<ProjectName>_Doc/待派工/` 第一層，忽略 `結束/` 與 `廢棄/`）為準，依子單代號排序（`-a` ➔ `-b` ➔ `-c`）。第一層有其他任務的交接檔時，列出來提醒使用者，但不納入；分不出哪一組是這次的任務時，列出各組請使用者指定。
- 檢查交接檔內記載的 `來源基準分支 (Base Branch)`（例如 `master` 或 `rel/2.0/master`）；若未填寫則以討論基地當前分支（`git branch --show-current`）為準。`<BaseBranch>` 一律用本地分支名，不自動加 `origin/`（本地分支可能有尚未 push 的 commit）。
- 讀取交接檔的 `分支類型` 欄位作為 `<Type>`（例如 `feat`、`fix`、`refactor`）；未填寫時停止並回報，請使用者補上。

### 2. 建立隔離的任務 Worktree
1. **組出 `<TaskBranch>`**：依照 Step 0 解析出的 `<GitNamingLanguage>`（Worktree 與 Commit 訊息語言，預設 `zh-TW` 時直接使用中文任務摘要作為 `<任務名稱>`），套用合併後設定的 `branch_pattern` 與 `version_from_base`：
   - `<TaskName>` 為 `<任務名稱>`；`<Type>` 取自第 1 步。
   - `<Version>`：`<BaseBranch>` 等於 `<DefaultBaseBranch>` 時為空；否則以 `version_from_base`（regex）比對 `<BaseBranch>`，取第 1 個 capture group，沒有命中時為空，並在派工回報明列實際分支名稱請使用者確認。
   - `<Version>` 為空時，把 `<Version>` 連同相鄰的一個 `/` 一起移除（例如 `<Type>/<Version>/<TaskName>` ➔ `feat/報表樞紐`），不產生 `feat//報表樞紐`。
   - `branch_pattern` 未設定或不含 `<TaskName>`、`version_from_base` 未設定或不是合法 regex：停止並回報，不退回預設值。
2. **建立 Worktree**：`--no-parent` 一律加上，不從 cwd 推斷父子關係；版本歸屬由分支名稱的版本段表達。`<Version>` 不為空時，`--name` 前加 `[<Version>] `，方便在 Orca 側邊欄分辨版本：
   ```bash
   orca worktree create --name <任務名稱> --base-branch <BaseBranch> --branch <TaskBranch> --no-parent --json
   ```
3. **檢查回傳 JSON**：
   - `parentWorktreeId` 必須為空。
   - `branch` 必須是 `refs/heads/<TaskBranch>`（分支名已被占用時 Orca 會自動加數字後綴，此時也算不符）。
   - 任一項不符：停止並回報實際值，不自動 `orca worktree rm` 重建。
4. 從回傳的 JSON 解析出新 Worktree 絕對路徑 `<NewWorktreePath>`。

### 3. 依交接檔的「對應 Spec 路徑」搬移規格至新 Worktree 並 Commit
- 依每份交接檔記載的「對應 Spec 路徑」（相對於 repo 根目錄的完整路徑），將討論基地剛產出的規格檔移動（Move）至 `<NewWorktreePath>` 下的同一相對路徑（需要時建立子資料夾），保持討論基地工作區乾淨。
- 在 `<NewWorktreePath>` 依 `<GitNamingLanguage>` 的 Commit 語言（預設 `zh-TW` 為 `doc: ...`）將正式規格 Commit 入任務分支（若專案的 `<VcsMode>` 為模式 B 本地隱身模式，`.git/info/exclude` 已生效，則按專案規範保留於新 Worktree 或加 `-f` 本地提交、不強制推遠端）：
  ```bash
  git -C "<NewWorktreePath>" add <交接檔列出的各對應 Spec 路徑>
  git -C "<NewWorktreePath>" commit -m "doc: 新增 <任務名稱> 規格檔"
  ```

### 4. 啟動新 Worktree 的派工工頭（Coordinator）Session
使用 Step 0 解析出的派工工頭 Orca 參數 `<CoordinatorAgentArgs>`，啟動派工工頭 Session：
```bash
orca agent launch --worktree "path:<NewWorktreePath>" <CoordinatorAgentArgs> --prompt "你是派工 AI（工頭）。請先執行 rb-implement 技能（含 Step 0 解析 rb-flow.yml 設定）。本次只負責以下交接檔（位於 <WorkspaceRoot>/<ProjectName>_Doc/待派工/），依序派工；待派工/ 裡其他檔案一律不碰：<HandoffList 逐行編號列出檔名>。依照步驟 B 更新看板並依序派發任務給實作 AI，全部完成後執行 rb-arch-update 更新 doc/arch/ 藍圖，最後另開獨立審核員 AI 執行 rb-code-review 產出 400 字審查包交人類裁決。"
```

- **完成條件（Completion Criterion）**：新任務 Worktree (`<NewWorktreePath>`) 已基於本地 `<BaseBranch>` 建立完成，且回傳 JSON 的 `parentWorktreeId` 為空、`branch` 為 `refs/heads/<TaskBranch>`；`<HandoffList>` 列出的各「對應 Spec 路徑」已移入新 Worktree 的同一相對路徑（討論基地無殘留未提交的該批 Spec）；派工工頭 Session 已啟動，且 prompt 已明列 `<HandoffList>`。

---

## 階段二（步驟 B）：派工工頭 Session 啟動後自動執行

當你被啟動為新 Worktree 的「**派工 AI（工頭 / Coordinator）**」時，請嚴格依序執行以下編排流程：

### Step B1：更新看板狀態與排定子單派工順序
1. 將當前任務 Worktree 的看板狀態設為進行中（`in-progress`）：
   ```bash
   orca worktree set --worktree current --workspace-status in-progress
   ```
2. 只讀取啟動 prompt 指定的交接檔清單 `<HandoffList>`（位於 `<WorkspaceRoot>/<ProjectName>_Doc/待派工/`），確認每張子單的先後相依順序（`-a` ➔ `-b` ➔ `-c`）與各交接檔記載的「對應 Spec 路徑」。`待派工/` 裡不在清單上的檔案一律不讀、不派、不移動。prompt 沒有列出清單時，停止並回報，不自行掃描第一層。

- **完成條件（Completion Criterion）**：Worktree 看板狀態已更新為 `in-progress`，且工頭已掌握 `<HandoffList>` 每張子單的執行順序與對應 Spec 路徑。

---

### Step B2：依序啟動實作 AI（執行 `rb-tdd`）與「Orca 事件喚醒鐵律」

1. **派發當前順位的子單給實作 AI（Worker）**：
   使用 Step 0 解析出的實作工程師 Orca 參數 `<WorkerAgentArgs>`，透過 `orca orchestration worker-start` 在當前 Worktree 啟動實作 AI 執行 `rb-tdd`：
   - **重要參數限制**：**不要加 `--keep-open`**（讓實作 AI 完成後自動收合 Session）；若使用 `--agent opencode2` 等不支援在啟動時附帶 `--model` / `--effort` 的旗標組合，則省略不支援的參數。
   ```bash
   orca orchestration worker-start --environment local --worktree current <WorkerAgentArgs> --task-title "<子單代號與標題>" --spec-file "<交接檔的對應 Spec 路徑>"
   ```
   *(若使用 `--spec` 傳入補充指令，請明確要求實作 AI 載入並嚴格遵循 `rb-tdd` 技能：僅在約定 Seams 寫測試、遵守 3 次連續失敗熔斷機制、且不要修改 `doc/arch/` 藍圖)*

2. **⚠️ Orca 事件喚醒鐵律（Event-driven Wake Iron Rule）**：
   - 當工頭執行 `orca orchestration worker-start` 成功啟動實作 AI（或審核員 AI）後，**工頭必須立刻結束當前對話回合（End your turn）**！
   - **嚴禁在 Shell 裡寫迴圈輪詢（Poll / sleep loop）**，也**嚴禁自行呼叫 plain `orca orchestration check` 搶走信箱喚醒訊息**。
   - 當實作 AI 完成任務並呼叫 `worker_done`（或遭遇阻礙呼叫 `escalation` / `ask`）時，Orca 系統會自動將訊息推入本對話並喚醒工頭。

- **完成條件（Completion Criterion）**：已透過 `orca orchestration worker-start` 啟動當前子單的實作 AI，且工頭立即停止後續動作、結束當前對話回合（End turn）等待 Orca 事件喚醒。

---

### Step B3：被喚醒後的驗收、歸檔與「2 次退回熔斷機制」

每當工頭被 Orca 的 `worker_done`（或 `escalation`）訊息喚醒時，立刻針對該張子單執行驗收：

1. **執行雙重客觀驗收**：
   - **測試驗收**：親自執行該子單約定的 Testing Seam 與專案自動化測試指令，確認 **0 失敗（Exit Code `0`）**。
   - **版控驗收**：執行 `git status --porcelain` 與 `git log -1 --oneline`，確認所有程式碼與測試變更皆已 Commit 乾淨。
2. **分支處理 A——驗收通過**：
   - 將該張已完成的交接檔從 `<WorkspaceRoot>/<ProjectName>_Doc/待派工/YYYY-MM-DD-<摘要>-<子單代號>.md` 移動歸檔至 `<WorkspaceRoot>/<ProjectName>_Doc/待派工/結束/`。
   - 若 `<HandoffList>` 仍有下一張子單（例如 `-b`）未移入 `待派工/結束/`，立即回到 **Step B2** 啟動下一張子單的實作 AI，並再次結束回合等待喚醒。
   - 若 `<HandoffList>` 的子單皆已移入 `待派工/結束/`，進入 **Step B4**（第一層其他任務的交接檔不影響判斷）。
3. **分支處理 B——驗收未過或實作 AI 觸發 3 次失敗熔斷（工頭 2 次退回熔斷機制）**：
   - 若實作 AI 回報觸發了「單一子單 3 次連續測試失敗熔斷」，或工頭驗收發現測試紅燈 / 漏做規格 / 未 Commit：
   - 工頭附上具體失敗原因與修正指引，最多退回重派 **2 次**（每次重派同樣遵守事件喚醒鐵律，啟動後立刻結束回合）。
   - **觸發熔斷停機**：若同一張子單退回重派達 **2 次** 仍失敗，工頭**立刻停止繼續派工**，執行以下指令將看板切為 `needs-you` 並標記未讀，在對話窗貼出失敗摘要請人類架構師介入裁決：
     ```bash
     orca worktree set --worktree current --workspace-status needs-you --unread
     ```

- **完成條件（Completion Criterion）**：`<HandoffList>` 的子單皆已通過測試與 Git 乾淨度驗收，且對應交接檔已全數移入 `待派工/結束/`；或者在退回達 2 次仍失敗時已切為 `needs-you` 停機交由人類裁決。

---

### Step B4：工頭統一執行架構藍圖同步（`rb-arch-update`）

當所有子單（`-a`, `-b`...）皆實作完成並歸檔至 `待派工/結束/` 後，為了避免小模型在半成品階段反覆翻修藍圖，由**派工工頭親自執行一次 `rb-arch-update` 技能**：

1. 檢視整個任務分支相對於 `<BaseBranch>` 的所有變更（`git diff <BaseBranch>...HEAD`）。
2. 若有新增、刪除或修改模組職責、公開介面、資料表或目錄結構，同步更新 `doc/arch/README.md`（或對應模組藍圖）並執行 Git Commit。
3. 若無影響架構藍圖，明確記錄「經檢查無需更新 `doc/arch/` 藍圖」。

- **完成條件（Completion Criterion）**：工頭已執行完畢 `rb-arch-update`，`doc/arch/` 藍圖與當前程式碼架構完全一致，且工作區 `git status --porcelain` 為空。

---

### Step B5：啟動獨立唯讀審核員 AI（`rb-code-review`）

藍圖同步完成後，工頭**不得自己兼任最終 Code Review**，必須透過 `orca orchestration worker-start` 另開一個**全新的獨立審核員 AI Session** 執行 `rb-code-review`：

```bash
orca orchestration worker-start --environment local --worktree current <ReviewerAgentArgs> --task-title "最終唯讀三軸總審核 (rb-code-review)" --spec "請載入並嚴格執行 rb-code-review 技能（含讀取同目錄 smells.md）。針對 git diff <BaseBranch>...HEAD 與交接檔列出的各「對應 Spec 路徑」進行強制唯讀的三軸快篩（規格達成度 / 專案鐵則與壞味道 / 資安與致命風險），嚴禁修改任何專案檔案或執行 git commit，將『Part 1：400 字內一頁式極簡審查包（摘要）』與『Part 2：詳細問題清單（含檔案位置、行號、嚴重程度與具體建議）』完整寫入 <WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md，完成後透過 worker_done 回傳 400 字以內的『一頁式極簡審查包（摘要）』。"
```

- **遵守事件喚醒鐵律**：啟動獨立審核員 Session 後，工頭**立刻結束當前對話回合（End your turn）**，等待審核員呼叫 `worker_done` 喚醒工頭。

- **完成條件（Completion Criterion）**：已啟動獨立審核員 Worker Session 執行 `rb-code-review`，且工頭已結束回合等待 Orca 喚醒。

---

### Step B6：確認雙層審查報告存檔並貼出 400 字審查摘要，切換看板為 `in-review` 交人類裁決（不自動退回重派）

當工頭被獨立審核員的 `worker_done` 喚醒並取得「一頁式極簡審查包（400 字內摘要）」後：

1. **禁止自動退回重派（Human-in-the-loop Decision）**：
   - **不論審查包內的總評燈號是 🟢 綠燈、🟡 黃燈或 🔴 紅燈，工頭皆不得自動退回重派給實作 AI！**
   - 原因：審核員標示的邊界疑問（例如是否屬於 Scope Creep 或壞味道取捨）常涉及人類主觀設計意圖，若自動重派反而容易把好程式碼改壞或浪費時間。
2. **確認雙層報告落地存檔至個人工作區 `審核/`、貼出 400 字審查摘要並切換看板通知人類**：
   - 確認包含「Part 1：400 字內極簡審查包摘要」與「Part 2：詳細問題清單（含檔案位置、行號、嚴重度、修改建議）」的完整審查報告已寫入 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`（若審核員僅在 `worker_done` 訊息回傳尚未寫檔，由工頭立刻寫入該路徑）。
   - 將獨立審核員產出的 400 字內「一頁式極簡審查包（摘要）」完整貼在工頭對話窗。
   - 執行以下指令將 Worktree 看板狀態切換為 `in-review` 並標記 `--unread` 通知人類測試與拍板：
     ```bash
     orca worktree set --worktree current --workspace-status in-review --unread
     ```
   - 提示使用者：「**所有子單實作、藍圖同步與獨立唯讀總審核已完成！完整審查報告（含詳細問題位置與行號）已存於 `審核/YYYY-MM-DD-<摘要>-review.md`，上方為 400 字內的一頁式極簡審查摘要，請您進行測試與最終裁決。若需依 Finding 編號微調請直接指示；若確認無誤，請下達口令『合併回主分支』（觸發 `rb-merge`）。**」

- **完成條件（Completion Criterion）**：獨立審核員的雙層審查報告（400 字摘要 + 詳細問題清單）已落地存於 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`，400 字審查摘要已貼於工頭對話窗，未觸發任何自動重派，且 Worktree 看板已更新為 `in-review --unread`。
