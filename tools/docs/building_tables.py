"""Writes the tables in docs/BUILDINGS.md from data/buildings.json, so the prose can never disagree with the game.
   python tools/docs/building_tables.py          rewrite the tables
   python tools/docs/building_tables.py --check  exit 1 when they are out of date
A table sits between <!-- table:<name> --> and <!-- /table -->. Names: a category number, or siren."""
import json, math, re, sys, pathlib
ROOT = pathlib.Path(__file__).resolve().parents[2]
DATA = json.loads((ROOT / "data/buildings.json").read_text(encoding="utf8"))
SIREN = json.loads((ROOT / "data/siren.json").read_text(encoding="utf8"))
DOC = ROOT / "docs/BUILDINGS.md"
AIMS = {"nearest": "the nearest", "strongest": "the toughest", "densest": "the thickest crowd"}
UP = {"usd": [1.4, 2.6], "hrt": [1, 1]}  # BuildingData.UP_USD, UP_MATS

def num(v): return f"{v:,.0f}" if float(v).is_integer() else f"{v:g}"
def lv(v, f="{}"):
    if not isinstance(v, list): v = [v]
    if len(set(v)) == 1: v = v[:1]
    return " / ".join(f.format(num(x)) for x in v)
def pct(v): return lv([round(x * 100) for x in (v if isinstance(v, list) else [v])], "{}%")
def cost(c):
    if not c: return "free"
    out = [f"${num(c['usd'])}"] if "usd" in c else []
    return " + ".join(out + [f"{c[k]} {k.upper()}" for k in ("scr", "cor", "hrt") if c.get(k)])
def ups(b):
    if "up" in b: return "<br>".join(cost(c) for c in b["up"])
    n = len(b["hp"]) - 1
    if n == 0 or not b["cost"]: return "none"
    return "<br>".join(cost({k: math.ceil(v * UP.get(k, [1, 1.5])[i]) for k, v in b["cost"].items()}) for i in range(n))
def hits(t):
    if "cap" in t: return "up to " + lv(t["cap"]) + (", " + lv(t["aoe"], "{} m") + " circle" if "aoe" in t else ", cone")
    if "chain" in t: return "jumps to " + lv(t["chain"])
    return lv(t.get("pierce", 1)) + " in a row"
def table(head, rows): return "\n".join(["| " + " | ".join(head) + " |", "|" + " --- |" * len(head)] + ["| " + " | ".join(r) + " |" for r in rows])

def category(n):
    bs = [b for b in DATA if b["cat"] == n]
    size = lambda b: "{} x {} m".format(*b["size"])
    if n == 5:
        return table(["Building", "Cost", "Upgrades", "Damage a second, each", "Hits", "Aims at", "Range", "Extra", "HP"],
            [[f"**{b['name']}**", cost(b["cost"]), ups(b), lv(b["turret"]["dps"]), hits(b["turret"]), AIMS[b["turret"]["mode"]],
              (f"{num(b['turret']['min_range'])} to {lv(b['turret']['range'])} m" if "min_range" in b["turret"] else lv(b["turret"]["range"], "{} m")),
              ", ".join(x for x in ["slows " + pct(b["turret"]["slow"]) if "slow" in b["turret"] else "", "ignores " + pct(b["turret"]["armor_ignore"]) + " of armor" if "armor_ignore" in b["turret"] else "",
                "burns for " + lv(b["turret"]["burn"]) if "burn" in b["turret"] else "", "up to " + lv(b["turret"]["ramp"], "{}x") + " when hot" if "ramp" in b["turret"] else ""] if x) or "-",
              lv(b["hp"])] for b in bs])
    if n == 4:
        def does(b):
            out = []
            if any(b.get("dps", [0])): out.append(lv(b["dps"]) + f" damage a second, {num(b['size'][0] * b['size'][1])} bodies at once")
            if "slows" in b: out.append("slows " + pct(b["slows"]))
            if "outside" in b: out.append(f"up to {b['outside']} m outside the base")
            if "wear" in b: out.append(f"{num(b['wear'])} HP gone per kill")
            return "; ".join(out + [b["desc"]])
        return table(["Building", "Size", "Height", "Cost", "Upgrades", "HP", "What it does"],
            [[f"**{b['name']}**", size(b), lv(b.get("heights", b["h"]), "{} m"), cost(b["cost"]), ups(b), lv(b["hp"]), does(b)] for b in bs])
    return table(["Building", "Size", "Cost", "Upgrades", "HP", "What it does"], [[f"**{b['name']}**", size(b), cost(b["cost"]), ups(b), lv(b["hp"]), b["desc"]] for b in bs])

def siren():
    out = []
    for i, l in enumerate(SIREN["levels"]): out.append([str(i + 1), num(l.get("cap", l.get("volume", 0))), cost(l["cost"])])
    return table(["Level", "Loudest dial", "Cost"], out)

def main():
    raw = DOC.read_bytes().decode("utf8"); crlf = "\r\n" in raw; old = raw.replace("\r\n", "\n")
    new = re.sub(r"<!-- table:(\w+) -->\n.*?<!-- /table -->", lambda m: f"<!-- table:{m[1]} -->\n{siren() if m[1] == 'siren' else category(int(m[1]))}\n<!-- /table -->", old, flags=re.S)
    if "--check" in sys.argv: sys.exit(0 if new == old else "docs/BUILDINGS.md is out of date: run tools/docs/building_tables.py")
    DOC.write_bytes((new.replace("\n", "\r\n") if crlf else new).encode("utf8")); print("written")
main()
