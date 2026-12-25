extends Node
## What the sound alone costs: the siren with satellites, the full band and a battle of voices, for ten seconds each.
##   tools/gd.sh <box> --headless res://scripts/tests/bench_audio.tscn -- --test       CPU seconds are read from outside, see tools/sound/cost.sh
class FakeSiren extends SirenController:
	func _ready() -> void: position = Vector3(11, 0, -8)
	func _process(_dt: float) -> void: pass
	func _physics_process(_dt: float) -> void: pass
	func effective() -> float: return volume
func _ready() -> void:
	Engine.max_fps = 60; var cam := Camera3D.new(); add_child(cam); cam.make_current(); await get_tree().create_timer(3.0).timeout
	print("COST quiet"); await get_tree().create_timer(8.0).timeout
	var s := FakeSiren.new(); s.volume = 300; s.relaxed = false; s.mix = PackedInt32Array([20, 20, 20, 20, 20]); add_child(s); GameState.set_phase(GameState.Phase.PLAYING); Audio.dawn = true
	for k in 3: var n := Node3D.new(); n.position = Vector3(k * 20, 0, 0); add_child(n); Audio.siren_satellite(n)
	await get_tree().create_timer(4.0).timeout; print("COST songs horn %s sats %d" % [Audio._horn.playing, Audio._sat_players.size()]); await get_tree().create_timer(8.0).timeout
	print("COST end"); get_tree().quit()
