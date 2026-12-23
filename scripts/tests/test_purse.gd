extends PlayKit
## The coins keep one size while they tick, whatever digits come by.

func play() -> void:
	await fresh(); await secs(1.0); var v: HudVitals = Game.hud.vitals; var bad := 0; var worst := 0; var tips := 0
	Game.hud.guide.off = true; p.set_build_mode(true); await secs(1.5)
	for rest: Array in [[90, 9, 1], [480, 120, 30], [990, 480, 118], [4_800, 1_300, 240]]:
		for q in 3: Economy.bank[Economy.KEYS[q + 1]] = rest[q]
		for band: Vector2i in [Vector2i(8_000, 12_000), Vector2i(80_000, 120_000), Vector2i(900_000, 1_100_000)]:
			# Where does the size tip over? Look at each amount by itself, then let the coins wander around it.
			var tip := -1; var was := -1; var by := (band.y - band.x) / 60
			for a in range(band.x, band.y, by):
				Economy.bank.usd = a; for k: String in Economy.KEYS: v._shown[k] = float(Economy.bank[k])
				await secs(0.05); var now: int = v.purse().small
				if was >= 0 and now != was and tip < 0: tip = a
				was = now
			if tip < 0: tip = band.x + (band.y - band.x) / 2
			else: tips += 1
			Economy.bank.usd = tip; await secs(1.0); was = v.purse().small; var n := 0; var x: Dictionary = v.purse().x.duplicate(); var jumps := 0
			for k in 300:
				# Paid and spent, paid and spent.
				Economy.bank.usd = tip + (by if (k / 10) % 2 == 0 else -by) + k % 7; await steps(1); var f := v.purse()
				if f.small != was: n += 1; was = f.small
				if absf(f.x.hrt - x.hrt) > 1.0: jumps += 1
				x = f.x.duplicate()
			if n > 2 or jumps > 4: bad += 1
			worst = maxi(worst, n); note("around %d with %s: size changed %d times, moved %d times in 5 s" % [tip, rest, n, jumps])
	p.set_build_mode(false)
	check(bad == 0, "the coins keep their size and place while they tick (%d of 12 flicker, worst %d changes in 5 s, %d tipping points)" % [bad, worst, tips])
