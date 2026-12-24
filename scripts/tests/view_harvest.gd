extends PlayKit
## Pictures of everything that can be harvested, near and far.
##   tools/gd.sh <box> res://scripts/tests/view_harvest.tscn --resolution 1920x1080 -- --test --out=C:/.../h [--map=ring] [--preset=0..4]
func snap(name: String) -> void:
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.arg("out"), name])
func play() -> void:
	if Game.flag("preset"): DisplayOptions.set_preset(int(Game.arg("preset"))); DisplayOptions.apply()
	await fresh(1_000_000, 4); rich(); var o := Game.objectives; o._next_at = 1e9; p.max_hp = 1e7; p.hp = 1e7; wake(false); await secs(9.0)
	var t := Game.terrain; var tris := {}
	for k: String in HarvestRim._hulls: tris[k] = HarvestRim._hulls[k].get_faces().size() / 3
	print("HULLS ", tris)
	for kind in ["scrap", "crate", "fissure", "altar"]:
		var n: Dictionary = t.nodes.filter(func(q: Dictionary) -> bool: return q.kind == kind)[1]
		var away: Vector3 = Vector3(0, 0, 1) if Terrain.canyon() else -(n.pos as Vector3).normalized()
		for d: float in [5.5, 14.0, 30.0]:
			p.teleport(ground(n.pos.x + away.x * d, n.pos.z + away.z * d) + Vector3.UP * 0.3); face(n.pos + Vector3.UP * 0.8); await secs(0.7); await snap("%s_%d" % [kind, int(d)])
	var w: Vector3 = t.nodes[2].pos
	for kind in ["wreck", "crate"]:
		var at := ground(w.x * 0.6, w.z * 1.3); var uid := o.open(kind, at); p.teleport(ground(at.x + 1.5, at.z + 9.0) + Vector3.UP * 0.3); face(at + Vector3.UP); await secs(3.6); await snap("job_" + kind); o.items.erase(uid)
