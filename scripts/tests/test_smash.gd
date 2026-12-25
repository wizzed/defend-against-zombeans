extends PlayKit
## Zombeans break whatever stands there, the nearest first. Only the Siren cannot be broken.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_smash.tscn -- --test --achievements [--map=ring] [--only=all,walls,flat,order] (all1 to all6: one row)

func play() -> void:
	await fresh(); rich(); Game.director.process_mode = PROCESS_MODE_DISABLED; p.max_hp = 1e7; p.hp = 1e7; p.teleport(ground(0, 30))
	for s: Node in [Game.turrets, Game.units]: if s: s.process_mode = PROCESS_MODE_DISABLED
	# The riflemen of a camp that turns ours on the way shoot as well.
	for v in get_tree().root.find_children("*", "ObjectivesView", true, false): v.set_physics_process(false)
	var all: Array[String] = []; var flat: Array[String] = []; var walls: Array[String] = []; var lures: Array[String] = []
	for d: BuildingData in DB.buildings.values():
		if d.kind == "siren" or d.id in ["town_hall", "armory"]: continue
		# A lure and a wall draw differently, so they stand among their own. The Aegis burns whoever is under its dome.
		(flat if d.walkable else walls if d.kind in ["wall", "gate"] else lures if d.kind == "lure" or d.id == "aegis" else all).append(d.id)
	for from in range(0, all.size(), 6): if want("all") or want("all%d" % (from / 6 + 1)): await _row(all.slice(from, from + 6), false)
	if want("walls"): walls.erase("hush_wall"); await _row(walls, false); await _line("hush_wall"); for id in lures: await _row([id], false)
	if want("flat"): for from in range(0, flat.size(), 6): await _row(flat.slice(from, from + 6), true)
	if want("order"): await _own(); await _gap(); await _nearest()

## Six of them side by side in front of the village, a crowd before each.
func _row(ids: Array, lying: bool) -> void:
	await sweep(); wake(); var put := {}
	for k in ids.size():
		var at := Vector3(-35.0 + 14.0 * k, 0, -28)
		put[ids[k]] = b.place_free(ids[k], at)
		# What lies flat is on the way to something.
		if lying: b.place_free("steel_wall", at + Vector3(0, 0, 7))
	await steps(3); h.nav.poll(true)
	var from := b.clock; h.nav.poll(true)
	for k in ids.size(): for n in 14: h.spawn(3 if lying or ids[k] == "aegis" else 0, -35.0 + 14.0 * k + randf_range(-1.5, 1.5), -29.5 if lying else -50.0 - randf() * 8.0)
	for t in 60:
		await secs(0.5)
		if put.values().all(func(x) -> bool: return not is_instance_valid(x) or x.dead or x.last_hurt > from): break
	var mid := Vector2.ZERO; var n_ := 0
	for i in h.MAX: if h.live[i] == 1: mid += Vector2(h.px[i], h.pz[i]); n_ += 1
	for id: String in put:
		var x = put[id]; check(not is_instance_valid(x) or x.dead or x.last_hurt > from, "%s gets smashed (%s; %d of them around %s)" % [id, "gone" if not is_instance_valid(x) or x.dead else "%.0f of %.0f" % [x.hp, x.max_hp()], n_, mid / maxf(1.0, n_)])

## A closed line of them: what cannot be walked around gets torn down, whatever it is made of.
func _line(id: String) -> void:
	await sweep(); wake(); var w: Array[Building] = []
	for k in 9: w.append(b.place_free(id, Vector3(-16.0 + 4.0 * k, 0, -34)))
	b.place_free("watchtower", Vector3(0, 0, -29)); await steps(3); h.nav.poll(true); h.nav.poll(true)
	for n in 20: h.spawn(0, randf_range(-3, 3), -40.0)
	var hit := func() -> bool: return w.any(func(x: Building) -> bool: return not is_instance_valid(x) or x.dead or x.last_hurt >= 0.0 and x.hp < x.max_hp())
	await until(hit, 25.0); check(hit.call(), "%s gets smashed when it stands in the way" % id)

## The buildings a village starts with are no exception, and the Siren is the one that is.
func _own() -> void:
	await sweep(); wake(); var arm: Building = b.of_kind("armory")[0]; var was := arm.hp; var s: Building = b.of_kind("siren")[0]; var whole := s.hp
	for n in 20: h.spawn(0, arm.position.x + randf_range(-5, 5), arm.position.z - 9.0)
	await until(func() -> bool: return arm.dead or arm.hp < was, 12.0); check(arm.dead or arm.hp < was, "the Armory too, on the way to a player farther off"); check(s.hp == whole, "never the Siren"); b.heal(arm.uid, 1e5)

## A wall with an open way a few steps beside it: they still take the way.
func _gap() -> void:
	await sweep(); wake(); var w: Array[Building] = []
	for k in 5: w.append(b.place_free("steel_wall", Vector3(-16.0 + 4.0 * k, 0, -34)))
	var gun := b.place_free("watchtower", Vector3(-8, 0, -22)); await steps(3); h.nav.poll(true); h.nav.poll(true)
	for n in 12: h.spawn(0, 1.0 + randf() * 5.0, -56.0)
	await until(func() -> bool: return gun.dead or gun.hp < gun.max_hp() * 0.7, 30.0); check(gun.dead or gun.hp < gun.max_hp() * 0.7, "an open way around a wall is taken to what stands behind it")

## Of two they take the nearer one first, and then they go on.
func _nearest() -> void:
	await sweep(); wake(); var near := b.place_free("scavenger_hub", Vector3(20, 0, -46)); var far := b.place_free("medic_tent", Vector3(20, 0, -24)); await steps(3); h.nav.poll(true); h.nav.poll(true)
	for n in 24: h.spawn(0, 20.0 + randf_range(-4, 4), -66.0)
	var first := ""
	for t in 200:
		await secs(0.25)
		if first == "" and (near.dead or near.hp < near.max_hp()): first = "near"
		if first == "" and (far.dead or far.hp < far.max_hp()): first = "far"
		if far.dead or far.hp < far.max_hp(): break
	check(first == "near", "the nearer one first (%s)" % first); check(far.dead or far.hp < far.max_hp(), "then the next")
