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
# The sandbox is deleted when the run ends, however it ends. KEEP=<process id> leaves it to that process,
#   for tests of several steps: see keep_boxes in tools/boxes.sh.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE="${OMZ_SANDBOX:-$ROOT/../.omz-sandbox}"
GODOT="${GODOT:-/c/Users/user/Downloads/Godot_v4.7-stable_win64.exe/Godot_v4.7-stable_win64_console.exe}"
NAME="$1"; shift
BOX="$BASE/$NAME"; mkdir -p "$BASE"; BOX="$(cd "$BASE" && pwd)/$NAME"
. "$ROOT/tools/boxes.sh"
claim_box "$BOX" "${KEEP:-$$}"
[ -z "${NOMIRROR:-}" ] || [ -f "$BOX/p/project.godot" ] || { echo "gd.sh: NOMIRROR, but there is no game in $BOX" >&2; [ -n "${KEEP:-}" ] || drop_box "$BOX"; exit 1; }
MINE=""
done_() {
  [ -n "$MINE" ] && { rm -f "$MINE/pid"; rmdir "$MINE" 2>/dev/null; }
  cd "$ROOT"; [ -n "${KEEP:-}" ] || drop_box "$BOX"
}
trap done_ EXIT; trap 'exit 130' INT TERM HUP
# A machine-wide queue: at most OMZ_SLOTS runs at once (default 6), however many people and agents ask.
# The slot is a folder holding our process id; one whose owner is gone is taken over. TIMEOUT starts after the wait.
SLOTS="${TEMP:-/tmp}/omz_slots"; mkdir -p "$SLOTS"; WAITED=0
while [ -z "$MINE" ] && [ -z "${NOSLOT:-}" ]; do
  for k in $(seq 1 "${OMZ_SLOTS:-6}"); do
    if mkdir "$SLOTS/$k" 2>/dev/null; then echo $$ >"$SLOTS/$k/pid"; MINE="$SLOTS/$k"; break; fi
    OWNER=$(cat "$SLOTS/$k/pid" 2>/dev/null || true)
    if [ -n "$OWNER" ] && ! kill -0 "$OWNER" 2>/dev/null; then rm -f "$SLOTS/$k/pid"; rmdir "$SLOTS/$k" 2>/dev/null || true; fi
  done
  [ -n "$MINE" ] || { sleep 1; WAITED=$((WAITED + 1)); }
done
[ $WAITED -gt 5 ] && echo "gd.sh: waited ${WAITED}s for a free slot" >&2
# The mirror leaves *.import files alone, so those of deleted assets would stay, and the game lists sounds by them: a removed sound lived on.
orphans() { find "$BOX/p/assets" -name '*.import' -type f 2>/dev/null | while IFS= read -r f; do [ -e "${f%.import}" ] || rm -f -- "$f"; done; }
mirror() { MSYS2_ARG_CONV_EXCL='*' robocopy "$(cygpath -w "$ROOT")" "$(cygpath -w "$BOX/p")" /MIR /XD .git .godot build shots art /XF '*.import' '*.uid' '*.tmp' /R:1 /W:1 /NFL /NDL /NJH /NJS /NP >/dev/null; orphans; }
# A new sandbox starts from one shared copy that is imported already. Without it every run would import all assets again.
TPL="${OMZ_TEMPLATE:-${TEMP:-/tmp}/omz_template}"
copy_tree() { MSYS2_ARG_CONV_EXCL='*' robocopy "$(cygpath -w "$1")" "$(cygpath -w "$2")" /MIR /R:1 /W:1 /NFL /NDL /NJH /NJS /NP >/dev/null; }
if [ -z "${NOMIRROR:-}" ]; then
  [ -d "$BOX/p/.godot" ] || [ ! -f "$TPL/ready" ] || copy_tree "$TPL/p" "$BOX/p"
  mirror
fi
# STAMP=0.2.95: the version this copy of the game goes by, see tools/export.sh. The project itself stays as it is.
if [ -n "${STAMP:-}" ] && [ -z "${NOMIRROR:-}" ]; then
  sed -i -E "s|^config/version=.*|config/version=\"$STAMP\"\nconfig/built=\"$(LC_ALL=C date '+%-d %b %Y')\"|" "$BOX/p/project.godot"
  sed -i -E "s#^(application/(file|product)_version)=.*#\1=\"$STAMP.0\"#; s#^(application/(short_)?version)=.*#\1=\"$STAMP\"#" "$BOX/p/export_presets.cfg"
fi
# MOVIE=1920x1080: the size of a recorded film comes from the project settings, not from --resolution.
[ -z "${MOVIE:-}" ] || printf '[display]\nwindow/size/window_width_override=%s\nwindow/size/window_height_override=%s\nwindow/size/borderless=true\n[editor]\nmovie_writer/video_quality=0.9\nmovie_writer/ogv/encoding_speed=4\nmovie_writer/ogv/audio_quality=0.8\n' "${MOVIE%x*}" "${MOVIE#*x}" >"$BOX/p/override.cfg"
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
# Somebody has to make the shared copy, or renew it after new assets. One at a time, swapped in when it is whole.
if [ -z "${NOMIRROR:-}${NOIMPORT:-}" ] && { [ ! -f "$TPL/ready" ] || [ -n "$(find "$ROOT/assets" "$ROOT/project.godot" -type f -newer "$TPL/ready" -print -quit 2>/dev/null)" ]; } && mkdir "$TPL.lock" 2>/dev/null; then
  touch "$TPL.lock/t"; if copy_tree "$BOX/p" "$TPL.new/p"; [ -d "$TPL.new/p/.godot" ]; then
    [ -d "$TPL" ] && mv "$TPL" "$TPL.old" 2>/dev/null
    if [ ! -d "$TPL" ]; then mv "$TPL.new" "$TPL" && touch -r "$TPL.lock/t" "$TPL/ready"; fi
  fi
  rm -rf "$TPL.new" "$TPL.old" "$TPL.lock"
fi
timeout "${TIMEOUT:-240}" "$GODOT" --path . --audio-driver Dummy "$@"
