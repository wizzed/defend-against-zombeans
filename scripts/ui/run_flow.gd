class_name RunFlow
## The few ways out of a run. Always deferred: the button that calls these lives inside the world being freed.
static func start(seed_value: int, goal: int, strict: bool, map := &"") -> void: Net.start_session.call_deferred(seed_value, goal, strict, map)
static func retry(same_seed: bool) -> void: start(GameState.run_seed if same_seed else 0, GameState.goal, GameState.strict_bodies)
## Back into the saved run. When that fails the menu says why.
static func resume() -> void: _resume.call_deferred()
static func _resume() -> void:
	var why := RunSave.resume()
	var m = Pad.nav.menu
	if why != "" and is_instance_valid(m) and m is MainMenu: m.note(why)
## Host with friends: everyone back to the lobby. Otherwise back to the title.
static func leave() -> void:
	RunSave.save_now(true)
	if Net.online and Net.is_host() and Net.player_count() > 1: Net.end_session.call_deferred(); return
	if Net.online: Net.leave()
	Net.session = {}
	var m := (Engine.get_main_loop() as SceneTree).current_scene
	if m and m.has_method("show_menu"): m.show_menu.call_deferred()
