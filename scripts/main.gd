extends Node
## Entry point: menu, loading and run lifecycle.
var world: GameWorld
var menu: Node

func _ready() -> void:
	if Game.flag("play") or Game.flag("bot"): start_run()
	else:
		show_menu()
		if Game.flag("continue"): RunFlow.resume()

func show_menu() -> void:
	_drop_world()
	GameState.set_phase(GameState.Phase.MENU)
	if ResourceLoader.exists("res://scenes/ui/main_menu.tscn"):
		menu = load("res://scenes/ui/main_menu.tscn").instantiate(); add_child(menu)
	else: start_run()

func start_run(run_seed := 0) -> void:
	_drop_world()
	if menu: menu.queue_free(); menu = null
	GameState.reset(run_seed if run_seed else int(Game.arg("seed", "0")))
	world = GameWorld.new(); world.name = "World"; add_child(world)

func _drop_world() -> void:
	if world: world.free(); world = null
