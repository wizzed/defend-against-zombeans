extends PlayKit
## Save and continue. Only runs in a sandbox (tools/gd.sh): it writes to the slot in user://.
## In one process: files, rules, cheat, defeat (the default). In two processes, with the slot between them: tools/save_test.sh
##   --only=one then --only=two     a normal run: play, save | load, compare, play on, save, win
##   --only=late then --only=late2  a village at its largest: how long, and is it all there
##   --only=menu                    Continue in the menu, by mouse, keys and pad (--out=<folder> for pictures)
const FP := "user://save_test.var"

func play() -> void:
	if "AppData/Roaming" in OS.get_user_data_dir().replace("\\", "/"):
		check(false, "not in a sandbox (%s), nothing touched" % OS.get_user_data_dir()); return
	Game.args["save"] = "1"; Game.args["achievements"] = "1"
	var asked := Game.flag("only")
	for k: String in ["one", "two", "late", "late2", "menu", "clicks", "closing", "closed"]:
		if asked and want(k): await call("_" + k)
	for k: String in ["files", "rules", "cheat", "defeat", "levels"]:
		if want(k): await call("_" + k)

# ---------------------------------------------------------------- everything a run is made of, as plain values

func systems() -> Dictionary:
	var out := {"state": GameState, "economy": Economy, "horde": Game.horde, "build": Game.build, "plan": Game.build.plan, "passives": Game.build.passives, "siren": Game.siren, "bosses": Game.bosses, "loot": Game.loot, "turrets": Game.turrets,
		"units": Game.units, "gadgets": Game.gadgets, "player": Game.player, "weapons": Game.player.weapons, "director": Game.director, "elites": Game.elites, "dawn": Game.dawn, "works": Game.dawn.works, "guide": Game.hud.guide, "tracker": Platform.tracker, "terrain": Game.terrain,
		"hype": Game.hype, "boons": Game.boons, "auto": Game.auto, "keeper": Game.auto.keeper, "crew": Game.auto.crew, "goals": Game.objectives}
	if Game.dread: out.dread = Game.dread
	for uid in Game.build.buildings: out["building %d %s" % [uid, Game.build.buildings[uid].data.id]] = Game.build.buildings[uid]
	for uid in Game.turrets._by_uid: out["rig %d" % uid] = Game.turrets._by_uid[uid]
	for x in Game.bosses.active: out["big %s" % x.name] = x
	return out
static func plain(v: Variant) -> Variant:
	if v is Object or v is Callable or v is Signal or v is RID: return "<object>"
	if v is Array: return v.map(func(x: Variant) -> Variant: return plain(x))
	if v is Dictionary:
		var d := {}
		for k in v: d[plain(k)] = plain(v[k])
		return d
	return v
func print_of() -> Dictionary:
	var out := {}; var all := systems()
	for k: String in all:
		var o: Object = all[k]; var d := {}
		for q in o.get_property_list():
			if q.usage & PROPERTY_USAGE_SCRIPT_VARIABLE: d[q.name] = plain(o.get(q.name))
		if k == "horde": _living(d)
		if k == "loot": d = {"bank": d._bank, "drops": Game.loot.save_state().drops.map(func(x: Array) -> Array: return x.slice(1, 5))}
		# The dead are saved as the wait for the next one: neither fallen soldiers nor fallen escorts come back as bodies.
		if k == "units": d._men = Game.units._men.filter(func(m: Variant) -> bool: return m.st != UnitManager.St.DEAD).size()
		if "_escort" in o and d._escort is Dictionary: for id: Variant in d._escort.keys(): if Game.horde.live[int(id)] == 0: d._escort.erase(id)
		if o is Node3D: d["@pos"] = o.global_position; d["@rot"] = o.rotation
		out[k] = d
	return out

## Of the per-zombie arrays only the slots with somebody in them count.
static func _living(d: Dictionary) -> void:
	var ids: Array[int] = []; var live: PackedByteArray = d.live
	for i in live.size(): if live[i] == 1: ids.append(i)
	for k: String in d.keys():
		if typeof(d[k]) >= TYPE_PACKED_BYTE_ARRAY and d[k].size() == live.size() and k != "live": var from: Variant = d[k]; d[k] = ids.map(func(i: int) -> Variant: return from[i])
	d.lists = d.lists.map(func(l: PackedInt32Array) -> int: return l.size()); d.free_ids = d.free_ids.size()

static func same(a: Variant, b_: Variant) -> bool:
	if typeof(a) == typeof(b_) and a == b_: return true
	if (a is float or a is int) and (b_ is float or b_ is int): return absf(a - b_) <= 0.002 + absf(a) * 1e-5
	if typeof(a) != typeof(b_): return false
	if a is Vector3 or a is Vector2: return a.distance_to(b_) < 0.01
	return a == b_
static func diff(a: Variant, b_: Variant, at: String, out: PackedStringArray) -> void:
	if a is Dictionary and b_ is Dictionary:
		for k in a:
			if b_.has(k): diff(a[k], b_[k], "%s.%s" % [at, k], out)
			else: out.append("%s.%s gone (was %s)" % [at, k, str(a[k]).left(60)])
		for k in b_: if not a.has(k): out.append("%s.%s new (%s)" % [at, k, str(b_[k]).left(60)])
	elif (a is Array or typeof(a) >= TYPE_PACKED_BYTE_ARRAY) and typeof(a) == typeof(b_):
		if a.size() != b_.size(): out.append("%s has %d, had %d" % [at, b_.size(), a.size()]); return
		if a is Array:
			for k in a.size(): diff(a[k], b_[k], "%s[%d]" % [at, k], out)
		else:
			var n := 0; var first := -1
			for k in a.size():
				if not same(a[k], b_[k]): n += 1; first = k if first < 0 else first
			if n: out.append("%s: %d of %d differ, first [%d] %s was %s" % [at, n, a.size(), first, b_[first], a[first]])
	elif (at.ends_with("_t") or at.ends_with("_cd")) and (a is float) and (b_ is float) and a <= 0.0 and b_ <= 0.0: pass  # A timer that has run out.
	elif not same(a, b_): out.append("%s = %s, was %s" % [at, str(b_).left(60), str(a).left(60)])

## Looks, sounds and scratch space: these start over with the world and nobody can tell.
const LOOKS: Array[String] = ["^.build._awake", "^.guide.(step|_begun|_base|_near|_near_at) ", "^.horde.(rage|_fresh) ", "^.player._beat_t ", "^.big .*[.](took|_run|_tick) ", "^.goals.(_near_t|near|_told) ", "^.state.(continued|_hist)", "^.economy.(_dirty|_t) ", "^.horde.(cost|view|_lod|_lit|_cruise|_beat|_far_due|flash|die_t|rise|slot|_head|_next|_haste|cell|hcell|lists|free_ids|_stamp|_count|_dens|_bufs|_jobs|_out|_att|_a[xzrml] |_next_att|_frame|_used_t|_told|sim_ms|_t )", "^.build.(_grid|_kinds.*\\[\\]|_bodies|_dirty|_sync_t)", "^.plan.(mine|_orders|_said|_front)", "^.passives._t_(magnet|shield)",
	"^.siren.(rig|_spins|_glows|_needle|_lever|_calm|_gauge|_head|_lamp|_pulse_t|_beat_step|_spin_speed|_t |_amp|_slow_t|_hall_hp|_jam_cells|_kick)", "^.bosses._sync_t", "^.turrets.(_look|_ease_on|_walls_v|_tallest|_line_|ms|_tick|_t |_budget|_hot|_heard|_cam|_due|_marks)", "^.units.(ms|_tick|_t |_plan_t|_was_relaxed|_peak|_bigs|_dirty|_heard)", "^.gadgets.live.*(spin|beep)",
	"^.player.(_v_|_coyote|_jump_buf|_pad_cd|_stam_wait|_clock|_shake_seed|_place_cd|_last_place|_prompt|_scan|_x_|_swallow|_run_from|_prev|_cur |_bob|_tilt|_trauma|_recoil|_land|_eye|_fov|_kick_fov|_last_hit|_last_big)",
	"^.weapons.(_stand|_fresh|_last |_cool|_trigger|_since|_scan|_snd_hit|_frenzy|_pool_t|_pop_t|_streak|_bloom|_burst|_nth|_left|_numbers|_batch|_wrench_t|_jet|_ramp|swap_t|spin|aim|_bw|refilling)", "^.gadgets.(_bolts|_burst_bank|_shot_bank|_pool|_names)", "^.director.(land_z|_spit_t|_fuse)", "^.dawn.(_t|_slow|_sync|_warm|_open|_model|_yaw|_pitch|_halo|_petals|_muzzle|_spins|_prev|_s_t|_want|_from|_to |_power|_bite|_aim|_show|_wave)", "^.works.(_t|_zap_t|_wave_t|_bass|_saws|_rockets)",
	"^.guide.(_s |clock|_due|_seen|_t )", "^.tracker.(_t |_save_t|_seen|_open)", "^.terrain.(_mask|_glint|_craters)", "^.dread.(towers.*(yaw|pitch|node|muzzle)|gates|_wrath|_warn|_told|_heat|_fog|_t |_bolts)", "^.building.*(flash|tween|custom_anim|model|mats)", "^.rig.*(mask|walls_v|boost|eye|shown|acq|phase|last_tick|near|cam_d|yaw_n|pitch_n|spot|drift|keep|target|kick|done|due|beam|jet_t|puffs|spin|parity|strike|home)",
	"^.big.*(act_t|act_len|act_to|_rot|_pos|_want|_bump|_cycle|_landed|_last|_puff|_t |_target|_walk_w|_net|_flash|_foot|_fk|_meshes|_rings|_stalled|_leg|_open_ribs|_poise|_drip|_hall|_gate|_digs|\\.act\\b|_gulp|_later|_from|_lane|_shots)", "^.horde.(_firm|_turns|_spot|bigs|attacked|act\\b|pose|hunted|hunting|_barks|_pack_r|_out_time|_tell_t|_awake_t|_host|_pace|_from)", "^.player.(@rot|_target)", "^.guide.off", "^.bosses._corpses",
	"^.elites.(off|_at|_tell_t|_clock_t)", "^.hype.(_pose|_awake|_deep|_nudge|_sync|_sent|_to |_cheer)", "^.auto.(_idle|_look_was|_others|_tell_t|_said)", "^.keeper.(_cells|_see)", "^.crew.(waiting|bill)", "^.goals.(_t |_crater_t|_last_pos|driven|_fresh|clock|_next_at)", "^.state.(_hand_was|hand_kps)", "^.horde.(_a[bw] |_pack_r|_pace|hunted)", "^.director._told_rise", "^.guide._on_t", "^.tracker.(_quiet|_visit)", "^.boons.(_wall_t|_near_t)", "^.gadgets.(live.*bait|_decoy_at)", "^.rig [0-9]+.(walls_v|mask)", "^.turrets.(_walls_v|_tallest|_line_)"]
func compare(was: Dictionary, now: Dictionary, what: String) -> void:
	var out := PackedStringArray(); diff(was, now, "", out); var real := PackedStringArray(); var re := RegEx.new()
	for l in out:
		var skip := false
		for x in LOOKS:
			re.compile(x); if re.search(l): skip = true; break
		if not skip: real.append(l)
	check(real.is_empty(), "%s: everything as it was (%d values differ, %d of them only looks)" % [what, real.size(), out.size() - real.size()])
	var seen := {}; re.compile("[0-9]+")
	for l in real:
		var k := re.sub(l.get_slice(" = ", 0).get_slice(" has ", 0).get_slice(" gone", 0).get_slice(" new", 0).get_slice(": ", 0), "#", true)
		if not seen.has(k): seen[k] = [l, 0]
		seen[k][1] += 1
	for k: String in seen: print("  DIFF ", seen[k][1], "x ", seen[k][0])

func put_file(path: String, v: Variant) -> void: var f := FileAccess.open(path, FileAccess.WRITE); f.store_var(v); f.close()
func get_file(path: String) -> Variant: var f := FileAccess.open(path, FileAccess.READ); return f.get_var() if f else null
func bytes(path := RunSave.PATH) -> PackedByteArray: return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
func put_bytes(path: String, d: PackedByteArray) -> void: var f := FileAccess.open(path, FileAccess.WRITE); f.store_buffer(d); f.close()
func pause() -> void: Game.hud.open_pause(); await steps(3); RunSave._join()
func unpause() -> void: Game.hud.close_all(); await steps(2)
## The saved run through RunFlow, as the menu does it.
func load_run() -> bool:
	RunFlow.resume(); await steps(4); var ok := GameState.phase == GameState.Phase.PLAYING; grab(); return ok
func to_menu() -> void: RunFlow.leave(); await steps(6)
## The title from scratch, with the slot as it is now.
func menu_again() -> void:
	if is_instance_valid(main.menu): main.menu.free()
	main.show_menu()

# ---------------------------------------------------------------- a village in the middle of a run

func lot() -> void: Economy.bank = {"usd": 900_000_000}
func shop(guns: Dictionary, kit: Array) -> void:
	p.teleport(b.of_kind("armory")[0].position + Vector3(0, 0.3, 4.5)); await steps(4)
	for id: String in guns:
		if not id in p.weapons.owned: p.weapons.buy(id)
		while p.weapons.level(id) < guns[id]:
			var was := p.weapons.level(id); lot(); p.weapons.upgrade(id); if p.weapons.level(id) == was: break
	for id: String in kit: p.weapons.buy_gadget(id)
	for slot: String in ["vest", "boots", "gloves", "vest"]: cmd(&"gadgets", &"cmd_buy_gear", [slot])
	await steps(2)
func village() -> void:
	lot(); var front := -20.0 if Terrain.canyon() else -24.0
	for k in 3: cmd(&"siren", &"cmd_upgrade")
	lay("relay", Vector3(0, 0, -26 if Terrain.canyon() else -27))
	var list := [["gatling", -10, front], ["watchtower", 10, front], ["tesla", 0, front + 4], ["mortar", -16, -8], ["flamer", 6, front], ["frost", -6, front], ["laser", 16, front + 4], ["barracks", 14, 10], ["breach_squad", -14, 12], ["medic_tent", 0, 14], ["scavenger_hub", -8, 18],
		["repair_bay", 8, 18], ["aegis", 4, -16], ["auto_upgrader", -4, -14], ["amplifier", 16, -10], ["magnet_pylon", -16, 2], ["spikes", 0, front - 6], ["ammo_crate", 6, 8], ["portal", -18, 6], ["overclock", -12, front + 5], ["refinery", 18, 0], ["orbital_beacon", 0, 22], ["satellite_siren", 12, front - 4], ["rally_flag", 3, front]]
	var no: Array[String] = []
	for x: Array in list: if lay(x[0], Vector3(x[1], 0, x[2]), 0, 24.0) == null: no.append(x[0])
	cmd(&"build", &"cmd_place_run", ["steel_wall", b.snap(Vector3(-18, 0, front - 9), "steel_wall", 0), 0, 0, 8]); cmd(&"build", &"cmd_place_run", ["wood_wall", b.snap(Vector3(-18, 0, front - 13), "wood_wall", 0), 0, 0, 8])
	note("no room for %s" % str(no)); check(b.of_kind("wall").size() >= 6 and b.buildings.size() > 25, "a village of %d buildings, %d walls" % [b.buildings.size(), b.of_kind("wall").size()])
	for x: Building in b.of_kind("turret").slice(0, 4): for k in 2: cmd(&"build", &"cmd_upgrade", [x.uid])
func hurt_some() -> void:
	var w: Array = b.of_kind("wall").duplicate(); b.damage(w[0].uid, 1e9); b.damage(w[1].uid, 1e9); b.damage(w[2].uid, w[2].hp * 0.4); b.damage(b.of_kind("turret")[0].uid, 60.0); b.damage(1, 90.0)

func _one() -> void:
	RunSave.erase(); await fresh(50_000, 77); Game.hud.guide.off = false; await village()
	await shop({"pump": 3, "minigun": 5, "arccannon": 2, "pistol": 4}, ["cryomine", "decoy", "frag"]); p.teleport(ground(2, -14))
	for k in 5: var n := Game.terrain.nearest_node(p.global_position, 200.0); if n >= 0: Net.broadcast(&"terrain", &"ev_harvested", [n])
	cmd(&"siren", &"cmd_unlock"); cmd(&"siren", &"cmd_shift_mix", [1, 20]); cmd(&"siren", &"cmd_set_volume", [60])
	await hunt(20.0); hurt_some(); await hunt(6.0); cmd(&"siren", &"cmd_overdrive"); lot(); Economy.bank.usd = 123_456
	Game.elites.off = false; Game.elites.on = true; Game.elites.n = 3; Game.elites.t = 0.05; await steps(10); check(Game.elites.left() >= 3, "an elite squad is out: %d" % Game.elites.left())
	Game.bosses.spawn_miniboss("hulk", Vector3.INF, 1.0)
	for k in 3: cmd(&"gadgets", &"cmd_gadget", ["cryomine", p.eye_pos(), Vector3(k * 3 - 3, 3, -5)]); Game.gadgets.loadout(1).cd.clear()
	await hunt(3.0); p.bot_look(0.7, -0.2); crowd(60); await steps(20)
	check(GameState.kills > 0 and h.alive_count > 10, "a fight: %d kills, %d zombies, %d drops" % [GameState.kills, h.alive_count, Game.loot._dense.reduce(func(a: int, l: Variant) -> int: return a + l.size(), 0)])
	var before := RunSave.saved_at; var t0 := GameState.run_time; await pause(); check(RunSave.saved_at >= t0 and RunSave.saved_at != before and RunSave.status() == "Saved", "pausing saves (%s)" % RunSave.status())
	var s_ := RunSave.slot(); check(not s_.is_empty() and s_.why == "" and is_equal_approx(s_.data.head.time, GameState.run_time), "the slot holds this moment"); note("file %.0f KB" % (bytes().size() / 1024.0))
	put_file(FP, print_of())

func _two() -> void:
	check(RunSave.exists(), "the slot is there in a new process"); var was: Dictionary = get_file(FP); var head: Dictionary = RunSave.slot().data.head
	check(await load_run(), "the run continues"); if not GameState.active(): return
	check(get_tree().paused and Game.hud.screen_name == "pause" and RunSave.fresh, "in the pause menu"); check(GameState.continued == 1, "counted as continued"); var t := GameState.run_time; await secs(1.0); check(GameState.run_time == t, "and nothing moves")
	check(Game.elites.left() >= 1 and Game.elites.n == 4, "the elites are back: %d, next is number %d" % [Game.elites.left(), Game.elites.n]); compare(was, print_of(), "loaded")
	check(String(GameState.map) == head.map, "same map (%s)" % head.map)
	var k0 := GameState.kills; await unpause(); await hunt(12.0); check(GameState.kills > k0 and GameState.run_time > t + 10.0, "and is played on: %d more kills, %d alive" % [GameState.kills - k0, h.alive_count])
	check(b.of_kind("turret").all(func(x: Building) -> bool: return Game.turrets._by_uid.has(x.uid)), "every turret has its gun"); check(b.plan.lost.size() >= 2, "the walls it lost can still be rebuilt (%d)" % b.plan.lost.size())
	check(b.of_kind("turret").any(func(x: Building) -> bool: return x.rate_bonus > 0.0 and is_equal_approx(Game.turrets._by_uid[x.uid].boost, 1.0 + x.rate_bonus)), "the Overclock Beacon works")
	var n := b.buildings.size(); lot(); var w := lay("wood_wall", Vector3(8, 0, -12)); check(w != null and b.buildings.size() == n + 1, "new buildings get new numbers")
	await pause(); was = print_of(); var one := bytes(); await to_menu(); check(RunSave.exists() and bytes() == one, "leaving keeps the save")
	check(await load_run() and GameState.continued == 2, "continued again"); compare(was, print_of(), "second load"); await unpause(); Records._data().runs = {}; Platform.local.boards.clear()
	await win(); check(not RunSave.exists() and not FileAccess.file_exists(RunSave.TEMP), "won: the slot is empty"); var r := Records.best(1, 50_000)
	check(int(r.get("continued", 0)) == 2, "the record says continued %s" % str(r.get("continued"))); check(Platform.best_score(Platform.board_name(1, 50_000)) == 0, "no time went to the leaderboard")

## The last kill, and then the Colossus.
func win() -> void:
	p.max_hp = 1e8; p.hp = 1e8; if s.volume == 0: cmd(&"siren", &"cmd_set_volume", [20])
	GameState.add_kills(GameState.goal, 1); check(await until(func() -> bool: return Game.bosses.colossus != null and GameState.phase == GameState.Phase.BOSS, 25.0), "the Colossus comes"); var c := Game.bosses.colossus; if c == null: return
	check(RunSave.blocked().contains("Colossus"), "no saving now: %s" % RunSave.blocked()); check(not RunSave.save_now(), "refused"); await secs(6.0)
	for k in 80:
		if c.dead: break
		hall().hp = hall().max_hp()
		for q in c.parts: if q.weak and q.hp > 0.0: h.damage(c.horde_id, 1e6, 0, HordeManager.Src.PLAYER, 1, 0.0, q.name)
		h.damage(c.horde_id, 2e5, 0, HordeManager.Src.PLAYER, 1); await secs(0.5)
	check(await until(func() -> bool: return GameState.phase == GameState.Phase.VICTORY, 20.0), "victory"); await until(func() -> bool: return Game.hud.screen_name == "summary", 40.0); await secs(0.5)

# ---------------------------------------------------------------- lost

## One checkpoint for every Siren level, for the defeat screen.
func _levels() -> void:
	RunSave.erase(); await fresh(1_000_000, 15); check(RunSave.back_points().is_empty(), "a new run has no checkpoints"); lot(); await secs(1.0); cmd(&"siren", &"cmd_upgrade"); await secs(1.0); lay("gatling", Vector3(0, 0, -16)); await secs(1.0); lot(); cmd(&"siren", &"cmd_upgrade"); await secs(1.0)
	var n := b.buildings.size(); var at := s.level; RunSave._join(); check(RunSave.back_points() == ([2, 3] as Array[int]), "two levels, two checkpoints: %s" % str(RunSave.back_points())); lay("tesla", Vector3(6, 0, -16)); GameState.kills = 5000; await secs(2.0)
	b.damage(1, 1e9); await steps(3); RunSave._join(); check(GameState.phase == GameState.Phase.DEFEAT and not RunSave.exists() and RunSave.back_points().size() == 2, "lost: the slot is empty, the checkpoints are there"); check(int(Records.furthest(1_000_000).get("kills", 0)) >= 5000, "furthest: %s" % str(Records.furthest(1_000_000)))
	RunFlow.back_to(3); await steps(4); grab(); check(GameState.active() and s.level == at and b.buildings.size() == n and GameState.kills < 5000 and GameState.continued == 1 and get_tree().paused, "back to Siren level 3, paused, counted as continued"); await unpause(); await secs(2.0); check(RunSave.exists() and RunSave.back_points().size() == 2, "it is the saved run now")
	b.damage(1, 1e9); await steps(3); RunFlow.back_to(2); await steps(4); grab(); check(s.level == 2 and GameState.continued == 1 and b.count("gatling") == 0, "and further back to level 2"); await unpause(); RunFlow.retry(false); await steps(8); check(RunSave.back_points().is_empty(), "a new run forgets them"); await to_menu(); RunSave.erase()

func _defeat() -> void:
	RunSave.erase(); await fresh(50_000, 5); await secs(1.0); await pause(); check(RunSave.exists(), "saved"); await to_menu(); check(await load_run(), "continued"); await unpause(); b.damage(1, 1e9); await steps(3)
	check(GameState.phase == GameState.Phase.DEFEAT and not RunSave.exists(), "defeat empties the slot"); await secs(4.0); RunSave.save_now(true); check(not RunSave.exists(), "and nothing writes it again (%s)" % RunSave.blocked()); await to_menu(); check(not RunSave.exists() and main.menu._slot.is_empty(), "no Continue in the menu")
	# For comparison: a run that was never loaded does send its time.
	Platform.local.boards.clear(); await fresh(50_000, 5); Game.horde.kills_kind[1] = 50_000; await win(); var bn := Platform.board_name(1, 50_000); check(Platform.best_score(bn) > 0 or not Platform.tracker.enabled(), "a straight run sends its score"); check(Platform.best_score(bn + Platform.PLAIN) == Platform.best_score(bn), "and, won without talents, to the second board too")
	Platform.local.boards.clear(); await fresh(50_000, 5); Game.horde.kills_kind[1] = 50_000; Talents.team = {"quick_learner": 1}; await win(); check((Platform.best_score(bn) > 0 or not Platform.tracker.enabled()) and Platform.best_score(bn + Platform.PLAIN) == 0, "with talents only to the first"); await to_menu()

# ---------------------------------------------------------------- the village at its largest

func reach() -> void:
	for k in 14:
		if DawnEngine.ground_won(): break
		if Terrain.canyon(): b.place_free("citadel", Vector3([-20.0, 20.0][k % 2], 0, maxf(b.front() - 6.0, Terrain.FRONT_MAX - 6.0)))
		else: b.place_free("citadel", Vector3(0, 0, -36.0 - k * 16.0))
	await steps(3)
func dawn_spot() -> Vector3:
	for z in range(0, 60, 2): for x in range(-24, 25, 4):
		var at := b.snap(Vector3(x, 0, (b.front() + z) if Terrain.canyon() else -60.0 - z), "dawn_engine", 0); if b.why_not("dawn_engine", at, 0) == "": return at
	return Vector3.INF
func big_village() -> void:
	lot(); for k in 8: cmd(&"siren", &"cmd_upgrade"); lot()
	s.level = maxi(s.level, 5); await reach(); var d := Game.dawn; b.place_free("dawn_engine", dawn_spot()); await steps(2)
	while d.b and d.b.level < DawnEngine.LIT: lot(); cmd(&"build", &"cmd_upgrade", [d.b.uid]); await steps(1)
	check(d.lit, "the Dawn Engine is lit"); var ids := ["gatling", "watchtower", "tesla", "mortar", "laser", "frost", "railsniper", "artillery", "spikes", "ammo_crate", "scavenger_hub", "barracks", "repair_bay", "rocket_bay", "aegis", "magnet_pylon", "siren_keeper", "auto_upgrader"]; var k := 0
	for z in range(26, -110, -6):
		for x in range(-40, 41, 8):
			if b.buildings.size() >= 150: break
			var id: String = ids[k % ids.size()]; k += 1; var at := b.snap(Vector3(x, 0, z), id, 0)
			if b.why_not(id, at, 0) == "": lot(); cmd(&"build", &"cmd_place", [id, at, 0])
	var zs := b.front() if Terrain.canyon() else -44.0
	for row in 3: cmd(&"build", &"cmd_place_run", ["titan_wall", b.snap(Vector3(-40, 0, zs + 2 + row * 4), "titan_wall", 0), 0, 0, 20]); lot()
	for x: Building in b.of_kind("turret").duplicate(): lot(); cmd(&"build", &"cmd_upgrade", [x.uid])
	note("%d buildings, %d turrets, %d walls, %d relays" % [b.buildings.size(), b.of_kind("turret").size(), b.of_kind("wall").size(), b.of_kind("relay").size()])
	check(b.buildings.size() >= 150 and b.of_kind("wall").size() > 8, "150 buildings and more, wall lines too")
func crowd(n: int) -> void:
	while h.alive_count < n:
		var i := -1
		if Terrain.canyon(): i = h.spawn(randi() % 5, randf_range(-45, 45), randf_range(-150, -112), randi() % DB.variants.size() if randf() < 0.2 else 0)
		else: var a := randf() * TAU; i = h.spawn(randi() % 5, cos(a) * randf_range(115, 150), sin(a) * randf_range(115, 150), randi() % DB.variants.size() if randf() < 0.2 else 0)
		if i < 0: break

func _late() -> void:
	RunSave.erase(); await fresh(1_000_000, 77); await big_village(); await shop({"railgun": 5, "minigun": 5, "rocketpod": 5, "sniper": 5, "autoflak": 5}, ["cryomine", "decoy", "frag"]); GameState.kills = 612_345; GameState._next_ms = 4
	p.max_hp = 1e6; p.hp = 1e6; cmd(&"siren", &"cmd_set_volume", [200]); await secs(12.0)  # First light passes and takes the bosses' health with it, so they come after.
	crowd(1400); Game.bosses.spawn_miniboss("broodmother"); Game.bosses.spawn_miniboss("dreadnought"); await secs(3.0); p.teleport(ground(0, 6)); await steps(3)
	for k in 6: cmd(&"gadgets", &"cmd_gadget", [["cryomine", "decoy"][k % 2], p.eye_pos(), Vector3(k * 2 - 5, 3, 4)]); Game.gadgets.loadout(1).cd.clear()
	crowd(2100); hurt_some(); Game.dawn.charge = 0.37; Game.dawn._full_t = 0.0; await secs(1.0)
	for x: Building in b.of_kind("repair"): x.level = maxi(x.level, 2)
	await secs(0.6); Game.hype.value = 0.63; await steps(2); cmd(&"siren", &"cmd_set_volume", [180]); Game.auto.keeper._fails = [[200, GameState.run_time - 9.0]]; Game.auto.crew._falls = {3: 1}
	check(Game.auto.running() and Game.hype.step == 3 and Game.hype.lit_time() > 5.0 and Game.auto.keeper.want == 180, "all six jobs run (%s missing), Hype %.2f, step %d, Keeper holds %d" % [Game.auto.jobs().filter(func(j: Dictionary) -> bool: return not j.on).map(func(j: Dictionary) -> String: return j.name), Game.hype.value, Game.hype.step, Game.auto.keeper.want]); crowd(2000)
	check(h.alive_count >= 1900 and Game.bosses.active.size() >= 2 and Game.dawn.running() and Game.dawn.charge > 0.3 and Game.dawn.charge < 0.95, "%d zombies, %d mini-bosses, lens %.3f, %d gadgets lying" % [h.alive_count, Game.bosses.active.size(), Game.dawn.charge, Game.gadgets.live.size()])
	var ms: Array[float] = []; var full: Array[float] = []; var frame: Array[float] = []
	for k in 9:
		var f0 := Time.get_ticks_usec(); await get_tree().physics_frame; await get_tree().physics_frame; frame.append((Time.get_ticks_usec() - f0) / 2000.0)
		RunSave._join(); var t0 := Time.get_ticks_usec(); RunSave.saved_at = -1.0; var ok := RunSave.save_now(); ms.append((Time.get_ticks_usec() - t0) / 1000.0); RunSave._join(); full.append((Time.get_ticks_usec() - t0) / 1000.0)
		if not ok: check(false, "saved: %s" % RunSave.blocked()); break
	ms.sort(); full.sort(); frame.sort(); note("SAVE holds the game %.1f ms (best %.1f, worst %.1f); on disk after %.1f ms; a frame here takes %.1f ms" % [ms[4], ms[0], ms[-1], full[4], frame[4]])
	var g0 := Time.get_ticks_usec(); var net := Net.snapshot(); var g1 := Time.get_ticks_usec(); var all := RunSave.gather(); var g2 := Time.get_ticks_usec(); var raw := var_to_bytes(all); var g3 := Time.get_ticks_usec()
	note("of that: snapshot %.1f, whole gather %.1f, to bytes %.1f ms; %d KB raw, %d KB on disk, %d systems" % [(g1 - g0) / 1000.0, (g2 - g1) / 1000.0, (g3 - g2) / 1000.0, raw.size() / 1024, bytes().size() / 1024, net.sys.size()])
	check(ms[4] < 16.0, "no hitch: %.1f ms" % ms[4]); p.max_hp = p._max_hp(); p.hp = 111.0; await steps(3); await pause(); put_file(FP, print_of()); note("lens at %.4f" % Game.dawn.charge)

func _late2() -> void:
	var was: Dictionary = get_file(FP); var t0 := Time.get_ticks_usec(); var why := RunSave.resume(); var t1 := Time.get_ticks_usec(); check(why == "", "continues %s" % why); if why != "": return
	await steps(3); grab(); note("LOAD takes %.0f ms" % ((t1 - t0) / 1000.0)); check(is_equal_approx(Game.dawn.charge, was.dawn.charge), "the lens is %.4f full, was %.4f" % [Game.dawn.charge, was.dawn.charge])
	compare(was, print_of(), "late game"); check(["railgun", "minigun", "rocketpod", "sniper", "autoflak"].all(func(id: String) -> bool: return p.weapons.level(id) == 5), "five Mk V guns"); check(is_equal_approx(h.fury, DawnEngine.FURY) or h.fury > DawnEngine.FURY, "the fury is back (x%.1f)" % h.fury)
	check(is_equal_approx(Game.hype.value, was.hype.value) and Game.hype.step == was.hype.step and Game.hype.value > 0.5 and is_equal_approx(Game.hype.share(), was.hype._sum / was.hype._lit_t) and Game.auto.running() and Game.auto.keeper.want == 180, "Hype %.3f as before, all six jobs, the Keeper still wants 180" % Game.hype.value)
	var c := Game.dawn.charge; var k0 := GameState.kills; await unpause(); await steps(2); check(absf(Game.dawn.charge - c) < 0.02, "the lens does not jump when it goes on (%.3f)" % Game.dawn.charge); await secs(5.0); check(GameState.kills > k0 and GameState.active(), "the fight goes on (%d kills in 5 s, %d alive)" % [GameState.kills - k0, h.alive_count])
	await pause(); await to_menu(); t0 = Time.get_ticks_usec(); Net.start_session(77, 1_000_000); note("a new run takes %.0f ms to build" % ((Time.get_ticks_usec() - t0) / 1000.0)); await steps(3)
	check(Game.hype.value == 0.0 and Game.hype.step == 0 and Game.hype.lit_time() == 0.0 and Game.hype.share() == 0.0 and Game.auto._on == 0 and Game.auto.keeper.want == 0 and Game.auto.owed().is_empty(), "and it starts without Hype, jobs or a Keeper's memory")

# ---------------------------------------------------------------- damaged files

func seal(d: Variant, format := RunSave.FORMAT) -> PackedByteArray:
	var raw := var_to_bytes(d); var packed := raw.compress(FileAccess.COMPRESSION_ZSTD); var o := PackedByteArray(); o.resize(12); o.encode_u32(0, RunSave.MAGIC); o.encode_u32(4, format); o.encode_u32(8, raw.size()); o.append_array(RunSave._sum(packed)); o.append_array(packed); return o
func _files() -> void:
	RunSave.erase(); await fresh(1_000_000, 9); lot(); lay("gatling", Vector3(0, 0, -16)); await secs(1.0); await pause(); await unpause(); await secs(1.0); await pause(); var a := bytes(); var z := bytes(RunSave.BACKUP); check(a.size() > 100 and z.size() > 100 and a != z, "a save and the one before it (%d, %d bytes)" % [a.size(), z.size()]); var good: Dictionary = RunSave.slot().data; var older: float = RunSave._read(RunSave.BACKUP).data.head.time; await to_menu()
	# The backup steps in.
	for at: int in [0, 5, 9, 20, 60, a.size() / 2, a.size() - 1]:
		var x := a.duplicate(); x[at] ^= 0x10; put_bytes(RunSave.PATH, x); put_bytes(RunSave.BACKUP, z); var sl := RunSave.slot(); if not check(sl.why == "" and sl.note != "" and is_equal_approx(sl.data.head.time, older), "byte %d flipped: the backup, with a notice" % at): note(str(sl.why))
	check(await load_run(), "and it plays"); check(Game.hud.messages != null and _toasts().contains("before it"), "the notice is on screen: %s" % _toasts()); await to_menu()
	put_bytes(RunSave.PATH, a); DirAccess.remove_absolute(RunSave.BACKUP); check(RunSave.slot().why == "", "no backup is fine"); DirAccess.remove_absolute(RunSave.PATH); put_bytes(RunSave.BACKUP, z); check(RunSave.slot().why == "" and await load_run(), "only a backup is fine"); await to_menu()
	# Nothing left to open.
	var flip := a.duplicate(); flip[a.size() / 2] ^= 1; var d1 := good.duplicate(true); d1.head.map = "moon"; var d2 := good.duplicate(true); d2.own.erase(&"horde"); var d3 := good.duplicate(true); d3.net.sys[&"build"][3][1] = "death_ray"; var d4 := good.duplicate(true); d4.net.sys[&"build"] = d4.net.sys[&"build"].slice(1); var d5 := good.duplicate(true); d5.own[&"player"].guns.owned = ["banana"]
	var d6 := good.duplicate(true); d6.net.sys[&"siren"] = {"v": 1}; var d7 := good.duplicate(true); d7.own[&"build"] = {}; var d8 := good.duplicate(true); d8.own[&"horde"].f.erase("px"); var d9 := good.duplicate(true); d9.net.sys[&"build"][3] = [4, "gatling", "here", 0, 1, 1.0, 1, 0.0, 0.0, false]
	var bad := {"both damaged": flip, "cut short": a.slice(0, a.size() / 2), "header only": a.slice(0, 44), "empty": PackedByteArray(), "noise": "not a save at all, just text".to_utf8_buffer(), "older version": seal(good, RunSave.FORMAT - 1), "newer version": seal(good, RunSave.FORMAT + 1), "unknown map": seal(d1), "no horde": seal(d2), "unknown building": seal(d3), "no hall": seal(d4), "unknown gun": seal(d5), "a list": seal([1, 2]), "siren half gone": seal(d6), "build half gone": seal(d7), "horde half gone": seal(d8), "a wrong row": seal(d9)}
	print("EXPECTED ERROR  Trying to assign value of type 'String' to a variable of type 'Vector3'")  # From "a wrong row". One line, see tools/errors.sh.
	for k: String in bad:
		put_bytes(RunSave.PATH, bad[k]); put_bytes(RunSave.BACKUP, bad[k]); var sl := RunSave.slot(); menu_again(); await steps(4); var m: MainMenu = main.menu; var c: TinButton = m._nav[0]
		var says: bool = c.text == "Continue" and (c.sub == "Cannot be opened" if sl.why != "" else true); c.pressed.emit(); await steps(6); m = main.menu if is_instance_valid(main.menu) else null
		check(says and m != null and Game.world == null and GameState.phase == GameState.Phase.MENU and not get_tree().paused and m._note != "" and not RunSave.loading, "%s: stays in the menu and says \"%s\"" % [k, m._note if m else "nothing, a run is up"])
		if m == null: await to_menu()
		var kept: bool = bytes() == bad[k]; if not kept: note("%s: the file was changed or removed" % k)
	# From here a new run must be possible.
	menu_again(); await steps(4); main.menu.go("solo"); await steps(2); press(main.menu._page, "Crank the Siren"); await steps(2); press(main.menu._page, "Lose the saved run?"); await steps(8); check(GameState.active() and GameState.kills == 0 and RunSave.status() != "", "a new run starts over a broken save"); await pause(); check(RunSave.slot().get("why", "x") == "", "and saves over it"); await to_menu(); RunSave.erase()
func _toasts() -> String:
	var out := ""
	for q in Game.hud.messages.get_property_list(): if q.usage & PROPERTY_USAGE_SCRIPT_VARIABLE: out += str(plain(Game.hud.messages.get(q.name))) + " "
	return out.substr(maxi(0, out.find("newest") - 10), 80)

# ---------------------------------------------------------------- when it saves, and when it does not

func _rules() -> void:
	RunSave.erase(); await fresh(1_000_000, 11); check(RunSave.saved_at < 0.0 and RunSave.status() == "Not saved yet", "new: %s" % RunSave.status());
	Game.director.process_mode = PROCESS_MODE_DISABLED; await secs(118.0); check(not RunSave.exists(), "nothing before two minutes"); await secs(4.0); RunSave._join(); check(RunSave.exists() and absf(RunSave.saved_at - 120.0) < 0.5, "saved at %.1f s" % RunSave.saved_at); var first := bytes(); await secs(118.5); RunSave._join(); check(bytes() != first and absf(RunSave.saved_at - 240.0) < 1.0, "and at %.1f s" % RunSave.saved_at)
	b.damage(1, hall().hp * 0.7); await steps(3); check(absf(RunSave.saved_at - GameState.run_time) < 0.2, "a hall about to fall is saved too (%.0f%%)" % (hall().ratio() * 100.0)); hall().hp = hall().max_hp()
	await secs(2.0); await pause(); check(RunSave.saved_at == GameState.run_time, "pausing saves"); var kept := bytes(); await unpause(); await secs(1.0)
	# The window closes.
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST); check(bytes() != kept and is_equal_approx(float(RunSave.slot().data.head.time), GameState.run_time), "closing the window saves, before it returns")
	# Leaving.
	await secs(1.0); var t := GameState.run_time; await to_menu(); check(is_equal_approx(float(RunSave.slot().data.head.time), t), "so does leaving"); kept = bytes()
	# A new solo run asks.
	main.menu.go("solo"); await steps(2); press(main.menu._page, "Crank the Siren"); await steps(4); check(main.menu != null and is_instance_valid(main.menu) and Game.world == null and bytes() == kept, "a new run asks first"); check(_has(main.menu._page, "Lose the saved run?"), "in so many words"); main.menu.go(""); main.menu.go("solo"); await steps(2); check(_has(main.menu._page, "Crank the Siren"), "going away takes the question back")
	# Co-op, alone in the lobby and in the run.
	main.menu.go(""); check(Net.host_game() == OK, "hosting"); await steps(3); check(RunSave.resume() != "" and Game.world == null, "no continuing from a lobby: %s" % RunSave.resume()); RunFlow.start(3, 1_000_000); await steps(8); grab(); check(GameState.active() and Net.online, "a co-op run"); await secs(1.0)
	check(RunSave.save_now(true) and bytes() == kept and RunSave.slot(RunSave.COOP).get("why", "x") == "", "is saved in its own slot: %s" % RunSave.blocked()); Game.hud.open_pause(); await steps(3); check(bytes() == kept and _has(Game.hud.screen, "Save and leave"), "pausing it leaves the solo slot alone"); Game.hud.close_all(); b.damage(1, 1e9); await steps(3); check(GameState.phase == GameState.Phase.DEFEAT and bytes() == kept and not RunSave.exists(RunSave.COOP), "losing it empties the co-op slot only"); await to_menu(); Net.leave(); menu_again(); await steps(3); check(bytes() == kept and main.menu._nav[0].text == "Continue", "and Continue is still there")
	# The Colossus.
	check(await load_run(), "still loads"); await unpause(); kept = bytes(); GameState.kills = 999_999; s.volume = 10; GameState.add_kills(5, 1); await steps(3); check(RunSave.blocked() != "" and not RunSave.save_now(true), "the overload: %s" % RunSave.blocked()); await secs(12.0); check(GameState.phase == GameState.Phase.BOSS and not RunSave.save_now(true), "the Colossus: %s" % RunSave.blocked())
	Game.hud.open_pause(); await steps(3); check(_has(Game.hud.screen, "Leave the run") and RunSave.status().contains("Colossus"), "the pause menu says it: %s" % RunSave.status()); get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST); check(bytes() == kept, "the file is as it was"); await to_menu(); check(bytes() == kept and RunSave.slot().why == "", "leaving falls back to before the fight")
	# Starting over from the pause menu.
	check(await load_run(), "back before the fight"); RunFlow.retry(false); await steps(8); check(not RunSave.exists() and GameState.continued == 0 and not get_tree().paused, "starting over empties the slot"); await to_menu(); RunSave.erase()
func _has(n: Node, caption: String) -> bool: return n != null and n.find_children("*", "TinButton", true, false).any(func(x: TinButton) -> bool: return x.text == caption and not x.is_queued_for_deletion())

# ---------------------------------------------------------------- no free lunch

func purse() -> Dictionary: return {"bank": Economy.bank.duplicate(), "total": Economy.total_earned.duplicate(), "frac": Economy._frac.duplicate(), "kills": GameState.kills, "time": GameState.run_time, "buildings": b.buildings.size(), "hall": hall().hp, "hp": p.hp, "ammo": p.weapons.ammo.duplicate(), "reserve": p.weapons.reserve.duplicate(), "alive": h.alive_count, "drops": Game.loot.save_state()}
func _cheat() -> void:
	RunSave.erase(); await fresh(1_000_000, 21); var life := Platform.stat("kills"); await village(); await shop({"minigun": 2, "pump": 1}, ["frag", "cryomine"]); p.teleport(ground(2, -14)); cmd(&"siren", &"cmd_set_volume", [60]); await hunt(15.0); hurt_some(); Economy.bank.usd = 5000; await secs(1.0); await pause(); var was := purse(); var full := print_of(); var worst := 0
	for k in 6:
		await to_menu(); if not await load_run(): check(false, "load %d" % k); return
		if k == 0: check(get_tree().paused, "load %d: paused at first" % (k + 1))
		var now := purse(); if not get_tree().paused: worst += 1
		for r: String in ["usd"]: if now.bank[r] > was.bank[r]: worst += 1; note("load %d: %s %d, was %d" % [k + 1, r, now.bank[r], was.bank[r]])
		if now.kills > was.kills or now.time < was.time: worst += 1; note("load %d: kills %d, was %d; clock %f, was %f" % [k + 1, now.kills, was.kills, now.time, was.time])
	check(worst == 0, "six loads: never paid, never closer to the goal"); compare(was, purse(), "purse after six loads"); compare(full, print_of(), "world after six loads"); check(GameState.continued == 6, "all six are counted (%d)" % GameState.continued)
	# The same again, but with one step played after each load: the pause must not refill anything.
	var usd: int = Economy.bank.usd; var kills := GameState.kills
	for k in 4: await unpause(); await pause(); await to_menu(); await load_run()
	check(Economy.bank.usd - usd < 3000 and GameState.kills - kills < 60, "a few frames between loads bring next to nothing ($%d, %d kills)" % [Economy.bank.usd - usd, GameState.kills - kills])
	# Kills made between the counter's last tick and the pause must count once, not again after every load.
	for k in 5: await unpause(); await steps(63 + k * 11); GameState.add_kills(100 + k, 1); await steps(1); await pause(); await wait(1.3); await to_menu(); await load_run()
	await unpause(); await wait(1.3); await pause(); check(GameState.kills > 500 and Platform.stat("kills") - life == GameState.kills, "lifetime kills grew by %d in a run of %d" % [Platform.stat("kills") - life, GameState.kills]); await to_menu(); RunSave.erase()

# ---------------------------------------------------------------- the window, for real

## Windowed: waits to be closed from outside (tools/save_test.sh sends the message a click on X sends).
func _closing() -> void:
	RunSave.erase(); await fresh(1_000_000, 31); await secs(2.0); put_file("user://closing.var", OS.get_process_id()); print("READY pid=%d" % OS.get_process_id()); await get_tree().create_timer(60.0).timeout; check(false, "nobody closed the window")
func _closed() -> void: var sl := RunSave.slot(); check(not sl.is_empty() and sl.why == "" and sl.data.head.time > 1.0, "a closed window left a save (%.1f s in)" % (sl.data.head.time if not sl.is_empty() else -1.0))

# ---------------------------------------------------------------- the menu

func key(code: Key) -> void:
	for d in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = d; Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame
func pad(btn: JoyButton) -> void:
	for d in [true, false]:
		var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = btn; e.pressed = d; e.pressure = 1.0 if d else 0.0; Input.parse_input_event(e); for k in 4: await get_tree().process_frame
func click(c: Control, window := true) -> void:
	var at := get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5));  # In pixels of the window.
	var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; _give(m, window); await get_tree().process_frame; await get_tree().process_frame
	for d in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = at; e.global_position = at; _give(e, window); await get_tree().process_frame; await get_tree().process_frame
func _give(e: InputEvent, window: bool) -> void:
	if window: Input.parse_input_event(e)
	else: get_viewport().push_input(e)
func shot(n: String) -> void:
	if DisplayServer.get_name() == "headless" or not Game.flag("out"): return
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s.png" % [Game.arg("out"), n])
func wait(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
## Continue by mouse again and again, with a trace of everything the window got: does one ever go missing?
func _clicks() -> void:
	RunSave.erase(); await fresh(1_000_000, 13); lot(); await steps(3); await to_menu(); await wait(1.2)
	var ear := ClickEar.new(); add_child(ear); ear.process_mode = Node.PROCESS_MODE_ALWAYS; var bad := 0
	for k in 12:
		if k == 6: get_window().size = Vector2i(1920, 1080); await wait(0.8)
		var b: TinButton = main.menu._nav[0]; ear.got.clear(); var hits := [0]; b.pressed.connect(func() -> void: hits[0] += 1); var had := GameState.continued; var at := b.get_global_transform_with_canvas() * (b.size * 0.5); var f0 := Engine.get_process_frames(); var t0 := Time.get_ticks_msec()
		await click(b, k % 2 == 0); var ms := Time.get_ticks_msec() - t0; await steps(6); var ok := GameState.active() and GameState.continued == had + 1
		if not ok: bad += 1
		print("NOTE  %d %s: %s, pressed %d, at %s of %s, %d frames %d ms, focus %s, continued %d to %d, active %s, events %s" % [k, "window" if k % 2 == 0 else "viewport", "ok" if ok else "MISSED", hits[0], at, b.get_global_rect() if is_instance_valid(b) else "gone", Engine.get_process_frames() - f0, ms, get_window().has_focus(), had, GameState.continued, GameState.active(), ear.got])
		await wait(1.0)
		if not ok: print("NOTE  a second later: continued %d, active %s" % [GameState.continued, GameState.active()])
		if GameState.active(): await to_menu(); await wait(0.8)
	check(bad == 0, "%d of 12 clicks on Continue went missing" % bad)
class ClickEar extends Node:
	var got: Array[String] = []
	func _input(e: InputEvent) -> void:
		if e is InputEventMouse: got.append("%s%s dev%d" % ["move" if e is InputEventMouseMotion else "down" if e.pressed else "up", Vector2i(e.position), e.device])
func _menu() -> void:
	RunSave.erase(); await fresh(1_000_000, 13); GameState.run_time = 4 * 3600 + 59 * 60 + 48; GameState.kills = 987_654; GameState._next_ms = 6; lot(); await big_village(); await shop({"railgun": 1, "minigun": 1, "sniper": 1}, []); s.volume = 390; Economy.bank.usd = 2_345_678_901; await steps(3); await pause(); await to_menu(); await wait(1.2); var m: MainMenu = main.menu
	for size: Vector2i in [Vector2i(1280, 800), Vector2i(1920, 1080)]:
		get_window().size = size; await wait(0.8); var view := get_viewport().get_visible_rect(); var bottom := 0.0
		for c in m._nav:
			var r := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size); bottom = maxf(bottom, r.end.y)
			if not view.encloses(r): check(false, "%s: %s on screen %s" % [size, c.text, r])
			var need := UI.width(c.text, c.font_size, UI.black) + c.size.y * 0.32 + minf(c.size.y * 0.58, c.font_size * 1.5) + c.font_size * 0.4; if need > c.size.x - 12.0: check(false, "%s: '%s' is %d wide, the plate %d" % [size, c.text, need, c.size.x])
			if c.sub != "": var w := UI.width(c.sub, int(c.font_size * 0.68)) + c.size.y * 0.32 + minf(c.size.y * 0.58, c.font_size * 1.5) + c.font_size * 0.4; check(w < c.size.x - 8.0, "%s: '%s' fits (%d of %d)" % [size, c.sub, w, c.size.x])
		for i in m._nav.size() - 1: if m._nav[i].position.y + m._nav[i].size.y > m._nav[i + 1].position.y: check(false, "%s overlaps the next" % m._nav[i].text)
		check(bottom < view.end.y, "%s: the list ends at %d of %d" % [size, bottom, view.end.y]); await shot("menu_%dx%d" % [size.x, size.y]); m.go("solo"); await wait(0.7); press(m._page, "Crank the Siren"); await wait(0.3); await shot("ask_%dx%d" % [size.x, size.y]); m.go(""); await wait(0.3)
	# Keys: the first thing under the cursor keys is Continue, and the rest follow from top to bottom.
	m._nav[0].grab_focus(); await wait(0.1); var order: Array[String] = []
	for k in m._nav.size(): var f := get_viewport().gui_get_focus_owner(); order.append((f as TinButton).text if f is TinButton else str(f)); await key(KEY_DOWN)
	check(order == (m._nav.map(func(x: TinButton) -> String: return x.text) as Array), "arrow keys: %s" % ", ".join(order)); m._nav[0].grab_focus(); await wait(0.1); await key(KEY_ENTER); await steps(6); check(GameState.active() and GameState.continued == 1 and get_tree().paused, "Enter continues"); await shot("ready"); await to_menu(); await wait(0.8); m = main.menu
	for k in 40:  # The buttons slide in, slowly on a busy machine.
		var x := m._nav[0].get_global_rect().position.x; await wait(0.1)
		if x > 0.0 and is_equal_approx(x, m._nav[0].get_global_rect().position.x): break
	var ear := ClickEar.new(); add_child(ear); ear.process_mode = Node.PROCESS_MODE_ALWAYS; var hits := [0]; m._nav[0].pressed.connect(func() -> void: hits[0] += 1); var spot := m._nav[0].get_global_rect(); var was_at := get_viewport().get_mouse_position(); var t0 := Time.get_ticks_msec()
	var had := GameState.continued; await click(m._nav[0]); var ms := Time.get_ticks_msec() - t0; await steps(6)
	print("NOTE  click: pressed %d, button %s, now %s, mouse was %s, window %s, %d ms, page '%s', busy %s, events %s" % [hits[0], spot, m._nav[0].get_global_rect() if is_instance_valid(m) and is_instance_valid(m._nav[0]) else "gone", was_at, get_window().size, ms, m.page if is_instance_valid(m) else "-", GameState.active(), ear.got]); ear.queue_free()
	check(GameState.active() and GameState.continued == had + 1, "a click continues (window focus %s, mouse over %s)" % [get_window().has_focus(), get_viewport().gui_get_hovered_control()]); await to_menu(); await wait(0.8); m = main.menu
	await pad(JOY_BUTTON_DPAD_DOWN); await wait(0.1); var at := Pad.nav.cur; check(at == m._nav[0], "the pad starts on %s" % ((at as TinButton).text if at is TinButton else str(at))); order.clear()
	for k in m._nav.size(): order.append((Pad.nav.cur as TinButton).text if Pad.nav.cur is TinButton else "-"); await pad(JOY_BUTTON_DPAD_DOWN)
	check(order == (m._nav.map(func(x: TinButton) -> String: return x.text) as Array), "D-pad: %s" % ", ".join(order)); for k in 8: await pad(JOY_BUTTON_DPAD_UP)
	had = GameState.continued; await pad(JOY_BUTTON_A); await steps(6); check(GameState.active() and GameState.continued == had + 1, "A continues"); await pad(JOY_BUTTON_A); await steps(4); check(not get_tree().paused and GameState.active(), "and A again lets it run"); await pause(); await to_menu(); await wait(0.6)
	for pg: String in ["solo", "coop", "records", "settings", "credits"]: main.menu.go(pg); await wait(0.2); await pad(JOY_BUTTON_B); await wait(0.1); var c := Pad.nav.cur; check(c is TinButton and main.menu._nav.find(c) == ["solo", "coop", "talents", "records", "settings", "credits"].find(pg) + 1, "B from %s goes back to %s" % [pg, (c as TinButton).text if c is TinButton else str(c)])
	put_bytes(RunSave.PATH, PackedByteArray([1, 2, 3])); DirAccess.remove_absolute(RunSave.BACKUP); menu_again(); await wait(1.0); main.menu._nav[0].pressed.emit(); await wait(0.4); await shot("broken"); check(main.menu._note != "", "broken: %s" % main.menu._note); RunSave.erase(); menu_again(); await wait(1.0); check(main.menu._nav[0].text == "Play solo" and main.menu._nav.size() == 7, "no save, no Continue"); await shot("none")
