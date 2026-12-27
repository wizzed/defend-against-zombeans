class_name HostMove extends Node
## A run outlives its host. Every EVERY seconds the host sends a copy of the run (RunSave.gather) in small pieces to the
## next player in line, and tells everybody where that one can be reached. When the host quits it hands over a fresh
## copy; when it vanishes the last one has to do. The next in line loads it, keeps its own character and becomes the
## host. The others look for it there, by the addresses the old host saw. Who comes back is known by Net.people.
const EVERY := 20.0
const PIECE := 1024
const GAP := 3                   ## physics frames between two pieces: about 20 KB/s
const BACK := 4.0                ## seconds a player tries to get back to a host that went silent
const LIMIT := 45.0              ## seconds to find the new host
const KNOCK := 3.0               ## seconds to wait for an answer before ringing again
const PORTS := 3                 ## the new host takes the first free one of these: the old host may sit on the same PC

## Everybody: which host this is, counting from 0. Tells the new host from the old one that is still there.
var term := 0
## Everybody but the host: {peer, name, addrs, port} of the next in line.
var line := {}
## The connection is gone and we are on the way to another one. The title shows these two lines meanwhile.
var busy := false
var head := ""; var what := ""
## _rpc_welcome turns away hosts before this term.
var want := 0
## It was one of those.
var stale := false
## The host said no, so knocking again is pointless.
var refused := ""

# Host.
var heir := 0
var _t := 0.0; var _f := 0
var _out: Array[PackedByteArray] = []
var _n := 0; var _at := 0; var _size := 0
var _task := -1; var _packed := PackedByteArray()
var _homes := {}                 ## peer -> addresses of that machine in its own network
var _got := -1
var _leaving := false
## peer -> could this machine reach it? Tried as soon as somebody is next. Missing: not known (yet).
var reach := {}
var _try := {}                   ## {token, port, left, t}
# Next in line.
var _ear: PacketPeerUDP; var _ear_t := 0.0
var _in := {}                    ## the copy that is coming in: {n, parts, size}
var _copy := {}                  ## the last whole one: {size, data}
var _stop := false

func _ready() -> void:
	Net.peer_ready.connect(_on_peer_ready)
	Net.peers_changed.connect(func() -> void: if Net.online and Net.is_host(): _pick())

## A run starts or ends: what was sent before means nothing now.
func reset() -> void:
	_join(); heir = 0; line = {}; _in = {}; _copy = {}; _out.clear(); _got = -1; _homes.clear(); reach.clear(); _try = {}; _ear = null
	get_tree().auto_accept_quit = true

func _exit_tree() -> void: _join()

# ---------------------------------------------------------------- the host prepares

func _on_peer_ready(peer: int) -> void:
	if Net.is_host(): _pick(); _tell(peer)
	else: _rpc_home.rpc_id(1, homes())

## Addresses of this machine in its own network. Two friends in one house cannot meet at the address the world sees.
static func homes() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if (a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32))) and out.size() < 4: out.append(a)
	return out
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_home(addrs: PackedStringArray) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not Net.is_host() or not Net.in_run(peer): return
	_homes[peer] = Array(addrs).filter(func(a: String) -> bool: return a.is_valid_ip_address()).slice(0, 4)
	if peer == heir: _tell()

# A door that nobody can find is better known before it is needed. The next in line opens the port it would host on for a
# moment, the host throws a number at it, and it says over the line what arrived.
func _listen() -> void:
	_ear = PacketPeerUDP.new(); _ear_t = 15.0; var got := 0
	for i in PORTS: if got == 0 and _ear.bind(int(line.port) + i) == OK: got = int(line.port) + i
	if got == 0: _ear = null
	else: _rpc_ear.rpc_id(1, got)
func _hear(dt: float) -> void:
	_ear_t -= dt
	while _ear and _ear.get_available_packet_count() > 0:
		var b := _ear.get_packet()
		if b.size() == 4: _rpc_heard.rpc_id(1, b.decode_u32(0)); _ear = null
	if _ear_t <= 0.0: _ear = null
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_ear(prt: int) -> void:
	if Net.is_host() and multiplayer.get_remote_sender_id() == heir and prt > 1023 and prt < 65536: _try = {"token": randi(), "port": prt, "left": 5, "t": 0.0}
func _throw(dt: float) -> void:
	_try.t -= dt
	if _try.t > 0.0: return
	if _try.left == 0: _try = {}; reach[heir] = false; var was := heir; _pick(); if heir == was: _tell(); return
	_try.t = 1.0; _try.left -= 1; var b := PackedByteArray(); b.resize(4); b.encode_u32(0, _try.token)
	for a: String in _where(heir): var u := PacketPeerUDP.new(); if u.set_dest_address(a, _try.port) == OK: u.put_packet(b)
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_heard(token: int) -> void:
	if not Net.is_host() or multiplayer.get_remote_sender_id() != heir or token != _try.get("token", -1): return
	_try = {}; reach[heir] = true; _tell()

## Whoever is here longest takes over, but rather somebody the others can reach.
func _pick() -> void:
	var best := 0
	if not Net.session.is_empty():
		for p in Net.roster: if p != 1 and Net.roster[p].in_run and (best == 0 or _rank(p) < _rank(best)): best = p
	if best == heir: return
	heir = best; _out.clear(); _t = 1.0; _got = -1; _try = {}
	get_tree().auto_accept_quit = heir == 0
	_tell()

func _rank(p: int) -> int:
	var n := 0
	for q in Net.people: if int(q.peer) == p: n = int(q.get("turn", 0))
	return n + (0 if reach.get(p, true) else 10000)

func _where(peer: int) -> Array:
	var out := []; var e := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if e == null: return out  # Over Steam nobody has an address.
	if e.get_peer(peer): out.append(e.get_peer(peer).get_remote_address())
	for a: String in _homes.get(peer, []): if not a in out: out.append(a)
	return out

func _tell(to := 0) -> void:
	if heir == 0: return
	var l := {"peer": heir, "name": Net.name_of(heir), "addrs": _where(heir), "port": Net.port(), "reach": reach.get(heir, true)}
	for p in Net.roster: if p != 1 and Net.roster[p].in_run and (to == 0 or p == to): _rpc_line.rpc_id(p, l)
	# Should this machine crash, its player finds the run there.
	if not l.addrs.is_empty(): Records.set_last_game("%s:%d" % [l.addrs[0], l.port], l.name)
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_line(l: Dictionary) -> void:
	var new := int(l.peer) != int(line.get("peer", 0))
	if new: _in = {}; _copy = {}
	line = l
	if new and int(l.peer) == Net.my_id() and not l.addrs.is_empty(): _listen()

func _physics_process(dt: float) -> void:
	if _ear: _hear(dt)
	if not Net.online or not Net.is_host() or heir == 0: return
	if not _try.is_empty(): _throw(dt)
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task): _join(); _cut()
	_t -= dt; _f += 1
	if _t <= 0.0 and _task < 0 and _out.is_empty() and not _leaving: _t = EVERY; _make()
	if not _out.is_empty() and (_leaving or _f % GAP == 0): _send()

## The Colossus cannot be put into a copy. While it is there the last one from before stays good, and the fight starts over.
func _make() -> bool:
	if RunSave.unfit() != "" or Game.world == null: return false
	var d := RunSave.gather()
	var raw := var_to_bytes(d); _size = raw.size()
	_task = WorkerThreadPool.add_task(func() -> void: _packed = raw.compress(FileAccess.COMPRESSION_ZSTD), false, "Pack the run")
	return true
func _join() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
func _cut() -> void:
	_n += 1; _at = 0; _out.clear()
	for o in range(0, _packed.size(), PIECE): _out.append(_packed.slice(o, o + PIECE))
func _send() -> void:
	_rpc_piece.rpc_id(heir, _n, _at, _size, _out.pop_front(), _out.is_empty()); _at += 1

@rpc("authority", "call_remote", "reliable", 5)
func _rpc_piece(n: int, i: int, size: int, b: PackedByteArray, last: bool) -> void:
	if i == 0: _in = {"n": n, "parts": []}
	if _in.get("n", -1) != n or _in.parts.size() != i: _in = {}; return
	_in.parts.append(b)
	if not last: return
	var all := PackedByteArray()
	for q: PackedByteArray in _in.parts: all.append_array(q)
	_copy = {"size": size, "data": all}; _in = {}; _rpc_got.rpc_id(1, n)
	# On disk too, ready to be opened by this player, should the takeover fail or this machine go next.
	if Game.player == null: return
	var c := _copy; var me := _pack_me(); var t := term + 1
	RunSave.keep_copy(func() -> PackedByteArray:
		var d := _unpack(c)
		if d.is_empty(): return PackedByteArray()
		rekey(d, me, 10 + t); d.term = t
		return var_to_bytes(d))
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_got(n: int) -> void: if multiplayer.get_remote_sender_id() == heir: _got = n

# ---------------------------------------------------------------- the host goes

func can_hand_over() -> bool: return Net.online and Net.is_host() and heir != 0 and GameState.active() and not _leaving

## Host: one more copy, everything at once, then goodbye. The caller shows the menu.
func hand_over() -> void:
	_leaving = true; var to := Net.name_of(heir); var l := _where(heir); RunSave.save_now()
	if Game.hud: Game.hud.toast("Handing the run to %s" % to, Color("#ffc93c"))
	_join(); _out.clear()
	if _make():
		_join(); _cut(); var n := _n
		while not _out.is_empty(): _send()
		var end := Time.get_ticks_msec() + 5000
		while Net.online and heir != 0 and _got != n and Time.get_ticks_msec() < end: await get_tree().process_frame
	# First the goodbye, then the door: closing at once overtakes the message, and then they would look for us first.
	if Net.online: Net._rpc_bye.rpc("The host closed the game.", true); await get_tree().create_timer(0.4, true, false, true).timeout
	_leaving = false
	if not Net.online: return
	Net.leave()
	if not l.is_empty(): Records.set_last_game("%s:%d" % [l[0], Net.port()], to)
	Net.last_error = "%s runs the village now." % to

func _notification(n: int) -> void:
	if n == NOTIFICATION_WM_CLOSE_REQUEST and not get_tree().auto_accept_quit:
		if can_hand_over(): await hand_over()
		get_tree().quit()

# ---------------------------------------------------------------- the others look for a new one

func can_move() -> bool: return not busy and Net.synced and not Net.session.is_empty() and Game.player != null and GameState.active() and not line.is_empty()

## Client: the host is gone. bye: it said so, so there is nobody to go back to. False when there is nothing to save.
func lost(bye: bool) -> bool:
	if not can_move(): return false
	_go(bye); return true

func give_up() -> void: _stop = true

func _say(a: String, b: String) -> void: head = a; what = b

func _go(bye: bool) -> void:
	busy = true; _stop = false; refused = ""
	var next := line.duplicate(); var mine: bool = int(next.peer) == Game.player.peer; var copy := _copy; var me := _pack_me() if mine else {}
	var host := Net.name_of(1); var was := Net.joined; var t := term
	_say("Lost %s" % host, "Trying to get back in")
	Net.leave(); Net._to_menu("")
	await get_tree().process_frame; await get_tree().process_frame
	if not bye and was != "" and await _knock(was, t, BACK): _done(); return
	if mine and not _stop and refused == "":
		_say("You are taking over", "Setting up the village")
		await get_tree().process_frame; await get_tree().process_frame
		var why := _take(copy, me, t + 1, int(next.port))
		_done(why); return
	var end := Time.get_ticks_msec() + int(LIMIT * 1000.0); var doors: Array[String] = []
	for i in PORTS: for a: String in next.addrs: doors.append("%s:%d" % [a, int(next.port) + i])
	_say("%s is taking over" % next.name, "Looking for the village")
	while not doors.is_empty() and not _stop and refused == "" and Time.get_ticks_msec() < end:
		var door := await _open_door(doors)
		if door == "": continue
		if await _knock(door, t + 1, 8.0): _done(); return
		if stale: doors.erase(door)  # The old host, still sitting there.
	_done("You left the search." if _stop else refused if refused != "" else "%s is gone, and %s cannot be reached from here." % [host, next.name])

func _done(why := "") -> void:
	busy = false; want = 0; line = {} if why != "" else line
	if why == "": return
	Net.leave(); Net.last_error = why
	if Game.world: Net._to_menu("")
	else: Net.session_failed.emit(why)

## Where the game last seen at address is now: whoever took it over may have had to move to one of the next PORTS.
## Nobody answers: the address as it was, and joining says why.
func find(address: String) -> String:
	if busy or address.count(":") != 1: return address
	var doors: Array[String] = []; _stop = false
	for i in PORTS: doors.append("%s:%d" % [address.get_slice(":", 0), int(address.get_slice(":", 1)) + i])
	var door := await _open_door(doors)
	return door if door != "" else address

## Rings at all of them at once. The first that answers, or "" after KNOCK seconds.
func _open_door(doors: Array[String]) -> String:
	# One connection each: ENet rings at one door at a time.
	var by := {}; var out := ""
	for d in doors:
		var c := ENetConnection.new()
		if c.create_host(1) == OK and c.connect_to_host(d.get_slice(":", 0), int(d.get_slice(":", 1)), 0, randi_range(2, 0x7FFFFFFE)): by[c] = d
	var end := Time.get_ticks_msec() + int(KNOCK * 1000.0)
	while out == "" and not _stop and Time.get_ticks_msec() < end:
		await get_tree().process_frame
		for c: ENetConnection in by: if int(c.service()[0]) == ENetConnection.EVENT_CONNECT and out == "": out = by[c]
	for c: ENetConnection in by:
		for q in c.get_peers(): q.peer_disconnect_now()
		c.flush(); c.destroy()
	return out

## Joins and waits until we stand in the village. False: nobody there, not the host we want, or it said no.
func _knock(address: String, least: int, secs: float) -> bool:
	want = least; stale = false
	if Net.join_game(address) != OK: return false
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Net.online and Net.roster.is_empty() and not _stop and Time.get_ticks_msec() < end: await get_tree().process_frame
	if not Net.online or Net.roster.is_empty() or _stop: Net.leave(); return false
	# Inside. Loading the village takes a while.
	end = Time.get_ticks_msec() + 30000
	while Net.online and not Net.session.is_empty() and not Net.synced and Time.get_ticks_msec() < end: await get_tree().process_frame
	if Net.online and (Net.synced or Net.session.is_empty()): return true
	Net.leave()
	if Game.world: Net._to_menu(""); await get_tree().process_frame
	return false

# ---------------------------------------------------------------- the next in line takes over

## What only this machine knows about its player: body, guns, tutorial and lifetime counters.
func _pack_me() -> Dictionary:
	var own := {}
	# Not the shared ones (objectives): of those a guest only knows what is on show, and the copy has the rest.
	for n in get_tree().get_nodes_in_group(RunSave.GROUP): if n.has_method("save_state") and not n.has_method("net_state"): own["+" + String(n.name)] = n.call("save_state")
	var id := Game.player.peer  # The line is dead, so Net does not know our number any more.
	return {"id": id, "player": Game.player.save_state(), "marks": Game.gadgets.marks.get(id, {}), "own": own}.duplicate(true)

func _take(copy: Dictionary, me: Dictionary, t: int, port: int) -> String:
	const NONE := "The host is gone, and it was too early for a copy of the run."
	if copy.is_empty(): return NONE
	var d := _unpack(copy)
	if d.is_empty() or RunSave._check(d) != "": return "The copy of the run was damaged."
	var ghost := 10 + t; rekey(d, me, ghost); d.term = t
	var why := _host(d, port, false)
	if why != "": return why
	_landed(); _gather_t = Time.get_ticks_msec() + 8000
	if Game.hud: Game.hud.banner("YOU RUN THE VILLAGE", "%s is gone, the others can join you" % _name_in(ghost), UI.GOLD, "house")
	return ""
static func _unpack(copy: Dictionary) -> Dictionary:
	var d = bytes_to_var((copy.data as PackedByteArray).decompress(copy.size, FileAccess.COMPRESSION_ZSTD))
	return d if d is Dictionary and d.get("people") is Array else {}
## Opens the door and puts the run behind it.
func _host(d: Dictionary, port: int, again: bool) -> String:
	var ok := false
	for i in PORTS: if not ok: ok = Net.host_game(port + i) == OK
	if not ok: return "This PC cannot host: the network port is busy."
	Net.people.assign(d.people); Net.salt = d.salt; Net.lobby = d.lobby; term = d.term
	if not RunSave.restore(d, again): Net.leave(); return "The copy of the run was damaged."
	for p in Net.people: Game.gadgets._names[int(p.peer)] = p.name
	return ""
## The co-op slot: host again, and everybody finds their things when they come.
func reopen(d: Dictionary) -> String:
	if not d.get("people") is Array or not d.has_all(["salt", "lobby", "term"]): return RunSave.DAMAGED
	d.term += 1
	var why := _host(d, Net.port(), true)
	if why != "" and Game.world: Net._to_menu(why)
	return why
## Just taken over, and the others are still on their way. A vote among the crew waits for them.
var _gather_t := 0
func gathering() -> bool: return Time.get_ticks_msec() < _gather_t and Net.is_host() and Net.roster.size() < Net.people.filter(func(p: Dictionary) -> bool: return not p.out).size() - 1
func _name_in(peer: int) -> String:
	for p in Net.people: if int(p.peer) == peer: return p.name
	return "The host"

## The village is up to EVERY seconds older than the player, so a building may stand where they stood.
func _landed() -> void:
	var p := Game.player; var at := p.global_position
	if not Game.build._room_at(at, false) or at.y < Game.terrain.height_at(at.x, at.z) - 0.5: p.teleport(Net.run_sync.landing() + Vector3.UP * 0.2)

## Peer 1 is me from now on, and the old host becomes ghost: somebody who left and may come back.
static func rekey(d: Dictionary, me: Dictionary, ghost: int) -> void:
	var id: int = me.id
	var to := func(k: Variant) -> int: return ghost if int(k) == 1 else 1 if int(k) == id else int(k)
	var swap := func(x: Dictionary) -> Dictionary:
		var out := {}
		for k in x: out[to.call(k)] = x[k]
		return out
	var kit: Dictionary = d.own[&"gadgets"]; var seen: Dictionary = d.net.sys[&"gadgets"]
	d.net.state.stats = swap.call(d.net.state.stats)
	seen.marks = swap.call(seen.marks); seen.marks[1] = me.marks
	kit.loadouts = swap.call(kit.loadouts)
	for list: Array in [kit.zones, kit.live, seen.zones, seen.live]: for o: Dictionary in list: if o.has("peer"): o.peer = to.call(o.peer)
	for r: Array in d.net.sys[&"build"]: r[6] = to.call(r[6])
	if d.net.sys.has(&"objectives"): d.net.sys[&"objectives"].carried = swap.call(d.net.sys[&"objectives"].carried)
	if d.net.sys.has(&"boons"): d.net.sys[&"boons"].votes = swap.call(d.net.sys[&"boons"].votes)
	var hits: PackedInt32Array = d.own[&"horde"].f.last_hit
	for i in hits.size(): if hits[i] > 0: hits[i] = to.call(hits[i])
	d.own[&"horde"].f.last_hit = hits
	if d.own.has(&"hype"): for k: String in ["_busy", "_seen"]: d.own[&"hype"][k] = swap.call(d.own[&"hype"][k])
	for p: Dictionary in d.people:
		p.peer = to.call(p.peer)
		if p.peer == ghost: p.turn = Net.next_turn(d.people)
	# My own body, guns and gear are newer than the copy.
	var l: Dictionary = kit.loadouts.get_or_add(1, {"cd": {}})
	l.weapons = Array(me.player.guns.owned); l.gadgets = Array(me.player.guns.gadgets); l.gear = me.player.me.gear; l.stats = me.player.me.get("stats", [])
	d.own[&"player"] = me.player
	for k: String in me.own: d.own[k] = me.own[k]
