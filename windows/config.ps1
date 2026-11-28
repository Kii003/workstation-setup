# =============================================================
# config.ps1 - the only file you need to edit
#
# Tip: keep personal values in config.local.ps1 (same variables,
# loaded after this file). It is gitignored, so you can pull
# template updates without merge conflicts.
#
# Several machines? Put your values in a private PROFILE repo
# instead (see macos/profile.sh for the layout) and run
#   .\setup.ps1 -ProfileDir <dir>
# =============================================================

# --- Profile (optional) --------------------------------------
$ProfileDir    = ""     # path to your private profile repo; or pass -ProfileDir
$ProfileLayers = @()    # set inside the profile's windows\config.local.ps1, e.g. @("common", "windows")

# --- Git identity --------------------------------------------
$GitName  = "Your Name"
$GitEmail = "you@example.com"              # default identity for all repos

# Optional second identity, used automatically for repos inside $GitAltDir
# (e.g. work vs. personal). Leave $GitAltEmail empty to disable.
$GitAltEmail = ""
$GitAltDir   = "$HOME\Claude\20_Private"      # matches the workspace's private world

# --- Modules -------------------------------------------------
# Each module is a file in windows\apps\<name>.txt (winget IDs).
# Edit those files to add/remove apps. Remove a name here to skip a module.
$AppModules = @("core", "browsers", "communication", "ai", "dev", "terminal", "productivity", "media", "vscode")
# Available but off by default:  "office"  "containers"  "local-ai"

# --- Runtimes (managed by mise) ------------------------------
# Format: tool@version. Empty array = skip.
$MiseGlobals = @("node@lts", "python@3.12", "pnpm@latest")

# --- Workspace & folders -------------------------------------
# The Claude workspace: router, knowledge base, work/private worlds, project template
# (shared\workspace\ -> copied here once, never overwritten). All your projects live inside it.
$WorkspaceRoot = "$HOME\Claude"
$WorkWorld     = "10_Work"                 # folder name of the work world, e.g. "10_Acme"
# Which top-level workspace folders this machine gets. Empty = all.
# Example for a private-only machine: @("00_AI-Knowledge-Base", "00_Personal-Knowledge-Base", "20_Private", "30_Skills")
$WorkspaceParts = @()
# Repos cloned into place if the folder is missing: @("<git-url>|<path>", ...)
# e.g. your knowledge bases, so every machine has the same ones.
$CloneRepos    = @()
$CloneReposBlocklist = ""                  # optional: blocklist for those repos' pre-commit hook
$ExtraDirs     = @()
$SnapshotSkip  = @()                       # own skills/agents snapshot.ps1 must NOT copy (e.g. company content)                       # any other folders, e.g. @("$HOME\Work\Docs")

# --- Steps ---------------------------------------------------
$InstallClaudeCode   = $true    # CLI + shared\claude config, hooks, agents, plugins
$InstallWorkspace    = $true    # copy the workspace scaffold to $WorkspaceRoot (never overwrites)
$LinkSkillsForOtherAgents = $true   # also link your skills into ~\.agents\skills (Codex & other SKILL.md tools)
$ApplyWindowsTweaks  = $true    # Explorer, taskbar, search (windows\tweaks.ps1)
$LinkDotfiles        = $true    # PowerShell profile, gitconfig, starship
$ConfigureTerminal   = $true    # Windows Terminal: PowerShell 7 as default, Nerd Font
