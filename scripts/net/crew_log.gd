class_name CrewLog extends Node
## Host: the crew hears by name who sold something, spent a big share of the bank or turned the dial. Also keeps the dial
## to the host when the lobby says so, and asks twice before somebody else's building is sold.
const WAIT := 1.5                ## seconds of quiet before a line goes out: one drag over the dial is one line
const SHARE := 0.1               ## of the bank as it was
const DIAL: Array[StringName] = [&"cmd_set_volume", &"cmd_shift_mix", &"cmd_set_mix", &"cmd_overdrive", &"cmd_ring"]
var _lines := {}                 ## peer -> {usd, bank, top, what, n, sold, from, to, over, t}
var _asked := {}                 ## peer -> [uid, msec]

## Before a player's command runs. {no: true} when it must not.
func before(system: StringName, method: StringName, args: Array, peer: int) -> Dictionary:
	var a: Variant = args[0] if not args.is_empty() else null
	var out := {"usd": int(Economy.bank.usd), "vol": Game.siren.volume if Game.siren else 0, "over": Game.siren != null and Game.siren.overdrive > 0.0, "what": "", "sold": ""}
	if system == &"siren" and method in DIAL and peer != 1 and Net.lobby.get("dial", "all") == "host":
		Net.send_to(peer, &"siren", &"ev_denied", ["Only the host turns the dial. You can still cut the Siren.", &""]); return {"no": true}
	var b: Building = Game.build.buildings.get(a) if system == &"build" and a is int and Game.build else null
	match method:
		&"cmd_sell":
			if b == null: return out
			out.sold = b.data.name; var who := b.owner_peer
			if peer != 1 and who != peer and Net.in_run(who) and not b.data.preplaced:
				var asked: Array = _asked.get(peer, [0, -9999]); _asked[peer] = [a, Time.get_ticks_msec()]
				if asked[0] != a or Time.get_ticks_msec() - int(asked[1]) > 3000:
					Net.send_to(peer, &"build", &"ev_denied", ["%s built that. Do it again to sell it" % Net.name_of(who)]); return {"no": true}
		&"cmd_buy_weapon", &"cmd_upgrade_weapon":
			if a is String and DB.weapon(a): out.what = ("bought %s" if method == &"cmd_buy_weapon" else "upgraded %s") % DB.weapon(a).name
		&"cmd_buy_gear", &"cmd_buy_gadget": out.what = "bought gear"
		&"cmd_place", &"cmd_place_run":
			if a is String and DB.building(a): out.what = "built %s" % DB.building(a).name
		&"cmd_carry": out.what = "moved %s" % b.data.name if b else ""
		&"cmd_upgrade": out.what = "upgraded the Siren" if system == &"siren" else "upgraded %s" % b.data.name if b else ""
		&"cmd_unlock": out.what = "opened a Siren channel"
		&"cmd_upgrade_many": out.what = "upgraded buildings"
		&"cmd_fix": out.what = "repaired the base"
	return out

func after(was: Dictionary, uid: Variant, peer: int) -> void:
	var paid: int = was.usd - int(Economy.bank.usd); var vol := Game.siren.volume if Game.siren else 0
	var over: bool = Game.siren != null and Game.siren.overdrive > 0.0 and not was.over
	var sold: bool = was.sold != "" and not (Game.build and Game.build.buildings.has(uid))
	var dial: bool = vol != was.vol and not (Game.siren and Game.siren.cut)  # Cutting it is announced by the Siren.
	if paid <= 0 and not sold and not dial and not over: return
	var l: Dictionary = _lines.get_or_add(peer, {"usd": 0, "bank": was.usd, "top": 0, "what": "", "n": 0, "sold": [], "from": was.vol, "to": was.vol, "over": false, "t": 0.0})
	l.t = WAIT; l.over = l.over or over
	if dial: l.to = vol
	if sold: l.sold.append(was.sold)
	elif paid > 0:
		l.usd += paid; l.n += 1
		if paid > l.top: l.top = paid; l.what = was.what if was.what != "" else "spent"

func _process(dt: float) -> void:
	for peer: int in _lines.keys():
		var l: Dictionary = _lines[peer]; l.t -= dt
		if l.t > 0.0: continue
		_lines.erase(peer)
		if not Net.is_host() or not Net.roster.has(peer): continue
		if l.usd > l.bank * SHARE: _say(peer, "%s%s for $%s" % [l.what, " and more" if l.n > 1 else "", Economy.short(l.usd)])
		if not l.sold.is_empty(): _say(peer, "sold %s" % (l.sold[0] if l.sold.size() == 1 else "%d buildings" % l.sold.size()))
		if l.from != l.to: _say(peer, "turned the Siren from %d%% to %d%%" % [l.from, l.to])
		if l.over: _say(peer, "pulled Overdrive")
func _say(peer: int, t: String) -> void: Net.broadcast(&"net", &"ev_note", [peer, "%s %s" % [Net.name_of(peer), t]])
