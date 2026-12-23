extends Node
## Bakes assets/ui/icons/<id>.png from the real models. Run through tools/ui/bake_icons.sh.
##   res://scenes/ui/icon_baker.tscn -- --test --out=C:/.../assets/ui/icons [--ids=pump,tesla]
const SIZE := 224
const OUTLINE := "shader_type canvas_item;
uniform float w = 0.022;
void fragment() {
	vec4 c = texture(TEXTURE, UV); float a = 0.0;
	for (int k = 1; k <= 2; k++) for (int i = 0; i < 24; i++) { float t = float(i) * 0.2618; a = max(a, texture(TEXTURE, UV + vec2(cos(t), sin(t)) * w * float(k) * 0.5).a); }
	vec3 rgb = c.a > 0.001 ? c.rgb / max(c.a, 0.001) : vec3(0.0);
	rgb = pow(rgb, vec3(0.94));
	COLOR = vec4(mix(vec3(0.102, 0.067, 0.09), rgb, c.a), max(c.a, smoothstep(0.2, 0.8, a)));
}"
var _v3: SubViewport; var _v2: SubViewport; var _cam: Camera3D; var _stage: Node3D

func _ready() -> void:
	_v3 = SubViewport.new(); _v3.own_world_3d = true; _v3.transparent_bg = true; _v3.size = Vector2i(SIZE, SIZE) * 3; _v3.msaa_3d = Viewport.MSAA_8X; _v3.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(_v3)
	_stage = ModelPreview.make_stage(); _v3.add_child(_stage); _cam = Camera3D.new(); _cam.fov = 22; _v3.add_child(_cam); _cam.current = true
	_v2 = SubViewport.new(); _v2.transparent_bg = true; _v2.size = Vector2i(SIZE, SIZE); _v2.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(_v2)
	var t := TextureRect.new(); t.texture = _v3.get_texture(); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.size = Vector2(SIZE, SIZE); t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := ShaderMaterial.new(); var s := Shader.new(); s.code = OUTLINE; m.shader = s; t.material = m; _v2.add_child(t)
	var only := Game.arg("ids").split(",", false); var jobs: Array = []
	for id: String in DB.buildings: jobs.append([id, "buildings/%s_l%d" % [id, mini(2, DB.buildings[id].max_level())], Vector3(-0.62, 0.52, -1.0)])
	for id: String in DB.weapons: jobs.append([id, "weapons/" + id, Vector3(1.0, 0.30, -0.42)])
	for id: String in DB.gadgets: jobs.append([id, "weapons/" + id, Vector3(0.8, 0.45, -0.75)])
	for j in jobs:
		if only.size() > 0 and not j[0] in only: continue
		var path: String = j[1]
		if not ModelLib.has_model(path): path = path.trim_suffix("_l2") + "_l1"
		if not ModelLib.has_model(path): print("ICON missing model ", j[0]); continue
		await _bake(j[0], path, j[2])
	print("ICONS DONE"); get_tree().quit()

func _bake(id: String, path: String, dir: Vector3) -> void:
	var n := ModelLib.make(path); _v3.add_child(n)
	var b := ModelPreview.bounds(n); if path.begins_with("buildings"): b.size.y += b.position.y; b.position.y = 0.0
	# Fit the box corners exactly: long guns and tall towers both fill the frame.
	var c := b.get_center(); _cam.position = c + dir.normalized() * 100.0; _cam.look_at(c)
	_stage.rotation.y = atan2(dir.x, dir.z) # The key light stays over the camera's shoulder.
	var inv := _cam.global_transform.affine_inverse(); var lo := Vector2.INF; var hi := -Vector2.INF
	for i in 8: var p := inv * b.get_endpoint(i); lo = lo.min(Vector2(p.x, p.y)); hi = hi.max(Vector2(p.x, p.y))
	var half := maxf(hi.x - lo.x, hi.y - lo.y) * 0.5 * 1.1; var mid := (lo + hi) * 0.5
	var dist := half / tan(deg_to_rad(_cam.fov * 0.5)) + b.size.length() * 0.35
	_cam.position = c + _cam.global_basis.x * mid.x + _cam.global_basis.y * mid.y + dir.normalized() * dist; _cam.near = 0.01; _cam.far = dist * 4.0
	for i in 4: await RenderingServer.frame_post_draw
	var img := _v2.get_texture().get_image(); img = img.get_region(img.get_used_rect().grow(1).intersection(Rect2i(0, 0, SIZE, SIZE)))
	img.save_png("%s/%s.png" % [Game.arg("out"), id])
	n.queue_free(); await get_tree().process_frame
