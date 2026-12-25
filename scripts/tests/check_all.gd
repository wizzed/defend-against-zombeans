extends Node
## Loads every script and shader once. tools/check.sh prints what is broken.
func _ready() -> void:
	var bad := PackedStringArray(); _walk("res://scripts", bad); _walk("res://assets/shaders", bad)
	print("ALL COMPILE" if bad.is_empty() else "BROKEN %s" % ", ".join(bad)); get_tree().quit(0 if bad.is_empty() else 1)
func _walk(dir: String, bad: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gd":
			var s: GDScript = load(dir + "/" + f)
			if s == null or not s.can_instantiate() and not s.is_abstract(): bad.append(f)
		elif f.get_extension() == "gdshader": (load(dir + "/" + f) as Shader).get_shader_uniform_list()  # Asking for them compiles it; the error is printed.
	for d in DirAccess.get_directories_at(dir): _walk(dir + "/" + d, bad)
