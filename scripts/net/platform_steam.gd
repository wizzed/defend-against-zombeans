class_name PlatformSteam extends RefCounted
## Steam through the GodotSteam extension. Every call goes through the singleton by name, so the
## project compiles and runs without the extension; it then simply never gets created.
## Setup and dashboard work: docs/STEAM.md. Written against GodotSteam 4.14+ (Steamworks 1.62).
const RESULT_OK := 1
const LOBBY_FRIENDS := 1
const SORT_DESCENDING := 2
const DISPLAY_NUMERIC := 1
## Stats defined in Steamworks. Others stay local.
const STATS: Array[String] = ["kills", "wins", "runs", "revives", "headshots", "built", "bosses"]

var error := ""
var lobby := 0
var _s: Object
var _p: Node
var _boards := {}                ## name -> handle
var _queue: Array[Dictionary] = []
var _busy := {}
var _store_t := 0
var _dirty := false

static func available() -> bool: return Engine.has_singleton("Steam") and not Game.flag("nosteam")

func _init(platform: Node) -> void: _p = platform; _s = Engine.get_singleton("Steam")

func open() -> bool:
	var id := int(ProjectSettings.get_setting("steam/initialization/app_id", 0))
	var r = _s.call("steamInitEx", id, false)
	if not r is Dictionary or int(r.get("status", 1)) != 0:
		error = str(r.get("verbal", "init failed")) if r is Dictionary else "init failed"
		return false
	_on("leaderboard_find_result", _board_found)
	_on("leaderboard_score_uploaded", func(_ok: Variant, _h: Variant, _score: Variant) -> void: _next())
	_on("leaderboard_scores_downloaded", _board_loaded)
	_on("overlay_toggled", func(on: Variant, _a: Variant = null, _b: Variant = null) -> void: _p.on_overlay(bool(on)))
	_on("gamepad_text_input_dismissed", _typed)
	_on("lobby_created", _lobby_created)
	_on("lobby_joined", _lobby_joined)
	_on("join_requested", func(l: int, _friend: int) -> void: join_lobby(l))
	# Achievements earned offline catch up now.
	for a: String in _p.local.unlocked: unlock(a)
	# Started from an invite: "+connect_lobby <id>".
	var args := OS.get_cmdline_args(); var k := args.find("+connect_lobby")
	if k >= 0 and k + 1 < args.size(): join_lobby.call_deferred(int(args[k + 1]))
	return true

func _on(sig: String, to: Callable) -> void:
	if _s.has_signal(sig): _s.connect(sig, to)

func poll() -> void:
	_s.call("run_callbacks")
	# Steam rate limits storeStats, and one write a minute is plenty.
	if _dirty and Time.get_ticks_msec() - _store_t > 60_000: _store()

func _store() -> void: _dirty = false; _store_t = Time.get_ticks_msec(); _s.call("storeStats")

var _field: LineEdit
func type_text(e: LineEdit) -> bool:
	if not _s.has_method("showGamepadTextInput"): return false
	# Normal text, one line. Says no outside Big Picture and the Deck.
	if not bool(_s.call("showGamepadTextInput", 0, 0, e.placeholder_text, e.max_length if e.max_length > 0 else 64, e.text)): return false
	_field = e; return true
func _typed(ok: Variant, text: Variant = "", _app: Variant = 0) -> void:
	if bool(ok) and is_instance_valid(_field): _field.text = str(text); _field.text_changed.emit(_field.text)
	_field = null

# ---------------------------------------------------------------- achievements and stats

func unlock(id: String) -> void: _s.call("setAchievement", id); _store()
func set_stat(key: String, v: float) -> void:
	if key in STATS: _s.call("setStatInt", key, int(v)); _dirty = true

# ---------------------------------------------------------------- leaderboards, one request at a time

const DETAILS := 8
func submit_score(board: String, score: int, details := PackedInt32Array()) -> void: _push({"do": "put", "board": board, "score": mini(score, 0x7FFFFFFF), "details": details})
func load_board(board: String, scope: String) -> void: _push({"do": "get", "board": board, "scope": scope})
func _push(job: Dictionary) -> void:
	_queue.append(job)
	if _busy.is_empty(): _next()
func _next() -> void:
	_busy = {}
	if _queue.is_empty(): return
	_busy = _queue.pop_front()
	if _boards.has(_busy.board): _run()
	else: _s.call("findOrCreateLeaderboard", _busy.board, SORT_DESCENDING, DISPLAY_NUMERIC)
func _board_found(handle: int, found: int) -> void:
	if _busy.is_empty(): return
	if found == 0: _next(); return
	_boards[_busy.board] = handle; _run()
func _run() -> void:
	var h: int = _boards[_busy.board]
	if _busy.do == "put": _s.call("uploadLeaderboardScore", _busy.score, true, _busy.details, h)
	else:
		var kind: int = {"global": 0, "around": 1, "friends": 2}.get(_busy.scope, 0)
		# Steam leaves the details out unless it is told how many to fetch.
		if _s.has_method("setLeaderboardDetailsMax"): _s.call("setLeaderboardDetailsMax", DETAILS)
		_s.call("downloadLeaderboardEntries", -10 if kind == 1 else 1, 10 if kind == 1 else 50, kind, h)
func _board_loaded(_msg: Variant, _handle: Variant, rows: Array) -> void:
	var out := []; var me: int = _s.call("getSteamID")
	for r: Dictionary in rows:
		var who: int = r.get("steam_id", 0)
		out.append({"rank": r.get("global_rank", 0), "name": _s.call("getFriendPersonaName", who), "score": int(r.get("score", 0)), "me": who == me, "details": PackedInt32Array(r.get("details", []))})
	var b: String = _busy.get("board", "")
	_next()
	_p.board_loaded.emit(b, out)

# ---------------------------------------------------------------- presence, lobbies, invites

func presence(text: String, players: int) -> void:
	_s.call("setRichPresence", "status", text)
	_s.call("setRichPresence", "steam_display", "#Status")
	_s.call("setRichPresence", "steam_player_group", str(lobby) if lobby else "")
	_s.call("setRichPresence", "steam_player_group_size", str(players) if lobby else "")

static func has_peer() -> bool: return ClassDB.class_exists("SteamMultiplayerPeer")

func host_lobby() -> void:
	if not has_peer(): Net.host_game(); return
	leave_lobby()
	_s.call("createLobby", LOBBY_FRIENDS, Net.MAX_PLAYERS)
func _lobby_created(result: int, id: int) -> void:
	if result != RESULT_OK: Net._fail("Steam could not open a lobby."); return
	lobby = id
	_s.call("setLobbyData", id, "version", Net.version())
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	if peer.call("create_host", 0) != OK: Net._fail("Steam networking is not ready yet. Try again."); return
	Net.leave(); Net.host_with(peer)
	Net.peers_changed.connect(_watch)
func join_lobby(id: int) -> void:
	_p.invite_accepted.emit()
	_s.call("joinLobby", id)
func _lobby_joined(id: int, _perm: Variant, _locked: Variant, response: int) -> void:
	var owner: int = _s.call("getLobbyOwner", id)
	if owner == int(_s.call("getSteamID")): return
	if response != RESULT_OK: Net._fail("That lobby is gone or full."); return
	if not has_peer(): Net._fail("This build has no Steam networking."); return
	Net.leave(); lobby = id
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	if peer.call("create_client", owner, 0) != OK: Net._fail("Could not reach the host over Steam."); return
	Net.join_with(peer, str(_s.call("getFriendPersonaName", owner)))
	Net.peers_changed.connect(_watch)
func _watch() -> void:
	if not Net.online: leave_lobby()
func leave_lobby() -> void:
	if Net.peers_changed.is_connected(_watch): Net.peers_changed.disconnect(_watch)
	if lobby: _s.call("leaveLobby", lobby); lobby = 0
func invite() -> void:
	if lobby: _s.call("activateGameOverlayInviteDialog", lobby)
