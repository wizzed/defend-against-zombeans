#!/usr/bin/env bash
# Multiplayer test: one host and up to three clients, each a separate headless process on localhost.
#   [MAP=ring] [REJOIN=1] bash tools/net_test.sh [seconds] [zombies] [clients 1..3]
# client a: joins in the lobby, breaks some of its own slots on purpose, gets knocked down
# client b: tries a wrong version first, then joins late, while the run is on
# The host restarts the run after six seconds.
# client c: joins in the lobby and leaves in the middle; with REJOIN=1 it shops first and comes back under the same name
# Nothing is deleted: sandboxes and logs are overwritten in place.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export OMZ_SANDBOX="${OMZ_SANDBOX:-$HERE/../../.omz-sandbox}"
SECS="${1:-60}"; ZOMBIES="${2:-3000}"; N="${3:-3}"; PORT="${PORT:-27615}"
SCENE=res://scripts/tests/test_net.tscn
LOGS="$OMZ_SANDBOX/net_logs"; mkdir -p "$LOGS"
. "$HERE/boxes.sh"; keep_boxes "$OMZ_SANDBOX"/net_{host,a,b,c}
# The limit for the whole test: every process ends itself this long after its start, and they start together.
export TIMEOUT=$((SECS + 240))
bash "$HERE/gd.sh" net_host --headless --quit-after 2 >"$LOGS/import.log" 2>&1
# From here on everybody runs this one copy: a host turns away players whose data files differ.
export NOIMPORT=1 NOMIRROR=1
NAMES=(a b c); NAMES=("${NAMES[@]:0:$N}")
# Clones borrow the host's import cache instead of importing everything again.
for c in "${NAMES[@]}"; do
	mkdir -p "$OMZ_SANDBOX/net_$c/p"
	cp -r "$OMZ_SANDBOX/net_host/p/." "$OMZ_SANDBOX/net_$c/p/"
done
COMMON="--port=$PORT --secs=$SECS --target=$ZOMBIES"
WAIT=1; EXTRA=""; LATE=""
[ "$N" -ge 2 ] && LATE="--late"
[ "$N" -ge 3 ] && WAIT=2 && EXTRA="--expect_leave"
PIDS=(); FILES=("$LOGS/host.log")
bash "$HERE/gd.sh" net_host --headless $SCENE -- --role=host --map="${MAP:-canyon}" --name=Host --wait=$WAIT $EXTRA $LATE $COMMON >"$LOGS/host.log" 2>&1 & PIDS+=($!)
# Only the host stands in the queue of gd.sh. The others come once it runs, and need no slot of their own.
while kill -0 "${PIDS[0]}" 2>/dev/null && ! grep -aq "hosting on port" "$LOGS/host.log"; do sleep 0.5; done
export NOSLOT=1
for c in "${NAMES[@]}"; do
	case $c in
		a) ARGS="--name=Ada --corrupt --down" ;;
		b) ARGS="--name=Bo --wrong_version --late=$(cygpath -m "$LOGS/host.log")" ;;
		c) ARGS="--name=Cy --leave_at=$((SECS / 2 + 8))"; [ -n "${REJOIN:-}" ] && ARGS="--name=Cy --rejoin_at=$((SECS / 2))" ;;
	esac
	bash "$HERE/gd.sh" "net_$c" --headless $SCENE -- --role=client $ARGS $COMMON >"$LOGS/$c.log" 2>&1 & PIDS+=($!)
	FILES+=("$LOGS/$c.log")
done
BAD=0
for p in "${PIDS[@]}"; do wait "$p" || BAD=$((BAD + 1)); done
grep -hE "^\[|SCRIPT ERROR" "${FILES[@]}" | awk '!/SCRIPT ERROR/ || !seen[$0]++'
echo "NET TEST $([ $BAD = 0 ] && echo OK || echo "$BAD PROCESS(ES) FAILED")  logs: $LOGS"
exit $BAD
