extends Node3D
## Sample fort for screenshots: tools/gd.sh <box> res://scripts/tests/view_build.tscn -- --shot=C:/.../x.png
##   --ghost=<id> [--gx= --gz= --rot=]  hologram   --hot  siren running   --hurt  damage everything
##   --cam=x,y,z --look=x,y,z  --boom  destroy some buildings just before the shot
func v3(n: String, d: Vector3) -> Vector3:
	if not Game.flag(n): return d
	var p := Game.arg(n).split(","); return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _ready() -> void:
	GameState.reset(3)
	add_child(Terrain.new()); add_child(EnvironmentController.new()); add_child(FXManager.new())
	var h := HordeManager.new(); add_child(h)
	BuildSystem.mains = true; var b := BuildSystem.new(); add_child(b); add_child(LootManager.new())
	var s := SirenController.new(); add_child(s)
	Economy.reset(); b.setup(); GameState.phase = GameState.Phase.PLAYING
	for k in Economy.KEYS: Economy.bank[k] = 99999
	if Game.flag("hot"): s.relaxed = false; s.volume = int(Game.arg("hot", "300")); h.relaxed = false
	# South face: straight run with a gate, then diagonals to the sides.
	for x in range(-12, 13, 4): b.place_free("gate" if x == 0 else ["wood_wall", "steel_wall", "titan_wall"][absi(x) / 4 - 1], Vector3(x, 0, 19), 0, 1 + absi(x) / 4 % 3)
	var a := Vector3(14, 0, 19)
	for k in 3: b.place_free("steel_wall", a + BuildSystem.wall_arm(1) * (2 * k + 1), 1, k + 1)
	a = Vector3(-14, 0, 19)
	for k in 3: b.place_free("wood_wall", a - BuildSystem.wall_arm(3) * (2 * k + 1), 3, k + 1)
	for it: Array in [["watchtower", -5, 15, 1], ["watchtower", 5, 15, 3], ["gatling", -10, 14, 2], ["flamer", 10, 14, 1], ["spikes", -4, 24, 1], ["tar_pit", 4, 24, 1],
			["tesla", 16, 8, 1], ["frost", -16, 8, 1], ["aegis", 0, 8, 1], ["ammo_crate", 7, 9, 1], ["magnet_pylon", -7, 9, 1], ["overclock", 21, 5, 1], ["refinery", -20, 0, 1],
			["barracks", 21, -4, 1], ["scavenger_hub", 18, -14, 1], ["relay", 40, 12, 1], ["mortar", -10, -16, 1], ["grinder", 0, 28, 1]]:
		if it[0] == "aegis" and Game.flag("noshield"): continue
		b.place_free(it[0], Vector3(it[1], 0, it[2]), 0, it[3])
	if Game.flag("big"):
		var ids := ["steel_wall", "gatling", "watchtower", "tesla", "titan_wall", "frost", "flamer", "overclock"]; var n := 0
		for r in range(30, 80, 5):
			for k in int(TAU * r / 6.5):
				var ang := TAU * k / int(TAU * r / 6.5); var at2 := b.snap(Vector3(cos(ang), 0, sin(ang)) * r, ids[k % 8], 0)
				if n < 420 and b._overlap(DB.building(ids[k % 8]), at2, 0) == null: b.place_free(ids[k % 8], at2, 0, 1 + k % 3); n += 1
		print("big base: ", b.buildings.size())
	if Game.flag("hurt"):
		for u in b.buildings.values(): b.damage(u.uid, u.max_hp() * randf_range(0.1, 0.75), &"boss")
	for k in 60: Game.loot.on_kill([0, 0, 1, 2, 3, 4][k % 6], Vector3(randf_range(-14, 14), 0, randf_range(23, 34)), 1, 0, 0, 0)
	var c := Camera3D.new(); add_child(c); c.position = v3("cam", Vector3(17, 15, 42)); c.look_at(v3("look", Vector3(0, 1, 12))); c.fov = 65; c.current = true
	var at := float(Game.arg("shot_at", "3"))
	if Game.flag("boom"):
		await get_tree().create_timer(maxf(0.1, at - float(Game.arg("lead", "1.2")))).timeout
		for u in b.of_kind("wall").duplicate(): b.damage(u.uid, 1e6, &"boss")
	elif Game.flag("hurt"):
		await get_tree().create_timer(at - 0.35).timeout
		for u in b.of_kind("turret"): b.damage(u.uid, 40.0, &"boss")

func _process(_dt: float) -> void:
	if Game.flag("ghost"): Game.build.update_ghost(Game.arg("ghost"), Vector3(float(Game.arg("gx", "14")), 0, float(Game.arg("gz", "26"))), int(Game.arg("rot", "0")), true)
	if Game.flag("ripple") and Engine.get_process_frames() % 12 == 0:
		var w := Game.build.of_kind("wall"); Game.build.damage(w[randi() % w.size()].uid, 40.0)
