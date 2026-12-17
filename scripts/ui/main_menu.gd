extends Control
## Titel und Hauptmenü (Designkonzept v2): Schriftzug, Knöpfe Spielen · Schnelles Spiel · Anleitung ·
## Optionen · Testpartie. Schnelles Spiel: sofort gegen 3 Computer (Mittel) auf dem Standardbrett.
## Testpartie: ein Gerät allein gegen Computergegner, zu zweit an einem Gerät oder reihum für alle Plätze
## (test_setup.gd); „Zu zweit an einem Controller“ öffnet dieselbe Tafel im Modus „duo“.
## Beenden steht unter Optionen. Fokus startet auf „Spielen“: Spielen ist ein einziger Tastendruck.
## Jeder Controller darf bedienen (vor dem Beitritt gehört noch kein Gerät zu einem Platz).
## Hintergrund (unscharfe Insel, Holzrahmen) liefert main.gd; dieser Bildschirm ist durchsichtig.

signal play_requested
## Schnelles Spiel: Gerät, das gewählt hat.
signal quick_requested(device: int)
signal tutorial_requested
signal quit_requested
## Testpartie starten: Gerät, das „starten“ gedrückt hat, und die gewählten Werte (test_setup.gd).
signal test_requested(device: int, values: Dictionary)
## Spielstand laden (Platz 1..4): „Fortsetzen“ (jüngster Stand) oder Auswahl unter „Spiel laden“.
signal load_requested(slot: int)

const WoodButton = preload("res://scripts/ui/wood_button.gd")
const MenuList = preload("res://scripts/ui/menu_list.gd")
const OptionsList = preload("res://scripts/ui/options_list.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const Settings = preload("res://scripts/core/settings.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const TestSetup = preload("res://scripts/ui/test_setup.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const SaveSlotsView = preload("res://scripts/ui/save_slots_view.gd")
const CreditsView = preload("res://scripts/ui/credits_view.gd")

## Alle Einträge; „Fortsetzen“ und „Spiel laden“ erscheinen nur, wenn es Spielstände gibt (items()).
const ITEMS: Array = [
	{"id": "continue", "text": "Fortsetzen"},
	{"id": "play", "text": "Spielen"},
	{"id": "quick", "text": "Schnelles Spiel"},
	{"id": "load", "text": "Spiel laden"},
	{"id": "tutorial", "text": "Anleitung"},
	{"id": "options", "text": "Optionen"},
	{"id": "credits", "text": "Mitwirkende"},
	{"id": "test", "text": "Testpartie"},
	{"id": "duo", "text": "Zu zweit an einem Controller"},
]
## Bildschirm-/Seitenwechsel: Tafel schiebt 40 px und blendet ein.
const PAGE_TIME := 0.22
const PAGE_SHIFT := 40.0
## Ab so vielen Einträgen (mit Spielständen) wird das Menü enger, damit es bei 1280×720 ganz ins Bild passt.
const COMPACT_FROM := 7  # ab 7 Einträgen reicht die Höhe bei 1280×720 sonst nicht (Fußzeile unten abgeschnitten)

var settings: Dictionary = Settings.defaults()
## Pfad für die Optionen; leer = nicht speichern (Tests).
var settings_path := Settings.PATH
## Zuletzt gewählte Werte der Testpartie (bleiben bis zum Beenden erhalten).
static var test_values: Dictionary = {}
## "main", "options", "test", "load", "overwrite" oder "quit" (Sicherheitsfrage).
var page := "main"
var _index := 0
var _buttons: Array = []
var _title_box: VBoxContainer
var _center: CenterContainer
var _main_box: VBoxContainer
var _widget: Control
var _hints: HBoxContainer
## Geräteart des zuletzt benutzten Geräts: bestimmt die Tastenbilder.
var _kind := "keyboard"
var _page_tween: Tween
var _last_device := InputRouter.KEYBOARD
## Sichtbare Einträge (beim Bauen aus ITEMS gefiltert).
var _items: Array = []


## Einträge, die gerade angezeigt werden: ohne Spielstände kein „Fortsetzen“/„Spiel laden“.
## Testpartie nur zum Entwickeln: beim Start aus dem Quellordner (Debug-Build) oder mit --dev, nicht im
## exportierten Spiel (Mattis 17.12.2026). force_release simuliert in Tests das exportierte Spiel.
static var force_release := false


static func dev_mode() -> bool:
	if force_release:
		return false
	return OS.is_debug_build() or "--dev" in OS.get_cmdline_user_args()


static func items() -> Array:
	var has_saves := SaveSlots.any()
	var can_continue := has_saves and SaveSlots.latest() > 0
	var dev := dev_mode()
	return ITEMS.filter(func(it):
		if it.id == "test":
			return dev
		if it.id == "continue":
			return can_continue
		if it.id == "load":
			return has_saves
		return true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.make_theme()
	var pads := InputRouter.connected_joypads()
	if not pads.is_empty():
		_kind = InputRouter.device_kind(int(pads[0]))
	_build_ui()
	_show_main()
	InputRouter.pressed.connect(handle_pressed)
	InputRouter.pointer_moved.connect(handle_pointer)
	Crest.warm_up(self)


func _exit_tree() -> void:
	if InputRouter.pressed.is_connected(handle_pressed):
		InputRouter.pressed.disconnect(handle_pressed)
	if InputRouter.pointer_moved.is_connected(handle_pointer):
		InputRouter.pointer_moved.disconnect(handle_pointer)


func _notification(what: int) -> void:
	# Die Knopfliste des Hauptmenüs hängt aus, solange eine andere Tafel offen ist: dann selbst freigeben.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_main_box) and _main_box.get_parent() == null:
		_main_box.free()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 64)
	var compact := items().size() >= COMPACT_FROM
	margin.add_theme_constant_override("margin_top", 18 if compact else 40)
	margin.add_theme_constant_override("margin_bottom", 26 if compact else 36)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)

	_title_box = VBoxContainer.new()
	_title_box.add_theme_constant_override("separation", 2)
	root.add_child(_title_box)
	var title := UITheme.title_label("Inselvölker", 54 if compact else 72)
	title.add_theme_constant_override("outline_size", 14)
	_title_box.add_child(title)
	var ribbon := CenterContainer.new()
	_title_box.add_child(ribbon)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", UITheme.ribbon_box())
	ribbon.add_child(band)
	var sub := Label.new()
	sub.text = "Ein Inselspiel für 3–4 Völker"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", UITheme.font_bold())
	sub.add_theme_font_size_override("font_size", UITheme.fs(22))
	sub.add_theme_color_override("font_color", UITheme.INK)
	sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	band.add_child(sub)

	_center = CenterContainer.new()
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_center)

	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 5 if compact else 14)
	_items = items()
	for it in _items:
		var b = WoodButton.new()
		b.setup(it.id, it.text)
		if compact:
			b.custom_minimum_size.y = 42.0
		_main_box.add_child(b)
		_buttons.append(b)

	var hint_row := CenterContainer.new()
	root.add_child(hint_row)
	# Versionsnummer klein unten rechts (außerhalb des Layouts: verschiebt nichts).
	var ver := UITheme.label(CreditsView.version_text(), "body", UITheme.PARCHMENT_DIM)
	ver.name = "Version"
	ver.add_theme_font_size_override("font_size", UITheme.fs(15))
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Rechts unten innerhalb des Rahmens, neben der Eckniete.
	ver.offset_right = -48
	ver.offset_bottom = -22
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ver)
	_hints = HBoxContainer.new()
	_hints.add_theme_constant_override("separation", 10)
	hint_row.add_child(_hints)


func _set_widget(w: Control) -> void:
	# Die Optionen sind die höchste Tafel (eigene Überschrift „Optionen“): dort entfällt der Titelblock,
	# damit Tafel und Fußzeile auch bei 1280×720 ganz im Bild bleiben.
	if _title_box != null:
		_title_box.visible = page not in ["options", "credits"]
	if is_instance_valid(_widget) and _widget != w:
		if _widget == _main_box:
			_center.remove_child(_main_box)
		else:
			_widget.queue_free()
	_widget = w
	if w.get_parent() == null:
		_center.add_child(w)
	_animate_in(w)


## Neue Tafel: 40 px von unten einschieben und einblenden (220 ms). Eingaben gehen sofort.
func _animate_in(w: Control) -> void:
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	if not is_inside_tree():
		return
	w.modulate.a = 0.0
	# CenterContainer setzt die Position erst beim nächsten Sortieren: Versatz über eine Hülle wäre
	# aufwendiger, daher genügt hier Einblenden plus kurzes Hochfedern der Skala.
	w.pivot_offset = w.size * 0.5
	w.scale = Vector2.ONE * 0.97
	_page_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_page_tween.tween_property(w, "modulate:a", 1.0, PAGE_TIME)
	_page_tween.tween_property(w, "scale", Vector2.ONE, PAGE_TIME)


func _show_main(select := "") -> void:
	page = "main"
	_index = 0
	for i in _items.size():
		if _items[i].id == select:
			_index = i
	for i in _buttons.size():
		_buttons[i].focused = i == _index
	_set_widget(_main_box)
	_title_box.modulate.a = 1.0
	_set_hints([[&"accept", "Auswählen"]])


func _on_main_choice(id: String) -> void:
	match id:
		"play":
			play_requested.emit()
		"quick":
			quick_requested.emit(_last_device)
		"tutorial":
			tutorial_requested.emit()
		"options":
			_show_options()
		"test":
			_show_test()
		"duo":
			_show_test("duo")
		"continue":
			load_requested.emit(SaveSlots.latest())
		"load":
			_show_load()
		"credits":
			_show_credits()


## „Spiel laden“: vier Karten; A lädt, X löscht (mit Rückfrage).
func _show_load() -> void:
	page = "load"
	var v = SaveSlotsView.new()
	v.setup("load")
	v.chosen.connect(func(slot: int): load_requested.emit(slot))
	v.closed.connect(func(): _rebuild_main("load"))
	_set_widget(v)
	_set_hints([[&"accept", "Laden"], [&"x", "Löschen"], [&"back", "Zurück"]])


## Neue Partie, aber alle 4 Plätze belegt: Platz zum Überschreiben wählen (mit Rückfrage).
func show_overwrite(on_chosen: Callable) -> void:
	page = "overwrite"
	var v = SaveSlotsView.new()
	v.setup("overwrite")
	v.chosen.connect(func(slot: int): on_chosen.call(slot))
	v.closed.connect(func(): _rebuild_main())
	_set_widget(v)
	_set_hints([[&"accept", "Überschreiben"], [&"x", "Löschen"], [&"back", "Abbrechen"]])


## Knöpfe neu aufbauen (Spielstände können gelöscht worden sein), dann Hauptseite.
func _rebuild_main(select := "") -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	_items = items()
	for it in _items:
		var b = WoodButton.new()
		b.setup(it.id, it.text)
		_main_box.add_child(b)
		_buttons.append(b)
	_show_main(select)


## Testpartie-Tafel; mode „duo“ = Schnellstart zu zweit an einem Controller (Völker und Computer wählbar).
func _show_test(mode := "") -> void:
	page = "test"
	var t = TestSetup.new()
	var start: Dictionary = test_values.duplicate()
	if mode != "":
		start.mode = mode
		start.opponents = clampi(int(start.get("opponents", 2)), 1, 2)
	t.setup(start)
	t.closed.connect(func(): _show_main("duo" if mode == "duo" else "test"))
	t.start_requested.connect(func(values: Dictionary):
		test_values = values
		test_requested.emit(_last_device, values))
	_set_widget(t)
	_set_hints([[&"accept", "Ändern / Starten"], [&"back", "Zurück"]])


func _show_options() -> void:
	page = "options"
	var o = OptionsList.new()
	o.show_quit = true
	o.kind = _kind
	o.save_path = settings_path
	o.setup(settings)
	o.closed.connect(func(values: Dictionary):
		settings = values
		_show_main("options"))
	o.quit_requested.connect(func(values: Dictionary):
		settings = values
		_show_quit())
	_set_widget(o)
	_set_hints([[&"accept", "Ändern"], [&"back", "Speichern und zurück"]])


## Abspann „Mitwirkende“: läuft von selbst; A oder B führt zurück.
func _show_credits() -> void:
	page = "credits"
	var c = CreditsView.new()
	c.closed.connect(func(): _show_main("credits"))
	_set_widget(c)
	_set_hints([[&"up", "Blättern"], [&"back", "Zurück"]])


func _show_quit() -> void:
	page = "quit"
	var m = MenuList.new()
	m.custom_minimum_size = Vector2(420, 0)
	UITheme.menu_panel(m)
	m.setup("Spiel beenden?", [{"id": "no", "text": "Nein, weiterspielen"}, {"id": "yes", "text": "Ja, beenden"}])
	m.confirmed.connect(func(id):
		if id == "yes":
			quit_requested.emit()
		else:
			_show_options())
	m.cancelled.connect(_show_options)
	_set_widget(m)
	_set_hints([[&"accept", "Auswählen"], [&"back", "Zurück"]])


## Fußzeile mit Tastenbildern des zuletzt benutzten Geräts: [[cmd, Text], ...].
func _set_hints(pairs: Array) -> void:
	_hints.set_meta("pairs", pairs)
	for c in _hints.get_children():
		c.queue_free()
	for pair in pairs:
		_hints.add_child(ButtonGlyph.make(_kind, pair[0], 28.0))
		var l := Label.new()
		l.text = pair[1]
		l.add_theme_font_size_override("font_size", UITheme.fs(22))
		l.add_theme_color_override("font_color", UITheme.PARCHMENT)
		_hints.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(18, 0)
		_hints.add_child(gap)


## Maus: Knopf bzw. Zeile unter dem Zeiger markieren; ein Klick bestätigt sie.
func handle_pointer(pos: Vector2) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_widget):
		return
	if page != "main":
		if _widget.has_method("hover"):
			_claim(_widget.hover(pos))
		return
	for i in _buttons.size():
		if Pointer.over(_buttons[i], pos):
			if i != _index:
				_index = i
				for j in _buttons.size():
					_buttons[j].focused = j == _index
			InputRouter.claim_pointer()
			return


func _claim(cmd: StringName) -> void:
	if cmd != &"":
		InputRouter.claim_pointer(cmd)


func handle_pressed(device: int, cmd: StringName) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_widget):
		return
	_last_device = device
	var kind := InputRouter.device_kind(device)
	if kind != _kind:
		_kind = kind
		_set_hints(_hints.get_meta("pairs", []))
	if page != "main":
		_widget.handle(cmd)
		return
	match cmd:
		&"up", &"down":
			_index = wrapi(_index + (1 if cmd == &"down" else -1), 0, _buttons.size())
			for i in _buttons.size():
				_buttons[i].focused = i == _index
		&"accept", &"start":
			_buttons[_index].press()
			_on_main_choice(_buttons[_index].id)
