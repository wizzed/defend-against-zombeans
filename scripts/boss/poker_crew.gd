class_name PokerCrew extends Node3D
## The little ones of the Poker Bean: ordinary Runners of the horde, small and quick to fall, each behind a card and under a visor.
## This only draws what they wear, on every machine. A friend may hear of them before their bodies are born, so names wait a while.
const MOST := 48
const SMALL := 0.72
const FRAIL := 0.6
const WAIT := 2.0
static var now: PokerCrew
var _ids := {}
var _mm: MultiMesh

static func count() -> int: return now._ids.size() if is_instance_valid(now) else 0
static func join(ids: PackedInt32Array) -> void:
	if Game.bosses == null: return
	if not is_instance_valid(now): now = PokerCrew.new(); now.name = "PokerCrew"; Game.bosses.add_child(now)
	for id in ids: now._ids[id] = WAIT

func _ready() -> void:
	if DisplayServer.get_name() == "headless" or not ModelLib.has_model("boss/pokerkit"): return
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.mesh = ModelLib.mesh("boss/pokerkit"); _mm.instance_count = MOST * 2; _mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new(); i.multimesh = _mm
	i.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 200, 1200)); add_child(i)

func _process(dt: float) -> void:
	var h := Game.horde; var n := 0
	if h == null: return
	for id: int in _ids.keys():
		if h.live[id] == 0 or h.bossed[id] == 0 or h.tier[id] != 1:
			# Seen before: gone. Never seen: not born over here yet.
			_ids[id] -= dt
			if _ids[id] <= 0.0 or Net.is_host(): _ids.erase(id)
			continue
		if _ids[id] > 0.0:
			_ids[id] = 0.0
			if not Net.is_host(): h.scl[id] = minf(h.scl[id], SMALL * float(DB.tiers[1].scale))
		if _mm == null or n >= _mm.instance_count: continue
		var s := h.scl[id]; var sway := sin(Time.get_ticks_msec() * 0.012 + id) * 0.1
		_mm.set_instance_transform(n, Transform3D(Basis.from_euler(Vector3(0, atan2(h.fsin[id], h.fcos[id]), sway)).scaled(Vector3.ONE * s), Vector3(h.px[id], h.py[id] + h.hop[id], h.pz[id]))); n += 1
	if _mm: _mm.visible_instance_count = n
	if _ids.is_empty(): queue_free(); now = null
