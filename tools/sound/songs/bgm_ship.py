"""Puts the chosen songs into the game: python tools/sound/songs/bgm_ship.py     (after bgm.py, and with build/music/ref/town_meadow.wav)
Village: Trailer Town, the meadow of Survive Against Zombeans. Fights: the battle and Hold the Fence in three layers. Bosses: The Big One."""
import json, os, sys
_H = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); sys.path[:0] = [_H]
from score import *
from desk import load
ROOT = os.path.abspath(os.path.join(_H, "..", "..")); M = ROOT + "/build/music/"; T = _H + "/targets.json"; t = json.load(open(T))
def ship(stem, x, lufs=None):
    x = x if lufs is None else x * amp(lufs - loud(x)); save_ogg("%s/assets/audio/music/%s.ogg" % (ROOT, stem), x); t[stem] = dict(t["music_boss"], sec=round(len(x) / R, 2), lufs=round(float(loud(x)), 1)); print("%-18s %6.2f s %6.1f LUFS" % (stem, len(x) / R, loud(x)))
ship("music_calm", load(M + "ref/town_meadow.wav"), -21.0); ship("music_boss", load(M + "the_big_one.wav"), -18.5)
for k in ("bed", "beat", "heat"): ship("music_fence_" + k, load(M + "hold_the_fence_%s.wav" % k))
json.dump(t, open(T, "w", newline="\n"), indent=0)
