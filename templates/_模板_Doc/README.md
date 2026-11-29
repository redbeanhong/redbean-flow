# 專案個人工作區規範與 Orca 多代理開發 SOP

> 📌 **WorkFlow Template Version**: `redbean-flow v1.0.0` (Compatible with `Orca >= 1.4.271`)
> 本檔案為此專案（`<ProjectName>`）的個人工作區規範。AI 在處理本專案時，請優先遵守本檔案之設定（若有針對本專案客製化調整模型、分支或資料夾，以本檔為準）。

---

## 一、資料夾結構與生命週期管理

本工作區（`<WorkspaceRoot>/<ProjectName>_Doc/`）採用全中文資料夾管理，每個分類皆有 `結束/` 與 `廢棄/` 子資料夾：

```text
<ProjectName>_Doc/
├── README.md        (本規範文件)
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
4. **待派工 (`待派工/`) 與實作 Spec (`<MainRepoPath>/specs/`)**：
   - 當拷問完畢執行 `rb-to-spec` 產出 Spec 時：
     1. **實作 Spec** 寫入**程式碼專案**的 `specs/` 目錄下（例如 `specs/YYYY-MM-DD-<摘要>-a.md`、`specs/YYYY-MM-DD-<摘要>-b.md`）。
     2. 同時在**個人工作區**的 `待派工/` 產出對應的**派工交接檔**，**一個 Spec 對應一個交接檔**（例如 `待派工/YYYY-MM-DD-<摘要>-a.md`、`待派工/YYYY-MM-DD-<摘要>-b.md`）。
   - **派工交接檔必填內容**：
     - 對應的程式碼專案 Spec 路徑（如 `specs/YYYY-MM-DD-<摘要>-a.md`）
     - **來源基準分支 (`Base Branch`)**（未特別指定時為當前討論基地所在分支，如 `master` 或 `rel/2.0/master`）
     - 任務重點摘要與驗收條件（Completion Criteria）
     - 與其他待派工任務的先後相依性（可平行同時開發 / 需等待哪個子單先完成）
5. **審核 (`審核/`)**：存放最終唯讀三軸總審核（`rb-code-review`）產出的雙層審查報告（`審核/YYYY-MM-DD-<摘要>-review.md`，含上半部 400 字內「一頁式極簡審查包摘要」與下半部不限字數的「詳細問題清單 Detailed Findings：檔案位置、行號、嚴重程度、修改建議」）。待人類驗收無誤並執行口令「合併回主分支」（`rb-merge`）完成合併時，自動移至 `審核/結束/`；若任務作廢則移至 `審核/廢棄/`。

---

## 二、專案版控模式、四大角色 AI 模型與分支設定（可依專案客製化）

- **專案版控模式**：
  - **模式 A（團隊共享模式，預設）**：`doc/arch/`、`specs/`、`.opencode/skills/rb-iron-rules/`、`AGENTS.md` 皆納入 Git 版控並可正常 Commit。
  - **模式 B（本地隱身模式，不污染遠端 Git）**：上述檔案保留於專案目錄供各 Worktree 與 Agent 原生讀取，但由 `rb-project-init` 自動寫入 `.git/info/exclude`（Git 本地忽略清單，不修改 `.gitignore` 亦不提交至遠端）。
- **預設基準分支（Base Branch）**：未特別交代時以「**當前討論基地所在的分支**」為準（寫入交接檔）；有指定則依使用者指定（Fallback 預設為 `master`）。
- **Worktree 命名與 Git Commit 訊息語言（`<GitNamingLanguage>`）**：預設為 **繁體中文**（可依專案需求改為英文）。
  - **Worktree 名稱**：使用直覺的中文任務摘要（例如 `orca worktree create --name <中文任務名稱>`）。
  - **Git Commit 訊息格式**：`<type>: <繁體中文簡明描述>`（例如 `feat: 實作需求草稿與邊界拷問技能`、`doc: 新增 <任務名稱> 規格檔`、`doc: 同步更新 doc/arch 架構藍圖`）。
  - *(註：使用中文命名時，建議設定 `git config core.quotepath false` 以確保 Git 正常顯示中文字元)*

### 四大角色 Agent / Model 配置表

| 角色名稱 | 負責階段與技能 | Orca 調度參數配置 |
| :--- | :--- | :--- |
| **1. 架構師 (Architect)** | 主 Repo / 討論基地：`rb-draft`、`rb-grill`、`rb-to-spec` | 使用者當前開啟的對話 Session |
| **2. 派工工頭 (Coordinator)** | 新 Worktree 控場：`rb-implement`、`rb-arch-update`、`rb-merge`、`rb-cleanup` | `<CoordinatorAgentArgs>`（推薦預設：`--agent opencode --model opencode-go/gemini-4-argon`） |
| **3. 實作工程師 (Worker)** | 寫程式與測試：`rb-tdd`（單一子單連敗 3 次熔斷回報） | `<WorkerAgentArgs>`（推薦預設：`--agent opencode --model opencode-go/deepseek-v4.1-flash`） |
| **4. 獨立審核員 (Reviewer)** | 最終唯讀總審：`rb-code-review`（另開獨立 Worker Session 產出 400 字審查包） | `<ReviewerAgentArgs>`（推薦預設：`--agent opencode --model opencode-go/gemini-4-argon`） |

---

## 三、Orca 開發流程與口令 SOP

### 口令 1：「派工」（`rb-implement` - 在討論基地對架構師 AI 說）
當使用者在討論基地討論完需求、產出 Spec 與派工交接檔後，說出「**派工**」時，請依序執行：

1. **建立新 Worktree**：
   ```bash
   orca worktree create --name <任務名稱> --json
   ```
   從回傳 JSON 取得新 Worktree 路徑 (`<NewWorktreePath>`)。
2. **搬移並 Commit Spec**：
   - 將剛產出的 `specs/YYYY-MM-DD-<摘要>-*.md` 移至 `<NewWorktreePath>/specs/`（保持討論基地乾淨）。
   - 在新 Worktree 直接 Commit Spec（依本專案語言配置，預設使用繁體中文）：
     ```bash
     git -C "<NewWorktreePath>" add specs/
     git -C "<NewWorktreePath>" commit -m "doc: 新增 <任務名稱> 規格檔"
     ```
3. **啟動派工 AI（工頭 Session）**：
   ```bash
   orca agent launch --worktree "path:<NewWorktreePath>" <CoordinatorAgentArgs> --prompt "你是派工 AI（工頭）。請先讀取 <WorkspaceRoot>/<ProjectName>_Doc/README.md，接著檢查 <WorkspaceRoot>/<ProjectName>_Doc/待派工/ 底下所有的派工交接檔，依照規範更新看板並依序派發任務給實作 AI，全部完成後更新 doc/arch/ 藍圖並另開獨立審核員 AI 產出 400 字審查包。"
   ```

---

### 角色規範：派工 AI（工頭 Session 啟動後自動執行）
當你被啟動為新 Worktree 的「**派工 AI（工頭）**」時，請自動執行以下步驟：

1. **更新看板狀態為「In progress」**：
   ```bash
   orca worktree set --worktree current --workspace-status in-progress
   ```
2. **檢查 `待派工/` 並決定派工策略**：
   - 讀取 `<WorkspaceRoot>/<ProjectName>_Doc/待派工/` 第一層的所有派工交接檔（忽略 `結束/` 與 `廢棄/`）。
   - 依據交接檔記載的先後相依性（例如 `-a` ➔ `-b` ➔ `-c`），**依序啟動實作 AI**。
3. **啟動實作 AI（同工作區不同 Session 執行 `rb-tdd`）**：
   （**不要加** `--keep-open`，讓實作 AI 完成後自動關閉 Session）
   ```bash
   orca orchestration worker-start --environment local --worktree current <WorkerAgentArgs> --task-title "<子任務標題>" --spec-file "specs/<對應的spec檔>.md"
   ```
   - **⚠️ Orca 事件喚醒鐵律（Event-driven Wake）**：執行 `worker-start` 成功啟動 Worker 後，**工頭必須立刻結束當前對話回合（End your turn），嚴禁在 Shell 裡寫迴圈輪詢（Poll）或 sleep 等待**！當實作 AI 完成呼叫 `worker_done`（或卡住觸發 `escalation`）時，Orca 會自動發送訊息喚醒工頭。
4. **被 Orca 喚醒後的驗收、熔斷機制與歸檔交接檔**：
   - 當收到 Orca 的 `worker_done` 喚醒訊息時：
     1. 檢查程式碼是否符合對應 Spec、專案自動化測試是否全綠，並確認已在當前 Worktree 分支 Commit 乾淨。
     2. **歸檔交接檔**：將該筆交接檔從 `待派工/` 移至 `待派工/結束/`（若中途取消則移至 `待派工/廢棄/`）。
     3. 緊接著啟動下一張子單（如 `-b`），然後再次結束回合等待 Orca 喚醒。
   - **3 次 / 2 次熔斷機制**：實作 AI 在單一子單若連續 3 次測試失敗須停手回報；工頭驗收退回重派最多 **2 次**，若達 2 次仍失敗則停止派工，執行 `orca worktree set --worktree current --workspace-status needs-you --unread` 請人類裁決。
5. **工頭統一執行藍圖同步（`rb-arch-update`）**：
   - 當所有子單（`-a`, `-b`...）皆實作完成並移入 `待派工/結束/` 後，由**工頭親自檢查並同步更新 `doc/arch/` 藍圖**並 Commit。
6. **另開獨立審核員 AI 產出雙層審查報告（`rb-code-review`，完整明細存至 `審核/`、對話窗貼 400 字摘要，且不自動退回重派）**：
   - 工頭透過 `orca orchestration worker-start --environment local --worktree current <ReviewerAgentArgs> --task-title "最終唯讀三軸總審核" --spec "..."` 啟動一個**獨立唯讀的審核員 Session**（啟動後同樣立刻結束回合等待 Orca 喚醒），針對 `git diff <BaseBranch>...HEAD` 做三軸快篩（規格 Spec / 鐵則與壞味道 Iron Rules / 資安與風險 Security），產出雙層審查報告（審核員嚴禁改程式碼 Repo）。
   - **完整報告存檔、對話窗貼 400 字摘要，並由人類決定是否重派**：工頭被喚醒並取得審查結果後，確認完整報告（上半部 400 字內極簡摘要 + 下半部詳細問題清單：檔案位置、行號、嚴重程度、修改建議）已存至 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`，**不自動退回重派**，直接在對話窗貼出 400 字內的極簡審查摘要，並將看板更新為 `In review` 通知使用者測試與裁決：
     ```bash
     orca worktree set --worktree current --workspace-status in-review --unread
     ```

---

### 口令 2：「合併回主分支」（`rb-merge` - 使用者測試沒問題後，對派工 AI 說）
當使用者測試完成，指示「**合併回主分支 / 合併**」時：

1. 從交接檔讀取 `來源基準分支 (Base Branch)`（如 `master`），並透過 `git worktree list` 取得 `<BaseWorktreePath>` 與當前任務分支 `<TaskBranch>`。
2. 確認兩邊 Worktree 所有修改皆已 Commit 乾淨。
3. **第一步（先在任務 Worktree merge 最新 `<BaseBranch>` 解衝突並跑測試）**：
   - 在當前任務 Worktree 執行 `git merge "<BaseBranch>"`。
   - 若有衝突或合入新變更，依五步法解衝突（保留雙方意圖、嚴禁 `--abort`），並**重新執行專案自動化測試**確認全綠且 Commit 完成。
4. **第二步（切回 `<BaseBranch>` 執行 `--no-ff` 合併）**：
   ```bash
   git -C "<BaseWorktreePath>" checkout "<BaseBranch>"
   git -C "<BaseWorktreePath>" merge --no-ff "<TaskBranch>"
   ```
5. **歸檔審查包**：將 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md` 移至 `審核/結束/`。
6. 將看板狀態更新為「Done (completed)」（**絕不自動執行 `git push`**，提示使用者檢查無誤後自行 push）：
   ```bash
   orca worktree set --worktree current --workspace-status completed
   ```

---

### 口令 3：「收掉工作區」（`rb-cleanup` - 使用者確認並 push 後，對 AI 說）
當使用者指示「**收掉工作區 / 任務結束**」時：

1. 取得要刪除的目標 Worktree 路徑 (`<TargetWorktreePath>`) 與主 Repo 路徑 (`<MainRepoPath>`)。
2. **安全防呆檢查**：
   - 確認 `<TargetWorktreePath>` 無未 commit 的修改，且 `<TaskBranch>` 已完整合併進本地 `<BaseBranch>`（若未通過則阻擋並警告；若本地 `<BaseBranch>` 尚未 push 僅提醒一句不阻擋）。
3. 先將終端機目錄切換回主 Repo（避免 Windows 資料夾佔用鎖定），再執行刪除指令：
   ```powershell
   Set-Location "<MainRepoPath>"
   orca worktree rm --worktree "path:<TargetWorktreePath>" --delete-branch
   ```
   *(此指令會一併移除 Worktree 資料夾、刪除已合併的分支，並自動關閉該工作區所有 Orca Sessions)*

---

### 快速通道口令：「草稿確認，走快速通道 / 快速微調」（`rb-quick`）
當屬於小微調（入口 A：草稿直通車；入口 B：`in-review` 驗收微調；入口 C：Master / 日常單一小修）時，可跳過 `rb-grill` 與 `rb-to-spec`，直接修改並在完工前強制執行**收尾三守門員（Exit Gates）**：
1. **守門員 1（鐵則核對）**：確認修改符合 `.opencode/skills/rb-iron-rules/SKILL.md`。
2. **守門員 2（自動化測試全綠）**：執行專案自動化測試指令，確保 0 失敗全綠通過。
3. **守門員 3（藍圖同步檢查 `rb-arch-update`）**：檢查是否影響 `doc/arch/` 藍圖，有影響則同步更新，無影響則明確回報「經檢查無需更新 `doc/arch/` 藍圖」。
*(註：入口 A 完工 Commit 後自動將草稿移入 `草稿/結束/`；入口 B 於原 `specs/YYYY-MM-DD-<摘要>-*.md` 底部追加 `## Review 微調紀錄`)*
