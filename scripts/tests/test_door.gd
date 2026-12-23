extends Node
## The host's internet address and the door in the router (NetDoor), against a made-up router. No real router is touched.
##   tools/gd.sh <box> --headless res://scripts/tests/test_door.tscn -- --test
##   --real_look asks the real router and page for the address, changes nothing, and never prints it.
var bad := 0
var log_ := []
var sees := "203.0.113.7"; var opens := true
func check(ok: bool, t: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + t); bad += int(not ok)
func router(what: StringName, port: int) -> Dictionary:
	log_.append([what, port]); OS.delay_msec(60)
	return {"what": what, "ip": sees if what != &"shut" else "", "ok": opens if what == &"open" else what == &"shut"}
func rest(t := 0.5) -> void: await get_tree().create_timer(t).timeout
func _ready() -> void:
	if Game.flag("real_look"):
		var r := NetDoor._work(&"look", Net.PORT); print("REAL router answers: %s, public: %s" % [r.ip != "", NetDoor.is_public(r.ip)])
		# Which network card has the router: only result codes are printed.
		for n in IP.get_local_interfaces():
			for a: String in n.addresses:
				if a.contains(":") or a.begins_with("127."): continue
				var u := UPNP.new(); u.discover_multicast_if = a; var c := u.discover(2000, 2, "InternetGatewayDevice"); var g := u.get_gateway()
				print("REAL card %s: result %d, devices %d, gateway %s" % [n.friendly, c, u.get_device_count(), g != null and g.is_valid_gateway()])
		var h := HTTPRequest.new(); h.timeout = 6.0; add_child(h)
		for page in NetDoor.PAGES:
			h.request(page); var got: Array = await h.request_completed
			var a: String = got[3].get_string_from_ascii().strip_edges(); print("REAL page result %d code %d answers: %s, public: %s, same as router: %s" % [got[0], got[1], got[1] == 200, NetDoor.is_public(a), a == r.ip])
		get_tree().quit(); return
	for a in ["8.8.8.8", "203.0.113.7", "172.15.0.1", "172.32.0.1", "100.63.0.1", "100.128.0.1", "192.167.1.1"]: check(NetDoor.is_public(a), "public")
	for a in ["", "x", "10.0.0.4", "192.168.1.2", "172.16.0.1", "172.31.9.9", "100.64.0.1", "100.127.1.1", "169.254.3.3", "127.0.0.1", "0.0.0.0", "239.1.1.1", "::1", "<html>"]: check(not NetDoor.is_public(a), "not public: %s" % a)
	NetDoor.fake = router; var d := Net.door; Settings.set_v("open_door", false)
	check(Net.host_game() == OK, "hosting"); await rest()
	check(d.ip == sees and d.state == NetDoor.SHUT and not d.looking, "the address is there, the door stays shut")
	check(log_.all(func(l: Array) -> bool: return l[0] == &"look"), "nothing was opened unasked"); check(MainMenu.address().begins_with(sees), "and it is what gets copied")
	d.open(); check(d.state == NetDoor.WAIT, "asking"); await rest(); check(d.state == NetDoor.OPEN and log_[-1] == [&"open", Net.port()], "open, on our port")
	d.shut(); await rest(); check(d.state == NetDoor.SHUT and log_[-1][0] == &"shut", "shut again")
	d.open(); d.shut(); await rest(); check(d.state == NetDoor.SHUT and log_[-1][0] == &"shut", "a change of mind while asking ends shut")
	opens = false; d.open(); await rest(); check(d.state == NetDoor.STUCK and not d.behind, "a router that says no")
	opens = true; sees = "100.70.1.1"; d.open(); await rest(); check(d.state == NetDoor.STUCK and d.behind, "a provider in front is told apart")
	sees = "203.0.113.7"; d.open(); await rest(); check(d.state == NetDoor.OPEN, "open")
	Net.leave(); await rest(); check(log_[-1][0] == &"shut" and d.ip == "" and d.state == NetDoor.SHUT, "leaving closes it and forgets the address")
	Settings.set_v("open_door", true); Net.host_game(); await rest(); check(d.state == NetDoor.OPEN, "remembered: opens by itself next time")
	Net.leave(); await rest(); check(log_[-1][0] == &"shut", "and closes"); Settings.set_v("open_door", false)
	print("RESULT " + ("OK" if bad == 0 else "%d FAILED" % bad)); get_tree().quit(bad)
