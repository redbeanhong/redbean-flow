---
name: rb-quick
description: 當使用者需要進行快速小微調時使用，支援三種輕量入口（入口 A：草稿確認後喊「走快速通道」；入口 B：在 in-review 任務 Worktree 驗收測試或看過審查包後直接微調；入口 C：Master 或日常單一口述小修）。免除批次拷問（rb-grill）與正式拆單（rb-to-spec），但完工前強制綁定「收尾三守門員（Exit Gates）」（守門員 1：專案鐵則 rb-iron-rules 核對；守門員 2：自動化測試全綠；守門員 3：rb-arch-update 架構藍圖同步檢查）。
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

# `rb-quick`：快速微調通道與強制收尾三守門員技能

本技能為 `redbean-flow` 的輕量快速通道。針對局部 UI/文案微調、單純 Bug 修復或 `in-review` 階段的驗收小調整，允許跳過繁重的「拷問（`rb-grill`）➔ 拆單（`rb-to-spec`）➔ 開新工頭（`rb-implement`）」，但**強制綁定收尾三守門員（Exit Gates）**，確保快速修改絕不犧牲品質、測試與架構藍圖一致性。

---

## Step 1：識別進入點（3 Entry Branches）並執行對應上下文準備

根據使用者的觸發情境，選擇以下三種入口之一執行修改與紀錄：

### 入口 A：草稿直通車（Draft Express）
- **觸發情境**：使用者已透過 `rb-draft` 在 `<WorkspaceRoot>/<ProjectName>_Doc/草稿/YYYY-MM-DD-<摘要>.md` 寫好小修改清單並確認草稿，下達口令「**草稿確認，走快速通道**」。
- **執行動作**：
  1. 讀取該份草稿檔的修改範圍與執行步驟。
  2. 詢問或依草稿約定決定在「當前分支直接修改」或「開立輕量 Worktree 修改」。
  3. 依據草稿內容完成程式碼修改。
  4. **歸檔草稿**：在通過 Step 2 收尾三守門員並完成 Git Commit 後，自動將該份草稿從 `草稿/` 移入 `<WorkspaceRoot>/<ProjectName>_Doc/草稿/結束/`。

### 入口 B：In-Review 驗收微調（In-Review Tweak）
- **觸發情境**：在任務 Worktree（看板狀態為 `in-review`）驗收測試時，或人類架構師看完 `rb-code-review` 獨立審核員的 400 字審查包後，直接指示在該任務 Worktree 內做微調。
- **執行動作**：
  1. 直接在該任務 Worktree 內針對使用者指定的項目進行修改（無需再開新 Worktree 或重寫派工交接檔）。
  2. **追加微調紀錄**：在該任務對應的正式規格檔（交接檔記載的「對應 Spec 路徑」）底部追加（或更新）`## Review 微調紀錄` 區塊，簡要記錄本次微調的原因與變更檔案：
     ```markdown
     ## Review 微調紀錄
     - **微調項目**：<簡述根據人類驗收或審查包調整的內容>
     - **變更檔案**：`<檔案路徑>`
     ```

### 入口 C：Master / 日常單一小修（Ad-hoc Quick Fix）
- **觸發情境**：使用者在主分支（或當前日常分支）直接口述一個小問題或單一檔案微調，未建立草稿。
- **執行動作**：
  1. 先向使用者簡短確認：「請問要在**當前分支直接修**，還是**開一個輕量 Worktree 隔離修**？」（若使用者已明確要求直接改，則直接在當前分支執行）。
  2. 針對該單一小問題執行精準修改，避免順手牽羊擴大修改範圍（No Scope Creep）。

- **完成條件（Completion Criterion）**：已確認本次屬於入口 A、入口 B 或入口 C，按指定範圍完成程式碼修改，且入口 B 已於對應的「對應 Spec 路徑」檔案底部追加 `## Review 微調紀錄`。

---

## Step 2：🛡️ 強制收尾三守門員（3 Mandatory Exit Gates - 完工前必過，不得跳過）

在執行 `git commit` 與向使用者回報完工前，**必須依序通過以下三個守門員檢查，任一項未過皆不得宣稱完成**：

### 守門員 1：專案鐵則核對（Iron Rules Gate）
1. 讀取 Step 0 解析出的 `<IronRules>` 鐵則檔。
2. 逐項核對本次修改是否100%符合專案鐵則（例如：編碼規範、命名與分層慣例、範本無硬編碼個人路徑、必要防護條件等）。
3. 若發現違反鐵則之處，立刻修正。

### 守門員 2：自動化測試必全綠（Automated Tests Gate）
1. 執行專案定義的自動化測試或驗證指令（例如在本專案執行 `powershell -NoProfile -File ./tests/validate-skills.ps1`，或目標專案的單元/整合測試指令）。
2. **硬性門檻**：測試結果必須為 **0 失敗（Exit Code `0`，全綠通過）**。若測試失敗，必須在當前步驟修復直到全綠，測試未全綠前嚴禁宣稱完成。

### 守門員 3：架構藍圖同步檢查（Architecture Blueprint Gate - `rb-arch-update`）
1. 載入並執行 `rb-arch-update` 技能的檢查判準，檢視本次 `git diff` 是否影響 `doc/arch/` 架構藍圖（目錄結構、模組職責、公開介面、資料表 Schema）。
2. **有影響**：立即同步更新 `doc/arch/README.md`（或對應模組藍圖文件）。
3. **無影響**：在完工回報中明確輸出「**經檢查無需更新 `doc/arch/` 藍圖**」。

- **完成條件（Completion Criterion）**：已依序通過守門員 1（符合 `<IronRules>`）、守門員 2（自動化測試執行 Exit Code `0` 全綠通過）、守門員 3（已同步更新 `doc/arch/` 藍圖或明確輸出「經檢查無需更新 `doc/arch/` 藍圖」）。

---

## Step 3：提交變更與歸檔收尾（Commit & Archive）

1. 將本次修改的程式碼、測試、（入口 B 的）對應 Spec 微調紀錄、（若有更新的）`doc/arch/` 藍圖一併執行 Git Commit：
   ```bash
   git add -A
   git commit -m "<type>: <簡明描述本次快速微調內容>"
   ```
2. 若為**入口 A（草稿直通車）**，確認將 `<WorkspaceRoot>/<ProjectName>_Doc/草稿/YYYY-MM-DD-<摘要>.md` 移入 `草稿/結束/`。
3. 執行 `git status --porcelain` 確認工作區乾淨，向使用者回報修改摘要與三守門員通過結果。

- **完成條件（Completion Criterion）**：所有變更已 Commit 入當前分支（`git status --porcelain` 為空），入口 A 的草稿已移入 `草稿/結束/`，且已向使用者清楚回報三守門員檢查結果。
