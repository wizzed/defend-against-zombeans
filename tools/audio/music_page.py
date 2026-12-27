"""The listening page for the songs of tools/sound/songs/bgm.py, beside what the game and the trailers play now, all equally loud.
python tools/audio/music_page.py      build/music/*.wav and build/music/ref/*.wav -> build/music/page/ (index.html, songs, font)"""
import json, os, re, shutil, subprocess
from concurrent.futures import ThreadPoolExecutor
G = [("The village", "the village", "The menu, and quiet times when the Siren is off.", [
  ("town_meadow", "Trailer Town", "From the story trailer", "The tune when the bean first sees the town. It comes from Survive Against Zombeans, so it ties the two games together."),
  ("home_at_last", "Home at Last", "New", "Warm and sunny. Somebody whistles over a ukulele, then a fiddle takes over and the village joins in."),
  ("lantern_evening", "Lantern Evening", "New", "Slow and a little sad. A music box, a cello and a guitar after dark."),
  ("market_morning", "Market Morning", "New", "Bouncy and busy. Clarinet, marimba and a cheeky tuba."),
  ("now_calm", "Porch Waltz", "In the game now", "The calm waltz you hear today.")]),
 ("The fight", "the fights", "While the Siren is on. Whichever you pick will grow with the Siren: few instruments when it is low, everybody when it is loud.", [
  ("trailer_fight", "Trailer Battle", "From the story trailer", "Your battle song with the whole band. In the game you only hear it this full late in a run."),
  ("bean_stampede", "Bean Stampede", "New", "Fast chase. Twangy surf guitar over racing drums, with trumpets on top."),
  ("hold_the_fence", "Hold the Fence", "New", "Heroic march. Horns, big drums, driving strings and a choir at the end."),
  ("tin_can_boogie", "Tin Can Boogie", "New", "Silly and swinging. Saloon piano, clarinet and kitchen junk for drums."),
  ("now_fight", "Battle, early game", "In the game now", "How the battle song sounds early in a run.")]),
 ("The bosses", "the bosses", "One song for every boss, from arrival until it falls.", [
  ("the_big_one", "The Big One", "New", "Dark and heavy. Trombones, pounding drums, bells and a choir."),
  ("jesters_waltz", "Jester's Waltz", "New", "A crazy circus waltz that gets wilder. Xylophone, tuba and trumpets."),
  ("now_boss", "Boss theme", "In the game now", "What plays for every boss today.")])]
O = "build/music/page"; shutil.rmtree(O, ignore_errors=True); os.makedirs(O)
def one(k):
    p = "build/music/%s%s.wav" % ("ref/" if k.startswith(("now_", "town_", "trailer_")) else "", k)
    e = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", p, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True).stderr; i = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", e)[-1])
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", p, "-af", "volume=%.2fdB,alimiter=limit=0.9:level=0" % (-17 - i), "-ar", "44100", "-b:a", "160k", "%s/%s.mp3" % (O, k)], check=True)
    return k, round(float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", p], capture_output=True, text=True).stdout)), i
with ThreadPoolExecutor(6) as ex: L = {k: (l, i) for k, l, i in ex.map(one, [r[0] for g in G for r in g[3]])}
J = [{"t": t, "w": w, "s": s, "r": [{"k": k, "n": n, "tag": tag, "d": d, "l": L[k][0], "f": k + ".mp3"} for k, n, tag, d in rows]} for t, w, s, rows in G]
shutil.copy("assets/ui/fonts/tinbean_black.ttf", O + "/tinbean.ttf"); open(O + "/index.html", "w", encoding="utf8", newline="\n").write(open("tools/audio/music_page.html", encoding="utf8").read().replace("/*GROUPS*/[]", json.dumps(J)))
print(len(L), "songs", sum(os.path.getsize(O + "/" + f) for f in os.listdir(O)) // 1000000, "MB", L)
