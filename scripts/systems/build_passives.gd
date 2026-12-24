class_name BuildPassives extends Node
## Everything buildings do just by standing there: bonuses, healing, interest, shields, auto-upgrades.
## Lists are rebuilt when the layout changes, so lookups stay cheap at horde speed.
const INTEREST_EVERY := 10.0
## Most coins at one payment, by Town Hall level: a full bank earns something at every size, and never replaces the horde.
const INTEREST_CAP: Array[float] = [0.0, 1500.0, 6000.0, 25000.0]
## Kills a second that earn the full rate.
const INTEREST_KPS := 4.0
const SHIELD_REST := 5.0
## A broken dome waits until it holds this share again, so it does not flicker at zero.
const SHIELD_REBOOT := 0.3
const MAX_AMPS := 3
## Refineries turn coins above their reserve into the material the village is short of.
const SMELT_EVERY := 2.0
const SMELT_PRICE := {"scr": 45, "cor": 240}
const SMELT_STOCK := {"scr": 150, "cor": 60}

var sys: BuildSystem
var _t_magnet := 0.0; var _t_medic := 0.0; var _t_up := 0.0; var _t_interest := 0.0; var _t_shield := 0.0; var _t_smelt := 0.0
var _kills := 0  ## At the last payment of interest.
var _amp := {"vol": 0.0, "usd": 0.0}
var _lures: Array[Dictionary] = []

func added(b: Building) -> void:
	if b.data.kind == "shield": b.shield_hp = shield_max(b)
func gone(_b: Building) -> void: pass
func leveled(b: Building) -> void:
	if b.data.kind == "shield": b.shield_hp = shield_max(b); b.shield_down = false

func refresh() -> void:
	var domes := sys.working("shield"); var clocks := sys.working("overclock")
	for b: Building in sys.buildings.values():
		b.rate_bonus = 0.0; b.shields.clear()
		for o in clocks:
			if _flat(o.position, b.position) <= float(o.data.p("radius")): b.rate_bonus = maxf(b.rate_bonus, float(o.data.lv("boost", o.level)))
		if Game.dawn and b.data.kind == "turret": b.rate_bonus += Game.dawn.works.overtime_at(b.position)
		if Game.objectives and b.data.raw.has("turret"): b.rate_bonus += Game.objectives.rate_at(b.position)
		for s in domes:
			if _flat(s.position, b.position) <= float(s.data.p("radius")): b.shields.append(s)
	var n := 0; _amp = {"vol": 0.0, "usd": 0.0}
	for a in sys.working("amplifier"):
		if n >= MAX_AMPS: break
		if sys._near_siren(a.position, float(a.data.p("radius"))):
			n += 1; _amp.vol += float(a.data.p("vol")); _amp.usd += float(a.data.p("usd_bonus"))
	_lures.clear()
	for l in sys.working("lure"): _lures.append({"uid": l.uid, "pos": l.position, "density": float(l.data.lv("density", l.level))})

static func _flat(a: Vector3, b: Vector3) -> float: return sqrt((a.x - b.x) * (a.x - b.x) + (a.z - b.z) * (a.z - b.z))

func amp_bonus() -> Dictionary: return _amp
func lures() -> Array[Dictionary]: return _lures

## Overclock Beacons do not stack: the best one in range counts.
func rate_bonus(pos: Vector3) -> float:
	var best := 0.0
	for o in sys.working("overclock"):
		if _flat(o.position, pos) <= float(o.data.p("radius")): best = maxf(best, float(o.data.lv("boost", o.level)))
	return best

## Sum of the strongest refineries in range, at most max_stack of them.
func mat_bonus(pos: Vector3) -> float:
	var list := sys.working("refinery")
	if list.is_empty(): return 0.0
	var got: Array[float] = []; var most := 3
	for r in list:
		if _flat(r.position, pos) <= float(r.data.p("radius")): got.append(float(r.data.lv("mat_bonus", r.level))); most = int(r.data.p("max_stack", 3))
	if got.size() > most: got.sort(); got = got.slice(got.size() - most)
	var sum := 0.0
	for g in got: sum += g
	return sum

## Extra coins for deaths inside a Mega Meat-Grinder.
func usd_bonus(pos: Vector3) -> float:
	for h in sys.of_kind("hazard"):
		if h.data.raw.has("usd_bonus") and h.edge_distance(pos) <= 1.0: return float(h.data.p("usd_bonus"))
	for l in sys.working("lure"):
		if _flat(l.position, pos) <= float(l.data.lv("bounty_radii", l.level, l.data.p("bounty_radius", 0.0))): return float(l.data.lv("bounty", l.level))
	return 0.0

# ---------------------------------------------------------------- shields

static func shield_max(b: Building) -> float: return float(b.data.lv("shield", b.level))

## Eats what it can and returns the damage that gets through.
func absorb(b: Building, amount: float) -> float:
	for s in b.shields:
		if s.dead or s.shield_down: continue
		s.last_hurt = sys.clock
		var ate := minf(amount, s.shield_hp)
		s.shield_hp -= ate; amount -= ate; s.set_meta(&"soaked", float(s.get_meta(&"soaked", 0.0)) + ate)
		sys.visuals.dome_hit(s, b.center())
		if s.shield_hp <= 0.0:
			s.shield_down = true
			Net.broadcast(&"build", &"ev_shield", [s.uid, 0.0, true])
			if Game.fx: Game.fx.shockwave(s.position, float(s.data.p("radius")), Color(0.4, 0.8, 1.0), 0.8)
		if amount <= 0.0: return 0.0
	return amount

func sync_shield(b: Building, value: float, down: bool) -> void:
	if sys._quiet: b.shield_hp = value; b.shield_down = down; return
	if value < b.shield_hp - 1.0 and not Net.is_host(): sys.visuals.dome_hit(b, b.position + Vector3(randf_range(-8, 8), 2, randf_range(-8, 8)))
	if down and not b.shield_down: Audio.play_at(&"shield_down", b.position)
	elif not down and b.shield_down: Audio.play_at(&"shield_up", b.position)
	b.shield_hp = value; b.shield_down = down

func _tick_shields(dt: float) -> void:
	for s in sys.working("shield"):
		var top := shield_max(s)
		if s.shield_hp >= top or sys.clock - s.last_hurt < SHIELD_REST: continue
		s.shield_hp = minf(top, s.shield_hp + float(s.data.p("recharge", 400.0)) * dt)
		if s.shield_down and s.shield_hp >= top * SHIELD_REBOOT: Net.broadcast(&"build", &"ev_shield", [s.uid, s.shield_hp, false])

# ---------------------------------------------------------------- clockwork

func _physics_process(dt: float) -> void:
	_t_magnet += dt; _t_medic += dt; _t_up += dt; _t_interest += dt; _t_shield += dt
	if _t_medic >= 0.5: _medics(_t_medic); _t_medic = 0.0
	if not Net.is_host(): return
	_tick_shields(dt)
	if _t_shield >= 0.25:
		_t_shield = 0.0
		if Net.is_online():
			for s in sys.working("shield"):
				if absf(s.shield_hp - s.get_meta(&"sent", -1.0)) > 1.0:
					s.set_meta(&"sent", s.shield_hp)
					Net.broadcast_others(&"build", &"ev_shield", [s.uid, s.shield_hp, s.shield_down])
	if _t_magnet >= 0.25:
		_t_magnet = 0.0
		if Game.loot:
			for m in sys.working("magnet"): Game.loot.vacuum(m.top(), float(m.data.lv("radii", m.level, m.data.p("radius"))))
	if _t_up >= 2.0: _t_up = 0.0; _upgraders()
	_t_smelt += dt
	if _t_smelt >= SMELT_EVERY: _t_smelt = 0.0; _smelt()
	if _t_interest >= INTEREST_EVERY: _t_interest = 0.0; _interest()

## Players heal on their own machine, because each machine owns its player's health.
func _medics(dt: float) -> void:
	var tents := sys.working("medic")
	if tents.is_empty(): return
	var p := Game.player; var healed := false
	for m in tents:
		var r := float(m.data.p("radius"))
		if p and p.is_inside_tree() and not healed and not p.downed and p.hp < p.max_hp and _flat(m.position, p.global_position) <= r:
			p.heal(float(m.data.p("heal_player")) * dt); healed = true
		if Game.units and Game.units.has_method(&"heal_area"): Game.units.call(&"heal_area", m.position, r, float(m.data.p("heal_unit")) * dt)

## One upgrade per relay every two seconds: worst level first, then cheapest.
func _upgraders() -> void:
	if not Treasury.may(&"upgrade"): return
	for u in sys.working("upgrader"):
		var did := false
		# A rich village gets a faster crew.
		for k in clampi(int(Economy.bank.usd) / 40000, 1, 4): did = _upgrade_one(u) or did
		if not did and Game.dawn and not sys.in_radius(u.position, float(u.data.p("radius", 30.0))).any(func(b: Building) -> bool: return not b.data.preplaced and b.data.kind != "dawn" and b.level < b.data.max_level()): Game.dawn.works.overtime(u)

func _upgrade_one(u: Building) -> bool:
	# What the horde tore down comes first, in every resource.
	var owed: Dictionary = Game.auto.held() if Game.auto else {}; var bank := Treasury.of()
	if Game.auto and Game.auto.rebuilding(): return false
	var spare := int(Economy.bank.usd) - int(u.data.p("reserve", 1500)) - int(owed.get("usd", 0))
	if spare <= 0: return false
	# The standing order of the players: the burning engine grows on from a bank that hardly notices.
	var sun: Dictionary = bank.feeding(owed) if bank else {}
	if not sun.is_empty() and Treasury.pay(&"upgrade", sun):
		bank.fed(); Game.auto.work.count("upgraded"); Net.broadcast(&"build", &"ev_upgraded", [Game.dawn.b.uid, Game.dawn.b.level + 1, u.owner_peer])
		if Game.fx: Game.fx.beam(u.top(), Game.dawn.b.center(), Color("#ffc93c"), 0.4, 0.8)
		return true
	var best: Building = null; var score := INF; var price := {}
	# A village that runs itself is looked after everywhere, others within reach of a relay.
	var reach: Array[Building] = []
	if Game.auto and Game.auto.running(): reach.assign(sys.buildings.values())
	else: reach.assign(sys.in_radius(u.position, float(u.data.p("radius", 30.0))))
	for b in reach:
		if b.data.preplaced or b.data.kind == "dawn" or b.level >= b.data.max_level(): continue
		var c := b.data.upgrade_cost(b.level); var usd := float(c.get("usd", 0))
		if usd > spare: continue
		var s := bank.rank(b, usd) if bank else b.level * 1e7 + usd
		if s < score and _can_spare(c, owed): score = s; best = b; price = c
	# A village that looks after itself also looks after its hall, and in the light of the engine the endless machines
	# grow on from a bank that hardly notices. The engine itself is the player's: nothing automatic ever lights it.
	var lit := Game.dawn != null and Game.dawn.lit; var hall := sys.town_hall
	if hall and not hall.dead and hall.level < hall.data.max_level() and (lit or (Game.auto and Game.auto.on(&"siren"))):
		var c := hall.data.upgrade_cost(hall.level); var s := bank.rank(hall, float(c.get("usd", 0))) if bank else hall.level * 1e7 + float(c.get("usd", 0))
		if s < score and spare >= int(c.get("usd", 0)) * 2 and _can_spare(c, owed): score = s; best = hall; price = c
	if best == null and lit:
		for b: Building in sys.buildings.values():
			if b.data.kind == "dawn" or not b.data.raw.has("endless") or b.level < b.data.max_level() or b.level >= b.data.top_level(): continue
			var c := b.data.upgrade_cost(b.level); var s := float(c.get("usd", 0))
			if s < score and _can_spare(c, owed, 3): score = s; best = b; price = c
	if best == null or not Treasury.pay(&"upgrade", price): return false
	if Game.auto: Game.auto.work.count("upgraded")
	Net.broadcast(&"build", &"ev_upgraded", [best.uid, best.level + 1, u.owner_peer])
	if Game.fx: Game.fx.beam(u.top(), best.center(), Color("#8fd14f"), 0.25, 0.4)
	return true

## times: how often the bank must hold the price, on top of what is owed.
static func _can_spare(cost: Dictionary, owed: Dictionary, times := 1) -> bool:
	for k in cost:
		if int(Economy.bank.get(k, 0)) - int(owed.get(k, 0)) < int(cost[k]) * times: return false
	return true

func _smelt() -> void:
	if not Treasury.may(&"smelt"): return
	var used := 0
	for r in sys.working("refinery"):
		if used >= int(r.data.p("smelt_max", 4)): break
		used += 1
		var spare := int(Economy.bank.usd) - Treasury.least(&"smelt", int(r.data.p("reserve", 800)))
		# The basic stock fills at full speed. Better furnaces keep a bigger yard, but fill the rest of it
		# only from a fat bank (0.2% a batch), so they never eat the money for the next turret.
		var yard: int = [1, 3, 6][r.level - 1]
		var res := ""
		for k: String in (["scr", "cor"] if r.level >= 2 else ["scr"]):
			if Economy.bank[k] < int(SMELT_STOCK[k]): res = k; break
		if res == "":
			spare = mini(spare, int(Economy.bank.usd * 0.002))
			for k: String in (["scr", "cor"] if r.level >= 2 else []):
				if Economy.bank[k] < int(SMELT_STOCK[k]) * yard: res = k; break
		if res == "": continue
		var n := mini(maxi(1, int(r.data.lv("smelt", r.level)) / (1 if res == "scr" else 4)), spare / int(SMELT_PRICE[res]))
		if n > 0 and Treasury.pay(&"smelt", {"usd": n * int(SMELT_PRICE[res])}): Economy.earn(res, n)

## Paid every 10 s while the Town Hall stands, as a share of the bank.
func _interest() -> void:
	var hall := sys.town_hall
	if hall == null or hall.dead or not GameState.active(): return
	# A silent village earns nothing, or Relax Mode would be a bank you leave running overnight.
	if Game.siren and Game.siren.relaxed: return
	# The same goes for one that whispers: full interest takes about the crowd of volume 50.
	var all := GameState.kills + GameState.after; var kills := all - _kills; _kills = all
	var rate := float(hall.data.lv("interest", hall.level, 0.0)) * clampf(kills / (INTEREST_EVERY * INTEREST_KPS), 0.0, 1.0)
	if rate > 0.0: Economy.earn("usd", minf(float(Economy.bank.usd) * rate, interest_cap(hall)))
static func interest_cap(hall: Building) -> float: return INTEREST_CAP[clampi(hall.level, 1, INTEREST_CAP.size()) - 1]
