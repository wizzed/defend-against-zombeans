class_name ObjectivesView extends Node3D
## Everything one sees of the objectives: models, beams, plugs, the goods on a player's back, the friendly watch posts and
## the guardians. Runs on every machine from what Objectives knows; the shots of the posts only hurt on the host.
var sys: Objectives
var _nodes := {}          # uid -> {node, beam, sway}
var _packs := {}          # peer -> Node3D
var _posts: Array[Dictionary] = []
var _pulse := 0.0
var _t := 0.0
const BEAM := "shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 tint : source_color; uniform float power = 1.0;
varying float up;
void vertex() { up = clamp(VERTEX.y / 46.0 + 0.5, 0.0, 1.0); }
void fragment() {
	// Never a power of something below zero: one such pixel, and the bloom paints a white hole.
	float rim = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.001, 1.0), 1.5);
	ALBEDO = tint.rgb * power * rim * smoothstep(0.0, 0.02, up) * pow(clamp(1.0 - up, 0.0001, 1.0), 1.4) * (0.85 + 0.15 * sin(TIME * 2.0 - up * 30.0));
}"
## What one takes home gets the outline of everything harvestable.
const RIMS := {"wreck": "car_wreck_b", "fissure": "core_fissure", "crate": "scrap_crate", "bag": "scrap_crate", "raid": "flag_foe", "banner": "flag_foe"}
static var _shader: Shader

func _model(o: Dictionary) -> Node3D:
	var root := Node3D.new(); var m: Node3D
	match o.kind:
		"wreck": m = ModelLib.make("props/car_wreck_b", Vector3(2.7, 2, 4)); m.rotation.y = o.pos.x; var p := ModelLib.make("props/scrap_pile", Vector3.ONE * 2.0); p.position = Vector3(2.2, 0, 0.6); root.add_child(p); HarvestRim.wrap(p, "scrap_pile", Objectives.LOOKS[o.kind].color)
		"fissure": m = ModelLib.make("props/core_fissure", Vector3(3, 2, 3)); m.scale = Vector3.ONE * 1.35
		"raid": m = ModelLib.make("props/flag_foe", Vector3(1, 6, 1)); m.scale = Vector3.ONE * 1.75
		"banner": m = ModelLib.make("props/flag_foe", Vector3(1, 6, 1)); m.scale = Vector3.ONE * 1.2
		"crate": m = ModelLib.make("props/scrap_crate", Vector3(1.6, 1.6, 1.6)); m.scale = Vector3.ONE * 1.25
		"bag": m = ModelLib.make("props/scrap_crate", Vector3.ONE); m.scale = Vector3.ONE * 0.6
		"crater":
			m = MeshInstance3D.new(); (m as MeshInstance3D).mesh = Burrows.hole()
			for k in 5: var s := ModelLib.make("props/crater_spike", Vector3(1, 3, 1)); s.position = Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 5.0) * 4.4; s.rotation.y = k * 2.0; s.scale = Vector3.ONE * 0.42; root.add_child(s); HarvestRim.wrap(s, "crater_spike", Objectives.LOOKS.crater.color)
	root.add_child(m)
	if RIMS.has(o.kind): HarvestRim.wrap(m, RIMS[o.kind], Objectives.LOOKS[o.kind].color)
	if o.kind == "crate":
		# It came down on a parachute, which lies beside it.
		var c := MeshInstance3D.new(); var d := SphereMesh.new(); d.radius = 2.0; d.height = 1.5; d.is_hemisphere = true; d.radial_segments = 10; d.rings = 3; c.mesh = d; c.position = Vector3(2.6, -0.1, 0.8); c.rotation.z = 0.2
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color("e8423a"); mat.roughness = 0.9; c.material_override = mat; root.add_child(c)
	return root

func show_item(o: Dictionary, arrive: bool) -> void:
	drop(o.uid, true)
	var n := _model(o); n.position = o.pos; add_child(n)
	var beam: MeshInstance3D = null; var col: Color = Objectives.LOOKS[o.kind].color
	if _shader == null: _shader = Shader.new(); _shader.code = BEAM
	beam = MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.9; c.bottom_radius = 0.9; c.height = 46.0; c.radial_segments = 12; c.rings = 1; c.cap_top = false; c.cap_bottom = false; beam.mesh = c
	var m := ShaderMaterial.new(); m.shader = _shader; m.set_shader_parameter("tint", col); m.set_shader_parameter("power", 1.5 if o.zone < 0 else 0.8); beam.material_override = m
	beam.position = o.pos + Vector3.UP * 23.0; beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(beam)
	if o.kind == "bag": beam.scale = Vector3(0.5, 0.35, 0.5); beam.position = o.pos + Vector3.UP * 8.0
	_nodes[o.uid] = {"node": n, "beam": beam, "zone": o.zone, "kind": o.kind}
	beam.visible = lit(o); _nodes[o.uid].since = Time.get_ticks_msec() if arrive else -1_000_000
	if not arrive: return
	n.scale = Vector3.ONE * 0.01; var tw := n.create_tween()
	if o.kind == "crate":
		n.scale = Vector3.ONE; n.position.y += 40.0; tw.tween_property(n, "position:y", o.pos.y, 3.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	else: tw.tween_property(n, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if Game.fx: Game.fx.shockwave(o.pos, 6.0, col, 0.8)

func drop(uid: int, now := false) -> void:
	if not _nodes.has(uid): return
	var q: Dictionary = _nodes[uid]; _nodes.erase(uid); (q.beam as Node3D).queue_free()
	var n: Node3D = q.node
	if now: n.queue_free(); return
	var tw := n.create_tween(); tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN); tw.tween_callback(n.queue_free)

## Somebody finished it.
func finish(o: Dictionary, _peer: int) -> void:
	var col: Color = Objectives.LOOKS[o.kind].color; var q: Dictionary = _nodes.get(o.uid, {})
	if Game.fx: Game.fx.shockwave(o.pos, 7.0, col, 0.6); Game.fx.impact(o.pos + Vector3.UP * 1.5, col, 16)
	Audio.play_at(&"harvest", o.pos, 2.0)
	if q.is_empty(): return
	if not o.kind in ["raid", "banner"]: drop(o.uid); return
	# A banner topples.
	_nodes.erase(o.uid); (q.beam as Node3D).queue_free(); var n: Node3D = q.node; var tw := n.create_tween()
	tw.tween_property(n, "rotation:x", PI * 0.48, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		if Game.fx: Game.fx.puff(o.pos + Vector3(0, 0.4, 4), Vector3.UP, 1.3, Color(0.5, 0.4, 0.35), 0.7)
		Audio.play_at(&"build_place", o.pos))
	tw.tween_interval(1.2); tw.tween_property(n, "position:y", o.pos.y - 2.0, 0.8); tw.tween_callback(n.queue_free)
	# Ours goes up where a zone flag stood.
	if o.kind == "banner":
		var own := ModelLib.make("props/flag_home", Vector3(1, 5, 1)); own.position = o.pos; own.scale = Vector3.ONE * 0.01; add_child(own); var up := own.create_tween()
		up.tween_interval(1.6); up.tween_property(own, "scale", Vector3.ONE * 1.1, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Boards over a hole for as long as it stays shut.
func plugged(at: Vector3, seconds: float) -> void:
	var n := Node3D.new(); n.position = at + Vector3.UP * 0.35; add_child(n)
	var wood: Array[Color] = [Color("b5763f"), Color("c88a4e"), Color("8a5630")]
	for k in 5:
		var b := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = Vector3(6.6 - absf(k - 2.0) * 0.9, 0.22, 1.05); b.mesh = x; b.position = Vector3(0, 0.12 * (k % 2), (k - 2) * 1.15); b.rotation.y = 0.05 * (k % 3 - 1)
		var m := StandardMaterial3D.new(); m.albedo_color = wood[k % 3]; b.material_override = m; n.add_child(b)
	var tw := n.create_tween(); tw.tween_interval(maxf(0.1, seconds)); tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.4); tw.tween_callback(n.queue_free)

# ---------------------------------------------------------------- which of them shine

## Seconds a newcomer shows where it is.
const HELLO := 12
var _lit_t := 0.0
static func _steps_on() -> bool: return Game.hud != null and Game.hud.guide != null and Game.hud.guide.busy()
## Is it on the maps? The flags of a zone for whoever stands in it, those of the next one while the goal line asks for them, and
## nothing during the first steps.
func listed(o: Dictionary) -> bool:
	if _steps_on() and o.kind != "bag": return false
	return o.zone < 0 or o.zone == sys.near or (o.zone == sys.next_zone() and (Game.hud == null or Game.hud.goal.for_banners()))
## Is its beam on? What roves shines when it has just come, and for whoever is outside anyway. What you dropped always does.
func lit(o: Dictionary) -> bool:
	if not listed(o): return false
	if o.zone >= 0 or o.kind == "bag": return true
	var q: Dictionary = _nodes.get(o.uid, {})
	return (Game.hud != null and Game.hud.status != null and Game.hud.status.outside) or (Time.get_ticks_msec() - int(q.get("since", 0)) < HELLO * 1000)
func _process(dt: float) -> void:
	_lit_t -= dt
	if _lit_t > 0.0: return
	_lit_t = 0.3
	for uid: int in _nodes:
		var o: Dictionary = sys.items.get(uid, {}); var on := not o.is_empty() and lit(o); var b: Node3D = _nodes[uid].beam
		if b.visible != on: b.visible = on

# ---------------------------------------------------------------- what a taken zone hands over

## Mans the posts of the zones we own.
func zones(quiet: bool) -> void:
	_lit_t = 0.0
	var want := 0 if sys.taken < 1 else 2 if sys.taken < 3 else 4
	var w := Game.terrain.scenery.wall if Game.terrain and Game.terrain.scenery else null
	if w == null: return
	while _posts.size() > want: (_posts.pop_back().node as Node3D).queue_free()
	while _posts.size() < want:
		var p: Array = CanyonWall.POSTS[_posts.size()]; var at := w.ledge(p[0], p[1], p[2], 1.6)
		var s := ModelLib.make("characters/soldier_rifle", Vector3(0.7, 1.5, 0.7), Color("3f7fe0")); add_child(s); s.global_transform = Transform3D(Basis.IDENTITY, at.origin + Vector3.UP * 1.1); s.scale = Vector3.ONE * 1.5
		_posts.append({"node": s, "cd": 1.0 + _posts.size() * 0.4, "yaw": 0.0})
		if not quiet and Game.fx: Game.fx.beam(at.origin + Vector3.UP * 30.0, at.origin, Color("8fd14f"), 0.8, 1.2); Game.fx.shockwave(at.origin, 6.0, Color("8fd14f"), 0.8)
	if not quiet:
		for g in sys.guardians():
			if Game.fx: Game.fx.shockwave((g.node as Node3D).global_position, 20.0, Color("8fd14f"), 1.2)

func _physics_process(dt: float) -> void:
	if not GameState.active(): return
	_shoot(dt); _guard(dt); _show_packs()

func _shoot(dt: float) -> void:
	var h := Game.horde; var c: Dictionary = Objectives.cfg().sniper
	if h == null: return
	for p in _posts:
		var n: Node3D = p.node; p.cd -= dt
		n.rotation.y = lerp_angle(n.rotation.y, p.yaw, minf(1.0, dt * 6.0))
		if p.cd > 0.0: continue
		p.cd = 0.3
		var id := h.find_target(n.global_position, c.range, 0.0, HordeManager.Mode.STRONGEST)
		if not h.alive(id): continue
		var to := h.pos_of(id); p.yaw = atan2(-(to.x - n.global_position.x), -(to.z - n.global_position.z)); p.cd = float(c.every) * randf_range(0.9, 1.1)
		if Game.fx: Game.fx.tracer(n.global_position + Vector3.UP * 1.3, to, Color("ffe27a"), 0.22); Game.fx.impact(to, Color("ffe27a"), 4)
		Audio.play_at(&"fire_carbine", n.global_position, -8.0, 0.8)
		h.damage(id, float(c.damage[clampi((Game.siren.level if Game.siren else 1) - 1, 0, 5)]), 0, HordeManager.Src.UNIT, 0, 0.6)

## An awake guardian looks around every few seconds, and whoever is under its eyes slows down.
func _guard(dt: float) -> void:
	_pulse -= dt
	if _pulse > 0.0: return
	var c: Dictionary = Objectives.cfg().guardian; _pulse = float(c.every)
	if Game.horde == null or Game.horde.relaxed: return
	for g in sys.guardians():
		var at := Vector3(g.x, 0, g.z); at.y = Game.terrain.height_at(at.x, at.z)
		if Game.horde.count_in_radius(at, c.radius) == 0: continue
		if Game.fx: Game.fx.shockwave(at + Vector3.UP * 0.5, c.radius, Color("8fd14f"), 1.0)
		if Net.is_host(): Game.horde.slow_area(at, c.radius, c.slow, c.slow_time)

## Goods ride on the back, for everybody to see. Your own are on the HUD.
func _show_packs() -> void:
	for peer: int in _packs.keys():
		if sys.load_of(peer).is_empty() or not is_instance_valid(Game.players.get(peer)): (_packs[peer] as Node3D).queue_free(); _packs.erase(peer)
	for peer: int in sys.carried:
		if peer == Net.my_id() or sys.load_of(peer).is_empty() or not is_instance_valid(Game.players.get(peer)): continue
		if not _packs.has(peer): var n := ModelLib.make("props/scrap_crate", Vector3.ONE); n.scale = Vector3.ONE * (0.75 if sys.load_of(peer).has("crate") else 0.42); add_child(n); _packs[peer] = n
		var who: Node3D = Game.players[peer]; var pack: Node3D = _packs[peer]
		pack.global_position = who.global_position + who.global_basis.z * 0.5 + Vector3.UP * 0.8; pack.rotation.y = who.global_rotation.y
