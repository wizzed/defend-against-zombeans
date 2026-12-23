extends Node3D
## Eyeball the horde: tools/gd.sh <box> res://scripts/tests/view_horde.tscn -- --shot=C:/.../x.png [--n=800] [--calm] [--tier=0]
func _ready() -> void:
	GameState.reset(3); GameState.phase = GameState.Phase.PLAYING
	add_child(Terrain.new()); add_child(EnvironmentController.new())
	var h := HordeManager.new(); add_child(h)
	var th := FlowField.rect_cells(Vector3.ZERO, Vector2(8, 8), 0)
	h.nav.set_block(th, 1, 5.0); h.nav.set_source("th", th); h.nav.poll(true)
	h.relaxed = Game.flag("calm")
	for k in int(Game.arg("n", "800")):
		var a := randf() * TAU; var r := randf_range(14, 40)
		var t := int(Game.arg("tier", "-1"))
		h.spawn(t if t >= 0 else [0, 0, 0, 0, 1, 1, 2, 3, 4][randi() % 9], cos(a) * r, sin(a) * r, 0, [1, 1, 1, 5][randi() % 4])
	var c := Camera3D.new(); add_child(c); c.position = Vector3(0, 5, -9); c.look_at(Vector3(0, 0.5, -26)); c.fov = 75; c.current = true
