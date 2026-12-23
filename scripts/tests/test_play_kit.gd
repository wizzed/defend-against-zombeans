class_name PlayKit extends Node
## Scripted play sessions in the real main scene: menu, world, HUD and a player driven by the bot_ inputs.
## Subclasses override play(). Run one with
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_play_first.tscn -- --test [--only=<name>]
var fails := 0
var main: Node
var p: PlayerController
var h: HordeManager
var b: BuildSystem
var s: SirenController
var _part := ""

func check(ok: bool, what: String) -> bool:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
	return ok
func note(t: String) -> void: print("NOTE  [%s] %s" % [GameState.clock(GameState.run_time), t])
func want(n: String) -> bool:
	if Game.flag("only") and not n in Game.arg("only").split(","): return false
	_part = n; print("----  ", n)
	return true

func _ready() -> void:
	if get_tree().current_scene == self: _outlive.call_deferred()
## Main must be the current scene, so this node moves out of the way first.
func _outlive() -> void:
	var n: Node = (get_script() as GDScript).new(); n.name = "PlayTest"; n.process_mode = PROCESS_MODE_ALWAYS
	get_tree().root.add_child(n); n.call("_go")
	get_tree().change_scene_to_file("res://scenes/main.tscn")
func _go() -> void:
	while get_tree().current_scene == null or not "menu" in get_tree().current_scene: await get_tree().process_frame
	main = get_tree().current_scene
	await play()
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(fails)
func play() -> void: pass

# ---------------------------------------------------------------- time

func steps(n: int) -> void:
	for k in n: await get_tree().physics_frame
## Game seconds.
func secs(t: float) -> void: await steps(ceili(t * 60.0))
## Waits until what() is true. False when it takes longer than t.
func until(what: Callable, t: float) -> bool:
	for k in ceili(t * 60.0):
		if what.call(): return true
		await get_tree().physics_frame
	return what.call()

# ---------------------------------------------------------------- runs

func grab() -> void:
	p = Game.player; h = Game.horde; b = Game.build; s = Game.siren
	if p: p.virtual_input = true
## A fresh run without the menu.
func fresh(goal := 1_000_000, seed_value := 77) -> void:
	RunFlow.start(seed_value, goal)
	await steps(4)
	grab(); Game.hud.guide.off = true
	await steps(6)
func press(root: Node, caption: String) -> bool:
	for x: TinButton in root.find_children("*", "TinButton", true, false):
		if x.text == caption and x.is_visible_in_tree() and not x.disabled: x.pressed.emit(); return true
	return check(false, "button '%s' exists" % caption)
func rich() -> void: Economy.bank = {"usd": 9_000_000, "scr": 9000, "cor": 9000, "hrt": 900}
func cmd(sys: StringName, m: StringName, args := []) -> void: Net.send_cmd(sys, m, args)
func hall() -> Building: return b.town_hall
## Zombies out, without anyone turning the dial. The director stays quiet.
func wake(on := true) -> void:
	if on: Game.director.process_mode = PROCESS_MODE_DISABLED
	s._set_relaxed(not on); h.relaxed = not on
func still(t: int, x: float, z: float, hp := 1e6) -> int:
	var i := h.spawn(t, x, z)
	h.hp[i] = hp; h.spd[i] = 0.0; h.stun_t[i] = 9999.0
	return i

# ---------------------------------------------------------------- the player

func ground(x: float, z: float) -> Vector3: return Vector3(x, Game.terrain.height_at(x, z) + 0.1, z)
func idle() -> void:
	p.bot_move(Vector2.ZERO)
	for a in ["fire", "alt_fire", "sprint", "jump", "interact", "reload"]: p.bot_hold(a, false)
func face(at: Vector3) -> void:
	var to := at - p.eye_pos()
	p.bot_look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
## Walks in a straight line with a little wiggle when stuck. True when it got there.
func walk(to: Vector3, near := 1.5, t := 20.0, sprint := true) -> bool:
	var stuck := 0; var side := 1.0
	for k in ceili(t * 60.0):
		var d := Vector2(to.x - p.global_position.x, to.z - p.global_position.z)
		if d.length() < near: idle(); return true
		p.bot_look(atan2(-d.x, -d.y), 0.0)
		var v := Vector2(p.velocity.x, p.velocity.z).length()
		if v < 1.0 and k > 10: stuck += 1
		if stuck > 20: stuck = -40; side = -side
		p.bot_move(Vector2(side, -0.4) if stuck < 0 else Vector2(0, -1))
		if stuck < 0: stuck += 1
		p.bot_hold("sprint", sprint and stuck >= 0)
		await get_tree().physics_frame
	idle()
	return false
## Shoots whatever is nearest, about as well as a person. Backs off when crowded, walks around what is in the way.
func hunt(t: float, until_kills := -1, wobble := 0.03) -> void:
	var id := -1; var err := Vector2.ZERO; var clear := true
	for k in ceili(t * 60.0):
		if until_kills >= 0 and GameState.kills >= until_kills: break
		if not GameState.active(): break
		if k % 24 == 0 or not h.alive(id):
			id = h.find_target(p.global_position, 45.0); err = Vector2(randfn(0, wobble), randfn(0, wobble))
			clear = not h.alive(id) or p.ray(p.eye_pos(), h.pos_of(id), 3).is_empty()
		if h.alive(id):
			var at := h.pos_of(id); var to := at + Vector3.UP * 0.35 - p.eye_pos()
			p.bot_look(atan2(-to.x, -to.z) + err.x, atan2(to.y, Vector2(to.x, to.z).length()) + err.y); p.bot_fire(clear and k % 12 < 6)
			var go := Vector2.ZERO
			if not clear:
				# Around the hall, on the shorter side.
				var me := Vector2(p.global_position.x, p.global_position.z); var a := me.angle(); var d := angle_difference(a, Vector2(at.x, at.z).angle())
				go = (Vector2.from_angle(a + signf(d) * 0.5) * 13.0 - me).normalized().rotated(p.rotation.y)
			elif to.length() < 6.0: go = Vector2(0, 1)
			p.bot_move(go)
		else: p.bot_fire(false); p.bot_move(Vector2.ZERO)
		await get_tree().physics_frame
	idle()

# ---------------------------------------------------------------- the base

## Places through the real command at the legal spot nearest to at. Null when nothing fits or the host refused.
func lay(id: String, at: Vector3, rot := 0, spread := 14.0) -> Building:
	var before := b._next_uid
	for r in range(0, int(spread), 2):
		for k in maxi(1, r * 2):
			var a := TAU * k / maxf(1.0, r * 2.0); var spot := b.snap(at + Vector3(cos(a), 0, sin(a)) * r, id, rot)
			if b.why_not(id, spot, rot) != "": continue
			# Sets a scene: whoever wants to earn the ground tears the banners down first (test_objectives).
			if id == "relay" and Game.objectives: Game.objectives.claim_to(spot.z - 14.0)
			cmd(&"build", &"cmd_place", [id, spot, rot])
			return b.buildings.get(before)
	return null
func up(x: Building, to := 9) -> void:
	while x.level < mini(to, x.data.max_level()): cmd(&"build", &"cmd_upgrade", [x.uid])
## Everything but the three starters goes, and so do zombies, drops and shots.
func sweep() -> void:
	for uid: int in b.buildings.keys():
		if uid > 3: b.ev_removed(uid, false)
	h.clear(); hall().hp = hall().max_hp()
	for i in LootManager.MAX: Game.loot._release(i)
	for x in Game.bosses.active.duplicate(): Game.bosses.active.erase(x); Game.bosses._bury(x)
	await steps(3)
