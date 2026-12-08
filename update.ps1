# push local script edits to GitHub
# usage: right-click -> Run with PowerShell, or: powershell -ExecutionPolicy Bypass -File update.ps1

Set-Location $PSScriptRoot

git add -A
$changes = git status --porcelain
if (-not $changes) {
    Write-Host "nothing changed" -ForegroundColor Yellow
    exit 0
}

$msg = Read-Host "commit message (enter for 'update scripts')"
if ([string]::IsNullOrWhiteSpace($msg)) { $msg = "update scripts" }

git commit -m $msg
git push

Write-Host "pushed. raw URLs are live:" -ForegroundColor Green
Write-Host "  https://raw.githubusercontent.com/qfcl-prog/dahood-scripts/main/AutoFarm.lua"
Write-Host "  https://raw.githubusercontent.com/qfcl-prog/dahood-scripts/main/DaHoodOperator.lua"
Write-Host "  https://raw.githubusercontent.com/qfcl-prog/dahood-scripts/main/Loader.lua"
