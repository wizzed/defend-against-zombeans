extends Node
## Read-only game data. Everything tunable lives in data/*.json.
var weapons: Dictionary[String, WeaponData] = {}
var buildings: Dictionary[String, BuildingData] = {}
var tiers: Array[ZombieTierData] = []
var variants: Array = []
var gadgets: Dictionary[String, Dictionary] = {}
var gear := {}
var siren := {}
var coop_hp: Array = [1.0]
var lucky_pays := 5.0
var coop_boss_hp: Array = [1.0]
const CATEGORIES := ["", "Core", "Siren", "Expansion", "Walls", "Turrets", "Barracks", "Automation", "Super"]

func _enter_tree() -> void:
	var g = _load("weapons"); WeaponData.shared = g.upgrade
	for d in g.guns: weapons[d.id] = WeaponData.from_dict(d)
	for d in _load("buildings"): buildings[d.id] = BuildingData.from_dict(d)
	var z = _load("zombies")
	for d in z.tiers: tiers.append(ZombieTierData.from_dict(d))
	lucky_pays = float(z.lucky_pays); variants = z.variants; coop_hp = z.coop_hp; coop_boss_hp = z.coop_boss_hp
	for d in _load("gadgets"): gadgets[d.id] = d
	gear = _load("gear"); siren = _load("siren")

func _load(n: String):
	var t := FileAccess.get_file_as_string("res://data/%s.json" % n)
	var r = JSON.parse_string(t)
	assert(r != null, "Bad JSON: data/%s.json" % n)
	return r

func weapon(id: String) -> WeaponData: return weapons.get(id)
func building(id: String) -> BuildingData: return buildings.get(id)
func gear_item(slot: String, level: int) -> Dictionary:
	return gear[slot][level - 1] if level >= 1 and level <= gear[slot].size() else {}
