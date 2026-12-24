extends Control
## Vorstellungs-Tafel vor dem Startwurf: alle Teilnehmer mit Name, Volk, Wappen, Farbe und Gerät. Teilen sich
## zwei Menschen einen Controller, steht das deutlich auf beiden Karten („teilen sich Controller 1“).
## Jeder Mensch bestätigt mit A (am geteilten Controller nacheinander); Computer sind sofort bereit.
## Die Tafel zeigt nur an: Wer bestätigt, entscheidet der Spielbildschirm (confirm_device).

const UITheme = preload("res://scripts/ui/ui_theme.gd")

## Je Platz: {name, people, people_name, color, device, device_text, bot, shared, accept_key}
## accept_key: Beschriftung der Bestätigen-Taste dieses Geräts („Enter“, „A“, „Kreuz“ …), fehlt sie: „A“.
var entries: Array = []
var confirmed: Array = []
var _row: HBoxContainer
var _hint: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.make_theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	UITheme.menu_panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UITheme.GAP_L)
	panel.add_child(box)
	box.add_child(UITheme.title_label("Wer spielt mit?", UITheme.FS_HEADING))
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", UITheme.GAP_L)
	box.add_child(_row)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	_hint.add_theme_color_override("font_color", UITheme.PARCHMENT)
	box.add_child(_hint)


func setup(list: Array) -> void:
	entries = list
	confirmed = []
	for e in entries:
		confirmed.append(bool(e.get("bot", false)))
	_render()


## Gerät drückt A: bestätigt den ersten noch offenen Menschen dieses Geräts. Liefert den Platz oder -1.
func confirm_device(device: int) -> int:
	for i in entries.size():
		if not confirmed[i] and not bool(entries[i].get("bot", false)) and int(entries[i].device) == device:
			confirmed[i] = true
			_render()
			return i
	return -1


func all_confirmed() -> bool:
	return not confirmed.has(false)


## Nächster offener Mensch (für Hinweise), sonst -1.
func next_open() -> int:
	return confirmed.find(false)


func _render() -> void:
	for c in _row.get_children():
		c.queue_free()
	for i in entries.size():
		_row.add_child(_card(i))
	var open := next_open()
	if open < 0:
		_hint.text = "Alle bereit – los geht's mit dem Startwurf!"
	else:
		var e: Dictionary = entries[open]
		if bool(e.get("touch", false)):
			_hint.text = "%s (%s): zum Bestätigen tippen" % [e.name, e.device_text]
		else:
			_hint.text = "%s (%s): %s drücken zum Bestätigen" % [e.name, e.device_text, str(e.get("accept_key", "A"))]


func _card(i: int) -> Control:
	var e: Dictionary = entries[i]
	var col: Color = e.color
	var ok: bool = confirmed[i]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(230, 300)
	card.add_theme_stylebox_override("panel", UITheme.frame_box(col if ok else Color(col, 0.6), UITheme.WOOD.lerp(col, 0.18 if ok else 0.06), UITheme.BORDER_SET if ok else UITheme.BORDER_FOCUS, UITheme.R_L, Vector2(14, 12)))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var name_l := UITheme.label(str(e.name), "body", UITheme.GOLD)
	name_l.add_theme_font_override("font", UITheme.font_bold())
	name_l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_LEAD))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_l)
	# Porträt des Volks im Medaillon (Rand in Volksfarbe).
	var med = load("res://scripts/ui/medallion.gd").make(str(e.people), col, 120.0)
	med.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(med)
	var volk := UITheme.label(str(e.people_name), "body", UITheme.people_text(col))
	volk.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	volk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(volk)
	var bar := ColorRect.new()
	bar.color = col
	bar.custom_minimum_size = Vector2(0, 8)
	box.add_child(bar)
	var dev := UITheme.label(str(e.device_text), "body",
		UITheme.WARN if bool(e.get("shared", false)) else UITheme.PARCHMENT)
	dev.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	dev.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dev.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(dev)
	var press := tr("Tippen") if bool(e.get("touch", false)) else tr("%s drücken") % str(e.get("accept_key", "A"))
	var state := UITheme.label("Bereit ✓" if ok else press, "body",
		UITheme.OK if ok else UITheme.GOLD)
	state.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(state)
	return card
