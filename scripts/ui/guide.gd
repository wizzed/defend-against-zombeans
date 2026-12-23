class_name Guide extends HudPart
## First-run guide: one short task at a time, ticked off by playing. Holding H skips it.
## Rules that only matter later are not in the row. They are TIPS: one card, once per player, the first time the rule bites.
## "ring" is the wording for the map where they come from every side. "id" is the step's fixed name.
const STEPS := [
	{"id": "siren", "t": "Open the Siren", "d": "[siren_console] at the tower on your right.", "ring": "[siren_console] at the tower on your left.", "g": "horn"},
	{"id": "dial", "t": "Turn the dial to 10%", "d": "They come down the canyon. 0% is Relax: they sleep.", "ring": "They come from every side. 0% is Relax: they sleep.", "g": "horn"},
	{"id": "pop", "t": "Pop 5 zombeans", "d": "Go for the head. Every one drops coins.", "g": "zed"},
	{"id": "hall", "t": "Guard the Town Hall", "d": "The big house. If it falls, the run is over.", "g": "house"},
	{"id": "tower", "t": "Build a Watchtower", "d": "[build_mode] then [5]. Near the north edge of the base.", "pad": "[build_mode] then [tab_prev] [tab_next] to Turrets.", "ring": "[build_mode] then [5]. Close to the Town Hall.", "g": "cat5"},
	{"id": "loud", "t": "Turn the dial to 30%", "d": "More zombeans, more coins. Turn it down any time.", "g": "horn"},
	{"id": "gun", "t": "Buy your first gun", "d": "The Armory is left of the Town Hall.", "ring": "The Armory is right of the Town Hall.", "g": "bag"},
	{"id": "mark", "t": "Upgrade a gun", "d": "At the Armory. Every mark (Mk) hits harder.", "g": "up"},
	{"id": "runner", "t": "Open the second horn", "d": "At the Siren. It calls Runners, and Runners pay triple.", "g": "tier2"},
	{"id": "wall", "t": "Build 4 walls", "d": "[build_mode] then [4]. In front of your turrets.", "pad": "[build_mode] then [tab_prev] [tab_next] to Walls.", "ring": "[build_mode] then [4]. Around your turrets.", "g": "cat4"},
	{"id": "relay", "t": "Plant a Forward Relay", "d": "Just outside: the base grows to it. Zombeans drop the scrap.", "g": "flag"},
	{"id": "more", "t": "Own 4 turrets", "d": "Then the Siren can go louder. Watchtowers are cheap.", "g": "cat5"},
	{"id": "louder", "t": "Upgrade the Siren", "d": "The dial goes higher, and they pay more.", "g": "star"},
]
## The first one whose moment has come goes first.
const TIPS := [
	{"id": "stop", "t": "Too many of them?", "d": "[siren_cut] is the emergency stop. It works anywhere, any time.", "pad": "Hold [siren_console]: emergency stop. It works anywhere, any time.", "g": "horn_off"},
	{"id": "sleep", "t": "They are asleep", "d": "Go outside and they wake. From inside they pay 20%.", "g": "bean_down"},
	{"id": "edge", "t": "You are outside", "d": "The further you go, the more of them come. Up to +50%.", "g": "warn"},
	{"id": "pistol", "t": "Gun empty?", "d": "Pistols never run dry: [slot_2]", "pad": "Pistols never run dry: [next_item]", "g": "sidearm"},
	{"id": "ammo", "t": "Running low", "d": "Refill in the ring of an ammo crate or at the Town Hall.", "g": "bag"},
]
## A tip stays this long, also when you did it at once.
const TIP_LEAST := 5.0
const TIP_MOST := 11.0
var step := 0
var _s := Vector2.ZERO
var _done := 0.0
var _on_t := 0.0
var _siren_opened := false
var _base_kills := 0
var off := false
var _tip := {}; var _tip_t := 0.0; var _rest := 6.0; var _look := 0.0
## Off for bots and for tests that do not ask for them: a card that pops up changes what else is on screen.
var tips := not Game.automated() or Game.flag("tips")

func _ready() -> void: off = Records.flag("guide_done") or Game.flag("bot"); name = "Guide"; add_to_group(RunSave.GROUP)
func save_state() -> Dictionary: return RunSave.pick(self, ["step", "_siren_opened", "_base_kills"])
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)
func note(what: String) -> void: if what == "siren": _siren_opened = true
## Holding H puts away the card that is up: a tip, or the whole guide.
func skip() -> void:
	if tip_on(): _tip_t = TIP_MOST; return
	if off: return
	off = true; Records.set_flag("guide_done", true)
## "Show the guide again" in the settings: from the first step, tips included. Works from the title as well.
static func again() -> void:
	Records.set_flag("guide_done", false)
	for t: Dictionary in TIPS: Records.set_flag("tip_" + String(t.id), false)
	if Game.hud and Game.hud.guide: Game.hud.guide.step = 0; Game.hud.guide._done = 0.0; Game.hud.guide._siren_opened = false; Game.hud.guide._base_kills = GameState.kills; Game.hud.guide.off = false
func tip_on() -> bool: return not _tip.is_empty()
## Something to skip on screen?
func up() -> bool: return not off or tip_on()
## How far the cards below have to move down.
func push() -> float: return maxf(0.0, position.y + _height() + (34.0 if _tip.is_empty() else 16.0) - 306.0) * clampf(_s.x, 0.0, 1.0) if visible else 0.0

func _check() -> bool:
	var s := Game.siren; var b := Game.build
	match String(STEPS[step].id):
		"siren": return _siren_opened
		"dial": return s != null and s.volume >= 10
		"pop": return GameState.kills - _base_kills >= 5
		"hall": return _on_t > 5.0
		"tower": return b != null and b.count("watchtower") > 0
		"gun": return Game.player != null and Game.player.weapons != null and Game.player.weapons.owned.size() > 1
		"mark": return Game.player != null and Game.player.weapons != null and Game.player.weapons.owned.any(func(id: String) -> bool: return Game.player.weapons.level(id) > 1)
		"runner": return s != null and s.unlocked >= 2
		"wall": return b != null and b.of_kind("wall").size() >= 4
		"relay": return b != null and (b.count("relay") > 0 or b.count("citadel") > 0)
		"more": return b != null and b.of_kind("turret").size() >= 4
		"loud": return s != null and s.volume >= 30
		"louder": return s != null and s.level >= 2
	return false

# ---------------------------------------------------------------- tips

## Has the moment for this tip come?
func _time_for(id: String) -> bool:
	var s := Game.siren; var h := Game.hud; var p := Game.player; var w := p.weapons.current_data() if p and p.weapons else null
	if s == null or p == null or Game.build == null: return false
	var ammo := int(p.weapons.ammo.get(w.id, 0)) if w else 0; var left := int(p.weapons.reserve.get(w.id, 0)) if w else 0; var counts := w != null and not w.endless and w.mag > 0 and not p.weapons.refilling
	match id:
		"stop": return s.volume > 0 and not s.dead and (h.front.state == HudFront.BREAK or s._hall_hurt < 1.0)
		"sleep": return s.relaxed and Game.horde != null and Game.horde.alive_count > 0 and not h.status.outside and Game.build.border_distance(p.global_position) > -7.0
		"edge": return h.status.outside and not s.relaxed and s.volume > 0
		"pistol": return counts and ammo == 0 and left == 0
		"ammo": return counts and left < p.weapons.mag_size(w.id)
	return false
## Did the player just do what it says?
func _learnt(id: String) -> bool:
	match id:
		"stop": return Game.siren.volume == 0
		"edge": return not Game.hud.status.outside
		"pistol": var w := Game.player.weapons.current_data(); return w != null and w.endless
		"ammo": return Game.player.weapons.refilling
	return false
func _tips(dt: float) -> void:
	if not tips: return
	if tip_on():
		_tip_t += dt
		if _tip_t >= TIP_MOST or (_tip_t >= TIP_LEAST and _learnt(_tip.id)): _s = Vector2.ZERO; _tip = {}; _rest = 6.0
		return
	_rest -= dt; _look -= dt
	if _rest > 0.0 or _look > 0.0 or GameState.phase != GameState.Phase.PLAYING or Game.hud.any_open() or RunSave.loading or (Game.player and Game.player.downed) or _done > 0.0: return
	_look = 0.25
	for t: Dictionary in TIPS:
		if not Records.flag("tip_" + String(t.id)) and _time_for(t.id): show_tip(t.id); return
func show_tip(id: String) -> void:
	for t: Dictionary in TIPS:
		if t.id == id: _tip = t; _tip_t = 0.0; _s = Vector2.ZERO; Records.set_flag("tip_" + id, true); Audio.ui(&"ui_unlock")

# ---------------------------------------------------------------- one card for both

func _process(dt: float) -> void:
	clock += dt
	_tips(dt)
	var on := up() and _done <= 0.9 and not (tip_on() and _tip_t > TIP_MOST - 0.4)
	_s = UI.spring(_s, 1.0 if on else 0.0, dt, 200, 19)
	visible = _s.x > 0.01 or up(); position.y = 236.0 if _tip.is_empty() else 222.0
	if not up() or not GameState.active(): queue_redraw(); return
	if tip_on(): pass
	elif _done > 0.0:
		_done += dt
		if _done > 1.4:
			_done = 0.0; step += 1; _on_t = 0.0; _base_kills = GameState.kills
			while step < STEPS.size() and step != 2 and _check(): step += 1
			if step >= STEPS.size(): skip()
	else:
		_on_t += dt
		if _check(): _done = 0.01; Audio.ui(&"ui_unlock")
	paint(dt, 60.0 if _done > 0.0 or absf(_s.y) > 0.02 else 4.0)

const ROOM := 344.0
func _card() -> Dictionary: return _tip if tip_on() else (STEPS[step] if step < STEPS.size() else {})
static func words(c: Dictionary) -> String: return c.pad if Pad.active and c.has("pad") else c.ring if c.has("ring") and not Terrain.canyon() else c.d
func _height() -> float: return 82.0 + 32.0 * UI.rich_lines(words(_card()), MIN_TEXT, ROOM).size() if not _card().is_empty() else 112.0

func _draw() -> void:
	var st := _card()
	if st.is_empty(): return
	var ci := get_canvas_item(); var x := (_s.x - 1.0) * 480.0; var ok := _done > 0.0 and not tip_on(); var tip := tip_on(); var h := _height()
	UI.plate(ci, Rect2(x, 0, 460, h), UI.CREAM if not ok else UI.GREEN, {"r": 22, "inset": (UI.GOLD_2 if tip else UI.RED) if not ok else UI.CREAM, "inset_gap": 7.0, "wonk": 3.0, "seed": 40 + step, "shine": false})
	Glyphs.draw(ci, "check" if ok else st.g, Vector2(x + 54, h * 0.5 - 4.0), 60 + (sin(minf(_done * 8.0, PI)) * 22.0 if ok else 0.0), UI.CREAM if ok else (UI.RED if not String(st.g).begins_with("tier") else UI.tier_color(1)), 5, -0.08)
	UI.text(ci, Vector2(x + 98, 36), st.t, 30, UI.INK, 0, UI.black)
	UI.rich_para(ci, Vector2(x + 98, 72), words(st), ROOM, MIN_TEXT, UI.PLUM_3, 0, 0, 1.34)
	if tip: return
	for i in STEPS.size(): UI.circle(ci, Vector2(x + 24 + i * 16, h + 13), 7, UI.INK); UI.circle(ci, Vector2(x + 24 + i * 16, h + 13), 4.5, UI.GREEN if i < step or (i == step and ok) else (UI.GOLD if i == step else UI.PLUM_3))
	UI.rich(ci, Vector2(x + 456, h + 17), "Hold [scoreboard] to skip" if Pad.active else "Hold [H] to skip", 22, UI.CREAM, 2, 5)
