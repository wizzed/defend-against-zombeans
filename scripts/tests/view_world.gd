extends Node3D
## Look at the valley.
##   tools/gd.sh <box> res://scripts/tests/view_world.tscn --resolution 1600x900 -- --shot=C:/.../x.png
##     [--cam=village|gate|plaza|meadow|pines|yard|crater|altar|rim|tower|top|horde|sky] [--mood=relax|low|high|boss]
##     [--n=600 zombies] [--calm] [--seed=7] [--set=shadows:1,glow:0] [--fx=gallery|stress|<effect>] [--bare] [--perf]
const CAMS := {  # position, look at, fov. y is above the ground.
	"village": [Vector3(0.6, 2.7, 26.5), Vector3(0.0, 3.6, -3), 70.0],
	"gate": [Vector3(0.5, 1.7, 25), Vector3(0, 3.0, 0), 80.0],
	"plaza": [Vector3(-9, 1.7, 11), Vector3(6, 1.6, -6), 85.0],
	"meadow": [Vector3(-20, 2.2, 34), Vector3(-52, 1.5, 44), 75.0],
	"pines": [Vector3(0, 1.9, -58), Vector3(-6, 3.0, -95), 80.0],
	"yard": [Vector3(112, 2.4, 6), Vector3(140, 1.5, -14), 80.0],
	"crater": [Vector3(-160, 3.0, 6), Vector3(-200, 1.0, -14), 80.0],
	"bridge": [Vector3.ZERO, Vector3.ZERO, 70.0],
	"altar": [Vector3.ZERO, Vector3.ZERO, 70.0],
	"rim": [Vector3(20, 2.5, 196), Vector3(0, 12, 245), 80.0],
	"tower": [Vector3(6, 9.5, -20), Vector3(0, 0, -72), 80.0],
	"top": [Vector3(0, 120, 60), Vector3(0, 0, -10), 70.0],
	"horde": [Vector3(0, 4.2, -24), Vector3(0, 1.0, -60), 80.0],
	"sky": [Vector3(0, 2, 14), Vector3(30, 14, -14), 90.0],
	"far": [Vector3(0, 9, -4), Vector3(0, 1, -46), 75.0],
	"fx": [Vector3(0, 3.4, -28), Vector3(0, 2.2, -48), 75.0],
}
var _cam: Camera3D
var _fx := ""
var _t := 0.0
var _seq := 0
var _perf: Array[float] = []
var _draws := 0
var _prims := 0

func _ready() -> void:
	for kv in Game.arg("set").split(",", false): Settings.values[kv.get_slice(":", 0)] = str_to_var(kv.get_slice(":", 1))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	GameState.reset(int(Game.arg("seed", "7"))); GameState.phase = GameState.Phase.PLAYING
	var t0 := Time.get_ticks_msec()
	add_child(Terrain.new()); print("terrain ms ", Time.get_ticks_msec() - t0)
	var env := EnvironmentController.new(); env.pinned = Game.arg("mood", "relax"); add_child(env)
	add_child(FXManager.new())
	print("props ", Game.terrain.scenery.count, " nodes ", Game.terrain.nodes.size())
	var n := int(Game.arg("n", "0"))
	if n > 0: _horde(n)
	if not Game.flag("bare"): _dress()
	_fx = Game.arg("fx")
	_cam = Camera3D.new(); add_child(_cam); _cam.far = 900.0; _cam.near = 0.05; _cam.current = true
	_aim(Game.arg("cam", "fx" if _fx != "" else "village"))
	print("scene ms ", Time.get_ticks_msec() - t0)
	if Game.flag("tour"): _tour()
	if Game.flag("sheet"): _sheet()

func _aim(cam_name: String) -> void:
	var spec: Array = CAMS[cam_name]; var c := _cam; c.fov = spec[2]
	var a: Vector3 = spec[0]; var b: Vector3 = spec[1]
	if cam_name == "altar":
		b = Game.terrain.nodes[-1].pos; a = b * 0.95 + Vector3(4, 0, 2); a.y = 2.0; b.y = 2.0
	if cam_name == "bridge":
		for p in Game.terrain.scenery._props:
			if p.id == "bridge_ramp": b = p.t.origin; a = p.t * Vector3(13, 5, 19); a.y = 5; b.y = 2.5; break
	if Game.flag("pos"): var f := Game.arg("pos").split_floats(","); a = Vector3(f[0], f[1], f[2]); b = Vector3(f[3], f[4], f[5])
	c.position = a + Vector3.UP * Game.terrain.height_at(a.x, a.z); c.look_at(b + Vector3.UP * Game.terrain.height_at(b.x, b.z))

## --tour=village:relax,horde:high --out=C:/.../sheet.png : several views on one contact sheet, two per row.
func _tour() -> void:
	var stops := Game.arg("tour").split(","); var shots: Array[Image] = []
	for stop in stops:
		_aim(stop.get_slice(":", 0)); Game.env.pinned = stop.get_slice(":", 1) if stop.contains(":") else "relax"
		Game.env.snap()
		await get_tree().create_timer(float(Game.arg("dwell", "1.6"))).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
		print("STOP %s fps=%d draws=%d prims=%dk" % [stop, Engine.get_frames_per_second(), _draws, _prims / 1000])
		img.resize(img.get_width() * 5 / 8, img.get_height() * 5 / 8, Image.INTERPOLATE_LANCZOS); shots.append(img)
	var w := shots[0].get_width(); var h := shots[0].get_height(); var cols := mini(2, shots.size())
	var sheet := Image.create(w * cols, h * ceili(shots.size() / float(cols)), false, Image.FORMAT_RGB8)
	for k in shots.size(): sheet.blit_rect(shots[k], Rect2i(0, 0, w, h), Vector2i((k % cols) * w, (k / cols) * h))
	sheet.save_png(Game.arg("out")); get_tree().quit()

func _horde(n: int) -> void:
	var h := HordeManager.new(); add_child(h)
	var th := FlowField.rect_cells(Vector3.ZERO, Vector2(8, 8), 0)
	h.nav.set_block(th, 1, 5.0); h.nav.set_source("th", th); h.nav.poll(true)
	h.relaxed = Game.flag("calm")
	for k in n:
		var a := -PI * 0.5 + randf_range(-0.75, 0.75); var r := randf_range(38, 105)
		h.spawn([0, 0, 0, 0, 0, 1, 1, 2, 3, 4][randi() % 10], cos(a) * r, sin(a) * r, 0, 1)

## A starter village, so the capsule shot shows the real thing as models arrive.
func _dress() -> void:
	var list := [["town_hall", 0, 0, 0.0], ["siren", 11, -8, 0.0], ["armory", -11, -6, 0.5], ["watchtower", 8, 17, 0.0], ["gatling", -8, 19, PI], ["barracks", -18, 2, PI * 0.5], ["scavenger_hub", 17, 3, -PI * 0.5]]
	for k in 5: list.append(["wood_wall", -10 + k * 4.0, -24, 0.0])
	var only := Game.arg("only")
	for e: Array in list:
		if only != "" and e[0] != only: continue
		var d := DB.building(e[0]); var size := Vector3(d.size.x, d.h, d.size.y)
		var p := Vector3(e[1], 0, e[2])
		if not ModelLib.has_model("buildings/%s_l1" % e[0]): continue
		var m := ModelLib.building(e[0], 1, size); add_child(m); m.position = p; m.rotation.y = e[3]
		Game.terrain.clear_props(FlowField.rect_cells(p, d.size, e[3]))

func _process(dt: float) -> void:
	_t += dt
	if Game.flag("perf") and _t > 2.0: _perf.append(dt * 1000.0)
	_draws = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	_prims = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if _fx != "": _run_fx(dt)

func _exit_tree() -> void:
	if _perf.size() > 10:
		_perf.sort()
		print("PERF frames=%d median=%.2fms p95=%.2fms fps=%d draws=%d prims=%dk" % [_perf.size(), _perf[_perf.size() / 2], _perf[int(_perf.size() * 0.95)], int(1000.0 / _perf[_perf.size() / 2]), _draws, _prims / 1000])

## --sheet=boom_fire,death0,... --out=x.png : one effect per row, frozen at five moments.
func _sheet() -> void:
	await get_tree().create_timer(1.5).timeout
	var names := Game.arg("sheet").split(","); var times: Array[float] = [0.05, 0.13, 0.3, 0.55, 0.9]
	var w := 400; var h := 300; var sheet := Image.create(w * times.size(), h * names.size(), false, Image.FORMAT_RGB8)
	var o := Vector3(0, Game.terrain.height_at(0, -40), -40); var fx := Game.fx
	_cam.fov = 50; _cam.position = o + Vector3(0, 3.2, 11); _cam.look_at(o + Vector3(0, 1.4, 0))
	for r in names.size():
		var n := names[r]; var parts := n.split("_")
		var born := fx.now
		match parts[0]:
			"boom": fx.explosion(o, float(parts[2]) if parts.size() > 2 else 3.0, parts[1])
			"death": fx.zombie_death(int(parts[1]), o + Vector3(0, 0, 4), Vector3(1, 0, 1), int(parts[2]) if parts.size() > 2 else 1)
			"arc": fx.arc(PackedVector3Array([o + Vector3(-5, 5, 0), o + Vector3(-2, 1, 1), o + Vector3(1, 1, 0), o + Vector3(4, 1, 1)]))
			"beam": fx.beam(o + Vector3(-5, 2.5, 5), o + Vector3(6, 1.5, -8), Color(0.35, 0.95, 1.0), 0.28, 0.5)
			"laser": fx.beam(o + Vector3(-5, 2.5, 5), o + Vector3(6, 1.5, -8), Color(1, 0.25, 0.2), 0.14, 0.1)
			"impact": fx.impact(o + Vector3(0, 1.4, 6), Color.GOLD, 6); fx.damage_number(o + Vector3(0, 1.4, 6), 134, true)
			"muzzle": fx.muzzle(o + Vector3(0, 1.4, 7), Vector3(0.8, 0.1, 0.4).normalized(), 1.4); fx.tracer(o + Vector3(0, 1.4, 7), o + Vector3(20, 3, 12))
			"build": fx.build_puff(o, Vector2(4, 4))
			"wave": fx.shockwave(o, 7, Color(1, 0.3, 0.2), 1.0)
			"orbital": fx.orbital(o + Vector3(0, 0, -16), 7.0, 1.6)
			"flare": fx.smoke_flare(o, 5.0)
		for c in times.size():
			var at := times[c] * (2.4 if parts[0] in ["orbital", "flare"] else 1.0)
			while fx.now - born < at:
				if parts[0] == "spray" and Engine.get_process_frames() % 9 == 0: fx.spray(o + Vector3(-4.5, 1.4, 3), Vector3(1, 0.03, -0.25), 9.0, parts[1])
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8); img = img.get_region(Rect2i(200, 0, 1200, 900)); img.resize(w, h, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(c * w, r * h))
		await get_tree().create_timer(0.7).timeout
	sheet.save_png(Game.arg("out")); get_tree().quit()

## gallery loops everything in a row, stress runs the worst case, any other name repeats one effect.
func _run_fx(dt: float) -> void:
	var fx := Game.fx; var o := Vector3(0, Game.terrain.height_at(0, -46), -46)
	if _fx == "stress":
		for k in int(1500 * dt + randf()): fx.zombie_death(randi() % 5, _spot(o, 26), Vector3(0, 0, 3), [1, 1, 1, 5, 25][randi() % 5])
		for k in int(2000 * dt + randf()): fx.tracer(Vector3(randf_range(-9, 9), 3, -26), _spot(o, 24) + Vector3.UP)
		for k in int(200 * dt + randf()): fx.explosion(_spot(o, 28), randf_range(1.5, 5), [&"fire", &"acid", &"frost", &"emp", &"shell", &"holy"][randi() % 6])
		for k in int(900 * dt + randf()): fx.impact(_spot(o, 20) + Vector3.UP, Color.GOLD, 5); fx.damage_number(_spot(o, 20) + Vector3.UP, randf() * 90)
		for k in int(1200 * dt + randf()): fx.spray(Vector3(randi_range(-3, 3) * 4, 1.4, -34), Vector3(0, 0, -1), 9, [&"fire", &"frost", &"acid"][randi() % 3])
		return
	var beat := int(_t * 10.0) > _seq
	if beat: _seq = int(_t * 10.0)
	var one := func(n: String, every: int, phase: int) -> bool: return (_fx == "gallery" or _fx == n) and beat and _seq % every == phase % every
	for k in 5:
		if one.call("death", 9, k * 2): fx.zombie_death(k, o + Vector3(-10 + k * 2.4, 0, 7), Vector3(0, 0, 2), 1)
	var kinds: Array[StringName] = [&"fire", &"shell", &"acid", &"frost", &"emp", &"holy"]
	for k in 6:
		if one.call("boom", 14, k * 2 + 1): fx.explosion(o + Vector3(-15 + k * 6.0, 0, -4), 2.6, kinds[k])
	var spray_kinds: Array[StringName] = [&"fire", &"frost", &"acid"]
	for k in 3:
		if _fx in ["gallery", "spray"]: fx.spray(o + Vector3(5 + k * 3.0, 1.2, 10), Vector3(0.1, 0.02, -1), 8.0, spray_kinds[k])
	if one.call("arc", 4, 0): fx.arc(PackedVector3Array([o + Vector3(-13, 5, 4), o + Vector3(-9, 1, 2), o + Vector3(-6, 1, 4), o + Vector3(-3, 1, 1)]))
	if one.call("beam", 12, 3): fx.beam(o + Vector3(3, 2.2, 14), o + Vector3(-12, 1.5, -12), Color(0.35, 0.95, 1.0), 0.28, 0.5)
	if one.call("tracer", 1, 0): fx.tracer(o + Vector3(1, 1.6, 15), o + Vector3(randf_range(-4, 4), 1, -6)); fx.muzzle(o + Vector3(1, 1.6, 15), Vector3(0, 0, -1), 1.2)
	if one.call("impact", 3, 0): fx.impact(o + Vector3(0.5, 1.2, 8), Color.GOLD, 6); fx.damage_number(o + Vector3(0.5, 1.6, 8), 24 + _seq, _seq % 2 == 0)
	if one.call("build", 16, 4): fx.build_puff(o + Vector3(12, 0, 3), Vector2(4, 4))
	if one.call("wave", 16, 9): fx.shockwave(o, 14, Color(1, 0.3, 0.2), 1.2)
	if one.call("text", 15, 0): fx.text(o + Vector3(-4, 3, 6), "+15 SCR", Color("d8b27a"))
	if one.call("glint", 6, 0): fx.glint(o + Vector3(4, 1, 8), "cor")
	if one.call("flare", 40, 1): fx.smoke_flare(o + Vector3(13, 0, -6), 6)
	if beat and _fx == "orbital" and _seq % 45 == 20: fx.orbital(o + Vector3(0, 0, -14), 9.0, 2.6)

func _spot(o: Vector3, r: float) -> Vector3:
	var p := o + Vector3(randf_range(-r, r), 0, randf_range(-r, r) * 0.6); p.y = Game.terrain.height_at(p.x, p.z)
	return p
