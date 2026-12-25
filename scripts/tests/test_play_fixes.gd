extends PlayKit
## Reviewed defects that must stay fixed, one player. Two players: test_play_net.

func play() -> void:
	await fresh(); rich()
	if want("jam"): await _jam()
	if want("armory"): await _armory()
	if want("travel"): await _travel()
	if want("settings"): await _settings()
	if want("pause"): await _pause()

## Silence needs an empty base. Someone 25 m outside does not count, someone at the wall does.
func _jam() -> void:
	await sweep(); wake(); s.volume = 20; var line := b.front() if Terrain.canyon() else -26.0
	var far := Vector3(4, 0, line - 25.0); var near := Vector3(4, 0, line - 2.0); var inside := Vector3(4, 0, line + 6.0)
	if not Terrain.canyon(): while b.border_distance(far) < 24.0: far.z -= 1.0
	if not Terrain.canyon(): while b.border_distance(near) > 3.0: near.z += 1.0
	if not Terrain.canyon(): while b.border_distance(near) < 0.0: near.z -= 1.0
	for q: Array in [[far, false, "25 m outside"], [near, true, "just outside"], [inside, true, "inside the border"]]:
		h.clear(); var at: Vector3 = q[0]; var i := still(0, at.x, at.z); await steps(4); s.volume = 20; cmd(&"siren", &"cmd_set_volume", [0])
		check((s.volume == 20) == q[1] and (s.jam_reason() != "") == q[1], "%s (%.0f m from the border): %s" % [q[2], b.border_distance(h.pos_of(i)), s.jam_reason() if s.jam_reason() != "" else "no jam"])
		h.clear(); s.volume = 20; Game.bosses.spawn_miniboss("hulk", at); await steps(2); var big := Game.bosses.active[0]; big.set_physics_process(false); big.global_position = Vector3(at.x, big.global_position.y, at.z); await steps(2); cmd(&"siren", &"cmd_set_volume", [0])
		check(s.volume == s.cap() / 2 and (not q[1] or s.jam_reason() != ""), "and with a Hulk %s it goes no lower than half (%d, %s)" % [q[2], s.volume, s.jam_reason()])
		Game.bosses.active.erase(big); Game.bosses._bury(big); await steps(2)
	s.volume = 0; h.clear(); wake(false); await sweep()

func _armory() -> void:
	var a := b.of_kind("armory")[0]; var at := a.position; Game.build.damage(a.uid, 1e6); await secs(0.5); check(b.of_kind("armory").is_empty(), "the Armory can be lost")
	rich(); var again := lay("armory", at, 0, 10.0); check(again != null, "and built again (%s)" % (b.why_not("armory", b.snap(at, "armory", 0), 0) if again == null else "ok"))
	if again: p.teleport(again.position + Vector3(0, 0.3, 4.5)); await secs(0.4); p.weapons.buy("pump"); await steps(4); check("pump" in p.weapons.owned, "and it sells guns")
	# Selling something half broken pays half.
	GameState.run_time += 60.0; var w := lay("steel_wall", Vector3(-20, 0, 18)); GameState.run_time += 60.0; var whole: int = b.sell_value(w).usd; w.hp = w.max_hp() * 0.5; var half: int = b.sell_value(w).usd
	check(absf(half - whole * 0.5) <= 1.0 and absf(half / float(w.data.cost.usd) - 0.4) < 0.02, "a wall at half health sells for 40%% of its price ($%d of $%d)" % [half, w.data.cost.usd]); await sweep()

func _travel() -> void:
	await sweep(); rich(); var spot := Vector3(0, 0, Terrain.FRONT - 6.0) if Terrain.canyon() else Vector3(0, 0, 44); var r1 := lay("relay", spot); var r2 := lay("relay", spot + (Vector3(-14, 0, -20) if Terrain.canyon() else Vector3(20, 0, 14)))
	check(r1 != null and r2 != null, "two relays"); p.teleport(hall().position + Vector3(0, 0.3, 8)); await steps(4); Game.hud.open_travel(hall()); await secs(0.4); var t := Game.hud.screen as TravelScreen; check(t._stops.size() == 3, "three stops")
	b.damage(r1.uid, 1e6); await secs(0.6); check(is_instance_valid(t) and t._stops.size() == b.of_kind("relay").size() + 1, "a relay falls while the map is open: %d stops left" % t._stops.size())
	for q in t._stops: check(is_instance_valid(q.b), "each still stands")
	t.go(0); await secs(1.2); Game.hud.close_all(); check(p.global_position.is_finite(), "travelling after that works"); await sweep()
	# E at the hall with no portal standing.
	p.teleport(ground(0, 12)); await steps(4); var was := p.global_position; p._use({"kind": "portal"}); await secs(0.5); check(p.global_position.distance_to(was) < 1.0, "no portal, no jump")

func _settings() -> void:
	var key := "sensitivity"; var was: float = Settings.get_v(key)
	Settings.set_v(key, was * 0.5 + 0.01); Settings.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	var f := ConfigFile.new(); var ok := f.load("user://settings.cfg") == OK; var kept := false
	if ok: for sec in f.get_sections(): for k in f.get_section_keys(sec): if k == key: kept = is_equal_approx(float(f.get_value(sec, k)), was * 0.5 + 0.01)
	check(kept, "%s is on disk the moment the window closes" % key); Settings.set_v(key, was); Settings.save()

func _pause() -> void:
	Game.hud.open_pause(); await get_tree().process_frame; check(get_tree().paused, "alone, the pause menu stops the world")
	Net.online = true; Net.roster[1] = Net._me(1); Net.roster[77] = {"name": "Friend", "color": 1, "ready": true, "slot": 2, "in_run": true}; Net.peers_changed.emit(); check(not get_tree().paused, "a friend joining starts it again")
	Net.roster.clear(); Net.online = false; Net.peers_changed.emit(); Game.hud.close_all(); await get_tree().process_frame; check(not get_tree().paused and not Game.hud.any_open(), "and it closes clean")
