class_name HUD extends CanvasLayer
## In-run interface. Owns every widget and every screen, and decides who has the mouse.
signal screen_changed(name: String)
var root: Control
var outside: Control; var sight: HudSight; var alarm: HudAlarm; var counter: HudCounter; var status: HudStatus; var elites: HudElites; var bounty: HudBounty; var vitals: HudVitals; var hotbar: HudHotbar; var radar: Radar
var reticle: Reticle; var messages: HudMessages; var team: HudTeam; var guide: Guide; var build_bar: BuildBar; var inspect: InspectCard; var scores: HudScores; var badge: HudBadge; var front: HudFront; var goal: HudGoal; var auto: HudAuto; var hype: HudHype; var orders: BuildOrders
var tale: HudTale
var chat: ChatBox
## The first steps at the top, and which panels have mattered yet.
var steps: HudSteps; var show_: HudShow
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
	root = Control.new(); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.theme = UI.theme(); add_child(root); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board = Control.new(); _board.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_board); _board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	alarm = HudAlarm.new(); _board.add_child(alarm)
	reticle = Reticle.new(); _board.add_child(reticle)
	# Every widget hangs in a corner. The corners are what grows with the HUD size setting, see _fit().
	_tl = _corner(0, 0); _tr = _corner(1, 0); _bl = _corner(0, 1); _br = _corner(1, 1); _bc = _corner(0, 1); _tray = _corner(0.5, 1); _side = _corner(1, 0.5); _mid = _corner(0.5, 0.5)
	bounty = HudBounty.new().pin(0.5, 0.5, Vector2(-HudBounty.W * 0.5, 118), Vector2(HudBounty.W, HudBounty.H)); _mid.add_child(bounty)
	show_ = HudShow.new()
	radar = Radar.new().pin(1, 1, Vector2(-330, -366), Vector2(320, 320)); _br.add_child(radar)
	counter = HudCounter.new().pin(0, 0, Vector2(18, 14), Vector2(640, 126)); _tl.add_child(counter)
	status = HudStatus.new().pin(1, 0, Vector2(-346, 12), Vector2(330, HudStatus.H)); _tr.add_child(status)
	elites = HudElites.new().pin(1, 0, Vector2(-346, 166), Vector2(HudElites.W, HudElites.H)); _tr.add_child(elites)
	status.crossed.connect(func(_out: bool) -> void: radar.flash_edge())
	front = HudFront.new().pin(1, 1, Vector2(-299, -56), HudFront.PLATE); _br.add_child(front)
	front.breach.connect(_on_breach); front.hall_hit.connect(func() -> void: _on_breach([] as Array[int])); front.moved.connect(_on_moved)
	sight = HudSight.new().pin(0.5, 0.5, Vector2(-320, -236), Vector2(640, 100)); sight.pivot_offset = Vector2(320, 236); _board.add_child(sight)
	outside = HudOutside.new().pin(0.5, 1, Vector2(-260, -346), Vector2(520, 84)); outside.pivot_offset = Vector2(260, 346); _board.add_child(outside)
	vitals = HudVitals.new().pin(0, 1, Vector2(18, -252), Vector2(490, 240)); _bl.add_child(vitals)
	hotbar = HudHotbar.new().pin(0, 1, Vector2(-330, -246), Vector2(660, 240)); _bc.add_child(hotbar)
	build_bar = BuildBar.new().pin(0.5, 1, Vector2(-560, -460), Vector2(1120, 446)); _tray.add_child(build_bar)
	orders = BuildOrders.new().pin(0, 1, Vector2(26, -478), Vector2(500, 208)); orders.pivot_offset = Vector2(-26, 478); _board.add_child(orders)
	team = HudTeam.new().pin(0, 0, Vector2(18, 306), Vector2(300, 260)); _tl.add_child(team)
	chat = ChatBox.new(); _board.add_child(chat)
	guide = Guide.new().pin(0, 0, Vector2(18, 166), Vector2(470, 140)); _tl.add_child(guide)
	goal = HudGoal.new().pin(0, 0, Vector2(18, 152), Vector2(400, 110)); _tl.add_child(goal)
	_tl.add_child(HudDawn.new().pin(0, 0, Vector2(18, 236), Vector2(400, 60)))
	hype = HudHype.new().pin(0, 0, Vector2(18, 302), Vector2(400, 76)); _tl.add_child(hype)
	auto = HudAuto.new().pin(1, 0, Vector2(-600, 160), Vector2(240, 312)); _tr.add_child(auto)
	inspect = InspectCard.new().pin(1, 0.5, Vector2(-422, -INSPECT_UP), Vector2(392, 240)); _side.add_child(inspect)
	scores = HudScores.new().pin(0.5, 0.5, Vector2(-520, -300), Vector2(1040, 600)); _mid.add_child(scores)
	badge = HudBadge.new(); badge.pin(0.0, 1.0, Vector2(0, -440), Vector2(680, 130)); badge.z_index = 20; root.add_child(badge)
	messages = HudMessages.new(); _board.add_child(messages)
	var picks := StatScreen.new(); _board.add_child(picks); picks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cards := BoonScreen.new(); picks.cards = cards; _board.add_child(cards); cards.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	steps = HudSteps.new(); root.add_child(steps)
	idle = IdleCam.new(); add_child(idle)
	tale = HudTale.new(); add_child(tale)
	GameState.phase_changed.connect(_on_phase)
	_fit()
	_listen.call_deferred()
	Net.peer_ready.connect(_on_peer_ready); Net.peers_changed.connect(_on_peers)
	# What friends say stands in the chat box. Who comes and goes is news as well.
	Net.chat.connect(func(peer: int, t: String) -> void: if peer == 0: toast(t, Color.WHITE, HudMessages.NEWS))
	# The first steps say it themselves, one thing at a time.
	if not RunSave.loading and guide.off: messages.banner.call_deferred("CALL THEM IN", "Kill %s zombeans. Keep the Town Hall standing" % UI.commas(GameState.goal), UI.GOLD, "horn")
	if Game.automated() and not Game.flag("bot"): return
	_mouse()

## Boss and Siren news. Deferred: the world builds those systems around us.
func _listen() -> void:
	if Game.siren: Game.siren.overloading.connect(func() -> void: banner("YOU RANG", "Step away from the Siren", UI.RED, "horn", -1, &""))
	if Game.bosses == null: return
	Game.bosses.boss_phase.connect(func(p: int) -> void:
		if p == 2: banner("ENRAGED", "Shoot the eyes and the crown", UI.RED, "horns"))
	Game.bosses.part_broken.connect(func(n: String) -> void: toast("%s smashed" % n.trim_suffix("L").trim_suffix("R").capitalize(), UI.GOLD))
	Game.bosses.miniboss_defeated.connect(func(b: BigEnemy) -> void: banner(b.display_name.to_upper(), "Flattened", UI.GOLD, "skull", -1, &""))

# ---------------------------------------------------------------- API used by the other systems

## pri: HudMessages.CHAT, NEWS or WARN (stays longer, never pushed out). -1 goes by the words.
func toast(text: String, color := Color.WHITE, pri := -1) -> void: if messages: messages.toast(text, color, pri)
## n: how many died of it. cheap: a sleeper shot from inside, which hardly pays.
func hitmarker(kill := false, head := false, n := 1, cheap := false) -> void: if reticle: reticle.hit(kill, head, n, cheap)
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
func banner(head: String, sub := "", color := UI.GOLD, glyph := "", pri := -1, sound := &"") -> void: if messages: messages.banner(head, sub, color, glyph, pri, sound)
## The run did not start here (late join, loaded save): what is already done is not news.
func catch_up() -> void:
	messages.catch_up(); front.settle(); auto.catch_up(); show_.settle()

## The world only waits for a host who is alone. The menu itself may stay open.
func _on_peers() -> void:
	if Net.online: get_tree().paused = false

func _on_peer_ready(peer: int) -> void:
	if peer == Net.my_id(): catch_up()

func _on_breach(sides: Array[int]) -> void:
	if GameState.phase == GameState.Phase.BOSS: return
	messages.callout(sides)
## The base grew or shrank: the biggest regular news there is.
func _on_moved(won: bool, side: int) -> void:
	if GameState.phase == GameState.Phase.BOSS: return
	radar.flash_edge()
	var z := HudFront.zone(front.line); var lost := &"breach"
	if not won: messages.hush() # One alarm at a time, and this is the bigger one.
	if side >= 0:
		var n := HudFront.RING_SIDES[side].to_lower()
		if won: banner("BASE GREW", "The %s side moves out" % n, UI.GOLD, "flag")
		else: banner("BASE SHRANK", "The %s side fell back" % n, UI.RED, "flag", -1, lost)
	elif not won: banner("BASE SHRANK", "Back to the %s" % z, UI.RED, "flag", -1, lost)
	elif front.line <= Terrain.FRONT_MAX + 1.0: banner("THE CANYON IS OURS", "Hold it here", UI.GOLD, "flag")
	else: banner("PUSHED FORWARD", "The %s %s ours" % [z, "are" if z == "pines" else "is"], UI.GOLD, "flag")

func open_siren() -> void: _open(SirenConsole.new(), "siren")
func open_armory() -> void: _open(ArmoryScreen.new(), "armory")
func open_travel(from: Building) -> void: var t := TravelScreen.new(); t.from = from; _open(t, "travel")
func open_pause() -> void: _open(PauseMenu.new(), "pause")
func open_build() -> void: build_bar.opened()
func close_build() -> void: pass
func close_all() -> void:
	if screen and is_instance_valid(screen): screen.close()
func any_open() -> bool: return screen != null

## Screens that hold the world still when the setting says so. Tests shop while the world runs, unless they ask.
const SHOPS: Array[String] = ["armory", "siren"]
func _open(s: UiScreen, n: String) -> void:
	if screen: screen.closed.disconnect(_closed); screen.queue_free(); screen = null
	screen = s; screen_name = n
	s.closed.connect(_closed)
	root.add_child(s); s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); Audio.ui(&"ui_open")
	if Game.player: Game.player.ui_open = true
	# Only solo can stop the world, and only from the pause menu.
	get_tree().paused = (n == "pause" or (n in SHOPS and Settings.get_v("pause_shopping") == true and (not Game.automated() or Game.flag("pause_shopping")))) and not Net.online and GameState.active()
	_mouse(); screen_changed.emit(n)

func _closed() -> void:
	screen = null; screen_name = ""; get_tree().paused = false
	if Game.player: Game.player.ui_open = false; Game.player.swallow()
	_mouse(); screen_changed.emit("")

func _mouse() -> void:
	# The player knows best, and is asked right here because a paused world does not run it (owner's report, December 2026: a stuck pointer).
	if Game.player and GameState.active(): Game.player.update_mouse(); return
	if Game.automated(): return
	var free := any_open() or not GameState.active() or (Game.player != null and (Game.player.overhead or Game.player.picking) and not Game.player.turning)
	Input.mouse_mode = Pad.free_cursor() if free else Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- input and flow

func _input(e: InputEvent) -> void:
	if any_open() or not GameState.active() or Game.player == null: return
	if Game.player.build_mode and build_bar.handle(e): get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and not any_open() and GameState.active():
		get_viewport().set_input_as_handled()
		# On a pad B backs out of building, so Start can always mean pause.
		if Game.player and Game.player.build_mode and not e is InputEventJoypadButton: Game.player.set_build_mode(false)
		else: open_pause()

func _notification(what: int) -> void:
	# Alt-tabbing out of a solo run should not cost the Town Hall. A village that runs itself is safe, see Background.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and not Game.blind() and GameState.active() and (not any_open() or screen_name in SHOPS) and Net.player_count() <= 1 and not Background.hands_free(): open_pause()

func _on_phase(p: GameState.Phase) -> void:
	match p:
		GameState.Phase.BOSS: if not BossIntro.wanted(): banner("THE COLOSSUS", "It heard you ring", UI.RED, "horns", -1, &"")
		GameState.Phase.VICTORY:
			if GameState.goal >= GameState.GOAL and not Records.flag("million"): Records.set_flag("million", true); toast.call_deferred("The five million is open. Its zombeans are bigger", UI.GOLD)
			close_all(); _end_t = 4.0; banner("VILLAGE SAVED", GameState.clock(GameState.run_time), UI.GOLD, "crown", -1, &"")
		GameState.Phase.DEFEAT: tale.fell(); close_all(); _end_t = 2.2

# ---------------------------------------------------------------- HUD size

var _tl: Control; var _tr: Control; var _bl: Control; var _br: Control; var _bc: Control; var _tray: Control; var _side: Control; var _mid: Control
## The size the player asked for. Texts in the middle of the screen use it as it is, corners as far as they fit.
static var zoom := 1.0
func _corner(ax: float, ay: float) -> Control:
	var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; _board.add_child(c)
	c.anchor_left = ax; c.anchor_right = ax; c.anchor_top = ay; c.anchor_bottom = ay
	return c
## Every widget, corners unpacked.
func _parts() -> Array[Node]:
	var out: Array[Node] = []
	for c in _board.get_children():
		if c in [_tl, _tr, _bl, _br, _bc, _tray, _side, _mid]: out.append_array(c.get_children())
		else: out.append(c)
	return out
## What 100% means. The widgets are drawn for a size that turned out too large while playing.
const NORMAL := 0.77
## Height of the map with its plate, and how far the card about a building starts above the middle.
const MAP_H := 370.0
const INSPECT_UP := 110.0
## Grows each corner to the size the player wants, or as far as its neighbours let it. While building the screen is full,
## and the corners go back to about their normal size.
func _fit() -> void:
	var v := _board.size
	if v.x < 1.0: return
	var ask: Variant = Settings.get_v("hud_scale"); var k := clampf(float(ask) if ask != null else 1.0, 0.8, 1.5) * (NORMAL if UiScreen.air() < 1.0 else 0.82); zoom = k
	var b := clampf(build_bar._s.x, 0.0, 1.0); var look := maxf(b, clampf(inspect._s.x, 0.0, 1.0))
	# Bottom row: vitals 488, hotbar 660 and radar 316 wide.
	var row := minf(k, (v.x - 56.0) / 1464.0); var tray := minf(k, minf((v.x - 26.0) / 1814.0, (v.y * 0.5 - 95.0) / 446.0)); var low := lerpf(row, tray, b)
	_size(_bl, low); _size(_br, low); _size(_bc, row); _size(_tray, tray)
	_bc.position.x = clampf(v.x * 0.5, 26.0 + 818.0 * row, maxf(26.0 + 818.0 * row, v.x - 656.0 * row))
	if orders.scale.x != tray: orders.scale = Vector2.ONE * tray
	_size(outside, k); _size(sight, k)
	# Right side: clock to Siren is 178 high, with the elites' clock under it 250, with the list of jobs beside it 474. The card about a building goes between them and the map.
	var card := minf(k, (v.y * 0.5 - 12.0 - MAP_H * low) / (lerpf(178.0, 250.0, elites.shown) - INSPECT_UP)); var top := 474.0 if auto.visible else lerpf(178.0, 250.0, elites.shown)
	_size(_side, card); _size(_tr, lerpf(minf(k, (v.y - 10.0 - MAP_H * low) / top), minf(k, (v.y * 0.5 - INSPECT_UP * card - 12.0) / top), look))
	# Left side: down to the last card or friend, and never into the emergency stop hint beside the Siren pill.
	var end := (562.0 + 84.0 * (1.0 - b)) if team.visible else 380.0 - 80.0 * b
	var talk := CHAT_MIN * low + 14.0 if Net.player_count() > 1 else 0.0
	_size(_tl, minf(k, minf((v.y - 8.0 - talk - lerpf(194.0 * low, 478.0 * tray, b)) / (end + guide.push()), (v.x - 690.0 * _tr.scale.x) / 660.0)))
	_fit_chat(v, low, tray, k, b)
	_size(_mid, minf(k, minf(v.x / 1100.0, v.y / 640.0)))
	# The build card fills the lower middle: signs and messages stay small above it.
	k = lerpf(k, minf(k, 1.1), b) * 0.9; messages.scale = Vector2.ONE * k
	if messages.size != v / k: messages.set_anchors_preset(Control.PRESET_TOP_LEFT); messages.position = Vector2.ZERO; messages.size = v / k
	var gone := clampf(counter._away.x, 0.0, 1.0)
	var left := v.x - 372.0 * _tr.scale.x - (status.side_width() + 40.0 if status.side_text() != "" else 26.0) * _tr.scale.x
	messages.strip = Vector2(660.0 * _tl.scale.x * (1.0 - gone), left) / k; messages.below = 158.0 * maxf(_tl.scale.x, _tr.scale.x) / k
	messages.head = steps.room() * HUD.zoom / k
	messages.clock_x = (v.x - 372.0 * _tr.scale.x) / k; messages.side = maxf(480.0, minf(v.x * 0.5 - 372.0 * _tr.scale.x, v.x * 0.5 - 400.0 * _tl.scale.x) / k)
## The chat fills what is left between the friends and the purse, or whatever stands on the purse just then.
const CHAT_MIN := 150.0
const CHAT_MAX := 330.0
var _chat_up := -1.0
func _fit_chat(v: Vector2, low: float, tray: float, k: float, b: float) -> void:
	if Net.player_count() < 2: _chat_up = -1.0; return
	var up := 204.0 * low
	if orders.visible and orders._rows.size() > 0: up = maxf(up, 280.0 * tray + orders._rows.size() * 52.0 * tray)
	if b > 0.5: up = maxf(up, 486.0 * tray)
	if Game.objectives and not Game.objectives.load_of(Net.my_id()).is_empty(): up = maxf(up, 392.0 * k)
	_chat_up = up if _chat_up < 0.0 else lerpf(_chat_up, up, 0.25)
	var top := (team.position.y + 74.0 * (Net.roster.size() - 1) + lerpf(44.0, 6.0, b)) * _tl.scale.x + 6.0
	var h := clampf((v.y - _chat_up - top) / low, CHAT_MIN * 0.7, CHAT_MAX)
	_size(chat, low); chat.position = Vector2(24.0 * low, v.y - _chat_up - h * low)
	if absf(chat.size.y - h) > 0.5 or chat.size.x != ChatBox.W: chat.size = Vector2(ChatBox.W, h)
## The map arrives with its plate as one piece, out of its corner.
func _pop_map() -> void:
	var s := show_.k("map"); radar.visible = s > 0.02; radar.scale = Vector2.ONE * maxf(s, 0.02); front.shown = s
static func _size(c: Control, k: float) -> void: if absf(c.scale.x - k) > 0.0005: c.scale = Vector2.ONE * k

## 0..1: only the tally, the clock and the time left, while the idle camera flies.
var quiet := 0.0
func _hush(dt: float) -> void:
	var was := quiet; quiet = move_toward(quiet, 1.0 if idle.flying else 0.0, dt * (1.5 if idle.flying else 8.0))
	if quiet == 0.0 and was == 0.0: return
	for c: CanvasItem in _parts():
		if (c == counter or c == status) and not idle.watching and c.modulate.a >= 1.0: continue
		# The giant's health is the clock of the last fight.
		var a := 1.0 if c == messages and GameState.phase != GameState.Phase.PLAYING else 1.0 - quiet
		# These two fade themselves with modulate. The others may have children, which only modulate reaches.
		if c == auto or c == scores: c.self_modulate.a = a
		else: c.modulate.a = a

func _process(dt: float) -> void:
	var fade := 0.0 if screen_name in ["summary", "defeat"] else (0.25 if any_open() and screen_name != "chat" and (screen_name != "pause" or Pad.active) else 1.0)
	if Game.player and Game.player.weapons and Game.player.weapons.has_method("scoped") and Game.player.weapons.scoped(): fade = minf(fade, 0.85)
	# The guide's way out is a hold, so nobody loses it to a slip of the finger.
	var held := Input.is_action_pressed("scoreboard") and not BoonScreen.on_pad() if Pad.active else Input.is_physical_key_pressed(KEY_H)
	_skip_t = _skip_t + dt if held and guide.up() and not any_open() and not Game.blind() else 0.0
	if _skip_t > 0.9: guide.skip(); _skip_t = -INF
	show_.step(dt); _pop_map()
	_fit()
	HudPart.lazy = 0.25 if any_open() and screen_name != "chat" else 0.0
	_hush(dt)
	_board.modulate.a = move_toward(_board.modulate.a, fade, dt * 6.0)
	if _end_t > 0.0:
		_end_t -= dt / maxf(Engine.time_scale, 0.01) # The last moment may run in slow motion, the card does not wait for it.
		if _end_t <= 0.0:
			if GameState.phase == GameState.Phase.VICTORY: _open(SummaryScreen.new(), "summary")
			else: _open(DefeatScreen.new(), "defeat")
