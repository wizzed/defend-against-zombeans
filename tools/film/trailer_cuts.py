# The trailer's plan, read by trailer.py. Lengths in bars of the battle songs (8/3 s); a take's in-point in its own seconds.
# take or "card", in-point or words, bars, how loud its own sound is
CUTS = [
 ("still", 1.5, 1, .8), ("card", "THEY ARE ASLEEP", .5, 1.2), ("crank", 1.5, 1, 1.0), ("card", "WAKE THEM UP", .5, 1.2), ("crank", 4.0, .5, 1.1), ("siren", 5.4, .5, 1.6),
 ("crowd", 3.0, 1, 1.3), ("card", "SHOOT", .5, 1.2), ("early", 2.9, .5, 1.0), ("early", 8.9, .5, 1.0), ("early", 14.2, .5, 1.0),
 ("card", "BUILD", .5, 1.2), ("build", 3.6, .5, 1.1), ("build", 7.5, .5, 1.1), ("grow", 2.6, 1, 1.1),
 ("card", "GO BIGGER", .5, 1.2), ("late", 2.9, .5, 1.0), ("late", 9.5, .5, .9), ("late", 14.2, .5, 1.0), ("late", 18.0, .5, 1.0), ("late", 25.9, .5, 1.0), ("late", 29.2, .5, 1.0),
 ("card", "BRING FRIENDS", .5, 1.2), ("team", 2.6, 1, 1.0), ("around", 2.4, .5, 1.0), ("drone", 5.2, 1, 1.0),
 ("card", "LOUDER", .5, 1.2), ("bell", 2.75, .5, 1.1), ("minis", 5.9, .5, 1.1), ("minis", 17.85, .5, 1.1), ("brood", 5.9, .5, 1.1), ("boss", 14.7, 1, 1.1), ("boss", 33.0, .5, .9),
 ("dance", 1.9, .5, 1.0), ("dance", 7.2, 1, 1.4), ("card", "GROW STRONGER", .5, 1.2), ("tree", 3.5, 1, .8),
 ("card", "BRING THE SUN", .5, 1.2), ("dawn", 21.6, 1, .9), ("giants", 5.2, .5, 1.5), ("card", "TITLE", 2, .9)]
# Song parts and how loud each is, from which bar of the song, how many bars, how loud, how long it rings on (s)
MUSIC = [({"thin": 1.0}, 0, 4, 1.25, .3), ({"tense_1": 1.0, "tense_2": 1.0, "drive": 1.0}, 0, 12, 1.0, .2), ({"tense_1": 1.0, "tense_2": 1.0, "drive": 1.1}, 24, 4, 1.05, .5),
 ({}, 0, 1.5, 0, 0), ({"dawn": 1.0}, 38.5, 1.5, 1.0, .1), ({"dawn": 1.0, "drive": .6}, 40, 4, 1.05, 0)]
DUCK = []          # the music steps aside: from bar, to bar, how loud
MUSIC_DB = "0dB"
SKIP = ("minis", "brood", "dance")   # and the Colossus, see skips()
def skips(take, at): return take in SKIP or (take == "boss" and at < 17)
