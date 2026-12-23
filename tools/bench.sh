#!/usr/bin/env bash
# The benchmark on a weak machine: this PC's built-in graphics chip (2 cores, far below an Apple M1).
#   tools/bench.sh <name> [options for scripts/tests/bench.tscn]      STRONG=1 for the big card      SIZE=1920x1080
# One at a time over all sessions: two at once would measure each other.
cd "$(dirname "$0")/.."; N=$1; shift; L="$TEMP/omz_bench_lock"; O="${OMZ_SANDBOX:-../.omz-sandbox}"; mkdir -p shots/bench
while ! mkdir "$L" 2>/dev/null; do p=$(cat "$L/pid" 2>/dev/null); [ -n "$p" ] && ! kill -0 "$p" 2>/dev/null && rm -rf "$L"; sleep 1; done
echo $$ > "$L/pid"; trap 'rm -rf "$L"' EXIT
G="--gpu-index 1"; [ -n "$STRONG" ] && G=""
TIMEOUT=${TIMEOUT:-100} bash tools/gd.sh "bench_$N" $G --resolution ${SIZE:-1920x1080} ${ARGS:-} res://scripts/tests/bench.tscn -- --test --out="$(cygpath -m "$PWD")/shots/bench/$N" "$@" > "$O/bench_$N.log" 2>&1
grep -E "BENCH|STRIP|SCRIPT ERROR|Parse Error" "$O/bench_$N.log" | cut -c1-260
