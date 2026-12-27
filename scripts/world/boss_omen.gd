class_name BossOmen extends Node3D
## Boss time. The count stands at a gate until somebody rings, and nobody may miss that: night falls, a huge moon in the boss's
## colour rises over the enemy's end of the land, the ground cracks open from there to the village, and the very boss that
## waits stands in front of the moon as a dark shape. A sign, a roar and a light shake mark the moment; after that only a far
## roar and a flare in its eyes now and then. All of it goes when it is rung for, and the shape is gone before the real one stands.
## Every machine works it out from GameState.waiting(), so late joiners, saves and a new host need nothing sent.
## It is a picture: no body, no part in the horde. Sky and light: EnvironmentController.omen. Cracks: omen_at() in ground_common.
const SHADE := preload("res://assets/shaders/boss_shade.gdshader")
const GLARE := preload("res://assets/shaders/boss_glare.gdshader")
## col: the moon, the cracks and the tally. rise: degrees over the ground at which its head stands, seen from the hall.
const LOOK := {
	"hulk": {"col": Color("#3fb4ff"), "eye": Color("#ffd23f"), "rise": 24.0, "roar": &"miniboss_roar_hulk", "pitch": 0.85},
	"broodmother": {"col": Color("#9dff2e"), "eye": Color("#b6ff3a"), "rise": 23.0, "roar": &"miniboss_roar_broodmother", "pitch": 0.9},
	"burrower": {"col": Color("#ffe48a"), "eye": Color("#fff3b8"), "rise": 23.0, "roar": &"miniboss_roar_burrower", "pitch": 0.85},
	"juggler": {"col": Color("#ff5fc8"), "eye": Color("#ffd0ee"), "rise": 26.0, "roar": &"miniboss_roar_juggler", "pitch": 0.85},
	"poker": {"col": Color("#2fe08a"), "eye": Color("#ffd65a"), "rise": 25.0, "roar": &"miniboss_roar_poker", "pitch": 0.85},
	"dreadnought": {"col": Color("#ff9a2b"), "eye": Color("#ffb62e"), "rise": 25.0, "roar": &"miniboss_roar_dreadnought", "pitch": 0.9},
	"colossus": {"col": Color("#ff2f4d"), "eye": Color("#ffd23f"), "rise": 28.0, "roar": &"colossus_roar", "pitch": 0.9}}
## What glows on them besides the eyes: where the real one is soft, in the colour of its moon. Horn and crown make the outline and stay dark.
const SOFT: Array[String] = ["Sacs", "Heart", "Lamp"]
## Its legs are below the edge of the land: this share of it.
const SUNK := 0.28
const COME := 2.6
const GO := 0.8
## Seconds to the first reminder. Each one waits longer than the last, up to LATEST.
const REMIND := 50.0
const LATER := 25.0
const LATEST := 140.0

## 0..1: how far it has come up, and the night with it. The night leaves more slowly than the shape.
var rise := 0.0
var night := 0.0
var who: Array = []
var _on := false
var _known := false
var _t := 0.0
var _next := 0.0
var _wait := REMIND
var _flare := 0.0
var _tall := 60.0
var _foot := Vector3.ZERO
## Each: {root, head, yaw, size, at, k}
var _shapes: Array[Dictionary] = []
var _eyes: ShaderMaterial; var _soft: ShaderMaterial
var _halos: Array[MeshInstance3D] = []
var _ahead := {}

static func color_of(kind: String) -> Color: return LOOK.get(kind, LOOK.hulk).col
## Who waits at the gate the count stands at, the biggest first.
static func waiting_for() -> Array:
	if GameState.gates() >= GameState.boss_count(): return ["colossus"]
	var out := BossManager.who_at(GameState.gates()); out.sort_custom(func(a: String, b: String) -> bool: return _rank(a) > _rank(b))
	return out
static func _rank(k: String) -> int: return ["hulk", "burrower", "broodmother", "juggler", "poker", "dreadnought", "colossus"].find(k)
## The colour of whoever holds the count, while it is held.
static func color_now() -> Color: return color_of(waiting_for()[0])

func _ready() -> void:
	if Game.bosses: Game.bosses.miniboss_started.connect(_gone); Game.bosses.boss_started.connect(_gone)

func _process(dt: float) -> void:
	# A guest's world stands before the host has said what is going on in it.
	if Net.online and not Net.synced: return
	var on := GameState.waiting()
	if on != _on:
		_on = on
		if on: _come(not _known)
		elif not _shapes.is_empty() and Game.fx: Game.fx.shake(0.25)
	_known = true
	if not on and night <= 0.0: _look_ahead(); return
	_t += dt; rise = move_toward(rise, float(on), dt / (COME if on else GO)); night = move_toward(night, float(on), dt / (COME if on else GO * 3.0))
	if rise <= 0.0 and not on: _clear()
	_paint(); _breathe(dt)
	if not on: return
	_next -= dt
	if _next <= 0.0: _wait = minf(_wait + LATER, LATEST); _next = _wait; _remind()

func _exit_tree() -> void:
	for p: String in _ahead: ResourceLoader.load_threaded_get(p)
	_ahead.clear()

# ---------------------------------------------------------------- the moment

## quiet: it was like this before this machine got here (late join, loaded save). Then it simply stands there.
func _come(quiet: bool) -> void:
	who = waiting_for(); _clear(); _build(); _wait = REMIND; _next = _wait
	if quiet: rise = 1.0; night = 1.0; return
	rise = 0.0; _flare = 1.0; var l: Dictionary = LOOK[who[0]]
	if Game.hud: Game.hud.messages.boss_time(BossManager.next_names(), l.col)
	Audio.play(&"act_rise"); Audio.play(l.roar, -3.0, l.pitch)
	if Game.fx: Game.fx.shake(0.5)
	if Game.env: Game.env.flash(0.6, l.col)

func _remind() -> void:
	_flare = 1.0; var l: Dictionary = LOOK[who[0]]
	Audio.play(l.roar, -15.0, float(l.pitch) * 0.9)
	if Game.env: Game.env.flash(0.3, l.col)

## The real one is here. Never two of it, and the world may stand still for its entrance from this very frame on.
func _gone(_big: BigEnemy) -> void: rise = 0.0; _clear()

# ---------------------------------------------------------------- the picture

func _paint() -> void:
	var u := 1.0 - (1.0 - night) * (1.0 - night); var col := color_of(who[0])
	if Game.env: Game.env.omen_col = col; Game.env.omen_at = _foot + Vector3.UP * _tall * 0.60; Game.env.omen_r = _tall * 0.74; Game.env.omen = u
	if Game.terrain: Game.terrain.paint("omen", u); Game.terrain.paint("omen_col", EnvironmentController._v(col.srgb_to_linear()))

func _clear() -> void:
	for s in _shapes: s.root.queue_free()
	_shapes.clear(); _halos.clear(); _eyes = null; _soft = null

func _build() -> void:
	var l: Dictionary = LOOK[who[0]]; var far := 42.0 - Terrain.GATE_Z if Terrain.canyon() else Terrain.VALLEY_R + 24.0
	_foot = Vector3(0, Game.terrain.height_at(0, -far) if Game.terrain else 0.0, -far); _tall = maxf(40.0, far * tan(deg_to_rad(l.rise)) - _foot.y)
	var body := _material(l.col, 0.0); _eyes = _material(l.eye, 1.6); _soft = _material(l.col, 0.8)
	# Several come: the biggest in the middle, the others behind its shoulders. Two of a kind stand side by side.
	for i in who.size():
		var pair := who.size() == 2; var side := (-0.42 if i == 0 else 0.42) if pair else [0.0, -0.78, 0.78][mini(i, 2)] as float
		_stand(who[i], side, 1.0 if i == 0 else 0.82, body)

func _material(col: Color, glow: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = SHADE; var mist := (EnvironmentController.OMEN.fog as Color).srgb_to_linear().lerp(color_of(who[0]).srgb_to_linear(), EnvironmentController.DYED.fog) * 0.55
	m.set_shader_parameter("tint", EnvironmentController._v(col.srgb_to_linear())); m.set_shader_parameter("mist", EnvironmentController._v(mist)); m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("foot", _foot.y); m.set_shader_parameter("tall", _tall)
	return m

func _stand(kind: String, side: float, share: float, body: ShaderMaterial) -> void:
	var root := Node3D.new(); add_child(root); var model := ModelLib.make("boss/" + kind, Vector3(4, 8, 4)); root.add_child(model)
	var rig := {}
	for n in BigEnemy.PART_NAMES:
		var f := model.find_child(n, true, false) as Node3D
		if f: rig[n] = f
	# The parts may ship side by side: the face has to follow the head.
	for n: String in rig:
		var up: String = BigEnemy.PARENT.get(n, "")
		if rig.has(up) and rig[n].get_parent() != rig[up]: rig[n].reparent(rig[up], true)
	var top := 1.0
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.extra_cull_margin = 4.0
		for s in m.mesh.get_surface_count(): m.set_surface_override_material(s, null)
		m.material_override = {"eye": _eyes, "soft": _soft}.get(_what(m, model), body); top = maxf(top, (m.global_transform * m.mesh.get_aabb()).end.y)
	var size := _tall * share / (top * (1.0 - SUNK))
	root.position = _foot + Vector3(side * _tall * 1.3, -SUNK * size * top, -absf(side) * _tall * 0.3); root.rotation.y = PI; root.scale = Vector3.ONE * size
	if rig.has("Eyes"): _glare(rig.Eyes)
	_shapes.append({"root": root, "head": rig.get("Head"), "size": size, "at": root.position, "k": _shapes.size() * 1.7})

static func _what(m: Node, model: Node) -> String:
	while m != model:
		if m.name == &"Eyes": return "eye"
		if BigEnemy.PART_NAMES.has(String(m.name)): return "soft" if SOFT.has(String(m.name)) else ""
		m = m.get_parent()
	return ""

func _glare(eyes: Node3D) -> void:
	var box := AABB(); var first := true
	for m: MeshInstance3D in ([eyes] if eyes is MeshInstance3D else []) + eyes.find_children("*", "MeshInstance3D", true, false):
		var b := (eyes.global_transform.affine_inverse() * m.global_transform) * m.mesh.get_aabb(); box = b if first else box.merge(b); first = false
	var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(1.5, 0.9) * maxf(box.size.x, 0.2) * 1.5; q.mesh = qm; q.position = box.get_center(); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = GLARE; m.set_shader_parameter("tint", EnvironmentController._v((LOOK[who[0]].eye as Color).srgb_to_linear())); m.set_shader_parameter("lift", _tall * 0.16)
	q.material_override = m; q.extra_cull_margin = _tall; eyes.add_child(q); _halos.append(q)

func _breathe(dt: float) -> void:
	_flare = maxf(0.0, _flare - dt * 0.4)
	if _shapes.is_empty(): return
	var still := Settings.amount("shake") <= 0.0; var cam := get_viewport().get_camera_3d(); var up := 1.0 - pow(1.0 - rise, 3.0) if _on else rise * rise
	for s in _shapes:
		var t: float = 0.0 if still else _t + float(s.k); var r: Node3D = s.root
		r.position = s.at - Vector3.UP * _tall * 1.05 * (1.0 - up)
		r.scale = Vector3(1.0 + 0.012 * sin(t * 1.3), 1.0 + 0.02 * sin(t * 1.3 + 0.6), 1.0) * float(s.size); r.rotation.z = 0.022 * sin(t * 0.47)
		# It watches you.
		if s.head and cam: var to := cam.global_position - r.position; s.head.rotation.y = lerp_angle(s.head.rotation.y, clampf(atan2(to.x, to.z), -0.5, 0.5), minf(1.0, dt * 0.8))
	# A blink every few seconds, and the flare fades slowly: nothing here flickers.
	var shut := fposmod(_t, 7.1) < 0.14 and _t > 1.0; var power := 0.05 if shut else 1.6 + 0.25 * sin(_t * 0.9) + _flare * 2.4
	_eyes.set_shader_parameter("glow", power); _soft.set_shader_parameter("glow", 0.7 + 0.35 * sin(_t * 1.3) + _flare)
	for q in _halos: q.visible = int(Settings.get_v("detail")) > 0 and not shut; (q.material_override as ShaderMaterial).set_shader_parameter("power", 0.55 + 1.6 * _flare)

## The model comes from the disk while the last part of the way is still to go, so the moment itself does not stutter.
func _look_ahead() -> void:
	if Engine.get_process_frames() % 60 != 0 or GameState.phase != GameState.Phase.PLAYING or GameState.kills < GameState.cap() * 0.8: return
	var next: Array[String] = []
	for id: String in waiting_for(): for q: String in ["boss/" + id, BigEnemy.art(id)]: if not next.has(q): next.append(q)
	# The light one is the shape in the mist and what can be hit, the other one is what walks out of it.
	for q in next:
		var p := "res://assets/meshes/%s.glb" % q
		if _ahead.has(p) or ModelLib._scenes.has(q) or not ResourceLoader.exists(p): continue
		_ahead[p] = true; ResourceLoader.load_threaded_request(p)
