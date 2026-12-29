extends Node
## Co-op with nobody else there yet: chat and emotes work all the same. Alone without co-op there is no chat.
##   res://scripts/tests/test_chat_alone.tscn -- --test --map=canyon [--out=C:/.../x] (pictures need a window)
var _bad := 0
func check(ok: bool, t: String) -> void:
	if not ok: _bad += 1
	print("%s %s" % ["PASS" if ok else "FAIL", t])
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func key(code: Key, uni := 0) -> void:
	var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.unicode = uni; e.pressed = true; get_viewport().push_input(e)
	var u := e.duplicate() as InputEventKey; u.pressed = false; get_viewport().push_input(u)
func _ready() -> void:
	GameState.reset(7); add_child(GameWorld.new()); await wait(0.5)
	if Game.hud.guide: Game.hud.guide.skip()
	var box := Game.hud.chat; await wait(0.3)
	check(not box.visible, "single player has no chat"); key(KEY_ENTER); await wait(0.3); check(not Game.hud.any_open(), "and Enter opens nothing")
	Net.host_with(OfflineMultiplayerPeer.new()); await wait(0.6)
	check(Net.online and Net.player_count() == 1, "a co-op game with one player"); check(box.visible and box.size.y > 100.0, "the chat box is there (%s)" % box.size)
	key(KEY_ENTER); await wait(0.3); check(Game.hud.screen_name == "chat" and box.writing() and not get_tree().paused, "Enter opens the line")
	key(KEY_H, 104); key(KEY_I, 105); await wait(0.2); check(box.line.text == "hi", "I can type (%s)" % box.line.text)
	if Game.flag("out"): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(Game.arg("out") + "_write.png")
	key(KEY_ENTER); await wait(0.3)
	check(not Game.hud.any_open() and Net.chats.any(func(m: Dictionary) -> bool: return m.text == "hi" and m.name == Net.name_of(1)), "Enter sends it, with my name")
	if Game.flag("out"): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(Game.arg("out") + "_sent.png")
	check(box.back() > 0.9, "somebody just spoke: the dark back is there (%.2f)" % box.back()); await wait(ChatBox.FRESH + 0.5)
	check(box.back() == 0.0 and box.visible and box.modulate.a == 1.0 and box._rows.any(func(r: Dictionary) -> bool: return r.t == "hi"), "later the back is gone and the words are still there")
	if Game.flag("out"): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(Game.arg("out") + "_clear.png")
	Net.say("again"); await wait(0.2); check(box.back() > 0.9, "a new message brings the back again (%.2f)" % box.back())
	Input.action_press("emote"); Net.run_sync.open_faces("emote"); await wait(0.2); check(EmoteWheel.up(), "the emote wheel opens too")
	print("RESULT %d failed" % _bad); get_tree().quit(1 if _bad else 0)
