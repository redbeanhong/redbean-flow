<#
rb-cleanup Step 2 專用：在主 Repo 的 Orca 終端機分頁中執行，移除任務 Worktree 與任務分支並顯示進度。
必須由「不屬於目標 Worktree」的 terminal 執行，否則 Orca（>= 1.4.287）會以
caller_terminal_in_target_workspace 拒絕。
#>
param(
    [Parameter(Mandatory = $true)][string]$Path,
    [Parameter(Mandatory = $true)][string]$Branch,
    [Parameter(Mandatory = $true)][string]$RepoPath,
    [int]$TimeoutMinutes = 15
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

function Test-BranchExists {
    git -C $RepoPath show-ref --verify --quiet "refs/heads/$Branch"
    return ($LASTEXITCODE -eq 0)
}

Write-Host ""
Write-Host "▶ 正在收掉工作區" -ForegroundColor Cyan
Write-Host "  Worktree：$Path"
Write-Host "  分支    ：$Branch"
Write-Host "  node_modules 多的話要 3～6 分鐘，請勿關閉此分頁…" -ForegroundColor Yellow
Write-Host ""

$raw = orca worktree rm --worktree "path:$Path" --delete-branch --json 2>&1 | Out-String
try {
    $res = $raw | ConvertFrom-Json
} catch {
    Write-Host "❌ 無法解析 orca 回應：" -ForegroundColor Red
    Write-Host $raw
    exit 1
}

if (-not $res.ok) {
    if ($res.error.code -ne 'worktree_removal_in_progress') {
        Write-Host "❌ 刪除失敗（$($res.error.code)）：$($res.error.message)" -ForegroundColor Red
        exit 1
    }
    Write-Host "Orca 仍在背景刪除，繼續等待…"
}

Write-Host -NoNewline "等待刪除完成"
$deadline = (Get-Date).AddMinutes($TimeoutMinutes)
while (((Test-Path -LiteralPath $Path) -or (Test-BranchExists)) -and (Get-Date) -lt $deadline) {
    Write-Host -NoNewline "."
    Start-Sleep -Seconds 5
}
Write-Host ""

$dirLeft = Test-Path -LiteralPath $Path
$branchLeft = Test-BranchExists
if ($dirLeft -or $branchLeft) {
    Write-Host "⚠️ 等候 $TimeoutMinutes 分鐘仍未完成，請手動確認：" -ForegroundColor Yellow
    if ($dirLeft) { Write-Host "  - 資料夾還在：$Path" }
    if ($branchLeft) { Write-Host "  - 分支還在：$Branch" }
    exit 1
}

Write-Host "✅ 工作區與分支都已刪除，可以關閉此分頁。" -ForegroundColor Green
