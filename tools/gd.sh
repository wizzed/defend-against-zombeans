#!/usr/bin/env bash
# Run Godot on a private mirror of the project, so parallel work never fights over .godot
# and test runs never touch the player's real saves.
#   tools/gd.sh <sandbox-name> [godot args...]
#   tools/gd.sh art --headless --import
#   tools/gd.sh ui res://scripts/tests/test_ui.tscn -- --shot=shots/ui.png
# NOIMPORT=1 skips the import pass (only safe when no assets or class names changed).
# NOSLOT=1 skips the queue: only for the second, third... process of one co-op test whose first already holds a slot,
#   or the test waits for a player who waits in the queue behind it.
# NOMIRROR=1 runs the sandbox as it is: for tests of several processes, which must not see somebody's edit halfway through.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE="${OMZ_SANDBOX:-$ROOT/../.omz-sandbox}"
GODOT="${GODOT:-/c/Users/user/Downloads/Godot_v4.7-stable_win64.exe/Godot_v4.7-stable_win64_console.exe}"
NAME="$1"; shift
BOX="$BASE/$NAME"; mkdir -p "$BOX/p" "$BOX/appdata"
# A machine-wide queue: at most OMZ_SLOTS runs at once (default 6), however many people and agents ask.
# The slot is a folder holding our process id; one whose owner is gone is taken over. TIMEOUT starts after the wait.
SLOTS="${TEMP:-/tmp}/omz_slots"; mkdir -p "$SLOTS"; MINE=""; WAITED=0
while [ -z "$MINE" ] && [ -z "${NOSLOT:-}" ]; do
  for k in $(seq 1 "${OMZ_SLOTS:-6}"); do
    if mkdir "$SLOTS/$k" 2>/dev/null; then echo $$ >"$SLOTS/$k/pid"; MINE="$SLOTS/$k"; break; fi
    OWNER=$(cat "$SLOTS/$k/pid" 2>/dev/null || true)
    if [ -n "$OWNER" ] && ! kill -0 "$OWNER" 2>/dev/null; then rm -f "$SLOTS/$k/pid"; rmdir "$SLOTS/$k" 2>/dev/null || true; fi
  done
  [ -n "$MINE" ] || { sleep 1; WAITED=$((WAITED + 1)); }
done
[ -n "$MINE" ] && trap 'rm -f "$MINE/pid"; rmdir "$MINE" 2>/dev/null' EXIT
[ $WAITED -gt 5 ] && echo "gd.sh: waited ${WAITED}s for a free slot" >&2
mirror() { MSYS2_ARG_CONV_EXCL='*' robocopy "$(cygpath -w "$ROOT")" "$(cygpath -w "$BOX/p")" /MIR /XD .git .godot build shots art /XF '*.import' '*.uid' '*.tmp' /R:1 /W:1 /NFL /NDL /NJH /NJS /NP >/dev/null; }
[ -n "${NOMIRROR:-}" ] || mirror
export APPDATA="$(cygpath -w "$BOX/appdata")" LOCALAPPDATA="$(cygpath -w "$BOX/appdata")"
cd "$BOX/p" || exit 1
if [ -z "${NOIMPORT:-}" ]; then
  # Somebody may be halfway through an edit. Scripts that do not load get a few seconds and a fresh copy, three times.
  for try in 1 2 3 4; do
    timeout 300 "$GODOT" --headless --path . --import >"$BOX/import.log" 2>&1
    grep -qE "Parse Error|Compile Error" "$BOX/import.log" || break
    [ $try -eq 4 ] && { echo "gd.sh: scripts still do not load after 3 retries" >&2; break; }
    echo "gd.sh: scripts do not load ($(grep -A1 "Parse Error" "$BOX/import.log" | grep -oE "[a-z_0-9]+\.gd:[0-9]+" | sort -u | head -3 | tr '\n' ' ')), trying again" >&2
    sleep 10; mirror
  done
  grep -E "SCRIPT ERROR|Parse Error|ERROR: Failed" -A2 "$BOX/import.log" | head -40
fi
timeout "${TIMEOUT:-240}" "$GODOT" --path . --audio-driver Dummy "$@"
