class_name BeanVoice extends Node
## Beans say their chat lines out loud: letters become syllables, syllables run into each other. Everything happens on the
## machine that hears it, so nothing more travels over the network. The sounds come from tools/sound/voice/letters.py, and
## build/voice/index.html there reads the same way as word(), plan() and mix() here: change both.
const TALK := "res://assets/audio/voice/bean_talk.tres"
## How a bean talks: pitch, letters a second, how much each one wobbles, how far the next one reaches into the last.
const PITCH := 1.59
const SPEED := 14.0
const WOBBLE := 0.03
const CLOSE := 0.55
## Every name has its own pitch, this far up or down.
const OWN := 0.09
## Nobody gives a speech: seconds, then the voice fades. The line itself stays in the chat.
const LONGEST := 5.0
const RATE := 32000
const VOW := {"a": "a", "e": "e", "i": "i", "o": "o", "u": "u", "ee": "ee", "oo": "oo", "ea": "ee", "ie": "ee", "ou": "oo", "ew": "oo", "ai": "e", "ay": "e", "ey": "e"}
const SAME := {"ck": "k", "ph": "f", "wh": "w", "qu": "q", "kn": "n", "wr": "r"}
const DIGITS: Array[String] = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]
const PLAIN := {"à": "a", "á": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "ā": "a", "ç": "c", "è": "e", "é": "e", "ê": "e", "ë": "e", "ì": "i", "í": "i", "î": "i", "ï": "i", "ñ": "n", "ò": "o", "ó": "o", "ô": "o", "õ": "o", "ö": "o", "ø": "o", "ù": "u", "ú": "u", "û": "u", "ü": "u", "ý": "y", "ß": "s"}
## Scripts we cannot read are babbled, the same sign always the same way.
const BABBLE: Array[String] = ["b_a", "n_i", "m_o", "l_u", "d_e", "y_oo", "w_a", "k_i", "g_o", "z_ee", "r_a", "h_oo"]

var _talk: AudioStreamWAV
var _mouths := {}        # peer -> [player on the spot, player in the ears]
var _tasks := {}         # task id -> peer
var _newest := {}        # peer -> number of its latest line: an older one that comes out late is dropped
var _n := 0
var spoken := 0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; Net.chat.connect(say)

func _exit_tree() -> void:
	for id: int in _tasks: WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()

func say(peer: int, text: String) -> void:
	if peer == 0 or float(Settings.get_v("voice")) <= 0.001: return
	if _talk == null: _talk = load(TALK)
	_n += 1; _newest[peer] = _n; var n := _n; var pitch := pitch_of(Net.name_of(peer)); var talk := _talk
	var id := WorkerThreadPool.add_task(func() -> void: _spoken.call_deferred(peer, n, mix(talk, text, pitch)))
	_tasks[id] = peer

static func pitch_of(who: String) -> float: return PITCH * (1.0 + OWN * ((who.hash() % 201) / 100.0 - 1.0))

func _process(_dt: float) -> void:
	for id: int in _tasks.keys(): if WorkerThreadPool.is_task_completed(id): WorkerThreadPool.wait_for_task_completion(id); _tasks.erase(id)
	for peer: int in _mouths.keys():
		if not Net.roster.has(peer): for p: Node in _mouths[peer]: p.queue_free()
		if not Net.roster.has(peer): _mouths.erase(peer); _newest.erase(peer); continue
		var b := body_of(peer); if b: _mouths[peer][0].global_position = b.global_position + Vector3.UP * 1.5

## The bean we can see saying it. None for ourselves, and none in the lobby.
static func body_of(peer: int) -> RemotePlayer:
	var b: Variant = Game.players.get(peer); return b if is_instance_valid(b) and b is RemotePlayer else null

func _spoken(peer: int, n: int, line: AudioStreamWAV) -> void:
	if line == null or _newest.get(peer, 0) != n or not Net.roster.has(peer): return
	if not _mouths.has(peer):
		var near := AudioStreamPlayer3D.new(); near.bus = &"Voice"; near.unit_size = 14.0; near.max_db = 0.0; near.attenuation_filter_db = -8.0
		var ear := AudioStreamPlayer.new(); ear.bus = &"Voice"; ear.volume_db = -5.0
		add_child(near); add_child(ear); _mouths[peer] = [near, ear]
	for p: Node in _mouths[peer]: p.call("stop")
	var b := body_of(peer); var mouth: Node = _mouths[peer][0 if b else 1]
	if b:
		b.talk_t = line.get_length(); (mouth as AudioStreamPlayer3D).global_position = b.global_position + Vector3.UP * 1.5
		(mouth as AudioStreamPlayer3D).panning_strength = 0.0 if Settings.get_v("mono") else 0.8
	mouth.set("stream", line); mouth.call("play"); spoken += 1

func talking(peer: int) -> bool: return _mouths.has(peer) and _mouths[peer].any(func(p: Node) -> bool: return p.get("playing"))

# ---------------------------------------------------------------- reading

## Steps to say. k: the sound, v and c: it has a vowel, a consonant. gap: a pause, in letters. i: where in the text.
static func plan(text: String) -> Array[Dictionary]:
	var o: Array[Dictionary] = []; var w := ""; var from := 0; var t := text.to_lower() + " "
	for i in t.length():
		var c: String = PLAIN.get(t[i], t[i]); var u := c.unicode_at(0)
		if u >= 97 and u <= 122:
			if w == "": from = i
			w += c; continue
		if c == "'" and w != "": continue
		if w != "": word(w, from, o); w = ""
		if i == t.length() - 1: break
		if u >= 48 and u <= 57: word(DIGITS[u - 48], i, o)
		elif u >= 0x370 and u < 0x2000 or u >= 0x3040 and u < 0xE000: o.append({"k": BABBLE[u % BABBLE.size()], "v": true, "c": true, "i": i})
		else: o.append({"gap": 3.0 if c in ".!?" else 2.0 if c in ",;:" else 0.45, "i": i})
	return o

static func _vowel(w: String, i: int) -> Array:
	var two := w.substr(i, 2)
	if two.length() == 2 and VOW.has(two): return [VOW[two], 2]
	if VOW.has(w[i]):
		var n := 1
		while i + n < w.length() and w[i + n] == w[i]: n += 1
		return [VOW[w[i]], n]
	if w[i] == "y" and i > 0 and not (i + 1 < w.length() and VOW.has(w[i + 1])): return ["ee" if i + 1 == w.length() and w.length() > 3 else "i", 1]
	return []

static func _any(s: String, of: String) -> bool:
	for c in s: if c in of: return true
	return false

static func word(w: String, at: int, o: Array[Dictionary]) -> void:
	var i := 0; var end := w.length()
	while i < end:
		var a := i; var v := _vowel(w, i)
		if not v.is_empty():
			if w[i] == "e" and v[1] == 1 and i == end - 1 and i > 1 and _any(w.left(i), "aiouy"): break   # are, phone
			i += v[1]; o.append({"k": v[0], "v": true, "c": false, "i": at + a}); continue
		var c := w.substr(i, 2); var n := 2
		if SAME.has(c): c = SAME[c]
		elif not c in ["sh", "ch", "th"]:
			c = w[i]; n = 1
			while i + n < end and w[i + n] == c: n += 1
			if c == "c" and i + n < end and w[i + n] in "eiy": c = "s"
		i += n; v = _vowel(w, i) if i < end else []
		if not v.is_empty() and w[i] == "e" and v[1] == 1 and i == end - 1 and _any(w.left(a), "aeiouy"): v = []
		if v.is_empty() and c == "g" and i == end and a > 0: break   # big, dog, coming: the last g is not said
		if v.is_empty(): o.append({"k": c, "v": false, "c": true, "i": at + a})
		else: i += v[1]; o.append({"k": c + "_" + v[0], "v": true, "c": true, "i": at + a})

# ---------------------------------------------------------------- the voice

## The whole line as one sound. Runs on a worker thread: it touches nothing but what it is given.
static func mix(talk: AudioStreamWAV, text: String, pitch: float) -> AudioStreamWAV:
	var o := plan(text); if not o.any(func(q: Dictionary) -> bool: return q.has("k")): return null
	var names: PackedStringArray = talk.get_meta("names"); var wide: int = talk.get_meta("wide"); var src := talk.data
	var dice := RandomNumberGenerator.new(); dice.seed = text.hash()
	# Sentences: a question climbs at its end, a shout is louder and higher.
	var ends: Array[Vector2i] = []; var from := 0; var t := text + "."
	for i in t.length(): if t[i] in ".!?" and (i + 1 == t.length() or not t[i + 1] in ".!?"): ends.append(Vector2i(from, i + 1)); from = i + 1
	var step := 1.0 / SPEED; var out := PackedFloat32Array(); out.resize(int((LONGEST + 0.5) * RATE)); var at := 0.0; var last_end := 0
	for j in o.size():
		var q := o[j]
		if q.has("gap"): at += q.gap * step; continue
		if at > LONGEST: break
		var s := Vector2i(0, t.length()); for e in ends: if q.i >= e.x and q.i < e.y: s = e; break
		var tail := t.substr(s.x, s.y - s.x); var u := float(q.i - s.x) / maxi(1, s.y - s.x)
		var r := pitch * (1.0 + dice.randf_range(-WOBBLE, WOBBLE)) * (1.05 - 0.1 * u); var loud := 0.95 if "!" in tail else 0.75
		if "?" in tail and u > 0.6: r *= 1.0 + (u - 0.6) * 0.8
		if "!" in tail: r *= 1.08
		var d := step * (2.0 if q.v and q.c else 1.4 if q.v else 1.0); var alone: bool = j + 1 >= o.size() or o[j + 1].has("gap")
		if alone and q.v: d *= 1.25
		var go := d if alone else d * (1.0 - CLOSE * 0.6); var full := d + 0.012 if alone else go; var fade := 0.03 if alone else maxf(0.03, d - go + 0.02)
		var base := names.find(q.k) * wide * 2
		if base >= 0:
			var first := int(at * RATE); var hold := int(full * RATE); var n := mini(mini(hold + int(fade * RATE), int((wide - 2) / r)), out.size() - first); var down := 1.0 / maxf(1.0, n - hold)
			for k in n:
				var x := k * r; var x0 := int(x); var b := base + x0 * 2; var y := lerpf(src.decode_s16(b), src.decode_s16(b + 2), x - x0) * loud
				out[first + k] += y if k <= hold else y * (1.0 - (k - hold) * down)
			last_end = maxi(last_end, first + n)
		at += go
	var bytes := PackedByteArray(); bytes.resize(last_end * 2); var hush := int((LONGEST - 0.4) * RATE)
	for k in last_end: bytes.encode_s16(k * 2, int(clampf(out[k] * (1.0 if k < hush else maxf(0.0, 1.0 - (k - hush) / (0.6 * RATE))), -32000.0, 32000.0)))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = RATE; w.data = bytes; return w
