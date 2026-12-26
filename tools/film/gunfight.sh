#!/usr/bin/env bash
# Films the gunfight trailer: bash tools/film/gunfight.sh gf_ 1920x1080 [take ...]     g_ 640x360 for a small test (trailer.py --draft)
cd "$(dirname "$0")/../.." || exit 1
ALL=pistol,revolvers,pump,scrapsmg,magnum,doublebarrel,carbine,vector,autopistol,marksman,flamethrower,grenadelauncher,autoflak,cryo,sniper,acidhose,minigun,pulsedmr,arccannon,plasmasmgs,rocketpod,railgun
T=(
"one|film_guns|--take=one --map=canyon --spot=0,-44"
"end|film_guns|--take=one --end --map=canyon --spot=0,-44 --mood=relax"
"early1|film_guns|--take=guns --early --map=canyon --guns=pistol,revolvers,pump --spot=0,-46"
"early2|film_guns|--take=guns --early --map=ring --mood=relax --guns=scrapsmg,magnum,doublebarrel --spot=40,-16 --face=-90"
"early3|film_guns|--take=guns --early --map=canyon --guns=carbine --spot=-22,-60 --face=-70"
"late1|film_guns|--take=guns --map=ring --mood=low --guns=autoflak,flamethrower,grenadelauncher --spot=-46,0 --face=90"
"late2|film_guns|--take=guns --map=canyon --mood=high --guns=minigun,arccannon,cryo --spot=0,-62"
"late3|film_guns|--take=guns --map=ring --mood=high --guns=plasmasmgs,rocketpod --spot=0,48 --face=180"
"scope|film_guns|--take=scope --map=canyon --mood=low --spot=10,-46"
"swap|film_guns|--take=swap --map=canyon --mood=high --guns=$ALL"
"solo|film_guns|--take=solo --map=canyon --guns=minigun"
"solo2|film_guns|--take=solo --map=canyon --guns=carbine"
"leap|film_guns|--take=leap --map=canyon"
"orbit|film_guns|--take=orbit --map=ring --mood=high --spot=0,46"
"low|film_guns|--take=low --map=canyon --mood=low"
"hulk|film_guns|--take=mini --kind=hulk --map=canyon --mood=low --guns=minigun"
"dread|film_guns|--take=mini --kind=dreadnought --map=ring --mood=boss --guns=rocketpod --spot=0,52 --face=180"
"duel|film_guns|--take=duel --map=canyon --mood=boss --guns=plasmasmgs"
"around|film_guns|--take=around --map=ring --mood=high"
"above|film_guns|--take=above --map=ring --mood=high"
)
PRE=$1; SIZE=$2; shift 2; L=(); for t in "${T[@]}"; do n=${t%%|*}; if [ $# = 0 ] || [[ " $* " == *" $n "* ]]; then L+=("$t"); fi; done
bash tools/film/shoot.sh $PRE $SIZE 60 "${L[@]}"
