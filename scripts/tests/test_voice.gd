extends Node
## The beans' talk without a world: reading, mixing, length and loudness. In a real game: test_play_net.
## The lines below are what the test page (tools/sound/voice/page.html) reads.
const READ := [
	["Hello! Are you ready? The zombeans are coming!", "h_e l_o | | a r | y_oo | r_ee d_ee | | th_e | z_o m b_ee n s | a r | c_o m_i n |"],
	["quick shock, church thing, xylophone rhythm phone back queue", "q_i k | sh_o k | | ch_u r ch | th_i n | | x_i l_o f_o n | r h_i th m | f_o n | b_a k | q_e u"],
	["big dog coming egg go again g", "b_i | d_o | c_o m_i n | e | g_o | a g_e n | g"],
	["café bee yes sky don't buy why the me", "c_a f | b_ee | y_e s | s k_i | d_o n t | b_u i | w_i | th_e | m_e"],
	["pop pop, big party!", "p_o p | p_o p | | b_i | p_a r t_ee |"],
	["ice city cage pull boss", "i s | s_i t_ee | c_a g | p_u l | b_o s"]]
var bad := 0
func check(ok: bool, what: String) -> void:
	print(("  PASS " if ok else "  FAIL ") + what); if not ok: bad += 1
func _peak(w: AudioStreamWAV) -> int:
	var m := 0
	for i in w.data.size() / 2: m = maxi(m, absi(w.data.decode_s16(i * 2)))
	return m
func _ready() -> void:
	for r: Array in READ:
		var got := " ".join(BeanVoice.plan(r[0]).map(func(q: Dictionary) -> String: return q.get("k", "|"))); check(got == r[1], "reads '%s' as the page does%s" % [r[0], "" if got == r[1] else ": %s, not %s" % [got, r[1]]])
	var talk: AudioStreamWAV = load(BeanVoice.TALK); var names: PackedStringArray = talk.get_meta("names")
	check(names.size() == 199 and talk.data.size() == 199 * int(talk.get_meta("wide")) * 2, "all 199 sounds are there")
	var lost := {}
	for c in "bcdfghjklmnpqrstvwxyz": for v in ["a", "e", "i", "o", "u", "ee", "oo"]: for q: Dictionary in BeanVoice.plan(c + v): if q.has("k") and not names.has(q.k): lost[q.k] = 1
	for b in BeanVoice.BABBLE: if not names.has(b): lost[b] = 1
	check(lost.is_empty(), "every syllable has its sound %s" % [lost.keys()])
	var t0 := Time.get_ticks_usec(); var line := BeanVoice.mix(talk, READ[0][0], BeanVoice.PITCH); var ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("  NOTE one line: %.2f s of talk, mixed in %.0f ms on its own thread" % [line.get_length(), ms])
	check(line.get_length() > 1.5 and line.get_length() < 3.2, "a sentence takes about two seconds"); var top := _peak(line); check(top > 6000 and top < 32000, "loud enough and never cut off (%d)" % top)
	line.save_to_wav(Game.arg("out", "user://bean_line") + ".wav")
	var long := BeanVoice.mix(talk, "zombeans at the gate ".repeat(7).left(140), BeanVoice.PITCH); check(long.get_length() < 5.6, "a long line ends after five seconds (%.1f)" % long.get_length())
	var shout := BeanVoice.mix(talk, "AAAAAA!!!", 1.7); check(shout.get_length() < 1.0, "a scream is short")
	for t: String in ["", "   ", "...?!", ":)", "123", "\u4f60\u597d", "\u043f\u0440\u0438\u0432\u0435\u0442", "\U01F600", "'", "y", "g"]:
		var w := BeanVoice.mix(talk, t, BeanVoice.PITCH); var can := t in ["123", "\u4f60\u597d", "\u043f\u0440\u0438\u0432\u0435\u0442", "y", "g"]; check((w != null and w.get_length() > 0.03) == can, "'%s' %s" % [t, "is said" if can else "stays silent"])
	check(BeanVoice.pitch_of("Ada") == BeanVoice.pitch_of("Ada") and not is_equal_approx(BeanVoice.pitch_of("Ada"), BeanVoice.pitch_of("Bo")), "every name has its own pitch, always the same")
	print("RESULT %s" % ("PASSED" if bad == 0 else "FAILED %d" % bad)); get_tree().quit(1 if bad else 0)
