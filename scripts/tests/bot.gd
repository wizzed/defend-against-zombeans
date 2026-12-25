class_name Bot extends Node
## Plays the game through the same commands a person uses, at a person's pace, and logs the run as CSV.
##   tools/gd.sh bot --headless --fixed-fps 60 res://scenes/main.tscn -- --bot --goal=1000000 --log=C:/.../run.csv
## --skill=0.2..1     aim, speed of hand and judgement on the dial
## --few=15           never more guns and barracks than this: levels them up, spends on its own guns and shoots. What the score rewards.
## --quit_at=<game seconds>   --bank=<coins>  rich start
## --afk_from=lit|jobs|<seconds>   from then on it touches nothing: Dawn Engine lit, all six jobs running, or run time
## --snap=<prefix>    writes <prefix>_<minute>.snap every 5 minutes, and --start=<file.snap> continues from one
## Human limits: one build action about every second and no shooting while the hammer is out, breaks between
## building sprees, a walk (or a relay zip) to the Armory for guns and gear, a pause between turns of the dial.
const PATH: Array[String] = ["revolvers", "scrapsmg", "carbine", "grenadelauncher", "plasmasmgs", "railgun"]
## What to own near the front, in order. Anything that will not fit is skipped after a few tries.
const ORDER := [["watchtower", 4], ["ammo_crate", 1], ["scavenger_hub", 1], ["barracks", 1], ["watchtower", 8], ["gatling", 4], ["magnet_pylon", 2], ["frost", 2], ["tesla", 3], ["repair_bay", 1],
	["gatling", 8], ["mortar", 3], ["tesla", 6], ["frost", 3], ["repair_bay", 2], ["overclock", 2], ["mortar", 6], ["railsniper", 4], ["tesla", 10], ["amplifier", 1], ["artillery", 2], ["overclock", 4], ["laser", 3], ["aegis", 1],
	["auto_upgrader", 1], ["siren_keeper", 1], ["orbital_beacon", 1], ["amplifier", 3], ["artillery", 6], ["laser", 6], ["frost", 6], ["mega_grinder", 2], ["rocket_bay", 2], ["repair_bay", 4], ["orbital_beacon", 2], ["aegis", 2], ["tesla", 16],
	["artillery", 12], ["laser", 12], ["mortar", 10], ["auto_upgrader", 2], ["orbital_beacon", 3], ["aegis", 3], ["tesla", 24]]
## The same for a village with money: straight to the big guns.
const RICH := [["ammo_crate", 1], ["tesla", 6], ["mortar", 4], ["frost", 3], ["repair_bay", 2], ["overclock", 2], ["gatling", 6], ["railsniper", 4], ["artillery", 3], ["tesla", 10], ["laser", 4], ["aegis", 1], ["overclock", 4], ["magnet_pylon", 1], ["amplifier", 1], ["artillery", 6],
	["laser", 8], ["mortar", 8], ["auto_upgrader", 1], ["siren_keeper", 1], ["frost", 5], ["repair_bay", 4], ["orbital_beacon", 1], ["amplifier", 3], ["mega_grinder", 2], ["rocket_bay", 2], ["aegis", 2], ["tesla", 16], ["orbital_beacon", 2], ["artillery", 12], ["laser", 12], ["auto_upgrader", 2], ["aegis", 3], ["tesla", 24]]
## Front row for each kind: short guns in front, long ones behind.
const ROW := {"frost": 1, "ammo_crate": 0, "magnet_pylon": 1, "barracks": 2, "overclock": 1, "repair_bay": 3, "railsniper": 3, "laser": 2, "mortar": 4, "artillery": 6, "aegis": 1, "auto_upgrader": 2, "siren_keeper": 7, "rocket_bay": 2, "refinery": 5, "orbital_beacon": 8}
## Active guns wanted before the next push north, by number of pushes made.
## Wall pieces (4 m each, from the middle) kept low and wooden, for a tree where taller walls stop bullets.
const LOW := 0
const PUSH_GUNS: Array[int] = [14, 20, 26, 32, 38, 44, 50]
var skill := 0.7
var _few := 0
var log_file: FileAccess
var _t_act := 0.0; var _t_log := 0.0; var _t_aim := 0.0; var _t_hand := 0.0; var _t_shop := 20.0; var _t_tower := 0.0
var _target := -1
var _aim_err := Vector2.ZERO
var _spots: Array[Vector3] = []
var _back: Array[Vector3] = []
var _hall_hp := 1.0
var _calm_until := 0.0
var _fails := {}
var _safe_t := 0.0  # Seconds since the hall was last scratched.
var _goal_cost := {}
var _saved_from := 0.0
var _n_built := 0; var _lost := 0.0  # Buildings lost lately, fading.
var _sold := 0
var _crumbling := false
var _at_wall := 0  # Zombies at or behind the front line.
var _busy := 0.0  # The hammer is out.
var _spree := 0; var _rest := 0.0
var _errand := ""
var _pushes := 0; var _push_t := -999.0
var _snap_n := 0
var _t0 := 0.0

func _ready() -> void:
	skill = float(Game.arg("skill", "0.7")); _few = int(Game.arg("few", "0"))
	var f := float(Game.arg("fast", "1"))
	Engine.time_scale = f
	Engine.physics_ticks_per_second = int(60 * f)
	Engine.max_physics_steps_per_frame = maxi(8, int(f * 8))
	if Game.flag("goal"): GameState.goal = int(Game.arg("goal"))
	if Game.flag("log"):
		log_file = FileAccess.open(Game.arg("log"), FileAccess.WRITE)
		log_file.store_line("t,kills,kps,volume,effective,siren,mix,alive,usd,scr,cor,hrt,earned,buildings,turrets,hall,gun,php,sim_ms,fps,nodes,front,gunkills,atwall,mk,downs,jobs,hype,boss,flood,gone,again,dark,hall_lv,xp,level,guns,score")
	if Game.flag("start"): _load_snap(Game.arg("start"))
	if Game.flag("bank"): Economy.bank = {"usd": int(Game.arg("bank"))}
	_plan_yard(); Game.build.border_changed.connect(_plan_yard)
	Game.build.removed.connect(func(_b: Building, destroyed: bool) -> void:
		if destroyed: _gone += 1
		else: _sold += 1)
	Game.build.built.connect(func(_b: Building) -> void: if _idle: _again += 1)
	if Game.bosses: Game.bosses.boss_defeated.connect(func() -> void: print("BOT COLOSSUS down at %.1f s, %s" % [GameState.run_time, _state()]))
	GameState.phase_changed.connect(_on_phase)

## The map without an enemy side of its own: everything happens around the hall. Asked by name so the bot loads on any tree.
func _canyon() -> bool: return Game.terrain == null or not Game.terrain.has_method(&"canyon") or bool(Game.terrain.call(&"canyon"))

## Building spots, best first: rows behind the front line, everything else at the back.
func _plan_yard() -> void:
	_spots.clear(); _back.clear(); _fails.clear()
	if not _canyon():
		# Surrounded: rings of slots around the village, nearest first.
		for r in range(14, 200, 5):
			var n := int(TAU * r / 6.0)
			for k in n: _spots.append(Vector3(cos(TAU * k / n + r) * r, 0, sin(TAU * k / n + r) * r))
		return
	var line := Game.build.front()
	for r in 40:
		var z := line + 6.0 + r * 4.6
		if z > Terrain.YARD_BACK - 3.0: break
		for k in 20: _spots.append(Vector3((k / 2 + 0.5) * 4.6 * (1 if k % 2 == 0 else -1), 0, z))
	for z in range(int(Terrain.YARD_BACK) - 4, int(line) + 8, -5):
		for k in 16: _back.append(Vector3((k / 2 + 1.5) * 5.2 * (1 if k % 2 == 0 else -1), 0, z))

func _on_phase(p: int) -> void:
	print("BOT phase %s at %s kills %d" % [GameState.Phase.keys()[p], GameState.clock(GameState.run_time), GameState.kills])
	if p == GameState.Phase.VICTORY or p == GameState.Phase.DEFEAT:
		_log()
		print("BOT END ", _state())
		print("BOT RESULT %s time=%s kills=%d peak_kps=%.0f relax=%s built=%d" % [GameState.Phase.keys()[p], GameState.clock(GameState.run_time), GameState.kills, GameState.peak_kps, GameState.clock(GameState.relax_time), GameState.buildings_built])
		print("BOT SCORE %s  %s" % [UI.commas(maxi(0, int(Records.current().score))), ", ".join(RunScore.parts(Records.current()))])
		get_tree().create_timer(4.0).timeout.connect(get_tree().quit)

## A person walks around a turret in the way; the bot only walks straight. When it gets nowhere it is put where
## that walk would have brought it.
var _stuck := 0.0; var _was := Vector2.ZERO
func _unstick(here: Vector2, goal: Vector2, dt: float) -> void:
	_stuck = _stuck + dt if goal.distance_to(here) > 6.0 and here.distance_to(_was) < 2.5 * dt else maxf(0.0, _stuck - dt * 2.0); _was = here
	if _stuck < 1.5: return
	var hop := here + (goal - here).limit_length(9.0); _stuck = 0.0
	Game.player.teleport(Game.build.open_spot(Vector3(hop.x, 0, hop.y)) + Vector3.UP * 0.2)

var _gate_t := 0.0
func _physics_process(dt: float) -> void:
	if not GameState.active() or Game.player == null: return
	# Somebody has to call The Colossus, also for a village that did all the rest alone.
	# The bosses before it: at once when bold, else when the hall is whole again and the purse has gone into the village.
	if not GameState.waiting(): _gate_t = 0.0
	else:
		_gate_t += dt; var hall := Game.build.town_hall; var last := GameState.kills >= GameState.goal
		if (last and _gate_t > 8.0) or (not last and not _idle and (_gate_t > (4.0 if Game.flag("bold") else 25.0)) and (Game.flag("bold") or _gate_t > 120.0 or hall.ratio() > 0.8)):
			_gate_t = -9.0; print("BOT RINGS for %s at %d kills, %.1f s, %d uncounted" % [BossManager.next_names(), GameState.kills, GameState.run_time, GameState.after]); _cmd(&"siren", &"cmd_ring")
	if _afk(dt): return
	_t_act -= dt; _t_log -= dt; _t_aim -= dt; _t_hand -= dt; _t_shop -= dt; _t_tower -= dt; _busy -= dt; _rest -= dt; _since_errand += dt
	_fight(dt); _loose(dt); _pick_boon()
	if _t_act <= 0.0: _t_act = 1.0; _watch(); _dial()
	if _t_hand <= 0.0: _hand()
	if _t_log <= 0.0: _t_log = 10.0; _log()
	if Game.flag("snap") and GameState.run_time >= (_snap_n + 1) * 300.0: _snap_n = int(GameState.run_time / 300.0); _save_snap("%s_%02d.snap" % [Game.arg("snap"), _snap_n * 5])
	if Game.flag("quit_at") and GameState.run_time > float(Game.arg("quit_at")): _log(); get_tree().quit()

## Any of the three cards, after a glance. The same seed picks the same ones.
func _pick_boon() -> void:
	var o := Game.boons
	if o == null or o.offer.is_empty() or o.offer_t < 2.0 or o.votes.has(Net.my_id()): return
	var dice := RandomNumberGenerator.new(); dice.seed = hash([GameState.run_seed, "bot", o.offer_n])
	var k := dice.randi() % o.offer.size(); print("BOT boon %s at %d kills" % [o.offer[k], GameState.kills]); _cmd(&"boons", &"cmd_pick", [o.offer_n, k])

## Hands off the keys for good, see --afk_from. Logging and snapshots go on.
var _idle := false; var _downs := 0; var _was_down := false
## Buildings destroyed all run, put up without the bot, seconds the lit engine stood dark, lowest hall health since idle.
var _gone := 0; var _again := 0; var _dark := 0.0; var _low_hall := 1.0
func _state() -> String:
	var hall: Building = Game.build.town_hall
	return "hall L%d %.0f%% (lowest %.0f%%), destroyed %d, rebuilt %d, dark %.0f s, downs %d, dial %d" % [hall.level if hall else 0, 100.0 * hall.hp / hall.max_hp() if hall else 0.0, 100.0 * _low_hall, _gone, _again, _dark, _downs, Game.siren.volume]
func _afk(dt: float) -> bool:
	# About five clicks a second, like somebody who wants to get up.
	if Game.player.downed: Game.player.down_t -= PlayerController.HURRY * 5.0 * get_physics_process_delta_time()
	if Game.player.downed != _was_down:
		_was_down = Game.player.downed; _downs += int(_was_down)
	var sun: Variant = Game.get("dawn")
	if sun and sun.lit and sun.dim: _dark += dt
	if not _idle:
		var from: String = Game.arg("afk_from", "")
		if from == "": return false
		var auto: Variant = Game.get("auto")
		if not (_lit() if from == "lit" else auto != null and bool(auto.running()) if from == "jobs" else GameState.kills >= int(from.substr(1)) if from.begins_with("k") else GameState.run_time >= float(from)): return false
		_idle = true; _errand = ""
		if Game.player.has_method("bot_look"): Game.player.bot_fire(false); Game.player.bot_move(Vector2.ZERO)
		print("BOT IDLE from %.1f s, kills %d, %s" % [GameState.run_time, GameState.kills, _state()])
	if Game.build.town_hall: _low_hall = minf(_low_hall, Game.build.town_hall.hp / Game.build.town_hall.max_hp())
	if _lit() != _was_lit: _was_lit = not _was_lit; print("BOT DAWN %s at %.1f s, kills %d" % ["lit" if _was_lit else "out", GameState.run_time, GameState.kills])
	_t_act -= dt; _t_log -= dt
	if _t_act <= 0.0: _t_act = 1.0; _count_wall()
	if _t_log <= 0.0: _t_log = 10.0; _log()
	if Game.flag("snap") and GameState.run_time >= (_snap_n + 1) * 300.0: _snap_n = int(GameState.run_time / 300.0); _save_snap("%s_%02d.snap" % [Game.arg("snap"), _snap_n * 5])
	if Game.flag("quit_at") and GameState.run_time > float(Game.arg("quit_at")): _log(); get_tree().quit()
	return true

# ---------------------------------------------------------------- shooting and walking

func _fight(dt: float) -> void:
	var p := Game.player; var h := Game.horde
	if not p.has_method("bot_look"): return
	var eye: Vector3 = p.camera.global_position if p.camera else p.global_position + Vector3.UP * 1.5
	if _t_aim <= 0.0 or not h.alive(_target):
		_t_aim = 0.35
		var d := p.weapons.current_data(); var reach: float = d.range if d else 40.0
		_target = _pick_target(p.global_position, minf(reach * 0.9, 40.0 if d and d.mode == "lob" else 999.0))
		_aim_err = Vector2(randfn(0, 1), randfn(0, 1)) * (1.0 - skill) * 0.05
	if h.alive(_target) and _busy <= 0.0:
		var to := h.pos_of(_target) + h.vel_of(_target) * 0.05 + Vector3.UP * (0.35 if skill > 0.6 and _target >= 0 else 0.0) - eye
		var gun := p.weapons.current_data(); var tilt := atan2(to.y, Vector2(to.x, to.z).length())
		if gun and gun.mode == "lob":
			# Shells fall: aim above, and ahead of where they walk.
			var fly := Vector2(to.x, to.z).length() / 30.0; to += h.vel_of(_target) * fly; var flat := Vector2(to.x, to.z).length()
			tilt = -0.2
			while tilt < 0.75:
				var t := flat / (float(gun.p("proj_speed", 32.0)) * cos(tilt))
				if (float(gun.p("proj_speed", 32.0)) * sin(tilt) + 3.0) * t - 0.5 * GadgetSystem.GRAV * t * t >= to.y: break
				tilt += 0.02
		p.bot_look(atan2(-to.x, -to.z) + _aim_err.x, tilt + _aim_err.y)
		p.bot_fire(true)
	else: p.bot_fire(false)
	var here := Vector2(p.global_position.x, p.global_position.z)
	var goal := Vector2(sin(GameState.run_time * 0.13) * 7.0, Game.build.front() + 5.0 - _step_out()) if _canyon() else _hot_side()
	if _errand == "armory": goal = Vector2(-11, 1)
	elif _errand == "banner": goal = _raid(here, dt)
	elif _alarmed() or (_hall_hp < 0.92 and _at_wall == 0 and _lost < 1.0): goal = Vector2(0, -9)
	elif _dry(): goal = _ammo_near(here)
	elif _coin != Vector3.INF: goal = Vector2(_coin.x, _coin.z)
	var want := goal - here
	if p.can_act(): _unstick(here, goal, dt)
	# Relays and the hall are fast travel stops: nobody walks 60 m when a zip is at hand.
	if want.length() > 45.0 and p.can_act():
		var stop := _stop_near(goal)
		if _stop_near(here, 9.0) != Vector3.INF and stop != Vector3.INF and Vector2(stop.x, stop.z).distance_to(goal) < want.length() - 25.0: p.travel_to(stop)
	var threat := h.find_target(p.global_position, 5.0)
	if h.alive(threat) and _errand == "": want = -(Vector2(h.pos_of(threat).x, h.pos_of(threat).z) - here) * 3.0 + (Vector2(0, 2) if _canyon() else here * -0.3)
	want = _mind_paint(here, want)
	p.bot_move(want.limit_length(1.0).rotated(p.yaw))

## Bosses paint the ground before they hit it. Better players see more of it, and sooner: each warning is noticed or
## missed once, with the odds of the skill. --blind never looks down.
var _seen_paint := {}
func _noticed(key: int) -> bool:
	if not _seen_paint.has(key):
		if _seen_paint.size() > 400: _seen_paint.clear()
		_seen_paint[key] = randf() < skill + 0.15
	return _seen_paint[key]
func _mind_paint(here: Vector2, want: Vector2) -> Vector2:
	var p := Game.player
	if Game.flag("blind") or Game.bosses == null or Game.bosses.active.is_empty() or not p.can_act(): return want
	var reds: Array[GroundWarn] = []
	for g: GroundWarn in get_tree().root.find_children("*", "GroundWarn", true, false):
		if g.to_leave() and g.visible and g.left() < 2.2 and (g.fuse <= 0.0 or g._t > g.wait + 0.3 + (1.0 - skill) * 0.5) and _noticed(g.get_instance_id()): reds.append(g)
	for x: BigEnemy in Game.bosses.active:
		for g in x._rings:
			var d := here.distance_to(Vector2(g.at.x, g.at.z)) - float(g.r)
			if d > 0.0 and d < float(g.v) * 0.28 and _noticed(hash([x.uid, g.at, roundi(GameState.run_time / 4.0)])): p.bot_press("jump")
	if reds.is_empty(): return want
	if not reds.any(func(g: GroundWarn) -> bool: return g.covers(here, 0.8)):
		return Vector2.ZERO if reds.any(func(g: GroundWarn) -> bool: return g.covers(here + want.normalized() * 1.5, 0.6)) else want
	for k in 160:
		var q := here + Vector2.from_angle(k * TAU / 16.0) * (1.0 + 1.3 * (k / 16))
		if not reds.any(func(g: GroundWarn) -> bool: return g.covers(q, 0.8)):
			var soon := 9.0
			for g in reds: if g.fuse > 0.0 and g.covers(here, 0.3): soon = minf(soon, g.left())
			if here.distance_to(q) > soon * 7.5: p.bot_press("dash")
			return (q - here).normalized()
	return want

## Spare rounds nearly gone: time to visit a crate, a relay or the hall.
var _need_ammo := false
func _dry() -> bool:
	var w := Game.player.weapons; var id := w.current_id(); var left := w.reserve_of(id)
	if left < 0: _need_ammo = false
	elif id in w.owned and w.mag_size(id) > 0 and left <= w.mag_size(id): _need_ammo = true
	return _need_ammo
func _ammo_near(at: Vector2) -> Vector2:
	var best := Vector2(0, -8); var bd := at.distance_to(best)
	for kind: String in ["ammo", "relay"]:
		for b: Building in Game.build.of_kind(kind):
			var q := Vector2(b.position.x, b.position.z + 2.5)
			if at.distance_to(q) < bd: bd = at.distance_to(q); best = q
	return best

## Anything close comes first. Otherwise shoot where they stand thickest, which is what a gun that pierces,
## chains or explodes is for. Better players see the crowd sooner and pick better.
func _pick_target(at: Vector3, reach: float) -> int:
	var h := Game.horde; var near := h.find_target(at, reach)
	# The last fight: the giant, unless something is at our feet.
	var giant: BigEnemy = Game.bosses.colossus if Game.bosses and is_instance_valid(Game.bosses.colossus) else null
	if giant and not giant.dead and giant.global_position.distance_to(at) - giant.radius < reach and (near == HordeManager.NONE or h.pos_of(near).distance_to(at) > 9.0): return giant.horde_id
	# A far Evil Tower soaks up a whole belt: shoot at it only when nothing else is about. A boss is different.
	var tower := near <= -2 and GameState.phase != GameState.Phase.BOSS
	if near == HordeManager.NONE or (near <= -2 and not tower) or (not tower and h.pos_of(near).distance_to(at) < 13.0) or (not tower and randf() > skill + 0.15) or Game.turrets == null: return near
	var best := -1; var top := 0.0; var gun := Game.player.weapons.current_data()
	if gun and gun.mode == "rail":
		# One beam through everything: line it up with as much of the crowd as possible.
		var c := Vector2(at.x, at.z); var pts: Array[Vector3] = []
		for k in mini(Game.turrets._hot_c.size(), 40):
			var q: int = Game.turrets._hot_c[k]; var v := Vector2((q % HordeManager.HN) * 8.0 - HordeManager.HALF + 4.0, (q / HordeManager.HN) * 8.0 - HordeManager.HALF + 4.0) - c
			if v.length() < minf(reach, 90.0): pts.append(Vector3(v.x, v.y, Game.turrets._hot_n[k]))
		for i in pts.size():
			var v := Vector2(pts[i].x, pts[i].y); var u := v.normalized(); var sum := 0.0
			for o in pts:
				var w := Vector2(o.x, o.y)
				if w.dot(u) > 0.0 and w.length() < 100.0: sum += o.z * maxf(0.0, 1.0 - absf(w.cross(u)) / 6.0)
			if sum > top: top = sum; best = clampi(int((v.x + c.x + 256.0) / 8.0), 0, 63) + clampi(int((v.y + c.y + 256.0) / 8.0), 0, 63) * HordeManager.HN
	else: for k in mini(Game.turrets._hot_c.size(), 40):
		var c: int = Game.turrets._hot_c[k]
		var d := Vector2((c % HordeManager.HN) * 8.0 - HordeManager.HALF + 4.0 - at.x, (c / HordeManager.HN) * 8.0 - HordeManager.HALF + 4.0 - at.z).length()
		if d > reach - 4.0: continue
		var score: float = Game.turrets._hot_n[k] * (1.4 - d / reach)
		if score > top: top = score; best = c
	if best < 0: return near
	var i := h._head[best]
	while i >= 0:
		if h.live[i] == 1 and h.pos_of(i).z > h.veil_z: return i
		i = h._next[i]
	return near

## Surrounded: go to the side where they press hardest, and stand just inside the border there.
var _side_from := 0.0; var _side := Vector2(0, -20); var _side_a := 0.0; var _side_t := 0.0
func _hot_side() -> Vector2:
	if GameState.run_time < _side_t: return _side
	_side_t = GameState.run_time + 1.5
	var h := Game.horde; var b := Game.build; var sum := PackedFloat32Array(); sum.resize(12); var far := sum.duplicate()
	for t in 5:
		for i in h.lists[t]:
			if h.live[i] == 0: continue
			var gap := b.border_distance(Vector3(h.px[i], 0, h.pz[i]))
			if gap < 60.0:
				var k := int(fposmod(atan2(h.pz[i], h.px[i]), TAU) / TAU * 12.0) % 12; var worth: float = WaveDirector.COST[t] * (1.3 - maxf(gap, -10.0) / 60.0)
				sum[k] += worth; far[k] += worth * gap
	var was := int(fposmod(_side_a, TAU) / TAU * 12.0) % 12; var best := was
	# Not worth running across the village for a little more.
	# And once there, stay a while: every run across is ten seconds without a shot.
	if sum[was] < 4.0 or GameState.run_time - _side_from > 14.0:
		for k in 12: if sum[k] > sum[best] * (1.5 if best == was else 1.0) + 3.0: best = k
	if best != was: _side_from = GameState.run_time
	_side_a = (best + 0.5) / 12.0 * TAU
	var dir := Vector2.from_angle(_side_a); var r := 10.0
	# Twenty meters short of the crowd: far guns stop them early, and nobody waits behind the border for that.
	var line := clampf(far[best] / maxf(sum[best], 0.1) - 20.0, -5.0, _step_out() - 5.0)
	while r < 130.0 and b.border_distance(Vector3(dir.x * r, 0, dir.y * r)) < line: r += 2.0
	_side = dir * r
	return _side

## How far in front of the guns to fight: not at all early on, a few steps once the base holds by itself,
## and out on the hill to hunt them under the sun.
func _step_out() -> float:
	var p := Game.player
	if guns() < 25 or _at_wall > 5 or p.hp < p.max_hp * 0.6: return 0.0
	return 26.0 if _lit() else 14.0

func _stop_near(at: Vector2, r := 60.0) -> Vector3:
	var best := Vector3.INF; var bd := r
	var stops: Array[Building] = Game.build.of_kind("relay").duplicate()
	if Game.build.town_hall: stops.append(Game.build.town_hall)
	for b in stops:
		var d := Vector2(b.position.x, b.position.z).distance_to(at)
		if d < bd: bd = d; best = b.position + Vector3(0, 0.3, 7.0 if b.data.kind == "core" else 3.0)
	return best

# ---------------------------------------------------------------- the siren

var _tally := {}
func _cmd(sys: StringName, m: StringName, args := []) -> void:
	if m == &"cmd_place": _tally["+" + str(args[0])] = _tally.get("+" + str(args[0]), 0) + 1
	elif m == &"cmd_upgrade" and args.size() == 1 and Game.build.buildings.has(args[0]): var q: String = "^" + Game.build.buildings[args[0]].data.id; _tally[q] = _tally.get(q, 0) + 1
	Net.send_cmd(sys, m, args)

func _watch() -> void:
	var b := Game.build; var hall: Building = b.town_hall
	var hp := hall.hp / hall.max_hp() if hall else 1.0
	_safe_t = 0.0 if hp < _hall_hp - 0.002 or hp < 0.5 else _safe_t + 1.0; _hall_hp = hp
	_lost = _lost * 0.9 + maxi(0, _n_built - _sold - b.buildings.size()); _n_built = b.buildings.size(); _sold = 0
	_crumbling = _lost > maxf(3.0, b.buildings.size() * 0.03)
	_count_wall()
	if hp < _seen_hp - 0.004 and _at_wall > 0:
		if _alarm <= -99.0: _alarm = GameState.run_time + lerpf(9.0, 2.0, skill)  # How long it takes to notice.
		_alarm_end = GameState.run_time + 10.0
	elif GameState.run_time > _alarm_end: _alarm = -99.0
	_seen_hp = hp
	# The wrench needs a person standing there.
	var me := Game.player.global_position
	if hp < 0.95 and hall and Vector2(me.x, me.z).length() < 14.0 and Game.player.can_act(): _cmd(&"build", &"cmd_wrench", [hall.uid]); _busy = maxf(_busy, 0.5 if hp < 0.6 else 0.0)
	_find_coins()
func _count_wall() -> void:
	var b := Game.build; var h := Game.horde
	_at_wall = 0; var line := b.front() + 1.0 if _canyon() else INF
	var rounds: Array[Dictionary] = b.bubbles() if line == INF else ([] as Array[Dictionary])
	for t in 5:
		for i in h.lists[t]:
			if h.live[i] == 0: continue
			if h.pz[i] > line: _at_wall += 1
			else:
				for u in rounds:
					if u.center.distance_squared_to(Vector2(h.px[i], h.pz[i])) < (u.radius - 2.0) * (u.radius - 2.0): _at_wall += 1; break
var _seen_hp := 1.0; var _alarm := -99.0; var _alarm_end := 0.0
func _alarmed() -> bool: return _alarm > 0.0 and GameState.run_time > _alarm

## A quiet moment: walk out and pick up what lies in front of the wall, but not far.
var _coin := Vector3.INF
func _find_coins() -> void:
	_coin = Vector3.INF
	var lo := Game.loot
	if lo == null or not _canyon() or _errand != "" or _at_wall > 0 or guns() < 4 or Game.horde.alive(Game.horde.find_target(Game.player.global_position, 16.0)): return
	var at := Game.player.global_position; var bd := 26.0
	for i in lo.pos.size():
		if lo.state[i] == 0 or lo.claimed(i) or lo.pos[i].z < Game.build.front() - 16.0: continue
		var d := lo.pos[i].distance_to(at)
		if d > 3.0 and d < bd: bd = d; _coin = lo.pos[i]

## How many zombies past the front line still count as under control.
func _nerve() -> float: return (6.0 + guns() * 1.0) * lerpf(3.2, 1.0, skill)  # Beginners do not see it coming.

func _note(k: String) -> void: _tally["dial-" + k] = _tally.get("dial-" + k, 0) + 1
var _heard_t := 0.0
func _dial() -> void:
	var s := Game.siren; var now := GameState.run_time; var n := guns()
	if GameState.phase != GameState.Phase.PLAYING or n < 1: return
	var step := 10 if s.volume < 200 else 20
	# --bold: keeps it as loud as it goes and only backs off when the hall is half gone. Shows what the horde does to somebody who dares.
	if Game.flag("bold"):
		if s.volume > 10 and now > _calm_until - 4.0 and _hall_hp < 0.5: _cmd(&"siren", &"cmd_set_volume", [maxi(10, int(s.volume * 0.5 / 10) * 10)]); _calm_until = now + 25; _note("panic")
		elif now >= _calm_until and s.volume < s.cap() and _hall_hp > 0.7: _cmd(&"siren", &"cmd_set_volume", [s.volume + step]); _calm_until = now + 1.5; return
	elif s.volume > 10 and now > _calm_until - 4.0 and (_hall_hp < 0.35 or (_safe_t < 1.0 and _at_wall > _nerve() * 2.0)):
		_cmd(&"siren", &"cmd_set_volume", [maxi(10, int(s.volume * 0.5 / 10) * 10)]); _calm_until = now + 25; _note("panic")
	# The banner said it: the horde rages, turn it down. A better player does it at once, --deaf never.
	elif Game.horde.rage > 0.0 and not Game.flag("deaf") and skill >= 0.3:
		var low := maxi(20, int(100.0 * (1.0 - Game.horde.rage) / 10) * 10)
		if s.volume > low and now > _heard_t: _cmd(&"siren", &"cmd_set_volume", [low]); _heard_t = now + lerpf(12.0, 4.0, skill); _note("rage")
	elif now < _calm_until: pass
	elif _at_wall > _nerve() * lerpf(3.5, 1.5, skill) and s.volume > 40: _cmd(&"siren", &"cmd_set_volume", [maxi(40, int(s.volume * 0.7 / 10) * 10)]); _calm_until = now + lerpf(12.0, 6.0, skill); _note("overrun")
	elif _crumbling: _cmd(&"siren", &"cmd_set_volume", [maxi(10, s.volume - maxi(30, int(s.volume * 0.15 / 10) * 10))]); _calm_until = now + lerpf(9.0, 5.0, skill); _note("crumble"); _shift_down(); return
	elif _safe_t < 1.0: _cmd(&"siren", &"cmd_set_volume", [maxi(10, s.volume - step)]); _calm_until = now + 12; _note("scratch")
	elif s.volume < s.cap() and _lit(): _cmd(&"siren", &"cmd_set_volume", [s.volume + step]); _calm_until = now + 1.5; return
	elif s.volume < s.cap() and _at_wall < _nerve() and Game.horde.alive_count < _capacity() and now - _push_t > 15.0:
		_cmd(&"siren", &"cmd_set_volume", [s.volume + step]); _calm_until = now + lerpf(9.0, 3.0, skill); return
	if _t_tower > 0.0: return
	# One turn of a knob or one purchase at the console every few seconds.
	_t_tower = lerpf(6.0, 3.0, skill)
	var calm := not _crumbling and _safe_t > 20.0 and _at_wall < _nerve()
	if s.unlocked < 5 and not Game.flag("spam") and calm and n >= int([0, 4, 14, 24, 34][s.unlocked] * (1.0 - 0.6 * _green())) and s.volume >= s.cap() * 0.6 and Economy.can_afford(DB.tiers[s.unlocked].unlock): _cmd(&"siren", &"cmd_unlock"); return
	if s.level < 6 and n >= int(s.level * 7 * (1.0 - 0.6 * _green())) and s.volume >= s.cap() * 0.72 and calm and _strength() >= _need() and Economy.can_afford(DB.siren.levels[s.level].cost): _cmd(&"siren", &"cmd_upgrade"); return
	if s.level >= 2 and s.overdrive_cd <= 0.0 and s.overdrive <= 0.0 and _hall_hp > 0.9 and ((calm and n > 15 and now - _push_t > 60.0 and _strength() > _need() * 0.7) if skill > 0.5 else (n >= 4 and randf() < 0.05)): _cmd(&"siren", &"cmd_overdrive"); return
	var want: Array = [[100, 0, 0, 0, 0], [70, 30, 0, 0, 0], [50, 30, 20, 0, 0], [40, 30, 20, 10, 0], [30, 30, 20, 10, 10]][s.unlocked - 1]
	for t in range(4, 0, -1):
		if s.mix[t] >= want[t]: continue
		if t < 3 or (calm and _safe_t > 30.0 and _lost < 1.0): _cmd(&"siren", &"cmd_shift_mix", [t, 10]); _t_tower = 8.0
		break

func _lit() -> bool: return Game.get("dawn") != null and bool(Game.get("dawn").running())
func _shift_down() -> void:
	for t in [4, 3]:
		if Game.siren.mix[t] > 0 and _lost > 6.0: _cmd(&"siren", &"cmd_shift_mix", [t, -10]); return

## How many live zombies the base can be trusted with, by eye.
func _capacity() -> int:
	var sum := 0.0
	for t in Game.build.of_kind("turret"):
		if _active(t): sum += _power(t.data, t.level)
	_power_sum = sum
	return int(120.0 + sum * lerpf(0.30, 0.13, skill))
var _power_sum := 0.0
## Firepower that a careful player wants at each Siren level before saving up for the next big thing.
const NEED: Array[float] = [0.0, 2500.0, 7000.0, 14000.0, 24000.0, 32000.0]
func _strength() -> float: _capacity(); return _power_sum
## A beginner buys the next Siren long before the guns are ready for it.
func _need() -> float: return NEED[Game.siren.level - 1] * lerpf(0.0, 1.3, skill)

static func _power(d: BuildingData, level: int) -> float:
	var t: Dictionary = d.raw.turret
	return float(t.dps[clampi(level - 1, 0, t.dps.size() - 1)]) * (4.0 if t.has("aoe") or t.has("chain") else 1.0 + 0.4 * (TurretRig.lv(t.get("pierce", 1), level) - 1.0))

# ---------------------------------------------------------------- the base

## Near enough to the front to matter.
func _active(b: Building) -> bool:
	if not _canyon(): return true
	var back := b.position.z - Game.build.front()
	if b.data.raw.has("turret"): return back < maxf(10.0, TurretRig.lv(b.data.raw.turret.range, b.level) * 0.8)
	return back < (50.0 if b.data.kind in ["repair", "refinery", "orbital", "amplifier"] else 28.0)
func guns() -> int:
	var n := 0
	for t in Game.build.of_kind("turret"): if _active(t): n += 1
	# Few but tall ones: it moves on as if it had the usual sixty.
	return n if _few == 0 else int(n * 60.0 / _few)
## Things that follow the front are counted there. The rest is counted anywhere.
func _have(id: String) -> int:
	var d := DB.building(id)
	if not (d.kind in ["turret", "barracks", "repair", "overclock", "shield", "ammo", "hazard", "upgrader", "magnet"]): return Game.build.count(id)
	var n := 0
	for b: Building in Game.build.of_kind(d.kind): if b.data.id == id and _active(b): n += 1
	return n

var _swap := false
## 0 from skill 0.7 up, 1 at 0.2: how much of a beginner this is. Beginners read menus, forget to upgrade,
## open every horn they can pay for and answer a full bank with more noise.
func _green() -> float: return clampf((0.7 - skill) / 0.5, 0.0, 1.0)
## One thing a person's hands do in about a second.
func _hand() -> void:
	var beat := lerpf(1.6, 0.9, skill) + _green() * 1.8
	_t_hand = beat
	if _errand == "banner": return  # Both hands are busy out there.
	if _errand != "" or _want_trip(): _shop(); return
	if _rest > 0.0 and not _crumbling: return
	if _build_one():
		_busy = 0.6; _spree += 1
		# Once the base stands, a player builds in short bursts and shoots the rest of the time.
		if _spree >= (14 if guns() < 30 else 8): _spree = 0; _rest = lerpf(12.0, 6.0, skill) * (1.0 if guns() < 30 else 1.8) + _green() * 14.0
	else: _spree = 0; _t_hand = beat * 2.0

func _build_one() -> bool:
	var b := Game.build; var bank := Economy.bank; var n := guns(); var minutes := GameState.run_time / 60.0
	_set_goal(n)
	var calm := _lost < 1.0 and _at_wall < _nerve() and _safe_t > 10.0
	if (_lost < 2.0 and _strength() >= _need()) and _raise_sun(): return true
	# Ground first: a missing wall or relay is worth more than another gun.
	if n >= 6 and _walls_missing() > (4 if n < 14 else 2) and _wall_up(): return true
	if _count_all("watchtower") >= 4 and bank.usd > 450 and n >= 8 and b.count("refinery") < (1 if minutes < 6 else 2 if minutes < 12 else 4) and _put("refinery"): return true
	if n >= 14 and _refinery_up(): return true
	# Moving the line: one gun down, one gun up.
	_swap = not _swap
	if _swap and calm and n >= 6 and _move_up(): return true
	if _light(): return true
	if calm and _safe_t > 40.0 and GameState.run_time - _push_t > 100.0 and n >= PUSH_GUNS[mini(_ground(), 6)] and _expand(true): return true
	if n >= 14 and calm and _hall_up(): return true
	if n >= 20 and minutes > 20.0 and _crew_up(): return true
	if n >= 6 and randf() < 0.3 and _wall_up(): return true
	if Game.flag("traps") and n >= 4 and randf() < 0.45 and _trap_one(): return true
	var plan := ""
	for step: Array in (RICH if bank.usd > 40000 and n >= 6 else ORDER):
		if DB.building(step[0]) != null and _have(step[0]) < step[1] and _fails.get(step[0], 0) < 3: plan = step[0]; break
	if plan == "": plan = _best_gun()
	if n > 8 and randf() < (0.55 if n < 20 else 0.7) * (1.0 - 0.6 * _green()) and _upgrade_one(): return true
	if plan == "": return _upgrade_one()
	var cost := b.price(plan)
	if Economy.can_afford(cost): return _spare(cost) and _put(plan)
	# Do not stall on rare mats: spend spare coins on something plain.
	if bank.usd > float(cost.get("usd", 0)) * 1.5:
		plan = _best_gun()
		if plan != "": return _put(plan)
	return n > 8 and _upgrade_one()

## --traps: an apron in front of the wall, tar outside and teeth at its foot, from the middle outward. Surrounded has no
## wall, so there it goes along the edge of the base on the side they press hardest. Two pieces for every gun or so.
func _trap_one() -> bool:
	var b := Game.build; var n := 0
	for x: Building in b.of_kind("hazard"): if _active(x) and b.border_distance(x.position) > -8.0: n += 1
	if n >= mini(36, guns() * 2) or _at_wall > _nerve(): return false
	var teeth := "grinder" if Economy.bank.usd > 2500 else "spikes"
	for k in 18:
		for id: String in [teeth, "tar_pit"]:
			var d := DB.building(id); var off := d.size.y * 0.5 + (4.0 if id == "tar_pit" else 0.0)
			if not _spare(b.price(id)): continue
			if _canyon():
				if _try(id, Vector3((k / 2 + 0.5) * 4.0 * (1 if k % 2 == 0 else -1), 0, b.front() - off)): return true
			else:
				var dir := Vector2.from_angle(_side_a + (k / 2) * 0.12 * (1 if k % 2 == 0 else -1)); var r := 12.0
				while r < 130.0 and b.border_distance(Vector3(dir.x * r, 0, dir.y * r)) < off - 1.0: r += 1.0
				if _try(id, Vector3(dir.x * r, 0, dir.y * r)): return true
	return false

## Where the traps lie, seen from the edge of the base, and who stands on them right now.
func _trap_note() -> void:
	var b := Game.build; var h := Game.horde; var at := {}; var on := 0; var near := 0
	for x: Building in b.of_kind("hazard"): var k := "%s %+d" % [x.data.id, roundi(b.border_distance(x.position))]; at[k] = at.get(k, 0) + 1
	for i in h.live.size():
		if h.live[i] != 1: continue
		if h.nav.haz_dps[h.cell[i]] > 0.0: on += 1
		if b.border_distance(Vector3(h.px[i], 0, h.pz[i])) < 8.0: near += 1
	print("BOTTRAP ", at, " on teeth ", on, " within 8 m ", near)

## A Repair Bay at level 2 rebuilds what falls: one of them near the fight is worth it as soon as the money is there.
func _crew_up() -> bool:
	var pick: Building = null
	for x: Building in Game.build.working("repair"):
		if not _active(x): continue
		if x.level >= 2: return false
		pick = x
	if pick == null: return false
	var c := pick.data.upgrade_cost(pick.level)
	if not Economy.can_afford(c) or Game.build.why_not_upgrade(pick) != "": return false
	_cmd(&"build", &"cmd_upgrade", [pick.uid]); return true

func _count_all(id: String) -> int: return Game.build.count(id)

func _put(plan: String) -> bool:
	var b := Game.build; var d := DB.building(plan)
	if _few > 0 and d.kind in ["turret", "barracks"] and RunScore.guns_now() >= _few: _fails[plan] = 9; return false
	if not _spare(b.price(plan)): return false
	if _canyon() and d.kind == "hazard":
		for x: float in [0.0, -12.0, 12.0, -24.0, 24.0]:
			if _try(plan, Vector3(x, 0, b.front() - d.size.y * 0.5)): return true  # Against the outside of the wall.
	elif not _canyon() and plan != "amplifier":
		# An outpost without guns is a gift: six for every relay before the village gets more.
		if d.kind == "turret" and TurretRig.lv(d.raw.turret.range, 1) < 60.0:
			for o: Building in b.of_kind("relay"):
				if b.in_radius(o.position, 18.0, "turret").size() >= 6: continue
				var out := b.outward(o.position)
				for ring: float in [6.0, 10.0, 14.0]:
					for a: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1]:
						if _try(plan, o.position + out.rotated(Vector3.UP, a) * ring): return true
		for at in _spots:
			if at.length() > 110.0: break
			if _try(plan, at): return true
	elif plan == "amplifier":
		for k in 12:
			if _try(plan, Vector3(11, 0, -8) + Vector3(randf_range(-11, 11), 0, randf_range(-11, 11))): return true
	else:
		var list := _spots if d.kind == "turret" or ROW.has(plan) else _back; var from: int = ROW.get(plan, 0) * 20 if list == _spots else 0
		for i in range(from, list.size()):
			if _try(plan, list[i]): return true
			if list == _spots and d.kind == "turret" and list[i].z - b.front() > TurretRig.lv(d.raw.turret.range, 1) * 0.7: break
	_fails[plan] = _fails.get(plan, 0) + 1
	return false

func _try(id: String, at: Vector3) -> bool:
	# The middle of the last line is kept free for the engine.
	if _canyon() and id != "dawn_engine" and Game.build.front() <= Terrain.FRONT_MAX + 6.0 and absf(at.x) < 7.0 and absf(at.z - Game.build.front() - 18.0) < 8.0 and _sun() == null: return false
	var pos := Game.build.snap(at, id, 0)
	if Game.build.why_not(id, pos, 0) != "": return false
	_cmd(&"build", &"cmd_place", [id, pos, 0]); return true

static func _worth(c: Dictionary) -> float: return float(c.get("usd", 0))

## The best gun for the money. The richer the village, the less the price matters.
func _best_gun() -> String:
	var best := ""; var top := 0.0
	for id: String in ["watchtower", "gatling", "flamer", "frost", "railsniper", "mortar", "tesla", "artillery", "laser"]:
		var c := Game.build.price(id)
		if _fails.get(id, 0) >= 3 or not _spare(c): continue
		var score := _power(DB.building(id), 1) / (_worth(c) + float(Economy.bank.usd) * 0.03 + 50.0)
		if score > top: top = score; best = id
	return best

## Cheapest upgrade first, but only for things that still see the fight.
func _upgrade_one() -> bool:
	var best: Building = null; var low := INF
	for u in Game.build.buildings:
		var x: Building = Game.build.buildings[u]
		# Past the last model there are endless levels: only for a village that has already won its sun.
		var top: int = x.data.top_level() if _lit() and x.data.has_method("top_level") else x.data.max_level()
		if x.level >= top or x.data.id in ["siren", "town_hall", "dawn_engine"] or not _active(x): continue
		if x.data.id == "wood_wall" and absf(x.position.x) < LOW * 2.0: continue
		var c := x.data.upgrade_cost(x.level); var w := _worth(c)
		if x.data.raw.has("turret"): w /= 1.0 + _power(x.data, x.level) / 400.0
		elif BuildSystem.is_wall(x.data): w *= 6.0
		if w < low and _spare(c): low = w; best = x
	if best == null: return false
	_cmd(&"build", &"cmd_upgrade", [best.uid]); return true

func _hall_up() -> bool:
	var h := Game.build.town_hall
	if h == null or h.level >= h.data.max_level(): return false
	var c := h.data.upgrade_cost(h.level)
	if Economy.bank.usd < float(c.usd) * 1.5 or not _spare(c): return false
	_cmd(&"build", &"cmd_upgrade", [h.uid]); return true

func _refinery_up() -> bool:
	for r: Building in Game.build.working("refinery"):
		var c := r.data.upgrade_cost(r.level) if r.level < r.data.max_level() else {}
		if not c.is_empty() and Economy.bank.usd > float(c.usd) * 2.0 and _spare(c): _cmd(&"build", &"cmd_upgrade", [r.uid]); return true
	return false

## How many pushes the front line stands for.
func _ground() -> int: return int((Terrain.FRONT - Game.build.front() + 4.0) / 21.0) if _canyon() else Game.build.count("relay")

# The Dawn Engine: the machine that turns the run around. Everything else waits for it once it is possible.
func _sun() -> Building:
	var l := Game.build.of_kind("dawn")
	return l[0] if not l.is_empty() else null
func _sun_open() -> bool:
	if DB.building("dawn_engine") == null or Game.siren.level < 4: return false
	return not _canyon() or Game.build.front() <= Terrain.FRONT_MAX + 6.0
## What the next stage costs, {} when there is nothing to raise.
func _sun_cost() -> Dictionary:
	var e := _sun()
	if e == null: return Game.build.price("dawn_engine") if _sun_open() else {}
	return {} if e.level >= 5 or (e.level == 4 and Game.siren.level < 5) else e.data.upgrade_cost(e.level)
func _raise_sun() -> bool:
	var c := _sun_cost(); var b := Game.build; var e := _sun()
	if e and e.level >= 5:  # Lit. It keeps taking levels, and nothing else is worth more to a rich village.
		var more := e.data.upgrade_cost(e.level)
		if more.is_empty() or b.why_not_upgrade(e) != "" or float(Economy.bank.usd) < float(more.get("usd", 0)) * 1.3 or not _spare(more): return false
		_cmd(&"build", &"cmd_upgrade", [e.uid]); return true
	if c.is_empty() or not Economy.can_afford(c): return false
	if e: _cmd(&"build", &"cmd_upgrade", [e.uid]); return true
	if not _canyon():
		for at in _spots:
			if at.length() > 60.0 and _try("dawn_engine", at): return true
		return false
	for x: float in [0.0, 12.0, -12.0, 24.0, -24.0]:
		for z: float in [18.0, 14.0, 22.0, 26.0, 30.0]:
			if _try("dawn_engine", Vector3(x, 0, b.front() + z)): return true
	for o in b.in_radius(Vector3(0, 0, b.front() + 18.0), 9.0):
		if not o.data.preplaced: _cmd(&"build", &"cmd_sell", [o.uid]); return true
	return false
var _sun_wait := 0.0
## A full lens: walk over and pull the lever.
var _was_lit := false
func _loose(dt: float) -> void:
	if _lit() != _was_lit:
		_was_lit = not _was_lit; print("BOT DAWN %s at %.1f s, kills %d" % ["lit" if _was_lit else "out", GameState.run_time, GameState.kills])
		if _was_lit and not Game.flag("no_feed"): _cmd(&"auto", &"cmd_treasury", ["feed", 1])
	var d: Variant = Game.get("dawn")
	if d == null or not d.ready_to_fire(): _sun_wait = 0.0; return
	_sun_wait += dt
	if _sun_wait > 5.0 and _busy <= 0.0: _sun_wait = 0.0; _busy = 1.0; _cmd(&"dawn", &"cmd_fire")

## Guns the front has left behind are sold and set up again further north.
func _move_up() -> bool:
	var b := Game.build
	if not _canyon(): return false
	for kind: String in ["turret", "barracks", "overclock", "repair", "shield", "ammo", "magnet", "upgrader"]:
		for x: Building in b.of_kind(kind):
			if not _active(x) and x.position.z > b.front() + 20.0: _cmd(&"build", &"cmd_sell", [x.uid]); return true
	return false

## Canyon: the next zone is held by enemy banners. Go out and tear them down, one after the other, then plant the relay.
var _tear := 0.0; var _raid_rest := 0.0
func _start_raid(line: float) -> bool:
	var o: Objectives = Game.objectives
	if o == null or o.held_line() < line - 6.0 or GameState.run_time < _raid_rest or not Game.player.can_act() or Game.player.hp < Game.player.max_hp * 0.8: return false
	_errand = "banner"; _tear = 0.0; print("BOT RAID %s at %.0f s" % [o.zone_name(), GameState.run_time]); return true
func _raid(here: Vector2, dt: float) -> Vector2:
	var o: Objectives = Game.objectives; var best := {}; var bd := INF; var p := Game.player
	for q: Dictionary in o.items.values():
		var d := Vector2(q.pos.x, q.pos.z).distance_to(here)
		if q.zone == o.next_zone() and d < bd: bd = d; best = q
	# Nothing left to do, or things go wrong: home again, and another try in a while.
	if best.is_empty() or p.downed or p.hp < p.max_hp * 0.35 or _alarmed():
		print("BOT RAID over at %.0f s, %d zones, %d banners left" % [GameState.run_time, o.taken, o.banners_left()])
		_errand = ""; _raid_rest = GameState.run_time + (0.0 if best.is_empty() else 25.0); return here
	_tear = _tear + dt if bd < 3.8 else 0.0
	if _tear > float(Objectives.cfg().hold.banner): _tear = 0.0; _cmd(&"objectives", &"cmd_take", [best.uid])
	return Vector2(best.pos.x, best.pos.z) if bd > 2.5 else here

## Canyon: machines need power, so both halves of the line get a relay of their own.
func _light() -> bool:
	var b := Game.build
	if not _canyon() or b.front() > b.home_line() - 4.0 or not _spare(b.price("relay")): return false
	for x: float in [-24.0, 24.0]:
		if b.powered_at(Vector3(x, 0, b.front() + 7.0)): continue
		for dx: float in [0.0, 5.0, -5.0, 10.0, -10.0]:
			for z: float in [9.0, 14.0, 5.0]: if _try("relay", Vector3(x + dx, 0, b.front() + z)): return true
	return false

## One relay just ahead of the line. A second one stands beside it, so losing one does not lose the ground.
func _expand(push: bool) -> bool:
	if not _canyon(): return _bubble()
	var b := Game.build; var line := b.front()
	if line <= Terrain.FRONT_MAX + 1.0 or not _spare(b.price("relay")): return false
	if _start_raid(line): return false
	for x: float in [22.0, -22.0, 17.0, -17.0, 27.0, -27.0, 12.0, -12.0, 7.0, -7.0]:
		if _try("relay", Vector3(x, 0, line - 7.0)):
			if push:
				_pushes += 1; _push_t = GameState.run_time
				# Less noise while the hammers move north.
				_cmd(&"siren", &"cmd_set_volume", [maxi(10, int(Game.siren.volume * 0.85 / 10) * 10)])
			return true
	return false

## Surrounded: a relay wherever the border is nearest, up to ten of them.
func _bubble() -> bool:
	var b := Game.build
	if b.count("relay") >= 10 or not _spare(b.price("relay")): return false
	for at in _spots:
		if at.length() < 30.0 or b.border_distance(at) < 14.0: continue
		if at.length() > 110.0: break
		# Four relays around the village, then one long arm toward the hills.
		if b.count("relay") >= 4 and at.normalized().dot(Vector3.FORWARD) < 0.9: continue
		if _try("relay", at): _pushes += 1; _push_t = GameState.run_time; return true
	return false

func _wall_id() -> String:
	if Economy.bank.usd > 400000: return "titan_wall"
	return "steel_wall" if Economy.bank.usd > 12000 else "wood_wall"
func _wall_z() -> float: return Game.build.front() + 2.0
func _walls_missing() -> int:
	if not _canyon(): return 0
	var n := 0; var z := _wall_z()
	for k in 22:
		var b := Game.build.building_at(Vector3((k / 2 + 0.5) * 4.0 * (1 if k % 2 == 0 else -1), 0, z), 0.6)
		if b == null: n += 1
	return n

## A row of walls along the front. A rich village swaps old timber for better stuff.
func _wall_up() -> bool:
	if not _canyon(): return false
	var b := Game.build; var id := _wall_id(); var z := _wall_z()
	if not _spare(b.price(id)): return false
	for k in 22:
		if _try("wood_wall" if k < LOW else id, Vector3((k / 2 + 0.5) * 4.0 * (1 if k % 2 == 0 else -1), 0, z)): return true
	if id == "wood_wall" or _at_wall > 3: return false
	for w: Building in b.of_kind("wall"):
		if w.data.cost.usd < DB.building(id).cost.usd and absf(w.position.z - z) < 3.0 and absf(w.position.x) > LOW * 2.0: _cmd(&"build", &"cmd_sell", [w.uid]); return true
	return false

# ---------------------------------------------------------------- saving and shopping

## Nothing reaching the hall at this dial? Then save for the next horn or Siren level, as a person would.
func _set_goal(n: int) -> void:
	var s := Game.siren
	# Guns come first: no saving while the line is thin or falling.
	if _alarmed() or _lost > 1.0 or _at_wall > 6 or _strength() < _need(): return
	_strong = _power_sum > _need() * 1.6
	_goal_cost = _sun_cost()
	if _goal_cost.is_empty() and _safe_t > 45.0 and s.volume >= s.cap() * 0.7 and n >= 10 + 5 * mini(4, _ground()):
		if s.unlocked < 5 and s.level >= s.unlocked: _goal_cost = DB.tiers[s.unlocked].unlock
		elif s.level < 6: _goal_cost = DB.siren.levels[s.level].cost
		elif _lit() and "railgun" in Game.player.weapons.owned: _goal_cost = DB.weapon("railgun").upgrade_cost(Game.player.weapons.level("railgun"))
	# A scare in the middle does not empty the piggy bank: only a new goal starts it over.
	if not _goal_cost.is_empty() and str(_goal_cost) != _goal_key: _goal_key = str(_goal_cost); _saved_from = float(Economy.total_earned.usd)
var _goal_key := ""; var _strong := false

## Buying this must leave the savings alone: half of what came in (nearly all of it once the base is well ahead) since the goal was set, and its rare mats.
func _spare(cost: Dictionary) -> bool:
	if not Economy.can_afford(cost): return false
	if _goal_cost.is_empty(): return true
	var keep := minf(float(_goal_cost.get("usd", 0)), (float(Economy.total_earned.usd) - _saved_from) * (0.9 if _strong else 0.5))
	if float(Economy.bank.usd) - float(cost.get("usd", 0)) < keep: return false
	return true

## Next thing to buy at the Armory: ["gun"|"mark"|"gear", id], or [] for nothing yet.
func _next_buy() -> Array:
	var w := Game.player.weapons; var n := guns(); var usd := float(Economy.bank.usd)
	var share := 0.9 if n < 8 else 0.45
	if n >= 8 and _next_gear("magnet", 0.5): return ["gear", "magnet"]
	for id in PATH:
		if id in w.owned or PATH.find(w.current_id()) > PATH.find(id): continue
		if n >= 2 + PATH.find(id) * 4 and (id != "railgun" or _lit()) and usd * share >= float(DB.weapon(id).cost.get("usd", 0)) and (_spare(DB.weapon(id).cost) or (Economy.can_afford(DB.weapon(id).cost) and float(DB.weapon(id).cost.usd) < float(_goal_cost.get("usd", 0)) * 0.3)): return ["gun", id]
		break
	if w.has_method("next_cost"):
		var c: Dictionary = w.next_cost(w.current_id())
		if not c.is_empty() and n >= 4 and usd * (0.5 if n < 12 else 1.0 if _lit() else 0.6) >= float(c.get("usd", 0)) and (_spare(c) or str(c) == _goal_key or (Economy.can_afford(c) and float(c.get("usd", 0)) < float(_goal_cost.get("usd", 0)) * 0.3)): return ["mark", w.current_id()]
	for slot: String in ["gloves", "vest", "boots", "magnet"]:
		if n >= 6 and _next_gear(slot, 0.3): return ["gear", slot]
	return []

func _next_gear(slot: String, share: float) -> bool:
	var lv: int = Game.player.gear[slot]
	return lv < 3 and float(Economy.bank.usd) * share > float(DB.gear[slot][lv].cost.get("usd", 0)) and _spare(DB.gear[slot][lv].cost)

func _remote() -> bool: return Game.player.gear.magnet >= 3
func _want_trip() -> bool:
	if _t_shop > 0.0 or _crumbling or _at_wall > _nerve() or not Game.player.can_act(): return false
	_t_shop = 5.0
	if _next_buy().is_empty(): return false
	_errand = "armory"; _since_errand = 0.0; return true
var _since_errand := 0.0

func _shop() -> void:
	var p := Game.player
	if _crumbling and not _remote(): _errand = ""; _t_shop = 20.0; return
	if not _remote() and Vector2(p.global_position.x + 11.0, p.global_position.z + 6.0).length() > 9.5:
		# Still walking. Nobody needs longer than this for 100 m; a bot caught between two turrets does.
		if _since_errand > 22.0 and p.can_act(): _since_errand = 0.0; p.teleport(Game.build.open_spot(Vector3(-11, 0, 0)) + Vector3.UP * 0.2)
		return
	var buy := _next_buy(); _busy = 1.0
	if buy.is_empty(): _errand = ""; _t_shop = lerpf(60.0, 25.0, skill); return
	_tally["$" + str(buy[1])] = _tally.get("$" + str(buy[1]), 0) + 1
	match buy[0]:
		"gun": p.weapons.buy(buy[1])
		"mark": p.weapons.upgrade(buy[1])
		"gear": p.buy_gear(buy[1])

# ---------------------------------------------------------------- snapshots

func _save_snap(path: String) -> void:
	var s := Game.siren; var w := Game.player.weapons; var marks := {}
	for id in w.owned: marks[id] = w.level(id) if w.has_method("level") else 1
	var d := {"kills": GameState.kills, "time": GameState.run_time, "bank": Economy.bank, "earned": Economy.total_earned, "build": Game.build.net_state(),
		"siren": [s.volume, s.level, s.mix, s.unlocked], "guns": w.owned, "gun": w.current_id(), "marks": marks, "gear": Game.player.gear, "pushes": _pushes, "boons": Game.boons.net_state()}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f: f.store_var(d)

func _load_snap(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: push_error("BOT cannot open " + path); return
	var d: Dictionary = f.get_var(); var me := Net.my_id()
	GameState.kills = d.kills; GameState.run_time = d.time; _snap_n = int(d.time / 300.0)
	while GameState._next_ms < GameState.boss_count() and GameState.kills >= GameState.boss_at(GameState._next_ms): GameState._next_ms += 1
	Economy.bank = d.bank; Economy.total_earned = d.earned
	if d.has("boons"): Game.boons.net_apply(d.boons)
	else: while Game.boons.next < Boons.CARDS_AT.size() and GameState.xp >= Boons.at(Game.boons.next): Game.boons.next += 1
	Game.siren.ev_level(d.siren[1]); Game.siren.ev_unlocked(d.siren[3]); Game.siren.ev_mix(d.siren[2])
	Game.build.net_apply(d.build)
	var l: Dictionary = Game.gadgets.loadout(me)
	for id: String in d.guns:
		if not id in l.weapons: l.weapons.append(id)
		Game.player.weapons.give(id)
		if Game.gadgets.has_method("ev_upgraded") and int(d.marks[id]) > 1: Game.gadgets.ev_upgraded(me, id, d.marks[id])
	for slot: String in d.gear: l.gear[slot] = d.gear[slot]; Game.player.set_gear(slot, d.gear[slot])
	Game.player.weapons.equip(DB.weapon(d.gun).slot, d.gun)
	_pushes = d.pushes; _n_built = Game.build.buildings.size()
	Game.siren.ev_volume(maxi(10, int(d.siren[0] * 0.6 / 10) * 10)); Game.director.known = float(d.siren[0])
	Game.player.teleport(Vector3(0, 1, Game.build.front() + 9.0 if _canyon() else -9.0))

## Kills that a player's own shot finished, over everything the horde has lost.
## Exact: every kill is one zombie and knows who made it.
func _gun_kills() -> int: return int(Game.horde.kills_by[HordeManager.Src.PLAYER])

func _log() -> void:
	var s := Game.siren; var bank := Economy.bank; var b := Game.build; var w := Game.player.weapons
	var hall: Building = b.town_hall; var mine := _gun_kills()
	var row := [int(GameState.run_time), GameState.kills, "%.1f" % GameState.kps, s.volume, int(s.effective()), s.level, "/".join(Array(s.mix).map(func(x): return str(x))), Game.horde.alive_count, bank.usd, 0, 0, 0, Economy.total_earned.usd, b.buildings.size(), b.of_kind("turret").size(), "%.2f" % (hall.hp / hall.max_hp() if hall else 0.0), w.current_id(), int(Game.player.hp), "%.2f" % Game.horde.sim_ms, Engine.get_frames_per_second(), get_tree().get_node_count(), int(b.front()) if _canyon() else -int(b.count("relay")), mine, _at_wall, w.level(w.current_id()) if w.has_method("level") else 1]
	var auto: Variant = Game.get("auto"); var hype: Variant = Game.get("hype"); var big: BigEnemy = Game.bosses.colossus if Game.bosses else null
	row.append_array([_downs, "".join(auto.jobs().map(func(j: Dictionary) -> String: return "1" if j.on else "0")) if auto else "-", "%.2f" % (hype.value if hype else 0.0), "%.2f" % (big.hp / big.max_hp if big and is_instance_valid(big) else 0.0), "%.2f" % float(Game.director.flood), _gone, _again, int(_dark), hall.level if hall else 0, int(GameState.xp), Game.boons.level if Game.boons else 1, GameState.peak_guns, int(Records.current().score)])
	var line := ",".join(row.map(func(x): return str(x)))
	if log_file: log_file.store_line(line); log_file.flush()
	if int(GameState.run_time) % 60 < 10:
		print("BOT ", line)
		var have := {}; var lv := 0; var n := 0
		for u in b.buildings: have[b.buildings[u].data.id] = have.get(b.buildings[u].data.id, 0) + 1
		for t in b.of_kind("turret"): lv += t.level; n += 1
		print("BOTBUY ", _tally, " HAVE ", have, " fails ", _fails, " save ", _goal_cost, " lost %.1f power %d guns %d avglv %.1f by %s" % [_lost, _strength(), guns(), lv / maxf(1, n), Game.horde.kills_by]); _tally = {}
		if Game.flag("traps"): _trap_note()
