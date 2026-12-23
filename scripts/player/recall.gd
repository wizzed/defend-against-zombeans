class_name Recall extends Node
## The way home from out there: hold the key, stay unhurt for three seconds, and you zip to the nearest standing relay or the
## hall. On a controller it is Interact, held where there is nothing to interact with. Local: every machine runs its own player's.
var held := 0.0
var cooldown := 0.0
var _said := 0.0
var _hp := 0.0

func progress() -> float: return clampf(held / float(Objectives.cfg().recall.hold), 0.0, 1.0)
## A tap of the shared button on a pad is a reload: the ring only shows once it is clearly held.
func showing() -> bool: return held > (0.5 if Pad.active else 0.05)

func _physics_process(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt); _said -= dt
	var p := Game.player; var b := Game.build
	if p == null or b == null or not GameState.active(): held = 0.0; return
	var hurt := p.hp < _hp - 0.01; _hp = p.hp
	var want := p.pressed("recall") or (Pad.active and p.pressed("interact") and p._target.is_empty() and p.weapons.reloading <= 0.0)
	if not want or not p.can_act() or p.build_mode: held = 0.0; return
	if b.border_distance(p.global_position) <= 0.0:
		if p.pressed("recall"): _tell("You are in the base")
		held = 0.0; return
	if cooldown > 0.0:
		if p.pressed("recall") or p.pressed("interact"): _tell("Recall is ready in %d s" % ceili(cooldown))
		held = 0.0; return
	if hurt:
		if held > 0.4: _tell("Recall broken")
		held = -1.0  # Whoever keeps the key down starts over after a beat.
	held += dt
	if held < float(Objectives.cfg().recall.hold): return
	held = 0.0; cooldown = float(Objectives.cfg().recall.cooldown)
	p.travel_to(nearest(p.global_position))

func _tell(t: String) -> void:
	if _said > 0.0 or Game.hud == null: return
	_said = 2.0; Game.hud.toast(t, Color("ffc93c"))

## Where the zip ends: beside the nearest relay that is connected, or in front of the hall.
static func nearest(from: Vector3) -> Vector3:
	var b := Game.build; var at := Vector3(0, 0, 7.5); var best := Vector2(from.x, from.z - 7.5).length()
	for r in b.of_kind("relay"):
		var d := Vector2(r.position.x - from.x, r.position.z - from.z).length()
		if r.dead or not r.connected or d >= best: continue
		best = d; at = r.position - b.outward(r.position) * (r.data.size.x * 0.5 + 1.6)
	at.y = Game.terrain.height_at(at.x, at.z) + 0.3
	return at
