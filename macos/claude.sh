#!/usr/bin/env bash
# Claude Code on macOS: install the CLI, link shared config + your own skills, install plugins.
# Called by setup.sh (DRY_RUN, SHARED_DIR, BACKUP_DIR, LAYER_DIRS come from there) — or run it alone.
# Profile layers (LAYER_DIRS) are applied on top of shared/claude:
#   single files (CLAUDE.md, statusline.sh …)  last layer wins, linked
#   skills/ agents/ commands/ hooks/ mods/     union, each item linked (last layer wins per name)
#   settings.json                              deep-merged (shared/lib/merge-settings.jq), written as a file
#   plugins.txt, mcp-servers.txt               concatenated
set -uo pipefail

SHARED_DIR="${SHARED_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../shared" && pwd)}"
BACKUP_DIR="${BACKUP_DIR:-$HOME/.workstation-setup-backup/$(date +%Y%m%d-%H%M%S)}"
DRY_RUN="${DRY_RUN:-0}"
LINK_SKILLS_FOR_OTHER_AGENTS="${LINK_SKILLS_FOR_OTHER_AGENTS:-true}"
LAYER_DIRS="${LAYER_DIRS:-}"
SRC="$SHARED_DIR/claude"
DEST="$HOME/.claude"
STATE_DIR="$HOME/.config/workstation-setup"
SOURCES="$SRC"
for l in $LAYER_DIRS; do [ -d "$l/claude" ] && SOURCES="$SOURCES $l/claude"; done
export PATH="$HOME/.local/bin:$PATH"

run() { if [ "$DRY_RUN" = 1 ]; then printf "  [dry-run] %s\n" "$*"; else "$@"; fi; }
link() {
  local src="$1" dst="$2"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then echo "  ✓ $dst (already linked)"; return; fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then run mkdir -p "$BACKUP_DIR"; run mv "$dst" "$BACKUP_DIR/"; echo "  ! backed up $dst"; fi
  run mkdir -p "$(dirname "$dst")"; run ln -s "$src" "$dst"; echo "  ✓ $dst"
}

# 1) CLI via the official native installer (npm install is deprecated and needs Node)
if command -v claude >/dev/null 2>&1; then
  echo "  ✓ $(claude --version 2>/dev/null | head -1)"
elif [ "$DRY_RUN" = 1 ]; then
  echo "  [dry-run] curl -fsSL https://claude.ai/install.sh | bash"
else
  curl -fsSL https://claude.ai/install.sh | bash
fi

# winner <relative path>  → the last source that has it
winner() { local w="" s; for s in $SOURCES; do [ -e "$s/$1" ] && w="$s/$1"; done; echo "$w"; }

# 2) Single files at the top level (CLAUDE.md, statusline.sh …): last layer wins
for name in $(for s in $SOURCES; do (cd "$s" && find . -maxdepth 1 -type f ! -name settings.json ! -name plugins.txt ! -name mcp-servers.txt ! -name README.md ! -name .DS_Store | sed 's|^\./||'); done | sort -u); do
  link "$(winner "$name")" "$DEST/$name"
done

# 2b) settings.json: baseline deep-merged with every layer's fragment, written as a real file.
#     A hash of what was written lets snapshot.sh spot later edits (e.g. via /config).
FRAGS=""; for s in $SOURCES; do [ -f "$s/settings.json" ] && FRAGS="$FRAGS $s/settings.json"; done
if [ "$FRAGS" = " $SRC/settings.json" ]; then     # no profile fragments: plain link, as before
  link "$SRC/settings.json" "$DEST/settings.json"
elif ! command -v jq >/dev/null 2>&1; then
  echo "  ! jq missing — linked the baseline settings.json without your profile fragments; install jq and re-run"
  link "$SRC/settings.json" "$DEST/settings.json"
else
  # shellcheck disable=SC2086
  merged="$(jq -s --arg home "$HOME" -f "$SHARED_DIR/lib/merge-settings.jq" $FRAGS)" || { echo "  ✗ settings merge failed"; exit 1; }
  if [ -f "$DEST/settings.json" ] && [ ! -L "$DEST/settings.json" ] && [ "$(cat "$DEST/settings.json")" = "$merged" ]; then
    echo "  ✓ $DEST/settings.json (merged, unchanged)"
  elif [ "$DRY_RUN" = 1 ]; then
    echo "  [dry-run] write merged $DEST/settings.json from:$FRAGS"
  else
    if [ -e "$DEST/settings.json" ] || [ -L "$DEST/settings.json" ]; then
      mkdir -p "$BACKUP_DIR"; mv "$DEST/settings.json" "$BACKUP_DIR/"; echo "  ! backed up $DEST/settings.json"
    fi
    mkdir -p "$DEST" "$STATE_DIR"
    printf '%s\n' "$merged" > "$DEST/settings.json"
    shasum -a 256 "$DEST/settings.json" | cut -d' ' -f1 > "$STATE_DIR/settings.sha"
    echo "  ✓ $DEST/settings.json (merged:$FRAGS)"
  fi
fi

# 3) Your own skills / agents / commands / hooks / mods — linked one by one so other content
#    in ~/.claude stays untouched. Same name in several layers: the last one wins.
for kind in skills agents commands hooks mods; do
  for name in $(for s in $SOURCES; do [ -d "$s/$kind" ] && ls -A "$s/$kind"; done | grep -vxE 'README.md|.gitkeep|.DS_Store' | sort -u); do
    link "$(winner "$kind/$name")" "$DEST/$kind/$name"
  done
done

# 3b) Skills are an open standard (SKILL.md) - also link them where other agents look
#     (~/.agents/skills: Codex CLI and the `npx skills` installer), so one copy serves every tool
if [ "$LINK_SKILLS_FOR_OTHER_AGENTS" = true ]; then
  for name in $(for s in $SOURCES; do [ -d "$s/skills" ] && ls -A "$s/skills"; done | grep -vxE 'README.md|.gitkeep|.DS_Store' | sort -u); do
    w="$(winner "skills/$name")"; [ -d "$w" ] && link "$w" "$HOME/.agents/skills/$name"
  done
fi

# 4) Plugins from every plugins.txt (baseline + layers)
lists() { local s; for s in $SOURCES; do [ -f "$s/$1" ] && cat "$s/$1" && echo; done; }
{ lists plugins.txt | grep -Ev '^[[:space:]]*(#|$)' || true; } | awk '!seen[$0]++' | while read -r line; do
  case "$line" in
    marketplace:*)
      repo="${line#marketplace:}"
      if [ "$DRY_RUN" = 1 ]; then echo "  [dry-run] claude plugin marketplace add $repo"
      elif claude plugin marketplace add "$repo" >/dev/null 2>&1; then echo "  ✓ marketplace $repo"
      else echo "  ! marketplace $repo — inside Claude Code run: /plugin marketplace add $repo"; fi ;;
    *)
      if [ "$DRY_RUN" = 1 ]; then echo "  [dry-run] claude plugin install $line"
      elif claude plugin install "$line" >/dev/null 2>&1; then echo "  ✓ plugin $line"
      else echo "  ! $line not installed automatically — inside Claude Code run: /plugin install $line"; fi ;;
  esac
done

# 5) MCP servers from mcp-servers.txt (user scope; existing names are left alone)
if [ -n "$(lists mcp-servers.txt)" ]; then
  { lists mcp-servers.txt | grep -Ev '^[[:space:]]*(#|$)' || true; } | while read -r name transport rest; do
    [ -n "$rest" ] || { echo "  ! mcp-servers.txt: incomplete line for '$name'"; continue; }
    rest="${rest//\~\//$HOME/}"    # expand ~/ in paths
    if [ "$DRY_RUN" = 1 ]; then echo "  [dry-run] claude mcp add $name ($transport)"; continue; fi
    if claude mcp get "$name" >/dev/null 2>&1; then echo "  ✓ mcp $name (exists)"; continue; fi
    case "$transport" in
      http|sse) claude mcp add --scope user --transport "$transport" "$name" "$rest" >/dev/null 2>&1 ;;
      stdio)    # shellcheck disable=SC2086
                claude mcp add --scope user "$name" -- $rest >/dev/null 2>&1 ;;
      *) echo "  ! mcp $name: unknown transport '$transport'"; continue ;;
    esac && echo "  ✓ mcp $name" || echo "  ! mcp $name not added - try: claude mcp add --scope user ..."
  done
fi
true
