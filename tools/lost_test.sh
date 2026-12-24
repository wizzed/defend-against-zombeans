#!/usr/bin/env bash
# Players and hosts who vanish without a goodbye: really ends processes, but only those started here, by the number they print.
#   [MAP=ring] bash tools/lost_test.sh       three to four minutes once it has its slot, never more than eight. See scripts/tests/test_net_lost.gd
# Nothing is deleted: sandboxes and logs are overwritten in place.
set -u
cd "$(dirname "$0")/.."
. tools/errors.sh
export OMZ_SANDBOX="${OMZ_SANDBOX:-$PWD/../.omz-sandbox}" TIMEOUT=420  # Seconds per process, counted from its start.
PORT="${PORT:-27915}"; L="$OMZ_SANDBOX/lost_logs"; mkdir -p "$L"; BOX="$OMZ_SANDBOX/lost_host"
. tools/boxes.sh; keep_boxes "$OMZ_SANDBOX"/lost_{host,a1,a2,a3,b}
for n in host a1 a2 a3 b; do : >"$L/$n.log"; done
bash tools/gd.sh lost_host --headless --quit-after 2 >"$L/import.log" 2>&1
export NOIMPORT=1 NOMIRROR=1
start() { # name, extra switches
	mkdir -p "$OMZ_SANDBOX/lost_$1/p"; [ "$1" = host ] || cp -r "$BOX/p/." "$OMZ_SANDBOX/lost_$1/p/"
	bash tools/gd.sh "lost_$1" --headless res://scripts/tests/test_net_lost.tscn -- --test --role="$1" --map="${MAP:-canyon}" --port="$PORT" "${@:2}" >"$L/$1.log" 2>&1 &
}
# The process prints its own number first. Nothing else is ever ended.
finish() { local p; p=$(grep -aoE "READY pid=[0-9]+" "$L/$1.log" | grep -oE "[0-9]+" | head -1); [ -n "$p" ] && MSYS2_ARG_CONV_EXCL='*' taskkill /F /PID "$p" >/dev/null; }
until_log() { for k in $(seq 1 2500); do grep -aq "$1" "$L/host.log" && return 0; kill -0 "$HOST" 2>/dev/null || return 1; sleep 0.15; done; return 1; }
H="--log=$(cygpath -m "$L/host.log")"
start host "$H"; HOST=$!
# Only the host stands in the queue. The others come once it runs, and need no slot of their own.
while kill -0 "$HOST" 2>/dev/null && ! grep -aq "READY pid" "$L/host.log"; do sleep 0.5; done
export NOSLOT=1
start a1; start b
if until_log "KILL a1"; then finish a1; start a2 --after="GO a2" "$H"; start a3 --after="GO a3" "$H"; fi
until_log "KILL a2" && finish a2
T0=0; until_log "KILL host" && { T0=$(date +%s); finish host; }
# A client that has not noticed after a minute never will.
wait "$HOST"; for k in $(seq 1 60); do [ -z "$(jobs -rp)" ] && break; sleep 1; done
[ -n "$(jobs -rp)" ] && for n in a1 a2 a3 b; do grep -aq "^RESULT" "$L/$n.log" || finish $n; done
wait
for n in host a1 a2 a3 b; do grep -aE "^(PASS|NOTE)" "$L/$n.log" | sed "s/^/[$n] /"; tr -d '\r' <"$L/$n.log" | errors | sed "s/^/[$n] /"; done
for n in a3 b; do G=$(grep -aoE "GONE at [0-9]+" "$L/$n.log" | grep -oE "[0-9]+"); [ -n "$G" ] && echo "[$n] NOTE  noticed that the host was gone after $((G - T0)) s"; done
BAD=0; for n in host a3 b; do grep -aq "^RESULT OK" "$L/$n.log" || BAD=$((BAD + 1)); [ -z "$(tr -d '\r' <"$L/$n.log" | errors)" ] || BAD=$((BAD + 1)); done
grep -aq "^PASS  a2: back" "$L/a2.log" || BAD=$((BAD + 1))
echo "LOST TEST ${MAP:-canyon} $([ $BAD = 0 ] && echo OK || echo FAILED)  logs: $L"; exit $BAD
