# Deep-merges Claude Code settings files: baseline first, then each profile layer.
#   jq -s -f merge-settings.jq base.json layer1.json layer2.json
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
reduce .[] as $s ({}; dm(.; $s))
