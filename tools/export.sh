#!/usr/bin/env bash
# Build the shippable game. Usage: tools/export.sh [windows|linux]   -> build/<platform>/
set -u; cd "$(dirname "$0")/.."; P=${1:-windows}; ROOT=$(cygpath -m "$PWD"); mkdir -p build/$P; touch build/.gdignore
export OMZ_SANDBOX="${OMZ_SANDBOX:-$ROOT/../.omz-sandbox}"; BOX="$OMZ_SANDBOX/export"
mkdir -p "$BOX/appdata/Godot"; [ -e "$BOX/appdata/Godot/export_templates" ] || cp -r --no-target-directory "$USERPROFILE/AppData/Roaming/Godot/export_templates/4.7.stable" "$BOX/tpl" 2>/dev/null
mkdir -p "$BOX/appdata/Godot/export_templates/4.7.stable"; cp -n "$BOX"/tpl/{windows_*x86_64*,linux_*x86_64*,version.txt,icudt_godot.dat} "$BOX/appdata/Godot/export_templates/4.7.stable/" 2>/dev/null; rm -rf "$BOX/tpl"
[ $P = windows ] && N="Windows Desktop" F=DefendAgainstZombeans.exe || { N="Linux"; F=DefendAgainstZombeans.x86_64; }
TIMEOUT=280 bash tools/gd.sh export --headless --export-release "$N" "$ROOT/build/$P/$F" 2>&1 | grep -E "ERROR|WARNING|error" | head -20
ls -la build/$P
