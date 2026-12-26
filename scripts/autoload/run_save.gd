extends Node
## Save and continue. One slot for solo runs, user://run.save, gone when the run ends or another one starts. Co-op has
## its own, COOP: the host writes it, and so does the next in line with every copy it gets (host_move.gd), so that a run
## survives whoever drops out. And one checkpoint per Siren level, for the defeat screen: back_points() and RunFlow.back_to().
##
## The save is the late-join snapshot (Net.snapshot) plus what only a host knows. For the second part every system
## may offer two small methods, both optional:
##   save_state() -> Variant        plain values only, no objects
##   save_apply(state: Variant)     runs after net_apply, on a world that has just been built
## Systems in ORDER are asked by name. Any other node joins by adding itself to the group "run_save"; its node name
## is the key, so give it a fixed one. pick() and put() below copy plain variables by name, which is usually all it takes.
signal saved(ok: bool)

const PATH := "user://run.save"
const BACKUP := PATH + ".bak"
const TEMP := PATH + ".tmp"
const COOP := "user://coop.save"
const LEVEL := "user://level%d.save"
const MAGIC := 0x535A4D4F  ## "OMZS"
## Bump when an old save can no longer be read. New optional keys do not need it, but moving scenery does:
## salvage is stored by index.
const FORMAT := 2
## magic, format, raw size (4 bytes each), then the SHA-256 of the packed data.
const HEAD := 44
const EVERY := 120.0
const GROUP := &"run_save"
const ORDER: Array[StringName] = [&"boons", &"world", &"terrain", &"horde", &"build", &"siren", &"bosses", &"loot", &"turrets", &"units", &"gadgets", &"player", &"director", &"elites", &"dread", &"env", &"dawn", &"auto", &"hype", &"economy"]
const DAMAGED := "The saved run is damaged and cannot be opened."

## True while a saved run is being put back. Anything that greets a new run should look at this.
var loading := false
## The saved run is from before seeds shaped the land, see GameState.plain.
var plain := false
## True from loading until the player lets go of the pause.
var fresh := false
## GameState.run_time of the last save, -1 when this run has none yet.
var saved_at := -1.0
var _due := 0.0
var _paused := false
var _danger := false
var _task := -1
var _ok := true
## Seed of the run in the co-op slot, if this session wrote it.
var _coop_seed := -1
var _level := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.phase_changed.connect(_on_phase)

## Bots, tests and captures leave the slot alone unless they ask for it with --save.
func enabled() -> bool: return not Game.automated() or Game.flag("save")

## "" when the run can be saved right now, else why not, for the player.
func blocked() -> String:
	if Net.online and not Net.is_host(): return "The host saves this run"
	if unfit() != "": return unfit()
	if not enabled(): return "This run is not saved"
	return ""
## Can this moment be put into a save, or into the copy for the next host (host_move.gd)?
func unfit() -> String:
	if GameState.phase == GameState.Phase.BOSS or (Game.bosses and Game.bosses.finale != BossManager.Finale.NONE): return "No saving during the Colossus fight"
	if GameState.phase != GameState.Phase.PLAYING or Game.world == null or loading: return "There is no run to save"
	if Game.build == null or Game.build.town_hall == null or Game.build.town_hall.dead or Game.player == null: return "There is no run to save"
	return ""

## One line for the pause menu.
func status() -> String:
	var why := blocked()
	if why != "": return why
	if _task >= 0: return "Saving"
	if not _ok: return "The last save failed. Is the disk full?"
	return "Saved" if saved_at >= 0.0 else "Not saved yet"

func _process(_dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task): _join()
	if GameState.phase != GameState.Phase.PLAYING or Game.world == null: _paused = false; return
	var p := get_tree().paused and BossIntro.now == null
	if p != _paused:
		_paused = p
		if p: save_now()
		else: fresh = false
	if p: return
	if not Net.online and Game.siren and Game.siren.level > _level and unfit() == "": _level = Game.siren.level; _checkpoint()
	if GameState.run_time >= _due: _due = GameState.run_time + EVERY; save_now()
	# Killing the program is no way out of a lost fight either.
	var hall := Game.build.town_hall if Game.build else null
	if hall == null: return
	var r := hall.ratio()
	if r < 0.35 and not _danger: _danger = true; save_now()
	elif r > 0.6: _danger = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: save_now(true)

func _exit_tree() -> void: _join()

func _on_phase(p: GameState.Phase) -> void:
	match p:
		GameState.Phase.PLAYING:
			saved_at = -1.0; _due = EVERY; _danger = false; _ok = true; fresh = false
			_level = 1
			# Asked for in the menu. A co-op run leaves the solo slot alone, and the other way round.
			if not loading and enabled() and Net.is_host(): erase(_here()); if not Net.online: _forget_levels()
		GameState.Phase.DEFEAT, GameState.Phase.VICTORY:
			if not enabled(): return
			if p == GameState.Phase.DEFEAT: Records.note_furthest()
			elif not Net.online: _forget_levels()
			if not Net.online or Net.is_host() or _coop_seed == GameState.run_seed: erase(_here())

func _here() -> String: return COOP if Net.online else PATH

# ---------------------------------------------------------------- writing

## Collects the state now and writes it on a worker thread. wait: do not return before it is on disk.
func save_now(wait := false) -> bool:
	if blocked() != "": return false
	if saved_at == GameState.run_time:
		# Nothing has moved since. A failed write is worth another try.
		if wait: _join()
		if _task >= 0 or _ok: return true
	_join()
	var raw := var_to_bytes(gather())
	saved_at = GameState.run_time; _due = saved_at + EVERY
	if Net.online: _coop_seed = GameState.run_seed
	_task = WorkerThreadPool.add_task(_write.bind(raw, _here()), true, "Save the run")
	if wait: _join()
	return true

func _checkpoint() -> void:
	if _level < 2 or not enabled(): return
	_join(); _task = WorkerThreadPool.add_task(_write.bind(var_to_bytes(gather()), LEVEL % _level), true, "Save a checkpoint")
## Siren levels the player can go back to after a defeat, lowest first.
func back_points() -> Array[int]:
	var out: Array[int] = []
	for l in range(2, 7): if exists(LEVEL % l): out.append(l)
	return out
func _forget_levels() -> void: for l in back_points(): erase(LEVEL % l)

## The next in line keeps what the host sent. make runs on a worker thread and returns the packed run, empty when it is no good.
func keep_copy(make: Callable) -> void:
	if not enabled(): return
	_join(); _coop_seed = GameState.run_seed
	_task = WorkerThreadPool.add_task(func() -> void:
		var raw: PackedByteArray = make.call()
		if not raw.is_empty(): _write(raw, COOP), false, "Keep the co-op run")

func gather() -> Dictionary:
	var own := {}
	for k in ORDER:
		var o := _system(k)
		if o and o.has_method("save_state"): own[k] = o.call("save_state")
	for n in get_tree().get_nodes_in_group(GROUP):
		if n.has_method("save_state"): own["+" + String(n.name)] = n.call("save_state")
	var d := {"game": Net.version(), "head": summary(), "net": Net.snapshot(), "own": own}
	# Who is who, for the next host and for those who come back.
	if Net.online: d.merge({"people": Net.people, "salt": Net.salt, "lobby": Net.lobby, "term": Net.move.term})
	return d

## What the menu shows.
func summary() -> Dictionary:
	var s := Game.siren; var b := Game.build
	return {"twists": SeedTwist.on(), "talents": {"team": Talents.team, "rid": Talents.rid, "bean": Beans.of(1)}, "map": String(GameState.map), "size": String(GameState.size), "land": 2, "plain": GameState.plain, "kills": GameState.kills, "goal": GameState.goal, "time": GameState.run_time, "continued": GameState.continued,
		"when": int(Time.get_unix_time_from_system()), "siren": s.level if s else 1, "volume": s.volume if s else 0, "usd": int(Economy.bank.usd),
		"buildings": b.buildings.size(), "hall": b.town_hall.ratio(), "guns": Game.player.weapons.owned.size()}

func _system(k: StringName) -> Object:
	return Game.player if k == &"player" else Net._snap_system(k)

## Worker thread. The old save stays whole until the new one is complete, then becomes the backup.
func _write(raw: PackedByteArray, path: String) -> void:
	_ok = false
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	var h := PackedByteArray(); h.resize(12)
	h.encode_u32(0, MAGIC); h.encode_u32(4, FORMAT); h.encode_u32(8, raw.size())
	h.append_array(_sum(packed))
	var temp := path + ".tmp"; var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null: return
	f.store_buffer(h); f.store_buffer(packed); f.flush()
	var bad := f.get_error() != OK
	f.close()
	if bad or FileAccess.get_file_as_bytes(temp).size() != h.size() + packed.size(): DirAccess.remove_absolute(temp); return
	if FileAccess.file_exists(path) and DirAccess.rename_absolute(path, path + ".bak") != OK: return
	_ok = DirAccess.rename_absolute(temp, path) == OK

static func _sum(b: PackedByteArray) -> PackedByteArray:
	var c := HashingContext.new(); c.start(HashingContext.HASH_SHA256)
	if not b.is_empty(): c.update(b)
	return c.finish()

func _join() -> void:
	if _task < 0: return
	WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	if not _ok and Game.hud: Game.hud.toast("The run could not be saved. Is the disk full?", Color("#e8423a"))
	saved.emit(_ok)

func erase(path := PATH) -> void:
	_join()
	for p: String in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	saved_at = -1.0

# ---------------------------------------------------------------- reading

func exists(path := PATH) -> bool: return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

## {} when the slot is empty, else {why, note, data}. why is "" when the run can be continued.
func slot(path := PATH) -> Dictionary:
	_join()
	if not exists(path): return {}
	var a := _read(path)
	if a.why == "": return a
	var b := _read(path + ".bak")
	if not FileAccess.file_exists(path): return b
	if b.why != "": return a
	b.note = "The newest save could not be opened, so this is the one before it."
	return b

static func _read(path: String) -> Dictionary:
	var out := {"why": DAMAGED, "note": "", "data": {}}
	if not FileAccess.file_exists(path): return out
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() <= HEAD or b.decode_u32(0) != MAGIC: return out
	var v := b.decode_u32(4)
	if v != FORMAT:
		out.why = "This run was saved by %s version of the game and cannot be opened." % ("an older" if v < FORMAT else "a newer")
		return out
	var size := b.decode_u32(8); var packed := b.slice(HEAD)
	if size == 0 or size > 64_000_000 or b.slice(12, HEAD) != _sum(packed): return out
	var raw := packed.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size: return out
	var d = bytes_to_var(raw)
	if not d is Dictionary: return out
	out.why = _check(d)
	if out.why == "": out.data = d
	return out

## The file is whole. Does this version of the game still know everything in it?
static func _check(d: Dictionary) -> String:
	const OLD := "This run was saved by another version of the game and cannot be opened."
	if d.get("head") is Dictionary and int(d.head.get("land", 1)) < 2 and str(d.head.get("size", "small")) != "small" and str(d.head.get("map", "canyon")) != "ring": return "The bigger canyons have a new shape, so this run cannot be opened any more."
	if not (d.get("head") is Dictionary and d.get("net") is Dictionary and d.get("own") is Dictionary): return DAMAGED
	if not d.head.has_all(["map", "kills", "goal", "time", "continued", "when", "siren", "volume", "usd", "buildings", "hall", "guns"]): return OLD
	if not GameState.MAPS.has(StringName(d.head.map)): return OLD
	var n: Dictionary = d.net
	if not (n.get("state") is Dictionary and n.get("sys") is Dictionary and n.get("bank") is Dictionary and n.get("total") is Dictionary): return DAMAGED
	if not n.state.has_all(["phase", "goal", "seed", "splits", "stats", "live"]) or n.state.live.size() < 9: return OLD
	if not (n.sys.get(&"build") is Array and n.sys.get(&"siren") is Dictionary): return DAMAGED
	var hall := false
	for r in n.sys[&"build"]:
		if not r is Array or r.size() < 10: return OLD
		var b := DB.building(r[1])
		if b == null or r[4] < 1 or r[4] > maxi(b.top_level(), DB.siren.levels.size() if b.kind == "siren" else 1): return OLD
		if b.kind == "core": hall = true
	if not hall: return DAMAGED
	var z = d.own.get(&"horde"); var p = d.own.get(&"player")
	if not (z is Dictionary and p is Dictionary and p.get("guns") is Dictionary): return OLD
	if z.get("max", 0) != HordeManager.MAX or not z.get("f") is Dictionary or not z.f.has_all(["px", "pz", "hp", "spd", "tier", "variant", "live"]): return OLD
	for k in z.f: if typeof(z.f[k]) >= TYPE_ARRAY and z.f[k].size() != HordeManager.MAX: return OLD  # Single values may be among them.
	if not n.sys[&"siren"].has_all(["v", "l", "m", "u", "r", "s", "o", "c", "d"]): return OLD
	var o = d.own.get(&"build")
	if not (o is Dictionary and o.has_all(["own", "passives", "each"])): return OLD
	for id in p.guns.get("owned", []):
		if DB.weapon(id) == null: return OLD
	for id in p.guns.get("gadgets", []):
		if not DB.gadgets.has(id): return OLD
	return ""

# ---------------------------------------------------------------- continuing

## Builds the world and puts the saved run back into it, paused. Returns "" or why it did not work; then the title is back.
func resume(path := PATH) -> String:
	if Net.online: return "Leave the lobby first."
	var s := slot(path)
	if s.is_empty(): return "There is no saved run."
	if s.why != "": return s.why
	if path == COOP:
		var no := Net.move.reopen(s.data)
		if no != "": return no
	elif not restore(s.data): _give_up(); return DAMAGED
	# Write the count down at once: a run that crashed and came back was continued too.
	saved_at = -1.0; save_now()
	fresh = true
	if Game.hud:
		if Game.hud.has_method("catch_up"): Game.hud.call("catch_up")
		if s.note != "": Game.hud.toast(s.note, Color("#ffc93c"))
		if not Game.flag("bot"): Game.hud.open_pause()
	_paused = get_tree().paused
	return ""

## Builds a world and puts d back into it. again: a player asked for it, so the run counts as continued. Not so for
## whoever takes over from a host.
func restore(d: Dictionary, again := true) -> bool:
	loading = true
	# Saved before seeds did anything: the same land, and no surprises in the middle of a run.
	if not d.head.has("twists"): d.net.state.seed = -absi(int(d.net.state.seed))
	plain = bool(d.head.get("plain", not d.head.has("size")))
	Net.start_session(d.net.state.seed, d.net.state.goal, StringName(d.head.map), d.head.get("talents", {"team": {}, "rid": "%d.old" % absi(int(d.net.state.seed))}), StringName(d.head.get("size", "small")))
	var ok := Game.world != null and Game.world.is_node_ready() and Game.player != null
	if ok: _apply(d); ok = _whole(d)
	loading = false
	if ok: GameState.continued = int(d.head.continued) + int(again); _level = Game.siren.level
	return ok

func _apply(d: Dictionary) -> void:
	# The engine cannot tell us where its dice were, so they roll on from a new but repeatable place.
	seed(hash([d.net.state.seed, d.head.kills, d.head.continued, d.head.time]))
	# Old earnings are not news.
	Economy.total_earned = Economy.fold(d.net.total)
	Net.apply_snapshot(d.net)
	for k in ORDER:
		var o := _system(k); LoadingScreen.beat("saved run")
		if o and d.own.has(k) and o.has_method("save_apply"): o.call("save_apply", d.own[k])
	for n in get_tree().get_nodes_in_group(GROUP):
		var k := "+" + String(n.name)
		if d.own.has(k) and n.has_method("save_apply"): n.call("save_apply", d.own[k])

## A script error half way through loading does not stop the game, so look at the result before handing it over.
func _whole(d: Dictionary) -> bool:
	return GameState.phase == GameState.Phase.PLAYING and String(GameState.map) == d.head.map and String(GameState.size) == str(d.head.get("size", "small")) and GameState.kills == int(d.head.kills) \
		and Game.siren.level == int(d.head.siren) and Game.siren.volume == int(d.head.volume) and int(Economy.bank.usd) == int(d.head.usd) \
		and Game.build.buildings.size() == d.net.sys[&"build"].size() and Game.build.town_hall != null and Game.build.town_hall.hp > 0.0 \
		and Game.horde.alive_count == (d.own[&"horde"].live as PackedByteArray).count(1) and Game.player.weapons.owned.size() == d.own[&"player"].guns.owned.size()

func _give_up() -> void:
	Net.session = {}; Net.last_error = DAMAGED
	var m := get_tree().current_scene
	if m and m.has_method("show_menu"): m.call("show_menu")

# ---------------------------------------------------------------- helpers for save_state and save_apply

## The named variables of o that exist, by name.
static func pick(o: Object, names: Array) -> Dictionary:
	var out := {}
	for n: String in names:
		if n in o: out[n] = o.get(n)
	return out

## The way back. Names that are gone or changed their type are skipped. Lists are filled in place, so typed ones stay typed.
static func put(o: Object, d: Dictionary) -> void:
	for n: String in d:
		if not n in o: continue
		var now = o.get(n); var v = d[n]
		if (now is Array and v is Array) or (now is Dictionary and v is Dictionary): now.assign(v)
		elif typeof(now) == typeof(v) or (now is float and v is int): o.set(n, v)
