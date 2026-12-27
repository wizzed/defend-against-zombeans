#!/usr/bin/env bash
# Build the shippable game. Usage: tools/export.sh [windows] [macos] [linux]   -> build/<platform>/
# Name all platforms in one call: co-op needs builds made from the same files, and the copy of the game is gone when this ends.
set -u; cd "$(dirname "$0")/.."; ROOT=$(cygpath -m "$PWD"); [ $# -gt 0 ] || set -- windows
export OMZ_SANDBOX="${OMZ_SANDBOX:-$ROOT/../.omz-sandbox}"; BOX="$OMZ_SANDBOX/export"
. tools/boxes.sh; keep_boxes "$BOX"
TPL="$BOX/appdata/Godot/export_templates/4.7.stable"; mkdir -p "$TPL"; cp -n "$USERPROFILE/AppData/Roaming/Godot/export_templates/4.7.stable"/{windows_*x86_64*,linux_*x86_64*,macos.zip,version.txt,icudt_godot.dat} "$TPL/" 2>/dev/null
# Every build has a number of its own, shown in the corner of the menu: the first two parts from project.godot, then how many commits
# went into it. Friends with different numbers cannot join each other. Commit first, or two different builds share a number.
export STAMP="$(sed -nE 's/^config\/version="([0-9]+\.[0-9]+).*/\1/p' project.godot).$(git rev-list --count HEAD)"
echo "version $STAMP"; [ -z "$(git status --porcelain 2>/dev/null)" ] || echo "WARNING: there are changes that are not committed"
# Not headless: the shaders are baked into the build (no compiling at the first start), and that needs a graphics device. From Windows
# this works for Windows and Linux. Metal shaders can only be baked on a Mac; a Mac build made here compiles them at its first start.
for P in "$@"; do
  mkdir -p build/$P; touch build/.gdignore
  # A running game reads its files until it closes. Written over, it goes black at the next loading screen, so an open one is left alone. Another copy does not matter.
  if [ $P = windows ] && powershell -NoProfile -Command "if (Get-Process DefendAgainstZombeans -ErrorAction SilentlyContinue | Where-Object { \$_.Path -eq '$(cygpath -w "$PWD/build/$P")\DefendAgainstZombeans.exe' }) { exit 7 }"; [ $? = 7 ]; then
    echo "ERROR: the game is open. Close it first, or the build would break it while it runs"; continue
  fi
  case $P in windows) N="Windows Desktop" F=DefendAgainstZombeans.exe;; macos) N=macOS F=DefendAgainstZombeans-mac.zip;; *) N=Linux F=DefendAgainstZombeans.x86_64;; esac
  TIMEOUT=280 bash tools/gd.sh export --position -9000,100 --disable-vsync --export-release "$N" "$ROOT/build/$P/$F" 2>&1 | grep -E "ERROR|WARNING|error" | head -20
  ls -la build/$P; export NOMIRROR=1 NOIMPORT=1
done
