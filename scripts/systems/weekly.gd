class_name Weekly
## The challenge of the week: one world, one map and one bean for everybody, its rules told openly, a new one every Monday (UTC).
## All of it follows from the seed, so it needs no server, and saves and friends know it by the seed alone.
const FIRST := 900_000_000
const GOAL := 50_000
const WEEK := 604_800
static func week() -> int: return int((Time.get_unix_time_from_system() - 345_600.0) / WEEK)
static func seed_of(w := week()) -> int: return FIRST + w
## The week a seed belongs to, -1 for any other seed.
static func week_of(run_seed: int) -> int: return run_seed - FIRST if run_seed >= FIRST and run_seed < FIRST + 100_000 else -1
static func bean(run_seed: int) -> String:
	if week_of(run_seed) < 0: return ""
	Beans.load_data(); return String(Beans.all[1 + posmod(week_of(run_seed), Beans.all.size() - 1)].id)
static func map(w := week()) -> StringName: return &"canyon" if (w / 2) % 2 == 0 else &"ring"
static func days_left() -> int: return ceili((WEEK - fposmod(Time.get_unix_time_from_system() - 345_600.0, WEEK)) / 86_400.0)
static func on() -> bool: return week_of(GameState.run_seed) >= 0
static func start() -> void: RunFlow.start(seed_of(), GOAL, map(), &"small")
## The best score of this machine in a week, -1 when nobody finished it.
static func best(w := week()) -> int: return int(Records.weeks().get(str(w), -1))
