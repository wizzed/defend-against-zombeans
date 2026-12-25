#!/usr/bin/env bash
# CPU time of the sound, in percent of one core: bash tools/sound/cost.sh <box>
cd "$(dirname "$0")/../.."; L="$(mktemp)"; TIMEOUT=100 bash tools/gd.sh "$1" --headless res://scripts/tests/bench_audio.tscn -- --test "--box=$1" >"$L" 2>&1 &
cpu() { powershell.exe -NoProfile -Command "\$p=Get-CimInstance Win32_Process | Where-Object { \$_.CommandLine -match '--box=$1' -and \$_.Name -like 'Godot*' }; [math]::Round((\$p | ForEach-Object { (Get-Process -Id \$_.ProcessId).TotalProcessorTime.TotalMilliseconds } | Measure-Object -Sum).Sum)"; }
for m in quiet songs; do for i in $(seq 400); do grep -q "COST $m" "$L" && break; sleep .2; done; a=$(cpu "$1"); t=$(date +%s%N); sleep 5; b=$(cpu "$1"); u=$(date +%s%N); echo "$1 $m: $(( (b - a) * 1000 / ((u - t) / 100000) )) % of a core"; done; wait; grep -E "COST songs|SCRIPT ERR" "$L"; rm "$L"
