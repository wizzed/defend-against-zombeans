extends "res://scripts/tests/test_crew_net.gd"
## Talents with two players: the guest's own ones work, the guest's builder and commander ones do not, the host's work for both.
## Needs --talents. XARGS=--talents tools/pair_test.sh test_talents_net 27855 [ring]
func play() -> void:
	seed(5); host = Game.arg("role", "host") == "host"; await wait(0.3); Talents.load_data()
	Platform.local.garden = {"seeds": 300, "planted": {"tax_day": 2, "head_start": 1, "quick_learner": 3} if host else {"steady_hands": 5, "itchy_finger": 4, "deep_pockets": 4, "tax_day": 5, "night_shift": 1, "longer_road": 2, "quick_learner": 1, "thunderclap": 1, "pilot_light": 3}, "given": {}, "shape": Talents.SHAPE}
	if host:
		check(Net.host_game() == OK, "hosting"); check(await soon(func() -> bool: return Net.roster.size() == 2 and Net.all_ready(), 200.0), "a friend joins"); Net.start_session(4242, 1_000_000)
	else: await _join(); Net.set_ready(true)
	await _arrive(); await meet("in")
	check(is_equal_approx(Boons.mult(&"coins"), 1.03), "coins go by the host's talents: x%.3f" % Boons.mult(&"coins")); check(not Talents.has("night_shift"), "the guest's Night Shift does nothing")
	check(Talents.has("steady_hands") != host and is_equal_approx(Boons.mult(&"gun_damage"), 1.0 if host else 1.1), "guns go by your own: x%.2f" % Boons.mult(&"gun_damage"))
	check(b.of_kind("turret").size() == 1, "one Watchtower for both (%d)" % b.of_kind("turret").size()); check(await soon(func() -> bool: return Talents.used() and GameState.stats.values().any(func(s: Dictionary) -> bool: return float(s.get("grown", 0.0)) > 0.0), 8.0), "both know somebody brought talents")
	if host: check(Boons.room(friend()) >= 1.1 * 1.06 * 1.12 - 0.001 and Boons.room(1) < 1.2, "the host leaves room for them (%.2f)" % Boons.room(friend())); check(Talents.of(friend(), "thunderclap") and not Talents.has("thunderclap"), "and knows of their flowers"); check(is_equal_approx(Boons.gun_of(friend(), "rocketpod") / Boons.gun_of(1, "rocketpod"), 1.1 * 1.12), "their rockets hit harder too")
	check(await soon(func() -> bool: return Boons.top() == 40, 8.0) and is_equal_approx(Boons.mult(&"xp"), 1.15), "the crew has the best of both: up to level %d, x%.2f experience" % [Boons.top(), Boons.mult(&"xp")])
	if host: GameState.xp = Boons.need(40)
	check(await soon(func() -> bool: return Game.boons.level == 40, 8.0), "level %d for both" % Game.boons.level)
	await meet("bye"); await wait(0.5)
