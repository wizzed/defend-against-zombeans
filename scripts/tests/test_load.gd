extends Node
## Does every script compile? One run for all of them: tools/gd.sh <box> --headless res://scripts/tests/test_load.tscn -- --test
func _ready() -> void:
	var bad := 0
	for f in _all("res://scripts"):
		var s: Variant = load(f)
		if not s is GDScript or not (s as GDScript).can_instantiate() and not (s as GDScript).is_abstract(): bad += 1; print("FAIL  does not load: ", f)
	print("RESULT %s" % ("OK" if bad == 0 else "%d FAILED" % bad)); get_tree().quit(bad)
func _all(d: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(d): if f.ends_with(".gd"): out.append(d + "/" + f)
	for k in DirAccess.get_directories_at(d): out.append_array(_all(d + "/" + k))
	return out
