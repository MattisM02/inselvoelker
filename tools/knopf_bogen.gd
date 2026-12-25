extends Control
## Musterbogen der Knöpfe und kleinen Bausteine des UI-Kits (braucht ein Fenster, nicht --headless):
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 res://tools/knopf_bogen.tscn -- --out=../entwuerfe/x [--name=knopf_bogen] [--tooltip]
## --tooltip: zeigt zusätzlich einen echten Tooltip über dem ersten Knopf (Mausbewegung nur im Spiel, der Zeiger des
## Rechners bleibt, wo er ist).
## Zeilen: die vier Rollen, Spalten: die fünf Zustände; darunter Listenzeile, Plakette, Reiter und Tooltip.
## Für Vorher/Nachher-Bilder bei Änderungen an kt_box.gd oder UITheme.KT.

const UITheme := preload("res://scripts/ui/ui_theme.gd")

const ROLES := [["neutral", "Neutral"], ["haupt", "Hauptaktion"], ["ja", "Bestätigen"], ["nein", "Abbrechen"]]
const STATES := [["normal", "Normal"], ["hover", "Maus darüber"], ["focus", "Gewählt"], ["pressed", "Gedrückt"], ["disabled", "Gesperrt"]]
const CELL := Vector2(196, 56)

var _out := ""
var _name := "knopf_bogen"
var _tooltip := false
var _first: Control


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--name="):
			_name = a.trim_prefix("--name=")
		elif a == "--tooltip":
			_tooltip = true
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("knopf_bogen: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	theme = UITheme.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_save.call_deferred()


func _draw() -> void:
	UITheme.draw_table(self, size)


func _build() -> void:
	var panel := PanelContainer.new()
	UITheme.menu_panel(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UITheme.GAP_XL)
	panel.add_child(col)
	var grid := GridContainer.new()
	grid.columns = STATES.size() + 1
	grid.add_theme_constant_override("h_separation", UITheme.GAP_XL)
	grid.add_theme_constant_override("v_separation", UITheme.GAP_XL)
	col.add_child(grid)
	grid.add_child(Control.new())
	for st in STATES:
		var head := UITheme.label(st[1], "mark", UITheme.GOLD_LIGHT)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(head)
	for role in ROLES:
		var side := UITheme.label(role[1], "mark", UITheme.LINEN)
		side.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		side.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(side)
		for st in STATES:
			grid.add_child(_button(role[0], st[0], "Zug beenden" if role[0] == "haupt" else ("Annehmen" if role[0] == "ja" else ("Ablehnen" if role[0] == "nein" else "Optionen"))))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UITheme.GAP_XXL)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	row.add_child(_boxed(UITheme.row_box(false), "Listenzeile", UITheme.PARCHMENT))
	row.add_child(_boxed(UITheme.row_box(true), "Gewählte Zeile", UITheme.FOCUS_TEXT))
	row.add_child(_boxed(UITheme.kt("plakette"), "PLAKETTE", UITheme.GOLD_LIGHT))
	row.add_child(_boxed(UITheme.kt("reiteran"), "REITER", UITheme.INK_ON_GOLD))
	# Über eine Instanz gefragt, damit der Bogen auch mit einem älteren Stand läuft (Vorher-Bild).
	var kit := UITheme.new()
	if kit.has_method("tooltip_box"):
		row.add_child(_boxed(kit.call("tooltip_box"), "Tooltip: Straße bauen", UITheme.PARCHMENT, UITheme.FS_SMALL))


func _button(role: String, state: String, text: String) -> Control:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = CELL
	pc.add_theme_stylebox_override("panel", UITheme.button_box(state, UITheme.R_M, role))
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UITheme.font_bold())
	l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	l.add_theme_color_override("font_color", UITheme.button_text(state, role))
	if role == "haupt" and state != "disabled":
		l.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.18))
	pc.add_child(l)
	if _first == null:
		_first = pc
		pc.tooltip_text = "Straße bauen\nKostet 1 Holz und 1 Lehm"
	return pc


func _boxed(box: StyleBox, text: String, color: Color, font_size: int = UITheme.FS_BODY) -> Control:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(0, UITheme.ROW_H)
	var b: StyleBox = box.duplicate()
	b.content_margin_left = UITheme.GAP_XL
	b.content_margin_right = UITheme.GAP_XL
	pc.add_theme_stylebox_override("panel", b)
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", UITheme.fs(font_size))
	l.add_theme_color_override("font_color", color)
	pc.add_child(l)
	return pc


func _save() -> void:
	for i in 6:
		await get_tree().process_frame
	if _tooltip and _first != null:
		var at := _first.get_global_rect().get_center()
		for step in 3:
			var ev := InputEventMouseMotion.new()
			ev.position = at + Vector2(step, 0)
			ev.global_position = ev.position
			ev.relative = Vector2(1, 0)
			get_viewport().push_input(ev)
			await get_tree().process_frame
		await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var path := _out.path_join(_name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("knopf_bogen: ", path)
	get_tree().quit(0)
