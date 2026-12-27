extends Node
## What a bean picks at its levels: two different ones per level, none where the boon cards come, and each does what it says.
var bad := 0; var o: Boons; var p: PlayerController
func check(ok: bool, what: String) -> void: print(("PASS  " if ok else "FAIL  ") + what); bad += int(not ok)
func steps(n: int) -> void: for k in n: await get_tree().physics_frame
func pick(id: String) -> bool: var n := p.stats.size(); Net.send_cmd(&"boons", &"cmd_stat", [id]); await steps(1); return p.stats.size() == n + 1
func _ready() -> void:
	Boons.always = true; GameState.reset(5); GameState.goal = 1_000_000; add_child(GameWorld.new()); await steps(3); o = Game.boons; p = Game.player; p.virtual_input = true; Game.hud.guide.off = true; await steps(2)
	check(o.stat_all() == 0 and not await pick("dmg"), "level 1: nothing to pick")
	GameState.xp = Boons.need(2); await steps(3); check(o.level == 2 and StatScreen.left() == 0, "level 2 deals cards, so no picks")
	GameState.xp = Boons.need(3); await steps(3); check(o.level == 3 and StatScreen.left() == 2 and not StatScreen.waiting() or not o.offer.is_empty() or o._busy(), "level 3: two picks, after the cards"); o.next = Boons.CARDS_AT.size(); o.offer.clear(); await steps(2); check(StatScreen.waiting(), "with the cards gone they are there")
	var dmg := p.weapons.damage_mult(); check(await pick("dmg") and is_equal_approx(p.weapons.damage_mult(), dmg * 1.03), "Gun damage: x%.3f" % (p.weapons.damage_mult() / dmg)); check(not await pick("dmg"), "not the same one twice in a level")
	var hp := p.max_hp; p.hp = p.max_hp; check(await pick("hp") and is_equal_approx(p.max_hp, hp * 1.04) and is_equal_approx(p.hp, p.max_hp), "Health: %.0f to %.0f, and filled" % [hp, p.max_hp]); check(StatScreen.left() == 0 and not await pick("rate"), "two and no more")
	GameState.xp = Boons.need(12); await steps(3); var was := [p.move_mult(), Boons.mult(&"gun_rate"), p.weapons.mag_size("carbine"), Boons.plus(&"regen")]
	for id: String in ["speed", "rate", "ammo", "regen"]: check(await pick(id), "picked %s" % id)
	check(p.move_mult() > was[0] and Boons.mult(&"gun_rate") > was[1] and Boons.plus(&"regen") > was[3] and p.weapons.mag_size("carbine") > was[2], "faster, quicker, healing: %.3f %.3f %.3f" % [p.move_mult(), Boons.mult(&"gun_rate"), Boons.plus(&"regen")])
	GameState.xp = Boons.need(30); await steps(3); check(o.stat_all() == 36, "level 30 has brought %d" % o.stat_all()); while StatScreen.left() > 0: await pick("dmg" if p.stats.size() % 2 == 0 else "speed" if p.stats.count("speed") < 20 else "hp")
	check(p.stats.size() == 36 and p.stats.count("speed") <= 20, "all taken: x%.2f damage, x%.2f speed" % [p.weapons.damage_mult(), p.move_mult()])
	var kept := p.save_state(); var full := p.max_hp; p.stats = []; o._sum(); p.save_apply(kept); check(p.stats.size() == 36 and is_equal_approx(p.max_hp, full), "a saved game has them all")
	check((Game.gadgets.loadout(1).stats as Array) == p.stats, "and the host's list says the same"); check(o.stat_left(range(99)) == 0, "never less than none")
	GameState.xp = 0.0; o.level = 1; await steps(3); Economy.add_all(1e6) if Economy.has_method("add_all") else null; var gun := Game.build.place_free("gatling", Game.build.snap(p.global_position + Vector3(6, 0, 0), "gatling", 0)); await steps(40); var rig: TurretRig = Game.turrets._by_uid[gun.uid]; var one := rig.shot; var card := float(InspectCard.facts_of(gun.data, 1, false)[0][1].replace(",", ""))
	GameState.xp = Boons.need(30); await steps(40); check(is_equal_approx(rig.shot / one, 2.45), "a Gatling at level 30 hits x%.2f" % (rig.shot / one)); var now := float(InspectCard.facts_of(gun.data, 1, false)[0][1].replace(",", "")); check(absf(now / card - 2.45) < 0.05, "and its card says so: %.0f, %.0f" % [card, now])
	for k in Boons.STATS.size(): check(ResourceLoader.exists("res://assets/ui/glyphs/%s.png" % Boons.STATS[k][2]), "%s has a picture" % Boons.STATS[k][1])
	print("RESULT %s" % ("OK" if bad == 0 else "BAD (%d failures)" % bad)); get_tree().quit(int(bad > 0))
