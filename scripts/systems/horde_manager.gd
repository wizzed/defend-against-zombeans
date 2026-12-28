class_name HordeManager extends Node3D
## Data-driven horde: up to MAX zombies as flat arrays, simulated on worker threads at 30 Hz
## and drawn by HordeView. No nodes, no physics bodies.
const MAX := 8000
const DT := 1.0 / 30.0
static var HN := 64
const HCELL := 8.0
static var HALF := 256.0
const CHUNK := 400
const DIE_TIME := 0.42
## Seconds from appearing in a portal (or under the ground) to standing on its own feet. Shader work, see HordeFx.
const RISE := 1.3
## Swings per second against buildings.
const ATTACK_RATE := 0.55
## Bodies a floor trap bites at full strength, per 2 m cell (a Heavy counts for two). Seconds tar clings to the feet.
const BITE := 4.0
const TAR_TIME := 1.5
enum Mode { NEAREST, STRONGEST, DENSEST }
enum Src { TURRET, PLAYER, UNIT, HAZARD, BLAST, CHEAT }
## Damage flags.
const HEAD := 1
const NO_FX := 2
## Status bits, shared with zombie.gdshader.
const S_BURN := 1; const S_SLOW := 2; const S_ACID := 4; const S_ATTACK := 8
## S_MARK: marching as a boss escort.
const S_MARK := 16; const S_VAR_A := 32; const S_VAR_B := 64; const S_DYING := 128
## The Siren is off, but this one has noticed a player outside the base and is up again.
const S_AWAKE := 256
## The Colossus spits them out: always after the nearest player, however far. They wear both bits of the variants.
const LAVA := 5
## Gold for a sleeper, whoever shoots it and from wherever.
const SLEEPER_PAY := 0.2
## Once up they stay up this long, and as long as they are in or near the base. One who gets up wakes those around it.
const WAKE_TIME := 12.0
## Meters from the base within which nobody falls asleep the moment the Siren goes quiet.
const STILL_UP := 40.0
const RIPPLE := 6.0
const RIPPLE_WAIT := 0.5
## The Siren starts: sleepers get up from the tower outward, the last ones this much later.
const MORNING := 10.0
## Closer than this they come straight at a player and through whatever is in between; further off they look for a way.
const CLOSE := 10.0
## Someone on a ledge up to this high is still clawed at by those right below.
const CLIMB := 6.0
## How high up they still get at somebody: a Shambler not over a full grown wall, a Heavy over most of them.
static func grasp(t: int) -> float: return (DB.tiers[t].height + 0.6) * 0.7
## How many hunt one player at once: this many and so many more per Siren level. The others keep marching.
const PACK := 40
const PACK_LEVEL := 20
const NONE := -1

var nav := FlowField.new()
var hunt := HuntField.new()
var brawl := HordeBrawl.new(self)
var px := PackedFloat32Array(); var py := PackedFloat32Array(); var pz := PackedFloat32Array()
var vx := PackedFloat32Array(); var vz := PackedFloat32Array()
var hp := PackedFloat32Array(); var spd := PackedFloat32Array(); var phase := PackedFloat32Array()
var flash := PackedFloat32Array(); var scl := PackedFloat32Array(); var hop := PackedFloat32Array()
var slow_t := PackedFloat32Array(); var slow_v := PackedFloat32Array(); var stun_t := PackedFloat32Array()
var burn_t := PackedFloat32Array(); var burn_v := PackedFloat32Array()
var acid_t := PackedFloat32Array(); var acid_v := PackedFloat32Array()
var die_t := PackedFloat32Array(); var fsin := PackedFloat32Array(); var fcos := PackedFloat32Array()
var tier := PackedInt32Array(); var variant := PackedInt32Array()
var bits := PackedInt32Array(); var live := PackedByteArray()
var cell := PackedInt32Array(); var hcell := PackedInt32Array()
var last_hit := PackedInt32Array()
## Seconds of arrival left, and who arrived since HordeFx last looked.
var rise := PackedFloat32Array()
var risers := PackedInt32Array()

## What a single one is doing (HordeBrawl), how stretched it looks, and when it may strike again.
var act := PackedByteArray(); var pose := PackedFloat32Array(); var ready_t := PackedFloat32Array()
## Seconds awake with the Siren off, until it wakes its neighbours, and still asleep after the Siren started.
var wake_t := PackedFloat32Array(); var bark_t := PackedFloat32Array(); var doze_t := PackedFloat32Array()
## No new stun, or no new flinch, before this.
var stun_ok := PackedFloat32Array(); var flinch_ok := PackedFloat32Array()
## Everyone out with a trick: slot -> variant, and how many of each.
var special := {}
var var_counts := PackedInt32Array([0, 0, 0, 0, 0, 0])
## Players they can go for right now (host: all of them), and how many are after each: peer -> number. For the HUD.
var hunted: Array[Node3D] = []
var hunting := {}

## Dense id list per tier. Index in the list is the MultiMesh instance.
var lists: Array[PackedInt32Array] = []
var slot := PackedInt32Array()
var free_ids := PackedInt32Array()
## Living, not dying.
var alive_count := 0
var tier_counts := PackedInt32Array([0, 0, 0, 0, 0])
var relaxed := true
## How many are awake although the Siren is off.
var stirred := 0
var bigs: Array[BigEnemy] = []
var sim_ms := 0.0
var cost := PackedFloat32Array([0, 0, 0, 0, 0, 0])
## Buildings under attack this tick: id -> damage dealt.
var attacked := {}
## Global speed multiplier for enraged states.
var haste := 1.0
## How fast the Siren made each of them when it called them, 1 to 2. It stays with them: turned down or off, it slows nobody who is
## already on the way, and turned up it hurries only the next ones.
var drive := PackedFloat32Array()
## Siren, war horn and banners together never make anybody run more than twice as fast.
const TOP_HASTE := 2.0
## Kills by tier (owner's rule, December 2026: bigger ones count for more, one each took far too long). Coins and experience grow
## by the same, so a crew stands at every boss as rich and as strong as before, only sooner.
const KILLS: Array[int] = [1, 2, 3, 5, 10]
## Of a crowd in these shares (percent), the kills in an average one.
static func kills_in(mix: Array) -> float:
	var n := 0.0; var all := 0.0
	for t in 5: n += float(mix[t]) * KILLS[t]; all += float(mix[t])
	return n / all if all > 0.0 else 1.0
## How many of its kind each of them stands for (owner's rule, December 2026): above 200% the Siren calls fewer, tougher ones instead of
## filling the screen. As much health as that many, and as many kills, coins and as much experience. Host only.
var many := PackedByteArray()
func bundle(i: int, n: int) -> void:
	if i < 0 or n < 2 or bossed[i] == 1: return
	many[i] = mini(n, 200); hp[i] *= many[i]; scl[i] *= bulk(many[i])
static func bulk(n: int) -> float: return minf(1.25, 1.0 + 0.04 * (n - 1))
## 1: came with a boss or an elite squad, not with the Siren. These walk at a speed of their own, however loud it is and however far
## from the village. Only the crew's own cards (steady) change it.
var bossed := PackedByteArray()
var owned := false
var steady := 1.0
## Damage multiplier against zombies while the Dawn Engine burns. Bosses do not feel it.
var fury := 1.0

var _head := PackedInt32Array(); var _next := PackedInt32Array(); var _count := PackedInt32Array()
## Who stood last in each square metre, id + 1. Whoever overlaps with them is pushed aside, see _sim().
var _spot := PackedInt32Array()
## How much of its radius a body keeps for itself, and how far a player's own body reaches (metres, with the camera's room).
const SOLID := 0.85
const PLAYER_BODY := 0.6
## They hit the Town Hall harder than anything else.
const HALL_FISTS := 1.6
var _dens := PackedFloat32Array(); var _haste := PackedFloat32Array()
var _stamp := PackedInt32Array(); var _stamp_id := 0
var view: HordeView
## By id: the level it is drawn at (HordeView), and whether it is marching with nothing on its mind: 0 think every tick, 2 to 4 every so many (see _sim).
var _lod := PackedByteArray(); var _cruise := PackedByteArray(); var _lit := PackedByteArray()  # _lit: hunts somebody, has a rim of light
var _beat := 0; var _far_due := 0
var _jobs := PackedInt32Array(); var _out_dead: Array = []; var _out_atk: Array = []; var _out_up := PackedInt32Array()
var _att: Array[Dictionary] = []; var _att_cell := PackedInt32Array(); var _ab := PackedByteArray(); var _aw := PackedByteArray()
var _ax := PackedFloat32Array(); var _az := PackedFloat32Array(); var _ar := PackedFloat32Array(); var _am := PackedFloat32Array()
## Height above the ground. Out of reach means out of mind: they go for the wall under you instead.
var _al := PackedFloat32Array()
var _next_att: Array[Dictionary] = []
## Per attractor: is a player, squared reach of its pack, squared range at which sleepers notice.
var _prey := PackedInt32Array(); var _att_pl := PackedByteArray(); var _att_ch := PackedFloat32Array(); var _att_wr := PackedFloat32Array()
var _out_wake: Array = []; var _out_bark: Array = []; var _out_hunt: Array = []
var _barks := PackedInt32Array(); var _pack_r := {}; var _out_time := {}
var _wave := 0.0; var _was_off := true; var _host := true; var _tell_t := 0.0; var _awake_t := 0.0
## Zombies north of veil_z cannot be seen, aimed at or hurt: no farming the gate.
## The round valley has no such line.
var veil_z := Terrain.DREAD if Terrain.canyon() else -INF
## They run at their own end and walk at yours: this factor by the portal, evenly down to 1 at the edge of the base. For
## everybody who is awake, hunting or not. One value per horde cell, made again when the border moves.
const RUSH := 1.5
var _pace := PackedFloat32Array(); var _pace_old := true
var _frame := 0
var _trap := 1.0  ## Read once per tick, for the threads.
var _t := 0.0
var _hp_mult := 1.0
## A bigger tower calls tougher ones, by Siren level, or guns outgrow the horde and the hall is never in danger.
## The burning Dawn Engine ends it: from First Light on they are as soft as on the first day.
## Most of what they gain in health comes from learned(). In the easy game a bigger tower changes nothing.
const LOUD_HP: Dictionary[StringName, Array] = {&"canyon": [1.0, 1.2, 1.5, 1.9, 2.2, 2.2], &"ring": [1.0, 1.15, 1.45, 1.7, 2.0, 2.0]}  # On top of RingDirector.TOUGH.
const LOUD_FIST: Dictionary[StringName, Array] = {&"canyon": [1.0, 1.25, 1.75, 2.4, 2.9, 2.9], &"ring": [1.0, 1.2, 1.65, 2.0, 2.4, 2.4]}
static func loud_at(level: int, table := LOUD_HP) -> float: return table[&"canyon" if Terrain.canyon() else &"ring"][clampi(level - 1, 0, 5)]
func _loud() -> bool: return Game.siren != null and not GameState.easy() and not (Game.dawn and Game.dawn.lit)
func loud_hp() -> float: return loud_at(Game.siren.level) if _loud() else 1.0

## Every kind gets used to you: the more of it have died, the more health the next one has. Slowly for as long as you take a bit
## of everything, steeply for a kind that has given more than its share (FAIR) of the whole count. So nobody wins on Shamblers
## and first-day guns: the next kind up is fresh, and pays better. The sun takes most of it back. Not in the easy game.
const LEARN_UNIT := 0.004  ## of the goal
const LEARN := 0.38
const FAIR: Array[float] = [0.45, 0.35, 0.3, 0.25, 0.25]
const OVERDONE := 1.5
## Kills by kind, giants and titans with their model. Counts at a gate too, unlike kills_kind.
var met := PackedInt64Array([0, 0, 0, 0, 0])
func learned(t: int) -> float:
	if not GameState.learning(): return 1.0
	var k := met[t] / float(GameState.goal)
	var out := pow(1.0 + k / LEARN_UNIT, LEARN) * pow(maxf(1.0, k / FAIR[t]), OVERDONE)
	return sqrt(out) if Game.dawn and Game.dawn.lit else out
## The health one of them is born with right now.
func birth_hp(t: int, g := 0) -> float:
	if g == ELITE and Game.elites: return Game.elites.birth_hp(t)
	return DB.tiers[t].hp * _hp_mult * GameState.grit() * learned(t) * loud_hp() * (_map_hp if t > 0 else 1.0) * Boons.mult(&"zombie_hp") * GRADE_HP[g]
## Said once per step. More than one step at a time is a loaded game or a friend who just came in: no news.
const STEPS: Array[float] = [1.5, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0, 15.0, 20.0, 30.0, 50.0]
var _told := PackedInt32Array([0, 0, 0, 0, 0]); var _used_t := 0.0
func _tell(dt: float) -> void:
	_used_t -= dt
	if _used_t > 0.0: return
	_used_t = 1.0
	for t in 5:
		var x := learned(t); var n := 0
		while n < STEPS.size() and x >= STEPS[n]: n += 1
		var was := _told[t]; _told[t] = n
		if n != was + 1 or Game.hud == null or not GameState.active(): continue
		var next := t + 1; var open := Game.siren != null and next < Game.siren.unlocked and learned(next) < x
		Game.hud.toast("%s are used to you: %s times the health%s" % [HudGoal.more(DB.tiers[t].name), ("%.1f" % STEPS[n - 1]).trim_suffix(".0"), ". %s pay more" % HudGoal.more(DB.tiers[next].name) if open else ""], UI.RED)
## They hit buildings as much harder as they are tougher. Players do not feel it. On the round map from Siren 3 on half as hard
## again: there a stampede meets one side of the base only, and more towers stand behind it.
func loud_fists() -> float: var l := loud_at(Game.siren.level, LOUD_FIST) if _loud() else 1.0; return GameState.fists() * l * (1.5 if not Terrain.canyon() and l > 1.5 else 1.0)
var _map_hp := 1.0 if Terrain.canyon() else RingDirector.TOUGH
## Kills by who dealt the last blow (Src). Host only, for tests and balance.
var kills_by := PackedInt64Array([0, 0, 0, 0, 0, 0])
## The same kills by kind, for the high scores: [tier * 2] by automation (turrets, soldiers, traps, the sun), [tier * 2 + 1] by players.
var kills_kind := _no_kills()
static func _no_kills() -> PackedInt64Array: var a := PackedInt64Array(); a.resize(30); a.fill(0); return a

func _enter_tree() -> void: Game.horde = self; _own = GameState.rolls(["horde", GameState.kills])
## For who turns out a giant, how fast and how big.
var _own := RandomNumberGenerator.new()

func _ready() -> void:
	for a in [px, py, pz, vx, vz, hp, spd, phase, flash, scl, hop, slow_t, slow_v, stun_t, burn_t, burn_v, acid_t, acid_v, die_t, fsin, fcos, rise, pose, ready_t, wake_t, bark_t, doze_t, stun_ok, flinch_ok, born]: a.resize(MAX)
	for a in [tier, variant, bits, cell, hcell, slot, last_hit, _next]: a.resize(MAX)
	caught.resize(MAX); many.resize(MAX); many.fill(1); live.resize(MAX); bossed.resize(MAX); drive.resize(MAX); drive.fill(1.0); act.resize(MAX); _lod.resize(MAX); _cruise.resize(MAX); _lit.resize(MAX); pose.fill(1.0)
	for a in [_head, _count, _stamp, _att_cell]: a.resize(HN * HN)
	_haste.resize(HN * HN); _dens.resize(FlowField.N * FlowField.N); _head.fill(-1); _spot.resize(FlowField.N * FlowField.N * 4); _firm.resize(FlowField.N * FlowField.N)
	for i in range(MAX - 1, -1, -1): free_ids.append(i)
	if Game.terrain:
		for c in FlowField.N * FlowField.N:
			var p := FlowField.cell_pos(c); nav.height[c] = Game.terrain.height_at(p.x, p.y)
	for t in 5: lists.append(PackedInt32Array())
	view = HordeView.new().setup(self); add_child(view)
	var fx := HordeFx.new(); fx.name = "HordeFx"; fx.horde = self; add_child(fx)

func _exit_tree() -> void:
	nav.finish(); hunt.finish()
	if Game.horde == self: Game.horde = null

# ---------------------------------------------------------------- spawning

func set_player_count(n: int) -> void:
	var was := _hp_mult; _hp_mult = DB.coop_hp[clampi(n - 1, 0, 3)]
	if _hp_mult > was and Game.hud and GameState.active(): Game.hud.toast("%d players: the zombeans are %d%% tougher now" % [n, roundi((_hp_mult - 1.0) * 100.0)], UI.RED)

func capacity_left() -> int: return free_ids.size()

## Returns the new id, or NONE when the pool is full. How many kills it is: KILLS by tier, times what it stands for (many).
func spawn(t: int, x: float, z: float, var_kind := 0, g := -1) -> int:
	if free_ids.is_empty() or (net_client and not _net_apply): return NONE
	var i := free_ids[-1]; free_ids.resize(free_ids.size() - 1)
	var d := DB.tiers[t]
	if g < 0: g = _roll_grade()
	px[i] = x; pz[i] = z; vx[i] = 0.0; vz[i] = 0.0
	var c := FlowField.cell_of(x, z)
	cell[i] = c; hcell[i] = _hc(x, z); py[i] = nav.height[c]
	tier[i] = t; variant[i] = var_kind
	var v: Dictionary = DB.variants[var_kind]
	hp[i] = birth_hp(t, g) * float(v.get("hp", 1.0))
	spd[i] = float(v.get("speed", d.speed)) * Boons.tier_speed(t) * (GRADE_SPEED[g] if g != ELITE else float(Elites.of_tier(t).speed)) * _own.randf_range(0.86, 1.14)
	phase[i] = randf(); flash[i] = 0.0; hop[i] = 0.0; last_hit[i] = 0
	scl[i] = d.scale * (GRADE_SIZE[g] if g != ELITE else float(Elites.of_tier(t).size)) * _own.randf_range(0.92, 1.08) * float(v.get("size", 1.0))
	slow_t[i] = 0; slow_v[i] = 0; stun_t[i] = 0; burn_t[i] = 0; burn_v[i] = 0; caught[i] = 0; acid_t[i] = 0; acid_v[i] = 0; die_t[i] = 0
	bits[i] = (S_VAR_A if var_kind in [1, 2, 4, LAVA] else 0) | (S_VAR_B if var_kind in [3, LAVA] else 0) | g << S_GRADE
	var fl := sqrt(x * x + z * z) + 0.01
	fsin[i] = x / fl; fcos[i] = z / fl
	# Only at the enemy's end: hatchlings and escorts near the village are simply there.
	rise[i] = RISE if z < veil_z or (veil_z == -INF and x * x + z * z > 3600.0) or (Game.director and z <= Game.director.land_z + 0.5) else 0.0
	if var_kind == LAVA: rise[i] = 0.0  # It has just come down from above.
	if rise[i] > 0.0:
		stun_t[i] = RISE
		if risers.size() < 256: risers.append(i)
	bossed[i] = 1 if owned or g == ELITE else 0; drive[i] = Game.siren.called_speed() if Game.siren and bossed[i] == 0 else 1.0
	many[i] = 1
	act[i] = 0; pose[i] = 1.0; ready_t[i] = 0.0; wake_t[i] = 0.0; bark_t[i] = 0.0; doze_t[i] = 0.0; stun_ok[i] = 0.0; flinch_ok[i] = 0.0; born[i] = maxf(0.0, _t)
	if not relaxed: bits[i] |= S_AWAKE
	live[i] = 1; _lit[i] = 0; _lod[i] = HordeView.FAR; _cruise[i] = 0
	slot[i] = lists[t].size(); lists[t].append(i)
	alive_count += 1; tier_counts[t] += 1
	if var_kind > 0: special[i] = var_kind; var_counts[var_kind] += 1
	if net_host: net_births.append(i)
	if g == ELITE and Game.elites: Game.elites.born(i)
	return i

func clear() -> void:
	for t in 5:
		for i in lists[t]: live[i] = 0; free_ids.append(i)
		lists[t].clear(); tier_counts[t] = 0
	view.clear(); alive_count = 0; _head.fill(-1); special.clear(); var_counts.fill(0); brawl.clear(); _barks.clear()
	if net_host: net_births.clear(); net_deaths.clear(); net_cleared = true

func _release(i: int) -> void:
	var t := tier[i]; var l := lists[t]; var s := slot[i]; var last := l[-1]
	l[s] = last; slot[last] = s; l.resize(l.size() - 1)
	lists[t] = l
	free_ids.append(i)

# ---------------------------------------------------------------- queries

static func _hc(x: float, z: float) -> int:
	return clampi(int((z + HALF) * 0.125), 0, HN - 1) * HN + clampi(int((x + HALF) * 0.125), 0, HN - 1)

func alive(id: int) -> bool:
	if id <= -2:
		var b := big(id)
		return b != null and not b.dead
	return id >= 0 and live[id] == 1
func big(id: int) -> BigEnemy:
	var k := -id - 2
	return bigs[k] if k >= 0 and k < bigs.size() else null
## Center mass. Check alive() first.
func pos_of(id: int) -> Vector3:
	if id <= -2: return big(id).aim_point()
	return Vector3(px[id], py[id] + DB.tiers[tier[id]].height * 0.5 * scl[id], pz[id])
func vel_of(id: int) -> Vector3:
	return Vector3(vx[id], 0, vz[id]) if id >= 0 else Vector3.ZERO

func add_big(b: BigEnemy) -> int:
	for k in bigs.size():
		if bigs[k] == null: bigs[k] = b; b.horde_id = -k - 2; return b.horde_id
	bigs.append(b); b.horde_id = -bigs.size() - 1
	return b.horde_id
func remove_big(b: BigEnemy) -> void:
	var k := bigs.find(b)
	if k >= 0: bigs[k] = null

## How much faster than its own pace somebody walks here, for everybody who has to aim ahead or keep step.
func pace_at(x: float, z: float) -> float: return _pace[_hc(x, z)] if not _pace_old else _pace_of(Vector3(x, 0, z))
static func _pace_of(p: Vector3) -> float:
	var u := 0.0
	if Terrain.canyon(): var line := Game.build.front() if Game.build else Terrain.FRONT; u = (line - p.z) / maxf(1.0, line - Terrain.DREAD)
	else: u = (Game.build.border_distance(p) if Game.build else Vector2(p.x, p.z).length() - 28.0) / SirenController.WILD
	return lerpf(1.0, RUSH, clampf(u, 0.0, 1.0))
func _pace_stale() -> void: _pace_old = true
func _lay_pace() -> void:
	if Game.build and not Game.build.border_changed.is_connected(_pace_stale): Game.build.border_changed.connect(_pace_stale); _pace_old = true
	if not _pace_old: return
	_pace_old = false; _pace.resize(HN * HN)
	for z in HN: for x in HN: _pace[z * HN + x] = _pace_of(Vector3(x * HCELL - HALF + HCELL * 0.5, 0, z * HCELL - HALF + HCELL * 0.5))

## With the Siren off, and while a new wave gets up, there are sleepers.
func dozing() -> bool: return relaxed or _wave > 0.0
## Tiers 6 to 10 and 11 to 15 of the five million: the same five again, as giants and as titans. A body's grade (0, 1, 2) sits in
## its status bits, so saves, the shader and the network have it for free. The share of each by Siren level.
const S_GRADE := 9
## The fourth grade is no size but a rank: see Elites, which has their health, fists and looks by kind.
const ELITE := 3
const GRADE_SIZE: Array[float] = [1.0, 1.4, 1.85, 1.75]; const GRADE_HP: Array[float] = [1.0, 3.0, 9.0, 9.0]; const GRADE_FIST: Array[float] = [1.0, 1.6, 2.5, 2.0]
const GRADE_PAY: Array[float] = [1.0, 2.5, 6.0, 6.0]; const GRADE_LUCK: Array[float] = [1.0, 1.8, 3.0, 3.0]; const GRADE_SPEED: Array[float] = [1.0, 0.96, 0.92, 1.0]
const GIANTS: Array[float] = [0.12, 0.25, 0.4, 0.55, 0.7, 0.8]; const TITANS: Array[float] = [0.0, 0.02, 0.08, 0.18, 0.3, 0.4]
func grade(id: int) -> int: return bits[id] >> S_GRADE & 3
func elite(id: int) -> bool: return bits[id] >> S_GRADE & 3 == ELITE
func fist(id: int) -> float: return Game.elites.fist(tier[id]) if elite(id) and Game.elites else GRADE_FIST[grade(id)]
func _roll_grade() -> int:
	if not GameState.giants(): return 0
	var l := clampi((Game.siren.level if Game.siren else 1) - 1, 0, 5); var r := _own.randf()
	return 2 if r < TITANS[l] else 1 if r < GIANTS[l] else 0

## What a living mini-boss adds to all of them, 0 to 0.5: speed, blows and staying power. See BossManager.rage().
var rage := 0.0
## When the Town Hall has fallen, everybody stands still for the dance (HallFall). -1: nobody does. `born` is the tick each of them came.
var halt := -1.0
var born := PackedFloat32Array()
func halted(id: int) -> bool: return born[id] <= halt
func awake(id: int) -> bool: return not dozing() or bits[id] & S_AWAKE != 0

## Best target for a turret or soldier, or NONE.
func find_target(from: Vector3, max_r: float, min_r := 0.0, mode := Mode.NEAREST) -> int:
	# With the Siren off only those who woke up are fair game.
	if relaxed:
		if stirred == 0: return NONE
		mode = Mode.NEAREST
	var best := NONE; var bd := max_r * max_r; var min2 := min_r * min_r; var doze := dozing()
	for b in bigs:
		if b and not b.dead and not b.buried and not relaxed and b.global_position.z > veil_z:
			var d2 := Vector2(b.global_position.x - from.x, b.global_position.z - from.z).length() - b.radius
			if d2 <= max_r and d2 >= min_r:
				if mode == Mode.STRONGEST: return b.horde_id
				best = b.horde_id; bd = d2 * d2 + 1.0
	match mode:
		Mode.STRONGEST:
			for t in range(4, -1, -1):
				var l := lists[t]; var n := l.size()
				if n == 0: continue
				var start := randi() % n
				for k in mini(n, 48):
					var i := l[(start + k) % n]
					if live[i] == 0 or pz[i] < veil_z: continue
					var dx := px[i] - from.x; var dz := pz[i] - from.z; var d2 := dx * dx + dz * dz
					if d2 < max_r * max_r and d2 >= min2: return i
			return find_target(from, max_r, min_r, Mode.NEAREST)
		Mode.DENSEST:
			var r := int(ceilf(max_r / HCELL)); var hx := int((from.x + HALF) * 0.125); var hz := int((from.z + HALF) * 0.125)
			var bc := 0; var bcell := -1
			for z in range(maxi(0, hz - r), mini(HN - 1, hz + r) + 1):
				for x in range(maxi(0, hx - r), mini(HN - 1, hx + r) + 1):
					var n := _count[z * HN + x]
					if n <= bc: continue
					var dx := x * HCELL - HALF + 4.0 - from.x; var dz := z * HCELL - HALF + 4.0 - from.z; var d2 := dx * dx + dz * dz
					if d2 <= max_r * max_r and d2 >= min2: bc = n; bcell = z * HN + x
			if bcell >= 0:
				var i := _head[bcell]
				while i >= 0:
					if live[i] == 1: return i
					i = _next[i]
			return best
	# Nearest: grow square rings and stop once a ring cannot beat the best.
	var cx := clampi(int((from.x + HALF) * 0.125), 0, HN - 1); var cz := clampi(int((from.z + HALF) * 0.125), 0, HN - 1)
	var rings := int(ceilf(max_r / HCELL)) + 1
	for r in rings + 1:
		if best != NONE and (r - 1) * HCELL > sqrt(bd): break
		for z in range(cz - r, cz + r + 1):
			if z < 0 or z >= HN: continue
			var edge := z == cz - r or z == cz + r
			var x := cx - r
			while x <= cx + r:
				if x >= 0 and x < HN:
					var i := _head[z * HN + x]
					while i >= 0:
						if live[i] == 1 and (not doze or bits[i] & S_AWAKE):
							var dx := px[i] - from.x; var dz := pz[i] - from.z; var d2 := dx * dx + dz * dz
							if d2 < bd and d2 >= min2: bd = d2; best = i
						i = _next[i]
				x += 1 if edge or r == 0 else 2 * r
	return best

## Zombie ids within a circle (bigs excluded).
func in_radius(p: Vector3, r: float, limit := 100000) -> PackedInt32Array:
	var out := PackedInt32Array(); var r2 := r * r; var x0 := p.x; var z0 := p.z
	var live := self.live; var px := self.px; var pz := self.pz; var next := _next
	for z in range(maxi(0, int((p.z - r + HALF) * 0.125)), mini(HN - 1, int((p.z + r + HALF) * 0.125)) + 1):
		for x in range(maxi(0, int((p.x - r + HALF) * 0.125)), mini(HN - 1, int((p.x + r + HALF) * 0.125)) + 1):
			var i := _head[z * HN + x]
			while i >= 0:
				if live[i] == 1:
					var dx := px[i] - x0; var dz := pz[i] - z0
					if dx * dx + dz * dz <= r2:
						out.append(i)
						if out.size() >= limit: return out
				i = next[i]
	return out

func count_in_radius(p: Vector3, r: float) -> int: return in_radius(p, r).size()

## Center of the most crowded 8m cell on the map, or Vector3.INF when empty.
func densest_point() -> Vector3:
	var b := 0; var bc := -1
	for c in HN * HN:
		if _count[c] > b: b = _count[c]; bc = c
	if bc < 0: return Vector3.INF
	return Vector3((bc % HN) * HCELL - HALF + 4.0, 0, (bc / HN) * HCELL - HALF + 4.0)

## Everything a ray passes through, nearest first: [{id, pos, dist, head, part}].
func raycast(from: Vector3, dir: Vector3, max_dist: float, max_hits := 1, thickness := 0.12) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	for b in bigs:
		if b == null or b.dead or b.buried or b.global_position.z <= veil_z: continue
		var bh := {}
		for p in b.parts:
			if not p.get("on", true): continue
			var c: Vector3 = (p.node as Node3D).global_position; var tt := (c - from).dot(dir)
			if tt < 0.0 or tt > max_dist: continue
			var q := from + dir * tt
			if q.distance_to(c) <= p.radius + thickness:
				var better: bool = bh.is_empty() or p.mult > bh.mult or (p.mult == bh.mult and tt < bh.dist)
				if better: bh = {"id": b.horde_id, "pos": q - dir * p.radius * 0.8, "dist": maxf(0.0, tt - p.radius), "head": p.mult > 1.5, "part": p.name, "mult": p.mult}
		if not bh.is_empty(): hits.append(bh)
	var flat := Vector2(dir.x, dir.z); var fl := flat.length()
	_stamp_id += 1
	var side := Vector2(-flat.y, flat.x).normalized() * maxf(1.6, thickness + 0.8) if fl > 0.001 else Vector2(1.6, 0)
	var steps := int(ceilf(max_dist * fl / 4.0)) + 1
	# A wide beam (the Railgun) is a wall of light: it clears its lane up a slope as well, where a line would pass over them.
	var tall := thickness * 3.0 if thickness > 1.0 else thickness
	for s in steps + 1:
		var t0 := minf(s * 4.0 / maxf(fl, 0.001), max_dist)
		if max_hits == 1 and hits.size() > 0 and t0 - 10.0 > hits[0].dist: break
		var bx := from.x + dir.x * t0; var bz := from.z + dir.z * t0
		for k in 3:
			var ox := bx + side.x * (k - 1); var oz := bz + side.y * (k - 1)
			if absf(ox) >= HALF or absf(oz) >= HALF: continue
			var hc := int((oz + HALF) * 0.125) * HN + int((ox + HALF) * 0.125)
			if _stamp[hc] == _stamp_id: continue
			_stamp[hc] = _stamp_id
			var i := _head[hc]
			while i >= 0:
				if live[i] == 1:
					var d := DB.tiers[tier[i]]; var sc := scl[i]
					var rx := px[i] - from.x; var rz := pz[i] - from.z
					var ry := py[i] + hop[i] + d.height * sc * 0.5 - from.y
					# Closest approach to the vertical axis, measured in the ground plane.
					var tt := (rx * dir.x + rz * dir.z) / maxf(fl * fl, 0.0001) if fl > 0.05 else ry * dir.y
					if tt > 0.0 and tt <= max_dist:
						var ex := dir.x * tt - rx; var ez := dir.z * tt - rz; var rad := d.radius * sc + thickness
						if ex * ex + ez * ez <= rad * rad:
							var hy := from.y + dir.y * tt - py[i] - hop[i]
							if hy >= -0.1 - (tall if tall > thickness else 0.0) and hy <= d.height * sc + tall:
								var hd := maxf(0.0, tt - d.radius * sc * 0.7)
								if max_hits == 1 and hits.size() == 1:
									if hd < hits[0].dist: hits[0] = {"id": i, "pos": from + dir * hd, "dist": hd, "head": hy >= d.head_y * sc, "part": _part(i, hy / sc, dir), "mult": 1.0}
								else: hits.append({"id": i, "pos": from + dir * hd, "dist": hd, "head": hy >= d.head_y * sc, "part": _part(i, hy / sc, dir), "mult": 1.0})
				i = _next[i]
	if hits.size() > 1:
		hits.sort_custom(func(a, b): return a.dist < b.dist)
		if hits.size() > max_hits: hits.resize(max_hits)
	return hits

## The glowing bolts on an Apex's belly, seen from the front. Everything else has no parts.
func _part(i: int, y: float, dir: Vector3) -> String:
	if tier[i] != 4: return ""
	var band: Array = DB.tiers[4].p("belly", [0.0, 0.0])
	return "belly" if y >= band[0] and y <= band[1] and dir.x * fsin[i] + dir.z * fcos[i] > 0.3 * Vector2(dir.x, dir.z).length() else ""

## The share of armour a player's shot from there meets. A Heavy hides behind its shield: a lot from the front, nothing
## from behind, and nothing while the shield is down after a bash or it is stunned. Guns can ask before they shoot.
func armor_from(i: int, eye: Vector3) -> float:
	var d := DB.tiers[tier[i]]
	if tier[i] != 3: return d.armor
	if act[i] == HordeBrawl.OPEN or stun_t[i] > 0.0: return 0.0
	var x := eye.x - px[i]; var z := eye.z - pz[i]
	return float(d.p("front_armor", d.armor)) if -(x * fsin[i] + z * fcos[i]) > 0.5 * sqrt(x * x + z * z) else 0.0

# ---------------------------------------------------------------- damage (host only)

## Where the blast that is being dealt out came from: a grenade behind a shield is behind the shield.
var _from := Vector3.INF


## Returns true when this killed the target. armor_ignore is 0..1.
func damage(id: int, amount: float, flags := 0, src := Src.TURRET, peer := 0, armor_ignore := 0.0, part := "") -> bool:
	var tell := src == Src.TURRET and Game.fx != null and Game.fx.tower_numbers
	if not Net.is_host():
		if tell and alive(id): Game.fx.turret_hit(id, _number_at(id), amount * fury)
		return false
	if id <= -2:
		var b := big(id)
		if b == null or (b.global_position.z <= veil_z and src != Src.CHEAT): return false
		var weak := src == Src.PLAYER and b.exposed(part); var fell := b.take_damage(amount, part, flags, src, peer)
		if tell and b.took > 0.0: Game.fx.turret_hit(id, _number_at(id), b.took)
		if _tally.has(id): _tally[id][0] += b.took; _tally[id][1] = _tally[id][1] or weak
		if peer > 0 and (src == Src.PLAYER or src == Src.BLAST) and Game.hype: Game.hype.hit(peer, amount, fell, false, weak)
		return fell
	if id < 0 or live[id] == 0 or (pz[id] < veil_z and src != Src.CHEAT): return false
	var ar := DB.tiers[tier[id]].armor
	if src == Src.PLAYER and tier[id] == 3:
		var who: Node3D = Game.players.get(peer) if is_instance_valid(Game.players.get(peer)) else null
		if _from != Vector3.INF or who: ar = armor_from(id, _from if _from != Vector3.INF else who.global_position)
	var soft := part == "belly" and tier[id] == 4
	if soft: amount *= float(DB.tiers[4].p("belly_mult", 2.0))
	if ar > 0.0: amount *= 1.0 - ar * Boons.mult(&"armor") * (1.0 - armor_ignore) * (1.0 - (acid_v[id] if acid_t[id] > 0.0 else 0.0))
	if slow_v[id] >= 0.5 and slow_t[id] > 0.0: amount *= 1.35
	if Boons.shocking: amount *= Boons.shock(self, id)
	amount *= hand_fury() if src == Src.PLAYER else fury
	if rage > 0.0 and src != Src.CHEAT: amount /= 1.0 + rage
	# An elite takes a punch: no single blow, however big the gun, is worth more than a share of its health.
	if src != Src.CHEAT and elite(id) and Game.elites: amount = minf(amount, Game.elites.bite(id))
	hp[id] -= amount
	if tell: Game.fx.turret_hit(id, _number_at(id), amount)
	# A blink, sized by how much the hit hurt. Never refreshed mid-blink, or steady fire turns a crowd solid white.
	var blink := clampf(amount / (DB.tiers[tier[id]].hp if not elite(id) else birth_hp(tier[id], ELITE)) * 2.5, 0.25, 0.9)
	if flash[id] <= 0.0 or blink > flash[id] + 0.3: flash[id] = blink
	if peer > 0: last_hit[id] = peer
	# With a peer, a blast is a strike this player called or a sweep they aim.
	if peer > 0 and (src == Src.PLAYER or src == Src.BLAST) and Game.hype: Game.hype.hit(peer, amount, hp[id] <= 0.0, flags & HEAD != 0, soft)
	if hp[id] <= 0.0:
		_kill(id, src)
		return true
	if tier[id] == 4 and peer > 0 and (src == Src.PLAYER or src == Src.BLAST): brawl.poise(id, amount)
	return false

func _number_at(id: int) -> Vector3:
	var p := pos_of(id); p.y += DB.tiers[tier[id]].height * 0.9 if id >= 0 else 5.0; return p

## The Dawn Engine's bonus counts double for what a player fires: x2.5 for the village is x4 in the hand.
func hand_fury() -> float: return 1.0 + (fury - 1.0) * 2.0

func damage_area(p: Vector3, r: float, amount: float, src := Src.BLAST, peer := 0, falloff := 0.5, armor_ignore := 0.0, knock := 5.0) -> int:
	var kills := 0; _from = p
	for i in in_radius(p, r):
		var dx := px[i] - p.x; var dz := pz[i] - p.z; var d := sqrt(dx * dx + dz * dz) + 0.01
		if knock > 0.0: push(i, dx / d * knock, dz / d * knock)
		if damage(i, amount * (1.0 - falloff * d / r), 0, src, peer, armor_ignore): kills += 1
	_from = Vector3.INF
	for b in bigs:
		if b and not b.dead and Vector2(b.global_position.x - p.x, b.global_position.z - p.z).length() < r + b.radius:
			if damage(b.horde_id, amount, 0, src, peer): kills += 1
	return kills

## Flamethrowers and other sprays. half_deg is half the cone angle. Returns ids hit.
func in_cone(from: Vector3, dir: Vector3, r: float, half_deg: float) -> PackedInt32Array:
	var out := PackedInt32Array(); var f := Vector2(dir.x, dir.z).normalized(); var ca := cos(deg_to_rad(half_deg))
	for i in in_radius(from, r):
		var dx := px[i] - from.x; var dz := pz[i] - from.z; var d := sqrt(dx * dx + dz * dz)
		if d < 1.6 or (dx * f.x + dz * f.y) / d >= ca: out.append(i)
	for b in bigs:
		if b and not b.dead and not b.buried and b.global_position.z > veil_z:
			var to := Vector2(b.global_position.x - from.x, b.global_position.z - from.z)
			if to.length() < r + b.radius and to.normalized().dot(f) > ca * 0.8: out.append(b.horde_id)
	return out

## Lightning. Returns the points to draw, starting at the first target.
func chain(first: int, jumps: int, reach: float, amount: float, src := Src.TURRET, peer := 0) -> PackedVector3Array:
	var pts := PackedVector3Array(); var used := {}; var cur := first
	for k in jumps:
		if not alive(cur): break
		var p := pos_of(cur); pts.append(p); used[cur] = true
		damage(cur, amount, 0, src, peer, 0.5)
		var nxt := NONE; var bd := reach * reach
		for i in in_radius(p, reach, 40):
			if used.has(i): continue
			var dx := px[i] - p.x; var dz := pz[i] - p.z; var d2 := dx * dx + dz * dz
			if d2 < bd: bd = d2; nxt = i
		if nxt == NONE: break
		cur = nxt
	return pts

func push(i: int, x: float, z: float) -> void:
	if i < 0: return
	_cruise[i] = 0; var w: float = [1.0, 0.9, 0.35, 0.25, 0.08][tier[i]] * (0.3 if elite(i) else 1.0)
	vx[i] = clampf(vx[i] + x * w, -14, 14); vz[i] = clampf(vz[i] + z * w, -14, 14)
func slow(id: int, factor: float, time: float) -> void:
	if id >= 0: _cruise[id] = 0; slow_v[id] = maxf(factor, slow_v[id] if slow_t[id] > 0.0 else 0.0); slow_t[id] = maxf(slow_t[id], time)
	elif big(id): big(id).apply_slow(factor, time)
func slow_area(p: Vector3, r: float, factor: float, time: float) -> void:
	for i in in_radius(p, r): slow(i, factor, time)
	for b in bigs:
		if b and not b.dead and b.global_position.distance_to(p) < r + b.radius: b.apply_slow(factor, time)
## A bullet's weight: shoves (light ones fly, heavies rock), pops small ones off the ground and stops them for a beat.
## Call it before damage(), so the body that dies of the hit flies the same way. lift and stun are 0 for small guns.
func jolt(id: int, x: float, z: float, lift := 0.0, stun := 0.0) -> void:
	if id < 0 or live[id] == 0 or not is_finite(x + z + lift + stun): return
	push(id, x, z)
	if lift > 0.0: hop[id] = minf(maxf(hop[id], lift * float([1.0, 0.9, 0.3, 0.12, 0.0][tier[id]])), 1.5)
	if stun > 0.0: stun_for(id, stun)
## caught: the fire came from a burning neighbour. Such a fire does not pass on, see Boons: without that one spark ate the whole horde.
var caught := PackedByteArray()
func burn(id: int, dps: float, time: float, second := false) -> void:
	if id < 0: return
	if not second: caught[id] = 0
	elif burn_t[id] <= 0.0: caught[id] = 1
	_cruise[id] = 0; burn_v[id] = maxf(dps, burn_v[id] if burn_t[id] > 0.0 else 0.0); burn_t[id] = maxf(burn_t[id], time)
func acid(id: int, strip: float, time: float) -> void:
	if id >= 0: _cruise[id] = 0; acid_v[id] = strip; acid_t[id] = time
## Stops one for a while. The big ones shake it off, and nobody can be held for ever: a second and a half to breathe after each.
## A short flinch does not protect from a real stun.
const STUN_TIER: Array[float] = [1.0, 1.0, 0.6, 0.35, 0.15]
const STUN_REST := 1.5
func stun_for(id: int, time: float) -> void:
	if id < 0 or live[id] == 0 or time <= 0.0 or _t < stun_ok[id] or (time < 0.5 and _t < flinch_ok[id]): return
	_cruise[id] = 0; var real := time * STUN_TIER[tier[id]] * (0.4 if elite(id) else 1.0); stun_t[id] = maxf(stun_t[id], real); flinch_ok[id] = _t + real + STUN_REST
	if time >= 0.5: stun_ok[id] = flinch_ok[id]
	if act[id] > 0 and real >= 0.3 and _host: brawl.interrupt(id)
## The Colossus silences the whole valley with this: that is not a stun but an order.
func stun_area(p: Vector3, r: float, time: float) -> void:
	for i in in_radius(p, r):
		if r >= 100.0: _cruise[i] = 0; stun_t[i] = maxf(stun_t[i], time)
		else: stun_for(i, time)

## A sleeper hardly pays, wherever the shot came from, and whoever does it is told. One that is up pays in full.
func _share(i: int, src := Src.TURRET) -> float:
	# Out there a kill by hand pays more, up to half again at the portal.
	if awake(i): return Objectives.danger_pay(last_hit[i]) if src == Src.PLAYER else 1.0
	if Game.siren and last_hit[i] > 0: Game.siren.sleeper_shot(last_hit[i])
	return SLEEPER_PAY

func _kill(i: int, src: int) -> void:
	if live[i] == 0: return
	live[i] = 0; die_t[i] = DIE_TIME; bits[i] |= S_DYING
	var t := tier[i]; var p := Vector3(px[i], py[i], pz[i])
	alive_count -= 1; tier_counts[t] -= 1; _plain(i)
	if net_host: net_deaths.append(i)
	if Net.is_host():
		if Game.build and (nav.haz_dps[cell[i]] > 0.0 or nav.haz_slow[cell[i]] > 0.0): last_hit[i] = Game.build.trap_fed(cell[i], src == Src.HAZARD, last_hit[i])
		var n := int(many[i]) * KILLS[t]; met[t] += n
		# Before add_kills(): the last one ends the phase, and it counts too.
		if GameState.phase == GameState.Phase.PLAYING and not GameState.full(): kills_kind[(t + 5 * (grade(i) % ELITE)) * 2 + int(src == Src.PLAYER)] += n
		GameState.add_kills(n, last_hit[i]); kills_by[src] += n
		if Game.loot: Game.loot.on_kill(t, p, variant[i], src, last_hit[i], _share(i, src), grade(i), n)
		if Game.elites and elite(i): Game.elites.fell(i, src)
		if Game.boons: Game.boons.on_kill(self, i, src)
	if Game.fx: Game.fx.zombie_death(t, p, Vector3(vx[i], 0, vz[i]))
	if t == 2 and Net.is_host():
		var z := DB.tiers[2]; var v := variant[i]
		if Game.build: Game.build.damage_area(p, z.p("burst_radius"), z.p("burst_damage"), &"acid")
		# One that blew itself up on a player has dealt with players already.
		if not _spent: hurt_attractors(p, z.p("burst_radius"), z.damage)
		if v == 3 and src != Src.CHEAT and Game.fx: Game.fx.explosion(p, 5.0, &"fire")
		if src != Src.CHEAT: brawl.burst(i, src, last_hit[i])

func _plain(i: int) -> void:
	if variant[i] > 0 and special.erase(i): var_counts[variant[i]] -= 1
var _spent := false

## A Sap-Bomb Carrier reached a building, or its fuse burned down next to a player.
func _detonate(i: int, on_player := false) -> void:
	var v: Dictionary = DB.variants[3]; var p := Vector3(px[i], py[i], pz[i])
	if Game.build: Game.build.damage_area(p, v.blast_radius, v.blast_damage, &"blast")
	if Game.fx: Game.fx.explosion(p, v.blast_radius, &"fire")
	if on_player:
		_spent = true
		for who in hunted:
			if is_instance_valid(who) and who.global_position.distance_to(p) < float(v.blast_radius): who.take_damage(float(v.get("player_damage", 60.0)) * GameState.fists(), &"hit", p)
	_kill(i, Src.CHEAT); _spent = false

# ---------------------------------------------------------------- attractors

## Register something zombies chase and hit. Call every physics tick while it exists.
## node needs take_damage(amount: float) unless it is a pure lure (null).
func add_attractor(p: Vector3, lure_radius: float, node: Object = null, body_radius := 0.6, wakes := false) -> void:
	_next_att.append({"p": p, "r": lure_radius, "n": node, "b": body_radius, "w": wakes})
## How far they notice a player: the first thing they go for, before the village. Out in the open they smell you from
## twice as far. They look for a way around (HuntField); whatever truly stands between you and them gets torn down.
const SENSE := 40.0
const SENSE_OUT := 75.0
static func sense(p: Vector3) -> float:
	return lerpf(SENSE, SENSE_OUT, clampf(Game.build.border_distance(p) / 25.0, 0.0, 1.0)) if Game.build else SENSE_OUT
## The one line: past the base edge you wake sleepers and the horde comes from further away.
static func outside(p: Vector3) -> bool: return Game.build == null or Game.build.border_distance(p) > 0.0
## Whether being out there counts for this player. Height is no excuse: on a deck or a roof they are mobbed from below and
## spat at, so it counts as within reach. Not while down, dead or watching the village run itself.
static func exposed(p: Node3D) -> bool:
	if p == null or not is_instance_valid(p) or not p.is_inside_tree() or p.get("downed") or p.get("dead"): return false
	return outside(p.global_position) and not DreadGate._spared(int(p.get("peer")), p)
## source &"hit": an aimed attack (tower bolt, boss blow) that lands on players in full. Default: metered like a crowd.
func hurt_attractors(p: Vector3, r: float, amount: float, source: StringName = &"contact") -> void:
	# Owners register every physics tick and the list turns over every second one, so most are in it twice.
	var done := {}
	for a in _att:
		if a.n and is_instance_valid(a.n) and not done.has(a.n) and a.p.distance_to(p) < r + a.b:
			done[a.n] = true
			if a.n is PlayerController or a.n is RemotePlayer: a.n.take_damage(amount, source, p)
			else: a.n.take_damage(amount)

func _build_attractors() -> void:
	_att = _next_att; _next_att = []
	_att_cell.fill(0)
	var n := _att.size()
	for arr in [_ax, _az, _ar, _am, _al, _att_ch, _att_wr]: arr.resize(n)
	_ab.resize(n); _aw.resize(n); _att_pl.resize(n); hunted.clear(); _prey.clear()
	var at := PackedInt32Array(); var level := Game.siren.level if Game.siren else 1
	for k in n:
		var a := _att[k]; var p: Vector3 = a.p; var r: float = a.r
		_ax[k] = p.x; _az[k] = p.z; _ar[k] = r * r; _am[k] = a.b
		_al[k] = p.y - (Game.terrain.height_at(p.x, p.z) if Game.terrain else 0.0) if a.n else 0.0
		# Up on a building is no hiding place: they come and take the building down.
		# Sleepers only mind a player who has left the base. Only players register with this flag, and only while they count (see exposed).
		if a.w: _prey.append(k)
		_att_pl[k] = 1 if a.w else 0; _att_ch[k] = r * r
		_aw[k] = 1 if a.w and relaxed and Game.build and outside(p) else 0
		if a.w:
			var c := FlowField.cell_of(p.x, p.z); var key: int = a.n.get_instance_id() if a.n else c
			if not at.has(c): at.append(c)
			if a.n and not hunted.has(a.n): hunted.append(a.n)
			# Only the nearest are after you, or one player would empty the hill.
			if _frame % 12 < 2 or not _pack_r.has(key): _pack_r[key] = _pack_reach(p, r, PACK + PACK_LEVEL * level)
			var pr: float = minf(r, _pack_r[key]); _att_ch[k] = pr * pr
			# They notice you in a widening circle, not all on one tick.
			_out_time[key] = float(_out_time.get(key, 0.0)) + DT * 0.5 if _aw[k] == 1 else 0.0
			var wr := minf(minf(r, SENSE), 10.0 + 30.0 * float(_out_time[key])); _att_wr[k] = wr * wr
		_ab[k] = 1 if nav.block[FlowField.cell_of(p.x, p.z)] > 0 else 0
		for z in range(maxi(0, int((p.z - r + HALF) * 0.125)), mini(HN - 1, int((p.z + r + HALF) * 0.125)) + 1):
			for x in range(maxi(0, int((p.x - r + HALF) * 0.125)), mini(HN - 1, int((p.x + r + HALF) * 0.125)) + 1):
				var c := z * HN + x; var o := _att_cell[c] - 1
				if o >= 0:
					var ccx := x * HCELL - HALF + 4.0; var ccz := z * HCELL - HALF + 4.0; var mine := Vector2(p.x - ccx, p.z - ccz).length_squared()
					# The nearest one wins, but a soldier's short reach must not hide a player further off.
					if mine > _ar[k] or (Vector2(_ax[o] - ccx, _az[o] - ccz).length_squared() <= mine and Vector2(_ax[o] - ccx, _az[o] - ccz).length_squared() <= _ar[o]): continue
				_att_cell[c] = k + 1
	if _pack_r.size() > 32: _pack_r.clear(); _out_time.clear()
	hunt.poll(nav, at, DT)

## How far the nearest `want` around here reach, from the head count per 8 m cell.
func _pack_reach(p: Vector3, r: float, want: int) -> float:
	var bins := PackedInt32Array(); bins.resize(int(r * 0.25) + 4)
	for z in range(maxi(0, int((p.z - r + HALF) * 0.125)), mini(HN - 1, int((p.z + r + HALF) * 0.125)) + 1):
		for x in range(maxi(0, int((p.x - r + HALF) * 0.125)), mini(HN - 1, int((p.x + r + HALF) * 0.125)) + 1):
			var n := _count[z * HN + x]
			if n == 0: continue
			var dx := x * HCELL - HALF + 4.0 - p.x; var dz := z * HCELL - HALF + 4.0 - p.z
			var b := int(sqrt(dx * dx + dz * dz) * 0.25)
			if b < bins.size(): bins[b] += n
	var sum := 0
	for b in bins.size():
		if sum + bins[b] > want: return maxf(4.0, (b + float(want - sum) / bins[b]) * 4.0)
		sum += bins[b]
	return r

# ---------------------------------------------------------------- sleeping and waking

## Host: these get up now, on every machine.
func _wake(ids: PackedInt32Array) -> void:
	if not ids.is_empty(): Net.broadcast(&"horde", &"ev_woke", [ids])
func ev_woke(ids: PackedInt32Array) -> void:
	for i in ids:
		if i >= 0 and i < MAX and wake_t[i] <= 0.0: _cruise[i] = 0; wake_t[i] = WAKE_TIME; bark_t[i] = RIPPLE_WAIT
	if not ids.is_empty() and Net.is_host() == _host: Audio.play_at(&"zombie_alert", pos_of(ids[0]), 0.0)
## Who is up, now and then, for a player who joined late or missed the start.
func ev_awake(ids: PackedInt32Array) -> void:
	for i in ids:
		if i >= 0 and i < MAX: _cruise[i] = 0; wake_t[i] = maxf(wake_t[i], 6.0)

## Host: those who got up half a second ago wake the ones around them, as far as the player can be smelt.
func _ripple() -> void:
	var n := mini(_barks.size(), 40); var up := {}
	for k in n:
		var i := _barks[k]
		if live[i] == 0: continue
		for j in in_radius(Vector3(px[i], 0, pz[i]), RIPPLE, 40):
			if wake_t[j] > 0.0 or up.has(j): continue
			var a := _att_cell[hcell[j]] - 1
			if a >= 0 and _aw[a] == 1 and (_ax[a] - px[j]) * (_ax[a] - px[j]) + (_az[a] - pz[j]) * (_az[a] - pz[j]) < _ar[a]: up[j] = true
	_barks = _barks.slice(n)
	_wake(PackedInt32Array(up.keys()))

func _new_day() -> void:
	_was_off = relaxed; _wave = 0.0; _barks.clear(); _cruise.fill(0)
	if relaxed:
		# Silence is no off switch for those at the door: whoever is close stays up a while and keeps coming. The rest lie down.
		wake_t.fill(0.0); bark_t.fill(0.0)
		if Game.build:
			for l in lists: for i in l: if live[i] == 1 and Game.build.border_distance(pos_of(i)) < STILL_UP: wake_t[i] = WAKE_TIME
		return
	if alive_count == 0: return
	var tower: Vector3 = Game.siren.global_position if Game.siren and Game.siren.is_inside_tree() else Vector3.ZERO; var far := 60.0
	for l in lists: for i in l: far = maxf(far, Vector2(px[i] - tower.x, pz[i] - tower.z).length())
	# Whoever came after the horn is up already.
	for l in lists: for i in l: doze_t[i] = 0.0 if wake_t[i] > 0.0 or bits[i] & S_AWAKE else Vector2(px[i] - tower.x, pz[i] - tower.z).length() / far * MORNING
	_wave = MORNING + DT * 2.0

func ev_act(id: int, kind: int, x: float, z: float) -> void:
	if id >= 0 and id < MAX: _cruise[id] = 0
	brawl.begin(id, kind, Vector2(x, z))
func ev_shove(x: float, z: float) -> void:
	if Game.player: Game.player.shoved(Vector2(x, z))

# ---------------------------------------------------------------- simulation

func _physics_process(_dt: float) -> void:
	_frame += 1
	if _frame & 1: tick()

func _process(_dt: float) -> void:
	var a := clampf(((_frame + 1) & 1) * 0.5 + Engine.get_physics_interpolation_fraction() * 0.5, 0.0, 1.0)
	if view.jumped(): look_again()
	view.blend(a, _far_due); view.tell(&"asleep", 1.0 if dozing() else 0.0)

func tick() -> void:
	var t0 := Time.get_ticks_usec()
	_t += DT
	nav.poll(); _host = Net.is_host(); _tell(DT)
	if relaxed != _was_off: _new_day()
	_wave = maxf(0.0, _wave - DT)
	_lay_pace(); _build_attractors(); _lay_firm(); if var_counts[LAVA] > 0: _lay_near()
	_haste.fill(1.0)
	if Game.objectives:
		for h: int in Game.objectives.driven: _haste[h] = 1.15  # A Dread Banner stands over them.
	_trap = Boons.mult(&"trap_damage")
	if var_counts[4] > 0:
		var quick := 1.0 + float(DB.variants[4].haste); var wide := int(float(DB.variants[4].aura) / HCELL)
		for i: int in special:
			if special[i] != 4 or not awake(i): continue
			for z in range(-wide, wide + 1):
				var k := hcell[i] + z * HN; var w := wide - absi(z)
				for h in range(k - w, k + w + 1): if h >= 0 and h < HN * HN: _haste[h] = quick
	var t1 := Time.get_ticks_usec()
	var jobs := _hand_out()
	if jobs > 0:
		var g := WorkerThreadPool.add_group_task(_sim, jobs, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(g)
	var t2 := Time.get_ticks_usec()
	view.deal(_jobs, _far_due)
	var t3 := Time.get_ticks_usec()
	_rebuild_grid()
	var t4 := Time.get_ticks_usec()
	_apply_results(jobs); _count_hunters(jobs, dozing()); brawl.step(DT)
	var t5 := Time.get_ticks_usec(); var k5 := 0
	for v: int in [t1 - t0, t2 - t1, t3 - t2, t4 - t3, t5 - t4]: cost[k5] = lerpf(cost[k5], v / 1000.0, 0.05); k5 += 1
	sim_ms = lerpf(sim_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.1)

## Who works on whom this tick: [tier, from, to] for each job, and clean sheets for all of them.
func _hand_out() -> int:
	_beat += 1; _far_due = 0b10101 if _beat & 1 else 0b01010; _jobs.clear()
	for t in 5:
		var n := lists[t].size(); var a := 0
		while a < n: _jobs.append(t); _jobs.append(a); _jobs.append(mini(a + CHUNK, n)); a += CHUNK
	var jobs := _jobs.size() / 3; view.aim(jobs)
	_out_dead.resize(jobs); _out_atk.resize(jobs); _out_up.resize(jobs); _out_up.fill(0); _out_wake.resize(jobs); _out_bark.resize(jobs); _out_hunt.resize(jobs)
	return jobs

## The camera has jumped, or time stands still and it moves: everybody drawn again from where they are, without a tick.
func look_again() -> void:
	# Between two ticks: the turns of the tiers go on as if nothing had happened.
	_fresh = _far_due; var jobs := _hand_out(); _beat -= 1; _far_due = 31
	if jobs > 0: WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_look, jobs, -1, true))
	view.settle(); view.deal(_jobs, _far_due)
var _fresh := 31
func _look(j: int) -> void:
	var h := view; var t := _jobs[j * 3]; var pic := h.pics[j]; var at := PackedInt32Array([0, HordeView.SPAN, HordeView.SPAN * 2, HordeView.SPAN * 3])
	for k in range(_jobs[j * 3 + 1], _jobs[j * 3 + 2]):
		var i := lists[t][k]; var to := Vector3(px[i], py[i], pz[i]) - h.eye; var e2 := to.length_squared(); var g := grade(i) * 4; var ahead := to.dot(h.look)
		var lv := 0 if e2 < h.cut[t][g] else 1 if e2 < h.cut[t][g + 1] else 2 if e2 < h.cut[t][g + 2] else 3
		_lod[i] = lv
		if e2 > HordeView.BACK * HordeView.BACK and rise[i] <= 0.0 and ahead < h.cone * sqrt(e2): continue
		var o := at[lv]; at[lv] = o + 12; var sc := scl[i]; var step := DT * (2.0 if lv >= 2 else 1.0); var dead := live[i] == 0; var on := DT if lv >= 2 and _fresh >> t & 1 == 0 else 0.0
		pic[o] = fcos[i] * sc; pic[o + 1] = minf(phase[i], 0.999) + ceilf(rise[i] / RISE * 1000.0); pic[o + 2] = fsin[i] * sc; pic[o + 3] = px[i] + vx[i] * on; pic[o + 4] = vx[i] * step; pic[o + 5] = sc * pose[i]
		pic[o + 6] = vz[i] * step; pic[o + 7] = py[i] + hop[i]; pic[o + 9] = float((bits[i] & 0x670) | S_DYING) + clampf(1.0 - die_t[i] / DIE_TIME, 0.01, 0.98) if dead else float(bits[i] | (S_MARK if _lit[i] == 1 else 0)) + minf(flash[i], 0.98); pic[o + 11] = pz[i] + vz[i] * on
	for v in 4: h.wrote[j * 4 + v] = at[v] - v * HordeView.SPAN

func _rebuild_grid() -> void:
	# Every tick, both: a body whose own weight still lies in the cell it has just left is pushed on by itself, and big ones drift out of reach.
	if alive_count < 1000: _grid_crowd(); _grid_who(); return
	var job := WorkerThreadPool.add_task(_grid_crowd, true); _grid_who(); WorkerThreadPool.wait_for_task_completion(job)

## Who stands in which 8 m cell, and (separate arrays, so two threads can share the work) how crowded each 2 m cell is.
func _grid_who() -> void:
	var veil := veil_z; var head := _head; var next := _next; var count := _count; var up := live; var z := pz; var at := hcell
	head.fill(-1); count.fill(0)
	for l in lists:
		for i in l:
			if up[i] == 0 or z[i] < veil: continue
			var c := at[i]; next[i] = head[c]; head[c] = i; count[c] += 1
func _grid_crowd() -> void:
	var veil := veil_z; var dens := _dens; var up := live; var z := pz; var at := cell; dens.fill(0.0)
	var spot := _spot; var x := px; var W := FlowField.N * 2; spot.fill(0)
	var firm := _firm; var beat := _beat; var inside := 0
	for t in 5:
		var w: float = [1.0, 0.9, 2.2, 2.0, 4.0][t]
		for i in lists[t]:
			if up[i] == 0 or z[i] < veil: continue
			var c := at[i]; dens[c] += w
			if firm[c] == 0: continue
			inside += 1
			# Where two share a metre, each of them is the one that counts half of the time.
			var q := int(z[i] + HALF) * W + int(x[i] + HALF)
			if spot[q] == 0 or (i + beat) & 1 == 0: spot[q] = i + 1
	_turns = 1 if inside < 900 else 2 if inside < 1800 else 3

## After whom, and the tell: when a pack turns on you, you hear it.
func _count_hunters(jobs: int, doze: bool) -> void:
	hunting.clear()
	for j in jobs:
		var n: PackedInt32Array = _out_hunt[j]
		for k in n.size():
			if n[k] > 0 and _att[k].n and is_instance_valid(_att[k].n): var who: int = _att[k].n.peer; hunting[who] = hunting.get(who, 0) + n[k]
		if doze and _host:
			_wake(_out_wake[j]); _barks.append_array(_out_bark[j])
	if doze and _host:
		if not _barks.is_empty(): _ripple()
		_awake_t -= DT
		if _awake_t <= 0.0 and stirred > 0 and net_host:
			_awake_t = 3.0; var up := PackedInt32Array()
			for l in lists: for i in l: if wake_t[i] > 0.0 and live[i] == 1: up.append(i)
			Net.broadcast_others(&"horde", &"ev_awake", [up])
	_tell_t -= DT
	if Game.player and is_instance_valid(Game.player):
		var n: int = hunting.get(Game.player.peer, 0)
		if n < 4: _tell_t = minf(_tell_t, 1.5)
		elif _tell_t <= 0.0:
			_tell_t = 20.0
			var id := find_target(Game.player.global_position, 60.0)
			if id >= 0: Audio.play_at(&"zombie_alert", pos_of(id))

func _apply_results(jobs: int) -> void:
	attacked.clear(); stirred = 0
	for n in _out_up: stirred += n
	var hits := {}
	var crowd := {}
	var hall: int = Game.build.town_hall.uid if Game.build and Game.build.town_hall else -1; var at_hall := BuildSystem.NOBODY
	for j in jobs:
		var atk: PackedInt32Array = _out_atk[j]
		for k in range(0, atk.size(), 2):
			var who := atk[k + 1]; var i := atk[k]
			if live[i] == 0: continue
			if variant[i] == 3 and who > 0:
				if Net.is_host(): _detonate(i)
				continue
			var dm := DB.tiers[tier[i]].damage * fist(i) * DT * (float(DB.variants[LAVA].fist) if variant[i] == LAVA else 1.0)
			if who < 0 and _att_pl[-who - 1] == 1:
				# The big ones do not rub off on players, they strike (see HordeBrawl). Out of reach is half out of danger.
				if tier[i] >= 2:
					if _host and is_instance_valid(_att[-who - 1].n): brawl.contact(i, _att[-who - 1].n)
					continue
				if _al[-who - 1] >= grasp(tier[i]): dm *= 0.5
			if who > 0:
				if many[i] > 1: dm *= sqrt(many[i])  # Players do not feel it.
				attacked[who] = attacked.get(who, 0.0) + dm; crowd[who] = crowd.get(who, 0) + 1
				if who == hall: at_hall = i; attacked[who] += dm * (HALL_FISTS - 1.0)
			else: hits[who] = hits.get(who, 0.0) + dm
			if who > 0 and Boons.thorny: Boons.prick(self, i, who)
	if Net.is_host():
		if Game.build:
			for id in attacked:
				Game.build.striker = at_hall if id == hall else BuildSystem.NOBODY
				Game.build.damage(id, attacked[id] * _front_rank(id, crowd[id]) * loud_fists(), &"zombie")
		for k in hits:
			var n = _att[-k - 1].n
			# A player's own meter decides how much of a crowd gets through. In one packet it must never look like a single big blow.
			if n and is_instance_valid(n): n.take_damage(minf(hits[k], 12.0) * GameState.fists() if _att_pl[-k - 1] == 1 else hits[k])
	for j in jobs:
		var dead: PackedInt32Array = _out_dead[j]
		for i in dead:
			if live[i] == 1:
				# Burnt to death by somebody's gun is that somebody's kill; on a trap it is the trap's.
				if Net.is_host(): _kill(i, Src.PLAYER if burn_t[i] > 0.0 and last_hit[i] > 0 and nav.haz_dps[cell[i]] <= 0.0 else Src.HAZARD)
			elif die_t[i] <= 0.0: _release(i)

## Lava Beans go for whatever is nearest. The players and soldiers are attractors; this is the nearest building of every horde
## cell that has one within NEAR metres (INF: none). Not the Town Hall: like everybody who is after a player they leave it alone. Laid again when something was built or fell, twice a second at most.
const NEAR := 15.0
var _near_x := PackedFloat32Array(); var _near_z := PackedFloat32Array(); var _claw := PackedInt32Array(); var _near_v := -1; var _near_at := -1.0
func _lay_near() -> void:
	if (_near_v == nav.version and not _near_x.is_empty()) or (_t - _near_at < 0.5 and _t >= _near_at): return
	_near_v = nav.version; _near_at = _t; _near_x.resize(HN * HN); _near_z.resize(HN * HN); _claw.resize(FlowField.N * FlowField.N); _claw.fill(0); _near_x.fill(INF); _near_z.fill(INF)
	if Game.build == null: return
	for b: Building in Game.build.buildings.values():
		if b.dead or b.data.walkable or b.data.kind in ["siren", "core"]: continue
		# Cells from which their claws reach it, walls too. The jobs run on threads and may not ask a node.
		if b.blocks():
			for c: int in b.cells: for dz in range(-1, 2): for dx in range(-1, 2): var o: int = c + dz * FlowField.N + dx; if o >= 0 and o < _claw.size(): _claw[o] = b.uid
		var q := b.global_position; var cx := int((q.x + HALF) * 0.125); var cz := int((q.z + HALF) * 0.125)
		for z in range(maxi(cz - 2, 0), mini(cz + 3, HN)):
			for x in range(maxi(cx - 2, 0), mini(cx + 3, HN)):
				var k := z * HN + x; var mx := x * HCELL - HALF + 4.0; var mz := z * HCELL - HALF + 4.0; var d := (q.x - mx) * (q.x - mx) + (q.z - mz) * (q.z - mz)
				if d < NEAR * NEAR and (_near_x[k] == INF or d < (_near_x[k] - mx) * (_near_x[k] - mx) + (_near_z[k] - mz) * (_near_z[k] - mz)): _near_x[k] = q.x; _near_z[k] = q.z
	# From in front of a wall they reach the wall, not what is behind it.
	for k: String in ["wall", "gate"]: for b: Building in Game.build.of_kind(k): if not b.dead: for c in b.lip: _claw[c] = b.uid

## Where bodies are solid, by 2 m cell: in the base, four metres around it, and around every player. Out in the open a big horde
## would only jam, and nobody is there to see it.
const FIRM_NEAR := 11.0
var _turns := 1; var _firm := PackedByteArray(); var _firm_base := PackedByteArray(); var _firm_of := PackedByteArray()
func _lay_firm() -> void:
	var N := FlowField.N; var border := nav.border
	if _firm_of != border or _firm_base.is_empty():
		_firm_of = border.duplicate(); _firm_base = border.duplicate(); var c := border.find(1)
		while c >= 0:
			if c > 2 * N + 2 and c < N * N - 2 * N - 2:
				if border[c - 1] == 0: _firm_base[c - 1] = 1; _firm_base[c - 2] = 1
				if border[c + 1] == 0: _firm_base[c + 1] = 1; _firm_base[c + 2] = 1
				if border[c - N] == 0: _firm_base[c - N] = 1; _firm_base[c - 2 * N] = 1
				if border[c + N] == 0: _firm_base[c + N] = 1; _firm_base[c + 2 * N] = 1
			c = border.find(1, c + 1)
	_firm = _firm_base.duplicate(); var r := int(FIRM_NEAR * 0.5)
	for k in _att.size():
		if _att_pl[k] == 0: continue
		var cx := int((_ax[k] + HALF) * 0.5); var cz := int((_az[k] + HALF) * 0.5)
		for z in range(maxi(cz - r, 0), mini(cz + r + 1, N)):
			for x in range(maxi(cx - r, 0), mini(cx + r + 1, N)): _firm[z * N + x] = 1

## What lies flat is only trampled in passing.
const ON_FLOOR := 0.35
## Only the zombies that can reach a building hit it at full strength; those queued behind barely count.
func _front_rank(uid: int, n: int) -> float:
	var b: Building = Game.build.buildings.get(uid)
	if b == null: return 1.0
	var room := 2.0 + (b.data.size.x + b.data.size.y) * 0.6
	return ATTACK_RATE * (1.0 if n <= room else (room + (n - room) * 0.08) / n) * (ON_FLOOR if b.data.walkable else 1.0)

## One job: moves everybody in it and writes down how they look.
## Out in the open, with nobody near and nothing burning, a body thinks every second to fourth tick only and just walks on in between
## (_cruise). Who does is decided by the distance to the base's edge and the slot, both the same on every machine; never by the camera.
func _sim(j: int) -> void:
	var t := _jobs[j * 3]; var from := _jobs[j * 3 + 1]; var to := _jobs[j * 3 + 2]
	var N := FlowField.N; @warning_ignore("shadowed_variable")
	var HN := HordeManager.HN; @warning_ignore("shadowed_variable")
	var HALF := HordeManager.HALF; var west := Land.west; var east := Land.east
	var l := lists[t]; var cruise := _cruise; var beat := _beat
	var block := nav.block; var lip := nav.lip; var floors := nav.floors; var beside := nav.beside; var dirx := nav.dirx; var dirz := nav.dirz; var hz_d := nav.haz_dps; var hz_s := nav.haz_slow; var tar := nav.tar
	var mad := fury / (1.0 + rage); var mine := bossed; var called := drive; var even := steady
	var hmap := nav.height; var border := nav.border; var leap := nav.leap; var dens := _dens
	var dead := PackedInt32Array(); var atk := PackedInt32Array()
	var agile: float = [0.20, 0.26, 0.12, 0.12, 0.10][t]
	var off := relaxed; var fixing := net_client; var up := 0
	var n_att := _att.size(); var pace := _pace; var canyon := Terrain.canyon()
	var wide := HALF - 6.0; var north := Terrain.TOP + 2.0 if canyon else -wide; var south := Terrain.BACK - 1.5 if canyon else wide
	var tall: float = grasp(t); var firm := _firm; var turns := _turns; var spot := _spot; var W := N * 2; var wides := PackedFloat32Array(); for q in DB.tiers: wides.append(q.radius * SOLID)
	var girth: float = DB.tiers[t].radius
	var waving := _wave > 0.0; var host := _host; var calm := halt
	var wdx := hunt.dirx; var wdz := hunt.dirz; var wd := hunt.dist; var lost := hunt.solves == 0
	var tally := PackedInt32Array(); tally.resize(n_att); var woken := PackedInt32Array(); var barks := PackedInt32Array()
	var grab: float = [1.1, 1.1, 1.3, 1.5, 2.1][t]
	# A Heavy turns like a barn door, so it can be flanked.
	var turn: float = [0.3, 0.3, 0.2, 0.07, 0.12][t]
	# The picture: see HordeView. Twelve floats a body; from LOW on they come every other tick and carry two ticks of way.
	var vw := view; var pic := vw.pics[j]; var lod := _lod; var lit := _lit; var due := _far_due >> t & 1 == 1; var lo := vw.lo[t]; var hi := vw.hi[t]; var cut := vw.cut[t]
	var eye_x := vw.eye.x; var eye_y := vw.eye.y; var eye_z := vw.eye.z; var look_x := vw.look.x; var look_y := vw.look.y; var look_z := vw.look.z
	var prey := _prey; var near_x := _near_x; var near_z := _near_z; var claw := _claw; var lavas := var_counts[LAVA] > 0 and not near_x.is_empty()
	const FAR := HordeView.FAR; const LOW := HordeView.LOW; const SPAN := HordeView.SPAN; const BACK2 := HordeView.BACK * HordeView.BACK; var cone := vw.cone
	var at := PackedInt32Array([0, SPAN, SPAN * 2, SPAN * 3])
	for k in range(from, to):
		var i := l[k]
		var x := px[i]; var z := pz[i]; var nx := x; var nz := z; var b := bits[i]; var m := cruise[i]; var steer := true
		var stage := 0.0; var fl := 0.0; var ac := 0
		if m > 0 and live[i] == 1:
			if (i + beat) % m != 0:
				# Just walking on, unless the next step leads into something.
				nx += vx[i] * DT; nz += vz[i] * DT
				if fixing: nx += _net_ex[i] * 0.14; nz += _net_ez[i] * 0.14
				var to_c := int((nz + HALF) * 0.5) * N + int((nx + HALF) * 0.5)
				if block[to_c] == 0 and lip[to_c] == 0 and floors[to_c] == 0 and hz_d[to_c] == 0.0 and hz_s[to_c] == 0.0:
					steer = false
					if fixing: _net_ex[i] *= 0.86; _net_ez[i] *= 0.86
					px[i] = nx; pz[i] = nz; cell[i] = to_c
					hcell[i] = int((nz + HALF) * 0.125) * HN + int((nx + HALF) * 0.125)
					py[i] += (hmap[to_c] - py[i]) * 0.35
					fl = flash[i]
					if fl > 0.0: fl = maxf(0.0, fl - 0.16); flash[i] = fl
				else: nx = x; nz = z; m = 1
		else: m = 1
		if not steer: pass
		elif live[i] == 0:
			die_t[i] -= DT
			if die_t[i] <= 0.0: dead.append(i)
			var pr := clampf(1.0 - die_t[i] / DIE_TIME, 0.01, 0.98)
			x += vx[i] * DT * 0.6; z += vz[i] * DT * 0.6; nx = x; nz = z; px[i] = x; pz[i] = z
			b = S_DYING | (b & 0x670); fl = pr
		else:
			var c := cell[i]
			b &= 0x670
			# The Siren is off: everybody sleeps, except near a player who walks about outside.
			var nohaz := off; var dozes := false
			var hc := hcell[i]; var a := _att_cell[hc] - 1 if n_att > 0 else -1
			var dx := 0.0; var dz := 0.0; var d2 := INF
			if a >= 0: dx = _ax[a] - x; dz = _az[a] - z; d2 = dx * dx + dz * dz
			if off:
				var w := wake_t[i]
				if w > 0.0:
					# Up for a while, for as long as somebody is out there, and until dead once it is at the walls.
					if a >= 0 and _aw[a] == 1 and d2 < _ar[a]: w = WAKE_TIME
					elif border[c] == 0 and border[maxi(c - 6, 0)] == 0 and border[c + 6] == 0 and border[maxi(c - 6 * N, 0)] == 0 and border[mini(c + 6 * N, N * N - 1)] == 0: w = maxf(0.0, w - DT)
					wake_t[i] = w
					if bark_t[i] > 0.0:
						bark_t[i] -= DT
						if bark_t[i] <= 0.0: barks.append(i)
					if w > 0.0: nohaz = false; up += 1
				elif host and a >= 0 and _aw[a] == 1 and d2 < _att_wr[a]: woken.append(i)
			elif waving and doze_t[i] > 0.0: doze_t[i] -= DT; nohaz = doze_t[i] > 0.0; dozes = true
			if not nohaz: b |= S_AWAKE
			var molten := lavas and variant[i] == LAVA and not nohaz
			var raze := false
			if molten:
				# A soldier close by counts as well as a player, and so does a building.
				if a < 0 or d2 > _att_ch[a]: d2 = INF
				for q in prey:
					var qx := _ax[q] - x; var qz := _az[q] - z; var qd := qx * qx + qz * qz
					if qd < d2: d2 = qd; a = q; dx = qx; dz = qz
				if near_x[hc] != INF: var bx := near_x[hc] - x; var bz := near_z[hc] - z; raze = bx * bx + bz * bz < d2; if raze: dx = bx; dz = bz
			var free := mine[i] == 1; var s := spd[i] * (even if free else minf(TOP_HASTE, _haste[hc] * haste * called[i]))
			if slow_t[i] > 0.0: slow_t[i] -= DT; s *= 1.0 - slow_v[i]; b |= S_SLOW
			if acid_t[i] > 0.0: acid_t[i] -= DT; b |= S_ACID
			var hurt := 0.0
			if burn_t[i] > 0.0: burn_t[i] -= DT; hurt = burn_v[i] * DT; b |= S_BURN
			if not nohaz:
				# Tar is a real chill: it sticks for a while after they step off, and what burns on it burns twice as hot.
				if tar[c] == 1: slow_v[i] = maxf(hz_s[c], slow_v[i] if slow_t[i] > 0.0 else 0.0); slow_t[i] = maxf(slow_t[i], TAR_TIME); hurt *= 2.0
				else: s *= 1.0 - hz_s[c]
				# So many bodies a floor trap can bite at once; a denser pile shares the bite.
				hurt += hz_d[c] * DT * _trap * minf(1.0, BITE / maxf(dens[c], 1.0))
			if hurt > 0.0:
				# Floors and fire follow the same rules as every other hit: the sun's strength, and 35% more to the chilled.
				hurt *= mad * (1.35 if slow_v[i] >= 0.5 and slow_t[i] > 0.0 else 1.0)
				hp[i] -= hurt
				if hp[i] <= 0.0: dead.append(i)
			if not nohaz and not free: s *= pace[hc]
			var chase := false; var by_path := false
			var still := born[i] <= calm
			var busy := still or dozes or (off and not nohaz)
			if stun_t[i] > 0.0: stun_t[i] -= DT; s = 0.0; busy = true
			if still: s = 0.0
			var coming := rise[i]
			if coming > 0.0: coming = maxf(0.0, coming - DT); rise[i] = coming; stage = ceilf(coming / RISE * 1000.0); busy = true
			var fx := dirx[c]; var fz := dirz[c]
			var target := 0
			if nohaz:
				# Relax Mode: shuffle back outside the border, then potter about.
				if border[c] == 1: fx = -fx; fz = -fz; s *= 0.7; busy = true
				else:
					var an := phase[i] * 6.283 + sin(_t * 0.23 + phase[i] * 40.0) * 2.5
					fx = cos(an); fz = sin(an); s *= 0.18 if sin(_t * 0.4 + phase[i] * 71.0) > 0.0 else 0.0
					if canyon:
						if z < Terrain.DREAD: fx = 0.0; fz = 1.0; s = spd[i] * 0.6
					elif x * x + z * z > 50000.0: fx = -x; fz = -z; var ml := sqrt(fx * fx + fz * fz); fx /= ml; fz /= ml
			elif raze:
				var d := sqrt(dx * dx + dz * dz) + 0.001; fx = dx / d; fz = dz / d; by_path = true
				if claw[c] > 0: target = claw[c]; s = 0.0
			elif a >= 0 and (molten or d2 < _att_ch[a]):
				var reach: bool = _al[a] < tall
				chase = _att_pl[a] == 1
				if chase or reach or _ab[a] == 1:
					var d := sqrt(d2) + 0.001
					if chase: tally[a] += 1
					if chase and d > CLOSE and (wdx[c] != 0.0 or wdz[c] != 0.0): fx = wdx[c]; fz = wdz[c]; by_path = true
					# No way there at all: march on the village, that opens one.
					elif not chase or d <= CLOSE or lost or molten: fx = dx / d; fz = dz / d
					if reach:
						if d < _am[a] + (grab if chase else 1.1): target = -(a + 1); s = 0.0
					# Up on a ledge with no building under it: a pile of them claws at your feet.
					elif chase and _ab[a] == 0 and d < 2.0 and _al[a] < CLIMB: target = -(a + 1); s = 0.0
					# The nearest first: what stands right here goes down before somebody farther off is reached.
					if by_path and target == 0 and beside[c] > 0: target = beside[c]; s = 0.0
			ac = act[i]; var ag := agile
			if ac > 0:
				target = 0
				if ac == HordeBrawl.LUNGE: ag = 0.0
				elif ac == HordeBrawl.OPEN: s *= 0.3
				else: s = 0.0
			elif t == 4 and stun_t[i] > 0.0: target = 0
			# Crowd pressure: flow down the density gradient, and queue instead of merging.
			var gx := dens[c - 1] - dens[c + 1]; var gz := dens[c - N] - dens[c + N]
			var wob := sin(_t * 0.9 + phase[i] * 50.0) * 0.22
			var tx := (fx - fz * wob) * s + clampf(gx * 0.32, -1.8, 1.8)
			var tz := (fz + fx * wob) * s + clampf(gz * 0.32, -1.8, 1.8)
			var ux := vx[i]; var uz := vz[i]
			# Whoever thinks less often catches up on it.
			if m > 1: ag = 1.0 - pow(1.0 - ag, m)
			ux += (tx - ux) * ag; uz += (tz - uz) * ag
			var mx := ux * DT; var mz := uz * DT
			if fixing: mx += _net_ex[i] * 0.14; mz += _net_ez[i] * 0.14; _net_ex[i] *= 0.86; _net_ez[i] *= 0.86
			# Bodies are solid where it matters, see _lay_firm(): whoever overlaps gives way, against the four square metres around.
			# In a huge crowd each of them only every second or third tick, right beside a player always.
			if firm[c] == 1 and dens[c] > 1.5 and (turns == 1 or (i + beat) % turns == 0 or d2 < 16.0) and coming <= 0.0:
				var own: float = wides[t] * scl[i]; var sx := 0.0; var sz := 0.0; var qx := int(x + HALF - 0.5); var qz := int(z + HALF - 0.5)
				for q in 4:
					var o := spot[(qz + (q >> 1)) * W + qx + (q & 1)] - 1
					if o < 0 or o == i: continue
					var ox := x - px[o]; var oz := z - pz[o]; var need: float = own + wides[tier[o]] * scl[o]; var o2 := ox * ox + oz * oz
					if o2 >= need * need: continue
					if o2 < 0.0004: ox = cos(phase[i] * 6.283) * 0.02; oz = sin(phase[i] * 6.283) * 0.02; o2 = 0.0004
					var gap := sqrt(o2); var give := (need - gap) / gap * 0.6; sx += ox * give; sz += oz * give
				var far := sx * sx + sz * sz
				if far > 0.09: far = 0.3 / sqrt(far); sx *= far; sz *= far
				# Nor does anyone walk on into whoever stands there. On the way in one in four does for a moment, another
				# one every time: where all of them give way, two big ones stand in a gap for ever. At the hall and around a player they queue.
				if (i + (beat >> 5)) & 3 == 0 and d2 > 100.0 and x * x + z * z > 420.0: sx *= 0.15; sz *= 0.15
				elif far > 0.0 and mx * sx + mz * sz < 0.0: var into := (mx * sx + mz * sz) / (sx * sx + sz * sz); mx -= sx * into; mz -= sz * into; ux = mx / DT; uz = mz / DT
				mx += sx; mz += sz
			# Nobody ends up inside a player, however hard the others push.
			if d2 < 16.0 and _att_pl[a] == 1 and _al[a] < tall:
				var bx := x + mx - _ax[a]; var bz := z + mz - _az[a]; var keep := minf(girth * scl[i] + PLAYER_BODY, _am[a] + grab - 0.1); var b2 := bx * bx + bz * bz
				if b2 < keep * keep:
					if b2 < 0.0004: bx = cos(phase[i] * 6.283) * 0.02; bz = sin(phase[i] * 6.283) * 0.02; b2 = 0.0004
					var gap := sqrt(b2); var out := minf(keep - gap, 0.5) / gap; mx += bx * out; mz += bz * out
			nz = clampf(z + mz, north, south)
			if canyon: var row := int((nz + HALF) * 0.5); nx = clampf(x + mx, maxf(west[row], west[row + 1]) + 1.5, minf(east[row], east[row + 1]) - 1.5)
			else: nx = clampf(x + mx, -wide, wide)
			var nc := int((nz + HALF) * 0.5) * N + int((nx + HALF) * 0.5)
			var bl := block[nc]; var into_c := nc
			# A wall on the line: they stop where it begins, not where its middle is.
			if bl == 0 and lip[nc] > 0:
				var side := lip[nc]; var pad: float = minf(girth * scl[i] * 0.6 + 0.4, 0.95)
				var kx := fposmod(nx, 2.0); var kz := fposmod(nz, 2.0)
				if side & 1 and nz > z and kz > 2.0 - pad: into_c = nc + N
				elif side & 2 and nz < z and kz < pad: into_c = nc - N
				elif side & 4 and nx > x and kx > 2.0 - pad: into_c = nc + 1
				elif side & 8 and nx < x and kx < pad: into_c = nc - 1
				bl = block[into_c]
			if bl > 0:
				if nohaz:
					if block[c] == 0: nx = x; nz = z; nc = c; ux = -ux * 0.5; uz = -uz * 0.5
				elif variant[i] == 1 and leap[into_c] == 1: hop[i] = minf(hop[i] + 0.35, 2.0)
				else:
					# The way goes on beside this: slip along instead of chewing. Only when it leads through do they tear it down.
					var way := c
					if by_path and block[c] == 0:
						way = c - 1 if wd[c - 1] < wd[c + 1] else c + 1
						var way2 := c - N if wd[c - N] < wd[c + N] else c + N
						if wd[way2] < wd[way]: way = way2
					if way != c and block[way] == 0:
						var ca := int((z + HALF) * 0.5) * N + int((nx + HALF) * 0.5); var cb := int((nz + HALF) * 0.5) * N + int((x + HALF) * 0.5)
						if block[ca] == 0: nz = z; nc = ca; uz *= 0.3
						elif block[cb] == 0: nx = x; nc = cb; ux *= 0.3
						else: nx = x; nz = z; nc = c; ux *= 0.3; uz *= 0.3
						bl = 0
					elif block[c] == 0 or block[c] == bl: nx = x; nz = z; nc = c; ux *= 0.3; uz *= 0.3
					if target == 0 and ac == 0: target = bl
			elif hop[i] > 0.0: hop[i] = maxf(0.0, hop[i] - 0.22)
			if target == 0 and ac == 0 and floors[nc] > 0 and not nohaz: target = floors[nc]
			if still: target = 0
			if target != 0: atk.append(i); atk.append(target); b |= S_ATTACK
			px[i] = nx; pz[i] = nz; vx[i] = ux; vz[i] = uz; cell[i] = nc
			hcell[i] = int((nz + HALF) * 0.125) * HN + int((nx + HALF) * 0.125)
			py[i] += (hmap[nc] - py[i]) * 0.35; bits[i] = b
			fl = flash[i]
			if fl > 0.0: fl = maxf(0.0, fl - 0.16); flash[i] = fl
			# Face travel direction, or the thing being hit.
			var hx := ux; var hz := uz
			if target != 0: hx = fx; hz = fz
			var pull := sqrt(hx * hx + hz * hz)
			if pull > 0.15:
				var sn := fsin[i]; var cs := fcos[i]; var tn := turn
				if m > 1: tn = 1.0 - pow(1.0 - tn, m)
				sn += (-hx / pull - sn) * tn; cs += (-hz / pull - cs) * tn
				var q := 1.0 / maxf(sqrt(cs * cs + sn * sn), 0.01); cs *= q; sn *= q
				fsin[i] = sn; fcos[i] = cs
			# Next tick: nothing near, nothing burning, no trick, far from the edge. Then the way will still be right in a moment.
			cruise[i] = 0 if a >= 0 or busy or b & (S_SLOW | S_ACID | S_BURN) or target != 0 or bl > 0 or ac > 0 or hop[i] > 0.0 or hz_s[nc] > 0.0 or hz_d[nc] > 0.0 else 4 if pace[hc] > 1.3 else 3 if pace[hc] > 1.2 else 2 if pace[hc] > 1.08 else 0
			# Whoever hunts a player has a rim of light.
			if chase or ac > 0: b |= S_MARK
			lit[i] = 1 if chase or ac > 0 else 0
		# ---- the picture
		var lv := lod[i]
		if lv >= LOW and not due: continue
		var y := py[i]; var ex := nx - eye_x; var ey := y - eye_y; var ez := nz - eye_z; var e2 := ex * ex + ey * ey + ez * ez
		var ahead := ex * look_x + ey * look_y + ez * look_z
		if e2 > BACK2 and stage == 0.0 and ahead < cone * sqrt(e2): continue
		var g := (b >> S_GRADE & 3) * 4
		if e2 < lo[g + lv] or e2 > hi[g + lv]:
			lv = 0 if e2 < cut[g] else 1 if e2 < cut[g + 1] or not due else LOW if e2 < cut[g + 2] else FAR
			lod[i] = lv
		var sc := scl[i]; var o := at[lv]; at[lv] = o + 12; pic[o + 5] = sc
		# Winding up, crouching, reeling: a stretch or a squash.
		if ac > 0: pic[o + 5] = sc * pose[i]; sc /= sqrt(pose[i])
		pic[o] = fcos[i] * sc; pic[o + 1] = minf(phase[i], 0.999) + stage; pic[o + 2] = fsin[i] * sc; pic[o + 3] = nx
		pic[o + 6] = nz - z; pic[o + 7] = y + hop[i]; pic[o + 9] = float(b) + minf(fl, 0.98); pic[o + 11] = nz
		if lv >= LOW: pic[o + 4] = (nx - x) * 2.0; pic[o + 6] = (nz - z) * 2.0
		else: pic[o + 4] = nx - x
	for v in 4: vw.wrote[j * 4 + v] = at[v] - v * SPAN
	_out_dead[j] = dead; _out_atk[j] = atk; _out_up[j] = up; _out_wake[j] = woken; _out_bark[j] = barks; _out_hunt[j] = tally

# ---------------------------------------------------------------- saving (see run_save.gd)

const SAVED: Array[String] = ["px", "py", "pz", "vx", "vz", "hp", "spd", "phase", "scl", "hop", "slow_t", "slow_v", "stun_t", "burn_t", "burn_v", "caught", "acid_t", "acid_v", "fsin", "fcos", "tier", "variant", "bits", "bossed", "drive", "many", "live", "last_hit", "ready_t", "wake_t", "bark_t", "doze_t", "stun_ok", "flinch_ok", "_wave", "_was_off", "born", "halt", "_t"]

## Whole arrays: other systems remember zombies by slot, and copying them costs nothing.
func save_state() -> Dictionary: return {"max": MAX, "live": live, "by": kills_by, "kind": kills_kind, "met": met, "f": RunSave.pick(self, SAVED)}
func save_apply(s: Dictionary) -> void:
	clear()
	bossed.fill(0); drive.fill(1.0); many.fill(1); RunSave.put(self, s.f); kills_by = s.by; kills_kind = _no_kills(); var kinds: PackedInt64Array = s.get("kind", kills_kind)
	for k in kinds.size(): kills_kind[k] = kinds[k]
	met.fill(0)
	if s.has("met"): met = s.met.duplicate()
	else: for k in kinds.size(): met[k / 2 % 5] += kinds[k]
	flash.fill(0.0); die_t.fill(0.0)
	# Saves from before every zombie was one kill hold packs: big, tough and glowing. They come back as one plain zombie each.
	if s.f.has("pack"):
		for i in MAX:
			var d := DB.tiers[tier[i]]; bits[i] &= ~S_MARK; scl[i] = minf(scl[i], d.scale * 1.08)
			hp[i] = minf(hp[i], d.hp * _hp_mult * (_map_hp if tier[i] > 0 else 1.0))
	free_ids.clear()
	for i in range(MAX - 1, -1, -1):
		if live[i] == 0: free_ids.append(i); continue
		var t := tier[i]
		cell[i] = FlowField.cell_of(px[i], pz[i]); hcell[i] = _hc(px[i], pz[i])
		slot[i] = lists[t].size(); lists[t].append(i)
		alive_count += 1; tier_counts[t] += 1
		if variant[i] > 0: special[i] = variant[i]; var_counts[variant[i]] += 1
	act.fill(0); pose.fill(1.0); _cruise.fill(0); _lod.fill(HordeView.FAR); _lit.fill(0)
	_rebuild_grid()

# ---------------------------------------------------------------- networking
# Slots are the shared ids. The host records births and deaths here and scripts/net/horde_sync.gd
# ships them; a client replays them into the same slots and runs the same simulation, so between
# corrections both machines agree. A client never spawns or kills by itself.

## Set by HordeSync: someone is listening / this machine follows a host.
var net_host := false
var net_client := false
var net_births := PackedInt32Array()
var net_deaths := PackedInt32Array()
var net_cleared := false
## Positions travel as 12 bits per axis.
static func _q() -> float: return 4095.0 / (HALF * 2.0 - 12.0)
## How far a correction may be wrong before we give up blending and jump.
const SNAP := 7.0
const HIT_SLACK := 8.0
var _net_apply := false
var _net_ex := PackedFloat32Array(); var _net_ez := PackedFloat32Array()
var _hit_budget := {}

func net_begin(client: bool) -> void:
	net_client = client; net_host = not client
	net_births.clear(); net_deaths.clear(); net_cleared = false
	if client: _net_ex.resize(MAX); _net_ez.resize(MAX); _net_ex.fill(0.0); _net_ez.fill(0.0)

static func net_q(v: float) -> int: return clampi(roundi((v + HALF - 6.0) * _q()), 0, 4095)
static func net_uq(v: int) -> float: return v / _q() - HALF + 6.0

## 8 bytes: slot 13b, tier 3b | x 12b, z 12b | variant 3b, grade 2b, stands still for a boss 1b | own speed | phase 3b, the Siren's speed 5b.
func net_encode_birth(b: PackedByteArray, o: int, i: int) -> void:
	b.encode_u16(o, i | tier[i] << 13)
	b.encode_u32(o + 2, net_q(px[i]) | net_q(pz[i]) << 12 | (variant[i] | grade(i) << 3 | int(halted(i)) << 5 | bossed[i] << 6) << 24)
	b[o + 6] = clampi(roundi((spd[i] / _base_speed(i) - 0.8) * 637.5), 0, 255)
	b[o + 7] = clampi(int(phase[i] * 8.0), 0, 7) | clampi(roundi((drive[i] - 1.0) * 11.0), 0, 31) << 3

func _base_speed(i: int) -> float:
	return float(DB.variants[variant[i]].get("speed", DB.tiers[tier[i]].speed)) * Boons.tier_speed(tier[i]) * (GRADE_SPEED[grade(i)] if not elite(i) else float(Elites.of_tier(tier[i]).speed))

func net_apply_birth(b: PackedByteArray, o: int) -> int:
	var h := b.decode_u16(o); var i := h & 8191; var t := h >> 13; var p := b.decode_u32(o + 2); var k := p >> 24
	if i >= MAX or t > 4 or free_ids.is_empty(): return NONE
	net_drop(i)
	# The pool hands out its last entry; on a client only its length matters.
	free_ids[-1] = i
	_net_apply = true
	spawn(t, net_uq(p & 4095), net_uq(p >> 12 & 4095), mini(k & 7, DB.variants.size() - 1), k >> 3 & 3)
	_net_apply = false
	spd[i] = _base_speed(i) * (0.8 + b[o + 6] / 637.5); phase[i] = ((b[o + 7] & 7) + (i * 13 & 31) / 32.0) / 8.0; drive[i] = 1.0 + (b[o + 7] >> 3) / 11.0
	# Whoever comes in during the last dance has to be told who stands still.
	if k & 64: bossed[i] = 1
	# How fast it was called says how loud the Siren was, and that how many it stands for: here only its size matters.
	elif drive[i] > 1.0: scl[i] *= bulk(roundi(WaveDirector.bundled(SirenController.called_at(drive[i]))))
	if k & 32: halt = maxf(halt, 0.0); born[i] = 0.0
	elif halt >= 0.0: born[i] = maxf(born[i], halt + DT)
	_net_ex[i] = 0.0; _net_ez[i] = 0.0
	return i

func _listed(i: int) -> bool:
	var l := lists[tier[i]]; var s := slot[i]
	return s < l.size() and l[s] == i

## Frees a slot at once, without a death animation. Also ends one that is still playing.
func net_drop(i: int) -> void:
	if not _listed(i): return
	if live[i] == 1: live[i] = 0; alive_count -= 1; tier_counts[tier[i]] -= 1; _plain(i)
	_release(i)

func net_kill(i: int, peer: int) -> void:
	if i >= MAX or live[i] == 0: return
	last_hit[i] = peer
	_kill(i, Src.CHEAT)
	if variant[i] == 3 and Game.fx: Game.fx.explosion(Vector3(px[i], py[i], pz[i]), 5.0, &"fire")

## Host position for a slot: blend when close, jump when hopeless.
func net_correct(i: int, x: float, z: float, status: int) -> void:
	if i >= MAX or live[i] == 0: return
	if status: _cruise[i] = 0
	var dx := x - px[i]; var dz := z - pz[i]; var d2 := dx * dx + dz * dz
	if d2 > SNAP * SNAP:
		px[i] = x; pz[i] = z; cell[i] = FlowField.cell_of(x, z); hcell[i] = _hc(x, z)
		_net_ex[i] = 0.0; _net_ez[i] = 0.0
	# Below the quantization step there is nothing to fix.
	elif d2 > 0.02: _net_ex[i] = dx; _net_ez[i] = dz
	else: _net_ex[i] = 0.0; _net_ez[i] = 0.0
	# Effects started by other machines: keep the tint going until the next update, which takes half a second far away.
	if status == 0: return
	if status & S_BURN:
		if burn_t[i] <= 0.0: burn_v[i] = 0.0
		burn_t[i] = maxf(burn_t[i], 0.6)
	if status & S_SLOW:
		if slow_t[i] <= 0.0: slow_v[i] = 0.4
		slow_t[i] = maxf(slow_t[i], 0.6)
	if status & S_ACID: acid_t[i] = maxf(acid_t[i], 0.6)

## Order-dependent digest of who lives in slots [from, to). Equal on both sides or something is wrong.
func net_digest(from: int, to: int) -> int:
	var h := 17
	for i in range(from, to):
		if live[i] == 1: h = (h * 31 + i * 8 + tier[i] + variant[i] * 65537) & 0x7FFFFFFF
	return h

## A player's shot, asked for through Net.send_cmd. One entry in amounts per id (or a single one for all).
## flags: int, or one per id. parts: boss part per id, "" for none; may be empty.
## effect: {burn:[dps,time], slow:[factor,time], acid:[strip,time], stun:time, push:[x,z]}, all optional.
func cmd_hits(ids: PackedInt32Array, amounts: PackedFloat32Array, flags: Variant = 0, armor_ignore := 0.0, parts: Variant = [], effect: Dictionary = {}) -> void:
	var peer := Net.cmd_sender; var n := mini(ids.size(), 256)
	if n == 0 or amounts.is_empty(): return
	var lim := _hit_limits(peer)
	if lim.is_empty(): return
	var bank: Dictionary = _hit_budget.get_or_add(peer, {"dmg": lim.dps * 1.5, "t": _t})
	bank.dmg = minf(lim.dps * 1.5, bank.dmg + (_t - bank.t) * lim.dps); bank.t = _t
	armor_ignore = clampf(armor_ignore, 0.0, 1.0); _tally = {}; var carries := 0
	for k in n:
		var id := ids[k]
		if not alive(id): continue
		if id <= -2 and not _tally.has(id): _tally[id] = [0.0, false]
		var p := pos_of(id); var r: float = lim.range + HIT_SLACK + (big(id).radius if id <= -2 else 0.0)
		if Vector2(p.x - lim.pos.x, p.z - lim.pos.z).length_squared() > r * r: continue
		var a := amounts[k] if k < amounts.size() else amounts[-1]
		if is_nan(a) or a <= 0.0: continue
		a = minf(minf(a, lim.max_hit), bank.dmg)
		if a <= 0.0: break
		bank.dmg -= a
		if id >= 0:
			_hit_effect(id, effect, lim.dps)
			# One [x, z, lift, stun] per id, see jolt().
			var j = effect.get("jolts")
			if j is PackedFloat32Array and j.size() >= k * 4 + 4: jolt(id, clampf(j[k * 4], -16.0, 16.0), clampf(j[k * 4 + 1], -16.0, 16.0), clampf(j[k * 4 + 2], 0.0, 1.5), clampf(j[k * 4 + 3], 0.0, 1.5))
		var f: int = flags[k] if not flags is int and k < flags.size() else (flags if flags is int else 0)
		var part := String(parts[k]) if (parts is Array or parts is PackedStringArray) and k < parts.size() else ""
		GameState.stat(peer, "damage", a)
		if f & HEAD: GameState.stat(peer, "headshots")
		if id < 0: damage(id, a, f, Src.PLAYER, peer, armor_ignore, part); continue
		var had := hp[id]; var at := Vector3(px[id], 0.0, pz[id])
		if damage(id, a, f, Src.PLAYER, peer, armor_ignore, part) and carries < CARRY_ALL: carries += _carry(at, a * _spare(id, had), lim.pos, peer, armor_ignore, ids)
	# What a boss really lost is known here only: hide, weak spots and its limits. The shooter sees that number.
	for id: int in _tally: if _tally[id][0] > 0.0: Net.send_to(peer, &"horde", &"ev_big_took", [id, _tally[id][0], _tally[id][1]])
	_tally = {}
## Big ones hit by the packet being worked on: id -> [health lost, a weak spot was in it].
var _tally := {}
func ev_big_took(id: int, amount: float, weak: bool) -> void:
	if Game.player and Game.player.weapons: Game.player.weapons.big_number(id, amount, weak)

## What a shot by hand has left over when somebody falls goes on into the next behind, and the next: a gun far too strong for one
## Shambler is worth the more in a crowd of them. Nothing early has anything left over. Towers do not have this.
const CARRY := 4
const CARRY_FAR := 5.0
const CARRY_KEEPS := 0.85
## For all hits of one packet together, so that a blast among thirty does not set off thirty of these.
const CARRY_ALL := 12
## The share of the blow that just killed this one which it did not need.
func _spare(id: int, had: float) -> float:
	var over := maxf(0.0, -hp[id])
	return over / maxf(0.001, had + over)
## Returns how many more it hit.
func _carry(from: Vector3, a: float, shooter: Vector3, peer: int, armor_ignore: float, hit: PackedInt32Array) -> int:
	var way := Vector2(from.x - shooter.x, from.z - shooter.z).normalized(); var n := 0; var done := {}
	while n < CARRY:
		a *= CARRY_KEEPS
		if a < 1.0: break
		var best := NONE; var bd := INF
		for i in in_radius(from, CARRY_FAR):
			if live[i] != 1 or hp[i] <= 0.0 or done.has(i) or hit.has(i): continue
			# The nearest, but rather on than back.
			var to := Vector2(px[i] - from.x, pz[i] - from.z); var d := to.length() * (1.0 if to.dot(way) >= 0.0 else 2.0)
			if d < bd: bd = d; best = i
		if best == NONE: break
		done[best] = true; n += 1; var had := hp[best]; from = Vector3(px[best], 0.0, pz[best])
		if not damage(best, a, 0, Src.PLAYER, peer, armor_ignore): break
		a *= _spare(best, had)
	return n

func _hit_effect(id: int, e: Dictionary, dps: float) -> void:
	if e.is_empty(): return
	if e.has("burn"): burn(id, clampf(e.burn[0], 0.0, dps), clampf(e.burn[1], 0.0, 8.0)); last_hit[id] = Net.cmd_sender
	if e.has("slow"): slow(id, clampf(e.slow[0], 0.0, 0.8), clampf(e.slow[1], 0.0, 8.0))
	if e.has("acid"): acid(id, clampf(e.acid[0], 0.0, 0.8), clampf(e.acid[1], 0.0, 8.0))
	if e.has("stun"): stun_for(id, clampf(e.stun, 0.0, 4.0))
	if e.has("push"): push(id, clampf(e.push[0], -16.0, 16.0), clampf(e.push[1], -16.0, 16.0))

## What this player could possibly do with the guns they were just holding. Empty when they may not shoot.
func _hit_limits(peer: int) -> Dictionary:
	var who: Node3D = Game.players.get(peer)
	if who == null or who.get("downed"): return {}
	var guns: Array = who.recent_weapons() if who.has_method("recent_weapons") else [Game.player.weapons.current_id() if Game.player and Game.player.weapons else "pistol"]
	# What the host sold them, not what they say they hold.
	if peer != 1 and Game.gadgets and Game.gadgets.has_method("loadout"):
		var owned: Array = Game.gadgets.call("loadout", peer).weapons
		guns = guns.filter(func(g: String) -> bool: return g in owned)
	# Everybody can bonk with a wrench.
	var out := {"pos": who.global_position, "range": 3.0, "max_hit": 10.0, "dps": 120.0}
	for g: String in guns:
		var w: WeaponData = Game.gadgets.call("gun_of", peer, g) if Game.gadgets and Game.gadgets.has_method("gun_of") else DB.weapon(g)
		if w == null: continue
		# 1.25 damage and 1.25 rate from Cyber Hands, then room for salvos, frozen targets and lag.
		var hit := w.dmg * 1.3 * maxf(1.0, w.head) * maxf(1.0, w.p("boss_mult", 1.0))
		var targets := w.pellets * mini(int(w.p("pierce", 0)) + int(w.fx.get("focus", {}).get("pierce", 0)) + 1, 40) + float(w.p("chain", 0))
		if w.mode == "spray": targets = 40.0
		# Perks that hit more than the bullet does, or speed the gun up.
		if w.fx.has("ricochet"): targets += float(w.fx.ricochet.n)
		if w.fx.has("wake"): targets += 40.0
		if w.fx.has("ramp") or w.fx.has("frenzy") or w.fx.has("aimburst"): targets *= 1.7
		if w.p("aoe", 0.0) > 0.0 or w.p("pellet_aoe", 0.0) > 0.0: targets = maxf(targets, 1.0) * 12.0
		out.max_hit = maxf(out.max_hit, hit * (w.pellets if w.pellets > 1 else 1))
		out.dps = maxf(out.dps, hit * targets * w.rate * 1.4 * (4.0 if w.p("alt", "") == "salvo" else 1.0))
		out.range = maxf(out.range, w.range * (1.4 if Boons.tip("flood_gates", g, peer) else 1.0))
	var room := Boons.room(peer); out.max_hit *= room; out.dps *= room
	return out
