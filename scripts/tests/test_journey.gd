extends PlayKit
## The road of a run: a chapter for every boss, jobs that can be done, ticks that stay, one purse, and it survives a save.
## Both maps: --map=ring or canyon.
var j: Journey

func play() -> void:
	for part: Array in [["road", _road], ["jobs", _jobs], ["next", _next], ["save", _save]]: if want(part[0]): await (part[1] as Callable).call()

func _new() -> void:
	await fresh(); rich(); j = Game.journey; wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); p.max_hp = 1e7; p.hp = 1e7

func _road() -> void:
	await _new(); var was := GameState.goal
	for g in [50_000, 300_000, 1_000_000, 5_000_000]:
		GameState.goal = g; var bad := []; var r := Journey.road(); check(r.size() == GameState.boss_count() + 1, "%s: %d chapters, one for every boss" % [UI.commas(g), r.size()])
		check(r.back() == "last" and r[0] == "wake" and r.all(func(k: String) -> bool: return Journey.cfg().chapters.has(k)), "from the first to the last")
		for k in r.size():
			for q: Array in Journey.chapter(k).jobs:
				var w := Journey.words(q); if w.t == "" or w.g == "" or UI.width(w.t, 25) >= 420.0: bad.append(w.t)
		check(bad.is_empty(), "every job has words that fit %s" % str(bad))
	GameState.goal = was

func _jobs() -> void:
	await _new(); await secs(1.0); check(j.at == 0 and j.got == 0, "a new run starts at the first job")
	for k in 8: var a := k * TAU / 8.0; b.place_free("watchtower", ground(cos(a) * 14.0, 8.0 + sin(a) * 9.0), 0, 1)
	await secs(1.0); check(j.is_done(0) and not j.is_done(1), "eight guns: the first job is done"); check(HudGoal.pick().id == "job0_1", "on to the next: %s" % HudGoal.pick().t)
	for x: Building in b.of_kind("turret").duplicate().slice(0, 5): b.ev_removed(x.uid, false)
	await secs(1.0); check(j.is_done(0), "a job stays done when guns are lost")
	var bank: int = Economy.bank.usd; s.unlocked = 2; s.level = 2; await secs(1.0); var got: int = Economy.bank.usd - bank
	check(j.ready_for_boss() and got > 0, "all three: a purse of $%d" % got); bank = Economy.bank.usd; await secs(2.0); check(Economy.bank.usd == bank, "paid once"); check(HudGoal.pick().id == "fill0", "then: %s, %s" % [HudGoal.pick().t, HudGoal.pick().d])
	GameState.pass_gate(); await secs(1.0); check(j.at == 1 and j.got & 1 == 0 and HudGoal.pick().id == "job1_0", "the boss falls, chapter two: %s" % HudGoal.pick().t)
	check(Game.hud.goal.for_banners() == bool(HudGoal.pick().get("banner", false)) or await until(func() -> bool: return Game.hud.goal.for_banners() == bool(HudGoal.pick().get("banner", false)), 5.0), "banners shine when they are the job")

## Whatever chapter it is, there is always something to do that makes sense.
func _next() -> void:
	await _new(); var was := GameState.goal
	for g in [50_000, 1_000_000, 5_000_000]:
		GameState.goal = g; var said := PackedStringArray()
		for k in Journey.road().size():
			for lv: int in [1, 3, 6]:
				s.level = lv
				for q: Array in Journey.chapter(k).jobs:
					if Journey.met(q) or (q[0] == "siren" and s.level >= DB.siren.levels.size()) or (q[0] == "tier" and s.unlocked >= DB.tiers.size()): continue
					var x := HudGoal._way(q, b, s); if x.t == "" or not x.cost is Dictionary or (x.cost.is_empty() and x.d == "") or x.g == "": said.append("%s at Siren %d: %s" % [q, lv, x])
		check(said.is_empty(), "%s: every job says what to do %s" % [UI.commas(g), str(said)])
	GameState.goal = was

func _save() -> void:
	await _new(); j.ev_road(2, 5, 3, 0); var d := j.net_state(); j.at = 0; j.got = 0; j.paid = 0; j.net_apply(d)
	check(j.at == 2 and j.got == 5 and j.paid == 3 and j._told == 2, "a loaded run and a late friend get the same road, without the news")
	check(Net.snapshot().sys.has(&"journey"), "it is in the snapshot")
