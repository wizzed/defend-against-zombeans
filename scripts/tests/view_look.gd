extends PlayKit
## The hard cases for the eye, one picture each. Look at them after every change to a shader, a colour or an effect.
##   tools/gd.sh <box> res://scripts/tests/view_look.tscn --resolution 1280x720 -- --test [--map=ring] --out=C:/.../look
##     [--only=sleep,swarm,mixed,danger,crate,woods,line,moment,banner,shadow] [--colorblind] [--flash=0.3] [--moments]
var cam: Camera3D
func shot(n: String) -> void:
	for k in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), n]); print("SHOT ", n, " live=", h.alive_count)
func from(at: Vector3, to: Vector3, fov := 65.0) -> void:
	cam.fov = fov; cam.global_position = at + Vector3.UP * Game.terrain.height_at(at.x, at.z); cam.look_at(to + Vector3.UP * Game.terrain.height_at(to.x, to.z)); cam.make_current()
func crowd(n: int, x: float, z0: float, z1: float, tiers: Array) -> void:
	for k in n: h.spawn(tiers[randi() % tiers.size()], randf_range(-x, x), randf_range(z0, z1))
## The field first, the zombies after: whoever stands close when the Siren stops stays up a while.
func doze() -> void:
	s.ev_volume(0); wake(false); await secs(0.3)
func hud(on: bool) -> void: Game.hud.visible = on

func play() -> void:
	if Game.flag("map"): GameState.map = StringName(Game.arg("map"))
	if Game.flag("colorblind"): Settings.values.colorblind = true
	if Game.flag("flash"): Settings.values.flash = float(Game.arg("flash"))
	await fresh(); rich(); seed(5); cam = Camera3D.new(); cam.far = 900.0; cam.near = 0.05; add_child(cam); Game.hud.guide.skip()
	Game.director.process_mode = PROCESS_MODE_DISABLED; p.max_hp = 1e6; p.hp = 1e6
	var mix := [0, 0, 0, 0, 0, 1, 1, 2, 2, 3, 4]
	if want("sleep"):
		# The Siren is off, a player is out there: some have noticed, most have not.
		h.clear(); hud(false); await doze(); crowd(2200, 42.0, -150.0, -52.0, mix); p.teleport(ground(0, -44)); await secs(1.5)
		p.teleport(ground(0, -58)); await secs(0.35); from(Vector3(0, 6, -36), Vector3(0, 0, -86)); await shot("sleep_wake")
		await secs(1.6); from(Vector3(0, 6, -20), Vector3(0, 0, -86)); await shot("sleep_far"); p.teleport(ground(0, -20)); await secs(2.0)
		from(Vector3(6, 2.2, -46), Vector3(0, 1, -62)); await shot("sleep_near")
	if want("swarm"):
		h.clear(); hud(true); wake(); p.teleport(ground(4, -100)); crowd(500, 16.0, -125.0, -84.0, [0, 0, 0, 1, 1, 2, 3]); await secs(3.5); p.camera.make_current(); p.bot_look(0.0, -0.1); await secs(0.3); await shot("swarm")
	if want("mixed"):
		# Ours in the middle of theirs.
		h.clear(); hud(false); wake(); p.teleport(ground(0, 20))
		var post := b.place_free("barracks", b.snap(Vector3(-16, 0, -14), "barracks", 0), 0, 3)
		await secs(8.0)
		for k in 60: still(3, randf_range(-14, 14), randf_range(-46, -34))
		await secs(0.6); Game.units.process_mode = PROCESS_MODE_DISABLED
		for u: Node3D in Game.units._men: if is_instance_valid(u): u.global_position = ground(randf_range(-8, 8), randf_range(-42, -36))
		await secs(0.2); from(Vector3(0, 5, -20), Vector3(0, 1, -40)); await shot("mixed"); Game.units.process_mode = PROCESS_MODE_INHERIT; print("mixed ", post)
	if want("danger"):
		h.clear(); hud(false); await doze()
		if Terrain.canyon():
			for z: float in [-34.0, -70.0, -105.0, -135.0]: p.teleport(ground(0, z)); await secs(0.6); from(Vector3(3, 2.2, z), Vector3(0, 0, z - 30.0), 75.0); await shot("danger_%d" % int(-z))
			from(Vector3(0, 70, 0), Vector3(0, 0, -90)); await shot("danger_top")
		else:
			for r: float in [34.0, 70.0, 110.0]: from(Vector3(r, 2.2, 6), Vector3(r + 30.0, 0, 0), 75.0); await shot("danger_%d" % int(r))
			from(Vector3(0, 150, 60), Vector3(0, 0, -30)); await shot("danger_top")
	if want("crate"):
		h.clear(); hud(true); var c: Building = b.of_kind("ammo")[0]; b.ev_upgraded(c.uid, 3, 1)
		var way := Vector3(-17.5, 0, 6.0).normalized(); var at := Vector3(c.position.x, 0, c.position.z); hud(false)
		p.teleport(ground(at.x + 4.0, at.z)); await secs(3.0); from(at + way * 12.5 + Vector3.UP * 1.7, at + way * 21.0, 75.0); await shot("crate_out")
		p.teleport(ground(at.x - way.z * 19.0, at.z + way.x * 19.0)); await secs(0.5); from(at + way * 12.5 + Vector3.UP * 1.7, at + way * 21.0, 75.0); await shot("crate_in")
	if want("woods"):
		h.clear(); hud(false); wake(); Game.siren.ev_volume(500); Game.env.pinned = "high"; Game.env.snap()
		var out := Vector3(1, 0, 0.35).normalized() if not Terrain.canyon() else Vector3.FORWARD
		for k in 1400:
			var q := out.rotated(Vector3.UP, randf_range(-0.6, 0.6)) * randf_range(44, 120); h.spawn(mix[randi() % mix.size()], q.x, q.z)
		await secs(0.8); from(out * 30.0 + Vector3.UP * 1.8, out * 80.0 + Vector3.UP); await shot("woods_high"); from(out * 26.0 + Vector3.UP * 7.0, out * 80.0); await shot("woods_wall")
		Game.env.pinned = "boss"; Game.env.snap(); await secs(0.3); await shot("woods_boss"); Game.env.pinned = ""
	if want("line"):
		h.clear(); hud(false); await doze()
		p.teleport(ground(0, 20))
		for t in 5: h.spawn(t, -6.0 + t * 3.0, -58.0)
		await secs(0.8); from(Vector3(0, 2.6, -47), Vector3(0, 1.5, -58), 50.0); await shot("line_sleep"); wake(); await secs(0.25); await shot("line_up")
	if Game.flag("moments") and want("moment"):
		# The staged moments: the giant stands up, then the hall falls. Pictures while the bars are in.
		h.clear(); hud(true); wake(); p.teleport(ground(0, 4)); p.camera.make_current(); GameState.kills = GameState.goal; Game.bosses._raise_colossus()
		for k in 4: await secs(0.22); await shot("giant_%d" % k); print("MOMENT giant on=", Moment.now != null, " away=", p.away, " scale=", Engine.time_scale)
		await secs(2.5); print("MOMENT over on=", Moment.now != null, " away=", p.away, " scale=", Engine.time_scale, " mine=", get_viewport().get_camera_3d() == p.camera); await shot("giant_after")
		b.ev_defeat()
		for k in 4: await secs(0.3); await shot("fall_%d" % k); print("MOMENT fall on=", Moment.now != null, " scale=", Engine.time_scale)
	if want("banner"):
		# The village colour, two of the four, on a street that has grown up.
		h.clear(); hud(false); b.ev_upgraded(b.town_hall.uid, 4, 1); await secs(6.0)
		for k: int in [0, 3]: Settings.set_v("banner", k); await secs(0.3); from(Vector3(1.5, 2.4, -4.5), Vector3(0, 2.6, -20), 70.0); await shot("banner_%d" % k)
		Settings.set_v("banner", 0)
	if want("shadow"):
		# The three steps: how clean an edge is up close, and whether the village has shadows from the far end of the overhead camera.
		h.clear(); hud(false); wake(); seed(9)
		for q: int in [1, 2, 3]:
			Settings.set_v("shadows", q); await secs(0.4); from(Vector3(-11, 9, -20), Vector3(1, 0, -7), 40.0); await shot("shadow_near_%d" % q)
			from(Vector3(0, 80, 125), Vector3(0, 0, -14), 26.0); await shot("shadow_top_%d" % q)
		# What it costs with a full crowd. In turns, so another program on this PC disturbs both alike.
		var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true); var ms := {}
		crowd(7000, 42.0, -165.0, -46.0, mix); from(Vector3(0, 14, -30), Vector3(0, 0, -110), 65.0)
		for q: int in [1, 2, 3, 2, 3, 1, 3, 2, 1]:
			Settings.set_v("shadows", q); await secs(0.5)
			for k in 60: await get_tree().process_frame; ms.get_or_add(q, []).append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		for q: int in ms: ms[q].sort(); print("LOOK shadows=%d gpu median=%.2f ms p90=%.2f ms live=%d" % [q, ms[q][ms[q].size() / 2], ms[q][int(ms[q].size() * 0.9)], h.alive_count])
