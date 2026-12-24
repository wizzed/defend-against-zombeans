#!/usr/bin/env bash
# Build the shippable game. Usage: tools/export.sh [windows] [macos] [linux]   -> build/<platform>/
# Name all platforms in one call: co-op needs builds made from the same files, and the copy of the game is gone when this ends.
set -u; cd "$(dirname "$0")/.."; ROOT=$(cygpath -m "$PWD"); [ $# -gt 0 ] || set -- windows
export OMZ_SANDBOX="${OMZ_SANDBOX:-$ROOT/../.omz-sandbox}"; BOX="$OMZ_SANDBOX/export"
. tools/boxes.sh; keep_boxes "$BOX"
TPL="$BOX/appdata/Godot/export_templates/4.7.stable"; mkdir -p "$TPL"; cp -n "$USERPROFILE/AppData/Roaming/Godot/export_templates/4.7.stable"/{windows_*x86_64*,linux_*x86_64*,macos.zip,version.txt,icudt_godot.dat} "$TPL/" 2>/dev/null
# Not headless: the shaders are baked into the build (no compiling at the first start), and that needs a graphics device. From Windows
# this works for Windows and Linux. Metal shaders can only be baked on a Mac; a Mac build made here compiles them at its first start.
for P in "$@"; do
  mkdir -p build/$P; touch build/.gdignore
  case $P in windows) N="Windows Desktop" F=DefendAgainstZombeans.exe;; macos) N=macOS F=DefendAgainstZombeans-mac.zip;; *) N=Linux F=DefendAgainstZombeans.x86_64;; esac
  TIMEOUT=280 bash tools/gd.sh export --position -9000,100 --disable-vsync --export-release "$N" "$ROOT/build/$P/$F" 2>&1 | grep -E "ERROR|WARNING|error" | head -20
  ls -la build/$P; export NOMIRROR=1 NOIMPORT=1
done
