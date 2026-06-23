# publish_latest_snapshot.ps1
#
# Copies the latest gantt_public_snapshot.html (downloaded from the browser
# Export public snapshot button) into this repo as index.html.
#
# Does NOT commit. Does NOT push. User must verify and approve before pushing.

$repoRoot = $PSScriptRoot
$dest     = Join-Path $repoRoot "index.html"

# Search for the snapshot file in C:\Downloads
$source = Get-ChildItem -Path "C:\Downloads" -Filter "gantt_public_snapshot.html" -Recurse -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if (-not $source) {
    Write-Host "ERROR: gantt_public_snapshot.html was not found under C:\Downloads" -ForegroundColor Red
    Write-Host "Please export the snapshot from your browser first (click 'Export public snapshot')."
    exit 1
}

Write-Host "Found snapshot : $($source.FullName)  (modified $($source.LastWriteTime))"
Write-Host "Copying to     : $dest"
Copy-Item -Path $source.FullName -Destination $dest -Force

# --- Validation ---------------------------------------------------------------
$content = Get-Content -Path $dest -Raw -Encoding UTF8
$checks  = @("Upgrade Plan", "TOTAL", "Static published snapshot")
$allOk   = $true

Write-Host ""
Write-Host "--- Validation ---"
foreach ($check in $checks) {
    if ($content -match [regex]::Escape($check)) {
        Write-Host "  OK : '$check' found." -ForegroundColor Green
    } else {
        Write-Host "  FAIL: '$check' NOT found in snapshot!" -ForegroundColor Red
        $allOk = $false
    }
}

# Extra check: make sure no <script src that loads dynamic libraries survived
if ($content -match '<script\s+src') {
    Write-Host "  WARN: External <script src> tags found. Check the snapshot." -ForegroundColor Yellow
} else {
    Write-Host "  OK : No external script references found." -ForegroundColor Green
}

Write-Host ""

if ($allOk) {
    Write-Host "Validation passed." -ForegroundColor Green
    Write-Host ""
    Write-Host "--- git status ---"
    git -C $repoRoot status
    Write-Host ""
    Write-Host "Please open index.html in your browser and verify it looks correct."
    Write-Host "When you are satisfied, run from this folder:"
    Write-Host "  git add index.html"
    Write-Host "  git commit -m 'Publish snapshot $(Get-Date -Format yyyy-MM-dd)'"
    Write-Host "  git push"
} else {
    Write-Host "Validation FAILED. index.html may not be a valid snapshot." -ForegroundColor Red
    Write-Host "Please re-export from the browser and run this script again."
}
