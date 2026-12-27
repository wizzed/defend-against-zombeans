class_name TreasuryScreen extends UiScreen
## The Treasury at the Town Hall: what the machines leave in the bank, who may spend, what goes up first, what it all cost,
## and how much the Siren Keeper dares. Nobody has to open it. In co-op everybody turns the same switches.
const LEFT := 330.0
const RIGHT := 1010.0
var _keep: TinPicker; var _order: TinPicker; var _stance: TinPicker; var _feed: TinToggle; var _who: Array[TinToggle] = []
var _watch: TinButton

## Worth a prompt: some machine spends money, or there is a dial to mind.
static func useful() -> bool:
	var b := Game.build
	return Game.auto != null and b != null and ["upgrader", "refinery", "keeper", "repair", "dawn"].any(func(k: String) -> bool: return not b.of_kind(k).is_empty())
static func open() -> void: if Game.hud and Game.auto: Game.hud._open(TreasuryScreen.new(), "treasury")

func _init() -> void: super(); shrink = air()
func _ready() -> void:
	close_action = "interact"; stage.draw.connect(_draw_card); var t := Game.auto.treasury
	_keep = _pick(Treasury.KEEP_NAMES, t.keep, "keep", Rect2(LEFT, 300, 560, 56))
	_order = _pick(Treasury.ORDERS, t.order, "order", Rect2(LEFT, 446, 560, 56))
	for i in Treasury.WHO.size():
		var w := TinToggle.make((t.on >> i) & 1 == 1, func(on: bool) -> void: _send("on", (Game.auto.treasury.on & ~(1 << i)) | (int(on) << i))); UI.place(w, stage, Rect2(1440, 282 + i * 62, 150, 56)); _who.append(w)
	_feed = TinToggle.make(t.feed, func(on: bool) -> void: _send("feed", int(on))); UI.place(_feed, stage, Rect2(1440, 630, 150, 56))
	_stance = _pick(SirenKeeper.STANCES, t.stance, "stance", Rect2(LEFT, 630, 560, 56))
	_watch = TinButton.make("Watch", UI.GREEN, func() -> void: close(); if Game.hud.idle: Game.hud.idle.watch.call_deferred(), "play", 30); UI.place(_watch, stage, Rect2(LEFT, 830, 250, 84))
	add_close(Vector2(1610, 150)); UI.slide(stage, Vector2(0, 140), 0.4); focus(_keep)

func _pick(list: Array, i: int, key: String, r: Rect2) -> TinPicker:
	var p := TinPicker.make(list, i, func(k: int) -> void: _send(key, k)); UI.place(p, stage, r); return p
func _send(key: String, v: int) -> void: Net.send_cmd(&"auto", &"cmd_treasury", [key, v])
func pad_default() -> Control: return _keep

func _process(dt: float) -> void:
	super(dt)
	if Game.auto == null: return
	# A friend may turn the same switches.
	var t := Game.auto.treasury
	for q: Array in [[_keep, t.keep], [_order, t.order], [_stance, t.stance]]: if q[0].index != q[1]: q[0].index = q[1]
	for i in 4: _flip(_who[i], (t.on >> i) & 1 == 1)
	_flip(_feed, t.feed); _feed.disabled = Game.dawn == null or not Game.dawn.lit; _feed.modulate.a = 0.4 if _feed.disabled else 1.0
	_watch.disabled = not Game.hud.background.steady()
	stage.queue_redraw()
static func _flip(b: TinToggle, on: bool) -> void: if b.button_pressed != on: b.set_pressed_no_signal(on); b.queue_redraw()

func _draw_card() -> void:
	if Game.auto == null: return
	var ci := stage.get_canvas_item(); var t := Game.auto.treasury; var now := Game.auto.work.now; var b := Game.build
	UI.plate(ci, Rect2(260, 160, 1400, 790), UI.PLUM, {"r": 46, "lip": 16.0, "ink": 8.0, "inset": UI.GOLD, "inset_gap": 14.0, "inset_w": 4.0, "wonk": 5.0, "seed": 44, "screws": true, "shine": false})
	UI.plate(ci, Rect2(640, 100, 640, 108), UI.GOLD, {"r": 30, "lip": 11.0, "ink": 8.0, "wonk": 4.0, "seed": 45}); UI.title(ci, Vector2(960, 148), "TREASURY", 66, UI.CREAM, 1)
	# Left: rules
	_head(ci, Vector2(LEFT + 6, 276), "The machines always leave"); _note(ci, Vector2(LEFT + 6, 376), _keep_text(t))
	_head(ci, Vector2(LEFT + 6, 436), "Upgrade order"); _note(ci, Vector2(LEFT + 6, 520), "The lowest level comes first, then this")
	_head(ci, Vector2(LEFT + 6, 606), "Siren Keeper"); var kept := SirenKeeper.line(now.get("keeper", [])) if Game.auto.on(&"siren") else "Build one to hold your dial"
	_note(ci, Vector2(LEFT + 6, 706), "%s%s" % [kept, _lid(now.get("keeper", []))], UI.GOLD)
	_note(ci, Vector2(LEFT + 6, 734), ["Turns the Siren down early", "Turns it down when the base cannot cope", "Lets half as many more in before it turns down"][t.stance])
	# Right: who spends
	_head(ci, Vector2(RIGHT, 276), "May spend"); UI.text(ci, Vector2(1420, 262), "last minute", 19, UI.MUTE, 2)
	var paid: Array = now.get("paid", [0, 0, 0, 0]); var sum := 0
	for i in 4:
		var y := 310.0 + i * 62; sum += int(paid[i]); UI.text(ci, Vector2(RIGHT, y), Treasury.NAMES[Treasury.WHO[i]], 27, UI.CREAM); UI.text(ci, Vector2(1420, y), "$" + Economy.short(paid[i]), 27, UI.GOLD if int(paid[i]) > 0 else UI.MUTE, 2, UI.black)
	UI.text(ci, Vector2(RIGHT, 560), "Came in $%s, spent $%s" % [Economy.short(now.get("coins", 0.0)), Economy.short(sum)], 22, UI.CREAM_2)
	_head(ci, Vector2(RIGHT, 640), "Feed the sun"); var d := Game.dawn
	if d and d.lit and is_instance_valid(d.b):
		var c := d.b.data.upgrade_cost(d.b.level); _note(ci, Vector2(RIGHT, 670), "More zombeans come, all weapons hit harder")
		_note(ci, Vector2(RIGHT, 700), "At its top" if c.is_empty() else "Level %d for $%s, bought when the bank holds $%s" % [d.b.level + 1, Economy.short(c.usd), Economy.short(int(c.usd) * Treasury.FEED)], UI.GOLD if t.feed else UI.MUTE)
	else: _note(ci, Vector2(RIGHT, 670), "Once the Dawn Engine is lit")
	var hall := b.town_hall if b else null
	if hall:
		var rate := float(hall.data.lv("interest", hall.level, 0.0)); var top := BuildPassives.interest_cap(hall)
		_head(ci, Vector2(RIGHT, 768), "Interest")
		_note(ci, Vector2(RIGHT, 798), "The Town Hall pays it from level 2 on" if rate <= 0.0 else "$%s every 10 s. A bank above $%s earns no more than that one" % [Economy.short(minf(Economy.bank.usd * rate, top)), Economy.short(top / rate)])
	UI.text(ci, Vector2(LEFT + 280, 868), "Leave it to the village and look on", 22, UI.CREAM_2 if not _watch.disabled else UI.MUTE)
	if _watch.disabled: UI.text(ci, Vector2(LEFT + 280, 894), "As soon as all six jobs run", 18, UI.MUTE)

static func _head(ci: RID, at: Vector2, t: String) -> void: UI.text(ci, at - Vector2(0, 14), t, 28, UI.CREAM, 0, UI.black)
static func _note(ci: RID, at: Vector2, t: String, col := UI.MUTE) -> void:
	var fs := 20
	while fs > 14 and UI.width(t, fs) > 580.0: fs -= 1
	UI.text(ci, at, t, fs, col)
static func _keep_text(t: Treasury) -> String:
	if t.keep < Treasury.SAVING: return "Nobody but you takes the bank below this" if t.keep > 0 else "They may spend all but small change"
	var c := Treasury.stage()
	return "Upgrades leave %s. Repairs go on" % Economy.cost_text(c) if not c.is_empty() else "While the Dawn Engine goes up. Not now, so all may spend"
static func _lid(st: Array) -> String: return ", %s more" % GameState.clock(st[4], false) if st.size() > 4 and st[0] == SirenKeeper.LOW and st[3] > 0 else ""
