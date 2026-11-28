# Deep-merges Claude Code settings files: baseline first, then each profile layer.
#   jq -s --arg home "$HOME" -f merge-settings.jq base.json layer1.json layer2.json
# Objects merge key by key, later files win for plain values.
# Arrays are concatenated without duplicates (order kept), so a layer ADDS deny rules,
# hooks or plugins instead of replacing the baseline's. To drop a baseline value,
# change it in the baseline, not in a layer.
def dedupe: reduce .[] as $x ([]; if any(.[]; . == $x) then . else . + [$x] end);
def dm($a; $b):
  if ($a | type) == "object" and ($b | type) == "object" then
    reduce ($b | keys_unsorted[]) as $k ($a;
      .[$k] = (if has($k) then dm(.[$k]; $b[$k]) else $b[$k] end))
  elif ($a | type) == "array" and ($b | type) == "array" then ($a + $b) | dedupe
  else $b end;
# Claude Code does not expand ~ in env values (documented) or additionalDirectories (undocumented),
# so the setup does it per machine: pass --arg home "$HOME".
def tilde($h): if type == "string" and startswith("~/") and $h != null then $h + .[1:] else . end;
($ARGS.named.home // null) as $h
| reduce .[] as $s ({}; dm(.; $s))
| if .env then .env |= with_entries(.value |= tilde($h)) else . end
| if .permissions.additionalDirectories then .permissions.additionalDirectories |= map(tilde($h)) else . end
