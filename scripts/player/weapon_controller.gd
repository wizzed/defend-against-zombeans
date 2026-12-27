class_name WeaponController extends Node
## Owned guns, ammo, firing and gadget use. Reads input through PlayerController so the bot
## and the tests drive exactly the same code as a person.
signal fired(id: String)
signal reload_started(id: String, time: float)
signal swapped(id: String)
## A gun you own went up a level.
signal upgraded(id: String, mk: int)

const SWAP := 0.22
const RESERVE_MAGS := 6
const HALL_REFILL := 12.0
## Per-gun feel: back (m), rot (deg), cam (deg up, deg side), shake, flash size, flash color.
const FEEL := {
	"pistol": [0.055, 9.0, 0.9, 0.25, 0.03, 0.8, "ffd27a"],
	"revolvers": [0.075, 14.0, 1.2, 0.3, 0.04, 1.0, "ffd27a"],
	"magnum": [0.13, 24.0, 3.2, 0.5, 0.12, 1.4, "ffb84d"],
	"autopistol": [0.04, 5.0, 0.55, 0.3, 0.025, 0.8, "ffd27a"],
	"pump": [0.17, 13.0, 3.4, 0.6, 0.16, 1.7, "ffb84d"],
	"doublebarrel": [0.20, 17.0, 4.2, 0.8, 0.2, 2.0, "ffa53d"],
	"autoflak": [0.13, 8.0, 2.0, 0.7, 0.12, 1.7, "ff8a3d"],
	"scrapsmg": [0.035, 2.6, 0.42, 0.34, 0.02, 0.8, "ffd27a"],
	"vector": [0.028, 1.8, 0.33, 0.28, 0.018, 0.8, "ffe08a"],
	"plasmasmgs": [0.032, 2.2, 0.3, 0.3, 0.02, 0.9, "c77dff"],
	"carbine": [0.05, 2.8, 0.6, 0.3, 0.03, 1.0, "ffd27a"],
	"marksman": [0.09, 5.0, 1.7, 0.35, 0.06, 1.2, "ffe08a"],
	"sniper": [0.14, 10.0, 5.0, 0.7, 0.24, 2.0, "ffc65c"],
	"pulsedmr": [0.07, 4.0, 1.2, 0.3, 0.05, 1.2, "6fe3ff"],
	"flamethrower": [0.012, 0.5, 0.05, 0.1, 0.012, 0.6, "ff8a3d"],
	"cryo": [0.010, 0.5, 0.04, 0.08, 0.010, 0.6, "9fe8ff"],
	"acidhose": [0.014, 0.6, 0.05, 0.1, 0.012, 0.6, "a8f04a"],
	"grenadelauncher": [0.16, 12.0, 2.6, 0.5, 0.12, 1.5, "ffb84d"],
	"minigun": [0.030, 1.0, 0.24, 0.42, 0.045, 1.3, "ffd27a"],
	"rocketpod": [0.11, 7.0, 3.0, 0.8, 0.2, 2.0, "ff8a3d"],
	"arccannon": [0.045, 2.6, 0.7, 0.4, 0.06, 1.4, "8fd8ff"],
	"laserchain": [0.026, 0.9, 0.20, 0.36, 0.035, 1.2, "ff3b5c"],
	"railgun": [0.14, 9.0, 4.4, 0.5, 0.26, 2.2, "b58cff"],
}
## How heavy a gun is, 0..1: camera punch, thump under the shot, how hard zombies are thrown.
const HEFT := {"pistol": 0.30, "revolvers": 0.42, "magnum": 0.80, "autopistol": 0.28, "pump": 0.85, "doublebarrel": 1.0, "autoflak": 0.80, "scrapsmg": 0.24, "vector": 0.22, "plasmasmgs": 0.28,
	"carbine": 0.40, "marksman": 0.62, "sniper": 1.0, "pulsedmr": 0.55, "flamethrower": 0.05, "cryo": 0.05, "acidhose": 0.05, "grenadelauncher": 0.80, "minigun": 0.50, "laserchain": 0.45, "rocketpod": 1.0, "arccannon": 0.60, "railgun": 1.0}
## Seconds of each reload sound: it is stretched so it ends with the reload.
const RELOAD_LEN := {"shotgun": 1.2, "smg": 1.05, "rifle": 1.3, "spray": 1.75, "heavy": 1.8, "energy": 1.5}
## Kills without a pause of 0.7 s at which the tick turns into a rising note.
const STREAKS: Array[int] = [10, 25, 50, 100, 250, 500]
## Zombies one shot has to fell for the low crunch, and for the floor to drop.
const MANY := 5
const LOTS := 20
## Seconds a laser beam stays in the air: two or three hang there at once, so a held trigger is a flickering sheaf.
const LASER := 0.11
const SPRAY_KIND := {"flamethrower": &"fire", "cryo": &"frost", "acidhose": &"acid"}

var player: PlayerController
var owned: Array[String] = ["pistol"]
## Weapon id per slot 1..3, gadget id in slot 4.
var slots := {1: "", 2: "pistol", 3: "", 4: "wrench"}
var gadgets: Array[String] = ["wrench"]
var current := 2
## Rounds in the magazine, by gun.
var ammo := {}
var reserve := {}
var heat := 0.0
## Vented: the Arc Cannon refuses to fire until it cools to 35%.
var overheated := false
## Seconds left of the reload, 0 when idle.
var reloading := 0.0
var reload_total := 1.0
## 0 hip .. 1 sights.
var aim := 0.0
var spin := 0.0
## Standing somewhere that keeps you topped up.
var refilling := false
var swap_t := 0.0

var _cool := 0.0; var _trigger := 0.0; var _burst := 0; var _since := 9.0; var _bloom := 0.0
var _left := false; var _nth := 0; var _last_slot := 2; var _aim_on := false; var _scan := 0.0
var _cds := {}; var _batch := {}; var _snd_hit := 0.0; var _wrench_t := 0.0; var _last_throw := ""
var _numbers := 0; var _jet := 10.0
var _ramp := 0.0; var _frenzy := 0.0; var _pool_t := 0.0; var _pop_t := 0.0; var _streak := 0; var _streak_t := 0.0
var _salvo := 0               ## Rounds left of an aimed burst (the Carbine's Mk III).
var _both := false            ## This shell left together with its twin.
var _shot_kills := 0; var _boom_t := 0.0   ## Killed by what went off since the last tick, all pellets, arcs and blasts together.
var _guessed := 0             ## Client: kills already shown before the host confirmed them.
var _guess_t := 0.0
var _gave := -1
var _tags := 0; var _tag_t := 0.0

func _ready() -> void:
	ammo["pistol"] = mag_size("pistol"); reserve["pistol"] = max_reserve("pistol")
	(func() -> void: if player and player.rig: player.rig.show_item(current_id())).call_deferred()

# ---------------------------------------------------------------- facts

func current_id() -> String: return slots[current]
## Null while a gadget is in hand.
func current_data() -> WeaponData: return data(current_id())
## A gun with this player's upgrades in it. Null for gadgets.
func data(id: String) -> WeaponData:
	var w := DB.weapon(id)
	return w.at(level(id)) if w else null
## Mk level, 1 to 5. The host's word, kept by GadgetSystem.
func level(id: String) -> int: return Game.gadgets.mk_of(Net.my_id(), id) if Game.gadgets is GadgetSystem else 1
## What the next level costs, e.g. {"usd": 130}. {} when it is maxed or not yours.
func next_cost(id: String) -> Dictionary: return DB.weapon(id).upgrade_cost(level(id) + 1) if id in owned else {}
## Ask the host for the next level. Same rules as buy(): near an Armory, and paid from the shared bank.
func upgrade(id: String) -> void: GadgetSystem.cmd(&"cmd_upgrade_weapon", [id])
func _gloves(key: String) -> float: return float(DB.gear_item("gloves", player.gear.gloves).get(key, 0.0)) if player else 0.0
func mag_size(id: String) -> int:
	var w := data(id)
	if w and w.p("barrels", false): return w.mag  # Two barrels are two barrels.
	return ceili(w.mag * (1.0 + _gloves("mag")) * Boons.mult(&"mag")) if w else 0
func max_reserve(id: String) -> int: return mag_size(id) * RESERVE_MAGS
## Spare rounds, or -1 when unlimited because you stand in a refill zone.
func reserve_of(id: String) -> int: return -1 if refilling or data(id) and data(id).endless else int(reserve.get(id, 0))
## The gun in hand has room and rounds for it.
func can_reload() -> bool:
	var w := current_data()
	return w != null and w.mag > 0 and int(ammo.get(w.id, 0)) < mag_size(w.id) and (refilling or int(reserve.get(w.id, 0)) > 0)
func reload_time(id: String) -> float: return data(id).reload / (1.0 + _gloves("reload")) * Boons.mult(&"reload") * (1.25 if Boons.tip("let_it_rain", id) else 1.0)
func fire_rate(w: WeaponData) -> float:
	var hot := 1.0
	if w.fx.has("ramp"): hot += float(w.fx.ramp.max) * _ramp
	if _frenzy > 0.0 and w.fx.has("frenzy"): hot += float(w.fx.frenzy.rate)
	# Gloves about reloading and magazines do something for a gun that has neither.
	if w.endless: hot *= 1.0 + 0.4 * _gloves("reload") + 0.2 * _gloves("mag")
	if _held > 0.0 and Boons.tip("let_it_rain", w.id): hot *= 1.0 + 0.5 * minf(1.0, _held / 2.0)
	if _stand > 1.0: hot *= 1.0 + Boons.plus(&"still_rate")
	return w.rate * (1.0 + _gloves("rate")) * hot * Boons.mult(&"gun_rate") * Boons.gun_rate(w.id)
func damage_mult() -> float: return (1.0 + _gloves("dmg")) * Boons.mult(&"gun_damage") * Boons.might() * Boons.gun_mult(current_id()) * Boons.loud(Boons._loud_guns) * (1.0 + Boons.plus(&"air_shot") if player and not player.is_on_floor() else 1.0) * (1.1 if player and player.hp > player.max_hp * 0.9 and Talents.has("high_noon") else 1.0)
func move_mult() -> float:
	var w := current_data()
	return (1.0 + float(w.p("move"))) * (0.75 if Boons.tip("walking_fortress", w.id) else 1.0) if w else 1.0
func busy_firing() -> bool: return _since < 0.18 or (player.pressed("fire") and swap_t <= 0.0)
func zoom_amount() -> float:
	var w := current_data()
	if w == null: return 1.0
	return lerpf(1.0, float(w.p("zoom", 1.22)), smoothstep(0.0, 1.0, aim))
## True while the scope picture replaces the gun.
func scoped() -> bool:
	var w := current_data()
	return w != null and float(w.p("zoom", 1.0)) >= 2.5 and aim > 0.85
## Current cone half angle in degrees, for the crosshair.
func spread_deg() -> float:
	var w := current_data()
	if w == null: return 0.0
	if w.mode == "spray": return w.spread * 0.3
	var move := Vector2(player.velocity.x, player.velocity.z).length() / 9.0
	var s := w.spread * (1.0 + _bloom * 0.7 + move * 0.35 + (0.4 if not player.is_on_floor() else 0.0))
	if w.fx.has("focus"): s *= lerpf(1.0, float(w.fx.focus.spread), _ramp)
	return s * lerpf(1.0, 0.75 if w.pellets > 1 else 0.25, aim)
func gadget_cd(id: String) -> float: return _cds.get(id, 0.0)
func gadget_ready(id: String) -> bool: return id in gadgets and gadget_cd(id) <= 0.0

# ---------------------------------------------------------------- loadout

## Ask the host for a gun. It is charged, granted and equipped when the host agrees.
func buy(id: String) -> void: GadgetSystem.cmd(&"cmd_buy_weapon", [id])
func buy_gadget(id: String) -> void: GadgetSystem.cmd(&"cmd_buy_gadget", [id])

func give(id: String) -> void:
	var w := DB.weapon(id)
	if w == null: return
	if not id in owned: owned.append(id)
	ammo[id] = mag_size(id); reserve[id] = max_reserve(id)
	equip(w.slot, id)

## The host agreed: the new level is already in GadgetSystem.marks.
func on_upgraded(id: String, mk: int) -> void:
	if not id in owned: return
	ammo[id] = mag_size(id); reserve[id] = max_reserve(id); overheated = false; heat = 0.0
	if current_id() == id: cancel(); player.rig.show_item(id)
	Audio.play(&"upgrade", 0.0, 0.94 + 0.03 * mini(mk, 6)); Audio.play(&"gun_thump", -2.0, 0.8)
	if mk == 3 or mk == WeaponData.MAX_MK: Audio.play(&"unlock")
	upgraded.emit(id, mk); player.loadout_changed.emit()

func give_gadget(id: String) -> void:
	if not DB.gadgets.has(id): return
	if not id in gadgets: gadgets.append(id)
	if id != "wrench": _last_throw = id
	if current != 4 and slots[4] == "wrench" and id != "wrench": slots[4] = id
	player.loadout_changed.emit()

## Put an owned gun (or gadget, slot 4) in its slot and draw it.
func equip(slot: int, id: String) -> void:
	if slot == 4:
		if not id in gadgets: return
	else:
		if not id in owned: return
		slot = DB.weapon(id).slot
	var changed: bool = slots[slot] != id or current != slot
	slots[slot] = id
	if changed: _draw(slot)
	player.loadout_changed.emit()

const SAVED: Array[String] = ["owned", "slots", "gadgets", "current", "ammo", "reserve", "heat", "overheated", "_cds", "_last_slot", "_last_throw"]
## For saves (see run_save.gd). Gun levels are GadgetSystem.marks, which every late joiner gets anyway.
func save_state() -> Dictionary: return RunSave.pick(self, SAVED)
func save_apply(s: Dictionary) -> void:
	RunSave.put(self, s)
	cancel(); player.rig.show_item(current_id())
	player.loadout_changed.emit()

func select(slot: int) -> void:
	if slot == 4 and current == 4:
		# Pressing 4 again walks through the gadgets.
		var k := gadgets.find(slots[4])
		slots[4] = gadgets[(k + 1) % gadgets.size()]
		_draw(4); player.loadout_changed.emit()
		return
	if slot == current or slots[slot] == "": return
	_draw(slot)

func _draw(slot: int) -> void:
	if slot != current: _last_slot = current
	current = slot
	cancel(); swap_t = SWAP; _cool = 0.0; _nth = 0; _salvo = 0; _bloom = 0.0; spin = 0.0; _ramp = 0.0; _frenzy = 0.0
	if slot == 4 and slots[4] != "wrench": _last_throw = slots[4]
	player.rig.show_item(current_id())
	Audio.play(&"swap", -4.0)
	swapped.emit(current_id())

## Drop whatever is in progress: reloads, aim, held trigger.
func cancel() -> void:
	reloading = 0.0; _burst = 0; _trigger = 0.0; _aim_on = false
	if player.rig: player.rig.reload_cancel()

func refill() -> void:
	for id in owned:
		reserve[id] = max_reserve(id)
	if current_id() in owned and current_data() and current_data().mag > 0 and ammo.get(current_id(), 0) == 0: _reload()

## Fill magazines too: used on respawn and by gloves that change the magazine size.
func refill_all() -> void:
	for id in owned: ammo[id] = mag_size(id); reserve[id] = max_reserve(id)

# ---------------------------------------------------------------- frame

## Called by PlayerController at the end of its physics step.
func tick(dt: float) -> void:
	_cool -= dt; _since += dt; _snd_hit -= dt; _trigger -= dt
	swap_t = maxf(0.0, swap_t - dt)
	_bloom = maxf(0.0, _bloom - dt * 3.2); _frenzy -= dt; _pool_t -= dt; _pop_t -= dt; _streak_t -= dt
	_held = _held + dt if _since < 0.2 else 0.0
	_stand = _stand + dt if player.is_on_floor() and Vector2(player.velocity.x, player.velocity.z).length() < 0.4 else 0.0
	_ramp = clampf(_ramp + (dt / 2.5 if _since < 0.2 else -dt * 1.2), 0.0, 1.0)
	for k in _cds: _cds[k] = maxf(0.0, _cds[k] - dt)
	if not _owed.is_empty() and Game.horde: _collect(dt)
	if not _clouds.is_empty(): _drift(dt)
	# Letting go in time cools faster than being vented.
	heat = maxf(0.0, heat - dt * (WeaponData.COOL_VENT if overheated else (WeaponData.COOL_REST if _since > 0.35 else 0.0)))
	if overheated and heat <= WeaponData.COOL_BACK: overheated = false
	_boom_t -= dt; _tag_t -= dt; _guess_t -= dt
	if _guess_t <= 0.0: _guessed = 0  # A turret got there first.
	if _shot_kills > 0: _many(_shot_kills); _shot_kills = 0
	_scan -= dt
	if _scan <= 0.0: _scan = 0.25; _check_refill()
	if not player.can_act() or player.build_mode:
		aim = move_toward(aim, 0.0, dt * 8.0); spin = maxf(0.0, spin - dt * 2.0)
		return
	for s in 4:
		if player.just("slot_%d" % (s + 1)): select(s + 1)
	if player.just("next_item"): _cycle(1)
	if player.just("prev_item"): _cycle(-1)
	if player.just("gadget"): _quick_throw()
	if reloading > 0.0:
		reloading -= dt
		if reloading <= 0.0: _finish_reload()
	if current == 4: _gadget_hand(dt); aim = move_toward(aim, 0.0, dt * 8.0); return
	var w := current_data()
	if w == null: return
	_aim(dt, w)
	if player.just("reload"): _reload()
	_shoot(dt, w)
	# Damage ticks ten times a second, but the jet itself has to be fed every frame.
	if w.mode == "spray" and _since < 1.6 / fire_rate(w) and Game.fx: Game.fx.spray(player.rig.muzzle_pos(), player.aim_dir(), _jet, SPRAY_KIND.get(w.id, &"fire"))

func _aim(dt: float, w: WeaponData) -> void:
	var want := false
	if w.p("alt", "") == "":
		if Settings.get_v("toggle_aim"):
			if player.just("alt_fire"): _aim_on = not _aim_on
			want = _aim_on
		else: want = player.pressed("alt_fire")
	want = want and swap_t <= 0.0 and reloading <= 0.0 and not player.sprinting
	aim = move_toward(aim, 1.0 if want else 0.0, dt / 0.16)

func _cycle(d: int) -> void:
	for k in range(1, 5):
		var s := posmod(current - 1 + d * k, 4) + 1
		if slots[s] != "": select(s); return

func _shoot(dt: float, w: WeaponData) -> void:
	var held := player.pressed("fire")
	if player.just("fire"): _trigger = 0.16
	var id := w.id
	if w.p("spinup") > 0.0:
		var warm := (held or player.pressed("alt_fire")) and reloading <= 0.0 and swap_t <= 0.0
		if warm and spin <= 0.0: Audio.play(&"minigun_spinup", -4.0)
		elif not warm and spin >= 1.0: Audio.play(&"minigun_spindown", -5.0)
		elif warm and spin >= 1.0: Audio.play(&"minigun_spin", -4.0)
		spin = move_toward(spin, 1.0 if warm else 0.0, dt / (float(w.p("spinup")) if warm else 0.9))
	if Beans.now == "foreman":
		if player.just("fire"): Audio.play(&"dry_fire"); Game.hud.toast("The Foreman fires no guns. Stand near your turrets.", Color("ffc93c"))
		_trigger = 0.0; return
	if swap_t > 0.0 or reloading > 0.0: return
	if w.p("alt", "") != "" and player.just("alt_fire") and _cool <= 0.0 and _has_ammo(w): _alt(w); return
	var want := held or _trigger > 0.0 or _burst > 0
	if not want or _cool > 0.0: return
	if not _has_ammo(w):
		_burst = 0
		if w.mag == 0:
			if player.just("fire"): Audio.play(&"dry_fire")
		elif not _reload() and _trigger > 0.0: Audio.play(&"dry_fire"); _trigger = 0.0; _cool = 0.25
		return
	if w.p("spinup") > 0.0 and spin < 1.0: return
	# Holding the trigger is as good as tapping it: nobody should have to hammer a button for an hour.
	var gap := 1.0 / fire_rate(w)
	if w.mode == "burst":
		if _burst <= 0: _burst = int(w.p("burst", 3))
		_burst -= 1
		if _burst == 0: gap *= 2.0
	elif w.fx.has("aimburst"):
		# Aimed: a few quick rounds, then a breath.
		if _salvo <= 0: _salvo = int(w.fx.aimburst.n) if aim > 0.6 else 1
		_salvo -= 1
		if _salvo > 0: gap /= float(w.fx.aimburst.rate)
	_trigger = 0.0
	_cool = maxf(_cool, -dt) + gap
	_fire(w)
	if ammo.get(id, 0) <= 0 and w.mag > 0: _burst = 0

func _has_ammo(w: WeaponData) -> bool: return w.endless or (not overheated if w.mag == 0 else ammo.get(w.id, 0) > 0)

func _alt(w: WeaponData) -> void:
	var n := mini(int(ammo[w.id]), 2 if w.p("alt") == "both_barrels" else 4)
	for k in n: _fire(w, k, n)
	_cool = 1.0 / fire_rate(w) * (1.6 if n > 1 else 1.0)

# ---------------------------------------------------------------- reload and refill

func _reload() -> bool:
	var w := current_data()
	if w == null or w.mag == 0 or reloading > 0.0 or swap_t > 0.0: return false
	var id := w.id
	if ammo.get(id, 0) >= mag_size(id): return false
	if not refilling and reserve.get(id, 0) <= 0:
		if player.just("reload") or _trigger > 0.0:
			if Game.hud: Game.hud.toast("Out of ammo. Refill at the Town Hall, a relay or an ammo crate.", Color("ffc93c"))
		return false
	reload_total = reload_time(id); reloading = reload_total
	player.rig.reload(id, reload_total)
	Audio.play(StringName("reload_" + w.cat), 0.0, clampf(float(RELOAD_LEN.get(w.cat, 1.3)) / reload_total, 0.7, 1.6))
	reload_started.emit(id, reload_total)
	if Boons.plus(&"reload_blast") > 0.0: Net.send_cmd(&"boons", &"cmd_thump", ["reload_blast"])
	return true

func _finish_reload() -> void:
	reloading = 0.0
	var id := current_id(); var need: int = mag_size(id) - int(ammo.get(id, 0))
	if not refilling:
		need = mini(need, int(reserve.get(id, 0)))
		reserve[id] = int(reserve.get(id, 0)) - need
	ammo[id] = int(ammo.get(id, 0)) + need
	Audio.play(&"reload_done", -5.0)

func _check_refill() -> void:
	var was := refilling
	refilling = _in_refill()
	if refilling:
		for id in owned: reserve[id] = max_reserve(id)
		if not was and _since > 1.0: Audio.play(&"ammo", -6.0)
	# Calldowns come with their building: no purchase needed.
	if Game.turrets:
		for pair in [["flare", Game.turrets.has_artillery()], ["orbital", Game.turrets.has_orbital()]]:
			if pair[1] and not pair[0] in gadgets:
				give_gadget(pair[0])
				if Game.hud: Game.hud.toast("%s ready. Press [gadget] to throw." % DB.gadgets[pair[0]].name, Color("ffc93c"))

func _in_refill() -> bool:
	var p := player.global_position
	if Vector2(p.x, p.z).length() < HALL_REFILL: return true
	if Game.build == null: return false
	for b in Game.build.working("ammo"):
		if b.global_position.distance_to(p) < float(b.data.lv("radii", b.level, 8.0)): return true
	for b in Game.build.of_kind("relay"):
		if b.global_position.distance_to(p) < maxf(6.0, float(b.data.p("ammo", 6.0))): return true
	return false

# ---------------------------------------------------------------- firing

## Muzzle flash and tracer color: the gun's own from Mk III, all the way at Mk V.
static func shot_color(w: WeaponData) -> Color:
	var base := Color(FEEL.get(w.id, FEEL.pistol)[6])
	return base if w.mk < 3 else base.lerp(w.glow, 0.6 if w.mk < 5 else 1.0)
static func trace_width(w: WeaponData) -> float:
	return (0.05 + 0.06 * float(HEFT.get(w.id, 0.3)) + 0.009 * (w.mk - 1)) * (0.75 if w.pellets > 1 else 1.0)

func _fire(w: WeaponData, k := 0, n := 1) -> void:
	var id := w.id; var f: Array = FEEL.get(id, FEEL.pistol); var heft: float = HEFT.get(id, 0.3)
	if k == 0: _rested = _since > 1.0; _fresh = _since > 2.0; _last = w.mag > 0 and not w.endless and int(ammo[id]) <= ceili(mag_size(id) * 0.25)
	_since = 0.0
	if w.mag > 0: ammo[id] = maxi(0, int(ammo[id]) - (2 if Boons.tip("flood_gates", id) else 1))
	elif w.heats():
		heat += float(w.p("heat", 0.07))
		if heat >= 1.0: heat = 1.0; overheated = true; Audio.play(&"overheat"); player.rig.vent()
	var left := false
	if w.p("dual", false): _left = not _left; left = _left
	elif n > 1: left = k % 2 == 1
	_nth += 1; _both = n > 1
	player.rig.fire(id, f, left)
	var ads := lerpf(1.0, 0.65, aim); var up := 1.0 + 0.05 * (w.mk - 1)
	player.add_recoil(f[2] * 1.25 * ads * randf_range(0.85, 1.15), f[3] * ads * randf_range(-1.0, 1.0))
	# The gun's own knock on the view, on top of the climb: sideways and random, so a held trigger rattles instead of drifting.
	player.add_punch(Vector2(randf_range(-1.0, 1.0), randf_range(0.2, 1.0)) * (0.12 + f[4] * 4.5) * ads * up * clampf(6.0 / fire_rate(w), 0.35, 1.0))
	if heft >= 0.8 and k == 0: player.add_shake(f[4] * up)
	# Big guns push the whole view back for a moment. Part of the screen shake option, and gentle through a scope.
	if heft >= 0.5 and k == 0: player._kick_fov = maxf(player._kick_fov, (heft - 0.3) * 7.5 * up * float(Settings.get_v("shake")) / zoom_amount())
	if k == 0: _bang(w, heft)
	GameState.stat(player.peer, "shots")
	var muzzle := player.rig.muzzle_pos(left)
	var col := shot_color(w)
	if Game.fx and w.mode != "spray": Game.fx.muzzle(muzzle, player.aim_dir(), f[5] * 0.36 * clampf(20.0 / fire_rate(w), 0.45, 1.0), col)  # Close to the lens: a full-size star, or thirty small ones a second, would blind you.
	match w.mode:
		"spray": _spray(w)
		"lob", "rocket": _launch(w, muzzle, k, n)
		"arc": _arc(w, muzzle)
		_: _hitscan(w, muzzle, col)
	_bloom = minf(1.0, _bloom + 0.22)
	fired.emit(id)

## The gun's own voice is a finished sound. A little snap on top, and only the heavy ones get a chest thump under it.
func _bang(w: WeaponData, heft: float) -> void:
	Audio.play(StringName("fire_" + w.id), 0.5 * (w.mk - 1), Audio.dice.randf_range(0.97, 1.05) - 0.018 * (w.mk - 1))
	if w.mode == "spray" or w.p("spinup") > 0.0: return  # Eighteen snaps a second are a drill, not a gun.
	Audio.play(&"gun_crack", lerpf(-26.0, -17.0, heft), lerpf(1.18, 0.9, heft))
	if heft >= 0.8: Audio.play(&"gun_thump", lerpf(-19.0, -15.0, (heft - 0.8) * 5.0) + 0.6 * (w.mk - 1), 0.85)
	if heft >= 0.8: Audio.play(&"gun_sub", lerpf(-19.0, -13.0, (heft - 0.8) * 5.0) + 0.5 * (w.mk - 1), lerpf(1.15, 0.95, (heft - 0.8) * 5.0))

## The talents at the tips that look at the single shot.
var _rested := false; var _held := 0.0
## The same for cards: a gun that had two seconds of rest, and the last quarter of a magazine. How long we stood still.
var _fresh := false; var _last := false; var _stand := 0.0
func _tip(w: WeaponData, target: int) -> float:
	if _rested and Boons.tip("showdown", w.id): return 5.0
	if _nth % 4 == 0 and Boons.tip("full_power", w.id): return 2.0
	if Boons.tip("point_blank", w.id) and Game.horde: return 1.6 if Game.horde.pos_of(target).distance_to(player.eye_pos()) < 8.0 else 0.7
	return 1.0
func _reach(w: WeaponData) -> float: return w.range * (1.4 if Boons.tip("flood_gates", w.id) else 1.0)
func _dmg(w: WeaponData, target: int, head: bool) -> float:
	var d := w.dmg * damage_mult() * Boons.prey(Game.horde, target) * (3.0 if _nth % 20 == 0 and Talents.has("lucky_shot") else 1.0) * _tip(w, target) * (maxf(1.0, Boons.plus(&"first_shot")) if _fresh else 1.0) * (1.0 + Boons.plus(&"last_rounds") if _last else 1.0)
	if target <= -2: return d * float(w.p("boss_mult", 1.0))  # BigEnemy applies its own weak points.
	return d * w.head * Boons.mult(&"head") if head else d

func _scatter(deg: float) -> Vector3:
	var b := player.aim_basis()
	if deg <= 0.0: return -b.z
	var a := randf() * TAU; var r := tan(deg_to_rad(deg)) * sqrt(randf())
	return (-b.z + b.x * cos(a) * r + b.y * sin(a) * r).normalized()

## Fire does not go through HordeManager.damage, so it takes the daylight along when it is lit.
func _sun() -> float: return Game.horde.hand_fury() if Game.horde else 1.0
## A sleeper pays next to nothing, and the hit marker says so.
func _cheap(id: int) -> bool: return id >= 0 and not Game.horde.awake(id)

## A perk that answers every Nth shot.
func _due(w: WeaponData, perk: String) -> bool: return w.fx.has(perk) and _nth % int(w.fx[perk].every) == 0
func _burst_at(w: WeaponData, tag: String, pts: PackedVector3Array) -> void:
	if not pts.is_empty(): GadgetSystem.cmd(&"cmd_burst", [w.id, tag, pts])

## Like player.ray(), but village walls do not stop it.
func _shot_ray(a: Vector3, b: Vector3) -> Dictionary: return GadgetSystem.shot_ray(player.get_world_3d().direct_space_state, a, b, [player.get_rid()])

func _hitscan(w: WeaponData, muzzle: Vector3, col: Color) -> void:
	var from := player.eye_pos(); var hd := Game.horde
	var pierce := int(w.p("pierce", 0)) + Boons.pierce(w) + roundi(float(w.fx.get("focus", {}).get("pierce", 0)) * _ramp) + (5 if _nth % 4 == 0 and Boons.tip("full_power", w.id) else 0); var rail := w.mode == "rail"; var bore := float(w.p("bore", 0.5)) if rail else float(w.p("bore", 0.12))
	var knock := float(w.p("knock", 0.0)); var frag := float(w.p("pellet_aoe", 0.0))
	var spread := spread_deg(); var fx := Game.fx; var thick := trace_width(w); var heft: float = HEFT.get(w.id, 0.3)
	var emp := int(w.p("nth_aoe", 0)); var emp_at := Vector3.INF
	var bounce := Boons.bounce(w)
	var puffs := 0; var end_at := Vector3.INF; var struck := -1; var heads := PackedVector3Array(); var seen := {}
	var floors := float(w.fx.get("stagger", {}).get("time", 0.0))
	_begin(w)
	for k in w.pellets + Boons.pellets(w):
		var dir := _scatter(spread)
		var end := from + dir * w.range; var wall := {}
		if not rail:
			wall = _shot_ray(from, end)
			if not wall.is_empty(): end = wall.position
		var reach := from.distance_to(end)
		var hits: Array[Dictionary] = []
		if hd: hits = hd.raycast(from, dir, reach, 1 + pierce, bore)
		for h in hits:
			_hit(h.id, _dmg(w, h.id, h.head), h.head, h.part, h.pos, false, dir)
			if knock > 0.0: _shove(h.id, dir, knock * lerpf(1.0, 0.45, h.dist / w.range))
			if floors > 0.0: _batch[h.id].stun = floors
			if h.head: heads.append(h.pos)
			# One thud per zombie, however many pellets it caught.
			if fx and not seen.has(h.id) and seen.size() < 9: seen[h.id] = true; fx.thud(h.pos, dir, DB.tiers[hd.tier[h.id]].color if h.id >= 0 else Color("fff1d0"), clampf(heft * 0.7 + w.volley() / (DB.tiers[hd.tier[h.id]].hp if h.id >= 0 else 2000.0) * 0.35, 0.0, 1.0))
		if not hits.is_empty() and hits.size() > pierce: end = hits[-1].pos
		elif not wall.is_empty() and fx and puffs < 1: puffs += 1; fx.impact(end, Color("d9c7a3"), 3 + int(heft * 6.0))
		# Where perks go off: the last zombie the bullet reached, not the hillside far behind it. A rail's is the middle of its row.
		if end_at == Vector3.INF and not hits.is_empty(): end_at = hits[hits.size() / 2 if rail else -1].pos
		elif end_at == Vector3.INF and not wall.is_empty(): end_at = end
		if struck < 0 and not hits.is_empty(): struck = hits[0].id
		if frag > 0.0 and hd and (not hits.is_empty() or not wall.is_empty()):
			# At the first body, like the EMP: with pierce the pellet itself may end on a hillside far behind.
			var at := end if hits.is_empty() else (hits[0].pos as Vector3)
			for i in hd.in_radius(at, frag, 12):
				if hits.is_empty() or i != hits[0].id: _hit(i, w.dmg * damage_mult() * 0.5, false, "", hd.pos_of(i), true)
			if fx and k % 3 == 0: fx.explosion(at, frag, &"fire")
		if k == 0: emp_at = end if hits.is_empty() else hits[0].pos  # At the first body, however many the bullet goes through.
		if k == 0 and _nth % 10 == 0 and Boons.plus(&"storm_lead") > 0.0 and not hits.is_empty() and hits[0].id >= 0 and hd: _hop(w, hits[0], int(Boons.plus(&"storm_lead")), 6.0)
		if int(w.p("chain", 0)) > 0 and not hits.is_empty() and hits[0].id >= 0 and hd: _hop(w, hits[0])
		if not bounce.is_empty() and not hits.is_empty() and (hits[0].head or not bounce.get("head", false)): _bounce(w, bounce, hits, col, thick)
		if k == 0 and w.fx.has("wake") and hd: _wake(w, from, dir, reach)
		if fx:
			if rail: fx.beam(muzzle, end, col, 0.28 * maxf(1.0, bore * 1.5), 0.35)
			elif w.lasers(): fx.laser(muzzle, end, col, thick * 1.15, LASER)
			else: fx.tracer(muzzle, end, col, thick)
	if w.fx.has("clap") and _both: GadgetSystem.cmd(&"cmd_clap", [w.id, player.global_position, player.aim_dir()])
	var e := {}
	if w.fx.has("ignite"): e.burn = [float(w.fx.ignite.dps) * w.dmg * damage_mult() * _sun(), float(w.fx.ignite.time)]
	if w.p("slow") > 0.0: e.slow = [float(w.p("slow")), float(w.p("slow_time"))]
	if w.p("acid") > 0.0: e.acid = [float(w.p("acid")), float(w.p("acid_time"))]
	Boons.shot_effect(e, w)
	var any_head := not heads.is_empty()
	_after(w, _flush(float(w.p("armor_ignore", 0.0)), e), any_head)
	if emp > 0 and _nth % emp == 0: GadgetSystem.cmd(&"cmd_blast", [w.id, emp_at])
	if any_head and w.fx.has("headboom"): _burst_at(w, "headboom", heads.slice(0, 2))
	if end_at != Vector3.INF and _due(w, "boom"): _burst_at(w, "boom", [end_at])
	if end_at != Vector3.INF and rail and _due(w, "zone"): GadgetSystem.cmd(&"cmd_zone", [w.id, end_at])
	if struck >= 0 and _due(w, "arc"):
		if not hd.alive(struck): struck = _near(end_at, 8.0, {})
		if struck >= 0: GadgetSystem.cmd(&"cmd_fork", [w.id, struck])

## Closest zombie to a point that is not in `used`, or -1.
func _near(p: Vector3, reach: float, used: Dictionary) -> int:
	var hd := Game.horde; var best := -1; var bd := INF
	for i in hd.in_radius(p, reach, 24):
		var d := hd.pos_of(i).distance_squared_to(p)
		if d < bd and not used.has(i): bd = d; best = i
	return best

## Plasma arcs to neighbors at half strength.
func _hop(w: WeaponData, first: Dictionary, n := int(w.p("chain", 1)), reach := float(w.p("chain_range", 4.0))) -> void:
	var hd := Game.horde; var used := {first.id: true}; var p: Vector3 = hd.pos_of(first.id)
	for k in n:
		var i := _near(p, reach, used)
		if i < 0: return
		used[i] = true
		_hit(i, w.dmg * damage_mult() * 0.5, false, "", hd.pos_of(i), true)
		if Game.fx: Game.fx.arc(PackedVector3Array([first.pos, hd.pos_of(i)]), shot_color(w))

func _bounce(w: WeaponData, b: Dictionary, hits: Array[Dictionary], col: Color, thick: float) -> void:
	var hd := Game.horde; var used := {}; var at: Vector3 = hits[-1].pos
	for h in hits: used[h.id] = true
	for k in int(b.n):
		var i := _near(at, float(b.range), used)
		if i < 0: return
		used[i] = true
		var to := hd.pos_of(i) + Vector3.UP * 0.2; var dir := (to - at).normalized()
		_hit(i, w.dmg * damage_mult() * float(b.frac), false, "", to, false, dir)
		if Game.fx and w.lasers(): Game.fx.laser(at, to, col, thick, LASER)
		elif Game.fx: Game.fx.tracer(at, to, col, thick * 1.2)
		if Game.fx: Game.fx.thud(to, dir, DB.tiers[hd.tier[i]].color, 0.3)
		if k == 0: Audio.play_at(&"gun_ricochet", to, -4.0)
		at = to

## The Sniper's shock wave: whoever stood beside the path is hurt a little, thrown aside and stunned.
func _wake(w: WeaponData, from: Vector3, dir: Vector3, reach: float) -> void:
	var hd := Game.horde; var k: Dictionary = w.fx.wake; var side := Vector3(-dir.z, 0, dir.x)
	for h in hd.raycast(from, dir, reach, 48, float(k.r)):
		if h.id < 0 or _batch.has(h.id): continue
		var out := side * signf((hd.pos_of(h.id) - from).dot(side))
		_hit(h.id, w.dmg * damage_mult() * float(k.frac), false, "", h.pos, true, out)
		_batch[h.id].stun = float(k.stun); _batch[h.id].push = Vector2(out.x, out.z) * 9.0
	if Game.fx: Game.fx.beam(from + dir * 2.0 - Vector3.UP * 0.2, from + dir * reach, Color(0.9, 0.95, 1.0), 0.5, 0.11)

func _spray(w: WeaponData) -> void:
	var from := player.eye_pos(); var dir := player.aim_dir(); var hd := Game.horde
	var far := _reach(w); var reach := far
	var wall := _shot_ray(from, from + dir * reach)
	if not wall.is_empty(): reach = maxf(2.0, from.distance_to(wall.position) + 0.8)
	_jet = reach
	if hd: _clouds.append({"w": w, "from": from, "dir": dir, "t": 0.0, "life": CLOUD_LIFE.get(SPRAY_KIND.get(w.id, &"fire"), 0.6), "reach": reach, "far": far, "wet": {}, "pool": randf_range(0.35, 0.95)})

## What a sprayer throws out travels, and only what it reaches gets hurt, when it gets there. Every bite of the gun sends one cloud
## down the jet, as fast as the balls on screen fly (fx_spray), and where it ends the range ends.
const CLOUD_LIFE := {&"fire": 0.62, &"frost": 0.58, &"acid": 0.72}
## How deep a cloud is, as a share of its whole way.
const CLOUD_DEEP := 0.3
var _clouds: Array[Dictionary] = []
var _cloud_t := 0.0
static func cloud_at(c: Dictionary) -> float: return float(c.reach) * (1.0 - pow(1.0 - clampf(float(c.t) / float(c.life), 0.0, 1.0), 1.7))
func _drift(dt: float) -> void:
	if Game.horde == null: _clouds.clear(); return
	_cloud_t += dt
	for c in _clouds: c.t += dt
	# All clouds of one gun bite together, as often as it fires: more orders than that the host would not take.
	var w: WeaponData = _clouds[0].w
	if _cloud_t < 1.0 / fire_rate(w) - 0.001: return
	_cloud_t = 0.0
	var hd := Game.horde; _begin(w)
	for c in _clouds:
		if c.w != w: continue
		var from: Vector3 = c.from; var dir: Vector3 = c.dir; var flat := Vector2(dir.x, dir.z).length(); var front := cloud_at(c); var back := front - float(c.far) * CLOUD_DEEP
		for i in hd.in_cone(from, dir, front * maxf(flat, 0.15) + 0.5, w.spread):
			# One bite a body for each cloud, and one a body at a time. Behind the cloud there is nothing left to burn.
			if c.wet.size() >= w.soaks() or c.wet.has(i) or _batch.has(i): continue
			var at := hd.pos_of(i); var girth: float = hd.big(i).radius if i <= -2 else 0.4; var d := Vector2(at.x - from.x, at.z - from.z).length()
			if d + girth < back: continue
			# Over their heads is over their heads.
			var high: float = 6.0 if i <= -2 else 1.0
			if absf(from.y + dir.y * d / maxf(flat, 0.15) - at.y - high * 0.8) > high + 0.6 + d * tan(deg_to_rad(w.spread)): continue
			c.wet[i] = true
			# Hottest at the nozzle, half as much at the end of the jet.
			_hit(i, _dmg(w, i, false) * lerpf(1.0, 0.5, clampf(d / float(c.far), 0.0, 1.0)), false, "", at, true, dir)
	var e := {}
	if w.p("burn") > 0.0: e.burn = [float(w.p("burn")) * damage_mult() * _sun(), float(w.p("burn_time"))]
	if w.p("slow") > 0.0: e.slow = [float(w.p("slow")), float(w.p("slow_time"))]
	if w.p("acid") > 0.0: e.acid = [float(w.p("acid")), float(w.p("acid_time"))]
	Boons.linger(e)
	if w.fx.has("freeze"): e.stun = float(w.fx.freeze.time)
	_after(w, _flush(0.0, e), false)
	for c in _clouds:
		if w.fx.has("zone") and _pool_t <= 0.0 and c.w == w and cloud_at(c) >= float(c.reach) * float(c.pool):
			_pool_t = float(w.fx.zone.every); c.pool = 9.0
			GadgetSystem.cmd(&"cmd_zone", [w.id, c.from + Vector3(c.dir.x, 0, c.dir.z).normalized() * cloud_at(c) - Vector3.UP * 1.5])
	_clouds = _clouds.filter(func(c: Dictionary) -> bool: return c.t < c.life)

func _launch(w: WeaponData, muzzle: Vector3, k: int, n: int) -> void:
	var from := player.eye_pos(); var dir := _scatter(w.spread + (1.1 if n > 1 else 0.0))
	# Leave from the barrel but converge on the crosshair.
	var start := from + (muzzle - from).limit_length(0.9)
	if not _shot_ray(from, start).is_empty(): start = from
	var far := from + dir * 40.0
	var hit := _shot_ray(from, from + dir * w.range)
	if not hit.is_empty(): far = hit.position
	if Game.horde:
		var z := Game.horde.raycast(from, dir, from.distance_to(far), 1, 0.5)
		if not z.is_empty(): far = z[0].pos
	var v := (far - start).normalized() if far.distance_to(start) > 3.0 else dir
	v *= float(w.p("proj_speed", 40.0))
	if w.mode == "lob": v += Vector3.UP * 3.0
	GadgetSystem.cmd(&"cmd_launch", [w.id, start, v, 0.07 * k])

func _arc(w: WeaponData, muzzle: Vector3) -> void:
	var from := player.eye_pos(); var dir := player.aim_dir(); var hd := Game.horde; var col := shot_color(w)
	var wall := _shot_ray(from, from + dir * w.range)
	var reach := w.range if wall.is_empty() else from.distance_to(wall.position)
	var first := -1
	if hd:
		var hits := hd.raycast(from, dir, reach, 1, 0.9)
		if not hits.is_empty(): first = hits[0].id
		else:
			# Generous lock: anything within a narrow cone that is not behind a wall.
			var bd := INF
			for i in hd.in_cone(player.global_position, dir, reach, 7.0):
				var d := hd.pos_of(i).distance_squared_to(from)
				if d < bd: bd = d; first = i
	if first == -1:
		if Game.fx: Game.fx.arc(PackedVector3Array([muzzle, from + dir * minf(reach, 14.0)]), col)
		return
	var start := hd.pos_of(first)
	GadgetSystem.cmd(&"cmd_chain", [first, w.id])
	if Game.fx:
		var pts := PackedVector3Array([muzzle])
		if GadgetSystem.last_chain.is_empty(): pts.append(start)
		else: pts.append_array(GadgetSystem.last_chain)
		Game.fx.arc(pts, col)
		for p in pts.slice(1, 10): Game.fx.thud(p, Vector3.DOWN, Color("bfeaff"), 0.35)
	_feedback(maxi(GadgetSystem.last_kills, 0 if hd.alive(first) else 1), false, false)

# ---------------------------------------------------------------- damage batching

## Who is firing the batch: decides how hard it lands. Null for the wrench.
var _bw: WeaponData
func _begin(w: WeaponData = null) -> void: _batch = {}; _numbers = 0; _bw = w

## Collect one hit. Pellets on the same zombie are summed so the host sees one entry.
func _hit(id: int, amount: float, head: bool, part: String, pos: Vector3, quiet := false, dir := Vector3.ZERO) -> void:
	var b: Dictionary = _batch.get(id, {})
	if b.is_empty(): _batch[id] = {"a": amount, "h": head, "part": part, "pos": pos, "push": Vector2.ZERO, "q": quiet, "dir": dir, "stun": 0.0}
	else: b.a += amount; b.h = b.h or head; b.q = b.q and quiet

func _shove(id: int, dir: Vector3, power: float) -> void:
	if not _batch.has(id): return
	var b: Dictionary = _batch[id]
	b.push = (b.push + Vector2(dir.x, dir.z).normalized() * power * 0.5).limit_length(power * 1.6)

## [x, z, lift, stun] for one hit. Weight times how much of the zombie's health it took, shared out over the fire rate:
## a sniper round throws a Shambler over its friends, a minigun leans on the crowd.
func _jolt_of(b: Dictionary, share: float, lethal: bool) -> Array:
	var push: Vector2 = b.push * Boons.mult(&"knock"); var dir: Vector3 = b.dir
	if _bw == null or _bw.mode == "spray" or dir == Vector3.ZERO: return [push.x, push.y, 0.0, b.stun]
	var heft: float = HEFT.get(_bw.id, 0.3); var calm := clampf(4.0 / fire_rate(_bw), 0.18, 1.0); var hard := minf(share, 1.3)
	push += Vector2(dir.x, dir.z).normalized() * heft * (3.0 + 9.0 * hard) * calm * (1.6 if lethal else 1.0) * Boons.mult(&"knock")
	var lift := heft * (0.3 + 0.55 * hard) if heft >= 0.4 and (lethal or share > 0.35) else 0.0
	var stun := clampf(0.07 + 0.4 * hard * heft, 0.0, 0.4) * calm if heft >= 0.4 and share >= 0.08 else 0.0
	return [push.x, push.y, lift, maxf(stun, b.stun)]

## Sends the batch. Returns who died of it: [{pos, dir, tier, over}]. On a client that is a guess, right nearly always.
func _flush(ignore: float, effect: Dictionary) -> Array[Dictionary]:
	var dead: Array[Dictionary] = []
	if _batch.is_empty() or Game.horde == null: return dead
	var hd := Game.horde; var host := Net.is_host()
	var ids := PackedInt32Array(); var amounts := PackedFloat32Array(); var flags := PackedInt32Array(); var parts := PackedStringArray(); var jolts := PackedFloat32Array()
	var kills := 0; var head := false; var armor := false; var cheap := false
	for id: int in _batch:
		var b: Dictionary = _batch[id]
		if not hd.alive(id): continue
		var fl := HordeManager.HEAD if b.h else 0; var ar := 0.0; var full := 1e9; var left := 1e9
		if id >= 0:
			ar = hd.armor_from(id, player.global_position); full = DB.tiers[hd.tier[id]].hp; left = hd.hp[id]
			if ar > 0.0 and ignore < 0.5: armor = true
			if hd.acid_t[id] > 0.0: ar *= 1.0 - hd.acid_v[id]
		# What it will really take: shield, soft belly and daylight included. That is also the number shown.
		var real: float = b.a * (1.0 - ar * (1.0 - ignore)) * hd.hand_fury()
		if id >= 0 and hd.tier[id] == 4 and b.part == "belly": real *= float(DB.tiers[4].p("belly_mult", 2.0))
		if id >= 0 and hd.elite(id) and Game.elites: real = minf(real, Game.elites.bite(id))
		var lethal := real >= left; var dozed := lethal and _cheap(id)
		var j := _jolt_of(b, real / full, lethal)
		head = head or b.h
		if host:
			GameState.stat(player.peer, "damage", b.a)
			if b.h: GameState.stat(player.peer, "headshots")
		var show: bool = _numbers < (4 if b.q else 10)
		# A boss: hide, weak spots and its limits decide, so the number comes after the blow, from the host. See big_number().
		if id <= -2: _big_at[id] = b.pos
		elif show and Settings.get_v("damage_numbers") and Game.fx: _numbers += 1; Game.fx.damage_number(b.pos, real, b.h)
		if host:
			if effect.has("burn"): hd.burn(id, effect.burn[0], effect.burn[1])
			if effect.has("slow"): hd.slow(id, effect.slow[0], effect.slow[1])
			if effect.has("acid"): hd.acid(id, effect.acid[0], effect.acid[1])
			hd.jolt(id, j[0], j[1], j[2], maxf(j[3], float(effect.get("stun", 0.0))))
			var boss := hd.big(id) if id <= -2 else null; var weak: bool = boss != null and boss.exposed(b.part)
			lethal = hd.damage(id, b.a, fl, HordeManager.Src.PLAYER, player.peer, ignore, b.part)
			if boss: big_number(id, boss.took, weak)
		else:
			ids.append(id); amounts.append(b.a); flags.append(fl); parts.append(b.part)
			for v: float in j: jolts.append(v)
			# Health never travels, so a client keeps its own count of what it dealt. Without it only one-shot kills would feed
			# the kill perks. A body it counts as dead waits for the host's word and is not counted twice.
			if id >= 0:
				if effect.has("slow") and effect.slow[0] >= 0.5: real *= 1.35
				lethal = real >= left; hd.hp[id] = 1e9 if lethal else left - real
				if lethal: _owed.erase(id)
				else: _owed[id] = {"t": 0.35, "w": _bw, "dir": b.dir, "tier": hd.tier[id]}
		if lethal:
			kills += 1
			if dozed:
				cheap = true
				if _tag_t <= 0.0: _tags = 0
				if _tags < 3 and Game.fx: _tags += 1; _tag_t = 1.5; Game.fx.text(b.pos + Vector3.UP * 0.6, "%d%%" % roundi(HordeManager.SLEEPER_PAY * 100.0), Color("b9b2a6"))
			if id >= 0: dead.append({"pos": b.pos, "dir": b.dir, "tier": hd.tier[id], "over": (real - left) / full})
	if not host and not ids.is_empty():
		var e := effect.duplicate(); e.jolts = jolts
		Net.send_cmd(&"horde", &"cmd_hits", [ids, amounts, flags, ignore, parts, e])
	_feedback(kills, head, armor, cheap)
	_batch = {}
	return dead

## Where this player last hit each big one.
var _big_at := {}
var _dull_ms := 0
signal big_hit(amount: float, weak: bool)
func big_number(id: int, amount: float, weak: bool) -> void:
	big_hit.emit(amount, weak)
	if amount <= 0.0 and Time.get_ticks_msec() > _dull_ms and Game.horde:
		var b := Game.horde.big(id) as Colossus
		if b and not b.dead and not b.held() and not b.notices(player.global_position):
			_dull_ms = Time.get_ticks_msec() + 7000; Audio.play(&"hit_armor", 2.0, 0.7)
			if Game.hud: Game.hud.toast("No damage from out here. Step into the light in front of him", Color("#ffc93c"))
	if amount > 0.0 and _big_at.has(id) and Game.fx: Game.fx.damage_number(_big_at[id], amount, weak)

## Client: zombies just hit that the host reports dead before this machine counted them out, e.g. a turret had helped.
var _owed := {}
func _collect(dt: float) -> void:
	var hd := Game.horde; var dead: Array[Dictionary] = []; var w: WeaponData = null
	for id: int in _owed.keys():
		var o: Dictionary = _owed[id]; o.t -= dt
		if hd.live[id] == 1 and o.t > 0.0: continue
		_owed.erase(id)
		if hd.live[id] == 0 and hd.last_hit[id] == player.peer and o.w != null: w = o.w; dead.append({"pos": hd.pos_of(id), "dir": o.dir, "tier": o.tier, "over": 0.0})
	if w == null or w.id != current_id(): return
	_after(w, dead, false)  # confirmed() has shown them.

## What kills give back, and how messy they look.
func _after(w: WeaponData, dead: Array[Dictionary], head: bool) -> void:
	var back: Dictionary = w.fx.get("refund", {})
	var n := (1 if head else 0) if back.get("head", false) else dead.size()
	if back.get("shot", false):  # Once per pull: both barrels are one.
		n = 0 if _gave == Engine.get_physics_frames() else mini(n, 1)
		if n > 0: _gave = Engine.get_physics_frames()
	if not back.is_empty() and n > 0 and w.mag > 0:
		var was := int(ammo.get(w.id, 0)); ammo[w.id] = mini(mag_size(w.id), was + int(back.rounds) * n)
		if ammo[w.id] > was: Audio.play(&"ammo", -12.0, 1.3)
	if dead.is_empty(): return
	if w.fx.has("frenzy"): _frenzy = float(w.fx.frenzy.time)
	var heft: float = HEFT.get(w.id, 0.3); var shown := 0
	for d in dead:
		var power := clampf(heft * 0.55 + float(d.over) * 0.25, 0.0, 1.0)
		if Game.fx and power > 0.12 and shown < 10 and w.mode != "spray": shown += 1; Game.fx.overkill(d.tier, d.pos, d.dir, power)
	if w.fx.has("killboom") and _pop_t <= 0.0:
		_pop_t = 0.07
		var pts := PackedVector3Array()
		for d in dead.slice(0, int(w.fx.killboom.max)): pts.append(d.pos)
		_burst_at(w, "killboom", pts)

func _feedback(kills: int, head: bool, armor: bool, cheap := false) -> void:
	if Game.hud: Game.hud.hitmarker(kills > 0, head, kills, cheap)
	if kills > 0:
		var back := Boons.plus(&"kill_heal") + (Beans.COFFEE_HEAL if Beans.now == "coffee" else 0.0)
		if back > 0.0: player.heal(back * mini(kills, 5))
		if not Net.is_host(): _guessed += kills; _guess_t = 1.0
		_shot_kills += kills
		# A dry tick for every kill, climbing while they keep falling. Every so many the climb is crowned with a note of its own.
		var was := _streak if _streak_t > 0.0 else 0
		_streak = was + kills; _streak_t = 0.7
		Audio.play(&"kill_confirm", -6.0 if head else -8.0, 0.749 if cheap else pow(2.0, Audio.TICKS[clampi((_streak - 1) / 2, 0, 5)] / 12.0))
		for k in range(STREAKS.size() - 1, -1, -1):
			if was < STREAKS[k] and _streak >= STREAKS[k]: Audio.play(&"kill_streak", -5.0, pow(2.0, [0, 2, 4, 7, 9, 12][k] / 12.0)); break
	if _snd_hit > 0.0 and kills == 0: return
	_snd_hit = 0.045
	Audio.play(&"hit_head" if head else (&"hit_armor" if armor else &"hit_flesh"), -4.0, Audio.dice.randf_range(0.99, 1.01))

## Kills of ours that did not come through _flush: shells, rockets, frags, blasts and lightning.
func blast_kills(kills: int) -> void: if kills > 0: _feedback(kills, false, false)
## Client: the host counted n of our kills. Whatever this machine had not seen coming is shown now.
func confirmed(n: int) -> void:
	var more := maxi(0, n - _guessed); _guessed = maxi(0, _guessed - n)
	if more > 0: _feedback(more, false, false); _guessed = maxi(0, _guessed - more)

## One shot, many zombies: deeper, louder and further into the shoulder the more there were.
func _many(n: int) -> void:
	if n < MANY or _boom_t > 0.0: return
	_boom_t = 0.12
	var k := clampf(log(n / float(MANY)) / log(12.0), 0.0, 1.0)
	Audio.play(&"kill_crowd", lerpf(-9.0, -1.0, k), lerpf(1.2, 0.85, k))
	if n >= LOTS: Audio.play(&"gun_sub", lerpf(-7.0, 0.0, k), 0.9)
	player.add_punch(Vector2(randf_range(-0.5, 0.5), 1.0) * lerpf(0.5, 1.8, k)); player.add_shake(lerpf(0.12, 0.42, k))
	Pad.rumble(0.3 + 0.4 * k, 0.3 + 0.6 * k, 0.1 + 0.15 * k)

# ---------------------------------------------------------------- gadgets

func _gadget_hand(dt: float) -> void:
	var id := current_id()
	if id == "wrench": _wrench(dt); return
	if player.just("fire") and swap_t <= 0.0: throw(id)

## G: throw without leaving your gun. Falls back to the first gadget that is ready.
func _quick_throw() -> void:
	var id: String = slots[4] if slots[4] != "wrench" else _last_throw
	if not gadget_ready(id):
		for g in gadgets:
			if g != "wrench" and gadget_ready(g): id = g; break
	if id == "" or id == "wrench":
		if Game.hud: Game.hud.toast("No gadgets yet. The Armory sells them.")
		return
	throw(id)

func throw(id: String) -> bool:
	if not id in gadgets or not player.can_act(): return false
	if gadget_cd(id) > 0.0: Audio.play(&"dry_fire", -6.0); return false
	# The host would ignore a marker with nothing left to answer it. Say so instead of eating the cooldown.
	if Game.gadgets and not Game.gadgets._unlocked(id):
		Audio.play(&"dry_fire", -6.0)
		if Game.hud: Game.hud.toast("Build first: %s" % DB.building(DB.gadgets[id].needs).name, Color("ff9a5c"))
		return false
	_cds[id] = float(DB.gadgets[id].cd) * Boons.mult(&"gadget_wait"); _last_throw = id
	var dir := player.aim_dir()
	var from := player.eye_pos() + dir * 0.5 - Vector3.UP * 0.12
	if not player.ray(player.eye_pos(), from).is_empty(): from = player.eye_pos()
	var v := dir * (8.0 if id == "cryomine" else 19.0) + Vector3.UP * 3.4 + Vector3(player.velocity.x, 0, player.velocity.z) * 0.5
	GadgetSystem.cmd(&"cmd_gadget", [id, from, v])
	player.rig.toss(id); Audio.play(&"throw")
	return true

func _wrench(dt: float) -> void:
	_wrench_t -= dt
	if not (player.pressed("fire") or player.pressed("reload")) or swap_t > 0.0 or _wrench_t > 0.0: return
	_wrench_t = BuildSystem.WRENCH_EVERY; _since = 0.0
	player.rig.wrench_swing()
	var b := player.aimed_building(5.5)
	if b:
		if b.hp < b.max_hp():
			Net.send_cmd(&"build", &"cmd_wrench", [b.uid])
			Audio.play(&"wrench", -3.0, Audio.dice.randf_range(0.94, 1.08))
			if Game.fx: Game.fx.impact(player.eye_pos() + player.aim_dir() * 1.8, Color("8fd14f"), 4)
		else: Audio.play(&"wrench", -9.0, 1.2)
		return
	# Nothing to fix: bonk. A last resort, not a weapon.
	if Game.horde == null: return
	_begin()
	var n := 0
	for i in Game.horde.in_cone(player.global_position, player.aim_dir(), 2.6, 40.0):
		_hit(i, 10.0, false, "", Game.horde.pos_of(i), false, player.aim_dir()); _shove(i, player.aim_dir(), 6.0); n += 1
		if n >= 3: break
	_flush(0.0, {})
