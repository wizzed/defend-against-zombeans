#!/usr/bin/env bash
# Save and continue, everything: two processes with the slot between them, the menu in a window, and a real window close.
#   bash tools/save_test.sh [canyon|ring]     about six minutes a map
# The parts that need one process only also run with tools/test_all.sh.
cd "$(dirname "$0")/.."
. tools/errors.sh
M="${1:-canyon}"; B="save_$M"; export OMZ_SANDBOX="${OMZ_SANDBOX:-$PWD/../.omz-sandbox}" TIMEOUT="${TIMEOUT:-200}"
L="$OMZ_SANDBOX/save_logs/$M"; mkdir -p "$L"; BAD=0; T=res://scripts/tests/test_save.tscn; O="$(cygpath -m "$L")"
. tools/boxes.sh; keep_boxes "$OMZ_SANDBOX/$B"
bash tools/gd.sh "$B" --headless --quit-after 2 >"$L/import.log" 2>&1
export NOIMPORT=1 NOMIRROR=1  # One copy of the game from the first part to the last.
show() { echo "== $1"; grep -aE "^(NOTE|RESULT)|  DIFF" "$L/$1.log" | cut -c1-200; E=$(tr -d '\r' <"$L/$1.log" | errors | cut -c1-200); [ -n "$E" ] && { echo "$E"; BAD=$((BAD + 1)); return; }; grep -aq "^RESULT OK" "$L/$1.log" || BAD=$((BAD + 1)); }
part() { local n="$1"; shift; bash tools/gd.sh "$B" "$@" $T -- --test --save --achievements --map="$M" --only="$n" --out="$O" >"$L/$n.log" 2>&1; show "$n"; }
for n in one two late late2 files rules cheat defeat levels; do part $n --headless --fixed-fps 60; done
part menu --resolution 1280x800
# The X of the window: the same message Windows sends for a click on it, to our own process only.
bash tools/gd.sh "$B" --resolution 640x400 $T -- --test --save --map="$M" --only=closing >"$L/closing.log" 2>&1 & W=$!
for k in $(seq 1 200); do P=$(grep -aoE "READY pid=[0-9]+" "$L/closing.log" | grep -oE "[0-9]+"); [ -n "$P" ] && break; sleep 1; done
[ -n "$P" ] && MSYS2_ARG_CONV_EXCL='*' taskkill /PID "$P" >/dev/null
wait $W; grep -a "^FAIL" "$L/closing.log"
part closed --headless --fixed-fps 60
echo "SAVE TEST $M $([ $BAD = 0 ] && echo OK || echo "$BAD PART(S) FAILED")  logs and pictures: $L"
exit $BAD
