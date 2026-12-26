extends Node
## Achievements, local records, and the Steam backend against a stand-in for the GodotSteam singleton.
## Run: tools/gd.sh net --headless res://scripts/tests/test_net_platform.tscn
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1

class FakeSteam extends Object:
	signal leaderboard_find_result(handle: int, found: int)
	signal leaderboard_score_uploaded(ok: int, handle: int, score: Dictionary)
	signal leaderboard_scores_downloaded(msg: String, handle: int, rows: Array)
	signal overlay_toggled(on: bool, user: bool, app: int)
	signal lobby_created(result: int, id: int)
	signal lobby_joined(id: int, perm: int, locked: bool, response: int)
	signal join_requested(lobby: int, friend: int)
	var log := []
	func steamInitEx(_id: int, _embed: bool) -> Dictionary: return {"status": 0, "verbal": "ok"}
	func run_callbacks() -> void: pass
	func setAchievement(n: String) -> bool: log.append("ach " + n); return true
	func setStatInt(n: String, v: int) -> bool: log.append("stat %s %d" % [n, v]); return true
	func storeStats() -> bool: return true
	func findOrCreateLeaderboard(n: String, sort: int, disp: int) -> void: log.append("find %s %d %d" % [n, sort, disp]); leaderboard_find_result.emit.call_deferred(77, 1)
	func uploadLeaderboardScore(ms: int, _keep: bool, d: PackedInt32Array, h: int) -> void: log.append("put %d %d" % [ms, h]); log.append("details %s" % str(Array(d))); leaderboard_score_uploaded.emit.call_deferred(1, h, {})
	func downloadLeaderboardEntries(_a: int, _b: int, _k: int, h: int) -> void: leaderboard_scores_downloaded.emit.call_deferred("", h, [{"score": 61500, "steam_id": 5, "global_rank": 1, "details": PackedInt32Array([5, 4, 3, 2, 1, 6])}])
	func getSteamID() -> int: return 5
	func getFriendPersonaName(_id: int) -> String: return "Me"
	func setRichPresence(k: String, v: String) -> bool: log.append("rp %s=%s" % [k, v]); return true
	func createLobby(_t: int, _n: int) -> void: lobby_created.emit.call_deferred(1, 900)
	func setLobbyData(_l: int, _k: String, _v: String) -> bool: return true
	func leaveLobby(_l: int) -> void: log.append("leave")
	func joinLobby(l: int) -> void: lobby_joined.emit.call_deferred(l, 0, false, 1)
	func getLobbyOwner(_l: int) -> int: return 6
	func activateGameOverlayInviteDialog(_l: int) -> void: pass

func _ready() -> void:
	check(Platform.backend_name == "local", "no Steam, local backend")
	check(Platform.achievements.size() >= 25, "%d achievements" % Platform.achievements.size())
	var m: Dictionary = Platform.tracker.metrics(false); var bad := []
	for a: Dictionary in Platform.achievements.values():
		for c: Array in a.when:
			if not m.has(c[0]) or not c[1] in [">=", "<", "=="]: bad.append(a.id)
	check(bad.is_empty(), "every condition names a real metric %s" % [bad])
	check(AchievementTracker.passes([["kills", ">=", 10], ["won", "==", 1]], {"kills": 12, "won": 1}) and not AchievementTracker.passes([["time", "<", 10]], {"time": 10}), "conditions evaluate")
	Platform.unlock("first_blood"); Platform.add_stat("kills", 41)
	var b := Platform.board_name(2, 1_000_000); check(b == "score_1000k_2p" + ("" if Terrain.canyon() else "_ring") + "_v%d" % Platform.RULES, b)
	Platform.submit_score(b, 900); Platform.submit_score(b, 6150); Platform.submit_score(b, 200)
	var again := PlatformLocal.new(); again.open()
	check(again.best_score(b) == 6150 and again.unlocked.has("first_blood") and again.stats.kills >= 41, "records survive a restart")
	var f := FileAccess.open(PlatformLocal.PATH, FileAccess.WRITE); f.store_string("{broken"); f.close()
	again = PlatformLocal.new(); again.open()
	check(again.best_score(b) == 6150, "a damaged file falls back to the backup")
	_top_ten()
	# A whole fake run, through the same signals the game uses.
	Game.args["achievements"] = "1"
	GameState.reset(1); GameState.goal = 1_000_000; GameState.phase = GameState.Phase.MENU
	GameState.set_phase(GameState.Phase.PLAYING)
	GameState.kills = 1_000_000; GameState.run_time = 3000.0; GameState.stat(1, "kills", 5)
	GameState.set_phase(GameState.Phase.VICTORY)
	for id: String in ["colossus", "under_60", "kills_1m", "solo_win", "no_relax"]: check(Platform.has_achievement(id), "earned %s" % id)
	check(not Platform.has_achievement("four_beans"), "did not earn the other")
	check(Platform.best_score(Platform.board_name(1, 1_000_000)) == maxi(0, int(Records.current().score)), "the score went on the board")
	# Steam.
	var fake := FakeSteam.new(); Engine.register_singleton("Steam", fake)
	var s := PlatformSteam.new(Platform); check(PlatformSteam.available() and s.open(), "Steam backend opens")
	Platform.steam = s
	check("ach first_blood" in fake.log, "offline unlocks catch up")
	Platform.submit_score("score_100k_1p", 12345, PackedInt32Array([50, 40, 30, 20, 10, 60])); Platform.load_board("score_100k_1p")
	var got: Array = await Platform.board_loaded
	check("put 12345 77" in fake.log and "find score_100k_1p 2 1" in fake.log and got[1][0].me and got[1][0].score == 61500, "leaderboard round trip")
	check("details [50, 40, 30, 20, 10, 60]" in fake.log and Array(got[1][0].details) == [5, 4, 3, 2, 1, 6], "kills by tier and by players travel with it")
	Platform._presence = ""; Platform._update_presence()
	check(fake.log.any(func(l: String) -> bool: return l.begins_with("rp status=")), "rich presence")
	GameState.phase = GameState.Phase.PLAYING
	fake.overlay_toggled.emit(true, true, 1); check(get_tree().paused, "overlay pauses a solo run")
	fake.overlay_toggled.emit(false, true, 1); check(not get_tree().paused, "and lets it go on")
	GameState.phase = GameState.Phase.MENU
	Platform.host_online(); await get_tree().create_timer(0.3).timeout
	check(Net.online and Net.is_host(), "hosting falls back to ENet without SteamMultiplayerPeer")
	Net.leave()
	fake.join_requested.emit(900, 6); await get_tree().create_timer(0.3).timeout
	check("Steam networking" in Net.last_error, "invite without it explains itself: %s" % Net.last_error)
	Platform.steam = null; Engine.unregister_singleton("Steam"); fake.free()
	print("RESULT %s" % ("OK" if fails == 0 else "%d FAILED" % fails)); get_tree().quit(fails)

## Three runs, three rankings, and a file from before there were any.
func _top_ten() -> void:
	GameState.reset(1); GameState.goal = 1_000_000
	var was := {"time": 3000.0, "splits": [], "seed": 1}; var k := Records.key(1, 1_000_000)
	var f := FileAccess.open(Records.PATH, FileAccess.WRITE); f.store_string(JSON.stringify({"runs": {k: was}, "flags": {"guide_done": true}})); f.close(); Records._d = {}
	var times := func(by: StringName) -> Array: return Records.top(1, 1_000_000, &"", by).map(func(r: Dictionary) -> float: return float(r.time))
	check(times.call(&"time") == [3000.0] and Records.best(1, 1_000_000).time == 3000.0 and Records.flag("guide_done"), "an old file loads, its best opens the list")
	check(Records.score_text(Records.top(1, 1_000_000)[0], &"kinds") == "not counted" and Records.score_text(Records.top(1, 1_000_000)[0], &"hand") == "not counted", "and its kills were not counted")
	# kinds: tier 1 by the village, tier 1 by players, tier 2 by the village ...
	Records.submit({"time": 2000.0, "continued": 0, "auto": 0.0, "idle": 0.0, "kinds": [90, 10, 0, 0, 0, 0, 0, 0, 0, 0]})      # fastest, 10% by hand
	Records.submit({"time": 2500.0, "continued": 0, "auto": 1000.0, "idle": 990.0, "kinds": [0, 0, 0, 0, 0, 0, 0, 0, 98, 2]})   # toughest, hands off
	Records.submit({"time": 2800.0, "continued": 1, "auto": 0.0, "idle": 0.0, "kinds": [20, 80, 0, 0, 0, 0, 0, 0, 0, 0]})      # 80% by hand, continued
	Records._d = {}   # From disk again.
	check(times.call(&"time") == [2000.0, 2500.0, 2800.0, 3000.0], "by time %s" % str(times.call(&"time")))
	check(times.call(&"kinds") == [2500.0, 2000.0, 2800.0, 3000.0], "by toughest horde %s" % str(times.call(&"kinds")))
	check(times.call(&"hand") == [2800.0, 2000.0, 2500.0, 3000.0], "by players' share %s" % str(times.call(&"hand")))
	var all := Records.top(1, 1_000_000)
	check(Records.mark(all[1]) == "mostly by buildings" and Records.mark(all[2]) == "hands on, continued" and Records.score_text(all[2], &"hand") == "80% by players", "marked: %s, %s" % [Records.mark(all[1]), Records.mark(all[2])])
	check(Records.best(1, 1_000_000).time == 2000.0 and Records.top(2, 1_000_000).is_empty() and Records.top(1, 1_000_000, &"ring" if Terrain.canyon() else &"canyon").is_empty(), "other crews and maps have their own")
	for n in 30: Records.submit({"time": 4000.0 + n, "continued": 0, "auto": 0.0, "idle": 0.0, "kinds": [100, 0, 0, 0, 0, 0, 0, 0, 0, 0]})
	check(Records.top(1, 1_000_000).size() == 10 and Records._d.tops[k].size() <= 30, "ten are shown, the file stays small (%d)" % Records._d.tops[k].size())
	Records._data().runs = {}; Records._d.tops = {}; Records._save()
