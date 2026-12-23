"""Builds every category 1 to 4 building. Pass id prefixes after -- to limit the run:
  blender -b --factory-startup -P tools/blender/buildings_a.py -- siren wood_wall"""
import sys, os, importlib; sys.path.insert(0, os.path.dirname(__file__))
from omz import argv
only = argv()
want = lambda i: not only or any(i.startswith(o) for o in only)
for mod in ("core", "siren", "travel", "walls"):
    if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "buildings_a_%s.py" % mod)): importlib.import_module("buildings_a_" + mod).build(want)
