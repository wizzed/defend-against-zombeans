class_name Soldier extends Node3D
## One barracks buddy: stats, state and a hand-animated body. UnitManager does the thinking.
enum St { HOLD, FIGHT, HEAL, DEAD }
enum Mood { CALM, ANGRY, HAPPY, SLEEPY, SURPRISED, DIZZY }
const KINDS := {
	"rifle": {"model": "soldier_rifle", "hp": 90.0, "dps": 24.0, "range": 26.0, "rate": 4.0, "speed": 4.6, "kite": 8.0, "mode": 0},
	"breacher": {"model": "soldier_breacher", "hp": 260.0, "dps": 60.0, "range": 9.0, "rate": 1.25, "speed": 4.2, "kite": 0.0, "mode": 0},
	"rocketeer": {"model": "soldier_rocketeer", "hp": 160.0, "dps": 70.0, "range": 34.0, "rate": 0.7, "speed": 3.8, "kite": 11.0, "mode": 1},
}
## Face_* objects to try for each mood, best first.
const FACES := [["happy", "smug"], ["angry"], ["excited", "happy"], ["sleepy"], ["surprised"], ["dizzy"]]

var kind := "rifle"; var uid := 0; var slot := 0
var hp := 90.0; var max_hp := 90.0
var shot := 6.0; var reach := 26.0; var rate := 4.0; var speed := 4.6; var kite := 0.0; var mode := 0
var st := St.HOLD
var pos := Vector3.ZERO; var vel := Vector3.ZERO; var yaw := 0.0
var dest := Vector3.ZERO; var post := Vector3.ZERO
var push := Vector3.ZERO
var target := -1
var cd := 0.0; var think := 0.0; var idle := 0.0; var hurt_t := 99.0
## Above 1 while running back to the line.
var hurry := 1.0
var stuck := 0.0; var side := 1.0; var side_t := 0.0
## Hop over an obstacle: 0..1 while in the air.
var leap := -1.0; var leap_a := Vector3.ZERO; var leap_b := Vector3.ZERO; var leap_h := 1.0
var dead_t := 0.0; var cheer_t := 0.0; var wow_t := 0.0; var nap := 0.0; var calm_t := 0.0
var walk := 0.0; var kick := 0.0; var flash := 0.0
var phase := randf() * TAU
var near := true
## Within a few steps of the camera: animate every tick.
var close := true
## Where the last step started; ticks in between show the midpoint.
var from := Vector3.ZERO; var last_tick := 0

var model: Node3D
var muzzle: Node3D
var _parts: Array[Node3D] = []; var _rest: Array[Vector3] = []
var _faces: Array = []; var _mood := -1
var _meshes: Array[MeshInstance3D] = []
var _emotes := {}

func setup(kind_: String, level: int, uid_: int, slot_: int) -> void:
	kind = kind_ if KINDS.has(kind_) else "rifle"; uid = uid_; slot = slot_
	model = ModelLib.make("characters/" + KINDS[kind].model, Vector3(0.7, 1.5, 0.7), Color("3f7fe0"))
	add_child(model)
	for n in ["HandL", "HandR", "FootL", "FootR", "Body", "Gun", "Shield"]:
		var c := model.find_child(n, true, false) as Node3D
		_parts.append(c); _rest.append(c.position if c else Vector3.ZERO)
	muzzle = model.find_child("Muzzle", true, false) as Node3D
	for c in model.find_children("Face*", "Node3D", true, false): _faces.append(c)
	for c in model.find_children("*", "MeshInstance3D", true, false): _meshes.append(c)
	set_level(level); hp = max_hp
	mood(Mood.CALM)

func set_level(level: int) -> void:
	var k: Dictionary = KINDS[kind]; var m := 1.0 + 0.6 * (level - 1); var was := hp / max_hp
	max_hp = k.hp * m * Boons.mult(&"soldier_hp"); hp = max_hp * was
	reach = k.range; rate = k.rate; speed = k.speed; kite = k.kite; mode = k.mode
	shot = k.dps * m / rate * Boons.mult(&"soldier_damage")

func punch() -> float: return shot * (Beans.SERGEANT_HIT if Beans.near("sergeant", pos, Beans.SERGEANT_REACH) else 1.0)
## Called by the horde when a zombie lands a hit. Host only.
func take_damage(amount: float) -> void:
	if st == St.DEAD: return
	if Beans.near("sergeant", pos, Beans.SERGEANT_REACH): amount *= Beans.SERGEANT_TAKE
	hp -= amount; hurt_t = 0.0
	if amount > 0.5: flash = 1.0
	if hp <= 0.0 and Game.units: Game.units.soldier_down(self)

func heal(amount: float) -> void:
	if st != St.DEAD: hp = minf(max_hp, hp + amount)

func gun_pos() -> Vector3:
	if muzzle: return muzzle.global_position
	return pos + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.8 + Vector3.UP * 0.9

func mood(m: Mood) -> void:
	if m == _mood: return
	_mood = m
	if _faces.is_empty(): return
	var pick := -1
	for word: String in FACES[m]:
		for i in _faces.size():
			if pick < 0 and String(_faces[i].name).to_lower().contains(word): pick = i
	if pick < 0: pick = 0
	for i in _faces.size(): _faces[i].visible = i == pick

## Floating picture over the head: sleepy, surprised or dizzy. "" hides it.
func emote(id: String) -> void:
	for k in _emotes:
		if k != id: _emotes[k].visible = false
	if id == "": return
	if not _emotes.has(id):
		var n: Node3D = null
		for dir in ["characters/", "props/", "ui/"]:
			if ModelLib.has_model(dir + id): n = ModelLib.make(dir + id); break
		if n == null:
			var l := Label3D.new(); l.text = "Zz" if id == "emote_sleepy" else "!"
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.font_size = 96; l.pixel_size = 0.006; l.outline_size = 24
			l.modulate = Color("fbf5ea") if id == "emote_sleepy" else Color("ffc93c"); l.outline_modulate = Color("241b22")
			n = l
		add_child(n); _emotes[id] = n
	_emotes[id].visible = true

## Procedural body: waddle, bob, recoil, cheer, nap, faint.
func animate(dt: float, t: float) -> void:
	if flash > 0.0:
		flash = maxf(0.0, flash - dt * 7.0)
		for m in _meshes: m.set_instance_shader_parameter(&"flash", flash)
	var spd := Vector2(vel.x, vel.z).length()
	walk += spd * dt * 2.6
	var gait := clampf(spd / 3.0, 0.0, 1.0)
	var s := sin(walk); var c := cos(walk)
	var y := absf(s) * 0.10 * gait + (1.0 - gait) * sin(t * 2.2 + phase) * 0.012
	var sq := 1.0 + sin(t * 2.2 + phase) * 0.015
	var rx := -0.10 * gait; var rz := s * 0.13 * gait
	var hand := 0.0; var up := 0.0
	kick = maxf(0.0, kick - dt * 8.0)
	if cheer_t > 0.0:
		var j := absf(sin(t * 7.0 + phase)); y += j * 0.45; up = 0.55; rz += sin(t * 7.0 + phase) * 0.12; sq += (j - 0.5) * 0.12
	if wow_t > 0.0:
		y += maxf(0.0, sin((2.0 - wow_t) * PI * 2.2)) * 0.35 if wow_t > 1.5 else 0.0
	if nap > 0.0:
		# Lean back, sink a little and breathe slowly.
		var b := sin(t * 1.3 + phase); rx += 0.32 * nap; y -= 0.05 * nap; sq += b * 0.045 * nap; hand = -0.12 * nap
	if leap >= 0.0: rx -= 0.25; up = 0.35
	if st == St.DEAD:
		var k := clampf(dead_t / 0.35, 0.0, 1.0); rx = lerpf(rx, 1.5, k * k); y = 0.15 * k; sq = lerpf(1.0, 0.7, clampf((dead_t - 0.7) * 3.0, 0.0, 1.0))
	# The belly sways and squashes; feet stay on the ground unless the whole bean is airborne.
	var whole := y if cheer_t > 0.0 or wow_t > 0.0 or st == St.DEAD else 0.0
	var bob := y - whole
	var tip := rx if st == St.DEAD or leap >= 0.0 else 0.0
	model.transform = Transform3D(Basis.from_euler(Vector3(tip, 0, 0)), Vector3(0, whole, kick * 0.05))
	var bz := clampf(1.5 - sq * 0.5, 0.6, 1.4)
	if _parts[4]: _parts[4].transform = Transform3D(Basis.from_euler(Vector3(rx - tip, 0, rz)).scaled_local(Vector3(bz, sq, bz)), _rest[4] + Vector3(0, bob, 0))
	var held := Vector3(0, bob * 1.1 + hand, kick * 0.14 + rz * 0.05)
	if _parts[0]: _parts[0].position = _rest[0] + held + Vector3(0, up, s * 0.06 * gait)
	if _parts[1]: _parts[1].position = _rest[1] + held + Vector3(0, up * (1.0 if kind == "rifle" else 0.3), -s * 0.03 * gait)
	if _parts[5]: _parts[5].position = _rest[5] + held + Vector3(0, up * (1.0 if kind == "rifle" else 0.3), 0)
	if _parts[6]: _parts[6].position = _rest[6] + Vector3(0, bob + up * 0.3, kick * -0.08)
	if _parts[2]: _parts[2].position = _rest[2] + Vector3(0, maxf(0.0, c) * 0.13 * gait, -s * 0.24 * gait)
	if _parts[3]: _parts[3].position = _rest[3] + Vector3(0, maxf(0.0, -c) * 0.13 * gait, s * 0.24 * gait)
	for k in _emotes:
		var n: Node3D = _emotes[k]
		if n.visible and k == "emote_dizzy":
			# Stars circle the head wherever it falls.
			n.transform = model.transform * Transform3D(Basis(Vector3.UP, t * 5.0), Vector3(0, 1.72, 0))
		elif n.visible:
			n.position = Vector3(0.25 * sin(t * 1.1 + phase), 2.05 + 0.12 * sin(t * 2.0 + phase), 0)
			var cam := get_viewport().get_camera_3d()
			if cam and not n is Label3D:
				var d := cam.global_position - n.global_position; n.global_rotation = Vector3(0, atan2(d.x, d.z), 0)
