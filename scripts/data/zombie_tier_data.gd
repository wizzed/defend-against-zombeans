class_name ZombieTierData extends Resource
## One Siren tier. Filled from data/zombies.json by DB.
var id := ""; var name := ""; var channel := ""
var color := Color.WHITE
var hp := 20.0; var speed := 3.0; var damage := 10.0; var armor := 0.0
var usd := 8.0
## Chance per kill of one scrap, core and heart. Everybody can drop everything; it rises with the tier. Coins always fall.
var drops := {"scr": 0.0, "cor": 0.0, "hrt": 0.0}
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
