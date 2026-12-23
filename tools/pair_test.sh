#!/usr/bin/env bash
# Runs a two-player suite: one host and one client, each its own headless process on localhost.
#   [MAP=ring] bash tools/pair_test.sh <test_player_net|test_play_net|test_build_feel_net> [port] [map]
# Real time, not --fixed-fps: the two clocks have to agree.
cd "$(dirname "$0")/.."
T="$1"; PORT="${2:-27715}"; MAP="${3:-${MAP:-}}"; O="${OMZ_SANDBOX:-../.omz-sandbox}"; mkdir -p "$O"
R="res://scripts/tests/$T.tscn"
# WIN=1: two small windows instead, for what only exists on a screen.
HOW="--headless"; [ -n "$WIN" ] && HOW="--resolution 640x360"
touch "$O/${T}_go"; bash tools/gd.sh "${T}_h" $HOW "$R" -- --test $XARGS --role=host --port=$PORT ${MAP:+--map=$MAP} >"$O/${T}_h.log" 2>&1 & H=$!
# The client needs no slot of its own, but only sets off once the host has one: that is when the host's import begins.
while kill -0 $H 2>/dev/null && [ ! "$O/${T}_h/import.log" -nt "$O/${T}_go" ]; do sleep 0.5; done
NOSLOT=1 bash tools/gd.sh "${T}_c" $HOW "$R" -- --test $XARGS --role=client --port=$PORT ${MAP:+--map=$MAP} >"$O/${T}_c.log" 2>&1 & C=$!
wait $H; A=$?; wait $C; B=$?
sed -E 's/^(\[host\] )?/[host] /' "$O/${T}_h.log" | grep -E "PASS|FAIL|RESULT|SCRIPT ERROR"
sed -E 's/^(\[client\] )?/[client] /' "$O/${T}_c.log" | grep -E "PASS|FAIL|RESULT|SCRIPT ERROR"
[ $A = 0 ] && [ $B = 0 ]
