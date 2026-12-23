class_name DawnEngine extends Node3D
## The tipping point. A sun the village builds on its last front line, in five stages. Once lit the hunted become the
## hunters: every weapon hits harder, the horde comes faster, and a blade of daylight sweeps the field on demand.
## The building itself belongs to BuildSystem (id "dawn_engine"); this node owns the rules, the light and the show.
## Host decides; everything visible happens in ev_ handlers. Also hosts MegaWorks, the events of the other big machines.
signal lit_up
signal dimmed(on: bool)

const LIT := 5
const SIREN_TO_BUILD := 4
const SIREN_TO_LIGHT := 5
## Ring map: how far from the hall the border must reach, on any side.
const RING_REACH := 90.0
const FURY := 2.5
const FURY_STEP := 0.15
## Zombies per second, times this (WaveDirector.flood). They can see the light too: CALL_IDLE of them come for the light
## alone, CALL when the crew fights for all it is worth (Game.hype).
const CALL := 4.0
const CALL_IDLE := 1.7
## Every level past the lighting makes the light reach further up the hill: this much more on top, so what
## late coins buy is seen in the kill counter.
const CALL_STEP := 0.1
const RUSH := 5.0
const RUSH_TIME := 25.0
const CHARGE_TIME := 45.0
## Kills that would fill the lens on their own.
const CHARGE_KILLS := 60000.0
## A full lens fires by itself after this long, weaker than a hand on the lever.
const PATIENCE := 12.0
const WINDUP := 0.9
const BURN := 5.0
const TURN := 1.7
const BLADE := 5.5
## Half the angle an unattended sweep covers: the hill, a crowded side of the ring, one giant.
const WIDE := 1.2
const WIDE_RING := 1.7
const WIDE_BOSS := 0.3
const BITE := 3500.0
const BY_HAND := 1.6
## Share of a boss's health per bite: a whole sweep held on one takes about a tenth.
const BOSS_BITE := 0.002
const REACH := 150.0
const USE_RANGE := 11.0
const GOLD := Color("ffc93c")
const RED := Color("e8423a")
## The engine, or null while nobody has laid the first stone.
var b: Building
var lit := false
## Knocked out: no fury and no beam until the crew has it running again.
var dim := false
## 0..1. The lens fires at 1.
var charge := 0.0
var sweeping := false
## Player holding the lever, 0 when the engine fires by itself.
var shooter := 0
var sweeps := 0
var works: MegaWorks

var _t := 0.0; var _full_t := 0.0; var _kills := 0; var _sync := 0.0; var _slow := 0.0; var _told := false
var _s_t := 0.0; var _yaw := 0.0; var _want := 0.0; var _prev := 0.0; var _from := 0.0; var _to := 0.0; var _power := 1.0; var _bite_t := 0.0; var _aim_t := 0.0
var _burnt := 0; var _mend := 0.0
var _show := -1.0; var _rush := 0.0; var _wave := -1.0; var _wave_t := 0.0
var _warm := 0.0; var _open := 1.0
var _model: Node3D; var _yaw_n: Node3D; var _pitch_n: Node3D; var _halo: Node3D; var _petals: Node3D; var _muzzle: Node3D; var _spins: Array[Node3D] = []
var _beam: Array[MeshInstance3D] = []; var _pillar: Array[MeshInstance3D] = []
var _lamp: OmniLight3D; var _spot: OmniLight3D
var _headless := DisplayServer.get_name() == "headless"

func _enter_tree() -> void: Game.dawn = self
func _exit_tree() -> void:
	if Game.dawn == self: Game.dawn = null
	if "dawn" in Audio: Audio.set("dawn", false)

func _ready() -> void:
	works = MegaWorks.new(); works.name = "MegaWorks"; add_child(works)
	_beam = _column(1.0, 0.0); _pillar = _column(0.12, 1.0)
	_lamp = _light(70.0); _spot = _light(34.0)
	var bs := Game.build
	if bs == null: return
	bs.built.connect(_changed); bs.upgraded.connect(_changed)
	bs.removed.connect(func(x: Building, _d: bool) -> void:
		if x == b: b = null; lit = false; dim = false; sweeping = false; _power_on())
	for x in bs.of_kind("dawn"): _changed(x)

# ---------------------------------------------------------------- readings

static func canyon() -> bool: return Terrain.canyon()
static func outward(p: Vector3) -> Vector3: return Game.build.outward(p) if Game.build else Vector3.FORWARD

func running() -> bool: return lit and not dim
## Damage multiplier for everything that hurts zombies.
## Even half built it helps: damage of everybody by stage. A sun that was knocked out keeps the glow of stage 4.
const GLOW: Array[float] = [1.0, 1.0, 1.15, 1.3, 1.5]
func fury() -> float:
	if not is_instance_valid(b): return 1.0
	return FURY + FURY_STEP * maxi(0, b.level - LIT) if running() else GLOW[clampi(b.level, 0, 4)]
## Share of zombie damage buildings take in the light.
func guard() -> float: return 0.5 if running() else 1.0
func ready_to_fire() -> bool: return running() and charge >= 1.0 and not sweeping and GameState.active() and Game.horde != null and not Game.horde.relaxed

## True once the village has earned the ground: the foot of the hill, or 90 m out on any side of the ring.
static func ground_won() -> bool:
	if Game.build == null: return false
	if canyon(): return Game.build.front() <= Terrain.FRONT_MAX + 6.0
	for k in 32:
		var a := TAU * k / 32.0
		if Game.build.border_distance(Vector3(cos(a), 0, sin(a)) * RING_REACH) <= 0.0: return true
	return false

## "" when the first stage may stand here. Called by BuildSystem.why_not.
static func why_not(pos: Vector3) -> String:
	if Game.build and Game.build.count("dawn_engine") > 0: return "One sun is enough"
	if Game.siren and Game.siren.level < SIREN_TO_BUILD: return "Needs a level %d Siren" % SIREN_TO_BUILD
	if not ground_won(): return "Push the front line to the foot of the hill first" if canyon() else "Grow the base %d m out first" % int(RING_REACH)
	if canyon() and pos.z > Terrain.FRONT_MAX + 34.0: return "Build it at the front, facing the hill"
	if not canyon() and Vector2(pos.x, pos.z).length() < RING_REACH - 32.0: return "Build it far out, at the edge of the base"
	return ""
## "" when the next stage may go up. Called by BuildSystem.why_not_upgrade, before the price.
static func why_not_raise(x: Building) -> String:
	if x.level == LIT - 1 and Game.siren and Game.siren.level < SIREN_TO_LIGHT: return "Lighting it takes a level %d Siren" % SIREN_TO_LIGHT
	return ""

func near(p: Vector3) -> bool: return is_instance_valid(b) and Vector2(p.x - b.position.x, p.z - b.position.z).length() < USE_RANGE
## What the interact button does here, {} for nothing. Called by PlayerController.
func use_target(p: Vector3, key: String, held: bool) -> Dictionary:
	if not near(p): return {}
	if ready_to_fire(): return {"kind": "dawn", "text": ("Hold %s to fire the sun" if held else "%s  Fire the sun") % key}
	if b.level >= LIT: return {}
	return {"kind": "upgrade", "uid": b.uid, "hold": 0.6, "text": "Hold %s to %s   %s" % [key, "light the Dawn Engine" if b.level == LIT - 1 else "raise stage %d" % (b.level + 1), Economy.cost_text(b.data.upgrade_cost(b.level))]}

# ---------------------------------------------------------------- the building

func _changed(x: Building) -> void:
	if x.data.kind != "dawn": return
	b = x; _told = true; _model = null
	var quiet: bool = Game.build._quiet
	if x.level >= LIT:
		if lit: _power_on(); return
		lit = true; dim = false; charge = 0.0; _kills = GameState.kills + GameState.after; _power_on()
		if quiet: _warm = 1.0
		else: _show = 0.0; lit_up.emit()
	else:
		if lit: lit = false; _power_on()
		if quiet: return
		if Game.fx: Game.fx.shockwave(x.position + Vector3.UP, 34.0, GOLD, 1.0); Game.fx.shake(0.6, x.position)
		if Game.hud: Game.hud.banner("DAWN ENGINE", "Stage %d of %d" % [x.level, LIT], GOLD, "gear")

func _power_on() -> void:
	if Game.horde: Game.horde.fury = fury()
	if Game.fx: Game.fx.hot = running()
	if "dawn" in Audio: Audio.set("dawn", running())

## Out of health. True when the engine survives it: a building site loses a stage, a lit one goes dark for a while.
## Only a bare foundation can be lost. Host only, called by BuildSystem.damage.
func hold(x: Building) -> bool:
	if x.level < 2: return false
	if x.level >= LIT:
		x.hp = 1.0
		if not dim: Net.broadcast(&"dawn", &"ev_dim", [true])
		return true
	Net.broadcast(&"build", &"ev_upgraded", [x.uid, x.level - 1, 0])
	x.hp = x.max_hp() * 0.6; Game.build._dirty[x.uid] = true
	return true

func ev_dim(on: bool) -> void:
	if dim == on: return
	dim = on; _mend = 0.0; _power_on(); dimmed.emit(on)
	if on: sweeping = false
	if is_instance_valid(b):
		b.set_meta(&"dim", on)
		Audio.play_at(&"shield_down" if on else &"shield_up", b.center(), 6.0, 0.7)
		if Game.fx: Game.fx.explosion(b.top(), 9.0, &"fire" if on else &"holy"); Game.fx.shockwave(b.top(), 60.0, RED if on else GOLD, 1.2)
	if Game.hud: Game.hud.banner("THE SUN WENT OUT" if on else "DAWN AGAIN", "Hold on, the crew is relighting it" if on else "Hit them", RED if on else GOLD, "warn" if on else "crown", 5, &"")

## The crew never stops working on it. While it is dark their work counts, not what the siege does to the shell,
## or the sun would never come back.
func _repair(dt: float) -> void:
	if not is_instance_valid(b) or b.dead: return
	if dim: _mend += 0.02 * dt; b.hp = maxf(b.hp, b.max_hp() * _mend)
	if b.hp < b.max_hp() and b.level >= LIT and (dim or Game.build.clock - b.last_hurt > 3.0):
		b.hp = minf(b.max_hp(), b.hp + b.max_hp() * (0.02 if dim else 0.03) * dt); Game.build._dirty[b.uid] = true
	if dim and maxf(b.ratio(), _mend) >= 0.4: Net.broadcast(&"dawn", &"ev_dim", [false])

# ---------------------------------------------------------------- the sweep

## Pull the lever. The beam then follows this player's eyes for five seconds.
func cmd_fire() -> void:
	if not Net.is_host(): return
	var peer := Net.cmd_sender; var p: Node3D = Game.players.get(peer)
	if not lit or not is_instance_valid(b): _deny("The Dawn Engine is not lit"); return
	if dim: _deny("The crew is still relighting it"); return
	if Game.horde and Game.horde.relaxed: _deny("The sun rests while the Siren is off"); return
	if charge < 1.0: _deny("The lens is %d%% full" % int(charge * 100.0)); return
	if sweeping or not GameState.active(): return
	if not Game.automated() and (p == null or not near(p.global_position)): _deny("Stand at the Dawn Engine"); return
	var look := -p.global_basis.z if p else outward(b.position)
	var a := atan2(-look.x, -look.z)
	Net.broadcast(&"dawn", &"ev_fire", [peer, a, a, BY_HAND])

func _deny(why: String) -> void: Net.send_to(Net.cmd_sender, &"dawn", &"ev_denied", [why])
func ev_denied(why: String) -> void:
	Audio.ui(&"ui_deny")
	if Game.hud: Game.hud.toast(why, RED)

func cmd_aim(a: float) -> void:
	if Net.is_host() and sweeping and Net.cmd_sender == shooter and is_finite(a): Net.broadcast(&"dawn", &"ev_aim", [wrapf(a, -PI, PI)])
func ev_aim(a: float) -> void: _want = a

func ev_fire(peer: int, from: float, to: float, power: float) -> void:
	if not is_instance_valid(b): return
	sweeping = true; shooter = peer; _s_t = 0.0; _from = from; _to = to; _power = power; _want = from; _prev = from; _bite_t = 0.0; _burnt = 0
	charge = 0.0; _full_t = 0.0; sweeps += 1
	Audio.play_at(&"dawn_beam", b.top(), 6.0)
	if Game.hud and peer > 0: Game.hud.toast("Look where it should burn" if peer == Net.my_id() else "%s has the sun" % Net.name_of(peer), GOLD)

## Nobody at the lever: at the Colossus while it lives, else over the slice of the field with most zombies in it.
func _fire_alone() -> void:
	var out := outward(b.position); var half := WIDE if canyon() else WIDE_RING
	var mid := atan2(-out.x, -out.z); var giant: BigEnemy = Game.bosses.colossus if Game.bosses and is_instance_valid(Game.bosses.colossus) else null
	if giant and not giant.dead:
		out = giant.global_position - b.position; mid = atan2(-out.x, -out.z); half = WIDE_BOSS
	else: mid = _crowded(mid, half)
	var s := 1.0 if sweeps % 2 == 0 else -1.0
	Net.broadcast(&"dawn", &"ev_fire", [0, mid - half * s, mid + half * s, 1.0])

## Middle of the slice of this half width that holds most of the horde in reach. straight when the field is empty.
func _crowded(straight: float, half: float) -> float:
	const BINS := 48
	var h := Game.horde; var n := PackedInt32Array(); n.resize(BINS)
	for l in h.lists:
		for i in l:
			if h.live[i] == 0 or h.pz[i] < h.veil_z: continue
			var dx := h.px[i] - b.position.x; var dz := h.pz[i] - b.position.z
			if dx * dx + dz * dz < REACH * REACH: n[posmod(floori(atan2(-dx, -dz) / TAU * BINS), BINS)] += 1
	var best := straight; var most := 0.0; var side := int(half / TAU * BINS)
	for k in BINS:
		var sum := 0
		for j in range(-side, side + 1): sum += n[posmod(k + j, BINS)]
		# Between equals the one nearer the enemy's side.
		var a := (k + 0.5) / BINS * TAU; var worth := sum * (1.0 - 0.1 * absf(angle_difference(a, straight)) / PI)
		if worth > most: most = worth; best = a
	return best

func _sweep(dt: float) -> void:
	_s_t += dt
	if _s_t >= WINDUP + BURN:
		sweeping = false
		if shooter > 0 and Net.is_host() and Game.hype: Game.hype.award(Hype.SWEEP * minf(1.0, _burnt / 60.0))
		return
	if shooter > 0:
		if shooter == Net.my_id(): _steer(dt)
		_yaw += clampf(angle_difference(_yaw, _want), -TURN * dt, TURN * dt)
	else:
		# A plain lerp, not lerp_angle: the ring sweep may pass the back of the compass.
		var a := lerpf(_from, _to, clampf((_s_t - WINDUP) / BURN, 0.0, 1.0))
		_yaw = lerp_angle(_yaw, a, minf(1.0, dt * 9.0)) if _s_t < WINDUP else a
	if _s_t < WINDUP: _prev = _yaw; return
	_bite_t += dt
	if _bite_t < 0.1: return
	_bite_t -= 0.1
	_bite(_prev, _yaw); _prev = _yaw

## Send where this player is looking, as a compass heading from the engine.
func _steer(dt: float) -> void:
	_aim_t -= dt
	var p := Game.player
	if _aim_t > 0.0 or p == null or p.camera == null: return
	_aim_t = 0.1
	var eye := p.camera.global_position; var d := -p.camera.global_basis.z
	var far := clampf((eye.y - _ground(b.position)) / maxf(-d.y, 0.02), 12.0, 220.0); var q := eye + d * far - b.position
	Net.send_cmd(&"dawn", &"cmd_aim", [atan2(-q.x, -q.z)])

## Everything between the last heading and this one burns. One pass over the horde ten times a second.
func _bite(a0: float, a1: float) -> void:
	var e := b.position; var turn := angle_difference(a0, a1); var mid := a0 + turn * 0.5; var half := absf(turn) * 0.5
	var fwd := Vector3(-sin(a1), 0, -cos(a1))
	if Game.fx:
		for k in 3:
			var q := e + fwd * randf_range(16.0, 95.0) + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)); q.y = _ground(q)
			Game.fx.explosion(q, randf_range(3.5, 5.5), &"holy" if k else &"fire")
		Game.fx.shake(0.22, e)
	var h := Game.horde
	if h == null or not Net.is_host(): return
	var dmg := BITE * _power * (1.0 + 0.15 * maxi(0, b.level - LIT))
	for l in h.lists.duplicate():
		for i in l:
			if h.live[i] == 0 or h.pz[i] < h.veil_z: continue
			var dx := h.px[i] - e.x; var dz := h.pz[i] - e.z; var d2 := dx * dx + dz * dz
			if d2 > REACH * REACH: continue
			if absf(angle_difference(mid, atan2(-dx, -dz))) - half > BLADE * Boons.mult(&"blade") / maxf(sqrt(d2), 1.0): continue
			h.burn(i, 120.0, 2.5)
			_burnt += 1
			h.damage(i, dmg, HordeManager.NO_FX, HordeManager.Src.BLAST, shooter, 0.8)
	for g: BigEnemy in h.bigs.duplicate():
		if g == null or g.dead or g.global_position.z <= h.veil_z: continue
		var dx := g.global_position.x - e.x; var dz := g.global_position.z - e.z; var d := sqrt(dx * dx + dz * dz)
		if d < REACH and absf(angle_difference(mid, atan2(-dx, -dz))) - half <= (BLADE * Boons.mult(&"blade") + g.radius) / maxf(d, 1.0):
			_burnt += 2
			if g is Colossus: (g as Colossus).sunstruck(shooter > 0)
			else: g.scorch(BOSS_BITE * _power, shooter)

# ---------------------------------------------------------------- first light

## The minute everybody remembers. Runs on every machine from the moment the last stage goes up.
func _first_light(dt: float) -> void:
	var was := _show; _show += dt
	var at := b.top()
	if was <= 0.0:
		Audio.play(&"dawn_horn", 3.0)
		if Game.hud: Game.hud.banner("FIRST LIGHT", "Your turn to chase", GOLD, "crown", 8, &"")
		if Game.env: Game.env.flash(0.5, Color(1.0, 0.85, 0.5))
	if fmod(_show, 0.45) < dt and _show < 1.8 and Game.fx: Game.fx.shockwave(at, 14.0 + 30.0 * _show, GOLD, 0.7); Game.fx.shake(0.2 + 0.3 * _show)
	if was < 1.0 and _show >= 1.0: Moment.play("sun")  # It bursts open while the camera looks.
	if was < 1.8 and _show >= 1.8:
		_wave = 0.0; _wave_t = 0.0; _rush = RUSH_TIME
		if Game.env: Game.env.flash(0.9, Color(1.0, 0.86, 0.5))
		if Game.units: Game.units.cheer(5.0)
		if Game.fx:
			Game.fx.explosion(at, 14.0, &"holy"); Game.fx.shake(1.2)
			for k in 2: Game.fx.shockwave(b.position + Vector3.UP * (0.5 + k * 6.0), 170.0, GOLD, 3.0 + 0.4 * k)
	if _show >= 6.0: _show = -1.0; charge = 1.0

## A ring of daylight rolls out from the engine. Nothing it touches is still standing.
func _roll(dt: float) -> void:
	_rush = maxf(0.0, _rush - dt)
	if _wave < 0.0: return
	_wave_t += dt
	if _wave_t < 0.1: return
	var from := _wave; _wave += 55.0 * _wave_t; _wave_t = 0.0
	if Game.fx:
		for k in 5:
			var a := randf() * TAU; var q := b.position + Vector3(cos(a), 0, sin(a)) * _wave
			if Terrain.inside(q.x, q.z, 0.0): q.y = _ground(q); Game.fx.explosion(q, 5.0, &"holy")
	var h := Game.horde
	if h and Net.is_host():
		for l in h.lists.duplicate():
			for i in l:
				if h.live[i] == 0: continue
				var d := Vector2(h.px[i] - b.position.x, h.pz[i] - b.position.z).length()
				if d >= from - 2.0 and d < _wave: h.damage(i, 1e7, HordeManager.NO_FX, HordeManager.Src.BLAST)
		for g: BigEnemy in h.bigs.duplicate():
			if g == null or g.dead: continue
			var d := Vector2(g.global_position.x - b.position.x, g.global_position.z - b.position.z).length()
			if d >= from - 2.0 and d < _wave and g.global_position.z > h.veil_z: g.scorch(0.4)
	if _wave > 175.0: _wave = -1.0

## How loudly the light calls right now. A village in real trouble is sent less, however wild the crew is, and one with
## more zombies inside than it can live with has to clear them first.
var _calm := 1.0
func call_now() -> float:
	var hall := Game.build.town_hall if Game.build else null
	var calm := smoothstep(0.3, 0.6, hall.ratio()) if hall else 1.0
	if Net.is_host() and Game.auto and Game.auto.crowded(): calm *= 0.3
	_calm = calm if calm < _calm else move_toward(_calm, calm, 0.1)
	return lerpf(CALL_IDLE, CALL, (Game.hype.value if Game.hype else 1.0) * _calm)

# ---------------------------------------------------------------- ticking

func _ground(p: Vector3) -> float: return Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0

func _physics_process(dt: float) -> void:
	_slow += dt
	if _slow >= 1.0:
		if not _told and GameState.active() and Game.siren and Game.siren.level >= SIREN_TO_BUILD and ground_won():
			_told = true
			if Game.hud: Game.hud.banner("THIS IS THE SPOT", "Build the Dawn Engine here", GOLD, "crown", 8, &"")
			Audio.play(&"dawn_horn", -8.0, 0.8)
		if Net.is_host(): _repair(_slow)
		if Game.director and GameState.phase != GameState.Phase.BOSS: Game.director.set("flood", 1.0 if not running() else (RUSH if _rush > 0.0 else call_now()) + CALL_STEP * maxi(0, b.level - LIT))
		_slow = 0.0
	if not is_instance_valid(b): return
	if _show >= 0.0: _first_light(dt)
	_roll(dt)
	if sweeping: _sweep(dt)
	var h := Game.horde
	if not running() or not GameState.active() or h == null or h.relaxed: _kills = GameState.kills + GameState.after; sweeping = false; return
	if not sweeping and _show < 0.0:
		charge = minf(1.0, charge + (dt / CHARGE_TIME + (GameState.kills + GameState.after - _kills) / CHARGE_KILLS) * Boons.mult(&"lens"))
		if charge >= 1.0:
			if _full_t == 0.0: Audio.play_at(&"shield_up", b.top(), 4.0, 1.3)
			_full_t += dt
			if Net.is_host() and _full_t > PATIENCE and (h.alive_count > 30 or GameState.phase == GameState.Phase.BOSS): _fire_alone()
	_kills = GameState.kills + GameState.after
	if Net.is_host() and Net.is_online():
		_sync += dt
		if _sync > 1.0: _sync = 0.0; Net.broadcast_others(&"dawn", &"ev_charge", [charge])
func ev_charge(v: float) -> void:
	if not sweeping: charge = v

func net_state() -> Dictionary: return {"c": charge, "d": dim, "f": _rush, "n": sweeps}
func net_apply(s: Dictionary) -> void:
	charge = s.c; dim = s.d; _rush = s.f; sweeps = s.n; sweeping = false; _show = -1.0; _wave = -1.0
	if is_instance_valid(b): b.set_meta(&"dim", dim)
	_power_on()

## Saves. Without _kills a loaded run would pour every kill it ever made into the lens at once.
func save_state() -> Dictionary: return {"own": RunSave.pick(self, ["_kills", "_full_t", "_told", "_mend"]), "works": RunSave.pick(works, ["_cd", "_overtime"])}
func save_apply(s: Dictionary) -> void:
	RunSave.put(self, s.own); RunSave.put(works, s.works)
	if Game.build: Game.build.passives.refresh()  # Overtime is a fire rate bonus.

# ---------------------------------------------------------------- looks

func _light(reach: float) -> OmniLight3D:
	var l := OmniLight3D.new(); l.omni_range = reach; l.light_color = Color(1.0, 0.82, 0.45); l.light_energy = 0.0; l.visible = false; add_child(l); return l

func _column(flow: float, fade: float) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if _headless: return out
	for k in 3:
		var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = 1.0; c.radial_segments = 32; c.rings = 12; c.cap_top = false; c.cap_bottom = false
		var mat := ShaderMaterial.new(); mat.shader = load("res://assets/shaders/dawn_beam.gdshader")
		mat.set_shader_parameter("shell", float(k)); mat.set_shader_parameter("flow", flow); mat.set_shader_parameter("fade_end", fade); mat.set_shader_parameter("noise_tex", Terrain._mipped("ground_paint"))
		m.mesh = c; m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false
		add_child(m); out.append(m)
	return out

func _draw_column(set_: Array[MeshInstance3D], a: Vector3, z: Vector3, width: float, power: float) -> void:
	for k in set_.size():
		var m := set_[k]; m.visible = power > 0.01 and width > 0.01
		if not m.visible: continue
		var y := z - a; var n := y.normalized(); var x := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP).normalized(); var w: float = width * [0.4, 0.8, 1.3][k]
		m.global_transform = Transform3D(Basis(x * w, y, x.cross(n) * w), (a + z) * 0.5)
		var mat: ShaderMaterial = m.material_override; mat.set_shader_parameter("power", power); mat.set_shader_parameter("now", _t)

func _bind() -> void:
	_model = b.model; _spins.clear(); b.custom_anim = true
	if _model == null: return
	_yaw_n = _model.find_child("Yaw", true, false) as Node3D; _pitch_n = _model.find_child("Pitch", true, false) as Node3D
	_halo = _model.find_child("Halo", true, false) as Node3D; _petals = _model.find_child("Petals", true, false) as Node3D; _muzzle = _model.find_child("Muzzle", true, false) as Node3D
	for n: Node3D in _model.find_children("Spin*", "Node3D", true, false): _spins.append(n)

func _process(dt: float) -> void:
	_t += dt
	_warm = move_toward(_warm, 1.0 if running() and GameState.phase != GameState.Phase.DEFEAT and (_show < 0.0 or _show > 0.6) else 0.0, dt / 4.0)
	# The sky and the music belong to others; they follow as soon as they know how.
	if Game.env and "dawn" in Game.env: Game.env.set("dawn", smoothstep(0.0, 1.0, _warm) * (1.0 if GameState.phase != GameState.Phase.BOSS else 0.5))
	if _headless: return
	if not is_instance_valid(b):
		_draw_column(_beam, Vector3.ZERO, Vector3.UP, 0.0, 0.0); _draw_column(_pillar, Vector3.ZERO, Vector3.UP, 0.0, 0.0); _lamp.visible = false; _spot.visible = false
		return
	if not is_instance_valid(_model) or _model != b.model: _bind()
	if _model == null: return
	var calm := Game.horde == null or Game.horde.relaxed; var busy := sweeping
	for k in _spins.size(): _spins[k].rotate_object_local(Vector3.UP, dt * (0.4 if not lit else 5.0 if busy else 1.4) * (1.0 if k % 2 == 0 else -1.2))
	if _halo: _halo.rotate_object_local(Vector3.FORWARD, dt * (0.0 if dim else 4.5 if busy else 0.15 if calm else 0.6))
	if not busy:
		var o := outward(b.position); _yaw = lerp_angle(_yaw, atan2(-o.x, -o.z) + (0.0 if calm else sin(_t * 0.3) * 0.35), 1.0 - exp(-dt * 1.5))
	if _yaw_n: _yaw_n.global_rotation.y = _yaw
	_open = lerpf(_open, 0.45 if dim else 1.14 if busy else 1.0 + 0.05 * sin(_t * 1.6) * charge, 1.0 - exp(-dt * 5.0))
	if _petals: _petals.scale = Vector3.ONE * _open
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw)); var end := b.position + fwd * 78.0; end.y = _ground(end)
	var src := _muzzle.global_position if _muzzle else b.top()
	if _pitch_n: _pitch_n.rotation.x = lerp_angle(_pitch_n.rotation.x, atan2(end.y - src.y, 78.0) if busy else (0.12 if not dim else -0.5), 1.0 - exp(-dt * 4.0))
	# The lens gathers a thread of light, then opens.
	var power := 0.0; var wide := 0.0
	if busy:
		var u := _s_t - WINDUP
		if u < 0.0: power = 0.5; wide = 0.05 + 0.25 * _s_t / WINDUP
		else: power = minf(1.0, (BURN - u) * 3.0); wide = 2.9 * (1.0 - exp(-u * 12.0)) * power * (1.0 + 0.5 * exp(-u * 5.0)) + 0.1 * sin(_t * 16.0)
	_draw_column(_beam, src, end, wide, power)
	var glow := _warm * (1.0 if _show > 0.0 else 0.16 if calm else 0.26 + 0.2 * charge)
	_draw_column(_pillar, b.top() + Vector3.UP * 2.0, b.top() + Vector3.UP * 240.0, 2.6 + (7.0 * maxf(0.0, 1.0 - absf(_show - 2.0) / 2.0) if _show > 0.0 else 0.0), glow)
	_lamp.visible = _warm > 0.02; _lamp.position = src + fwd * 2.0 + Vector3.UP; _lamp.light_energy = _warm * (1.3 + 0.7 * charge)
	_spot.visible = power > 0.6; _spot.position = end + Vector3.UP * 5.0; _spot.light_energy = 4.5 * power * FXManager.soft()

## One door for the events of all the other machines.
func ev_mega(kind: String, uid: int, at: Vector3, seed_: int) -> void: works.play(kind, uid, at, seed_)
