extends Node
## The shared village bank. Only the host changes it; clients get ev_sync.
signal changed
signal earned(res: String, amount: int)
## One currency: gold. Prices stay dictionaries, so everything that adds, compares and draws them keeps working.
const KEYS: Array[String] = ["usd"]
## Runs saved when there were scrap, cores and hearts too: what those are worth now.
const OLD_WORTH := {"scr": 20, "cor": 120, "hrt": 2000}
static func fold(d: Dictionary) -> Dictionary:
	var sum := float(d.get("usd", 0))
	for k: String in OLD_WORTH: sum += float(d.get(k, 0)) * OLD_WORTH[k]
	return {"usd": int(sum)}
const START_USD := 220
## Every further player brings some, for a gun of their own.
const START_MATE := 160
var bank := {"usd": 0}
var total_earned := {"usd": 0}
var _frac := {"usd": 0.0}
var _dirty := false
var _t := 0.0

func reset() -> void:
	for k in KEYS: bank[k] = 0; total_earned[k] = 0; _frac[k] = 0.0
	bank.usd = START_USD + START_MATE * maxi(0, Net.player_count() - 1) + (Talents.PIGGY if Talents.has("piggy_bank") else 0)
	changed.emit()

func can_afford(cost: Dictionary) -> bool:
	for k in cost:
		if bank.get(k, 0) < cost[k]: return false
	return true

## Host only. Returns false and changes nothing when the bank is short.
func spend(cost: Dictionary) -> bool:
	if not can_afford(cost): return false
	for k in cost: bank[k] -= int(cost[k])
	_dirty = true; changed.emit()
	return true

## Host only. Fractions accumulate, so tiny trickles are safe.
func earn(res: String, amount: float) -> void:
	if not Net.is_host(): return
	_frac[res] += amount
	var whole := int(_frac[res])
	if whole <= 0: return
	_frac[res] -= whole
	bank[res] += whole; total_earned[res] += whole
	_dirty = true
	earned.emit(res, whole); changed.emit()

func earn_all(cost: Dictionary, mult := 1.0) -> void:
	earn("usd", float(fold(cost).usd) * mult)

func _process(dt: float) -> void:
	_t += dt
	if _dirty and _t > 0.2 and Net.is_online() and Net.is_host():
		_t = 0.0; _dirty = false
		Net.broadcast_others(&"economy", &"ev_sync", [bank, total_earned])

## Saves: the pennies. Bank and totals are in the snapshot.
func save_state() -> Dictionary: return _frac
func save_apply(s: Dictionary) -> void: _frac = {"usd": float(s.get("usd", 0.0))}

func ev_sync(b: Dictionary, total: Dictionary) -> void:
	# What a late joiner's snapshot brings was earned before they came.
	for k in KEYS:
		var gain := int(total[k]) - int(total_earned[k])
		if gain > 0 and Net.synced: earned.emit(k, gain)
	bank = fold(b); total_earned = fold(total)
	changed.emit()

static func short(n: float) -> String:
	if n >= 1e9: return "%.2fB" % (n / 1e9)
	if n >= 999_950.0: return "%.2fM" % (n / 1e6)  # Never "1000.0K".
	if n >= 1e4: return "%.1fK" % (n / 1e3)
	return str(int(n))

static func cost_text(cost: Dictionary) -> String:
	if cost.is_empty(): return "Free"
	var parts := PackedStringArray()
	for k in KEYS:
		if cost.get(k, 0) > 0: parts.append("$%s" % short(cost[k]))
	return " + ".join(parts)
