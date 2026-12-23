extends PanelContainer
## Schild „+N Symbol“ neben einer Spielertafel: was ein Spieler durch einen Wurf bekommen hat (beide Spielmodi).
## Steht ab dem Aufbau fest an seinem Platz; gain_shelf.gd hält es nach dem Wurf lesbar und räumt es weg.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const POP_SECONDS := UITheme.T_STD
const RED := UITheme.RED

var seat := 0
var lane := 0
var counts: Array = []
## Verfallen (kein Platz im Lager, Bank leer): Symbol blass und durchgestrichen.
var lost: Array = []
## Liefert den Bildpunkt, dem das Schild folgt (Hafen auf dem Brett), INF = gerade nicht im Bild. Ungültig = fester Platz.
var follow := Callable()
## Restliche Standzeit; < 0 = der Wurf läuft noch.
var left := -1.0
var _slots: Array = []
var _lost_slots: Array = []
var _pop := 1.0
## Eigene Zeilen mit kurzem Namen davor (z. B. „Fleiß“): Name -> {counts, slots}. Erst beim ersten Zuwachs gebaut.
var sections := {}
var _rows: VBoxContainer
var _icons: Array = []
var _ink := UITheme.INK


func setup(seat_index: int, color: Color, icons: Array) -> void:
	seat = seat_index
	visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UITheme.PARCHMENT, 0.96)
	sb.border_color = color
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(UITheme.R_M)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	add_theme_stylebox_override("panel", sb)
	_icons = icons
	_rows = VBoxContainer.new()
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_theme_constant_override("separation", 0)
	add_child(_rows)
	var box := _row_box()
	counts.resize(icons.size())
	counts.fill(0)
	lost = counts.duplicate()
	# Feste Plätze je Rohstoff (Zahl + Symbol), nur sichtbar/unsichtbar: kein Neuaufbau, kein Flackern.
	for tex in icons:
		_slots.append(_slot(box, tex, UITheme.INK))
	for tex in icons:
		var pair := _slot(box, tex, RED)
		pair[1].self_modulate = Color(1, 1, 1, 0.45)
		pair[1].draw.connect(func():
			pair[1].draw_line(Vector2(3, 25), Vector2(25, 3), Color.WHITE, 6.0, true)
			pair[1].draw_line(Vector2(3, 25), Vector2(25, 3), RED, 3.5, true))
		_lost_slots.append(pair)


func _row_box() -> HBoxContainer:
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	_rows.add_child(box)
	return box


## Zuwachs in einer eigenen Zeile mit kurzem Namen davor (gleiche Plätze je Gut wie die Hauptzeile).
func set_section(section: String, i: int, n: int) -> void:
	if not sections.has(section):
		if n <= 0:
			return
		var box := _row_box()
		var l := Label.new()
		l.text = section
		l.add_theme_font_override("font", UITheme.font_body())
		l.add_theme_font_size_override("font_size", mini(UITheme.fs(UITheme.FS_SMALL), 20))
		l.add_theme_color_override("font_color", UITheme.INK)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(l)
		var slots: Array = []
		for tex in _icons:
			slots.append(_slot(box, tex, UITheme.INK))
		var zero: Array = []
		zero.resize(_icons.size())
		zero.fill(0)
		sections[section] = {"counts": zero, "slots": slots}
	var sec: Dictionary = sections[section]
	_apply(sec.counts, sec.slots, i, n, "+%d" % n)


func _slot(box: Control, tex: Texture2D, ink: Color) -> Array:
	var l := Label.new()
	l.add_theme_font_override("font", UITheme.font_title())
	l.add_theme_font_size_override("font_size", mini(UITheme.fs(UITheme.FS_SUBHEAD), 28))
	l.add_theme_color_override("font_color", ink)
	l.visible = false
	box.add_child(l)
	var icon := TextureRect.new()
	icon.texture = tex
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.visible = false
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)
	return [l, icon]


func set_count(i: int, n: int) -> void:
	_apply(counts, _slots, i, n, "+%d" % n)


func set_lost(i: int, n: int) -> void:
	_apply(lost, _lost_slots, i, n, str(n))


## Nimmt die Mengen eines älteren Schilds dazu und steht mindestens so lange wie beide.
func absorb(old) -> void:
	for i in counts.size():
		set_count(i, int(counts[i]) + int(old.counts[i]))
		set_lost(i, int(lost[i]) + int(old.lost[i]))
	for section in old.sections:
		for i in counts.size():
			var had: int = int(sections[section].counts[i]) if sections.has(section) else 0
			set_section(section, i, had + int(old.sections[section].counts[i]))
	left = maxf(left, old.left)
	modulate.a = 1.0


func _apply(values: Array, slots: Array, i: int, n: int, text: String) -> void:
	if int(values[i]) == n:
		return
	values[i] = n
	slots[i][0].text = text
	slots[i][0].visible = n > 0
	slots[i][1].visible = n > 0
	var all: Array = counts + lost
	for section in sections:
		all += sections[section].counts
	visible = all.any(func(c): return int(c) > 0)
	reset_size()
	_pop = 0.0


## Klick auf das Schild nimmt es nach dem Wurf gleich weg.
func _gui_input(event: InputEvent) -> void:
	if left > 0.0 and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		left = 0.0
		accept_event()


## at = linke Mitte der beiden Plätze neben der Spielertafel: zuerst der untere, der zweite darüber.
func place(at: Vector2) -> void:
	var h := maxf(44.0, get_combined_minimum_size().y)
	position = at + Vector2(0, 2.0 if lane == 0 else -h - 2.0)


## Folgt seinem Punkt auf dem Brett.
func keep_up() -> void:
	if follow.is_valid():
		var at: Vector2 = follow.call()
		visible = at.is_finite()
		if visible:
			place(at)


## Kurzer Puls bei jedem Zuwachs, danach steht das Schild still.
func pulse(delta: float, reduced: bool) -> void:
	_pop += delta
	var k := 1.0 if reduced else clampf(_pop / POP_SECONDS, 0.0, 1.0)
	pivot_offset = Vector2(0, size.y * 0.5)
	scale = Vector2.ONE if k >= 1.0 else Vector2.ONE * (1.0 + 0.18 * sin(k * PI) * (1.0 - k * 0.4))
