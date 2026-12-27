extends PlayKit
## Elite squads: their clock, their strength, what they do while the Siren is off, their pay, saving, and the bar on the HUD.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_elites.tscn -- --test --achievements --map=canyon
var e: Elites
var bar: HudElites

func _new(goal := 1_000_000) -> void:
	await fresh(goal); e = Game.elites; e.off = false; bar = Game.hud.elites
	Game.director.process_mode = PROCESS_MODE_DISABLED; h.clear()
func ids() -> Array: return e.living.keys()
func play() -> void:
	if want("numbers"): await _numbers()
	if want("clock"): await _clock()
	if want("march"): await _march()
	if want("pay"): await _pay()
	if want("tough"): await _tough()
	if want("save"): await _save()
	if want("hold"): await _hold()
	if want("hud"): await _hud()

func _numbers() -> void:
	await _new(); var was := 0.0; var up := true; var few := 0; var grows := true; var row := PackedStringArray()
	for k in range(1, 26):
		var c := Elites.count(k); var x := Elites.hp_of(k, -1, 1) / float(Elites.squad(k).hp)
		up = up and x > was; was = x; few = maxi(few, c); grows = grows and c >= 3
		if k in [1, 2, 3, 5, 8, 10, 13, 16]: row.append("%s: %d" % [Elites.title(k), c])
	check(up, "every squad is tougher than the one before"); check(grows and few <= 17, "3 to %d of them (%s)" % [few, ", ".join(row)])
	check(Elites.count(1) == 3 or Elites.count(1) == 4, "the first squad is small: %d" % Elites.count(1)); check(Elites.count(6, 4) > Elites.count(6, 1), "friends bring more: %d alone, %d for four" % [Elites.count(6, 1), Elites.count(6, 4)])
	check(Elites.title(1) == "Bruisers" and Elites.title(6) == "Bruisers II", "they have names: %s, %s" % [Elites.title(1), Elites.title(6)])
	var hard := Elites.hp_of(3); await _new(50_000)
	check(Elites.hp_of(3) < hard * 0.7 and Elites.every() > 200.0, "the 50,000 is gentler: %.0f instead of %.0f health, every %.0f s" % [Elites.hp_of(3), hard, Elites.every()])
	GameState.reset(77)

func _clock() -> void:
	await _new(); await secs(3.0)
	check(e.state() == Elites.REST and not e.on and is_equal_approx(e.t, Elites.every()), "before the first ring nothing runs"); check(bar.shown == 0.0, "and there is no bar")
	cmd(&"siren", &"cmd_set_volume", [10]); await secs(1.5)
	check(e.on and e.state() == Elites.RUNS and e.t < Elites.every(), "the first ring starts the clock"); check(bar.shown == 1.0 and bar.words == "Bruisers", "the bar is there and names the next squad: '%s'" % bar.words)
	cmd(&"siren", &"cmd_set_volume", [0]); check(await until(func() -> bool: return h.relaxed, 12.0), "the Siren is off again")
	var a := e.t; await secs(5.0); check(absf(a - e.t - 5.0) < 0.1, "the clock runs on with the Siren off")
	var told := [0, 0]; e.warned.connect(func(_n: int) -> void: told[0] += 1); e.arrived.connect(func(_n: int) -> void: told[1] += 1)
	e.t = 21.0; check(not e.soon(), "calm at 21 s"); await secs(2.0); check(told[0] == 1 and e.soon(), "warned at 20 s, once")
	h.clear(); var kills := GameState.kills; await secs(19.6)
	check(told[1] == 1 and told[0] == 1 and e.n == 2, "the squad comes by itself, Siren off"); check(e.left() == Elites.count(1), "%d of them" % e.left()); check(e.t > Elites.every() - 2.0, "and the clock starts over")
	for i: int in ids(): if not (h.tier[i] == 0 and h.elite(i) and h.scl[i] > 1.5 and absf(h.hp[i] - Elites.hp_of(1)) < 1.0): check(false, "elite %d looks and feels like one: tier %d, size %.2f, health %.0f" % [i, h.tier[i], h.scl[i], h.hp[i]])
	await secs(0.3); check(bar.words == "Elites are here: %d left" % e.left(), "the bar says so: '%s'" % bar.words)
	check(GameState.kills == kills, "nobody was counted for coming")

## The Siren is off, everyone else sleeps, and they march on the base all the same.
func _march() -> void:
	await _new(); cmd(&"siren", &"cmd_set_volume", [10]); await secs(1.0); cmd(&"siren", &"cmd_set_volume", [0]); await until(func() -> bool: return h.relaxed, 12.0); h.clear()
	e.t = 0.05; await secs(0.3); check(e.left() >= 3, "a squad is out"); if e.left() == 0: return
	var one: int = ids()[0]; var plain := h.spawn(0, h.px[one] + 6.0, h.pz[one], 0, 0); var far := func(i: int) -> float: return b.border_distance(h.pos_of(i))
	var d0: float = far.call(one); await secs(12.0); var slept := h.awake(plain); var d1: float = far.call(one)
	check(h.relaxed and h.awake(one), "awake while the horde sleeps"); check(not slept, "an ordinary one beside it sleeps on"); check(d1 < d0 - 15.0, "and marching on the base: %.0f m, then %.0f m" % [d0, d1])
	# A tower sees them.
	var at := ground(0, -14) if Terrain.canyon() else ground(0, -20); var tw := b.place_free("watchtower", at); await secs(1.0)
	h.px[one] = at.x + 1.0; h.pz[one] = at.z - 11.0; h.cell[one] = FlowField.cell_of(h.px[one], h.pz[one]); h.hcell[one] = HordeManager._hc(h.px[one], h.pz[one]); h._cruise[one] = 0
	var all := func() -> float: return ids().reduce(func(q: float, i: int) -> float: return q + h.hp[i], 0.0)
	var hp: float = all.call(); await secs(4.0); check(tw != null and all.call() < hp, "a tower shoots them with the Siren off: %.0f, then %.0f" % [hp, all.call()])

func _pay() -> void:
	await _new(); cmd(&"siren", &"cmd_set_volume", [10]); await secs(1.0); GameState.kills = 4000; h.clear(); e.t = 0.05; await secs(0.3); var n0 := e.left(); check(n0 >= 3, "%d came" % n0)
	var i: int = ids()[0]; var full := h.hp[i]; h.rise[i] = 0.0; h.px[i] = p.global_position.x + 1.5; h.pz[i] = p.global_position.z - 2.0
	for q in 3: h.damage(i, full * 0.5, 0, HordeManager.Src.PLAYER, 1, 1.0)
	check(h.live[i] == 1 and h.hp[i] < full * 0.75, "half its health is not enough: %.0f of %.0f" % [h.hp[i], full])
	h.stun_t[i] = 0.0; h.stun_for(i, 1.0); check(h.stun_t[i] < 0.5, "stunned for %.2f s, not 1 s" % h.stun_t[i])
	var k0 := GameState.kills; var usd := float(Economy.total_earned.usd); var blows := 1
	h.hp[i] = full; h.damage(i, 1e9, 0, HordeManager.Src.BLAST, 1, 1.0); check(h.live[i] == 1 and is_equal_approx(h.hp[i], full * 0.8), "the biggest gun there is takes a fifth: %.0f of %.0f" % [h.hp[i], full])
	while h.live[i] == 1 and blows < 20: h.damage(i, 1e9, 0, HordeManager.Src.PLAYER, 1, 1.0); blows += 1
	check(blows == 5, "%d blows fell it" % blows)
	check(GameState.kills == k0 + 1, "one elite is one kill"); check(e.left() == n0 - 1, "%d left" % e.left())
	await secs(6.0); var got := float(Economy.total_earned.usd) - usd; check(got >= e._each * 0.9 and e._each > 100.0, "it paid %.0f gold, bounty %.0f" % [got, e._each])
	check(h.kills_kind.size() == 30, "the score table keeps its shape")

## The better armed the village, the more they stand.
func _tough() -> void:
	await _new(); cmd(&"siren", &"cmd_set_volume", [10]); await secs(1.0); h.clear(); var poor := Elites.firepower(); check(poor > 5.0, "a pistol: %.0f a second" % poor)
	Game.gadgets.loadout(1).weapons.append("railgun"); for q in 4: Game.gadgets.ev_upgraded(1, "railgun", q + 2)
	await secs(0.2); var rich := Elites.firepower(); check(rich > poor * 50.0, "the railgun: %.0f a second" % rich)
	e.t = 0.05; await secs(0.5); var i: int = ids()[0]; check(is_equal_approx(h.hp[i], rich * 5.0) or h.hp[i] > rich * 4.0, "they come with %.0f health, %.1f seconds of it" % [h.hp[i], h.hp[i] / rich])

func _save() -> void:
	await _new(); cmd(&"siren", &"cmd_set_volume", [10]); await secs(1.0); e.n = 4; e.t = 0.05; await secs(1.0); var i: int = ids()[0]; h.hp[i] *= 0.5
	e.t = 77.0; var s := {"h": h.save_state().duplicate(true), "e": e.save_state().duplicate(true)}; var left := e.left(); var hp := h.hp[i]; var full: float = e.living[i]
	var raw := bytes_to_var(var_to_bytes(s)) as Dictionary; h.clear(); e.net_apply({"on": false, "t": 1.0, "n": 1, "said": false, "each": 0.0, "full": {}}); check(e.left() == 0, "wiped")
	h.save_apply(raw.h); e.save_apply(raw.e)
	check(e.on and e.n == 5 and is_equal_approx(e.t, 77.0) and e.left() == left, "clock, number and the %d living are back" % e.left())
	check(h.elite(i) and is_equal_approx(h.hp[i], hp) and is_equal_approx(e.living[i], full), "with their looks and wounds: %.0f of %.0f" % [h.hp[i], e.living[i]])

func _hold() -> void:
	await _new(); cmd(&"siren", &"cmd_set_volume", [10]); await secs(1.0); e.t = 60.0
	Game.bosses.spawn_miniboss("hulk"); await secs(0.5); var a := e.t; await secs(3.0); check(e.state() == Elites.HELD and is_equal_approx(a, e.t), "the clock rests while a boss is about"); check(not e.soon(), "no alarm meanwhile")
	for x in Game.bosses.active.duplicate(): x.take_damage(1e12, "Body", 0, HordeManager.Src.CHEAT, 0)
	check(await until(func() -> bool: return e.state() == Elites.RUNS, 30.0), "and runs on after it"); a = e.t; await secs(2.0); check(e.t < a - 1.5, "%.0f s left" % e.t)
	GameState.kills = GameState.goal; check(e.state() == Elites.HELD, "nobody comes before the finale")

func _hud() -> void:
	await _new(); cmd(&"siren", &"cmd_set_volume", [10]); var hud := Game.hud
	for sz: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(3440, 1440)]:
		for ask: float in [0.8, 1.0, 1.5]:
			get_window().size = sz; Settings.set_v("hud_scale", ask); await secs(1.2)
			var q := bar.get_global_rect(); var card: Control = hud.inspect; var c := card.get_global_transform() * Rect2(Vector2.ZERO, Vector2(392, 240)); var au := hud.auto.get_global_transform() * Rect2(0, 0, 240, 312)
			var st := hud.status.get_global_transform() * hud.status.pill_rect(); var bad := PackedStringArray()
			for x: Array in [["inspect", c], ["auto", au], ["pill", st.grow(-3.0)], ["radar", hud.radar.get_global_rect()], ["front", hud.front.get_global_rect()], ["hotbar", hud.hotbar.get_global_rect()], ["goal", hud.goal.get_global_rect()]]:
				if q.intersects(x[1]): bad.append(x[0])
			var v := get_viewport().get_visible_rect()
			check(bad.is_empty() and v.grow(4.0).encloses(q), "%s at %d%%: bar %s clear %s" % [sz, ask * 100, q, ", ".join(bad)])
	Settings.set_v("hud_scale", 1.0)
