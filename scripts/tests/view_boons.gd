extends Node
## Pictures of the boon cards, their badge, the vote, all icons, and the screens that show what was taken.
##   tools/gd.sh <box> --resolution 1920x1080 res://scripts/tests/view_boons.tscn -- --test --boons=on --out=C:/.../shots/boons/v [--only=row,badge,...] [--map=ring] [--pad]
var hud: HUD
func _ready() -> void:
	if Game.flag("pad"): Pad.use(true)
	if Game.arg("map") != "": GameState.map = StringName(Game.arg("map"))
	var only := Game.arg("only").split(",", false)
	for m: Array in [["stats", _stats], ["stats_one", _stats.bind(1)], ["stats_badge", _stats_badge], ["row", _row], ["badge", _badge], ["build", _build], ["hold", _hold], ["vote", _vote], ["late", _late], ["risky", _risky], ["level", _level], ["outside", _outside], ["icons", _icons], ["pause", _pause], ["summary", _summary], ["defeat", _defeat]]:
		if only.size() > 0 and not m[0] in only: continue
		GameState.reset(4); var w := GameWorld.new(); add_child(w); hud = Game.hud; await get_tree().physics_frame
		hud.guide.off = true; await secs(0.4); hud.messages._queue.clear(); hud.messages._banner = {}
		Game.player.virtual_input = true; Game.player.teleport(Vector3(2, 0.5, -20)); Game.player.bot_look(0.0, 0.0); Economy.bank = {"usd": 18_480}
		GameState.kills = 7600; hud.counter.shown = 7600; GameState._next_ms = 99; hud.messages._next = 99; Game.boons.next = 11; if Game.flag("zoom"): Settings.values["hud_scale"] = float(Game.arg("zoom"))
		for k in 60: Game.horde.spawn(k % 2, randf_range(-24, 24), -32.0 - randf_range(0, 30))
		await m[1].call()
		for sz in Game.arg("sizes", "1920x1080,1280x800").split(","):
			get_window().size = Vector2i(int(sz.get_slice("x", 0)), int(sz.get_slice("x", 1)))
			for k in 8: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [Game.arg("out"), m[0], sz]); print("SHOT ", m[0], " ", sz)
		Input.action_release("boons"); get_tree().paused = false; Net.online = false; Net.roster.erase(77); w.free(); await get_tree().process_frame
	get_tree().quit()
func secs(t: float) -> void: await get_tree().create_timer(t, true).timeout
func _offer(n := 2) -> void: Game.boons.ev_offer(n, Game.boons._cards(n), false)
func _row() -> void: _offer(); await secs(1.2)
## The last hand: grade III.
func _late() -> void: GameState.kills = 700_000; hud.counter.shown = 700_000; _offer(10); await secs(1.2)
## The longest sentences there are.
func _risky() -> void: Game.boons.ev_offer(10, ["glass_cannon", "overclocked", "big_game"], false); await secs(1.2)
## The moment the crew goes up a level, with a card on the next one.
func _level() -> void: GameState.kills = 9_600; await secs(0.6); GameState.kills = 12_300; await secs(0.45)
## Hurt and outside: the line about going home, and the cards over it.
func _outside() -> void: Game.player.teleport(Vector3(0, 0.5, -90)); Game.player.hp = 30.0; Game.player._regen_wait = 99.0; _offer(3); await secs(1.4)
## The picks every bean has at a level: six small cards. n: how many are taken already.
func _stats(n := 0) -> void:
	Game.boons.next = 99; Game.boons.offer.clear(); Game.boons.level = 9; Game.boons.set_physics_process(false); Game.player.stats = ["dmg", "hp", "speed", "dmg", "rate", "regen", "hp", "dmg"] + ["rate"].slice(0, n); Game.boons._sum(); Game.boons.leveled.emit(9, 4.0); await secs(1.2)
func _stats_badge() -> void: await _stats(); await secs(9.2)
func _badge() -> void: _offer(); await secs(10.5)
func _build() -> void: Game.player.set_build_mode(true); _offer(); await secs(1.2)
## Key held: the cards are up although somebody builds.
func _hold() -> void: await _build(); Input.action_press("boons"); await secs(0.8); Input.action_press("boons")
func _vote() -> void:
	Net.online = true; Net.roster[1] = Net._me(1); Net.roster[1].in_run = true; Net.roster[77] = {"name": "Friend", "color": 1, "ready": true, "slot": 2, "in_run": true}
	_offer(6); await secs(0.8); Game.boons.ev_votes({77: 2}); await secs(1.0)
func _take(n: int) -> void:
	for k in n: Game.boons.grades.append(Boons.grade_of(k)); Game.boons.taken.append(String(Boons.all[k * 4 + 1].id)); Game.boons.times.append(k * 60.0)
func _pause() -> void: _take(11); hud.open_pause(); await secs(0.8)
func _summary() -> void: _take(11); GameState.run_time = 3012; hud._open(SummaryScreen.new(), "summary"); await secs(2.5)
func _defeat() -> void: _take(5); hud._open(DefeatScreen.new(), "defeat"); await secs(1.5)
## Every boon as a card icon with its name, for the eye.
func _icons() -> void:
	var c := Control.new(); hud.root.add_child(c); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.draw.connect(func() -> void:
		var ci := c.get_canvas_item(); c.draw_rect(Rect2(0, 0, 4000, 4000), UI.PLUM_3)
		for i in Boons.all.size():
			var at := Vector2(100 + i % 10 * 186, 100 + i / 10 * 200); BoonScreen.pin_at(ci, Boons.all[i].id, at, 120.0); UI.text(ci, at + Vector2(0, 84), Boons.all[i].name, 22, UI.CREAM, 1, UI.black))
	await secs(0.3)
