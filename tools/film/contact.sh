#!/usr/bin/env bash
# A time-stamped contact sheet per take: bash tools/film/contact.sh <every seconds> <file.ogv> ...    -> shots/contact/<name>.png
cd "$(dirname "$0")/../.." || exit 1; mkdir -p shots/contact; E=$1; shift
for f in "$@"; do ffmpeg -v error -y -i "$f" -vf "fps=1/$E,scale=384:-2,drawtext=fontfile='C\:/Windows/Fonts/arialbd.ttf':text='%{pts\:flt}':x=4:y=4:fontsize=20:fontcolor=yellow:box=1:boxcolor=black@0.6,tile=5x8" -frames:v 1 "shots/contact/$(basename "${f%.*}").png" & done; wait
