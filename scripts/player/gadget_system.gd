class_name GadgetSystem extends Node3D
## Loadout purchases and everything a player throws or launches.
## One per machine, created by the local PlayerController, reachable as Net system &"gadgets".
## Projectiles run on every machine from the same start state; only the host deals damage.
const GRAV := 22.0
const MAX_LIVE := 140
const COLORS := {"frag": "7fb24a", "decoy": "ff7d9c", "flare": "e8423a", "cryomine": "8fdcff", "orbital": "b58cff", "grenadelauncher": "ffc93c", "rocketpod": "e8423a"}

## Points of the last cmd_chain that ran on this machine, so the shooter can draw it.
static var last_chain := PackedVector3Array()
## How many that chain and what it set off killed, on the host.
static var last_kills := 0

## Host only. peer -> {weapons: Array, gadgets: Array, gear: {slot: level}, cd: {id: time}}
var loadouts := {}
var live: Array[Dictionary] = []
## Everybody's gun levels, on every machine: peer -> {weapon id: 2..5}. Missing means Mk I.
var marks := {}
## Ground that keeps hurting (burning fields, acid pools, the railgun's black hole). Drawn everywhere, bites on the host.
var zones: Array[Dictionary] = []
const MAX_ZONES := 40
const ZONE_TICK := 0.25
## How far from where the host sees a client a shot or a throw of theirs may start, and how much it may mend: twice a wrench.
const ARM := 12.0
const MEND := 90.0
## Seconds after anybody's decoy before the crew can throw the next one.
const DECOY_GAP := 14.0
var _mend_bank := {}             ## host: peer -> [health left, time]
var _decoy_at := -99.0
var _bolts := {}                 ## host: peer -> Arc Cannon shots, for its Mk V perk
var _burst_bank := {}            ## host: peer -> [blasts left, time]. Far above what any gun can ask for.
var _shot_bank := {}             ## host: "peer gun" -> [shots left, time]
var _names := {}                 ## host: peer -> name, also of those who left, so they find their things again
var _pool := {}
var _uid := 0
var _time := 0.0
var _flash_t := -9.0             ## when the last perk blast was drawn

func _enter_tree() -> void: Game.gadgets = self
func _exit_tree() -> void:
	if Game.gadgets == self: Game.gadgets = null
	last_chain = PackedVector3Array()

func _ready() -> void:
	Net.peers_changed.connect(_on_roster); Net.peer_ready.connect(_on_peer_ready)
	_on_roster()

## Somebody new with the name of somebody who left is that player again: guns, gadgets, gear and levels come along.
func _on_roster() -> void:
	if not Net.online or not Net.is_host(): return
	for peer: int in Net.roster:
		var n: String = Net.roster[peer].name
		if not _names.has(peer):
			for old: int in _names:
				if _names[old] == n and not Net.roster.has(old): _names.erase(old); _shout(&"ev_returned", [old, peer]); break
		_names[peer] = n

func ev_returned(old: int, peer: int) -> void:
	for d: Dictionary in [loadouts, marks]:
		if d.has(old): d[peer] = d[old]; d.erase(old)

## Their machine starts from nothing, so hand everything out again.
func _on_peer_ready(peer: int) -> void:
	if not Net.is_host() or peer == Net.my_id() or not loadouts.has(peer): return
	var l := loadout(peer)
	Net.send_to(peer, &"gadgets", &"ev_restored", [l.weapons, l.gadgets, l.gear, l.get("stats", [])])

func ev_restored(guns: Array, kit: Array, gear: Dictionary, stats := []) -> void:
	var p := Game.player
	if p == null: return
	if Game.boons: Game.boons.ev_stats(stats, "")
	for s: String in gear: if int(gear[s]) > 0: p.set_gear(s, int(gear[s]))
	for id: String in guns: if id != "pistol": p.weapons.give(id)
	for id: String in kit: p.weapons.give_gadget(id)
	p.weapons.refill_all()

## Send a request to the host. Works before the system is in the tree too.
static func cmd(method: StringName, args: Array) -> void: Net.send_cmd(&"gadgets", method, args)

# ---------------------------------------------------------------- purchases (host)

func loadout(peer: int) -> Dictionary:
	if not loadouts.has(peer): loadouts[peer] = {"weapons": ["pistol"], "gadgets": ["wrench"], "gear": {"vest": 0, "boots": 0, "magnet": 0, "gloves": 0, "wrench": 0}, "cd": {}}
	if not loadouts[peer].gear.has("wrench"): loadouts[peer].gear.wrench = 0
	return loadouts[peer]

func can_shop(peer: int) -> bool:
	if Game.flag("bot") or DB.gear_item("magnet", loadout(peer).gear.magnet).get("remote", false): return true
	var p: Node3D = Game.players.get(peer)
	if p == null or Game.build == null: return true
	var shops := Game.build.working("armory")
	if shops.is_empty(): return true
	for b in shops:
		if b.global_position.distance_to(p.global_position) < 10.0: return true
	return false

func _pay(peer: int, cost: Dictionary) -> bool:
	if not can_shop(peer): _deny(peer, "Go to an Armory"); return false
	if not Economy.spend(cost): _deny(peer, "Not enough. Needs %s" % Economy.cost_text(cost)); return false
	Boons.cashback(cost)
	return true

func _deny(peer: int, why: String) -> void: Net.send_to(peer, &"gadgets", &"ev_denied", [why])

func cmd_buy_weapon(id: String) -> void:
	var peer := Net.cmd_sender; var w := DB.weapon(id); var l := loadout(peer)
	if w == null or id in l.weapons: return
	if not _pay(peer, SeedTwist.gun_cost(w)): return
	l.weapons.append(id)
	Net.send_to(peer, &"gadgets", &"ev_granted", ["weapon", id, 1])

func cmd_buy_gadget(id: String) -> void:
	var peer := Net.cmd_sender; var l := loadout(peer)
	if not DB.gadgets.has(id) or id in l.gadgets: return
	if not _unlocked(id): _deny(peer, "Build first: %s" % DB.building(DB.gadgets[id].needs).name); return
	if not _pay(peer, DB.gadgets[id].cost): return
	l.gadgets.append(id)
	Net.send_to(peer, &"gadgets", &"ev_granted", ["gadget", id, 1])

func cmd_buy_gear(slot: String) -> void:
	var peer := Net.cmd_sender; var l := loadout(peer)
	if not l.gear.has(slot): return
	var item := DB.gear_item(slot, l.gear[slot] + 1)
	if item.is_empty() or not _pay(peer, item.cost): return
	l.gear[slot] += 1
	Net.send_to(peer, &"gadgets", &"ev_granted", ["gear", slot, l.gear[slot]])

## Next level of a gun the peer owns, paid at an Armory like the gun itself.
func cmd_upgrade_weapon(id: String) -> void:
	var peer := Net.cmd_sender; var w := DB.weapon(id); var l := loadout(peer)
	if w == null: return
	if not id in l.weapons: _deny(peer, "Buy the %s first" % w.name); return
	var to := mk_of(peer, id) + 1
	if to > WeaponData.top_level() or not _pay(peer, w.upgrade_cost(to)): return
	_shout(&"ev_upgraded", [peer, id, to])

func ev_upgraded(peer: int, id: String, mk: int) -> void:
	marks.get_or_add(peer, {})[id] = mk
	if peer != Net.my_id():
		var o: Node3D = Game.players.get(peer)
		if o and Game.fx: Game.fx.text(o.global_position + Vector3.UP * 2.6, WeaponData.mark(mk), DB.weapon(id).glow)
	elif Game.player: Game.player.weapons.on_upgraded(id, mk)

func mk_of(peer: int, id: String) -> int: return int(marks.get(peer, {}).get(id, 1))
## The gun as this player has it. Null for anything that is not a gun.
func gun_of(peer: int, id: String) -> WeaponData:
	var w := DB.weapon(id)
	return w.at(mk_of(peer, id)) if w else null

## Late joiners: gun levels, burning ground and what lies about.
func net_state() -> Variant: return {"marks": marks, "zones": zones.duplicate(true), "live": _lying()}
func net_apply(state: Variant) -> void:
	var s: Dictionary = state
	if not s.has("marks"): marks = s.duplicate(true); return  # A save from before the rest was in here.
	marks = s.marks.duplicate(true)
	_put_back(s)

## Thrown things as plain values. Without rockets and shells: those are gone within a second.
func _lying() -> Array:
	var out := []
	for o in live:
		if o.has("w"): continue
		var c := o.duplicate(); c.erase("node"); c.erase("bait"); out.append(c)
	return out
func _put_back(s: Dictionary) -> void:
	zones.assign(s.zones)
	for o in live: _free_node(o)
	live.clear()
	for o: Dictionary in s.live: _add(o)

## Saves: what everyone owns, cooldowns, burning ground, and thrown things that lie about (mines, decoys).
func save_state() -> Dictionary: return {"loadouts": loadouts, "time": _time, "uid": _uid, "zones": zones, "live": _lying()}
func save_apply(s: Dictionary) -> void:
	loadouts.assign(s.loadouts); _time = s.time; _uid = s.uid
	_put_back(s)

func ev_granted(kind: String, id: String, level: int) -> void:
	var p := Game.player
	if p == null: return
	match kind:
		"weapon": p.weapons.give(id)
		"gadget": p.weapons.give_gadget(id)
		"gear": p.set_gear(id, level)
	Audio.play(&"buy")

func ev_denied(why: String) -> void:
	if Game.hud: Game.hud.toast(why, Color("ff9a5c"))
	Audio.play(&"deny")

func _unlocked(id: String) -> bool:
	match DB.gadgets[id].get("needs", ""):
		"artillery": return Game.turrets != null and Game.turrets.has_artillery()
		"orbital_beacon": return Game.turrets != null and Game.turrets.has_orbital()
	return true

## gun: what fires it. Its talents and cards count here as they do for a bullet.
func _mult(peer: int, gun := "") -> float: return (Boons.gun_of(peer, gun) if gun != "" else 1.0) * (1.0 + float(DB.gear_item("gloves", loadout(peer).gear.gloves).get("dmg", 0.0))) * Boons.might()

# ---------------------------------------------------------------- shots that need the host

## The gun a client says it fired, or null when the host never sold it or it fires faster than it can.
## The host's own player is not held to this, like in HordeManager._hit_limits.
func _fired(peer: int, weapon: String, modes: Array) -> WeaponData:
	var w := gun_of(peer, weapon)
	if w == null or not (modes.is_empty() or w.mode in modes): return null
	if peer == 1: return w
	if not weapon in loadout(peer).weapons: return null
	# Room for Cyber Hands, lag and a salvo of four.
	var per_s := w.rate * 1.6 * (4.0 if w.p("alt", "") == "salvo" else 1.0); var top := maxf(8.0, per_s * 2.0)
	var b: Array = _shot_bank.get_or_add("%d %s" % [peer, weapon], [top, _time])
	b[0] = minf(top, b[0] + (_time - b[1]) * per_s); b[1] = _time
	if b[0] < 1.0: return null
	b[0] -= 1.0
	return w

## Is this point within an arm's length of whoever sent it? The host's own player is taken at their word.
func _at_hand(peer: int, pos: Vector3, reach := ARM) -> bool:
	if peer == 1: return true
	var who: Node3D = Game.players.get(peer) if is_instance_valid(Game.players.get(peer)) else null
	return who != null and who.global_position.distance_to(pos) < reach
## What a client may repair right now, of the amount it asks for. Called by BuildSystem.cmd_repair.
func mend(peer: int, amount: float) -> float:
	if peer == 1: return amount
	var b: Array = _mend_bank.get_or_add(peer, [MEND, _time])
	b[0] = minf(MEND, b[0] + (_time - b[1]) * MEND); b[1] = _time
	var got := clampf(amount, 0.0, b[0]); b[0] -= got
	return got
static func _by_hand() -> int: return int(Game.horde.kills_by[HordeManager.Src.PLAYER])
## Tell the shooter what their blast did. Clients hear it from the horde packets.
func _score(peer: int, kills: int) -> void:
	if kills > 0 and peer == Net.my_id() and Game.player: Game.player.weapons.blast_kills(kills)

func cmd_chain(first: int, weapon: String) -> void:
	last_chain = PackedVector3Array(); last_kills = 0
	if not Game.horde or not Game.horde.alive(first): return
	var peer := Net.cmd_sender; var w := _fired(peer, weapon, ["arc"])
	if w == null: return
	var amount := w.dmg * _mult(peer, w.id); var was := _by_hand()
	last_chain = Game.horde.chain(first, int(w.p("chain", 1)), float(w.p("chain_range", 5.0)), amount, HordeManager.Src.PLAYER, peer)
	last_kills = _by_hand() - was
	GameState.stat(peer, "damage", amount * last_chain.size())
	if w.fx.has("concuss"): for q in last_chain: Game.horde.stun_area(q, 1.0, float(w.fx.concuss.time))
	_bolts[peer] = int(_bolts.get(peer, 0)) + 1
	var b: Dictionary = w.fx.get("hopboom", {})
	if not b.is_empty() and _bolts[peer] % int(b.every) == 0: _burst(peer, w, b, last_chain.slice(0, int(b.max)), "emp")

func cmd_blast(weapon: String, pos: Vector3) -> void:
	if not Game.horde or not pos.is_finite(): return
	var peer := Net.cmd_sender; var w := _fired(peer, weapon, [])
	if w == null or int(w.p("nth_aoe", 0)) <= 0 or not _at_hand(peer, pos, w.range + 25.0) or not _afford_burst(peer, 1): return
	var r := float(w.p("aoe", 3.0))
	_score(peer, _area(peer, pos, r, w.dmg * 0.6 * _mult(peer, w.id), 0.3, 0.5, 2.0))
	Game.horde.stun_area(pos, r, float(w.p("stun", 1.0)))
	_shout(&"ev_blast", [pos, r, "emp"])

## Damage around a point that counts for a player, kills and scoreboard alike.
func _area(peer: int, pos: Vector3, r: float, amount: float, falloff: float, ignore: float, knock: float) -> int:
	GameState.stat(peer, "damage", amount * (1.0 - falloff * 0.6) * Game.horde.count_in_radius(pos, r))
	return Game.horde.damage_area(pos, r, amount, HordeManager.Src.PLAYER, peer, falloff, ignore, knock)

func _afford_burst(peer: int, n: int) -> bool:
	var b: Array = _burst_bank.get_or_add(peer, [90.0, _time])
	b[0] = minf(90.0, b[0] + (_time - b[1]) * 90.0); b[1] = _time
	if b[0] < n: return false
	b[0] -= n
	return true

## Explosions a perk earned: tag is the effect in WeaponData.fx (boom, headboom, killboom). The host knows the level,
## so a client cannot ask for what it has not bought.
func cmd_burst(weapon: String, tag: String, pts: PackedVector3Array) -> void:
	var peer := Net.cmd_sender; var w := gun_of(peer, weapon)
	if w == null or not Game.horde or not tag in ["boom", "headboom", "killboom"] or not w.fx.has(tag) or pts.is_empty(): return
	pts = pts.slice(0, 4)
	for q in pts: if not q.is_finite() or not _at_hand(peer, q, w.range + 25.0): return
	if _afford_burst(peer, pts.size()): _burst(peer, w, w.fx[tag], pts, String(w.fx[tag].kind))

func _burst(peer: int, w: WeaponData, b: Dictionary, pts: PackedVector3Array, kind: String) -> void:
	var r := float(b.r); var amount := float(b.frac) * w.volley() * _mult(peer, w.id); var kills := 0
	for q in pts:
		kills += _area(peer, q, r, amount, 0.35, 0.4, 6.0)
		if b.has("slow"): Game.horde.slow_area(q, r, float(w.p("slow", 0.5)), 2.0)
		if b.has("burn") or b.has("acid"):
			for i in Game.horde.in_radius(q, r, 40):
				if b.has("burn"): Game.horde.burn(i, float(w.p("burn")) * _mult(peer, w.id) * Game.horde.hand_fury(), float(w.p("burn_time")))
				else: Game.horde.acid(i, float(w.p("acid")), float(w.p("acid_time")))
	_shout(&"ev_burst", [pts, r, kind]); _score(peer, kills)

func ev_burst(pts: PackedVector3Array, r: float, kind: String) -> void:
	# Blasts that follow each other within half a second lose their white flash, or a fast gun hides what it shoots at.
	var glare := clampf((_time - _flash_t) * 2.0, 0.15, 1.0); _flash_t = _time
	var eye := Game.player.eye_pos() if Game.player else Vector3.INF
	for q in pts:
		# Right in front of the lens there is no flash at all, only the blast.
		if Game.fx: Game.fx.explosion(q, r, StringName(kind), glare * smoothstep(5.0, 14.0, q.distance_to(eye)))
	# A string of small pops is one crackle, not five booms.
	Audio.play_at(StringName("explode_" + kind) if r > 4.3 else &"explosion_small", pts[0], 0.0 if r > 4.3 else -3.0)

## Chain lightning from a gun that is not the Arc Cannon.
func cmd_fork(weapon: String, first: int) -> void:
	var peer := Net.cmd_sender; var w := gun_of(peer, weapon)
	if w == null or not w.fx.has("arc") or not Game.horde or not Game.horde.alive(first) or not _afford_burst(peer, 2): return
	var a: Dictionary = w.fx.arc; var amount := float(a.frac) * w.volley() * _mult(peer, w.id)
	var was := _by_hand(); var pts := Game.horde.chain(first, int(a.jumps), float(a.range), amount, HordeManager.Src.PLAYER, peer)
	_score(peer, _by_hand() - was)
	GameState.stat(peer, "damage", amount * pts.size())
	if pts.size() > 0: _shout(&"ev_fork", [pts, w.glow])
func ev_fork(pts: PackedVector3Array, color: Color) -> void:
	pts.insert(0, pts[0] + Vector3.UP * 7.0)
	if Game.fx: Game.fx.arc(pts, color)
	Audio.play_at(&"turret_arc", pts[1], 2.0)

## Thunderclap: everything in front of the muzzle is stunned and shoved.
func cmd_clap(weapon: String, pos: Vector3, dir: Vector3) -> void:
	var w := gun_of(Net.cmd_sender, weapon)
	if w == null or not w.fx.has("clap") or not Game.horde or not pos.is_finite() or not dir.is_finite() or not _at_hand(Net.cmd_sender, pos) or not _afford_burst(Net.cmd_sender, 2): return
	var c: Dictionary = w.fx.clap; var hd := Game.horde
	for i in hd.in_cone(pos, dir, float(c.r), float(c.deg)):
		if i < 0: continue
		hd.stun_for(i, float(c.time)); hd.push(i, dir.x * 7.0, dir.z * 7.0)
	_shout(&"ev_clap", [pos + dir * 2.2, float(c.r)])
func ev_clap(pos: Vector3, r: float) -> void:
	if Game.fx: Game.fx.shockwave(pos, r, Color("fff0b8"), 0.4)

# ---------------------------------------------------------------- ground that bites

func cmd_zone(weapon: String, pos: Vector3) -> void:
	var peer := Net.cmd_sender; var w := gun_of(peer, weapon)
	if w == null or not w.fx.has("zone") or not pos.is_finite() or not _at_hand(peer, pos, w.range + 25.0) or not _afford_burst(peer, 1): return
	_lay(peer, w, pos)

func _lay(peer: int, w: WeaponData, pos: Vector3) -> void:
	var z: Dictionary = w.fx.zone
	if Game.terrain: pos.y = Game.terrain.height_at(pos.x, pos.z)
	_shout(&"ev_zone", [peer, w.id, pos, float(z.r), float(z.time), String(z.kind), float(z.frac) * w.volley() * _mult(peer, w.id)])

func ev_zone(peer: int, weapon: String, pos: Vector3, r: float, time: float, kind: String, dps: float) -> void:
	# Spraying one spot feeds the same pool instead of stacking a dozen on top of each other.
	for z in zones:
		if z.peer == peer and z.kind == kind and (z.p as Vector3).distance_to(pos) < r * 0.6: z.t = maxf(z.t, time); return
	if zones.size() >= MAX_ZONES: zones.remove_at(0)
	zones.append({"peer": peer, "id": weapon, "p": pos, "r": r, "t": time, "kind": kind, "dps": dps, "tick": 0.0, "fx": 0.0})
	if kind == "void": Audio.play_at(&"explode_emp", pos, 2.0, 0.6)

func _step_zones(dt: float) -> void:
	var hd := Game.horde
	for k in range(zones.size() - 1, -1, -1):
		var z := zones[k]; z.t -= dt; z.tick -= dt; z.fx -= dt
		if z.fx <= 0.0 and Game.fx: z.fx = Game.fx.ground_fx(z.p, z.r, z.kind)
		if z.tick <= 0.0 and hd:
			z.tick = ZONE_TICK
			if z.kind == "void":
				for i in hd.in_radius(z.p, z.r):
					var d := Vector2(z.p.x - hd.px[i], z.p.z - hd.pz[i])
					d = d.normalized() * minf(d.length() * 3.0, 11.0)
					hd.push(i, d.x, d.y)
			if Net.is_host():
				_score(z.peer, _area(z.peer, z.p, z.r, z.dps * ZONE_TICK, 0.0, 0.5, 0.0))
				if z.kind == "acid": for i in hd.in_radius(z.p, z.r, 60): hd.acid(i, 0.6, 1.0)
				elif z.kind == "fire": for i in hd.in_radius(z.p, z.r, 60): hd.burn(i, z.dps * 0.25 * hd.hand_fury(), 1.5); hd.last_hit[i] = z.peer
		if z.t <= 0.0:
			if z.kind == "void" and Game.fx: Game.fx.explosion(z.p + Vector3.UP, z.r * 0.6, &"emp"); Audio.play_at(&"explode_emp", z.p)
			zones.remove_at(k)

func ev_blast(pos: Vector3, r: float, kind: String) -> void:
	if Game.fx: Game.fx.explosion(pos, r, StringName(kind))
	Audio.play_at(StringName("explode_" + kind), pos)

func _shout(method: StringName, args: Array) -> void: Net.broadcast(&"gadgets", method, args)

func cmd_launch(weapon: String, pos: Vector3, vel: Vector3, delay: float) -> void:
	if not pos.is_finite() or not vel.is_finite() or not is_finite(delay) or not _at_hand(Net.cmd_sender, pos) or _fired(Net.cmd_sender, weapon, ["lob", "rocket"]) == null: return
	_uid += 1
	_shout(&"ev_launch", [_uid, Net.cmd_sender, weapon, pos, vel.limit_length(120.0), clampf(delay, 0.0, 1.0), mk_of(Net.cmd_sender, weapon)])

func ev_launch(uid: int, peer: int, weapon: String, pos: Vector3, vel: Vector3, delay: float, mk := 1) -> void:
	_add({"uid": uid, "peer": peer, "id": weapon, "kind": "shell" if weapon == "grenadelauncher" else "rocket", "p": pos, "v": vel, "t": 0.0, "wait": delay, "life": 6.0, "rest": false, "bounce": 0, "w": DB.weapon(weapon).at(mk), "mini": 1.0})

func cmd_gadget(id: String, pos: Vector3, vel: Vector3) -> void:
	var peer := Net.cmd_sender; var l := loadout(peer)
	if not DB.gadgets.has(id) or id == "wrench" or not pos.is_finite() or not vel.is_finite() or not _at_hand(peer, pos): return
	if not _unlocked(id): return
	if not id in l.gadgets and DB.gadgets[id].get("needs", "") == "": return
	# Half a second of grace for lag.
	if _time < float(l.cd.get(id, -99.0)) - 0.5: return
	# One boombox at a time for the whole crew, or four friends keep the horde dancing for ever.
	if id == "decoy":
		if _time < _decoy_at - 0.5: return
		_decoy_at = _time + DECOY_GAP
	l.cd[id] = _time + float(DB.gadgets[id].cd) * Boons.mult(&"gadget_wait") * (Talents.factor(peer, &"gadget_wait") / Talents.factor(Net.my_id(), &"gadget_wait") if peer != Net.my_id() else 1.0)
	_uid += 1
	_shout(&"ev_gadget", [_uid, peer, id, pos, vel.limit_length(40.0)])

func ev_gadget(uid: int, peer: int, id: String, pos: Vector3, vel: Vector3) -> void:
	var life: float = {"frag": 1.25, "decoy": float(DB.gadgets.decoy.time) + 0.8, "flare": 9.0, "cryomine": 120.0, "orbital": 9.0}.get(id, 5.0)
	_add({"uid": uid, "peer": peer, "id": id, "kind": id, "p": pos, "v": vel, "t": 0.0, "wait": 0.0, "life": life, "rest": false, "bounce": 0})
	if id == "decoy" and peer != Net.my_id() and Game.player: Game.player.weapons._cds[id] = maxf(Game.player.weapons.gadget_cd(id), DECOY_GAP)

## Host tells everyone where a thrown thing went off, so drifted copies end together.
func ev_end(uid: int, pos: Vector3) -> void:
	for k in range(live.size() - 1, -1, -1):
		if live[k].uid == uid:
			_effects(live[k], pos); _free_node(live[k]); live.remove_at(k)
			return

# ---------------------------------------------------------------- simulation

func _add(o: Dictionary) -> void:
	if live.size() >= MAX_LIVE:
		# Rockets and shells make room first: a mine should not vanish because of a salvo.
		var k := maxi(0, live.find_custom(func(e: Dictionary) -> bool: return e.has("w")))
		_free_node(live[k]); live.remove_at(k)
	o.node = _take(o.id); o.node.position = o.p; o.node.visible = o.wait <= 0.0
	o.spin = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
	o.beep = 0.0
	live.append(o)

func _physics_process(dt: float) -> void:
	_time += dt
	if not zones.is_empty(): _step_zones(dt)
	for k in range(live.size() - 1, -1, -1):
		if k >= live.size(): continue
		var o := live[k]
		if o.wait > 0.0:
			o.wait -= dt
			if o.wait > 0.0: continue
			o.node.visible = true
		o.t += dt
		if _step(o, dt): _finish(o)

## True when it should go off now.
func _step(o: Dictionary, dt: float) -> bool:
	var n: Node3D = o.node; var rocket: bool = o.kind == "rocket"
	if not o.rest:
		if not rocket: o.v.y -= GRAV * dt
		var to: Vector3 = o.p + o.v * dt
		var hit := _ray(o.p, to, rocket or o.kind == "shell")
		if rocket or o.kind == "shell":
			var len: float = o.v.length()
			if Game.horde and len > 0.1:
				var z := Game.horde.raycast(o.p, o.v / len, len * dt + 0.2, 1, 0.3)
				if not z.is_empty(): o.p = z[0].pos; return true
			if not hit.is_empty():
				# Launcher shells bounce once off flat ground, twice at most, then burst.
				if o.kind == "shell" and hit.normal.y > 0.6 and o.bounce < 1:
					o.bounce += 1; o.p = hit.position + hit.normal * 0.1
					o.v = o.v.bounce(hit.normal) * 0.5; o.life = minf(o.life, o.t + 0.7)
				else: o.p = hit.position + hit.normal * 0.15; return true
			else: o.p = to
			if rocket:
				n.look_at_from_position(o.p, o.p + o.v, Vector3.UP if absf(o.v.normalized().y) < 0.98 else Vector3.RIGHT)
				o.beep -= dt
				if o.beep <= 0.0 and Game.fx: o.beep = 0.035; Game.fx.impact(o.p - o.v.normalized() * 0.4, Color("e9dccb"), 1)
			else: n.position = o.p; n.rotation += o.spin * dt
		else:
			if not hit.is_empty():
				o.p = hit.position + hit.normal * 0.12
				if o.kind == "frag" and o.bounce < 4 and o.v.length() > 3.0:
					o.v = o.v.bounce(hit.normal) * 0.42; o.bounce += 1; Audio.play_at(&"clink", o.p, -8.0)
				elif hit.normal.y > 0.5:
					o.rest = true; o.v = Vector3.ZERO; n.rotation = Vector3(0, n.rotation.y, 0); _landed(o)
				else: o.v = o.v.bounce(hit.normal) * 0.3
			else: o.p = to
			n.position = o.p
			if not o.rest: n.rotation += o.spin * dt
	var host := Net.is_host()
	match o.kind:
		"decoy":
			if o.rest:
				# They bite it, and it goes off early when they have chewed it up.
				if not is_instance_valid(o.get("bait")): o.bait = Bait.new(); o.bait.hp = float(DB.gadgets.decoy.hp); add_child(o.bait); o.bait.global_position = o.p
				if host and o.bait.hp <= 0.0: return true
				if Game.horde: Game.horde.add_attractor(o.p, float(DB.gadgets.decoy.lure), o.bait, 0.5)
				n.scale = Vector3.ONE * (1.0 + absf(sin(o.t * 9.0)) * 0.14)
				o.beep -= dt
				if o.beep <= 0.0:
					o.beep = 0.7; Audio.play_at(&"boombox", o.p)
					if Game.fx: Game.fx.shockwave(o.p, 5.0, Color("ff7d9c"), 0.6)
		"cryomine":
			if o.rest and host and o.t > 0.8 and Game.horde and not Game.horde.relaxed and Game.horde.count_in_radius(o.p, 2.6) > 0: return true
		"flare", "orbital":
			if o.rest and o.t > 9.0: return true
	if o.p.y < -30.0: return true
	return o.t >= o.life

func _landed(o: Dictionary) -> void:
	Audio.play_at(&"clink", o.p, -4.0)
	match o.kind:
		"flare":
			Audio.play_at(&"flare", o.p)
			if Game.fx: Game.fx.smoke_flare(o.p, 7.0)
			if Net.is_host() and Game.turrets: Game.turrets.artillery_strike(o.p, o.peer)
			o.life = o.t + 6.0
		"orbital":
			if Game.fx: Game.fx.beam(o.p, o.p + Vector3.UP * 60.0, Color("b58cff"), 0.15, 1.2)
			if Net.is_host() and Game.turrets: Game.turrets.orbital_strike(o.p, o.peer)
			o.life = o.t + 5.0

func _finish(o: Dictionary) -> void:
	# Rockets and shells end locally: waiting for the host would look laggy. The rest is announced.
	if o.kind in ["shell", "rocket"]:
		if Net.is_host(): _damage(o, o.p)
		_effects(o, o.p); _free_node(o); live.erase(o); _scatter(o)
	elif Net.is_host():
		_damage(o, o.p)
		_shout(&"ev_end", [o.uid, o.p])
	elif o.t > o.life + 2.0: _free_node(o); live.erase(o)

## Cluster perks: the shell throws out little ones. Every machine derives the same pattern from the shell's number.
func _scatter(o: Dictionary) -> void:
	var w: WeaponData = o.w; var c: Dictionary = w.fx.get("cluster", {})
	if c.is_empty() or o.mini < 1.0: return
	for k in int(c.n):
		var a: float = TAU * k / float(c.n) + o.uid * 1.7; var out: float = 4.5 + float((o.uid + k * 3) % 4)
		_add({"uid": -o.uid, "peer": o.peer, "id": "grenadelauncher", "kind": "shell", "p": o.p + Vector3.UP * 0.4, "v": Vector3(cos(a) * out, 8.5 + (k % 3), sin(a) * out), "t": 0.0, "wait": 0.0,
			"life": 2.0, "rest": false, "bounce": 1, "w": w, "mini": float(c.frac), "mini_r": float(c.r)})
		live[-1].node.scale = Vector3.ONE * 0.75

func _damage(o: Dictionary, p: Vector3) -> void:
	var hd := Game.horde
	if hd == null: return
	var src := HordeManager.Src.PLAYER; var kills := 0
	match o.kind:
		"shell", "rocket":
			var w: WeaponData = o.w
			kills = _area(o.peer, p, float(w.p("aoe", 5.0)) * o.get("mini_r", 1.0), w.dmg * _mult(o.peer, w.id) * o.mini, 0.45, 0.35, 10.0)
			if w.fx.has("zone") and o.mini >= 1.0: _lay(o.peer, w, p)
		"frag":
			kills = hd.damage_area(p, float(DB.gadgets.frag.radius), float(DB.gadgets.frag.dmg) * _mult(o.peer), src, o.peer, 0.4, 0.2, 11.0)
		"decoy":
			kills = hd.damage_area(p, float(DB.gadgets.decoy.radius), float(DB.gadgets.decoy.dmg) * _mult(o.peer), src, o.peer, 0.4, 0.2, 8.0)
		"cryomine":
			hd.slow_area(p, float(DB.gadgets.cryomine.radius), float(DB.gadgets.cryomine.slow), float(DB.gadgets.cryomine.time))
	_score(o.peer, kills)

func _effects(o: Dictionary, p: Vector3) -> void:
	var fx := Game.fx
	match o.kind:
		"shell", "rocket":
			var r := float((o.w as WeaponData).p("aoe", 5.0)) * float(o.get("mini_r", 1.0))
			if fx: fx.explosion(p, r, &"shell" if o.mini >= 1.0 else &"fire")
			Audio.play_at(&"explode_shell" if o.mini >= 1.0 else &"explosion_small", p, 2.0 if o.mini >= 1.0 else 0.0)
		"frag":
			if fx: fx.explosion(p, float(DB.gadgets.frag.radius), &"fire")
			Audio.play_at(&"explode_fire", p)
		"decoy":
			if fx: fx.explosion(p, float(DB.gadgets.decoy.radius), &"fire")
			Audio.play_at(&"explode_fire", p)
		"cryomine":
			if fx: fx.explosion(p, float(DB.gadgets.cryomine.radius), &"frost")
			Audio.play_at(&"explode_frost", p)

## What a gun's shot runs into. Village walls let it through, or raising the front wall would silence the guns behind it.
static func shot_ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, skip: Array[RID] = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 3, skip)
	for k in 24:
		var hit := space.intersect_ray(q)
		if hit.is_empty() or not hit.collider.has_meta(&"uid"): return hit
		var w: Building = Game.build.buildings.get(int(hit.collider.get_meta(&"uid"))) if Game.build else null
		if w == null or w.data.kind != "wall": return hit
		skip = q.exclude; skip.append(hit.rid); q.exclude = skip
	return {}

func _ray(a: Vector3, b: Vector3, shot := false) -> Dictionary:
	if a.is_equal_approx(b): return {}
	var space := get_world_3d().direct_space_state
	var hit := shot_ray(space, a, b) if shot else space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 3))
	if hit.is_empty() and Game.terrain:
		var g := Game.terrain.height_at(b.x, b.z)
		if b.y < g - 0.3: return {"position": Vector3(b.x, g, b.z), "normal": Vector3.UP}
	return hit

# ---------------------------------------------------------------- pooled bodies

func _take(id: String) -> Node3D:
	var l: Array = _pool.get_or_add(id, [])
	var n: Node3D = l.pop_back() if not l.is_empty() else make_body(id)
	if n.get_parent() == null: add_child(n)
	n.visible = true; n.scale = Vector3.ONE; n.rotation = Vector3.ZERO
	return n

## What zombies bite when they fall for the boombox.
class Bait extends Node3D:
	var hp := 0.0
	func take_damage(amount: float) -> void: hp -= amount

func _free_node(o: Dictionary) -> void:
	if is_instance_valid(o.get("bait")): o.bait.queue_free(); o.erase("bait")
	o.node.visible = false
	_pool.get_or_add(o.id, []).append(o.node)

## Shared with the hands rig, so what you hold is what you throw.
static func make_body(id: String) -> Node3D:
	for path: String in ["weapons/" + id, "props/" + id, "props/gadget_" + id]:
		if not DB.weapons.has(id) and ModelLib.has_model(path): return ModelLib.make(path)
	if id == "rocketpod" and ModelLib.has_model("props/rocket"): return ModelLib.make("props/rocket")
	if id == "grenadelauncher" and ModelLib.has_model("props/shell"): return ModelLib.make("props/shell")
	var root := Node3D.new(); var c := Color(COLORS.get(id, "c9b48f")); var dark := Color("3a2f36"); var cream := Color("fbf5ea")
	match id:
		"wrench":
			_part(root, _box(0.045, 0.045, 0.36), c.lerp(Color("9aa7b5"), 0.8), Vector3(0, 0, -0.12))
			_part(root, _box(0.15, 0.05, 0.09), Color("9aa7b5"), Vector3(0, 0, -0.32))
			_part(root, _box(0.045, 0.05, 0.1), Color("9aa7b5"), Vector3(0.052, 0, -0.40))
			_part(root, _box(0.045, 0.05, 0.1), Color("9aa7b5"), Vector3(-0.052, 0, -0.40))
			_part(root, _box(0.06, 0.06, 0.16), Color("e8423a"), Vector3(0, 0, 0.03))
		"frag":
			_part(root, _ball(0.105), c, Vector3.ZERO); _part(root, _tin(0.045, 0.06), dark, Vector3(0, 0.11, 0))
			_part(root, _box(0.03, 0.12, 0.03), Color("ffc93c"), Vector3(0.05, 0.10, 0))
		"decoy":
			_part(root, _box(0.36, 0.2, 0.13), c, Vector3.ZERO); _part(root, _box(0.26, 0.03, 0.04), dark, Vector3(0, 0.13, 0))
			for x: float in [-0.095, 0.095]: _part(root, _ball(0.062), dark, Vector3(x, -0.01, 0.045)); _part(root, _ball(0.034), Color("ffc93c"), Vector3(x, -0.01, 0.095))
		"flare", "orbital":
			_part(root, _tin(0.042, 0.26), c, Vector3.ZERO); _part(root, _tin(0.05, 0.05), cream, Vector3(0, 0.13, 0)); _part(root, _ball(0.04), c.lightened(0.4), Vector3(0, 0.17, 0))
		"cryomine":
			_part(root, _tin(0.17, 0.08), dark, Vector3.ZERO); _part(root, _ball(0.09), c, Vector3(0, 0.05, 0))
		"rocketpod":
			_part(root, _box(0.16, 0.16, 0.5), cream, Vector3.ZERO); _part(root, _box(0.13, 0.13, 0.16), c, Vector3(0, 0, -0.32)); _part(root, _box(0.34, 0.03, 0.12), c, Vector3(0, 0, 0.22)); _part(root, _box(0.03, 0.34, 0.12), c, Vector3(0, 0, 0.22))
		_: _part(root, _ball(0.11), c, Vector3.ZERO)
	return root

static func _box(x: float, y: float, z: float) -> Mesh: var m := BoxMesh.new(); m.size = Vector3(x, y, z); return m
static func _ball(r: float) -> Mesh: var m := SphereMesh.new(); m.radius = r; m.height = r * 2.0; m.radial_segments = 14; m.rings = 8; return m
static func _tin(r: float, h: float) -> Mesh: var m := CylinderMesh.new(); m.top_radius = r; m.bottom_radius = r; m.height = h; m.radial_segments = 12; m.rings = 1; return m
static func _part(root: Node3D, m: Mesh, c: Color, p: Vector3) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.position = p
	var mat := StandardMaterial3D.new(); mat.albedo_color = c; mat.roughness = 0.8; mi.material_override = mat
	root.add_child(mi)
