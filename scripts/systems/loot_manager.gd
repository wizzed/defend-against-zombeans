class_name LootManager extends Node3D
## Pooled drops, at most 400 visible; overflow is banked directly.
## The host owns every drop and decides who gets it. Clients mirror the slots by index.
## Resting drops cost nothing per frame: spin, bob and the pop-out arc all run in the shader.
const MAX := 400
const LIFE := 45.0
const LATE := 0.5
const FLY := 0.38
const ARC := 0.5
const KEYS: Array[String] = ["usd"]
## One MultiMesh per look: a coin, and a stack of them for big piles.
const MODELS: Array[String] = ["props/coin", "props/coin_stack"]
const STACK := 1
const STACK_AT := 400.0
const TINT: Array[Color] = [Color("#ffc93c"), Color("#ffc93c")]
const SOUNDS: Array[StringName] = [&"coin"]
enum { FREE, REST, HOMING, CLAIMED }

const CODE := """
shader_type spatial;
render_mode diffuse_lambert_wrap;
// INSTANCE_CUSTOM: x = birth time, y = 1 resting / 0 carried, z = size, w = phase
uniform float now = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float use_tint = 0.0;
uniform float glow = 0.0;
varying float rim_k;
void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float rest = INSTANCE_CUSTOM.y;
	float a = now * mix(9.0, 2.6, rest) + INSTANCE_CUSTOM.w * 6.283;
	float k = clamp(age / 0.5, 0.0, 1.0);
	float pop = 1.0 + 0.35 * (1.0 - clamp(age * 3.0, 0.0, 1.0)) * rest;
	vec3 v = VERTEX * INSTANCE_CUSTOM.z * pop;
	float s = sin(a), c = cos(a);
	v.xz = vec2(c * v.x + s * v.z, -s * v.x + c * v.z);
	NORMAL.xz = vec2(c * NORMAL.x + s * NORMAL.z, -s * NORMAL.x + c * NORMAL.z);
	v.y += rest * (k * (1.0 - k) * 6.0 + 0.10 * sin(now * 2.4 + INSTANCE_CUSTOM.w * 9.0) * k);
	VERTEX = v;
}
void fragment() {
	vec3 c = mix(COLOR.rgb, tint, use_tint);
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = c; ROUGHNESS = 0.35; METALLIC = 0.15;
	EMISSION = c * (0.22 + glow * (0.7 + 0.3 * sin(now * 5.0))) + tint * r * 0.7;
}
"""

var state := PackedByteArray(); var res := PackedByteArray(); var look := PackedByteArray()
var amount := PackedFloat32Array()
var pos := PackedVector3Array(); var _from := PackedVector3Array(); var _goal := PackedVector3Array()
var born := PackedFloat32Array(); var _fly := PackedFloat32Array(); var _phase := PackedFloat32Array(); var _size := PackedFloat32Array()
var _to := PackedInt32Array(); var _key := PackedInt32Array(); var _at := PackedInt32Array()
## Slots per look; the index in the list is the MultiMesh instance.
var _dense: Array[PackedInt32Array] = []
var _homing := PackedInt32Array()
var _free := PackedInt32Array()
## 2 m cell and resource -> slot, for merging.
var _cell: Dictionary[int, int] = {}
var _mm: Array[MultiMesh] = []; var _mats: Array[ShaderMaterial] = []
var _bank := PackedFloat32Array([0])
## Picked up outside and not yet on that player's back: peer -> gold.
var _pockets := {}; var _t_pack := 0.0
var _t := 0.0; var _t_scan := 0.0; var _t_bank := 0.0; var _t_net := 0.0; var _t_snd := 0.0
var _streak := 0; var _t_streak := 0.0
var _net_new := PackedInt32Array(); var _net_gone := PackedInt32Array()

func _enter_tree() -> void: Game.loot = self; _luck = GameState.rolls(["luck", GameState.kills])
var _luck := RandomNumberGenerator.new()
func _exit_tree() -> void:
	if Game.loot == self: Game.loot = null

func _ready() -> void:
	for a in [state, res, look, amount, pos, _from, _goal, born, _fly, _phase, _size, _to, _key, _at]: a.resize(MAX)
	for i in range(MAX - 1, -1, -1): _free.append(i)
	var sh := Shader.new(); sh.code = CODE
	for r in MODELS.size():
		_dense.append(PackedInt32Array())
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
		var real := ModelLib.has_model(MODELS[r])
		mm.mesh = (ModelLib.mesh(MODELS[r]).duplicate() if real else _stand_in(r)) as Mesh
		mm.instance_count = MAX; mm.visible_instance_count = 0
		# Same look as the shared materials, but spinning in the shader.
		for f in mm.mesh.get_surface_count():
			var m := ShaderMaterial.new(); m.shader = sh
			var lit := mm.mesh.surface_get_material(f) == ModelLib.material("M_glow")
			m.set_shader_parameter("tint", TINT[r]); m.set_shader_parameter("use_tint", 0.0 if real else 1.0)
			m.set_shader_parameter("glow", 1.8 if lit else 0.0)
			mm.mesh.surface_set_material(f, m); _mats.append(m)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
		mi.custom_aabb = Land.box(-20, 80)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi); _mm.append(mm)

func _stand_in(r: int) -> Mesh:
	var c := CylinderMesh.new(); c.top_radius = 0.28; c.bottom_radius = 0.28; c.height = 0.1; c.radial_segments = 12; return c

# ---------------------------------------------------------------- drops

## What a kill pays that does not count, because a boss is due (GameState.cap).
const HELD_PAY := 0.2
## Host only. Called for every zombie death, up to 1,500 times a second.
func on_kill(tier: int, at: Vector3, _variant: int, _src: int, _peer: int, share := 1.0, grade := 0, many := 1) -> void:
	if not Net.is_host(): return
	var d := DB.tiers[tier]
	var usd := float(d.usd) * many * HordeManager.GRADE_PAY[grade] * share * Boons.pay(_src) * (Game.boons.streak_pay(_src, _peer) if Game.boons else 1.0)
	var b := Game.build
	if Game.siren: usd *= Game.siren.usd_mult()
	# While the counter is held nobody gets rich by waiting.
	if GameState.full(): usd *= HELD_PAY
	if b: usd *= 1.0 + b.usd_bonus(at) + b.pay_bonus(at)
	# Now and then a lucky one. Sleepers shot from inside keep their small share of the luck too.
	if _luck.randf() < d.lucky * Boons.mult(&"lucky") * minf(share, 1.0) * HordeManager.GRADE_LUCK[grade]:
		usd *= lucky_pays()
		if Game.fx: Game.fx.glint(at + Vector3.UP, "usd")
	_spawn(at, 0, usd)
static func lucky_pays() -> float: return float(DB.lucky_pays)

## Host only. Boss rewards, crates and the like.
func drop(at: Vector3, r: String, n: int) -> void:
	var k := KEYS.find(r)
	# Payouts scatter around a boss on a hillside. A coin under the turf would keep a drone digging forever.
	if Game.terrain: at.y = Game.terrain.height_at(at.x, at.z)
	if Net.is_host() and k >= 0 and n > 0: _spawn(at, k, n)

func _spawn(at: Vector3, r: int, n: float) -> void:
	# The fuller the field, the coarser the merging.
	var q := 1 if _free.size() > 280 else (2 if _free.size() > 120 else 4)
	var key := (int((at.z + Land.half) * 0.5) / q * q * Land.n + int((at.x + Land.half) * 0.5) / q * q) * 4 + r
	var i: int = _cell.get(key, -1)
	if i >= 0:
		amount[i] += n
		var s := size_for(r, amount[i])
		# A growing pile only needs a redraw when it looks different.
		if r == 0 and look[i] == 0 and amount[i] >= STACK_AT: _unlist(i); _size[i] = s; _list(i, STACK)
		elif s > _size[i] + 0.04: _size[i] = s; _write(i)
		return
	if _free.is_empty(): _bank[r] += n; return
	i = _free[-1]; _free.resize(_free.size() - 1)
	var a := randf() * TAU; var out := randf_range(0.3, 1.1)
	_put(i, r, n, Vector3(at.x + cos(a) * out, at.y + 0.25, at.z + sin(a) * out))
	_key[i] = key; _cell[key] = i
	if Net.is_online(): _net_new.append(i)

func _put(i: int, r: int, n: float, at: Vector3) -> void:
	state[i] = REST; res[i] = r; amount[i] = n; pos[i] = at; born[i] = _t; _phase[i] = randf(); _size[i] = size_for(r, n); _key[i] = -1
	_list(i, STACK if r == 0 and n >= STACK_AT else r)

func _list(i: int, k: int) -> void:
	look[i] = k; _at[i] = _dense[k].size(); _dense[k].append(i)
	_mm[k].visible_instance_count = _dense[k].size()
	_write(i)
func _unlist(i: int) -> void:
	var v := look[i]; var l := _dense[v]; var k := _at[i]; var last := l[-1]
	l[k] = last; _at[last] = k; l.resize(l.size() - 1); _dense[v] = l
	_mm[v].visible_instance_count = l.size()
	if last != i: _write(last)

static func size_for(_r: int, n: float) -> float:
	return clampf(0.7 + 0.11 * log(maxf(n / 8.0, 1.0)), 0.7, 1.5)

func _write(i: int) -> void:
	var m := _mm[look[i]]; var k := _at[i]
	m.set_instance_transform(k, Transform3D(Basis.IDENTITY, pos[i]))
	m.set_instance_custom_data(k, Color(born[i], 1.0 if state[i] == REST else 0.0, _size[i], _phase[i]))

func _release(i: int) -> void:
	if state[i] == FREE: return
	_unlist(i)
	_unkey(i)
	state[i] = FREE
	_free.append(i)

## A drop that starts moving stops collecting new coins.
func _unkey(i: int) -> void:
	if _key[i] >= 0 and _cell.get(_key[i], -1) == i: _cell.erase(_key[i])
	_key[i] = -1

## peer > 0 flies to that player, 0 flies to a point.
func _send(i: int, goal: Vector3, peer: int) -> void:
	_unkey(i)
	state[i] = HOMING; _from[i] = Vector3(pos[i].x, pos[i].y + _hover(i), pos[i].z); _goal[i] = goal; _to[i] = peer; _fly[i] = 0.0
	_homing.append(i)
	if Net.is_online() and Net.is_host(): _net_gone.append(i); _net_gone.append(peer); _net_gone.append(int(goal.x)); _net_gone.append(int(goal.y)); _net_gone.append(int(goal.z))

## Height the shader adds right now, so a drop caught in mid-air does not jump.
func _hover(i: int) -> float:
	var k := clampf((_t - born[i]) / ARC, 0.0, 1.0)
	return k * (1.0 - k) * 6.0

## Bank all drops within r. Returns how many were taken.
func vacuum(at: Vector3, r: float) -> int:
	if not Net.is_host(): return 0
	var n := 0; var r2 := r * r
	for l in _dense:
		for i in l:
			if state[i] != REST: continue
			var p := pos[i]; var dx := p.x - at.x; var dz := p.z - at.z
			if dx * dx + dz * dz <= r2: _send(i, at, 0); n += 1
	return n

## Claim a drop for a drone: index or -1. Then take(index) when it arrives home.
## avoid: one byte per HordeManager grid cell, 1 where a drone should not go.
func claim(near: Vector3, avoid := PackedByteArray()) -> int:
	var best := -1; var bd := INF
	for l in _dense:
		for i in l:
			if state[i] != REST or _t - born[i] < ARC: continue
			# Rare mats are worth a longer flight.
			var d := pos[i].distance_squared_to(near) / (1.0 + res[i] * 1.5)
			if d < bd and (avoid.is_empty() or avoid[HordeManager._hc(pos[i].x, pos[i].z)] == 0): bd = d; best = i
	if best >= 0: _unkey(best); state[best] = CLAIMED
	return best
func pos_of(i: int) -> Vector3: return pos[i] if i >= 0 and i < MAX else Vector3.ZERO
## False once the drop is gone: banked, timed out or replaced.
func claimed(i: int) -> bool: return i >= 0 and i < MAX and state[i] == CLAIMED
## Hang a claimed drop under the drone. Call every frame of the flight home.
func carry(i: int, at: Vector3) -> void:
	if claimed(i): pos[i] = at; _write(i)
## The drone died: leave the drop where it is for someone else.
func unclaim(i: int) -> void:
	if not claimed(i): return
	pos[i].y = (Game.terrain.height_at(pos[i].x, pos[i].z) if Game.terrain else 0.0) + 0.25
	state[i] = REST; born[i] = _t; _write(i)
## The ground has moved: whatever lies about lies on it again.
func settle() -> void:
	for i in MAX:
		if state[i] == REST: pos[i].y = (Game.terrain.height_at(pos[i].x, pos[i].z) if Game.terrain else 0.0) + 0.25; _write(i)
func take(i: int) -> void:
	if not claimed(i): return
	_bank[res[i]] += amount[i]
	if Net.is_online() and Net.is_host(): _net_gone.append_array([i, -1, 0, 0, 0])
	_release(i)

## Drops on the ground, for the bot and the minimap.
func count() -> int: return MAX - _free.size()

# ---------------------------------------------------------------- frame

func _process(dt: float) -> void:
	_t += dt; _t_scan += dt; _t_bank += dt; _t_net += dt; _t_snd -= dt; _t_streak -= dt
	for m in _mats: m.set_shader_parameter("now", _t)
	if not _homing.is_empty(): _move(dt)
	if _t_scan >= 0.066: _t_scan = 0.0; _scan()
	if _t_bank >= 0.1:
		_t_bank = 0.0
		for r in KEYS.size():
			if _bank[r] > 0.0: Economy.earn(KEYS[r], _bank[r]); _bank[r] = 0.0
	_t_pack += dt
	if _t_pack >= 0.2: _t_pack = 0.0; _fill_packs()
	if _t_net >= 0.15: _t_net = 0.0; _sync()

func _move(dt: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := cam.global_position if cam else Vector3(0, 900, 0)
	for k in range(_homing.size() - 1, -1, -1):
		var i := _homing[k]
		if state[i] != HOMING: _homing.remove_at(k); continue
		_fly[i] += dt / FLY
		var goal := _goal[i]
		if _to[i] > 0:
			var p: Node3D = Game.players.get(_to[i])
			if p and is_instance_valid(p) and p.is_inside_tree(): goal = p.global_position + Vector3.UP * 0.5  # Into the pockets, not the face.
		var f := minf(_fly[i], 1.0)
		if f >= 1.0:
			if outside(_to[i]): _pockets[_to[i]] = float(_pockets.get(_to[i], 0.0)) + amount[i]
			else: _bank[res[i]] += amount[i]
			if _to[i] > 0:
				if res[i] == 0: GameState.stat(_to[i], "looted", amount[i])
				if _to[i] == Net.my_id(): _chime(res[i])
			_homing.remove_at(k); _release(i)
			continue
		var e := f * f * (2.2 - 1.2 * f)
		var at := _from[i].lerp(goal, e); at.y += sin(f * PI) * 0.9
		pos[i] = at
		var m := _mm[look[i]]
		m.set_instance_transform(_at[i], Transform3D(Basis.IDENTITY, at))
		var room := clampf((at.distance_to(eye) - 0.7) / 2.6, 0.0, 1.0)  # Never fills the view.
		m.set_instance_custom_data(_at[i], Color(born[i], 0.0, _size[i] * (1.0 - e * 0.6) * room, _phase[i]))

## Who picks something up out there carries it (owner's rule, December 2026): it counts once they are home, see Objectives.
static func outside(peer: int) -> bool:
	if peer <= 0 or Game.objectives == null or Game.build == null: return false
	var p = Game.players.get(peer)
	return is_instance_valid(p) and (p as Node3D).is_inside_tree() and Game.build.border_distance((p as Node3D).global_position) > 0.0
func _fill_packs() -> void:
	if not Net.is_host(): _pockets.clear(); return
	for peer: int in _pockets.keys():
		var n := int(_pockets[peer])
		if n > 0 and not Game.objectives.carry(peer, {"usd": n}, true): _bank[0] += n
		if n > 0: _pockets[peer] -= n
		if not Game.players.has(peer): _pockets.erase(peer)
## Player magnets and old drops. Only the host decides.
func _scan() -> void:
	if not Net.is_host(): return
	var who := PackedInt32Array(); var at := PackedVector3Array(); var r2 := PackedFloat32Array()
	for k in Game.players:
		var p := Game.players[k]
		if not is_instance_valid(p) or not p.is_inside_tree() or p.get(&"downed"): continue
		var r: float = p.call(&"magnet_radius") if p.has_method(&"magnet_radius") else float(DB.gear.get("base_magnet", 6.0))
		who.append(k); at.append(p.global_position); r2.append(r * r)
	var n := who.size()
	for l in _dense:
		for i in l:
			var st := state[i]
			if st == HOMING: continue
			var age := _t - born[i]
			if age < ARC: continue
			if st == REST:
				var p := pos[i]; var hit := false
				for k in n:
					var dx := p.x - at[k].x; var dz := p.z - at[k].z
					if dx * dx + dz * dz <= r2[k]: _send(i, at[k], who[k]); hit = true; break
				if hit: continue
			# A claim that was never delivered counts as lost after twice the time.
			if age > (LIFE if st == REST else LIFE * 2.0):
				amount[i] *= LATE
				if res[i] == 0 and Game.auto: Game.auto.work.lost(amount[i])
				_send(i, pos[i] + Vector3.UP * 2.5, 0)

## Coins climb a little scale while they keep coming, and never faster than 14 a second.
func _chime(r: int) -> void:
	if _t_snd > 0.0: return
	_t_snd = 0.07
	_streak = _streak + 1 if _t_streak > 0.0 else 0
	_t_streak = 0.6
	Audio.play(SOUNDS[r], -8.0 if r == 0 else -3.0, 1.0 + minf(_streak, 14) * 0.045)

# ---------------------------------------------------------------- network mirror

func _sync() -> void:
	if not Net.is_online() or not Net.is_host(): _net_new.clear(); _net_gone.clear(); return
	if not _net_new.is_empty():
		var out := PackedFloat32Array()
		for i in _net_new:
			if state[i] == REST: out.append_array([i * 4 + res[i], pos[i].x, pos[i].y, pos[i].z, amount[i]])
		if not out.is_empty(): Net.broadcast_others(&"loot", &"ev_drops", [out])
		_net_new.clear()
	if not _net_gone.is_empty(): Net.broadcast_others(&"loot", &"ev_gone", [_net_gone]); _net_gone = PackedInt32Array()

func ev_drops(l: PackedFloat32Array) -> void:
	for k in range(0, l.size(), 5):
		var code := int(l[k]); var i := code / 4
		if state[i] != FREE: _release(i)
		_free.erase(i)
		_put(i, code % 4, l[k + 4], Vector3(l[k + 1], l[k + 2], l[k + 3]))

func ev_gone(l: PackedInt32Array) -> void:
	for k in range(0, l.size(), 5):
		var i := l[k]
		if state[i] == FREE: continue
		if l[k + 1] < 0: _release(i)
		elif state[i] != HOMING: _send(i, Vector3(l[k + 2], l[k + 3], l[k + 4]), l[k + 1])

## Saves: every drop with its age, also the ones in the air or under a drone, and coins not yet banked.
func save_state() -> Dictionary:
	_fill_packs()
	var drops := []
	for l in _dense:
		for i in l:
			var p := pos[i]; var rest := state[i] == REST
			if not rest and Game.terrain: p.y = Game.terrain.height_at(p.x, p.z) + 0.25
			drops.append([i, res[i], p, amount[i], _t - born[i] if rest else 0.0, _key[i]])
	return {"drops": drops, "bank": _bank}
func save_apply(s: Dictionary) -> void:
	for i in MAX: _release(i)
	_cell.clear(); _homing.clear(); _pockets.clear(); _bank = PackedFloat32Array([s.bank[0]])
	for d: Array in s.drops:
		var i: int = d[0]
		if d[1] > 0: continue  # Scrap, cores and hearts of an older version.
		_free.erase(i); _put(i, d[1], d[3], d[2])
		born[i] = _t - d[4]; _key[i] = d[5]; _write(i)
		if d[5] >= 0: _cell[d[5]] = i

func net_state() -> Variant:
	var out := PackedFloat32Array()
	for l in _dense:
		for i in l:
			if state[i] == REST: out.append_array([i * 4 + res[i], pos[i].x, pos[i].y, pos[i].z, amount[i]])
	return out
func net_apply(s: Variant) -> void:
	for i in MAX: _release(i)
	ev_drops(s)
