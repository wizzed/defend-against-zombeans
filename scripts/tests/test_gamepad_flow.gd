extends PadDriver
## A whole solo run by controller, from the title and back, through the real main scene.
##   tools/gd.sh <box> --headless --fixed-fps 60 res://scripts/tests/test_gamepad_flow.tscn
func _ready() -> void: outlive()
func run() -> void:
	Records.set_flag(Guide.FLAG, false)
	await wait(1.2); var m := get_tree().current_scene; var menu: MainMenu = m.menu
	ok(not Pad.active and Pad.free_cursor() == Input.MOUSE_MODE_VISIBLE, "starts on mouse and keyboard")
	await tap(JOY_BUTTON_DPAD_DOWN); ok(Pad.active and cur_text() == "Play solo", "first press wakes the highlight on Play solo (%s)" % cur_text())
	ok(Pad.free_cursor() == Input.MOUSE_MODE_HIDDEN, "cursor hides")
	await tap(JOY_BUTTON_DPAD_DOWN); ok(cur_text() == "Co-op", "D-pad moves down (%s)" % cur_text()); await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_A); await wait(0.6); ok(menu.page == "solo" and cur() is GoalCard, "A opens the solo page on a goal card (page '%s', on %s %s)" % [menu.page, cur(), cur_text()])
	await tap(JOY_BUTTON_B); await wait(0.1); ok(menu.page == "" and cur_text() == "Play solo", "B backs out to the button we came from (%s)" % cur_text())
	await tap(JOY_BUTTON_A); await wait(0.6)
	await tap(JOY_BUTTON_DPAD_LEFT); await tap(JOY_BUTTON_DPAD_LEFT); await tap(JOY_BUTTON_A); ok(menu._goal == 0, "picks the short goal (%d)" % menu._goal)
	ok(await walk(JOY_BUTTON_DPAD_DOWN, "Crank the Siren"), "walks down to the start button (%s)" % cur_text())
	await tap(JOY_BUTTON_A); await wait(1.5)
	ok(m.world != null and GameState.goal == 50_000, "the run starts"); if m.world == null: done("GAMEPAD FLOW"); return
	var p := Game.player; var s := Game.siren; var h := Game.hud
	ok(not p.virtual_input and not h.any_open() and Pad.active, "playing, by pad")
	# Siren
	await tap(JOY_BUTTON_RIGHT_SHOULDER); await wait(0.5); ok(h.screen_name == "siren" and cur() is PadSpot, "RB opens the Siren, dial picked")
	await tap(JOY_BUTTON_DPAD_RIGHT); await wait(0.2); var con := h.screen as SirenConsole; ok(con._now() == 10 and s.volume == 0, "D-pad turns it to 10 (%d, %d)" % [con._now(), s.volume]); ok(con._set_key() == "A", "the button shows A"); await tap(JOY_BUTTON_A); ok(s.volume == 10, "A on the dial sets it (%d)" % s.volume)
	for i in 13: stick(true, Vector2.from_angle(-PI * 0.5 + i * 0.05) * 0.95); await frames(2)
	stick(true, Vector2.ZERO); await wait(0.2); var spun := con._now(); ok(spun > 10 and s.volume == 10, "spinning the right stick turns it too (%d)" % spun)
	await tap(JOY_BUTTON_DPAD_DOWN); ok(cur() is TinButton and cur() != con._up, "down leaves the dial (%s)" % cur_text())
	ok(con._set_key() == ("A" if cur() == con._set else "LB"), "the button shows the key that works from here (%s)" % con._set_key()); await tap(JOY_BUTTON_LEFT_SHOULDER); ok(s.volume == spun, "LB sets it from anywhere on the desk (%d)" % s.volume)
	await tap(JOY_BUTTON_RIGHT_SHOULDER); await wait(0.2); ok(not h.any_open() and not p.ui_open, "RB closes it, and does not open it again (%s)" % (h.screen_name + str(h.screen == con)))
	# Shoot
	p.weapons.give("carbine"); await wait(0.4); var before: int = p.weapons.ammo["carbine"]; await trigger(JOY_AXIS_TRIGGER_RIGHT, 0.2); ok(p.weapons.ammo["carbine"] < before, "RT fires")
	await tap(JOY_BUTTON_X); await wait(0.1); ok(p.weapons.reloading > 0.0, "tapping X reloads"); await wait(1.5)
	# Armory
	Economy.bank.usd = 20000; p.teleport(Game.build.of_kind("armory")[0].global_position + Vector3(0, 0.3, 4.2)); await wait(0.5)
	ok(h.reticle.prompt_text.contains("Hold [interact]") == p.weapons.can_reload() and h.reticle.prompt_text.contains("[interact]"), "prompt asks for a hold only while the gun could reload (%s)" % h.reticle.prompt_text)
	button(JOY_BUTTON_X, true); await wait(0.4); button(JOY_BUTTON_X, false); await wait(0.5)
	ok(h.screen_name == "armory" and cur() is ArmoryCard, "holding X opens the Armory"); var ar := h.screen as ArmoryScreen
	await tap(JOY_BUTTON_RIGHT_SHOULDER); ok(ar.tab == 1, "RB turns the shelf"); await tap(JOY_BUTTON_LEFT_SHOULDER); ok(ar.tab == 0 and cur() == ar._sel, "LB turns it back")
	ok(ar._sel.id == "carbine", "it opens on the gun in hand (%s)" % ar._sel.id); await tap(JOY_BUTTON_DPAD_RIGHT); ok(ar._sel.id != "carbine" and not ar._sel.owned(), "right goes to the next one (%s)" % ar._sel.id)
	var had := p.weapons.owned.size(); await tap(JOY_BUTTON_A); await wait(0.3); ok(p.weapons.owned.size() == had, "the first A after opening buys nothing"); await tap(JOY_BUTTON_A); await wait(0.3); ok(p.weapons.owned.size() == had + 1, "A buys the picked gun (%s)" % ar._sel.id)
	await tap(JOY_BUTTON_B); await wait(0.2); ok(not h.any_open() and p.is_on_floor(), "B closes it")
	# Tower
	p.teleport(Vector3(0, 0.3, -16)); p.yaw = 0.0; p.pitch = -0.35; await wait(0.3)
	await tap(JOY_BUTTON_DPAD_UP); await wait(0.2); ok(p.build_mode, "D-pad up starts building")
	var c0 := h.build_bar.cat; await tap(JOY_BUTTON_LEFT_SHOULDER); ok(h.build_bar.cat != c0 and not h.any_open(), "LB changes the shelf"); await tap(JOY_BUTTON_RIGHT_SHOULDER)
	while p.build_id != "watchtower" and h.build_bar._pick[c0] < 8: await tap(JOY_BUTTON_DPAD_RIGHT)
	var rot := p.build_rot; await tap(JOY_BUTTON_Y); ok(p.build_rot != rot and p.build_id == "watchtower", "Y turns the ghost")
	var n := Game.build.count("watchtower"); await trigger(JOY_AXIS_TRIGGER_RIGHT, 0.15); await wait(0.2); ok(Game.build.count("watchtower") == n + 1, "RT places a tower (%s, bank %d, hall %d)" % [h.reticle.prompt_text, Economy.bank.usd, int(p.build_mode)])
	await tap(JOY_BUTTON_B); await wait(0.1); ok(not p.build_mode, "B stops building")
	# Pause
	await tap(JOY_BUTTON_START); await wait(0.6); ok(h.screen_name == "pause" and get_tree().paused and cur_text() == "Keep going", "Start pauses (%s)" % cur_text())
	await tap(JOY_BUTTON_A); await wait(0.1); ok(not get_tree().paused and p.velocity.y <= 0.1, "A resumes without a jump")
	await tap(JOY_BUTTON_START); await wait(0.5); await tap(JOY_BUTTON_START); await wait(0.1); ok(not get_tree().paused, "Start again resumes")
	GameState.kills = 60; await tap(JOY_BUTTON_START); await wait(0.6)
	ok(await walk(JOY_BUTTON_DPAD_DOWN, "Leave the run"), "walks to Leave the run"); await tap(JOY_BUTTON_A); await wait(0.1); ok(cur_text() == "Really? Press again" and m.world != null, "it asks twice")
	await tap(JOY_BUTTON_A); await wait(1.0); ok(m.menu is MainMenu and m.world == null and not get_tree().paused, "back on the title")
	await frames(5); ok(cur_text() == "Play solo", "with something picked (%s)" % cur_text())
	done("GAMEPAD FLOW")
