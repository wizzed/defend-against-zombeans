class_name GameWorld extends Node3D
## The playable valley. Builds every system in dependency order.
signal ready_to_play

func _enter_tree() -> void: Game.world = self; Land.lay_out()

func _ready() -> void:
	for pair in [["Terrain", Terrain], ["Env", EnvironmentController], ["FX", FXManager], ["Horde", HordeManager],
			["Build", BuildSystem], ["Loot", LootManager], ["Siren", SirenController], ["Turrets", TurretSystem],
			["Units", UnitManager], ["Bosses", BossManager], ["Omen", BossOmen], ["Director", WaveDirector if Terrain.canyon() else RingDirector], ["Elites", Elites], ["Dread", DreadGate if Terrain.canyon() else null], ["Dawn", DawnEngine], ["Auto", Automation], ["Hype", Hype], ["Objectives", Objectives], ["Journey", Journey], ["Boons", Boons]]:
		if pair[1] == null: continue
		var n: Node = pair[1].new(); n.name = pair[0]; add_child(n); LoadingScreen.beat(pair[0])
	var ps := Node3D.new(); ps.name = "Players"; add_child(ps)
	Economy.reset()
	Game.build.setup(); LoadingScreen.beat("village")
	var p: PlayerController = load("res://scenes/player/player.tscn").instantiate() if ResourceLoader.exists("res://scenes/player/player.tscn") else PlayerController.new()
	p.name = "P%d" % Net.my_id(); p.peer = Net.my_id()
	ps.add_child(p); p.global_position = spawn_point()
	Game.players[p.peer] = p; LoadingScreen.beat("player")
	var h: HUD = load("res://scenes/ui/hud.tscn").instantiate() if ResourceLoader.exists("res://scenes/ui/hud.tscn") else HUD.new()
	h.name = "HUD"; add_child(h); LoadingScreen.beat("hud")
	Game.horde.nav.poll(true); LoadingScreen.beat("paths")
	var lg := RunLog.new(); lg.name = "RunLog"; add_child(lg)
	GameState.set_phase(GameState.Phase.PLAYING)
	if Game.flag("bot") and ResourceLoader.exists("res://scripts/tests/bot.gd"): add_child(load("res://scripts/tests/bot.gd").new())  # Not shipped.
	ready_to_play.emit()

## On the hall's doorstep, looking up the canyon: Siren to the right, Armory to the left, the enemy's gates dead ahead.
## In the valley you stand further out and face the hall.
func spawn_point() -> Vector3: return Vector3(randf_range(-1, 1), 0.2, -7.5 if Terrain.canyon() else -13.5)

func _exit_tree() -> void:
	Game.players.clear()
	for k in ["world", "terrain", "env", "horde", "build", "turrets", "units", "loot", "siren", "director", "elites", "bosses", "dread", "dawn", "auto", "hype", "objectives", "journey", "boons", "fx", "gadgets", "hud", "player"]: Game.set(k, null)
