extends PlayKit
## Relays as pylons: a circle to build in wherever one stands, the lights that go out with it, and "rebuild everything",
## which reaches the whole village but only works in peace. Both maps: --map=ring or canyon, --only=<part>.

func play() -> void:
	for part: Array in [["circle", _circle], ["dark", _dark], ["fix", _fix], ["trouble", _trouble], ["clock", _clock], ["again", _again], ["keep", _keep]]:
		if want(part[0]): await _new(); await (part[1] as Callable).call()

func _new() -> void:
	await fresh(); rich(); wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); p.max_hp = 1e7; p.hp = 1e7; p.teleport(ground(3, 14)); _ours(); await steps(3)
## The canyon: the land has to be won before anything can stand on it.
func _ours() -> void:
	if Terrain.canyon(): Game.objectives.claim_to(-900.0)
## A free spot well outside the village.
func spot(id: String, near: Vector3, r := 10.0) -> Vector3:
	for k in 200:
		var a := k * 2.4; var at := b.snap(near + Vector3(cos(a), 0, sin(a)) * r * sqrt(k / 200.0), id, 0)
		if b.why_not(id, at, 0) == "": return at
	return Vector3.INF
func far() -> Vector3: return ground(4, -82) if Terrain.canyon() else ground(66, 48)
func build(id: String, at: Vector3) -> Building:
	var n := b._next_uid; cmd(&"build", &"cmd_place", [id, at, 0]); await steps(2); return b.buildings.get(n)

func _circle() -> void:
	check(b.why_not("watchtower", b.snap(far(), "watchtower", 0), 0).begins_with("No power here"), "a gun far out: '%s'" % b.why_not("watchtower", b.snap(far(), "watchtower", 0), 0))
	check(b.why_not("wood_wall", b.snap(far(), "wood_wall", 0), 0).begins_with("Too far out") != Terrain.canyon(), "a wall only on won land")
	var at := spot("relay", far()); var line := b.front(); var r := await build("relay", at)
	if not check(r != null and b.border_distance(at) < 0.0, "a relay goes up on its own, %.0f m from the hall" % at.length()): return
	var reach := BuildSystem.power_radius(r.data); check(reach >= 24.0, "it powers %.0f m" % reach)
	if Terrain.canyon(): check(b.front() == line, "the line stays where it is")
	for id: String in ["watchtower", "wood_wall", "barracks", "ammo_crate" if b.count("ammo_crate") == 0 else "magnet_pylon"]:
		var q := spot(id, at + Vector3(0, 0, 8), 12.0); var x := await build(id, q) if q != Vector3.INF else null
		check(x != null and x.powered, "%s stands in its circle and runs" % id)
	var all := true
	for k in 24:
		var q := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 24.0) * (reach + 3.0)
		if not b.home(q) and b.powered_at(q): all = false
	check(all, "and the circle ends where it ends"); check(b.powered_at(ground(0, 14)), "the village has its own power")

func _sum() -> float:
	var v := 0.0
	for i in h.hp.size(): if h.live[i] == 1: v += h.hp[i]
	return v

func _dark() -> void:
	var r := await build("relay", spot("relay", far())); var g := await build("gatling", spot("gatling", r.position + Vector3(0, 0, 9), 8.0)); var t := await build("scavenger_hub", spot("scavenger_hub", r.position + Vector3(0, 0, 9), 14.0))
	if not check(g != null and t != null and g.powered, "a gun and a drone hub out there"): return
	var hub := r.position; var gun := g.position; wake(true); await secs(1.0); var foe := func() -> void: for k in 12: h.hp[h.spawn(0, gun.x - 9.0 + k * 0.3, gun.z - 9.0)] = 1e6
	foe.call(); check(await until(func() -> bool: return _sum() < 1.2e7 - 1.0, 6.0), "the gun shoots")
	check(b.working("scavenger").size() == 1, "the hub works")
	b.damage(r.uid, 1e7); await steps(3); check(not g.powered and not t.powered and not g.dead, "the relay dies: both are dark, and still stand"); check(b.working("scavenger").is_empty() and b.of_kind("scavenger").size() == 1, "the hub does nothing")
	h.clear(); await secs(1.5); foe.call(); 
	await steps(4); var was := _sum(); await secs(3.0); check(was > 1e7 and _sum() > was - 1500.0, "nor does the gun fire (%.0f of %.0f left)" % [_sum(), was])
	h.clear(); rich(); var r2 := await build("relay", spot("relay", hub, 6.0)); check(r2 != null and g.powered and t.powered, "a new relay: everything is back"); var r3 := await build("relay", spot("relay", hub + Vector3(9, 0, 5), 8.0))
	if r3: b.damage(r2.uid, 1e7); await steps(3); check(g.powered, "two relays: losing one changes nothing"); b.damage(r3.uid, 1e7); await steps(3); check(not g.powered, "losing both does")
	var w := b.place_free("wood_wall", g.position + Vector3(0, 0, 8)); await steps(2); check(w.powered, "walls need no power")

func _fix() -> void:
	var r := await build("relay", spot("relay", far())); var g := await build("gatling", spot("gatling", r.position + Vector3(0, 0, 9), 8.0)); var home := await build("watchtower", spot("watchtower", ground(0, 18)))
	for x: Building in [g, r, home]: b.damage(x.uid, 1e7)
	await steps(3); check(b.plan.lost_count() == 3, "three fell"); b.clock += 5.0; rich(); var plan := b.plan.plan_fix(p.global_position, BuildPlan.HERE)
	check(plan.wait == "" and plan.lost == 3 and plan.rows.size() == 3 and plan.rows[0][1] == "relay", "rebuild everything: %s, the relay first" % str(plan.rows.map(func(q: Array) -> String: return q[1])))
	Economy.bank = {"usd": 0}; plan = b.plan.plan_fix(p.global_position, BuildPlan.HERE); check(plan.count == 0, "without money nothing")
	rich(); cmd(&"build", &"cmd_fix", [p.global_position, BuildPlan.HERE]); await steps(3); check(b.count("relay") == 1 and b.count("gatling") == 1 and b.count("watchtower") == 1 and b.of_kind("turret").all(func(x: Building) -> bool: return x.powered), "one order brings back all three, from the other end of the map")

func _trouble() -> void:
	var x := await build("watchtower", spot("watchtower", ground(0, 18))); var y := await build("wood_wall", spot("wood_wall", ground(-14, 16))); b.damage(x.uid, 1e7); await steps(2); b.clock += 5.0
	check(b.plan.trouble() == "", "in peace"); b.damage(y.uid, 1.0); await steps(2); check(b.plan.trouble() == "Not while they are attacking", "something is being hit: '%s'" % b.plan.trouble())
	cmd(&"build", &"cmd_fix", [p.global_position, BuildPlan.HERE]); await steps(2); check(b.count("watchtower") == 0, "the host refuses"); b.clock += 5.0; check(b.plan.trouble() == "", "until it has been quiet")
	wake(true); for k in 30: h.spawn(0, -12.0 + k * 0.8, 9.0)
	h.tick(); check(b.plan.trouble() == "The village is overrun", "a crowd in the village: '%s'" % b.plan.trouble()); h.clear(); b.clock += 5.0
	Game.bosses.spawn_miniboss(&"bile_titan", far() if not Terrain.canyon() else ground(0, -120)); await steps(3); check(Game.bosses.fighting() and b.plan.trouble() == "Not while a boss is here", "a boss: '%s'" % b.plan.trouble())
	var left := b.plan.lost_left(); await secs(3.0); check(absf(b.plan.lost_left() - left) < 0.2, "and the five minutes stand still (%.0f s)" % b.plan.lost_left())

func _clock() -> void:
	var x := await build("watchtower", spot("watchtower", ground(0, 18))); b.damage(x.uid, 1e7); await steps(2); check(absf(b.plan.lost_left() - 300.0) < 1.0, "five minutes to rebuild it"); await secs(6.0)
	var o := Game.hud.orders; check(not o._reminder.is_empty() and absf(float(o._reminder[0].left) - 294.0) < 2.0, "a countdown says so, on foot too: %s" % str(o._reminder)); b.clock += 295.0; await steps(3); check(b.plan.lost_left() == 0.0 and b.plan.lost_count() == 0, "then it is gone"); await secs(1.0); check(o._reminder.is_empty(), "and so is the countdown")

## Saved and loaded: what was dark is dark, what ran runs.
func _keep() -> void:
	var r := await build("relay", spot("relay", far())); var g := await build("gatling", spot("gatling", r.position + Vector3(0, 0, 9), 8.0)); var lit: Array = bytes_to_var(var_to_bytes(b.net_state()))
	b.damage(r.uid, 1e7); await steps(3); var dark: Array = bytes_to_var(var_to_bytes(b.net_state())); check(not g.powered, "saved once with power, once without")
	for on: bool in [true, false]: b.net_apply(lit if on else dark); await steps(3); check(b.of_kind("turret").size() == 1 and b.of_kind("turret")[0].powered == on, "loaded: the gun %s" % ("runs" if on else "is dark"))

## Getting back up: never on top of zombeans, wherever they stand.
func _again() -> void:
	await fresh(); rich(); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); _ours(); await steps(4); var from := Game.world.spawn_point(); var usual := b.open_spot(from)
	check(b.quiet_spot(from).distance_to(usual) < 0.1, "nobody about: the usual place")
	for k in 160: var a := k * 2.4; var r := sqrt(k / 160.0) * 15.0; still(0, usual.x + cos(a) * r, usual.z + sin(a) * r)
	await steps(4); p._go_down(); p._respawn(); await steps(2); var at := p.global_position
	check(h.count_in_radius(at, 6.0) == 0 and b.border_distance(at) < 0.0, "a crowd on it: an empty place at home, %.0f m away, %d within 6 m" % [at.distance_to(usual), h.count_in_radius(at, 6.0)])
	# The whole yard is full: a relay out there will do.
	for x in range(-60, 61, 3): for z in range(-60, 61, 3): if b.border_distance(Vector3(x, 0, z)) < 4.0: still(0, x, z)
	await steps(4); var t0 := Time.get_ticks_usec(); var worst := b.crowd_at(usual); at = b.quiet_spot(usual); var ms := (Time.get_ticks_usec() - t0) / 1000.0; check(b.crowd_at(at) <= worst and ms < 60.0, "a full base: the emptiest place (%.1f against %.1f), found in %.0f ms" % [b.crowd_at(at), worst, ms])
	var far := ground(18, -95) if Terrain.canyon() else ground(0, 100); b.place_free("relay", far); await steps(4); at = b.quiet_spot(usual); check((Terrain.canyon() or Vector2(at.x - far.x, at.z - far.z).length() < 8.0) and b.crowd_at(at) == 0.0, "or the relay outside, which is empty (%.0f m from it)" % Vector2(at.x - far.x, at.z - far.z).length())
	h.clear(); await steps(4); Game.bosses.spawn_miniboss("hulk"); await steps(3); var big: BigEnemy = Game.bosses.active[0]; big.global_position = usual; at = b.quiet_spot(usual); check(Vector2(at.x - usual.x, at.z - usual.z).length() > 20.0, "and never at the feet of a boss (%.0f m away)" % Vector2(at.x - usual.x, at.z - usual.z).length())
