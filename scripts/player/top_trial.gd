class_name TopTrial extends Node
## Trial (branch test/top-down): --try=hulk or --try=colossus starts a run right before that boss, with good guns in hand.
## The two .bat files beside the test build use it, with a save folder of their own.
static func begin() -> void: RunFlow.start(77, 100_000)
func _ready() -> void: _go.call_deferred()
func _go() -> void:
	await get_tree().create_timer(1.5).timeout
	GameState.goal = 100_000  # Bosses are as tough as in a short run: about two minutes for the Colossus.
	var p := Game.player; var g := Game.gadgets; var o := Game.boons; var big := Game.arg("try") == "colossus"
	Game.hud.guide.skip(); Economy.bank = {"usd": 5_000_000}
	var to := 30 if big else 8; GameState.xp = float(Boons.need(to)); o.level = to
	for k in (to - 1) * Boons.PER_LEVEL: p.stats.append(["dmg", "rate", "hp", "speed"][k % 4])
	for s: String in ["vest", "boots"]: p.gear[s] = 3 if big else 1
	for id: String in (["laserchain", "sniper", "plasmasmgs", "revolvers"] if big else ["carbine", "grenadelauncher", "revolvers"]):
		if not id in g.loadout(1).weapons: g.loadout(1).weapons.append(id)
		p.weapons.give(id)
		for k in range(2, 6 if big else 3): g.ev_upgraded(1, id, k)
	var first := "laserchain" if big else "carbine"; p.weapons.equip(DB.weapon(first).slot, first); p.weapons.refill(); p.max_hp = p._max_hp(); p.hp = p.max_hp
	p.teleport(Vector3(0, Game.terrain.height_at(0, -34) + 0.2, -34))
	await get_tree().create_timer(1.0).timeout
	if big: Game.bosses.start_finale()
	else: Game.bosses.spawn_miniboss("hulk", Vector3(0, Game.terrain.height_at(0, -80), -80))
