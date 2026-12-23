class_name Background extends Node
## The game while the player looks elsewhere: a run that wins by itself goes on in the background at a low frame
## rate, and the screen stays awake for as long as a run is going. Everything else still pauses, see HUD and Pad.
const FPS := 30
## A lost Repair Bay on the way to the win is no reason to stop the game: this many seconds of grace.
const GRACE := 90.0
## A click that brings the window back is not a shot.
const CLICK_BACK := 0.3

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
	return Game.hud != null and Game.hud.background != null and bool(Settings.get_v("play_in_background")) and Game.hud.background.steady()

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
	var low := away and not get_tree().paused and hands_free()
	if low != _low:
		_low = low
		if low: Engine.max_fps = FPS
		else: DisplayOptions.apply()
	var awake := GameState.active() and not get_tree().paused
	if awake != _awake: _awake = awake; DisplayServer.screen_set_keep_on(awake)
