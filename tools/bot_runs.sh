#!/usr/bin/env bash
# Several bot games side by side at full CPU speed.
#   tools/bot_runs.sh <game seconds> <goal> <skill> <seed...>   -> one summary per seed, CSVs in shots/runs/
cd "$(dirname "$0")/.."; T=$1; G=$2; K=$3; shift 3; mkdir -p shots/runs; W=$(cygpath -m "$PWD")
for s in "$@"; do ( [ -n "${NOBOTIMPORT:-}" ] && export NOIMPORT=1
  TIMEOUT=${TIMEOUT:-110} bash tools/gd.sh bot$s --headless --fixed-fps 60 res://scenes/main.tscn -- --bot --quit_at=$T --goal=$G --skill=$K --seed=$s --log=$W/shots/runs/s$s.csv ${EXTRA:-} >shots/runs/s$s.log 2>&1
  { echo "== seed $s  $(grep -c 'SCRIPT ERROR' shots/runs/s$s.log) script errors"; grep -A1 "SCRIPT ERROR" shots/runs/s$s.log | sort | uniq -c | sort -rn | head -4; grep "RESULT\|phase" shots/runs/s$s.log; awk -F, -v e=${EVERY:-120} 'NR>1 && $1>=n {printf "%5ds k=%-7d kps=%-6s vol=%-4s L%s mix=%-15s live=%-5s $%-9s scr=%-4s cor=%-4s hrt=%-3s bld=%-3s tur=%-3s hall=%s %s sim=%sms\n",$1,$2,$3,$4,$6,$7,$8,$9,$10,$11,$12,$14,$15,$16,$17,$19; n=$1+e}' shots/runs/s$s.csv; } > shots/runs/s$s.txt ) & done; wait
for s in "$@"; do cat shots/runs/s$s.txt; done
