class_name DuoRec extends Node
## Films this window as it really runs: small JPEGs with the wall clock beside each, and the sound. Two games on one PC share that
## clock, so their films fit together afterwards. See film_duo.gd and tools/film_duo.py.
var dir := ""; var on := false; var every := 1.0 / 30.0
var _f: FileAccess; var _idx: FileAccess; var _next := 0.0; var _jobs := 0; var _lock := Mutex.new(); var _late := 0; var _n := 0; var _rec: AudioEffectRecord; var _t0 := 0.0; var _done := {}; var _write := 0
func begin(to: String) -> void:
	dir = to; DirAccess.make_dir_recursive_absolute(dir); _f = FileAccess.open(dir + "/v.mjpg", FileAccess.WRITE); _idx = FileAccess.open(dir + "/v.txt", FileAccess.WRITE)
	_rec = AudioEffectRecord.new(); AudioServer.add_bus_effect(0, _rec); _rec.set_recording_active(true); _t0 = Time.get_unix_time_from_system(); on = true
	RenderingServer.frame_post_draw.connect(_shot)
func _shot() -> void:
	if not on: return
	var now := Time.get_unix_time_from_system()
	if now < _next: return
	_next = maxf(_next + every, now)
	if _jobs > 12: _late += 1; return
	var im := get_viewport().get_texture().get_image(); var k := _n; _n += 1; _jobs += 1
	WorkerThreadPool.add_task(func() -> void:
		if im.get_format() != Image.FORMAT_RGB8: im.convert(Image.FORMAT_RGB8)
		var b := im.save_jpg_to_buffer(0.88); _lock.lock(); _done[k] = [now, b]
		while _done.has(_write): var q: Array = _done[_write]; _idx.store_line("%.4f %d" % [q[0], (q[1] as PackedByteArray).size()]); _f.store_buffer(q[1]); _done.erase(_write); _write += 1
		_jobs -= 1; _lock.unlock())
func end() -> void:
	on = false
	while _jobs > 0: await get_tree().process_frame
	_rec.set_recording_active(false); var w := _rec.get_recording()
	if w: w.save_to_wav(dir + "/a.wav")
	_idx.store_line("audio %.4f" % _t0); _idx.close(); _f.close(); print("FILMED %d pictures, %d left out" % [_n, _late])
