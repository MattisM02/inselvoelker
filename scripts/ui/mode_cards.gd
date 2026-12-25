extends PanelContainer
## Modus-Auswahl hinter „Neues Spiel“ (Mattis 25.12.2026): drei Karten nebeneinander – Klassisch, Archipel,
## Aufbau (Vorschau) –, jede mit gezeichnetem Motiv und Namen. Die zuletzt gespielte ist vorgewählt.
## Bedienung nur über handle(cmd) wie alle Menütafeln: Links/Rechts wählt, A nimmt, B schließt; Maus und Finger
## über hover(pos). Feste Karten (docs/stil.md): gewählt ändert nur Rahmen, Schein und Helligkeit des Motivs.

signal chosen(id: String)
signal closed

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const PressFlash = preload("res://scripts/ui/press_flash.gd")

## Karten in fester Reihenfolge; die Namen stehen schon in der Tafel „Neues Spiel“ (übersetzt).
const CARDS: Array = [
	{"id": "classic", "text": "Klassisch"},
	{"id": "archipel", "text": "Archipel"},
	{"id": "aufbau", "text": "Aufbau (Vorschau)"},
]
const CARD_W := 256.0
const MOTIF_H := 200.0
const NAME_H := 44.0
## Ungewählte Motive treten leicht zurück (nur Helligkeit, nichts bewegt sich).
const REST_TINT := Color(0.78, 0.76, 0.74)

var _index := 0
var _row: HBoxContainer
var _cards: Array = []
var _motifs: Array = []
var _names: Array = []


func _init() -> void:
	UITheme.menu_panel(self)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UITheme.GAP_XL)
	add_child(box)
	var title := UITheme.title_label("Neues Spiel", UITheme.FS_HEADING)
	title.draw.connect(UITheme.draw_head_divider.bind(title))
	box.add_child(title)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", UITheme.GAP_XL)
	box.add_child(_row)
	for i in CARDS.size():
		var card := PanelContainer.new()
		card.name = str(CARDS[i].id)
		card.custom_minimum_size = Vector2(CARD_W, 0)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", UITheme.GAP_S)
		card.add_child(v)
		var motif := Control.new()
		motif.name = "Motiv"  # i18n: aus
		motif.custom_minimum_size = Vector2(0, MOTIF_H)
		motif.clip_contents = true
		motif.mouse_filter = Control.MOUSE_FILTER_IGNORE
		motif.draw.connect(_draw_motif.bind(motif, str(CARDS[i].id)))
		v.add_child(motif)
		var l := Label.new()
		l.name = "Name"  # i18n: aus
		l.text = str(CARDS[i].text)
		l.add_theme_font_override("font", UITheme.font_title())
		l.uppercase = true
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(0, NAME_H)
		l.clip_text = true
		v.add_child(l)
		UITheme.fit_text(l, UITheme.fs(UITheme.FS_SUBHEAD), UITheme.MIN_FONT)
		_row.add_child(card)
		_cards.append(card)
		_motifs.append(motif)
		_names.append(l)
	_apply()


## Karte mit dieser id vorwählen (unbekannte id: erste Karte).
func select(id: String) -> void:
	for i in CARDS.size():
		if str(CARDS[i].id) == id:
			_index = i
	_apply()


func current() -> String:
	return str(CARDS[_index].id)


func handle(cmd: StringName) -> void:
	match cmd:
		&"left", &"up":
			_index = wrapi(_index - 1, 0, CARDS.size())
			_apply()
		&"right", &"down":
			_index = wrapi(_index + 1, 0, CARDS.size())
			_apply()
		&"accept", &"start":
			PressFlash.flash(_cards[_index])
			chosen.emit(current())
		&"back":
			closed.emit()


## Maus und Finger: markiert die Karte unter dem Zeiger; ein Klick (Tippen) nimmt sie.
func hover(pos: Vector2) -> StringName:
	for i in _cards.size():
		if Pointer.over(_cards[i], pos):
			if i != _index:
				_index = i
				_apply()
			return &"accept"
	return &""


func _apply() -> void:
	for i in _cards.size():
		var on: bool = i == _index
		var card: PanelContainer = _cards[i]
		var sb: StyleBox = UITheme.button_box("focus" if on else "normal", UITheme.R_M).duplicate()
		sb.content_margin_left = UITheme.GAP_L
		sb.content_margin_right = UITheme.GAP_L
		sb.content_margin_top = UITheme.GAP_L
		sb.content_margin_bottom = UITheme.GAP_S
		card.add_theme_stylebox_override("panel", sb)
		(_motifs[i] as Control).modulate = Color.WHITE if on else REST_TINT
		var l := _names[i] as Label
		l.add_theme_color_override("font_color", UITheme.FOCUS_TEXT if on else UITheme.PARCHMENT)


# --- Motive: flache, gedeckte Flächen mit feiner Goldlinie, wie auf eine Karte gestochen ---

## Gedeckter Farbton: Palettenfarbe ein Stück zum Nachtpapier gezogen.
static func _tone(c: Color, k := 0.22) -> Color:
	return c.lerp(UITheme.NIGHT, k)


static func _shape(m: Control, pts: PackedVector2Array, fill: Color, line := Color(0, 0, 0, 0), width := 1.3) -> void:
	m.draw_colored_polygon(pts, fill)
	if line.a > 0.0:
		var closed_pts := pts.duplicate()
		closed_pts.append(pts[0])
		m.draw_polyline(closed_pts, line, width, true)


static func _hex(c: Vector2, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 6:
		var a := deg_to_rad(60.0 * i - 30.0)
		p.append(c + Vector2(cos(a), sin(a) * 0.86) * r)
	return p


## Haus von vorn: Wand, Giebeldach in der Dachfarbe. base = Mitte der Unterkante, w = Breite.
static func _house(m: Control, base: Vector2, w: float, roof: Color, line: Color) -> void:
	var h := w * 0.62
	_shape(m, PackedVector2Array([base + Vector2(-w * 0.5, 0), base + Vector2(w * 0.5, 0), base + Vector2(w * 0.5, -h),
		base + Vector2(-w * 0.5, -h)]), _tone(UITheme.PAPER, 0.12), line)
	_shape(m, PackedVector2Array([base + Vector2(-w * 0.62, -h), base + Vector2(w * 0.62, -h), base + Vector2(0, -h - w * 0.56)]), roof, line)
	m.draw_rect(Rect2(base + Vector2(-w * 0.11, -h * 0.55), Vector2(w * 0.22, h * 0.55)), _tone(UITheme.SEPIA, 0.0))


static func _fir(m: Control, base: Vector2, h: float, tint: Color, line: Color) -> void:
	m.draw_rect(Rect2(base + Vector2(-h * 0.04, -h * 0.16), Vector2(h * 0.08, h * 0.16)), UITheme.SEPIA)
	for k in 3:
		var y := -h * (0.14 + 0.26 * k)
		var w := h * (0.34 - 0.07 * k)
		_shape(m, PackedVector2Array([base + Vector2(-w, y), base + Vector2(w, y), base + Vector2(0, y - h * 0.42)]), tint, line, 1.0)


func _draw_motif(m: Control, id: String) -> void:
	var s := m.size
	if s.x <= 0.0 or s.y <= 0.0:
		return
	var gold := UITheme.OLD_GOLD
	var soft := Color(UITheme.GOLD_SHADE, 0.9)
	var sea := _tone(UITheme.GREY_BLUE, 0.3)
	# Grund: Seekarte bzw. Abendhimmel in einem Feld mit feiner Linie.
	m.draw_rect(Rect2(Vector2.ZERO, s), UITheme.HOLLOW)
	match id:
		"classic":
			m.draw_rect(Rect2(Vector2.ZERO, s), sea)
			_waves(m, s, soft)
			var r := s.y * 0.185
			var c := s * Vector2(0.5, 0.5)
			var dx := r * 1.74
			var dy := r * 1.3
			var cells := [[Vector2(-0.5, -1), UITheme.MOSS], [Vector2(0.5, -1), UITheme.LEAF_GOLD],
				[Vector2(-1, 0), UITheme.LACQUER_LINE], [Vector2(0, 0), UITheme.PAPER], [Vector2(1, 0), UITheme.GREEN],
				[Vector2(-0.5, 1), UITheme.ASH_TEXT], [Vector2(0.5, 1), UITheme.MOSS]]
			# Strand als heller Saum unter den Feldern.
			for cell in cells:
				m.draw_colored_polygon(_hex(c + Vector2(cell[0].x * dx, cell[0].y * dy), r * 1.16), _tone(UITheme.PARCH_EDGE, 0.2))
			for cell in cells:
				_shape(m, _hex(c + Vector2(cell[0].x * dx, cell[0].y * dy), r * 0.97), _tone(cell[1], 0.3), UITheme.TUSCHE, 1.0)
			# Zahlenchip in der Mitte, Siedlung und Stadt auf zwei Ecken.
			m.draw_circle(c, r * 0.36, UITheme.PARCH)
			m.draw_arc(c, r * 0.36, 0.0, TAU, 28, UITheme.SEPIA, 1.2, true)
			for k in 3:
				m.draw_circle(c + Vector2((k - 1) * r * 0.15, r * 0.02), r * 0.045, UITheme.LACQUER)
			_house(m, c + Vector2(-dx * 0.5, -dy * 0.36), r * 0.5, UITheme.LACQUER, UITheme.TUSCHE)
			_house(m, c + Vector2(dx * 0.5, dy * 0.72), r * 0.5, _tone(UITheme.GREY_BLUE, 0.0), UITheme.TUSCHE)
		"archipel":
			m.draw_rect(Rect2(Vector2.ZERO, s), sea)
			_waves(m, s, soft)
			var isles := [[Vector2(0.24, 0.66), 0.2], [Vector2(0.56, 0.28), 0.15], [Vector2(0.82, 0.62), 0.13]]
			# Seewege als Punktlinie zwischen den Inseln.
			for k in isles.size() - 1:
				var a: Vector2 = isles[k][0] * s
				var b: Vector2 = isles[k + 1][0] * s
				for t in 9:
					m.draw_circle(a.lerp(b, (t + 0.5) / 9.0), 1.6, Color(UITheme.GOLD_LIGHT, 0.85))
			for isle in isles:
				var ic: Vector2 = isle[0] * s
				var ir: float = isle[1] * s.y
				_shape(m, _blob(ic, ir * 1.22, 0.0), _tone(UITheme.PARCH_EDGE, 0.2))
				_shape(m, _blob(ic, ir, 1.3), _tone(UITheme.GREEN, 0.3), UITheme.TUSCHE, 1.0)
			_fir(m, isles[0][0] * s + Vector2(-s.y * 0.05, s.y * 0.04), s.y * 0.2, _tone(UITheme.MOSS, 0.1), UITheme.TUSCHE)
			_house(m, isles[0][0] * s + Vector2(s.y * 0.07, s.y * 0.06), s.y * 0.11, UITheme.LACQUER, UITheme.TUSCHE)
			_house(m, isles[1][0] * s + Vector2(0, s.y * 0.05), s.y * 0.1, UITheme.LEAF_GOLD, UITheme.TUSCHE)
			_fir(m, isles[2][0] * s + Vector2(0, s.y * 0.06), s.y * 0.17, _tone(UITheme.MOSS, 0.1), UITheme.TUSCHE)
			_ship(m, s * Vector2(0.55, 0.9), s.y * 0.2)
		"aufbau":
			# Lichtung am Boden: Abendhimmel, Waldsaum, Wiese, zwei Häuser und ein Holzstapel.
			m.draw_rect(Rect2(Vector2.ZERO, Vector2(s.x, s.y * 0.62)), _tone(UITheme.LANTERN, 0.45))
			m.draw_circle(s * Vector2(0.78, 0.22), s.y * 0.1, Color(UITheme.GOLD_GLINT, 0.9))
			for k in 9:
				_fir(m, Vector2(s.x * (0.02 + 0.12 * k), s.y * 0.64), s.y * (0.34 + 0.07 * ((k * 5) % 3)), _tone(UITheme.MOSS_FIELD, 0.1), Color(0, 0, 0, 0))
			m.draw_rect(Rect2(0, s.y * 0.6, s.x, s.y * 0.4), _tone(UITheme.GREEN, 0.38))
			m.draw_line(Vector2(0, s.y * 0.6), Vector2(s.x, s.y * 0.6), UITheme.TUSCHE, 1.0)
			# Weg aus hellem Sand quer durch die Wiese.
			_shape(m, PackedVector2Array([Vector2(s.x * 0.36, s.y), Vector2(s.x * 0.64, s.y), Vector2(s.x * 0.54, s.y * 0.72),
				Vector2(s.x * 0.47, s.y * 0.72)]), _tone(UITheme.PARCH_EDGE, 0.25))
			_house(m, Vector2(s.x * 0.27, s.y * 0.8), s.y * 0.3, UITheme.LACQUER, UITheme.TUSCHE)
			_house(m, Vector2(s.x * 0.72, s.y * 0.76), s.y * 0.24, _tone(UITheme.LEAF_GOLD, 0.1), UITheme.TUSCHE)
			_fir(m, Vector2(s.x * 0.9, s.y * 0.86), s.y * 0.36, _tone(UITheme.MOSS, 0.05), UITheme.TUSCHE)
			for off in [Vector2(0, 0), Vector2(0.055, 0), Vector2(0.0275, -0.045)]:
				var lc: Vector2 = Vector2(s.x * 0.49, s.y * 0.9) + off * s.y
				m.draw_circle(lc, s.y * 0.028, _tone(UITheme.BRASS_DARK, 0.1))
				m.draw_arc(lc, s.y * 0.028, 0.0, TAU, 16, UITheme.TUSCHE, 1.0, true)
	# Feine Goldlinie um das Bild.
	m.draw_rect(Rect2(Vector2(0.5, 0.5), s - Vector2.ONE), gold, false, 1.3)


## Flache Wellenstriche auf dem Meer (fest, kein Zufall).
static func _waves(m: Control, s: Vector2, col: Color) -> void:
	for k in 14:
		var p := Vector2(fposmod(k * 0.381 + 0.07, 1.0) * s.x, fposmod(k * 0.277 + 0.11, 1.0) * s.y)
		m.draw_line(p + Vector2(-5, 0), p + Vector2(5, 0), Color(col, 0.45), 1.0, true)


## Unregelmäßiger Inselumriss (fest je Mittelpunkt).
static func _blob(c: Vector2, r: float, seed_shift: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		var k := 1.0 + 0.13 * sin(a * 3.0 + c.x * 0.05 + seed_shift) + 0.07 * cos(a * 5.0 + c.y * 0.07)
		p.append(c + Vector2(cos(a) * 1.25, sin(a) * 0.8) * r * k)
	return p


static func _ship(m: Control, base: Vector2, h: float) -> void:
	var line := UITheme.TUSCHE
	_shape(m, PackedVector2Array([base + Vector2(-h * 0.5, -h * 0.16), base + Vector2(h * 0.5, -h * 0.16),
		base + Vector2(h * 0.32, 0), base + Vector2(-h * 0.36, 0)]), _tone(UITheme.BRASS_DARK, 0.1), line, 1.0)
	m.draw_line(base + Vector2(0, -h * 0.16), base + Vector2(0, -h), line, 1.3, true)
	_shape(m, PackedVector2Array([base + Vector2(h * 0.05, -h * 0.94), base + Vector2(h * 0.42, -h * 0.28),
		base + Vector2(h * 0.05, -h * 0.28)]), UITheme.PARCH, line, 1.0)
	_shape(m, PackedVector2Array([base + Vector2(-h * 0.05, -h * 0.82), base + Vector2(-h * 0.3, -h * 0.28),
		base + Vector2(-h * 0.05, -h * 0.28)]), _tone(UITheme.PARCH_EDGE, 0.05), line, 1.0)
