#!/usr/bin/env bash
# Films somebody playing for the first time: bash tools/film/record.sh <name> [--dice=3 --quick ...]      FRAMES=600 stops early, MOVIE=960x540 is a small one
# Writes build/film/<name>.ogv (picture and game sound) and <name>.json (what happened when).
cd "$(dirname "$0")/../.." || exit 1; W="$(cygpath -m "$PWD")"; mkdir -p build/film; N=$1; shift
export MOVIE="${MOVIE:-1920x1080}" TIMEOUT="${TIMEOUT:-9000}"
bash tools/gd.sh "film_$N" res://scripts/tests/film_blind.tscn --resolution "$MOVIE" --fixed-fps 60 --disable-vsync --write-movie "$W/build/film/$N.ogv" ${FRAMES:+--quit-after $FRAMES} -- \
  --test --film --firstrun --steps --tips --intro --moments --talents --achievements --pause_shopping "--out=$W/build/film/$N" "$@" >"build/film/$N.log" 2>&1
grep -E "SCRIPT ERROR|Parse Error|RESULT|recording movie|Movie" -A1 "build/film/$N.log" | grep -v "^--" | head -8 | cut -c1-200
