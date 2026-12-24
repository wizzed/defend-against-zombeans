extends Node3D
## Numbers, not verdicts: what every gun and trap kills in front of a wall, and what a saved base kills with a full crowd
## outside. Loads in older copies of the game too, to compare. Nothing here breaks, so only firepower counts.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/measure_towers.tscn -- --each [--only=gatling,laser]
##   ... -- --base=C:/.../snapAcanyon1_25.snap [--fury=2.5] [--map=ring] [--alive=1500]
const DT := 1.0 / 60.0
const EARLY: Array[int] = [0]
const LATE: Array[int] = [0, 0, 0, 1, 1, 1, 2, 2, 3, 4]
var h: HordeManager; var ts: TurretSystem; var um: UnitManager; var bs: BuildSystem; var ring := false
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	ring = str(GameState.get("map")) == "ring"
	GameState.reset(5); GameState.phase = GameState.Phase.PLAYING; Economy.reset(); GameState.goal = 100000000; GameState._next_ms = 99
	BuildSystem.mains = true; add_child(Terrain.new()); h = HordeManager.new(); add_child(h); bs = BuildSystem.new(); add_child(bs); bs.setup(); ts = TurretSystem.new(); add_child(ts); um = UnitManager.new(); add_child(um)
	for n in [h, ts, um]: n.set_physics_process(false)
	h.relaxed = false
	if Game.flag("each"): _each()
	if Game.flag("base"): for f in Game.arg("base").split(","): _base(f)
	get_tree().quit()

func _wipe() -> void:
	h.clear(); seed(9); rng.seed = 9
	for uid in bs.buildings.keys(): if not bs.buildings[uid].data.preplaced: bs.ev_removed(uid, false)

func _feed(n: int, mix: Array[int], z0: float, z1: float) -> void:
	while h.alive_count < n and h.capacity_left() > 0:
		var t: int = mix[rng.randi() % mix.size()]
		if ring:
			var a := rng.randf() * TAU; var r := 40.0
			while bs.border_distance(Vector3(sin(a) * r, 0, cos(a) * r)) < 55.0: r += 6.0
			r += rng.randf() * 20.0; h.spawn(t, sin(a) * r, cos(a) * r)
		else: h.spawn(t, rng.randf_range(-42, 42), rng.randf_range(z0, z1))
		_born += DB.tiers[t].hp * (h._map_hp if t > 0 else 1.0)

## Health put into the field so far, and what of it still walks: the difference is what the guns took away.
var _born := 0.0
func _standing() -> float:
	var v := 0.0
	for l in h.lists: for i in l: if h.live[i] == 1: v += maxf(h.hp[i], 0.0)
	return v

func _kills() -> int:
	var n := 0
	for k in h.kills_by: n += k
	return n

func _run(sec: float, n: int, mix: Array[int], z0: float, z1: float) -> int:
	var was := _kills()
	for k in roundi(sec / DT):
		if k % 15 == 0:
			_feed(n, mix, z0, z1)
			for x: Building in bs.buildings.values(): x.hp = 1e9
			for m in um._men: m.hp = m.max_hp
		ts._physics_process(DT); um._physics_process(DT)
		if k & 1: h.tick()
	return _kills() - was

func _each() -> void:
	var only: PackedStringArray = Game.arg("only", "").split(",", false)
	for id: String in ["watchtower", "gatling", "flamer", "frost", "railsniper", "tesla", "mortar", "artillery", "laser", "citadel", "spikes", "tar_pit", "grinder", "mega_grinder"]:
		if not only.is_empty() and not id in only: continue
		var d := DB.building(id); var line := "EACH %-12s" % id
		for mix: Array[int] in [EARLY, LATE]:
			for lvl in [1, 2, 3]:
				_wipe()
				for k in 23: bs.place_free("wood_wall", Vector3(-44 + k * 4, 0, -29))
				var z: float = {"flamer": -25.0, "mortar": 0.0, "artillery": 6.0, "spikes": -32.0, "tar_pit": -32.0, "grinder": -31.0, "mega_grinder": -33.0}.get(id, -22.0)
				var put: Array[Building] = []
				for k in 3: put.append(bs.place_free(id, Vector3(-16 + k * 16, 0, z), 0, lvl))
				h.nav.poll(true); h.nav.poll(true)
				_run(14.0, 500, mix, -95.0, -70.0); var was := _born - _standing()
				var n := _run(16.0, 500, mix, -95.0, -70.0)
				line += "  %6.1f" % (n / 48.0 if mix == EARLY else (_born - _standing() - was) / 48.0)
			line += "   |"
		print(line, "  each: kills/s L1 L2 L3 against Shamblers | health/s taken from the late mix")

func _base(path: String) -> void:
	_wipe()
	var f := FileAccess.open(path, FileAccess.READ); var s: Dictionary = f.get_var()
	bs.net_apply(s.build); h.nav.poll(true); h.nav.poll(true)
	var fury := float(Game.arg("fury", "1")); h.fury = fury; ts.audit = true; ts.tally = {}
	var top := bs.front() if not ring else 0.0
	var z1 := maxf(top - 45.0, -140.0); var z0 := maxf(top - 80.0, -151.0); var n := int(Game.arg("alive", "1500"))
	_run(20.0, n, LATE, z0, z1); ts.tally = {}; h.kills_by.fill(0)
	var got := _run(40.0, n, LATE, z0, z1) / 40.0
	var have := {}; var by := {}
	for b: Building in bs.buildings.values(): if b.data.kind in ["turret", "wall", "hazard"]: have[b.data.id] = have.get(b.data.id, 0) + 1
	for k in ts.tally: by[k] = snappedf(ts.tally[k].kills / 40.0, 0.1)
	print("BASE %s fury %.1f: %.1f kills/s, by source %s\n     guns %s\n     have %s, turrets %.2f ms" % [path.get_file(), fury, got, h.kills_by, by, have, ts.ms])
