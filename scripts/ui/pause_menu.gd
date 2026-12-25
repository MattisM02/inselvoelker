extends Control
## Pausemenü über dem Spiel: Weiter, Regeln kurz, Verlauf, Optionen, Speichern (wenn möglich), Aufgeben (K-06,
## mit Bestätigung; bei mehreren Spielern an diesem Gerät erst wählen, wer), Neu starten (gleiche Einstellungen),
## Zurück zum Hauptmenü und Spiel beenden (zum Desktop), alle mit Sicherheitsfrage, „Nein“ vorgewählt.
## Bedienung nur über handle(cmd); + (start) oder B auf der ersten Seite schließt es.
## Lage wie im Hauptmenü (DESIGN.md): Listen und Sicherheitsfragen stehen links in derselben Spalte wie die
## Hauptmenü-Seiten, rechts bleibt das Brett unter leichterer Abdunkelung sichtbar; große Tafeln (Regeln,
## Optionen) stehen mittig vor voller Abdunkelung. Fußzeile mit Tastenhinweisen wie im Hauptmenü.

signal resumed
signal quit_confirmed
## „Neu starten“ bestätigt: dieselbe Partie mit denselben Plätzen und Einstellungen von vorn.
signal restart_confirmed
## „Spiel beenden“ bestätigt: der Spielbildschirm speichert (wenn möglich) und schließt das Programm.
signal exit_confirmed
## „Aufgeben“ bestätigt: Platz seat gibt auf (der Spielbildschirm lässt den Computer weiterspielen).
signal resign_confirmed(seat: int)
## „Spieler verlässt – ohne ihn weiter“: Platz seat scheidet aus, seine Figuren bleiben, die Karten gehen zurück.
signal leave_confirmed(seat: int)
signal save_requested
## „Verlauf“ gewählt: der Spielbildschirm schließt die Pause und zeigt den Verlauf der Ereignisse.
signal history_requested
## Optionen geschlossen (schon gespeichert): neue Werte zum Anwenden im Spiel.
signal options_changed(values: Dictionary)

const MenuList = preload("res://scripts/ui/menu_list.gd")
const OptionsList = preload("res://scripts/ui/options_list.gd")
const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const WebEnv = preload("res://scripts/platform/web_env.gd")

## Breite des Regeltexts und größte Höhe der ganzen Tafel bei 1280 × 720.
const RULES_W := 1000.0
const RULES_H := 590.0
## Seiten in der linken Spalte: keine mehr. Die Pause steht immer mittig im Bild (Mattis 24.12.2026).
const SIDE_PAGES: Array = []
## Deckkraft der Abdunkelung am rechten Rand neben der Spalte (links volle SCRIM).
const SIDE_SCRIM_RIGHT := 0.45

## "main", "rules", "options" oder "confirm"
var page := "main"
## Aktuelle Optionen (wie im Hauptmenü) und Speicherort; leerer Pfad = nicht speichern (Tests).
var settings: Dictionary = {}
var settings_path := ""
## Wer pausiert hat (Anzeige im Titel), z. B. "Handelsliga".
var owner_name := ""
## Controller-Typ des Geräts, das pausiert hat (Beschriftung der Hinweise).
var kind := "generic"
## Spielkonfiguration für die Baukosten in der Regelübersicht (leer = Standardtext).
var cfg: Dictionary = {}
## Text der Sicherheitsfrage beim Verlassen.
var quit_question := "Partie wirklich verlassen? Der Spielstand geht verloren."
## Speichern anbieten (Partie hat einen Speicherplatz).
var can_save := false
## „Neu starten“ anbieten (am eigenen Tisch; online nicht).
var can_restart := false
## Text der Sicherheitsfrage vor „Spiel beenden“.
var exit_question := "Spiel beenden?"
## Testmodus Archipel: eigener Regeltext statt der Regeln des heutigen Spiels; dort gibt es keinen Verlauf.
var rules_override := ""
var show_history := true
## Wer an diesem Gerät aufgeben kann: [{"seat": Platz, "name": Anzeigename}]; leer = kein „Aufgeben“.
var resign_seats: Array = []
## Folge des Aufgebens in der Sicherheitsfrage (z. B. „Der Computer spielt den Platz weiter.“).
var resign_note := "Der Computer spielt den Platz weiter."
## Lokale Partie mit weiteren Menschen: statt Ja/Nein die Wahl Pausieren / Computer übernimmt / ohne ihn weiter.
var leave_choice := false
## Platz -> Grund, warum „ohne ihn weiter“ gerade nicht geht ("" = geht). Leer: Möglichkeit fehlt.
var leave_block := Callable()
## Rückmeldung nach dem Speichern (steht als Hinweis unter „Speichern“).
var _saved_text := ""
var _center: CenterContainer
var _margin: MarginContainer
var _hints: HBoxContainer
var _dim: ColorRect
var _dim_side: TextureRect
var _widget: Control
## Einpass-Hülle um _widget (UITheme.fit_box).
var _fit: Container


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.make_theme()
	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = UITheme.SCRIM
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	# Neben der Spalte: links volle Abdunkelung, nach rechts leichter, damit das Brett zu sehen bleibt.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, (MenuList.SIDE_LEFT + MenuList.SIDE_W) / 1280.0, 1.0])
	g.colors = PackedColorArray([UITheme.SCRIM, UITheme.SCRIM, Color(UITheme.SCRIM, SIDE_SCRIM_RIGHT)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	_dim_side = TextureRect.new()
	_dim_side.texture = gt
	_dim_side.stretch_mode = TextureRect.STRETCH_SCALE
	_dim_side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dim_side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim_side)
	# Ränder wie im Hauptmenü (oben 40, unten 36); die Tastenzeile steht unten unter der Tafel.
	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_top", 40)
	_margin.add_theme_constant_override("margin_bottom", 36)
	add_child(_margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	_margin.add_child(root)
	_center = CenterContainer.new()
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_center)
	var hint_row := CenterContainer.new()
	_hint_row = hint_row
	# Mit Finger auf kleinem Bild 44 Punkte hoch (Tippen auf „Weiter“ / „Zurück“), am PC wie bisher.
	hint_row.custom_minimum_size.y = maxf(UITheme.KEY_GLYPH_LARGE + 4.0, load("res://scripts/ui/touch_scale.gd").pitch_px((Engine.get_main_loop() as SceneTree).root))
	root.add_child(hint_row)
	# Unten liegen Hand und Aktionsleiste: die Tastenzeile bekommt eine eigene Holzleiste, sonst steht sie
	# mitten auf den Münzen und Kacheln des Spiels.
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.PANEL_BORDER, UITheme.WOOD_DARK, UITheme.BORDER, UITheme.R_L, Vector2(UITheme.GAP_XL, 2)))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_row.add_child(plate)
	_hints = HBoxContainer.new()
	_hints.add_theme_constant_override("separation", UITheme.GAP_L)
	plate.add_child(_hints)
	show_main()


func _ready() -> void:
	# Öffnen blendet wie ein Seitenwechsel im Hauptmenü ein.
	UITheme.fade_in(self)
	_fit_margins()


## Ränder oben 40 und unten 36 wie im Hauptmenü; ist die Tafel dafür zu hoch (Englisch, Schrift 130 % bei UI 125 %:
## sieben Zeilen), werden die Ränder schmaler, bevor die Tastenzeile aus dem Bild ragt.
func _fit_margins() -> void:
	if not is_inside_tree():
		return
	var root: Control = _margin.get_child(0)
	if is_instance_valid(_fit):
		_fit.max_size = Vector2.ZERO
	var need := root.get_combined_minimum_size().y
	var spare := get_viewport().get_visible_rect().size.y - need
	var top := 40.0
	var bottom := 36.0
	# Passt die Seite auch mit kleinstem Rand nicht (UI 125 %, viele Einträge wie „Neu starten“ und „Spiel
	# beenden“): als Ganzes so weit verkleinern, dass sie mit je 4 Bildpunkten Rand ins Bild passt.
	if spare < 8.0 and is_instance_valid(_fit) and is_instance_valid(_widget):
		_fit.max_size = Vector2(0.0, _widget.get_combined_minimum_size().y + spare - 8.0)
		spare = 8.0
	if spare < top + bottom:
		top = clampf(spare * 0.5, 4.0, top)
		bottom = clampf(spare * 0.5, 4.0, bottom)
	_margin.add_theme_constant_override("margin_top", int(top))
	_margin.add_theme_constant_override("margin_bottom", int(bottom))


## Linke Spalte (Listen, Sicherheitsfragen) oder ganze Breite (Regeln, Optionen), wie im Hauptmenü.
func _place() -> void:
	var side := is_side()
	_margin.anchor_right = 0.0 if side else 1.0
	_margin.offset_left = MenuList.SIDE_LEFT if side else 0.0
	_margin.offset_right = MenuList.SIDE_LEFT + MenuList.SIDE_W if side else 0.0
	for m in ["margin_left", "margin_right"]:
		_margin.add_theme_constant_override(m, 0 if side else 64)
	_dim.visible = not side
	_dim_side.visible = side


## Steht die aktuelle Seite links in der Spalte?
func is_side() -> bool:
	return page in SIDE_PAGES


func _set_hints(pairs: Array) -> void:
	KeyHints.fill_pairs(_hints, kind, pairs)


## Tastenzeile unter der Tafel (mit Finger 44 Punkte hoch).
var _hint_row: Control


func _set_widget(w: Control) -> void:
	if is_instance_valid(_fit):
		_fit.queue_free()
	elif is_instance_valid(_widget):
		_widget.queue_free()
	_widget = w
	_place()
	# Hülle, die die Seite nur dann als Ganzes verkleinert, wenn sie nicht ins Bild passt (_fit_margins).
	_fit = UITheme.fit_box(w, Vector2.ZERO)
	_center.add_child(_fit)
	UITheme.fade_in(w)
	if page == "main":
		_set_hints([[&"accept", "Auswählen"], [&"back", "Weiter"]])
	elif page == "rules":
		_set_hints([[&"back", "Zurück"]])
	elif page == "options":
		_set_hints([[&"accept", "Ändern"], [&"back", "Speichern und zurück"]])
	else:
		_set_hints([[&"accept", "Auswählen"], [&"back", "Zurück"]])
	# Mit Finger ist die Zeile auf der Hauptseite doppelt („Weiter“ ist die erste Zeile der Liste, ausgewählt wird
	# durch Tippen): Sie fällt weg, damit alle Zeilen ohne Verkleinern 44 Punkte hoch bleiben. Am PC unverändert.
	_hint_row.visible = not (page == "main" and load("res://scripts/ui/touch_scale.gd").finger())
	_fit_margins()


func _menu(title: String, items: Array, cancel := true):
	var m = MenuList.dialog(kind)
	m.setup(title, items, cancel)
	_set_widget(m)
	return m


func show_main(select := "") -> void:
	page = "main"
	var title := "Pause" + ((" – " + owner_name) if owner_name != "" else "")
	# Vier Gruppen (25.12.2026): Weiter | Nachschlagen und Einstellen | diese Partie | Verlassen. Reihenfolge und
	# Einträge wie bisher; neu ist nur der Abstand mit feiner Linie zwischen den Gruppen.
	var party: Array = ([{"id": "save", "text": "Speichern", "hint": _saved_text}] if can_save else []) + (
		[{"id": "resign", "text": "Spieler verlässt" if leave_choice else "Aufgeben"}] if not resign_seats.is_empty() else []) + (
		[{"id": "restart", "text": "Neu starten"}] if can_restart else [])
	var items: Array = [
		{"id": "resume", "text": "Weiter"},
		{"id": "rules", "text": "Regeln kurz", "group": true},
	] + ([{"id": "history", "text": "Verlauf"}] if show_history else []) + [
		{"id": "options", "text": "Optionen"},
	] + party + [
		{"id": "quit", "text": "Zurück zum Hauptmenü", "group": true},
	] + ([] if WebEnv.is_web() else [{"id": "exit", "text": "Spiel beenden"}])  # im Browser schließt man den Tab
	if not party.is_empty():
		party[0]["group"] = true
	# Handy quer mit Finger: Die Liste füllt das Bild schon ohne Abstände; dort bleibt sie dicht, damit die Zeilen
	# so groß wie möglich bleiben.
	var view_h := get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	if load("res://scripts/ui/touch_scale.gd").finger() and view_h < 640.0:
		for it in items:
			it.erase("group")
	var m = MenuList.dialog(kind)
	m.row_h = MenuList.ROW_H_TEXT
	m.setup(title, items, true)
	_set_widget(m)
	m.fit_title()
	_fit_margins()
	if select != "":
		m.select(select)
	m.confirmed.connect(_on_main_choice)
	m.cancelled.connect(func(): resumed.emit())


func _on_main_choice(id) -> void:
	match id:
		"resume":
			resumed.emit()
		"rules":
			show_rules()
		"history":
			history_requested.emit()
		"options":
			show_options()
		"save":
			save_requested.emit()
		"quit":
			show_confirm()
		"restart":
			show_restart_confirm()
		"exit":
			show_exit_confirm()
		"resign":
			if resign_seats.size() == 1:
				show_resign_confirm(int(resign_seats[0].seat))
			else:
				show_resign_choice()


## Mehrere Spieler an diesem Gerät: Wer gibt auf?
func show_resign_choice() -> void:
	page = "resign"
	var items: Array = []
	for e in resign_seats:
		items.append({"id": int(e.seat), "text": str(e.name)})
	var m = _menu("Wer verlässt die Partie?" if leave_choice else "Wer gibt auf?", items)
	m.confirmed.connect(func(seat): show_resign_confirm(int(seat)))
	m.cancelled.connect(func(): show_main("resign"))


## Sicherheitsfrage vor dem Aufgeben; „Nein“ steht vorn, damit ein schneller Druck nichts auslöst.
func show_resign_confirm(seat: int) -> void:
	page = "resign_confirm"
	var who := ""
	for e in resign_seats:
		if int(e.seat) == seat:
			who = str(e.name)
	if leave_choice:
		_show_leave_choice(seat, who)
		return
	var m = _menu("%s gibt auf?\n%s" % [who, tr(resign_note)], [
		{"id": "no", "text": "Nein, weiterspielen"},
		{"id": "yes", "text": "Ja, aufgeben", "role": "nein"},
	])
	m.confirmed.connect(func(id):
		if id == "yes":
			resign_confirmed.emit(seat)
		else:
			show_main("resign"))
	m.cancelled.connect(func(): show_main("resign"))


## Spieler verlässt (lokal, weitere Menschen am Tisch): Pausieren steht vorn, damit ein schneller Druck nichts
## auslöst. Geht „ohne ihn weiter“ gerade nicht, steht der Grund in der Frage.
func _show_leave_choice(seat: int, who: String) -> void:
	var why: String = leave_block.call(seat) if leave_block.is_valid() else "–"
	var items: Array = [
		{"id": "no", "text": "Pausieren, kommt gleich wieder"},
		{"id": "yes", "text": "Computer übernimmt den Platz", "hint": "Der Computer spielt den Platz weiter."},
	]
	if why != "–":
		items.append({"id": "drop", "text": "Ohne ihn weiterspielen", "enabled": why == "",
			"hint": "Figuren bleiben, Karten zurück in den Vorrat." if why == "" else why})
	var title: String = tr("%s verlässt die Partie – wie weiter?") % who
	var m = _menu(title, items)
	m.confirmed.connect(func(id):
		if id == "yes":
			resign_confirmed.emit(seat)
		elif id == "drop":
			leave_confirmed.emit(seat)
		else:
			show_main("resign"))
	m.cancelled.connect(func(): show_main("resign"))


## Nach dem Speichern: Hauptseite mit Rückmeldung, Auswahl bleibt auf „Speichern“.
func show_saved(text: String) -> void:
	_saved_text = text
	show_main("save")


func show_rules() -> void:
	page = "rules"
	var panel := PanelContainer.new()
	UITheme.menu_panel(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := UITheme.title_label("Regeln kurz", UITheme.FS_HEADING)
	title.draw.connect(UITheme.draw_head_divider.bind(title))
	box.add_child(title)
	var text := Label.new()
	text.text = rules_override if rules_override != "" else rules_text(cfg)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = RULES_W
	text.size.x = RULES_W
	text.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	box.add_child(text)
	_set_widget(panel)
	# Große Schrift: so weit verkleinern, dass Überschrift und Tastenzeile im Bild bleiben.
	var fs := UITheme.fs(UITheme.FS_BODY)
	while fs > UITheme.MIN_FONT and panel.get_combined_minimum_size().y > RULES_H:
		fs -= 1
		text.add_theme_font_size_override("font_size", fs)


## Dieselbe Optionsliste wie im Hauptmenü (ohne „Spiel beenden“); B oder „Zurück“ speichert und kehrt zurück.
func show_options(keys_page := false, reset_keys := false) -> void:
	page = "options"
	var o = OptionsList.new()
	o.kind = kind
	o.save_path = settings_path
	o.setup(settings if not settings.is_empty() else o.values)
	if keys_page:
		o.show_keys()
		if reset_keys:
			o.reset_keys()
			settings = o.values.duplicate()
	o.closed.connect(func(values: Dictionary):
		settings = values
		options_changed.emit(values)
		show_main("options"))
	o.key_reset_requested.connect(func(values: Dictionary):
		settings = values
		options_changed.emit(values)
		show_key_reset_confirm())
	_set_widget(o)


## Sicherheitsfrage vor „Grundbelegung wiederherstellen“; „Nein“ vorn und gewählt, alles führt zur Tastenbelegung zurück.
func show_key_reset_confirm() -> void:
	page = "key_reset"
	var m = _menu("Alle Tasten auf die Grundbelegung zurücksetzen?", [
		{"id": "no", "text": "Nein, behalten"},
		{"id": "yes", "text": "Ja, zurücksetzen", "role": "nein"},
	])
	m.confirmed.connect(func(id): show_options(true, id == "yes"))
	m.cancelled.connect(func(): show_options(true))


func show_confirm() -> void:
	page = "confirm"
	var m = _menu(quit_question, [
		{"id": "no", "text": "Nein, weiterspielen"},
		{"id": "yes", "text": "Ja, zum Hauptmenü", "role": "nein"},
	])
	m.confirmed.connect(func(id):
		if id == "yes":
			quit_confirmed.emit()
		else:
			show_main("quit"))
	m.cancelled.connect(func(): show_main("quit"))


## Sicherheitsfrage vor „Neu starten“; „Nein“ vorn und gewählt.
func show_restart_confirm() -> void:
	page = "restart"
	var m = _menu("Partie neu starten? Der jetzige Stand geht verloren.", [
		{"id": "no", "text": "Nein, weiterspielen"},
		{"id": "yes", "text": "Ja, neu starten", "role": "nein"},
	])
	m.confirmed.connect(func(id):
		if id == "yes":
			restart_confirmed.emit()
		else:
			show_main("restart"))
	m.cancelled.connect(func(): show_main("restart"))


## Sicherheitsfrage vor „Spiel beenden“ (zum Desktop); „Nein“ vorn und gewählt.
func show_exit_confirm() -> void:
	page = "exit"
	var m = _menu(exit_question, [
		{"id": "no", "text": "Nein, weiterspielen"},
		{"id": "yes", "text": "Ja, beenden", "role": "nein"},
	])
	m.confirmed.connect(func(id):
		if id == "yes":
			exit_confirmed.emit()
		else:
			show_main("exit"))
	m.cancelled.connect(func(): show_main("exit"))


func handle(cmd: StringName) -> void:
	if cmd == &"start":
		if page == "options" and is_instance_valid(_widget):
			_widget.handle(&"back")  # Optionen erst speichern und anwenden
		resumed.emit()
		return
	if page == "rules":
		if cmd == &"accept" or cmd == &"back":
			show_main("rules")
		return
	if is_instance_valid(_widget) and _widget.has_method("handle"):
		_widget.handle(cmd)


## Maus: Regelseite schließt jeder Klick, sonst gilt der Klick der Zeile unter dem Zeiger.
## Liefert den Befehl, den ein Linksklick auslöst (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	# Tasten der Fußzeile sind anklickbar (wie im Hauptmenü).
	var key := KeyHints.hover(_hints, pos)
	if key != &"":
		return key
	if page == "rules":
		return &"accept"
	if is_instance_valid(_widget) and _widget.has_method("hover"):
		return _widget.hover(pos)
	return &""


## Kurzfassung der Regeln; Baukosten aus der Konfiguration, wenn vorhanden.
## Online mit Freunden über Steam Remote Play Together (kein eigener Netzcode).
const ONLINE_HINT := "Online mit Freunden: im Steam-Overlay (Umschalt+Tab) einen Freund per „Remote Play Together“ einladen. Gäste spielen mit ihrem eigenen Controller und treten wie lokale Spieler bei."


static func rules_text(config: Dictionary = {}) -> String:
	var costs: Dictionary = config.get("costs", {})
	var c := func(kind: String, fallback: String) -> String:
		return Res.describe(Res.from_dict(costs[kind])) if costs.has(kind) else fallback
	var win := int(config.get("win_points", 10))
	var lines: Array[String] = [
		"Ziel: als Erster im eigenen Zug %d Siegpunkte." % win,
		"Zug: würfeln – Felder mit der Zahl liefern 1 Karte je Siedlung, 2 je Stadt. Dann handeln und bauen, höchstens 1 Entwicklungskarte ausspielen, Volksfähigkeit nutzen, wenn aufgeladen.",
		"Bauen: Straße %s · Siedlung %s · Stadt %s · Entwicklungskarte %s." % [
			c.call("road", "1 Holz, 1 Lehm"), c.call("settlement", "1 Holz, 1 Lehm, 1 Wolle, 1 Getreide"),
			c.call("city", "3 Erz, 2 Getreide"), c.call("dev", "1 Wolle, 1 Getreide, 1 Erz")],
		"Siedlungen liegen am eigenen Straßennetz, mit mindestens zwei Kanten Abstand zu jedem Gebäude.",
		"Handel: nur mit dem aktiven Spieler, mit der Bank 4:1 oder über Häfen (3:1, 2:1).",
		"Die 7: niemand erhält etwas, wer zu viele Karten hat, wirft die Hälfte ab. Der Sturm zieht weiter und blockiert sein Feld; danach 1 Karte von einem Nachbarn ziehen.",
		"Siegpunkte: Siedlung 1 · Stadt 2 · Siegpunktkarte 1 · Längster Handelsweg 2 · Stärkste Wache 2.",
		ONLINE_HINT,
	]
	return "\n".join(lines)
