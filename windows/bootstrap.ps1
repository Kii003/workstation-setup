# =============================================================
# bootstrap.ps1 - one command on a fresh Windows PC
#
# Paste into PowerShell (normal, not "Run as administrator"):
#
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/Kii003/workstation-setup/main/windows/bootstrap.ps1))) -Repo https://github.com/<you>/<your-repo>
#
# It installs Git (if missing), clones your repo and runs windows\setup.ps1.
# Without -Repo it clones the public template (useful to try it out).
#
# With a private profile repo (your own settings on top of the template):
#   ... bootstrap.ps1))) -ProfileRepo https://github.com/<you>/<your-profile>
# Installs GitHub CLI, signs you in (browser), clones template + profile
# side by side and runs setup.ps1 -ProfileDir <profile>.
# =============================================================
param(
  [string]$Repo       = "https://github.com/Kii003/workstation-setup",
  [string]$Dir        = "",
  [string]$Branch     = "main",
  [string]$ProfileRepo = "",     # git URL of your private profile repo (optional)
  [string]$ProfileDir = "",
  [switch]$DryRun
)
# Default location: with a profile, both repos sit in the workspace (same paths on every machine)
$base = if ($ProfileRepo) { "$HOME\Claude\20_Private\10_Projects" } else { "$HOME\code" }
if (-not $Dir) { $Dir = Join-Path $base "workstation-setup" }
if ($ProfileRepo -and -not $ProfileDir) { $ProfileDir = Join-Path $base ([IO.Path]::GetFileNameWithoutExtension($ProfileRepo.TrimEnd("/"))) }
$ErrorActionPreference = "Stop"

function Update-SessionPath {
  $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
}

Write-Host "==> workstation-setup bootstrap" -ForegroundColor Cyan

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
  Write-Host "winget is missing. Install 'App Installer' from the Microsoft Store, then run this again." -ForegroundColor Red
  Start-Process "ms-windows-store://pdp/?ProductId=9NBLGGH4NNS1"
  return
}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Write-Host "  installing Git..."
  winget install --id Git.Git --exact --silent --accept-package-agreements --accept-source-agreements
  Update-SessionPath
}

if (Test-Path "$Dir\.git") {
  Write-Host "  repo exists at $Dir - pulling latest"
  git -C $Dir pull --ff-only
} else {
  Write-Host "  cloning $Repo -> $Dir"
  Write-Host "  (private repo: a GitHub sign-in window may open)" -ForegroundColor DarkGray
  New-Item -ItemType Directory -Force -Path (Split-Path $Dir) | Out-Null
  git clone --branch $Branch $Repo $Dir
}
if (-not (Test-Path "$Dir\windows\setup.ps1")) { throw "Clone failed or repo has no windows\setup.ps1" }

if ($ProfileRepo) {
  if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    Write-Host "  installing GitHub CLI..."
    winget install --id GitHub.cli --exact --silent --accept-package-agreements --accept-source-agreements
    Update-SessionPath
  }
  gh auth status *> $null
  if ($LASTEXITCODE -ne 0) {
    Write-Host "  sign in to GitHub (a browser window opens) - needed for your private repos" -ForegroundColor Yellow
    gh auth login --web --git-protocol https
  }
  gh auth setup-git *> $null      # lets plain 'git clone' use the gh login for private repos
  if (Test-Path "$ProfileDir\.git") {
    Write-Host "  profile exists at $ProfileDir - pulling latest"
    git -C $ProfileDir pull --ff-only
  } else {
    Write-Host "  cloning $ProfileRepo -> $ProfileDir"
    New-Item -ItemType Directory -Force -Path (Split-Path $ProfileDir) | Out-Null
    git clone $ProfileRepo $ProfileDir
  }
  if (-not (Test-Path "$ProfileDir\windows\config.local.ps1")) { throw "Profile clone failed or has no windows\config.local.ps1" }
}

Write-Host ""
$cfg = if ($ProfileRepo) { "$ProfileDir\windows\config.local.ps1" } else { "$Dir\windows\config.ps1" }
Write-Host "  Edit $cfg first? (Git name/email, modules)" -ForegroundColor Yellow
$answer = Read-Host "  Press Enter to start setup, or type 'edit' to open config in Notepad first"
if ($answer -eq "edit") { Start-Process notepad $cfg -Wait }

$psArgs = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "$Dir\windows\setup.ps1")
if ($ProfileRepo) { $psArgs += @("-ProfileDir", $ProfileDir) }
if ($DryRun) { $psArgs += "-DryRun" }
& powershell.exe @psArgs
