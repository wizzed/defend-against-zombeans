extends PlayKit
## The Siren as the player hears it: beside it, across the map, then the wind-down.
##   tools/gd.sh <box> res://scripts/tests/view_siren.tscn --resolution 1280x720 --fixed-fps 30 --write-movie C:/.../siren.ogv -- --test --map=canyon
func play() -> void:
	await fresh(); rich(); s.level = 3; s.unlocked = 3; Game.director.process_mode = PROCESS_MODE_DISABLED; p.max_hp = 1e6; p.hp = 1e6; s.ev_volume(0); await secs(6.5)
	Settings.values["music"] = 0.0; Settings.changed.emit("music")
	p.teleport(ground(0, 14)); p.bot_look(0.0, 0.12); await secs(0.5); print("MARK on ", Engine.get_process_frames()); s.ev_volume(100); await secs(15.0)
	print("MARK far ", Engine.get_process_frames()); p.teleport(ground(0, -75)); p.bot_look(PI, 0.05); await secs(9.0)
	print("MARK near ", Engine.get_process_frames()); p.teleport(ground(0, 14)); p.bot_look(0.0, 0.12); s.ev_mix(PackedInt32Array([25, 25, 25, 25, 0])); s.ev_volume(300); await secs(9.0)
	print("MARK off ", Engine.get_process_frames()); s.ev_volume(0); await secs(6.0); get_tree().quit()
