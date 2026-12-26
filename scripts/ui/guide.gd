class_name Guide extends HudPart
## The first steps: one thing to do at a time, ticked off by playing and drawn big at the top by HudSteps. Holding H skips them.
## Every step can be done at once with what a new player has: 220 gold buys a Watchtower (110), and with the gold of ten
## zombeans on top the first gun (180). What is done already is skipped.
## Rules that only matter later are TIPS: one card on the left, once per player, the first time the rule bites.
## "ring" is the wording for the map where they come from every side. "id" is the step's fixed name.
const STEPS: Array[Dictionary] = [{"id": "siren", "g": "horn"}, {"id": "shoot", "g": "zed"}, {"id": "turret", "g": "cat5"}, {"id": "gun", "g": "bag"}, {"id": "loud", "g": "horn"}]
const FLAG := "steps_done"
## These steps have been on this player's screen; "step_<id>" says which of them they have done, in whatever game that was.
const BEGUN := "steps_begun"
const FIRST_DIAL := 10
const LOUD := 30
const SHOTS := 10
## Kills in a run after which nobody needs to be told to shoot.
const GOING := 100
## The first one whose moment has come goes first.
const TIPS := [
	{"id": "stop", "t": "Too many of them?", "d": "[siren_cut] is the emergency stop. It works anywhere, any time.", "pad": "Hold [siren_console]: emergency stop. It works anywhere, any time.", "g": "horn_off"},
	{"id": "sleep", "t": "They are asleep", "d": "Go outside and they wake. From inside they pay 20%.", "g": "bean_down"},
	{"id": "edge", "t": "You are outside", "d": "The further you go, the more of them come. Up to +50%.", "g": "warn"},
	{"id": "pistol", "t": "Gun empty?", "d": "Pistols never run dry: [slot_2]", "pad": "Pistols never run dry: [next_item]", "g": "sidearm"},
	{"id": "bounty", "t": "Keep the bounty going", "d": "Every kill within 1.5 seconds of the last one is worth more experience. Levels make you hit harder.", "g": "star"},
	{"id": "mark", "t": "Make your gun stronger", "d": "At the Armory. Every mark (Mk) hits harder.", "g": "up"},
	{"id": "walls", "t": "Walls hold them back", "d": "[build_mode], then Walls. Put a few in front of your turrets.", "g": "cat4"},
	{"id": "ammo", "t": "Running low", "d": "Refill in the ring of an ammo crate or at the Town Hall.", "g": "bag"},
]
## A tip stays this long, also when you did it at once.
const TIP_LEAST := 5.0
const TIP_MOST := 11.0
var step := 0
var off := false
## The last word after the last step: seconds left.
var bye := 0.0
var _done := 0.0
var _base := 0.0
var _begun := false
var _spot := Vector3.INF; var _spot_t := 0.0
var _s := Vector2.ZERO
var _tip := {}; var _tip_t := 0.0; var _rest := 6.0; var _look := 0.0
## Off for bots and for tests that do not ask for them: a card that pops up changes what else is on screen.
var tips := not Game.automated() or Game.flag("tips")
## Tests see the first steps only when they ask: --steps, or this before the world is built.
static var asked := false
static func allowed() -> bool: return not Game.flag("bot") and (not Game.automated() or Game.flag("steps") or asked)
## Played before: went through the steps or sent them away, or won any run. "Show again" in the settings beats that.
## Whoever lost in the middle of them gets the rest in the next game. A loss without them is from before they existed.
static func knows() -> bool:
	if Records.flag(FLAG): return true
	if Records.flag("steps_again"): return false
	return not Records._data().runs.is_empty() or not Records.flag(BEGUN) and not (Records._data().get("furthest", {}) as Dictionary).is_empty()
static func did(what: String) -> bool: return Records.flag("step_" + what)
## As if this player had never seen them.
static func forget() -> void:
	Records.set_flag(FLAG, false); Records.set_flag(BEGUN, false)
	for t in STEPS: Records.set_flag("step_" + String(t.id), false)

func _ready() -> void: off = knows() or not allowed(); name = "Guide"; add_to_group(RunSave.GROUP)
func save_state() -> Dictionary: return {"at": "" if off or step >= STEPS.size() else String(STEPS[step].id), "_base": _base}
## A continued run goes on at the step it was at. Was it through, or is the save from before these steps, it does not start them
## again, unless the player asked for them in the settings.
func save_apply(s: Dictionary) -> void:
	if off: return
	var k := STEPS.find_custom(func(t: Dictionary) -> bool: return t.id == str(s.get("at", "")))
	if k >= 0: step = k; _base = float(s.get("_base", 0.0)); _begun = true
	else: off = not Records.flag("steps_again")
## Holding H puts away what is up: a tip, or the first steps.
func skip() -> void:
	if tip_on(): _tip_t = TIP_MOST; return
	bye = 0.0
	if off: return
	off = true; Records.set_flag(FLAG, true); Records.set_flag("steps_again", false)
## "Show again" in the settings: from the first step, tips included. Works from the title as well.
static func again() -> void:
	forget(); Records.set_flag("steps_again", true)
	for t: Dictionary in TIPS: Records.set_flag("tip_" + String(t.id), false)
	if Game.hud and Game.hud.guide: var g := Game.hud.guide; g.step = 0; g._done = 0.0; g._begun = false; g.off = false
func tip_on() -> bool: return not _tip.is_empty()
## Something to skip on screen?
func up() -> bool: return not off or tip_on()
## The first steps are on, or saying goodbye: side goals and news about them wait.
func busy() -> bool: return not off or bye > 0.0
func id() -> String: return STEPS[step].id if step < STEPS.size() else ""
## How far the cards below have to move down.
func push() -> float: return maxf(0.0, position.y + _height() - 290.0) * clampf(_s.x, 0.0, 1.0) if visible else 0.0

# ---------------------------------------------------------------- first steps

## Kills by this player. Alone everything counts.
func _kills() -> float: return float(GameState.kills) if Net.player_count() <= 1 else float(GameState.stats.get(Net.my_id(), {}).get("kills", 0.0))
## The host may keep the dial to himself.
static func may_dial() -> bool: return not Net.online or Net.is_host() or str(Net.lobby.get("dial", "all")) != "host"
## Is it done? fresh: the step has not been shown yet, so whatever stands in the village counts, whoever built it.
func _met(what: String, fresh: bool) -> bool:
	var s := Game.siren; var b := Game.build; var p := Game.player
	match what:
		"siren": return s == null or s.volume >= FIRST_DIAL or not may_dial()
		"shoot": return Beans.now == "foreman" or GameState.kills >= GOING if fresh else _kills() - _base >= SHOTS
		"turret": return b == null or Beans.now == "lone" or b.of_kind("turret").any(func(x: Building) -> bool: return fresh or Net.player_count() <= 1 or x.owner_peer == Net.my_id())
		"gun": return p == null or Beans.now == "foreman" or p.weapons == null or p.weapons.owned.size() > 1 or b == null or b.of_kind("armory").is_empty()
		"loud": return s == null or s.volume >= LOUD or not may_dial()
	return true
func _next() -> void:
	while step < STEPS.size() and (did(STEPS[step].id) or _met(STEPS[step].id, true)): step += 1
	_base = _kills(); _done = 0.0; _spot = Vector3.INF

func _walk(dt: float) -> void:
	bye = maxf(0.0, bye - dt)
	if off or not GameState.active() or Game.player == null or RunSave.loading or not Net.synced and Net.online: return
	if GameState.phase == GameState.Phase.BOSS: skip(); return
	if not _begun:
		_begun = true; _next()
		# Came into a game that needs none of it: nothing to say, and nothing learnt either.
		if step >= STEPS.size(): off = true
		elif not Records.flag(BEGUN): Records.set_flag(BEGUN, true)
		return
	if _done > 0.0:
		_done += dt
		if _done > 1.3: step += 1; _next()
		if step >= STEPS.size(): skip(); bye = 6.0
	elif step >= STEPS.size(): skip()
	elif _met(STEPS[step].id, false): _done = 0.01; Records.set_flag("step_" + id(), true); Audio.ui(&"ui_unlock")
	if id() == "turret" and Game.player.build_mode: _find_spot(dt)

## The cheapest gun for gold alone that is not owned yet.
static func first_gun() -> WeaponData:
	var best: WeaponData = null
	for w: WeaponData in DB.weapons.values():
		var c := w.cost
		if int(c.get("usd", 0)) <= 0 or c.keys().any(func(k: String) -> bool: return k != "usd" and int(c[k]) > 0) or w.id in Game.player.weapons.owned: continue
		if best == null or int(c.usd) < int(best.cost.usd): best = w
	return best
## A free place for a turret in front of the player, or beside the road up the canyon.
func _find_spot(dt: float) -> void:
	_spot_t -= dt
	if _spot_t > 0.0: return
	_spot_t = 0.4; var b := Game.build; var p := Game.player; var want := "watchtower"
	if _spot != Vector3.INF and b.why_not(want, _spot, 0) == "": return
	var out := Vector3(0, 0, -1) if Terrain.canyon() else b.outward(p.global_position); var from := p.global_position + out * 7.0; _spot = Vector3.INF
	if Terrain.canyon(): from = Vector3(clampf(from.x, -12.0, 12.0), 0, clampf(from.z, b.front() + 6.0, -14.0))
	for k in 60:
		var a := k * 2.4; var q := b.snap(from + Vector3(cos(a), 0, sin(a)) * k * 0.25, want, 0)
		if b.why_not(want, q, 0) == "": _spot = q; return

## Over the nearest zombean, INF for none. Looked up five times a second.
var _near := -1; var _near_at := 0
func _target() -> Vector3:
	var h := Game.horde; var t := Time.get_ticks_msec()
	if h == null: return Vector3.INF
	if t - _near_at > 200 or not h.alive(_near): _near_at = t; _near = h.find_target(Game.player.global_position, 200.0)
	return h.pos_of(_near) + Vector3.UP * 2.4 if h.alive(_near) else Vector3.INF

## The nearest gold on the ground, INF for none, and how much lies there. Zombeans fall far out, and what they drop stays there.
var _lies := 0.0; var _gold := Vector3.INF; var _gold_at := -1000
func _coins() -> Vector3:
	var l := Game.loot; var t := Time.get_ticks_msec()
	if l == null or t - _gold_at < 300: return _gold
	_gold_at = t; _lies = 0.0; _gold = Vector3.INF; var from := Game.player.global_position
	for i in LootManager.MAX:
		if l.state[i] != LootManager.REST or l.res[i] != 0: continue
		_lies += l.amount[i]
		if _gold == Vector3.INF or from.distance_squared_to(l.pos[i]) < from.distance_squared_to(_gold): _gold = l.pos[i]
	if _gold != Vector3.INF: _gold += Vector3.UP * 0.9
	return _gold

## What to show right now: {g, t: the line, key: action or raw key drawn behind it, d: small line, n, of: progress, at: place in the world, far: also when it is out of view}
func now() -> Dictionary:
	if bye > 0.0: return {"g": "crown", "t": "You know it all!", "d": "Kill %s zombeans. Keep the Town Hall standing." % UI.commas(GameState.goal)}
	if off or not _begun or step >= STEPS.size() or not GameState.active(): return {}
	var h := Game.hud; var p := Game.player; var s := Game.siren; var on := h.screen_name; var what := id()
	if p.downed or not on in ["", "siren", "armory"]: return {}
	if _done > 0.0: return {"g": "check", "t": {"siren": "They heard you!", "shoot": "Good shooting!", "turret": "It shoots for you now!", "gun": "Nice gun!", "loud": "Here they come!"}[what], "d": "", "ok": true}
	if what == "shoot" and s.volume == 0 and may_dial(): what = "siren"
	# In the wrong place for this step: the way out first.
	if on == "siren" and not what in ["siren", "loud"]: return {"g": "horn", "t": "Close the Siren", "key": "siren_console", "d": "They are on their way."}
	if on == "armory" and what != "gun": return {"g": "bag", "t": "Close the Armory", "key": "B" if Pad.active else "pause", "d": "Back to the zombeans."}
	if p.build_mode and what != "turret": return {"g": "hammer", "t": "Stop building", "key": "dash" if Pad.active else "build_mode" if p.menu_open() else "alt_fire", "d": "Then you can shoot again."}
	match what:
		"siren": return _dial(FIRST_DIAL, "Ring the Siren", "It calls zombeans. Kill %s to win." % UI.commas(GameState.goal))
		"loud": return _dial(LOUD, "Turn the Siren up", "Louder means more zombeans and more gold.")
		"shoot":
			var out := {"g": "zed", "t": "Shoot the zombeans", "key": "fire", "d": "Aim for the head.", "n": int(minf(SHOTS, _kills() - _base)), "of": SHOTS, "far": true}
			out.at = _target()
			if out.at == Vector3.INF or p.global_position.distance_to(out.at) > 45.0: out.d = "They are on their way. Get ready."
			return out
		"turret":
			var price := int(Game.build.price("watchtower").usd); var d := DB.building(p.build_id) if p.build_mode and p.build_id != "" else null
			if Economy.bank.usd < price: return _save(price, "%d gold buys a turret." % price)
			if d == null: return {"g": "cat5", "t": "Build a turret", "key": "build_mode", "d": "It shoots for you. You have the gold."}
			if d.kind != "turret": return {"g": "cat5", "t": "Pick Turrets", "key": "tab_next" if Pad.active else "5", "d": "They shoot for you."}
			if not Economy.can_afford(Game.build.price(p.build_id)): return {"g": "cat5", "t": "Pick the Watchtower", "key": "build_prev" if Pad.active else "next_item", "d": "You have the gold for that one."}
			if p.picking: return {"g": "cat5", "t": "Pick the %s" % d.name, "d": "Click it on the shelf."}
			return {"g": "cat5", "t": "Place your turret", "key": "fire", "d": "Beside the road, where they come." if Terrain.canyon() else "On free ground, near the Town Hall.", "at": _spot + Vector3.UP * 1.2 if _spot != Vector3.INF else Vector3.INF, "far": true}
		"gun":
			var w := first_gun(); var arm: Building = Game.build.of_kind("armory")[0] if not Game.build.of_kind("armory").is_empty() else null
			if w == null or arm == null: return {}
			if on == "armory": return {"g": "bag", "t": "Buy a gun", "d": "Pick one you can pay for, then Buy and equip."} if Economy.can_afford(w.cost) else {"g": "bag", "t": "Close the Armory", "key": "B" if Pad.active else "pause", "d": "You need %d gold for the first gun." % int(w.cost.usd)}
			if not Economy.can_afford(w.cost): return _save(int(w.cost.usd), "%d gold buys a better gun." % int(w.cost.usd))
			var out := {"g": "bag", "t": "Buy a gun at the Armory", "d": "Follow the arrow. You have the gold.", "at": arm.center() + Vector3.UP * (arm.height() * 0.5 + 1.0), "far": true}
			if p._target.get("kind", "") == "armory": out.t = "Open the Armory"; out.key = "interact"; out.d = "A better gun waits inside."
			return out
	return {}
func _dial(to: int, t: String, d: String) -> Dictionary:
	if Game.hud.screen_name == "siren":
		# Turned far enough: nobody hears it before it is set.
		var con := Game.hud.screen as SirenConsole
		if con and con.drafted() and con._now() >= to: return {"g": "horn", "t": "Press Set it!", "key": con._set_key(), "d": "They hear it when you set it.", "dial": true, "set": true}
		return {"g": "horn", "t": "Turn the dial to %d%%" % to, "key": "D-pad right" if Pad.active else "\u2192", "d": "Press it, or click +10." if not Pad.active else "Every press is 10% more.", "dial": true}
	var b: Building = Game.build.of_kind("siren")[0] if not Game.build.of_kind("siren").is_empty() else null
	return {"g": "horn", "t": t, "key": "siren_console", "d": d, "at": b.center() + Vector3.UP * (b.height() * 0.5 + 1.0) if b else Vector3.INF}
## Not enough gold for the step: that is a thing to do as well.
func _save(price: int, d: String) -> Dictionary:
	var out := {"g": "usd", "t": "Shoot for gold", "key": "fire", "d": d, "n": mini(price, int(Economy.bank.usd)), "of": price, "far": true}
	# Enough of it in the pack: what one carries buys nothing out here.
	var pack := int(Game.objectives.load_of(Net.my_id()).get("usd", 0)) if Game.objectives else 0
	if pack > 0 and Economy.bank.usd + pack >= price: return {"g": "house", "t": "Take the gold home", "d": "It counts once you are in the base. " + d, "at": Game.build.town_hall.center() if Game.build and Game.build.town_hall else Vector3.INF, "far": true, "n": mini(price, int(Economy.bank.usd)), "of": price}
	# Enough of it on the grass, or it is all that is left to do: go and get it.
	var coin := _coins()
	if coin != Vector3.INF and (_lies >= 40.0 or Economy.bank.usd + _lies >= price): out.t = "Pick up the gold"; out.d = "Walk over it. " + d; out.at = coin; out.erase("key"); return out
	out.at = _target()
	if out.at == Vector3.INF and Game.siren.volume == 0 and may_dial(): return _dial(FIRST_DIAL, "Ring the Siren", "Zombeans bring gold. " + d)
	return out

# ---------------------------------------------------------------- tips

## Has the moment for this tip come?
func _time_for(id: String) -> bool:
	var s := Game.siren; var h := Game.hud; var p := Game.player; var w := p.weapons.current_data() if p and p.weapons else null
	if s == null or p == null or Game.build == null: return false
	var ammo := int(p.weapons.ammo.get(w.id, 0)) if w else 0; var left := int(p.weapons.reserve.get(w.id, 0)) if w else 0; var counts := w != null and not w.endless and w.mag > 0 and not p.weapons.refilling
	match id:
		"stop": return s.volume > s.lowest() and not SirenController.is_out(Net.my_id()) and not s.dead and (h.front.state == HudFront.BREAK or s._hall_hurt < 1.0)
		"sleep": return s.relaxed and Game.horde != null and Game.horde.alive_count > 0 and not h.status.outside and Game.build.border_distance(p.global_position) > -7.0
		"edge": return h.status.outside and not s.relaxed and s.volume > 0
		"pistol": return counts and ammo == 0 and left == 0
		"ammo": return counts and left < p.weapons.mag_size(w.id)
		"bounty": return Game.boons != null and int(Game.boons.bounty()[0]) >= 10
		"mark": return w != null and p.weapons.owned.size() > 1 and p.weapons.level(w.id) == 1 and not p.weapons.next_cost(w.id).is_empty() and Economy.can_afford(p.weapons.next_cost(w.id))
		"walls": return Game.build.of_kind("turret").size() >= 2 and Game.build.of_kind("wall").is_empty() and Economy.bank.usd >= 150
	return false
## Did the player just do what it says?
func _learnt(id: String) -> bool:
	match id:
		"stop": return Game.siren.volume <= Game.siren.lowest()
		"edge": return not Game.hud.status.outside
		"pistol": var w := Game.player.weapons.current_data(); return w != null and w.endless
		"ammo": return Game.player.weapons.refilling
	return false
func _tips(dt: float) -> void:
	if not tips or (busy() and not tip_on()): return
	if tip_on():
		_tip_t += dt
		if _tip_t >= TIP_LEAST and _tip_t < TIP_MOST - 0.4 and _learnt(_tip.id): _tip_t = TIP_MOST - 0.4
		if _tip_t >= TIP_MOST: _s = Vector2.ZERO; _tip = {}; _rest = 6.0
		return
	_rest -= dt; _look -= dt
	if _rest > 0.0 or _look > 0.0 or GameState.phase != GameState.Phase.PLAYING or Game.hud.any_open() or RunSave.loading or (Game.player and Game.player.downed): return
	_look = 0.25
	for t: Dictionary in TIPS:
		if not Records.flag("tip_" + String(t.id)) and _time_for(t.id): show_tip(t.id); return
func show_tip(id: String) -> void:
	for t: Dictionary in TIPS:
		if t.id == id: _tip = t; _tip_t = 0.0; _s = Vector2.ZERO; Records.set_flag("tip_" + id, true); Audio.ui(&"ui_unlock")

# ---------------------------------------------------------------- the tip card

func _process(dt: float) -> void:
	clock += dt
	_walk(dt); _tips(dt)
	var on := tip_on() and _tip_t <= TIP_MOST - 0.4
	_s = UI.spring(_s, 1.0 if on else 0.0, dt, 200, 19); visible = _s.x > 0.01 and tip_on(); position.y = 222.0
	if visible: paint(dt, 60.0 if absf(_s.y) > 0.02 else 4.0)

const ROOM := 344.0
static func words(c: Dictionary) -> String: return c.pad if Pad.active and c.has("pad") else c.ring if c.has("ring") and not Terrain.canyon() else c.d
func _height() -> float: return 82.0 + 32.0 * UI.rich_lines(words(_tip), MIN_TEXT, ROOM).size() if tip_on() else 112.0

func _draw() -> void:
	if not tip_on(): return
	var ci := get_canvas_item(); var x := (_s.x - 1.0) * 480.0; var h := _height()
	UI.plate(ci, Rect2(x, 0, 460, h), UI.CREAM, {"r": 22, "inset": UI.GOLD_2, "inset_gap": 7.0, "wonk": 3.0, "seed": 40, "shine": false})
	Glyphs.draw(ci, _tip.g, Vector2(x + 54, h * 0.5 - 4.0), 60, UI.RED, 5, -0.08)
	UI.text(ci, Vector2(x + 98, 36), _tip.t, 30, UI.INK, 0, UI.black)
	UI.rich_para(ci, Vector2(x + 98, 72), words(_tip), ROOM, MIN_TEXT, UI.PLUM_3, 0, 0, 1.34)
