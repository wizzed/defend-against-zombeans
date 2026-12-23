class_name FilmHero extends RemotePlayer
## The local player's own body for cameras that are not their eyes: walks, aims and kicks with the real player, who does the shooting.
## Films only. `loud` draws extra wide tracers that still read from a hundred metres up.
var loud := 0.0; var _last := 9.0
func _ready() -> void:
	super(); process_priority = 1000; peer = Net.my_id(); _plate.visible = false; _bar.visible = false
	for c in get_children(): if c is AnimatableBody3D: remove_child(c); c.queue_free()
	visible = true; dress_as("", int(Game.arg("scarf", "0")))
func _physics_process(_dt: float) -> void: pass
func _process(dt: float) -> void:
	var q := Game.player; if q == null: return
	dt = minf(dt, 0.1); q.rig.visible = false
	for d: Dictionary in Game.fx._labels: d.l.visible = false
	hp = 100.0; max_hp = 100.0
	velocity = velocity.lerp((q.global_position - global_position) / maxf(dt, 0.001), 0.3); global_position = q.global_position; rotation.y = q.yaw; pitch = q.pitch; weapon_id = q.weapons.current_id()
	var since: float = q.weapons._since; _flags = 0 if q.is_on_floor() else RunSync.F_AIR
	if since < _last and since < 0.1: _shots += 1; _bang()
	_last = since; _animate(dt)
func _bang() -> void:
	var w := DB.weapon(weapon_id); if w == null: return
	w = w.at(_mk()); _fire_t = 0.35; _recoil = minf(1.0, _recoil + (0.9 if w.rate < 3.0 else 0.35))
	var gun := _gun2 if _gun2 and _shots & 1 else _gun; var m := (gun.find_child("Muzzle", true, false) as Node3D) if gun else null; var from := m.global_position if m else _aim.global_position
	var dir := (global_basis * Basis.from_euler(Vector3(pitch, 0, 0))) * Vector3.FORWARD; var tone := WeaponController.shot_color(w); Game.fx.muzzle(from, dir, 1.4 + loud * 3.0, tone)
	if loud <= 0.0: return
	var end := from + dir * minf(w.range, 60.0); var z := Game.horde.raycast(from, dir, minf(w.range, 60.0), 1); if not z.is_empty() and w.mode != "rail": end = z[0].pos
	if w.mode == "rail": Game.fx.beam(from, end, tone, loud * 1.6, 0.35)
	elif loud > 0.2: Game.fx.beam(from, end, Color("ffd257"), loud, 0.12)
	else: Game.fx.tracer(from, end, tone, loud)
