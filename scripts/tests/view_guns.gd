extends Node
## A staged fight in the canyon at one stage of a run, to measure what the gun in hand is worth and to film it.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/view_guns.tscn -- --test --act=early|push|machine|stomp [--guns=pump,revolvers] [--mk=1..5] [--secs=25]
##   tools/gd.sh <box> res://scripts/tests/view_guns.tscn --resolution 1280x720 --fixed-fps 30 --write-movie C:/.../x.avi -- --test --film --act=push --guns=pump@1,pump@3,pump@5 --secs=3
## A gun may name its own level: pump@3. Without --mk every gun is measured at Mk I and at the level a player owns in that act.
## Prints, per gun, the share of all kills that were the player's: `last` counts the killing hit only, `help` also
## kills somebody else finished after the player had hurt the zombie (that is what the scoreboard shows).
## `fire` is deaths by burning and other hazards, some of which are a flame gun's.
## --step=20 sends short guns further out in front of the wall than the usual 12 m.
## --film puts the same crowd (--crowd=340) in front of every gun and level and stands on the wall; add --turrets=0 --settle=3.
## Turret counts follow the paced bot (bot.gd: PUSH_GUNS and ORDER).
const ACTS := {
	"early": {"vol": 100, "level": 2, "unlocked": 2, "mix": [70, 30, 0, 0, 0], "guns": ["pistol", "revolvers", "pump", "scrapsmg"], "mk": 2, "blevel": 1, "gear": {},
		"kinds": ["watchtower", "watchtower", "gatling", "watchtower", "watchtower"], "turrets": 10, "wall": "wood_wall", "front": -30.0},
	"push": {"vol": 220, "level": 3, "unlocked": 3, "mix": [50, 35, 15, 0, 0], "guns": ["magnum", "autopistol", "doublebarrel", "vector", "carbine", "marksman", "flamethrower", "grenadelauncher"], "mk": 3, "blevel": 2, "gear": {"gloves": 1, "vest": 1},
		"kinds": ["watchtower", "gatling", "tesla", "watchtower", "gatling", "frost", "gatling", "mortar", "watchtower"], "turrets": 26, "wall": "wood_wall", "front": -74.0},
	"machine": {"vol": 400, "level": 5, "unlocked": 4, "mix": [40, 30, 20, 10, 0], "guns": ["autoflak", "sniper", "cryo", "acidhose", "minigun", "plasmasmgs", "arccannon"], "mk": 4, "blevel": 2, "gear": {"gloves": 2, "vest": 2},
		"kinds": ["gatling", "tesla", "mortar", "gatling", "frost", "railsniper", "tesla", "gatling", "watchtower", "artillery", "laser"], "turrets": 48, "wall": "steel_wall", "front": -118.0},
	"stomp": {"vol": 700, "level": 6, "unlocked": 5, "mix": [35, 30, 17, 12, 6], "guns": ["plasmasmgs", "pulsedmr", "rocketpod", "arccannon", "railgun", "minigun"], "mk": 5, "blevel": 3, "gear": {"gloves": 3, "vest": 3},
		"kinds": ["gatling", "tesla", "laser", "artillery", "mortar", "tesla", "gatling", "frost", "railsniper", "laser"], "turrets": 60, "wall": "steel_wall", "front": -118.0, "dawn": true},
}
var a: Dictionary
var p: PlayerController
var h: HordeManager
var _guns: Array = []; var _gun := -1; var _secs := 40.0; var _t := -1.0
var _yaw := 0.0; var _pitch := 0.0; var _target := -1; var _held := 0.0
var _post := Vector3.ZERO; var _face := 0.0
var _by := [0, 0]; var _k0 := 0; var _h0 := 0.0; var _d0 := 0.0; var _live := 0.0; var _n := 0
var _own := 0
var _film := false

func _ready() -> void:
	a = ACTS[Game.arg("act", "early")]; _film = Game.flag("film")
	GameState.reset(int(Game.arg("seed", "4")))
	add_child(GameWorld.new())
	await get_tree().physics_frame
	p = Game.player; h = Game.horde
	var own: int = a.mk
	for q: String in (Array(Game.arg("guns").split(",", false)) if Game.flag("guns") else a.guns):
		if "@" in q: _guns.append(q)
		elif Game.flag("mk"): _guns.append("%s@%s" % [q, Game.arg("mk")])
		else: _guns.append(q + "@1"); _guns.append("%s@%d" % [q, own])
	_secs = float(Game.arg("secs", "25"))
	Economy.bank = {"usd": 900_000_000, "scr": 90000, "cor": 90000, "hrt": 9000}
	if Game.hud and Game.hud.guide: Game.hud.guide.skip()
	p.virtual_input = true
	p.teleport(Game.build.of_kind("armory")[0].global_position + Vector3(0, 0.5, 4.5))
	await get_tree().physics_frame
	for q: String in _guns: if not q.get_slice("@", 0) in p.weapons.owned: p.weapons.buy(q.get_slice("@", 0))
	for slot: String in a.gear: for k in a.gear[slot]: p.buy_gear(slot)
	_base()
	var s := Game.siren
	for k in a.level - 1: s.cmd_upgrade()
	s.unlocked = a.unlocked; s.mix = PackedInt32Array(a.mix)
	var vol := int(Game.arg("vol", str(a.vol)))
	s.cmd_set_volume(vol); Game.director.heard = float(vol); Game.director.known = float(vol)
	if a.get("dawn", false):
		var e := Game.build.place_free("dawn_engine", Game.build.snap(Vector3(-20, 0, Game.build.front() + 20.0), "dawn_engine", 0), 0, DawnEngine.LIT)
		print("DAWN lit=%s fury=%.1f level=%d" % [Game.dawn.lit, h.fury, e.level])
	_find_front(); p.teleport(_post); _yaw = _face
	# Let the crowd come down the hill before anybody counts.
	await _settle(float(Game.arg("settle", "30")))
	_t = 0.0

func _settle(s: float) -> void:
	var e := 0.0
	while e < s: await get_tree().physics_frame; e += get_physics_process_delta_time(); p.hp = p.max_hp; Game.build.town_hall.hp = Game.build.town_hall.max_hp()

func _base() -> void:
	var b := Game.build; var z := -36.0
	while b.front() > float(a.front) + 2.0 and z > -115.0:
		b.place_free("relay", b.snap(Vector3(14, 0, z), "relay", 0), 0, 1); z = b.front() - 4.0
	var n := 0; var line := b.front()
	for r in 8:
		for k in 9:
			if n >= int(Game.arg("turrets", str(a.turrets))): break
			var kind: String = a.kinds[(k * 2 + r) % a.kinds.size()]; var at := b.snap(Vector3(-38 + k * 9.5 + (r % 2) * 3.0, 0, line + 7.0 + r * 6.5), kind, 0)
			if b.why_not(kind, at, 0) == "": b.place_free(kind, at, 0, a.blevel); n += 1
	for k in 24:
		var at := b.snap(Vector3(-46 + k * 4, 0, line + 1.5), a.wall, 0)
		if (absf(at.x) > 3.0 or _film) and b.why_not(a.wall, at, 0) == "": b.place_free(a.wall, at, 0, a.blevel)
	print("STAGE %s front=%.0f turrets=%d" % [Game.arg("act", "early"), line, b.of_kind("turret").size()])

## In the gap in the front wall, facing the hill.
func _find_front() -> void:
	_face = 0.0; var line := Game.build.front()
	if _film:
		# On top of the wall, which is kept standing: the whole hill in view and nobody can reach.
		var x := Game.build.nearest(Vector3(0, 0, line + 1.5), 6.0, func(q: Building) -> bool: return BuildSystem.is_wall(q.data))
		if x: _post = x.global_position + Vector3.UP * (x.height() + 0.2); return
	_post = Vector3(0, Game.terrain.height_at(0, line + 1.0) + 0.3, line + 1.0)
	Game.build.place_free("ammo_crate", Game.build.snap(_post + Vector3(3.0, 0, 5.0), "ammo_crate", 0), 0, 1)

func _mine() -> float: return float(GameState.stats.get(1, {}).get("kills", 0.0))
func _strict() -> int: return int(h.get("kills_by")[HordeManager.Src.PLAYER]) if h.get("kills_by") != null else _own

func _close() -> void:
	if _gun < 0: return
	var all := GameState.kills - _k0; var mine := _mine() - _h0; var id: String = _guns[_gun].get_slice("@", 0)
	print("GUN %-16s mk%d  kills/s %6.1f of %6.1f   last %4.1f%%  help %4.1f%%  fire %4.1f%%  damage/s %8.0f  crowd %d  shots/s %.1f" % [id, p.weapons.level(id),
		mine / _secs, all / _secs, 100.0 * (_strict() - _own0) / maxf(1.0, all), 100.0 * mine / maxf(1.0, all), 100.0 * (h.kills_by[HordeManager.Src.HAZARD] - _fire0) / maxf(1.0, all), (float(GameState.stats.get(1, {}).get("damage", 0.0)) - _d0) / _secs, int(_live / maxi(1, _n)), (float(GameState.stats.get(1, {}).get("shots", 0.0)) - _s0) / _secs])
var _own0 := 0; var _fire0 := 0; var _s0 := 0.0

func _open() -> void:
	var id: String = _guns[_gun].get_slice("@", 0); Game.gadgets.marks.get_or_add(1, {})[id] = int(_guns[_gun].get_slice("@", 1))
	p.weapons.on_upgraded(id, p.weapons.level(id)); p.weapons.equip(DB.weapon(id).slot, id); p.weapons.refill_all(); p.weapons.heat = 0.0
	_k0 = GameState.kills; _h0 = _mine(); _own0 = _strict(); _fire0 = h.kills_by[HordeManager.Src.HAZARD]; _d0 = float(GameState.stats.get(1, {}).get("damage", 0.0)); _live = 0.0; _n = 0; _s0 = float(GameState.stats.get(1, {}).get("shots", 0.0))
	# A short gun belongs in front of the wall.
	_go = _post + Vector3.FORWARD * (float(Game.arg("step", "12")) if DB.weapon(id).range < 40.0 and not _film else 0.0); _go.y = Game.terrain.height_at(_go.x, _go.z)
	if _film: _caption(p.weapons.data(id)); _same_crowd()
var _go := Vector3.ZERO
## For film: every gun and level meets the same crowd, so only the gun differs.
func _same_crowd() -> void:
	h.clear(); Game.director.process_mode = PROCESS_MODE_DISABLED; h.relaxed = false; var r := RandomNumberGenerator.new(); r.seed = 7
	for k in int(Game.arg("crowd", "340")):
		var i := h.spawn([0, 0, 0, 0, 1, 1, 1, 2, 3][k % 9], _post.x + r.randf_range(-16, 16), _post.z - 6.0 - 34.0 * r.randf())
		if i >= 0: h.rise[i] = 0.0
	_target = -1; _yaw = _face; _pitch = -0.1
var _cap: Label
func _caption(w: WeaponData) -> void:
	if _cap == null:
		var l := CanvasLayer.new(); l.layer = 60; add_child(l); _cap = Label.new(); l.add_child(_cap); _cap.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); _cap.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_cap.offset_top = -330; _cap.offset_bottom = -250; _cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _cap.add_theme_font_override("font", UI.black); _cap.add_theme_font_size_override("font_size", 58); _cap.add_theme_constant_override("outline_size", 18); _cap.add_theme_color_override("font_outline_color", UI.INK)
	var perk: String = w.perk(w.mk).get("name", ""); _cap.text = "%s  %s%s" % [w.name, WeaponData.mark(w.mk), "\n" + perk if perk != "" else ""]
	_cap.add_theme_color_override("font_color", UI.CREAM if w.mk < 3 else w.glow)
	_cap.modulate.a = 1.0; var tw := create_tween(); tw.tween_interval(1.5); tw.tween_property(_cap, "modulate:a", 0.0, 0.35)

func _physics_process(dt: float) -> void:
	if _t < 0.0 or not is_instance_valid(p): return
	_t += dt; _held += dt; _live += h.alive_count; _n += 1
	p.hp = p.max_hp; Game.build.town_hall.hp = Game.build.town_hall.max_hp()
	if _film:
		for x: Building in Game.build.buildings.values(): x.hp = x.max_hp()
	var g := int(_t / _secs)
	if g != _gun:
		_close()
		if g >= _guns.size(): set_physics_process(false); print("DONE fury=%.1f flood=%.1f" % [h.fury, Game.director.flood]); get_tree().quit(); return
		_gun = g; _open()
	var w := p.weapons.current_data()
	if w == null: return
	var eye := p.eye_pos()
	if not h.alive(_target) or _held > 1.4: _target = _pick(w) if not _film else _ahead(w); _held = 0.0
	var want_y := _face + sin(_t * 0.5) * 0.35; var want_p := -0.03; var on := false
	if h.alive(_target):
		var to := h.pos_of(_target) + h.vel_of(_target) * 0.06 + Vector3.UP * 0.25 - eye
		want_y = atan2(-to.x, -to.z); want_p = atan2(to.y, Vector2(to.x, to.z).length())
		if w.mode == "lob": want_p += clampf(Vector2(to.x, to.z).length() * 0.0045, 0.0, 0.3)
		on = absf(angle_difference(_yaw, want_y)) < 0.10
	if _film: on = h.alive(_target) and fmod(_t, _secs) > 0.25
	# A practised hand, not an aimbot: about a fifth of a second to settle on a new target.
	var k := 1.0 - exp(-9.0 * dt)
	_yaw = lerp_angle(_yaw, want_y, k); _pitch = lerpf(_pitch, want_p, k)
	p.bot_look(_yaw, _pitch); p.bot_fire(on if w.mode in ["auto", "spray", "arc", "burst"] else on and int(_t * 60.0) % 3 != 0)
	var side := Basis(Vector3.UP, _face) * Vector3.RIGHT; var go := _go + side * sin(_t * 0.7) * (1.5 if _film else 3.0) - p.global_position
	var near := h.find_target(p.global_position, 3.5)
	if h.alive(near) and not _film and not w.cat in ["shotgun", "spray"]: go = (p.global_position - h.pos_of(near)) * 2.0
	p.bot_move(Vector2(go.x, go.z).limit_length(1.0).rotated(_yaw))

## For film: the thick of the crowd straight ahead, never a straggler at the edge of the picture.
func _ahead(w: WeaponData) -> int:
	var far := 9.0 if w.range < 30.0 else (22.0 if w.mode in ["lob", "rocket"] else 14.0); var best := -1; var bn := -1.0
	for i in h.in_radius(_post + Vector3(sin(_t * 1.3) * far * 0.35, 0, -far), far * 0.45, 40):
		var n := float(h.count_in_radius(h.pos_of(i), 3.0)) + randf() * 3.0
		if n > bn: bn = n; best = i
	return best if best >= 0 else h.find_target(_post + Vector3(0, 0, -far), far * 0.9)

## Somebody in reach, preferring company around them when the gun hits more than one.
func _pick(w: WeaponData) -> int:
	var reach := minf(w.range * 0.9, 75.0); var many: bool = w.mode in ["lob", "rocket", "arc", "rail", "spray"] or int(w.p("pierce", 0)) > 1 or w.p("aoe", 0.0) > 0.0
	var first := h.find_target(p.global_position, reach)
	if not many or first < 0: return first
	var ids := h.in_radius(p.global_position, reach, 400); var best := first; var bn := -1.0; var ahead := p.aim_dir()
	for k in 14:
		if ids.is_empty(): break
		var i := ids[randi() % ids.size()]; var q := h.pos_of(i); var d := q.distance_to(p.global_position)
		if w.mode in ["lob", "rocket"] and d < 9.0: continue
		var n := h.count_in_radius(q, 4.0) + (3.0 if (q - p.global_position).normalized().dot(ahead) > 0.8 else 0.0)
		if n > bn: bn = n; best = i
	return best
