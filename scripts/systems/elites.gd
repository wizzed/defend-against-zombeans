class_name Elites extends Node3D
## Elite squads on a clock of their own. From the first ring on, one arrives every few minutes, whatever the Siren does, and
## each is tougher than the last. Bosses are rung for; these come by themselves. The clock rests while a boss is about and
## stops before the finale. Numbers: data/elites.json. Reasons: docs/ELITES.md.
##
## An elite is an ordinary zombean of the horde with grade HordeManager.ELITE, so it is steered, shot, saved, sent to friends and
## counted (as one kill) like any other. This node decides when they come, how strong they are and what they pay, keeps
## them awake, and draws the crown and the health bar over each head. The host decides; every machine runs the same clock.
signal warned(n: int)
signal arrived(n: int)

enum { REST, RUNS, HELD }
const GOLD := Color("#ffc93c")
const RED := Color("#e8423a")
const ROMAN: Array[String] = ["", "", " II", " III", " IV", " V", " VI", " VII", " VIII", " IX", " X"]
const TELL := 0.25
const CLOCK := 5.0

static var data := {}
## Tests about something else are left alone, unless they ask with --elites.
var off := Game.flag("test") and not Game.flag("elites")
## The first ring starts the clock.
var on := false
## Seconds until squad number n arrives, n from 1.
var t := 0.0
var n := 1
var _said := false
## Everyone who is alive: id -> health at birth.
var living := {}
## What one of the last squad pays, on top of an ordinary kill.
var _each := 0.0
var _tell_t := 0.0; var _clock_t := 0.0
var _at := {}
var _crowns: MultiMesh; var _bars: MultiMesh

func _enter_tree() -> void:
	if data.is_empty(): data = JSON.parse_string(FileAccess.get_file_as_string("res://data/elites.json"))
	Game.elites = self; t = every()
func _exit_tree() -> void: if Game.elites == self: Game.elites = null

# ---------------------------------------------------------------- how strong

static func every() -> float: return float(data.every_easy if GameState.easy() else data.every)
## Every world has its own order: all of them come once per round, never the same twice running, and the first squad of a run is never
## one of the armoured ones. Suites and bots measure the plain order, unless they ask, see BossManager.drawn().
static var _rounds: Array[Array] = []
static var _rounds_of := 0
static func squad(k: int) -> Dictionary:
	var many: int = data.squads.size(); var r := (k - 1) / many
	if not BossManager.drawn(): return data.squads[(k - 1) % many]
	if _rounds_of != GameState.dice(): _rounds_of = GameState.dice(); _rounds.clear()
	while _rounds.size() <= r:
		var n_ := _rounds.size(); var q: Array = range(many); GameState.mix(q, GameState.rolls(["elites", n_]))
		var bad := func(i: int) -> bool: return int(data.squads[q[i]].tier) >= 3 if n_ == 0 else q[i] == _rounds[-1][-1]
		if bad.call(0): var i: int = range(1, many).filter(func(x: int) -> bool: return not bad.call(x))[0]; var was: int = q[0]; q[0] = q[i]; q[i] = was
		_rounds.append(q)
	return data.squads[_rounds[r][(k - 1) % many]]
## "Bruisers", and from their second visit on "Bruisers II".
static func title(k: int) -> String:
	var r: int = (k - 1) / data.squads.size() + 1
	return String(squad(k).name) + (ROMAN[r] if r < ROMAN.size() else " %d" % r)
static func count(k: int, crew := 1) -> int:
	var c: Array = data.count
	var few := minf(float(c[0]) + (k - 1) * float(data.count_step), float(c[1])) * float(squad(k).count)
	return maxi(3, roundi(few * (1.0 + float(data.friend) * (crew - 1))))
## The health one of tier `tier` comes with in squad k. The Siren's level says how far the village is, the number how late it is.
static func hp_of(k: int, tier := -1, level := -1) -> float:
	if level < 1: level = Game.siren.level if Game.siren else 1
	var q := squad(k)
	if tier >= 0 and int(q.tier) != tier:
		for x: Dictionary in data.squads: if int(x.tier) == tier: q = x
	var by: Array = data.hp
	return float(by[clampi(level, 1, by.size()) - 1]) * pow(float(data.grow), k - 1) * float(q.hp) * GameState.grit() \
		* (float(data.easy_hp) if GameState.easy() else float(data.brutal_hp) if GameState.goal > GameState.GOAL else 1.0)
static func of_tier(tier: int) -> Dictionary:
	for q: Dictionary in data.squads: if int(q.tier) == tier: return q
	return data.squads[0]
## What the best gun on the field does to one body in a second, as the host sees it.
static func firepower() -> float:
	var out := 0.0
	if Game.gadgets == null or Game.horde == null: return out
	for peer: int in Game.players:
		for g: String in Game.gadgets.loadout(peer).weapons:
			var w: WeaponData = Game.gadgets.gun_of(peer, g)
			if w == null: continue
			var hit := w.volley() * Boons.gun_of(peer, g) * Boons.might(); var rate := w.rate * Boons.mult(&"gun_rate")
			out = maxf(out, hit * rate)
	return out * Game.horde.hand_fury()
## Set by the host when a squad comes, the same on every machine: they stand this much, however well armed the village is.
var tough := 0.0
## The most one blow can take from this one.
func bite(id: int) -> float: return float(living.get(id, Game.horde.hp[id])) * float(data.bite)
## The squad that walks now is the one before the next.
func birth_hp(tier: int) -> float: return maxf(hp_of(maxi(1, n - 1), tier), tough * float(of_tier(tier).hp)) * float(DB.coop_hp[clampi(Net.player_count() - 1, 0, 3)])
func fist(tier: int) -> float:
	return float(of_tier(tier).fist) * minf(1.0 + float(data.fist_grow) * maxi(0, n - 2), float(data.fist_most)) * (float(data.easy_fist) if GameState.easy() else 1.0)

# ---------------------------------------------------------------- the clock

func left() -> int: return living.size()
## A boss is about, or the last kill is made: nobody else comes.
static func held() -> bool:
	var b := Game.bosses
	return is_instance_valid(BossIntro.now) or GameState.phase != GameState.Phase.PLAYING or GameState.kills >= GameState.goal \
		or (b != null and (b.fighting() or not b._calls.is_empty() or b.finale != BossManager.Finale.NONE))
func state() -> int: return REST if off or not on else HELD if held() else RUNS
## 1 right after a squad came, 0 when the next one is here.
func share() -> float: return clampf(t / every(), 0.0, 1.0)
func soon() -> bool: return state() == RUNS and t <= float(data.warn)

func _physics_process(dt: float) -> void:
	if off or Game.horde == null: return
	_keep()
	if not on:
		if Net.is_host() and GameState.phase == GameState.Phase.PLAYING and Game.siren and not Game.siren.relaxed: Net.broadcast(&"elites", &"ev_clock", [true, n, every()])
		return
	if state() == RUNS:
		t = maxf(0.0, t - dt)
		if Net.is_host():
			if t <= float(data.warn) and not _said: Net.broadcast(&"elites", &"ev_warn", [n])
			if t <= 0.0: _send()
	if not Net.is_host() or not Net.online: return
	_clock_t -= dt; _tell_t -= dt
	if _clock_t <= 0.0: _clock_t = CLOCK; Net.broadcast_others(&"elites", &"ev_clock", [on, n, t])
	if _tell_t <= 0.0 and not living.is_empty():
		_tell_t = TELL; var ids := PackedInt32Array(); var part := PackedFloat32Array()
		for id: int in living: ids.append(id); part.append(Game.horde.hp[id] / living[id])
		Net.broadcast_others(&"elites", &"ev_health", [ids, part])

func ev_clock(running: bool, k: int, left_t: float) -> void:
	if k != n: _said = false
	on = running; n = k
	# Two clocks that agree are left alone, or the bar would twitch.
	if absf(t - left_t) > 0.7: t = left_t
func ev_warn(k: int) -> void:
	_said = true; warned.emit(k); Audio.play(&"herald_horn", 2.0, 1.15)
	if Game.hud: Game.hud.banner("ELITES IN %d" % roundi(t), "%s are on their way" % title(k), RED, "crown", 4)
func ev_squad(k: int, count_: int, bearing: float, stand: float) -> void:
	n = k + 1; tough = stand; t = every(); _said = false; arrived.emit(k)
	Audio.play(&"horde_howl", 3.0); Audio.play(&"herald_horn", 3.0, 0.9)
	if Game.hud: Game.hud.banner(title(k).to_upper(), "%d elites. Good gold on every head" % count_, GOLD, "crown", 5)
	if Game.director: Game.director.front_opened.emit(bearing, false)
func ev_health(ids: PackedInt32Array, part: PackedFloat32Array) -> void:
	for i in mini(ids.size(), part.size()): if living.has(ids[i]): Game.horde.hp[ids[i]] = living[ids[i]] * part[i]

# ---------------------------------------------------------------- arriving

## Host only: the squad comes up in one place on their nearest land, out of one portal or burrow, a big one in two.
func _send() -> void:
	var h := Game.horde; var d := Game.director; var k := n; var q := squad(k)
	var many := mini(count(k, Net.player_count()), int(data.most) - left()); many = mini(many, h.capacity_left() - 32)
	var doors := _doors(2 if many >= 8 else 1, k)
	n = k + 1 # hp and fists go by the squad that is walking
	var b := Game.bosses; var purse := maxf(float(data.pay_least) * sqrt(maxf(50.0, GameState.kills)) * (Game.siren.usd_mult() if Game.siren else 1.0), b.income() if b else 0.0) * float(data.pay)
	_each = purse / maxi(1, many)
	# Friends hear of the squad before its first head is born, so everyone gives it the same health.
	Net.broadcast(&"elites", &"ev_squad", [k, maxi(0, many), atan2(doors[0].x, doors[0].y), firepower() * float(data.stand) * (float(data.easy_hp) if GameState.easy() else 1.0)])
	for i in many:
		var s: Vector3 = doors[i % doors.size()]; var a := i * 2.4; var r := s.z * sqrt((i + 0.5) / many)
		var at: Vector2 = d._settle(Vector2(s.x + cos(a) * r, s.y + sin(a) * r))
		if at == Vector2.INF: var site: Vector3 = d.pick_site(); at = Vector2(site.x + cos(a) * 2.0, site.z + sin(a) * 2.0)
		h.spawn(int(q.tier), at.x, at.y, 0, HordeManager.ELITE)
## Places to come from: x, z and how far around.
func _doors(want: int, k: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if Game.director.on_land():
		for x: float in Terrain.GATES: if not (Game.objectives and Game.objectives.shut_gate(x)): out.append(Vector3(x, Game.director.land_z - 8.0, 5.0))
	elif Terrain.canyon():
		for x: float in Terrain.GATES: if not (Game.objectives and Game.objectives.shut_gate(x)): out.append(Vector3(x, WaveDirector.SPAWN_NEAR - 5.0, 5.0))
	else:
		for s: Vector4 in Game.terrain.sources(): if Game.director._open_source(s): out.append(Vector3(s.x, s.y, maxf(3.0, s.z * 0.6)))
	if out.is_empty(): var p: Vector3 = Game.director.pick_site(); out.append(Vector3(p.x, p.z, 5.0))
	GameState.mix(out, GameState.rolls(["doors", k]))
	return out.slice(0, want)

# ---------------------------------------------------------------- while they live (called by HordeManager)

func born(id: int) -> void: living[id] = maxf(1.0, Game.horde.hp[id])
## Host only: the bounty flies out of it.
func fell(id: int, src: int) -> void:
	living.erase(id)
	if src == HordeManager.Src.CHEAT or not GameState.active(): return
	var usd := _each * Boons.mult(&"boss_pay")
	if usd < 1.0: return
	if Game.bosses: Game.bosses._purses += usd
	if Game.loot == null: Economy.earn("usd", usd); return
	var p := Vector3(Game.horde.px[id], Game.horde.py[id], Game.horde.pz[id])
	for k in 4: Game.loot.drop(p + Vector3(cos(k * 1.57), 0, sin(k * 1.57)) * 1.2, "usd", ceili(usd / 4.0))
func _keep() -> void:
	var h := Game.horde
	for id: int in living.keys():
		if h.live[id] == 0 or h.grade(id) != HordeManager.ELITE: living.erase(id); continue
		# They do not sleep, whatever the Siren does.
		h.wake_t[id] = HordeManager.WAKE_TIME

# ---------------------------------------------------------------- crowns and health bars

const BAR := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying flat vec4 d;
void vertex() {
	d = INSTANCE_CUSTOM; vec3 at = MODEL_MATRIX[3].xyz; float far = length(CAMERA_POSITION_WORLD - at);
	vec4 v = VIEW_MATRIX * vec4(at, 1.0); v.xy += VERTEX.xy * vec2(1.7, 0.24) * clamp(far / 22.0, 1.0, 2.6); POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec2 u = UV; vec2 rim = vec2(0.03, 0.2); vec3 c = vec3(0.015, 0.008, 0.02);
	if (u.x > rim.x && u.x < 1.0 - rim.x && u.y > rim.y && u.y < 1.0 - rim.y) c = (u.x - rim.x) / (1.0 - 2.0 * rim.x) < d.x ? mix(vec3(0.80, 0.03, 0.02), vec3(1.0, 0.48, 0.02), d.x) : vec3(0.07, 0.035, 0.09);
	ALBEDO = c;
}"
func _ready() -> void:
	var gold := StandardMaterial3D.new(); gold.albedo_color = Color("#ffc21a"); gold.emission_enabled = true; gold.emission = Color("#ff9d0a"); gold.emission_energy_multiplier = 0.9; gold.roughness = 0.4; gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	_crowns = _many(_crown(), gold, false)
	var quad := QuadMesh.new(); var sh := Shader.new(); sh.code = BAR; var m := ShaderMaterial.new(); m.shader = sh
	_bars = _many(quad, m, true)
func _many(mesh: Mesh, mat: Material, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = 64; mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = mat; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 200, 1200)); add_child(i)
	return mm
## Five points on a ring, one metre across.
static func _crown() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); const POINTS := 5
	for k in POINTS * 2:
		var a := TAU * k / (POINTS * 2); var b := TAU * (k + 1) / (POINTS * 2)
		var lo := Vector3(cos(a), 0, sin(a)) * 0.42; var lo2 := Vector3(cos(b), 0, sin(b)) * 0.42
		var up := Vector3(cos(a), 0, sin(a)) * 0.5 + Vector3.UP * (0.58 if k % 2 == 0 else 0.24); var up2 := Vector3(cos(b), 0, sin(b)) * 0.5 + Vector3.UP * (0.58 if k % 2 == 1 else 0.24)
		for v: Vector3 in [lo, up, up2, lo, up2, lo2]: st.set_normal(Vector3(v.x, 0.1, v.z).normalized()); st.add_vertex(v)
	return st.commit()

func _process(dt: float) -> void:
	var h := Game.horde; var c := 0; var w := 0
	if h == null or living.is_empty():
		if _crowns.visible_instance_count != 0: _crowns.visible_instance_count = 0; _bars.visible_instance_count = 0; _at.clear()
		return
	var spin := Basis(Vector3.UP, Time.get_ticks_msec() * 0.0012); var follow := 1.0 - exp(-dt * 18.0)
	for id: int in living:
		if c >= 64: break
		# Nobody is seen before it has climbed out.
		if h.live[id] == 0 or h.pz[id] < h.veil_z or h.rise[id] > 0.0: continue
		var top := h.scl[id] * DB.tiers[h.tier[id]].height; var to := Vector3(h.px[id], h.py[id] + h.hop[id], h.pz[id])
		var was: Vector3 = _at.get(id, to); var p := to if was.distance_squared_to(to) > 16.0 else was.lerp(to, follow); _at[id] = p
		_crowns.set_instance_transform(c, Transform3D(spin.scaled(Vector3.ONE * (0.55 + top * 0.16)), p + Vector3.UP * (top * 1.03 + 0.1))); c += 1
		var f := clampf(h.hp[id] / living[id], 0.0, 1.0)
		if f < 0.995: _bars.set_instance_transform(w, Transform3D(Basis(), p + Vector3.UP * (top * 1.16 + 0.85))); _bars.set_instance_custom_data(w, Color(f, 0, 0, 0)); w += 1
	_crowns.visible_instance_count = c; _bars.visible_instance_count = w
	if _at.size() > 64: _at.clear()

# ---------------------------------------------------------------- saving and joining late

func save_state() -> Dictionary: return {"on": on, "t": t, "n": n, "said": _said, "each": _each, "tough": tough, "full": living.duplicate()}
func save_apply(s: Dictionary) -> void:
	on = s.on; t = s.t; n = s.n; _said = s.said; _each = s.each; tough = float(s.get("tough", 0.0)); _full(s.full)
func net_state() -> Dictionary: return save_state()
func net_apply(s: Dictionary) -> void: save_apply(s)
## A friend may get the list before the bodies: born() fills in the rest.
func _full(d: Dictionary) -> void:
	living.clear()
	for id: int in d: if Game.horde and Game.horde.live[id] == 1 and Game.horde.grade(id) == HordeManager.ELITE: living[id] = float(d[id])
