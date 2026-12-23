class_name NetDoor extends Node
## The host's way in from the internet: which address the world sees, and a door in the router for as long as the game is hosted.
## The router is asked first (UPnP). Only if it does not know, a public page that answers with the caller's address and nothing else.
## Looking up the address changes nothing. The door is opened only when the host says so (Settings "open_door"), and closed with the game.
## Looking and opening take seconds, so both run on a thread of their own.
signal changed
enum { SHUT, WAIT, OPEN, STUCK }
## The door closes by itself after this long, should the game crash. Renewed at half time.
const LEASE := 7200
const PAGES: Array[String] = ["https://ipv4.icanhazip.com", "https://api.ipify.org"]

var state := SHUT
var ip := ""
## The router's own address is not a public one: another router or the provider stands in front, and no door of ours helps.
var behind := false
var looking := false
var _port := 0
var _job: Thread
var _todo: Array[StringName] = []
var _age := 0.0
var _http: HTTPRequest; var _page := 0
static var fake: Callable   ## Tests: (what, port) -> Dictionary, instead of a real router.

## Hosting has begun. The address is wanted in any case.
func begin(port: int) -> void:
	_port = port; state = SHUT; ip = ""; behind = false; _page = 0; _port_gone = false
	if (Game.automated() and not fake.is_valid()) or DisplayServer.get_name() == "headless" and not fake.is_valid(): return
	looking = true; _ask(&"open" if Settings.get_v("open_door") == true else &"look")
func open() -> void:
	if _port > 0 and state in [SHUT, STUCK]: _ask(&"open")
func shut() -> void:
	# A door still being opened is closed again right after.
	if state in [OPEN, WAIT]: _ask(&"shut")
	if state != WAIT: state = SHUT
	changed.emit()
## Hosting is over.
func end() -> void:
	if _port == 0: return
	if state in [OPEN, WAIT]: _ask(&"shut")
	_port_gone = true; state = SHUT; ip = ""; looking = false; changed.emit()
var _port_gone := false

func _ask(what: StringName) -> void:
	if what == &"open": state = WAIT; _port_gone = false
	_todo.append(what); changed.emit(); _next()
func _next() -> void:
	if _job or _todo.is_empty(): return
	var what: StringName = _todo.pop_front(); _job = Thread.new(); _job.start(_work.bind(what, _port))

## On the thread. {what, ip, ok}
static func _work(what: StringName, port: int) -> Dictionary:
	if fake.is_valid(): return fake.call(what, port)
	var out := {"what": what, "ip": "", "ok": false}; var u := UPNP.new()
	if u.discover(2000, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS or u.get_gateway() == null or not u.get_gateway().is_valid_gateway(): return out
	if what == &"shut": out.ok = u.delete_port_mapping(port, "UDP") == UPNP.UPNP_RESULT_SUCCESS; return out
	out.ip = u.query_external_address()
	if what == &"open":
		var r := u.add_port_mapping(port, port, "Defend against Zombeans", "UDP", LEASE)
		# Some routers only know doors that stay. Ours is still closed when the game ends.
		if r != UPNP.UPNP_RESULT_SUCCESS: r = u.add_port_mapping(port, port, "Defend against Zombeans", "UDP", 0)
		out.ok = r == UPNP.UPNP_RESULT_SUCCESS
	return out

func _process(dt: float) -> void:
	if _job and not _job.is_alive():
		var r: Dictionary = _job.wait_to_finish(); _job = null; _took(r); _next()
	if state == OPEN:
		_age += dt
		if _age > LEASE * 0.5: _age = 0.0; _todo.append(&"open"); _next()

func _took(r: Dictionary) -> void:
	if r.what == &"shut": if not _port_gone: state = SHUT; changed.emit(); return
	if r.what == &"shut" or _port_gone: return
	var seen: String = r.ip; behind = seen != "" and not is_public(seen)
	if is_public(seen): ip = seen; looking = false
	if r.what == &"open": state = OPEN if r.ok and not behind else STUCK; _age = 0.0
	if ip == "": _read_page()
	changed.emit()

func _read_page() -> void:
	if fake.is_valid(): looking = false; return
	if _http == null: _http = HTTPRequest.new(); _http.timeout = 6.0; _http.max_redirects = 2; _http.body_size_limit = 256; add_child(_http); _http.request_completed.connect(_read)
	if _page >= PAGES.size() or _http.request(PAGES[_page]) != OK: looking = false; changed.emit()
func _read(result: int, code: int, _head: PackedStringArray, body: PackedByteArray) -> void:
	var a := body.get_string_from_ascii().strip_edges() if result == HTTPRequest.RESULT_SUCCESS and code == 200 else ""
	if _port_gone: return
	if is_public(a): ip = a; looking = false; changed.emit(); return
	_page += 1; _read_page()

## An address the whole world can reach. IPv4 only, as the game listens.
static func is_public(a: String) -> bool:
	if not a.is_valid_ip_address() or a.contains(":"): return false
	var n := a.split(".", false); var x := int(n[0]); var y := int(n[1])
	return not (x in [0, 10, 127] or x >= 224 or (x == 172 and y >= 16 and y < 32) or (x == 192 and y == 168) or (x == 169 and y == 254) or (x == 100 and y >= 64 and y < 128))

func _exit_tree() -> void:
	# The last thing the game does: no door stays open behind it.
	var left := state == OPEN or _todo.has(&"shut")
	if _job:
		var r: Dictionary = _job.wait_to_finish(); _job = null
		if r.what == &"open": left = left or r.ok
	if left and _port > 0: _work(&"shut", _port)
