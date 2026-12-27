extends Node
## Sound front door. Every sound is a file stem in assets/audio ("coin", "fire_pistol"); numbered files
## ("coin_1", "coin_2") are variations picked at random. Missing sounds are silent, never an error.
## Music, ambience and the siren song follow Game.siren and GameState by polling, so nobody has to drive them.

## The music moved to another act of the run (1 Hold, 2 Push, 3 Machine, 4 Stomp, 5 Colossus; see docs/BALANCE.md).
signal act_changed(act: int)
## The base border grew (true) or shrank (false). Fires once things have settled, on both maps.
signal front_moved(gained: bool)
## A warning that is only a sound, for whoever draws it: &"surge" (the horde got a push) or &"close" (a new crowd at the edge of the base). at is where it comes from.
signal warned(what: StringName, at: Vector3)

const DIRS: Array[String] = ["sfx", "ui", "music", "siren", "ambience"]
const VOICES_2D := 24
const VOICES_3D := 44
const LOOP_VOICES := 14
const PAN := 0.8
## Most new voices started in one frame. A thousand kills in a frame is a crunch, not a thousand voices.
const FRAME_BUDGET := 20

## prefix: [max voices, min ms between starts, priority, reach in meters, pitch jitter]. First match wins.
const RULES := [
	["dread_shot", 4, 70, 8, 230.0, 0.03], ["dread_hit", 4, 60, 7, 230.0, 0.05], ["dread_charge", 3, 90, 5, 170.0, 0.03], ["dread_wake", 1, 3000, 10, 420.0, 0.0],
	["dread_loop", 1, 0, 3, 260.0, 0.0], ["dread_", 1, 700, 9, 900.0, 0.02], ["stampede", 4, 0, 9, 300.0, 0.0], ["horde_far", 1, 0, 9, 420.0, 0.0],
	["horde_howl", 2, 900, 4, 330.0, 0.06], ["horde_close", 1, 3000, 10, 260.0, 0.02], ["front_", 1, 900, 10, 100.0, 0.0], ["act_rise", 1, 3000, 10, 100.0, 0.0], ["dawn_", 1, 500, 10, 900.0, 0.0],
	["gun_sub", 2, 90, 7, 90.0, 0.02], ["minigun_spinup", 1, 250, 8, 60.0, 0.0], ["minigun_spindown", 1, 250, 8, 60.0, 0.0], ["gun_", 4, 34, 7, 90.0, 0.03], ["kill_confirm", 3, 45, 8, 60.0, 0.0], ["kill_crowd", 2, 110, 8, 60.0, 0.04], ["kill_streak", 2, 200, 8, 60.0, 0.0], ["heartbeat", 1, 300, 9, 60.0, 0.0], ["critical", 1, 2000, 10, 60.0, 0.0], ["upgrade", 1, 100, 9, 60.0, 0.0],
	["fire_", 5, 28, 8, 150.0, 0.02], ["reload", 2, 80, 6, 25.0, 0.02], ["hit_head", 4, 32, 6, 60.0, 0.0],
	["hit_", 4, 38, 4, 60.0, 0.05], ["kill_pop_big", 3, 60, 5, 120.0, 0.05], ["kill_pop", 7, 20, 3, 90.0, 0.07],
	["explosion_big", 4, 70, 9, 420.0, 0.05], ["explosion_medium", 4, 60, 8, 260.0, 0.05], ["explosion_", 4, 50, 7, 190.0, 0.05],
	["turret_shell", 3, 70, 4, 220.0, 0.05], ["turret_rail", 3, 60, 4, 170.0, 0.04], ["turret_", 5, 36, 2, 100.0, 0.05],
	["artillery", 3, 120, 4, 160.0, 0.05], ["groan_apex", 2, 400, 5, 120.0, 0.05], ["groan_", 3, 140, 1, 55.0, 0.07],
	["zombie_", 4, 110, 1, 50.0, 0.07], ["horde_roar", 1, 1500, 8, 300.0, 0.03], ["coin", 5, 42, 5, 60.0, 0.0],
	["footstep", 3, 60, 2, 25.0, 0.02], ["wall_hit", 4, 60, 3, 80.0, 0.06], ["wall_break", 3, 80, 7, 160.0, 0.05],
	["alarm", 1, 2500, 10, 500.0, 0.0], ["siren_", 2, 200, 10, 900.0, 0.0],
	["colossus_", 3, 110, 10, 900.0, 0.03], ["miniboss", 3, 150, 10, 500.0, 0.03], ["boss", 2, 200, 10, 900.0, 0.0],
	["orbital", 2, 300, 9, 500.0, 0.0], ["rib_open", 1, 500, 10, 900.0, 0.0], ["herald", 2, 300, 7, 200.0, 0.02], ["shield", 3, 90, 5, 120.0, 0.0], ["build_upgrade", 4, 30, 5, 90.0, 0.0], ["build_sell", 4, 30, 5, 90.0, 0.0], ["harvest", 4, 30, 5, 90.0, 0.0],
	["victory", 1, 4000, 10, 100.0, 0.0], ["defeat", 1, 4000, 10, 100.0, 0.0], ["milestone", 1, 600, 10, 100.0, 0.0],
	["ui_", 4, 16, 9, 100.0, 0.02], ["thunder", 2, 300, 4, 900.0, 0.05], ["drone_", 3, 60, 1, 40.0, 0.04], ["soldier_", 3, 60, 2, 60.0, 0.05],
	["", 4, 30, 5, 90.0, 0.04],
]
const LOOPED: Array[StringName] = [&"fire_flamethrower", &"fire_cryo", &"fire_acidhose", &"minigun_spin", &"turret_laser_loop",
	&"turret_flame_loop", &"grinder_loop", &"coin_shimmer", &"decoy_music", &"sapper_fuse", &"horde_loop",
	&"horde_far", &"stampede_loop", &"dread_loop"]
## Your own trigger has a bus to itself, and the battle steps back from it. Only 2D calls count: a friend's gun is part of the battle.
const OWN: Array[String] = ["fire_", "gun_", "minigun", "hit_", "kill_confirm", "kill_crowd", "kill_streak", "reload", "dry_fire", "weapon_swap", "overheat"]
## The Siren's own noises follow its slider like the song does. When it blows up, that is an explosion like any other.
const NOT_SIREN: Array[String] = ["siren_explode"]
## Lifts the blasts back to where they were beside the battle when they still sat on the effects bus.
const HORN_UP := 3.0
## Seconds before the same warning is written on screen again.
const WARN_GAP := 30.0
## Warnings push the battle, the music and the siren down for as long as they sound.
const ALERTS: Array[String] = ["alarm", "miniboss_warn", "horde_close", "dread_wake", "sapper_fuse", "critical", "heartbeat"]
## The anthem of the last act: bass and drums, their hot layer (follows _heat), thin, drive, anthem. Before that the band grows with the Siren.
const ANTHEM := [0.45, 0.35, 0.00, 0.55, 1.00]
## The second fight song, "Hold the Fence": bones, band, everybody. It takes turns with the battle, one round each.
const FENCE: Array[StringName] = [&"music_fence_bed", &"music_fence_beat", &"music_fence_heat"]
const STEMS: Array[StringName] = [&"music_tense_1", &"music_tense_2", &"music_thin", &"music_drive", &"music_dawn", &"music_hero"]
## Other names for the same sound: [real name, volume offset, pitch].
const ALIAS := {
	&"step": [&"footstep", 10.0, 1.0], &"swap": [&"weapon_swap", 3.0, 1.0], &"ammo": [&"reload_done", 4.0, 1.0], &"wrench": [&"repair", 0.0, 1.0],
	&"salvage": [&"scrap", 2.0, 0.85], &"build_rotate": [&"ui_slider", 12.0, 0.8], &"buy": [&"ui_buy", 0.0, 1.0], &"deny": [&"ui_deny", 0.0, 1.0],
	&"respawn": [&"revive", 0.0, 1.0], &"clink": [&"grenade_bounce", 4.0, 1.0], &"boombox": [&"decoy_music", 0.0, 1.0],
	&"pickup_scr": [&"scrap", 0.0, 1.0], &"pickup_cor": [&"scrap", 0.0, 1.12], &"pickup_hrt": [&"harvest", 0.0, 1.0],
	&"explode_fire": [&"explosion_medium", 0.0, 1.0], &"explode_shell": [&"explosion_medium", 0.0, 0.95], &"explode_frost": [&"explosion_frost", 0.0, 1.0],
	&"explode_acid": [&"explosion_acid", 0.0, 1.0], &"explode_emp": [&"explosion_emp", 0.0, 1.0], &"explode_holy": [&"explosion_holy", 0.0, 1.0],
	&"mortar_hit": [&"explosion_medium", -1.0, 1.05], &"artillery_hit": [&"explosion_big", 0.0, 1.0], &"rocket_hit": [&"explosion_small", 1.0, 1.0],
	&"turret_gatling": [&"turret_bullet", 0.0, 1.0], &"turret_rifle": [&"turret_heavy", -1.0, 1.15], &"turret_tesla": [&"turret_arc", 0.0, 1.0],
	&"turret_mortar": [&"turret_shell", 0.0, 1.15], &"turret_artillery": [&"turret_shell", 3.0, 0.78],
	&"soldier_rifle": [&"turret_bullet", 1.0, 1.1], &"soldier_shotgun": [&"turret_heavy", 1.0, 0.85], &"soldier_rocket": [&"fire_rocketpod", -6.0, 1.15],
	&"build_hit": [&"wall_hit", 0.0, 1.0], &"build_break": [&"wall_break", 0.0, 1.0], &"breach": [&"alarm_breach", 0.0, 1.0],
	&"shield_down": [&"shield_break", 0.0, 1.0], &"orbital": [&"orbital_beam", 0.0, 1.0], &"spit": [&"spitter", 0.0, 1.0],
	&"overdrive": [&"overdrive_on", 0.0, 1.0], &"boss_step": [&"colossus_step", 0.0, 1.0], &"boss_slam": [&"explosion_big", 2.0, 0.75],
	&"boss_break": [&"wall_break", 5.0, 0.7], &"hulk_roar": [&"miniboss_roar_hulk", 0.0, 1.0], &"war_horn": [&"herald_horn", 5.0, 0.62],
	&"miniboss_alarm": [&"miniboss_warn", 0.0, 1.0], &"colossus_pain": [&"colossus_hurt", 0.0, 1.0], &"colossus_death": [&"boss_die", 0.0, 1.0],
	&"hover": [&"ui_hover", 0.0, 1.0], &"click": [&"ui_click", 0.0, 1.0], &"tick": [&"ui_slider", 0.0, 1.0], &"open": [&"ui_open", 0.0, 1.0],
	&"close": [&"ui_close", 0.0, 1.0], &"task": [&"shop_ping", 3.0, 1.0], &"dial": [&"ui_slider", 4.0, 0.85], &"unlock": [&"ui_unlock", 0.0, 1.0],
}
## Big moments push the music and siren down: [dB, hold seconds].
const DUCKS := {&"explosion_big": [5.0, 0.15], &"orbital_beam": [7.0, 6.0], &"siren_explode": [14.0, 4.0], &"colossus_roar": [7.0, 3.4],
	&"boss_die": [12.0, 6.5], &"miniboss_warn": [6.0, 2.2], &"horde_roar": [4.0, 1.2], &"alarm_breach": [5.0, 1.2], &"milestone": [6.0, 1.6], &"dawn_horn": [15.0, 4.5], &"dawn_beam": [8.0, 5.0], &"front_push": [10.0, 2.4], &"front_lost": [9.0, 2.4], &"act_rise": [6.0, 3.0], &"dread_open": [4.0, 2.5],
	&"victory": [30.0, 7.0], &"defeat": [30.0, 5.5]}
## Sound rolls its own dice. With the dice of the game, one sound more or less would change how a seed plays out.
var dice := RandomNumberGenerator.new()
## The minor ladder over D, the key of everything that plays: coins climb it. TICKS are the same notes from F, for the kill tick.
const PENTA: Array[int] = [0, 3, 5, 7, 10, 12]
const TICKS: Array[int] = [0, 2, 4, 7, 9, 12]
## The chords of the siren and the battle go round every eight bars. The songs themselves are longer: whole rounds, new verses.
const SIREN_LOOP := 8.0 * 4.0 * 60.0 / 90.0
const BEAT := 60.0 / 90.0

class Snd:
	var name: StringName
	var paths: PackedStringArray
	var streams: Array[AudioStream] = []
	var cap := 4; var gap := 30; var prio := 5; var reach := 90.0; var jitter := 0.04
	var loop := false; var is_ui := false; var siren := false; var own := false; var alert := false; var last_own := -100000
	var last := -100000; var last_d := 0.0; var last_var := -1; var skipped := 0; var asked := -100000

class Pool:
	var players: Array[Node] = []
	var ends := PackedInt64Array(); var starts := PackedInt64Array(); var prios := PackedInt32Array(); var owners: Array[Snd] = []

class Loop:
	var snd: Snd; var node: Node3D; var follows := false; var spatial := false; var pos := Vector3.ZERO
	var vol := 0.0; var pitch := 1.0; var gain := 0.0; var want := true; var until := 0; var p: Node; var audible := true

class Track:
	var p: AudioStreamPlayer; var sound: StringName; var gain := 0.0; var want := 0.0; var up := 0.6; var down := 0.5; var trim := 0.0

var _snd: Dictionary[StringName, Snd] = {}
var _p2 := Pool.new()
var _p3 := Pool.new()
var _loops := {}
var _free_loops: Array[Node] = []
var _rank_t := 0.0
var _budget := FRAME_BUDGET
var _warm: Array[Snd] = []
var _reading: Dictionary[String, bool] = {}   # long files still loading on a worker thread
var _mixed := -1.0
var _ear := Vector3.ZERO
var _has_ear := false
var _duck := 0.0; var _duck_hold := 0.0; var _duck_now := 0.0
var _coin_i := 0; var _coin_t := -10000; var _coin_heat := 0.0
var _tracks: Dictionary[StringName, Track] = {}
var _tense: AudioStreamSynchronized
var _fence: AudioStreamSynchronized; var _fence_on: Array[float] = [0.0, 0.0, 0.0]
var _turn := 0   # whose round it is: 0 the battle, 1 the fence
var _heat := 0.0
var _calm_t := 0.0
var _phase := -1
var _jingle_t := 0.0
var _world_t := 0.0; var _groan_t := 2.0; var _kills := 0
# Siren song
var _song: AudioStreamSynchronized
var _horn: AudioStreamPlayer3D
var _stem := PackedFloat32Array([0, 0, 0, 0, 0])
var _satellites: Array[Node3D] = []
var _sat_players: Array[AudioStreamPlayer3D] = []
var _was_live := false; var _seen_siren: Object
var _redline := -1.0; var _overload_ms := -100000
var _siren_lp: AudioEffectLowPassFilter; var _siren_rv: AudioEffectReverb
var _music_lp: AudioEffectLowPassFilter
var _mono: AudioEffectStereoEnhance
var _warned_at := {}

## The Dawn Engine is lit: music goes to act 4, the anthem. Set it from anywhere; it clears itself when a run ends.
var dawn := false
var _act := 0; var _stomping := false; var _verse := 0; var _beat_was := 0.0; var _anthem := 0.0; var _hold := 0.0
var _layer := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _later: Array[Array] = []                # [seconds left, Callable]
# The crowd by bearing (north, east, south, west of the listener), so the hill and an all-round siege both sound right.
var _run := PackedFloat32Array([0, 0, 0, 0]); var _near_was := PackedFloat32Array([0, 0, 0, 0])
var _rumble := 0.0; var _far_pos := Vector3.ZERO; var _howl_t := 6.0; var _close_cd := 0.0; var _surge_cd := 0.0
var _gate := -1; var _gate_e := 0.0; var _gate_cd := 0.0; var _wake_cd := 0.0
var _base: Object; var _base_t := 0.0; var _area := -1; var _area_new := -1; var _area_t := 0.0

# ---------------------------------------------------------------- public

func play(sound: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	var a = ALIAS.get(sound)
	if a: sound = a[0]; volume_db += a[1]; pitch *= a[2]
	var s: Snd = _snd.get(sound)
	if s == null: return
	if s.loop: _keep(s, null, volume_db, pitch); return
	if sound == &"coin": _coin_heat += 1.0
	var now := Time.get_ticks_msec()
	s.asked = now
	# Your own shot is never dropped because a friend fired the same gun, or because the frame was busy.
	if now - (s.last_own if s.own else s.last) < s.gap or (_budget <= 0 and s.prio < 8): s.skipped += 1; return
	_start(s, _p2, now, volume_db, pitch, Vector3.ZERO, 0.0)

func play_at(sound: StringName, pos: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var a = ALIAS.get(sound)
	if a: sound = a[0]; volume_db += a[1]; pitch *= a[2]
	var s: Snd = _snd.get(sound)
	if s == null:
		if sound.begins_with("shot_"): play_at(StringName("fire_" + sound.trim_prefix("shot_")), pos, volume_db, pitch)
		return
	if s.loop: _keep(s, pos, volume_db, pitch); return
	if sound == &"coin": _coin_heat += 1.0
	var now := Time.get_ticks_msec()
	s.asked = now
	var since := now - s.last
	if (_budget <= 0 and s.prio < 9) or since < 7: s.skipped += 1; return
	var d := _ear.distance_to(pos) if _has_ear else 0.0
	if d > s.reach * 1.25: return
	# Inside the gap only something much closer than the last one may still speak.
	if since < s.gap and d > s.last_d * 0.4: s.skipped += 1; return
	_start(s, _p3, now, volume_db, pitch, pos, d)

## Interface sounds: their own bus, never crowded out by the battle. "click" and "ui_click" are the same.
func ui(sound: StringName) -> void: play(sound)

func has(sound: StringName) -> bool: return _snd.has(ALIAS[sound][0] if ALIAS.has(sound) else sound)
func names() -> Array[StringName]: return _snd.keys()

## Start (or update) a loop. at: null for non-positional, a Vector3, or a Node3D to follow. Stops by itself when the node is freed.
## Ask for as many as you like: only the closest few are given a voice.
func loop_start(key: Variant, sound: StringName, at: Variant = null, volume_db := 0.0, pitch := 1.0) -> void:
	var a = ALIAS.get(sound)
	if a: sound = a[0]; volume_db += a[1]; pitch *= a[2]
	var s: Snd = _snd.get(sound)
	if s == null: return
	var l: Loop = _loops.get(key)
	if l and l.snd != s: _drop(l); l = null
	if l == null: l = Loop.new(); l.snd = s; _loops[key] = l; _rank_t = 0.0
	l.want = true; l.until = 0; l.vol = volume_db; l.pitch = pitch; l.spatial = at != null; l.follows = at is Node3D
	if l.follows: l.node = at; l.pos = l.node.global_position if l.node.is_inside_tree() else Vector3.ZERO
	elif l.spatial: l.pos = at

func loop_stop(key: Variant) -> void:
	var l: Loop = _loops.get(key)
	if l: l.want = false
func loop_set(key: Variant, volume_db: float, pitch := 1.0) -> void:
	var l: Loop = _loops.get(key)
	if l: l.vol = volume_db; l.pitch = pitch
func loop_playing(key: Variant) -> bool: return _loops.has(key) and _loops[key].want

## Push music and siren down for a moment.
func duck(db: float, hold := 0.2) -> void:
	if db >= _duck: _duck = db; _duck_hold = maxf(_duck_hold, hold)

## The Master Siren screams past redline and dies. Safe to call as well as the controller's own redline and blowout sounds.
func siren_overload() -> void:
	if Time.get_ticks_msec() - _overload_ms < 9000: return
	_overload_ms = Time.get_ticks_msec(); _redline = 0.0
	if Game.siren: play_at(&"siren_explode", _horn_pos())
	else: play(&"siren_explode")

## A Satellite Relay Siren joins or leaves the song. Relays built by BuildSystem are found automatically.
func siren_satellite(node: Node3D, on := true) -> void:
	if on and node and not _satellites.has(node): _satellites.append(node)
	elif not on: _satellites.erase(node)

## Position in the siren song in beats (0..32, 90 BPM), or -1 when silent. The music
## keeps time with it.
func siren_beat() -> float:
	if _horn == null or not _horn.playing: return -1.0
	return fposmod(_horn.get_playback_position() + AudioServer.get_time_since_last_mix(), SIREN_LOOP) / BEAT

## Which act the music is in: 0 outside a run, else 1 to 5.
func act() -> int: return _act
## 0..1: how hard the ground should shake from running feet right now. For camera, HUD and pad rumble.
func rumble() -> float: return _rumble

# ---------------------------------------------------------------- setup

func _ready() -> void: GameState.phase_changed.connect(_on_phase)

## A restart passes through MENU inside one frame, so polling would miss it.
func _on_phase(p: GameState.Phase) -> void:
	if p != GameState.Phase.MENU: return
	dawn = false; _stomping = false; _act = 0; _verse = 0; _later.clear(); _layer.fill(0.0); _base = null; _gate = -1; _rumble = 0.0

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses(); _index()
	for i in VOICES_2D: _add_voice(_p2, AudioStreamPlayer.new())
	for i in VOICES_3D: _add_voice(_p3, _spatial(AudioStreamPlayer3D.new()))
	Settings.changed.connect(_on_setting)
	_volumes(); _set_mono()

func _exit_tree() -> void:
	for path in _reading: ResourceLoader.load_threaded_get(path)
	for p in get_children(): p.call("stop"); p.set("stream", null)
	_snd.clear(); _loops.clear()

func _spatial(p: AudioStreamPlayer3D) -> AudioStreamPlayer3D:
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_cutoff_hz = 3500.0; p.attenuation_filter_db = -20.0
	p.panning_strength = PAN * (1.0 - Settings.amount("mono")); p.bus = &"SFX"
	return p

func _add_voice(pool: Pool, p: Node) -> void:
	add_child(p)
	pool.players.append(p); pool.ends.append(0); pool.starts.append(0); pool.prios.append(0); pool.owners.append(null)

func _bus(n: StringName) -> int:
	var i := AudioServer.get_bus_index(n)
	if i < 0: i = AudioServer.bus_count; AudioServer.add_bus(i); AudioServer.set_bus_name(i, n); AudioServer.set_bus_send(i, &"Master")
	while AudioServer.get_bus_effect_count(i) > 0: AudioServer.remove_bus_effect(i, 0)
	return i

func _make_buses() -> void:
	# SFX is the battle, Guns is your own trigger, Alerts are warnings. The last two never pass through the battle's squeeze.
	# Siren is the song, Horn its single blasts: same slider, but not muffled while the song winds down.
	for n: StringName in [&"Master", &"SFX", &"Music", &"Ambience", &"Siren", &"Horn", &"UI", &"Guns", &"Alerts", &"Voice"]: _bus(n)
	# Folding left and right into one is done last, so nothing panned is lost to an ear that does not hear it.
	_mono = AudioEffectStereoEnhance.new(); _mono.pan_pullout = 0.0
	_fx(&"Master", [_mono, _limiter(-0.8, 0.12)])
	var r := AudioEffectReverb.new(); r.room_size = 0.32; r.damping = 0.75; r.wet = 0.06; r.dry = 1.0; r.predelay_msec = 22.0; r.predelay_feedback = 0.1; r.hipass = 0.15
	_fx(&"SFX", [_squeeze(-11.0, 3.0, 3.5, 1500.0, 140.0), r, _squeeze(-20.0, 1.6, 0.0, 2000.0, 160.0, &"Guns"), _squeeze(-26.0, 2.0, 0.0, 5000.0, 400.0, &"Alerts"), _limiter(-5.0, 0.08)])
	_fx(&"Guns", [_squeeze(-10.0, 2.0, 2.0, 4000.0, 90.0), _limiter(-3.0, 0.06)])
	_fx(&"Alerts", [_limiter(-3.0, 0.1)])
	_fx(&"Voice", [_limiter(-4.0, 0.08)])   # the beans' chat, see BeanVoice
	_fx(&"Horn", [_cliffs(), _valley(), _squeeze(-28.0, 2.0, 0.0, 5000.0, 500.0, &"Alerts"), _limiter(-3.0, 0.1)])
	_music_lp = AudioEffectLowPassFilter.new(); _music_lp.cutoff_hz = 20000.0; _music_lp.resonance = 0.3
	_fx(&"Music", [_music_lp, _squeeze(-30.0, 3.0, 0.0, 5000.0, 500.0, &"Alerts")])
	_siren_lp = AudioEffectLowPassFilter.new(); _siren_lp.resonance = 0.4
	_siren_rv = _valley()
	_fx(&"Siren", [_siren_lp, _cliffs(), _siren_rv, _squeeze(-28.0, 2.0, 0.0, 5000.0, 500.0, &"Alerts")])

## The Siren fills the whole map: one cliff throws it back on the left, the other later on the right, and both go on answering each other.
func _cliffs() -> AudioEffectDelay:
	var d := AudioEffectDelay.new(); d.dry = 1.0
	d.tap1_active = true; d.tap1_delay_ms = 410.0; d.tap1_level_db = -9.0; d.tap1_pan = -0.8
	d.tap2_active = true; d.tap2_delay_ms = 730.0; d.tap2_level_db = -11.0; d.tap2_pan = 0.8
	d.feedback_active = true; d.feedback_delay_ms = 1070.0; d.feedback_level_db = -11.0; d.feedback_lowpass = 1500.0; return d
func _valley() -> AudioEffectReverb:
	var v := AudioEffectReverb.new(); v.room_size = 0.95; v.damping = 0.45; v.wet = 0.16; v.dry = 1.0; v.predelay_msec = 120.0; v.predelay_feedback = 0.3; v.hipass = 0.1; return v

func _fx(bus: StringName, list: Array[AudioEffect]) -> void:
	for e in list: AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), e)
func _limiter(ceiling: float, release: float) -> AudioEffectHardLimiter:
	var l := AudioEffectHardLimiter.new(); l.ceiling_db = ceiling; l.release = release; return l
## With `key`, it is that other bus that pushes this one down.
func _squeeze(threshold: float, ratio: float, gain: float, attack_us: float, release_ms: float, key := &"") -> AudioEffectCompressor:
	var c := AudioEffectCompressor.new(); c.threshold = threshold; c.ratio = ratio; c.gain = gain; c.attack_us = attack_us; c.release_ms = release_ms; c.sidechain = key; return c

## Other windows may want the quiet.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not Game.blind() and not Settings.get_v("sound_in_background"): AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: AudioServer.set_bus_mute(0, _level("master") <= 0.001)

func _on_setting(key: String) -> void:
	if key in ["master", "sfx", "alerts", "music", "siren_comfort", "voice"]: _volumes()
	elif key == "mono": _set_mono()

func _set_mono() -> void:
	var on := bool(Settings.get_v("mono"))
	AudioServer.set_bus_effect_enabled(0, 0, on)
	for p in get_children(): if p is AudioStreamPlayer3D: p.panning_strength = 0.0 if on else PAN

func _level(key: String) -> float:
	var v = Settings.get_v(key)
	return clampf(float(v) if v != null else 1.0, 0.0, 1.0)

## Sliders are squared so half way sounds like half as loud.
func _set_bus(n: StringName, v: float, off := 0.0) -> void:
	var i := AudioServer.get_bus_index(n)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.00001)) + off); AudioServer.set_bus_mute(i, v <= 0.001)

func _volumes() -> void:
	_set_bus(&"Master", _level("master")); _set_bus(&"Alerts", _level("alerts")); _set_bus(&"Voice", _level("voice")); _set_bus(&"Horn", _level("siren_comfort"), HORN_UP)
	for n: StringName in [&"SFX", &"Guns", &"UI", &"Ambience"]: _set_bus(n, _level("sfx"))
	_mix_buses()

func _mix_buses() -> void:
	var hush := -5.0 if is_inside_tree() and _stopped() else 0.0
	_set_bus(&"Music", _level("music"), -2.0 - _duck_now + hush); _set_bus(&"Siren", _level("siren_comfort"), HORN_UP + 1.0 - _duck_now * 0.8 + hush * 2.0 - 3.5 * _anthem - 4.0 * _hold)   # in act 4 you drown out the Siren

func _index() -> void:
	var tail := RegEx.create_from_string("_\\d+$")
	for dir in DIRS:
		for f in ResourceLoader.list_directory("res://assets/audio/" + dir):
			if not f.get_extension() in ["wav", "ogg"]: continue
			var stem := f.get_basename(); var path := "res://assets/audio/%s/%s" % [dir, f]
			_register(StringName(stem), path, dir)
			if dir in ["sfx", "ui"]:
				var base := tail.sub(stem, "")
				if base != stem: _register(StringName(base), path, dir)

func _register(n: StringName, path: String, dir: String) -> void:
	var s: Snd = _snd.get(n)
	if s == null:
		s = Snd.new(); s.name = n; s.is_ui = dir == "ui"; s.loop = n in LOOPED or dir in ["music", "siren", "ambience"]
		for r in RULES:
			if n.begins_with(r[0]): s.cap = r[1]; s.gap = r[2]; s.prio = r[3]; s.reach = r[4]; s.jitter = r[5]; break
		s.siren = n.begins_with("siren_") and not NOT_SIREN.has(String(n))
		s.alert = ALERTS.any(func(x: String) -> bool: return n.begins_with(x)); s.own = OWN.any(func(x: String) -> bool: return n.begins_with(x))
		_snd[n] = s
		if dir in ["sfx", "ui"] and not String(n).right(1).is_valid_int(): _warm.append(s)
	s.paths.append(path); s.streams.append(null)
	if dir in ["music", "siren", "ambience"] and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK: _reading[path] = true

## Long files are read on a worker thread. False while one of them is still on its way.
func _arrived(names_: Array) -> bool:
	for n: StringName in names_:
		var s: Snd = _snd.get(n)
		if s and _reading.has(s.paths[0]) and ResourceLoader.load_threaded_get_status(s.paths[0]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return false
	return true

func _stream(s: Snd, i: int) -> AudioStream:
	var st := s.streams[i]
	if st == null and ResourceLoader.exists(s.paths[i]):
		if _reading.erase(s.paths[i]): st = ResourceLoader.load_threaded_get(s.paths[i]) as AudioStream
		else: st = load(s.paths[i]) as AudioStream
		if s.loop and st is AudioStreamWAV:
			var w: AudioStreamWAV = st
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = roundi(w.get_length() * w.mix_rate)
		elif s.loop and st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = true
		s.streams[i] = st
	return st

# ---------------------------------------------------------------- voices

func _start(s: Snd, pool: Pool, now: int, vol: float, pitch: float, pos: Vector3, d: float) -> void:
	var n := s.paths.size(); var v := dice.randi() % n
	if n > 1 and v == s.last_var: v = (v + 1) % n
	var st := _stream(s, v)
	if st == null: return
	var k := _voice(pool, s, now)
	if k < 0: s.skipped += 1; return
	if s.name == &"coin": pitch = _coin_pitch(now); vol -= clampf(_coin_heat * 0.12, 0.0, 6.0)
	elif s.jitter > 0.0: pitch *= 1.0 + dice.randf_range(-s.jitter, s.jitter)
	# Voices we refused add a little weight to the one that speaks: 500 pops sound bigger than 5.
	if s.skipped > 0: vol += minf(log(1.0 + s.skipped) * 0.9, 3.5); s.skipped = 0
	s.last = now; s.last_d = d; s.last_var = v
	if pool == _p2: s.last_own = now
	_budget -= 1
	pool.starts[k] = now; pool.ends[k] = now + int(st.get_length() * 1000.0 / maxf(pitch, 0.05)) + 30
	pool.prios[k] = s.prio; pool.owners[k] = s
	if pool == _p2:
		var p := pool.players[k] as AudioStreamPlayer
		p.stream = st; p.volume_db = vol; p.pitch_scale = maxf(pitch, 0.05); p.bus = _bus_of(s, false); p.play()
	else:
		var p := pool.players[k] as AudioStreamPlayer3D
		p.stream = st; p.volume_db = vol; p.max_db = clampf(vol, -24.0, 6.0); p.pitch_scale = maxf(pitch, 0.05)
		p.unit_size = s.reach * 0.13; p.max_distance = s.reach * 1.3; p.position = pos; p.bus = _bus_of(s, true); p.play()
	var du = DUCKS.get(s.name)
	if du: duck(du[0] * (1.0 - 0.8 * clampf(d / s.reach, 0.0, 1.0)), du[1])
	if (s.name == &"fire_minigun" or s.name == &"fire_laserchain") and _snd.has(&"minigun_spin"): _keep(_snd[&"minigun_spin"], pos if pool == _p3 else null, 0.0, 1.0, 350)

func _bus_of(s: Snd, spatial: bool) -> StringName:
	return &"UI" if s.is_ui and not spatial else &"Alerts" if s.alert else &"Horn" if s.siren else &"Guns" if s.own and not spatial else &"SFX"

## A free voice, else the oldest of the same sound at its cap, else the oldest among the least important.
func _voice(pool: Pool, s: Snd, now: int) -> int:
	var same := 0; var oldest := -1; var free := -1; var worst := -1
	for i in pool.ends.size():
		if pool.ends[i] <= now: free = i; continue
		if pool.owners[i] == s:
			same += 1
			if oldest < 0 or pool.starts[i] < pool.starts[oldest]: oldest = i
		if worst < 0 or pool.prios[i] < pool.prios[worst] or (pool.prios[i] == pool.prios[worst] and pool.starts[i] < pool.starts[worst]): worst = i
	if same >= s.cap: return oldest
	if free >= 0: return free
	return worst if pool.prios[worst] <= s.prio else -1

## Coins climb a pentatonic ladder and stay capped an octave up; past that the shimmer loop takes over.
func _coin_pitch(now: int) -> float:
	_coin_i = 0 if now - _coin_t > 900 else _coin_i + 1
	_coin_t = now
	var top := PENTA.size() - 1
	var k := PENTA[_coin_i] if _coin_i <= top else PENTA[top - [0, 2, 1, 3, 0, 1, 3, 2][_coin_i % 8]]
	return pow(2.0, k / 12.0)

# ---------------------------------------------------------------- loops

## Someone calls play() on a loop over and over (a flamethrower "shot"): hold one loop open while the calls keep coming.
func _keep(s: Snd, at: Variant, vol: float, pitch: float, ms := 0) -> void:
	var hold := ms if ms > 0 else (950 if s.name == &"decoy_music" else 240)
	var key: Variant = "~" + s.name
	if at != null:
		var n := 0
		while _loops.has(key + str(n)) and _loops[key + str(n)].pos.distance_squared_to(at) > 36.0: n += 1
		key += str(n)
	loop_start(key, s.name, at, vol, pitch)
	if _loops.has(key): _loops[key].until = Time.get_ticks_msec() + hold

func _drop(l: Loop) -> void:
	if l.p: l.p.call("stop"); _free_loops.append(l.p); l.p = null

func _tick_loops(dt: float) -> void:
	if _loops.is_empty(): return
	var now := Time.get_ticks_msec()
	_rank_t -= dt
	if _rank_t <= 0.0: _rank_t = 0.2; _rank_loops()
	for key in _loops.keys():
		var l: Loop = _loops[key]
		if l.until > 0 and now > l.until: l.want = false
		if l.follows:
			if is_instance_valid(l.node) and l.node.is_inside_tree(): l.pos = l.node.global_position
			else: l.want = false; l.follows = false
		var on := l.want and l.audible
		l.gain = move_toward(l.gain, 1.0 if on else 0.0, dt / (0.06 if on else 0.14))
		if l.gain <= 0.0 and not on:
			_drop(l)
			if not l.want: _loops.erase(key)
			continue
		if l.p == null and not _give_player(l): continue
		var vol := l.vol + linear_to_db(maxf(l.gain, 0.001))
		l.p.set("volume_db", vol); l.p.set("pitch_scale", maxf(l.pitch, 0.05))
		if l.p is AudioStreamPlayer3D: l.p.max_db = clampf(vol, -24.0, 6.0); l.p.position = l.pos

func _rank_loops() -> void:
	var by_d: Array = []
	for l: Loop in _loops.values(): by_d.append([_ear.distance_to(l.pos) if l.spatial and _has_ear and l.snd.prio < 9 else 0.0, l])   # the crowd bed always gets its voices
	by_d.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var used := {}; var total := 0
	for e: Array in by_d:
		var l: Loop = e[1]; var n: int = used.get(l.snd, 0)
		l.audible = total < LOOP_VOICES and n < 4 and e[0] < l.snd.reach * 1.2
		if l.audible: used[l.snd] = n + 1; total += 1

func _give_player(l: Loop) -> bool:
	var st := _stream(l.snd, 0)
	if st == null: return false
	for p in _free_loops:
		if (p is AudioStreamPlayer3D) == l.spatial: l.p = p; _free_loops.erase(p); break
	if l.p == null:
		l.p = _spatial(AudioStreamPlayer3D.new()) if l.spatial else AudioStreamPlayer.new()
		add_child(l.p)
	l.p.set("bus", _bus_of(l.snd, l.spatial))
	if l.spatial: l.p.unit_size = l.snd.reach * 0.13; l.p.max_distance = l.snd.reach * 1.3; l.p.position = l.pos
	l.p.set("stream", st); l.p.set("volume_db", -60.0)
	l.p.call("play", dice.randf() * st.get_length() * 0.9)   # two flamers side by side must not phase
	return true

# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	_budget = FRAME_BUDGET
	dt = minf(dt, 0.1)
	if not _warm.is_empty(): _warm_up()
	var cam := get_viewport().get_camera_3d()
	_has_ear = cam != null
	if cam: _ear = cam.global_position
	_tick_duck(dt); _tick_coin(dt); _tick_loops(dt)
	_tick_siren(dt); _tick_act(); _tick_music(dt); _tick_world(dt)
	if _stopped(): return
	for e in _later: e[0] -= dt
	for e in _later.filter(func(x: Array) -> bool: return x[0] <= 0.0): _later.erase(e); (e[1] as Callable).call()

func _after(seconds: float, what: Callable) -> void:
	if _later.size() < 24: _later.append([seconds, what])

## Load a few files per frame after boot, so the first shot never hitches.
func _warm_up() -> void:
	var t := Time.get_ticks_usec()
	while not _warm.is_empty() and Time.get_ticks_usec() - t < 1500:
		var s: Snd = _warm.back(); var i := s.streams.find(null)
		if i < 0 or not ResourceLoader.exists(s.paths[i]): _warm.pop_back()
		else: _stream(s, i)

func _tick_duck(dt: float) -> void:
	if _duck_hold > 0.0: _duck_hold -= dt
	else: _duck = move_toward(_duck, 0.0, dt * 9.0)
	_duck_now = lerpf(_duck_now, _duck, 1.0 - exp(-dt * (30.0 if _duck > _duck_now else 6.0)))
	var key := _duck_now + _anthem + 3.0 * _hold + (100.0 if _stopped() else 0.0)
	if absf(key - _mixed) > 0.02: _mixed = key; _mix_buses()

func _tick_coin(dt: float) -> void:
	_coin_heat = minf(_coin_heat * exp(-dt / 0.4), 400.0)
	var rate := _coin_heat / 0.4   # coins a second
	if rate > 8.0: loop_start("~shimmer", &"coin_shimmer", null, lerpf(-14.0, -5.0, clampf((rate - 8.0) / 5.0, 0.0, 1.0)))
	else: loop_stop("~shimmer")

# ---------------------------------------------------------------- the siren song

## The five sirens: top note in Hz, wails in 64 s, one wail in 16 steps. Printed by `python tools/sound/fx/airraid.py curve`.
const WAILS := [[392.0, 10, [0.52, 0.79, 0.92, 1.0, 1.02, 1.0, 1.0, 1.0, 1.0, 1.0, 0.91, 0.83, 0.76, 0.68, 0.62, 0.56]],
	[466.0, 12, [1.0, 1.0, 1.0, 1.0, 0.97, 0.89, 0.82, 0.75, 0.68, 0.62, 0.56, 0.51, 0.74, 0.89, 0.98, 1.02]],
	[294.0, 8, [0.91, 0.99, 1.02, 1.0, 1.0, 1.0, 1.0, 1.0, 0.95, 0.87, 0.79, 0.71, 0.65, 0.58, 0.53, 0.78]],
	[523.0, 16, [0.86, 0.95, 1.01, 1.01, 1.0, 1.0, 1.0, 0.98, 0.9, 0.83, 0.76, 0.69, 0.63, 0.57, 0.52, 0.69]],
	[587.0, 24, [0.55, 0.75, 0.88, 0.96, 1.01, 1.01, 1.0, 1.0, 1.0, 0.95, 0.87, 0.8, 0.73, 0.67, 0.61, 0.55]]]
var _wind := 99.0
## What the loudest one sings right now, in Hz: the wind-down starts there and not with a jump.
func _note() -> float:
	if _wind < 3.0: return float(WAILS[0][0]) * clampf(_wind / 1.6, 0.4, 1.0)
	var k := 0
	for i in 5: if _stem[i] > _stem[k]: k = i
	var u := fposmod(_horn.get_playback_position() / 64.0 * int(WAILS[k][1]), 1.0) * 16.0; var c: Array = WAILS[k][2]
	return float(WAILS[k][0]) * lerpf(c[int(u) % 16], c[(int(u) + 1) % 16], fposmod(u, 1.0))

func _horn_pos() -> Vector3: return Game.siren.global_position + Vector3.UP * 12.0

func _make_song() -> bool:
	if _song: return true
	if not _snd.has(&"siren_t5") or not _arrived([&"siren_t1", &"siren_t2", &"siren_t3", &"siren_t4", &"siren_t5"]): return false
	_song = AudioStreamSynchronized.new(); _song.stream_count = 5
	for i in 5: _song.set_sync_stream(i, _stream(_snd[StringName("siren_t%d" % (i + 1))], 0)); _song.set_sync_stream_volume(i, -60.0)
	_horn = _make_horn(120.0, 1.0)
	return true

func _make_horn(unit: float, max_db: float) -> AudioStreamPlayer3D:
	var p := _spatial(AudioStreamPlayer3D.new()); p.bus = &"Siren"; p.unit_size = unit; p.max_db = max_db; p.volume_db = max_db; p.stream = _song
	add_child(p); return p

## One wail, up and down again, when a player sets the dial or rings for a boss. Nothing else makes it sound: not somebody outside, not
## a boss who turns it up. While it is on, the song runs on without a sound, because the band and the horde keep its beat.
const CALL := 7.0
var _call_t := -1.0
var _band_in := 0.0
func siren_call() -> void:
	if _call_t < 0.0 and GameState.active() and Game.siren and not Game.siren.dead: _call_t = 0.0; _wind = 0.0; play_at(&"siren_start", _horn_pos(), -3.0)
func siren_sounds() -> bool: return _call_t >= 0.0
func _tick_siren(dt: float) -> void:
	var s := Game.siren
	if s == null or not _make_song():
		if _horn and _horn.playing: _horn.stop(); _stem.fill(0.0)
		_was_live = false; _seen_siren = null; _call_t = -1.0
		return
	if s != _seen_siren: _seen_siren = s; _was_live = false; _redline = -1.0; _call_t = -1.0
	if s.dead and _redline < 0.0: _redline = 0.0
	elif not s.dead and _redline >= 0.0 and Time.get_ticks_msec() - _overload_ms > 9000: _redline = -1.0
	var live := not s.relaxed and not s.dead and s.volume > 0 and GameState.active()   # a lost run falls silent
	var e := clampf(s.effective(), 0.0, 700.0) if live else 0.0
	if live and not _was_live:
		_horn.stop(); _horn.position = _horn_pos()
		# The music never stops for the Siren (user): the horn joins the band where it is, and the band is there at once.
		var band: Track = _tracks.get(&"tense")
		_horn.play(band.p.get_playback_position() if band and band.p.playing else 0.0); _band_in = 4.0
	if _call_t >= 0.0:
		_call_t += dt
		if _call_t > CALL or not live and _call_t > 0.5:
			_call_t = -1.0
			if not s.dead and GameState.active(): play_at(&"siren_relax", _horn_pos(), -2.0, _note() / float(WAILS[0][0]))
	_was_live = live; _wind += dt
	var loud := smoothstep(2.2, 3.3, _wind) * lerpf(0.5, 1.0, sqrt(e / 700.0)) if live and _call_t >= 0.0 else 0.0
	var fall := 3.0 if _call_t >= 0.0 else 6.0
	if _redline >= 0.0: loud = 0.8 if _redline < 2.0 else 0.0; fall = 14.0; _redline += dt
	var any := 0.0
	for i in 5:
		var share := pow(clampf(s.mix[i] / 100.0, 0.0, 1.0), 0.6) if i < s.mix.size() else 0.0   # a 10% channel must still be heard
		_stem[i] = lerpf(_stem[i], loud * share, 1.0 - exp(-dt * fall))
		any = maxf(any, _stem[i])
		_song.set_sync_stream_volume(i, maxf(linear_to_db(maxf(_stem[i], 0.001)), -60.0))
	var open := lerpf(1500.0, 9000.0, _level("siren_comfort"))
	_siren_lp.cutoff_hz = open
	# Far away you hear more of the valley than of the Siren.
	var cam := get_viewport().get_camera_3d(); var off := clampf(cam.global_position.distance_to(_horn_pos()) / 260.0, 0.0, 1.0) if cam else 0.0
	_siren_rv.wet = lerpf(0.14, 0.42, off); _siren_rv.dry = lerpf(1.0, 0.7, off)
	_horn.pitch_scale = 1.0 if _redline < 0.0 else 1.0 + 0.7 * minf(_redline / 2.2, 1.0)
	_horn.position = _horn_pos()
	if _horn.playing and any < 0.0015 and not live: _horn.stop()
	_tick_satellites()

func _tick_satellites() -> void:
	var i := 0
	for n in _satellites:
		if i >= 3 or not is_instance_valid(n) or not n.is_inside_tree(): continue
		if i >= _sat_players.size(): _sat_players.append(_make_horn(22.0, -9.0))
		var p := _sat_players[i]; p.position = n.global_position + Vector3.UP * 7.0; p.pitch_scale = _horn.pitch_scale
		if _horn.playing and not p.playing: p.play(fposmod(_horn.get_playback_position() - p.position.distance_to(_horn.position) / 340.0, 64.0))   # as late as sound is
		elif not _horn.playing and p.playing: p.stop()
		i += 1
	for k in range(i, _sat_players.size()):
		if _sat_players[k].playing: _sat_players[k].stop()

# ---------------------------------------------------------------- music and ambience

func _track(n: StringName, sound: StringName, bus: StringName, up: float, down: float, trim := 0.0) -> Track:
	var t: Track = _tracks.get(n)
	if t: return t
	t = Track.new(); t.sound = sound; t.up = up; t.down = down; t.trim = trim; t.p = AudioStreamPlayer.new(); t.p.bus = bus; add_child(t.p); _tracks[n] = t
	return t

func _open(t: Track) -> void:
	if t.sound == &"tense":
		if not _snd.has(&"music_tense_2") or not _arrived(STEMS): return
		_tense = AudioStreamSynchronized.new(); _tense.stream_count = STEMS.size()
		for i in STEMS.size():
			if _snd.has(STEMS[i]): _tense.set_sync_stream(i, _stream(_snd[STEMS[i]], 0))
			_tense.set_sync_stream_volume(i, -60.0)
		t.p.stream = _tense
	elif t.sound == &"fence":
		if not _snd.has(FENCE[0]) or not _arrived(FENCE): return
		_fence = AudioStreamSynchronized.new(); _fence.stream_count = FENCE.size()
		for i in FENCE.size():
			if _snd.has(FENCE[i]): _fence.set_sync_stream(i, _stream(_snd[FENCE[i]], 0))
			_fence.set_sync_stream_volume(i, -60.0)
		t.p.stream = _fence
	elif _snd.has(t.sound) and _arrived([t.sound]): t.p.stream = _stream(_snd[t.sound], 0)

func _wanted_act() -> int:
	if GameState.phase == GameState.Phase.BOSS: return 5
	var k := GameState.kills * float(GameState.GOAL) / maxf(GameState.goal, 1.0)
	if k > 500000.0 and GameState.kps > 300.0: _stomping = true   # someone can win without the Dawn Engine
	if dawn or _stomping: return 4
	return 1 if k < 4000.0 else 2 if k < 45000.0 else 3

## Acts turn on a downbeat of the siren song, so the band never trips.
func _tick_act() -> void:
	if not GameState.active(): return
	var want := _wanted_act(); var beat := siren_beat()
	if beat >= 0.0:
		if beat < _beat_was - 16.0: _verse += 1
		_beat_was = beat
	# The anthem begins at its first bar, and that belongs on the first of eight.
	if want == _act or (_act > 0 and beat >= 0.0 and fmod(beat, 32.0 if want == 4 else 4.0) > 0.4): return
	var was := _act; _act = want
	if want == 4:
		_verse = 0; var t: Track = _tracks.get(&"tense")
		if t and t.p.playing and _horn and _horn.playing: t.p.seek(fposmod(_horn.get_playback_position(), SIREN_LOOP))
	if was > 0 and want > was and want < 5 and (not _snd.has(&"dawn_horn") or Time.get_ticks_msec() - _snd[&"dawn_horn"].last > 12000): play(&"act_rise")
	act_changed.emit(want)

func _tick_layers(dt: float) -> void:
	var row: Array = ANTHEM; var v := _verse % 18   # eight bars each: one anthem to its end, the other one, sixteen bars of only the machine, and back into the hymn
	var hot := maxf(_heat, 0.35) if _act >= 2 else _heat
	# A lone whistler and a hummer sing in the middle of the anthems: there the machine and the siren hold their breath.
	var small := _act == 4 and (v == 3 or v == 8 or v == 14); _hold = move_toward(_hold, 1.0 if small else 0.0, dt * 0.8)
	var goal := [row[0], minf(row[1] * hot, 0.15 if small else 9.0), row[2], minf(row[3], 0.15 if small else 9.0), row[4] if v < 6 else 0.0, row[4] if v >= 6 and v < 12 or v >= 14 else 0.0]
	# Few of them while the Siren is low, the whole band when it is loud, as in the trailers (user).
	if _act != 4: goal = [lerpf(0.55, 1.0, _heat), smoothstep(0.08, 0.4, _heat), 0.9 * (1.0 - smoothstep(0.15, 0.5, _heat)), smoothstep(0.3, 0.65, _heat), 0.0, 0.8 * smoothstep(0.6, 0.9, _heat)]
	var climb := [1.0, smoothstep(0.08, 0.35, _heat), smoothstep(0.45, 0.8, _heat)]
	for i in _fence_on.size():
		_fence_on[i] = move_toward(_fence_on[i], climb[i], dt * (1.6 if _band_in > 0.0 else 0.4))
		if _fence: _fence.set_sync_stream_volume(i, maxf(linear_to_db(maxf(_fence_on[i], 0.001)), -60.0))
	for i in _layer.size():
		_layer[i] = move_toward(_layer[i], goal[i], dt * (1.6 if (i > 3 or _band_in > 0.0) and goal[i] > _layer[i] else 0.4))
		if _tense: _tense.set_sync_stream_volume(i, maxf(linear_to_db(maxf(_layer[i], 0.001)), -60.0))
	_anthem = move_toward(_anthem, 1.0 if _act == 4 and _tracks.has(&"tense") and _tracks.tense.want > 0.0 else 0.0, dt * 0.5)

## How long a sound is, if it is there.
func _long(n: StringName, or_else: float) -> float:
	var st: AudioStream = _stream(_snd[n], 0) if _snd.has(n) and _arrived([n]) else null
	return st.get_length() if st else or_else
func _tune() -> float: var one := maxf(_long(&"music_calm", 50.0), 10.0); return ceilf(90.0 / one) * one

## One round of the battle, one round of the fence. The change comes on the last bar, where the band breathes anyway.
var _swap_t := 0.0
func _take_turns(tense: Track, fence: Track) -> void:
	if _act == 4 or not _snd.has(FENCE[0]):   # the anthem of the last act belongs to the battle
		if _turn == 1: _turn = 0; _swap_t = 1.0
		return
	var t := fence if _turn == 1 else tense
	if not t.p.playing or t.p.stream == null: return
	var long := _long(FENCE[0] if _turn == 1 else STEMS[0], 0.0)
	if long > 10.0 and t.p.get_playback_position() > long - 0.35: _turn = 1 - _turn; _swap_t = 1.0

func _tick_music(dt: float) -> void:
	_swap_t = maxf(0.0, _swap_t - dt)
	var ph := GameState.phase; var s := Game.siren
	if ph != _phase:
		if _phase >= 0 and ph == GameState.Phase.VICTORY: play(&"victory"); _jingle_t = _long(&"victory", 8.0)
		elif _phase >= 0 and ph == GameState.Phase.DEFEAT: play(&"defeat"); _jingle_t = _long(&"defeat", 6.5)
		if ph == GameState.Phase.MENU or ph == GameState.Phase.PLAYING: _calm_t = 0.0
		_phase = ph
	_jingle_t = maxf(_jingle_t - dt, 0.0)
	var calm := _track(&"calm", &"music_calm", &"Music", 1.5, 0.6); var tense := _track(&"tense", &"tense", &"Music", 0.8, 0.35, -1.0)
	var fence := _track(&"fence", &"fence", &"Music", 0.8, 0.35, -0.5)
	var boss := _track(&"boss", &"music_boss", &"Music", 1.5, 0.5, 2.0)
	var relax := _track(&"relax", &"relax", &"Ambience", 0.3, 0.7); var storm := _track(&"storm", &"storm", &"Ambience", 0.5, 0.3)
	var crimson := _track(&"crimson", &"crimson", &"Ambience", 0.4, 0.4)
	for t: Track in _tracks.values(): t.want = 0.0
	# One theme for all of them, from the moment a boss is here until the last one has fallen (user).
	if ph == GameState.Phase.BOSS or (ph == GameState.Phase.PLAYING and Game.bosses and Game.bosses.fighting()): boss.want = 1.0; crimson.want = 0.35   # the wind stays under the theme
	elif ph == GameState.Phase.PLAYING and s and not s.relaxed and not s.dead:
		var e := s.effective(); var spin := clampf(s.spin_down / 5.0, 0.0, 1.0) if s.spin_down > 0.0 else (1.0 if s.volume > 0 else 0.0)
		var hot := smoothstep(260.0, 520.0, e)
		_take_turns(tense, fence)
		(fence if _turn == 1 else tense).want = (0.6 + 0.4 * smoothstep(0.0, 200.0, e)) * spin
		storm.want = (0.2 + 0.8 * smoothstep(0.0, 300.0, e)) * (1.0 - hot) * spin; crimson.want = hot * spin
		_heat = lerpf(_heat, clampf(smoothstep(40.0, 320.0, e) * 0.85 + smoothstep(40.0, 600.0, GameState.kps) * 0.4, 0.0, 1.0), 1.0 - exp(-dt * 0.5))
		_calm_t = 0.0
	elif ph == GameState.Phase.PLAYING and s and s.dead: crimson.want = 0.8   # the hush before The Colossus
	elif _jingle_t <= 0.0:
		relax.want = 1.0 if ph != GameState.Phase.MENU else 0.6
		# At least a minute and a half of the tune, to the end of a pass, then half a minute of only birds: Relax Mode can last an hour.
		_calm_t += dt
		calm.want = 1.0 if ph == GameState.Phase.MENU or fmod(_calm_t, _tune() + 34.0) < _tune() else 0.0
		if ph == GameState.Phase.DEFEAT: calm.want = 0.0
	_tick_layers(dt)
	_music_lp.cutoff_hz = lerpf(_music_lp.cutoff_hz, 900.0 if _stopped() or (Game.player and Game.player.downed) else 20000.0, 1.0 - exp(-dt * 6.0))
	# The quiet tune plays on until the band is really heard.
	if tense.want + fence.want > 0.0 and tense.gain + fence.gain < 0.45 and calm.gain > 0.0: calm.want = calm.gain
	_band_in = maxf(0.0, _band_in - dt)
	for t: Track in _tracks.values():
		var swap := (t == tense and fence.want > 0.0) or (t == fence and tense.want > 0.0)   # the other one has begun: out of its way
		t.gain = move_toward(t.gain, t.want, dt * (3.0 if swap else 4.0 if _swap_t > 0.0 and t.want > 0.0 else t.up if t.want > t.gain else t.down))
		if t.p.stream == null:
			if t.want > 0.0: _open(t)
			t.gain = 0.0; continue
		if t.gain > 0.001:
			t.p.volume_db = linear_to_db(t.gain) + t.trim
			if not t.p.playing: t.p.play(_horn.get_playback_position() if t == tense and _horn and _horn.playing else 0.0)
		elif t.p.playing: t.p.stop()

# ---------------------------------------------------------------- the crowd

## The horde is numbers, not nodes, so its voice is sampled here: a murmur that grows with the crowd around you,
## and single groans from beans that are really there.
func _tick_world(dt: float) -> void:
	var h := Game.horde
	_close_cd -= dt; _surge_cd -= dt; _gate_cd -= dt; _wake_cd -= dt; _howl_t -= dt; _base_t += dt
	if h == null or not _has_ear or not GameState.active(): loop_stop("~horde"); _hush_crowd(); loop_stop("~gate"); _kills = GameState.kills; return
	_auto_pops(h)
	_groan_t -= dt; _world_t -= dt
	if _world_t > 0.0: return
	_world_t = 0.3
	_find_machines(); _tick_crowd(h); _tick_gate(); _tick_border(h)
	var ids := h.in_radius(_ear, 42.0, 160); var n := ids.size()
	if n < 5: loop_stop("~horde")
	else:
		var c := Vector3.ZERO; var m := 0
		for k in range(0, n, maxi(1, n / 12)): c += h.pos_of(ids[k]) - _ear; m += 1
		loop_start("~horde", &"horde_loop", _ear + c / m, lerpf(-16.0, 1.0, sqrt(clampf(n / 150.0, 0.0, 1.0))) - (9.0 if h.relaxed else 0.0))
	if n == 0 or _groan_t > 0.0: return
	var id := ids[dice.randi() % n]; var t := h.tier[id]
	if h.relaxed: play_at(&"zombie_calm", h.pos_of(id)); _groan_t = dice.randf_range(2.5, 6.0); return
	play_at(&"zombie_alert" if dice.randf() < 0.15 else StringName("groan_" + DB.tiers[t].id), h.pos_of(id) + Vector3.UP * 1.2)
	_groan_t = dice.randf_range(0.35, 1.1) * lerpf(2.2, 1.0, clampf(n / 40.0, 0.0, 1.0))

## Kills pop even if nobody calls play_at(&"kill_pop"). Steps aside as soon as somebody does.
func _auto_pops(h: HordeManager) -> void:
	var k := GameState.kills; var got := k - _kills; _kills = k
	var s: Snd = _snd.get(&"kill_pop")
	if got <= 0 or s == null or Time.get_ticks_msec() - s.asked < 3000: return
	var ids := h.in_radius(_ear, 60.0, 24)
	play_at(&"kill_pop", h.pos_of(ids[dice.randi() % ids.size()]) if ids.size() > 0 else _ear + Vector3(dice.randf_range(-25, 25), 0, dice.randf_range(-25, 25)), minf(got * 0.05, 3.0))
	s.asked = -100000

## Grinders hum and relay sirens join the song without anyone wiring them up.
func _find_machines() -> void:
	var b := Game.build
	if b == null: return
	_satellites = _satellites.filter(func(n) -> bool: return is_instance_valid(n))
	for x in b.of_kind("lure"): siren_satellite(x)
	if Game.siren and Game.siren.relaxed: return
	for x in b.of_kind("hazard"):
		if (x.data.id as String).contains("grinder"):
			var key := "~grind%d" % x.uid
			loop_start(key, &"grinder_loop", x, 2.0 if x.data.id == "mega_grinder" else -3.0, 0.7 if x.data.id == "mega_grinder" else 1.0)
			_loops[key].until = Time.get_ticks_msec() + 900

# ---------------------------------------------------------------- the battlefield

func _hush_crowd() -> void:
	for q in 4: loop_stop("~run%d" % q)
	loop_stop("~far"); _run.fill(0.0); _near_was.fill(0.0); _rumble = 0.0

## Where the crowd is and how close, from a few hundred beans that are really there. Each quarter of the compass has its own
## rumble, placed at the middle of the runners there: on the canyon that is always the hill, on the ring it is wherever they come from.
func _tick_crowd(h: HordeManager) -> void:
	var b := Game.build; var d: Object = Game.director
	if d and d.has_signal(&"surge") and not d.is_connected(&"surge", _on_surge): d.connect(&"surge", _on_surge)
	if b == null or h.relaxed or h.alive_count == 0: _hush_crowd(); return
	var step := maxi(1, h.alive_count / 260); var run := PackedFloat32Array([0, 0, 0, 0]); var near := PackedFloat32Array([0, 0, 0, 0]); var lead := PackedFloat32Array([999, 999, 999, 999])
	var mid: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]; var edge := mid.duplicate()
	var all := 0.0; var all_at := PackedFloat32Array([0, 0, 0, 0]); var all_mid := mid.duplicate(); var caller := Vector3.INF; var seen := 0
	for l: PackedInt32Array in h.lists:
		for k in range(dice.randi() % step, l.size(), step):
			var i := l[k]; var p := Vector3(h.px[i], h.py[i], h.pz[i]); var w := step
			var q := posmod(roundi(atan2(p.x - _ear.x, _ear.z - p.z) / (PI * 0.5)), 4)
			all += w; all_at[q] += w; all_mid[q] += p * w
			var out := b.border_distance(p)
			if out > 35.0:
				seen += 1
				if dice.randi() % seen == 0: caller = p
			if out < 4.0 or p.z < h.veil_z: continue
			run[q] += w; mid[q] += p * w; lead[q] = minf(lead[q], out)
			if out < 24.0: near[q] += w; edge[q] += p * w
	var shake := 0.0; var busiest := 0
	for q in 4:
		if all_at[q] > all_at[busiest]: busiest = q
		_run[q] = lerpf(_run[q], run[q], 0.35)
		if _run[q] < 5.0 or run[q] <= 0.0: loop_stop("~run%d" % q)
		else:
			var size := sqrt(clampf(_run[q] / 450.0, 0.0, 1.0)); var close := 1.0 - clampf(lead[q] / 110.0, 0.0, 1.0)
			loop_start("~run%d" % q, &"stampede_loop", mid[q] / run[q], lerpf(-20.0, 1.0, size) + lerpf(-5.0, 0.0, close), lerpf(0.9, 1.06, close))
			shake = maxf(shake, size * close)
		# Only a crowd that was not there a moment ago is news.
		if near[q] >= 10.0 and _near_was[q] < 3.0 and _close_cd <= 0.0: _close_cd = 45.0; play_at(&"horde_close", edge[q] / near[q] + Vector3.UP * 2.0, 2.0); _warn(&"close", edge[q] / near[q])
		_near_was[q] = near[q]
	_rumble = lerpf(_rumble, shake, 0.4)
	if all < 5.0: loop_stop("~far"); return
	var c: Vector3 = all_mid[busiest] / all_at[busiest]
	_far_pos = c if _far_pos == Vector3.ZERO else _far_pos.lerp(c, 0.25)
	loop_start("~far", &"horde_far", _far_pos, lerpf(-17.0, -1.0, sqrt(clampf(all / 1500.0, 0.0, 1.0))))
	if _howl_t <= 0.0 and caller != Vector3.INF: _howl_t = dice.randf_range(4.0, 11.0); play_at(&"horde_howl", caller + Vector3.UP * 2.0, 2.0)

## The alarm is for a building that is nearly gone, never for a hit (user). It rings once for each, and not again within three quarters of a minute, whatever else falls.
const ALARM_GAP := 45.0
var _alarm_ms := -1000000
func base_alarm(at: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - _alarm_ms < ALARM_GAP * 1000.0: return
	_alarm_ms = now; play_at(&"breach", at)

func _on_surge() -> void:
	if _surge_cd > 0.0 or not GameState.active() or _far_pos == Vector3.ZERO: return
	_surge_cd = 28.0; play_at(&"horde_roar", _far_pos, -1.0); _warn(&"surge", _far_pos)
	if Game.dread: _groan()

## The visible half of a warning, an arrow around the crosshair. Off in the finale, where the boss bar owns the top of the screen and everything is close.
func _warn(what: StringName, at: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_warned_at.get(what, -100000)) < WARN_GAP * 1000.0: return
	_warned_at[what] = now; warned.emit(what, at)
	if Game.hud == null or GameState.phase != GameState.Phase.PLAYING: return
	Game.hud.alarm.ping(what, at)

func _gate_pos() -> Vector3: return Vector3(clampf(_ear.x, Terrain.GATES[0], Terrain.GATES[-1]), 10.0, Terrain.GATE_Z)
func _groan() -> void: _gate_cd = 6.0; play_at(&"dread_groan", _gate_pos(), 0.0, lerpf(1.08, 0.94, clampf(_gate_e / 700.0, 0.0, 1.0)))

## Popping in and out of the village turns the Siren up and down again. The portal says something the first time, then not for a while.
const GATE_REST := 90.0
var _gate_said := -1000000
## Canyon only: the gate answers the Siren, and the towers notice whoever walks up the hill.
func _tick_gate() -> void:
	var g := Game.dread; var s := Game.siren
	if g == null or s == null or g.get("fallen") == true: loop_stop("~gate"); _gate = -1; return
	var e := s.effective() if not s.relaxed and not s.dead else 0.0; var open := int(e > 0.0)
	if _gate < 0: _gate = open; _gate_e = e   # joined or loaded mid-night: it already stands open
	elif open != _gate:
		_gate = open; _gate_e = e
		var now := Time.get_ticks_msec(); var fresh := now - _gate_said >= GATE_REST * 1000.0
		if open:
			if fresh: _gate_said = now; _after(0.9, func() -> void: play_at(&"dread_open", _gate_pos()))   # the Siren calls, then something answers
		elif fresh: play_at(&"dread_close", _gate_pos())
	elif e >= _gate_e + 40.0 and _gate_cd <= 0.0: _gate_e = e; _groan()
	else: _gate_e = minf(_gate_e, e)
	if open: loop_start("~gate", &"dread_loop", _gate_pos(), lerpf(-6.0, 2.0, sqrt(clampf(e / 700.0, 0.0, 1.0))))
	else: loop_stop("~gate")
	var p := Game.player
	if p and p.global_position.z < Terrain.FRONT_MAX - 2.0:
		if _wake_cd <= 0.0: play_at(&"dread_wake", Vector3(clampf(p.global_position.x, -38.0, 38.0), 14.0, -160.0), 3.0)
		_wake_cd = 12.0   # and not again until you have been gone a while

## Ground won or lost is read off the border map, which both maps have. One relay chain falling is one sound, not five.
func _tick_border(h: HordeManager) -> void:
	var a := h.nav.border.count(1)
	if Game.build != _base: _base = Game.build; _base_t = 0.0
	if _base_t < 2.5 or _area < 0: _area = a; _area_new = a; return
	if a != _area_new: _area_new = a; _area_t = 0.0; return
	_area_t += 0.3
	if a == _area or _area_t < 0.5: return
	var won := a > _area; _area = a
	play(&"front_push" if won else &"front_lost"); front_moved.emit(won)

## In a menu. A boss that is being introduced also stops the world, but that one is meant to be loud.
func _stopped() -> bool: return get_tree().paused and BossIntro.now == null
