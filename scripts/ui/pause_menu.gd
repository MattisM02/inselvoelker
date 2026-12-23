extends Control
## Pausemenü über dem Spiel: Weiter, Regeln kurz, Verlauf, Optionen, Speichern (wenn möglich), Aufgeben (K-06,
## mit Bestätigung; bei mehreren Spielern an diesem Gerät erst wählen, wer), Zurück zum Hauptmenü (mit Bestätigung).
## Bedienung nur über handle(cmd); + (start) oder B auf der ersten Seite schließt es.

signal resumed
signal quit_confirmed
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

## Breite des Regeltexts und größte Höhe der ganzen Tafel bei 1280 × 720.
const RULES_W := 1000.0
const RULES_H := 700.0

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
var _widget: Control


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.make_theme()
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = UITheme.SCRIM
	add_child(dim)
	_center = CenterContainer.new()
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	show_main()


func _set_widget(w: Control) -> void:
	if is_instance_valid(_widget):
		_widget.queue_free()
	_widget = w
	_center.add_child(w)


func _menu(title: String, items: Array, cancel := true):
	var m = MenuList.new()
	m.custom_minimum_size = Vector2(480, 0)
	m.kind = kind
	m.centered = true
	UITheme.menu_panel(m)
	m.setup(title, items, cancel)
	_set_widget(m)
	return m


func show_main(select := "") -> void:
	page = "main"
	var title := "Pause" + ((" – " + owner_name) if owner_name != "" else "")
	var m = _menu(title, [
		{"id": "resume", "text": "Weiter", "keys": "+ oder B: ebenfalls weiter"},
		{"id": "rules", "text": "Regeln kurz", "keys": "A: öffnen"},
	] + ([{"id": "history", "text": "Verlauf", "keys": "A: öffnen"}] if show_history else []) + [
		{"id": "options", "text": "Optionen", "keys": "A: öffnen"},
	] + ([{"id": "save", "text": "Speichern", "hint": _saved_text, "keys": "A: speichern"}] if can_save else []) + (
		[{"id": "resign", "text": "Spieler verlässt" if leave_choice else "Aufgeben", "keys": "A: öffnen"}] if not resign_seats.is_empty() else []) + [
		{"id": "quit", "text": "Zurück zum Hauptmenü", "keys": "A: öffnen"},
	])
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
		{"id": "yes", "text": "Ja, aufgeben"},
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
	box.add_child(title)
	var text := Label.new()
	text.text = rules_override if rules_override != "" else rules_text(cfg)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = RULES_W
	text.size.x = RULES_W
	text.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	box.add_child(text)
	box.add_child(KeyHints.make(kind, "A oder B: zurück"))
	_set_widget(panel)
	# Große Schrift: so weit verkleinern, dass Überschrift und Tastenzeile im Bild bleiben.
	var fs := UITheme.fs(UITheme.FS_BODY)
	while fs > UITheme.MIN_FONT and panel.get_combined_minimum_size().y > RULES_H:
		fs -= 1
		text.add_theme_font_size_override("font_size", fs)


## Dieselbe Optionsliste wie im Hauptmenü (ohne „Spiel beenden“); B oder „Zurück“ speichert und kehrt zurück.
func show_options() -> void:
	page = "options"
	var o = OptionsList.new()
	o.kind = kind
	o.save_path = settings_path
	o.setup(settings if not settings.is_empty() else o.values)
	o.closed.connect(func(values: Dictionary):
		settings = values
		options_changed.emit(values)
		show_main("options"))
	_set_widget(o)


func show_confirm() -> void:
	page = "confirm"
	var m = _menu(quit_question, [
		{"id": "no", "text": "Nein, weiterspielen"},
		{"id": "yes", "text": "Ja, zum Hauptmenü"},
	])
	m.confirmed.connect(func(id):
		if id == "yes":
			quit_confirmed.emit()
		else:
			show_main("quit"))
	m.cancelled.connect(func(): show_main("quit"))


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
