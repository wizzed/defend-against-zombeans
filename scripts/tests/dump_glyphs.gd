extends Node
## Writes every code-drawn symbol as polygons, the raw material of tools/blender/ui_icons.py: res://scripts/tests/dump_glyphs.tscn -- --test --out=C:/.../glyphs.json
func _ready() -> void:
	var out := {}; var re := RegEx.create_from_string("(?m)^\\t\\t\"([a-z_0-9]+)\":")
	for m in re.search_all(FileAccess.get_file_as_string("res://scripts/ui/glyphs.gd")):
		var n := m.get_string(1); out[n] = Glyphs._build(n).map(func(p: Array) -> Array: return [Array(p[0]).map(func(v: Vector2) -> Array: return [snappedf(v.x, 0.001), snappedf(v.y, 0.001)]), p[1]])
	var f := FileAccess.open(Game.arg("out"), FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close(); print("GLYPHS ", out.size()); get_tree().quit()
