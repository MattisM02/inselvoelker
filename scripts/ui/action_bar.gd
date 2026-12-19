extends PanelContainer
## Aktionsleiste am unteren Bildrand: Bildkacheln (Bauen, Karte, Handel, Fähigkeit, Zug beenden) aus dem
## gemeinsamen Baustein picture_tile.gd, dieselben wie im Archipel-Modus: oben das Bild des echten Modells, unten
## die Kosten als Rohstoffsymbole. Bedient nur über handle(cmd) mit links/rechts + A (kein Godot-Fokus, weil
## mehrere Controller); die gewählte Kachel trägt das Tastenbild für „Bestätigen“.
## Einträge: {id, text, enabled := true, hint := "", reason := "", icon := "", picture_key := "" (Bild),
## cost := [5 Mengen], have := [5 Mengen, Bestand; fehlende werden markiert],
## badge := "" (z. B. Abklingzeit), people := "" (Volks-ID: Wappen statt Symbol), primary := false,
## block := "" (Kurzgrund auf der Kachel, wenn sie nicht an Rohstoffen scheitert, z. B. „kein Platz“)}.
## Name und Sperrgrund der gewählten stehen im Tooltip (die Textzeile über den Knöpfen ist ausgeblendet).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const Res = preload("res://scripts/core/res.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const PictureTile = preload("res://scripts/ui/picture_tile.gd")

signal confirmed(id)
signal cancelled
## A/Klick auf eine gesperrte Aktion: Grund zeigen statt stumm zu bleiben.
signal blocked(id, reason: String)

## Kacheln (Pixel bei 720 Zeilen): normal, Hauptknopf (Zug beenden) und schmal nur mit Symbol (z. B. „Zurück“),
## damit die Leiste mit allen Aktionen ins Bild passt. Maße aus picture_tile.gd, gleich in beiden Spielen.
const TILE := Vector2(PictureTile.W, PictureTile.H)
const TILE_PRIMARY := Vector2(PictureTile.W_PRIMARY, PictureTile.H)
const TILE_COMPACT := Vector2(PictureTile.W_COMPACT, PictureTile.H)


## Eine Kachel: feste Größe, gezeichnet von picture_tile.gd.
class Cell extends Control:
	var it: Dictionary = {}
	var selected := false

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		PictureTile.draw(self, Rect2(Vector2.ZERO, size), it, selected)


var cancellable := false
## Controller-Typ des Bedienenden: Tastenbild auf der gewählten Schaltfläche.
var kind := "generic"
var _items: Array = []
var _index := 0
var _title: Label
var _row: HBoxContainer
var _hint: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(box)
	# Titel und Hinweiszeile (z. B. „Handeln · Bank, Hafen oder Mitspieler“) stehen nicht mehr sichtbar über den
	# Knöpfen (Mattis 18.12.): die Knöpfe sitzen mittig in der Leiste, die Bedeutung tragen Symbol, Kosten und
	# Tooltip. Die Labels bleiben (unsichtbar) für Tests und Vorlesen.
	var top := HBoxContainer.new()
	top.name = "HeadRow"
	top.add_theme_constant_override("separation", 10)
	top.visible = false
	box.add_child(top)
	_title = Label.new()
	_title.add_theme_font_override("font", UITheme.font_title())
	_title.add_theme_font_size_override("font_size", UITheme.fs(15))
	_title.add_theme_color_override("font_color", UITheme.GOLD)
	top.add_child(_title)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", UITheme.fs(16))
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint.clip_text = true
	top.add_child(_hint)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 4)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_row)


func setup(title: String, items: Array, cancel := false) -> void:
	_title.text = title
	_items = items
	cancellable = cancel
	_index = 0
	for i in _items.size():
		if _items[i].get("enabled", true):
			_index = i
			break
	_render()


## Nur Auswahl umfärben und Hinweis setzen, ohne die Schaltflächen neu zu bauen: so bleiben sie angeordnet
## und ein Klick im selben Frame trifft noch (Maus). Ohne passende Schaltflächen: vollständig neu aufbauen.
func _restyle() -> void:
	if _row.get_child_count() != _items.size():
		_render()
		return
	for i in _items.size():
		_style_cell(_row.get_child(i), _items[i], i == _index)
	_update_hint()


func _render() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	for i in _items.size():
		_row.add_child(_make_cell(_items[i], i == _index))
	_update_hint()


func _make_cell(it: Dictionary, selected: bool) -> Control:
	var cell := Cell.new()
	cell.custom_minimum_size = TILE_PRIMARY if it.get("primary", false) else (TILE_COMPACT if it.get("compact", false) else TILE)
	cell.tooltip_text = _tooltip(it)
	var g = ButtonGlyph.make(kind, &"accept", 22.0)
	g.name = "Glyph"
	g.size = g.custom_minimum_size
	g.position = Vector2(-8, -10)  # oben links, damit die Kostenreihe frei bleibt
	cell.add_child(g)
	_style_cell(cell, it, selected)
	return cell


func _style_cell(cell: Control, it: Dictionary, selected: bool) -> void:
	cell.it = it
	cell.selected = selected
	# Die gewählte Kachel liegt oben: ihr Schein und das Tastenbild ragen über die Nachbarn.
	cell.z_index = 1 if selected else 0
	cell.get_node("Glyph").visible = selected and bool(it.get("enabled", true))
	cell.queue_redraw()


func _update_hint() -> void:
	var cur := current()
	var hint := ""
	if not cur.is_empty():
		hint = str(cur.get("text", ""))
		var extra := str(cur.get("hint", ""))
		if not cur.get("enabled", true) and str(cur.get("reason", "")) != "":
			extra = str(cur.reason)
		if extra != "":
			hint += "  ·  " + extra
	_hint.text = hint
	_hint.add_theme_color_override("font_color", UITheme.PARCHMENT if cur.get("enabled", true) else UITheme.PARCHMENT_DIM)  # gesperrt: gedämpft, ohne Rot


## Tooltip einer Schaltfläche: Name, dazu Hinweis bzw. bei gesperrten der Grund (früher die Zeile über der Leiste).
static func _tooltip(it: Dictionary) -> String:
	var t := str(it.get("text", ""))
	var extra := str(it.get("hint", ""))
	if not it.get("enabled", true) and str(it.get("reason", "")) != "":
		extra = str(it.reason)
	# Teile einzeln übersetzen: die zusammengesetzte Zeile steht nicht in der Tabelle.
	var tt := str(TranslationServer.translate(t))
	return tt if extra == "" else "%s\n%s" % [tt, TranslationServer.translate(extra)]


## Markiert den Eintrag mit dieser id (falls vorhanden).
func select(id) -> void:
	for i in _items.size():
		if _items[i].get("id") == id:
			_index = i
			_render()
			return


## Platz der Schaltfläche mit dieser id auf dem Bildschirm (leer = nicht da), z. B. für den Ring der Anleitung.
func cell_rect(id) -> Rect2:
	for i in mini(_items.size(), _row.get_child_count()):
		if _items[i].get("id") == id:
			return (_row.get_child(i) as Control).get_global_rect()
	return Rect2()


func current() -> Dictionary:
	return _items[_index] if _index >= 0 and _index < _items.size() else {}


func handle(cmd: StringName) -> void:
	match cmd:
		&"left", &"up":
			_move(-1)
		&"right", &"down":
			_move(1)
		&"accept":
			var cur := current()
			if not cur.is_empty() and cur.get("enabled", true):
				confirmed.emit(cur.get("id"))
			elif not cur.is_empty() and str(cur.get("reason", "")) != "":
				blocked.emit(cur.get("id"), str(cur.get("reason", "")))
		&"back":
			if cancellable:
				cancelled.emit()


## Maus: markiert die Aktion unter dem Zeiger; ein Klick führt sie aus, wenn sie möglich ist.
## Liefert den Befehl, den ein Linksklick dort auslöst (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	var i := Pointer.index_at(_row, pos)
	if i < 0 or i >= _items.size():
		return &""
	if i != _index:
		_index = i
		_restyle()
	if not _items[i].get("enabled", true):
		# Klick auf gesperrte Aktion: Grund zeigen (handle(accept) meldet blocked).
		return &"accept" if str(_items[i].get("reason", "")) != "" else &""
	return &"accept"


func _move(d: int) -> void:
	if _items.is_empty():
		return
	_index = wrapi(_index + d, 0, _items.size())
	_restyle()
