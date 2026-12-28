extends "res://scripts/tests/test_idle.gd"
## How long The Colossus lasts and what it costs, from a saved village a minute before the last kill.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/boss_run.tscn -- --bot --map=canyon --start=C:/.../x.snap
##     --who=bot    the test bot plays on (default)
##     --who=ace    somebody who knows the fight: aims at what glows, stops the windups, jumps the rings, leaves the discs
##     --who=still  the same aim and the same guns, but both feet stay where they are
##     --thin       comes unprepared: every other turret is gone and guns are a tier lower
##     --dark       and without its Dawn Engine
##     --who=afk    nobody at the keys, all six jobs filled in (add --afk_from=0)
##     --warm=30    game seconds before the last kill   --mini=0,1,hulk  milestones 0 and 1 and an Overdrive Hulk instead of the Colossus
##     --goal=300000  a short run: the save should hold about that many kills
## The last line, "BOSSRUN", has everything.
var ace := false; var rooted := false; var _cool := 0.0; var _note := 0.0
var r := {"who": "", "goal": 0, "t": -1.0, "p2": -1.0, "end": "", "hall_low": 1.0, "gone": 0, "bld": 0, "dark_s": 0.0, "downs": 0, "near": 999.0, "after": 0, "alive": 0, "acts": {}, "breaks": 0, "stops": 0, "eta": 0}

func play() -> void:
	while Game.world == null or Game.player == null: await get_tree().physics_frame
	p = Game.player; h = Game.horde; b = Game.build; s = Game.siren
	for n in Game.world.get_children(): if n is Bot: bot = n
	r.who = Game.arg("who", "bot"); rooted = r.who == "still"; ace = r.who == "ace" or rooted
	await secs(0.5)
	if r.who == "afk" and not Game.flag("nojobs"): _jobs_up()
	# --level=30: the save is older than levels, so somebody who played the whole run arrives like this, stat cards included.
	if Game.flag("level"):
		var o := Game.boons; var to := int(Game.arg("level")); GameState.xp = float(Boons.need(to)); o.level = to
		var deck: Array = Boons.by_id.keys(); deck.sort(); var dice := RandomNumberGenerator.new(); dice.seed = 7
		o.taken.clear(); for k in Boons.CARDS_AT.size(): if Boons.CARDS_AT[k] <= to and not deck.is_empty(): o.taken.append(deck.pop_at(dice.randi() % deck.size()))
		p.stats.clear(); for k in (to - 1) * Boons.PER_LEVEL: p.stats.append(["dmg", "rate", "hp", "speed"][k % 4])
		o._sum()
		if Game.flag("gun"):
			# --gun=railgun --mk=9: and with this in their hands.
			var id := Game.arg("gun"); if not id in Game.gadgets.loadout(1).weapons: Game.gadgets.loadout(1).weapons.append(id)
			p.weapons.give(id); for k in range(2, int(Game.arg("mk", "5")) + 1): Game.gadgets.ev_upgraded(1, id, k)
			p.weapons.equip(DB.weapon(id).slot, id); p.weapons.refill()
		p.hp = p.max_hp; print("LEVEL ", to, " cards ", o.taken, " gun x%.2f" % p.weapons.damage_mult())
	await secs(float(Game.arg("warm", "30")))
	if Game.flag("thin"):
		_leave(["half"])
		var mk: Dictionary = Game.gadgets.marks.get(Net.my_id(), {})
		for id: String in mk: mk[id] = maxi(1, int(mk[id]) - 1)
	if Game.flag("dark"): for x: Building in b.of_kind("dawn").duplicate(): b.ev_removed(x.uid, false)
	r.bld = b.buildings.size(); r.goal = GameState.goal; r.gun = "%s mk%d" % [p.weapons.current_id(), p.weapons.level(p.weapons.current_id())]; r.tur = b.of_kind("turret").size(); r.hall_lv = b.town_hall.level; r.kps = int(GameState.kps)
	b.removed.connect(func(_x: Building, destroyed: bool) -> void: if destroyed: r.gone += 1)
	r.kinds = {}
	for x: Building in b.of_kind("turret"): r.kinds["%s%d" % [x.data.id, x.level]] = r.kinds.get("%s%d" % [x.data.id, x.level], 0) + 1
	if Game.flag("arms"): print("ARMS gun ", r.gun, " tur ", r.tur, " bld ", r.bld, " hall ", r.hall_lv, " dawn ", Game.dawn.b.level if Game.dawn.b else 0, " ", r.kinds); get_tree().quit(); return
	if Game.flag("mini"): await _minis(); return
	var t0 := -1.0; var was := false; var last := &""
	GameState._next_ms = 99; GameState.kills = GameState.goal - 1; GameState.add_kills(1)
	Game.bosses.part_broken.connect(func(_n: String) -> void: r.breaks += 1)
	while GameState.active():
		await get_tree().physics_frame
		var c := Game.bosses.colossus
		if c == null: continue
		if t0 < 0.0: t0 = GameState.run_time; if ace: bot.set_physics_process(false)
		var t := GameState.run_time - t0
		if ace and not c.dead: _ace(c, 1.0 / 60.0)
		if c.phase >= 2 and r.p2 < 0.0: r.p2 = snappedf(t, 0.1)
		if c.dead and r.t < 0.0: r.t = snappedf(t, 0.1); r.hits = c.dealt.get("hits", 0); r.hurt = snappedf(c.dealt.get("hurt", 0.0), 0.01); r.dealt = _share(c); r.after = int(GameState.get("after") if GameState.get("after") != null else 0)
		if c.act != last and c.act in [&"swat", &"slam", &"hurl"]:
			var x := b.nearest(c.act_to, 9.0, func(q: Building) -> bool: return not q.data.walkable); print("   %5.1f %s at %s %s" % [t, c.act, "%s L%d %d of %d HP, shields %d" % [x.data.id, x.level, x.hp, x.max_hp(), x.shields.size()] if x else "nothing", "sun spared" if Game.bosses.sun_spared() else ""])
		if c.act != last: last = c.act; r.acts[last] = r.acts.get(last, 0) + 1
		if not c.dead:
			r.near = minf(r.near, snappedf(c.hall_distance(), 0.1)); r.alive = maxi(r.alive, h.alive_count)
			if Game.dawn.lit and Game.dawn.dim: r.dark_s += 1.0 / 60.0
		if p.downed and not was: r.downs += 1
		was = p.downed
		if b.town_hall: r.hall_low = minf(r.hall_low, snappedf(b.town_hall.ratio(), 0.01))
		if t > _note:
			_note += 15.0; print("BR %3d s  hp %.2f phase %d %s at %.0f m  alive %d  hall %.2f  buildings %d  hp %d  flood %.1f  %s  me %.0f,%.0f %.0f m off, %s %d+%d" % [t, c.hp / c.max_hp, c.phase, c.act, c.hall_distance(), h.alive_count, b.town_hall.ratio(), b.buildings.size(), p.hp, Game.director.flood, _share(c), p.global_position.x, p.global_position.z, Vector2(p.global_position.x - c.global_position.x, p.global_position.z - c.global_position.z).length(), p.weapons.current_id(), p.weapons.ammo.get(p.weapons.current_id(), 0), 0])
			r.tur_low = mini(r.get("tur_low", 999), b.of_kind("turret").size()); print("   lost list: %s  guns %d  relays %d  front %.0f" % [_undone(), b.of_kind("turret").size(), b.of_kind("relay").size(), b.front()])
		if t > float(Game.arg("max", "420")): break
	r.end = GameState.Phase.keys()[GameState.phase]; r.dark_s = snappedf(r.dark_s, 0.1)
	print("BOSSRUN ", JSON.stringify(r)); get_tree().quit()

## Why the crew leaves what is on its list: reason -> how many.
func _undone() -> Dictionary:
	var crew: RebuildCrew = Game.auto.crew; var out := {}; var bays: Array[Building] = []
	for q in b.of_kind("repair"):
		if q.level >= 2 and not q.dead: bays.append(q)
	var able := crew._list(bays)
	for l in b.plan.lost:
		var price := b.price(l.id); var why := b.why_not(l.id, l.pos, l.rot)
		var k := "fell twice" if int(crew._falls.get(RebuildCrew._spot(l.pos), 0)) >= 2 else "not on the list" if not l in able else why.left(28) if why != "" else "enemies near" if not crew._quiet_at(l.pos) else "free"
		out[k] = out.get(k, 0) + 1
	out["bays"] = bays.size(); out["rebuilt"] = Game.auto.work.sum.rebuilt
	return out

func _share(c: BigEnemy) -> Dictionary:
	var out := {}
	for k: String in c.dealt: if not k in ["hits", "hurt", "raw_base", "raw_hands"]: out[k] = snappedf(c.dealt[k] / c.max_hp, 0.01)
	return out

## One milestone after the other, by number (0 is the first) or a kind for Overdrive's: how long they last, whether they got
## to attack, what they broke, what they paid. The save keeps its own kills, unless --at_kills says otherwise.
func _minis() -> void:
	for what: String in Game.arg("mini").split(","):
		for x in Game.bosses.active.duplicate(): Game.bosses.ev_die(x.uid)
		await secs(6.0)
		var gone: int = r.gone; var usd: float = Economy.total_earned.usd; var acts := {}; var last := {}; var low := b.town_hall.ratio(); var hp0 := p.hp; var hurt := 0.0; var downs := 0; var was := false; var was_kills := GameState.kills
		if Game.flag("at_kills"): GameState.kills = int(Game.arg("at_kills"))
		if what.is_valid_int(): GameState._next_ms = int(what) + 1; Game.bosses.milestone(int(what))
		else: Game.bosses.spawn_miniboss(what, Vector3.INF)
		await secs(0.2)
		var t0 := GameState.run_time; var seen: Array[BigEnemy] = []; var died := {}; var hits := {}; var first := {}; var info := {}; var income := Game.bosses.income()
		var raws: Array[String] = []
		if ace: bot.set_physics_process(false)
		while GameState.active() and GameState.run_time - t0 < 200.0 and (Game.bosses._calls.size() > 0 or not Game.bosses.active.is_empty()):
			await get_tree().physics_frame
			for x in Game.bosses.active:
				if not x in seen: seen.append(x); info[x.uid] = "%s %d HP x%.2f" % [x.kind, x.max_hp, x.might]; x.set_meta(&"t0", GameState.run_time)
				var t := GameState.run_time - float(x.get_meta(&"t0"))
				if not first.has(x.uid) and x.struck: first[x.uid] = snappedf(t, 0.1)
				if last.get(x.uid, &"") != x.act: last[x.uid] = x.act; acts[x.act] = acts.get(x.act, 0) + 1
				died[x.uid] = snappedf(t, 0.1); hits[x.uid] = x.dealt.get("hits", 0)
			if Game.flag("raw") and GameState.run_time - t0 > float(raws.size() + 1) * 10.0:
				# How much fire it is under, if nothing held any of it back. It lives for 80 s whatever they do.
				var sum := Vector2.ZERO
				for x in Game.bosses.active: sum += Vector2(x.dealt.get("raw_base", 0.0), x.dealt.get("raw_hands", 0.0)); x.dealt.raw_base = 0.0; x.dealt.raw_hands = 0.0; x._alive = 0.0
				raws.append("%d+%d" % [sum.x / 10.0, sum.y / 10.0])
				if raws.size() == 8: print("RAW %s %s" % [what, " ".join(raws)]); for x in Game.bosses.active.duplicate(): Game.bosses.ev_die(x.uid)
			if Game.flag("raw"): for x in Game.bosses.active: x.hp = x.max_hp
			if ace and not Game.bosses.active.is_empty(): _ace(Game.bosses.active[0], 1.0 / 60.0)
			low = minf(low, b.town_hall.ratio()); hurt += maxf(0.0, hp0 - p.hp); hp0 = p.hp
			if p.downed and not was: downs += 1
			was = p.downed
		if ace: bot.set_physics_process(true)
		await secs(4.0)
		print("MINI %s %s, %d kills, siren %d, %d turrets, %s mk%d: %s; lasted %s s, struck at %s s, %s, buildings lost %d of %d, hall L%d low %.2f, hit %s times, lost %d hp, down %d, 20 s income %d, earned %d" % [what, r.who, GameState.kills, s.level, b.of_kind("turret").size(), p.weapons.current_id(), p.weapons.level(p.weapons.current_id()), info.values(), died.values(), first.values(), acts, r.gone - gone, r.bld, b.town_hall.level if b.town_hall else 0, low, hits.values(), hurt, downs, income, Economy.total_earned.usd - usd])
		if Game.flag("at_kills"): GameState.kills = was_kills
	print("BOSSRUN mini done"); get_tree().quit()

## Someone good. Looks where it glows, about a hand's width off, and moves the feet.
var _off := Vector2.ZERO; var _side := 1.0
func _ace(c: BigEnemy, dt: float) -> void:
	_cool -= dt
	if _cool <= 0.0: _cool = 0.3; _off = Vector2(randfn(0.0, 0.006), randfn(0.0, 0.006)); if randf() < 0.1: _side = -_side
	var weak := c.weak_points(); var at := c.aim_point(); var top := 0.0
	for w in weak:
		if float(w.mult) > top: top = w.mult; at = w.pos
	var to := at - p.eye_pos(); p.bot_look(atan2(-to.x, -to.z) + _off.x, atan2(to.y, Vector2(to.x, to.z).length()) + _off.y); p.bot_fire(true)
	var gun := p.weapons.current_data(); var want := clampf((gun.range if gun else 40.0) * 0.6, 16.0, 26.0) + c.radius
	var here := p.global_position; var from := here - c.global_position; from.y = 0.0; var gap := from.length()
	var goal := from.normalized() * (want - gap) * 0.3 + from.normalized().cross(Vector3.UP) * _side * 0.8
	var spot0 := Vector2(here.x, here.z); var reds: Array[GroundWarn] = []; var leave := 0.0
	for g: GroundWarn in get_tree().root.find_children("*", "GroundWarn", true, false):
		# Nobody reacts at once, and what falls much later can wait.
		if g.to_leave() and g.visible and g.left() < 2.2 and (g.fuse <= 0.0 or g._t > g.wait + 0.3): reds.append(g)
	if reds.any(func(g: GroundWarn) -> bool: return g.covers(spot0, 0.8)):
		var out := Vector2.INF
		for k in 160:
			var q := spot0 + Vector2.from_angle(k * TAU / 16.0) * (1.0 + 1.3 * (k / 16)); var to2 := q - Vector2(c.global_position.x, c.global_position.z)
			if to2.length() > c.radius + 1.5 and not reds.any(func(g: GroundWarn) -> bool: return g.covers(q, 0.8)): out = q; break
		if out != Vector2.INF:
			goal = Vector3(out.x - spot0.x, 0, out.y - spot0.y); leave = goal.length()
			var soon := 9.0
			for g in reds: if g.fuse > 0.0 and g.covers(spot0, 0.3): soon = minf(soon, g.left())
			if leave > soon * 7.5 and not rooted: p.bot_press("dash")
			goal = goal.normalized() * 3.0
	elif not reds.is_empty():
		# Safe where it stands: no step back into the paint.
		var next := spot0 + Vector2(goal.x, goal.z).normalized() * 1.5
		if reds.any(func(g: GroundWarn) -> bool: return g.covers(next, 0.6)): goal = Vector3.ZERO
	for g in c._rings:
		var d := Vector2(here.x - g.at.x, here.z - g.at.z).length() - float(g.r)
		if d > 0.0 and d < float(g.v) * 0.28 and not rooted: p.bot_press("jump")
	# An empty gun goes home for more, as the bot does. Walks around what is in the way.
	var spot := Vector2(here.x, here.z); var there := spot + Vector2(from.x, from.z).normalized() * (want - gap)
	if rooted: p.bot_move(Vector2.ZERO); return
	if leave > 0.0: pass
	elif bot._dry(): there = bot._ammo_near(spot); goal = Vector3(there.x - spot.x, 0, there.y - spot.y).limit_length(3.0)
	if leave <= 0.0 and there.distance_to(spot) > 6.0 and p.can_act(): bot._unstick(spot, there, dt)
	p.bot_hold("sprint", goal.length() > 2.0)
	p.bot_move(Vector2(goal.x, goal.z).limit_length(1.0).rotated(p.yaw))
