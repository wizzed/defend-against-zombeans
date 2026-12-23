extends Node
## The menu pages that offer the maps.   tools/gd.sh <box> res://scripts/tests/view_menu.tscn --resolution 1600x900 -- --test --out=C:/.../menu
func _ready() -> void:
	var m: MainMenu = load("res://scenes/ui/main_menu.tscn").instantiate(); add_child(m)
	await get_tree().create_timer(1.5).timeout
	m.go("solo"); await _shot("solo")
	m._map = &"ring"; m.go("solo", true); await _shot("solo_ring")
	m.go("records"); await _shot("records")
	Net.host_game(); m.go("lobby", true); await _shot("lobby")
	Net.leave(); print("MENU done"); get_tree().quit()
func _shot(n: String) -> void:
	await get_tree().create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(Game.arg("out") + "_" + n + ".png")
