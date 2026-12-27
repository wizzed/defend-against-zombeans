# The story trailer, read by trailer.py --plan=story_cuts.py. Bean's arrival: tools/film/story.py, put down as st_story (.ogv and .wav).
# The gameplay is filmed again with shoot.sh st_ ... Lengths in bars of the battle songs (8/3 s).
PRE = "st_"; S0 = 33.4 / BAR; END = 3.4 / BAR; RUSH = 410 / 60 / BAR     # rush: the end of the main trailer (ending.py), its last 410 pictures
CUTS = [("story", 0, S0, 1.0),
 ("card", "YOU WOKE THEM", .5, 1.2), ("crowd", 3.0, 1, 1.3), ("card", "NOW DEFEND", .5, 1.2), ("early", 1.2, .5, 1.3), ("early", 7.2, .5, 1.3), ("early", 13.1, .5, 1.3),
 ("card", "BUILD", .5, 1.2), ("build", 3.25, .5, 1.2), ("build", 6.75, .5, 1.2), ("build", 10.2, .5, 1.2), ("grow", 2.6, 1, 1.1),
 ("card", "GO BIGGER", .5, 1.2), ("late", 1.5, .5, 1.3), ("late", 7.0, .5, 1.1), ("late", 13.1, .5, 1.2), ("late", 18.6, .5, 1.3), ("move", 1.65, 1, 1.2),
 ("card", "BRING FRIENDS", .5, 1.2), ("team", 2.4, 1, 1.2), ("above", 3.0, 1, 1.3),
 ("card", "FACE THE BIG ONES", .5, 1.2), ("hulk", 2.0, 1, 1.2), ("duel", 7.2, 1, 1.0), ("duel", 12.3, .5, 1.0), ("giants", 5.2, .5, 1.5),
 ("rush", 0, RUSH, .85), ("story", 33.4, END, 1.0)]
PLAY = sum(c[2] for c in CUTS[1:-2])
FULL = {"tense_1": 1.0, "tense_2": 1.0, "drive": 1.0}
MUSIC = [({}, 0, S0, 0, 0), (FULL, 4, 9, 1.0, .1), (dict(FULL, hero=.8), 32, PLAY - 9, .82, .3), ({}, 0, RUSH + END, 0, 0)]
DUCK = []
MUSIC_DB = "-1dB"
SKIP = ()
def skips(take, at): return False
