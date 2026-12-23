extends "res://scripts/tests/view_real.gd"
## Trailer footage from a real late village (see view_real.gd for --start). No music in the sound: it is laid under in the edit.
##   --cut=canyon | ring | dawn | boss | minis | top (the drone straight above, the hero in the picture) [--kinds=hulk]
var cam: Camera3D; var _done := {}; var _big: BigEnemy
const PLANS := {
	"canyon": [[9.0, 17.0, "fly"], [17.0, 23.0, "low"], [23.0, 47.0, "eyes"], [47.0, 54.0, "back"]],
	"ring": [[9.0, 18.0, "orbit"], [18.0, 36.0, "eyes"]],
	"dawn": [[5.0, 13.0, "sun"], [13.0, 30.0, "beam"]],
	"boss": [[6.0, 16.0, "eyes"], [16.0, 24.0, "side"], [24.0, 38.0, "eyes"], [38.0, 46.0, "foot"]],
	"minis": [[0.0, 60.0, "eyes"]],
	"top": [[0.0, 3.0, "eyes"], [3.0, 60.0, "drone"]]}

func _once(at: float, id: String) -> bool:
	if _t < at or _done.has(id): return false
	_done[id] = true; return true

func _physics_process(dt: float) -> void:
	super(dt)
	if not _set: return
	var cut := Game.arg("cut", "canyon"); var bs := Game.bosses
	if _once(0.0, "init"):
		cam = Camera3D.new(); cam.far = 900.0; add_child(cam); Game.player.max_hp = 1e8; Game.player.hp = 1e8; BossIntro._last = -999999; GameState._gated = false; GameState._next_ms = 99; Game.hud.messages.visible = false
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	if cut == "top" and _once(0.1, "hero"): var body := FilmHero.new(); body.loud = 0.22; Game.world.add_child(body)
	if cut == "boss":
		if _once(6.5, "ring"): BossIntro._last = -999999; bs.start_finale()
		for g: BigEnemy in bs.active: if g.final_boss: _big = g
		if _big and not is_instance_valid(BossIntro.now) and _t > 9.0 and _once(9.0, "near"): _big.global_position = _foot(4.0, Game.build.front() - 40.0)
		if _big:
			if _once(17.5, "a"): _big.do_act(&"slam", Vector3(0, 0, Game.build.front() - 26.0))
			if _once(24.5, "p2"): (_big as Colossus).enter_phase(2)
			if _once(29.0, "b"): _big.do_act(&"shock", _big.global_position)
			if _once(38.5, "c"): _big.do_act(&"barrage", _post)
	if cut == "minis":
		var k := 0
		for kind: String in Game.arg("kinds", "dreadnought,broodmother").split(","):
			if _once(4.0 + k * 7.0, kind):
				for g: BigEnemy in bs.active.duplicate(): bs.ev_leave(g.uid)
				BossIntro._last = -999999; bs.spawn_miniboss(kind, _foot(3.0, Game.build.front() - 40.0))
			k += 1
	_film()

func _foot(x: float, z: float) -> Vector3: return Vector3(x, Game.terrain.height_at(x, z), z)
func _over(x: float, y: float, z: float) -> Vector3: return Vector3(x, Game.terrain.height_at(x, z) + y, z)

func _film() -> void:
	if is_instance_valid(BossIntro.now): return
	for s: Array in PLANS[Game.arg("cut", "canyon")]:
		if _t < s[0] or _t >= s[1]: continue
		var u: float = (_t - s[0]) / (s[1] - s[0]); var e := u * u * (3.0 - 2.0 * u); var eyes: bool = s[2] == "eyes"
		var on: Camera3D = Game.player.camera if eyes else cam
		if not on.current: on.make_current()
		Game.hud.visible = eyes
		if eyes: return
		var f := Game.build.front() if Terrain.canyon() else -60.0; var from := Vector3.ZERO; var to := Vector3.ZERO; cam.fov = 55.0
		match s[2]:
			"fly": from = _over(lerpf(3, 0, e), lerpf(30, 15, e), lerpf(-150, f - 30, e)); to = _over(0, 2.0, lerpf(-96, f + 14, e))
			"low": from = _over(lerpf(-20, 14, u), 2.6, f - 4.0); to = _over(lerpf(-8, 6, u), 2.0, f - 40.0); cam.fov = 62.0
			"drone":
				# Straight down, rising from the hero until town and horde share the picture.
				e = clampf((_t - 3.0) / (float(Game.arg("secs", "17")) - 4.0), 0.0, 1.0); e = e * e * (3.0 - 2.0 * e); var y := 12.0 * pow(float(Game.arg("top", "120")) / 12.0, e)
				to = Game.player.global_position.lerp(_foot(0.0, f - 26.0) if Terrain.canyon() else Vector3.ZERO, e); cam.fov = 50.0; cam.look_at_from_position(to + Vector3(0, y, 0.02), to, Vector3.FORWARD.rotated(Vector3.UP, (1.0 - e) * 0.5)); return
			"back": from = _over(lerpf(-24, 24, e), lerpf(16, 24, e), 26.0); to = _over(0, 3.0, f - 40.0)
			"orbit": var a := lerpf(-0.4, 0.6, u); from = _over(sin(a) * lerpf(100, 72, e), lerpf(46, 26, e), cos(a) * lerpf(100, 72, e)); to = Vector3(0, 2, 0)
			"sun", "beam":
				var d := Game.dawn.b.position; var out := Game.build.outward(d); var a := lerpf(-0.7, 0.5, u) if s[2] == "sun" else lerpf(PI - 0.7, PI - 0.25, u)
				var o := out.rotated(Vector3.UP, a) * (34.0 if s[2] == "sun" else 40.0); from = _over(d.x + o.x, 9.0 if s[2] == "sun" else 20.0, d.z + o.z); to = d + Vector3.UP * (10.0 if s[2] == "sun" else 6.0) + (Vector3.ZERO if s[2] == "sun" else out * 30.0)
			"side": if _big: from = _over(-38, 7.0, f - 8.0); to = _big.global_position.lerp(_foot(0, f), 0.35) + Vector3.UP * _big.height * 0.38; cam.fov = 66.0
			"foot": if _big: from = _over(lerpf(12, 4, u), 3.0, f - 7.0); to = _big.global_position + Vector3.UP * _big.height * 0.45; cam.fov = 78.0
		if from != to: cam.look_at_from_position(from, to)
		return
