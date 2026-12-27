class_name SirenController extends Node3D
## The Master Siren: volume, Relax Mode, tier mix, tower level, Overdrive and its loud death.
## Commands run on the host and validate; every state change happens in an ev_ handler.
signal volume_changed(v: int)
signal relax_changed(relaxed: bool)
signal mix_changed
signal level_changed(level: int)
signal overdrive_changed(on: bool)
signal unlocked_changed(count: int)
## A command from this machine's player was refused. Text is player-facing.
signal denied(reason: String)
## The emergency stop, and who pressed it.
signal stopped(peer: int)
## One horn blast. Strength 0..1. Audio and environment can follow the rhythm.
signal pulsed(strength: float)
## Finale: the redline starts, then the housing blows.
signal overloading
signal overloaded

const STEP := 10
const REDLINE_TIME := 1.7
const HURT_JAM := 2.0
## Zombies this close outside the border, or anywhere inside it, jam the dial. Give or take half a grid cell.
const JAM_BORDER := 10.0
## Seconds per beat of the siren song (90 BPM).
const BEAT := 60.0 / 90.0
## Needle angles at silence and at 700, matching the painted arc on the console.
const NEEDLE_MIN := 2.18
const NEEDLE_MAX := -2.18

var volume := 0
var level := 1
## Percent per tier, always sums to 100.
var mix := PackedInt32Array([100, 0, 0, 0, 0])
var unlocked := 1
var relaxed := true
## Seconds left of the reverb wind-down after dropping to 0.
var spin_down := 0.0
var overdrive := 0.0
var overdrive_cd := 0.0
var dead := false

## The tower model being animated. Found on the "siren" building; test scenes may set it.
var rig: Node3D
var _spins: Array[Node3D] = []
var _glows: Array[Node3D] = []
## Console pieces in the art: dial needle, volume lever, the green "calm" lamp.
var _needle: Node3D
var _lever: Node3D
var _lever_x := 0.0
var _calm: Node3D
var _gauge := 0.0
## Tip of the mast (sound rings start here) and the red lamp, in local space.
var _head := Vector3(0, 9, 0)
var _lamp := Vector3(0, 9, 0)
var _spot: SpotLight3D
var _omni: OmniLight3D
var _beam: MeshInstance3D
var _pulse_t := 1.0
var _beat_step := -1
var _kick := 0.0
var _spin_speed := 0.0
var _t := 0.0
var _redline := 0.0
var _amp_vol := 0.0
var _amp_usd := 0.0
var _slow_t := 0.0
var _hall_hp := -1.0
var _hall_hurt := 99.0
var _jam_cells := PackedInt32Array()  ## horde grid cells inside JAM_BORDER, empty until asked for
var _debris: Array[Dictionary] = []

func _enter_tree() -> void: Game.siren = self
func _exit_tree() -> void:
	if Game.siren == self: Game.siren = null

func _ready() -> void:
	var p: Array = DB.siren.position
	position = Vector3(p[0], Game.terrain.height_at(p[0], p[2]) if Game.terrain else 0.0, p[2])
	_spot = SpotLight3D.new(); _spot.spot_range = 85.0; _spot.spot_angle = 24.0; _spot.spot_attenuation = 0.6
	_spot.light_color = Color(1.0, 0.25, 0.15); _spot.light_energy = 0.0; _spot.visible = false
	add_child(_spot)
	_omni = OmniLight3D.new(); _omni.omni_range = 22.0; _omni.light_color = Color(1.0, 0.3, 0.2); _omni.light_energy = 0.0
	add_child(_omni)
	_beam = MeshInstance3D.new()
	var cone := CylinderMesh.new(); cone.top_radius = 0.35; cone.bottom_radius = 9.0; cone.height = 46.0
	cone.radial_segments = 20; cone.rings = 1; cone.cap_top = false; cone.cap_bottom = false
	_beam.mesh = cone; _beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new(); sh.code = BEAM_SHADER
	var m := ShaderMaterial.new(); m.shader = sh; _beam.material_override = m
	# The cone hangs from the lamp along the light's -Z.
	_beam.rotation.x = PI * 0.5; _beam.position.z = -23.0
	_spot.add_child(_beam)

const BEAM_SHADER := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.28, 0.16, 1.0);
uniform float power = 0.0;
void fragment() {
	float rim = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float along = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);
	ALBEDO = tint.rgb * power * rim * along * along;
}"

# ---------------------------------------------------------------- readings

## Leaving the zone stirs them up. danger grows for as long as somebody is out there, and the distance sets how fast: slowly one step
## outside the base, in seconds right at the portal (out in the wild on the round map). The boldest player counts, and it calms
## down once all are home. At 1 a siren at 100% calls like one at 150%.
const DANGER := 0.5
const WILD := 90.0
## Seconds from calm to the worst, at the edge of the base and at the portal, and back again at home.
const STIR := Vector2(150.0, 15.0)
const CALM := 12.0
var danger := 0.0
## How far out this is: 0 inside the base, 1 at the portal.
static func danger_at(p: Vector3) -> float:
	if Game.build == null: return 0.0
	var out := Game.build.border_distance(p)
	if out <= 0.0: return 0.0
	if not Terrain.canyon(): return clampf(out / WILD, 0.0, 1.0)
	return clampf((Game.build.front() - p.z) / maxf(1.0, Game.build.front() - Terrain.DREAD - 4.0), 0.0, 1.0)
func _smell(dt: float) -> void:
	var top := 0.0
	for id: int in Game.players:
		var p: Node3D = Game.players[id] if is_instance_valid(Game.players[id]) else null
		if p and p.is_inside_tree() and not p.get(&"downed") and not DreadGate._spared(id, p): top = maxf(top, danger_at(p.global_position))
	danger = minf(1.0, danger + dt * lerpf(1.0 / STIR.x, 1.0 / STIR.y, top)) if top > 0.0 else maxf(0.0, danger - dt / CALM)
	_out_t = minf(OUT_AFTER, _out_t + dt) if top > 0.0 else maxf(0.0, _out_t - dt * OUT_AFTER / HOME_AFTER)
	if _out_t >= OUT_AFTER: _out = true
	elif _out_t <= 0.0: _out = false
## Somebody of the crew is out there: that alone calls like a dial at 10%, at rest as well, and up to 50% the longer and the further
## out they are. A step over the line and back is not worth a horn blast yet.
const OUT_LEAST := 10
const OUT_MOST := 50
const OUT_AFTER := 1.0
const HOME_AFTER := 3.0
var _out_t := 0.0
var _out := false
## Somebody made a noise out there, see Ambush. On every machine, like danger itself.
func stirred_up(by: float) -> void: danger = minf(1.0, danger + by); _out_t = OUT_AFTER; _out = true
func outing() -> int: return mini(OUT_LEAST + int(danger * (OUT_MOST - OUT_LEAST) / STEP) * STEP, OUT_MOST) if _out and not dead and GameState.phase == GameState.Phase.PLAYING else 0
## Is this player beyond the line right now?
static func is_out(peer: int) -> bool:
	var p: Node3D = Game.players[peer] if is_instance_valid(Game.players.get(peer)) else null
	return p != null and p.is_inside_tree() and danger_at(p.global_position) > 0.0

func cap() -> int: return DB.siren.levels[level - 1].cap
## The top of the dial is painted red: more than a fresh tower of that level can expect to hold, and every kill pays more.
const RED_FROM := 0.75
const RED_PAY := 0.25
## While a boss is around nobody hides from it: the dial goes no lower than this share of its end.
const BOSS_LEAST := 0.5
## Host: what the crew wants below that, LEAVE when nothing. It comes back when the last boss has fallen.
var own := LEAVE
## Rung for and on its way counts as well.
func boss_here() -> bool:
	var m := Game.bosses
	return m != null and not dead and GameState.active() and (m.fighting() or m.called or m.finale != BossManager.Finale.NONE)
## The lowest the dial goes right now. The dial moves in tens, but half of 430 is 215 all the same.
func lowest() -> int: return maxi(ceili(cap() * BOSS_LEAST) if boss_here() else 0, outing())
func lowest_text() -> String: return ("A boss is here: %d%% is the lowest" if boss_here() else "Somebody is outside: %d%% is the lowest") % lowest()
func in_red(v := volume) -> bool: return v > cap() * RED_FROM and not dead
## Meters from the Town Hall that this tower can call from.
func pull() -> float: return DB.siren.levels[level - 1].pull
## Volume after Overdrive and Amplifiers. This drives spawning.
func effective() -> float:
	# While it redlines the needle, the HUD and the sky follow it past the end of the scale.
	if _redline > 0.0: return lerpf(700.0, 1000.0, 1.0 - _redline / REDLINE_TIME)
	if volume <= 0 or dead: return 0.0
	return volume * call_mult()
## Everything that comes on top of the dial, in zombies: "+50%" is half as many again on every level. The dial alone picks the
## place on the curve, so a brave player or an Amplifier never counts as a whole tower level.
func call_mult(over := overdrive > 0.0) -> float: return (1.0 + _amp_vol) * (1.0 + stir()) * (1.0 + float(DB.siren.overdrive.boost) * 0.01 if over else 1.0)
## The louder it calls, the faster they all run (owner's rule, December 2026), from 100% on; up to there everybody walks their own pace. Never more than twice: [zombeans called, speed x]. Goes by what is really
## called, so Overdrive, Amplifiers and somebody outside speed them up too. The needle's swing smooths it, nobody jumps into a sprint.
const HURRY: Array[Vector2] = [Vector2(100, 1.0), Vector2(200, 1.5), Vector2(400, 1.8), Vector2(900, 2.0)]
static func speed_at(called: float) -> float: return WaveDirector.curve(HURRY, clampf(called, HURRY[0].x, HURRY[-1].x))
## And back: what was called when somebody runs this fast.
static func called_at(fast: float) -> float:
	for i in range(1, HURRY.size()):
		if fast <= HURRY[i].y: return lerpf(HURRY[i - 1].x, HURRY[i].x, clampf(inverse_lerp(HURRY[i - 1].y, HURRY[i].y, fast), 0.0, 1.0))
	return HURRY[-1].x
var _hurry := 1.0
func speed() -> float: return _hurry
## What somebody gets who is called right now, and keeps (HordeManager.drive).
func called_speed() -> float: return speed_at(volume * call_mult()) if volume > 0 and not dead else 1.0
func _run_up(dt: float) -> void: _hurry = move_toward(_hurry, speed_at(volume * call_mult()) if volume > 0 and not dead else 1.0, dt * 0.8)
## A tenth more from the first step outside, half as many again at the worst.
func stir() -> float: return lerpf(0.1, DANGER, danger) if danger > 0.0 or _out else 0.0
func pay() -> float: return float((WaveDirector.LANE_PAY if Terrain.canyon() else RingDirector.PAY)[clampi(level, 0, 6)])
## Coin multiplier for kills right now, or with another volume and Overdrive.
func usd_mult(v := volume, over := overdrive > 0.0) -> float:
	if dead: return 1.0
	return (1.0 + (float(DB.siren.overdrive.usd_bonus) if over else 0.0) + (RED_PAY if in_red(v) else 0.0) + _amp_usd) * pay()
## Cost of the next tower level, {} at the top.
func upgrade_cost() -> Dictionary: return Boons.cheaper(GameState.priced(DB.siren.levels[level].cost, level >= 3), &"siren_cost") if level < DB.siren.levels.size() else {}
## Cost of the next frequency channel, {} when all are open.
func unlock_cost() -> Dictionary: return GameState.priced(DB.tiers[unlocked].unlock, unlocked >= 3) if unlocked < DB.tiers.size() else {}

## "" when Relax is allowed, else why it is jammed.
func jam_reason() -> String:
	if dead: return "The Siren is kaput"
	var r: float = DB.siren.jam_radius
	if Game.horde:
		if not Game.horde.in_radius(Vector3.ZERO, r, 1).is_empty(): return "Can't relax yet: zombeans at the Town Hall"
		for b in Game.horde.bigs:
			if b and not b.dead and Vector2(b.global_position.x, b.global_position.z).length() - b.radius < r:
				return "Can't relax yet: a boss is at the Town Hall"
	if _hall_hurt < HURT_JAM: return "Can't relax yet: Town Hall under attack"
	if Game.horde and Game.build:
		for c in _near_base():
			if Game.horde._count[c] > 0: return "Can't relax yet: zombeans in or near the base"
		for b in Game.horde.bigs:
			if b and not b.dead and Game.build.border_distance(b.global_position) - b.radius < JAM_BORDER: return "Can't relax yet: a boss in or near the base"
	return ""

## The HUD asks many times a second, so the cells are picked once and again when the border moves.
func _near_base() -> PackedInt32Array:
	if not _jam_cells.is_empty(): return _jam_cells
	if not Game.build.border_changed.is_connected(_jam_cells_stale): Game.build.border_changed.connect(_jam_cells_stale)
	var n := HordeManager.HN; var size := HordeManager.HCELL
	for c in n * n:
		var at := Vector3((c % n) * size - HordeManager.HALF + size * 0.5, 0, (c / n) * size - HordeManager.HALF + size * 0.5)
		if Game.build.border_distance(at) < JAM_BORDER: _jam_cells.append(c)
	return _jam_cells
func _jam_cells_stale() -> void: _jam_cells.clear()

## Tests and the build side can report Town Hall damage directly; hp is watched as well.
func note_hall_damage() -> void: _hall_hurt = 0.0

# ---------------------------------------------------------------- what a setting would bring

## The console asks this about what somebody is about to set, so nothing here reads the dial itself.
## Kills a second with that setting. Bigger ones are several each.
func due(v: int, m: PackedInt32Array, over: bool) -> float: return bodies(v, m, over) * HordeManager.kills_in(Array(SeedTwist.crowd(m)))
## Zombeans a second with it, every one that stands for several counted as that many of its kind.
func bodies(v: int, m: PackedInt32Array, over: bool) -> float:
	if v <= 0 or dead: return 0.0
	var d := Game.director; var more := 1.0
	# The director answers for the dial as it stands. The end of the scale has a flood of its own.
	if d: more = d.supply() * d.flood * (WaveDirector.FLOOD if v >= cap() else 1.0) / (WaveDirector.FLOOD if d.full else 1.0)
	return WaveDirector.kills_per_second(v, level, SeedTwist.crowd(m)) * call_mult(over) * more
## Coins of an average kill.
func due_usd(v: int, m: PackedInt32Array, over: bool) -> float:
	var c := SeedTwist.crowd(m); var usd := 0.0
	for t in 5: usd += c[t] * 0.01 * float(DB.tiers[t].usd) * HordeManager.KILLS[t]
	return usd / HordeManager.kills_in(Array(c)) * usd_mult(v, over)

enum Risk { QUIET, STEADY, BUSY, DANGEROUS }
const RISK: Array[String] = ["Quiet", "Steady", "Busy", "Dangerous"]
## Where each word after the first begins, as a share of what the village can take. Measured, see measure_risk.gd.
const RISK_AT: Array[float] = [0.3, 0.6, 0.95]
## How that setting would go for this village right now.
func risk(v: int, m: PackedInt32Array, over: bool) -> Risk:
	var k := strain(v, m, over)
	# Paper is patient: a hall that is being hit right now cannot take as much, whatever the sums say.
	if k > 0.0 and v >= volume and volume > 0 and _hall_hurt < 4.0 and Game.build and is_instance_valid(Game.build.town_hall) and Game.build.town_hall.ratio() < SirenKeeper.SCRATCH: return Risk.DANGEROUS
	return RISK_AT.filter(func(at: float) -> bool: return k >= at).size() as Risk
## Health that walks in every second over the health the village can shoot away in that time.
func strain(v: int, m: PackedInt32Array, over: bool) -> float:
	var n := bodies(v, m, over)
	if n <= 0.0 or Game.horde == null: return 0.0
	var c := SeedTwist.crowd(m); var hp := 0.0
	for t in 5: if c[t] > 0: hp += c[t] * 0.01 * Game.horde.birth_hp(t) / (1.0 - DB.tiers[t].armor)
	return n * hp / maxf(1.0, strength(n))

## Damage a second of all turrets, soldiers and players against n zombeans a second. A gun that hits many needs many to hit. On
## paper: measured, what misses is about made up for by heads, fire, cold and walls.
func strength(n: float) -> float:
	var out := 0.0; var crowd := 1.0 + n
	if Game.turrets:
		for r: TurretRig in Game.turrets._rigs:
			if r.gone or not is_instance_valid(r.b) or not r.b.powered: continue
			out += r.shot * r.rate * r.boost * minf(_wide(r), crowd)
	if Game.units:
		for x: Soldier in Game.units._men: if x.st != Soldier.St.DEAD: out += x.shot * x.rate * minf(3.0 if x.mode == 1 else 1.0, crowd)
	out *= Game.horde.fury
	for peer: int in Game.players: out += _hand(peer, crowd) * Game.horde.hand_fury()
	return out
## How many a turret hurts at once when enough of them come.
static func _wide(r: TurretRig) -> float:
	match r.fx:
		TurretRig.Fx.FLAME, TurretRig.Fx.FROST, TurretRig.Fx.SHELL: return maxf(1.0, r.cap * 0.35)
		TurretRig.Fx.ARC: return maxf(1.0, r.jumps * 0.7)
		TurretRig.Fx.LASER: return (1.0 + (r.pierce - 1) * 0.5) * lerpf(1.0, r.ramp, 0.5)
	return 1.0 + (r.pierce - 1) * 0.5
## The best gun a player owns.
static func _hand(peer: int, crowd: float) -> float:
	var who: Node = Game.players[peer] if is_instance_valid(Game.players[peer]) else null
	if who == null or who.get(&"downed") or Game.gadgets == null: return 0.0
	var best := 0.0
	for id: String in Game.gadgets.loadout(peer).weapons:
		var w: WeaponData = Game.gadgets.gun_of(peer, id)
		if w == null: continue
		var many := 6.0 if w.mode == "spray" or float(w.p("aoe")) > 0.0 else 1.0 + float(w.p("pierce")) * 0.5 + float(w.p("chain")) * 0.5
		best = maxf(best, w.volley() * w.rate * minf(many, crowd))
	return best

# ---------------------------------------------------------------- commands (host)

## code tells the machines what kind of refusal it was: &"jam" or nothing. The text is only for reading.
func _deny(why: String, code := &"") -> void: Net.send_to(Net.cmd_sender, &"siren", &"ev_denied", [why, code])
func _open() -> bool: return Net.is_host() and not dead and GameState.phase == GameState.Phase.PLAYING
## The count stands at a gate: this calls the boss behind it, before it runs out of patience (BossManager.PATIENCE).
func cmd_ring() -> void:
	if not Net.is_host() or dead: return
	if not GameState.waiting(): _deny("Nobody to ring for yet" if not GameState.full() else "It is already here"); return
	GameState.stat(Net.cmd_sender, "siren")
	Net.broadcast(&"siren", &"ev_called"); call_boss()
## Host: whoever waits behind this gate comes now, The Colossus included.
func call_boss() -> void:
	if Game.bosses == null: return
	if GameState.kills >= GameState.goal: Game.bosses.start_finale()
	else: ring()
## Host: calls the boss of this gate. The bell itself nudges a silent dial, so the crew's own setting is read before it.
func ring() -> void:
	var was := volume; Game.bosses.ring_gate()
	if own == LEAVE and was < lowest(): own = was
	_mind_boss()

## Host: nobody sits a boss out at 10%. The dial is lifted while one is around, and goes back to what the crew had chosen after
## the last one, unless somebody has set it again meanwhile. The same goes for somebody outside, see outing().
var _boss_was := false
func _mind_boss() -> void:
	if not Net.is_host() or dead or RunSave.loading: return
	var low := lowest(); var v := volume
	if low > 0:
		if volume >= low: return
		if own == LEAVE: own = volume
		v = low
	elif own != LEAVE: v = mini(own, cap()); own = LEAVE
	if v == volume: return
	if low > 0: _boss_was = boss_here()
	Net.broadcast(&"siren", &"ev_boss" if _boss_was else &"ev_outing", [v, low > 0]); _tell_keeper()
## The Keeper takes a dial that moved by itself for a new wish. This was none.
func _tell_keeper() -> void: if Game.auto: Game.auto.keeper.moved(volume)

## The console sends all it has changed in one go: a mix (empty: as it is) and Overdrive along with the volume (LEAVE: as it is).
## All of it happens or nothing does. It is one command under its old name, so the crew's log tells it as one change, and a host who
## keeps the dial to himself keeps this as well.
const LEAVE := -1
func cmd_set_volume(v: int, m := PackedInt32Array(), over := false) -> void:
	if not _open(): return
	var dial := v != LEAVE or (m.is_empty() and not over)
	v = clampi(int(roundf(v / float(STEP))) * STEP, 0, cap()) if dial else volume
	var low := lowest(); var wish := v
	if dial: v = maxi(v, low)
	var turned := dial and v != volume
	if turned and v == 0:
		var why := jam_reason()
		if why != "": _deny(why, &"jam"); return
	if over and overdrive <= 0.0:
		var why := overdrive_why(v)
		if why != "": _deny(why); return
	else: over = false
	var mixed := m.size() == mix.size() and unlocked > 1
	if mixed: m = _normalized(m.duplicate(), unlocked); mixed = m != mix
	if turned or mixed or over: GameState.stat(Net.cmd_sender, "siren")
	if dial:
		own = wish if wish < low else LEAVE
		if Game.auto: Game.auto.dial_by_hand(wish)
	if mixed: _new_mix(m)
	if turned: Net.broadcast(&"siren", &"ev_volume", [v])
	if turned and v > 0: Net.broadcast(&"siren", &"ev_called")
	if over: Net.broadcast(&"siren", &"ev_overdrive", [true])
	if dial and wish < low: _tell_keeper(); _deny(lowest_text())
func _new_mix(m: PackedInt32Array) -> void:
	Net.broadcast(&"siren", &"ev_mix", [m])
	if Game.auto: Game.auto.mix_by_hand()

## The emergency stop. Nobody new comes from this moment on, whatever is going on in the base. Those already here still have
## to be dealt with: as soon as the base is clear the Siren winds down and the rest lie down to sleep.
func cmd_cut() -> void:
	if not _open(): return
	if volume <= 0: _deny("The Siren is already resting"); return
	# They smell whoever is out there. Nobody hushes that from the meadow.
	if is_out(Net.cmd_sender): _deny("No emergency stop out here. Get back to the base first"); return
	GameState.stat(Net.cmd_sender, "siren")
	if Game.auto: Game.auto.dial_by_hand(0)
	# Not with a boss around: down as far as it goes, and the rest once that one is dead. The horde keeps its heart, or pressing
	# this again and again would empty the field.
	if lowest() > 0: own = 0; Net.broadcast(&"siren", &"ev_lowest", [Net.cmd_sender, mini(volume, lowest())]); _tell_keeper(); return
	if Game.director: Game.director.scatter()
	Net.broadcast(&"siren", &"ev_cut", [Net.cmd_sender])

## Raise or lower a tier. The largest other open tier pays or receives, so the sum stays 100.
func cmd_shift_mix(tier: int, delta: int) -> void:
	if not _open() or tier < 0 or tier >= unlocked or unlocked < 2 or delta == 0: return
	var m := shifted(mix, tier, delta, unlocked)
	if m == mix: return
	GameState.stat(Net.cmd_sender, "siren")
	_new_mix(m)

## The same by its new share, for the sliders.
func cmd_set_mix(tier: int, share: int) -> void:
	if tier >= 0 and tier < mix.size(): cmd_shift_mix(tier, clampi(share, 0, 100) - mix[tier])

static func shifted(from: PackedInt32Array, tier: int, delta: int, open: int) -> PackedInt32Array:
	var m := from.duplicate()
	var steps := absi(delta) / STEP; var up := delta > 0
	for k in steps:
		if (up and m[tier] >= 100) or (not up and m[tier] <= 0): break
		var other := -1
		for i in open:
			if i != tier and (other < 0 or m[i] > m[other]): other = i
		if other < 0 or (up and m[other] <= 0): break
		var d := STEP if up else -STEP
		m[tier] += d; m[other] -= d
	return _normalized(m, open)

## Guard against bad input: whole steps, nothing below 0, sum exactly 100.
static func _normalized(m: PackedInt32Array, open: int) -> PackedInt32Array:
	var sum := 0
	for i in m.size():
		m[i] = clampi(int(roundf(m[i] / float(STEP))) * STEP, 0, 100) if i < open else 0
		sum += m[i]
	while sum != 100:
		var big := 0
		for i in open:
			if m[i] > m[big]: big = i
		var d := clampi(100 - sum, -STEP, STEP)
		m[big] += d; sum += d
	return m

func cmd_unlock() -> void:
	if not _open(): return
	if unlocked >= DB.tiers.size(): _deny("All five horns are open"); return
	if not Economy.spend(unlock_cost()): _deny("Need %s" % Economy.cost_text(unlock_cost())); return
	Net.broadcast(&"siren", &"ev_unlocked", [unlocked + 1])

func cmd_upgrade() -> void:
	if not _open(): return
	if level >= DB.siren.levels.size(): _deny("The Siren is at full power"); return
	if not Economy.spend(upgrade_cost()): _deny("Need %s" % Economy.cost_text(upgrade_cost())); return
	Net.broadcast(&"siren", &"ev_level", [level + 1])

## "" when Overdrive may start at that volume, else why not.
func overdrive_why(v: int) -> String:
	var o: Dictionary = DB.siren.overdrive
	if level < int(o.min_level): return "Overdrive needs a level %d Siren" % int(o.min_level)
	if v <= 0: return "Turn the Siren on first"
	# One rush at a time: the boss drives them on already. Bosses have a bell and a clock of their own, see cmd_ring.
	if Game.bosses and Game.bosses.fighting(): return "Not while a boss is here"
	return "Overdrive ready in %d s" % ceili(overdrive_cd) if overdrive_cd > 0.0 else ""
func cmd_overdrive() -> void:
	if not _open(): return
	var why := overdrive_why(volume) if overdrive <= 0.0 else ""
	if why != "": _deny(why); return
	if overdrive > 0.0: return
	GameState.stat(Net.cmd_sender, "siren")
	Net.broadcast(&"siren", &"ev_overdrive", [true])

## Finale: blow up and stay dead. Host only; safe to call twice.
func overload() -> void:
	if dead or not Net.is_host(): return
	Net.broadcast(&"siren", &"ev_overload")

# ---------------------------------------------------------------- events (everyone)

var deny_code := &""
func ev_denied(why: String, code := &"") -> void:
	deny_code = code
	denied.emit(why)
	if code == &"jam": Audio.play_at(&"siren_jammed", global_position + Vector3.UP * 1.5)
	else: Audio.ui(&"ui_deny")
	if Game.hud: Game.hud.toast(why if code != &"jam" else why + ". " + HudStatus.stop_text(), Color("#e8423a"))

## A player had their hand on it: this is the only time it is heard.
func ev_called() -> void: Audio.siren_call()
func ev_volume(v: int) -> void:
	var was := volume
	volume = v
	if v == 0:
		if overdrive > 0.0: ev_overdrive(false)
		spin_down = DB.siren.spin_down
	else:
		spin_down = 0.0; cut = false
		_set_relaxed(false)
		if was == 0: _pulse_t = 0.0
	volume_changed.emit(v)

## True from the emergency stop until everything is quiet, or somebody turns the dial up again.
var cut := false
func ev_cut(peer: int) -> void:
	ev_volume(0); cut = true; stopped.emit(peer)
	Audio.play_at(&"siren_jammed", _top())
	if Game.fx: Game.fx.shockwave(global_position + Vector3.UP * 0.4, 14.0, Color("#8fd14f"), 0.8)
	if Game.hud: Game.hud.toast(("Siren stopped by %s. " % Net.name_of(peer) if Net.roster.size() > 1 else "Siren stopped. ") + "Clear the base and the rest fall asleep.", Color("#8fd14f"))

## The stop with a boss around. Whoever pressed it reads why that is all.
func ev_lowest(peer: int, v: int) -> void:
	if v != volume: ev_volume(v)
	stopped.emit(peer)
	if peer == Net.my_id(): ev_denied(lowest_text())
## A boss lifts the dial, or the last one is gone and it goes back.
func ev_boss(v: int, here: bool) -> void:
	ev_volume(v)
	# Back to silence is like the emergency stop: they lie down once the base is clear.
	if v == 0: cut = true
	if Game.hud: Game.hud.toast("A boss is here: Siren up to %d%%" % v if here else "The boss is gone: Siren back to %d%%" % v if v > 0 else "The boss is gone: the Siren goes quiet", Color("#ffc93c"))

## Somebody went out and the dial went up for it, or they are all home and it goes back.
func ev_outing(v: int, out: bool) -> void:
	var was := volume; ev_volume(v)
	if v == 0: cut = true
	if Game.hud == null or (out and was >= OUT_LEAST): return
	var me := is_out(Net.my_id())
	Game.hud.toast("%s outside: they smell %s. Siren at %d%%" % ["You are" if me else "A friend is", "you" if me else "them", v] if out else "Everybody is home: Siren back to %d%%" % v if v > 0 else "Everybody is home: the Siren goes quiet", Color("#ffc93c"))

var _told := {}
## Host: somebody shoots sleepers from inside.
func sleeper_shot(peer: int) -> void:
	if GameState.run_time - float(_told.get(peer, -99.0)) < 15.0: return
	_told[peer] = GameState.run_time; Net.send_to(peer, &"siren", &"ev_sleepers")
func ev_sleepers() -> void:
	Audio.ui(&"ui_deny")
	if Game.hud: Game.hud.toast("Sleepers pay %d%% while you stand in the base. Step outside for full pay" % roundi(HordeManager.SLEEPER_PAY * 100.0), Color("#ffc93c"))

var _stir_t := 0.0; var _help_t := 0.0
## What this machine's player should know: you woke them, or there is a way out.
func _hints(dt: float) -> void:
	_stir_t -= dt; _help_t -= dt
	var p := Game.player
	if p == null or Game.hud == null or Game.horde == null: return
	if relaxed and Game.horde.stirred > (Game.elites.left() if Game.elites else 0) and _stir_t <= 0.0 and Game.build and Game.build.border_distance(p.global_position) > 0.0:
		_stir_t = 25.0; Game.hud.toast("You are outside. Sleepers near you wake up", Color("#e8423a"))
	if not relaxed and volume > 0 and _hall_hurt < 0.5 and _help_t <= 0.0:
		_help_t = 60.0; Game.hud.toast("Town Hall under attack! Too many? %s" % HudStatus.stop_text(), Color("#e8423a"))

func ev_relaxed(on: bool) -> void:
	spin_down = 0.0; cut = false
	_set_relaxed(on)

func _set_relaxed(on: bool) -> void:
	if Game.horde: Game.horde.relaxed = on
	if on == relaxed: return
	relaxed = on
	relax_changed.emit(on)

func ev_mix(m: PackedInt32Array) -> void:
	mix = m.duplicate(); mix_changed.emit()
	Audio.play_at(&"siren_shift", _top())

func ev_unlocked(n: int) -> void:
	unlocked = n
	unlocked_changed.emit(n); mix_changed.emit()

func ev_level(l: int) -> void:
	level = l
	_swap_model()
	if Game.fx:
		Game.fx.build_puff(global_position, Vector2(5, 5))
		Game.fx.shockwave(global_position + Vector3.UP * 0.4, 18.0, Color("#ffc93c"), 1.0)
	# Said once per step, and only while it holds: see HordeManager.loud_hp().
	var tough := HordeManager.loud_at(l)
	if Game.hud and Game.horde and Game.horde.loud_hp() > 1.0 and l > 1 and tough > HordeManager.loud_at(l - 1): Game.hud.toast("Tougher zombeans hear it now: %d%% more health and harder fists until First Light" % roundi((tough - 1.0) * 100.0), Color("#e8423a"))
	level_changed.emit(l)

func ev_overdrive(on: bool) -> void:
	if on:
		overdrive = DB.siren.overdrive.duration; overdrive_cd = DB.siren.overdrive.cooldown * Boons.mult(&"overdrive_wait")
		GameState.overdrives += 1
		if Game.fx: Game.fx.shockwave(_top(), 70.0, Color("#ff5a1f"), 1.6); Game.fx.shake(0.5, global_position)
		Audio.play_at(&"overdrive_on", _top(), 4.0)
	else: overdrive = 0.0; Audio.play_at(&"overdrive_off", _top())
	overdrive_changed.emit(on)

func ev_overload() -> void:
	if dead: return
	dead = true; overdrive = 0.0; spin_down = 0.0
	_redline = REDLINE_TIME
	_set_relaxed(false)
	# One recording carries the whine and the bang, so REDLINE_TIME matches it.
	Audio.siren_overload()
	overloading.emit()

## Everything a late joiner needs.
func net_state() -> Dictionary:
	return {"v": volume, "l": level, "m": mix, "u": unlocked, "r": relaxed, "s": spin_down, "o": overdrive, "c": overdrive_cd, "d": dead, "w": danger}
func net_apply(d: Dictionary) -> void:
	volume = d.v; level = d.l; mix = d.m; unlocked = d.u; spin_down = d.s; overdrive = d.o; overdrive_cd = d.c; danger = float(d.get("w", 0.0))
	_set_relaxed(d.r); _swap_model()
	if d.d: dead = true; _wreck(false)
	volume_changed.emit(volume); level_changed.emit(level); mix_changed.emit()
## Saves. Loading is no way around the jam after a blow to the hall.
func save_state() -> Dictionary: return RunSave.pick(self, ["_hall_hurt", "own", "_hurry"])
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)

# ---------------------------------------------------------------- ticking

func _physics_process(dt: float) -> void:
	if Game.horde and Game.horde.relaxed != relaxed: Game.horde.relaxed = relaxed
	if not GameState.active(): return
	_mind_boss(); _run_up(dt); _smell(dt)
	_hall_hurt += dt
	if Game.build and is_instance_valid(Game.build.town_hall):
		var hp := Game.build.town_hall.hp
		if _hall_hp >= 0.0 and hp < _hall_hp - 0.01: _hall_hurt = 0.0
		_hall_hp = hp
	overdrive_cd = maxf(0.0, overdrive_cd - dt)
	# It calls a big one first. The rush it was turned on for begins when that is dealt with.
	if overdrive > 0.0 and not (Game.bosses and Game.bosses.fighting()):
		overdrive = maxf(0.0, overdrive - dt)
		if overdrive == 0.0 and Net.is_host():
			overdrive = 0.0001; Net.broadcast(&"siren", &"ev_overdrive", [false])
	_hints(dt)
	if spin_down > 0.0:
		spin_down = maxf(0.0, spin_down - dt)
		if cut and jam_reason() != "": spin_down = DB.siren.spin_down
		if spin_down == 0.0 and Net.is_host(): Net.broadcast(&"siren", &"ev_relaxed", [true])
	_slow_t -= dt
	if _slow_t <= 0.0: _slow_t = 0.4; _read_amps()
	if not dead: GameState.peak_volume = maxf(GameState.peak_volume, volume)

func _read_amps() -> void:
	_amp_vol = 0.0; _amp_usd = 0.0
	if Game.build == null or not Game.build.has_method(&"amp_bonus"): return
	var a: Variant = Game.build.call(&"amp_bonus")
	var d := DB.building("amplifier")
	if a is Dictionary: _amp_vol = a.get("vol", 0.0); _amp_usd = a.get("usd", a.get("usd_bonus", 0.0))
	elif a is Vector2: _amp_vol = a.x; _amp_usd = a.y
	elif a is float or a is int:
		_amp_vol = a; _amp_usd = float(a) / float(d.p("vol", 0.2)) * float(d.p("usd_bonus", 0.15))

# ---------------------------------------------------------------- the tower

func _building() -> Building:
	if Game.build == null: return null
	for b: Building in Game.build.buildings.values():
		if b.data and b.data.id == "siren": return b
	return null

## BuildSystem redresses its "siren" building on level_changed; only a test rig is ours to swap.
func _swap_model() -> void:
	if rig and is_instance_valid(rig) and rig.get_parent() == self: use_own_model()

## Test scenes have no build system: show the tower ourselves.
func use_own_model() -> void:
	if rig and is_instance_valid(rig): rig.queue_free()
	var d := DB.building("siren")
	rig = ModelLib.building("siren", level, Vector3(d.size.x, d.h, d.size.y))
	add_child(rig); _bind()

func _bind() -> void:
	_spins.clear(); _glows.clear()
	for n: Node3D in rig.find_children("Spin*", "Node3D", true, false): _spins.append(n)
	for n: Node3D in rig.find_children("Glow*", "Node3D", true, false): _glows.append(n)
	_needle = rig.find_child("Needle", true, false) as Node3D
	_lever = rig.find_child("Lever", true, false) as Node3D
	if _lever: _lever_x = _lever.rotation.x
	_calm = rig.find_child("Calm", true, false) as Node3D
	var top := rig.find_child("Top", true, false) as Node3D
	# The mast stands behind the console, so take both height and offset from the art.
	_head = to_local(top.global_position) if top and top.is_inside_tree() else Vector3(0, 9, 0)
	_lamp = to_local(_glows[0].global_position) if not _glows.is_empty() and _glows[0].is_inside_tree() else _head

func _top() -> Vector3: return to_global(_head)

func _find_rig() -> void:
	var b := _building()
	if b and b.model: b.custom_anim = true; rig = b.model; _bind()

func _process(dt: float) -> void:
	_t += dt
	if rig == null or not is_instance_valid(rig):
		_spins.clear(); _glows.clear(); rig = null
		if Engine.get_process_frames() % 20 == 0: _find_rig()
	else:
		var b := _building() if Engine.get_process_frames() % 30 == 0 else null
		if b and b.model and b.model != rig: _find_rig()
	_fly_debris(dt)
	if _redline > 0.0: _redline_tick(dt); return
	if dead:
		_lights(0.0, dt)
		if Game.fx and randf() < dt * 1.4: Game.fx.impact(_top() + Vector3(randf_range(-1, 1), randf_range(-2, 0), randf_range(-1, 1)), Color(1, 0.8, 0.3), 6)
		return
	var e := effective(); var k := clampf(e / 700.0, 0.0, 1.0)
	if e > 0.0:
		if _on_beat(e, dt): _pulse(e, k)
	_kick = move_toward(_kick, 0.0, dt * 1.8)
	var want := 0.0 if e <= 0.0 else lerpf(0.7, 7.5, sqrt(k)) * (1.35 if overdrive > 0.0 else 1.0)
	_spin_speed = lerpf(_spin_speed, want, 1.0 - exp(-dt * 0.9))
	for i in _spins.size(): _spins[i].rotate_object_local(Vector3.UP, _spin_speed * dt * (1.0 if i % 2 == 0 else -1.35))
	for g in _glows:
		g.visible = not relaxed
		# The Doom Array's lamp is a giant eye: it breathes, it does not bounce.
		g.scale = Vector3.ONE * (1.0 + _kick * (0.05 if level >= 6 else lerpf(0.12, 0.4, k)))
	# A tower that is shouting this loudly should not stand still.
	if rig:
		rig.scale = Vector3(1.0 - _kick * 0.02, 1.0 + _kick * 0.035 * (0.4 + k), 1.0 - _kick * 0.02)
	_lights(k, dt)
	_console(clampf(volume / 700.0, 0.0, 1.0), dt)

func _console(want: float, dt: float) -> void:
	if rig == null: return
	_gauge = lerpf(_gauge, want, 1.0 - exp(-dt * 5.0))
	# A nervous needle: it shivers more the closer it gets to red.
	if _needle: _needle.rotation.y = lerpf(NEEDLE_MIN, NEEDLE_MAX, _gauge) + sin(_t * 31.0) * 0.05 * _gauge
	if _lever: _lever.rotation.x = _lever_x - _gauge * 0.9
	if _calm: _calm.visible = relaxed and not dead

## Blasts ride the siren song: every 4th beat when quiet, then every 2nd, then every beat.
## Without sound (muted, headless, still loading) a timer of the same length stands in.
func _on_beat(e: float, dt: float) -> bool:
	var every := pulse_beats(e); var beat := Audio.siren_beat()
	_pulse_t -= dt
	if beat < 0.0: return _pulse_t <= 0.0
	var step := int(beat) / every  # Whole beats on purpose.
	if step == _beat_step: return false
	_beat_step = step
	return true

## One horn blast.
func _pulse(e: float, k: float) -> void:
	_pulse_t = pulse_beats(e) * BEAT
	_kick = 1.0
	# No rings of light: they hung in everybody's view (user). What it does to the ground and the gamepad ends with its sound.
	if not Audio.siren_sounds(): return
	pulsed.emit(k)
	if Game.fx and e >= 450.0: Game.fx.shake(0.05 + 0.1 * k, global_position)

static func pulse_beats(e: float) -> int: return 4 if e < 60.0 else 2 if e < 350.0 else 1

func _lights(k: float, dt: float) -> void:
	var on := k > 0.0
	var p := (0.25 + 0.75 * sqrt(k)) if on else 0.0
	_spot.position = _lamp
	_spot.rotation = Vector3(-0.22 - 0.05 * sin(_t * 0.7), _spot.rotation.y - dt * lerpf(0.5, 3.2, k), 0.0)
	_spot.light_energy = lerpf(_spot.light_energy, p * 26.0, 1.0 - exp(-dt * 3.0))
	_spot.visible = _spot.light_energy > 0.05
	(_beam.material_override as ShaderMaterial).set_shader_parameter("power", _spot.light_energy / 26.0 * (0.22 + 0.25 * _kick))
	_omni.position = _lamp
	_omni.light_energy = p * (0.6 + _kick * 5.0) * lerpf(0.4, 1.0, FXManager.soft())
	_omni.visible = on

# ---------------------------------------------------------------- finale

func _redline_tick(dt: float) -> void:
	_redline -= dt
	var u := 1.0 - _redline / REDLINE_TIME
	# It heats up in soft swells, two a second. A fast red blink could cause seizures.
	_kick = 0.45 + 0.35 * u + 0.2 * sin(_t * TAU * 2.0)
	for i in _spins.size(): _spins[i].rotate_object_local(Vector3.UP, lerpf(8.0, 40.0, u * u) * dt * (1.0 if i % 2 == 0 else -1.0))
	if rig: rig.rotation.z = sin(_t * 47.0) * 0.045 * u; rig.rotation.x = sin(_t * 39.0) * 0.045 * u
	_lights(1.0, dt * 3.0); _console(1.08, dt)
	_pulse_t -= dt
	if _pulse_t <= 0.0 and Game.fx:
		_pulse_t = 0.36
		Game.fx.shockwave(_top(), lerpf(30.0, 90.0, u), Color(1.0, 0.25 + 0.5 * u, 0.15 + 0.6 * u), 0.8)
		Game.fx.impact(_top() + Vector3(randf_range(-1.5, 1.5), randf_range(-3, 1), randf_range(-1.5, 1.5)), Color(1, 0.85, 0.4), 14)
		Game.fx.shake(0.15 + 0.35 * u, global_position)
	if _redline <= 0.0: _blow()

func _blow() -> void:
	volume = 0; volume_changed.emit(0)
	if Game.fx:
		Game.fx.explosion(_top(), 13.0, &"fire"); Game.fx.explosion(_top() + Vector3(1.5, -3, 1), 8.0, &"shell")
		Game.fx.shockwave(_top(), 160.0, Color(1.0, 0.85, 0.6), 1.8)
		Game.fx.shockwave(global_position + Vector3.UP * 0.4, 110.0, Color(1.0, 0.4, 0.2), 1.6)
		Game.fx.shake(1.6)
	_wreck(true)
	overloaded.emit()

## Horns fly off, the mast is left leaning and smoking.
func _wreck(fly: bool) -> void:
	_redline = 0.0
	if rig and is_instance_valid(rig):
		rig.scale = Vector3.ONE; rig.rotation = Vector3(0.05, rig.rotation.y, -0.17)
		for n in _spins + _glows: n.visible = false
		if _calm: _calm.visible = false
	if not fly: return
	for k in 9:
		var mi := MeshInstance3D.new(); var c := CylinderMesh.new()
		c.top_radius = 0.28; c.bottom_radius = 1.15; c.height = 2.1; c.radial_segments = 12; c.rings = 1
		var m := StandardMaterial3D.new(); m.albedo_color = Color("#e8423a") if k % 3 else Color("#4a5160"); m.roughness = 0.6
		mi.mesh = c; mi.material_override = m; mi.scale = Vector3.ONE * randf_range(0.6, 1.2)
		add_child(mi); mi.position = _head
		var a := TAU * k / 9.0 + randf() * 0.5
		_debris.append({"n": mi, "v": Vector3(cos(a), 0, sin(a)) * randf_range(7, 17) + Vector3.UP * randf_range(9, 20), "w": Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9)), "rest": false})

func _fly_debris(dt: float) -> void:
	for d in _debris:
		if d.rest: continue
		var n: Node3D = d.n
		d.v.y -= 20.0 * dt
		n.position += d.v * dt; n.rotation += d.w * dt
		var g := (Game.terrain.height_at(n.global_position.x, n.global_position.z) if Game.terrain else 0.0) + 0.5
		if n.global_position.y < g:
			n.global_position.y = g
			d.v = Vector3(d.v.x * 0.5, -d.v.y * 0.35, d.v.z * 0.5); d.w *= 0.5
			if absf(d.v.y) < 1.2: d.rest = true
