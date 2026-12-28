class_name RemotePlayer extends Node3D
## A teammate: soft bean, real weapon in hand, animated by code from 20 Hz state.
## On the host it also stands in for that player: zombies chase it, and its damage is
## forwarded to the machine that owns the health bar.
const DELAY := 0.11              ## seconds of buffer: two states, so one lost packet never shows
const STEP := 0.05
const BODY := 0.6
const ARM := 0.32
## First-person guns look like toys of toys on a full body.
const GUN_SCALE := 1.3
const MOUNT := Vector3(0.24, 0.74, -0.5)
const HURT_EVERY := 0.1

var peer := 0
var hp := 100.0
var max_hp := 100.0
var downed := false
var dead := false
var weapon_id := ""
var velocity := Vector3.ZERO
var pitch := 0.0
## Seconds left before bleeding out, for the HUD.
var down_t := 0.0
var player_name := ""
var color := Color.WHITE

var _buf: Array[Dictionary] = []
var _play := 0.0
var _abs_seq := -1
var _shots := -1
var _guns := {}                  ## weapon id -> msec last held
var _model: Node3D
var _faces := {}
var _face := ""
var _body: Node3D; var _arm_l: Node3D; var _arm_r: Node3D; var _foot_l: Node3D; var _foot_r: Node3D; var _scarf: MeshInstance3D
var _aim: Node3D; var _gun: Node3D; var _gun2: Node3D
var _gun_id := "\u0001"
var _muzzle: Node3D
var _spin: Node3D
var _plate: Label3D
var _bar: MeshInstance3D; var _bar_mat: StandardMaterial3D
var _symbol: Node3D
var _symbol_id := ""
var _rest := {}                  ## animated part -> transform it was modelled with
var _walk := 0.0; var _amt := 0.0; var _recoil := 0.0; var _fire_t := 0.0; var _lie := 0.0; var _hop := 0.0; var _air := false
var _emote := ""; var _emote_t := 0.0; var _bubble: EmoteBubble
var talk_t := 0.0                 ## seconds this bean still talks, see BeanVoice
var _clock := 0.0; var _last_hit := -9.0; var _last_big := -9.0; var _hurt := 0.0; var _hit := 0.0; var _heal := 0.0; var _hurt_t := 0.0; var _flinch := 0.0
var _flags := 0
var _blink := 2.0

static func color_of(i: int) -> Color:
	return PlayerController.HAND_COLORS[posmod(i, PlayerController.HAND_COLORS.size())]

func _ready() -> void:
	visible = false
	_model = ModelLib.make("characters/player", Vector3(0.9, 1.7, 0.9)); add_child(_model)
	_body = _model.find_child("Body", true, false) as Node3D
	_arm_l = _model.find_child("HandL", true, false) as Node3D; _arm_r = _model.find_child("HandR", true, false) as Node3D
	_foot_l = _model.find_child("FootL", true, false) as Node3D; _foot_r = _model.find_child("FootR", true, false) as Node3D
	_scarf = _model.find_child("Scarf", true, false) as MeshInstance3D
	for f: Node in _model.find_children("Face_*", "", true, false): _faces[String(f.name).trim_prefix("Face_")] = f; f.visible = false
	for n: Node3D in [_body, _arm_l, _arm_r, _foot_l, _foot_r]:
		if n: _rest[n] = n.transform
	_aim = Node3D.new(); _aim.position = MOUNT; _aim.scale = Vector3.ONE * GUN_SCALE; add_child(_aim)
	_plate = Label3D.new(); _plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _plate.position.y = 2.25; _plate.font_size = 44
	_plate.pixel_size = 0.0055; _plate.outline_size = 14; _plate.outline_modulate = Color("241b22"); _plate.modulate = Color("fbf5ea")
	add_child(_plate)
	_bar_mat = StandardMaterial3D.new(); _bar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bar_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; _bar_mat.billboard_keep_scale = true
	var q := QuadMesh.new(); q.size = Vector2(0.9, 0.09)
	_bar = MeshInstance3D.new(); _bar.mesh = q; _bar.material_override = _bar_mat; _bar.position.y = 2.06
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_bar)
	var body := AnimatableBody3D.new(); var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	# On the player layer: interactions and build checks see it, but nobody gets shoved around.
	cap.radius = 0.4; cap.height = 1.75; cs.shape = cap; cs.position.y = 0.875; body.add_child(cs)
	body.collision_layer = 4; body.collision_mask = 0; body.sync_to_physics = false; add_child(body)
	set_face("happy")
	_dress()

func dress_as(n: String, color_index: int) -> void:
	player_name = n; color = color_of(color_index)
	_dress()

func _dress() -> void:
	if _plate == null: return
	_plate.text = player_name
	_plate.modulate = Color("fbf5ea").lerp(color, 0.35)
	if _scarf:
		var m := StandardMaterial3D.new(); m.albedo_color = color; m.roughness = 0.85
		_scarf.material_override = m

# ---------------------------------------------------------------- state in

func push_state(seq: int, pos: Vector3, yaw: float, pit: float, weapon: String, flags: int, hp_ratio: float, mhp: int, shots: int) -> void:
	# Unwrap the 16 bit counter.
	if _abs_seq < 0: _abs_seq = seq
	else:
		var d := ((seq - _abs_seq + 32768) & 0xFFFF) - 32768
		# A late packet is a few steps old. Far behind means that they started counting again.
		if d < -100: _buf.clear(); _abs_seq = seq
		elif d <= 0: return
		else: _abs_seq += d
	var t := _abs_seq * STEP
	if _buf.is_empty() or t - _buf[-1].t > 1.0: _buf.clear(); _play = t - DELAY
	_buf.append({"t": t, "p": pos, "y": yaw, "x": pit})
	if _buf.size() > 24: _buf.remove_at(0)
	max_hp = mhp; hp = hp_ratio * mhp
	_flags = flags
	var was := downed
	downed = flags & RunSync.F_DOWN != 0; dead = flags & RunSync.F_DEAD != 0
	if downed and not was:
		down_t = PlayerController.HELP; Audio.play_at(&"downed", pos)
		if Game.hud: Game.hud.toast("%s is down" % player_name, Color("e8423a"))
	if weapon != "": weapon_id = weapon; _guns[weapon] = Time.get_ticks_msec()
	if _shots >= 0 and shots != _shots: _on_fired(((shots - _shots) & 255))
	_shots = shots
	if not visible: visible = true; global_position = pos; rotation.y = yaw; reset_physics_interpolation()

## Guns held in the last moment: a shot can arrive just after a swap.
func recent_weapons() -> Array:
	var now := Time.get_ticks_msec(); var out := []
	for g: String in _guns.keys():
		if now - _guns[g] < 1500: out.append(g)
		elif g != weapon_id: _guns.erase(g)
	if out.is_empty() and weapon_id != "": out.append(weapon_id)
	return out

func take_damage(amount: float, source: StringName = &"contact", _from := Vector3.INF) -> void:
	if not Net.is_host() or downed: return
	# The rule of PlayerController.take_damage has to see single blows. A tenth of a second of crowd in one packet looks like a big one.
	var big := source == &"hit" or (amount >= 18.0 and _clock - _last_hit > 0.12 and _clock - _last_big > 0.6)
	_last_hit = _clock
	if big: _last_big = _clock; _hit += amount
	else: _hurt += amount
func heal(amount: float) -> void:
	if Net.is_host() and not downed: _heal += amount
func teleport(p: Vector3) -> void:
	if Net.is_host(): Net.send_to(peer, &"net", &"ev_teleport", [p])

func on_revived() -> void:
	emote("excited"); Audio.play_at(&"revive", global_position)
	if Game.fx: Game.fx.shockwave(global_position, 2.5, Color("8fd14f"), 0.5)

func _physics_process(dt: float) -> void:
	if not visible: return
	if Game.horde and not downed and not DreadGate._spared(peer, self): Game.horde.add_attractor(global_position, HordeManager.sense(global_position), self if Net.is_host() else null, BODY, true)
	if not Net.is_host(): return
	_hurt_t -= dt; _clock += dt
	if _hurt_t > 0.0: return
	_hurt_t = HURT_EVERY
	if _hurt > 0.0: Net.run_sync.forward_hurt(peer, _hurt); _hurt = 0.0
	if _hit > 0.0: Net.run_sync.forward_hurt(peer, _hit, true); _hit = 0.0
	if _heal > 0.0: Net.run_sync.forward_heal(peer, _heal); _heal = 0.0

# ---------------------------------------------------------------- playback

func _process(dt: float) -> void:
	if _buf.is_empty(): return
	dt = minf(dt, 0.1)
	var goal: float = _buf[-1].t - DELAY; var off := goal - _play
	# Drift gently toward the ideal delay instead of jumping with every late packet.
	if absf(off) > 0.6: _play = goal
	else: _play += dt * (1.0 + clampf(off * 2.5, -0.25, 0.25))
	while _buf.size() > 2 and _buf[1].t <= _play: _buf.remove_at(0)
	var a := _buf[0]; var b := _buf[mini(1, _buf.size() - 1)]
	var k := clampf((_play - a.t) / maxf(b.t - a.t, 0.001), 0.0, 1.0) if b.t > a.t else 1.0
	var before := global_position
	if a.p.distance_to(b.p) > 8.0: global_position = b.p  # Travelled or respawned.
	else: global_position = a.p.lerp(b.p, k)
	rotation.y = lerp_angle(a.y, b.y, k); pitch = lerpf(a.x, b.x, k)
	var v := (global_position - before) / maxf(dt, 0.001)
	velocity = velocity.lerp(v if v.length() < 60.0 else Vector3.ZERO, 1.0 - exp(-14.0 * dt))
	if downed: down_t = maxf(0.0, down_t - dt)
	if DisplayServer.get_name() != "headless": _animate(dt)

# ---------------------------------------------------------------- looks

func _animate(dt: float) -> void:
	if _gun_id != weapon_id or _gun_mk != _mk(): _equip()
	# Teammates may share a spot. Do not fill the screen with the inside of a bean.
	var eye := get_viewport().get_camera_3d()
	var clear := eye == null or Vector2(eye.global_position.x - global_position.x, eye.global_position.z - global_position.z).length() > 0.8 or absf(eye.global_position.y - global_position.y - 1.0) > 1.5
	# Lying down they reach far behind their feet, and lying next to them your eyes are down there too.
	if _lie > 0.3 and eye and clear:
		var e := to_local(eye.global_position); clear = e.y > 1.9 or Vector2(e.x, e.z - clampf(e.z, 0.0, 2.0)).length() > 1.0
	_model.visible = clear
	var flat := Vector2(velocity.x, velocity.z).length()
	_amt = lerpf(_amt, clampf(flat / 5.0, 0.0, 1.35) if not _airborne() else 0.0, 1.0 - exp(-10.0 * dt))
	_walk += dt * (5.5 + flat * 1.25)
	_recoil = move_toward(lerpf(_recoil, 0.0, 1.0 - exp(-13.0 * dt)), 0.0, dt * 0.05)
	_fire_t = maxf(0.0, _fire_t - dt); _emote_t = maxf(0.0, _emote_t - dt); talk_t = maxf(0.0, talk_t - dt); _flinch = maxf(0.0, _flinch - dt * 4.0)
	_lie = lerpf(_lie, 1.0 if downed else 0.0, 1.0 - exp(-7.0 * dt))
	var air := _airborne()
	if _air and not air: _hop = 1.0
	_air = air
	_hop = lerpf(_hop, 0.0, 1.0 - exp(-9.0 * dt))
	var s := sin(_walk); var t := Time.get_ticks_msec() * 0.001 + peer % 7
	# The waddle: weight rolls from foot to foot, the belly squashes on every step.
	var roll := s * 0.11 * _amt
	var breathe := sin(t * 2.1) * 0.012 * (1.0 - _amt)
	var squash := 1.0 - absf(s) * 0.035 * _amt - _hop * 0.16 + breathe + (0.07 if air else 0.0) + (sin(t * 34.0) * 0.035 if talk_t > 0.0 else 0.0)   # chatters while talking
	var lift := absf(cos(_walk)) * 0.055 * _amt
	if _body:
		var wide := 1.0 + (1.0 - squash) * 0.6
		var lean := Vector3(-0.05 * _amt * clampf(flat / 8.0, 0.0, 1.0) + pitch * 0.10 + _recoil * 0.12, sin(t * 0.7) * 0.03, roll)
		_body.transform = Transform3D(Basis.from_euler(lean).scaled_local(Vector3(wide, squash, wide)), Vector3(0, lift, 0)) * _rest[_body]
	for f: Array in [[_foot_l, 1.0], [_foot_r, -1.0]]:
		if f[0] == null: continue
		var foot: Node3D = f[0]; var c := sin(_walk) * float(f[1])
		var dir := -1.0 if velocity.dot(-global_basis.z) < -0.5 else 1.0
		var rest: Transform3D = _rest[foot]
		foot.position = rest.origin + Vector3(0, maxf(0.0, cos(_walk) * float(f[1])) * 0.13 * _amt + (0.05 if air else 0.0), -c * 0.2 * _amt * dir + (0.08 if air else 0.0))
		foot.basis = rest.basis * Basis(Vector3.RIGHT, cos(_walk) * float(f[1]) * 0.35 * _amt - (0.5 if air else 0.0))
	# Downed: sit back in the grass, wobbling.
	_model.rotation.x = _lie * (1.05 + sin(t * 1.6) * 0.03); _model.position = Vector3(0, _lie * 0.34, _lie * 0.5)
	var build := _flags & RunSync.F_BUILD != 0
	_aim.visible = clear and not downed and not build
	var kick := _recoil * 0.13
	_aim.position = MOUNT + Vector3(-0.02 * s * _amt, lift + sin(_walk * 2.0) * 0.012 * _amt + breathe, kick + absf(pitch) * 0.08)
	_aim.position.y += pitch * 0.12
	_aim.rotation = Vector3(pitch + _recoil * 0.35, 0.0, roll * 0.5)
	if _spin and _fire_t > 0.0: _spin.rotate_object_local(Vector3.BACK, dt * 26.0)
	_arms(t, build)
	_expression(dt, t)
	var show := hp < max_hp * 0.99 and not downed
	_bar.visible = show
	if show: _bar.scale.x = clampf(hp / max_hp, 0.02, 1.0); _bar_mat.albedo_color = Color("e8423a").lerp(Color("8fd14f"), hp / max_hp)
	_plate.text = player_name if not downed else "%s\n%s" % [player_name, "waiting to respawn" if dead else "needs help  %d" % ceili(down_t)]
	_plate.no_depth_test = downed
	_plate.position.y = 2.25 - _lie * 0.75

func _airborne() -> bool: return _flags & RunSync.F_AIR != 0

## Arms are soft noodles hanging from the shoulder: point them at the grips and stretch a little.
func _arms(t: float, build: bool) -> void:
	if _arm_l == null or _arm_r == null: return
	var swing := sin(_walk) * 0.55 * _amt
	if downed or _emote_t > 0.0 and _emote == "excited":
		var up := 2.4 + sin(t * 12.0) * 0.35 if not downed else 0.5 + sin(t * 2.0) * 0.1
		_arm_l.basis = Basis.from_euler(Vector3(0, 0, -up)); _arm_r.basis = Basis.from_euler(Vector3(0, 0, up))
	elif build:
		_reach(_arm_l, to_global(Vector3(-0.22, 0.95 + sin(t * 3.0) * 0.03, -0.55)))
		_reach(_arm_r, to_global(Vector3(0.22, 0.95 + sin(t * 3.0 + 1.0) * 0.03, -0.55)))
	elif _gun:
		var hr := _gun.find_child("HandR", true, false) as Node3D
		var hl := (_gun2 if _gun2 else _gun).find_child("HandR" if _gun2 else "HandL", true, false) as Node3D
		_reach(_arm_r, hr.global_position if hr else _aim.global_position)
		# Gadgets and the wrench are one-handed.
		if hl and DB.weapon(weapon_id): _reach(_arm_l, hl.global_position)
		else: _hang(_arm_l, swing)
	else:
		_hang(_arm_l, swing); _hang(_arm_r, -swing)

func _hang(arm: Node3D, swing: float) -> void: arm.basis = Basis(Vector3.RIGHT, swing) * _rest[arm].basis

func _reach(arm: Node3D, target: Vector3) -> void:
	var to: Vector3 = (arm.get_parent() as Node3D).to_local(target) - arm.position
	var d := to.length()
	if d < 0.05: return
	var y := -to / d; var x := Vector3.BACK.cross(y)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	var st := clampf(d / ARM, 0.7, 1.75); var thin := 1.0 / sqrt(maxf(st, 1.0))
	arm.basis = Basis(x * thin, y * st, x.cross(y) * thin)

var _gun_mk := 1
## Upgrade level of the gun they hold, as told by the host.
func _mk() -> int: return Game.gadgets.mk_of(peer, weapon_id) if Game.gadgets is GadgetSystem else 1

func _equip() -> void:
	_gun_id = weapon_id; _gun_mk = _mk()
	for g: Node3D in [_gun, _gun2]:
		if g: g.queue_free()
	_gun = null; _gun2 = null; _muzzle = null; _spin = null
	if weapon_id == "": return
	_gun = ModelLib.make("weapons/" + weapon_id, Vector3(0.12, 0.16, 0.7), Color(0.35, 0.32, 0.36)); _aim.add_child(_gun)
	var w := DB.weapon(weapon_id)
	if w: WeaponKit.dress(_gun, weapon_id, _gun_mk)
	if w and w.p("dual", false):
		_gun2 = ModelLib.make("weapons/" + weapon_id, Vector3(0.12, 0.16, 0.5), Color(0.35, 0.32, 0.36)); _aim.add_child(_gun2); WeaponKit.dress(_gun2, weapon_id, _gun_mk)
		_gun2.position.x = -2.0 * MOUNT.x / GUN_SCALE
	_muzzle = _gun.find_child("Muzzle", true, false) as Node3D
	for n: String in ["Spin", "Barrels"]:
		if _spin == null: _spin = _gun.find_child(n, true, false) as Node3D

func _on_fired(n: int) -> void:
	_fire_t = 0.35
	var w := DB.weapon(weapon_id)
	if w == null or not visible or DisplayServer.get_name() == "headless": return
	w = w.at(_mk()); var tone := WeaponController.shot_color(w)
	_recoil = minf(1.0, _recoil + (0.9 if w.rate < 3.0 else 0.35) * minf(n, 2))
	var gun := _gun2 if _gun2 and _shots & 1 else _gun
	var m := (gun.find_child("Muzzle", true, false) as Node3D) if gun else null
	var from := m.global_position if m else _aim.global_position
	var dir := (global_basis * Basis.from_euler(Vector3(pitch, 0, 0))) * Vector3.FORWARD
	var eye := global_position + Vector3.UP * 1.6
	if Game.fx:
		if w.mode == "spray": Game.fx.spray(from, dir, w.range, {"cryo": &"frost", "acidhose": &"acid"}.get(w.id, &"fire"))
		else:
			Game.fx.muzzle(from, dir, 1.0 + 0.1 * (w.mk - 1), tone)
			# Shells and arcs are shown by the systems that fly them.
			if w.mode in ["semi", "auto", "burst", "rail"]:
				var end := eye + dir * w.range
				var hit := GadgetSystem.shot_ray(get_world_3d().direct_space_state, eye, end)
				if not hit.is_empty(): end = hit.position
				if Game.horde and w.mode != "rail":
					var deep := w.pierces() if w.lasers() else 0  # A beam that goes through a crowd must be seen to.
					var z := Game.horde.raycast(eye, dir, eye.distance_to(end), 1 + deep)
					if z.size() > deep: end = z[-1].pos
				if w.mode == "rail": Game.fx.beam(from, end, tone, 0.25 * maxf(1.0, float(w.p("bore", 0.5)) * 1.5), 0.3)
				else:
					for k in mini(w.pellets, 4):
						var jig := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * deg_to_rad(w.spread) * from.distance_to(end) if w.pellets > 1 else Vector3.ZERO
						if w.lasers(): Game.fx.beam(from, end + jig, tone, WeaponController.trace_width(w), WeaponController.LASER)
						else: Game.fx.tracer(from, end + jig, tone, WeaponController.trace_width(w))
	Audio.play_at(StringName("shot_" + w.id), from, -4.0, Audio.dice.randf_range(0.96, 1.04))

func emote(n: String) -> void:
	_emote = n; _emote_t = RunSync.EMOTE_TIME
	if _bubble == null: _bubble = EmoteBubble.new(); add_child(_bubble); _bubble.position.y = 2.5
	_bubble.put(n, color)
	Audio.play_at(&"emote", global_position)

func _show_symbol(n: String) -> void:
	if n == _symbol_id: return
	_symbol_id = n
	if _symbol: _symbol.queue_free(); _symbol = null
	if n != "" and ModelLib.has_model("characters/emote_" + n):
		_symbol = ModelLib.make("characters/emote_" + n); (_body if _body and n == "dizzy" else self as Node3D).add_child(_symbol)

func _expression(dt: float, t: float) -> void:
	_blink -= dt
	if _blink < -0.12: _blink = randf_range(2.0, 5.0)
	var f := "happy"
	if downed: f = "dizzy"
	elif _emote_t > 0.0: f = _emote
	elif _fire_t > 0.0: f = "angry"
	elif hp < max_hp * 0.3: f = "sad"
	elif _airborne(): f = "surprised"
	elif Game.horde and Game.horde.relaxed and velocity.length() < 0.5: f = "sleepy"
	elif _blink < 0.0: f = "winking"
	set_face(f)
	_show_symbol("dizzy" if downed else "")
	if _bubble: _bubble.position.y = 2.5 - _lie * 0.75; _bubble.show_for(RunSync.EMOTE_TIME - _emote_t, _emote_t)
	if _symbol == null: return
	# A halo of stars around the head, riding with the body.
	_symbol.position = Vector3(0, 1.72, 0); _symbol.rotation = Vector3(0.12, t * 2.4, 0)

func set_face(n: String) -> void:
	if n == _face or not _faces.has(n): return
	if _faces.has(_face): _faces[_face].visible = false
	_faces[n].visible = true; _face = n
