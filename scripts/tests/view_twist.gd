extends PlayKit
## The air of each kind of seed, calm and loud.
##   tools/gd.sh <box> res://scripts/tests/view_twist.tscn --resolution 960x540 -- --test --twist [--map=ring] --out=C:/.../twist
func play() -> void:
	for l: String in SeedTwist.LOOKS:
		var n := 1
		while SeedTwist.of(n).look != l: n += 1
		RunFlow.start(n, 1_000_000, StringName(Game.arg("map", "canyon"))); await steps(4); grab(); Game.hud.guide.skip(); p.teleport(ground(0, 14)); p.bot_look(0.0, -0.06)
		for v: int in [0, 60, 350]:
			s.ev_volume(v); s.volume = v; if v > 0: wake()
			for k in 40: h.spawn(k % 4, randf_range(-14, 14), randf_range(-60, -34))
			await secs(1.2); Game.env.snap(); await secs(0.2); await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [Game.arg("out"), l if l != "" else "clear", v])
	print("RESULT OK")
