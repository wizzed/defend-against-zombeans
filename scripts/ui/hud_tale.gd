class_name HudTale extends Node
## Remembers what the defeat card tells: what stood at the Town Hall when it fell, from which side, how loud the Siren was
## and who turned it up last. Every machine works this out for itself, nothing of it goes over the network.
## Filled by fell(): {"cause", "tip", "side", "time", "volume", "who"}. Empty until the Town Hall is gone.
var story := {}
## Who turned the dial up last, and to what.
var who := ""
var loud := 0
var _was := {}; var _vol := 0; var _ask := 0.0
var _seen := {}; var _t := 0.0

func _ready() -> void:
	name = "HudTale"; add_to_group(RunSave.GROUP); _link.call_deferred()
func _link() -> void:
	if Game.siren: _vol = Game.siren.volume; Game.siren.volume_changed.connect(_turned)
func save_state() -> Dictionary: return RunSave.pick(self, ["who", "loud"])
func save_apply(s: Dictionary) -> void: RunSave.put(self, s)

func _turned(v: int) -> void:
	var up := v > _vol; _vol = v
	if not up: return
	# The host counts turns of the dial before it tells anyone. A client hears of the count a moment later.
	loud = v; who = ""; _ask = 3.0; _find()
func _find() -> void:
	for p: int in GameState.stats:
		if float(GameState.stats[p].get("siren", 0.0)) > float(_was.get(p, 0.0)): who = "you" if p == Net.my_id() else Net.name_of(p); _ask = 0.0; return

func _process(dt: float) -> void:
	if _ask > 0.0:
		_find(); _ask -= dt
		if _ask <= 0.0 and who == "": who = "the Siren Keeper" if Game.auto and Game.auto.on(&"siren") else ""
	if _ask <= 0.0: for p: int in GameState.stats: _was[p] = GameState.stats[p].get("siren", 0.0)
	_t -= dt
	if _t <= 0.0 and GameState.active():
		_t = 0.5; var now := _look()
		if not now.is_empty(): _seen = now; _seen.at = GameState.run_time

## Who is at the Town Hall right now: a boss counts before any crowd.
func _look() -> Dictionary:
	var h := Game.build.town_hall if Game.build and is_instance_valid(Game.build.town_hall) else null
	if h == null: return {}
	var at := h.global_position
	if Game.bosses:
		for b: BigEnemy in Game.bosses.active:
			if is_instance_valid(b) and not b.dead and not b.decoy() and b.global_position.distance_to(at) < 30.0:
				return {"what": b.display_name if b.display_name.begins_with("The ") else "A " + b.display_name if not b.display_name[0] in "AEIOU" else "An " + b.display_name, "tip": "boss", "pos": b.global_position}
	if Game.horde == null: return {}
	var n := [0, 0, 0, 0, 0]; var sum := Vector3.ZERO; var all := Game.horde.in_radius(at, 11.0, 400)
	if all.is_empty(): return {}
	for i in all: n[clampi(Game.horde.tier[i], 0, 4)] += 1; sum += Vector3(Game.horde.px[i], 0.0, Game.horde.pz[i])
	var top := n.find(n.max())
	return {"what": "%s %s" % [UI.commas(all.size()) if all.size() < 400 else "Hundreds of", "zombeans, mostly %s," % MANY[top] if all.size() > 1 else "zombean"], "tip": ["crowd", "crowd", "bloat", "heavy", "heavy"][top], "pos": sum / all.size()}

const MANY: Array[String] = ["Shamblers", "Runners", "Bloaters", "Armored Heavies", "Apex Juggernauts"]
const TIPS := {
	"boss": "A boss goes down faster through its weak points. Leave a Cannon or two near the Town Hall.",
	"heavy": "Armor laughs at bullets. Cannons, fire and Tesla do not care about armor.",
	"bloat": "Pop Bloaters far out. Walls give your turrets the time.",
	"crowd": "Too many at once: turn the Siren down before it is too late, or hit the emergency stop.",
	"none": "Turn the Siren down before it is too late. The emergency stop works anywhere.",
}

func fell() -> void:
	var s := _look()
	# Nobody at the door this very moment: whoever was there just now did it.
	if s.is_empty() and GameState.run_time - float(_seen.get("at", -99.0)) < 6.0: s = _seen
	var h := Game.build.town_hall if Game.build and is_instance_valid(Game.build.town_hall) else null
	var side := ""
	if h and s.has("pos") and (s.pos as Vector3).distance_to(h.global_position) > 1.0: side = HudFront.side_names()[HudFront.side_of(s.pos)].to_lower()
	story = {"cause": s.get("what", ""), "tip": TIPS[s.get("tip", "none")], "side": side, "time": GameState.run_time, "volume": Game.siren.volume if Game.siren else 0, "loud": loud, "who": who}
