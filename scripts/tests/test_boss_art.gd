extends PlayKit
## The light and the detailed model of every boss: same joints, same places to hit, and the quality setting decides which one comes.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_boss_art.tscn -- --test [--map=ring]
const ALL: Array[String] = ["hulk", "burrower", "broodmother", "juggler", "poker", "dreadnought", "colossus"]
func _tris(root: Node) -> int:
	var n := 0
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not m.mesh is ArrayMesh: continue
		for s in m.mesh.get_surface_count(): var i: int = m.mesh.surface_get_array_index_len(s); n += (i if i > 0 else m.mesh.surface_get_array_len(s)) / 3
	return n
func _shape(k: String, detail: int) -> Dictionary:
	Settings.values["detail"] = detail; var x := BossManager._make(k); x.position = Vector3(0, 0, -90); add_child(x); x.set_physics_process(false)
	var out := {"tris": _tris(x.model), "parts": {}, "joints": {}}
	for q: Dictionary in x.parts: out.parts[q.name] = [q.node.get_parent().name, q.node.position, q.radius]
	for n: String in x.rig: out.joints[n] = x._rest[n]
	x.free(); return out
func play() -> void:
	var was: int = Settings.values.detail
	for d: Array in [[0, false], [1, false], [2, true], [3, true]]:
		Settings.values["detail"] = d[0]; check(ALL.all(func(k: String) -> bool: return BigEnemy.art(k).ends_with("_hi") == d[1]), "detail %d: %s" % [d[0], "the fine ones" if d[1] else "the light ones"])
	for k in ALL:
		var a := _shape(k, 0); var b := _shape(k, 3)
		check(b.tris > a.tris * 5 and a.tris < 13000 and b.tris < 110000, "%s: %d triangles for slow PCs, %d for the others" % [k, a.tris, b.tris])
		check(a.parts.size() > 3 and a.parts.keys() == b.parts.keys() and a.parts.keys().all(func(n: String) -> bool: return a.parts[n][0] == b.parts[n][0] and a.parts[n][1].distance_to(b.parts[n][1]) < 0.01 and absf(a.parts[n][2] - b.parts[n][2]) < 0.01), "%s: all %d places to hit are the same" % [k, a.parts.size()])
		check(a.joints.keys() == b.joints.keys() and a.joints.keys().all(func(n: String) -> bool: return (a.joints[n] as Transform3D).origin.distance_to(b.joints[n].origin) < 0.02), "%s: the same %d joints" % [k, a.joints.size()])
	Settings.values["detail"] = was
