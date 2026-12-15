extends Control
## Hauptmenü: Spielen, Tutorial, Optionen, Beenden. Jeder Controller darf bedienen
## (vor dem Beitritt gehört noch kein Gerät zu einem Platz). Bedienung über InputRouter.

signal play_requested
signal tutorial_requested
signal quit_requested

const MenuList = preload("res://scripts/ui/menu_list.gd")
const OptionsList = preload("res://scripts/ui/options_list.gd")
const Settings = preload("res://scripts/core/settings.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

const ITEMS: Array = [
	{"id": "play", "text": "Spielen", "hint": "3–4 Spieler, jeder mit eigenem Controller"},
	{"id": "tutorial", "text": "Tutorial", "hint": "Eine geführte erste Runde für einen Spieler"},
	{"id": "options", "text": "Optionen", "hint": "Lautstärke, Kartenanzeige, Brettgröße"},
	{"id": "quit", "text": "Beenden", "hint": ""},
]

var settings: Dictionary = Settings.defaults()
## Pfad für die Optionen; leer = nicht speichern (Tests).
var settings_path := Settings.PATH
## "main", "options" oder "quit" (Sicherheitsfrage).
var page := "main"
var _center: CenterContainer
var _widget: Control
var _controls: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.make_theme()
	_build_ui()
	_show_main()
	InputRouter.pressed.connect(handle_pressed)


func _exit_tree() -> void:
	if InputRouter.pressed.is_connected(handle_pressed):
		InputRouter.pressed.disconnect(handle_pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	UITheme.draw_table(self, size)


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, 40)
	root.add_child(top)
	root.add_child(UITheme.title_label("Inselvölker", 80))
	# Untertitel auf einem Pergamentband
	var ribbon := CenterContainer.new()
	root.add_child(ribbon)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", UITheme.parchment_panel())
	ribbon.add_child(band)
	var sub := Label.new()
	sub.text = "Ein Inselspiel für 3–4 Völker"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", UITheme.font_bold())
	sub.add_theme_font_size_override("font_size", 24)
	sub.add_theme_color_override("font_color", UITheme.INK)
	sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	band.add_child(sub)
	_center = CenterContainer.new()
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_center)
	_controls = Label.new()
	_controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
	_controls.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	root.add_child(_controls)
	var bottom := Control.new()
	bottom.custom_minimum_size = Vector2(0, 16)
	root.add_child(bottom)


func _set_widget(w: Control) -> void:
	if is_instance_valid(_widget):
		_widget.queue_free()
	_widget = w
	_center.add_child(w)


func _show_main(select := "") -> void:
	page = "main"
	var m = MenuList.new()
	m.custom_minimum_size = Vector2(420, 0)
	m.add_theme_stylebox_override("panel", UITheme.wood_panel(UITheme.GOLD))
	m.setup("", ITEMS, false)
	if select != "":
		m.select(select)
	m.confirmed.connect(_on_main_choice)
	_set_widget(m)
	_controls.text = "Hoch/Runter: wählen · A: bestätigen"


func _on_main_choice(id) -> void:
	match id:
		"play":
			play_requested.emit()
		"tutorial":
			tutorial_requested.emit()
		"options":
			_show_options()
		"quit":
			_show_quit()


func _show_options() -> void:
	page = "options"
	var o = OptionsList.new()
	o.save_path = settings_path
	o.setup(settings)
	o.closed.connect(func(values: Dictionary):
		settings = values
		_show_main("options"))
	_set_widget(o)
	_controls.text = "Hoch/Runter: wählen · ⯇ ⯈: ändern · B: speichern und zurück"


func _show_quit() -> void:
	page = "quit"
	var m = MenuList.new()
	m.custom_minimum_size = Vector2(420, 0)
	m.add_theme_stylebox_override("panel", UITheme.wood_panel(UITheme.GOLD))
	m.setup("Spiel beenden?", [{"id": "no", "text": "Nein, weiterspielen"}, {"id": "yes", "text": "Ja, beenden"}])
	m.confirmed.connect(func(id):
		if id == "yes":
			quit_requested.emit()
		else:
			_show_main("quit"))
	m.cancelled.connect(func(): _show_main("quit"))
	_set_widget(m)
	_controls.text = "Hoch/Runter: wählen · A: bestätigen · B: zurück"


func handle_pressed(_device: int, cmd: StringName) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_widget):
		return
	_widget.handle(cmd)
