#!/usr/bin/env bash
# Does every script compile? One line per broken file, "ALL COMPILE" when clean. About 20 s.
#   OMZ_SANDBOX=<your scratch>/sbx bash tools/check.sh
cd "$(dirname "$0")/.."
OUT=$(NOSLOT=1 TIMEOUT=100 bash tools/gd.sh check --headless res://scripts/tests/check_all.tscn 2>&1)
echo "$OUT" | grep -E "Parse Error|Compile Error: [^F]" -A1 | grep -v "^--" | paste - - | grep -vE "Could not (resolve|parse global)" | sed 's/  */ /g' | sort -u | cut -c1-260
echo "$OUT" | grep -E "^(ALL COMPILE|BROKEN)"
