class_name HudAlarm extends HudPart
## The alarm: a see-through arrow on a wide circle around the crosshair, pointing at trouble like the damage marks of a shooter.
## It turns with the view, so turning until it is on top means looking at it.
## Breaches come from HudMessages._call and follow whoever broke in; a horde close by, a surge and a lost core stand still.
## Color, length of a side.
const LOOK := {&"breach": [Color("ff2a22"), 34.0], &"hall": [Color("ff2a22"), 44.0], &"close": [Color("ff2a22"), 28.0], &"surge": [Color("ff9a3c"), 32.0]}
const LIFE := 5.0
## {kind, at: Vector3, side: int or -1, t, s: Vector2 spring}
var pings: Array[Dictionary] = []
var _call_was := {}
var _was := false

func _ready() -> void: set_anchors_and_offsets_preset(PRESET_FULL_RECT)
## Points at a place. The same kind close to where it already points only wakes that arc up again.
func ping(kind: StringName, at: Vector3, side := -1) -> void:
	for x in pings:
		if x.kind == kind and (x.side == side if side >= 0 else x.at.distance_to(at) < 14.0): x.t = minf(x.t, 0.35); x.at = at; return
	pings.append({"kind": kind, "at": at, "side": side, "t": 0.0, "s": Vector2.ZERO})
	if pings.size() > 6: pings.remove_at(0)
func clear() -> void: pings.clear()

func _process(dt: float) -> void:
	clock += dt; var m: HudMessages = Game.hud.messages if Game.hud else null
	if m and not m._call.is_empty() and m._call.t < 0.2 and not is_same(m._call, _call_was):
		_call_was = m._call
		if m._call.sides.is_empty():
			if Game.build and is_instance_valid(Game.build.town_hall): ping(&"hall", Game.build.town_hall.global_position)
		else:
			for i: int in m._call.sides: ping(&"breach", Game.hud.front.spot(i), i)
	for x in pings:
		x.t += dt; x.s = UI.spring(x.s, 1.0 if x.t < LIFE - 0.4 else 0.0, dt, 260, 20)
		# A hole in the line is where they are now, not where they were.
		if x.side >= 0: x.at = x.at.lerp(Game.hud.front.spot(x.side), 1.0 - exp(-dt * 3.0))
	pings = pings.filter(func(x: Dictionary) -> bool: return x.t < LIFE)
	var busy := not pings.is_empty()
	visible = busy and GameState.active()
	if busy or _was: queue_redraw()
	_was = busy

## Where a place is around the crosshair: up is ahead. From above, up is the top of the picture.
static func angle_to_place(p: PlayerController, at: Vector3) -> float:
	if p.overhead and p.camera:
		var d := at - p.camera.global_position; var b := p.camera.global_basis; return Vector2(d.dot(b.x), -d.dot(b.y)).angle()
	var d := at - p.global_position; return Vector2(d.x, d.z).rotated(p.rotation.y).angle()
func radius() -> float: return minf(size.y * 0.30, size.x * 0.24)

## One small see-through triangle per direction, all sides alike, no edge and no words: the player asked for the view back.
const SEE := 0.7
func _draw() -> void:
	var p := Game.player
	if p == null: return
	var ci := get_canvas_item(); var c := size * 0.5; var r := radius()
	for x in pings:
		var look: Array = LOOK[x.kind]; var w: float = look[1] * clampf(x.s.x, 0.0, 1.2); var beat := 0.5 + 0.5 * sin(x.t * 6.0)
		if w < 1.0: continue
		var d := Vector2.from_angle(angle_to_place(p, x.at)); var side := d.orthogonal() * w * 0.5; var q := c + d * (r + 6.0 * beat)
		UI.poly(ci, PackedVector2Array([q + d * w * 0.866, q - side, q + side]), Color(look[0], clampf(x.s.x, 0.0, 1.0) * SEE * (0.75 + 0.25 * beat)))
