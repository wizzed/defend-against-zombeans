class_name EmoteBubble extends Sprite3D
## The face a friend picked on the wheel, in a bubble over the head. Drawn once per emote, then it is only a picture that turns to the camera.
const PX := 256
## Grows with the distance beyond this many metres, so it can still be read across the village.
const NEAR := 9.0
var _vp: SubViewport
var _pad: Control
var _id := ""
var _col := Color.WHITE

func _init() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED; shaded = false; double_sided = true; no_depth_test = true; render_priority = 20; pixel_size = 1.15 / PX; visible = false; offset = Vector2(0, PX * 0.5)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vp = SubViewport.new(); _vp.size = Vector2i(PX, PX); _vp.transparent_bg = true; _vp.disable_3d = true; _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(_vp)
	_pad = Control.new(); _pad.size = Vector2(PX, PX); _pad.draw.connect(_paint); _vp.add_child(_pad)
func _ready() -> void: texture = _vp.get_texture()
func put(id: String, col: Color) -> void: _id = id; _col = col; _pad.queue_redraw(); _vp.render_target_update_mode = SubViewport.UPDATE_ONCE
## left: seconds still to go, age: seconds since it came. It pops in, bobs, and shrinks away.
func show_for(age: float, left: float) -> void:
	visible = left > 0.0 and _id != ""
	if not visible: return
	var cam := get_viewport().get_camera_3d(); var far := maxf(1.0, cam.global_position.distance_to(global_position) / NEAR) if cam else 1.0
	var pop := minf(age * 5.0, 1.0); pop += sin(pop * PI) * 0.25
	scale = Vector3.ONE * maxf(0.01, pop * minf(left * 5.0, 1.0)) * minf(far, 5.0) * (1.0 + sin(age * 6.0) * 0.03)
func _paint() -> void:
	var ci := _pad.get_canvas_item(); var c := Vector2(PX * 0.5, 112)
	for k in 2:
		var g := 0.0 if k else 8.0; var col := UI.CREAM if k else UI.INK
		UI.poly(ci, PackedVector2Array([Vector2(98 - g, 196), Vector2(158 + g, 196), Vector2(128, 238 + g * 1.4)]), col); UI.circle(ci, c, 98.0 + g, col)
	EmoteWheel.face(ci, _id, c, 70.0, _col)
