extends Node
## Entry point: menu, loading and run lifecycle.
var world: GameWorld
var menu: Node

func _ready() -> void:
	# The loading screen picked the player's screen mode before the options could. It was not somebody's own window.
	if LoadingScreen.filled: DisplayOptions._asked = 0
	if Game.flag("play") or Game.flag("bot"): start_run()
	else:
		show_menu()
		if Game.flag("continue"): RunFlow.resume()
		if Game.flag("try") and not Game.flag("test"): TopTrial.begin.call_deferred()

## Both ways open the loading screen, block until everything stands, and leave the closing to the end of the frame: a saved
## run still has to be put into the new world, see RunSave.restore().
func show_menu() -> void:
	LoadingScreen.open(&"menu")
	_drop_world()
	GameState.set_phase(GameState.Phase.MENU)
	if ResourceLoader.exists("res://scenes/ui/main_menu.tscn"):
		menu = load("res://scenes/ui/main_menu.tscn").instantiate(); add_child(menu)
		LoadingScreen.close.call_deferred()
	else: start_run()

func start_run(run_seed := 0) -> void:
	if menu is CanvasLayer: menu.hide()
	LoadingScreen.open(&"world")
	# A friend's run is not here before the host has sent it.
	LoadingScreen.hold = _waiting
	_drop_world()
	if menu: menu.queue_free(); menu = null
	GameState.reset(run_seed if run_seed else int(Game.arg("seed", "0")))
	if Game.flag("bot") and Game.flag("talents") and Net.session.is_empty(): Talents.begin(Talents.pack())  # A measured run has no session.
	world = GameWorld.new(); world.name = "World"; add_child(world)
	LoadingScreen.close.call_deferred()

func _waiting() -> bool: return Net.online and not Net.synced

func _drop_world() -> void:
	if world: world.free(); world = null; LoadingScreen.beat("old world")
