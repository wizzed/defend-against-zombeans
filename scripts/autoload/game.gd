extends Node
## Registry of live systems. World sets these in _enter_tree; they are null in menus.
var world: GameWorld
var terrain: Terrain
var env: EnvironmentController
var horde: HordeManager
var build: BuildSystem
var turrets: TurretSystem
var units: UnitManager
var loot: LootManager
var siren: SirenController
var director: WaveDirector
var elites: Elites
var bosses: BossManager
var dread: Node3D
## The Dawn Engine and the other mega machines. Always there; lit only late in a good run.
var dawn: DawnEngine
## The six jobs of a self-running village, and the Siren Keeper.
var auto: Automation
## What effort by hand adds once the Dawn Engine is lit.
var hype: Hype
var boons: Boons
## Reasons to go outside, and the zones of the canyon.
var objectives: Objectives
var journey: Journey
var fx: FXManager
## GadgetSystem, owned by the player scripts: gadgets, purchases, loadouts.
var gadgets: Node
var hud: HUD
## The player on this machine.
var player: PlayerController
## peer id -> PlayerController (local) or RemotePlayer.
var players: Dictionary[int, Node3D] = {}
## Command line switches: --bot, --shot=, --fast, --seed=, ... (see tools/README.md)
var args: Dictionary[String, String] = {}

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"

func flag(n: String) -> bool: return args.has(n)
func arg(n: String, d := "") -> String: return args.get(n, d)
## True when automation drives the game: never grab the mouse or steal focus then.
func automated() -> bool: return flag("bot") or flag("shot") or flag("test") or DisplayServer.get_name() == "headless"
## The window's focus, its frame rate and the screen saver mean nothing to a scripted run, unless it tests just that (--real_focus).
func blind() -> bool: return automated() and not flag("real_focus")
## System lookup used by Net commands.
func sys(n: StringName) -> Object:
	match n:
		&"world": return world
		&"terrain": return terrain
		&"horde": return horde
		&"build": return build
		&"turrets": return turrets
		&"units": return units
		&"loot": return loot
		&"siren": return siren
		&"director": return director
		&"elites": return elites
		&"bosses": return bosses
		&"dread": return dread
		&"dawn": return dawn
		&"auto": return auto
		&"hype": return hype
		&"objectives": return objectives
		&"journey": return journey
		&"boons": return boons
		&"fx": return fx
		&"gadgets": return gadgets
		&"state": return GameState
		&"economy": return Economy
		&"net": return Net
	return null

# ---------------------------------------------------------------- capture harness
# --shot=<absolute png path> [--shot_at=seconds] [--shot_every=seconds --shot_n=count]
# saves screenshots and quits after the last one. The window opens off-screen and unfocused.

func _ready() -> void:
	if DisplayServer.get_name() != "headless": add_child(FpsMeter.new())
	if not automated() or DisplayServer.get_name() == "headless": return
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	get_window().position = Vector2i(-4000, 100)
	if flag("shot"): _capture()

func _capture() -> void:
	var n := int(arg("shot_n", "1")); var path := arg("shot")
	await get_tree().create_timer(float(arg("shot_at", "3")), true, false, true).timeout
	for k in n:
		if k > 0: await get_tree().create_timer(float(arg("shot_every", "1")), true, false, true).timeout
		await RenderingServer.frame_post_draw
		var file := path if n == 1 else "%s_%02d.png" % [path.get_basename(), k]
		get_viewport().get_texture().get_image().save_png(file)
		print("SHOT ", file, " fps=", Engine.get_frames_per_second())
	get_tree().quit()
