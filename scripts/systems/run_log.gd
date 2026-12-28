class_name RunLog extends Node
## One file for every game somebody plays: user://game_logs/<when>_<map>.jsonl, a line of JSON for each thing that happens and a
## sample every few seconds. For reading afterwards how a run really went: how strong they were, what hurt them, how long the
## bosses lasted. Stays on this PC. No names, no addresses. Test games write none unless told to (--runlog).
const DIR := "user://game_logs"
const KEEP := 40
const EVERY := 5.0
const EVERY_BOSS := 1.0
## Nobody plays long enough to need more, and a runaway must not fill a disk.
const LINES := 20000
var path := ""
var _f: FileAccess
var _n := 0
var _t := 0.0
var _hurt := 0.0; var _hits := 0; var _worst := 0.0
var _shots := {}
var _acts := {}       ## uid of a boss -> what it was doing
var _fps_low := 999.0
var _over := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.automated() and not Game.flag("runlog"): set_process(false); return
	DirAccess.make_dir_recursive_absolute(DIR)
	var old := Array(DirAccess.get_files_at(DIR)).filter(func(n: String) -> bool: return n.ends_with(".jsonl")); old.sort()
	while old.size() >= KEEP: DirAccess.remove_absolute(DIR.path_join(old.pop_front()))
	path = DIR.path_join("%s_%s.jsonl" % [Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"), GameState.map])
	_f = FileAccess.open(path, FileAccess.WRITE)
	if _f == null: set_process(false); return
	_listen.call_deferred()

func _listen() -> void:
	var p := Game.player; var m := Game.bosses
	line("start", {"version": Net.version(), "map": GameState.map, "goal": GameState.goal, "seed": GameState.run_seed, "players": Net.player_count(), "host": Net.is_host(), "kills": GameState.kills, "level": Game.boons.level if Game.boons else 1,
		"os": OS.get_name(), "gpu": RenderingServer.get_video_adapter_name(), "screen": str(get_window().size)})
	GameState.phase_changed.connect(func(ph: GameState.Phase) -> void:
		line("phase", {"to": GameState.Phase.keys()[ph]})
		if ph in [GameState.Phase.VICTORY, GameState.Phase.DEFEAT]: _end(GameState.Phase.keys()[ph]))
	if p:
		p.hurt.connect(func(a: float, _from: Vector3) -> void: _hurt += a; _hits += 1; _worst = maxf(_worst, a))
		p.downed_changed.connect(func(on: bool) -> void: line("down" if on else "up", _me()))
		p.weapons.fired.connect(func(id: String) -> void: _shots[id] = _shots.get(id, 0) + 1)
		p.weapons.upgraded.connect(func(id: String, mk: int) -> void: line("gun", {"id": id, "mk": mk}))
	if Game.boons:
		Game.boons.leveled.connect(func(l: int, _h: float) -> void: line("level", {"level": l}))
		Game.boons.taken_changed.connect(func(id: String) -> void: line("card", {"id": id}))
		Game.boons.stat_picked.connect(func(id: String) -> void: line("stat", {"id": id}))
	if m:
		for s: Signal in [m.boss_started, m.miniboss_started]: s.connect(func(b: BigEnemy) -> void: if not _acts.has(b.uid): _acts[b.uid] = &""; line("boss", _boss(b).merged({"max_hp": b.max_hp, "might": b.might}).merged(_me())))
		m.boss_phase.connect(func(ph: int) -> void: line("boss_phase", {"phase": ph}))
		m.part_broken.connect(func(n: String) -> void: line("boss_part", {"part": n}))
		m.boss_defeated.connect(func() -> void: line("boss_down", {"who": "colossus", "dealt": _dealt(m.colossus), "took": GameState.boss_time}))
		m.miniboss_defeated.connect(func(b: BigEnemy) -> void: line("boss_down", {"who": b.kind, "dealt": _dealt(b)}))
	if Game.build:
		Game.build.built.connect(func(b: Building) -> void: line("built", {"id": b.data.id, "at": _spot(b.position)}))
		Game.build.upgraded.connect(func(b: Building) -> void: line("upgraded", {"id": b.data.id, "to": b.level}))
		Game.build.removed.connect(func(b: Building, broken: bool) -> void: line("lost" if broken else "sold", {"id": b.data.id, "lv": b.level}))
	if Game.siren: Game.siren.volume_changed.connect(func(v: int) -> void: line("siren", {"volume": v}))
	if Game.objectives: Game.objectives.zone_taken.connect(func(k: int) -> void: line("flag", {"zone": k}))
	if Game.elites: Game.elites.arrived.connect(func(n: int) -> void: line("elites", {"n": n}))

## at: seconds into the run.
func line(what: String, more := {}) -> void:
	if _f == null or _n >= LINES: return
	_n += 1; var d := {"at": snappedf(GameState.run_time, 0.1), "what": what}; d.merge(more); _f.store_line(JSON.stringify(d))

func _spot(q: Vector3) -> Array: return [roundi(q.x), roundi(q.z)]
func _me() -> Dictionary:
	var p := Game.player
	if p == null: return {}
	var id := p.weapons.current_id()
	return {"hp": snappedf(p.hp, 0.1), "hp_max": snappedf(p.max_hp, 0.1), "me": _spot(p.global_position), "gun": id, "mk": p.weapons.level(id), "ammo": p.weapons.shots_left(id), "gun_x": snappedf(p.weapons.damage_mult(), 0.01)}
func _boss(b: BigEnemy) -> Dictionary: return {"who": b.kind, "share": snappedf(b.hp / maxf(b.max_hp, 1.0), 0.001), "act": b.act, "phase": b.phase, "at_m": roundi(b.hall_distance())}
## Who took how much of its health.
func _dealt(b: BigEnemy) -> Dictionary:
	var out := {}
	if is_instance_valid(b):
		for k: String in b.dealt: out[k] = snappedf(b.dealt[k], 0.01) if k in ["hits", "hurt"] else snappedf(b.dealt[k] / maxf(b.max_hp, 1.0), 0.001)
	return out

func _process(dt: float) -> void:
	if _f == null or _over or not GameState.active() or get_tree().paused: return
	_fps_low = minf(_fps_low, 1.0 / maxf(dt / maxf(Engine.time_scale, 0.01), 0.0001)); _t -= dt
	var bigs := Game.bosses.active.filter(func(b: BigEnemy) -> bool: return is_instance_valid(b) and not b.dead) if Game.bosses else []
	# Every attack of a boss, and what it cost.
	for b: BigEnemy in bigs:
		if _acts.get(b.uid, &"") == b.act: continue
		_acts[b.uid] = b.act
		if b.act != &"walk": line("act", {"who": b.kind, "act": b.act, "hits": b.dealt.get("hits", 0), "hurt": snappedf(b.dealt.get("hurt", 0.0), 0.01)})
	if _t > 0.0: return
	_t = EVERY if bigs.is_empty() else EVERY_BOSS; _sample(bigs)

func _sample(bigs: Array) -> void:
	var d := _me(); var hall := Game.build.town_hall if Game.build else null; var guns := {}
	d.merge({"kills": GameState.kills, "kps": roundi(GameState.kps), "usd": int(Economy.bank.usd), "level": Game.boons.level if Game.boons else 1, "alive": Game.horde.alive_count if Game.horde else 0, "siren": Game.siren.volume if Game.siren else 0,
		"hall": snappedf(hall.ratio(), 0.01) if hall else 0.0, "hurt": snappedf(_hurt, 0.1), "hits": _hits, "worst": snappedf(_worst, 0.1), "shots": _shots.duplicate(), "fps": roundi(Engine.get_frames_per_second()), "fps_low": roundi(_fps_low), "players": Net.player_count()})
	if bigs.is_empty() and Game.build:
		for b: Building in Game.build.of_kind("turret"): var k := "%s%d" % [b.data.id, b.level]; guns[k] = guns.get(k, 0) + 1
		d["turrets"] = guns; d["buildings"] = Game.build.buildings.size()
	else: d["boss"] = bigs.map(_boss)
	line("now", d); _hurt = 0.0; _hits = 0; _worst = 0.0; _shots.clear(); _fps_low = 999.0
	# On the disk at once: a game that crashes is the one worth reading.
	_f.flush()

func _end(how: String) -> void:
	if _over: return
	_over = true; line("end", {"how": how, "kills": GameState.kills, "after": GameState.after, "boss_time": snappedf(GameState.boss_time, 0.1), "level": Game.boons.level if Game.boons else 1, "cards": Game.boons.taken.duplicate() if Game.boons else [], "stats": Game.player.stats.duplicate() if Game.player else []})
	if _f: _f.flush()
func _exit_tree() -> void:
	if not _over: _end("LEFT")
	if _f: _f.close(); _f = null
