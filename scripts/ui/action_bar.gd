extends PanelContainer
## Aktionsleiste des klassischen Spiels am unteren Bildrand (gewollt anders als die Bildkacheln des Archipels,
## Mattis 20.12.2026, nicht angleichen): große Symbol-Schaltflächen (Bauen, Karte, Handel, Fähigkeit, Zug beenden),
## Kosten als kleine Rohstoffsymbole statt Text. Bedient nur über handle(cmd) mit links/rechts + A (kein
## Godot-Fokus, weil mehrere Controller); die gewählte Schaltfläche trägt das Tastenbild für „Bestätigen“.
## Einträge: {id, text, enabled := true, hint := "", reason := "", icon := "", cost := [5 Mengen], have := [5 Mengen, Bestand; fehlende werden markiert],
## Volksfähigkeit: people (Wappen statt Symbol), color, charge, cooldown, usable (ability_mark.gd); primary := false,
## block := "" (Kurzgrund auf der Schaltfläche, wenn sie nicht an Rohstoffen scheitert, z. B. „kein Platz“)}.
## Name und Sperrgrund der gewählten stehen im Tooltip (die Textzeile über den Knöpfen ist ausgeblendet).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const PressFlash = preload("res://scripts/ui/press_flash.gd")
const Res = preload("res://scripts/core/res.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const CostChip = preload("res://scripts/ui/cost_chip.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const AbilityMark = preload("res://scripts/ui/ability_mark.gd")

signal confirmed(id)
signal cancelled
## A/Klick auf eine gesperrte Aktion: Grund zeigen statt stumm zu bleiben.
signal blocked(id, reason: String)

## Schaltflächen (Pixel bei 720 Zeilen): normal und Hauptknopf (Zug beenden).
## Schmale Kachel nur mit Symbol (z. B. „Zurück“), damit die Leiste mit allen Aktionen ins Bild passt.
const TILE := Vector2(85, 68)
const TILE_PRIMARY := Vector2(124, 68)
const TILE_COMPACT := Vector2(56, 68)
const ICON_PX := 32.0
## Ladering der Volksfähigkeit.
const MARK_PX := 54.0
const COST_PX := 22.0
const COST_PX_SMALL := 18.0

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
	_title.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	_title.add_theme_color_override("font_color", UITheme.GOLD)
	top.add_child(_title)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint.clip_text = true
	top.add_child(_hint)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 5)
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
		var cell: PanelContainer = _row.get_child(i)
		_style_cell(cell, _items[i], i == _index)
	_update_hint()


## Baut nur die Schaltflächen neu, deren Eintrag sich geändert hat; gleiche bleiben stehen und werden nur
## umgefärbt (ein voller Neuaufbau kostete nach jeder Eingabe rund 10 ms mit Layout und Zeichnen).
func _render() -> void:
	var old := _row.get_children()
	for i in _items.size():
		var it: Dictionary = _items[i]
		if i < old.size():
			var cell: PanelContainer = old[i]
			var was: Dictionary = cell.get_meta("item", {})
			if cell.get_meta("kind", "") == kind and (was == it or _patchable(was, it)):
				if was != it:
					_patch_cell(cell, it)
				_style_cell(cell, it, i == _index)
				continue
			var fresh := _make_cell(it, i == _index)
			cell.add_sibling(fresh)
			_row.remove_child(cell)
			cell.queue_free()
		else:
			_row.add_child(_make_cell(it, i == _index))
	for i in range(_items.size(), old.size()):
		_row.remove_child(old[i])
		old[i].queue_free()
	_update_hint()


## Felder, die sich an einer stehenden Schaltfläche ändern lassen (nach einem Bau ändern sich die Bestände
## aller Kostenreihen, sonst würde fast die ganze Leiste neu gebaut).
const PATCHABLE := ["have", "enabled", "reason", "hint"]


static func _patchable(was: Dictionary, it: Dictionary) -> bool:
	for k in was.keys() + it.keys():
		if not PATCHABLE.has(k) and was.get(k) != it.get(k):
			return false
	return _block_text(was) == _block_text(it)


## Kurzgrund auf der Schaltfläche (nur gesperrt sichtbar).
static func _block_text(it: Dictionary) -> String:
	return "" if it.get("enabled", true) else str(it.get("block", ""))


func _patch_cell(cell: PanelContainer, it: Dictionary) -> void:
	cell.tooltip_text = _tooltip(it)
	var cr := cell.find_child("Cost", true, false)
	if cr != null:
		var have: Array = it.get("have", [])
		var cost: Array = it.get("cost", [])
		var chips := cr.get_children()
		var k := 0
		for r in Res.COUNT:
			if int(cost[r]) > 0 and k < chips.size():
				var h := int(have[r]) if r < have.size() else -1
				if chips[k].have != h:
					chips[k].have = h
					chips[k].queue_redraw()
				k += 1
	cell.set_meta("item", it.duplicate(true))


func _make_cell(it: Dictionary, selected: bool) -> PanelContainer:
	var enabled: bool = it.get("enabled", true)
	var primary: bool = it.get("primary", false)
	var cell := PanelContainer.new()
	cell.custom_minimum_size = TILE_PRIMARY if primary else (TILE_COMPACT if it.get("compact", false) else TILE)
	cell.tooltip_text = _tooltip(it)
	var stack := Control.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(stack)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(v)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 6)
	v.add_child(top)
	var people: String = str(it.get("people", ""))
	if not it.has("cooldown"):
		# Auf der Hauptaktion (Blattgold) steht das Symbol in Tinte.
		top.add_child(SymbolIcon.make(("tinte:" if primary else "") + str(it.get("icon", "")), ICON_PX))
	if primary:
		var l := Label.new()
		l.text = str(it.get("text", ""))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(70, 0)
		l.add_theme_font_override("font", UITheme.font_bold())
		# Bei großer Schrift kleiner, bis das längste Wort neben das Symbol passt.
		var fs := UITheme.fs(UITheme.FS_SMALL)
		for word in tr(l.text).split(" "):
			while fs > 12 and UITheme.font_bold().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 70.0:
				fs -= 1
		l.add_theme_font_size_override("font_size", fs)
		l.add_theme_constant_override("line_spacing", -4)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		top.add_child(l)
	var cost: Array = it.get("cost", [])
	if not cost.is_empty():
		var cr := HBoxContainer.new()
		cr.alignment = BoxContainer.ALIGNMENT_CENTER
		cr.add_theme_constant_override("separation", 0)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.name = "Cost"
		# Je Rohstoff ein Symbol mit Menge; fehlende rot markiert mit Fehlmenge (have = Bestand des Spielers).
		var have: Array = it.get("have", [])
		var kinds := 0
		for r in Res.COUNT:
			kinds += 1 if int(cost[r]) > 0 else 0
		var px := COST_PX if kinds <= 3 else COST_PX_SMALL  # vier Rohstoffe (Siedlung) passen so in den Knopf
		for r in Res.COUNT:
			if int(cost[r]) > 0:
				cr.add_child(CostChip.make(r, int(cost[r]), int(have[r]) if r < have.size() else -1, px))
		v.add_child(cr)
	# Gesperrt, obwohl die Rohstoffe reichen: Kurzgrund als Band über der Kostenreihe (liegt über dem Knopf,
	# verändert seine Größe nicht).
	var block := str(it.get("block", ""))
	if block != "" and not enabled:
		var bl := Label.new()
		bl.name = "Block"
		bl.text = block
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.add_theme_font_override("font", UITheme.font_bold())
		var box := UITheme.plaque_box(UITheme.WARN.darkened(0.35), UITheme.WARN, UITheme.R_XS)
		var w := cell.custom_minimum_size.x - 8.0
		# Große Schrift (130 %): kleiner bis zur Mindestschrift, bis der Kurzgrund ganz ins Band passt.
		var bfs := UITheme.fs(UITheme.FS_SMALL)
		var room := w - box.get_minimum_size().x
		while bfs > UITheme.MIN_FONT and UITheme.font_bold().get_string_size(tr(block), HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x > room:
			bfs -= 1
		bl.add_theme_font_size_override("font_size", bfs)
		bl.add_theme_color_override("font_color", UITheme.PARCHMENT)
		bl.add_theme_stylebox_override("normal", box)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bl.clip_text = true
		bl.size = Vector2(w, 20)
		bl.position = Vector2(-2, cell.custom_minimum_size.y - 34)
		stack.add_child(bl)
	# Volksfähigkeit: Wappen im Ladering (bereit, gesperrt, lädt); liegt mittig über der Kachel, ohne Platz zu fordern.
	if it.has("cooldown"):
		var mark = AbilityMark.make(people, it.get("color", Color.WHITE), int(it.charge), int(it.cooldown), MARK_PX, bool(it.get("usable", true)))
		mark.level = int(it.get("level", 1))
		mark.max_level = int(it.get("max_level", 1))
		mark.set_anchors_preset(Control.PRESET_CENTER)
		mark.offset_left = -MARK_PX * 0.5
		mark.offset_right = MARK_PX * 0.5
		mark.offset_top = -MARK_PX * 0.5
		mark.offset_bottom = MARK_PX * 0.5
		stack.add_child(mark)
	var g = ButtonGlyph.make(kind, &"accept", 20.0)
	g.name = "Glyph"
	g.size = g.custom_minimum_size
	g.position = Vector2(-10, -10)  # oben links, damit die Kostenreihe frei bleibt
	stack.add_child(g)
	_style_cell(cell, it, selected)
	cell.set_meta("item", it.duplicate(true))
	cell.set_meta("kind", kind)
	return cell


func _style_cell(cell: PanelContainer, it: Dictionary, selected: bool) -> void:
	var enabled: bool = it.get("enabled", true)
	# Unverändert: nichts neu setzen (jede neue Vorgabe ließe Rahmen und Schrift neu berechnen).
	var key := [enabled, selected, it.get("primary", false)]
	if cell.get_meta("style", []) == key:
		return
	cell.set_meta("style", key)
	cell.add_theme_stylebox_override("panel", tile_style(enabled, selected, it.get("primary", false)))
	cell.modulate = Color(1, 1, 1, 1) if enabled else Color(0.78, 0.74, 0.7, 1)
	var stack: Control = cell.get_child(0)
	var g := stack.get_node_or_null("Glyph")
	if g != null:
		g.visible = selected and enabled
	var v: Control = stack.get_child(0)
	for l in v.get_child(0).get_children():
		if l is Label:
			l.add_theme_color_override("font_color", UITheme.INK if it.get("primary", false) and enabled else UITheme.PARCHMENT)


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


## Schaltfläche einer Aktion (UI-Kit): gewählt Goldrand mit Schein, gesperrt matt, sonst Holz mit Messing.
## Hauptknopf (Zug beenden) in Messing.
static func tile_style(enabled: bool, selected: bool, primary := false) -> StyleBox:
	var state := "normal"
	if not enabled:
		state = "focus" if selected else "disabled"
	elif selected:
		state = "focus"
	if primary and enabled:
		return UITheme.primary_box(state)
	if not enabled and selected:
		var s: StyleBox = UITheme.button_box("disabled").duplicate()
		s.border_color = UITheme.PARCHMENT_DIM
		s.set_border_width_all(3)
		return s
	return UITheme.button_box(state)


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
				PressFlash.row(_row, _index)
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
