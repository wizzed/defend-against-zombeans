extends Node3D
## Lineup of teammates in different states, fed with fake 20 Hz packets. For looking at.
##   tools/gd.sh net res://scripts/tests/view_remote.tscn --resolution 1280x720 -- --shot=C:/.../remote.png --shot_at=3
const CAST := [
	{"n": "Ada", "c": 1, "w": "pump", "f": 0, "x": 0.0}, {"n": "Bo", "c": 3, "w": "minigun", "f": 0, "x": 0.25, "fire": true},
	{"n": "Cy", "c": 4, "w": "revolvers", "f": 16, "x": -0.2, "walk": 7.0, "hp": 0.4}, {"n": "Dot", "c": 5, "w": "carbine", "f": 1, "x": 0.0},
	{"n": "Eve", "c": 6, "w": "wrench", "f": 0, "x": 0.0, "emote": "excited"}, {"n": "Fig", "c": 2, "w": "rocketpod", "f": 4, "x": 0.0}]
var who: Array[RemotePlayer] = []
var seq := 0
var t := 0.0

func _ready() -> void:
	add_child(Terrain.new() if Game.flag("terrain") else Node3D.new())
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-45, 150, 0); s.shadow_enabled = true; add_child(s)
	var w := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("a9d7ee")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.75, 0.85); e.ambient_light_energy = 0.7; w.environment = e; add_child(w)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color("7fae55"); g.material_override = gm; add_child(g)
	var c := Camera3D.new(); add_child(c); c.position = Vector3(-4.2, 2.3, -4.6) if Game.flag("side") else Vector3(0, 2.0, -6.2); c.look_at(Vector3(0, 1.05, 0)); c.fov = 58
	for k in CAST.size():
		var r := RemotePlayer.new(); r.peer = k + 2; add_child(r); r.dress_as(CAST[k].n, CAST[k].c); who.append(r)
	for k in 2:
		var p := PingMarker.new(); p.setup(1, ["danger", "push"][k], RunSync.PING_LABEL[["danger", "push"][k]], ["Ada", "Bo"][k], RemotePlayer.color_of(k + 1)); add_child(p)
		p.position = Vector3(-9 + 18 * k, 0, 9)
	var em := Timer.new(); em.wait_time = 1.0; em.autostart = true; add_child(em)
	em.timeout.connect(func() -> void: for k in 3: who[[0, 4, 5][k]].emote(RunSync.EMOTES[(k + int(t)) % RunSync.EMOTES.size()]))

func _physics_process(dt: float) -> void:
	t += dt
	if Engine.get_physics_frames() % 3 != 0: return
	seq += 1
	for k in CAST.size():
		var d: Dictionary = CAST[k]
		var walk: float = d.get("walk", 0.0)
		# Walk on a small circle so the lineup stays in frame.
		var a := t * walk / 0.7 if walk > 0.0 else 0.0
		var p := Vector3((k - 2.5) * -1.55, 0, 0) + (Vector3(cos(a), 0, sin(a)) * 0.35 if walk > 0.0 else Vector3.ZERO)
		who[k].push_state(seq, p, (0.35 if k < 3 else -0.35), d.x, d.w, d.f, d.get("hp", 1.0), 100, seq * 1 & 255 if d.get("fire", false) else 0)
