#!/usr/bin/env bash
# ═════════════════════════════════════════════════════════════
# Run on a machine that's already set up, to keep the repo current.
#   ./snapshot.sh                    compare against this repo
#   ./snapshot.sh --profile <dir>    compare against your profile (copies go there)
# Only changes files inside the repo / profile. Never deletes anything.
#   1. Homebrew packages / VS Code extensions not yet in any Brewfile
#   2. apps in /Applications that no Brewfile manages (with a cask suggestion)
#   3. Claude Code: plugins installed but not listed, settings.json changed since setup
#   4. copies your own (non-linked) Claude skills/agents/commands into the repo / profile
#   5. copies your Hammerspoon config
# Then review, commit and push.
# ═════════════════════════════════════════════════════════════
set -uo pipefail
MACOS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$(cd "$MACOS_DIR/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
lower() { tr '[:upper:]' '[:lower:]'; }

# shellcheck disable=SC1091
source "$MACOS_DIR/config.sh"
# shellcheck disable=SC1091
[ -f "$MACOS_DIR/config.local.sh" ] && source "$MACOS_DIR/config.local.sh"
# shellcheck disable=SC1091
source "$MACOS_DIR/profile.sh"
_p="$(profile_arg "$@")"; [ -n "$_p" ] && PROFILE_DIR="$_p"
load_profile "$PROFILE_DIR" || exit 1

# Where copies go: the last profile layer (machine-specific), else the repo
if [ -n "$LAYER_DIRS" ]; then TARGET="${LAYER_DIRS##* }/claude"; else TARGET="$REPO_DIR/shared/claude"; fi
BREWFILES="$MACOS_DIR/brew/*.Brewfile"
for l in $LAYER_DIRS; do BREWFILES="$BREWFILES $l/apps/brew/*.Brewfile"; done

echo "==> Homebrew packages installed but not in any Brewfile"
brew bundle dump --file="$TMP/now" --force >/dev/null 2>&1
# shellcheck disable=SC2086
cat $BREWFILES 2>/dev/null | grep -Eo '^(brew|cask) "[^"]+"' | sort -u > "$TMP/known"
grep -hEo '^(brew|cask) "[^"]+"' "$TMP/now" | sort -u | comm -13 "$TMP/known" - > "$TMP/new"
if [ -s "$TMP/new" ]; then sed 's/^/   /' "$TMP/new"; echo "   → copy the ones you want into a Brewfile"
else echo "   ✓ nothing new"; fi

echo "==> VS Code extensions not in any Brewfile"
if command -v code >/dev/null 2>&1; then
  # shellcheck disable=SC2086
  cat $BREWFILES 2>/dev/null | grep -Eo '^vscode "[^"]+"' | sed 's/^vscode "\(.*\)"$/\1/' | lower | sort -u > "$TMP/ext_known"
  code --list-extensions | lower | sort -u | comm -13 "$TMP/ext_known" - > "$TMP/ext_new"
  if [ -s "$TMP/ext_new" ]; then sed 's/^/   vscode "/; s/$/"/' "$TMP/ext_new"; else echo "   ✓ nothing new"; fi
else
  echo "   (VS Code CLI not found)"
fi

echo "==> Apps in /Applications that no Brewfile manages"
# apps installed through a cask are managed; everything else was installed by hand (or the App Store)
brew info --cask --installed --json=v2 2>/dev/null \
  | jq -r '.casks[].artifacts[]? | objects | .app? // empty | .[] | strings' 2>/dev/null | sort -u > "$TMP/cask_apps"
found=0
for app in /Applications/*.app; do
  name="$(basename "$app" .app)"
  case "$name" in Safari|Utilities) continue ;; esac
  grep -qxF "$name.app" "$TMP/cask_apps" && continue
  [ -d "$app/Contents/_MASReceipt" ] && { echo "   $name  (App Store)"; found=1; continue; }
  id="$(defaults read "$app/Contents/Info" CFBundleIdentifier 2>/dev/null || true)"
  hint="$(brew search --cask "$(echo "$name" | lower | tr ' ' '-')" 2>/dev/null | head -3 | tr '\n' ' ')"
  listed=""; for c in $hint; do grep -qx "cask \"$c\"" "$TMP/known" && listed="$c"; done
  if [ -n "$listed" ]; then echo "   $name  → in a Brewfile as \"$listed\" but installed by hand; let brew take it over: brew install --cask --adopt $listed"
  else echo "   $name  [$id]  cask candidates: ${hint:-none found}"; fi
  found=1
done
[ "$found" = 0 ] && echo "   ✓ every app is managed by a Brewfile"

echo "==> Claude Code plugins installed but not in any plugins.txt"
lists="$REPO_DIR/shared/claude/plugins.txt"; for l in $LAYER_DIRS; do lists="$lists $l/claude/plugins.txt"; done
# shellcheck disable=SC2086
cat $lists 2>/dev/null | grep -Ev '^[[:space:]]*(#|$)|^marketplace:' | sort -u > "$TMP/plug_known"
if [ -f "$HOME/.claude/plugins/installed_plugins.json" ]; then
  jq -r '.plugins | to_entries[] | select(any(.value[]; .scope != "managed")) | .key' "$HOME/.claude/plugins/installed_plugins.json" \
    | sort -u | comm -13 "$TMP/plug_known" - > "$TMP/plug_new"
  if [ -s "$TMP/plug_new" ]; then sed 's/^/   /' "$TMP/plug_new"; echo "   → add to a plugins.txt"; else echo "   ✓ nothing new"; fi
  echo "   (plugins your organisation manages are skipped — they come with the account)"
fi

echo "==> ~/.claude/settings.json changed since the last setup run?"
if [ -L "$HOME/.claude/settings.json" ]; then echo "   ✓ linked to the repo — edits are already in git"
elif [ -f "$HOME/.config/workstation-setup/settings.sha" ]; then
  if [ "$(shasum -a 256 "$HOME/.claude/settings.json" | cut -d' ' -f1)" = "$(cat "$HOME/.config/workstation-setup/settings.sha")" ]; then
    echo "   ✓ unchanged"
  else
    frags="$REPO_DIR/shared/claude/settings.json"; for l in $LAYER_DIRS; do [ -f "$l/claude/settings.json" ] && frags="$frags $l/claude/settings.json"; done
    # shellcheck disable=SC2086
    jq -s --arg home "$HOME" -f "$REPO_DIR/shared/lib/merge-settings.jq" $frags > "$TMP/expected.json"
    echo "   ! changed (e.g. via /config). Live vs. generated:"
    diff <(jq -S . "$TMP/expected.json") <(jq -S . "$HOME/.claude/settings.json") | sed 's/^/     /'
    echo "   → move what you want to keep into a settings.json fragment in your profile, then re-run: ./setup.sh claude"
  fi
else echo "   (no record of a setup run)"; fi

echo "==> Your own Claude skills / agents / commands → ${TARGET#$HOME/}"
for kind in skills agents commands; do
  [ -d "$HOME/.claude/$kind" ] || continue
  for item in "$HOME/.claude/$kind"/*; do
    [ -e "$item" ] || continue
    [ -L "$item" ] && continue                         # already linked from the repo / profile
    name="$(basename "$item")"
    [ "$kind/$name" = "skills/synced" ] && continue      # managed by Claude (skills from your account)
    case " $SNAPSHOT_SKIP " in *" $name "*) echo "   - $kind/$name skipped (SNAPSHOT_SKIP)"; continue ;; esac
    target="$TARGET/$kind/$name"
    [ -e "$REPO_DIR/shared/claude/$kind/$name" ] && [ "$TARGET" != "$REPO_DIR/shared/claude" ] && { echo "   ! $kind/$name is provided by the template — re-run ./setup.sh claude to link it"; continue; }
    if [ -e "$target" ]; then echo "   ! $kind/$name already there — not overwritten"
    else mkdir -p "$(dirname "$target")"; cp -R "$item" "$target"; echo "   + $kind/$name"; fi
  done
done

echo "==> Hammerspoon"
HS_TARGET="$MACOS_DIR/hammerspoon/init.lua"; [ -n "$LAYER_DIRS" ] && HS_TARGET="${LAYER_DIRS##* }/hammerspoon/init.lua"
if [ -f "$HOME/.hammerspoon/init.lua" ] && [ ! -L "$HOME/.hammerspoon/init.lua" ]; then
  mkdir -p "$(dirname "$HS_TARGET")"; cp "$HOME/.hammerspoon/init.lua" "$HS_TARGET"; echo "   + ${HS_TARGET#$HOME/}"
else echo "   ✓ already linked or not present"; fi

echo
echo "==> Manual: Raycast → Settings → Advanced → Export → save into macos/raycast/"
echo
git -C "$REPO_DIR" status --short
[ -n "$PROFILE_DIR" ] && git -C "$PROFILE_DIR" status --short
true
