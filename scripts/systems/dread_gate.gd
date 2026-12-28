class_name DreadGate extends Node3D
## The enemy's end of the canyon: three gates on the hill and the Evil Towers that guard them.
## The towers cannot be destroyed. They hit players, units and buildings that come too close, and past the
## dread line their bolts never miss, so nobody camps the gates. The veil itself lives in HordeManager.veil_z.
##
## Every shot tells the same story, so it can be learned: the skull turns to you, its eyes flare while a line crawls
## from the tower to your feet, then the bolt flies and the disc under it fills up. South of the dread line, leaving the
## disc saves you. North of it the disc is spiked and comes along.
## Host picks targets and deals damage; every machine draws the aim and flies the bolts it is told about.
## One between the gates on the ground, and one in front of each cliff.
static func spots() -> Array[Vector2]:
	var a := Terrain.DREAD - 8.0; var b := Terrain.DREAD - 14.0
	return [Vector2(-38, a), Vector2(-14, b), Vector2(14, b), Vector2(38, a)]
## Short of FRONT_MAX by a hair: a finished front line is safe, anything built ahead of it is not.
const RANGE := 41.0
const SIGHT := 90.0
## Seconds between two shots of one tower, aiming included, and how much of it is aiming.
const EVERY := 1.25
const AIM := 0.75
## Stay past the line and they stop being patient: down to these after WRATH seconds.
const EVERY_ANGRY := 0.7
const AIM_ANGRY := 0.35
var _own := GameState.rolls(["dread"])
const WRATH := 6.0
const SPEED := 46.0
const HURT := 42.0
const WRECK := 260.0
const BLAST := 3.2
const RED := Color("#ff2d5e")
const HALO := 5.5

## Each: {node, head, rest, muzzle, eye, halo, cd, yaw, pitch, kick, len, t, peer, to, line, ring}. len > 0 while aiming.
var towers: Array[Dictionary] = []
## Each: {mat, light, power, since}
var gates: Array[Dictionary] = []
var fallen := false
var _bolts: Array[Dictionary] = []
## Peer -> seconds spent past the line. Host only.
var _wrath := {}
var _warn := 0.0
var _told := 0.0
var _heat := 0.0
var _fog := 0.0
var _line: MeshInstance3D

func _enter_tree() -> void: Game.dread = self
func _exit_tree() -> void:
	if Game.dread == self: Game.dread = null

func _ready() -> void:
	for q: Vector3 in Land.portals():
		var x := q.x
		var g := ModelLib.make("dread/dread_gate", Vector3(32, 18, 6), Color("3a2b45")); add_child(g)
		# Models face -Z; the fortress looks south at the village.
		g.position = Vector3(x, _y(x * 0.84, Terrain.GATE_Z) - 0.6 + q.y, Terrain.GATE_Z - (7.0 if q.y == 0.0 else 12.0)); g.rotation.y = PI; g.scale = Vector3.ONE * q.z
		var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/portal.gdshader"); m.set_shader_parameter("open", 0.0)
		var p := g.find_child("Portal", true, false) as MeshInstance3D
		if p: p.material_override = m
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.25, 0.6); l.omni_range = 26.0; l.light_energy = 0.0; l.shadow_enabled = false
		add_child(l); l.position = g.position + Vector3(0, 5.5, 5.0)
		gates.append({"mat": m, "light": l, "power": 0.0, "since": 9.0, "wide": 0.0})
		if q.y == 0.0: _solid(g.position + Vector3(0, 9, 0), Vector3(33.4, 20, 6))
	var list := spots()
	for i in list.size():
		var at := list[i]; var n := ModelLib.make("dread/evil_tower", Vector3(5, 16, 5), Color("3a2b45")); add_child(n)
		n.position = Vector3(at.x, _y(at.x, at.y) - 0.3, at.y); n.scale = Vector3.ONE * 1.15
		var h := n.find_child("Head", true, false) as Node3D; var m := n.find_child("Muzzle", true, false) as Node3D
		if h: h.rotation.y = PI
		var head: Node3D = h if h else n
		towers.append({"node": n, "head": head, "rest": head.position, "muzzle": m if m else n, "eye": n.find_child("Eye", true, false), "halo": _halo(head),
			"cd": 0.3 * i, "yaw": PI, "pitch": 0.0, "kick": 0.0, "len": 0.0, "t": 0.0, "peer": 0, "to": Vector3.ZERO, "line": null, "ring": null})
		_solid(n.position + Vector3(0, 7, 0), Vector3(4.4, 14, 4.4))
		if Game.horde: Game.horde.nav.add_cost(n.position, 4.0, 30.0)
	_build_line()
	GameState.phase_changed.connect(_on_phase)

func _y(x: float, z: float) -> float: return Game.terrain.height_at(x, z) if Game.terrain else 0.0
func _solid(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; var s := CollisionShape3D.new(); var x := BoxShape3D.new()
	x.size = size; s.shape = x; b.add_child(s); b.position = at; add_child(b)

## One flare across both eye sockets, readable from the far end of the canyon.
func _halo(head: Node3D) -> MeshInstance3D:
	var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2.ONE * HALO; q.mesh = qm; q.position = Vector3(0, 0.25, -1.9)
	var m := ShaderMaterial.new(); m.shader = BigEnemy._halo_shader(); m.set_shader_parameter("tint", RED); m.set_shader_parameter("lift", 1.6); m.set_shader_parameter("power", 0.0)
	q.material_override = m; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visible = false; head.add_child(q)
	return q

## A band of ember light on the ground: beyond here they do not miss.
func _build_line() -> void:
	var s := BuildBorder.Strip.new(); s.line(Vector2(-Terrain.HALF_W + 1, Terrain.DREAD), Vector2(Terrain.HALF_W - 1, Terrain.DREAD), 0.8, 3.2)
	_line = MeshInstance3D.new(); _line.mesh = s.commit(); var m := ShaderMaterial.new(); m.shader = BuildBorder.SHADER
	m.set_shader_parameter("energy", 1.3); m.set_shader_parameter("heat", 1.0); m.set_shader_parameter("cover", 0.0)
	_line.material_override = m; _line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_line)

## The portals stay sealed while the horde still holds land to climb out of. Only the middle one opens for a boss.
func _is_open(g: int) -> bool:
	if Game.director == null or not Game.director.on_land(): return true
	@warning_ignore("integer_division") return g == (Terrain.GATES.size() - 1) / 2 and Game.bosses != null and (GameState.waiting() or Game.bosses.fighting())

## Something came through gate g (0 west, 1 middle, 2 east): the surface ripples and the arch lights up.
func splash(g: int, power: float) -> void:
	if g < 0 or g >= gates.size() or fallen: return
	var o := gates[g]
	o.power = minf(1.0, maxf(o.power * exp(-o.since * 2.0), power))
	# A steady stream keeps one long ripple going instead of restarting it every frame.
	if o.since > 0.22: o.since = 0.0

func _on_phase(p: GameState.Phase) -> void:
	if p == GameState.Phase.BOSS: _line.hide()  # They are blind now, and the ground it lies on is gone.
	if p == GameState.Phase.VICTORY and not fallen: _fall()

## The Colossus is dead: the portals slam shut, the towers go dark and sink into the hill.
func _fall() -> void:
	fallen = true; _line.hide()
	for o in _bolts: _drop(o, "ring")
	_bolts.clear()
	for g in gates:
		var mat: ShaderMaterial = g.mat; var seal := create_tween()
		seal.tween_method(func(v: float) -> void: mat.set_shader_parameter("open", v), 1.0, 0.0, 1.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	for t in towers:
		_rest(t); t.halo.hide()
		if t.eye: (t.eye as MeshInstance3D).set_instance_shader_parameter(&"tint", Color(0.08, 0.05, 0.08))
		var n: Node3D = t.node; var tw := create_tween().set_parallel()
		tw.tween_property(n, "rotation", Vector3(randf_range(-0.5, 0.5), n.rotation.y, randf_range(-0.6, 0.6)), 3.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(randf() * 1.5)
		tw.tween_property(n, "position:y", n.position.y - 9.0, 3.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(randf() * 1.5)
		if Game.fx: Game.fx.explosion(n.position + Vector3.UP * 8.0, 6.0, &"fire")

static func _drop(o: Dictionary, k: String) -> void:
	if o[k] and is_instance_valid(o[k]): o[k].queue_free()
	o[k] = null
## Stop aiming.
func _rest(t: Dictionary) -> void: t.len = 0.0; _drop(t, "line"); _drop(t, "ring")

# ---------------------------------------------------------------- guard duty

func _physics_process(dt: float) -> void:
	_fly(dt); _aim(dt)
	if fallen or not Net.is_host() or not GameState.active(): return
	# The Siren's blast blinded them, and the last fight belongs to one monster.
	if Game.bosses and Game.bosses.finale != BossManager.Finale.NONE: return
	for id: int in Game.players:
		var p: Node3D = Game.players[id]
		if is_instance_valid(p) and p.is_inside_tree(): _wrath[id] = clampf(_wrath.get(id, 0.0) + (dt if p.global_position.z < Terrain.DREAD and _target(id) else -dt * 2.0), 0.0, WRATH)
	# Relax Mode is a ceasefire up to the line. Step over it and that is on you.
	var calm := Game.siren == null or Game.siren.relaxed
	for i in towers.size():
		var t := towers[i]
		if t.len > 0.0: continue
		t.cd -= dt
		if t.cd > 0.0: continue
		var hit := _pick(t.node.position, calm)
		if hit.is_empty(): t.cd = 0.25; continue
		var w: float = _wrath.get(hit.peer, 0.0) / WRATH; var aim := lerpf(AIM, AIM_ANGRY, w)
		t.cd = (lerpf(EVERY, EVERY_ANGRY, w) - aim) * _own.randf_range(0.8, 1.3)
		if Game.objectives and hit.pos.z > Terrain.DREAD: t.cd = (t.cd + aim) * Game.objectives.tower_rest() - aim
		Net.broadcast(&"dread", &"ev_aim", [i, hit.pos, hit.peer, aim])

static func _target(id: int) -> Node3D:
	var p = Game.players.get(id)
	return p if is_instance_valid(p) and p.is_inside_tree() and not p.get("downed") and not p.get("dead") and not _spared(id, p) else null
## Whoever lets the village run itself cannot be hurt, so the towers do not bother. Only the host knows this about somebody else.
static func _spared(id: int, p: Node3D) -> bool:
	if p.has_method(&"left_alone"): return p.left_alone()
	return Game.auto != null and Game.auto.running() and float(Game.auto._others.get(id, 0.0)) >= Game.auto.REST_AFTER
## Where a bolt fired now would land if they keep walking.
static func _lead(p: Node3D, from: Vector3) -> Vector3:
	var v: Vector3 = p.velocity if p is CharacterBody3D else Vector3.ZERO
	return p.global_position + Vector3.UP * 0.8 + v * Vector3(1, 0, 1) * (Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length() / SPEED) * 0.6

## Players first, then whoever fights for them, then what they built.
func _pick(from: Vector3, calm: bool) -> Dictionary:
	var best := {}; var bd := RANGE
	for id: int in Game.players:
		var p := _target(id)
		if p == null: continue
		var d := Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length()
		if d < bd and (not calm or p.global_position.z < Terrain.DREAD): bd = d; best = {"pos": _lead(p, from), "peer": id}
	if not best.is_empty() or calm: return best
	if Game.units:
		for s: Vector3 in Game.units.soldier_positions():
			var d := Vector2(s.x - from.x, s.z - from.z).length()
			if d < bd: bd = d; best = {"pos": s + Vector3.UP * 0.6, "peer": 0}
	if not best.is_empty(): return best
	if Game.build:
		for b: Building in Game.build.in_radius(from, RANGE):
			if b.dead: continue
			var d := Vector2(b.position.x - from.x, b.position.z - from.z).length()
			if d < bd: bd = d; best = {"pos": b.position + Vector3.UP, "peer": 0}
	return best

## Every machine: tower i starts to aim. The shot itself is a second event, so nobody sees a bolt without a warning.
func ev_aim(i: int, to: Vector3, peer: int, seconds: float) -> void:
	if i < 0 or i >= towers.size() or fallen: return
	var t := towers[i]; _rest(t)
	t.len = seconds; t.t = 0.0; t.peer = peer; t.to = to
	t.line = GroundWarn.lane(self, _foot(t, to), to, 0.42, 0.0, RED); t.ring = GroundWarn.disc(self, to, BLAST, 0.0, RED)
	_say(&"dread_charge", &"", t.muzzle.global_position, 0.0, 1.0)

func _foot(t: Dictionary, to: Vector3) -> Vector3:
	var from: Vector3 = t.node.position
	return from + Vector3(to.x - from.x, 0, to.z - from.z).normalized() * 3.6

func _aim(dt: float) -> void:
	for i in towers.size():
		var t := towers[i]
		if t.len <= 0.0: continue
		t.t += dt
		var p: Node3D = _target(t.peer) if t.peer > 0 else null
		if p: t.to = _lead(p, t.muzzle.global_position)
		t.line.span(_foot(t, t.to), t.to); t.line.set_fill(minf(t.t / t.len, 1.0)); t.ring.span(t.to, t.to)
		t.ring.set_locked(p != null and p.global_position.z < Terrain.DREAD)
		# Whoever it wanted is down or gone: lower the head again.
		if (t.peer > 0 and p == null) or t.t > t.len + 0.6: _rest(t)
		elif Net.is_host() and t.t >= t.len: Net.broadcast(&"dread", &"ev_bolt", [i, t.to, t.peer])

func ev_bolt(i: int, to: Vector3, peer: int) -> void:
	if i < 0 or i >= towers.size() or fallen: return
	var t := towers[i]; var from: Vector3 = t.muzzle.global_position
	_drop(t, "line"); var ring: GroundWarn = t.ring if t.ring else GroundWarn.disc(self, to, BLAST, 0.0, RED)
	t.ring = null; t.len = 0.0; t.to = to; t.kick = 1.0; ring.span(to, to)
	_bolts.append({"a": from, "b": to, "p": from, "peer": peer, "t": 0.0, "d": maxf(0.15, from.distance_to(to) / SPEED), "ring": ring, "i": i})
	if Game.fx: Game.fx.muzzle(from, from.direction_to(to), 3.2, RED)
	_say(&"dread_shot", &"fire_arccannon", from, 4.0, randf_range(0.5, 0.6))

## The Sound lane's own files when they are in, the old stand-ins until then.
func _say(want: StringName, old: StringName, at: Vector3, db: float, pitch: float) -> void:
	if Audio.has(want): Audio.play_at(want, at, db, Audio.dice.randf_range(0.95, 1.05))
	elif old != &"": Audio.play_at(old, at, db, pitch)

func _fly(dt: float) -> void:
	var i := 0
	while i < _bolts.size():
		var o := _bolts[i]; o.t += dt; var chased := false
		# Past the line there is no dodging.
		if o.peer > 0:
			var p := _target(o.peer)
			if p and p.global_position.z < Terrain.DREAD: o.b = p.global_position + Vector3.UP * 0.8; chased = true
		var u := minf(o.t / o.d, 1.0); var q: Vector3 = (o.a as Vector3).lerp(o.b, u); q.y += sin(u * PI) * 1.6
		if Game.fx: Game.fx.tracer(o.p, q, RED, 0.34); Game.fx.puff(q, Vector3.UP * 0.4, 0.55, Color("#7a1f5a"), 0.45, 0.6)
		o.p = q
		if o.ring: o.ring.span(o.b, o.b); o.ring.set_fill(u); o.ring.set_locked(chased)
		if u < 1.0: i += 1; continue
		_drop(o, "ring")
		_bolts[i] = _bolts[-1]; _bolts.pop_back()
		if Game.fx: Game.fx.explosion(o.b, BLAST, &"fire"); Game.fx.shockwave(o.b, BLAST * 1.6, RED, 0.4)
		_say(&"dread_hit", &"explosion_medium", o.b, 0.0, 1.2)
		_blame(o)
		if Net.is_host():
			if Game.horde: Game.horde.hurt_attractors(o.b, BLAST, HURT, &"hit")
			if Game.build: Game.build.damage_area(o.b, BLAST, WRECK, &"boss")

## If that one hit the player on this machine, say who it was and draw the way back to the skull.
func _blame(o: Dictionary) -> void:
	var p := Game.player
	if p == null or p.get("downed") or p.left_alone() or p.global_position.distance_to(o.b) > BLAST + 0.6: return
	if Game.fx: Game.fx.beam(towers[o.i].muzzle.global_position, p.global_position + Vector3.UP * 0.9, RED, 0.16, 0.3)
	if _told <= 0.0 and Game.hud:
		_told = 5.0
		Game.hud.toast("Dread Towers never miss up here" if p.global_position.z < Terrain.DREAD else "A Dread Tower hit you. Leave the red circle", RED)

func save_state() -> Array: return towers.map(func(t: Dictionary) -> float: return t.cd)
func save_apply(s: Array) -> void:
	for i in mini(s.size(), towers.size()): towers[i].cd = s[i]

# ---------------------------------------------------------------- looks

func _process(dt: float) -> void:
	var s := Game.siren; var loud := 0.0 if s == null or s.relaxed or fallen else clampf(s.effective() / 400.0, 0.12, 1.0)
	_heat = lerpf(_heat, loud, minf(1.0, dt))
	for i in gates.size():
		var g := gates[i]; g.since += dt
		if not fallen:
			var want := float(_is_open(i))
			if g.wide != want: g.wide = move_toward(g.wide, want, dt * 0.7); g.mat.set_shader_parameter("open", smoothstep(0.0, 1.0, g.wide))
		g.mat.set_shader_parameter("heat", _heat); g.mat.set_shader_parameter("since", g.since); g.mat.set_shader_parameter("splash", g.power)
		g.light.light_energy = lerpf(g.light.light_energy, 0.0 if fallen else 1.2 * _heat * g.wide + 5.0 * g.power * exp(-g.since * 3.0), minf(1.0, dt * 12.0))
	if not fallen:
		for t in towers: _face(t, dt)
	_fog -= dt
	if _fog <= 0.0 and Game.fx and _heat > 0.05:
		_fog = lerpf(0.4, 0.12, _heat); var x: float = (randi() % 3 - 1) * 33.3 + randf_range(-7, 7)
		Game.fx.puff(Vector3(x, _y(x, Terrain.GATE_Z) + 0.4, Terrain.GATE_Z - 3.0), Vector3(randf_range(-1, 1), 0.5, 4.5), randf_range(0.8, 1.7), Color("#4a1f52"), 2.0, 0.15, 0.8)
	_warn -= dt; _told -= dt
	var p := Game.player
	if p and not fallen and _warn <= 0.0 and GameState.active() and p.global_position.z < Terrain.FRONT_MAX - 2.0 and not p.left_alone():
		_warn = 14.0
		if Game.hud: Game.hud.toast("The Dread Towers can see you" if p.global_position.z > Terrain.DREAD else "Too close to the gates. Fall back", RED)

## The skulls follow whoever is nearest long before they may shoot; bored ones sweep the hill.
func _face(t: Dictionary, dt: float) -> void:
	var h: Node3D = t.head; var from: Vector3 = t.muzzle.global_position; var to := Vector3.INF; var aim: float = minf(t.t / t.len, 1.0) if t.len > 0.0 else 0.0
	if t.len > 0.0: to = t.to
	else:
		var bd := SIGHT
		for id: int in Game.players:
			var p := _target(id)
			if p and p.global_position.distance_to(from) < bd: bd = p.global_position.distance_to(from); to = p.global_position + Vector3.UP
	var yaw := PI + sin(Time.get_ticks_msec() * 0.0004 + t.node.position.x) * 0.7; var pitch := -0.12
	if to != Vector3.INF:
		var c := h.global_position
		yaw = atan2(-(to.x - c.x), -(to.z - c.z)); pitch = clampf(atan2(to.y - c.y, Vector2(to.x - c.x, to.z - c.z).length()), -0.7, 0.3)
	var k := 1.0 - exp(-dt * (14.0 if t.len > 0.0 else 4.0))
	t.yaw = lerp_angle(t.yaw, yaw, k); t.pitch = lerpf(t.pitch, pitch, k); t.kick = maxf(0.0, t.kick - dt * 3.0)
	# Draws back and trembles, then the whole head snaps.
	var jolt: float = aim * aim * 0.05
	h.rotation = Vector3(t.pitch + t.kick * 0.35 + randf_range(-jolt, jolt), t.yaw + randf_range(-jolt, jolt), 0)
	h.position = (t.rest as Vector3) + Basis(Vector3.UP, t.yaw) * Vector3(0, 0, 0.5 * aim + 1.1 * t.kick * t.kick)
	var glow: float = maxf(aim, t.kick)
	t.halo.visible = glow > 0.02; t.halo.scale = Vector3.ONE * (0.35 + 0.85 * glow)
	(t.halo.material_override as ShaderMaterial).set_shader_parameter("power", 1.7 * glow * glow)
	if t.eye: (t.eye as MeshInstance3D).set_instance_shader_parameter(&"flash", glow)
