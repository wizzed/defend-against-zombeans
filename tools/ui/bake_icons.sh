#!/usr/bin/env bash
# Renders every building, weapon and gadget icon into assets/ui/icons. Rerun after models change.
#   bash tools/ui/bake_icons.sh [id,id,...]
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="$(cygpath -m "$ROOT/assets/ui/icons")"; mkdir -p "$ROOT/assets/ui/icons"
bash "$ROOT/tools/gd.sh" ui-icons res://scenes/ui/icon_baker.tscn --resolution 320x200 -- --test --out="$OUT" ${1:+--ids=$1}
