class_name WarHornDreadnought extends BigEnemy
## A Colossus in miniature: same glowing knees, same swats, plus a horn that whips its guard on. It walks behind an
## escort of Heavies it brings along, that keep its pace, and every blast patches them up and calls new ones. The horn glows while it fills its lungs:
## enough hits then and the blast never comes. It goes for the Dawn Engine first: put out the light, then the village.
const HORN_EVERY := 15.0
const HORN_HASTE := 1.35
const HORN_TIME := 6.5
const ESCORT := 16
## How many come with it, and how many each blast calls.
const GUARD := 10
const FRESH := 5
const SMASH_NEAR := 16.0
const SMASH_R := 26.0
const SMASH_EVERY := 10.0
const GOLD := Color("#ffb62e")

var _horn_t := 5.0
var _swat_t := 3.0
var _slam_t := 0.0
var _smash_t := 6.0
var _called := false
## Zombie id -> [its own speed, the speed we gave it]
var _escort := {}
var _call_t := 0.0
var _lungs := false

func _init() -> void:
	kind = "dreadnought"; display_name = "War-Horn Dreadnought"
	max_hp = 24000.0; height = 13.0; radius = 3.6; base_speed = 2.7; grit = 48.0; player_grit = 110.0; slow_take = 0.6; hide = 0.8
	loot = {"pay": 1.0, "cor": 20, "hrt": 3}

func _setup() -> void:
	for k: String in ["KneeL", "KneeR"]: weak_point(k, 2.0, Color("#ffb62e"), true, max_hp * 0.13, 0.9)
	weak_point("Horn", 2.0, Color("#fff0b0"), false, 0.0, 0.9, true, 1.7)
	# The mark has to clear the bell it sits in.
	var mark: MeshInstance3D = part("Horn").get("halo")
	if mark: (mark.material_override as ShaderMaterial).set_shader_parameter("lift", 5.0)

func kneel_time() -> float: return 4.5
func speed() -> float: return super() * pow(0.75, broken)

func _think(dt: float) -> void:
	_horn_t -= dt; _swat_t -= dt; _slam_t -= dt; _smash_t -= dt
	if not _called: _called = true; _call_up(GUARD)
	var near := prey(SMASH_NEAR)
	if near and _smash_t <= 0.0: _smash_t = SMASH_EVERY; do_act(&"smash", near.global_position); return
	if _horn_t <= 0.0: _horn_t = HORN_EVERY; do_act(&"horn"); return
	var light := sun(); var to := light.global_position if light else Vector3.ZERO
	if light == null and hall_distance() < radius + 6.5:
		if turn_to(Vector3.ZERO, dt, 1.5) < 0.3 and _slam_t <= 0.0: _slam_t = 1.5; do_act(&"slam", Vector3.ZERO)
		return
	if _swat_t <= 0.0:
		var b := swat_target(radius + 4.5)
		var p := prey(radius + 6.0)
		if p and (b == null or b.data.kind != "dawn"): _swat_t = 2.0; do_act(&"swat", p.global_position); return
		if b: _swat_t = 1.2; do_act(&"swat", b.global_position); return
	if bump(dt, 900.0 * might, 500.0 * might): turn_to(to, dt); return
	advance(to, speed(), dt)

func _call_up(n: int) -> void:
	if Game.director and Net.is_host(): Game.director.spawn_group(global_position + inward() * 12.0, 7.0, mini(n, ESCORT - _escort.size()), 3)

func _open_guard() -> bool: return act == &"horn" and not _landed

func _begin(a: StringName) -> void:
	match a:
		&"swat": blow_disc(act_to, 5.0, float(ACTS[a][1]), 1400.0, 0.45)
		&"slam": blow_disc(global_position + forward() * (radius + 2.5), 5.5, float(ACTS[a][1]), 900.0, 0.45)
		&"smash": blow_ring(global_position, SMASH_R, 1.3, float(ACTS[a][1]), 260.0, 0.4)
		&"die":
			Audio.play_at(&"herald_horn", aim_point(), 6.0, 0.5)
			_lose_horn(); _dismiss(true)

## Keep a few ranks of Heavies walking in front, on every machine by the same rule: whoever is there gets the job.
func _march(dt: float) -> void:
	_call_t -= dt
	var h := Game.horde
	if h == null or _call_t > 0.0: return
	_call_t = 0.2
	var into := inward()
	for id: int in _escort.keys():
		if h.live[id] == 0 or not is_equal_approx(h.spd[id], _escort[id][1]): _escort.erase(id); continue
		var lead := (Vector3(h.px[id], 0, h.pz[id]) - global_position).dot(into)
		if lead < -4.0 or lead > 32.0: h.spd[id] = _escort[id][0]; _escort.erase(id); continue
		# Rows of four, five paces ahead. The hill makes everybody faster, so take that back out.
		var hill := h.pace_at(h.px[id], h.pz[id])
		h.spd[id] = clampf(base_speed * (1.0 + (radius + 5.0 + (id % 4) * 2.4 - lead) * 0.3), 0.15, 4.5) / hill
		_escort[id][1] = h.spd[id]
	if _escort.size() >= ESCORT: return
	for t: int in [3, 0]:
		if t == 0 and _escort.size() >= 6: break
		for id in h.in_radius(global_position + into * 11.0, 11.0):
			if h.tier[id] != t or _escort.has(id) or h.variant[id] == 3 or h.halted(id): continue
			_escort[id] = [h.spd[id], h.spd[id]]; h.bits[id] |= HordeManager.S_MARK
			if _escort.size() >= ESCORT: return

## At ease. When the boss has died they drop everything and stare.
func _dismiss(shocked := false) -> void:
	var h := Game.horde
	if h == null: return
	for id: int in _escort:
		if h.live[id] == 0 or not is_equal_approx(h.spd[id], _escort[id][1]): continue
		h.spd[id] = _escort[id][0]
		if shocked: h.stun_for(id, 2.5)
	_escort.clear()

## The horn goes up, spinning, and lands bell down where everybody can see it.
func _lose_horn() -> void:
	if not rig.has("Horn") or not is_inside_tree(): return
	var horn := rig.Horn; rig.erase("Horn")
	horn.reparent(get_parent(), true)
	var a := horn.global_position; var b := Terrain.hold(global_position + forward() * 11.0 + global_basis.x * 6.0, 3.0)
	if Game.terrain: b.y = Game.terrain.height_at(b.x, b.z) + 1.2
	var fly := func(u: float) -> void:
		horn.global_position = a.lerp(b, u) + Vector3.UP * sin(u * PI) * 13.0
		horn.rotation = Vector3(u * TAU * 2.0 - 1.2 * u, u * 5.0, 0)
	var thump := func() -> void:
		Audio.play_at(&"gate", b, 4.0, 0.6)
		if Game.fx: Game.fx.build_puff(b, Vector2(4, 4)); Game.fx.shake(0.5, b)
	var tw := horn.create_tween()
	tw.tween_method(fly, 0.0, 1.0, 2.1); tw.tween_callback(thump)
	tw.tween_interval(7.0); tw.tween_property(horn, "position:y", b.y - 6.0, 1.5); tw.tween_callback(horn.queue_free)

func _land(a: StringName) -> void:
	match a:
		&"horn":
			Audio.play_at(&"herald_horn", aim_point(), 4.0)
			if Game.bosses: Game.bosses.war_horn(HORN_HASTE, HORN_TIME)
			_patch_up(); _call_up(FRESH)
			if Game.fx:
				var m := model.find_child("HornMuzzle", true, false) as Node3D
				for k in 3: Game.fx.shockwave(m.global_position if m else aim_point() + Vector3.UP * height * 0.3, 26.0 + 16.0 * k, Color("#ffb62e"), 0.9 + 0.25 * k)
		&"kneel": strike(global_position, radius + 1.0, 0.0, 0.0)
		&"die": strike(global_position + forward() * height * 0.5, 8.0, 0.0, 0.0)

## Everyone in the escort is as good as new.
func _patch_up() -> void:
	var h := Game.horde
	if h == null: return
	for id: int in _escort:
		if h.live[id] == 0: continue
		if Net.is_host(): h.hp[id] = maxf(h.hp[id], DB.tiers[h.tier[id]].hp * h._hp_mult * h.loud_hp())
		if Game.fx: Game.fx.impact(h.pos_of(id) + Vector3.UP, GOLD, 8)

func _physics_process(dt: float) -> void:
	super(dt)
	if standing(): return
	var lungs := act == &"horn" and not _landed and not dead
	if lungs != _lungs: _lungs = lungs; set_weak("Horn", lungs)
	if not dead and act != &"enter": _march(dt)
func _exit_tree() -> void: _dismiss()

func _process(dt: float) -> void:
	super(dt)
	# The bell swells while it blows.
	if rig.has("Horn"): rig.Horn.transform = rig.Horn.transform.scaled_local(Vector3.ONE * (1.0 + (0.16 + 0.05 * sin(act_t * 40.0) if act == &"horn" and act_t > 1.6 and act_t < 3.3 else 0.0)))
