class_name RunFlow
## The few ways out of a run. Always deferred: the button that calls these lives inside the world being freed.
static func start(seed_value: int, goal: int, map := &"", size := &"") -> void: Net.start_session.call_deferred(seed_value, goal, map, {}, size)
static func retry(same_seed: bool) -> void: start(GameState.run_seed if same_seed else 0, GameState.goal)
## Back into the saved run. When that fails the menu says why.
static func resume(path := RunSave.PATH) -> void: _resume.call_deferred(path)
## After a defeat: back to the moment the Siren reached this level, see RunSave.back_points(). Counts as continued.
static func back_to(level: int) -> void: resume(RunSave.LEVEL % level)
static func _resume(path: String) -> void:
	var why := RunSave.resume(path)
	var m = Pad.nav.menu
	if why != "" and is_instance_valid(m) and m is MainMenu: m.note(why)
## Host with friends: the next in line goes on with the run, see HostMove.
static func hand_over() -> void:
	if not Net.move.can_hand_over(): leave(); return
	await Net.move.hand_over()
	_title()
## Host with friends: everyone back to the lobby. Otherwise back to the title.
static func leave() -> void:
	RunSave.save_now(true)
	if Net.online and Net.is_host() and Net.player_count() > 1: Net.end_session.call_deferred(); return
	if Net.online: Net.leave()
	_title()
static func _title() -> void:
	Net.session = {}
	var m := (Engine.get_main_loop() as SceneTree).current_scene
	if m and m.has_method("show_menu"): m.show_menu.call_deferred()
