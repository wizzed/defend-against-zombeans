class_name HudShow
## Which panels have mattered yet. A run starts with little on screen: health, gold, the kill count and the Siren. The others
## come with a small pop when there is something to tell, one after the other, and then stay for the rest of the run.
## Scripted runs see everything from the start unless they ask for the first steps.
const ALL: Array[String] = ["clock", "hall", "level", "map", "track", "slots", "scr", "cor", "hrt"]
## Kills after which the way to the first mini-boss is worth a look.
const TRACK_AT := 25
const GAP := 0.3
var _k := {}
var _on := {}
var _wait := 0.0

func _init() -> void:
	for id in ALL: _k[id] = Vector2.ZERO; _on[id] = false
	if not Guide.allowed(): settle(true)
## 0 not there, 1 there, a little above 1 while it pops.
func k(id: String) -> float: return clampf(_k[id].x, 0.0, 1.15)
func on(id: String) -> bool: return _on[id]
## Take what the run is like now as known: late joiners and loaded runs. all: show everything.
func settle(all := false) -> void:
	for id in ALL:
		if all or _wanted(id): _on[id] = true; _k[id] = Vector2(1, 0)

func _wanted(id: String) -> bool:
	var h := Game.hud; var s := Game.siren
	if h == null or h.guide == null or s == null: return false
	# Whoever knows the game has the basics from the first second.
	var knows := h.guide.off and h.guide.bye <= 0.0; var rung := s.volume > 0 or GameState.kills > 0
	match id:
		"clock", "hall": return knows or rung
		"level": return knows or GameState.kills > 0
		"map": return knows or GameState.kills > 0 or (Game.horde != null and Game.horde.alive_count > 0 and not s.relaxed)
		"track": return GameState.kills >= TRACK_AT
		"slots": return knows or (Game.player != null and Game.player.weapons != null and Game.player.weapons.owned.size() > 1)
		"scr", "cor", "hrt":
			if int(Economy.bank[id]) > 0 or int(Economy.total_earned[id]) > 0: return true
			# Something to pay with it is on offer.
			var c: Dictionary = h.goal.goal.get("cost", {}) if h.goal.visible else {}
			if Game.player and Game.player.build_mode and Game.player.build_id != "" and Game.build: c = Game.build.price(Game.player.build_id)
			return int(c.get(id, 0)) > 0
	return true

func step(dt: float) -> void:
	_wait -= dt
	for id in ALL:
		if not _on[id] and _wait <= 0.0 and _wanted(id):
			_on[id] = true; _wait = GAP
			# The purse grows by whole pieces: cores never stand without scrap.
			if id == "cor": _on.scr = true
			elif id == "hrt": _on.scr = true; _on.cor = true
		_k[id] = UI.spring(_k[id], 1.0 if _on[id] else 0.0, dt, 230, 19) if absf(_k[id].x - float(_on[id])) + absf(_k[id].y) > 0.002 else Vector2(float(_on[id]), 0.0)
