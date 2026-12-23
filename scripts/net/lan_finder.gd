class_name LanFinder extends Node
## Games in the same house: a host calls out on the local network, the co-op page listens. Nothing leaves the network.
signal changed
const PORT := 27516
const BEAT := 1.5
const LIFE := 5.0
const MAX := 2
var found := {}                  ## "address:port" -> {name, n, playing, t}
var _out: PacketPeerUDP; var _in: PacketPeerUDP; var _t := 0.0

## Tests and bots stay quiet unless they ask with --lan.
func _on() -> bool: return not Game.automated() or Game.flag("lan")
func listen(on: bool) -> void:
	if not on or not _on(): _in = null; found.clear(); return
	if _in: return
	_in = PacketPeerUDP.new()
	if _in.bind(PORT) != OK: _in = null

func _process(dt: float) -> void:
	_t -= dt
	if Net.online and Net.is_host() and multiplayer.multiplayer_peer is ENetMultiplayerPeer and _on():
		if _t <= 0.0: _t = BEAT; _call_out()
	else: _out = null
	if _in: _hear(dt)

func _call_out() -> void:
	if _out == null: _out = PacketPeerUDP.new(); _out.set_broadcast_enabled(true)
	var b := JSON.stringify({"omz": Net.PROTOCOL, "name": Net.name_of(1), "n": Net.roster.size(), "port": Net.port(), "playing": not Net.session.is_empty()}).to_utf8_buffer()
	# The general address only leaves by one adapter, so each network gets its own call as well.
	var to: Array[String] = ["255.255.255.255"]
	for a in HostMove.homes(): to.append(a.substr(0, a.rfind(".")) + ".255")
	for a in to: if _out.set_dest_address(a, PORT) == OK: _out.put_packet(b)

func _sig() -> String: return str(found.keys()) + str(found.values().map(func(g: Dictionary) -> Array: return [g.name, g.n, g.playing]))
func _hear(dt: float) -> void:
	var was := _sig()
	while _in.get_available_packet_count() > 0:
		var b := _in.get_packet(); var from := _in.get_packet_ip()
		if b.size() > 300: continue
		var j = JSON.parse_string(b.get_string_from_utf8())
		if not j is Dictionary or not j.get("omz") is float or int(j.omz) != Net.PROTOCOL or not j.get("port") is float or not j.get("n") is float: continue
		var k := "%s:%d" % [from, int(j.port)]; var nick := Net.clean_name(str(j.get("name", "")))
		# One host with several adapters is heard several times.
		for o: String in found.keys(): if found[o].name == nick and o.ends_with(":%d" % int(j.port)): k = o
		if found.size() < MAX or found.has(k): found[k] = {"name": nick, "n": int(j.n), "playing": j.get("playing") == true, "t": LIFE}
	for k: String in found.keys():
		found[k].t -= dt
		if found[k].t <= 0.0: found.erase(k)
	if was != _sig(): changed.emit()
