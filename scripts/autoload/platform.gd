extends Node
## Storefront layer. The game only talks to this, so Steam plugs in here and nowhere else.
## Backends: PlatformLocal (always there, saves to user://platform.json) and PlatformSteam
## (only when the GodotSteam extension is installed and the Steam client is running).
signal achievement_unlocked(id: String)
## entries: [{rank, name, score, me, details}], details as in submit_score.
signal board_loaded(board: String, entries: Array)
## The overlay opened or closed.
signal overlay_changed(open: bool)
## Accepted a friend's invite. The menu may show "Joining"; the join itself is already under way.
signal invite_accepted

var backend_name := "local"
## id -> {id, name, desc, when, hidden}
var achievements: Dictionary[String, Dictionary] = {}
var local: PlatformLocal
var steam: PlatformSteam
var tracker: AchievementTracker
var _presence := ""
var _presence_t := 0.0
var _paused_by_overlay := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var list = JSON.parse_string(FileAccess.get_file_as_string("res://data/achievements.json"))
	if list is Array:
		for a: Dictionary in list: achievements[a.id] = a
	local = PlatformLocal.new(); local.open()
	if PlatformSteam.available():
		steam = PlatformSteam.new(self)
		if steam.open(): backend_name = "steam"
		else: push_warning("Steam: %s" % steam.error); steam = null
	tracker = AchievementTracker.new(); tracker.name = "Tracker"; add_child(tracker)

func _process(dt: float) -> void:
	if steam: steam.poll()
	_presence_t -= dt
	if _presence_t <= 0.0: _presence_t = 5.0; _update_presence()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and local: local.save()

# ---------------------------------------------------------------- achievements and stats

func unlock(id: String) -> void:
	if not achievements.has(id): push_warning("Unknown achievement %s" % id); return
	# Always recorded locally too, so progress survives a run played offline.
	var fresh := local.unlock(id)
	if steam: steam.unlock(id)
	if fresh: achievement_unlocked.emit(id)
func has_achievement(id: String) -> bool: return local.unlocked.has(id)
## Lifetime counters: kills, runs, wins, revives, headshots, built, ...
func add_stat(key: String, amount: float) -> void:
	if amount == 0.0: return
	local.stats[key] = local.stats.get(key, 0.0) + amount; local.dirty = true
	if steam: steam.set_stat(key, local.stats[key])
func stat(key: String) -> float: return local.stats.get(key, 0.0)

# ---------------------------------------------------------------- leaderboards

## Raise this with every change of balance or rules that makes old scores unfair to compare. New boards start empty.
const RULES := 3
## Ending of the second board of each kind, for wins without talents. They count for the first one too.
const PLAIN := "_plain"
## One board per player count, goal, map and rules version, e.g. "score_1000k_2p_v3" or "score_50k_1p_ring_v3". The highest score is on top, see RunScore.
static func board_name(players: int, goal: int) -> String:
	return "score_%dk_%dp%s_v%d" % [goal / 1000, clampi(players, 1, 4), "" if Terrain.canyon() else "_ring", RULES]
## details travel with it: the kills of each of the five tiers, how many of them fell to players, the seconds it took and the most
## guns that stood at once.
func submit_score(board: String, score: int, details := PackedInt32Array()) -> void:
	if score <= 0: return
	local.submit_score(board, score, str(Settings.get_v("player_name")), details)
	if steam: steam.submit_score(board, score, details)
## Best score on this machine, or 0.
func best_score(board: String) -> int: return local.best_score(board)
## Answers through board_loaded. scope: global | friends | around
func load_board(board: String, scope := "global") -> void:
	if steam: steam.load_board(board, scope)
	else: board_loaded.emit.call_deferred(board, local.entries(board))

# ---------------------------------------------------------------- friends

func can_invite() -> bool: return steam != null and Net.online and Net.is_host()
## Host over Steam: friends can join from their list. Falls back to ENet without Steam.
func host_online() -> Error:
	if steam: steam.host_lobby(); return OK
	return Net.host_game()
func invite() -> void:
	if steam: steam.invite()

## Steam's own keyboard for a text field, on a Deck or in Big Picture. False when there is none.
func type_text(e: LineEdit) -> bool: return steam != null and steam.type_text(e)

# ---------------------------------------------------------------- presence and overlay

func _update_presence() -> void:
	var text := "In the menu"
	if GameState.active() and Game.world:
		if GameState.phase == GameState.Phase.BOSS: text = "Fighting The Colossus"
		elif Game.siren and Game.siren.relaxed: text = "Relaxing at %s kills" % Economy.short(GameState.kills)
		else: text = "%s kills, Siren at %d%%" % [Economy.short(GameState.kills), Game.siren.volume if Game.siren else 0]
	elif Net.online: text = "In a lobby (%d of %d)" % [Net.player_count(), Net.MAX_PLAYERS]
	if text == _presence: return
	_presence = text
	if steam: steam.presence(text, Net.player_count() if Net.online else 0)

## Called by the backend. Only a solo run may stop: friends keep fighting.
func on_overlay(open: bool) -> void:
	overlay_changed.emit(open)
	if open and not Net.online and GameState.active() and not get_tree().paused: get_tree().paused = true; _paused_by_overlay = true
	elif not open and _paused_by_overlay: get_tree().paused = false; _paused_by_overlay = false
