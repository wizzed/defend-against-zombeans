extends PlayKit
## No free salvage: with the Siren off a pack digs itself out around whoever takes something, on both maps.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_salvage.tscn -- --test [--map=ring]
func told(t: String) -> bool: return Game.hud.messages.recent.any(func(r: Array) -> bool: return String(r[0]).contains(t))
func pile(res: String, inside := false) -> int:
	for i in Game.terrain.nodes.size():
		var n: Dictionary = Game.terrain.nodes[i]
		if n.res == res and not n.taken and (b.border_distance(n.pos) <= 0.0) == inside and Game.objectives.use_target(n.pos + Vector3(2, 0, 0), "E").is_empty(): return i
	return -1
func go(at: Vector3) -> void: p.teleport(at + Vector3(2.0, 0.4, 0)); await secs(0.3)

func play() -> void:
	await fresh(); p.max_hp = 1e8; p.hp = 1e8
	check(s.volume == 0 and s.relaxed and h.alive_count == 0, "the Siren is off and nobody is about")
	var t := Game.terrain; var n := pile("scr"); await go(t.nodes[n].pos); note("at the pile: %s, %.1f m" % [p._target, p.global_position.distance_to(t.nodes[n].pos)]); var had := h.alive_count
	p.bot_hold("interact", true); await secs(1.2); check(not t.nodes[n].taken, "a pile takes a moment"); await secs(1.2); p.bot_hold("interact", false)
	check(t.nodes[n].taken, "then it is taken")
	var near := h.in_radius(t.nodes[n].pos, 14.0).size(); check(near >= 5 and h.alive_count - had >= 5, "a pack comes out of the ground around it: %d" % near)
	check(told("That was loud"), "the player is told"); check(s.danger >= 0.19 and s.outing() >= 10, "the Siren rises by itself: %d%%, danger %.2f" % [s.volume, s.danger])
	var hp := p.hp; check(await until(func() -> bool: return p.hp < hp, 12.0), "and they bite")
	# One after another gets worse.
	var first := Ambush.size_of("scr"); s.stirred_up(0.6); check(Ambush.size_of("scr") > first, "the more noise, the more of them: %d, then %d" % [first, Ambush.size_of("scr")])
	s.level = 6; check(Ambush.size_of("hrt") > 60 and Ambush.size_of("hrt") <= Ambush.MOST, "an altar late in the game: %d" % Ambush.size_of("hrt")); s.level = 1
	# Sleepers.
	h.clear(); await go(Vector3(0, 0, 14)); await until(func() -> bool: return s.relaxed and s.danger == 0.0, 40.0); Game.director.process_mode = PROCESS_MODE_DISABLED
	n = pile("cor"); var at: Vector3 = t.nodes[n].pos; var q := at + (Vector3(0, 0, 34) if Terrain.canyon() else -at.normalized() * 34.0); var id := h.spawn(0, q.x, q.z); await steps(4)
	cmd(&"terrain", &"cmd_harvest", [n]); check(not t.nodes[n].taken, "nobody salvages from afar")
	p.teleport(at + Vector3(2, 0.4, 0)); cmd(&"terrain", &"cmd_harvest", [n]); await steps(3); check(t.nodes[n].taken and h.awake(id), "sleepers 34 m away wake up (taken %s, live %d, wake %.1f, relaxed %s)" % [t.nodes[n].taken, h.live[id], h.wake_t[id], h.relaxed])
	# On own land as well.
	h.clear(); n = pile("scr", true)
	if n < 0: n = pile("scr"); note("no pile on own land at the start")
	var c := h.alive_count; Ambush.spring("scr", t.nodes[n].pos); check(h.alive_count - c >= 4, "own land is no shelter: %d" % (h.alive_count - c))
	# Wrecks and supply drops too, what one has dropped not.
	h.clear(); check(Ambush.spring("wreck", at) >= 6 and Ambush.spring("crate", at) >= 6 and Ambush.spring("bag", at) == 0 and Ambush.spring("banner", at) == 0, "wrecks and drops as well, not what you dropped")
	# Coins off the grass out there ride on the back as well.
	h.clear(); GameState.phase = GameState.Phase.PLAYING; Game.loot.process_mode = PROCESS_MODE_INHERIT
	p.teleport(Vector3(0, 0.4, 14)); await secs(0.6); for i in LootManager.MAX: Game.loot._release(i)
	var o := Game.objectives; var bank: int = Economy.bank.usd
	Game.loot.drop(p.global_position + Vector3(2, 0, 0), "usd", 50); await secs(1.6); check(Economy.bank.usd == bank + 50 and o.load_of(1).is_empty(), "picked up at home: banked at once (%d)" % (Economy.bank.usd - bank))
	h.clear(); at = t.nodes[pile("cor")].pos; await go(at); h.clear(); Game.loot.drop(p.global_position + Vector3(2, 0, 0), "usd", 70); await secs(1.6)
	check(Economy.bank.usd == bank + 50 and int(o.load_of(1).get("usd", 0)) == 70, "picked up outside: on the back (%s)" % o.load_of(1)); check(told("counts once you are home"), "and the player is told")
	Game.loot.drop(p.global_position + Vector3(2, 0, 0), "usd", 30); await secs(1.6); check(int(o.load_of(1).get("usd", 0)) == 100, "it adds up"); check(Game.hud.outside.visible and Game.hud.outside._had == 100, "the card on screen says so: %d" % Game.hud.outside._had)
	p.teleport(Vector3(0, 0.4, 14)); await secs(0.8); check(Economy.bank.usd == bank + 150 and o.load_of(1).is_empty(), "home: all of it is banked")
	await go(at); h.clear(); Game.loot.drop(p.global_position + Vector3(2, 0, 0), "usd", 40); await secs(1.6); p.max_hp = 100.0; p.hp = 100.0; p.take_damage(500.0, &"hit"); await secs(0.6)
	check(p.downed and o.load_of(1).is_empty() and o.items.values().any(func(x: Dictionary) -> bool: return x.kind == "bag" and x.loot == {"usd": 40}), "going down drops it where you fell")
