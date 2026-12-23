#!/usr/bin/env bash
# Whole games from a late snapshot, watched by test_idle.gd: does a village that runs itself win, and when?
#   tools/idle_runs.sh <name> <canyon|ring> <a|b> <seed> [options]     one game, log and CSV in shots/runs/idle/
#     idle      --stage=jobs --afk_from=jobs          active    --stage=jobs --skill=0.7
#     one job missing  --stage=jobs,no:siren --afk_from=lit      weak village  --stage=jobs,hall2,half --afk_from=lit
# The last line, "IDLE STATS", has everything: times, Keeper, losses, hall, Hype. Allow about 5 to 15 minutes a game.
cd "$(dirname "$0")/.."; N=$1; M=$2; V=$3; S=$4; shift 4; mkdir -p shots/runs/idle; W=$(cygpath -m "$PWD")
TIMEOUT=${TIMEOUT:-3400} bash tools/gd.sh "idle_$N" --headless --fixed-fps 60 res://scripts/tests/test_idle.tscn -- --bot --goal=1000000 --map=$M --seed=$S \
  --start=$W/shots/runs/snap_${M}_${V}_before.snap --quit_at=7500 --log=$W/shots/runs/idle/$N.csv "$@" >shots/runs/idle/$N.log 2>&1
grep "SCRIPT ERROR\|IDLE STATS" shots/runs/idle/$N.log
