class_name HUD extends CanvasLayer
## In-run interface. Owns every widget and every screen, and decides who has the mouse.
signal screen_changed(name: String)
var root: Control
var counter: HudCounter; var status: HudStatus; var vitals: HudVitals; var hotbar: HudHotbar; var radar: Radar
var reticle: Reticle; var messages: HudMessages; var team: HudTeam; var guide: Guide; var build_bar: BuildBar; var inspect: InspectCard; var scores: HudScores; var badge: HudBadge; var front: HudFront; var goal: HudGoal; var auto: HudAuto; var hype: HudHype
var background: Background; var idle: IdleCam
var screen: UiScreen
var screen_name := ""
var _board: Control
var _end_t := -1.0
var _skip_t := 0.0

func _enter_tree() -> void: Game.hud = self
func _exit_tree() -> void:
	if Game.hud == self: Game.hud = null
	get_tree().paused = false

func _ready() -> void:
	layer = 10; process_mode = Node.PROCESS_MODE_ALWAYS
	background = Background.new(); add_child(background)
	get_viewport().msaa_2d = Viewport.MSAA_4X
	root = Control.new(); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.theme = UI.theme(); add_child(root); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board = Control.new(); _board.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_board); _board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reticle = Reticle.new(); _board.add_child(reticle)
	radar = Radar.new().pin(1, 1, Vector2(-330, -330), Vector2(320, 320)); _board.add_child(radar)
	counter = HudCounter.new().pin(0, 0, Vector2(28, 26), Vector2(640, 190)); _board.add_child(counter)
	status = HudStatus.new().pin(1, 0, Vector2(-428, 26), Vector2(400, 170)); _board.add_child(status)
	front = HudFront.new().pin(1, 0, Vector2(-218, 206), Vector2(190, 294)); _board.add_child(front)
	front.breach.connect(_on_breach); front.hall_hit.connect(func() -> void: _on_breach([] as Array[int])); front.moved.connect(_on_moved)
	vitals = HudVitals.new().pin(0, 1, Vector2(26, -262), Vector2(490, 240)); _board.add_child(vitals)
	hotbar = HudHotbar.new().pin(0.5, 1, Vector2(-330, -254), Vector2(660, 240)); _board.add_child(hotbar)
	build_bar = BuildBar.new().pin(0.5, 1, Vector2(-560, -460), Vector2(1120, 446)); _board.add_child(build_bar)
	_board.add_child(BuildOrders.new().pin(0, 1, Vector2(26, -478), Vector2(500, 208)))
	team = HudTeam.new().pin(0, 0, Vector2(28, 376), Vector2(300, 260)); _board.add_child(team)
	guide = Guide.new().pin(0, 0, Vector2(30, 236), Vector2(470, 140)); _board.add_child(guide)
	goal = HudGoal.new().pin(0, 0, Vector2(30, 222), Vector2(400, 80)); _board.add_child(goal)
	_board.add_child(HudDawn.new().pin(0, 0, Vector2(30, 306), Vector2(400, 60)))
	hype = HudHype.new().pin(0, 0, Vector2(30, 372), Vector2(400, 76)); _board.add_child(hype)
	auto = HudAuto.new().pin(1, 0, Vector2(-468, 206), Vector2(240, 312)); _board.add_child(auto)
	inspect = InspectCard.new().pin(1, 0.5, Vector2(-422, -12), Vector2(392, 240)); _board.add_child(inspect)
	scores = HudScores.new().pin(0.5, 0.5, Vector2(-520, -300), Vector2(1040, 600)); _board.add_child(scores)
	badge = HudBadge.new(); badge.pin(0.0, 1.0, Vector2(0, -440), Vector2(680, 130)); badge.z_index = 20; root.add_child(badge)
	messages = HudMessages.new(); _board.add_child(messages)
	idle = IdleCam.new(); add_child(idle)
	GameState.phase_changed.connect(_on_phase)
	_listen.call_deferred()
	Net.peer_ready.connect(_on_peer_ready); Net.peers_changed.connect(_on_peers)
	if Net.has_signal("chat"): Net.chat.connect(func(peer: int, t: String) -> void: toast(t if peer == 0 else "%s: %s" % [Net.name_of(peer), t]))
	if not RunSave.loading: messages.banner.call_deferred("CALL THEM IN", "Kill %s zombies" % UI.commas(GameState.goal), UI.GOLD, "horn")
	if Game.automated() and not Game.flag("bot"): return
	_mouse()

## Boss and Siren news. Deferred: the world builds those systems around us.
func _listen() -> void:
	if Game.siren: Game.siren.overloading.connect(func() -> void: banner("OVERLOAD", "Get away from the Siren", UI.RED, "horn", -1, &""))
	if Game.bosses == null: return
	Game.bosses.boss_phase.connect(func(p: int) -> void:
		if p == 2: banner("ARMOR OFF", "Shoot the heart", UI.GOLD, "heart")
		elif p == 3: banner("ENRAGED", "Shoot the eyes and the crown", UI.RED, "horns"))
	Game.bosses.part_broken.connect(func(n: String) -> void: toast("%s smashed" % n.trim_suffix("L").trim_suffix("R").capitalize(), UI.GOLD))
	Game.bosses.miniboss_defeated.connect(func(b: BigEnemy) -> void: banner(b.display_name.to_upper(), "Flattened", UI.GOLD, "skull", -1, &""))

# ---------------------------------------------------------------- API used by the other systems

func toast(text: String, color := Color.WHITE) -> void: if messages: messages.toast(text, color)
func hitmarker(kill := false, head := false) -> void: if reticle: reticle.hit(kill, head)
## Prompt near the crosshair, "" to clear. Plain text naming a key ("E  Armory") or [action] tokens.
func prompt(text: String) -> void:
	if reticle == null: return
	if text != "" and not text.contains("["):
		for a in ["interact", "ping"]:
			var k := Settings.key_text(a)
			if k == "": continue
			if text.begins_with(k + " "): text = "[%s] " % a + text.substr(k.length()).strip_edges()
			text = text.replace("Hold %s " % k, "Hold [%s] " % a)
	reticle.prompt_text = text
## pri: 1 trivia, 2 news, 4-5 the front line, 8 the endgame's big event, 9+ the finale (cuts in). -1 looks the headline up.
## sound: &"" when the moment already has its own.
func banner(head: String, sub := "", color := UI.GOLD, glyph := "", pri := -1, sound := &"milestone") -> void: if messages: messages.banner(head, sub, color, glyph, pri, sound)
## The run did not start here (late join, loaded save): what is already done is not news.
func catch_up() -> void:
	messages.catch_up(); front.settle(); auto.catch_up()

## The world only waits for a host who is alone. The menu itself may stay open.
func _on_peers() -> void:
	if Net.player_count() > 1: get_tree().paused = false

func _on_peer_ready(peer: int) -> void:
	if peer == Net.my_id(): catch_up()

func _on_breach(sides: Array[int]) -> void:
	if GameState.phase == GameState.Phase.BOSS: return
	messages.callout(sides); Audio.play(&"breach", -5.0)
## Ground won or lost: the biggest regular news there is.
func _on_moved(won: bool, side: int) -> void:
	if GameState.phase == GameState.Phase.BOSS: return
	var z := HudFront.zone(front.line); var lost := &"breach"
	if not won: messages.hush() # One alarm at a time, and this is the bigger one.
	if side >= 0:
		var n := HudFront.RING_SIDES[side].to_lower()
		if won: banner("MORE GROUND", "The %s side is ours" % n, UI.GOLD, "flag")
		else: banner("GROUND LOST", "The %s side fell back" % n, UI.RED, "flag", -1, lost)
	elif not won: banner("GROUND LOST", "Back to the %s" % z, UI.RED, "flag", -1, lost)
	elif front.line <= Terrain.FRONT_MAX + 1.0: banner("THE CANYON IS OURS", "Hold it here", UI.GOLD, "flag")
	else: banner("PUSHED FORWARD", "The %s %s ours" % [z, "are" if z == "pines" else "is"], UI.GOLD, "flag")

func open_siren() -> void:
	guide.note("siren"); _open(SirenConsole.new(), "siren")
func open_armory() -> void: _open(ArmoryScreen.new(), "armory")
func open_travel(from: Building) -> void: var t := TravelScreen.new(); t.from = from; _open(t, "travel")
func open_pause() -> void: _open(PauseMenu.new(), "pause")
func open_build() -> void: build_bar.opened()
func close_build() -> void: pass
func close_all() -> void:
	if screen and is_instance_valid(screen): screen.close()
func any_open() -> bool: return screen != null

func _open(s: UiScreen, n: String) -> void:
	if screen: screen.closed.disconnect(_closed); screen.queue_free(); screen = null
	screen = s; screen_name = n
	s.closed.connect(_closed)
	root.add_child(s); s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); Audio.ui(&"ui_open")
	if Game.player: Game.player.ui_open = true
	# Only solo can stop the world, and only from the pause menu.
	get_tree().paused = n == "pause" and Net.player_count() <= 1 and GameState.active()
	_mouse(); screen_changed.emit(n)

func _closed() -> void:
	screen = null; screen_name = ""; get_tree().paused = false
	if Game.player: Game.player.ui_open = false; Game.player.swallow()
	_mouse(); screen_changed.emit("")

func _mouse() -> void:
	if Game.automated(): return
	var free := any_open() or not GameState.active() or (Game.player != null and Game.player.overhead)
	Input.mouse_mode = Pad.free_cursor() if free else Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- input and flow

func _input(e: InputEvent) -> void:
	if any_open() or not GameState.active() or Game.player == null: return
	if Game.player.build_mode and build_bar.handle(e): get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_H and not guide.off: guide.skip()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and not any_open() and GameState.active():
		get_viewport().set_input_as_handled()
		# On a pad B backs out of building, so Start can always mean pause.
		if Game.player and Game.player.build_mode and not e is InputEventJoypadButton: Game.player.set_build_mode(false)
		else: open_pause()

func _notification(what: int) -> void:
	# Alt-tabbing out of a solo run should not cost the Town Hall. A village that runs itself is safe, see Background.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and not Game.blind() and GameState.active() and not any_open() and Net.player_count() <= 1 and not Background.hands_free(): open_pause()

func _on_phase(p: GameState.Phase) -> void:
	match p:
		GameState.Phase.BOSS: banner("THE COLOSSUS", "%s kills woke it up" % UI.commas(GameState.goal), UI.RED, "horns", -1, &"")
		GameState.Phase.VICTORY: close_all(); _end_t = 4.0; banner("VILLAGE SAVED", GameState.clock(GameState.run_time), UI.GOLD, "crown", -1, &"")
		GameState.Phase.DEFEAT: close_all(); _end_t = 2.2

## 0..1: only the tally, the clock and the time left, while the idle camera flies.
var quiet := 0.0
func _hush(dt: float) -> void:
	var was := quiet; quiet = move_toward(quiet, 1.0 if idle.flying else 0.0, dt * (1.5 if idle.flying else 8.0))
	if quiet == 0.0 and was == 0.0: return
	for c: CanvasItem in _board.get_children():
		if c == counter or c == status: continue
		# The giant's health is the clock of the last fight.
		var a := 1.0 if c == messages and GameState.phase != GameState.Phase.PLAYING else 1.0 - quiet
		# These two fade themselves with modulate. The others may have children, which only modulate reaches.
		if c == auto or c == scores: c.self_modulate.a = a
		else: c.modulate.a = a

func _process(dt: float) -> void:
	var fade := 0.0 if screen_name in ["summary", "defeat"] else (0.25 if any_open() and (screen_name != "pause" or Pad.active) else 1.0)
	if Game.player and Game.player.weapons and Game.player.weapons.has_method("scoped") and Game.player.weapons.scoped(): fade = minf(fade, 0.85)
	# The guide's way out when there is no H key.
	_skip_t = _skip_t + dt if Pad.active and not guide.off and not any_open() and Input.is_action_pressed("scoreboard") else 0.0
	if _skip_t > 0.9: guide.skip()
	HudPart.lazy = 0.25 if any_open() else 0.0
	_hush(dt)
	_board.modulate.a = move_toward(_board.modulate.a, fade, dt * 6.0)
	if _end_t > 0.0:
		_end_t -= dt
		if _end_t <= 0.0:
			if GameState.phase == GameState.Phase.VICTORY: _open(SummaryScreen.new(), "summary")
			else: _open(DefeatScreen.new(), "defeat")
