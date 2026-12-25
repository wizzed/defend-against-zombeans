extends PlayKit
## Every gun, gadget and piece of gear: bought at the counter with real money, then used on something.

func play() -> void:
	await fresh(); wake()
	await _carries()
	if Game.arg("only", "") == "carry": return
	var arm := b.of_kind("armory")[0]
	Economy.bank.usd = 100000; p.teleport(ground(60, 60)); await steps(3); p.weapons.buy("pump"); await steps(2); check(not "pump" in p.weapons.owned, "no shopping from across the map")
	p.teleport(arm.position + Vector3(0, 0.3, 4.5)); await steps(3); Economy.bank = {"usd": 1}; p.weapons.buy("pump"); await steps(2); check(not "pump" in p.weapons.owned and Economy.bank.usd == 1, "nor without money")
	for id: String in DB.weapons:
		var w := DB.weapon(id); if id in p.weapons.owned: continue
		h.clear(); Economy.bank = {"usd": int(w.cost.get("usd", 0))}
		p.teleport(arm.position + Vector3(0, 0.3, 4.5)); await steps(2); p.weapons.buy(id); await steps(3)
		check(id in p.weapons.owned and Economy.bank.values().all(func(v: int) -> bool: return v == 0), "%s is bought for exactly its price" % id)
	for id: String in DB.weapons:
		var w := DB.weapon(id); h.clear(); p.teleport(ground(0, 26)); await steps(3)
		p.weapons.equip(w.slot, id); await secs(1.0); var far := 6.0 if w.range < 20.0 else 12.0
	
		# Pellets scatter: one go with a shotgun says little, the mean of three does.
		var goes := 3 if w.pellets > 1 else 1; var total := 0.0; var t0 := 1e5
		for go in goes:
			h.clear(); var ids: Array[int] = []; for k in 5: ids.append(still(1, -0.8 + k * 0.4, 26 + far + k * 0.8, 1e5))
			await steps(3); t0 = minf(t0, h.hp[ids[0]]); var e := 0.0
			while e < 6.0: face(h.pos_of(ids[0]) + Vector3.UP * 0.9); p.bot_fire(w.mode in ["auto", "spray", "arc"] or int(e * 60) % 20 < 6); await get_tree().physics_frame; e += 1.0 / 60.0
			idle(); await secs(1.5); for i in ids: total += 1e5 - h.hp[i] if h.live[i] else 1e5
		total /= goes; check(total > 60.0 and t0 == 1e5, "%s: %.0f damage in 6 s" % [id, total])
	for id: String in DB.gadgets:
		if DB.gadgets[id].get("needs", "") != "" or id in p.weapons.gadgets: continue
		h.clear(); rich(); p.teleport(arm.position + Vector3(0, 0.3, 4.5)); await steps(2); p.weapons.buy_gadget(id); await steps(3); check(id in p.weapons.gadgets, "%s is bought" % id)
		p.teleport(ground(0, 26)); p.bot_look(PI, 0.05); p.weapons.equip(4, id); await secs(0.6); var ids: Array[int] = []; for k in 16: ids.append(still(1, -3 + k % 6, 34 + k / 3, 1e5))
		p.bot_press("fire"); await secs(9.0); var total := 0.0; for i in ids: total += 1e5 - h.hp[i]
		check(p.weapons.gadget_cd(id) > 0.0 or DB.gadgets[id].cd < 9.0, "%s goes on cooldown" % id); check(total > 0.0 or id == "cryomine", "%s: %.0f damage" % [id, total])
	for slot: String in ["vest", "boots", "magnet", "gloves"]:
		p.teleport(arm.position + Vector3(0, 0.3, 4.5)); await steps(2)
		for k in 5: rich(); p.buy_gear(slot); await steps(2)
		check(p.gear[slot] > 0 and DB.gear_item(slot, p.gear[slot] + 1).is_empty(), "%s up to level %d" % [slot, p.gear[slot]])
	check(p.max_hp > 100.0, "the vest adds health (%.0f)" % p.max_hp)
	# A marker whose building is gone tells you so and stays in the pocket.
	h.clear(); rich(); var o := lay("orbital_beacon", Vector3(0, 0, -20)); await secs(0.6); b.damage(o.uid, 1e7); await steps(3); p.weapons._cds.clear(); p.teleport(ground(0, 26)); p.weapons.equip(4, "orbital"); await secs(0.6)
	p.bot_press("fire"); await steps(5); check(p.weapons.gadget_cd("orbital") == 0.0 and Game.gadgets.live.is_empty(), "no beacon, no marker, no wasted cooldown")

## What a strong shot has left over goes on through the crowd, and a weak one leaves nothing.
func _carries() -> void:
	await sweep(); wake(); p.teleport(ground(0, -8)); await steps(4); var line := func() -> Array[int]:
		h.clear(); var out: Array[int] = []
		for k in 8: out.append(still(0, 0.0, -16.0 - 1.5 * k, 20.0))
		return out
	var dead := func(ids: Array[int]) -> int: return ids.filter(func(i: int) -> bool: return h.live[i] != 1 or h.hp[i] <= 0.0).size()
	p.weapons.give("pistol"); p.weapons.equip(2, "pistol"); await steps(4)
	for q: Array in [[20.0, 1], [45.0, 2], [100000.0, 1 + HordeManager.CARRY]]:
		var ids: Array[int] = line.call(); await steps(2); Net.cmd_sender = 1; h._hit_budget.clear()
		var lim := h._hit_limits(1); if lim.is_empty(): check(false, "allowed to shoot"); return
		var had := h.hp[ids[0]]; h.damage(ids[0], q[0], 0, HordeManager.Src.PLAYER, 1); h._carry(Vector3(0, 0, -16), q[0] * h._spare(ids[0], had), p.global_position, 1, 0.0, PackedInt32Array(ids.slice(0, 1)))
		check(dead.call(ids) == q[1], "%.0f damage into a line of 20 health each fells %d" % [q[0], dead.call(ids)])
	h.clear()
