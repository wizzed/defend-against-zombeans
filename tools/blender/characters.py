"""Builds every character in the game. blender -b --factory-startup -P tools/blender/characters.py [-- zombies people boss]"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from omz import argv
import char_zombies, char_people, char_boss
if __name__ == "__main__":
    a = argv() or ["zombies", "people", "boss"]
    if "zombies" in a: char_zombies.main()
    if "people" in a: char_people.main()
    if "boss" in a: char_boss.main()
