class_name Thrift extends Node
## Keeps the game light on the machine it runs on. It picks the quality at the first start by the kind of graphics chip, draws
## fewer pixels for a moment when a scene gets too heavy, and steps the quality down when even that is not enough. A frame that is
## done early lets the chips rest: the frame limit makes sure of that.
static var it: Thrift

## Share of the time for one frame that the graphics chip may be busy. The rest is what keeps a laptop cool.
const BUSY := 0.80
const EASY := 0.55
## The least of the render scale that is left when it gets busy.
const FLOOR := 0.62
const STEP := 0.06
## Seconds of a frame rate below this share of the limit before the quality goes down.
const PATIENCE := 9.0
const POOR := 0.72

var scale := 1.0        ## On top of the player's own render scale.
var gpu_ms := 0.0
var _bad := 0.0
var _t := 0.0
var _good := 0.0

func _enter_tree() -> void: it = self; process_mode = Node.PROCESS_MODE_ALWAYS
func _exit_tree() -> void:
	if it == self: it = null
func _ready() -> void:
	if Game.blind() or Game.flag("bench"): set_process(false); return
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

## Which row of DisplayOptions.PRESETS suits this chip. Only a first guess: _process corrects it.
static func guess() -> int:
	var name_ := RenderingServer.get_video_adapter_name().to_lower(); var kind := RenderingServer.get_video_adapter_type()
	if kind == RenderingDevice.DEVICE_TYPE_CPU: return DisplayOptions.POTATO
	# Apple's own chips count as built in, but the plain ones are as quick as a small graphics card. They have many pixels to fill.
	if name_.contains("apple"): return DisplayOptions.DECK if name_.contains("pro") or name_.contains("max") or name_.contains("ultra") else DisplayOptions.LOW
	if kind == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU: return DisplayOptions.MEDIUM
	return DisplayOptions.POTATO

## First start, or an update that brought this: nobody has picked a quality yet.
static func first_pick() -> void:
	if Game.automated() or Game.blind() or not bool(Settings.get_v("auto_quality")) or bool(Settings.get_v("quality_picked")): return
	Settings.values["quality_picked"] = true; DisplayOptions.set_preset(guess())

## The render scale in use, never more pixels than the chip was picked for: a 4K or Retina screen has four times those of Full HD.
static func show_scale(vp: Viewport) -> void:
	var own := clampf(float(Settings.get_v("render_scale")), 0.4, 2.0); var d := clampi(int(Settings.get_v("detail")), 0, 3)
	var px := float(vp.size.x) * float(vp.size.y); var room: float = [0.75, 1.35, 3.7, 9.0][d] * 1e6
	var s := minf(own, sqrt(room / maxf(1.0, px))) * (it.scale if it and bool(Settings.get_v("steady")) else 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = clampf(s, 0.25, 2.0)

## Everything about the picture as a whole that hangs on the detail level. The menu and the game both come here.
static func dress(vp: Viewport) -> void:
	var d := clampi(int(Settings.get_v("detail")), 0, 3); show_scale(vp)
	vp.msaa_3d = Viewport.MSAA_2X if d >= 2 else Viewport.MSAA_DISABLED
	vp.msaa_2d = Viewport.MSAA_4X if d >= 2 else Viewport.MSAA_2X if d == 1 else Viewport.MSAA_DISABLED

static func limit() -> float:
	var cap := float(Engine.max_fps); var hz := DisplayServer.screen_get_refresh_rate()
	if bool(Settings.get_v("vsync")) and hz > 20.0: cap = minf(cap, hz) if cap > 0.0 else hz
	return cap if cap > 0.0 else 60.0

func _process(dt: float) -> void:
	_t -= dt
	var vp := get_viewport(); gpu_ms = lerpf(gpu_ms, RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()), minf(1.0, dt * 3.0))
	if _t > 0.0: return
	_t = 0.5
	if not GameState.active() or get_tree().paused or Engine.get_process_frames() < 200: _bad = 0.0; return
	judge(0.5, gpu_ms, Engine.get_frames_per_second())

## Every half second: busy is what the graphics chip needed for a frame, fps what came of it.
func judge(sec: float, busy: float, fps: float) -> void:
	var vp := get_viewport(); var frame := 1000.0 / limit(); var was := scale
	# Where the chip cannot say how busy it was, the frame rate has to do.
	var load := busy / frame if busy > 0.05 else (1.0 if fps < limit() * 0.9 else 0.7)
	if load > BUSY: scale = maxf(FLOOR, scale - STEP * clampf((load - BUSY) * 6.0, 1.0, 3.0)); _good = 0.0
	elif load < EASY:
		_good += sec
		if _good >= 3.0: scale = minf(1.0, scale + STEP); _good = 1.5
	if not is_equal_approx(was, scale): show_scale(vp)
	# Still a slide show with the fewest pixels: a lower quality, once, with a word about it.
	_bad = _bad + sec if fps < limit() * POOR and scale <= FLOOR + 0.01 else maxf(0.0, _bad - 0.25)
	if _bad < PATIENCE or not bool(Settings.get_v("auto_quality")): return
	_bad = 0.0; var now := DisplayOptions.preset()
	if now <= DisplayOptions.POTATO: return
	DisplayOptions.set_preset(DisplayOptions.LOW if now == DisplayOptions.DECK else now - 1); scale = 1.0; show_scale(vp)
	if Game.hud: Game.hud.toast("Quality set to %s to keep it smooth" % DisplayOptions.NAMES[DisplayOptions.preset()], UI.GOLD)
