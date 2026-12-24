#!/usr/bin/env bash
# Leaving, rejoining, kicking, and hosts that go: three processes, four in the end. Ends two of them, by the number they print.
#   [MAP=ring] bash tools/move_test.sh       about six minutes once it has its slot, never more than nine. See scripts/tests/test_net_move.gd
set -u
cd "$(dirname "$0")/.."
. tools/errors.sh
M="${MAP:-canyon}"; export OMZ_SANDBOX="${OMZ_SANDBOX:-$PWD/../.omz-sandbox}" TIMEOUT=520
PORT="${PORT:-$([ "$M" = ring ] && echo 28035 || echo 28015)}"; L="$OMZ_SANDBOX/move_logs_$M"; mkdir -p "$L"; BOX="$OMZ_SANDBOX/move_${M}_a"
. tools/boxes.sh; keep_boxes "$OMZ_SANDBOX/move_${M}"_{a,b,c}
for n in a b c d; do : >"$L/$n.log"; done
bash tools/gd.sh "move_${M}_a" --headless --quit-after 2 >"$L/import.log" 2>&1
# Copies first: on a busy PC they take minutes, and the host does not wait that long.
for n in b c; do mkdir -p "$OMZ_SANDBOX/move_${M}_$n/p"; cp -r "$BOX/p/." "$OMZ_SANDBOX/move_${M}_$n/p/"; done
export NOIMPORT=1 NOMIRROR=1
start() {  # role, folder
	bash tools/gd.sh "move_${M}_$2" --headless res://scripts/tests/test_net_move.tscn -- --test --save --lan --role="$1" --map="$M" --port="$PORT" --logs="$(cygpath -m "$L")" >"$L/$1.log" 2>&1 &
}
finish() { local p; p=$(grep -aoE "READY pid=[0-9]+" "$L/$1.log" | grep -oE "[0-9]+" | head -1); [ -n "$p" ] && MSYS2_ARG_CONV_EXCL='*' taskkill /F /PID "$p" >/dev/null 2>&1; }
start a a; HOST=$!
while kill -0 "$HOST" 2>/dev/null && ! grep -aq "READY pid" "$L/a.log"; do sleep 0.5; done
export NOSLOT=1; start b b; start c c
for n in b c; do while kill -0 "$HOST" 2>/dev/null && ! grep -aq "^KILL $n" "$L/$n.log"; do sleep 0.2; done; grep -aq "^KILL $n" "$L/$n.log" && finish $n; done
while kill -0 "$HOST" 2>/dev/null && ! grep -aq "^MARK reopened" "$L/a.log"; do sleep 0.3; done; grep -aq "^MARK reopened" "$L/a.log" && start d b
wait "$HOST"; for k in 1 2 3 4 5 6 7 8; do grep -aq "^RESULT" "$L/d.log" && break; sleep 1; done; for n in b c d; do grep -aq "^KILL $n" "$L/$n.log" || finish $n; done; wait
BAD=0
for n in a b c d; do grep -aE "^(PASS|NOTE)" "$L/$n.log" | sed "s/^/[$n] /"; E=$(tr -d '\r' <"$L/$n.log" | errors | cut -c1-300); [ -n "$E" ] && { echo "$E" | sed "s/^/[$n] /"; BAD=1; }; grep -aq "^RESULT OK" "$L/$n.log" || BAD=1; done
echo "MOVE TEST $M $([ $BAD = 0 ] && echo OK || echo FAILED)  logs: $L"; exit $BAD
