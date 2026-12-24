class_name ZombieTierData extends Resource
## One Siren tier. Filled from data/zombies.json by DB.
var id := ""; var name := ""; var channel := ""
var color := Color.WHITE
var hp := 20.0; var speed := 3.0; var damage := 10.0; var armor := 0.0
var usd := 8.0
## Chance that a kill is a lucky one, worth `lucky_pays` times the gold. It rises with the tier.
var lucky := 0.0
var scale := 1.0; var height := 1.7; var radius := 0.5; var head_y := 1.1
var unlock := {}
var raw := {}
func p(key: String, fallback = 0.0): return raw.get(key, fallback)
static func from_dict(d: Dictionary) -> ZombieTierData:
	var z := ZombieTierData.new(); z.raw = d
	for k in d:
		if k == "color": z.color = Color(d[k])
		elif k in z: z.set(k, d[k])
	return z
