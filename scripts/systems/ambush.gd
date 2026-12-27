class_name Ambush extends RefCounted
## Salvaging is loud, whatever the Siren does (owner's rule, December 2026: no free salvage with the Siren off). Every pile, wreck,
## crystal and supply drop that is taken wakes the sleepers around it, brings a pack out of the ground in a ring around it, and
## outside the base makes all of them smell the crew faster, so one pile after another gets worse and worse.

## How many come at a Siren tower of level 1, by what was taken.
const PACK := {"scr": 6, "cor": 12, "hrt": 26, "wreck": 8, "crate": 8, "crater": 8, "fissure": 12, "raid": 14}
const PER_LEVEL := 0.35
const RING := Vector2(6.5, 12.0)
const WAKES := 45.0
const DANGER := 0.2
## Seconds to hold for a pile. Long enough to look over your shoulder.
const HOLD := 2.0
const MOST := 90

static func size_of(what: String) -> int:
	var s := Game.siren
	var n := float(PACK.get(what, 0)) * (1.0 + PER_LEVEL * ((s.level if s else 1) - 1)) * (1.0 + (s.danger if s else 0.0)) * WaveDirector.crew()
	return mini(roundi(n), MOST)

## Host: this was just taken here.
static func spring(what: String, at: Vector3) -> int:
	var h := Game.horde
	if h == null or Game.director == null or not Net.is_host() or not PACK.has(what) or not GameState.active(): return 0
	var n := size_of(what); var up := h.in_radius(at, WAKES, 200); var came := 0; var dice := GameState.rolls(["ambush", what, roundi(at.x), roundi(at.z)])
	for k in n * 4:
		if came >= n or h.capacity_left() < 200: break
		var a := (k + dice.randf()) * TAU / maxi(n, 1); var r := dice.randf_range(RING.x, RING.y); var x := at.x + cos(a) * r; var z := at.z + sin(a) * r
		var c := FlowField.cell_of(x, z)
		if not Terrain.inside(x, z, 2.0) or h.nav.block[c] != 0 or (h.nav.version > 0 and h.nav.dist[c] >= FlowField.FAR): continue
		if Game.players.values().any(func(p) -> bool: return is_instance_valid(p) and Vector2(p.global_position.x - x, p.global_position.z - z).length() < 4.0): continue
		var id := h.spawn(Game.director._roll_tier(Game.siren.mix) if Game.siren else 0, x, z)
		if id < 0: break
		# They climb out first: time to turn around.
		if h.rise[id] <= 0.0: h.rise[id] = HordeManager.RISE; h.stun_t[id] = HordeManager.RISE
		up.append(id); came += 1
	h._wake(up)
	return came

static var _told := -99.0
## Every machine: what one sees and hears of it.
static func heard(at: Vector3) -> void:
	if Game.siren and Game.build and Game.build.border_distance(at) > 0.0: Game.siren.stirred_up(DANGER)
	if Game.fx: Game.fx.shockwave(at, 12.0, Color("e8423a"), 0.8)
	var p := Game.player
	if p == null or Game.hud == null or p.global_position.distance_to(at) > 25.0 or absf(GameState.run_time - _told) < 20.0: return
	_told = GameState.run_time; Game.hud.toast("That was loud! Zombeans are digging up around you", Color("e8423a"))
