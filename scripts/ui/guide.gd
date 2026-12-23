class_name Guide extends HudPart
## First-run guide: one short task at a time, ticked off by playing. H skips it.
## "ring" is the wording for the map where they come from every side. "id" is the step's fixed name.
const STEPS := [
	{"id": "siren", "t": "Open the Siren", "d": "[siren_console] at the tower on your right.", "ring": "[siren_console] at the tower on your left.", "g": "horn"},
	{"id": "dial", "t": "Turn the dial to 10%", "d": "They come down the canyon. Zero is calm.", "ring": "They come from every side. Zero is calm.", "g": "horn"},
	{"id": "pop", "t": "Pop 5 zombies", "d": "Go for the head. Every one drops coins.", "g": "zed"},
	{"id": "tower", "t": "Build a Watchtower", "d": "[build_mode] then [5]. Put it at the front line.", "pad": "[build_mode] then [tab_prev] [tab_next] to Turrets.", "ring": "[build_mode] then [5]. Keep it near the hall.", "g": "cat5"},
	{"id": "gun", "t": "Buy your first gun", "d": "The Armory is left of the Town Hall.", "ring": "The Armory is right of the Town Hall.", "g": "bag"},
	{"id": "mark", "t": "Upgrade a gun", "d": "Same Armory. Every Mk hits harder.", "g": "up"},
	{"id": "runner", "t": "Open the second horn", "d": "At the Siren. Runners pay triple.", "g": "tier2"},
	{"id": "wall", "t": "Build 4 walls", "d": "[build_mode] then [4]. In front of your towers.", "pad": "[build_mode] then [tab_prev] [tab_next] to Walls.", "ring": "[build_mode] then [4]. Shield your towers.", "g": "cat4"},
	{"id": "relay", "t": "Plant a Forward Relay", "d": "Past the front line. It pushes it north.", "ring": "Just past the border. It claims new ground.", "g": "flag"},
	{"id": "more", "t": "Own 4 turrets", "d": "More guns let you turn it up. Watchtowers are cheap.", "g": "cat5"},
	{"id": "loud", "t": "Turn the dial to 30%", "d": "More zombies, more coins. Turn it down any time.", "g": "horn"},
	{"id": "louder", "t": "Upgrade the Siren", "d": "A louder Siren means faster kills.", "g": "star"},
]
var step := 0
var _s := Vector2.ZERO
var _done := 0.0
var _siren_opened := false
var _base_kills := 0
var off := false

func _ready() -> void: off = Records.flag("guide_done") or Game.flag("bot"); name = "Guide"; add_to_group(RunSave.GROUP)
func save_state() -> Dictionary: return RunSave.pick(self, ["step", "_siren_opened", "_base_kills"])
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)
func note(what: String) -> void: if what == "siren": _siren_opened = true
func skip() -> void:
	if off: return
	off = true; Records.set_flag("guide_done", true)

func _check() -> bool:
	var s := Game.siren; var b := Game.build
	match String(STEPS[step].id):
		"siren": return _siren_opened
		"dial": return s != null and s.volume >= 10
		"pop": return GameState.kills - _base_kills >= 5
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

func _process(dt: float) -> void:
	clock += dt
	_s = UI.spring(_s, 0.0 if off or _done > 0.9 else 1.0, dt, 200, 19)
	visible = _s.x > 0.01 or not off
	if off or not GameState.active(): queue_redraw(); return
	if _done > 0.0:
		_done += dt
		if _done > 1.4:
			_done = 0.0; step += 1; _base_kills = GameState.kills
			while step < STEPS.size() and step != 2 and _check(): step += 1
			if step >= STEPS.size(): skip()
	elif _check(): _done = 0.01; Audio.ui(&"ui_unlock")
	paint(dt, 60.0 if _done > 0.0 or absf(_s.y) > 0.02 else 4.0)

func _draw() -> void:
	if step >= STEPS.size(): return
	var ci := get_canvas_item(); var x := (_s.x - 1.0) * 480.0; var st: Dictionary = STEPS[step]; var ok := _done > 0.0
	UI.plate(ci, Rect2(x, 0, 460, 112), UI.CREAM if not ok else UI.GREEN, {"r": 22, "inset": UI.RED if not ok else UI.CREAM, "inset_gap": 7.0, "wonk": 3.0, "seed": 40 + step, "shine": false})
	Glyphs.draw(ci, "check" if ok else st.g, Vector2(x + 54, 52), 60 + (sin(minf(_done * 8.0, PI)) * 22.0 if ok else 0.0), UI.CREAM if ok else (UI.RED if not String(st.g).begins_with("tier") else UI.tier_color(1)), 5, -0.08)
	UI.text(ci, Vector2(x + 98, 36), st.t, 29, UI.INK, 0, UI.black)
	var fs := 21; var how: String = st.pad if Pad.active and st.has("pad") else st.ring if st.has("ring") and not Terrain.canyon() else st.d
	while fs > 16 and UI.rich(ci, Vector2.ZERO, how, fs, Color.TRANSPARENT) > 340: fs -= 1
	UI.rich(ci, Vector2(x + 98, 74), how, fs, UI.PLUM_3)
	for i in STEPS.size(): UI.circle(ci, Vector2(x + 24 + i * 17, 124), 7, UI.INK); UI.circle(ci, Vector2(x + 24 + i * 17, 124), 4.5, UI.GREEN if i < step or (i == step and ok) else (UI.GOLD if i == step else UI.PLUM_3))
	if Pad.active: UI.rich(ci, Vector2(x + 456, 128), "Hold [scoreboard] to skip", 20, UI.CREAM, 2, 5)
	else: UI.text(ci, Vector2(x + 456, 126), "H to skip", 20, UI.CREAM, 2, null, 5)
