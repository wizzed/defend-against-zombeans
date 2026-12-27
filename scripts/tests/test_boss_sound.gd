extends PlayKit
## Every boss comes with one sound and falls with one sound, the same for all of them, each heard once.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_boss_sound.tscn -- --test [--map=ring]
var _n := {}; var _last := {}
func _watch() -> void:
	for k: StringName in Audio._snd:
		var s: Object = Audio._snd[k]
		if int(s.last) != int(_last.get(k, s.last)): _n[k] = int(_n.get(k, 0)) + 1
		_last[k] = s.last
func play() -> void:
	RunFlow.start(5, 1_000_000, StringName(Game.arg("map", "canyon"))); await steps(4); grab(); Game.hud.guide.off = true; p.set("god", true); await steps(30)
	check(Audio.has(&"boss_appear") and Audio.has(&"boss_die") and not Audio.has(&"miniboss_die") and not Audio.has(&"miniboss_warn"), "one to come, one to fall")
	check(not Audio.has(&"dread_open") and not Audio.has(&"dread_loop"), "the portal is silent")
	_watch(); get_tree().process_frame.connect(_watch); var c := Game.bosses
	# Everything that only says something happened shares one sound in half a minute. The big ones always sound.
	Audio._event_ms = -1000000; _n.clear()
	for k: StringName in [&"milestone", &"front_push", &"horde_roar", &"horde_howl", &"herald_horn", &"act_rise"]: Audio.play(k); await secs(0.2)
	check(_n.keys().filter(func(k: StringName) -> bool: return k in Audio.EVENTS) == [&"milestone"], "six events at once are one sound (%s)" % [_n.keys()])
	for kind: String in ["hulk", "burrower", "broodmother", "juggler", "poker", "dreadnought"]:
		_n.clear(); c.spawn_miniboss(kind); await secs(4.0); var came := _n.duplicate(); var b: BigEnemy = c.active[0]
		_n.clear(); c.host_event(&"ev_die", [b.uid]); await secs(4.0)
		check(came.get(&"boss_appear", 0) == 1 and not came.keys().any(func(k: StringName) -> bool: return String(k).begins_with("miniboss_roar")), "%s comes with one sound (%s)" % [kind, came.keys()])
		check(_n.get(&"boss_die", 0) == 1, "%s falls with one sound (%s)" % [kind, _n.keys()])
		h.clear(); await secs(2.0)
