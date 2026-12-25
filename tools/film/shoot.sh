#!/usr/bin/env bash
# Trailer footage: bash tools/film/shoot.sh <prefix> <width>x<height> <fps> "<name>|<scene>|<game args>" ...      four at a time
# Writes build/trailer/<prefix><name>.ogv with the game's own sound (no music).
cd "$(dirname "$0")/../.." || exit 1; W="$(cygpath -m "$PWD")"; O=build/trailer; mkdir -p $O; PRE=$1; export MOVIE=$2; FPS=$3; shift 3; export TIMEOUT="${TIMEOUT:-1500}"
one() { IFS='|' read -r n scene args <<<"$1"; bash tools/gd.sh "tr_$n" "res://scripts/tests/$scene.tscn" --resolution "$MOVIE" --fixed-fps "$FPS" --disable-vsync --write-movie "$W/$O/$PRE$n.ogv" -- --test --film --intro $args >"$O/$PRE$n.log" 2>&1
  echo "$n $(ffprobe -v error -show_entries format=duration -of csv=p=0 "$O/$PRE$n.ogv" 2>&1 | head -1) s"; grep -E "SCRIPT ERROR|Parse Error" -A1 "$O/$PRE$n.log" | grep -v "^--" | sort | uniq -c | head -4 | cut -c1-220; }
for t in "$@"; do while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-4}" ]; do sleep 1; done; one "$t" & done; wait
