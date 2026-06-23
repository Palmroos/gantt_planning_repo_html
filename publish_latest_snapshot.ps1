# publish_latest_snapshot.ps1
#
# Finds latest exported gantt_public_snapshot.html, validates content,
# copies to index.html in this repo, commits and pushes to GitHub Pages.
#
# Fully automated flow:
# snapshot -> html repo -> commit -> push

$ErrorActionPreference = "Stop"

$repoRoot = $PSScriptRoot
$dest = Join-Path $repoRoot "index.html"
$expectedRemote = "https://github.com/Palmroos/gantt_planning_repo_html.git"

function Fail([string]$message) {
    Write-Host "ERROR: $message" -ForegroundColor Red
    exit 1
}

function Run-Git([string]$args) {
    $output = & git -C $repoRoot $args 2>&1
    if ($LASTEXITCODE -ne 0) {
        $text = ($output | Out-String).Trim()
        if ([string]::IsNullOrWhiteSpace($text)) {
            $text = "git $args failed"
        }
        Fail $text
    }
    return $output
}

# a) Find latest snapshot in Downloads
$source = Get-ChildItem -Path "C:\Users\magn10\Downloads" -Filter "gantt_public_snapshot*" -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if (-not $source) {
    Write-Host "ERROR: No snapshot found"
    exit 1
}

# Handle potential double .html extension
$sourceFileName = $source.Name
if ($sourceFileName -match "\.html\.html$") {
    $sourceFileName = $sourceFileName -replace "\.html\.html$", ".html"
}

Write-Host "Using snapshot: $sourceFileName"

# b) Copy snapshot to publishing index.html
$sourceContent = Get-Content -Path $source.FullName -Raw -Encoding UTF8

# c) Validate required markers before writing
$required = @("Upgrade Plan", "TOTAL")
foreach ($token in $required) {
    if ($sourceContent -notmatch [regex]::Escape($token)) {
        Fail "Snapshot missing required text: $token"
    }
}

$existingContent = ""
if (Test-Path $dest) {
    $existingContent = Get-Content -Path $dest -Raw -Encoding UTF8
}

if ($existingContent -eq $sourceContent) {
    Write-Host "No changes"
    exit 0
}

Copy-Item -Path $source.FullName -Destination $dest -Force
Write-Host "Copied snapshot to $dest"

# d) Commit updated index.html
Run-Git "add index.html" | Out-Null

$cachedDiff = Run-Git "diff --cached --name-only"
if (-not ($cachedDiff -match "(^|\\s)index\\.html($|\\s)")) {
    Write-Host "No changes"
    exit 0
}

$commitOutput = & git -C $repoRoot commit -m "auto publish gantt snapshot" 2>&1
if ($LASTEXITCODE -ne 0) {
    $commitText = ($commitOutput | Out-String)
    if ($commitText -match "nothing to commit") {
        Write-Host "No changes"
        exit 0
    }
    Fail ($commitText.Trim())
}
Write-Host ($commitOutput | Out-String)

# e) Ensure remote origin matches expected URL
$remoteUrl = ""
$remoteLookup = & git -C $repoRoot remote get-url origin 2>$null
if ($LASTEXITCODE -eq 0) {
    $remoteUrl = ($remoteLookup | Out-String).Trim()
}

if ([string]::IsNullOrWhiteSpace($remoteUrl)) {
    Run-Git "remote add origin $expectedRemote" | Out-Null
    Write-Host "Remote origin added: $expectedRemote"
} elseif ($remoteUrl -ne $expectedRemote) {
    Run-Git "remote set-url origin $expectedRemote" | Out-Null
    Write-Host "Remote origin updated: $expectedRemote"
} else {
    Write-Host "Remote origin verified: $expectedRemote"
}

# f) Push to GitHub
Run-Git "push origin main" | Out-Null

# g) Success message
Write-Host "Published successfully to GitHub Pages" -ForegroundColor Green
