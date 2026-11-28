# shellcheck shell=bash
# Profile support, sourced by setup.sh and scripts/snapshot.sh (after config.sh).
#
# A profile is a separate (usually private) repo with only YOUR deviations from this
# template. Layout:
#   <profile>/macos/config.local.sh       sets PROFILE_LAYERS and any config.sh variable
#   <profile>/windows/config.local.ps1    same for Windows
#   <profile>/layers/<layer>/claude/      CLAUDE.md, settings.json (fragment), skills/, hooks/, plugins.txt …
#   <profile>/layers/<layer>/workspace/   files linked into $WORKSPACE_ROOT (router, world rules …)
#   <profile>/layers/<layer>/apps/brew/*.Brewfile   extra apps
# Layers apply in the order of PROFILE_LAYERS; later layers win for single files.

# load_profile <dir>  → sources the profile config, fills LAYER_DIRS (absolute, space separated)
LAYER_DIRS=""
load_profile() {
  local dir="${1:-}"
  [ -n "$dir" ] || return 0
  dir="${dir/#\~/$HOME}"
  if [ ! -d "$dir" ]; then echo "  ✗ profile not found: $dir" >&2; return 1; fi
  PROFILE_DIR="$(cd "$dir" && pwd)"
  # shellcheck disable=SC1091
  [ -f "$PROFILE_DIR/macos/config.local.sh" ] && source "$PROFILE_DIR/macos/config.local.sh"
  local l
  for l in ${PROFILE_LAYERS:-}; do
    if [ -d "$PROFILE_DIR/layers/$l" ]; then LAYER_DIRS="$LAYER_DIRS $PROFILE_DIR/layers/$l"
    else echo "  ! profile layer '$l' not found in $PROFILE_DIR/layers" >&2; fi
  done
  LAYER_DIRS="${LAYER_DIRS# }"
}

# profile_arg "$@"  → prints the value of --profile <dir> / --profile=<dir>, if given
profile_arg() {
  while [ $# -gt 0 ]; do
    case "$1" in
      --profile) echo "${2:-}"; return ;;
      --profile=*) echo "${1#--profile=}"; return ;;
    esac
    shift
  done
}

# layer_sources <subdir> <base>  → base (if it exists) followed by every layer's <subdir>
layer_sources() {
  local sub="$1" base="${2:-}" out="" l
  [ -n "$base" ] && [ -d "$base" ] && out="$base"
  for l in $LAYER_DIRS; do [ -d "$l/$sub" ] && out="$out $l/$sub"; done
  echo "${out# }"
}
