# 全域工作區規範與 Orca 多代理開發 SOP

> 📌 **WorkFlow Template Version**: `redbean-flow v2.0.0` (Compatible with `Orca >= 1.4.271`)
> 本檔案是 `<WorkspaceRoot>/_Global_Doc` 的全域規範，也是「非 Git 專案工作」的工作區。
> 口令 SOP 只在這裡留一份；各專案只在自己的 `<ProjectName>_Doc/README.md` 寫「本專案補充」。

---

## 一、全域設定（`rb-flow.yml`）

- 全域設定檔：`<WorkspaceRoot>/_Global_Doc/rb-flow.yml`（包含全部鍵，是所有專案的預設值）。
- 專案設定檔：`<WorkspaceRoot>/<ProjectName>_Doc/rb-flow.yml`（只寫要覆蓋的鍵）。
- 合併順序：**專案 > 全域 > 內建預設**；`roles`、`skills` 以子鍵為單位覆蓋。
- 四大角色（架構師 Architect、派工工頭 Coordinator、實作工程師 Worker、獨立審核員 Reviewer）的 Orca 調度參數（`--agent`、`--model`）一律**見 `rb-flow.yml` 的 `roles`**，本文件不再嵌入實際模型值。
- 其餘設定（`git_naming_language`、`default_base_branch`、`vcs_mode`、`iron_rules`、`spec_dir`、`arch_maintain`、`arch_dir`、`skills`）的說明與預設值也以 `rb-flow.yml` 為準。

---

## 二、資料夾結構與生命週期管理

各專案工作區（`<WorkspaceRoot>/<ProjectName>_Doc/`）與本全域工作區（`_Global_Doc`）皆採用全中文資料夾管理（以下以專案工作區為例），每個分類皆有 `結束/` 與 `廢棄/` 子資料夾：

```text
<ProjectName>_Doc/
├── README.md        (本專案補充)
├── rb-flow.yml      (只寫要覆蓋全域的鍵)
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
4. **待派工 (`待派工/`) 與實作 Spec (`<MainRepoPath>/<spec_dir>`)**：
   - 當拷問完畢執行 `rb-to-spec` 產出 Spec 時：
     1. **實作 Spec** 寫入**程式碼專案**的規格目錄（預設 `specs/`，見 `rb-flow.yml` 的 `spec_dir`），例如 `specs/YYYY-MM-DD-<摘要>-a.md`、`specs/YYYY-MM-DD-<摘要>-b.md`。
     2. 同時在**個人工作區**的 `待派工/` 產出對應的**派工交接檔**，**一個 Spec 對應一個交接檔**。
   - **派工交接檔必填內容**：
     - 對應的程式碼專案 Spec 路徑
     - **來源基準分支 (`Base Branch`)**（未特別指定時為當前討論基地所在分支，如 `master` 或 `rel/2.0/master`）
     - **分支類型**（`feat`／`fix`／`refactor`……，供 `rb-implement` 套 `rb-flow.yml` 的 `branch_pattern` 組任務分支名稱）
     - 任務重點摘要與驗收條件（Completion Criteria）
     - 與其他待派工任務的先後相依性（可平行同時開發 / 需等待哪個子單先完成）
5. **審核 (`審核/`)**：存放最終唯讀三軸總審核（`rb-code-review`）產出的雙層審查報告（`審核/YYYY-MM-DD-<摘要>-review.md`）。驗收無誤並執行口令「合併回主分支」（`rb-merge`）完成合併時，自動移至 `審核/結束/`；若任務作廢則移至 `審核/廢棄/`。

---

## 三、Orca 開發流程與口令 SOP

### 口令 1：「派工」（`rb-implement` - 在討論基地對架構師 AI 說）
當使用者在討論基地討論完需求、產出 Spec 與派工交接檔後，說出「**派工**」時，請依序執行：

1. **確定交接檔清單**：只取這次 `rb-to-spec` 產出的 `YYYY-MM-DD-<摘要>-*.md` 作為 `<HandoffList>`；`待派工/` 第一層其他任務的檔案列出提醒，但不納入。
2. **建立新 Worktree**：`<TaskBranch>` 由交接檔的「分支類型」與 `rb-flow.yml` 的 `branch_pattern`、`version_from_base` 組成（BaseBranch 不是 `default_base_branch` 時帶版本段，例如 `feat/1.1/<任務名稱>`）。`--no-parent` 一律加上；`<BaseBranch>` 用本地分支名，不加 `origin/`：
   ```bash
   orca worktree create --name <任務名稱> --base-branch <BaseBranch> --branch <TaskBranch> --no-parent --json
   ```
   從回傳 JSON 取得新 Worktree 路徑 (`<NewWorktreePath>`)，並確認 `parentWorktreeId` 為空、`branch` 為 `refs/heads/<TaskBranch>`；不符就停止回報，不自動刪除重建。
3. **搬移並 Commit Spec**：
   - 依每份交接檔的「對應 Spec 路徑」（repo 相對完整路徑，位於 `rb-flow.yml` 的 `spec_dir` 底下），把規格檔移到 `<NewWorktreePath>` 下的同一相對路徑（需要時建立子資料夾，保持討論基地乾淨）。
   - 在新 Worktree 直接 Commit Spec（依 `rb-flow.yml` 的 `git_naming_language`，預設繁體中文）：
     ```bash
     git -C "<NewWorktreePath>" add <交接檔列出的各對應 Spec 路徑>
     git -C "<NewWorktreePath>" commit -m "doc: 新增 <任務名稱> 規格檔"
     ```
4. **啟動派工 AI（工頭 Session）**：派工工頭的 Orca 參數見 `rb-flow.yml` 的 `roles.coordinator`：
   ```bash
   orca agent launch --worktree "path:<NewWorktreePath>" <CoordinatorAgentArgs> --prompt "你是派工 AI（工頭）。請先執行 rb-implement 技能（含 Step 0 解析 rb-flow.yml 設定）。本次只負責以下交接檔（位於 <WorkspaceRoot>/<ProjectName>_Doc/待派工/），依序派工；待派工/ 裡其他檔案一律不碰：<HandoffList 逐行編號列出檔名>。依照步驟 B 更新看板並依序派發任務給實作 AI，全部完成後執行 rb-arch-update 更新 doc/arch/ 藍圖，最後另開獨立審核員 AI 執行 rb-code-review 產出 400 字審查包交人類裁決。"
   ```

---

### 角色規範：派工 AI（工頭 Session 啟動後自動執行）
當你被啟動為新 Worktree 的「**派工 AI（工頭）**」時，請自動執行以下步驟：

1. **更新看板狀態為「In progress」**：
   ```bash
   orca worktree set --worktree current --workspace-status in-progress
   ```
2. **檢查 `待派工/` 並決定派工策略**：
   - 只讀取啟動 prompt 指定的交接檔清單（`<HandoffList>`）；`待派工/` 裡不在清單上的檔案一律不碰。prompt 沒列清單時停止回報，不自行掃描第一層。
   - 依據交接檔記載的先後相依性（例如 `-a` ➔ `-b` ➔ `-c`），**依序啟動實作 AI**。
3. **啟動實作 AI（同工作區不同 Session 執行 `rb-tdd`）**：`roles.worker` 決定參數。
   （**不要加** `--keep-open`，讓實作 AI 完成後自動關閉 Session）
   ```bash
   orca orchestration worker-start --environment local --worktree current <WorkerAgentArgs> --task-title "<子任務標題>" --spec-file "<交接檔的對應 Spec 路徑>"
   ```
   - **⚠️ Orca 事件喚醒鐵律（Event-driven Wake）**：執行 `worker-start` 成功啟動 Worker 後，**工頭必須立刻結束當前對話回合（End your turn），嚴禁在 Shell 裡寫迴圈輪詢（Poll）或 sleep 等待**！當實作 AI 完成呼叫 `worker_done`（或卡住觸發 `escalation`）時，Orca 會自動發送訊息喚醒工頭。
4. **被 Orca 喚醒後的驗收、熔斷機制與歸檔交接檔**：
   - 當收到 Orca 的 `worker_done` 喚醒訊息時：
     1. 檢查程式碼是否符合對應 Spec、專案自動化測試是否全綠，並確認已在當前 Worktree 分支 Commit 乾淨。
     2. **歸檔交接檔**：將該筆交接檔從 `待派工/` 移至 `待派工/結束/`（若中途取消則移至 `待派工/廢棄/`）。
     3. `<HandoffList>` 還有下一張子單（如 `-b`）就緊接著啟動，然後再次結束回合等待 Orca 喚醒。
   - **3 次 / 2 次熔斷機制**：實作 AI 在單一子單若連續 3 次測試失敗須停手回報；工頭驗收退回重派最多 **2 次**，若達 2 次仍失敗則停止派工，執行 `orca worktree set --worktree current --workspace-status needs-you --unread` 請人類裁決。
5. **工頭統一執行藍圖同步（`rb-arch-update`）**：
   - 當 `<HandoffList>` 的子單（`-a`, `-b`...）皆實作完成並移入 `待派工/結束/` 後，由**工頭親自檢查並同步更新 `doc/arch/` 藍圖**並 Commit。
6. **另開獨立審核員 AI 產出雙層審查報告（`rb-code-review`）**：`roles.reviewer` 決定參數。
   - 工頭透過 `orca orchestration worker-start --environment local --worktree current <ReviewerAgentArgs> --task-title "最終唯讀三軸總審核" --spec "..."` 啟動一個**獨立唯讀的審核員 Session**（啟動後同樣立刻結束回合等待 Orca 喚醒），針對 `git diff <BaseBranch>...HEAD` 做三軸快篩（規格 Spec / 鐵則與壞味道 Iron Rules / 資安與風險 Security），產出雙層審查報告（審核員嚴禁改程式碼 Repo）。
   - **完整報告存檔、對話窗貼 400 字摘要，並由人類決定是否重派**：確認完整報告已存至 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md`，**不自動退回重派**，直接在對話窗貼出 400 字內的極簡審查摘要，並將看板更新為 `In review`：
     ```bash
     orca worktree set --worktree current --workspace-status in-review --unread
     ```

---

### 口令 2：「合併回主分支」（`rb-merge` - 使用者測試沒問題後，對派工 AI 說）
當使用者測試完成，指示「**合併回主分支 / 合併**」時：

1. 從交接檔讀取 `來源基準分支 (Base Branch)`，並透過 `git worktree list` 取得 `<BaseWorktreePath>` 與當前任務分支 `<TaskBranch>`。
2. 確認兩邊 Worktree 所有修改皆已 Commit 乾淨。
3. **先同步遠端**：`<BaseBranch>` 有 upstream 時，在 `<BaseWorktreePath>` 執行 `git pull --ff-only`；失敗（本地有未 push 的 commit 或已分岔）就停下回報，不自動處理。只拉不推。
4. **第一步（先在任務 Worktree merge 最新 `<BaseBranch>` 解衝突並跑測試）**：
   - 在當前任務 Worktree 執行 `git merge "<BaseBranch>"`。
   - 若有衝突或合入新變更，依五步法解衝突（保留雙方意圖、嚴禁 `--abort`），並**重新執行專案自動化測試**確認全綠且 Commit 完成。
5. **第二步（切回 `<BaseBranch>` 執行 `--no-ff` 合併）**：
   ```bash
   git -C "<BaseWorktreePath>" checkout "<BaseBranch>"
   git -C "<BaseWorktreePath>" merge --no-ff "<TaskBranch>"
   ```
6. **歸檔審查包**：將 `<WorkspaceRoot>/<ProjectName>_Doc/審核/YYYY-MM-DD-<摘要>-review.md` 移至 `審核/結束/`。
7. 將看板狀態更新為「Done (completed)」（**絕不自動執行 `git push`**，提示使用者檢查無誤後自行 push）：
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
1. **守門員 1（鐵則核對）**：確認修改符合 `rb-flow.yml` 的 `iron_rules`。
2. **守門員 2（自動化測試全綠）**：執行專案自動化測試指令，確保 0 失敗全綠通過。
3. **守門員 3（藍圖同步檢查 `rb-arch-update`）**：檢查是否影響 `doc/arch/` 藍圖，有影響則同步更新，無影響則明確回報「經檢查無需更新 `doc/arch/` 藍圖」。
*(註：入口 A 完工 Commit 後自動將草稿移入 `草稿/結束/`；入口 B 於原 Spec 底部追加 `## Review 微調紀錄`)*
