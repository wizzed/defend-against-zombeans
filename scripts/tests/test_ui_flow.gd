extends Node
## Menu, run, retry, title through the real main scene, pressing the real buttons.
##   tools/gd.sh <box> --headless res://scripts/tests/test_ui_flow.tscn -- --test
var fails := 0
func ok(c: bool, what: String) -> void:
	print("  ok   " if c else "  FAIL ", what)
	if not c: fails += 1
func wait(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func press(root: Node, caption: String) -> void:
	for b: TinButton in root.find_children("*", "TinButton", true, false):
		if b.text == caption and b.is_visible_in_tree(): b.pressed.emit(); return
	ok(false, "button '%s' exists" % caption)
func _ready() -> void:
	if get_tree().current_scene == self: _outlive.call_deferred()
## Main must be the current scene, so this node moves out of the way first.
func _outlive() -> void:
	var n: Node = (get_script() as GDScript).new(); n.process_mode = PROCESS_MODE_ALWAYS; get_tree().root.add_child(n); n.run()
	get_tree().change_scene_to_file("res://scenes/main.tscn")
func run() -> void:
	await wait(1.0); var m := get_tree().current_scene
	ok(m.menu is MainMenu, "main opens on the menu"); m.menu.go("solo"); m.menu._goal = 2; m.menu._seed_edit.text = "4821"
	press(m.menu, "Crank the Siren"); await wait(1.2)
	ok(m.world != null and m.menu == null, "Crank the Siren starts a run"); ok(GameState.goal == 10_000 and GameState.run_seed == 4821, "with the chosen goal and seed (%d, %d)" % [GameState.goal, GameState.run_seed])
	GameState.set_phase(GameState.Phase.DEFEAT); await wait(2.8); ok(Game.hud.screen_name == "defeat", "defeat card"); var old: Node = m.world
	press(Game.hud.screen, "Try again"); await wait(1.2); ok(m.world != null and not is_instance_valid(old), "Try again builds a new world"); ok(GameState.active() and GameState.goal == 10_000 and not Game.hud.any_open(), "same goal, playing")
	GameState.kills = 60; Game.hud.open_pause(); await wait(0.2); ok(get_tree().paused, "paused")
	press(Game.hud.screen, "Leave the run"); await wait(0.2); ok(m.world != null, "a run worth keeping asks twice"); press(Game.hud.screen, "Really? Press again")
	await wait(1.0); ok(m.menu is MainMenu and m.world == null and not get_tree().paused, "back on the title, unpaused")
	print("UI FLOW ", "PASSED" if fails == 0 else "FAILED %d" % fails); get_tree().quit(fails)
