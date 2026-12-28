extends PlayKit
## The log of a game: written while it runs, readable, and nobody's name or address in it.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_run_log.tscn -- --test --runlog [--map=ring]
func play() -> void:
	if Game.flag("map"): GameState.map = StringName(Game.arg("map"))
	for k in RunLog.KEEP + 3: DirAccess.make_dir_recursive_absolute(RunLog.DIR); FileAccess.open(RunLog.DIR + "/2020-01-01_%02d.jsonl" % k, FileAccess.WRITE).store_line("{}")
	await fresh(); rich(); var lg: RunLog = Game.world.get_node("RunLog"); check(lg.path != "" and FileAccess.file_exists(lg.path), "a file of its own: %s" % lg.path.get_file())
	check(DirAccess.get_files_at(RunLog.DIR).size() <= RunLog.KEEP, "%d kept" % DirAccess.get_files_at(RunLog.DIR).size())
	b.place_free("watchtower", ground(6, -20)); p.take_damage(20.0, &"hit"); await secs(6.0)
	p.weapons.fired.emit("pistol"); GameState.kills = 500; Game.bosses.spawn_miniboss("hulk", ground(0, -80)); await secs(4.0)
	var x := Game.bosses.active[0]; x.hold(0.0); x.do_act(&"smash", p.global_position); await secs(2.5)
	h.damage(x.horde_id, 1e12, 0, HordeManager.Src.CHEAT, 1); await secs(1.0); GameState.set_phase(GameState.Phase.DEFEAT); await secs(0.2)
	var rows: Array = []; var text := FileAccess.get_file_as_string(lg.path)
	for l in text.split("\n", false): var d: Variant = JSON.parse_string(l); if d is Dictionary: rows.append(d)
	check(rows.size() == text.split("\n", false).size(), "%d lines, all of them readable" % rows.size())
	var of := func(w: String) -> Array: return rows.filter(func(d: Dictionary) -> bool: return d.what == w)
	check(rows[0].what == "start" and rows[0].has("version") and rows[0].has("seed"), "first how it began")
	var now: Array = of.call("now"); check(now.size() >= 4 and now.any(func(d: Dictionary) -> bool: return d.has("boss")) and now.any(func(d: Dictionary) -> bool: return d.hurt > 5.0) and now[0].has("gun"), "%d samples, the boss and the damage among them" % now.size())
	check(of.call("built").size() >= 1 and of.call("boss").size() == 1 and of.call("act").size() >= 1 and of.call("boss_down").size() == 1, "buildings, the boss, its attacks and its end (%s)" % [["built", "boss", "act", "boss_down"].map(func(w: String) -> int: return of.call(w).size())])
	check(of.call("end").size() == 1 and of.call("end")[0].how == "DEFEAT", "last how it ended")
	var ip := RegEx.create_from_string("\\d+\\.\\d+\\.\\d+\\.\\d+"); check(ip.search(text) == null and not ("\"name\"" in text) and (str(Settings.get_v("name")) == "" or not str(Settings.get_v("name")) in text), "no names, no addresses")
