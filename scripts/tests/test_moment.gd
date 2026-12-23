extends PlayKit
## The big moments give the player back: by themselves, by any key, and the emergency stop works in the middle of one.
##   Needs a window: tools/gd.sh <box> res://scripts/tests/test_moment.tscn -- --test --moments [--map=ring]
func tap(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = down; Input.parse_input_event(e); await get_tree().process_frame
func real(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func back(what: String) -> void:
	check(Moment.now == null and not p.away and p.process_mode != Node.PROCESS_MODE_DISABLED and is_equal_approx(Engine.time_scale, 1.0) and get_viewport().get_camera_3d() == p.camera, "%s: the player is back, at normal speed" % what)
func begin() -> void:
	p.teleport(ground(0, 6)); await real(0.6); Moment.play("village"); await real(0.4)
	check(Moment.now != null and p.away and Engine.time_scale < 1.0, "the moment runs, in slow motion")

func play() -> void:
	await fresh(); Game.hud.guide.off = true; p.virtual_input = false; await real(1.0)
	await begin(); p.hp = p.max_hp; p.take_damage(30.0); check(p.hp == p.max_hp, "nobody can hurt you meanwhile"); await real(2.2); back("left alone")
	await begin(); await tap(KEY_G); await real(0.2); back("any key")
	await real(1.2); s.ev_volume(60); await steps(4); check(s.volume == 60, "Siren on")
	await begin(); await tap(KEY_X); await real(0.3); check(s.volume == 0, "the emergency stop works at once (dial at %d)" % s.volume); back("emergency stop")
