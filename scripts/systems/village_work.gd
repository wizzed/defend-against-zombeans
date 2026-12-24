class_name VillageWork extends RefCounted
## What the six jobs are really doing: measured by the host every two seconds, sent to everyone, put into words here.
## Owned by Automation. The jobs panel, the Watch strip, the Treasury card and the summary read it, nothing else.
const EVERY := 2.0
## Rates look back this far.
const BACK := 60.0
## A job that covers less of the village than this is shown amber.
const HALF := 0.5

## The last measurement, plain values. Empty until the first one.
##   coins, loads: per minute    full: share of the dropped coins banked at full value, -1 for none lately
##   mend, mend_max: health per second    mend_in, crew_in, up_in: share of the village in reach
##   wait, bill: buildings waiting to be rebuilt and their price    top, all: buildings at their top level, and of how many
##   next, price: name and coins of the next upgrade    sun: coins of the next engine level, 0 without a standing order
##   keeper: SirenKeeper.status()    kps: [engine, turrets, soldiers, players], kills a second    paid: Treasury.last_minute()
##   crew_idle: seconds nobody touched anything
var now := {}
## Since the run began: coins, late (coins lost to age), mended, rebuilt, upgraded, turns (of the dial by the Keeper), loads.
var sum := {"coins": 0.0, "late": 0.0, "mended": 0.0, "rebuilt": 0, "upgraded": 0, "turns": 0, "loads": 0}
var _t := 0.0
## [time, coins, late, mended, loads, kills by source] every EVERY seconds.
var _hist: Array = []
var _was := [0.0, 0]

## A drop nobody fetched was banked for half: this much is gone.
func lost(usd: float) -> void: sum.late += usd
func count(what: String) -> void: sum[what] += 1

## True when there is something new to send.
func tick(dt: float, auto: Automation) -> bool:
	_t -= dt
	if _t > 0.0: return false
	_t = EVERY; _measure(auto)
	return true

func _measure(auto: Automation) -> void:
	var b := Game.build; var fleet: DroneFleet = Game.units.fleet if Game.units else null
	if fleet:
		# The fleet counts from zero again after loading.
		sum.mended += maxf(0.0, fleet.healed - _was[0]); sum.loads += maxi(0, fleet.delivered - _was[1]); _was = [fleet.healed, fleet.delivered]
	sum.coins = float(Economy.total_earned.usd)
	_hist.append([GameState.run_time, sum.coins, sum.late, sum.mended, sum.loads, Array(Game.horde.kills_by) if Game.horde else [0, 0, 0, 0, 0, 0]])
	while _hist.size() > int(BACK / EVERY) + 1: _hist.remove_at(0)
	var a: Array = _hist[0]; var z: Array = _hist[-1]; var span := maxf(0.1, z[0] - a[0]); var c: Array = _hist[maxi(0, _hist.size() - 6)]; var short := maxf(0.1, z[0] - c[0])
	var got: float = z[1] - a[1]; var gone: float = z[2] - a[2]; var kills := func(k: int) -> float: return snappedf(maxf(0.0, z[5][k] - c[5][k]) / short, 0.1)
	var out := {"coins": got / span * 60.0, "loads": (z[4] - a[4]) / span * 60.0, "full": clampf((got - gone) / (got + gone), 0.0, 1.0) if got + gone > 100.0 else -1.0, "mend": (z[3] - c[3]) / short,
		"kps": [kills.call(HordeManager.Src.BLAST), kills.call(HordeManager.Src.TURRET) + kills.call(HordeManager.Src.HAZARD), kills.call(HordeManager.Src.UNIT), kills.call(HordeManager.Src.PLAYER)],
		"wait": auto.crew.waiting, "bill": auto.crew.bill, "keeper": auto.keeper.status(), "paid": auto.treasury.last_minute(), "crew_idle": minf(auto.crew_idle(), 9999.0)}
	var bays := b.working("repair"); var good := bays.filter(func(x: Building) -> bool: return x.level >= 2); var ups := b.working("upgrader"); var all := auto.running()
	var most := 0.0; var n := 0; var by := [0, 0, 0]; var top := 0; var can := 0; var next: Building = null; var score := INF
	for x: Building in bays: most += float(x.data.lv("heal", x.level, 60.0))
	for x: Building in b.buildings.values():
		if x.data.preplaced or x.dead: continue
		n += 1
		by[0] += int(_near(x, bays, 42.0)); by[1] += int(all or _near(x, good, 42.0)); var mine := all or _near(x, ups, 45.0); by[2] += int(mine)
		if x.data.kind == "dawn" or x.data.max_level() < 2: continue
		can += 1
		if x.level >= x.data.max_level(): top += 1
		elif mine:
			var s := auto.treasury.rank(x, float(x.data.upgrade_cost(x.level).get("usd", 0)))
			if s < score: score = s; next = x
	out.mend_max = most; out.mend_in = by[0] / maxf(1.0, n); out.crew_in = by[1] / maxf(1.0, n); out.up_in = by[2] / maxf(1.0, n); out.top = top; out.all = can
	out.next = next.data.name if next else ""; out.price = int(next.data.upgrade_cost(next.level).get("usd", 0)) if next else 0
	var d := Game.dawn
	out.sun = int(d.b.data.upgrade_cost(d.b.level).get("usd", 0)) if d and d.lit and is_instance_valid(d.b) and auto.treasury.feed else 0
	now = out

static func _near(x: Building, list: Array, r: float) -> bool:
	for o: Building in list: if BuildPassives._flat(o.position, x.position) <= float(o.data.p("radius", r)): return true
	return false

# ---------------------------------------------------------------- in words

static func _pct(v: float) -> String: return "%d%%" % roundi(v * 100.0)

## True for a job that stands and does less than half of what it should.
func thin(id: StringName) -> bool:
	if now.is_empty(): return false
	match id:
		&"collect": return now.full >= 0.0 and now.full < HALF
		&"repair": return now.mend_in < HALF or not Treasury.may(&"repair")
		&"rebuild": return now.crew_in < HALF or not Treasury.may(&"rebuild")
		&"upgrade": return now.up_in < HALF or not Treasury.may(&"upgrade")
		&"siren": return now.keeper[0] in [SirenKeeper.CUT, SirenKeeper.HUSH, SirenKeeper.OFF]
		&"strike": return Game.dawn != null and Game.dawn.dim
	return false

## What a running job does right now, one short line.
func line(id: StringName) -> String:
	if now.is_empty(): return ""
	match id:
		&"collect": return "Nothing to fetch" if now.full < 0.0 else "%s left lying, that banks at half" % _pct(1.0 - now.full) if now.full < HALF else "%s of coins in full, $%s/min" % [_pct(now.full), Economy.short(now.coins)]
		&"repair":
			if not Treasury.may(&"repair"): return "You stopped it at the Town Hall"
			return "Reaches only %s of the base" % _pct(now.mend_in) if now.mend_in < HALF else "%d of %d health/s, reaches %s" % [roundi(minf(now.mend, now.mend_max)), roundi(now.mend_max), _pct(now.mend_in)]
		&"rebuild":
			if not Treasury.may(&"rebuild"): return "You stopped it at the Town Hall"
			if now.wait > 0: return "%d waiting, $%s" % [now.wait, Economy.short(now.bill)]
			return "Reaches only %s of the base" % _pct(now.crew_in) if now.crew_in < HALF else "All standing"
		&"upgrade":
			if not Treasury.may(&"upgrade"): return "You stopped it at the Town Hall"
			if now.up_in < HALF: return "Reaches only %s of the base" % _pct(now.up_in)
			if now.next == "": return "All %d at the top%s" % [now.all, ", sun next: $%s" % Economy.short(now.sun) if now.sun > 0 else ""]
			return "%d of %d done, next $%s" % [now.top, now.all, Economy.short(now.price)]
		&"siren": return SirenKeeper.line(now.keeper)
		&"strike":
			var d := Game.dawn
			if d == null or not d.lit: return ""
			return "Relighting" if d.dim else "Burning them" if d.sweeping else "Sweep ready" if d.charge >= 1.0 else "Next sweep in %d s" % ceili((1.0 - d.charge) * DawnEngine.CHARGE_TIME)
	return ""

## The same for the whole run, for the summary: "" when the job never did anything.
func whole(id: StringName) -> String:
	match id:
		&"collect":
			var all: float = sum.coins + sum.late
			return "%s of coins banked" % _pct(1.0 - 2.0 * sum.late / all) if all > 0.0 and sum.loads > 0 else ""
		&"repair": return "%s health mended" % UI.commas(int(sum.mended)) if sum.mended >= 1.0 else ""
		&"rebuild": return "%d buildings put back" % sum.rebuilt if sum.rebuilt > 0 else ""
		&"upgrade": return "%d upgrades bought" % sum.upgraded if sum.upgraded > 0 else ""
		&"siren": return "%d dial turns by the Keeper" % sum.turns if sum.turns > 0 else "Held the dial, no trouble" if not Game.build.working("keeper").is_empty() else ""
		&"strike": return "%d sweeps of the Dawn Engine" % Game.dawn.sweeps if Game.dawn and Game.dawn.sweeps > 0 else ""
	return ""

const SAVED: Array[String] = ["sum"]
