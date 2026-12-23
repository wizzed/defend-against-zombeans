class_name HordeSync extends Node
## Keeps every machine's horde equal to the host's.
##
## Reliable, in order (channel 2): births, deaths, the join snapshot and repairs, batched 15 times
## a second. Unreliable (channel 3): positions, 5 bytes each, nearest zombies first, inside a fixed
## byte budget per client. The client simulates in between (see "networking" in horde_manager.gd).
## Every 4.3 s each slot has been covered by a digest; a mismatch makes the host resend that range.
const EVERY := 4                 ## physics frames per network tick: 15 Hz
const HZ := 60.0 / EVERY
const PER := 5                   ## bytes per zombie per update
const PACKET := 1180             ## stay under one MTU: a lost fragment would lose the whole batch
const BUDGET := 100_000.0        ## motion bytes per second and client
const RANGE := 1000              ## slots per digest
enum Kind { BATCH, SNAPSHOT, DIGEST, REPAIR }

class Client:
	var last := PackedInt32Array()
	var stretch := 1.0           ## > 1 when the budget is short: everything updates less often
	var near_every := 1
	var cursor := 0
	var task := -1
	var out: Array[PackedByteArray] = []

## Client side: repairs asked for and applied. The test and the debug overlay read these.
var repairs := 0
var snaps := 0
var motion_bytes := 0
var event_bytes := 0
var motion_updates := 0
var _clients := {}
var _f := 0
var _now := 0
var _seq := 0
var _digest_at := 0
var _is_client := false
var _live := false               ## client: the snapshot arrived
var _born := PackedInt32Array()  ## client: batch in which each slot was filled
var _asked := {}

func begin(client: bool) -> void:
	_is_client = client; _live = false; _seq = 0; _asked.clear()
	_born.resize(HordeManager.MAX); _born.fill(0)
	if Game.horde: Game.horde.net_begin(client)

func stop() -> void:
	for p: int in _clients.keys(): forget(p)
	_live = false; _is_client = false
	if Game.horde: Game.horde.net_host = false; Game.horde.net_client = false

func forget(peer: int) -> void:
	var c: Client = _clients.get(peer)
	if c == null: return
	if c.task >= 0: WorkerThreadPool.wait_for_task_completion(c.task)
	_clients.erase(peer)

func _exit_tree() -> void: stop()

# ---------------------------------------------------------------- host

func add_peer(peer: int) -> void:
	# Whatever is pending belongs to the past for the newcomer and to the future for the others.
	_flush()
	var h := Game.horde
	var ids := PackedInt32Array()
	for l in h.lists:
		for i in l:
			if h.live[i] == 1: ids.append(i)
	var b := _births(Kind.SNAPSHOT, ids, 0)
	b.append_array(PackedByteArray([0, 0]))
	_rpc_events.rpc_id(peer, b)
	forget(peer)
	var c := Client.new(); c.last.resize(HordeManager.MAX)
	_clients[peer] = c

func _physics_process(_dt: float) -> void:
	if not Net.online or not Net.is_host() or Game.horde == null or not Game.horde.net_host: return
	for p: int in _clients: _collect(p)
	_f += 1
	if _f % EVERY != 0: return
	_now += 1
	_flush()
	if _clients.is_empty(): return
	if _now % 8 == 0: _send_digest()
	_start_motion()

func _births(kind: Kind, ids: PackedInt32Array, extra: int) -> PackedByteArray:
	var h := Game.horde; var b := PackedByteArray(); b.resize(9 + ids.size() * 8)
	b[0] = kind; b.encode_u32(1, _seq); b.encode_u16(5, extra); b.encode_u16(7, ids.size())
	var o := 9
	for i in ids: h.net_encode_birth(b, o, i); o += 8
	return b

func _flush() -> void:
	var h := Game.horde
	if h.net_births.is_empty() and h.net_deaths.is_empty() and not h.net_cleared: return
	_seq += 1
	if not _clients.is_empty():
		var b := _births(Kind.BATCH, h.net_births, 1 if h.net_cleared else 0)
		var n := h.net_deaths.size(); var o := b.size()
		b.resize(o + 2 + n * 2); b.encode_u16(o, n); o += 2
		for i in h.net_deaths:
			b.encode_u16(o, i | (Net.slot_of(h.last_hit[i]) if h.last_hit[i] > 0 else 0) << 13); o += 2
		for p: int in _clients: _rpc_events.rpc_id(p, b)
		event_bytes += b.size()
	h.net_births.clear(); h.net_deaths.clear(); h.net_cleared = false

func _send_digest() -> void:
	var b := PackedByteArray(); b.resize(7); b[0] = Kind.DIGEST
	b.encode_u16(1, _digest_at); b.encode_u32(3, Game.horde.net_digest(_digest_at * RANGE, (_digest_at + 1) * RANGE))
	for p: int in _clients: _rpc_events.rpc_id(p, b)
	_digest_at = (_digest_at + 1) % (HordeManager.MAX / RANGE)

@rpc("any_peer", "call_remote", "reliable", 2)
func _rpc_repair(part: int) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not _clients.has(peer) or Game.horde == null or part < 0 or part >= HordeManager.MAX / RANGE: return
	_flush()
	var ids := PackedInt32Array()
	for i in range(part * RANGE, (part + 1) * RANGE):
		if Game.horde.live[i] == 1: ids.append(i)
	_rpc_events.rpc_id(peer, _births(Kind.REPAIR, ids, part))

func _start_motion() -> void:
	var h := Game.horde
	if h.alive_count == 0: return
	# Private copies: writing to a shared packed array would race with the simulation threads.
	var x := h.px.duplicate(); var z := h.pz.duplicate(); var st := h.bits.duplicate(); var lv := h.live.duplicate()
	x[0] = x[0]; z[0] = z[0]; st[0] = st[0]; lv[0] = lv[0]
	var all := PackedInt32Array()
	for l in h.lists: all.append_array(l)
	for p: int in _clients:
		var c: Client = _clients[p]
		if c.task >= 0: continue
		var who: Node3D = Game.players.get(p); var at := who.global_position if who else Vector3.ZERO
		c.task = WorkerThreadPool.add_task(_select.bind(c, all, x, z, st, lv, at.x, at.z, _now, _seq))

func _collect(p: int) -> void:
	var c: Client = _clients[p]
	if c.task < 0 or not WorkerThreadPool.is_task_completed(c.task): return
	WorkerThreadPool.wait_for_task_completion(c.task); c.task = -1
	for b in c.out: _rpc_motion.rpc_id(p, b); motion_bytes += b.size(); motion_updates += (b.size() - 4) / PER

## Worker thread. Picks who gets an update: close zombies every tick, far ones every 2, 4 or 8,
## stretched until the result fits the budget. The cursor rotates so a tight budget starves nobody.
static func _select(c: Client, all: PackedInt32Array, x: PackedFloat32Array, z: PackedFloat32Array, st: PackedInt32Array, lv: PackedByteArray, ax: float, az: float, now: int, seq: int) -> void:
	var n := all.size(); var cap := int(BUDGET / HZ / PER)
	var near := PackedInt32Array(); var far := PackedInt32Array()
	var last := c.last; var s := c.stretch; var ne := c.near_every; var due := 0; var close := 0
	var start := c.cursor % n; var cut := -1
	for k in n:
		var i := all[(start + k) % n]
		if lv[i] == 0: continue
		var dx := x[i] - ax; var dz := z[i] - az; var d2 := dx * dx + dz * dz; var age := now - last[i]
		if d2 < 484.0:
			close += 1
			if age >= ne: near.append(i)
		elif age >= (2.0 if d2 < 2025.0 else 4.0 if d2 < 8100.0 else 8.0) * s:
			due += 1
			if far.size() < cap: far.append(i)
			elif cut < 0: cut = k
	if near.size() > cap: near.resize(cap)
	c.near_every = clampi(ceili(close / (cap * 0.6)), 1, 6)
	var room := cap - near.size()
	if far.size() > room:
		cut = maxi(1, int(float(n) * room / maxf(far.size(), 1.0)))
		far.resize(room)
	c.stretch = clampf(s * 1.12 if due > room else s * 0.98, 1.0, 8.0)
	c.cursor = (start + (cut if cut > 0 else 61)) % n
	near.append_array(far)
	c.out = []
	var per_packet := (PACKET - 4) / PER; var total := near.size(); var a := 0
	while a < total:
		var m := mini(per_packet, total - a)
		var b := PackedByteArray(); b.resize(4 + m * PER); b.encode_u32(0, seq)
		var o := 4
		for k in range(a, a + m):
			var i := near[k]
			last[i] = now
			# slot 13b, status 3b, x 12b, z 12b.
			b.encode_u32(o, HordeManager.net_q(x[i]) | HordeManager.net_q(z[i]) << 12 | (i & 255) << 24)
			b[o + 4] = i >> 8 | (st[i] & 7) << 5
			o += PER
		c.out.append(b); a += m
	c.last = last

# ---------------------------------------------------------------- client

@rpc("authority", "call_remote", "reliable", 2)
func _rpc_events(b: PackedByteArray) -> void:
	var h := Game.horde
	if h == null or not _is_client: return
	var kind := b[0]
	if kind == Kind.DIGEST:
		var part := b.decode_u16(1)
		if _live and h.net_digest(part * RANGE, (part + 1) * RANGE) != b.decode_u32(3) and not _asked.has(part):
			_asked[part] = true; repairs += 1
			_rpc_repair.rpc_id(1, part)
		return
	_seq = b.decode_u32(1)
	var extra := b.decode_u16(5); var n := b.decode_u16(7); var o := 9
	if kind == Kind.SNAPSHOT: h.clear(); _live = true
	if not _live: return
	if kind == Kind.REPAIR: _repair(b, extra, n); return
	if extra == 1 and kind == Kind.BATCH: h.clear()
	for k in n:
		var i := h.net_apply_birth(b, o); o += 8
		if i >= 0: _born[i] = _seq
	var dead := b.decode_u16(o); o += 2
	var mine := false; var me := Net.slot_of(Net.my_id())
	for k in dead:
		var v := b.decode_u16(o); o += 2
		var by := v >> 13
		if by == me: mine = true
		h.net_kill(v & 8191, Net.peer_in_slot(by) if by > 0 else 0)
	if mine and Game.hud: Game.hud.hitmarker(true, false)

## Make this range exactly what the host lists, touching only what differs.
func _repair(b: PackedByteArray, part: int, n: int) -> void:
	var h := Game.horde; _asked.erase(part)
	var keep := {}
	for k in n: keep[b.decode_u16(9 + k * 8) & 8191] = 9 + k * 8
	for i in range(part * RANGE, (part + 1) * RANGE):
		if h.live[i] == 1 and not keep.has(i): h.net_drop(i)
	for i: int in keep:
		var o: int = keep[i]; var kv := b.decode_u32(o + 2) >> 24
		var same: bool = h.live[i] == 1 and h.tier[i] == b.decode_u16(o) >> 13 and h.variant[i] == kv & 7 and h.pack[i] == [1, 5, 10, 25][kv >> 3 & 3]
		if not same and h.net_apply_birth(b, o) >= 0: _born[i] = _seq

@rpc("authority", "call_remote", "unreliable", 3)
func _rpc_motion(b: PackedByteArray) -> void:
	var h := Game.horde
	if h == null or not _live: return
	var seq := b.decode_u32(0); var o := 4; var end := b.size() - PER
	while o <= end:
		var v := b.decode_u32(o); var w := b[o + 4]; o += PER
		var i := v >> 24 | (w & 31) << 8
		# Older than the zombie now living in this slot: about somebody else.
		if i < HordeManager.MAX and _born[i] <= seq: h.net_correct(i, HordeManager.net_uq(v & 4095), HordeManager.net_uq(v >> 12 & 4095), w >> 5)
	motion_bytes += b.size()
