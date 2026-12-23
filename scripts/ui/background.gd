class_name Background extends Node
## The game while the player looks elsewhere: a run that wins by itself goes on in the background at a low frame
## rate, and the screen stays awake for as long as a run is going. Everything else still pauses, see HUD and Pad.
## Unless they want it otherwise (setting background_play) it holds just before The Colossus: nobody should miss that.
enum { NEVER, UNTIL_FINALE, ALWAYS }
## How close to the goal it holds: this many seconds of kills, and at least this share of the goal.
const HOLD_S := 4.0
const HOLD_SHARE := 0.003
const FPS := 30
## A lost Repair Bay on the way to the win is no reason to stop the game: this many seconds of grace.
const GRACE := 90.0
## A click that brings the window back is not a shot.
const CLICK_BACK := 0.3

## It paused itself before the finale, and the player has not seen why yet.
var held := false
## The window has lost the focus.
var away := false
var _low := false
var _awake := false
var _ran := 0.0
var _back := -10.0
var _t := 0.0

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS
func _exit_tree() -> void:
	if Game.blind(): return
	if _low: DisplayOptions.apply()
	DisplayServer.screen_set_keep_on(false)

## The village runs itself, or did a moment ago.
func steady() -> bool: return GameState.active() and Game.auto != null and (Game.auto.running() or _ran > 0.0)
## Nobody has to be here for the game to go on.
static func hands_free() -> bool:
	var mode := int(Settings.get_v("background_play"))
	return Game.hud != null and Game.hud.background != null and mode != NEVER and Game.hud.background.steady() and (mode == ALWAYS or not finale())
## The Colossus walks, or is about to.
static func finale() -> bool:
	return GameState.phase == GameState.Phase.BOSS or GameState.goal - GameState.kills <= maxf(GameState.kps * HOLD_S, GameState.goal * HOLD_SHARE)
## Alone the world can wait. With friends in the game it cannot, whatever the setting says.
func _hold() -> void:
	if not away or held or Net.player_count() > 1 or not GameState.active() or get_tree().paused or not steady() or int(Settings.get_v("background_play")) != UNTIL_FINALE or not finale(): return
	held = true
	if Game.hud.any_open(): Game.hud.close_all()
	Game.hud.open_pause(); DisplayServer.window_request_attention()

func _notification(what: int) -> void:
	if Game.blind(): return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: away = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: away = false; _back = _t

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _t - _back < CLICK_BACK and Game.player: Game.player.eat(e)

func _process(dt: float) -> void:
	_t += dt
	if not get_tree().paused: _ran = GRACE if Game.auto and Game.auto.running() else maxf(0.0, _ran - dt)
	if Game.blind(): return
	_hold()
	if held and not get_tree().paused:
		held = false
		if GameState.phase == GameState.Phase.PLAYING: Game.hud.toast("The Colossus is next", UI.RED)
	var low := away and not get_tree().paused and hands_free()
	if low != _low:
		_low = low
		if low: Engine.max_fps = FPS
		else: DisplayOptions.apply()
	var awake := GameState.active() and not get_tree().paused
	if awake != _awake: _awake = awake; DisplayServer.screen_set_keep_on(awake)
