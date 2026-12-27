class_name RunScore
## The high score (owner's rule, December 2026): fighting by hand with few towers ranks at the top. A village that wins by itself
## still wins, but far down the list. Kills are points, a kill by a player ten times one by the village, and three things multiply them.
const HAND := 10.0
const VILLAGE := 1.0
## A kill of each kind. Bigger ones are several kills (HordeManager.KILLS), so this grows slower than what a whole one is worth.
const TIER: Array[float] = [1.0, 1.25, 1.5, 1.75, 2.0]
const GRADE: Array[float] = [1.0, 2.0, 4.0]
## Points for a whole goal of Shamblers shot by hand would be ten a kill: shown a tenth of that, or nobody could read them.
const SHOWN := 0.1
## Guns and barracks that stood at once: x2 with none, half of that for every 30.
const GUNS_HALF := 30.0
const GUNS := Vector2(0.2, 2.0)
## All bosses beaten by the village alone x1, all by players x2.
const BOSS := 1.0
const SPEED := Vector2(0.5, 1.5)

static func guns_now() -> int:
	return Game.build.of_kind("turret").size() + Game.build.of_kind("barracks").size() + Game.build.of_kind("orbital").size() if Game.build else 0
## The time that counts as x1: 50 minutes for a million, 24 for 50,000.
static func par(goal: int) -> float: return 3000.0 * pow(goal / 1e6, 0.25)
## {total, hand (share of the kills), guns, boss, speed (the three factors)}. {} for runs from before there was a score.
static func of(run: Dictionary) -> Dictionary:
	var k: Array = run.get("kinds", [])
	if k.size() < 10 or not run.has_all(["guns", "boss", "goal"]) or float(run.time) <= 0.0: return {}
	var points := 0.0; var hand := 0.0; var all := 0.0
	for i in k.size() / 2:
		var worth := TIER[i % 5] * GRADE[mini(i / 5, 2)]; var a := float(k[i * 2]); var h := float(k[i * 2 + 1])
		points += worth * (a * VILLAGE + h * HAND); hand += h; all += a + h
	var out := {"hand": hand / maxf(1.0, all), "guns": clampf(2.0 * pow(0.5, float(run.guns) / GUNS_HALF), GUNS.x, GUNS.y),
		"boss": 1.0 + BOSS * clampf(float(run.boss), 0.0, 1.0), "speed": clampf(par(int(run.goal)) / float(run.time), SPEED.x, SPEED.y)}
	out.total = roundi(points * SHOWN * out.guns * out.boss * out.speed)
	return out
static func total(run: Dictionary) -> int: return int(run.get("score", -1))
## What made it, in words: "62% by hand", "12 towers x1.5", ...
static func parts(run: Dictionary) -> PackedStringArray:
	var s := of(run)
	if s.is_empty(): return []
	return ["%d%% by hand" % roundi(s.hand * 100.0), "%d towers x%.1f" % [int(run.guns), s.guns], "Bosses x%.1f" % s.boss, "Speed x%.1f" % s.speed]
