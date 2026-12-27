extends PlayKit
## Somebody plays the game for the first time, on the real screens, with a mouse pointer, a beginner's aim, mistakes and pauses.
## For films with commentary: everything that happens is written with its film time to <out>.json, so the talk can follow the picture.
##   tools/gd.sh blind res://scripts/tests/film_blind.tscn --resolution 1920x1080 --fixed-fps 60 --write-movie C:/.../blind.avi --
##     --test --film --firstrun --steps --tips --intro --moments --talents --achievements --out=C:/.../blind [--dice=1] [--quick]
var film_t := 0.0; var events: Array[Dictionary] = []; var dice := RandomNumberGenerator.new()
var layer: CanvasLayer; var tip: Control; var cur := Vector2(1180, 700); var pointer := true
var _want := Vector2.ZERO; var _look := Vector2.ZERO; var _turn := Vector2.ZERO; var _soft := 1.0; var _free := false
var _seen := {}; var _beat := 0.0; var read := 1.0; var _boon_t := 0.0; var _offer := -1; var _hop := 0.0; var _bot: Bot
const OVERLAY := 118

func say(k: String, d := {}) -> void:
	d["t"] = snappedf(film_t, 0.01); d["e"] = k
	if GameState.phase != GameState.Phase.MENU: d["run"] = snappedf(GameState.run_time, 0.1); d["kills"] = GameState.kills
	events.append(d); print("EV %7.2f %s %s" % [film_t, k, d])
	var f := FileAccess.open(Game.arg("out", "user://blind") + ".json", FileAccess.WRITE); if f: f.store_string(JSON.stringify(events)); f.close()

func play() -> void:
	dice.seed = int(Game.arg("dice", "1")); seed(dice.seed); read = 0.3 if Game.flag("quick") else 1.0
	BossManager.patient = true  # The boss waits for the bell, as it does for everybody.
	process_priority = 50; layer = CanvasLayer.new(); layer.layer = OVERLAY; add_child(layer)
	tip = Control.new(); tip.mouse_filter = Control.MOUSE_FILTER_IGNORE; tip.set_anchors_preset(Control.PRESET_FULL_RECT); tip.draw.connect(_draw_tip); layer.add_child(tip)
	if Game.flag("part2"): main.menu.go("solo"); await pause(0.5); await _second_run()
	else: await _evening()
	say("end"); await pause(0.5)

# ---------------------------------------------------------------- the clock and the hand on the mouse

func _process(dt: float) -> void:
	film_t = Engine.get_process_frames() / 60.0  # The very picture of the film we are at, whatever the clocks of the game do.
	if tip: tip.queue_redraw()
	if is_instance_valid(Game.player) and GameState.active(): _watch(dt)
## Film seconds. Runs on while the world stands still.
func pause(t: float) -> void:
	var end := film_t + t
	while film_t < end: await get_tree().process_frame
func think(t: float) -> void: await pause(t * read * dice.randf_range(0.8, 1.25))
func _draw_tip() -> void:
	if not pointer: return
	var w := tip.get_viewport_rect().size.y / 1080.0; var a := PackedVector2Array()
	for q: Vector2 in [Vector2(0, 0), Vector2(0, 30), Vector2(7, 24), Vector2(12, 36), Vector2(18, 33), Vector2(13, 22), Vector2(22, 22)]: a.append(cur + q * w)
	tip.draw_colored_polygon(a, Color.WHITE); a.append(a[0]); tip.draw_polyline(a, Color("1b1220"), 2.4 * w, true)
func _motion(to: Vector2) -> void:
	var e := InputEventMouseMotion.new(); e.position = to; e.global_position = to; e.relative = to - cur; e.button_mask = MOUSE_BUTTON_MASK_LEFT if _held_b else 0; cur = to
	get_viewport().push_input(e, true)
	if is_instance_valid(Game.player) and Game.player.build_mode: Game.player.set_cursor(to)
var _held_b := false
func point(to: Vector2, t := -1.0) -> void:
	var a := cur; var d := a.distance_to(to); t = t if t > 0.0 else 0.2 + d / 2000.0 + dice.randf() * 0.12
	var bend := (to - a).orthogonal() * dice.randf_range(-0.08, 0.08); var t0 := film_t
	while film_t < t0 + t:
		var u := clampf((film_t - t0) / t, 0.0, 1.0); u = u * u * (3.0 - 2.0 * u); _motion(a.lerp(to, u) + bend * sin(PI * u)); await get_tree().process_frame
	_motion(to); await get_tree().process_frame
func button(down: bool, b := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b; e.position = cur; e.global_position = cur; e.pressed = down; e.factor = 1.0; _held_b = down and b == MOUSE_BUTTON_LEFT
	get_viewport().push_input(e, true)
func tap(b := MOUSE_BUTTON_LEFT) -> void:
	button(true, b); await pause(0.07); button(false, b); await pause(0.05)
static func mid(c: Control, off := Vector2.ZERO) -> Vector2: return c.get_global_transform_with_canvas() * (c.size * 0.5 + off)
func find_button(caption: String, root: Node = null) -> TinButton:
	for x: TinButton in (root if root else get_tree().root).find_children("*", "TinButton", true, false):
		if x.text == caption and x.is_visible_in_tree() and not x.disabled and not x.is_queued_for_deletion(): return x
	return null
func click(caption: String, wait := 0.35) -> bool:
	var x := find_button(caption)
	if x == null: say("missing", {"what": caption}); return false
	await point(mid(x, Vector2(dice.randf_range(-0.2, 0.2) * x.size.x, dice.randf_range(-6, 6)))); await think(wait); say("click", {"what": caption}); await tap(); return true
func hover(caption: String, t := 1.0) -> void:
	var x := find_button(caption); if x: await point(mid(x)); await think(t)

# ---------------------------------------------------------------- eyes and legs

## Where to look. soft: 1 a normal turn, 3 lazy, 0.4 a flick.
func gaze(at: Vector3, soft := 1.0) -> void:
	var to := at - p.eye_pos(); _want = Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length())); _soft = soft
func gaze_to(yaw: float, pitch: float, soft := 1.6) -> void: _want = Vector2(yaw, pitch); _soft = soft
func _physics_process(dt: float) -> void:
	if not is_instance_valid(Game.player) or not GameState.active() or p != Game.player or _free: return
	if p.ui_open or p.picking: return
	# A wrist: quick to start, soft to stop, never quite still.
	var err := Vector2(angle_difference(_look.x, _want.x), _want.y - _look.y); var k := 80.0 / (_soft * _soft); var c := 2.0 * sqrt(k) * 0.9
	_turn += (err * k - _turn * c) * dt; _turn = _turn.limit_length(9.0 / _soft); _look += _turn * dt; _look.y = clampf(_look.y, -1.3, 1.3)
	var t := film_t; var hand := Vector2(sin(t * 1.7) + sin(t * 2.9 + 1.0), sin(t * 2.1 + 2.0) + sin(t * 3.7)) * 0.0028
	p.bot_look(_look.x + hand.x, _look.y + hand.y)
func off_target() -> float: return Vector2(angle_difference(_look.x, _want.x), _want.y - _look.y).length()
func hold_still() -> void: idle()
func begin() -> void:
	grab(); _look = Vector2(p.yaw, p.pitch); _want = _look; _turn = Vector2.ZERO; _seen = {}; pointer = false; _free = false
## Walks there and looks where it goes, or at something else. Jumps now and then, like everybody does.
func stroll(to: Vector3, near := 1.6, most := 16.0, look: Variant = null, run := true) -> bool:
	var end := film_t + most; var stuck := 0.0; var side := 1.0; var bend := 0.0
	while film_t < end and GameState.active() and not p.downed:
		var d := Vector2(to.x - p.global_position.x, to.z - p.global_position.z)
		if d.length() < near: hold_still(); return true
		var sp := Vector2(p.velocity.x, p.velocity.z).length(); stuck = stuck + 1.0 / 60.0 if sp < 1.2 else maxf(0.0, stuck - 1.0 / 30.0)
		if stuck > 0.4 and bend == 0.0: bend = 1.1 * side; side = -side; p.bot_press("jump")
		bend = move_toward(bend, 0.0, 1.0 / 60.0)
		if look is Vector3: gaze(look, 1.4)
		else: gaze_to(atan2(-d.x, -d.y) + bend * 0.5, -0.04, 1.5)
		var dir := d.normalized().rotated(bend); p.bot_move(dir.rotated(p.yaw)); p.bot_hold("sprint", run and d.length() > 7.0 and bend == 0.0)
		_hop -= 1.0 / 60.0
		if _hop <= 0.0: _hop = dice.randf_range(4.0, 11.0); if run and d.length() > 8.0: p.bot_press("jump")
		await get_tree().physics_frame
	hold_still(); return false

## Fights whatever is near for t seconds, or until done() says so. good: 0 a beginner, 1 has got the hang of it.
func fight(t: float, done := Callable(), good := 0.3, home := Vector3.INF) -> void:
	var end := film_t + t; var id := -1; var err := Vector2.ZERO; var pick := 0.0; var side := 1.0; var side_t := 0.0; var trig := 0.0; var rest := 0.0; var clear := true
	while film_t < end and GameState.active():
		if done.is_valid() and done.call(): break
		if p.downed: hold_still(); await get_tree().physics_frame; continue
		var dt := 1.0 / 60.0; pick -= dt; side_t -= dt; rest -= dt
		if home == Vector3.INF: home = p.global_position
		if pick <= 0.0 or not h.alive(id):
			var was := id; pick = dice.randf_range(0.35, 0.8); id = _choose(id); err = Vector2(dice.randfn(0, 1), dice.randfn(0, 1)) * lerpf(0.05, 0.016, good)
			if id != was: rest = maxf(rest, lerpf(0.28, 0.08, good))
			clear = not h.alive(id) or p.ray(p.eye_pos(), h.pos_of(id) + Vector3.UP * 0.6, 3).is_empty()
		if side_t <= 0.0: side_t = dice.randf_range(0.7, 1.9); side = [-1.0, 1.0, 0.0][dice.randi() % 3]
		var go := Vector2.ZERO; var me := p.global_position
		if h.alive(id):
			var at := h.pos_of(id); var to := at - me; var d := Vector2(to.x, to.z).length(); err *= 0.985
			gaze(at + h.vel_of(id) * 0.08 + Vector3.UP * 0.75, lerpf(1.0, 0.62, good)); _want += err
			var gun := p.weapons.current_data(); var on := clear and off_target() < maxf(0.05, 1.1 / maxf(d, 1.0)) and rest <= 0.0 and d < (gun.range if gun else 40.0)
			trig += dt if on else -trig; p.bot_fire(on and (gun == null or gun.rate > 4.0 or fmod(trig, 1.0 / gun.rate + 0.05) < 0.06))
			go = Vector2(side * 0.7, 0.0)
			if d < 5.5: go = Vector2(side * 0.4, 1.0)
			elif d > 26.0: go = Vector2(side * 0.3, -0.7)
		else:
			p.bot_fire(false); var a := Vector2(home.x - me.x, home.z - me.z)
			if Terrain.canyon(): gaze(Vector3(sin(film_t * 0.35) * 26.0, 2.0, b.front() - 26.0), 2.6)
			if a.length() > 5.0: go = a.normalized().rotated(p.yaw) * 0.8
		var drift := Vector2(home.x - me.x, home.z - me.z)
		if drift.length() > 15.0: go = (go + drift.normalized().rotated(p.yaw) * 1.4).limit_length(1.0)
		if _bot and Game.bosses and not Game.bosses.active.is_empty(): go = _bot._mind_paint(Vector2(me.x, me.z), go.rotated(-p.yaw)).rotated(p.yaw)
		p.bot_move(go.limit_length(1.0)); _hop -= dt
		if _hop <= 0.0: _hop = dice.randf_range(3.0, 9.0); p.bot_press("jump")
		await get_tree().physics_frame
	hold_still()
## Something in front of the eyes first, then whatever is close.
func _choose(was: int) -> int:
	var boss: BigEnemy = Game.bosses.active[0] if Game.bosses and not Game.bosses.active.is_empty() and not Game.bosses.active[0].dead else null
	var near := h.find_target(p.global_position, 60.0)
	if boss and (near == HordeManager.NONE or h.pos_of(near).distance_to(p.global_position) > 7.0): return boss.horde_id
	var best := near; var top := -INF; var f := Vector2(-sin(_look.x), -cos(_look.x))
	for i in h.in_radius(p.global_position, 34.0, 60):
		var to := h.pos_of(i) - p.global_position; var d := Vector2(to.x, to.z); var w := f.dot(d.normalized()) * 9.0 - d.length() + (4.0 if i == was else 0.0)
		if w > top: top = w; best = i
	return best

# ---------------------------------------------------------------- things to do with the hands

func on_feet() -> void:
	while p.downed and GameState.active(): await get_tree().process_frame
func press_key(a: String) -> void: p.bot_press(a); await pause(0.12)
## B, a look along the shelf, a click on the card, then the ground. Returns what stands there.
func build(id: String, at: Vector3, browse := 0) -> Building:
	hold_still(); await on_feet(); say("build_open"); await press_key("build_mode"); pointer = true; cur = p.cursor() if p.cursor() != Vector2.ZERO else get_viewport().get_visible_rect().size * 0.5; await pause(0.45)
	var bar: BuildBar = Game.hud.build_bar; var want := bar.cat
	for c: int in bar._lists: if id in bar._lists[c]: want = c
	if browse > 0:
		for c in range(1, 1 + browse): await _shelf(bar, c, 0.85)
	await _shelf(bar, want, 0.5)
	var k: int = bar._lists[want].find(id)
	if browse > 0: for q in mini(3, bar._lists[want].size()): if q != k: await _card(bar, q); await think(0.6)
	await _card(bar, k); await think(0.7 if browse else 0.3); bar.click(cur); Audio.ui(&"ui_click"); pointer = false; await pause(0.25)
	if p.build_id != id: say("wrong_card", {"got": p.build_id, "want": id}); p.select_building(id); p.picked()
	var got: Building = null; var spot := legal(id, at)
	for tries in 4:
		if spot == Vector3.INF or p.downed: break
		if p.overhead: pointer = true; await point(p.camera.unproject_position(spot)); await pause(0.2)  # From above the mouse does it.
		else: await _near(spot); gaze(spot, 1.3); await pause(0.75)
		var before := b._next_uid
		p.bot_press("fire"); await pause(0.25)
		if b._next_uid > before: got = b.buildings.get(before); break
		spot = legal(id, spot + Vector3(dice.randf_range(-3, 3), 0, dice.randf_range(-3, 3)))
	say("built" if got else "not_built", {"id": id, "why": "" if got else b.why_not(id, spot, 0) if spot != Vector3.INF else "no room"})
	return got
func done_building() -> void: p.set_build_mode(false); pointer = false; await pause(0.2)
func _shelf(bar: BuildBar, c: int, t: float) -> void:
	for q: Array in bar._hits: if q[1] == c: await point(bar.get_global_transform_with_canvas() * (q[0] as Rect2).get_center()); break
	bar.click(cur); await think(t)
func _card(bar: BuildBar, k: int) -> void:
	for q: Array in bar._hits: if q[1] == 0 and q[2] == k: await point(bar.get_global_transform_with_canvas() * (q[0] as Rect2).get_center()); break
func legal(id: String, at: Vector3) -> Vector3:
	for r in range(0, 16, 2):
		for k in maxi(1, r * 2):
			var a := TAU * k / maxf(1.0, r * 2.0); var spot := b.snap(at + Vector3(cos(a), 0, sin(a)) * r, id, 0)
			if b.why_not(id, spot, 0) == "": return spot
	return Vector3.INF
func _near(spot: Vector3) -> void:
	var d := Vector2(spot.x - p.global_position.x, spot.z - p.global_position.z)
	if d.length() > 8.0 or d.length() < 3.0: await stroll(spot + Vector3(-d.x, 0, -d.y).normalized() * 5.5 if d.length() > 0.5 else spot + Vector3(0, 0, 5.5), 1.8, 9.0, spot, false)

func console(what: Callable) -> void:
	hold_still(); await on_feet()
	# The Siren only listens inside the base.
	if not b.inside_border(p.global_position): say("too_far"); await stroll(Vector3(0, 0, -7), 2.0, 9.0); await on_feet()
	hold_still(); await press_key("siren_console"); pointer = true; cur = get_viewport().get_visible_rect().size * Vector2(0.52, 0.6); say("console", {"volume": s.volume}); await pause(0.6)
	for again in 3:
		if Game.hud.screen_name == "siren": break
		say("no_console"); pointer = false; p.set_build_mode(false); await fight(3.0, Callable(), 0.4, Vector3(0, 0, -7)); await stroll(Vector3(0, 0, -7), 2.0, 6.0); await on_feet(); await press_key("siren_console"); pointer = true; await pause(0.6)
	if Game.hud.screen_name != "siren": pointer = false; return
	await what.call(); await think(0.4); Game.hud.close_all(); pointer = false; await pause(0.25)
func dial(caption: String, times := 1) -> void:
	if Game.hud.screen_name != "siren": return
	var x := find_button(caption, Game.hud.screen)
	if x == null: return
	await point(mid(x))
	for k in times: await think(0.3); await tap()
	await pause(0.3); await set_dial()
## The dial is only a wish until this is pressed.
func set_dial() -> void:
	var x := find_button("Set it!", Game.hud.screen)
	if x: await point(mid(x), 0.5); await think(0.2); await tap(); await pause(0.4)
	say("dial", {"to": s.volume})
## Straight to a mark on the dial, with a click on the rim.
func quiet_to(v: int) -> void:
	await console(func() -> void:
		var c: SirenConsole = Game.hud.screen
		await point(stage_at(SirenConsole.DIAL + Vector2.from_angle(c._angle(v)) * 235.0), 0.7); await think(0.5); await tap(); await pause(0.3); await set_dial())
func stage_at(q: Vector2) -> Vector2: return cur if Game.hud.screen == null else Game.hud.screen.stage.get_global_transform_with_canvas() * q

func armory(what: Callable) -> void:
	var arms := b.of_kind("armory")
	if arms.is_empty(): return
	await on_feet()
	var a: Building = arms[0]; await stroll(a.global_position, 5.0, 18.0); gaze(a.center(), 1.3); await pause(0.7); await press_key("interact"); await pause(0.4)
	if Game.hud.screen_name != "armory": await stroll(a.global_position, 3.6, 5.0); gaze(a.center()); await pause(0.5); await press_key("interact"); await pause(0.4)
	if Game.hud.screen_name != "armory": say("no_armory"); return
	pointer = true; cur = get_viewport().get_visible_rect().size * 0.5; say("armory", {"usd": Economy.bank.usd}); await what.call(); Game.hud.close_all(); pointer = false; await pause(0.25)
func shopping() -> bool: return Game.hud.screen_name == "armory" and is_instance_valid(Game.hud.screen)
func shelf_card(id: String) -> ArmoryCard:
	if not shopping(): return null
	for c: ArmoryCard in Game.hud.screen._cards: if c.id == id: return c
	return null
func buy(id: String, look: Array = []) -> void:
	for q: String in look: var c := shelf_card(q); if c: await point(mid(c)); await tap(); await think(1.6); say("eyes", {"gun": q, "price": DB.weapon(q).cost})
	var c := shelf_card(id); if c == null: return
	await point(mid(c)); await tap(); await think(1.1)
	if not shopping(): return
	var x: TinButton = Game.hud.screen._buy
	await point(mid(x)); await think(0.4); await tap(); await pause(0.5); say("bought" if id in p.weapons.owned else "not_bought", {"gun": id, "usd": Economy.bank.usd}); await think(0.7)
func affordable() -> String:
	var best := ""; var top := 0
	for w: WeaponData in DB.weapons.values(): if not w.id in p.weapons.owned and Economy.can_afford(w.cost) and int(w.cost.get("usd", 0)) > top: top = w.cost.usd; best = w.id
	return best

## Fans out from a place in front: first a row near the front line, so that they really defend.
var _row := 0
func front_spot() -> Vector3:
	_row += 1; var x: float = [-6.0, 6.0, 0.0, -13.0, 13.0, -20.0, 20.0, -9.0, 9.0][_row % 9]
	return Vector3(x, 0, b.front() + 7.0 + float(_row % 3) * 4.0) if Terrain.canyon() else Vector3(sin(_row * 2.4), 0, cos(_row * 2.4)) * 16.0
func post() -> Vector3: return Vector3(2, 0, b.front() + 9.0) if Terrain.canyon() else Vector3(0, 0, -16)

# ---------------------------------------------------------------- what happened, for the commentary

func _watch(dt: float) -> void:
	if p != Game.player: return
	_beat -= dt
	var o := Game.boons
	if o and not o.offer.is_empty() and not o.votes.has(Net.my_id()) and not p.build_mode and not p.ui_open:
		if _offer != o.offer_n: _offer = o.offer_n; _boon_t = dice.randf_range(3.6, 5.5); say("cards", {"list": o.offer.duplicate()})
		_boon_t -= dt
		if _boon_t <= 0.0: _boon_t = 99.0; var k := dice.randi() % o.offer.size(); say("card", {"id": o.offer[k]}); cmd(&"boons", &"cmd_pick", [o.offer_n, k])
	var hall_ := b.town_hall; var now := {"hp": int(p.hp / 12.0), "down": p.downed, "hall": int(hall_.ratio() * 10.0) if hall_ else 0, "k": GameState.kills / 25 if GameState.kills < 200 else 8 + GameState.kills / 250, "step": Game.hud.guide.id() if not Game.hud.guide.off else "", "boss": Game.bosses.active.size(), "siren": s.volume,
		"wait": GameState.waiting(), "intro": BossIntro.now != null, "banner": Game.hud.messages.get("_head") if "_head" in Game.hud.messages else ""}
	if not _seen.is_empty():
		if now.hp < _seen.hp: say("hurt", {"hp": roundi(p.hp)})
		if now.down != _seen.down: say("down" if now.down else "up")
		if now.hall < _seen.hall: say("hall", {"pct": roundi(100.0 * hall_.ratio()) if hall_ else 0})
		if now.k != _seen.k: say("kills")
		if now.step != _seen.step: say("step", {"id": now.step})
		if now.boss != _seen.boss: say("boss", {"n": now.boss, "who": Game.bosses.active[0].display_name if now.boss > 0 else ""})
		if now.siren != _seen.siren: say("volume", {"to": now.siren})
		if now.wait != _seen.wait and now.wait: say("gate")
		if now.intro != _seen.intro: say("intro" if now.intro else "intro_over")
	if _beat <= 0.0: _beat = 5.0; say("beat", {"alive": h.alive_count, "near": h.in_radius(p.global_position, 14.0, 60).size(), "hp": roundi(p.hp), "hall": roundi(100.0 * hall_.ratio()) if hall_ else 0, "usd": Economy.bank.usd, "gun": p.weapons.current_id(), "vol": s.volume, "towers": b.of_kind("turret").size()})
	_seen = now

# ---------------------------------------------------------------- the evening

func _evening() -> void:
	say("title"); await pause(8.0 * read); await point(Vector2(1010, 560), 1.4); await think(3.0)
	await hover("Co-op", 1.0); await hover("Talents", 1.0); await hover("Records", 0.9); await hover("Settings", 0.7)
	await click("Play solo", 0.8); await pause(0.9); say("menu"); await _browse_menu(); say("start"); await _press_start(); await _first_run()
	await _after_defeat(); await _tree()
	if not Game.flag("part1"): await _second_run()
func _press_start() -> void:
	await click("Crank the Siren", 0.8)
	while Game.player == null or not GameState.active(): await get_tree().process_frame
	begin(); say("run")
func _goal_card(k: int) -> Control:
	var cards: Array[Node] = main.menu.find_children("*", "GoalCard", true, false); return cards[k] if k < cards.size() else null
func _browse_menu() -> void:
	for k in [0, 1, 2, 3]: var c := _goal_card(k); if c: await point(mid(c)); say("goal", {"k": k}); await think([3.4, 2.6, 2.6, 2.4][k])
	var g := _goal_card(0); await point(mid(g)); await tap(); await think(1.2)
	var maps: Array[Node] = main.menu.find_children("*", "MapCard", true, false)
	if maps.size() > 1: await point(mid(maps[1])); say("map", {"k": 1}); await think(2.6); await point(mid(maps[0])); await tap(); say("map", {"k": 0}); await think(1.8)

func _first_run() -> void:
	# What is all this?
	await pause(1.2); var y := p.yaw; gaze_to(y - 0.7, 0.03, 3.0); await pause(1.8); gaze_to(y + 0.8, 0.02, 3.2); await pause(2.4); gaze_to(y + PI * 0.92, 0.28, 2.6); say("tower"); await pause(3.2); gaze_to(y + PI * 0.92, 0.02, 2.0); await pause(1.2)
	await stroll(p.global_position + Vector3(3, 0, -7), 1.5, 5.0, null, false); p.bot_press("jump"); await pause(0.9); p.bot_press("jump"); await pause(0.6)
	for q in 3: p.bot_fire(true); await pause(0.08); p.bot_fire(false); await pause(0.35)
	await pause(1.0)
	await console(func() -> void:
		await point(stage_at(SirenConsole.DIAL + Vector2(-120, -160)), 0.9); await think(2.6); await point(stage_at(Vector2(1080, 500)), 0.9); say("columns"); await think(3.4); await dial("+10"); await think(1.0))
	await stroll(post(), 2.0, 14.0); gaze(Vector3(0, 2, b.front() - 30.0), 2.2)
	await fight(50.0, func() -> bool: return Game.hud.guide.id() != "shoot" and GameState.kills > 5, 0.12, post())
	await build("watchtower", front_spot(), 3); await pause(1.2); await done_building(); gaze(front_spot(), 2.0); await pause(1.4)
	await fight(26.0, func() -> bool: return Economy.bank.usd >= 190, 0.18, post())
	await armory(func() -> void: say("shop"); await think(1.8); await buy(Guide.first_gun().id if Guide.first_gun() else "revolvers", ["pump", "minigun"]))
	await stroll(post(), 2.5, 14.0); await console(func() -> void: await dial("+10", 2))
	await fight(34.0, Callable(), 0.25, post())
	if Economy.bank.usd >= 120: await build("watchtower", front_spot()); await done_building()
	await fight(36.0, Callable(), 0.3, post())
	if affordable() != "": await armory(func() -> void: await buy(affordable()))
	if Economy.can_afford(b.price("watchtower")): await build("watchtower", front_spot()); await done_building()
	await stroll(post(), 2.5, 12.0); await fight(24.0, Callable(), 0.32, post())
	# What happens if you turn it all the way up?
	await console(func() -> void:
		await think(1.2); var x := find_button("MAX", Game.hud.screen); await point(mid(x)); say("max_hover"); await think(3.0); await tap(); say("max", {"to": s.volume}); await think(1.6))
	await fight(200.0, func() -> bool: return b.town_hall == null or b.town_hall.ratio() < 0.93, 0.3, post())
	# All that gold, and the hall is burning.
	for k in 3:
		await fight(7.0, Callable(), 0.3, Vector3(0, 0, -10)); await on_feet()
		if not GameState.active() or b.town_hall == null: break
		var what := "gatling" if Economy.can_afford(b.price("gatling")) and k == 0 else "watchtower"
		if Economy.can_afford(b.price(what)): say("panic", {"id": what, "usd": Economy.bank.usd}); await build(what, Vector3([-7.0, 7.0, 0.0][k], 0, -10)); await done_building()
	var t0 := film_t
	while GameState.active() and film_t < t0 + 200.0: await fight(5.0, Callable(), 0.2, Vector3(0, 0, -9))
func _after_defeat() -> void:
	hold_still(); say("fell", {"at": GameState.run_time})
	while Game.hud == null or Game.hud.screen_name != "defeat":
		if film_t > float(events.back().t) + 60.0: break
		await get_tree().process_frame
	pointer = true; say("defeat"); cur = Vector2(1300, 620); await think(7.0); await hover("Same world", 0.8); await click("Title", 0.6)
	while not (main.menu is MainMenu): await get_tree().process_frame
	await pause(1.6); say("title2")
func _tree() -> void:
	await click("Talents", 0.7); await pause(1.0); var page: TalentPage = main.menu.find_children("*", "TalentPage", true, false)[0]; say("tree", {"seeds": Talents.left(), "all": page.pods.size()}); await think(4.0)
	var v := get_viewport().get_visible_rect().size; await point(v * Vector2(0.33, 0.35), 1.0)
	for k in 7: await tap(MOUSE_BUTTON_WHEEL_UP); await pause(0.06)
	await think(1.6); say("tree_in"); await point(v * Vector2(0.6, 0.4), 0.5); button(true); await point(v * Vector2(0.4, 0.62), 1.2); button(false); await think(1.6)
	for k in 10: await tap(MOUSE_BUTTON_WHEEL_DOWN); await pause(0.06)
	say("tree_out"); await think(1.6)
	for q in 4:
		var best: TalentPage.TalentPod = null; var top := -1e9
		for x in page.pods: if Talents.why_not(x.data.id) == "": var w := dice.randf() - (4.0 if Talents.rank(x.data.id) > 0 else 0.0); if w > top: top = w; best = x
		if best == null and q == 0:
			# Everything costs more than one lost evening earns. Trying is free.
			for x in page.pods: if x.data.id == "green_thumb": best = x
			await point(mid(best)); await pause(0.4); for k in 7: await tap(MOUSE_BUTTON_WHEEL_UP); await pause(0.06)
			await pause(0.4); await point(mid(best), 0.4); await think(2.0); say("too_poor", {"left": Talents.left()}); await tap(); await pause(0.6); await tap(); await think(2.6); break
		if best == null: break
		await point(mid(best)); if page.far(): for k in 6: await tap(MOUSE_BUTTON_WHEEL_UP); await pause(0.06)
		await pause(0.5); await point(mid(best), 0.4); await think(2.4); await tap(); await pause(0.3); say("plant", {"name": best.data.get("name", best.data.id), "text": Talents.text(best.data), "left": Talents.left()}); await think(1.2)
	for k in 10: await tap(MOUSE_BUTTON_WHEEL_DOWN); await pause(0.05)
	await think(2.0); await point(mid(page.back_b)); await think(0.4); await tap(); await pause(1.0)

func _second_run() -> void:
	if main.menu.page != "solo": await click("Play solo", 0.5)
	await pause(0.8); await point(mid(_goal_card(0))); await tap(); await think(0.8)
	await _press_start(); say("run2"); await pause(0.8)
	await console(func() -> void: await dial("+10", 1)); await stroll(post(), 2.0, 14.0)
	await fight(24.0, func() -> bool: return GameState.kills > 9, 0.45, post())
	await build("watchtower", front_spot()); await done_building(); await fight(60.0, func() -> bool: return Economy.bank.usd >= 185, 0.5, post())
	await armory(func() -> void: await buy("revolvers")); await stroll(post(), 2.5, 14.0); await console(func() -> void: await dial("+10", 2)); await fight(18.0, Callable(), 0.55, post())
	await fight(50.0, func() -> bool: return Economy.can_afford(b.price("watchtower")), 0.55, post())
	await build("watchtower", front_spot()); await done_building(); await fight(26.0, Callable(), 0.55, post())
	await fight(20.0, func() -> bool: return Economy.can_afford(b.price("wood_wall")), 0.55, post()); await build("wood_wall", Vector3(0, 0, b.front() + 2.0)); await done_building(); await fight(20.0, Callable(), 0.55, post())
	# The long middle goes by in fast motion: an experienced hand takes over until the first boss may be called.
	say("lapse"); _free = true; hold_still(); _bot = Bot.new(); _bot.set_physics_process(false); add_child(_bot); _bot.skill = 0.62; Engine.time_scale = float(Game.arg("fast", "4")); _bot.set_physics_process(true); var t0 := film_t
	while GameState.active() and GameState.kills < int(Game.arg("until", "9700")) and film_t < t0 + float(Game.arg("lapse", "900")): await get_tree().process_frame
	Engine.time_scale = 1.0; _bot.process_mode = PROCESS_MODE_DISABLED; _bot.set_physics_process(false); hold_still(); _look = Vector2(p.yaw, p.pitch); _want = _look; _turn = Vector2.ZERO; _free = false; say("lapse_over", {"towers": b.of_kind("turret").size(), "gun": p.weapons.current_id()})
	# Quiet first, then the shop, then the big one. That is what the first evening taught.
	await quiet_to(60); await fight(70.0, func() -> bool: return h.alive_count < 260, 0.75, post())
	if affordable() != "": await armory(func() -> void: await buy(affordable()))
	for k in 3:
		var best := ""; var top := 0
		for id: String in ["gatling", "railsniper", "mortar", "tesla", "artillery", "laser"]:
			if DB.buildings.has(id) and Economy.can_afford(b.price(id)) and int(b.price(id).get("usd", 0)) > top and legal(id, Vector3([-8.0, 8.0, 0.0][k], 0, b.front() + 12.0)) != Vector3.INF: top = b.price(id).usd; best = id
		if best != "": await build(best, Vector3([-8.0, 8.0, 0.0][k], 0, b.front() + 12.0)); await done_building()
	await quiet_to(80); await fight(150.0, func() -> bool: return GameState.waiting(), 0.75, post()); await quiet_to(30)
	await fight(45.0, func() -> bool: return h.alive_count < 200, 0.75, post())
	await console(func() -> void:
		await point(stage_at(SirenConsole.RING_AT.get_center()), 0.9); say("ring_hover"); await think(3.4); await tap(); say("ring"))
	var t1 := film_t
	while GameState.active() and film_t < t1 + 6.0: await get_tree().process_frame
	while GameState.active() and film_t < t1 + 170.0 and (not Game.bosses.active.is_empty() or film_t < t1 + 14.0): await fight(3.0, func() -> bool: return Game.bosses.active.is_empty() and film_t > t1 + 14.0, 0.85, post())
	say("boss_over", {"won": Game.bosses.active.is_empty(), "active": GameState.active()})
	if GameState.active(): await fight(10.0, Callable(), 0.6, post())
	hold_still(); gaze_to(0.0, 0.16, 3.5); say("outro"); await pause(26.0 * read)
