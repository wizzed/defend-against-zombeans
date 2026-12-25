class_name BossSight extends MeshInstance3D
## Shows on the ground where The Colossus notices people. Cosmetic and local: every machine works it out from where the boss stands.
## Not a GroundWarn: nothing hurts here, and whoever dodges those must not dodge this.
const SHADER := preload("res://assets/shaders/boss_sight.gdshader")
static var _fan: ArrayMesh
var boss: Colossus
var mat := ShaderMaterial.new()
## 0..1, how much of it shows. A little brighter while it has somebody.
var power := 0.0
var _half := -1.0
var _told := false

static func of(x: Colossus) -> BossSight:
	# As fine as the land under it, or slopes would swallow it.
	if _fan == null: _fan = FXMeshes.disc(72, 25)
	var s := BossSight.new(); s.boss = x; s.mesh = _fan; s.material_override = s.mat; s.mat.shader = SHADER; s.name = "Sight"
	s.mat.set_shader_parameter("reach", Colossus.SIGHT)
	if Game.terrain: s.mat.set_shader_parameter("height_tex", Game.terrain.height_texture())
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; s.top_level = true; s.sorting_offset = -6.0
	# The shader places it, so the box only has to be big enough never to be culled.
	s.custom_aabb = AABB(Vector3(-300, -60, -300), Vector3(600, 200, 600)); s.visible = false
	return s

func _process(dt: float) -> void:
	if not is_instance_valid(boss): return
	var on := not boss.dead and not boss.standing() and boss.anyone()
	if on and not _told and Game.hud: _told = true; Game.hud.toast("The Colossus only goes for players in its pale light", UI.GOLD)
	power = move_toward(power, (1.0 if boss.seen() else 0.7) if on else 0.0, dt * 1.2); visible = power > 0.01
	if not visible: _half = -1.0; return
	_half = boss.sight_half() if _half < 0.0 else lerpf(_half, boss.sight_half(), 1.0 - exp(-dt * 4.0))
	var f := boss.forward()
	mat.set_shader_parameter("at", Vector2(boss.global_position.x, boss.global_position.z)); mat.set_shader_parameter("arc", Vector2(atan2(f.z, f.x), _half)); mat.set_shader_parameter("power", power)
