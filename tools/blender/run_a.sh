#!/usr/bin/env bash
# Build (and render review shots of) some category 1-4 buildings: run_a.sh siren wood_wall
"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup -P "$(dirname "$0")/buildings_a.py" -- "$@" 2>&1 | grep -E "EXPORT|SHOT|Error|  File|TILE" 
