extends Control
## Contact sheet of the interface kit: glyphs, plates, buttons, type.
const NAMES := ["usd","scr","cor","hrt","heart","shield","bolt","house","horn","horn_off","zed","bean","bean_down","skull","horns","lock","clock","flag","star","crown","check","cross","plus","left","right","up","arrow","warn","tier1","tier2","tier3","tier4","tier5","cat1","cat2","cat3","cat4","cat5","cat6","cat7","cat8","sidearm","shotgun","smg","rifle","spray","heavy","energy","wrench","frag","decoy","flare","cryomine","orbital","vest","boots","magnet","gloves","gear","hammer","bag","play","portal"]
func _ready() -> void:
	get_viewport().msaa_2d = Viewport.MSAA_4X
	set_anchors_preset(PRESET_FULL_RECT); theme = UI.theme()
	var x := 60.0
	for c in [["Play solo", UI.RED, "play"], ["Buy", UI.GOLD, "bag"], ["Ready", UI.GREEN, "check"], ["Back", UI.CREAM, "left"], ["Quit", UI.PLUM_2, ""]]:
		var b := TinButton.make(c[0], c[1], Callable(), c[2]); UI.place(b, self, Rect2(x, 780, 280, 84)); x += 310
	var b2 := TinButton.make("Upgrade", UI.GOLD); b2.cost = {"usd": 1300, "scr": 20, "cor": 4}; b2.show_cost = true; UI.place(b2, self, Rect2(60, 900, 380, 110))
	var b3 := TinButton.make("Locked", UI.GOLD); b3.disabled = true; UI.place(b3, self, Rect2(470, 900, 240, 84))
	UI.place(TinSlider.new(), self, Rect2(740, 900, 460, 56)); UI.place(TinToggle.make(true, func(_a): pass), self, Rect2(740, 970, 150, 56)); UI.place(TinToggle.make(false, func(_a): pass), self, Rect2(910, 970, 150, 56))
	UI.place(TinPicker.make(["Low", "Medium", "High"], 1, func(_i): pass), self, Rect2(1230, 900, 420, 56))
	var le := LineEdit.new(); le.text = "192.168.1.20"; UI.place(le, self, Rect2(1230, 975, 420, 60))
func _draw() -> void:
	var ci := get_canvas_item(); draw_rect(Rect2(0, 0, 4000, 4000), Color("5a4450"))
	var i := 0
	for n in NAMES:
		var p := Vector2(80 + (i % 16) * 112, 70 + int(i / 16) * 118); i += 1
		Glyphs.draw(ci, n, p, 72, UI.GOLD if not n.begins_with("tier") else DB.tiers[int(n[4]) - 1].color, 4)
		UI.text(ci, p + Vector2(0, 52), n, 18, UI.CREAM, 1)
	UI.plate(ci, Rect2(60, 540, 520, 200), UI.RED, {"inset": UI.CREAM, "screws": true, "r": 26})
	UI.title(ci, Vector2(320, 630), "TOWN HALL", 70, UI.CREAM, 1)
	UI.plate(ci, Rect2(620, 540, 520, 200), UI.PLUM, {"inset": UI.PLUM_3, "r": 26})
	UI.title(ci, Vector2(880, 600), "412,880", 60, UI.GOLD, 1); UI.rich(ci, Vector2(880, 680), "[interact] Open the Armory", 28, UI.CREAM, 1)
	UI.plate(ci, Rect2(1180, 540, 520, 200), UI.CREAM, {"inset": UI.RED, "screws": true, "r": 26}); UI.cost(ci, Vector2(1440, 630), {"usd": 9500, "scr": 40, "cor": 28, "hrt": 5}, 34, UI.INK, 1)
	UI.bar(ci, Rect2(1700, 800, 180, 26), 0.6, UI.GREEN, 0.8)
