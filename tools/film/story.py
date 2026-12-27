"""The story trailer's own scenes: the bean finds the town, dreams of its last game, and turns the crank.
They are played by the ending of Survive Against Zombeans, in a throwaway copy of that project, which is never changed itself.
  python tools/film/story.py <copy of the project> <out.avi> [--small]     needs flash/0000.jpg ... (the dream) beside the copy"""
import os, re, subprocess, sys, tempfile
C, OUT = [os.path.abspath(a) for a in sys.argv[1:3]]; small = "--small" in sys.argv; W, H = (640, 360) if small else (1920, 1080)
GODOT = os.path.expanduser("~/Downloads/Godot_v4.7-stable_win64.exe/Godot_v4.7-stable_win64_console.exe")
src = os.path.join(C, "scripts/ui/epilogue.gd"); keep = src + ".first"
if not os.path.exists(keep): open(keep, "w", encoding="utf8", newline="").write(open(src, encoding="utf8", newline="").read())
s = open(keep, encoding="utf8").read()
def r(a, b, n=1): global s; assert s.count(a) == n, (s.count(a), a[:80]); s = s.replace(a, b)
def shot(name, body): global s; s, n = re.subn(r"(?ms)^func _s_%s\(\) -> void:.*?(?=^func |^# ---|\Z)" % name, lambda m: body.strip("\n") + "\n", s); assert n == 1, name

s = re.sub(r"(?m)^const CUTS := .*$", 'const CUTS := [["town", 0.0], ["scarf", 6.4], ["think", 10.7], ["horn", 17.9], ["honk", 23.0], ["shock", 25.6], ["eyes", 27.6], ["oops", 31.2], ["again", 33.4], ["end", 36.8]]\nvar _dream: Array[Texture2D] = []; var _sign: Array[Node3D] = []', s)
r('_put(Town.node("board"), HORN.x + 1.75, HORN.z + 0.55, PI); _write_on("DO NOT\\nTOUCH", Vector3(HORN.x + 1.75, 1.21, HORN.z + 0.65), 0.0, 110, 1.15, Color("c9302c"))',
  '_sign = [_put(Town.node("board"), HORN.x + 2.35, HORN.z + 0.35, PI, 1.65)]; _write_on("DO NOT\\nTOUCH", Vector3(HORN.x + 2.35, 1.99, HORN.z + 0.52), 0.0, 180, 1.92, Color("c9302c")); _sign.append(_w.get_child(-1))')
r("var i := 0\n\tfor q: Array in [[\"ffb08a\"", "for k in 400:\n\t\tvar f := DREAM + \"/%04d.jpg\" % k\n\t\tif not FileAccess.file_exists(f): break\n\t\t_dream.append(ImageTexture.create_from_image(Image.load_from_file(f)))\n\tvar i := 0\n\tfor q: Array in [[\"ffb08a\"")
s = s.replace("var _dream:", 'const DREAM := "%s"\nvar _dream:' % os.path.join(os.path.dirname(C), "flash").replace("\\", "/"), 1)

# It stops, it stares, it compares the card, then it walks in.
shot("town", '''
func _s_town() -> void:
	_light(DAY, 90.0, 420.0); _sun.rotation_degrees = Vector3(-40, 32, 0); var go := _ease(2.7, 2.95, _u); var z := 5.0 - 2.3 * maxf(0.0, _u - 2.7); var x := _road(z); var hop := 0.35 * maxf(0.0, sin((_u - 2.1) * 9.0)) if _u > 2.1 and _u < 2.45 else 0.0; _pose(_bean, Vector3(x, _h(x, z) + hop, z), 0.0, _u * 8.0, go); _mood(_bean, "happy"); var k := _ease(0.0, 6.4, _u); _look(Vector3(1.6 - 0.8 * k, 2.3 + 0.5 * k, 14.2 - 6.4 * k), Vector3(0.3, 0.7 + 0.5 * k, -20.0), 33.0); _crowd_home(false); for q in _sign: q.visible = false
	var a := _ease(0.7, 1.1, _u) * (1.0 - _ease(2.9, 3.3, _u)); _card.visible = a > 0.0; _card.position = Vector2(size.x - 750, size.y * 0.5 - 170 + 760 * (1.0 - a)); _card.rotation = 0.06 - 0.02 * _u; _once("birds", 0.0, func() -> void: Audio.island("meadow"); Audio.music("meadow")); _sound(&"whoosh", 0.7, -4.0); _sound(&"ooh", 2.05)
''')
shot("bench", '''
func _s_think() -> void:
	_light(DAY, 90.0, 420.0); _sun.rotation_degrees = Vector3(-38, 30, 0); _folk_away(); var turn := _ease(5.6, 5.95, _u) - 1.7 * _ease(6.1, 6.3, _u) + 1.7 * _ease(6.5, 6.7, _u)
	_pose(_bean, Vector3(0.6, 0.42, -31.15), PI + 0.95 * turn, 0.0, 0.0); for s: int in [-1, 1]: _bean.get_node("Foot%d" % s).position = Vector3(0.19 * s, 0.06, -0.42 + 0.05 * sin(t * 4.0 + s * 1.5)); _bean.get_node("Hand%d" % s).position = Vector3(0.5 * s, 0.5, -0.22)
	if _u > 0.4 and _u < 1.4: _bean.scale = Vector3(1.0 + 0.10 * sin((_u - 0.4) * PI), 1.0 - 0.10 * sin((_u - 0.4) * PI), 1.0 + 0.1 * sin((_u - 0.4) * PI))
	_mood(_bean, "joy" if _u < 5.25 else "happy"); var k := _ease(5.9, 7.0, _u); var w := _ease(0.0, 1.4, _u) * (1.0 - k); _look(Vector3(3.6 - 0.5 * k, 1.9, -25.0 + 0.1 * _u), Vector3(0.0 - 1.25 * w - 2.4 * k, 1.25 + 0.75 * maxf(k, w), -31.0), 32.0); _sound(&"aah", 0.45); _sound(&"bop", 5.2, 4.0, 1.5); _sound(&"hm", 5.75); for q in _sign: q.visible = _u > 2.3   # Behind the dream somebody puts up a sign.
''')
# The sign first. Then somebody who cannot read.
shot("horn", '''
func _s_horn() -> void:
	_light(DAY, 90.0, 420.0); _sun.rotation_degrees = Vector3(-38, 26, 0); _folk_away(); var v := maxf(0.0, _u - 1.15); var come := _ease(0.0, 0.6, v); var look := 0.75 * sin((v - 0.75) * 4.2) * _ease(0.7, 0.8, v) * (1.0 - _ease(2.1, 2.25, v)); var p := HORN + Vector3(-0.1 - 4.2 * (1.0 - come), 0, lerpf(3.0, 1.95, come * 0.6 + _ease(2.2, 2.5, v) * 0.4)); _pose(_bean, p, lerpf(-PI * 0.5, look * 2.4, _ease(0.45, 0.65, v)), v * 14.0, (1.0 - _ease(0.5, 0.65, v)) + _ease(2.2, 2.25, v) * (1.0 - _ease(2.4, 2.5, v)))
	var reach := _ease(2.45, 2.8, v); var turn := _ease(3.0, 3.5, v); var c := _cranks[0]; c.rotation.z = -turn * TAU * 0.9; var tip := c.to_global(Vector3(0, 0.55, -0.42)); var hand: Node3D = _bean.get_node("Hand1"); hand.global_position = hand.global_position.lerp(tip, reach); _mood(_bean, "happy" if v < 2.9 else "joy")
	var k := _ease(0.0, 5.0, _u); _look(Vector3(-2.6 - 0.5 * k, 1.85, -23.6 - 0.7 * k), Vector3(-5.35, 1.45, -29.2), 33.0); _sound(&"hm", 3.15, 0.0, 1.12); _sound(&"ratchet", 4.15); _once("hush", 3.7, func() -> void: Audio.music(""))
''')
r('Audio.play(&"siren"); ', '')
r('var s := "H" + "O".repeat(clampi(int(_u * 9.0) + 2, 2, 9)) + "NK!"', 'var s := "AW" + "O".repeat(clampi(int(_u * 7.0) + 2, 2, 10)) + "!"')
shot("black", '''
## Everybody looks at whoever did it.
func _s_shock() -> void:
	_light(DAY, 90.0, 420.0); _sun.rotation_degrees = Vector3(-38, 200, 0); var b := HORN + Vector3(0.35, 0, 2.3)
	for k in _folk.size():
		var p := Vector3(-9.0 + k * 1.02, 0, -21.6 - 0.9 * absf(sin(k * 2.1))); var late := 0.12 + 0.07 * ((k * 3) % 8); var f := clampf((_u - late) / 0.4, 0.0, 1.0); var d := b - p; var shiver := 0.02 * sin(t * 50.0 + k) * _ease(0.9, 1.0, _u)
		_pose(_folk[k], p + Vector3(shiver, 0.55 * sin(f * PI), 0), atan2(-d.x, -d.z), 0.0, 0.0, 0.0, _folk[k].get_meta("tall"), 1.0); _mood(_folk[k], "hurt")
		_once("e%d" % k, late, func() -> void: Audio.play(&"peek", 3.0, 0.9 + 0.07 * k))
	_look(Vector3(-5.4, 1.35, -28.0 + 0.7 * _ease(0.0, 2.0, _u)), Vector3(-5.4, 1.15, -22.0), 46.0); _bean.position.y = -50.0; _sound(&"cheer", 0.1, -60.0)
## Later that day.
func _s_again() -> void:
	_light(DAY, 90.0, 420.0); _sun.rotation_degrees = Vector3(-38, 26, 0); var c := _cranks[0]; c.rotation.z = 0.0; var no := _u > 1.5; var j := clampf((_u - 1.5) / 0.45, 0.0, 1.0)
	_pose(_bean, HORN + Vector3(-0.1, 0.5 * sin(j * PI), 1.95), 2.6 * _ease(1.75, 2.0, _u), 0.0, 0.0, 0.0); _mood(_bean, "happy" if not no or _u > 2.2 else "hurt"); var hand: Node3D = _bean.get_node("Hand1"); hand.global_position = hand.global_position.lerp(c.to_global(Vector3(0, 0.55, -0.42)), _ease(0.5, 1.4, _u) * (1.0 - _ease(1.5, 1.6, _u)))
	for k in _folk.size():
		var side := -1.0 if k % 2 else 1.0; var a := side * (0.62 + 0.25 * int(k / 2)); var p := HORN + Vector3(0.5 + sin(a) * 4.1, 0, 0.9 + cos(a) * 2.2); var d := HORN + Vector3(0, 0, 1.9) - p; _pose(_folk[k], p + Vector3(0, 1.0 * absf(sin(j * PI * 2.0)), 0), atan2(-d.x, -d.z), 0.0, 0.0, 1.0 if no else 0.0, _folk[k].get_meta("tall")); _mood(_folk[k], "hurt" if no else "happy")
	_look(Vector3(-3.9, 2.7, -20.6), Vector3(-5.6, 1.45, -29.0), 36.0); _sound(&"hm", 0.35, 0.0, 1.12); _sound(&"cheer", 1.5, 2.0, 0.8); _sound(&"oops", 2.2)
''')
# What is written over it.
r('UI.put(c, "...oops.", Vector2(m.x + 330, m.y - 275), 104', 'UI.put(c, "...oops.", Vector2(size.x * 0.25, size.y * 0.29), 112')
r('"town": _line("A quiet town. Just like on the card.", 1.9, 4.5)', '"town": _line("A quiet town. Just like on the card.", 2.0, 5.2)')
r('"bench": _line("Finally. Peace and quiet.", 0.7, 2.6)', '''"think":
			_line("This is finally the end...", 0.5, 2.4); _line("No more running. No more jumping.", 2.7, 5.0); _bubble(c)
		"shock":
			for k in _folk.size():
				var late := 0.12 + 0.07 * ((k * 3) % 8); if _u > late: UI.put(c, "!", _on(_folk[k].position + Vector3(0, 2.15 * float(_folk[k].get_meta("tall")), 0)), int(100 * (1.0 + 0.6 * (1.0 - _ease(late, late + 0.15, _u)))), UI.RED, 1)
		"again": if _u > 1.5: UI.put(c, "NO!", Vector2(size.x * 0.27, size.y * 0.30) + Vector2(sin(t * 61.0), sin(t * 73.0)) * 12.0 * (1.0 - _ease(1.6, 2.1, _u)), int(210 * (1.0 + 0.3 * (1.0 - _ease(1.5, 1.65, _u)))), UI.GOLD, 1)''')
r("func _on(p: Vector3)", '''func _cloud(at: Vector2, r: Vector2, puff := 0.085) -> PackedVector2Array:
	var l := PackedVector2Array(); for k in 132: var a := TAU * k / 132.0; l.append(at + Vector2(cos(a) * r.x, sin(a) * r.y) * (1.0 + puff * absf(sin(a * 5.5 + t * 0.35)) + 0.008 * sin(t * 2.6)))
	return l
## The last game, as the bean remembers it.
func _bubble(c: Control) -> void:
	var h := size.y; var at := Vector2(size.x * 0.315, h * 0.40); var from := _on(_bean.position + Vector3(-0.35, 1.75, 0))
	if _u >= 5.2:
		var f := clampf((_u - 5.2) / 0.45, 0.0, 1.0)
		if f < 1.0:
			for k in 22: var a := TAU * k / 22.0; c.draw_circle(at + Vector2(cos(a) * h * 0.42, sin(a) * h * 0.25) * (1.0 + 0.55 * f), h * 0.032 * (1.0 - f) * (1.0 + 0.5 * sin(k * 2.3)), Color("fff6e2"))
			UI.put(c, "POP!", at, int(h * 0.13 * (0.7 + 0.5 * f)), Color(UI.GOLD, 1.0 - f * f), 1)
		return
	for k in 3:
		var g := _ease(1.35 + 0.13 * k, 1.5 + 0.13 * k, _u); if g > 0.0: var q := from.lerp(at + Vector2(h * 0.33, h * 0.21), 0.16 + 0.34 * k) + Vector2(0, sin(t * 2.0 + k) * 5.0); var z := h * (0.013 + 0.010 * k) * g; c.draw_circle(q, z + 5.0, UI.INK); c.draw_circle(q, z, Color("fff6e2"))
	var g := _ease(1.75, 2.0, _u); if g <= 0.0: return
	g *= 1.0 + 0.10 * sin(PI * clampf((_u - 1.9) / 0.3, 0.0, 1.0)) + 0.07 * _ease(4.9, 5.2, _u); var r := Vector2(h * 0.415, h * 0.243) * g; c.draw_colored_polygon(_cloud(at, r * 1.0 + Vector2(23, 23) * g), UI.INK); c.draw_colored_polygon(_cloud(at, r + Vector2(16, 16) * g), Color("fff6e2"))
	var p := _cloud(at, r); var uv := PackedVector2Array(); for q in p: uv.append((q - at) / (r * 2.22) + Vector2(0.5, 0.5))
	if not _dream.is_empty(): c.draw_colored_polygon(p, Color.WHITE, uv, _dream[clampi(int((_u - 1.9) * 60.0), 0, _dream.size() - 1)])
func _on(p: Vector3)''')
open(src, "w", encoding="utf8", newline="").write(s)
open(os.path.join(C, "tools/trailer/story.gd"), "w", encoding="utf8").write('''extends Node
func _ready() -> void:
	Settings.frozen = true; Settings.wins = {}; for k: String in Worlds.ORDER: Settings.wins[k] = true
	var l := CanvasLayer.new(); add_child(l); var e := Epilogue.new().setup("ember"); l.add_child(e); e._skip.visible = false; e.done.connect(func() -> void: print("FILM OK"); get_tree().quit())
''')
open(os.path.join(C, "override.cfg"), "w").write("[display]\nwindow/size/window_width_override=%d\nwindow/size/window_height_override=%d\nwindow/size/borderless=true\n[editor]\nmovie_writer/mjpeg_quality=0.96\nmovie_writer/video_quality=0.96\nmovie_writer/mix_rate=48000\n" % (W, H))
box = os.path.join(os.path.dirname(C), "box_story"); os.makedirs(box, exist_ok=True)
p = subprocess.run([GODOT, "--path", C, "--write-movie", OUT, "--fixed-fps", "60", "--disable-vsync", "--resolution", "%dx%d" % (W, H), "res://tools/trailer/story.tscn"], env=dict(os.environ, APPDATA=box), capture_output=True, text=True, encoding="utf8", errors="replace", timeout=900)
print("\n".join(l for l in (p.stdout + "\n" + p.stderr).splitlines() if re.search("FILM|SCRIPT ERROR|Parse|epilogue.gd|SHADER ERROR", l))[:2500], os.path.getsize(OUT) // 1000000, "MB")
