extends PanelContainer
## „Erfolge & Statistik“ aus den Optionen des Hauptmenüs: zwei Seiten, Links/Rechts wechselt. Erfolge: Liste mit
## Symbol, Name und Beschreibung (gesperrte grau), Hoch/Runter und Mausrad blättern. Statistik: je Volk Partien,
## Siege und schnellster Sieg. A oder B schließt. Tafel und Reiter haben feste Größe.

signal closed
## Passende Tastenhinweise für die Fußzeile des Menüs (je Seite): [[Befehl, Text], ...].
signal hints_changed(pairs: Array)

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const Achievements = preload("res://scripts/platform/achievements.gd")
const SteamLayer = preload("res://scripts/platform/steam.gd")
const PlayerStats = preload("res://scripts/core/player_stats.gd")
const Game = preload("res://scripts/core/game.gd")

const PAGES: Array[String] = ["Erfolge", "Statistik"]
const BODY := Vector2(1020, 461)
const CELL := Vector2(500, 66)
const STEP := 72
const COL_W := 170.0
## Statistik: Deckkraft der Zeile eines Volks, mit dem noch keine Partie gespielt ist.
const UNPLAYED_ALPHA := 0.45

var page := 0
var _tabs: Array = []
var _pages: Array = []
var _scroll: ScrollContainer
var _body: Control
var _cells: Array[Control] = []
var _cols: Array[Control] = []


func _init() -> void:
	UITheme.menu_panel(self)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UITheme.GAP_L)
	add_child(box)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 16)
	box.add_child(tabs)
	for t in PAGES:
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(260, 46)
		var l := UITheme.label(t, "bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
		pc.add_child(l)
		tabs.add_child(pc)
		_tabs.append(pc)
	var body := Control.new()
	body.custom_minimum_size = BODY
	box.add_child(body)
	_body = body
	_pages = [_achievements_page(), _stats_page()]
	for p in _pages:
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.add_child(p)
	_show(0)


func _ready() -> void:
	InputRouter.wheel.connect(_on_wheel)


func _exit_tree() -> void:
	if InputRouter.wheel.is_connected(_on_wheel):
		InputRouter.wheel.disconnect(_on_wheel)


func _show(i: int) -> void:
	page = i
	for k in PAGES.size():
		_pages[k].visible = k == i
		_tabs[k].add_theme_stylebox_override("panel", UITheme.button_box("focus" if k == i else "normal", UITheme.R_M))
		_tabs[k].get_child(0).add_theme_color_override("font_color", UITheme.row_text_color(k == i))
	hints_changed.emit(key_hints())


## Tastenhinweise zur Seite: Blättern nur bei den Erfolgen (die Statistik passt ganz auf die Tafel).
func key_hints() -> Array:
	var out: Array = [[&"leftright", "Seite wechseln"]]
	if page == 0:
		out.append([&"updown", "Blättern"])
	out.append([&"back", "Zurück"])
	return out


func _achievements_page() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var done: int = Achievements.ids().filter(func(id): return SteamLayer.is_unlocked(id)).size()
	var head := UITheme.label("%d / %d" % [done, Achievements.LIST.size()], "body", UITheme.PARCHMENT_DIM)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_scroll)
	var grid := GridContainer.new()
	grid.name = "Liste"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", STEP - int(CELL.y))
	_scroll.add_child(grid)
	for a in Achievements.LIST:
		grid.add_child(_cell(a, SteamLayer.is_unlocked(a[0])))
	return v


func _cell(a: Array, unlocked: bool) -> Control:
	var pc := PanelContainer.new()
	pc.name = a[0]
	pc.custom_minimum_size = CELL
	_cells.append(pc)
	pc.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.BRASS if unlocked else UITheme.BRASS_DARK, UITheme.R_M))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UITheme.GAP_L)
	pc.add_child(h)
	var t := TextureRect.new()
	t.texture = Achievements.icon(a[0], not unlocked)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(50, 50)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", -2)
	h.add_child(texts)
	var n := UITheme.label(a[1], "bold", UITheme.GOLD if unlocked else UITheme.PARCHMENT_DIM)
	texts.add_child(n)
	var d := UITheme.label("", "small", UITheme.PARCHMENT if unlocked else UITheme.PARCHMENT_DIM)
	texts.add_child(d)
	UITheme.fit_text(d, UITheme.FS_SMALL)
	UITheme.set_fit_text(d, a[2])
	return pc


func _stats_page() -> Control:
	var center := CenterContainer.new()
	var grid := GridContainer.new()
	grid.name = "Tabelle"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", UITheme.GAP_L)
	center.add_child(grid)
	grid.add_child(Control.new())
	for t in ["Partien", "Siege", "Siegquote", "Schnellster Sieg"]:
		_number(grid, t, "body", UITheme.PARCHMENT_DIM)
	var peoples: Dictionary = Game.load_config("res://data/balance.json").get("peoples", {})
	var sum := {"games": 0, "wins": 0, "fastest": 0}
	for id in peoples:
		var s: Dictionary = PlayerStats.of(id)
		sum.games += s.games
		sum.wins += s.wins
		if s.fastest > 0 and (sum.fastest == 0 or s.fastest < sum.fastest):
			sum.fastest = s.fastest
		_row(grid, Medallion.make(id, Color(str(peoples[id].color)), 52), str(peoples[id].name), s, UITheme.PARCHMENT)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(52, 36)
	_row(grid, gap, "Gesamt", sum, UITheme.GOLD)
	# Summenstrich über „Gesamt“, über die ganze Tabelle.
	grid.draw.connect(func():
		var y: float = gap.get_parent().position.y - UITheme.GAP_S
		grid.draw_line(Vector2(0, y), Vector2(grid.size.x, y), UITheme.BRASS_DARK, 2.0))
	return center


## Was es noch nicht gibt (Siegquote ohne Partie, schnellster Sieg ohne Sieg), bleibt leer.
func _row(grid: GridContainer, picture: Control, title: String, s: Dictionary, color: Color) -> void:
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 12)
	who.add_child(picture)
	var n := UITheme.label(title, "bold", color)
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.custom_minimum_size.x = 170
	who.add_child(n)
	if s.games == 0:
		who.modulate.a = UNPLAYED_ALPHA
		color.a *= UNPLAYED_ALPHA
	grid.add_child(who)
	_number(grid, str(s.games), "body", color)
	_number(grid, str(s.wins) if s.games > 0 else "", "body", color)
	_number(grid, ("%d %%" % roundi(100.0 * s.wins / s.games)) if s.games > 0 else "", "body", color)
	_number(grid, "" if s.fastest == 0 else ("1 Runde" if s.fastest == 1 else "%d Runden" % s.fastest), "body", color)


func _number(grid: GridContainer, text: String, kind: String, color: Color) -> void:
	var l := UITheme.label(text, kind, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = COL_W
	_cols.append(l)
	grid.add_child(l)


## Platz für die Tafel (vom Hauptmenü): Bei kleiner Fläche (1024×576, z. B. UI-Größe 125 %) werden Seite,
## Erfolgs-Kacheln und Statistik-Spalten schmaler bzw. niedriger, statt aus dem Bild zu ragen. Einmal beim Öffnen.
func fit_room(room: Vector2) -> void:
	var frame := get_theme_stylebox(&"panel").get_minimum_size()
	var tabs_h: float = _tabs[0].get_combined_minimum_size().y + UITheme.GAP_L
	var w := clampf(room.x - frame.x, 600.0, BODY.x)
	var h := clampf(room.y - frame.y - tabs_h, 240.0, BODY.y)
	_body.custom_minimum_size = Vector2(w, h)
	# Zwei Spalten wie bisher, Rest (Bildlaufleiste) bleibt gleich.
	var cell_w := floorf((w - (BODY.x - 2.0 * CELL.x)) / 2.0)
	for c in _cells:
		c.custom_minimum_size.x = cell_w
	# Statistik: Volksspalte bleibt, die vier Zahlenspalten teilen sich den Rest.
	var col := clampf(floorf((w - 234.0 - 4.0 * 12.0 - 12.0) / 4.0), 120.0, COL_W)
	for l in _cols:
		l.custom_minimum_size.x = col


func handle(cmd: StringName) -> void:
	match cmd:
		&"left", &"right":
			_show(1 - page)
		&"up", &"down":
			if page == 0:
				_scroll.scroll_vertical += STEP if cmd == &"down" else -STEP
		&"accept", &"back", &"start":
			closed.emit()


## Maus: Klick auf den anderen Reiter wechselt; Schließen per Rechtsklick (Zurück).
func hover(pos: Vector2) -> StringName:
	return &"right" if Pointer.over(_tabs[1 - page], pos) else &""


func _on_wheel(step: int, _pos: Vector2) -> void:
	handle(&"up" if step > 0 else &"down")
