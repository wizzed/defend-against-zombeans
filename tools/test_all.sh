#!/usr/bin/env bash
# Every headless suite, four at a time (JOBS=n), at full CPU speed. Usage: [MAP=ring] tools/test_all.sh [name filter]
# The long multi-process co-op test is separate: tools/net_test.sh. So is the one that ends processes: tools/lost_test.sh
# test_audio measures wall-clock time, so it runs alone and without --fixed-fps.
# Suites of two processes (host and client) go through tools/pair_test.sh, also in real time.
cd "$(dirname "$0")/.."
. tools/errors.sh
F="${1:-.}"
one() {
  n=$(basename "$1" .tscn); shift
  o=$(TIMEOUT=${TIMEOUT:-160} bash tools/gd.sh t_$n --headless "$@" res://scripts/tests/$n.tscn -- --test ${MAP:+--map=$MAP} 2>&1)
  r=$(grep -E "RESULT|TEST PASSED|FLOW PASSED|[0-9]+ FAILED" <<<"$o" | tail -1)
  echo "$n: ${r:-NO RESULT (crashed or timed out)}, $(grep -cE "^PASS|^  ok" <<<"$o") passed$(tr -d '\r' <<<"$o" | errors | head -5 | sed "s/^/\n    /")"
}
pair() {
  o=$(TIMEOUT=${TIMEOUT:-160} bash tools/pair_test.sh "$1" "$2" 2>&1)
  if grep -qE "FAIL |FAILED|SCRIPT ERROR" <<<"$o" || [ "$(grep -c "RESULT OK" <<<"$o")" != 2 ]; then r="RESULT FAILED"; else r="RESULT OK"; fi
  echo "$1 (host + client): $r, $(grep -c " PASS" <<<"$o") passed$(grep -E " FAIL |SCRIPT ERROR" <<<"$o" | head -5 | sed "s/^/\n    /")"
}
export -f one pair
ls scripts/tests/test_*.tscn | grep -vE "/test_(net|net_lost|net_move|audio|player_net|play_net|guns_net|build_feel_net|crew_net|play_kit).tscn" | grep -E "$F" | xargs -P "${JOBS:-4}" -I{} bash -c 'one {} --fixed-fps 60'
grep -qE "$F" <<<test_audio && one test_audio
grep -qE "$F" <<<test_player_net && pair test_player_net 27715
grep -qE "$F" <<<test_play_net && pair test_play_net 27735
grep -qE "$F" <<<test_guns_net && pair test_guns_net 27755
grep -qE "$F" <<<test_build_feel_net && pair test_build_feel_net 27775
grep -qE "$F" <<<test_crew_net && pair test_crew_net 27795
exit 0
