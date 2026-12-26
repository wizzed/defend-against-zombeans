class_name RunSync extends Node
## Everything about a run that is not the horde: teammates at 20 Hz, the clock, kills and stats
## at 4 Hz, damage and healing forwarded to the owning machine, revives, pings and emotes.
const STATE_EVERY := 3           ## physics frames: 20 Hz
const RUN_EVERY := 15            ## 4 Hz
const PS := 21                   ## bytes per player state
const NO_WEAPON := 255
const F_DOWN := 1; const F_DEAD := 2; const F_BUILD := 4; const F_AIR := 8; const F_SPRINT := 16; const F_RELOAD := 32
const EMOTES: Array[String] = ["excited", "smug", "surprised", "confused", "angry", "sleepy", "dizzy"]
const EMOTE_TIME := 5.0
const PING_LABEL := {"look": "Look here", "danger": "Zombeans!", "defend": "Defend here", "push": "Push out here", "relay": "Hold the relay", "boss": "Boss!", "loot": "Loot here", "help": "Help!"}
const MAX_PINGS_EACH := 2

var _f := 0
var _seq := 0
var _shots := 0
var _hooked: WeaponController
var _states := {}                ## host: peer -> last raw state
var _heard := {}                 ## host: peer -> msec of that state
var _ping_cd := {}
var _pings: Array[PingMarker] = []
var _weapon_ids: Array[String] = []
var _stats_dirty := 0

func _ready() -> void:
	for k in DB.weapons: _weapon_ids.append(k)
	for k in DB.gadgets: _weapon_ids.append(k)
	Net.peers_changed.connect(_refresh)
	GameState.phase_changed.connect(_on_phase)

func stop() -> void:
	_states.clear(); _heard.clear(); _seq = 0; _hooked = null; _shots = 0
	for p in _pings:
		if is_instance_valid(p): p.queue_free()
	_pings.clear()
	for id: int in Game.players.keys():
		var n: Node = Game.players[id]
		if is_instance_valid(n) and n is RemotePlayer: Game.players.erase(id); n.queue_free()

func forget(peer: int) -> void: _states.erase(peer); _heard.erase(peer)
## Host: when this player's machine last said where it is. It does so 20 times a second.
func heard_at(peer: int) -> int: return _heard.get_or_add(peer, Time.get_ticks_msec())

## Host: a peer just got its snapshot.
func welcome(peer: int) -> void:
	_stats_dirty = 0; _heard[peer] = Time.get_ticks_msec()
	Net.broadcast_others(&"net", &"ev_chat", [0, "%s joined" % Net.name_of(peer)])
	Net.ev_chat(0, "%s joined" % Net.name_of(peer))

## Where somebody who joins stands: inside the base, on free ground, as near to the usual doorstep as possible.
static func landing() -> Vector3:
	var at := Game.world.spawn_point(); var b := Game.build
	if b == null: return at
	# First with room to walk, then anywhere a body fits, last also outside the border.
	for pass_n in 3:
		for r in range(0, 90):
			for k in maxi(1, r * 4):
				var a := TAU * k / maxf(1.0, r * 4.0); var q := at + Vector3(cos(a), 0, sin(a)) * r
				if Terrain.inside(q.x, q.z, 1.0) and (pass_n == 2 or b.inside_border(q)) and b._room_at(q, pass_n == 0) and not _on_pad(b, q): return b._ground(q)
	return b.open_spot(at)
## Portals and jump pads would send them away at once.
static func _on_pad(b: BuildSystem, q: Vector3) -> bool:
	return b.in_radius(q, 4.0).any(func(x: Building) -> bool: return x.data.kind in ["portal", "jump_pad", "spikes"] and x.edge_distance(q) < 0.6)

## Teammates in the world follow the roster.
func _refresh() -> void:
	if Game.world == null: return
	if Net.is_host() and Game.horde:
		Game.horde.set_player_count(Net.player_count())
		if Game.bosses and Game.bosses.has_method("set_player_count"): Game.bosses.call("set_player_count", Net.player_count())
	for id: int in Game.players.keys():
		if Game.players[id] is RemotePlayer and not Net.in_run(id):
			Game.players[id].queue_free(); Game.players.erase(id)
	if not Net.online or not Net.in_run(Net.my_id()): return
	for id: int in Net.roster:
		if id == Net.my_id() or not Net.roster[id].in_run: continue
		if not Game.players.has(id):
			var r := RemotePlayer.new(); r.name = "P%d" % id; r.peer = id
			(Game.world.get_node("Players") if Game.world.has_node("Players") else Game.world).add_child(r)
			Game.players[id] = r
		(Game.players[id] as RemotePlayer).dress_as(Net.name_of(id), Net.roster[id].color)

## Client: seconds without a word from the host, who otherwise speaks 20 times a second. ENet alone needs up to half a
## minute to notice, because it doubles its waits. Counted in game time, so a hitch on this machine does not count.
const SILENCE := 8.0
var _quiet := 0.0
func _physics_process(dt: float) -> void:
	if Game.player == null: return
	_f += 1
	_watch_gun(); _watch_fall(dt)
	if not Net.online or not Net.synced: _quiet = 0.0; return
	if not Net.is_host():
		_quiet += dt
		if _quiet > SILENCE: _quiet = 0.0; Net.host_silent(); return
	if _f % STATE_EVERY == 0: _send_states()
	if _f % RUN_EVERY == 0 and Net.is_host(): _send_run()

## Going down calls for help by itself. Holding Interact for a second gives up on it: no more help, and the usual wait for the Town Hall.
var _fell := false; var _quit_t := 0.0
func _watch_fall(dt: float) -> void:
	var p := Game.player
	if p.downed and not _fell and Net.player_count() > 1: Net.send_cmd(&"net", &"cmd_ping", ["help", p.global_position + Vector3.UP])
	_fell = p.downed
	_quit_t = _quit_t + dt if p.downed and not p.dead and Net.player_count() > 1 and not (Game.hud and Game.hud.any_open()) and Input.is_action_pressed("interact") else 0.0
	if _quit_t >= 1.0: _quit_t = 0.0; p.pass_out()

func _watch_gun() -> void:
	if Game.player.weapons == null or Game.player.weapons == _hooked: return
	_hooked = Game.player.weapons
	if _hooked.has_signal("fired"): _hooked.connect("fired", func(_id: String) -> void: _shots = (_shots + 1) & 255)

# ---------------------------------------------------------------- players, 20 Hz

func _my_state() -> PackedByteArray:
	var p := Game.player; var b := PackedByteArray(); b.resize(PS)
	_seq = (_seq + 1) & 0xFFFF
	b.encode_u32(0, Net.my_id()); b.encode_u16(4, _seq)
	b.encode_s16(6, clampi(roundi(p.global_position.x * 100), -32767, 32767))
	b.encode_s16(8, clampi(roundi(p.global_position.y * 100), -32767, 32767))
	b.encode_s16(10, clampi(roundi(p.global_position.z * 100), -32767, 32767))
	var yaw: float = p.yaw if "yaw" in p else p.rotation.y
	var pitch: float = p.pitch if "pitch" in p else 0.0
	b.encode_u16(12, int(fposmod(yaw, TAU) / TAU * 65535.0))
	b.encode_s8(14, clampi(roundi(pitch / 1.6 * 127.0), -127, 127))
	b[15] = maxi(-1, _weapon_ids.find(p.weapons.current_id())) & 255 if p.weapons else NO_WEAPON
	var fl := 0
	if p.downed: fl |= F_DOWN
	if p.get("dead"): fl |= F_DEAD
	if p.build_mode: fl |= F_BUILD
	if not p.is_on_floor(): fl |= F_AIR
	if p.get("sprinting"): fl |= F_SPRINT
	if p.weapons and p.weapons.reloading > 0.0: fl |= F_RELOAD
	b[16] = fl
	b[17] = clampi(ceili(p.hp / maxf(p.max_hp, 1.0) * 255.0), 0, 255)
	b.encode_u16(18, clampi(int(p.max_hp), 0, 65535))
	b[20] = _shots
	return b

func _send_states() -> void:
	var mine := _my_state()
	if not Net.is_host(): _rpc_state.rpc_id(1, mine); return
	_states[1] = mine
	for peer: int in Net.roster:
		if peer == 1 or not Net.roster[peer].in_run: continue
		var b := PackedByteArray()
		for k: int in _states:
			if k != peer: b.append_array(_states[k])
		_rpc_states.rpc_id(peer, b)

@rpc("any_peer", "call_remote", "unreliable_ordered", 4)
func _rpc_state(b: PackedByteArray) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if b.size() != PS or not Net.is_host() or not Net.in_run(peer): return
	b.encode_u32(0, peer)  # Nobody speaks for somebody else.
	_states[peer] = b; _heard[peer] = Time.get_ticks_msec()
	_take_state(b, 0)

## The first word of a newcomer goes the safe way: on a bad line the quick packets may be held back for a while, and until
## the first one arrives nobody sees them. Channel 0, behind the roster that brings their body.
func arrive() -> void: _rpc_here.rpc_id(1, _my_state())
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_here(b: PackedByteArray) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if b.size() != PS or not Net.is_host() or not Net.in_run(peer): return
	b.encode_u32(0, peer); _states[peer] = b; _heard[peer] = Time.get_ticks_msec(); _take_state(b, 0)
	for p: int in Net.roster: if p != 1 and p != peer and Net.roster[p].in_run: _rpc_there.rpc_id(p, b)
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_there(b: PackedByteArray) -> void: if Net.synced and b.size() == PS: _take_state(b, 0)

@rpc("authority", "call_remote", "unreliable_ordered", 4)
func _rpc_states(b: PackedByteArray) -> void:
	_quiet = 0.0
	if not Net.synced: return
	for o in range(0, b.size() - PS + 1, PS): _take_state(b, o)

func _take_state(b: PackedByteArray, o: int) -> void:
	var r := Game.players.get(b.decode_u32(o)) as RemotePlayer
	if r == null: return
	var w := b[o + 15]
	r.push_state(b.decode_u16(o + 4),
		Vector3(b.decode_s16(o + 6), b.decode_s16(o + 8), b.decode_s16(o + 10)) * 0.01,
		b.decode_u16(o + 12) / 65535.0 * TAU, b.decode_s8(o + 14) / 127.0 * 1.6,
		_weapon_ids[w] if w < _weapon_ids.size() else "", b[o + 16], b[o + 17] / 255.0, b.decode_u16(o + 18), b[o + 20])

## Host: zombies, bosses and medics act on a RemotePlayer; its owner keeps the real health bar.
func forward_hurt(peer: int, amount: float, full := false) -> void: Net.send_to(peer, &"net", &"ev_hurt", [amount, full])
func forward_heal(peer: int, amount: float) -> void: Net.send_to(peer, &"net", &"ev_heal", [amount])

# ---------------------------------------------------------------- run state

const LIVE_KEYS: Array[String] = ["kills", "run_time", "relax_time", "kps", "peak_kps", "peak_volume", "overdrives", "buildings_built", "after", "peak_guns", "boss_hand", "boss_n", "xp"]

func full_state() -> Dictionary:
	var d := {"phase": GameState.phase, "goal": GameState.goal, "seed": GameState.run_seed, "map": GameState.map, "size": GameState.size, "splits": GameState.splits, "stats": GameState.stats, "live": _live()}
	if Game.siren: d.cut = Game.siren.cut
	if Game.horde: d.horde = [Game.horde.relaxed, Game.horde.haste, Game.horde._t]
	return d

func _live() -> Array:
	var a := []
	for k in LIVE_KEYS: a.append(GameState.get(k))
	return a

func apply_full(d: Dictionary) -> void:
	GameState.goal = d.goal; GameState.run_seed = d.seed
	_apply_stats(d.stats, d.splits)
	# Milestones that passed before we came are history, not news.
	GameState._next_ms = d.splits.size()
	_apply_live(d.live, false)
	if d.has("horde"): _apply_horde(d.horde)
	if Game.siren and d.has("cut"): Game.siren.cut = d.cut
	GameState.set_phase(d.phase)
	_refresh()

func _apply_live(a: Array, news := true) -> void:
	for k in mini(a.size(), LIVE_KEYS.size()):  # Saves from before the score have fewer.
		# Our own clock runs too. Small differences are latency, not error.
		if LIVE_KEYS[k] in ["run_time", "relax_time"] and news and absf(GameState.get(LIVE_KEYS[k]) - a[k]) < 0.25: continue
		GameState.set(LIVE_KEYS[k], a[k])
	if a.size() < LIVE_KEYS.size(): GameState.xp = Boons.from_kills(GameState.kills)  # When levels still went by kills.
	if not news: GameState._hist.clear()  # A late joiner's first total is not a burst of kills.
	while not GameState._gated and GameState._next_ms < GameState.boss_count() and GameState.kills >= GameState.boss_at(GameState._next_ms):
		GameState._next_ms += 1
		if news: GameState.kills_milestone.emit(GameState.kills)

func _apply_horde(a: Array) -> void:
	if Game.horde == null: return
	Game.horde.relaxed = a[0]; Game.horde.haste = a[1]
	# Wander and wobble are functions of this clock.
	if absf(Game.horde._t - a[2]) > 0.2: Game.horde._t = a[2]

func _apply_stats(st: Dictionary, splits: Array) -> void:
	GameState.stats.clear()
	for k: int in st: GameState.stats[k] = st[k]
	GameState.splits.clear()
	for s: Dictionary in splits: GameState.splits.append(s)

func _send_run() -> void:
	if multiplayer.get_peers().is_empty() or Game.horde == null: return
	_rpc_run.rpc(GameState.phase, _live(), [Game.horde.relaxed, Game.horde.haste, Game.horde._t])
	_stats_dirty += 1
	if _stats_dirty % 4 == 1: _rpc_stats.rpc(_named_stats(), GameState.splits, Game.horde.kills_kind, Game.horde.met)

## Names travel with the stats, so the summary still has them after someone leaves.
func _named_stats() -> Dictionary:
	for p in Net.roster:
		if Net.roster[p].in_run:
			if not GameState.stats.has(p): GameState.stats[p] = {}
			GameState.stats[p].name = Net.roster[p].name
	return GameState.stats

@rpc("authority", "call_remote", "reliable", 1)
func _rpc_run(phase: int, live: Array, horde: Array) -> void:
	if not Net.synced or Game.world == null: return
	_apply_live(live); _apply_horde(horde)
	GameState.set_phase(phase as GameState.Phase)

@rpc("authority", "call_remote", "reliable", 1)
## kinds: who killed what, for the records.
func _rpc_stats(st: Dictionary, splits: Array, kinds: PackedInt64Array, met: PackedInt64Array) -> void:
	if not Net.synced or Game.world == null: return
	_apply_stats(st, splits)
	if Game.horde and kinds.size() == Game.horde.kills_kind.size(): Game.horde.kills_kind = kinds
	if Game.horde and met.size() == 5: Game.horde.met = met

## Phase changes should not wait for the next beat. The final numbers go first: a win is filed the moment it arrives.
func _on_phase(_p: GameState.Phase) -> void:
	if Net.online and Net.is_host() and not Net.session.is_empty() and Game.horde:
		if not multiplayer.get_peers().is_empty(): _rpc_stats.rpc(_named_stats(), GameState.splits, Game.horde.kills_kind, Game.horde.met)
		_send_run()

# ---------------------------------------------------------------- revive

func on_revive(by: int, peer: int) -> void:
	var a: Node3D = Game.players.get(by); var b: Node3D = Game.players.get(peer)
	if by == peer or a == null or b == null or a.get("downed") or not b.get("downed") or b.get("dead"): return
	if a.global_position.distance_to(b.global_position) > 5.0: return
	GameState.stat(by, "revives")
	Net.broadcast(&"net", &"ev_revived", [peer, by])

func show_revived(peer: int, by: int) -> void:
	if peer == Net.my_id():
		if Game.player and Game.player.has_method("revive"): Game.player.call("revive")
		if Game.hud: Game.hud.toast("%s got you up" % Net.name_of(by), Color("8fd14f"))
	var r := Game.players.get(peer) as RemotePlayer
	if r: r.on_revived()

# ---------------------------------------------------------------- pings and emotes

func _unhandled_input(e: InputEvent) -> void:
	if e.is_echo() or Game.player == null or not GameState.active(): return
	if Game.player.ui_open or (Game.hud and Game.hud.any_open()) or EmoteWheel.up(): return
	if e is InputEventJoypadButton and e.is_action("ping"): _pad_ping(e.pressed)
	elif e.is_action_pressed("ping"): ping_from_view()
	elif e.is_action_pressed("emote") and not Game.player.build_mode and not (Game.player.aims_sale() and e.is_action("sell")): open_faces("emote")  # Somebody may have put both on one key.
	elif e.is_action_pressed("chat") and Net.player_count() > 1: get_viewport().set_input_as_handled(); open_chat()

## One pad button for both: a tap pings, a hold emotes.
var _ping_n := 0; var _ping_down := false
func _pad_ping(down: bool) -> void:
	if not down:
		if _ping_down: _ping_down = false; ping_from_view()
		return
	_ping_down = true; _ping_n += 1; var n := _ping_n
	await get_tree().create_timer(0.4).timeout
	if _ping_down and n == _ping_n: _ping_down = false; open_faces("ping")

## Ping what the player looks at. The kind comes from what is there.
func ping_from_view() -> void:
	var p := Game.player
	if p.downed: Net.send_cmd(&"net", &"cmd_ping", ["help", p.global_position]); return
	if p.camera == null: return
	var from := p.camera.global_position; var dir := -p.camera.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 260.0, 3)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	var far: float = from.distance_to(hit.position) if not hit.is_empty() else 260.0
	var pos: Vector3 = hit.position if not hit.is_empty() else from + dir * 60.0
	var kind := "look"
	var z := Game.horde.raycast(from, dir, far, 1, 0.6) if Game.horde else []
	if not z.is_empty(): kind = "boss" if z[0].id <= -2 else "danger"; pos = z[0].pos
	elif Game.build:
		var b := Game.build.nearest(pos, 4.0)
		if b: kind = "relay" if b.data.kind == "relay" else "defend"; pos = b.global_position + Vector3.UP * b.data.h
		elif not Game.build.inside_border(pos): kind = "push"
	Net.send_cmd(&"net", &"cmd_ping", [kind, pos])

func on_ping(peer: int, kind: String, pos: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if not PING_LABEL.has(kind) or not pos.is_finite() or now - int(_ping_cd.get(peer, -9999)) < 350: return
	_ping_cd[peer] = now
	Net.broadcast(&"net", &"ev_ping", [peer, kind, pos.limit_length(400.0)])

func show_ping(peer: int, kind: String, pos: Vector3) -> void:
	if Game.world == null: return
	_pings = _pings.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	var mine := _pings.filter(func(p: PingMarker) -> bool: return p.peer == peer)
	if mine.size() >= MAX_PINGS_EACH: _pings.erase(mine[0]); mine[0].queue_free()
	var m := PingMarker.new(); m.setup(peer, kind, PING_LABEL.get(kind, kind), Net.name_of(peer) if Net.online else "", RemotePlayer.color_of(Net.roster[peer].color if Net.roster.has(peer) else int(Settings.get_v("hand_color"))))
	Game.world.add_child(m); m.global_position = pos
	_pings.append(m)
	Audio.play_at(&"ping", pos)
	Net.pinged.emit(peer, kind, pos)

## The wheel of faces, up for as long as this key is held. Alone there is nobody to talk to.
func open_faces(key: String) -> void:
	if Net.player_count() > 1 and Game.hud and not Game.hud.any_open() and Game.player and not Game.player.dead and not Game.player.build_mode: EmoteWheel.open(key)
func open_write() -> void:
	if Net.player_count() > 1 and Game.hud and not Game.hud.any_open(): Game.hud._open(CrewTalk.new(), "talk")
## The line at the foot of the chat box.
func open_chat() -> void:
	if Net.player_count() > 1 and Game.hud and not Game.hud.any_open(): Game.hud._open(ChatLine.new(), "chat")
func on_emote(peer: int, n: int) -> void:
	if n >= 0 and n < EMOTES.size(): Net.broadcast(&"net", &"ev_emote", [peer, n])
func show_emote(peer: int, n: int) -> void:
	if n < 0 or n >= EMOTES.size(): return
	var r := Game.players.get(peer) as RemotePlayer
	if r: r.emote(EMOTES[n])
	elif peer == Net.my_id() and Game.hud and Net.player_count() > 1: Game.hud.toast("You: %s" % EMOTES[n])
