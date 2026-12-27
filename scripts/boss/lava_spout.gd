class_name LavaSpout extends Node3D
## A belly full of Lava Beans on their way through the air. Every machine draws them, the host lets each one into the horde where
## it comes down. From there on they are ordinary zombeans of the kind HordeManager.LAVA, which always run at the nearest player.
const SPREAD := 1.2  ## seconds from the first one out to the last
const HIGH := 13.0
var _from := Vector3.ZERO
var _to := PackedVector3Array()
var _air := PackedFloat32Array(); var _late := PackedFloat32Array(); var _down := PackedByteArray()
var _t := 0.0; var _left := 0
var _mm: MultiMesh

## Those on the ground. The ones in the air are not asked for: a burst is over long before the next.
static func count() -> int: return Game.horde.var_counts[HordeManager.LAVA] if Game.horde else 0
static func spray(from: Vector3, at: PackedVector2Array) -> void:
	if Game.bosses == null or at.is_empty(): return
	var s := LavaSpout.new(); s._from = from
	for k in at.size():
		s._to.append(Vector3(at[k].x, Game.terrain.height_at(at[k].x, at[k].y) if Game.terrain else 0.0, at[k].y))
		s._late.append(SPREAD * k / at.size()); s._air.append(1.1 + Vector2(at[k].x - from.x, at[k].y - from.z).length() * 0.014)
	s._left = at.size(); s._down.resize(at.size()); Game.bosses.add_child(s)

func _ready() -> void:
	var v := Game.horde.view if Game.horde else null
	if DisplayServer.get_name() == "headless" or v == null: return
	# The Runner of the horde itself, one step away from the finest: arms up, wide awake, in both variants at once.
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_custom_data = true; _mm.mesh = v._mm[HordeView.LEVELS + 1].mesh; _mm.instance_count = _to.size(); _mm.visible_instance_count = 0
	for k in _to.size(): _mm.set_instance_custom_data(k, Color(0, 0, fposmod(k * 0.618, 1.0), HordeManager.S_VAR_A | HordeManager.S_VAR_B | HordeManager.S_AWAKE | HordeManager.S_ATTACK))
	var i := MultiMeshInstance3D.new(); i.multimesh = _mm; i.material_override = v.mats[1][1]; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 200, 1200)); add_child(i)

func _physics_process(dt: float) -> void:
	_t += dt; var n := 0; var size := float(DB.tiers[1].scale) * float(DB.variants[HordeManager.LAVA].size)
	# A friend's own bodies are a moment behind: the picture stays until they are there.
	var stay := 0.0 if Net.is_host() else 0.15
	for k in _to.size():
		var u := (_t - _late[k]) / _air[k]
		if u < 0.0: continue
		if u >= 1.0 and _down[k] == 0:
			_down[k] = 1; _left -= 1; _land(k)
		if u >= 1.0 + stay / _air[k]: continue
		if _mm == null: continue
		u = minf(u, 1.0); var at := _from.lerp(_to[k], u) + Vector3.UP * (sin(u * PI) * HIGH * (0.7 + 0.6 * fposmod(k * 0.37, 1.0)))
		_mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, k * 2.4 + u * 7.0).scaled(Vector3.ONE * size * smoothstep(0.0, 0.12, u)), at)); n += 1
	if _mm: _mm.visible_instance_count = n
	if _left <= 0 and _t > SPREAD + 2.6: queue_free()

func _land(k: int) -> void:
	var at := _to[k]
	if Game.fx and k % 3 == 0: Game.fx.puff(at + Vector3.UP * 0.4, Vector3.UP * 1.5, 0.9, Color("#ff7a2e"), 0.4)
	if k % 24 == 0: Audio.play_at(&"spit_land", at, 0.0, 0.8)
	if not Net.is_host() or Game.horde == null or not GameState.active(): return
	var h := Game.horde; h.owned = true; var i := h.spawn(1, at.x, at.z, HordeManager.LAVA, 0); h.owned = false
	if i >= 0: h.stun_t[i] = 0.25
