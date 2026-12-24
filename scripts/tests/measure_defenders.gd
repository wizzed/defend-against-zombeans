extends Node3D
## Numbers, not verdicts: wasted overkill and scavenger income. Loads in older copies of the game too, to compare.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/measure_defenders.tscn -- [--map=ring] [--seed=5]
const DT := 1.0 / 60.0
var h: HordeManager; var ts: TurretSystem; var um: UnitManager; var bs: BuildSystem; var ring := false; var rng := RandomNumberGenerator.new()

func _ready() -> void:
	var sd := int(Game.arg("seed", "5")); seed(sd); rng.seed = sd; ring = str(GameState.get("map")) == "ring"
	GameState.reset(sd); GameState.phase = GameState.Phase.PLAYING; Economy.reset()
	BuildSystem.mains = true; add_child(Terrain.new()); h = HordeManager.new(); add_child(h); bs = BuildSystem.new(); add_child(bs); bs.setup(); ts = TurretSystem.new(); add_child(ts); um = UnitManager.new(); add_child(um)
	for n in [h, ts, um]: n.set_physics_process(false)
	_waste(); _income(); get_tree().quit()

func _wipe() -> void:
	h.clear()
	for uid in bs.buildings.keys(): if not bs.buildings[uid].data.preplaced: bs.ev_removed(uid, false)
func _feed(n: int) -> void:
	while h.alive_count < n:
		var t: int = [0, 0, 0, 0, 1, 1, 2, 3][rng.randi() % 8]
		if ring: var a := rng.randf() * TAU; h.spawn(t, sin(a) * rng.randf_range(70, 90), cos(a) * rng.randf_range(70, 90))
		else: h.spawn(t, rng.randf_range(-40, 40), rng.randf_range(-100, -75))

func _waste() -> void:
	h.relaxed = false
	for group: Array in [["watchtower"], ["gatling"], ["railsniper"], ["tesla"], ["mortar"], ["artillery"], ["laser"], ["watchtower", "gatling", "tesla", "mortar", "artillery", "railsniper"]]:
		_wipe(); rng.seed = 9; seed(9)
		for k in 18:
			var at := Vector3(-34 + (k % 9) * 8.5, 0, -22 + (k / 9) * 7)
			if ring: at = Vector3(sin(k * TAU / 18), 0, cos(k * TAU / 18)) * (17.0 + 7.0 * (k & 1))
			bs.place_free(group[k % group.size()], at, 0, 2)
		h.nav.poll(true); h.nav.poll(true); var dealt := 0.0; var wasted := 0.0; var kills := 0
		for k in 2400:
			if k % 30 == 0: _feed(260)
			for x: Building in bs.buildings.values(): x.hp = 1e9
			var live := h.live.duplicate(); var hp := h.hp.duplicate(); ts._physics_process(DT)
			if k > 300:
				for i in h.live.size():
					if live[i] == 0 or h.hp[i] == hp[i]: continue
					dealt += hp[i] - maxf(h.hp[i], 0.0)
					if h.live[i] == 0: wasted += maxf(-h.hp[i], 0.0); kills += 1
			if k & 1: h.tick()
		print("WASTE %-12s %4.1f%%  (%d kills, %.0f dealt, %.0f wasted)" % [group[0] if group.size() == 1 else "mixed", 100.0 * wasted / maxf(dealt + wasted, 1.0), kills, dealt, wasted])

## Eight drones over a battlefield: what comes home in two minutes, and how many drones it takes.
func _income() -> void:
	_wipe(); rng.seed = 9; seed(9); var loot := LootManager.new(); add_child(loot); loot.set_process(false)
	for k in 12: bs.place_free("gatling", Vector3(-30 + k * 5.5, 0, -24) if not ring else Vector3(sin(k * TAU / 12), 0, cos(k * TAU / 12)) * 20, 0, 3)
	for k in 2: bs.place_free("scavenger_hub", Vector3(-16 + k * 32, 0, 14), 0, 3)
	for calm: bool in [false, true]:
		h.clear(); h.relaxed = calm; var d0 := um.fleet.delivered; var usd: int = Economy.bank.usd; var made := 0
		for k in 7200:
			for x: Building in bs.buildings.values(): x.hp = 1e9
			if k % 30 == 0 and not calm: _feed(260)
			if k % 20 == 0:
				var a := rng.randf() * TAU; var r := rng.randf_range(35, 80); loot.drop(Vector3(sin(a) * r, 0, cos(a) * r) if ring else Vector3(rng.randf_range(-40, 40), 0, -r), "usd", 10); made += 10
			ts._physics_process(DT); um._physics_process(DT); loot._process(DT)
			if k & 1: h.tick()
		print("INCOME %s: %d drops delivered, $%d of $%d dropped, in 120 s" % ["calm" if calm else "under attack", um.fleet.delivered - d0, Economy.bank.usd - usd, made])
