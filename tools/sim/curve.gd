extends Node
## Balance tables from the live constants: bash tools/gd.sh sim --headless res://tools/sim/curve.tscn
## Plays an 80 minute run on paper: a sensible player raises the dial, relaxes to build, pays for
## levels and channels, and kills a share of what comes. No physics, one second per step.
##
## Keyframes: minute, volume, siren level, mix, share of time spent in Relax Mode.
const PLAN := [
	[0.0, 10, 1, [100, 0, 0, 0, 0], 0.10], [3.0, 40, 1, [100, 0, 0, 0, 0], 0.15], [7.0, 70, 1, [90, 10, 0, 0, 0], 0.15], [11.0, 100, 1, [90, 10, 0, 0, 0], 0.12],
	[15.0, 120, 2, [70, 30, 0, 0, 0], 0.10], [22.0, 160, 2, [60, 30, 10, 0, 0], 0.10], [28.0, 240, 3, [40, 40, 20, 0, 0], 0.10],
	[35.0, 250, 4, [30, 30, 30, 10, 0], 0.08], [42.0, 300, 4, [20, 30, 30, 20, 0], 0.08], [49.0, 350, 4, [20, 30, 30, 20, 0], 0.06],
	[55.0, 450, 5, [20, 30, 20, 20, 10], 0.05], [62.0, 500, 5, [20, 30, 20, 20, 10], 0.05], [68.0, 600, 6, [20, 30, 20, 20, 10], 0.05], [74.0, 700, 6, [20, 30, 20, 20, 10], 0.04]]
## Share of what the tower calls that dies in time.
const CLEAR := 0.93
const PACE := {"cautious": 0.70, "documented": 1.0, "aggressive": 1.25}

func _ready() -> void:
	print("\nvolume   kills/s  live cap  pack   $/kill (T1 only -> plan mix)")
	for v: int in [10, 30, 50, 80, 100, 120, 160, 200, 240, 250, 300, 350, 450, 500, 600, 700, 750, 900]:
		var k := _key_for(v); var mix := PackedInt32Array(k[3]); var kps := WaveDirector.kills_per_second(v, k[2], mix)
		print("%5d  %8.1f  %8d  %5.1f   $%.0f -> $%.0f" % [v, kps, WaveDirector.live_cap(v), WaveDirector.mean_pack(v, kps), DB.tiers[0].usd, _usd(mix)])
	print("\nSame volume (300), different mixes: more money, fewer bodies, more health to chew")
	for m: Array in [[100, 0, 0, 0, 0], [0, 100, 0, 0, 0], [0, 0, 100, 0, 0], [0, 0, 0, 100, 0], [0, 0, 0, 0, 100], [20, 30, 30, 20, 0]]:
		var mix := PackedInt32Array(m); var kps := WaveDirector.kills_per_second(300, 4, mix)
		print("  %-22s %6.1f kills/s  $%7.0f/s  %7.0f HP/s" % [str(m), kps, kps * _usd(mix), kps * _hp(mix)])
	for p: String in PACE: _run(p, PACE[p])
	get_tree().quit()

func _key_for(v: int) -> Array:
	var best: Array = PLAN[0]
	for k: Array in PLAN:
		if k[1] <= v: best = k
	return best
static func _usd(mix: PackedInt32Array) -> float:
	var s := 0.0
	for t in 5: s += DB.tiers[t].usd * mix[t] * 0.01
	return s
static func _hp(mix: PackedInt32Array) -> float:
	var s := 0.0
	for t in 5: s += DB.tiers[t].hp / (1.0 - DB.tiers[t].armor) * mix[t] * 0.01
	return s

## Faster players reach each keyframe earlier; everybody stays at the last one until a million.
func _run(title: String, pace: float) -> void:
	var kills := 0.0; var usd := 0.0; var t := 0.0; var marks := [15, 35, 55, 80]; var phase0 := 0.0; var at := 0.0; var peak := 0.0; var od := 0.0
	print("\n%s pace (x%.2f)" % [title, pace])
	while kills < GameState.GOAL and t < 60 * 240:
		var m := t / 60.0 * pace; var a: Array = PLAN[0]; var b: Array = PLAN[-1]
		for i in PLAN.size():
			if PLAN[i][0] <= m: a = PLAN[i]; b = PLAN[mini(i + 1, PLAN.size() - 1)]
		var u := clampf((m - a[0]) / maxf(0.01, b[0] - a[0]), 0.0, 1.0)
		var v := lerpf(a[1], minf(b[1], DB.siren.levels[a[2] - 1].cap), u); var mix := PackedInt32Array(a[3])
		# One Overdrive per cooldown from the siren level 5 on, when the base can take it.
		od = fmod(t, 180.0)
		if a[2] >= 5 and od < 45.0: v += 50.0
		var r: float = WaveDirector.kills_per_second(v, a[2], mix) * CLEAR * (1.0 - a[4])
		kills += r; usd += r * _usd(mix); t += 1.0; peak = maxf(peak, r)
		if marks.size() and t / 60.0 * pace >= marks[0] or kills >= GameState.GOAL:
			print("  %5.1f min  %9d kills  %6.1f/s this phase  $%s earned" % [t / 60.0, int(kills), (kills - phase0) / maxf(1.0, t - at), Economy.short(usd)])
			phase0 = kills; at = t
			if marks.size(): marks.pop_front()
	print("  one million at %.0f min, average peak %.0f/s (surges reach about x1.5)" % [t / 60.0, peak])
