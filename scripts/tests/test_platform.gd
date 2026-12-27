extends PlayKit
## The Lookout Platform: climbed on foot from any side, a deck above the turrets, rows that join, and zombeans that pull it down.
func face(f: Vector3) -> void: p.bot_look(atan2(-f.x, -f.z), 0.0)
func play() -> void:
	BuildSystem.homes = false; await fresh(); rich(); wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); p.max_hp = 1e7; p.hp = 1e7
	var spot := ground(0, 18); p.teleport(ground(12, 18)); await steps(3); cmd(&"build", &"cmd_place", ["platform", b.snap(spot, "platform", 0), 0]); await secs(0.8)
	check(b.count("platform") == 1, "bought and built (%s)" % b.why_not("platform", b.snap(spot, "platform", 0), 0)); if b.count("platform") == 0: return
	var x: Building = b.of_kind("platform")[0]; var at := x.position; var low := DB.building("gatling").h
	check(b.powered_at(at) or not BuildSystem.thirsty(x.data), "it needs no relay"); check(x.height() + 1.6 > DB.building("railsniper").h and x.height() > low * 2.0, "eyes above every turret but the giant Laser")
	for k in 4:
		var way := Vector3(0, 0, 1).rotated(Vector3.UP, k * PI * 0.5); p.teleport(at + way * 5.0 + Vector3.UP * 0.2); face(-way); p.bot_move(Vector2(0, -1)); var up := await until(func() -> bool: return p.is_on_floor() and p.global_position.y > at.y + x.height() - 0.2, 5.0)
		p.bot_move(Vector2.ZERO); await secs(0.5); check(up and p.global_position.y > at.y + x.height() - 0.2 and absf(p.global_position.x - at.x) < 2.1 and absf(p.global_position.z - at.z) < 2.1, "side %d: up the ladder and standing on the deck (%s)" % [k, p.global_position - at])
	# Beside the ladder it is a wall.
	p.teleport(at + Vector3(1.6, 0.2, 4.0)); face(Vector3(0, 0, -1)); p.bot_move(Vector2(0, -1)); await secs(1.5); check(p.global_position.y < at.y + 1.0, "next to the ladder nobody floats up"); p.bot_move(Vector2.ZERO)
	p.teleport(at + Vector3(0, 0.2, 4.0)); p.bot_move(Vector2(0, -1)); await secs(0.9); p.bot_move(Vector2.ZERO); await secs(1.2); check(p.global_position.y < at.y + 0.6, "let go half way and you are down again")
	p.teleport(at + Vector3(1.2, 0.2, 4.0)); p.bot_move(Vector2(0, -1)); await secs(0.8); p.bot_move(Vector2.ZERO); check(absf(p.global_position.z - at.z) < 2.0 and p.global_position.y < at.y + 1.0, "you can walk in under the deck")
	# Two of them are one deck.
	cmd(&"build", &"cmd_place", ["platform", at + Vector3(4, 0, 0), 0]); await secs(0.6); check(b.count("platform") == 2, "a second one fits right beside it"); p.teleport(at + Vector3(0, x.height() + 0.2, 0)); await secs(0.3); face(Vector3(1, 0, 0)); p.bot_move(Vector2(0, -1)); await secs(0.8); p.bot_move(Vector2.ZERO)
	check(p.global_position.x > at.x + 2.5 and p.global_position.y > at.y + x.height() - 0.2, "you walk across without falling (%s)" % (p.global_position - at)); await secs(0.4)
	# Up there you are not safe for ever.
	p.teleport(at + Vector3(0, x.height() + 0.2, 0)); wake(true)
	for k in 40: h.spawn(0, at.x - 10.0 - (k % 8), at.z - 6.0 + k * 0.3)
	var hurt := await until(func() -> bool: return x.dead or x.hp < x.max_hp() * 0.8, 25.0); check(hurt, "zombeans go for the platform you stand on"); h.clear()
	b.damage(x.uid, 1e6); await secs(1.5); check(b.count("platform") == 1 and p.global_position.y < at.y + 1.0, "when it falls you fall with it, unhurt")
