extends PlayKit
## The villagers' houses: in nobody's way, worth nothing, breakable, and back for free.
func play() -> void:
	await fresh(); rich(); wake(false); Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear(); var list: Array[Building] = b.of_kind("home").duplicate()
	check(list.size() == 5, "five houses stand in the village")
	for x in list:
		var near := 99.0
		for y: Building in b.buildings.values(): if y != x: near = minf(near, y.edge_distance(x.position) - 2.0)
		check(near > 2.5 and Game.terrain.path_dist(x.position.x, x.position.z) > 6.0 and b.border_distance(x.position) < 0.0, "%s: room to walk around it (%.1f m), off the road (%.1f m)" % [x.data.id, near, Game.terrain.path_dist(x.position.x, x.position.z)])
		check(x.position.z > 5.0 or not Terrain.canyon(), "and not on the side the horde comes from")
		check(b.sell_value(x).is_empty() and not BuildSystem.can_carry(x) and x.find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return range(m.mesh.get_surface_count()).any(func(k: int) -> bool: return m.mesh.surface_get_material(k) == ModelLib.material("M_photo") or m.get_active_material(k) == ModelLib.material("M_photo"))), "it cannot be sold or moved, and its pictures hang")
	# Zombeans tear them down.
	var house := list[0]; var at := house.position; var rot := house.rot; var id := house.data.id; var hall := b.town_hall.hp
	p.teleport(ground(at.x + 8.0, at.z + 1.0)); house.hp = 30.0
	b.damage(house.uid, 100.0); await steps(3); check(b.count(id) == 0 and b.town_hall.hp == hall and GameState.phase == GameState.Phase.PLAYING, "one falls, and the run goes on"); h.clear()
	await secs(BuildPlan.HOT + 1.0); var bank := Economy.bank.duplicate(); b.plan.fix(at, 30.0); await secs(1.0)
	check(b.count(id) == 1 and Economy.bank == bank and b.of_kind("home").any(func(x: Building) -> bool: return x.data.id == id and x.position.distance_to(at) < 0.1 and x.rot == rot), "rebuilt on its old spot for nothing (%s)" % b.plan.trouble())
