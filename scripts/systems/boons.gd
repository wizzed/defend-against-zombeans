class_name Boons extends Node
## At kill milestones the crew picks one of three boons for the rest of the run. This node deals the cards, runs the
## vote and holds what was taken. What a boon does is data (data/boons.json): "mul" are factors, "add" are sums.
##
## Every other system reads them through a few functions that are neutral while nothing is taken:
##   Boons.mult(&"gun_rate")      a factor, 1.0 without boons
##   Boons.plus(&"squad")         a sum, 0.0 without boons
## and the helpers under "readings" for boons that need to know more. New boon: a line in the data, a read where it
## matters, a line in scripts/tests/test_boons.gd.
##
## Host decides, everybody sees it (ev_). The same seed deals the same cards: a run draws all of them at the start.
signal offered
signal voted
signal taken_changed(id: String)

## Kills, for a goal of a million. Shorter runs scale them.
const MILES: Array[int] = [1_000, 2_500, 7_500, 15_000, 35_000, 60_000, 100_000, 150_000, 250_000, 400_000, 700_000]
const CARDS := 3
## Coins for three other cards, once per pick, by milestone.
const REROLL: Array[int] = [250, 600, 2_000, 4_000, 12_000, 30_000, 80_000, 150_000, 400_000, 900_000, 2_000_000]
## Seconds a crew has to vote, and seconds without a touch on the controls after which the cards pick themselves.
const VOTE := 15.0
const AFK := 25.0
## Bosses, new Siren levels and First Light have the stage to themselves for this long.
const QUIET := 6.0
## How likely each rarity is, at the first milestone and at the last.
const WEIGHT := {"common": [1.0, 0.35], "rare": [0.45, 1.0], "epic": [0.2, 1.3]}
const TRADE := "trade"
## Pops, fires and chills handled per tick. A crowd that dies at once goes off like a string of crackers, not in one frame.
const BUDGET := 24
const BACKLOG := 96
const STILL_POPS := 3

static var all: Array[Dictionary] = []
static var by_id: Dictionary[String, Dictionary] = {}
static var _mul: Dictionary[StringName, float] = {}
static var _add: Dictionary[StringName, float] = {}
## Quick answers for the hot paths of the horde.
static var always := false  ## Deal even in a test run.
static var shocking := false
static var thorny := false

## Taken so far, in order, and when (run seconds).
var taken: Array[String] = []
var times: Array[float] = []
## The cards on the table, empty when there is nothing to pick. n is their milestone.
var offer: Array[String] = []
var offer_n := -1
var offer_t := 0.0
var rerolled := false
## peer -> card 0..2
var votes: Dictionary[int, int] = {}
## The next milestone that has not dealt yet.
var next := 0

var _deal: Array = []      ## one list of cards per milestone
var _spare: Array[String] = []
var _dealt_for := 0
var _quiet := QUIET
var _still := 0.0
var _shot := 0; var _jack := 0
var _pops: Array[Array] = []  ## [kind, point, radius, amount, peer]
var _wall_t := 0.0; var _near_t := 0.0

func _enter_tree() -> void:
	Game.boons = self; load_data(); _forget(); _sum()
func _exit_tree() -> void:
	_forget()
	if Game.boons == self: Game.boons = null

static func load_data() -> void:
	if not all.is_empty(): return
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/boons.json"))
	assert(rows is Array, "Bad JSON: data/boons.json")
	for d: Dictionary in rows: all.append(d); by_id[String(d.id)] = d

func _ready() -> void:
	GameState.kills_milestone.connect(func(_k: int) -> void: _hush())
	_listen.call_deferred()
	# Measuring: --boons=none turns them off, --boons=all or a list of ids takes them at the start.
	var want := Game.arg("boons", "")
	# Tests of other systems count coins and shots: no surprises there. test_boons sets always.
	if want == "none" or (Game.flag("test") and want == "" and not always): next = MILES.size()
	elif want != "":
		for d in all:
			if want == "all" or String(d.id) in want.split(","): taken.append(String(d.id)); times.append(0.0)
		_spread.call_deferred()
		_sum()
func _listen() -> void:
	if Game.siren: Game.siren.level_changed.connect(func(_l: int) -> void: _hush()); Game.siren.unlocked_changed.connect(func(_n: int) -> void: _hush())
	if Game.bosses: Game.bosses.miniboss_started.connect(func(_b: BigEnemy) -> void: _hush())
	if Game.dawn: Game.dawn.lit_up.connect(_hush)
	if Game.build: Game.build.removed.connect(func(_b: Building, _d: bool) -> void: _cache = {}); Game.build.built.connect(func(_b: Building) -> void: _cache = {})
func _hush() -> void: _quiet = QUIET

static func _forget() -> void:
	_mul.clear(); _add.clear(); shocking = false; thorny = false; _cache = {}

# ---------------------------------------------------------------- readings

static func mult(key: StringName) -> float: return _mul.get(key, 1.0)
static func plus(key: StringName) -> float: return _add.get(key, 0.0)

## More zombies per bullet for a gun.
static func pierce(w: WeaponData) -> int: return int(plus(&"pistol_pierce")) if w.cat == "sidearm" else 0
static func pellets(w: WeaponData) -> int: return int(plus(&"pellets")) if w.cat == "shotgun" else 0
## The gun's own ricochet with the boon's on top.
static func bounce(w: WeaponData) -> Dictionary:
	var own: Dictionary = w.fx.get("ricochet", {}); var n := int(plus(&"bounce"))
	if n == 0 or w.mode == "rail": return own
	if own.is_empty(): return {"n": n, "range": 8.0, "frac": 0.6}
	var more := own.duplicate(); more.n = int(own.n) + n
	return more
## What bullets leave behind. e is the effect of one trigger pull, see HordeManager._hit_effect.
static func shot_effect(e: Dictionary, w: WeaponData) -> void:
	if plus(&"hot_lead") > 0.0 and not e.has("burn"): e.burn = [w.volley() * 0.4, plus(&"hot_lead")]
	if plus(&"cold_lead") > 0.0 and not e.has("slow"): e.slow = [plus(&"cold_lead"), 2.0]
## Room the host leaves a client on top of what its guns can do, see HordeManager._hit_limits.
static func room() -> float:
	return Talents.room() * mult(&"gun_rate") * mult(&"gun_damage") * mult(&"head") * (1.0 + 0.5 * (plus(&"pistol_pierce") + plus(&"bounce")) + 0.15 * plus(&"pellets"))

## Burning and slowed at the same time.
static func shock(h: HordeManager, id: int) -> float: return mult(&"shock") if h.burn_t[id] > 0.0 and h.slow_t[id] > 0.0 else 1.0
static func tier_speed(t: int) -> float: return mult(&"runner_speed") if t == 1 else 1.0
## What this zombie had when it was born.
static func full(h: HordeManager, i: int) -> float: return DB.tiers[h.tier[i]].hp * h._hp_mult * GameState.grit() * h.loud_hp() * (h._map_hp if h.tier[i] > 0 else 1.0) * mult(&"zombie_hp") * HordeManager.GRADE_HP[h.grade(i)]
## Coins for one kill. HAZARD is every death nobody aimed: traps, fire and pops.
static func pay(src: int) -> float: return mult(&"coins") * (mult(&"trap_coins") if src == HordeManager.Src.HAZARD else 1.0)
## A price with this many coins off. Rare parts stay.
static func cheaper(cost: Dictionary, key: StringName) -> Dictionary:
	var k := mult(key)
	if k == 1.0 or not cost.has("usd"): return cost
	var out := cost.duplicate(); out.usd = int(snappedf(float(cost.usd) * k, 5.0 if cost.usd < 10000 else 100.0))
	return out
static func cashback(cost: Dictionary) -> void:
	if plus(&"cashback") > 0.0: Economy.earn("usd", float(cost.get("usd", 0)) * plus(&"cashback"))
static func wall_hp(d: BuildingData) -> float: return mult(&"wall_hp") if BuildSystem.is_wall(d) else 1.0

## Stats of a turret, right after they were read from the data.
static func tune(r: TurretRig) -> void:
	r.reach *= mult(&"turret_reach")
	if r.fx == TurretRig.Fx.SHELL: r.aoe *= mult(&"shell_size")
	elif r.fx == TurretRig.Fx.ARC: r.jumps += int(plus(&"arc_jumps"))
## Fire rate of a turret standing here, asked twice a second.
static func turret_rate(eye: Vector3) -> float:
	var k := mult(&"turret_rate"); var near := plus(&"near_rate"); var last := plus(&"last_stand")
	if near > 0.0:
		for p: Node3D in Game.players.values():
			if is_instance_valid(p) and Vector2(p.global_position.x - eye.x, p.global_position.z - eye.z).length() < 20.0: k *= 1.0 + near; break
	if last > 0.0 and Game.build and Game.build.town_hall and Game.build.town_hall.ratio() < 0.5: k *= 1.0 + last
	return k

static var _cache := {}
## Called for every zombie that is chewing on something. Each is pricked twice a second, so it flinches instead of flickering.
static func prick(h: HordeManager, i: int, uid: int) -> void:
	if (h._frame / 2 + i) % 15 != 0: return
	if not _cache.has(uid):
		var b: Building = Game.build.buildings.get(uid) if Game.build else null
		_cache[uid] = b != null and BuildSystem.is_wall(b.data)
	if _cache[uid]: h.damage(i, full(h, i) * plus(&"thorns") * 0.5 / h.fury, HordeManager.NO_FX, HordeManager.Src.HAZARD, 0, 1.0)

# ---------------------------------------------------------------- the deal

static func at(n: int) -> int: return GameState.mile(MILES[n])
static func reroll_price(n: int) -> int: return int(snappedf(maxf(50.0, REROLL[clampi(n, 0, REROLL.size() - 1)] * minf(2.0, GameState.goal / float(GameState.GOAL))), 10.0))

## All cards of a run: [[three ids per milestone], [the rest, for new cards]]. No boon is dealt twice.
static func deal(run_seed: int) -> Array:
	load_data()
	var rng := RandomNumberGenerator.new(); rng.seed = hash([run_seed, "boons"])
	var pool: Array[Dictionary] = all.duplicate(); var hands := []
	for n in MILES.size():
		var hand: Array[String] = []; var cats := {}
		while hand.size() < CARDS:
			var d := _draw(pool, rng, n, cats)
			hand.append(String(d.id)); cats[d.cat] = true; pool.erase(d)
		hands.append(hand)
	var rest: Array[String] = []
	while not pool.is_empty():
		var d: Dictionary = pool.pop_at(rng.randi() % pool.size()); rest.append(String(d.id))
	return [hands, rest]

## One card, the rare ones more likely later on. Three cards of a hand are about three different things.
static func _draw(pool: Array[Dictionary], rng: RandomNumberGenerator, n: int, cats: Dictionary) -> Dictionary:
	var f := n / float(MILES.size() - 1)
	for strict: bool in [true, false]:
		var sum := 0.0; var w: Array[float] = []
		for d in pool:
			var k: float = lerpf(WEIGHT[d.rarity][0], WEIGHT[d.rarity][1], f)
			if int(d.get("from", 0)) > n or (strict and cats.has(d.cat)): k = 0.0
			w.append(k); sum += k
		if sum <= 0.0: continue
		var x := rng.randf() * sum
		for i in pool.size():
			x -= w[i]
			if x < 0.0 and w[i] > 0.0: return pool[i]
	return pool[-1]

func _cards(n: int) -> Array[String]:
	if _dealt_for != GameState.run_seed:
		var d := deal(GameState.dice()); _deal = d[0]; _spare = d[1]; _dealt_for = GameState.run_seed
	return _deal[n]
## Three others: from the spares and from what earlier hands left lying.
func _others(n: int) -> Array[String]:
	var now := _cards(n); var pool: Array[String] = []; var out: Array[String] = []
	for id in _spare:
		if not id in taken and not id in now and int(by_id[id].get("from", 0)) <= n: pool.append(id)
	for k in n:
		for id: String in _deal[k]: if not id in taken and not id in pool: pool.append(id)
	var rng := RandomNumberGenerator.new(); rng.seed = hash([GameState.dice(), "again", n])
	while out.size() < CARDS and not pool.is_empty(): out.append(pool.pop_at(rng.randi() % pool.size()))
	return out

## The people who vote.
func voters() -> Array[int]:
	var out: Array[int] = []
	if Net.online:
		for p: int in Net.roster: if Net.roster[p].in_run: out.append(p)
	if out.is_empty(): out.append(Net.my_id())
	return out

func _busy() -> bool: return _quiet > 0.0 or (Game.bosses != null and not Game.bosses._calls.is_empty())

func _physics_process(dt: float) -> void:
	if not GameState.active() or RunSave.loading: return
	_quiet -= dt; _still += dt
	if not offer.is_empty(): offer_t += dt
	if not Net.is_host(): return
	_work(dt)
	if not offer.is_empty(): _settle()
	elif next < MILES.size() and GameState.phase == GameState.Phase.PLAYING and GameState.kills >= at(next) and not _busy():
		Net.broadcast(&"boons", &"ev_offer", [next, _cards(next), false])

## Time to close the vote?
func _settle() -> void:
	if Net.move.gathering(): return
	var who := voters(); var cast := {}
	for p in who: if votes.has(p): cast[p] = votes[p]
	if not cast.is_empty() and (cast.size() >= who.size() or offer_t >= VOTE): _take(majority(cast), "vote" if who.size() > 1 else "hand"); return
	var idle := minf(offer_t, _still)
	if who.size() > 1 and Game.auto: idle = minf(idle, Game.auto.crew_idle())
	if idle >= AFK: _take(_safest(), "self")

## Most votes win. A tie goes to the card that was dealt first.
static func majority(v: Dictionary) -> int:
	var n: Array[int] = [0, 0, 0]
	for p: int in v: n[clampi(int(v[p]), 0, 2)] += 1
	return n.find(n.max())
## What the cards pick by themselves: the rarest one that is no gamble.
func _safest() -> int:
	var best := 0; var top := -1
	for k in offer.size():
		var d: Dictionary = by_id[offer[k]]; var v: int = -1 if d.cat == TRADE else ["common", "rare", "epic"].find(d.rarity)
		if v > top: top = v; best = k
	return best
func _take(k: int, how: String) -> void: Net.broadcast(&"boons", &"ev_taken", [offer[clampi(k, 0, offer.size() - 1)], offer_n, how])

# ---------------------------------------------------------------- commands (host)

## n says which hand is meant: a late click must not pick from the next one.
func cmd_pick(n: int, k: int) -> void:
	if not Net.is_host() or offer.is_empty() or n != offer_n or k < 0 or k >= offer.size() or not GameState.active(): return
	var who := Net.cmd_sender
	if not who in voters() or votes.get(who, -1) == k: return
	var v := votes.duplicate(); v[who] = k
	Net.broadcast(&"boons", &"ev_votes", [v]); _settle()

func cmd_reroll(n: int) -> void:
	if not Net.is_host() or offer.is_empty() or n != offer_n or not GameState.active(): return
	if rerolled: _deny("New cards only once per pick"); return
	var price := {"usd": reroll_price(n)}
	if not Economy.spend(price): _deny("New cards cost %s" % Economy.cost_text(price)); return
	Net.broadcast(&"boons", &"ev_offer", [n, _others(n), true])
func _deny(why: String) -> void: Net.send_to(Net.cmd_sender, &"boons", &"ev_denied", [why])

# ---------------------------------------------------------------- events (everyone)

func ev_offer(n: int, cards: Array, again: bool) -> void:
	offer.assign(cards); offer_n = n; next = n + 1; offer_t = 0.0; _still = 0.0; rerolled = again; votes.clear()
	Audio.play(&"act_rise" if not again else &"ui_slider", -6.0)
	offered.emit()
func ev_votes(v: Dictionary) -> void: votes.assign(v); voted.emit()
func ev_denied(why: String) -> void:
	Audio.ui(&"ui_deny")
	if Game.hud: Game.hud.toast(why, Color("#e8423a"))
func ev_taken(id: String, _n: int, how: String) -> void:
	offer.clear(); votes.clear(); rerolled = false
	if not by_id.has(id) or id in taken: return
	taken.append(id); times.append(GameState.run_time)
	var walls := mult(&"wall_hp")
	_sum(); _spread(mult(&"wall_hp") / walls)
	Audio.play(&"unlock", -2.0)
	if Game.hud: Game.hud.toast("%s: %s" % [by_id[id].name, by_id[id].text] if how != "self" else "Picked for you: %s" % by_id[id].name, UI.GOLD)
	taken_changed.emit(id)
## Pictures of pops on every machine.
func ev_pops(kinds: PackedInt32Array, pts: PackedVector3Array, r: PackedFloat32Array) -> void:
	if Game.fx == null: return
	for k in pts.size():
		if kinds[k] == POP: Game.fx.explosion(pts[k], r[k], &"fire", 0.15)
		elif kinds[k] == GOO: Game.fx.explosion(pts[k], r[k], &"acid", 0.15)
	Audio.play_at(&"explosion_small", pts[0], -8.0, randf_range(1.1, 1.4))

# ---------------------------------------------------------------- what is taken

func _sum() -> void:
	_mul.clear(); _add.clear()
	var own := SeedTwist.factors()
	for k: StringName in own: _mul[k] = own[k]
	var grown := Talents.effects("mul"); var more := Talents.effects("add")
	for k: StringName in grown: _mul[k] = mult(k) * float(grown[k])
	for k: StringName in more: _add[k] = plus(k) + float(more[k])
	for id in taken:
		var d: Dictionary = by_id.get(id, {})
		for k: String in d.get("mul", {}): _mul[StringName(k)] = mult(k) * float(d.mul[k])
		for k: String in d.get("add", {}): _add[StringName(k)] = plus(k) + float(d.add[k])
	shocking = _mul.has(&"shock"); thorny = _add.has(&"thorns"); _cache = {}
	_deadly = ["shambler_pop", "bloater_pop", "gun_pop", "wildfire", "cold_shoulder", "jackpot"].any(func(k: String) -> bool: return _add.has(StringName(k)))

## Systems that keep a copy of their numbers read them again. walls: how much their health has just changed.
func _spread(walls := 1.0) -> void:
	if Game.turrets:
		for r in Game.turrets._rigs: if not r.gone: r.load_stats()
	if Game.units:
		for q in Game.units._squads: q.level = 0
		Game.units._dirty = true
	if walls != 1.0 and Game.build:
		for b: Building in Game.build.buildings.values(): if BuildSystem.is_wall(b.data): b.hp *= walls
	var p := Game.player
	if p and p.is_node_ready(): var f := p.hp / p.max_hp; p.max_hp = p._max_hp(); p.hp = p.max_hp * f

# ---------------------------------------------------------------- boons that do things of their own (host)

enum { POP, GOO, FIRE, CHILL }
var _deadly := false

## A zombie has just died. Up to 1,500 times a second.
func on_kill(h: HordeManager, i: int, src: int) -> void:
	if not _deadly or src == HordeManager.Src.CHEAT: return
	var t := h.tier[i]; var p := Vector3(h.px[i], h.py[i], h.pz[i]); var peer := h.last_hit[i]
	if t == 0 and _add.has(&"shambler_pop"): _queue(POP, p, 2.5, full(h, i) * plus(&"shambler_pop"), peer)
	if t == 2 and _add.has(&"bloater_pop"): _queue(GOO, p, 4.5, plus(&"bloater_pop"), peer)
	if src == HordeManager.Src.PLAYER and _add.has(&"gun_pop"):
		_shot += 1
		if _shot % int(plus(&"gun_pop")) == 0: _queue(POP, p, 3.5, full(h, i) * 0.8, peer)
	if h.burn_t[i] > 0.0 and _add.has(&"wildfire"): _queue(FIRE, p, 3.0, h.burn_v[i], peer)
	if h.slow_t[i] > 0.0 and _add.has(&"cold_shoulder"): _queue(CHILL, p, 3.0, h.slow_v[i], peer)
	if _add.has(&"jackpot"):
		_jack += 1
		if _jack >= 100:
			_jack = 0
			if Game.loot: Game.loot.drop(p, "usd", int(DB.tiers[t].usd * plus(&"jackpot") * pay(src) * (Game.siren.usd_mult() if Game.siren else 1.0)))

func _queue(kind: int, p: Vector3, r: float, amount: float, peer: int) -> void:
	if _pops.size() < BACKLOG: _pops.append([kind, p, r, amount, peer])

func _work(dt: float) -> void:
	var h := Game.horde
	if h == null: return
	if not _pops.is_empty(): _go_off(h)
	_wall_t += dt; _near_t += dt
	if _wall_t >= 1.0:
		_wall_t = 0.0
		if plus(&"wall_heal") > 0.0 and Game.build:
			for kind: String in ["wall", "gate"]:
				for b in Game.build.of_kind(kind):
					if b.hp < b.max_hp() and Game.build.clock - b.last_hurt > 3.0: b.hp = minf(b.max_hp(), b.hp + b.max_hp() * plus(&"wall_heal")); Game.build._dirty[b.uid] = true
		if Game.build and Talents.has("night_shift") and Game.bosses and Game.bosses.active.is_empty() and Game.bosses.colossus == null:
			for b: Building in Game.build.buildings.values():
				if not b.dead and b.data.kind != "core" and b.hp < b.max_hp() and Game.build.clock - b.last_hurt > 5.0: b.hp = minf(b.max_hp(), b.hp + b.max_hp() * Talents.NIGHT_HEAL); Game.build._dirty[b.uid] = true
	if _near_t >= 0.25:
		_near_t = 0.0
		if plus(&"porcupine") > 0.0 and not h.relaxed:
			for peer: int in Game.players:
				var p: Node3D = Game.players[peer]
				if not is_instance_valid(p) or p.get(&"downed") or p.get(&"away"): continue
				for i in h.in_radius(p.global_position, 2.5, 30): h.damage(i, full(h, i) * plus(&"porcupine") * 0.25 / h.fury, HordeManager.NO_FX, HordeManager.Src.HAZARD, peer, 1.0)

func _go_off(h: HordeManager) -> void:
	var kinds := PackedInt32Array(); var pts := PackedVector3Array(); var rs := PackedFloat32Array()
	var now := _pops.slice(0, BUDGET); _pops = _pops.slice(BUDGET)
	for o: Array in now:
		match int(o[0]):
			POP, GOO:
				# The sun makes everybody's weapons stronger, but a pop is what the card says.
				h.damage_area(o[1], o[2], o[3] / h.fury, HordeManager.Src.HAZARD, o[4], 0.0, 1.0, 3.0)
				if pts.size() < STILL_POPS: kinds.append(o[0]); pts.append(o[1]); rs.append(o[2])
			FIRE: for i in h.in_radius(o[1], o[2], int(plus(&"wildfire"))): h.burn(i, o[3], 2.5)
			CHILL: for i in h.in_radius(o[1], o[2], int(plus(&"cold_shoulder"))): h.slow(i, o[3], 2.0)
	if not pts.is_empty(): Net.broadcast(&"boons", &"ev_pops", [kinds, pts, rs])

## Any key, button, stick or real look around means somebody is there.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.relative.length() < 2.0: return
	if e is InputEventJoypadMotion and absf(e.axis_value) < 0.35: return
	_still = 0.0

# ---------------------------------------------------------------- joining and saving

func net_state() -> Dictionary: return {"taken": taken.duplicate(), "times": times.duplicate(), "offer": offer.duplicate(), "n": offer_n, "t": offer_t, "again": rerolled, "votes": votes.duplicate(), "next": next}
func net_apply(s: Dictionary) -> void:
	taken.assign(s.taken); times.assign(s.times); offer.assign(s.offer); offer_n = s.n; offer_t = s.t; rerolled = s.again; votes.assign(s.votes); next = s.next
	_sum(); _spread()
	if not offer.is_empty(): offered.emit()
func save_state() -> Dictionary: return RunSave.pick(self, ["_quiet", "_still", "_shot", "_jack"])
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)
