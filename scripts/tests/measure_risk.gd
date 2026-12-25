extends PlayKit
## Numbers, not verdicts: what the Siren desk calls a volume, and what that volume then really does to the village. The
## thresholds SirenController.RISK_AT come from here.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/measure_risk.tscn -- --test [--only=start,early,mid,late] [--vol=10,60] [--map=ring]
const SPAN := 130.0

func play() -> void:
	if want("start"): await _try(_start, [10, 30, 60, 120], 1, [100, 0, 0, 0, 0], 0)
	if want("early"): await _try(_early, [30, 60, 120, 200], 2, [70, 30, 0, 0, 0], 3000)
	if want("mid"): await _try(_mid, [60, 120, 200, 300], 3, [40, 40, 20, 0, 0], 40000)
	if want("late"): await _try(_late, [200, 400, 550], 5, [30, 30, 20, 10, 10], 300000)

static func put(b: BuildSystem, id: String, x: float, z: float, lv := 1) -> void:
	var at := b.snap(Vector3(x, 0, z), id, 0)
	if b.why_not(id, at, 0) == "": b.place_free(id, at, 0, lv)
## Row k of n across the way they come, d metres in front of the hall. On the round map a ring.
static func spot(k: int, n: int, d: float, wide := 60.0) -> Vector2:
	if Terrain.canyon(): return Vector2(lerpf(-wide * 0.5, wide * 0.5, (k + 0.5) / n), -d)
	return Vector2.from_angle(TAU * k / n) * d
static func line(b: BuildSystem, ids: Array, n: int, d: float, lv: int, wide := 60.0) -> void:
	for k in n: var q := spot(k, n, d, wide); put(b, ids[k % ids.size()], q.x, q.y, lv)

static func _start(_b: BuildSystem) -> void: pass
static func _early(b: BuildSystem) -> void: line(b, ["watchtower", "gatling"], 8, 17.0, 1, 50.0)
static func _mid(b: BuildSystem) -> void:
	line(b, ["gatling", "flamer", "gatling", "tesla"], 14, 21.0, 2); line(b, ["watchtower", "mortar", "frost"], 9, 13.0, 2)
static func _late(b: BuildSystem) -> void:
	BuildSystem.mains = true
	line(b, ["gatling", "flamer", "tesla", "gatling", "frost"], 22, 24.0, 3, 84.0); line(b, ["tesla", "laser", "gatling"], 18, 18.0, 3, 80.0); line(b, ["mortar", "railsniper", "artillery", "laser"], 16, 12.0, 3, 80.0); line(b, ["mortar", "laser", "railsniper"], 14, -14.0, 3, 80.0)

func _try(build: Callable, vols: Array, lv: int, mix: Array, kills: int) -> void:
	if Game.flag("vol"): vols = Array(Game.arg("vol").split(",")).map(func(v: String) -> int: return int(v))
	for v: int in vols:
		await fresh(); rich(); s.level = lv; s.unlocked = lv; s.mix = PackedInt32Array(mix); GameState.kills = kills; GameState._next_ms = 99; p.max_hp = 1e8; p.hp = 1e8
		if kills > 100_000: p.weapons.give("minigun")
		build.call(b); await secs(1.0); var n0 := b.buildings.size(); var k := s.strain(v, s.mix, false); var word: String = SirenController.RISK[s.risk(v, s.mix, false)]
		cmd(&"siren", &"cmd_set_volume", [v]); Game.director.heard = v; Game.director.known = v
		var hurt := 0.0; var inside := 0; var k0 := 0; var guns := b.of_kind("turret").size()
		for t in int(SPAN / 5.0):
			if t == 12: k0 = GameState.kills
			await hunt(5.0)
			hurt += hall().max_hp() - hall().hp; hall().hp = hall().max_hp(); inside = maxi(inside, Game.auto.keeper.inside())
		print("RISK %-6s %3d%%  strain %5.2f %-9s | due %5.1f/s killed %5.1f/s alive %4d | hall lost %5.0f%%, most inside %4d, buildings %d -> %d, guns %d" % [_part, v, k, word, s.due(v, s.mix, false), (GameState.kills - k0) / (SPAN - 60.0), h.alive_count, 100.0 * hurt / hall().max_hp(), inside, n0, b.buildings.size(), guns])
