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
	func uploadLeaderboardScore(ms: int, _keep: bool, _d: PackedInt32Array, h: int) -> void: log.append("put %d %d" % [ms, h]); leaderboard_score_uploaded.emit.call_deferred(1, h, {})
	func downloadLeaderboardEntries(_a: int, _b: int, _k: int, h: int) -> void: leaderboard_scores_downloaded.emit.call_deferred("", h, [{"score": 61500, "steam_id": 5, "global_rank": 1}])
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
	var b := Platform.board_name(2, 1_000_000); check(b == "clear_1000k_2p" + ("" if Terrain.canyon() else "_ring"), b)
	Platform.submit_time(b, 90.0); Platform.submit_time(b, 61.5); Platform.submit_time(b, 200.0)
	var again := PlatformLocal.new(); again.open()
	check(again.best_time(b) == 61.5 and again.unlocked.has("first_blood") and again.stats.kills >= 41, "records survive a restart")
	var f := FileAccess.open(PlatformLocal.PATH, FileAccess.WRITE); f.store_string("{broken"); f.close()
	again = PlatformLocal.new(); again.open()
	check(again.best_time(b) == 61.5, "a damaged file falls back to the backup")
	# A whole fake run, through the same signals the game uses.
	Game.args["achievements"] = "1"
	GameState.reset(1); GameState.goal = 1_000_000; GameState.phase = GameState.Phase.MENU
	GameState.set_phase(GameState.Phase.PLAYING)
	GameState.kills = 1_000_000; GameState.run_time = 3000.0; GameState.stat(1, "kills", 5)
	GameState.set_phase(GameState.Phase.VICTORY)
	for id: String in ["colossus", "under_60", "kills_1m", "solo_win", "no_relax"]: check(Platform.has_achievement(id), "earned %s" % id)
	check(not Platform.has_achievement("four_beans") and not Platform.has_achievement("strict_win"), "did not earn the others")
	check(Platform.best_time("clear_1000k_1p") == 3000.0, "time went on the board")
	# Steam.
	var fake := FakeSteam.new(); Engine.register_singleton("Steam", fake)
	var s := PlatformSteam.new(Platform); check(PlatformSteam.available() and s.open(), "Steam backend opens")
	Platform.steam = s
	check("ach first_blood" in fake.log, "offline unlocks catch up")
	Platform.submit_time("clear_100k_1p", 12.345); Platform.load_board("clear_100k_1p")
	var got: Array = await Platform.board_loaded
	check("put 12345 77" in fake.log and got[1][0].me and got[1][0].seconds == 61.5, "leaderboard round trip")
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
