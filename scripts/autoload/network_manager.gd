extends Node
## Host-authoritative networking. Solo play is a host with no peers.
##
## The two verbs every system uses:
##   Net.send_cmd(&"build", &"cmd_place", [...])   anyone -> runs on the host
##   Net.broadcast(&"build", &"ev_place", [...])   host -> runs on every machine, host included
## Handlers must start with cmd_ or ev_.
##
## Session flow: host_game / join_game -> lobby (roster) -> start_session -> every machine loads
## its world -> each client says "ready" and gets one snapshot -> live. A late joiner walks the
## same path, it just starts later.
signal peers_changed
signal session_failed(reason: String)
signal session_started
## Lobby options changed (see `lobby`).
signal lobby_changed
## The run is over for this machine because of the network: "" when the host went back to the lobby.
signal session_ended(reason: String)
## A client finished loading and has the full state (host: that peer is now playing).
signal peer_ready(peer: int)
signal pinged(peer: int, kind: String, pos: Vector3)
signal chat(peer: int, text: String)

const PORT := 27515
const MAX_PLAYERS := 4
## Bump when any wire format changes. Different game versions never mix either.
const PROTOCOL := 17
const KEY_PATH := "user://install.key"
const JOIN_TIMEOUT := 10.0
const SNAPSHOT_ORDER: Array[StringName] = [&"boons", &"world", &"terrain", &"build", &"siren", &"bosses", &"loot", &"turrets", &"units", &"gadgets", &"director", &"elites", &"env", &"dawn", &"auto", &"hype", &"objectives", &"journey"]
## Systems that already had a snapshot pair under their own names.
const SNAPSHOT_ALT := {&"siren": [&"snapshot", &"ev_snapshot"], &"terrain": [&"nodes_state", &"ev_nodes_state"]}
const CMD_RATE := 240.0

## Peer that sent the command being handled. 1 is the host.
var cmd_sender := 1
## peer id -> {name, color, ready, slot, in_run}. slot is 1..4 and stays put for the session.
var roster: Dictionary[int, Dictionary] = {}
var online := false
## Host's lobby choices, mirrored to everyone. seed 0 means "roll one at start".
var lobby := {"goal": 1_000_000, "seed": 0, "map": &"canyon", "size": &"small"}
## {seed, goal, map} while a run is on, else empty.
var session := {}
## Client: the snapshot arrived, events may be applied. Always true on the host.
var synced := true
## Why the last session failed, for the menu to show. "" when it did not.
var last_error := ""
var horde_sync: HordeSync
var run_sync: RunSync
var move: HostMove
var crew: CrewLog
var lan: LanFinder
var door: NetDoor

var _join_t := -1.0
var _join_who := "the host"      ## For messages. Never an address: people stream.
var _hello_t := {}       ## peer -> seconds left to introduce itself
var _waiting := {}       ## peers that are loaded before the host is
var _sent_ready := false
var _old_world := 0
var _hosting_world := false
var _cmd_bank := {}
## Host only: everybody who was ever in this session, the host included: {id, name, want, peer, out}. id says "the same
## installation as before", want is the name they came with, peer their latest number, out means removed by the host.
## Never in the roster: only the host and the next in line see it, and even they cannot get back from an id to a key.
var people: Array[Dictionary] = []
var salt := ""
## Host only: peer -> id, for those who are connected.
var _keys: Dictionary[int, String] = {}
## Where we joined, "address:port". "" for a host, and over Steam.
var joined := ""
## Says "the same installation as before" to a host, and nothing else about us.
var install_key := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; voice = BeanVoice.new(); voice.name = "Voice"; add_child(voice)
	# Clients only ever talk to the host.
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _fail("Could not reach %s." % _join_who))
	multiplayer.server_disconnected.connect(_on_host_lost)  # A host who quits says goodbye first.
	horde_sync = HordeSync.new(); horde_sync.name = "HordeSync"; add_child(horde_sync)
	run_sync = RunSync.new(); run_sync.name = "RunSync"; add_child(run_sync)
	move = HostMove.new(); move.name = "HostMove"; add_child(move)
	crew = CrewLog.new(); crew.name = "CrewLog"; add_child(crew)
	lan = LanFinder.new(); lan.name = "LanFinder"; add_child(lan)
	GameState.phase_changed.connect(_on_phase)
	door = NetDoor.new(); door.name = "NetDoor"; add_child(door)
	_from_command_line.call_deferred()

## Skip the menus: --host=2 hosts and starts once two players are in, --join=192.168.1.5 joins.
func _from_command_line() -> void:
	if Game.flag("join"): join_game(Game.arg("join"))
	elif Game.flag("host"):
		if host_game() != OK: return
		var need := clampi(int(Game.arg("host", "2")), 1, MAX_PLAYERS)
		while online and roster.size() < need: await get_tree().process_frame
		if online: start_session(int(Game.arg("seed", "0")), int(Game.arg("goal", "0")))

func is_online() -> bool: return online
func is_host() -> bool: return not online or multiplayer.is_server()
func my_id() -> int: return multiplayer.get_unique_id() if online else 1
func player_count() -> int: return maxi(1, roster.size()) if online else 1

# ---------------------------------------------------------------- verbs

func send_cmd(system: StringName, method: StringName, args: Array = []) -> void:
	if is_host(): _run_cmd(system, method, args, 1)
	elif synced: _rpc_cmd.rpc_id(1, system, method, args)

func broadcast(system: StringName, method: StringName, args: Array = []) -> void:
	if not is_host(): return
	_run_ev(system, method, args)
	broadcast_others(system, method, args)

func broadcast_others(system: StringName, method: StringName, args: Array = []) -> void:
	if online and is_host() and not multiplayer.get_peers().is_empty(): _rpc_ev.rpc(system, method, args)

func send_to(peer: int, system: StringName, method: StringName, args: Array = []) -> void:
	if peer == my_id(): _run_ev(system, method, args)
	elif is_host() and roster.has(peer): _rpc_ev.rpc_id(peer, system, method, args)

@rpc("any_peer", "call_remote", "reliable", 1)
func _rpc_cmd(system: StringName, method: StringName, args: Array) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not is_host() or not roster.has(peer) or not roster[peer].in_run: return
	# A flood guard, far above anything a real player produces.
	var now := Time.get_ticks_msec() * 0.001
	var bank: Array = _cmd_bank.get_or_add(peer, [CMD_RATE, now])
	bank[0] = minf(CMD_RATE, bank[0] + (now - bank[1]) * CMD_RATE); bank[1] = now
	if bank[0] < 1.0: return
	bank[0] -= 1.0
	_run_cmd(system, method, args, peer)

@rpc("authority", "call_remote", "reliable", 1)
func _rpc_ev(system: StringName, method: StringName, args: Array) -> void:
	# Everything before the snapshot is already part of it.
	if synced: _run_ev(system, method, args)

func _run_cmd(system: StringName, method: StringName, args: Array, peer: int) -> void:
	var o := Game.sys(system)
	if o == null or not String(method).begins_with("cmd_") or not o.has_method(method): return
	var before := cmd_sender
	cmd_sender = peer
	var was := crew.before(system, method, args, peer) if online and roster.size() > 1 else {}
	if not was.has("no"): o.callv(method, args)
	if was.has("usd"): crew.after(was, args[0] if not args.is_empty() else null, peer)
	cmd_sender = before

func _run_ev(system: StringName, method: StringName, args: Array) -> void:
	var o := Game.sys(system)
	if o == null or not String(method).begins_with("ev_") or not o.has_method(method): return
	o.callv(method, args)

# ---------------------------------------------------------------- hosting and joining

static func version() -> String: return str(ProjectSettings.get_setting("application/config/version", "0"))

## Different balance files would drift apart silently, so they count as a different version.
static func data_hash() -> int:
	var h := 0
	for f: String in ["weapons", "buildings", "zombies", "gadgets", "gear", "siren", "twists", "talents", "boons", "elites"]: h = (h * 31 + FileAccess.get_file_as_string("res://data/%s.json" % f).replace("\r", "").hash()) & 0x7FFFFFFF
	return h

## The one we host on, or would.
var _port := 0
func port() -> int: return _port if online and _port > 0 and multiplayer.is_server() else int(Game.arg("port", str(PORT)))

func host_game(at := 0) -> Error:
	leave()
	if at == 0: at = port()
	var p := ENetMultiplayerPeer.new()
	# One seat more than we need, so a fifth player hears "full" instead of silence.
	var e := p.create_server(at, MAX_PLAYERS)
	if e != OK:
		_fail("Port %d is busy. Is another game running?" % at)
		return e
	_port = at
	var out := host_with(p); door.begin(at); return out

## Host on any ready MultiplayerPeer (Steam uses this).
func host_with(p: MultiplayerPeer) -> Error:
	multiplayer.multiplayer_peer = p
	online = true; synced = true; last_error = ""
	roster = {1: _me(1)}; joined = ""
	salt = Crypto.new().generate_random_bytes(16).hex_encode(); move.term = 0
	people = [{"id": _id_of(_my_key()), "name": roster[1].name, "want": roster[1].name, "peer": 1, "out": false}]
	peers_changed.emit()
	return OK

## address is an IP or name, with an optional ":port".
func join_game(address: String) -> Error:
	leave()
	address = address.strip_edges()
	var host := address; var prt := port()
	if address.count(":") == 1:
		host = address.get_slice(":", 0); prt = int(address.get_slice(":", 1))
	if host == "": host = "127.0.0.1"
	var p := ENetMultiplayerPeer.new()
	var e := p.create_client(host, prt)
	if e != OK:
		_fail("That is not a valid address.")
		return e
	var out := join_with(p); joined = "%s:%d" % [host, prt]
	return out

func join_with(p: MultiplayerPeer, label := "the host") -> Error:
	_join_who = label; joined = ""
	multiplayer.multiplayer_peer = p
	online = true; synced = false; last_error = ""
	_join_t = JOIN_TIMEOUT
	return OK

## Leave quietly. The caller shows the menu.
func leave() -> void:
	var live := multiplayer.multiplayer_peer != null and multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED
	if online and live:
		if multiplayer.is_server(): _rpc_bye.rpc("The host closed the game.", true)
		if multiplayer.multiplayer_peer is ENetMultiplayerPeer: _flush_enet()
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false; synced = true; session = {}; _hosting_world = false; _sent_ready = false
	_join_t = -1.0; _hello_t.clear(); _waiting.clear(); _cmd_bank.clear(); _chat_bank.clear(); _keys.clear(); people.clear()
	if not move.busy: chats.clear(); chat_n += 1  # A new host is still the same evening.
	horde_sync.stop(); run_sync.stop(); move.reset(); door.end()
	var had := not roster.is_empty()
	roster.clear()
	if had: peers_changed.emit()

func _flush_enet() -> void:
	var c := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).host
	if c: c.flush()

## The network ended this session. Tells the menu why and takes the player there.
func _fail(reason: String) -> void:
	var in_run := not session.is_empty()
	leave()
	last_error = reason
	if move.busy:
		# On the way to another host. The one who looks for it decides what comes next.
		if Game.world: _to_menu("")
		return
	session_failed.emit(reason)
	if in_run: _to_menu(reason)

func _on_host_lost() -> void:
	if not move.lost(false): _fail("Lost the connection to the host.")

## The line is still open but nobody speaks.
func host_silent() -> void: if not is_host(): _on_host_lost()

func _to_menu(reason: String) -> void:
	session_ended.emit(reason)
	var m := get_tree().current_scene
	# Deferred: we may be inside a packet handler that still uses the world.
	if m and m.has_method("show_menu") and session_ended.get_connections().is_empty(): m.show_menu.call_deferred()

func _me(slot: int) -> Dictionary:
	return {"name": clean_name(str(Settings.get_v("player_name"))), "color": int(Settings.get_v("hand_color")), "bean": Beans.chosen(), "ready": false, "slot": slot, "in_run": false}

static func clean_name(n: String) -> String:
	n = n.strip_edges().strip_escapes().left(20)
	return n if n != "" else "Bean"

func name_of(peer: int) -> String:
	return roster[peer].name if roster.has(peer) else clean_name(str(Settings.get_v("player_name")))
func slot_of(peer: int) -> int: return roster[peer].slot if roster.has(peer) else 1
func peer_in_slot(slot: int) -> int:
	for p in roster:
		if roster[p].slot == slot: return p
	return 0
func in_run(peer: int) -> bool: return roster.has(peer) and roster[peer].in_run

func _process(dt: float) -> void:
	if not online: return
	if _join_t > 0.0:
		_join_t -= dt
		if _join_t <= 0.0: _fail("No answer. Check the address, and that UDP port %d is open on the host." % port()); return
	for p: int in _hello_t.keys():
		_hello_t[p] -= dt
		if _hello_t[p] <= 0.0: _hello_t.erase(p); _drop(p)
	if session.is_empty(): return
	# Loading may take many frames, so look for a finished new world instead of assuming one.
	var loaded := Game.world != null and Game.world.get_instance_id() != _old_world and Game.world.is_node_ready() and Game.horde != null and GameState.phase != GameState.Phase.MENU
	if not loaded: return
	if is_host():
		if not _hosting_world:
			_hosting_world = true
			roster[1].in_run = true
			if Talents.grown(): GameState.stat(1, "grown")
			horde_sync.begin(false); _push_roster()
		for p: int in _waiting.keys(): _waiting.erase(p); _send_snapshot(p)
	elif not _sent_ready:
		_sent_ready = true
		horde_sync.begin(true)
		_rpc_ready.rpc_id(1, Talents.grown(), Talents.bring())

func _on_peer_connected(peer: int) -> void:
	_be_patient(peer)
	if is_host(): _hello_t[peer] = 8.0

func _my_key() -> String:
	if install_key == "" and FileAccess.file_exists(KEY_PATH): install_key = FileAccess.get_file_as_string(KEY_PATH).strip_edges()
	if install_key.length() != 32:
		install_key = Crypto.new().generate_random_bytes(16).hex_encode()
		var f := FileAccess.open(KEY_PATH, FileAccess.WRITE)
		if f: f.store_string(install_key)
	return install_key

## Back after a crash, before the old connection has timed out: the old one makes room, or the name and the kit would be taken.
## Two copies on one machine share a key. Both are players as long as both keep talking.
func _clear_seat(id: String) -> void:
	for old: int in _keys.keys():
		if _keys.get(old, "") != id or not in_run(old): continue
		var t0 := Time.get_ticks_msec()
		# If we were the ones who stood still, their packets are waiting right behind this one: give them a moment.
		while in_run(old) and run_sync.heard_at(old) <= t0 and (Time.get_ticks_msec() - run_sync.heard_at(old) < 2000 or Time.get_ticks_msec() - t0 < 300): await get_tree().process_frame
		if in_run(old) and run_sync.heard_at(old) <= t0: (multiplayer as SceneMultiplayer).disconnect_peer(old); _on_peer_disconnected(old)

## World loading can block a machine for seconds. That is not a lost connection. Once a player is in the run,
## silence is: nobody wants to defend a body that stands there for half a minute.
func _be_patient(peer: int, loading := true) -> void:
	var e := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if e == null or e.get_peer(peer) == null: return
	e.get_peer(peer).set_timeout(0, 15000 if loading else 8000, 25000 if loading else 12000)
	# ENet holds back quick packets (bodies, zombies) when answers come late, and takes a slow frame for a full line: after
	# loading it dropped most of them for seconds. HordeSync keeps to a budget anyway, so: back off gently, recover at once.
	e.get_peer(peer).throttle_configure(1000, 16, 1)

func _on_connected() -> void:
	_be_patient(1)
	var me := _me(0)
	_rpc_hello.rpc_id(1, PROTOCOL, version(), data_hash(), me.name, me.color, _my_key())

@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_hello(protocol: int, ver: String, data: int, player: String, color: int, key: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not is_host() or roster.has(peer) or _keys.has(peer): return
	_hello_t.erase(peer)
	if ver != version() or protocol != PROTOCOL:
		kick(peer, "Different versions: the host has %s, you have %s." % [version(), ver.left(16)]); return
	if data != data_hash():
		kick(peer, "Your game data differs from the host's. Reinstall or remove mods."); return
	if finished(): _refuse(peer); return
	var id := _id_of(key)
	await _clear_seat(id)
	if not online or not is_host() or not peer in multiplayer.get_peers() or _keys.has(peer): return  # Things change while we wait.
	if finished(): _refuse(peer); return
	_keys[peer] = id
	var one := _person(id, clean_name(player))
	# Throwing the key away does not help: no new faces from that address either, until the host lets them in.
	if one.get("out", false) or (one.is_empty() and people.any(func(q: Dictionary) -> bool: return q.out and q.get("addr", "") != "" and q.get("addr", "") == _addr_of(peer))):
		kick(peer, "The host removed you from this game. Ask them to let you back in."); return
	if roster.size() >= MAX_PLAYERS:
		kick(peer, "That game is full."); return
	var slot := 1
	while peer_in_slot(slot) != 0: slot += 1
	if peer_in_slot(int(one.get("slot", slot))) == 0: slot = int(one.get("slot", slot))  # Their old seat, when nobody sits there.
	if one.is_empty(): one = {"id": id, "name": _free_name(clean_name(player)), "want": clean_name(player), "peer": peer, "out": false, "turn": next_turn(people)}; people.append(one)
	else: _is_back(one, peer)
	one.slot = slot
	roster[peer] = {"name": one.name, "color": color, "ready": false, "slot": slot, "in_run": false}
	_rpc_welcome.rpc_id(peer, roster, lobby, session)
	_push_roster()

## Won or lost: this game is over. Whoever is still there looks at the card at the end, nobody comes in any more. The door opens again
## with the lobby or the next game.
func finished() -> bool: return not session.is_empty() and GameState.phase in [GameState.Phase.VICTORY, GameState.Phase.DEFEAT]
const OVER := "That game is over. You can join again when the host starts a new one."
func _refuse(peer: int) -> void: _rpc_over.rpc_id(peer, GameState.run_seed); _drop.call_deferred(peer)
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_over(which: int) -> void:
	# No button leads back to it, and a copy of it from when we were next in line is no second chance either.
	Records.forget_last_game(); var kept := RunSave.slot(RunSave.COOP)
	if not kept.is_empty() and kept.why == "" and int(kept.data.net.state.seed) == which: RunSave.erase(RunSave.COOP)
	if move.busy: move.refused = OVER
	_fail(OVER)
func _on_phase(_p: GameState.Phase) -> void: if online and finished(): Records.forget_last_game()
func _note_host() -> void: if joined != "" and roster.has(1): Records.set_last_game(joined, roster[1].name)

func _id_of(key: String) -> String: return (salt + key).sha256_text() if key.length() == 32 else ""
## Who comes there? Somebody who was here before and is gone now, by installation; {} for a new face.
## Several copies on one PC share an id, so the name they asked for decides between them.
func _person(id: String, asked: String) -> Dictionary:
	var out := {}
	for q in people:
		if id == "" or q.id != id or roster.has(int(q.peer)): continue
		if q.want == asked: return q
		if out.is_empty() or out.out: out = q
	return out
## Nobody gets the name of somebody who left: guns and gear go by it (see GadgetSystem).
func _free_name(n: String, but := 0) -> String:
	var base := n; var k := 2
	while people.any(func(q: Dictionary) -> bool: return q.name == n and int(q.peer) != but): n = "%s %d" % [base, k]; k += 1
	return n
## Their numbers go on where they stopped.
func _is_back(one: Dictionary, peer: int) -> void:
	var old := int(one.peer); one.peer = peer
	if session.is_empty(): return
	if GameState.stats.has(old): GameState.stats[peer] = GameState.stats[old]; GameState.stats.erase(old)
	if Game.build:
		for b: Building in Game.build.buildings.values(): if b.owner_peer == old: b.owner_peer = peer
	if Game.hype and Game.hype._seen.has(old): Game.hype._seen[peer] = Game.hype._seen[old]; Game.hype._seen.erase(old)
	if Game.objectives and Game.objectives.carried.has(old): Game.objectives.carried[peer] = Game.objectives.carried[old]; Game.objectives.carried.erase(old)
	if Game.boons and Game.boons.votes.has(old): Game.boons.votes[peer] = Game.boons.votes[old]; Game.boons.votes.erase(old)
## Host: somebody of this session who is away, or on their way back.
func may_return(peer: int) -> bool: return people.any(func(p: Dictionary) -> bool: return int(p.peer) == peer and not p.out)

@rpc("authority", "call_remote", "reliable", 0)
func _rpc_welcome(r: Dictionary, l: Dictionary, s: Dictionary) -> void:
	_join_t = -1.0
	if move.busy and not s.is_empty() and int(s.get("term", 0)) < move.want: move.stale = true; leave(); return
	if joined != "" and r.has(1): Records.set_last_game(joined, r[1].name)
	_set_roster(r); lobby = l; lobby_changed.emit(); tell_bean()
	if not s.is_empty(): _begin(s)

func kick(peer: int, reason := "The host removed you.") -> void:
	if not is_host() or peer == 1: return
	_rpc_bye.rpc_id(peer, reason)
	_drop.call_deferred(peer)

## The host's button. Whoever is removed stays out of this session until let_in().
func remove_player(peer: int) -> void:
	if not is_host() or peer == 1 or not roster.has(peer): return
	for q in people: if int(q.peer) == peer: q.out = true; q.addr = _addr_of(peer)
	kick(peer, "The host removed you from the game.")
## Who comes after whom when a host goes: whoever was here first, also after a lost line. A host who left goes to the back.
static func next_turn(all: Array) -> int:
	var n := 0
	for q: Dictionary in all: n = maxi(n, int(q.get("turn", 0)) + 1)
	return n
func _addr_of(peer: int) -> String:
	var e := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	return e.get_peer(peer).get_remote_address() if e and e.get_peer(peer) else ""
func removed() -> Array[Dictionary]: return people.filter(func(q: Dictionary) -> bool: return q.out)
func let_in(one: Dictionary) -> void: one.out = false; peers_changed.emit()

func _drop(peer: int) -> void:
	# "Later" lets the farewell message out first. Not every transport has it.
	var e := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if e and e.get_peer(peer): e.get_peer(peer).peer_disconnect_later()
	elif online and peer in multiplayer.get_peers(): multiplayer.multiplayer_peer.disconnect_peer(peer)

@rpc("authority", "call_remote", "reliable", 0)
func _rpc_bye(reason: String, over := false) -> void:
	if over and move.lost(true): return
	if move.busy: move.refused = reason
	_fail(reason)

func _on_peer_disconnected(peer: int) -> void:
	_hello_t.erase(peer); _waiting.erase(peer); _cmd_bank.erase(peer); _keys.erase(peer)
	if not is_host() or not roster.has(peer): return
	var gone: String = roster[peer].name if roster[peer].in_run else ""
	roster.erase(peer)
	horde_sync.forget(peer); run_sync.forget(peer)
	_push_roster()
	if gone != "": broadcast(&"net", &"ev_chat", [0, ("%s was removed" if people.any(func(q: Dictionary) -> bool: return q.out and int(q.peer) == peer) else "%s left") % gone])

func _push_roster() -> void:
	if not multiplayer.get_peers().is_empty(): _rpc_roster.rpc(roster)
	peers_changed.emit()

@rpc("authority", "call_remote", "reliable", 0)
func _rpc_roster(r: Dictionary) -> void: _set_roster(r)

func _set_roster(r: Dictionary) -> void:
	roster.clear()
	for k: int in r: roster[k] = r[k]
	peers_changed.emit()

# ---------------------------------------------------------------- lobby

func set_ready(on: bool) -> void:
	if not online: return
	if is_host(): _apply_ready(1, on)
	else: _rpc_set_ready.rpc_id(1, on)
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_set_ready(on: bool) -> void: _apply_ready(multiplayer.get_remote_sender_id(), on)
func _apply_ready(peer: int, on: bool) -> void:
	if is_host() and roster.has(peer): roster[peer].ready = on; _push_roster()
## Everyone except the host has pressed Ready.
func all_ready() -> bool:
	for p in roster:
		if p != 1 and not roster[p].ready: return false
	return true

## Which bean this player is. Settled once their run has begun.
func tell_bean() -> void:
	if not online: return
	if is_host(): _apply_bean(1, Beans.chosen())
	else: _rpc_bean.rpc_id(1, Beans.chosen())
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_bean(id: String) -> void: _apply_bean(multiplayer.get_remote_sender_id(), id)
func _apply_bean(peer: int, id: String) -> void:
	if not is_host() or not roster.has(peer) or roster[peer].in_run: return
	roster[peer].bean = Beans.known(id); _push_roster()
	if Game.boons: Game.boons._sum()
## Name or color changed in Settings while in a lobby.
func update_me() -> void:
	if not online: return
	var me := _me(0)
	if is_host(): _apply_me(1, me.name, me.color)
	else: _rpc_me.rpc_id(1, me.name, me.color)
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_me(n: String, color: int) -> void: _apply_me(multiplayer.get_remote_sender_id(), n, color)
func _apply_me(peer: int, n: String, color: int) -> void:
	if not is_host() or not roster.has(peer): return
	n = _free_name(clean_name(n), peer); roster[peer].name = n; roster[peer].color = color
	for q in people: if int(q.peer) == peer: q.name = n; q.want = n
	_push_roster()

## map, size: empty keeps the one chosen before.
func set_lobby(goal: int, run_seed := 0, map := &"", size := &"") -> void:
	if not is_host(): return
	lobby = {"goal": goal, "seed": run_seed, "map": map if map != &"" else StringName(lobby.get("map", &"canyon")), "size": size if size != &"" else StringName(lobby.get("size", &"small")), "dial": lobby.get("dial", "all")}
	if online and not multiplayer.get_peers().is_empty(): _rpc_lobby.rpc(lobby)
	lobby_changed.emit()
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_lobby(l: Dictionary) -> void: lobby = l; lobby_changed.emit()
## Who may turn the Siren: "all" or "host". Cutting it stays open to everybody. Also during a run.
func set_dial(who: String) -> void: lobby.dial = who; set_lobby(int(lobby.goal), int(lobby.seed))

## Host: start (or restart) the run on every machine. Also fine offline.
## kept: the talents and the name of a run that goes on from a save, see Talents.begin().
func start_session(run_seed := 0, goal := 0, map := &"", kept := {}, size := &"") -> void:
	if not is_host(): return
	if not Game.automated() and not (MainMenu.GOALS.any(func(g: Array) -> bool: return g[0] == goal) and MainMenu.open(goal)): goal = GameState.GOAL
	var s := {"seed": run_seed if run_seed != 0 else -randi_range(1, 0x7FFFFFFE), "goal": goal if goal > 0 else GameState.GOAL, "map": map if map != &"" else GameState.map, "size": size if size != &"" else GameState.size, "term": move.term}
	if RunSave.loading and RunSave.plain: s.plain = true
	s.talents = kept if not kept.is_empty() else Talents.pack()
	for p in roster: roster[p].in_run = false; roster[p].ready = false
	_waiting.clear()
	if online and not multiplayer.get_peers().is_empty(): _rpc_roster.rpc(roster); _rpc_start.rpc(s); if multiplayer.multiplayer_peer is ENetMultiplayerPeer: _flush_enet()  # Building the world blocks us.
	_begin(s)

@rpc("authority", "call_remote", "reliable", 0)
func _rpc_start(s: Dictionary) -> void: _begin(s)

func _begin(s: Dictionary) -> void:
	session = s; Talents.begin(s.get("talents", {})); Beans.begin(s); _note_host()
	_old_world = Game.world.get_instance_id() if Game.world else 0
	_hosting_world = false; _sent_ready = false
	synced = is_host()
	if online: for p in multiplayer.get_peers(): _be_patient(p)
	horde_sync.stop(); run_sync.stop(); move.reset(); move.term = int(s.get("term", 0))
	GameState.goal = s.goal; GameState.map = StringName(s.get("map", &"canyon")); GameState.size = StringName(s.get("size", &"small")); GameState.plain = bool(s.get("plain", false))
	session_started.emit()
	# With nobody wired up, drive the main scene directly.
	var m := get_tree().current_scene
	if session_started.get_connections().is_empty() and m and m.has_method("start_run"): m.start_run(s.seed)

## Host: everyone back to the lobby after a run.
func end_session() -> void:
	if not is_host() or session.is_empty(): return
	if online and not multiplayer.get_peers().is_empty(): _rpc_end.rpc()
	_end_run()
	for p in roster: roster[p].in_run = false; roster[p].ready = false
	if online: _push_roster()
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_end() -> void: _end_run(); _note_host()
func _end_run() -> void:
	session = {}; synced = is_host()
	horde_sync.stop(); run_sync.stop(); move.reset()
	_to_menu("")

# ---------------------------------------------------------------- snapshot

@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_ready(grown := false, vet := {}) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not is_host() or not roster.has(peer) or session.is_empty(): return
	if grown: GameState.stat(peer, "grown")
	Talents.meet(peer, vet)
	if Game.boons: Game.boons._sum()
	if Talents.allowed() and Talents.lend(vet):
		# Whoever joins later begins with it, the others hear of it, and this friend finds it in the snapshot.
		session.talents.team = Talents.team.duplicate()
		if Game.boons: broadcast(&"boons", &"ev_veteran", [Talents.veterans(Talents.team)])
	if _hosting_world: _send_snapshot(peer)
	else: _waiting[peer] = true

## The run as plain values: what a late joiner gets, and the core of a save (see run_save.gd).
func snapshot() -> Dictionary:
	var systems := {}
	for k in SNAPSHOT_ORDER:
		var o := _snap_system(k)
		if o == null: continue
		if o.has_method("net_state"): systems[k] = o.net_state()
		elif SNAPSHOT_ALT.has(k) and o.has_method(SNAPSHOT_ALT[k][0]): systems[k] = o.call(SNAPSHOT_ALT[k][0])
	return {"state": run_sync.full_state(), "bank": Economy.bank, "total": Economy.total_earned, "sys": systems}

func _send_snapshot(peer: int) -> void:
	var raw := var_to_bytes(snapshot())
	# Same channel as events, so "before" and "after" mean the same thing on both sides.
	_rpc_snapshot.rpc_id(peer, raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD))
	horde_sync.add_peer(peer)
	roster[peer].in_run = true
	_be_patient(peer, false)
	_push_roster()
	run_sync.welcome(peer)
	peer_ready.emit(peer)

func _snap_system(k: StringName) -> Object:
	return Game.terrain if k == &"terrain" else Game.env if k == &"env" else Game.sys(k)

@rpc("authority", "call_remote", "reliable", 1)
func _rpc_snapshot(size: int, packed: PackedByteArray) -> void:
	if Game.world == null or size <= 0 or size > 64_000_000: return
	var data = bytes_to_var(packed.decompress(size, FileAccess.COMPRESSION_ZSTD))
	if not data is Dictionary: _fail("The host sent a broken save state."); return
	apply_snapshot(data)
	# Only now the buildings stand. Somebody may have put one where newcomers appear.
	if Game.player: Game.player.teleport(run_sync.landing() + Vector3.UP * 0.2)
	synced = true
	_be_patient(1, false)
	if Game.player: run_sync.arrive()
	peer_ready.emit(my_id())

func apply_snapshot(data: Dictionary) -> void:
	for k in SNAPSHOT_ORDER:
		var o := _snap_system(k)
		if o == null or not data.sys.has(k): continue
		LoadingScreen.beat("saved run")
		if o.has_method("net_apply"): o.net_apply(data.sys[k])
		elif SNAPSHOT_ALT.has(k) and o.has_method(SNAPSHOT_ALT[k][1]): o.call(SNAPSHOT_ALT[k][1], data.sys[k])
	# After the systems: their setters may touch the phase or the bank.
	Economy.ev_sync(data.bank, data.total)
	run_sync.apply_full(data.state)
	if Game.horde: Game.horde.nav.poll(true)

# ---------------------------------------------------------------- handlers on &"net"
# Thin doors: the work is in run_sync.gd.

func cmd_ping(kind: String, pos: Vector3) -> void: run_sync.on_ping(cmd_sender, kind, pos)
func ev_ping(peer: int, kind: String, pos: Vector3) -> void: run_sync.show_ping(peer, kind, pos)
func cmd_emote(n: int) -> void: run_sync.on_emote(cmd_sender, n)
func ev_emote(peer: int, n: int) -> void: run_sync.show_emote(peer, n)
func cmd_revive(peer: int) -> void: run_sync.on_revive(cmd_sender, peer)
func ev_revived(peer: int, by: int) -> void: run_sync.show_revived(peer, by)
## Something the others should know that this player did.
func ev_note(peer: int, text: String) -> void:
	if peer != my_id() and Game.hud: Game.hud.toast(text, RemotePlayer.color_of(roster[peer].color) if roster.has(peer) else Color.WHITE)
func ev_hurt(amount: float, full := false) -> void:
	if Game.player: Game.player.take_damage(amount, &"hit" if full else &"crowd")
func ev_heal(amount: float) -> void:
	if Game.player: Game.player.heal(amount)
func ev_teleport(pos: Vector3) -> void:
	if Game.player: Game.player.teleport(pos)
## News about the crew, from nobody in particular (peer 0).
func ev_chat(peer: int, text: String) -> void: _hear(peer, text)

# ---------------------------------------------------------------- chat
# Its own small road past the commands, because it also has to work in the lobby and while somebody is still loading.

const CHAT_LEN := 140
const CHAT_KEEP := 200
## Everything said since we joined: {time, name, color, text}. name is "" for news. chat_n counts on when old lines go.
var chats: Array[Dictionary] = []
var chat_n := 0
var _chat_bank := {}
var voice: BeanVoice   # says it out loud
func say(text: String) -> void:
	text = _clean_line(text)
	if text == "" or not online: return
	if is_host(): _pass_on(1, text)
	elif not roster.is_empty(): _rpc_say.rpc_id(1, text)
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_say(text: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not is_host() or not roster.has(peer): return
	# Six lines at once, then one a second.
	var now := Time.get_ticks_msec() * 0.001; var bank: Array = _chat_bank.get_or_add(peer, [6.0, now])
	bank[0] = minf(6.0, bank[0] + now - bank[1]); bank[1] = now
	if bank[0] < 1.0: return
	bank[0] -= 1.0; text = _clean_line(text)
	if text != "": _pass_on(peer, text)
func _pass_on(peer: int, text: String) -> void:
	for p: int in roster: if p != 1 and p in multiplayer.get_peers(): _rpc_heard.rpc_id(p, peer, text)
	_hear(peer, text)
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_heard(peer: int, text: String) -> void: _hear(peer, _clean_line(text))
func _hear(peer: int, text: String) -> void:
	var who: Dictionary = roster.get(peer, {}); var cols := PlayerController.HAND_COLORS
	chats.append({"time": Time.get_time_string_from_system().left(5), "name": "" if peer == 0 else str(who.get("name", "Bean")), "color": cols[posmod(int(who.get("color", 0)), cols.size())], "text": text}); chat_n += 1
	if chats.size() > CHAT_KEEP: chats.pop_front()
	chat.emit(peer, text)
static func _clean_line(t: String) -> String:
	var out := ""
	for c in t.left(CHAT_LEN * 2): out += c if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127 else " "
	return out.strip_edges().left(CHAT_LEN)
