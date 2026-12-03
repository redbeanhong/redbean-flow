Param()
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$repoRoot = Split-Path -Parent $PSScriptRoot
$failed = 0

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )
    if ($Condition) {
        Write-Host "[PASS] $Message" -ForegroundColor Green
    } else {
        Write-Host "[FAIL] $Message" -ForegroundColor Red
        $script:failed++
    }
}

function Test-FileNonEmpty {
    param([string]$RelativePath)
    $fullPath = Join-Path $repoRoot $RelativePath
    $exists = Test-Path -LiteralPath $fullPath -PathType Leaf
    if (-not $exists) {
        Assert-True $false "File exists and non-empty: $RelativePath (Missing)"
        return $null
    }
    $bytes = [System.IO.File]::ReadAllBytes($fullPath)
    $content = [System.Text.Encoding]::UTF8.GetString($bytes)
    $nonEmpty = -not [string]::IsNullOrWhiteSpace($content)
    Assert-True $nonEmpty "File exists and non-empty: $RelativePath"
    return $content
}

function Test-SkillYamlAndCompletion {
    param([string]$RelativePath)
    $content = Test-FileNonEmpty -RelativePath $RelativePath
    if ($null -eq $content) { return }

    # Remove UTF-8 BOM if present
    if ($content.Length -gt 0 -and [int]$content[0] -eq 0xFEFF) {
        $content = $content.Substring(1)
    }

    $hasFrontmatter = $content -match '(?s)\A---\r?\n(.*?)\r?\n---'
    Assert-True $hasFrontmatter "$RelativePath has YAML frontmatter (--- ... ---)"
    if ($hasFrontmatter) {
        $yamlBlock = $Matches[1]
        $hasName = $yamlBlock -match '(?m)^name:\s*\S+'
        $hasDesc = $yamlBlock -match '(?m)^description:\s*\S+'
        Assert-True $hasName "$RelativePath frontmatter has valid 'name' field"
        Assert-True $hasDesc "$RelativePath frontmatter has valid 'description' field"
    }

    # Check for Completion Criterion or Chinese "完成條件" (\u5B8C\u6210\u689D\u4EF6)
    $kwCompletionZh = [regex]::Unescape("\u5B8C\u6210\u689D\u4EF6")
    $hasCompletion = ($content -match [regex]::Escape($kwCompletionZh)) -or ($content -match 'Completion Criterion') -or ($content -match 'Completion Criteria')
    Assert-True $hasCompletion "$RelativePath contains Completion Criterion ($kwCompletionZh)"
    return $content
}

Write-Host "=== 1. Validate Core Project Pillars & Version Metadata ===" -ForegroundColor Cyan
$readmeContent = Test-FileNonEmpty -RelativePath "README.md"
$versionContent = Test-FileNonEmpty -RelativePath "VERSION"
if ($null -ne $versionContent) {
    Assert-True ($versionContent -match 'redbean-flow:\s*v\d+\.\d+\.\d+' -and $versionContent -match 'orca-compatibility:\s*>=\d+\.\d+\.\d+') "VERSION records redbean-flow semantic version and Orca compatibility baseline"
    Assert-True ($versionContent -match 'redbean-flow:\s*v2\.0\.0') "VERSION records redbean-flow v2.0.0"
}
if ($null -ne $readmeContent) {
    Assert-True ($readmeContent -match 'Quick Start' -and $readmeContent -match 'Orca >=') "README.md includes Quick Start section and Orca version compatibility"
    Assert-True (($readmeContent -match 'arch_maintain') -and ($readmeContent -match 'arch_dir')) "README.md documents arch_maintain and arch_dir"
}
Test-FileNonEmpty -RelativePath "doc/arch/README.md" | Out-Null
Assert-True (Test-Path -LiteralPath (Join-Path $repoRoot "doc/arch/adr/.gitkeep") -PathType Leaf) "doc/arch/adr/.gitkeep exists"
$adr0002Path = "doc/arch/adr/0002-" + [regex]::Unescape("\u85CD\u5716\u7DAD\u8B77\u6536\u6582\u8207\u8A2D\u5B9A\u539F\u5247") + ".md"
Test-FileNonEmpty -RelativePath $adr0002Path | Out-Null
Test-SkillYamlAndCompletion -RelativePath ".opencode/skills/rb-iron-rules/SKILL.md" | Out-Null

Write-Host "`n=== 2. Validate templates/ Structure and No Hardcoded Personal Paths ===" -ForegroundColor Cyan
# 舊範本目錄名稱 _模板_Doc (\u6A21\u677F) 應已移除
$oldTplName = [regex]::Unescape("_\u6A21\u677F_Doc")
$oldTplDir = Join-Path $repoRoot "templates/$oldTplName"
Assert-True (-not (Test-Path -LiteralPath $oldTplDir)) "templates/$oldTplName directory does not exist"

$globalReadme = Test-FileNonEmpty -RelativePath "templates/_Global_Doc/README.md"
$globalFlow = Test-FileNonEmpty -RelativePath "templates/_Global_Doc/rb-flow.yml"
$projectReadme = Test-FileNonEmpty -RelativePath "templates/_Project_Doc/README.md"
$projectFlow = Test-FileNonEmpty -RelativePath "templates/_Project_Doc/rb-flow.yml"

if ($null -ne $globalReadme) {
    $commandSkillPairs = [ordered]@{
        ([regex]::Unescape("\u8349\u7A3F\u78BA\u8A8D\uFF0C\u9032\u5165\u62F7\u554F")) = 'rb-grill'
        ([regex]::Unescape("\u8349\u7A3F\u78BA\u8A8D\uFF0C\u8D70\u5FEB\u901F\u901A\u9053")) = 'rb-quick'
        ([regex]::Unescape("\u6D3E\u5DE5")) = 'rb-implement'
        ([regex]::Unescape("\u5408\u4F75\u56DE\u4E3B\u5206\u652F")) = 'rb-merge'
        ([regex]::Unescape("\u6536\u6389\u5DE5\u4F5C\u5340")) = 'rb-cleanup'
    }
    $missingCommandPairs = @()
    foreach ($cmd in $commandSkillPairs.Keys) {
        $skill = $commandSkillPairs[$cmd]
        $rowPattern = [regex]::Escape($cmd) + '[^\r\n]*' + [regex]::Escape($skill)
        if ($globalReadme -notmatch $rowPattern) { $missingCommandPairs += "$cmd -> $skill" }
    }
    Assert-True ($missingCommandPairs.Count -eq 0) "templates/_Global_Doc/README.md command table maps all 5 commands to their skills (rb-grill, rb-quick, rb-implement, rb-merge, rb-cleanup)"
    if ($missingCommandPairs.Count -gt 0) {
        Write-Host "   -> Missing pairs: $($missingCommandPairs -join ', ')" -ForegroundColor Yellow
    }
    Assert-True (($globalReadme -notmatch [regex]::Escape('orca worktree create')) -and ($globalReadme -notmatch [regex]::Escape('orca agent launch'))) "templates/_Global_Doc/README.md no longer contains the full SOP commands (orca worktree create / orca agent launch)"
    Assert-True (($globalReadme -notmatch 'add specs/') -and ($globalReadme -notmatch '--spec-file "specs/') -and ($globalReadme -notmatch '請先讀取 <WorkspaceRoot>/<ProjectName>_Doc/README\.md')) "templates/_Global_Doc/README.md SOP locates specs via handoff 'Spec path' (no 'add specs/', no hardcoded --spec-file specs/, coordinator prompt runs rb-implement Step 0)"
}

if ($null -ne $globalFlow) {
    $requiredKeys = @('roles:', 'coordinator:', 'worker:', 'reviewer:', 'git_naming_language:', 'default_base_branch:', 'branch_pattern:', 'version_from_base:', 'iron_rules:', 'spec_dir:', 'arch_maintain:', 'arch_dir:', 'skills:')
    $missingKeys = @()
    foreach ($key in $requiredKeys) {
        if ($globalFlow -notmatch ('(?m)' + [regex]::Escape($key))) {
            $missingKeys += $key
        }
    }
    Assert-True ($missingKeys.Count -eq 0) "templates/_Global_Doc/rb-flow.yml contains all required keys (roles, coordinator, worker, reviewer, git_naming_language, default_base_branch, branch_pattern, version_from_base, iron_rules, spec_dir, arch_maintain, arch_dir, skills)"
    if ($missingKeys.Count -gt 0) {
        Write-Host "   -> Missing keys: $($missingKeys -join ', ')" -ForegroundColor Yellow
    }
}

foreach ($pillarTpl in @("templates/project-AGENTS.md", "templates/arch-README.md")) {
    $pillarContent = Test-FileNonEmpty -RelativePath $pillarTpl
    if ($null -ne $pillarContent) {
        Assert-True (($pillarContent -match [regex]::Escape('<IronRules>')) -and ($pillarContent -match [regex]::Escape('<SpecDir>')) -and ($pillarContent -match [regex]::Escape('<ArchDir>')) -and ($pillarContent -notmatch [regex]::Escape('.opencode/skills/rb-iron-rules'))) "$pillarTpl uses <IronRules>/<SpecDir>/<ArchDir> placeholders instead of hardcoded default paths"
    }
}
Test-FileNonEmpty -RelativePath "templates/rb-iron-rules-SKILL.md" | Out-Null

# 草稿 (\u8349\u7A3F), 拷問 (\u62F7\u554F), 待派工 (\u5F85\u6D3E\u5DE5), 審核 (\u5BE9\u6838), 備註紀錄 (\u5099\u8A3B\u7D00\u9304)
$categories = @(
    [regex]::Unescape("\u8349\u7A3F"),
    [regex]::Unescape("\u62F7\u554F"),
    [regex]::Unescape("\u5F85\u6D3E\u5DE5"),
    [regex]::Unescape("\u5BE9\u6838"),
    [regex]::Unescape("\u5099\u8A3B\u7D00\u9304")
)
# 結束 (\u7D50\u675F), 廢棄 (\u5EE2\u68C4)
$subStatuses = @(
    [regex]::Unescape("\u7D50\u675F"),
    [regex]::Unescape("\u5EE2\u68C4")
)

$templateDocRoots = @("templates/_Global_Doc", "templates/_Project_Doc")
foreach ($docRoot in $templateDocRoots) {
    foreach ($cat in $categories) {
        foreach ($sub in $subStatuses) {
            $dirRel = "$docRoot/$cat/$sub"
            $dirFull = Join-Path $repoRoot $dirRel
            Assert-True (Test-Path -LiteralPath $dirFull -PathType Container) "Template directory exists: $dirRel"
        }
    }
}

$templatesRoot = Join-Path $repoRoot "templates"
$hardcodeHits = @()
if (Test-Path -LiteralPath $templatesRoot -PathType Container) {
    $templateFiles = Get-ChildItem -LiteralPath $templatesRoot -Recurse -File
    $forbiddenPatterns = @(
        "C:\Users\abcd4",
        "C:/Users/abcd4",
        "D:\orca\MyWorkspace",
        "D:/orca/MyWorkspace",
        "D:\Coding\redbean-flow",
        "D:/Coding/redbean-flow"
    )
    foreach ($file in $templateFiles) {
        $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
        $raw = [System.Text.Encoding]::UTF8.GetString($bytes)
        if ([string]::IsNullOrEmpty($raw)) { continue }
        foreach ($pat in $forbiddenPatterns) {
            if ($raw -match [regex]::Escape($pat)) {
                $hardcodeHits += "$($file.FullName) contains hardcoded path '$pat'"
            }
        }
    }
} else {
    $hardcodeHits += "templates/ directory does not exist"
}

Assert-True ($hardcodeHits.Count -eq 0) "templates/ contains no personal hardcoded paths (e.g. C:\Users\abcd4)"
if ($hardcodeHits.Count -gt 0) {
    $hardcodeHits | ForEach-Object { Write-Host "   -> $_" -ForegroundColor Yellow }
}

Write-Host "`n=== 3. Validate Initialization Skills (rb-root-init, rb-project-init) ===" -ForegroundColor Cyan
$rootInitContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-root-init/SKILL.md"
if ($null -ne $rootInitContent) {
    Assert-True ($rootInitContent -match 'Junction' -and $rootInitContent -match '_Global_Doc') "skills/rb-root-init/SKILL.md covers Directory Junction and _Global_Doc initialization"
    Assert-True ($rootInitContent -match 'rb-flow\.yml') "skills/rb-root-init/SKILL.md references the rb-flow.yml configuration contract"
    Assert-True ($rootInitContent -notmatch [regex]::Escape($oldTplName)) "skills/rb-root-init/SKILL.md no longer mentions $oldTplName"
}

$projInitContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-project-init/SKILL.md"
if ($null -ne $projInitContent) {
    Assert-True ($projInitContent -match 'git worktree list' -and $projInitContent -match 'info/exclude') "skills/rb-project-init/SKILL.md covers 'git worktree list' detection and Mode B (.git/info/exclude)"
}

Write-Host "`n=== 4. Validate Pre-Implementation Thinking & Splitting Skills (rb-draft, rb-grill, rb-to-spec) ===" -ForegroundColor Cyan
# 30 秒心智圖 (30 \u79D2\u5FC3\u667A\u5716)
$kwMindmap = [regex]::Unescape("30 \u79D2\u5FC3\u667A\u5716")
$draftContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-draft/SKILL.md"
if ($null -ne $draftContent) {
    Assert-True ($draftContent -match [regex]::Escape($kwMindmap)) "skills/rb-draft/SKILL.md requires '$kwMindmap'"
    Assert-True ($draftContent -match 'mermaid') "skills/rb-draft/SKILL.md covers Mermaid diagrams"
    Assert-True ($draftContent -match 'Draft Approval Gate' -or ($draftContent -match 'rb-grill' -and $draftContent -match 'rb-quick')) "skills/rb-draft/SKILL.md covers hard Draft Approval Gate (routing to rb-grill or rb-quick)"
}

# 狀態燈號: ❓ (\u2753), ✅ (\u2705), 🔄 (\uD83D\uDD04), ⏭️ (\u23ED)
$iconQuestion = [regex]::Unescape("\u2753")
$iconCheck = [regex]::Unescape("\u2705")
$iconFollowup = [regex]::Unescape("\uD83D\uDD04")
$iconSkip = [regex]::Unescape("\u23ED")
$grillContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-grill/SKILL.md"
if ($null -ne $grillContent) {
    $hasAllIcons = ($grillContent -match [regex]::Escape($iconQuestion)) -and
                   ($grillContent -match [regex]::Escape($iconCheck)) -and
                   ($grillContent -match [regex]::Escape($iconFollowup)) -and
                   ($grillContent -match [regex]::Escape($iconSkip))
    Assert-True $hasAllIcons "skills/rb-grill/SKILL.md includes all 4 outline status icons ($iconQuestion, $iconCheck, $iconFollowup, $iconSkip)"
    Assert-True ($grillContent -match 'Round 1' -and $grillContent -match 'Round 2') "skills/rb-grill/SKILL.md covers multi-round batch grilling (Round 1 / Round 2)"
    Assert-True ($grillContent -match 'rb-draft') "skills/rb-grill/SKILL.md includes fallback mechanism to rb-draft"
    $kwDraftReview = [regex]::Unescape("\u8349\u7A3F")
    $kwAskFirst = [regex]::Unescape("\u5148\u8A62\u554F")
    $grillFrontmatter = ''
    if ($grillContent -match '(?s)\A---\r?\n(.*?)\r?\n---') { $grillFrontmatter = $Matches[1] }
    Assert-True ($grillFrontmatter -match [regex]::Escape($kwDraftReview) -and $grillFrontmatter -match [regex]::Escape($kwAskFirst)) "skills/rb-grill/SKILL.md description asks first ($kwAskFirst) when a $kwDraftReview file is @-mentioned for review"
}

# 來源基準分支 (\u4F86\u6E90\u57FA\u6E96\u5206\u652F), 待派工 (\u5F85\u6D3E\u5DE5), 結束 (\u7D50\u675F)
$kwBaseBranch = [regex]::Unescape("\u4F86\u6E90\u57FA\u6E96\u5206\u652F")
$kwPendingDispatch = [regex]::Unescape("\u5F85\u6D3E\u5DE5")
$kwArchived = [regex]::Unescape("\u7D50\u675F")
# \u5206\u652F\u985E\u578B (\u5206\u652F\u985E\u578B)
$kwBranchType = [regex]::Unescape("\u5206\u652F\u985E\u578B")
$toSpecContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-to-spec/SKILL.md"
if ($null -ne $toSpecContent) {
    Assert-True ($toSpecContent -match [regex]::Escape($kwBaseBranch) -and $toSpecContent -match 'git branch --show-current') "skills/rb-to-spec/SKILL.md covers Base Branch ($kwBaseBranch) detection rules"
    Assert-True ($toSpecContent -match 'Seams' -and $toSpecContent -match '-a' -and $toSpecContent -match '-b') "skills/rb-to-spec/SKILL.md covers vertical tracer-bullet sub-spec splitting (-a, -b) and Testing Seams confirmation"
    Assert-True ($toSpecContent -match [regex]::Escape('<SpecDir>') -and $toSpecContent -match [regex]::Escape($kwPendingDispatch)) "skills/rb-to-spec/SKILL.md covers public <SpecDir> and private $kwPendingDispatch/ handoff file output"
    Assert-True ($toSpecContent -match [regex]::Escape($kwArchived)) "skills/rb-to-spec/SKILL.md covers archiving finished draft and grill files into $kwArchived/"
    Assert-True ($toSpecContent -match [regex]::Escape($kwBranchType)) "skills/rb-to-spec/SKILL.md handoff template includes branch type ($kwBranchType) field"
}

Write-Host "`n=== 5. Validate Stage 4 Multi-Agent Implementation, TDD, Arch Update & Code Review Skills ===" -ForegroundColor Cyan
$implContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-implement/SKILL.md"
if ($null -ne $implContent) {
    Assert-True ($implContent -match [regex]::Escape($kwBaseBranch) -and $implContent -match 'orca worktree create' -and $implContent -match [regex]::Escape([regex]::Unescape("\u5C0D\u61C9 Spec \u8DEF\u5F91"))) "skills/rb-implement/SKILL.md covers Step A (Base Branch check, orca worktree create, moving/committing specs by handoff spec path)"
    Assert-True ($implContent -match [regex]::Escape('--base-branch <BaseBranch>') -and $implContent -match [regex]::Escape('--branch <TaskBranch>') -and $implContent -match '--no-parent' -and $implContent -match 'parentWorktreeId' -and $implContent -match 'branch_pattern' -and $implContent -match 'version_from_base') "skills/rb-implement/SKILL.md creates independent worktree (--base-branch, --branch from branch_pattern/version_from_base, --no-parent) and verifies parentWorktreeId"
    Assert-True ($implContent -match [regex]::Escape('<HandoffList>') -and $implContent -match [regex]::Escape($kwBranchType)) "skills/rb-implement/SKILL.md scopes the coordinator to an explicit <HandoffList> and reads handoff branch type ($kwBranchType)"
    Assert-True ($implContent -match 'worker-start' -and $implContent -match 'in-progress' -and $implContent -match 'needs-you' -and $implContent -match 'in-review') "skills/rb-implement/SKILL.md covers Step B orchestration, event-driven wake, 2-retry circuit breaker (needs-you), and in-review status"
    Assert-True ($implContent -match 'rb-arch-update' -and $implContent -match 'rb-code-review') "skills/rb-implement/SKILL.md coordinates rb-arch-update and independent rb-code-review worker session"
}

$tddContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-tdd/SKILL.md"
if ($null -ne $tddContent) {
    Assert-True ($tddContent -match 'Seams' -and $tddContent -match 'Vertical') "skills/rb-tdd/SKILL.md covers Testing Seams and Vertical red-green slices"
    $hasAntiPatterns = ($tddContent -match 'Implementation-coupled') -and
                       ($tddContent -match 'Tautological') -and
                       ($tddContent -match 'Horizontal slicing')
    Assert-True $hasAntiPatterns "skills/rb-tdd/SKILL.md prohibits all 3 testing anti-patterns (Implementation-coupled, Tautological, Horizontal slicing)"
    Assert-True ($tddContent -match '3' -and ($tddContent -match 'Circuit Breaker' -or $tddContent -match [regex]::Escape([regex]::Unescape("\u7194\u65B7")))) "skills/rb-tdd/SKILL.md includes 3-consecutive-failure circuit breaker rule"
}

# 經檢查無需更新 (\u7D93\u6AA2\u67E5\u7121\u9700\u66F4\u65B0), 未啟用藍圖維護 (\u672A\u555F\u7528\u85CD\u5716\u7DAD\u8B77)
$kwNoArchUpdate = [regex]::Unescape("\u7D93\u6AA2\u67E5\u7121\u9700\u66F4\u65B0")
$kwArchDisabled = [regex]::Unescape("\u672A\u555F\u7528\u85CD\u5716\u7DAD\u8B77")
$kwRunProjectInit = [regex]::Unescape("\u8ACB\u5148\u57F7\u884C") + ' `rb-project-init`'
$archUpdateContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-arch-update/SKILL.md"
if ($null -ne $archUpdateContent) {
    Assert-True ($archUpdateContent -match [regex]::Escape('<ArchDir>') -and $archUpdateContent -match [regex]::Escape('<ArchMaintain>')) "skills/rb-arch-update/SKILL.md uses <ArchDir> and <ArchMaintain> placeholders instead of a hardcoded blueprint path"
    Assert-True ($archUpdateContent -match [regex]::Escape($kwArchDisabled) -and $archUpdateContent -match [regex]::Escape($kwRunProjectInit)) "skills/rb-arch-update/SKILL.md skips '$kwArchDisabled' and asks to run 'rb-project-init' when the index is missing"
    Assert-True ($archUpdateContent -match [regex]::Escape($kwNoArchUpdate)) "skills/rb-arch-update/SKILL.md keeps the explicit '$kwNoArchUpdate' statement when unchanged"
}

# 不自動退回重派 (\u4E0D\u81EA\u52D5\u9000\u56DE\u91CD\u6D3E), 詳細問題清單 (\u8A73\u7D30\u554F\u984C\u6E05\u55AE)
$kwNoAutoRedispatch = [regex]::Unescape("\u4E0D\u81EA\u52D5\u9000\u56DE\u91CD\u6D3E")
$kwDetailedFindings = [regex]::Unescape("\u8A73\u7D30\u554F\u984C\u6E05\u55AE")
$reviewContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-code-review/SKILL.md"
if ($null -ne $reviewContent) {
    Assert-True ($reviewContent -match 'Read-Only' -or $reviewContent -match [regex]::Escape([regex]::Unescape("\u552F\u8B80"))) "skills/rb-code-review/SKILL.md enforces strictly Read-Only behavior"
    Assert-True ($reviewContent -match 'Spec Axis' -and $reviewContent -match 'Smells Axis' -and $reviewContent -match 'Security') "skills/rb-code-review/SKILL.md covers 3-axis triage check (Spec, Iron Rules & Smells, Security & Crash)"
    Assert-True ($reviewContent -match '400' -and $reviewContent -match 'smells\.md' -and $reviewContent -match [regex]::Escape($kwNoAutoRedispatch) -and $reviewContent -match [regex]::Escape($kwDetailedFindings)) "skills/rb-code-review/SKILL.md covers two-tier review report (<400-word summary + Detailed Findings '$kwDetailedFindings'), link to smells.md, and no auto-redispatch ($kwNoAutoRedispatch)"
}

$smellsContent = Test-FileNonEmpty -RelativePath "skills/rb-code-review/smells.md"
if ($null -ne $smellsContent) {
    $fowlerSmells = @(
        "Mysterious Name",
        "Duplicated Code",
        "Feature Envy",
        "Data Clumps",
        "Primitive Obsession",
        "Repeated Switches",
        "Shotgun Surgery",
        "Divergent Change",
        "Speculative Generality",
        "Message Chains",
        "Middle Man",
        "Refused Bequest"
    )
    $missingSmells = @()
    foreach ($smell in $fowlerSmells) {
        if ($smellsContent -notmatch [regex]::Escape($smell)) {
            $missingSmells += $smell
        }
    }
    Assert-True ($missingSmells.Count -eq 0) "skills/rb-code-review/smells.md contains all 12 Fowler Code Smells baseline"
    if ($missingSmells.Count -gt 0) {
        Write-Host "   -> Missing smells: $($missingSmells -join ', ')" -ForegroundColor Yellow
    }
    Assert-True ($smellsContent -match 'The repo overrides' -and $smellsContent -match 'Judgement call') "skills/rb-code-review/smells.md includes both governing principles ('The repo overrides' and 'Judgement call')"
}

Write-Host "`n=== 6. Validate Fast-Track & Closing Skills (rb-quick, rb-merge, rb-cleanup) and 12-Skill Inventory ===" -ForegroundColor Cyan
# 草稿/結束 (\u8349\u7A3F/\u7D50\u675F), Review 微調紀錄 (Review \u5FAE\u8ABF\u7D00\u9304)
$kwDraftDone = [regex]::Unescape("\u8349\u7A3F/\u7D50\u675F")
$kwReviewLog = [regex]::Unescape("Review \u5FAE\u8ABF\u7D00\u9304")
$quickContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-quick/SKILL.md"
if ($null -ne $quickContent) {
    Assert-True ($quickContent -match [regex]::Escape($kwDraftDone) -and $quickContent -match [regex]::Escape($kwReviewLog) -and $quickContent -match 'Worktree') "skills/rb-quick/SKILL.md covers all 3 entry branches (Draft express archiving to $kwDraftDone, In-Review appending $kwReviewLog, and Master ad-hoc fix)"
    Assert-True ($quickContent -match 'rb-iron-rules' -and $quickContent -match 'rb-arch-update' -and $quickContent -match [regex]::Escape($kwNoArchUpdate)) "skills/rb-quick/SKILL.md enforces all 3 Exit Gates (Iron Rules check, Automated tests all green, and rb-arch-update blueprint sync)"
}

$mergeContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-merge/SKILL.md"
if ($null -ne $mergeContent) {
    Assert-True ($mergeContent -match 'git merge' -and $mergeContent -match '<BaseBranch>' -and $mergeContent -match 'git status --porcelain') "skills/rb-merge/SKILL.md covers clean working tree check and merging <BaseBranch> into task worktree first"
    Assert-True ($mergeContent -match 'resolving-merge-conflicts' -and $mergeContent -match '--abort') "skills/rb-merge/SKILL.md covers Matt Pocock 5-step conflict resolution, forbids git merge --abort, and reruns automated tests"
    Assert-True ($mergeContent -match '--no-ff' -and $mergeContent -match '<TaskBranch>' -and $mergeContent -match 'completed' -and $mergeContent -match 'git push') "skills/rb-merge/SKILL.md covers git merge --no-ff <TaskBranch> on <BaseBranch>, workspace-status completed, and strictly no auto git push"
    Assert-True ($mergeContent -match 'pull --ff-only' -and $mergeContent -match '@\{upstream\}') "skills/rb-merge/SKILL.md syncs <BaseBranch> with its upstream via pull --ff-only before merging into the task worktree"
}

$cleanupContent = Test-SkillYamlAndCompletion -RelativePath "skills/rb-cleanup/SKILL.md"
if ($null -ne $cleanupContent) {
    Assert-True ($cleanupContent -match 'status --porcelain' -and $cleanupContent -match 'branch --merged' -and $cleanupContent -match '<BaseBranch>') "skills/rb-cleanup/SKILL.md enforces hard safety checks (no uncommitted changes and <TaskBranch> merged into <BaseBranch>)"
    Assert-True ($cleanupContent -match 'orca terminal create --worktree "path:<MainRepoPath>"' -and $cleanupContent -match 'remove-worktree\.ps1') "skills/rb-cleanup/SKILL.md delegates removal to a main-repo terminal running remove-worktree.ps1"
    Assert-True ($cleanupContent -notmatch 'Set-Location\s+"<MainRepoPath>"') "skills/rb-cleanup/SKILL.md no longer relies on Set-Location before orca worktree rm"
}

$removeScriptPath = Join-Path $repoRoot "skills/rb-cleanup/remove-worktree.ps1"
Assert-True (Test-Path $removeScriptPath) "skills/rb-cleanup/remove-worktree.ps1 exists"
if (Test-Path $removeScriptPath) {
    $removeScript = [IO.File]::ReadAllText($removeScriptPath, [Text.Encoding]::UTF8)
    Assert-True ($removeScript -match 'orca worktree rm --worktree "path:\$Path" --delete-branch' -and $removeScript -match 'worktree_removal_in_progress') "remove-worktree.ps1 runs orca worktree rm --delete-branch and keeps waiting on worktree_removal_in_progress"
    $scriptBytes = [IO.File]::ReadAllBytes($removeScriptPath)
    Assert-True ($scriptBytes.Length -ge 3 -and $scriptBytes[0] -eq 0xEF -and $scriptBytes[1] -eq 0xBB -and $scriptBytes[2] -eq 0xBF) "remove-worktree.ps1 is UTF-8 with BOM (Windows PowerShell 5.1 reads Chinese literals correctly)"
}

# Validate all 12 skills exist and are listed in doc/arch/README.md
$all12Skills = @(
    "rb-root-init",
    "rb-project-init",
    "rb-draft",
    "rb-grill",
    "rb-to-spec",
    "rb-implement",
    "rb-tdd",
    "rb-arch-update",
    "rb-code-review",
    "rb-quick",
    "rb-merge",
    "rb-cleanup"
)
$archContent = Test-FileNonEmpty -RelativePath "doc/arch/README.md"
$missingInArch = @()
foreach ($sk in $all12Skills) {
    $skPath = Join-Path $repoRoot "skills/$sk/SKILL.md"
    if (-not (Test-Path -LiteralPath $skPath -PathType Leaf)) {
        $missingInArch += "$sk (SKILL.md missing)"
    } elseif ($null -ne $archContent -and $archContent -notmatch [regex]::Escape($sk)) {
        $missingInArch += "$sk (missing in doc/arch/README.md)"
    }
}
Assert-True ($missingInArch.Count -eq 0) "All 12 rb-* skills exist and are documented in doc/arch/README.md"
if ($missingInArch.Count -gt 0) {
    Write-Host "   -> Missing skills: $($missingInArch -join ', ')" -ForegroundColor Yellow
}

Write-Host "`n=== 7. Validate Embedded Step 0 Config Block Across 12 Skills ===" -ForegroundColor Cyan
$step0SkillNames = @(
    "rb-root-init",
    "rb-project-init",
    "rb-draft",
    "rb-grill",
    "rb-to-spec",
    "rb-implement",
    "rb-tdd",
    "rb-arch-update",
    "rb-code-review",
    "rb-quick",
    "rb-merge",
    "rb-cleanup"
)
$rbStartTag = '<!-- rb-config:start -->'
$rbEndTag = '<!-- rb-config:end -->'
$rbBlockMap = @{}
$rbMarkerOk = $true
foreach ($sk in $step0SkillNames) {
    $full = Join-Path $repoRoot "skills/$sk/SKILL.md"
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
        $rbMarkerOk = $false
        Write-Host "   -> Missing SKILL.md: $sk" -ForegroundColor Yellow
        continue
    }
    $c = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($full))
    if ($c.Length -gt 0 -and [int]$c[0] -eq 0xFEFF) { $c = $c.Substring(1) }
    $si = $c.IndexOf($rbStartTag)
    $ei = $c.IndexOf($rbEndTag)
    if ($si -lt 0 -or $ei -lt 0 -or $ei -lt $si) {
        $rbMarkerOk = $false
        Write-Host "   -> Missing rb-config markers: $sk" -ForegroundColor Yellow
        continue
    }
    $rbBlockMap[$sk] = $c.Substring($si, ($ei + $rbEndTag.Length) - $si)
}
Assert-True $rbMarkerOk "All 12 skills contain <!-- rb-config:start --> and <!-- rb-config:end --> markers"

$rbBaselineName = $step0SkillNames[0]
$rbBaseline = $rbBlockMap[$rbBaselineName]
$rbInconsistent = @()
foreach ($sk in $step0SkillNames) {
    if (-not $rbBlockMap.ContainsKey($sk)) { continue }
    if ($rbBlockMap[$sk] -ne $rbBaseline) { $rbInconsistent += $sk }
}
Assert-True ($rbMarkerOk -and $rbInconsistent.Count -eq 0) "Step 0 block content is identical across all 12 skills"
if ($rbInconsistent.Count -gt 0) {
    Write-Host "   -> Inconsistent skills: $($rbInconsistent -join ', ')" -ForegroundColor Yellow
}

if ($null -ne $rbBaseline) {
    $rbKwStop = [regex]::Unescape("\u505C\u6B62")
    $rbHasKeywords = ($rbBaseline -match 'rb-flow\.yml') -and
                     ($rbBaseline -match 'default') -and
                     ($rbBaseline -match 'extend') -and
                     ($rbBaseline -match '_Global_Doc') -and
                     ($rbBaseline -match [regex]::Escape($rbKwStop))
    Assert-True $rbHasKeywords "Step 0 block mentions rb-flow.yml, default, extend, _Global_Doc and stop-handling keyword"
    Assert-True (($rbBaseline -match [regex]::Escape('<ArchMaintain>')) -and ($rbBaseline -match [regex]::Escape('<ArchDir>'))) "Step 0 block resolves <ArchMaintain> and <ArchDir>"
    $rbKwFillIn = [regex]::Unescape("\u88DC\u9F4A")
    $rbKwTrailingSlash = [regex]::Unescape('\u4EE5 `/` \u7D50\u5C3E')
    $rbArchRuleOk = ($rbBaseline -match ('rb-root-init[^\r\n]{0,10}' + [regex]::Escape($rbKwFillIn))) -and ($rbBaseline -match [regex]::Escape($rbKwTrailingSlash))
    Assert-True $rbArchRuleOk "Step 0 block includes arch_maintain/arch_dir validation rules (rb-root-init fill-in and trailing slash)"
    Assert-True (($rbBaseline -match [regex]::Escape('<ProjectName>_Doc/')) -and ($rbBaseline -match [regex]::Escape('<WorkspaceRoot>'))) "Step 0 block resolves use: paths starting with <ProjectName>_Doc/ against <WorkspaceRoot> (personal rules outside the shared repo)"
}

$implFullPath = Join-Path $repoRoot "skills/rb-implement/SKILL.md"
$implRaw = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($implFullPath))
$rbKwConfig = [regex]::Unescape("\u914D\u7F6E")
$implReadsReadmeRole = $implRaw -match ('README\.md[^\r\n]{0,60}' + [regex]::Escape($rbKwConfig))
Assert-True (-not $implReadsReadmeRole) "skills/rb-implement/SKILL.md no longer reads role config from README.md"
Assert-True (($implRaw -match '<CoordinatorAgentArgs>') -and ($implRaw -match '<WorkerAgentArgs>') -and ($implRaw -match '<ReviewerAgentArgs>')) "skills/rb-implement/SKILL.md uses CoordinatorAgentArgs, WorkerAgentArgs and ReviewerAgentArgs placeholders"

$rbIronPath = '.opencode/skills/rb-iron-rules/SKILL.md'
$rbFourSkills = @("rb-draft", "rb-tdd", "rb-quick", "rb-code-review")
$rbIronViolations = @()
$rbIronPlaceholderMissing = @()
foreach ($sk in $rbFourSkills) {
    $full = Join-Path $repoRoot "skills/$sk/SKILL.md"
    $c = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($full))
    $si = $c.IndexOf($rbStartTag)
    $ei = $c.IndexOf($rbEndTag)
    if ($si -ge 0 -and $ei -ge $si) {
        $c = $c.Substring(0, $si) + $c.Substring($ei + $rbEndTag.Length)
    }
    if ($c -match [regex]::Escape($rbIronPath)) { $rbIronViolations += $sk }
    if ($c -notmatch '<IronRules>') { $rbIronPlaceholderMissing += $sk }
}
Assert-True ($rbIronViolations.Count -eq 0) "rb-draft/rb-tdd/rb-quick/rb-code-review use <IronRules> outside Step 0 (no hardcoded iron-rules path)"
if ($rbIronViolations.Count -gt 0) {
    Write-Host "   -> Hardcoded iron-rules path in: $($rbIronViolations -join ', ')" -ForegroundColor Yellow
}
Assert-True ($rbIronPlaceholderMissing.Count -eq 0) "rb-draft/rb-tdd/rb-quick/rb-code-review reference <IronRules> placeholder"
if ($rbIronPlaceholderMissing.Count -gt 0) {
    Write-Host "   -> Missing <IronRules> in: $($rbIronPlaceholderMissing -join ', ')" -ForegroundColor Yellow
}

Write-Host "`n=== 8. Validate Handoff-driven Spec Path Resolution ===" -ForegroundColor Cyan

function Get-ContentWithoutStep0 {
    param([string]$RelativePath)
    $full = Join-Path $repoRoot $RelativePath
    $c = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($full))
    if ($c.Length -gt 0 -and [int]$c[0] -eq 0xFEFF) { $c = $c.Substring(1) }
    $si = $c.IndexOf('<!-- rb-config:start -->')
    $ei = $c.IndexOf('<!-- rb-config:end -->')
    if ($si -ge 0 -and $ei -ge $si) {
        $c = $c.Substring(0, $si) + $c.Substring($ei + '<!-- rb-config:end -->'.Length)
    }
    return $c
}

$kwSpecPath = [regex]::Unescape("\u5C0D\u61C9 Spec \u8DEF\u5F91")
$kwSpecDir = '<SpecDir>'
$kwDefaultBaseBranch = '<DefaultBaseBranch>'

$toSpecBody = Get-ContentWithoutStep0 'skills/rb-to-spec/SKILL.md'
Assert-True ($toSpecBody -match [regex]::Escape($kwSpecDir)) "skills/rb-to-spec/SKILL.md uses $kwSpecDir outside Step 0"
Assert-True ($toSpecBody -match [regex]::Escape($kwDefaultBaseBranch)) "skills/rb-to-spec/SKILL.md uses $kwDefaultBaseBranch outside Step 0 (Base Branch fallback)"
Assert-True ($toSpecBody -match [regex]::Escape($kwSpecPath)) "skills/rb-to-spec/SKILL.md handoff template contains '$kwSpecPath'"

$downstreamSkills = @("rb-implement", "rb-tdd", "rb-code-review", "rb-merge", "rb-quick")
$hardcodedSpecHits = @()
foreach ($sk in $downstreamSkills) {
    $body = Get-ContentWithoutStep0 "skills/$sk/SKILL.md"
    if ($body -match [regex]::Escape('specs/YYYY-MM-DD')) { $hardcodedSpecHits += "$sk contains hardcoded specs/YYYY-MM-DD path" }
    if ($body -match [regex]::Escape('git add specs/')) { $hardcodedSpecHits += "$sk contains 'git add specs/'" }
}
Assert-True ($hardcodedSpecHits.Count -eq 0) "Downstream skills (rb-implement, rb-tdd, rb-code-review, rb-merge, rb-quick) no longer hardcode specs/YYYY-MM-DD paths or 'git add specs/' outside Step 0"
if ($hardcodedSpecHits.Count -gt 0) {
    $hardcodedSpecHits | ForEach-Object { Write-Host "   -> $_" -ForegroundColor Yellow }
}

$implBody = Get-ContentWithoutStep0 'skills/rb-implement/SKILL.md'
Assert-True ($implBody -match [regex]::Escape($kwSpecPath)) "skills/rb-implement/SKILL.md moves and commits specs by handoff '$kwSpecPath'"

Write-Host "`n=== 9. Validate Project Init v2 (diff-only config, overridden pillars & v1 migration) ===" -ForegroundColor Cyan
# 只寫差異 (\u53EA\u5BEB\u5DEE\u7570), v1 遷移 (v1 \u9077\u79FB), 被覆蓋時不建立對應支柱, 角色|\u6A21\u578B\u914D\u7F6E, v1 \u2192 v2 \u9077\u79FB
$kwDiffOnly = [regex]::Unescape("\u53EA\u5BEB\u5DEE\u7570")
$kwV1Migration = [regex]::Unescape("v1 \u9077\u79FB")
$kwOverriddenNoPillar = [regex]::Unescape("\u88AB\u8986\u84CB\u6642\u4E0D\u5EFA\u7ACB\u5C0D\u61C9\u652F\u67F1")
$kwRoleOrModel = [regex]::Unescape("\u89D2\u8272|\u6A21\u578B\u914D\u7F6E")
$kwV1ToV2Heading = [regex]::Unescape("v1 \u2192 v2 \u9077\u79FB")

if ($null -ne $readmeContent) {
    Assert-True ($readmeContent -match 'rb-flow\.yml' -and $readmeContent -match [regex]::Escape($kwV1ToV2Heading)) "README.md covers rb-flow.yml configuration and the v1 -> v2 migration section"
}

$projInitV2 = Get-ContentWithoutStep0 'skills/rb-project-init/SKILL.md'
Assert-True ($projInitV2 -match [regex]::Escape('_Project_Doc')) "skills/rb-project-init/SKILL.md builds workspace skeleton from templates/_Project_Doc"
Assert-True ($projInitV2 -match 'rb-flow\.yml' -and $projInitV2 -match [regex]::Escape($kwDiffOnly)) "skills/rb-project-init/SKILL.md writes only differing keys into project rb-flow.yml"
Assert-True ($projInitV2 -match 'iron_rules' -and $projInitV2 -match 'spec_dir' -and $projInitV2 -match [regex]::Escape($kwOverriddenNoPillar)) "skills/rb-project-init/SKILL.md skips pillar creation when iron_rules/spec_dir are overridden"
Assert-True ($projInitV2 -match [regex]::Escape($kwV1Migration)) "skills/rb-project-init/SKILL.md includes the v1 migration flow"
Assert-True ($projInitV2 -notmatch ('README\.md[^\r\n]{0,12}(' + $kwRoleOrModel + ')')) "skills/rb-project-init/SKILL.md no longer writes role/model config into README.md"
Assert-True ($projInitV2 -notmatch [regex]::Escape($oldTplName)) "skills/rb-project-init/SKILL.md no longer mentions $oldTplName"

$legacyRefs = @()
foreach ($scanRoot in @('skills', 'templates')) {
    $scanFull = Join-Path $repoRoot $scanRoot
    if (Test-Path -LiteralPath $scanFull -PathType Container) {
        foreach ($f in Get-ChildItem -LiteralPath $scanFull -Recurse -File) {
            $raw = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($f.FullName))
            if ($raw -match [regex]::Escape($oldTplName)) { $legacyRefs += $f.FullName }
        }
    }
}
Assert-True ($legacyRefs.Count -eq 0) "skills/ and templates/ contain no legacy $oldTplName references"
if ($legacyRefs.Count -gt 0) {
    $legacyRefs | ForEach-Object { Write-Host "   -> $_" -ForegroundColor Yellow }
}

Write-Host "`n=== 10. Validate Blueprint Maintenance Convergence (ArchDir/ArchMaintain switch) ===" -ForegroundColor Cyan
$rbArchSwitchSkills = @("rb-arch-update", "rb-implement", "rb-quick")
$rbDocArchHits = @()
foreach ($sk in $rbArchSwitchSkills) {
    $body = Get-ContentWithoutStep0 "skills/$sk/SKILL.md"
    if ($body -match 'doc/arch') { $rbDocArchHits += $sk }
}
Assert-True ($rbDocArchHits.Count -eq 0) "rb-arch-update/rb-implement/rb-quick mention no 'doc/arch' outside Step 0 (including frontmatter)"
if ($rbDocArchHits.Count -gt 0) {
    Write-Host "   -> Hardcoded doc/arch in: $($rbDocArchHits -join ', ')" -ForegroundColor Yellow
}

$rbKwRunArchUpdate = [regex]::Unescape("\u57F7\u884C") + ' `rb-arch-update`'
$rbKwSyncUpdate = [regex]::Unescape("\u540C\u6B65\u66F4\u65B0")
$rbMaintainDescHits = @()
foreach ($sk in @("rb-implement", "rb-quick")) {
    $body = Get-ContentWithoutStep0 "skills/$sk/SKILL.md"
    if (($body -match [regex]::Escape($rbKwSyncUpdate)) -and ($body -match 'README\.md')) { $rbMaintainDescHits += "$sk keeps a '同步更新 README.md' blueprint maintenance description" }
    if ($body -notmatch [regex]::Escape($rbKwRunArchUpdate)) { $rbMaintainDescHits += "$sk does not contain '執行 rb-arch-update'" }
}
Assert-True ($rbMaintainDescHits.Count -eq 0) "rb-implement/rb-quick delegate to '執行 rb-arch-update' and no longer describe blueprint index maintenance themselves"
if ($rbMaintainDescHits.Count -gt 0) {
    $rbMaintainDescHits | ForEach-Object { Write-Host "   -> $_" -ForegroundColor Yellow }
}

$kwCoordinatorPrompt = [regex]::Unescape("\u5168\u90E8\u5B8C\u6210\u5F8C\u57F7\u884C rb-arch-update")
$kwForbiddenPrompt = [regex]::Unescape("\u66F4\u65B0 doc/arch/ \u85CD\u5716")
$promptFiles = @("skills/rb-implement/SKILL.md", "README.md")
$promptHits = @()
foreach ($pf in $promptFiles) {
    $full = Join-Path $repoRoot $pf
    $c = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($full))
    if ($c -notmatch [regex]::Escape($kwCoordinatorPrompt)) { $promptHits += "$pf missing '$kwCoordinatorPrompt'" }
    if ($c -match [regex]::Escape($kwForbiddenPrompt)) { $promptHits += "$pf still contains '$kwForbiddenPrompt'" }
}
Assert-True ($promptHits.Count -eq 0) "Coordinator prompt in rb-implement/README/templates uses the shared '$kwCoordinatorPrompt' string and no longer hardcodes 'doc/arch/'"
if ($promptHits.Count -gt 0) {
    $promptHits | ForEach-Object { Write-Host "   -> $_" -ForegroundColor Yellow }
}

Write-Host "`n=== 11. Validate ArchDir readers, code-review switch and ADR switch ===" -ForegroundColor Cyan
$rbReaderSkills = @("rb-draft", "rb-grill", "rb-tdd", "rb-code-review", "rb-to-spec")
$rbReaderDocArchHits = @()
foreach ($sk in $rbReaderSkills) {
    $body = Get-ContentWithoutStep0 "skills/$sk/SKILL.md"
    if ($body -match 'doc/arch') { $rbReaderDocArchHits += $sk }
}
$smellsBody = Get-ContentWithoutStep0 "skills/rb-code-review/smells.md"
if ($smellsBody -match 'doc/arch') { $rbReaderDocArchHits += "skills/rb-code-review/smells.md" }
Assert-True ($rbReaderDocArchHits.Count -eq 0) "rb-draft/rb-grill/rb-tdd/rb-code-review/rb-to-spec and smells.md mention no 'doc/arch' outside Step 0 (including frontmatter)"
if ($rbReaderDocArchHits.Count -gt 0) {
    Write-Host "   -> Hardcoded doc/arch in: $($rbReaderDocArchHits -join ', ')" -ForegroundColor Yellow
}

$rbKwNoArchIndex = [regex]::Unescape("\u672C\u5C08\u6848\u6C92\u6709\u85CD\u5716\u7D22\u5F15")
$rbReaderPlaceholderMissing = @()
foreach ($sk in @("rb-draft", "rb-grill", "rb-tdd", "rb-code-review")) {
    $body = Get-ContentWithoutStep0 "skills/$sk/SKILL.md"
    if ($body -notmatch [regex]::Escape('<ArchDir>')) { $rbReaderPlaceholderMissing += "$sk missing <ArchDir>" }
    if ($body -notmatch [regex]::Escape($rbKwNoArchIndex)) { $rbReaderPlaceholderMissing += "$sk missing '$rbKwNoArchIndex'" }
}
Assert-True ($rbReaderPlaceholderMissing.Count -eq 0) "rb-draft/rb-grill/rb-tdd/rb-code-review use <ArchDir> and note '$rbKwNoArchIndex'"
if ($rbReaderPlaceholderMissing.Count -gt 0) {
    $rbReaderPlaceholderMissing | ForEach-Object { Write-Host "   -> $_" -ForegroundColor Yellow }
}

$rbKwArchDisabledCodeReview = [regex]::Unescape("\u672C\u5C08\u6848\u672A\u555F\u7528\u85CD\u5716\u7DAD\u8B77")
$rbCodeReviewBody = Get-ContentWithoutStep0 "skills/rb-code-review/SKILL.md"
Assert-True (($rbCodeReviewBody -match [regex]::Escape('<ArchMaintain>')) -and ($rbCodeReviewBody -match [regex]::Escape($rbKwArchDisabledCodeReview))) "rb-code-review uses <ArchMaintain> and states '$rbKwArchDisabledCodeReview' when disabled"
$rbKwSyncState = [regex]::Unescape("\u9435\u5247\u8207\u85CD\u5716\u540C\u6B65\u72C0\u614B")
Assert-True ($rbCodeReviewBody -match [regex]::Escape($rbKwSyncState)) "rb-code-review review template uses '$rbKwSyncState' wording"

$rbToSpecBodyForAdr = Get-ContentWithoutStep0 "skills/rb-to-spec/SKILL.md"
$rbKwArchAdrPath = [regex]::Escape('<ArchDir>adr/')
$rbKwSkipAdr = [regex]::Unescape("\u7565\u904E")
$rbAdrOk = ($rbToSpecBodyForAdr -match $rbKwArchAdrPath) -and
           ($rbToSpecBodyForAdr -match ('<ArchMaintain>[^\r\n]{0,80}' + [regex]::Escape($rbKwSkipAdr)))
Assert-True $rbAdrOk "rb-to-spec writes ADRs under <ArchDir>adr/ and skips them when <ArchMaintain> is false"

Write-Host "`n=== 12. Validate rb-project-init arch switch and global doc/arch scan ===" -ForegroundColor Cyan
$projInitArchBody = Get-ContentWithoutStep0 'skills/rb-project-init/SKILL.md'
$kwNoBlueprintFiles = [regex]::Unescape("\u4E0D\u5EFA\u7ACB\u4EFB\u4F55\u85CD\u5716")
$projInitArchOk = ($projInitArchBody -match 'arch_maintain') -and
                  ($projInitArchBody -match 'arch_dir') -and
                  ($projInitArchBody -match [regex]::Escape('<ArchMaintain>')) -and
                  ($projInitArchBody -match [regex]::Escape('/<ArchDir>')) -and
                  ($projInitArchBody -match [regex]::Escape($kwNoBlueprintFiles))
Assert-True $projInitArchOk "skills/rb-project-init/SKILL.md asks arch_maintain/arch_dir, uses <ArchMaintain>/<ArchDir>, the /<ArchDir> exclude and '$kwNoBlueprintFiles' when disabled"
Assert-True ($projInitArchBody -notmatch [regex]::Escape('/doc/arch/')) "skills/rb-project-init/SKILL.md no longer hardcodes the '/doc/arch/' exclude rule"

$projectAgentsContent = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes((Join-Path $repoRoot 'templates/project-AGENTS.md')))
Assert-True (($projectAgentsContent -match [regex]::Escape('<ArchDir>')) -and ($projectAgentsContent -notmatch 'doc/arch')) "templates/project-AGENTS.md uses <ArchDir> and no longer hardcodes doc/arch"

$rbGlobalDocArchHits = @()
foreach ($skDir in Get-ChildItem -LiteralPath (Join-Path $repoRoot 'skills') -Directory) {
    $skRel = "skills/$($skDir.Name)/SKILL.md"
    if (Test-Path -LiteralPath (Join-Path $repoRoot $skRel) -PathType Leaf) {
        $body = Get-ContentWithoutStep0 $skRel
        if ($body -match 'doc/arch') { $rbGlobalDocArchHits += $skRel }
    }
}
$smellsGlobalBody = Get-ContentWithoutStep0 'skills/rb-code-review/smells.md'
if ($smellsGlobalBody -match 'doc/arch') { $rbGlobalDocArchHits += 'skills/rb-code-review/smells.md' }
Assert-True ($rbGlobalDocArchHits.Count -eq 0) "No 'doc/arch' appears in any skills/*/SKILL.md or smells.md outside the Step 0 config block (including frontmatter)"
if ($rbGlobalDocArchHits.Count -gt 0) {
    $rbGlobalDocArchHits | ForEach-Object { Write-Host "   -> $_" -ForegroundColor Yellow }
}

Write-Host "`n=== 13. Validate Project README Auto-Injection (hook / plugin) ===" -ForegroundColor Cyan
$readmeTestScript = Join-Path $repoRoot "tests/test-project-readme.ps1"
$readmeTestExists = Test-Path -LiteralPath $readmeTestScript -PathType Leaf
Assert-True $readmeTestExists "tests/test-project-readme.ps1 exists"
if ($readmeTestExists) {
    & powershell -NoProfile -File $readmeTestScript
    Assert-True ($LASTEXITCODE -eq 0) "tests/test-project-readme.ps1 passes (exit code 0)"
}
Assert-True (Test-Path -LiteralPath (Join-Path $repoRoot 'hooks/project-readme.mjs') -PathType Leaf) "hooks/project-readme.mjs exists"
Assert-True (Test-Path -LiteralPath (Join-Path $repoRoot 'hooks/opencode-plugin.mjs') -PathType Leaf) "hooks/opencode-plugin.mjs exists"

$rootInitHookBody = Get-ContentWithoutStep0 'skills/rb-root-init/SKILL.md'
Assert-True ($rootInitHookBody -match 'SessionStart') "skills/rb-root-init/SKILL.md documents Claude Code SessionStart hook installation"
Assert-True ($rootInitHookBody -match [regex]::Escape('rb-project-readme.js')) "skills/rb-root-init/SKILL.md documents opencode rb-project-readme.js plugin installation"

$kwNoReread = [regex]::Unescape("\u4E0D\u91CD\u8B80")
$draftHookBody = Get-ContentWithoutStep0 'skills/rb-draft/SKILL.md'
Assert-True (($draftHookBody -match 'context') -and ($draftHookBody -match [regex]::Escape($kwNoReread))) "skills/rb-draft/SKILL.md only reads _Doc/README.md when context lacks it (context ... $kwNoReread)"

if ($failed -gt 0) {
    Write-Host "`n[RESULT] Validation FAILED with $failed error(s)." -ForegroundColor Red
    exit 1
} else {
    Write-Host "`n[RESULT] All validation checks PASSED!" -ForegroundColor Green
    exit 0
}
