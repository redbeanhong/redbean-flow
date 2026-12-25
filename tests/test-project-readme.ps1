Param()
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$repoRoot = Split-Path -Parent $PSScriptRoot
$hookScript = Join-Path $repoRoot "hooks/project-readme.mjs"
$pluginScript = Join-Path $repoRoot "hooks/opencode-plugin.mjs"

$failed = 0

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if ($Condition) {
        Write-Host "[PASS] $Message" -ForegroundColor Green
    } else {
        Write-Host "[FAIL] $Message" -ForegroundColor Red
        $script:failed++
    }
}

function Contains-CI {
    param([string]$Haystack, [string]$Needle)
    if ($null -eq $Haystack) { return $false }
    return ($Haystack.ToLowerInvariant().Contains($Needle.ToLowerInvariant()))
}

function Write-Utf8File {
    param([string]$Path, [string]$Content)
    [System.IO.File]::WriteAllText($Path, $Content, (New-Object System.Text.UTF8Encoding($false)))
}

function Init-GitRepo {
    param([string]$Path)
    git -C $Path init -q
    if ($LASTEXITCODE -ne 0) { throw "git init failed in $Path" }
    git -C $Path config user.email "test@example.com"
    git -C $Path config user.name "Test"
    Write-Utf8File -Path (Join-Path $Path "placeholder.txt") -Content "placeholder`n"
    git -C $Path add -A
    git -C $Path commit -q -m "init"
    if ($LASTEXITCODE -ne 0) { throw "git commit failed in $Path" }
}

function Invoke-ProjectReadmeCli {
    param(
        [string]$Cwd,
        [string]$WorkspaceRoot,
        [string]$StdinJson = ''
    )
    Push-Location -LiteralPath $Cwd
    try {
        # 一律以管線送入 stdin（預設空字串），避免 CLI 繼承父程序未關閉的 stdin pipe 而永久阻塞
        $output = $StdinJson | & node $hookScript --workspace-root $WorkspaceRoot 2>$null
        $code = $LASTEXITCODE
    } finally {
        Pop-Location
    }
    return [pscustomobject]@{ Output = ($output -join "`n"); Code = $code }
}

$tmp = Join-Path $env:TEMP ("rb-readme-test-" + [guid]::NewGuid().ToString("N"))
try {
    New-Item -ItemType Directory -Path $tmp | Out-Null
    $ws = Join-Path $tmp "ws"
    New-Item -ItemType Directory -Path $ws | Out-Null

    # --- 主 repo 與個人工作區 README ---
    $repo = Join-Path $tmp "repo"
    New-Item -ItemType Directory -Path $repo | Out-Null
    $repoDoc = Join-Path $ws "repo_Doc"
    New-Item -ItemType Directory -Path $repoDoc | Out-Null
    $repoReadme = Join-Path $repoDoc "README.md"
    Write-Utf8File -Path $repoReadme -Content "# 專案規則`nFIRST_LINE_MARKER`n"
    Init-GitRepo -Path $repo

    $wt = Join-Path $tmp "repo-worktree"
    git -C $repo worktree add -q --detach $wt HEAD
    if ($LASTEXITCODE -ne 0) { throw "git worktree add failed" }

    # Testing Seam 1.1：主 repo
    $r = Invoke-ProjectReadmeCli -Cwd $repo -WorkspaceRoot $ws
    Assert-True ($r.Code -eq 0) "CLI exits 0 in main repo"
    Assert-True (Contains-CI $r.Output "自動載入，不需再讀一次") "Output contains injection header in main repo"
    Assert-True (Contains-CI $r.Output "FIRST_LINE_MARKER") "Output contains README content in main repo"
    Assert-True (Contains-CI $r.Output (Resolve-Path -LiteralPath $repoReadme).Path) "Header contains README absolute path"

    # Testing Seam 1.2：worktree 內仍取主 repo 的 README
    $r = Invoke-ProjectReadmeCli -Cwd $wt -WorkspaceRoot $ws
    Assert-True ($r.Code -eq 0) "CLI exits 0 in worktree"
    Assert-True (Contains-CI $r.Output "FIRST_LINE_MARKER") "Worktree output resolves main repo README"

    # Testing Seam 1.3：專案沒有 _Doc
    $repoNoDoc = Join-Path $tmp "norepo"
    New-Item -ItemType Directory -Path $repoNoDoc | Out-Null
    Init-GitRepo -Path $repoNoDoc
    $r = Invoke-ProjectReadmeCli -Cwd $repoNoDoc -WorkspaceRoot $ws
    Assert-True ($r.Code -eq 0) "CLI exits 0 when project has no _Doc"
    Assert-True ([string]::IsNullOrWhiteSpace($r.Output)) "CLI prints nothing when project has no _Doc"

    # Testing Seam 1.4：不在 git 內
    $plain = Join-Path $tmp "plain"
    New-Item -ItemType Directory -Path $plain | Out-Null
    $r = Invoke-ProjectReadmeCli -Cwd $plain -WorkspaceRoot $ws
    Assert-True ($r.Code -eq 0) "CLI exits 0 outside git"
    Assert-True ([string]::IsNullOrWhiteSpace($r.Output)) "CLI prints nothing outside git"

    # Testing Seam 1.5：README 201 行
    $lineCount = 201
    $lines = New-Object System.Collections.Generic.List[string]
    for ($i = 1; $i -le $lineCount; $i++) {
        if ($i -eq 1) { $lines.Add("LINE_1_MARKER") }
        elseif ($i -eq $lineCount) { $lines.Add("LINE_201_MARKER") }
        else { $lines.Add("line $i") }
    }
    Write-Utf8File -Path $repoReadme -Content (($lines -join "`n") + "`n")
    $r = Invoke-ProjectReadmeCli -Cwd $repo -WorkspaceRoot $ws
    Assert-True ($r.Code -eq 0) "CLI exits 0 for 201-line README"
    Assert-True (Contains-CI $r.Output "LINE_1_MARKER") "201-line README keeps first line (not truncated)"
    Assert-True (Contains-CI $r.Output "LINE_201_MARKER") "201-line README keeps last line (not truncated)"
    Assert-True (Contains-CI $r.Output "建議瘦身") "201-line README appends size warning"

    # Testing Seam 1.6：stdin 的 cwd 優先於 process cwd
    $stdinJson = (@{ cwd = $repo } | ConvertTo-Json -Compress)
    $r = Invoke-ProjectReadmeCli -Cwd $plain -WorkspaceRoot $ws -StdinJson $stdinJson
    Assert-True ($r.Code -eq 0) "CLI exits 0 with stdin cwd"
    Assert-True (Contains-CI $r.Output "LINE_201_MARKER") "CLI uses stdin cwd instead of process cwd"

    # Testing Seam 1.7：資料夾名稱含中文
    $cnRepo = Join-Path $tmp "中文專案"
    New-Item -ItemType Directory -Path $cnRepo | Out-Null
    $cnDoc = Join-Path $ws "中文專案_Doc"
    New-Item -ItemType Directory -Path $cnDoc | Out-Null
    Write-Utf8File -Path (Join-Path $cnDoc "README.md") -Content "# 中文規則`nCHINESE_MARKER`n"
    Init-GitRepo -Path $cnRepo
    $r = Invoke-ProjectReadmeCli -Cwd $cnRepo -WorkspaceRoot $ws
    Assert-True ($r.Code -eq 0) "CLI exits 0 for Chinese folder name"
    Assert-True (Contains-CI $r.Output "CHINESE_MARKER") "Chinese folder name resolves README"
    Assert-True (Contains-CI $r.Output "中文專案") "Chinese project name appears in header"

    # --- Testing Seam 2：opencode plugin ---
    $pluginUrl = ([System.Uri]::new((Resolve-Path -LiteralPath $pluginScript).Path)).AbsoluteUri
    $pluginJs = @"
import fs from 'node:fs';
import { createProjectReadmePlugin } from '$pluginUrl';
const make = () => createProjectReadmePlugin({ workspaceRoot: process.env.RB_WS });
async function loadV2(directory) {
  const hooks = {};
  await make().setup({ location: { directory }, session: { hook: async (name, cb) => { hooks[name] = cb; } } });
  return hooks;
}
async function run(hook, ...before) {
  const out = { system: [] };
  await hook(...before, out);
  return out.system;
}
const v1Hook = 'experimental.chat.system.transform';
const plugin = make();
const v2 = await loadV2(process.env.RB_DIR);
const v1 = await plugin.server({ directory: process.env.RB_DIR });
const first = await run(v2.context);
const v1First = await run(v1[v1Hook], {});
fs.appendFileSync(process.env.RB_README, '\nPLUGIN_EXTRA_MARKER\n');
const future = new Date(Date.now() + 5000);
fs.utimesSync(process.env.RB_README, future, future);
const second = await run(v2.context);
const v1Second = await run(v1[v1Hook], {});
const v2Plain = await loadV2(process.env.RB_PLAIN);
const v1Plain = await plugin.server({ directory: process.env.RB_PLAIN });
process.stdout.write(JSON.stringify({
  id: plugin.id,
  hooks: Object.keys(v2).sort().join(','),
  partTypes: first.map((p) => p.type).join(','),
  first: first.map((p) => p.text),
  second: second.map((p) => p.text),
  notGit: await run(v2Plain.context),
  v1First, v1Second,
  v1NotGit: await run(v1Plain[v1Hook], {}),
}));
"@

    $env:RB_WS = $ws
    $env:RB_DIR = $repo
    $env:RB_README = $repoReadme
    $env:RB_PLAIN = $plain
    try {
        $nodeOut = & node --input-type=module -e $pluginJs 2>$null
        $nodeCode = $LASTEXITCODE
    } finally {
        Remove-Item Env:RB_WS, Env:RB_DIR, Env:RB_README, Env:RB_PLAIN -ErrorAction SilentlyContinue
    }
    Assert-True ($nodeCode -eq 0) "Plugin script runs without error"
    $data = $nodeOut | ConvertFrom-Json
    $firstText = (@($data.first) -join "`n")
    $secondText = (@($data.second) -join "`n")
    $notGitCount = if ($null -eq $data.notGit) { 0 } else { @($data.notGit).Count }
    Assert-True (Contains-CI $firstText "LINE_201_MARKER") "Plugin pushes README content when present"
    Assert-True (-not (Contains-CI $firstText "PLUGIN_EXTRA_MARKER")) "Plugin first push excludes later marker"
    Assert-True (Contains-CI $secondText "PLUGIN_EXTRA_MARKER") "Plugin re-reads README after mtime change"
    Assert-True ($notGitCount -eq 0) "Plugin pushes nothing when directory is not a git repo"
    Assert-True (-not [string]::IsNullOrWhiteSpace($data.id)) "Plugin default export has an id (required by opencode v2)"
    Assert-True ($data.hooks -eq "compaction,context,generate") "Plugin v2 registers context, compaction and generate hooks"
    Assert-True ($data.partTypes -eq "text") "Plugin v2 pushes a single text system part"
    $v1FirstText = (@($data.v1First) -join "`n")
    $v1SecondText = (@($data.v1Second) -join "`n")
    Assert-True (Contains-CI $v1FirstText "LINE_201_MARKER") "Plugin v1 hook pushes README content when present"
    Assert-True (Contains-CI $v1SecondText "PLUGIN_EXTRA_MARKER") "Plugin v1 hook re-reads README after mtime change"
    Assert-True (@($data.v1NotGit | Where-Object { $_ }).Count -eq 0) "Plugin v1 hook pushes nothing when directory is not a git repo"
} finally {
    if (Test-Path -LiteralPath $tmp) {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if ($failed -gt 0) {
    Write-Host "`n[RESULT] test-project-readme FAILED with $failed error(s)." -ForegroundColor Red
    exit 1
} else {
    Write-Host "`n[RESULT] test-project-readme all checks PASSED!" -ForegroundColor Green
    exit 0
}
