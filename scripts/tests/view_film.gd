extends Node
## Stages a stretch of play for the movie writer, with a smooth-handed scripted player.
##   tools/gd.sh film res://scripts/tests/view_film.tscn --resolution 1280x720 --fixed-fps 30 --write-movie C:/.../late.avi -- --act=early|late [--secs=45]
## Everything on screen is the real game: only the base, the bank and the opening volume are set up.
var FACE := -PI * 0.5  # Compass angle the player guards.
var late := false
var _t := 0.0; var _yaw := 0.0; var _pitch := 0.0; var _target := -1; var _held := 0.0
var _post := Vector3.ZERO; var _guns: Array = []; var _gun := -1

func _ready() -> void:
	late = Game.arg("act", "early") == "late"
	GameState.reset(int(Game.arg("seed", "4")))
	add_child(GameWorld.new())
	await get_tree().physics_frame
	var road := int(Game.arg("road", "0"))  # Late acts hold an open road: 0 east, 1 west, 2 south, 3 north.
	if late: var q: Vector3 = Game.terrain.road_point(road, 84.0); FACE = atan2(q.z, q.x)
	var b := Game.build; Economy.bank = {"usd": 60_000_000, "scr": 9000, "cor": 9000, "hrt": 900}
	var kinds := ["gatling", "tesla", "flamer", "mortar", "frost", "watchtower", "gatling", "tesla", "artillery", "railsniper", "laser", "gatling"] if late else ["watchtower", "gatling", "watchtower"]
	if late:
		for q in [[1, 0], [-1, 0], [0, 1], [0, -1]]: b.place_free("citadel", Vector3(q[0] * 44, 0, q[1] * 44), 0, 3)
	for r: float in ([22.0, 34.0, 48.0, 58.0] if late else [20.0]):
		var n := int(TAU * r / (9.0 if late else 14.0))
		for k in n:
			var a := TAU * k / n; var id: String = kinds[(k * 5 + int(r)) % kinds.size()]; var p := Vector3(cos(a) * r, 0, sin(a) * r)
			if absf(angle_difference(a, FACE)) < (0.42 if late else 0.6) and (r > 40.0 or not late): continue
			if b.why_not(id, b.snap(p, id, 0), 0) == "": b.place_free(id, b.snap(p, id, 0), 0, 3 if late else 1)
	var ring := 66.0 if late else 25.0; var parts := 48 if late else 18
	for k in parts:
		var a := TAU * k / parts
		if absf(angle_difference(a, FACE)) < (0.35 if late else 0.45): continue
		var id := "steel_wall" if late else "wood_wall"
		b.place_free(id, b.snap(Vector3(cos(a) * ring, 0, sin(a) * ring), id, 0), posmod(int(round(-a / (TAU / 8.0))) + 2, 8), 3 if late else 1)
	var s := Game.siren
	if late:
		s.unlocked = 5; s.mix = PackedInt32Array([50, 30, 10, 10, 0])
		for k in 5: s.cmd_upgrade()
	else: s.cmd_upgrade(); s.unlocked = 2; s.mix = PackedInt32Array([70, 30, 0, 0, 0])
	var vol := int(Game.arg("vol", "700" if late else "160"))
	s.cmd_set_volume(vol); Game.director.heard = float(vol)
	var pl := Game.player; _guns = ["minigun", "plasmasmgs", "railgun"] if late else ["pump", "carbine"]
	pl.global_position = b.of_kind("armory")[0].global_position + Vector3(5, 0.5, 0)  # Shops only sell up close.
	Game.hud.guide.skip()
	for id: String in _guns: pl.weapons.call("buy", id)
	for slot: String in ["vest", "gloves", "boots"]:
		if late: for k in 3: pl.call("buy_gear", slot)
	Economy.bank = {"usd": 184_350, "scr": 640, "cor": 311, "hrt": 27} if late else {"usd": 385, "scr": 14, "cor": 0, "hrt": 0}
	_post = Vector3(cos(FACE), 0, sin(FACE)) * (73.0 if late else 19.0)
	if late: _post = Game.terrain.road_point(road, 70.0); _post.y = 0.0
	pl.global_position = _post + Vector3.UP * (Game.terrain.height_at(_post.x, _post.z) + 0.3)
	_yaw = atan2(-cos(FACE), -sin(FACE)); pl.virtual_input = true
	_t = 0.001

func _physics_process(dt: float) -> void:
	if _t <= 0.0 or not is_instance_valid(Game.player): return
	_t += dt; _held += dt
	var end := float(Game.arg("secs", "45"))
	if _t > end: get_tree().quit(); return
	var p := Game.player; var h := Game.horde
	var g := int(_t / (end / _guns.size())) % _guns.size()
	if g != _gun: _gun = g; p.weapons.call("equip", DB.weapon(_guns[g]).slot, _guns[g])
	var eye := p.camera.global_position
	if not h.alive(_target) or _held > 1.6: _target = h.find_target(p.global_position, 60.0); _held = 0.0
	var want_y := atan2(-cos(FACE), -sin(FACE)) + sin(_t * 0.5) * 0.35; var want_p := 0.0; var on := false
	if h.alive(_target):
		var to := h.pos_of(_target) + h.vel_of(_target) * 0.05 + Vector3.UP * 0.2 - eye
		want_y = atan2(-to.x, -to.z); want_p = atan2(to.y, Vector2(to.x, to.z).length())
		on = absf(angle_difference(_yaw, want_y)) < 0.12
	var k := 1.0 - exp(-7.0 * dt)
	_yaw = lerp_angle(_yaw, want_y, k); _pitch = lerpf(_pitch, want_p, k)
	p.bot_look(_yaw, _pitch); p.bot_fire(on)
	# Strafe around the post, back off from whatever gets close.
	var side := Vector3(-sin(FACE), 0, cos(FACE)); var go := _post + side * sin(_t * 0.7) * 4.0 - p.global_position
	var near := h.find_target(p.global_position, 4.5)
	if h.alive(near): go = (p.global_position - h.pos_of(near)) * 2.0
	p.bot_move(Vector2(go.x, go.z).limit_length(1.0).rotated(_yaw))
