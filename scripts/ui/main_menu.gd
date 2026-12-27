extends Control
## Titel und Hauptmenü (Mattis 18.12.2026): Schriftzug, darunter Neues Spiel · Spiel laden (nur mit
## Spielständen) · Anleitung und in einer Zeile nebeneinander Optionen | Spiel beenden. Hoch/Runter wechselt
## die Zeile, Links/Rechts in der unteren Zeile zwischen Optionen und Spiel beenden.
## Neues Spiel öffnet zuerst die Modus-Auswahl (drei Karten, mode_cards.gd), dann die Tafel „Neues Spiel“
## (Controller- und Spielerzahl, new_game_setup.gd) bzw. die Aufbau-Tafel, dann die Lobby. Mitwirkende stehen in den Optionen. Testpartie nur mit Startargument --dev (test_setup.gd).
## Fokus startet auf „Neues Spiel“. Jeder Controller darf bedienen (vor dem Beitritt gehört noch kein Gerät
## zu einem Platz). Hintergrund (Insel, Holzrahmen) liefert main.gd; dieser Bildschirm ist durchsichtig.
## Hauptseite, „Online spielen“ und „Beenden?“ stehen links in einer festen Spalte, rechts daneben die Insel;
## große Tafeln (SIDE_PAGES nicht) stehen mittig vor unscharfer Insel – ab der Modus-Auswahl hinter „Neues Spiel“
## bleibt der Weg bis in die Lobby mittig (Karten, Tafel „Neues Spiel“, Lobby), die Insel wechselt nur einmal.

## Neues Spiel: Gerät, das „Weiter“ gedrückt hat, und {controllers, players} aus der Tafel „Neues Spiel“.
signal new_game_requested(device: int, plan: Dictionary)
signal tutorial_requested(device: int)
signal quit_requested
## Testpartie starten: Gerät, das „starten“ gedrückt hat, und die gewählten Werte (test_setup.gd).
signal test_requested(device: int, values: Dictionary)
## Spielstand laden (Platz 1..4): Auswahl unter „Spiel laden“.
signal load_requested(slot: int, device: int)
## Andere Seite: side = Menü steht links neben der scharfen Insel, sonst große Tafel in der Mitte.
signal layout_changed(side: bool)
## Online: Lobby als Host öffnen / mit einem Einladungscode beitreten.
## values: Modus und Brettgröße aus der Tafel „Online hosten“ (new_game_setup.gd, online = true).
signal online_host_requested(device: int, values: Dictionary)
signal online_join_requested(device: int, code: String)
## „Online fortsetzen“: gespeicherte Online-Partie wieder hosten (klassisch: Platz 1–4; Archipel: 0).
signal online_resume_requested(device: int, slot: int)

const WoodButton = preload("res://scripts/ui/wood_button.gd")
const MenuList = preload("res://scripts/ui/menu_list.gd")
const ModeCards = preload("res://scripts/ui/mode_cards.gd")
const OptionsList = preload("res://scripts/ui/options_list.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const Settings = preload("res://scripts/core/settings.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const TestSetup = preload("res://scripts/ui/test_setup.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const SaveSlotsView = preload("res://scripts/ui/save_slots_view.gd")
const CreditsView = preload("res://scripts/ui/credits_view.gd")
const AchievementsView = preload("res://scripts/ui/achievements_view.gd")
## „Neues Spiel“ braucht die Lobby (viel Code): übersetzt LateLoad nach dem ersten Bild im Hintergrund.
const LateLoad = preload("res://scripts/core/late_load.gd")
const CodeEntry = preload("res://scripts/ui/code_entry.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")
const BSave = preload("res://scripts/aufbau/b_save.gd")
const DSave = preload("res://scripts/dorf/d_save.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
## Browser: kein „Spiel beenden“, Online noch nicht, Hinweis bei privatem Fenster.
const WebEnv = preload("res://scripts/platform/web_env.gd")
const TouchScale = preload("res://scripts/ui/touch_scale.gd")

## Alle Einträge; „Fortsetzen“ (Mattis 24.12.2026: lädt die jüngste Partie direkt) und „Spiel laden“ nur mit Spielständen, „Testpartie“ nur mit --dev (items()). Der Aufbau steht als dritte Karte hinter „Neues Spiel“ (ModeCards), auch ohne --dev.
## Einträge mit "pair" stehen nebeneinander in der letzten Zeile.
const ITEMS: Array = [
	{"id": "continue", "text": "Fortsetzen"},
	{"id": "new", "text": "Neues Spiel"},
	{"id": "online", "text": "Online spielen"},
	{"id": "load", "text": "Spiel laden"},
	{"id": "tutorial", "text": "Anleitung"},
	{"id": "test", "text": "Testpartie"},
	{"id": "options", "text": "Optionen", "pair": true},
	{"id": "quit", "text": "Spiel beenden", "pair": true},
]
## Breite der Knopfspalte; die beiden Knöpfe der unteren Zeile teilen sie sich (mit Lücke für den Zeiger).
const COLUMN_W := 420.0
## Spielname im Kopf: Schriftgröße heute und die frühere (bestimmt die Höhe des Titelblocks).
const TITLE_SIZE := 64
const TITLE_OLD_SIZE := 72
const PAIR_GAP := 28.0
## Seiten in der linken Spalte und deren Lage (Pixel bei 720p).
const SIDE_PAGES := ["main", "quit", "online"]
const SIDE_LEFT := MenuList.SIDE_LEFT
const SIDE_W := MenuList.SIDE_W

var settings: Dictionary = Settings.defaults()
## Pfad für die Optionen; leer = nicht speichern (Tests).
var settings_path := Settings.PATH
## Zuletzt gewählte Werte der Testpartie (bleiben bis zum Beenden erhalten).
static var test_values: Dictionary = {}
## Zuletzt gewählt für den Aufbau (Nachbarn, Stufe, Volk).
static var dorf_values: Dictionary = {}
## Zuletzt gewählte Modus-Karte ("classic", "archipel", "aufbau"); leer = aus dem letzten Spielstart (last_game).
static var last_card := ""
## "main", "welcome" (erster Start), "mode" (Modus-Karten hinter „Neues Spiel“), "new", "options", "credits", "achievements", "test", "load", "overwrite", "overwrite_confirm" (Platz überschreiben?), "delete" (Spielstand löschen?), "key_reset" (Grundbelegung wiederherstellen?) oder "quit" (Sicherheitsfrage).
var page := "main"
## Markierter Knopf (Index in _buttons) und Zeilen aus Knopf-Indizes (untere Zeile: zwei Knöpfe).
var _index := 0
var _buttons: Array = []
var _rows: Array = []
var _title_box: VBoxContainer
var _center: CenterContainer
var _margin: MarginContainer
var _main_box: VBoxContainer
## Hülle um die Knopfliste: verkleinert sie, wenn sie samt Titel nicht ins Bild passt (UI-Größe 125 %).
var _main_fit: Container
var _widget: Control
var _hints: HBoxContainer
var _storage_note: Label
## Kasten unten rechts mit Speicherhinweis und Versionsnummer; Abstand zum Rand und größte Breite.
var _corner: VBoxContainer
var _version: Label
const CORNER_X := 48.0
const CORNER_W := 460.0
## Geräteart des zuletzt benutzten Geräts: bestimmt die Tastenbilder.
var _kind := "keyboard"
var _page_tween: Tween
var _last_device := InputRouter.KEYBOARD
## Sichtbare Einträge (beim Bauen aus ITEMS gefiltert).
var _items: Array = []


## Testpartie nur zum Entwickeln, mit dem Startargument --dev (Mattis 18.12.2026: nicht mehr automatisch im
## Debug-Build, denn Mattis startet aus dem Quellordner). force_dev schaltet sie in Tests ein,
## force_release aus.
static var force_dev := false
static var force_release := false
## „Online spielen“ im Hauptmenü zeigen.
static var online_enabled := true


static func dev_mode() -> bool:
	if force_release:
		return false
	return force_dev or "--dev" in OS.get_cmdline_user_args()


static func items() -> Array:
	var has_saves := SaveSlots.any()
	var dev := dev_mode()
	var resume := not continue_target().is_empty()
	return ITEMS.filter(func(it):
		if it.id == "continue":
			return resume
		if it.id == "test":
			return dev
		if it.id == "load":
			return has_saves
		if it.id == "online":
			return online_enabled or "--online" in OS.get_cmdline_user_args()
		if it.id == "quit":
			return not WebEnv.is_web()  # im Browser schließt man den Tab
		return true)


## Jüngste Partie am eigenen Tisch: {"slot": Platz 1–4} (klassisch), {"archipel": true} oder {"aufbau": true};
## leer = keine.
static func continue_target() -> Dictionary:
	var out := {}
	var best_t := -1
	if SaveSlots.enabled():
		for info in SaveSlots.read_all():
			if info.status == "ok" and int(info.saved_at) > best_t:
				best_t = int(info.saved_at)
				out = {"slot": int(info.slot)}
	if ASave.exists():
		var doc: Dictionary = ASave.read()
		if not doc.is_empty() and int(doc.get("saved_at", 0)) > best_t:
			best_t = int(doc.get("saved_at", 0))
			out = {"archipel": true}
	if BSave.exists():
		var bdoc: Dictionary = BSave.read()
		if not bdoc.is_empty() and int(bdoc.get("saved_at", 0)) > best_t:
			out = {"aufbau": true}
	return out


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.make_theme()
	var pads := InputRouter.connected_joypads()
	if not pads.is_empty():
		_kind = InputRouter.device_kind(int(pads[0]))
	_build_ui()
	if is_inside_tree() and not get_viewport().size_changed.is_connected(_refit):
		get_viewport().size_changed.connect(_refit, CONNECT_DEFERRED)
	if settings_path != "" and not settings.get("welcomed", true):
		_show_welcome()
	else:
		_show_main()
		_intro()
	InputRouter.pressed.connect(handle_pressed)
	InputRouter.pointer_moved.connect(handle_pointer)
	Crest.warm_up(self)
	GameCard.warm_up()


func _exit_tree() -> void:
	if InputRouter.pressed.is_connected(handle_pressed):
		InputRouter.pressed.disconnect(handle_pressed)
	if InputRouter.pointer_moved.is_connected(handle_pointer):
		InputRouter.pointer_moved.disconnect(handle_pointer)


func _notification(what: int) -> void:
	# Die Knopfliste des Hauptmenüs hängt aus, solange eine andere Tafel offen ist: dann selbst freigeben.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_main_fit) and _main_fit.get_parent() == null:
		_main_fit.free()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 64)
	margin.add_theme_constant_override("margin_top", int(margin_top()))
	margin.add_theme_constant_override("margin_bottom", int(margin_bottom()))
	add_child(margin)
	_margin = margin
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)

	_title_box = VBoxContainer.new()
	_title_box.add_theme_constant_override("separation", 2)
	root.add_child(_title_box)
	# Titel wie auf einer Karte (Kartentisch): Kopfornament darüber, Trenner darunter, kein dicker Umriss.
	# Der Block behält die Höhe des früheren Titels in 72, damit Knöpfe und Tafeln an ihrem Platz bleiben.
	var title := UITheme.title_label("Inselvölker", TITLE_SIZE)
	title.name = "Title"  # i18n: aus
	title.add_theme_constant_override("outline_size", 0)
	title.add_theme_constant_override("shadow_outline_size", 3)
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.custom_minimum_size.y = UITheme.font_title().get_height(TITLE_OLD_SIZE)
	title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	title.draw.connect(_draw_title_art.bind(title))
	_title_box.add_child(title)

	_center = CenterContainer.new()
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_center)

	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", UITheme.GAP_L)
	_main_fit = UITheme.fit_box(_main_box, Vector2.ZERO)
	_fill_buttons()

	var hint_row := CenterContainer.new()
	root.add_child(hint_row)
	# Unten rechts innerhalb des Rahmens, neben der Eckniete: Versionsnummer und darüber (Browser, privates Fenster) der
	# Speicherhinweis. Beide untereinander in einem Kasten außerhalb des Layouts: Sie verschieben nichts und können sich
	# nicht überschneiden; ihre Breite endet vor Knopfspalte und Tastenhinweisen (_place_corner).
	_corner = VBoxContainer.new()
	_corner.name = "Ecke"  # i18n: aus
	_corner.add_theme_constant_override("separation", 2)
	_corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_corner.offset_right = -CORNER_X
	_corner.offset_bottom = -22
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_corner)
	_storage_note = UITheme.label(WebEnv.storage_note(), "body", UITheme.PARCHMENT)
	_storage_note.name = "Speicherhinweis"  # i18n: aus
	_storage_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_version = UITheme.label(CreditsView.version_text(), "body", UITheme.PARCHMENT)
	_version.name = "Version"
	for l in [_storage_note, _version]:
		l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Weicher dunkler Saum: auch über dem hellen Strand der Insel lesbar.
		l.add_theme_color_override("font_outline_color", Color(UITheme.TUSCHE, 0.55))
		l.add_theme_constant_override("outline_size", 5)
		_corner.add_child(l)
	UITheme.fit_text(_version, UITheme.fs(UITheme.FS_SMALL))
	_hints = HBoxContainer.new()
	_hints.add_theme_constant_override("separation", UITheme.GAP_L)
	hint_row.add_child(_hints)
	_hints.resized.connect(_place_corner)


## Kopfornament über dem Spielnamen, Trenner darunter (Breiten wie im Entwurf, gemessen an der Titelbreite).
func _draw_title_art(title: Label) -> void:
	var font := title.get_theme_font("font")
	var fsz := title.get_theme_font_size("font_size")
	var tw := font.get_string_size(title.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var cx := title.size.x * 0.5
	var bottom := title.size.y - font.get_descent(fsz)
	var cap_top := bottom - fsz * 0.72
	var ow := roundf(tw * 0.54)
	var orn := KtArt.head_ornament(ow)
	var oh := roundf(ow * 44.0 / 260.0)
	KtArt.draw(title, orn, Rect2(cx - ow * 0.5, cap_top - oh - 8.0, ow, oh))
	var dw := roundf(tw * 1.02)
	var div := KtArt.divider(dw)
	KtArt.draw(title, div, Rect2(cx - dw * 0.5, bottom + 12.0, dw, 13.33))


## Rand und Tastenhinweise nach Finger (mit Finger auf kleinem Bild schmaler Rand, 44 Punkte hohe Hinweise).
func _apply_frame() -> void:
	if _hints != null:
		_hints.custom_minimum_size.y = TouchScale.pitch_px(get_tree().root if is_inside_tree() else null) if TouchScale.finger() else 0.0
	if _margin != null:
		_margin.add_theme_constant_override("margin_top", int(margin_top()))
		_margin.add_theme_constant_override("margin_bottom", int(margin_bottom()))


## Neue Bildgröße (Fenster, Handy gedreht): die offene Tafel neu auf den Platz einpassen, wie beim Öffnen.
func _refit() -> void:
	if not is_inside_tree() or not is_instance_valid(_widget):
		return
	_apply_frame()
	_place_corner()
	var room := page_room()
	if _widget.has_method("fit_room"):
		_widget.fit_room(room)
	var p := _widget.get_parent()
	if p != null and p.has_method("factor"):
		p.max_size = room


func _set_widget(w: Control) -> void:
	_apply_frame()
	# Die Optionen sind die höchste Tafel (eigene Überschrift „Optionen“): dort entfällt der Titelblock,
	# damit Tafel und Fußzeile auch bei 1280×720 ganz im Bild bleiben.
	if _title_box != null:
		# Handy mit Finger (UI-Größe angehoben): Einstellungs- und Spielstandtafeln ohne Titelblock, sonst würden ihre Tafeln
		# unter dem großen Titel kleiner als ohne Anhebung.
		var phone_pages := ["mode", "new", "host", "load", "test", "dorf"] if TouchScale.raised else []
		_title_box.visible = page not in ["options", "credits", "achievements", "join"] + phone_pages
	_place_column()
	_place_corner()
	if is_instance_valid(_widget) and _widget != w:
		if _widget == _main_box:
			_center.remove_child(_main_fit)
		elif _widget.get_parent() != null and _widget.get_parent().has_method("factor"):
			_widget.get_parent().queue_free()
		else:
			_widget.queue_free()
	_widget = w
	var room := page_room()
	if w.has_method("fit_room"):
		w.fit_room(room)
	var shown := w
	if w.get_parent() == null:
		# Jede Tafel passt ganz ins Bild: was größer ist als der Platz (UI-Größe 125 %), wird verkleinert.
		shown = UITheme.fit_box(w, room)
		_center.add_child(shown)
	elif w.get_parent().has_method("factor"):
		shown = w.get_parent()
		shown.max_size = room
		if shown.get_parent() == null:
			_center.add_child(shown)
	_animate_in(shown)


## Platz für eine Tafel ohne Titelblock: Bild minus Ränder und Tastenzeile (bei UI-Größe 125 % nur 1024×576).
func page_room() -> Vector2:
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	var hints := maxf(_hints.get_combined_minimum_size().y, UITheme.KEY_GLYPH_LARGE + 4.0) if _hints != null else 44.0
	var title := (_title_box.get_combined_minimum_size().y + 6.0) if _title_box != null and _title_box.visible else 0.0
	return Vector2(vp.x - 128.0, vp.y - margin_top() - margin_bottom() - 6.0 - hints - title)


## Rand über und unter den Tafeln: am PC 40 und 36; mit Finger auf kleinem Bild schmal, damit Tafeln mit 44 Punkte
## hohen Zeilen ohne Verkleinern ins Bild passen.
func margin_top() -> float:
	return 4.0 if TouchScale.finger() else 40.0


func margin_bottom() -> float:
	return 4.0 if TouchScale.finger() else 36.0


## Steht die aktuelle Seite links neben der Insel?
func is_side() -> bool:
	return page in SIDE_PAGES


## Linke Spalte oder ganze Breite, je nach Seite.
func _place_column() -> void:
	var side := is_side()
	_margin.anchor_right = 0.0 if side else 1.0
	_margin.offset_left = SIDE_LEFT if side else 0.0
	_margin.offset_right = SIDE_LEFT + SIDE_W if side else 0.0
	for m in ["margin_left", "margin_right"]:
		_margin.add_theme_constant_override(m, 0 if side else 64)
	layout_changed.emit(side)


## Neue Tafel: blendet in T_STD ein (wie die Pause, UITheme.fade_in). Lage und Größe bleiben fest; Eingaben gehen sofort.
## Der Browser hat gemeldet, dass Spielstände hier nicht bleiben (main.gd reicht das Signal von WebEnv durch).
func refresh_storage_note() -> void:
	if is_instance_valid(_storage_note):
		_storage_note.text = WebEnv.storage_note()
		_place_corner()


## Breite der Ecke unten rechts: bis vor die linke Spalte (Hauptmenü, Online), auf den mittigen Tafeln bis vor die
## Tastenhinweise. Der Speicherhinweis steht nur neben der linken Spalte, dort ist rechts nichts anderes.
func _place_corner() -> void:
	if not is_instance_valid(_corner) or _hints == null:
		return
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	var side := is_side()
	var from := SIDE_LEFT + SIDE_W if side else (vp.x + _hints.get_combined_minimum_size().x) * 0.5
	_corner.offset_left = -CORNER_X - clampf(vp.x - CORNER_X - from - 16.0, 0.0, CORNER_W)
	_corner.offset_right = -CORNER_X
	_storage_note.visible = side and _storage_note.text != ""


func _animate_in(w: Control) -> void:
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	if not is_inside_tree():
		return
	_page_tween = UITheme.fade_in(w)


## Auftritt beim Start: Der Schriftzug blendet auf, die Knöpfe folgen kurz nacheinander von oben nach unten.
## Nur Deckkraft – Lage und Größe stehen von Anfang an fest, Eingaben gehen sofort. Nicht bei „Bewegung reduzieren“.
const INTRO_STEP := 0.045


func _intro() -> void:
	if not is_inside_tree() or bool(settings.get("reduce_motion", false)):
		return
	_title_box.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_box, "modulate:a", 1.0, UITheme.T_SLOW)
	for i in _buttons.size():
		var b: Control = _buttons[i]
		b.modulate.a = 0.0
		tw.tween_property(b, "modulate:a", 1.0, UITheme.T_STD).set_delay(UITheme.T_STD + INTRO_STEP * _row_of(i))


## Zeile des Knopfs i (die beiden Knöpfe der Paarzeile kommen zusammen).
func _row_of(i: int) -> int:
	for r in _rows.size():
		if _rows[r].has(i):
			return r
	return 0


func _show_main(select := "") -> void:
	page = "main"
	var sel := 0
	for i in _items.size():
		if _items[i].id == select:
			sel = i
	_focus(sel)
	_set_widget(_main_box)
	_title_box.modulate.a = 1.0
	_set_hints([[&"accept", "Auswählen"]] + ([[&"back", "Beenden"]] if _can_quit() else []))


## „Spiel beenden“ steht im Menü (nicht im Browser).
func _can_quit() -> bool:
	return _items.any(func(it): return it.id == "quit")


func _on_main_choice(id: String) -> void:
	match id:
		"continue":
			var target := continue_target()
			if target.has("slot"):
				load_requested.emit(int(target.slot), _last_device)
			elif target.has("archipel"):
				new_game_requested.emit(_last_device, {"mode": "archipel_load"})
			elif target.has("aufbau"):
				new_game_requested.emit(_last_device, {"mode": "aufbau_load"})
			else:
				_rebuild_main()
		"new":
			_show_modes()
		"online":
			_show_online()
		"quit":
			_show_quit()
		"tutorial":
			tutorial_requested.emit(_last_device)
		"options":
			_show_options()
		"test":
			_show_test()
		"load":
			_show_load()


## Einmalig beim ersten Start (ohne Optionsdatei): Anleitung oder gleich losspielen. Jede Antwort, auch
## Zurück, wird sofort gemerkt.
func _show_welcome() -> void:
	page = "welcome"
	var m = MenuList.dialog()
	m.setup("Zum ersten Mal hier?", [
		{"id": "tutorial", "text": "Anleitung", "hint": "Eine Runde zum Ausprobieren, Schritt für Schritt."},
		{"id": "new", "text": "Losspielen", "hint": "Die Anleitung findest du später im Hauptmenü."}])
	m.confirmed.connect(func(id):
		_welcome_done()
		_show_main(id)
		_on_main_choice(id))
	m.cancelled.connect(func():
		_welcome_done()
		_show_main())
	_set_widget(m)
	_set_hints([[&"accept", "Auswählen"], [&"back", "Hauptmenü"]])


func _welcome_done() -> void:
	settings["welcomed"] = true
	if settings_path != "":
		Settings.save_settings(settings, settings_path)


## „Spiel laden“: vier Karten; A lädt, X löscht (mit Sicherheitsfrage). select = markierter Platz (0 = jüngster).
func _show_load(select := 0) -> void:
	page = "load"
	var v = SaveSlotsView.new()
	# Auswahl auf dem jüngsten Spielstand (ersetzt das frühere „Fortsetzen“).
	v.setup("load", select if select > 0 else SaveSlots.latest())
	v.chosen.connect(func(slot: int): load_requested.emit(slot, _last_device))
	v.delete_requested.connect(func(slot: int): _ask_delete(slot, _show_load))
	v.closed.connect(func(): _rebuild_main("load"))
	_set_widget(v)
	v.hints_changed.connect(_set_hints)
	_set_hints(v.key_hints())


## Neue Partie, aber alle 4 Plätze belegt: Platz zum Überschreiben wählen (mit Rückfrage).
func show_overwrite(on_chosen: Callable, select := 0) -> void:
	page = "overwrite"
	var v = SaveSlotsView.new()
	v.setup("overwrite", select)
	v.overwrite_requested.connect(func(slot: int): _ask_overwrite(slot, on_chosen))
	v.delete_requested.connect(func(slot: int): _ask_delete(slot, func(s: int): show_overwrite(on_chosen, s)))
	v.closed.connect(func(): _rebuild_main())
	_set_widget(v)
	v.hints_changed.connect(_set_hints)
	_set_hints(v.key_hints())


## Knöpfe neu aufbauen (Spielstände können gelöscht worden sein), dann Hauptseite.
func _rebuild_main(select := "") -> void:
	for c in _main_box.get_children():
		_main_box.remove_child(c)
		c.queue_free()
	_buttons.clear()
	_rows.clear()
	_fill_buttons()
	_show_main(select)


## Knöpfe in _main_box anlegen: je Eintrag eine Zeile, Einträge mit "pair" zusammen in einer Zeile.
func _fill_buttons() -> void:
	_items = items()
	var pair_row: HBoxContainer = null
	# Ein einzelner Eintrag der Paarzeile (Browser: „Optionen“ ohne „Spiel beenden“) bekommt die ganze Breite.
	var pairs := _items.filter(func(it): return it.get("pair", false)).size()
	for it in _items:
		var b = WoodButton.new()
		b.setup(it.id, it.text)
		_buttons.append(b)
		if it.get("pair", false) and pairs > 1:
			if pair_row == null:
				pair_row = HBoxContainer.new()
				pair_row.name = "pair_row"
				pair_row.add_theme_constant_override("separation", int(PAIR_GAP))
				_main_box.add_child(pair_row)
				_rows.append([])
			b.custom_minimum_size.x = (COLUMN_W - PAIR_GAP) * 0.5
			pair_row.add_child(b)
			_rows[-1].append(_buttons.size() - 1)
		else:
			b.custom_minimum_size.x = COLUMN_W
			_main_box.add_child(b)
			_rows.append([_buttons.size() - 1])


## Zeile und Spalte des markierten Knopfs.
func _row_col() -> Vector2i:
	for r in _rows.size():
		var c: int = _rows[r].find(_index)
		if c >= 0:
			return Vector2i(r, c)
	return Vector2i.ZERO


func _focus(i: int) -> void:
	_index = i
	for j in _buttons.size():
		_buttons[j].focused = j == _index


## Neues Spiel (Mattis 25.12.2026): zuerst die Modus-Auswahl als drei Karten – Klassisch, Archipel, Aufbau
## (Vorschau). Die zuletzt gespielte ist vorgewählt; A führt zur Tafel „Neues Spiel“ bzw. zur Aufbau-Tafel.
func _show_modes(select := "") -> void:
	page = "mode"
	var setup_script = LateLoad.script(LateLoad.NEW_GAME)
	setup_script.recall(settings.get("last_game", {}))
	var m = ModeCards.new()
	if select == "":
		select = last_card if last_card != "" else str(setup_script.last_mode)
	m.select(select)
	m.chosen.connect(func(id: String):
		last_card = id
		if id == "aufbau":
			# Dritter Modus als Vorschau: ein Dorf in Bodenperspektive (scripts/dorf).
			_show_dorf()
		else:
			setup_script.last_mode = id
			_show_new())
	m.closed.connect(func(): _show_main("new"))
	_set_widget(m)
	_set_hints([[&"accept", "Auswählen"], [&"back", "Zurück"]])


## Tafel „Neues Spiel“ (nach der Modus-Karte): Controller- und Spielerzahl wählen, dann weiter in die Lobby.
func _show_new() -> void:
	page = "new"
	var t = LateLoad.script(LateLoad.NEW_GAME).new()
	t.aufbau_choice = dev_mode()
	t.recall(settings.get("last_game", {}))
	t.setup(InputRouter.connected_joypads().size(), str(settings.get("board", "standard")))
	t.closed.connect(func(): _show_modes(str(t.mode) if str(t.mode) in ["classic", "aufbau"] else "archipel"))
	t.start_requested.connect(func(values: Dictionary):
		_keep_last_game(t)
		new_game_requested.emit(_last_device, values))
	_set_widget(t)
	_set_hints([[&"accept", "Ändern / Weiter"], [&"back", "Zurück"]])


## Wahl aus „Neues Spiel“ / „Online hosten“ dauerhaft merken: Beim nächsten Start steht die Tafel wieder so.
func _keep_last_game(setup_panel) -> void:
	settings["last_game"] = setup_panel.remembered()
	if settings_path != "":
		Settings.save_settings(settings, settings_path)


## Online spielen: hosten oder mit einem Einladungscode beitreten.
func _show_online(select := "") -> void:
	page = "online"
	var m = MenuList.dialog()
	if WebEnv.is_web():
		# Im Browser gibt es die heutige Verbindung (UDP, Fäden) nicht: klar sagen statt still zurückzufallen.
		m.setup("Online spielen", [{"id": "back", "text": "Zurück",
			"hint": "Online geht im Browser noch nicht. In der Windows-Version kannst du schon online spielen."}])
		m.confirmed.connect(func(_id): _show_main("online"))
		m.cancelled.connect(func(): _show_main("online"))
		_set_widget(m)
		_set_hints([[&"accept", "Auswählen"], [&"back", "Zurück"]])
		return
	# Zurück wie in jeder Tafel über B/Esc/Rechtsklick oder die Fußzeile (keine eigene Zeile).
	var entries: Array = [{"id": "host", "text": "Online hosten"}]
	if not resumable().is_empty():
		entries.append({"id": "resume", "text": "Online fortsetzen"})
	entries.append({"id": "join", "text": "Online beitreten"})
	m.setup("Online spielen", entries)
	if select != "":
		m.select(select)
	m.confirmed.connect(func(id):
		if id == "host":
			_show_host()
		elif id == "resume":
			_show_resume()
		else:
			show_join())
	m.cancelled.connect(func(): _show_main("online"))
	_set_widget(m)
	_set_hints([[&"accept", "Auswählen"], [&"back", "Zurück"]])


## Spielstände, die sich online fortsetzen lassen: Plätze 1–4 mit Online-Mitspielern, 0 = Archipel online.
static func resumable() -> Array:
	var out: Array = []
	for info in SaveSlots.read_all():
		if info.status == "ok" and bool(info.meta.get("online", false)):
			out.append(int(info.slot))
	if ASave.exists(true) and _archipel_online(ASave.read(true)):
		out.append(0)
	return out


static func _archipel_online(doc: Dictionary) -> bool:
	for st in doc.get("seats", []):
		if st is Dictionary and bool(st.get("online", false)) and not bool(st.get("bot", false)):
			return true
	return false


## Online fortsetzen: klassisch aus den Spielständen wählen, Archipel direkt; gibt es beides, erst den Modus.
func _show_resume(pick := "") -> void:
	var slots := resumable()
	var classic := slots.filter(func(n): return n > 0)
	var archipel := slots.has(0)
	if pick == "" and archipel and not classic.is_empty():
		page = "resume"
		var m = MenuList.dialog()
		m.setup("Online fortsetzen", [{"id": "classic", "text": "Klassisch"}, {"id": "archipel", "text": "Archipel"}])
		m.confirmed.connect(func(id): _show_resume(id))
		m.cancelled.connect(func(): _show_online("resume"))
		_set_widget(m)
		_set_hints([[&"accept", "Auswählen"], [&"back", "Zurück"]])
		return
	if pick == "archipel" or classic.is_empty():
		online_resume_requested.emit(_last_device, 0)
		return
	page = "resume"
	var v = SaveSlotsView.new()
	v.only_online = true
	v.setup("load", int(classic[0]))
	v.chosen.connect(func(slot: int): online_resume_requested.emit(_last_device, slot))
	v.closed.connect(func(): _show_online("resume"))
	_set_widget(v)
	v.hints_changed.connect(_set_hints)
	_set_hints(v.key_hints())


## Online hosten: erst Modus und Brettgröße wählen (dieselbe Tafel wie „Neues Spiel“), dann die Lobby.
func _show_host() -> void:
	page = "host"
	var t = LateLoad.script(LateLoad.NEW_GAME).new()
	t.online = true
	t.aufbau_choice = dev_mode()
	t.recall(settings.get("last_game", {}))
	t.setup(1, str(settings.get("board", "standard")))
	t.closed.connect(func(): _show_online("host"))
	t.start_requested.connect(func(values: Dictionary):
		_keep_last_game(t)
		online_host_requested.emit(_last_device, values))
	_set_widget(t)
	_set_hints([[&"accept", "Ändern / Weiter"], [&"back", "Zurück"]])


## Code-Eingabe für „Online beitreten“; note = Meldung (z. B. warum der letzte Versuch scheiterte).
func show_join(code := "", note := "") -> void:
	page = "join"
	var e = CodeEntry.new()
	e.text = code
	if code == "" and note == "":
		# Kopierter Code (aus dem Chat) steht schon da; sonst nach einem Neustart der Code vom letzten Mal.
		# Verbinden genügt, Tippen ersetzt ihn.
		e.text = CodeEntry.clipboard_code()
		if e.text == "" and online_enabled:
			e.text = str(LateLoad.script(LateLoad.ONLINE).last_room())
		e.suggested = e.text != ""
	e.closed.connect(func(): _show_online("join"))
	e.done.connect(func(c: String): online_join_requested.emit(_last_device, c))
	_set_widget(e)
	if note != "":
		e.set_note(note)
	# Echte Tastatur: X und Y tippen dort Buchstaben, Enter verbindet – eigene Hinweise (dritter Eintrag).
	_set_hints([[&"accept", "Taste", null], [&"x", "Löschen", [&"backspace", "Löschen"]],
		[&"y", "Einfügen", [&"paste", "Einfügen"]], [&"start", "Verbinden", [&"enter", "Verbinden"]], [&"back", "Zurück"]])


## Meldung in der offenen Code-Eingabe (z. B. „Verbinde …“).
func join_note(note: String, warn := true) -> void:
	if page == "join" and is_instance_valid(_widget) and _widget.has_method("set_note"):
		_widget.set_note(note, warn)


## Aufbau (hinter der Modus-Karte): Nachbarn (Computer-Dörfer), ihre Stufe, eigenes Volk; liegt ein Dorf im Spielstand, steht „Dorf
## fortsetzen“ oben und ist vorgewählt.
func _show_dorf() -> void:
	page = "dorf"
	var t = TestSetup.new()
	t.kind = "dorf"
	t.can_resume = DSave.exists()
	var start := dorf_values.duplicate()
	start["speed"] = str(settings.get("bot_speed", "normal"))
	t.setup(start)
	t.closed.connect(func(): _show_modes("aufbau"))
	t.start_requested.connect(func(values: Dictionary):
		dorf_values = values.duplicate()
		dorf_values.erase("fresh")
		values["mode"] = "dorf"
		values["board"] = "standard"
		values["name"] = str(test_values.get("name", ""))
		test_requested.emit(_last_device, values))
	_set_widget(t)
	_set_hints([[&"accept", "Ändern / Starten"], [&"back", "Zurück"]])


## Testpartie-Tafel (nur mit --dev).
func _show_test() -> void:
	page = "test"
	var t = TestSetup.new()
	t.setup(test_values.duplicate())
	t.closed.connect(func(): _show_main("test"))
	t.start_requested.connect(func(values: Dictionary):
		test_values = values
		test_requested.emit(_last_device, values))
	_set_widget(t)
	_set_hints([[&"accept", "Ändern / Starten"], [&"back", "Zurück"]])


func _show_options(select := "", reset_keys := false) -> void:
	page = "options"
	var o = OptionsList.new()
	o.show_credits = true
	o.kind = _kind
	o.save_path = settings_path
	o.setup(settings)
	if select == "key_reset":
		o.show_keys()
		if reset_keys:
			o.reset_keys()
			settings = o.values.duplicate()
	elif select != "":
		o._index = maxi(0, o.rows.find(select))
		o._render()
	o.key_reset_requested.connect(func(values: Dictionary):
		settings = values
		_ask_key_reset())
	o.closed.connect(func(values: Dictionary):
		settings = values
		_show_main("options"))
	o.credits_requested.connect(func(values: Dictionary):
		settings = values
		_show_credits())
	o.achievements_requested.connect(func(values: Dictionary):
		settings = values
		_show_achievements())
	_set_widget(o)
	_set_hints([[&"accept", "Ändern"], [&"back", "Speichern und zurück"]])


## Abspann „Mitwirkende“ (aus den Optionen): läuft von selbst; A oder B führt zurück in die Optionen.
func _show_credits() -> void:
	page = "credits"
	var c = CreditsView.new()
	c.closed.connect(func(): _show_options("credits"))
	_set_widget(c)
	_set_hints([[&"up", "Blättern"], [&"back", "Zurück"]])


## „Erfolge & Statistik“ (aus den Optionen); A oder B führt zurück in die Optionen.
func _show_achievements() -> void:
	page = "achievements"
	var v = AchievementsView.new()
	v.closed.connect(func(): _show_options("achievements"))
	_set_widget(v)
	v.hints_changed.connect(_set_hints)
	_set_hints(v.key_hints())


## Sicherheitsfrage vor dem Löschen eines Spielstands; „Nein“ steht vorn und ist gewählt, damit ein schneller
## Doppeldruck (X, A) oder ein Klick nichts löscht. back(slot) führt zurück zu den Karten.
func _ask_delete(slot: int, back: Callable) -> void:
	page = "delete"
	var m = MenuList.dialog(_kind)
	m.setup(tr("Platz %d wirklich löschen?") % slot, [{"id": "no", "text": "Nein, behalten"}, {"id": "yes", "text": "Ja, löschen", "role": "nein"}])
	m.confirmed.connect(func(id):
		if id == "yes":
			SaveSlots.delete(slot)
			Audio.play("leave", -6.0)
		back.call(slot))
	m.cancelled.connect(func(): back.call(slot))
	_set_widget(m)
	_set_hints([[&"accept", "Auswählen"], [&"back", "Zurück"]])


## Sicherheitsfrage vor dem Überschreiben eines Platzes mit der neuen Partie; wie beim Löschen steht „Nein“ vorn
## und ist gewählt (schnelles A, A überschreibt nichts). Nein und B führen zurück zu den Karten.
func _ask_overwrite(slot: int, on_chosen: Callable) -> void:
	page = "overwrite_confirm"
	var m = MenuList.dialog(_kind)
	m.setup(tr("Platz %d wirklich überschreiben?") % slot, [{"id": "no", "text": "Nein, behalten"}, {"id": "yes", "text": "Ja, überschreiben", "role": "nein"}])
	m.confirmed.connect(func(id):
		if id == "yes":
			on_chosen.call(slot)
		else:
			show_overwrite(on_chosen, slot))
	m.cancelled.connect(func(): show_overwrite(on_chosen, slot))
	_set_widget(m)
	_set_hints([[&"accept", "Auswählen"], [&"back", "Zurück"]])


## Sicherheitsfrage vor „Grundbelegung wiederherstellen“ (wie Löschen): „Nein“ vorn und gewählt; beide Antworten
## und B führen zurück auf die Seite Tastenbelegung.
func _ask_key_reset() -> void:
	page = "key_reset"
	var m = MenuList.dialog(_kind)
	m.setup(tr("Alle Tasten auf die Grundbelegung zurücksetzen?"), [{"id": "no", "text": "Nein, behalten"}, {"id": "yes", "text": "Ja, zurücksetzen", "role": "nein"}])
	m.confirmed.connect(func(id): _show_options("key_reset", id == "yes"))
	m.cancelled.connect(func(): _show_options("key_reset"))
	_set_widget(m)
	_set_hints([[&"accept", "Auswählen"], [&"back", "Zurück"]])


## back_to = Knopf, der danach wieder markiert ist (Zurück auf der Hauptseite merkt sich, wo man stand).
func _show_quit(back_to := "quit") -> void:
	page = "quit"
	var m = MenuList.dialog(_kind)
	m.setup("Spiel beenden?", [{"id": "no", "text": "Nein, weiterspielen"}, {"id": "yes", "text": "Ja, beenden", "role": "nein"}])
	m.confirmed.connect(func(id):
		if id == "yes":
			quit_requested.emit()
		else:
			_show_main(back_to))
	m.cancelled.connect(func(): _show_main(back_to))
	_set_widget(m)
	_set_hints([[&"accept", "Auswählen"], [&"back", "Zurück"]])


## Fußzeile mit Tastenbildern des zuletzt benutzten Geräts: [[cmd, Text], ...] (KeyHints.fill_pairs, wie in der Pause).
func _set_hints(pairs: Array) -> void:
	KeyHints.fill_pairs(_hints, _kind, pairs)


## Maus: Knopf bzw. Zeile unter dem Zeiger markieren; ein Klick bestätigt sie.
func handle_pointer(pos: Vector2) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_widget):
		return
	# Tasten der Fußzeile sind anklickbar (etwa „Zurück“): gilt vor der Tafel darüber.
	var key := KeyHints.hover(_hints, pos)
	if key != &"":
		_claim(key)
		return
	if page != "main":
		if _widget.has_method("hover"):
			_claim(_widget.hover(pos))
		return
	for i in _buttons.size():
		if Pointer.over(_buttons[i], pos):
			if i != _index:
				_focus(i)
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
			# Zeilenweise; in der Paarzeile bleibt die Spalte, darüber gibt es nur eine.
			var rc := _row_col()
			var r := wrapi(rc.x + (1 if cmd == &"down" else -1), 0, _rows.size())
			var row: Array = _rows[r]
			_focus(row[mini(rc.y, row.size() - 1)])
		&"left", &"right":
			var rc := _row_col()
			var row: Array = _rows[rc.x]
			if row.size() > 1:
				_focus(row[wrapi(rc.y + (1 if cmd == &"right" else -1), 0, row.size())])
		&"accept", &"start":
			_buttons[_index].press()
			_on_main_choice(_buttons[_index].id)
		&"back":
			# Zurück geht überall eine Seite zurück; auf der ersten Seite fragt es, ob das Spiel enden soll
			# („Nein“ ist gewählt, ein zweites Zurück schließt die Frage wieder).
			if _can_quit():
				_show_quit(_buttons[_index].id)
