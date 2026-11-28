# Claude Code on Windows: install the CLI, link shared config + your own skills, install plugins.
# Called by setup.ps1 - or run it alone: .\claude.ps1
# Profile layers (-LayerDirs) are applied on top of shared\claude, same rules as macos/claude.sh:
#   single files (CLAUDE.md, statusline.sh ...)  last layer wins, linked
#   skills\ agents\ commands\ hooks\ mods\        union, each item linked (last layer wins per name)
#   settings.json                                deep-merged with jq (shared\lib\merge-settings.jq), written as a file
#   plugins.txt, mcp-servers.txt                 concatenated
param(
  [string]$SharedDir = (Join-Path (Split-Path $PSScriptRoot -Parent) "shared"),
  [string]$BackupDir = "$HOME\.workstation-setup-backup\" + (Get-Date -Format "yyyyMMdd-HHmmss"),
  [bool]$LinkSkillsForOtherAgents = $true,
  [string[]]$LayerDirs = @(),
  [switch]$DryRun
)
$Src      = Join-Path $SharedDir "claude"
$Dest     = "$HOME\.claude"
$StateDir = "$HOME\.config\workstation-setup"
$Sources  = @($Src) + @($LayerDirs | Where-Object { $_ } | ForEach-Object { Join-Path $_ "claude" } | Where-Object { Test-Path $_ })
if ($env:Path -notlike "*$HOME\.local\bin*") { $env:Path = "$HOME\.local\bin;$env:Path" }

function Ok($t)  { Write-Host "  [ok] $t" -ForegroundColor Green }
function Warn($t){ Write-Host "  [!]  $t" -ForegroundColor Yellow }
function Dry($t) { Write-Host "  [dry-run] $t" -ForegroundColor DarkGray }

function Set-Link($src, $dst) {
  $item = Get-Item $dst -Force -ErrorAction SilentlyContinue
  if ($item -and $item.LinkType -and $item.Target -eq $src) { Ok "$dst (already linked)"; return }
  if ($DryRun) { Dry "link $dst -> $src"; return }
  if ($item) { New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null; Move-Item $dst $BackupDir -Force; Warn "backed up $dst" }
  New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
  $isDir = (Get-Item $src).PSIsContainer
  if ($isDir) { cmd /c mklink /D "`"$dst`"" "`"$src`"" *> $null } else { cmd /c mklink "`"$dst`"" "`"$src`"" *> $null }
  if (Test-Path $dst) { Ok $dst }
  else { Copy-Item $src $dst -Recurse -Force; Warn "$dst copied (enable Developer Mode and re-run to link instead)" }
}

# Lines of a list file from every source (baseline + layers)
function Get-ListLines($file) { foreach ($s in $Sources) { if (Test-Path "$s\$file") { Get-Content "$s\$file" } } }

# 1) CLI via the official native installer (npm install is deprecated)
if (Get-Command claude -ErrorAction SilentlyContinue) {
  Ok (claude --version 2>$null | Select-Object -First 1)
} elseif ($DryRun) {
  Dry "irm https://claude.ai/install.ps1 | iex"
} else {
  Invoke-RestMethod https://claude.ai/install.ps1 | Invoke-Expression
  $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
  if ($userPath -notlike "*$HOME\.local\bin*") {
    [Environment]::SetEnvironmentVariable("Path", "$HOME\.local\bin;$userPath", "User")
    Ok "added ~\.local\bin to your PATH"
  }
}

# 2) Single files at the top level (CLAUDE.md, statusline.sh ...): last layer wins
$skip = @("settings.json", "plugins.txt", "mcp-servers.txt", "README.md", ".DS_Store")
$winner = @{}
foreach ($s in $Sources) {
  Get-ChildItem $s -File -Force | Where-Object { $skip -notcontains $_.Name } | ForEach-Object { $winner[$_.Name] = $_.FullName }
}
foreach ($n in ($winner.Keys | Sort-Object)) { Set-Link $winner[$n] "$Dest\$n" }

# 2b) settings.json: baseline deep-merged with every layer's fragment, written as a real file.
#     A hash of what was written lets snapshot.ps1 spot later edits (e.g. via /config).
$frags = @($Sources | ForEach-Object { Join-Path $_ "settings.json" } | Where-Object { Test-Path $_ })
if ($frags.Count -le 1) {
  Set-Link "$Src\settings.json" "$Dest\settings.json"            # no profile fragments: plain link, as before
} elseif (-not (Get-Command jq -ErrorAction SilentlyContinue)) {
  Warn "jq missing - linked the baseline settings.json without your profile fragments; install jqlang.jq and re-run"
  Set-Link "$Src\settings.json" "$Dest\settings.json"
} else {
  $merged = (& jq -s --arg home ($HOME -replace "\\", "/") -f (Join-Path $SharedDir "lib\merge-settings.jq") @frags) -join "`n"
  if ($LASTEXITCODE -ne 0) { Warn "settings merge failed"; exit 1 }
  $item = Get-Item "$Dest\settings.json" -Force -ErrorAction SilentlyContinue
  if ($item -and -not $item.LinkType -and ([IO.File]::ReadAllText($item.FullName).TrimEnd() -eq $merged.TrimEnd())) {
    Ok "$Dest\settings.json (merged, unchanged)"
  } elseif ($DryRun) {
    Dry ("write merged $Dest\settings.json from: " + ($frags -join ", "))
  } else {
    if ($item) { New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null; Move-Item $item.FullName $BackupDir -Force; Warn "backed up $Dest\settings.json" }
    New-Item -ItemType Directory -Force -Path $Dest, $StateDir | Out-Null
    [IO.File]::WriteAllText("$Dest\settings.json", $merged + "`n")    # UTF-8 without BOM
    (Get-FileHash "$Dest\settings.json" -Algorithm SHA256).Hash.ToLower() | Set-Content "$StateDir\settings.sha"
    Ok ("$Dest\settings.json (merged: " + ($frags -join ", ") + ")")
  }
}

# 3) Your own skills / agents / commands / hooks / mods, linked one by one so other content
#    in ~\.claude stays untouched. Same name in several layers: the last one wins.
foreach ($kind in @("skills", "agents", "commands", "hooks", "mods")) {
  $w = @{}
  foreach ($s in $Sources) {
    if (-not (Test-Path "$s\$kind")) { continue }
    Get-ChildItem "$s\$kind" -Force | Where-Object { @("README.md", ".gitkeep", ".DS_Store") -notcontains $_.Name } | ForEach-Object { $w[$_.Name] = $_.FullName }
  }
  foreach ($n in ($w.Keys | Sort-Object)) {
    Set-Link $w[$n] "$Dest\$kind\$n"
    # 3b) Skills are an open standard (SKILL.md) - also link them where other agents look
    #     (~\.agents\skills: Codex CLI and the `npx skills` installer), so one copy serves every tool
    if ($kind -eq "skills" -and $LinkSkillsForOtherAgents -and (Test-Path $w[$n] -PathType Container)) {
      Set-Link $w[$n] "$HOME\.agents\skills\$n"
    }
  }
}

# 4) Plugins from every plugins.txt (baseline + layers)
Get-ListLines "plugins.txt" | ForEach-Object { ($_ -replace "#.*$", "").Trim() } | Where-Object { $_ } | Select-Object -Unique | ForEach-Object {
  if ($_ -like "marketplace:*") {
    $repo = $_.Substring(12)
    if ($DryRun) { Dry "claude plugin marketplace add $repo"; return }
    claude plugin marketplace add $repo *> $null
    if ($LASTEXITCODE -eq 0) { Ok "marketplace $repo" } else { Warn "marketplace $repo - inside Claude Code run: /plugin marketplace add $repo" }
  } else {
    if ($DryRun) { Dry "claude plugin install $_"; return }
    claude plugin install $_ *> $null
    if ($LASTEXITCODE -eq 0) { Ok "plugin $_" } else { Warn "$_ not installed automatically - inside Claude Code run: /plugin install $_" }
  }
}

# 5) MCP servers from every mcp-servers.txt (user scope; existing names are left alone)
$mcpLines = @(Get-ListLines "mcp-servers.txt" | ForEach-Object { ($_ -replace "^\s*#.*$", "").Trim() } | Where-Object { $_ })
foreach ($line in $mcpLines) {
  $parts = $line -split "\s+", 3
  if ($parts.Count -lt 3) { Warn "mcp-servers.txt: incomplete line for '$($parts[0])'"; continue }
  $name = $parts[0]; $transport = $parts[1]; $rest = $parts[2].Replace("~/", "$HOME/")
  if ($DryRun) { Dry "claude mcp add $name ($transport)"; continue }
  claude mcp get $name *> $null
  if ($LASTEXITCODE -eq 0) { Ok "mcp $name (exists)"; continue }
  if ($transport -eq "http" -or $transport -eq "sse") {
    claude mcp add --scope user --transport $transport $name $rest *> $null
  } elseif ($transport -eq "stdio") {
    $cmd = @("mcp", "add", "--scope", "user", $name, "--") + ($rest -split "\s+")
    & claude @cmd *> $null
  } else { Warn "mcp $name - unknown transport '$transport'"; continue }
  if ($LASTEXITCODE -eq 0) { Ok "mcp $name" } else { Warn "mcp $name not added - try: claude mcp add --scope user ..." }
}
