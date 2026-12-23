extends Node3D
## Look at the siren and the bosses in the real world.
## tools/gd.sh <box> res://scripts/tests/view_boss.tscn -- --view=colossus [--act=kneel] [--phase=2] [--dist=60] [--vol=700 --level=6]
##   [--cam=x,y,z --look=x,y,z] [--wave] --shot=C:/.../x.png --shot_at=4 [--shot_every=0.5 --shot_n=6]
var big: BigEnemy

func _v(n: String, d: Vector3) -> Vector3:
	var p := Game.arg(n).split_floats(",")
	return Vector3(p[0], p[1], p[2]) if p.size() == 3 else d

func _ready() -> void:
	GameState.reset(4)
	var w := GameWorld.new(); add_child(w)
	await get_tree().process_frame
	if Game.hud: Game.hud.visible = false
	var cam := Camera3D.new(); add_child(cam); cam.fov = float(Game.arg("fov", "60")); cam.far = 900.0
	var view := Game.arg("view", "siren"); var dist := float(Game.arg("dist", "34"))
	var s := Game.siren
	for l in range(2, int(Game.arg("level", "1")) + 1): s.ev_level(l)
	s.unlocked = 5; s.ev_mix(PackedInt32Array([20, 30, 20, 20, 10]))
	if Game.build: Game.build.town_hall.hp = 1e7
	if view == "siren":
		cam.position = _v("cam", Vector3(-9, 5, 26)); cam.look_at(_v("look", Vector3(8, 11, -8)))
		s.ev_volume(int(Game.arg("vol", "100")))
		if not Game.flag("wave"): Game.director.set_physics_process(false)
		if Game.flag("overload"):
			await get_tree().create_timer(3.0).timeout
			s.overload(); _seq()
	else:
		s.ev_volume(10)
		if not Game.flag("wave"): Game.director.set_physics_process(false)
		if view == "finale":
			GameState._next_ms = 99; GameState.kills = GameState.goal - 1; GameState.add_kills(1)
			await Game.bosses.boss_started
			big = Game.bosses.colossus
			print("VIEW colossus at ", big.global_position, " player looks ", -Game.player.camera.global_basis.z if Game.player and Game.player.camera else Vector3.ZERO)
		elif view == "colossus":
			GameState.set_phase(GameState.Phase.BOSS)
			Game.bosses.ev_spawn("colossus", 1, 0, Vector3(0, 0, -dist), 280000.0, 1.0, 0.0, PI)
			big = Game.bosses.colossus
		else: Game.bosses.spawn_miniboss(view, Vector3(0, 0, -dist)); big = Game.bosses.active[-1]
		var h := big.height
		cam.position = _v("cam", Vector3(maxf(14.0, h * 0.9), maxf(3.0, h * 0.18), -dist + maxf(18.0, h * 1.5))); cam.look_at(_v("look", Vector3(-1, h * 0.42, -dist)))
		for p in range(2, int(Game.arg("phase", "1")) + 1): (big as Colossus).enter_phase(p); big.act_t = big.act_len
		if Game.flag("act"):
			await get_tree().create_timer(float(Game.arg("act_at", "1.5"))).timeout
			var a := StringName(Game.arg("act"))
			if a == &"break": big.break_part("KneeR")
			elif a == &"die": Game.bosses.ev_die(big.uid)
			else: big.do_act(a, big.global_position + big.forward() * (big.radius + 5.0) + big.global_basis.x * 3.0)
			_seq()
	cam.current = true

## --seq=<path without .png>: captures timed from the start of the act, not from launch.
func _seq() -> void:
	if not Game.flag("seq"): return
	for k in int(Game.arg("seq_n", "6")):
		await get_tree().create_timer(float(Game.arg("seq_every", "0.5")), true, false, true).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [Game.arg("seq"), k]); print("SHOT ", k, " fps=", Engine.get_frames_per_second())
	get_tree().quit()

func _process(_dt: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c and Game.flag("follow") and big and is_instance_valid(big): c.look_at(big.global_position + Vector3.UP * big.height * 0.42)
	if c and c.get_parent() != self:
		for x in get_children():
			if x is Camera3D: x.current = true
