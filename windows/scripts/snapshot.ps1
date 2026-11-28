# =============================================================
# Run on a machine that's already set up, to keep the repo current.
# Only changes files inside the repo. Never deletes anything.
#   1. lists winget packages / VS Code extensions not yet in any module
#   2. copies your own (non-linked) Claude skills/agents/commands into shared\claude\
#   3. copies your AutoHotkey script
#   4. warns if ~\.claude\settings.json changed since the last setup run
# With -ProfileDir <dir> (or $ProfileDir in config) copies go into your profile's last layer.
# Then review, commit and push.
# =============================================================
param([string]$ProfileDir)
$ProfileArg = $ProfileDir
$WinDir  = Split-Path $PSScriptRoot -Parent
$RepoDir = Split-Path $WinDir -Parent
. "$WinDir\config.ps1"
if (Test-Path "$WinDir\config.local.ps1") { . "$WinDir\config.local.ps1" }
if ($ProfileArg) { $ProfileDir = $ProfileArg }
$LayerDirs = @()
if ($ProfileDir) {
  $ProfileDir = (Resolve-Path $ProfileDir).Path
  if (Test-Path "$ProfileDir\windows\config.local.ps1") { . "$ProfileDir\windows\config.local.ps1" }
  $LayerDirs = @($ProfileLayers | ForEach-Object { Join-Path $ProfileDir "layers\$_" } | Where-Object { Test-Path $_ })
}
$Target = if ($LayerDirs.Count) { Join-Path $LayerDirs[-1] "claude" } else { "$RepoDir\shared\claude" }

function Get-Ids($file) { Get-Content $file | ForEach-Object { (($_ -replace "#.*$", "").Trim() -replace "^user:", "").ToLower() } | Where-Object { $_ } }
$moduleFiles = @(Get-ChildItem "$WinDir\apps\*.txt" | Where-Object { $_.BaseName -ne "vscode" } | ForEach-Object { $_.FullName })
foreach ($l in $LayerDirs) { $moduleFiles += @(Get-ChildItem "$l\apps\winget\*.txt" -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) }
$known = $moduleFiles | ForEach-Object { Get-Ids $_ }

Write-Host "==> winget packages installed but not in any module" -ForegroundColor Cyan
$tmp = Join-Path $env:TEMP "winget-export.json"
winget export -o $tmp --accept-source-agreements *> $null
if (Test-Path $tmp) {
  $ids = (Get-Content $tmp -Raw | ConvertFrom-Json).Sources | ForEach-Object { $_.Packages } | ForEach-Object { $_.PackageIdentifier }
  $new = $ids | Where-Object { $known -notcontains $_.ToLower() } | Sort-Object -Unique
  if ($new) { $new | ForEach-Object { "   $_" }; "   -> copy the ones you want into a module (windows\apps\ or your profile's apps\winget\)" } else { "   [ok] nothing new" }
  Remove-Item $tmp
}

Write-Host "==> VS Code extensions not in vscode.txt" -ForegroundColor Cyan
if (Get-Command code -ErrorAction SilentlyContinue) {
  $knownExt = Get-Ids "$WinDir\apps\vscode.txt"
  $newExt = code --list-extensions | Where-Object { $knownExt -notcontains $_.ToLower() }
  if ($newExt) { $newExt | ForEach-Object { "   $_" } } else { "   [ok] nothing new" }
}

Write-Host "==> ~\.claude\settings.json changed since the last setup run?" -ForegroundColor Cyan
$sha = "$HOME\.config\workstation-setup\settings.sha"
$live = Get-Item "$HOME\.claude\settings.json" -Force -ErrorAction SilentlyContinue
if ($live -and $live.LinkType) { "   [ok] linked to the repo - edits are already in git" }
elseif ($live -and (Test-Path $sha)) {
  if ((Get-FileHash $live.FullName -Algorithm SHA256).Hash.ToLower() -eq (Get-Content $sha).Trim()) { "   [ok] unchanged" }
  else { "   [!] changed (e.g. via /config) - move what you want to keep into a settings.json fragment in your profile, then: .\setup.ps1 -Steps claude" }
} else { "   (no record of a setup run)" }

Write-Host "==> Your own Claude skills / agents / commands -> $Target" -ForegroundColor Cyan
foreach ($kind in @("skills", "agents", "commands")) {
  if (-not (Test-Path "$HOME\.claude\$kind")) { continue }
  Get-ChildItem "$HOME\.claude\$kind" -Force | Where-Object { -not $_.LinkType -and ($SnapshotSkip -notcontains $_.Name) -and -not ($kind -eq "skills" -and $_.Name -eq "synced") } | ForEach-Object {
    $target = "$Target\$kind\$($_.Name)"
    if (Test-Path $target) { "   [!] $kind\$($_.Name) already in repo - not overwritten" }
    else { New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null; Copy-Item $_.FullName $target -Recurse; "   + $kind\$($_.Name)" }
  }
}

Write-Host "==> AutoHotkey" -ForegroundColor Cyan
$ahk = Join-Path ([Environment]::GetFolderPath("Startup")) "main.ahk"
$item = Get-Item $ahk -ErrorAction SilentlyContinue
$ahkTarget = if ($LayerDirs.Count) { Join-Path $LayerDirs[-1] "autohotkey\main.ahk" } else { "$WinDir\autohotkey\main.ahk" }
if ($item -and -not $item.LinkType) { New-Item -ItemType Directory -Force -Path (Split-Path $ahkTarget) | Out-Null; Copy-Item $ahk $ahkTarget; "   + $ahkTarget" } else { "   [ok] already linked or not present" }

""
"==> Manual: PowerToys -> Settings -> General -> Backup -> copy the backup into windows\powertoys\"
""
git -C $RepoDir status --short
if ($ProfileDir) { git -C $ProfileDir status --short }
