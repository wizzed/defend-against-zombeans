"""Buildings of categories 5 to 8.
  blender -b --factory-startup -P tools/blender/buildings_b.py -- [ids...] [--nosheet] [--yaw=25]
No ids builds everything. Contact sheets land in shots/bld_b_<name>.png.
"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from buildings_b_kit import *
import buildings_b_turrets as turrets
ALL = dict(turrets.ALL)
for _m in ("buildings_b_camps", "buildings_b_keeper", "buildings_b_mega"):
    if os.path.exists(os.path.join(os.path.dirname(__file__), _m + ".py")): ALL.update(__import__(_m).ALL)

# name: ids, columns, cell size
SHEETS = {
    "turrets1": (["watchtower"], 3, 6.0), "turrets2": (["gatling", "flamer"], 3, 4.6), "turrets3": (["frost", "tesla"], 3, 6.6),
    "turrets4": (["mortar", "artillery"], 3, 7.6), "turrets5": (["railsniper", "laser"], 6, 5.6),
    "camps1": (["barracks", "breach_squad"], 3, 7.0), "camps2": (["rocket_bay", "medic_tent"], 3, 7.4),
    "auto1": (["scavenger_hub", "repair_bay"], 3, 5.6), "auto2": (["overclock", "magnet_pylon"], 3, 8.2), "auto3": (["auto_upgrader", "rally_flag"], 2, 6.0), "auto4": (["siren_keeper"], 1, 6.4),
    "mega1": (["mega_grinder"], 3, 9.5), "mega2": (["aegis"], 3, 5.6), "mega3": (["orbital_beacon"], 3, 11.0),
}

if __name__ == "__main__":
    a = argv(); ids = [x for x in a if not x.startswith("--")] or list(ALL)
    yaw = next((float(x[6:]) for x in a if x.startswith("--yaw=")), 25.0)
    pitch = next((float(x[8:]) for x in a if x.startswith("--pitch=")), 18.0)
    tag = next((x[6:] for x in a if x.startswith("--tag=")), "")
    for i in ids:
        fn, n = ALL[i]
        for l in range(1, n + 1): reset(); fn(l); export("buildings/%s_l%d" % (i, l))
    if "--nosheet" not in a:
        for s, (group, cols, cell) in SHEETS.items():
            if not any(g in ids for g in group): continue
            g = ["buildings/%s_l%d" % (i, l) for i in group if i in ALL for l in range(1, ALL[i][1] + 1)]
            look(g, os.path.join(ROOT, "shots", "bld_b_%s%s.png" % (s, tag)), cols=cols, cell=cell, yaw=yaw, pitch=pitch)
