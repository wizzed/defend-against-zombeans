extends "res://scripts/tests/view_ui.gd"
## Pictures of what the HUD says and when: the tips, base and outside, the emergency stop, the hurt frame, the million, a real
## defeat, and the HUD at every size the settings allow. Also reports widgets that touch each other.
##   tools/gd.sh <box> res://scripts/tests/view_words.tscn -- --test --tips --out=C:/.../shots/words [--only=tips,scale] [--sizes=1280x800,3440x1440] [--map=ring] [--pad]
var _bad := 0
func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); out = Game.arg("out"); _records()
	var only := Game.arg("only").split(",", false); var sizes: Array[Vector2i] = []
	for t in (Game.arg("sizes") if Game.arg("sizes") != "" else "1280x800").split(","): sizes.append(Vector2i(int(t.get_slice("x", 0)), int(t.get_slice("x", 1))))
	for sz in sizes:
		get_window().size = sz
		for s: Array in [["guide", _guide], ["tips", _tips], ["outside", _outside], ["stop", _stop], ["hurt", _hurt], ["million", _million], ["fell", _fell], ["scale", _scale]]:
			if not only.is_empty() and not s[0] in only: continue
			if Game.flag("pad"): Pad.use(true)
			await s[1].call(); _clear(); await get_tree().process_frame
	print("OVERLAPS %d" % _bad); get_tree().quit()

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s_%d%s.png" % [out, n, get_window().size.x, Game.arg("tag")]); print("SHOT ", n)
func secs(t: float) -> void: await get_tree().create_timer(t).timeout

## Every tip fits its card: two lines at most. The first steps have their own pictures, see view_first.
func _guide() -> void:
	await _start()
	for pad in [false, true]:
		Pad.use(pad)
		for c: Dictionary in Guide.TIPS:
			for t: String in [c.d, c.get("pad", c.d), c.get("ring", c.d)]:
				var n := UI.rich_lines(t, HudPart.MIN_TEXT, Guide.ROOM).size()
				if n > 2: print("LONG %s (%s): %d lines" % [c.id, "pad" if pad else "keys", n])
			if UI.width(c.t, 30, UI.black) > 356.0: print("WIDE %s" % c.t)
	Pad.use(Game.flag("pad")); hud.guide.off = false; hud.guide._begun = true; hud.guide.step = 4; await secs(1.0); await snap("guide")

func _tips() -> void:
	await _mid(); hud.guide.off = true
	for t: Dictionary in Guide.TIPS: hud.guide.show_tip(t.id); await secs(0.9); await snap("tip_" + String(t.id)); hud.guide._tip = {}

func _outside() -> void:
	await _mid(); hud.guide.off = true; var p := Game.player; var b := Game.build; var at := Vector3(0, 0, b.front() - 22.0 if Terrain.canyon() else -b.front() - 60.0)
	if not Terrain.canyon(): at = Vector3(70, 0, -70)
	p.max_hp = 1e6; p.hp = 1e6; at.y = Game.terrain.height_at(at.x, at.z) + 0.3; p.teleport(at); await secs(2.0); await snap("outside")
	Game.siren.ev_volume(0); Game.siren.ev_relaxed(true); await secs(1.0); await snap("outside_relax")

func _stop() -> void:
	await _mid(); hud.guide.off = true; Game.siren.ev_cut(1); await secs(0.9); await snap("stop")

func _hurt() -> void:
	await _mid(); hud.guide.off = true; var p := Game.player; p.hp = p.max_hp
	p.hurt.emit(18.0, p.global_position + p.global_basis.x * 6.0); p.hurt.emit(30.0, p.global_position + p.global_basis.z * 6.0); await secs(0.12); await snap("hurt")

func _million() -> void:
	await _mid(); hud.guide.off = true; GameState.kills = 1000000; hud.counter.shown = 1000000.0; hud.messages.million(); await secs(1.3); await snap("million")

## The horde does it for real, so the card has something to tell.
func _fell() -> void:
	await _mid(); hud.guide.off = true; Game.siren.cmd_set_volume(100); Game.siren.cmd_set_volume(200)
	for i in 60: Game.horde.spawn(1 if i % 4 else 0, randf_range(-6, 6), -8.0 - randf() * 3.0)
	await secs(1.0); Game.horde.kills_kind = PackedInt64Array([171200, 42100, 90400, 31300, 38600, 11200, 12400, 8100, 5500, 2200]); Game.build.damage(Game.build.town_hall.uid, 1e9); await secs(5.0); print("STORY ", hud.tale.story); await snap("fell")

func _scale() -> void:
	await _mid(); hud.guide.off = true
	for k: float in [0.8, 1.0, 1.25, 1.5]:
		Settings.values["hud_scale"] = k
		for mode in ["fight", "build", "tip", "steps", "steps_build"]:
			hud.guide.off = not mode.begins_with("steps"); hud.guide._begun = true; hud.guide.step = 3 if mode == "steps" else 2; hud.guide._done = 0.0; Economy.bank.usd = 60 if mode == "steps" else 5000
			Game.player.set_build_mode(mode.ends_with("build"))
			if mode == "build": hud.build_bar.select_id("tesla")
			if mode == "tip": hud.guide.show_tip("edge")
			hud.toast("The Dread Towers can see you", UI.RED); await secs(1.2); await snap("scale%d_%s" % [roundi(k * 100), mode]); _touching("%s %.2f %s" % [get_window().size, k, mode])
			hud.guide._tip = {}
	Settings.values["hud_scale"] = 1.0

func _box(c: Control, r: Rect2) -> Rect2: return c.get_global_transform() * r
func _touching(when: String) -> void:
	var u := hud; var r := {"tally": _box(u.counter, Rect2(0, 0, 650, 190)), "status": _box(u.status, Rect2(u.status.size.x - 330, 0, 330, HudStatus.H)), "vitals": _box(u.vitals, Rect2(0, 0, u.vitals.purse().w, 240)), "radar": _box(u.radar, Rect2(4, 4, 312, 312)).merge(_box(u.front, Rect2(Vector2.ZERO, u.front.size)))}
	if u.status.stop_shown(): r.stop = _box(u.status, u.status.side_rect())
	if u.auto.visible: r.jobs = _box(u.auto, Rect2(u.auto.size.x - u.auto.plate_width(), 0, u.auto.plate_width(), u.auto.list_height()))
	if u.inspect.visible: r.inspect = _box(u.inspect, Rect2(Vector2.ZERO, u.inspect.size))
	if u.goal.visible: r.goal = _box(u.goal, Rect2(0, 0, 392, 74))
	if u.steps.visible: r.steps = u.steps.box
	if u.front._chip_s.x > 0.5: r.chip = _box(u.front, Rect2(-90, HudFront.CHIP_Y - 16.0, HudFront.PLATE.x + 90.0, 40))
	if u.guide.visible: r.guide = _box(u.guide, Rect2(0, 0, 460, u.guide._height()))
	if u.hype.visible: r.hype = _box(u.hype, Rect2(0, 0, 392, HudHype.H))
	if u.build_bar._s.x > 0.5: r.tray = _box(u.build_bar, Rect2(114, 200, 996, 246)); r.erase("hotbar")
	else: r.hotbar = _box(u.hotbar, Rect2(20, 20, 620, 220))
	if u.orders.visible: r.orders = _box(u.orders, Rect2(0, u.orders.size.y - u.orders._rows.size() * 52.0, 500, u.orders._rows.size() * 52.0))
	var names := r.keys(); var screen := Rect2(Vector2.ZERO, u.root.size)
	for i in names.size():
		if not screen.grow(6.0).encloses(r[names[i]]): _bad += 1; print("OFF SCREEN %s: %s %s" % [when, names[i], r[names[i]]])
		for j in range(i + 1, names.size()):
			if (r[names[i]] as Rect2).grow(-3.0).intersects((r[names[j]] as Rect2).grow(-3.0)): _bad += 1; print("TOUCH %s: %s %s / %s %s" % [when, names[i], r[names[i]], names[j], r[names[j]]])
