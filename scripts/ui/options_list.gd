extends PanelContainer
## Optionen: Lautstärke Musik/Effekte, Rohstoffe offen, Karten nur beim Halten zeigen, Tastenbelegung
## sowie Grafik und Anzeige (Fenstermodus, Auflösung, VSync, Bildratenlimit, Sprache, UI-Größe, Hilfen).
## Bedienung nur über handle(cmd): Hoch/Runter wählt, Links/Rechts ändert, A schaltet um,
## B oder „Zurück“ schließt. Beim Schließen wird gespeichert (closed liefert die Werte).
## Aufbau (25.12.2026): links die Bereiche (Ton, Spiel, Steuerung, Grafik, Anzeige, Mehr) und „Zurück“, rechts
## nur die Zeilen des Bereichs, in dem die Auswahl steht – nichts blättert mehr auf der Hauptseite. Die Zeilen
## bleiben eine durchgehende Liste (rows): Hoch/Runter läuft von Bereich zu Bereich, LB/RB springt bereichsweise,
## ein Klick auf einen Bereich wählt dessen erste Zeile. Einzige Unterseite ist die Tastenbelegung; dort zeigt
## die Spalte weiter, wo man ist.

signal closed(settings: Dictionary)
## Nur mit show_credits: „Mitwirkende“ gewählt (Optionen sind dann schon gespeichert).
signal credits_requested(settings: Dictionary)
## Nur mit show_credits: „Erfolge & Statistik“ gewählt (ebenso gespeichert).
signal achievements_requested(settings: Dictionary)
## „Grundbelegung wiederherstellen“ gewählt (Optionen sind schon gespeichert): Der Gastgeber zeigt die Sicherheitsfrage
## (wie Löschen/Überschreiben) und öffnet danach show_keys(), bei „Ja“ mit reset_keys().
signal key_reset_requested(settings: Dictionary)

const Settings = preload("res://scripts/core/settings.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const PressFlash = preload("res://scripts/ui/press_flash.gd")
const I18n = preload("res://scripts/core/i18n.gd")

## Die Brettgröße steht in der Lobby (Mattis 18.12.), nicht hier.
const ROWS: Array = ["music", "sfx", "ambient", "open_res", "hold_to_show", "bot_speed", "yield_table", "vibration", "keys",
	"window_mode", "resolution", "quality", "msaa", "vsync", "fps_limit",
	"language", "ui_scale", "text_size", "piece_symbols", "reduce_motion", "back"]
## Bereiche der Hauptseite in der Reihenfolge von ROWS; ein Bereich ohne Zeilen (Pause: „Mehr“) entfällt.
const CATS: Array = [
	{"id": "ton", "text": "Ton", "rows": ["music", "sfx", "ambient"]},
	{"id": "spiel", "text": "Spiel", "rows": ["open_res", "hold_to_show", "bot_speed", "yield_table"]},
	{"id": "steuerung", "text": "Steuerung", "rows": ["vibration", "keys"]},
	{"id": "grafik", "text": "Grafik", "rows": ["window_mode", "resolution", "quality", "msaa", "vsync", "fps_limit"]},
	{"id": "anzeige", "text": "Anzeige", "rows": ["language", "ui_scale", "text_size", "piece_symbols", "reduce_motion"]},
	{"id": "mehr", "text": "Mehr", "rows": ["achievements", "credits"]},
]
## Bereich, zu dem eine Unterseite gehört (bleibt dort in der Spalte markiert).
const PAGE_CAT := {"keys": "steuerung"}
## Breite der Bereichsspalte und Abstand zur Liste.
const CAT_W := 176.0
## Zeilen des Bereichs „Grafik“ (Mattis 18.12.): Fenster, Auflösung, Qualität und Bildrate an einem Ort.
## Bis 25.12.2026 eine Unterseite; seitdem steht der Bereich wie „Anzeige“ direkt in den Optionen.
const GRAPHICS_ROWS: Array = ["window_mode", "resolution", "quality", "msaa", "vsync", "fps_limit"]
const DISPLAY_ROWS: Array = ["language", "ui_scale", "text_size", "piece_symbols", "reduce_motion"]
## Befehle der Unterseite „Tastenbelegung“ (Reihenfolge der Zeilen).
const KEY_CMDS: Array[StringName] = [&"accept", &"back", &"x", &"y", &"start", &"up", &"down", &"left", &"right",
	&"lb", &"rb", &"lt", &"rt"]
## Höchstens so viele Zeilen sichtbar; längere Seiten blättern mit der Auswahl (und dem Mausrad) mit. Ist das Bild
## niedriger (UI-Größe 125 %, große Schrift), sind es weniger: so viele, wie ganz hineinpassen (visible_rows).
const MAX_VISIBLE := 10
const MIN_VISIBLE := 4
const MIN_VISIBLE_FINGER := 3
const ROW_GAP := 4
## Platz über und unter der Tafel: Bildrand oben und unten plus Fußzeile mit Tastenhinweisen (Hauptmenü).
const OUTER_SPACE := 128.0
## Breite der Tafel ohne Bereichsspalte (wie früher die ganze Tafel): so breit bleiben Zeilen und Erklärung.
const LIST_W := 620.0
const LABELS := {
	"music": "Musik",
	"sfx": "Effekte",
	"ambient": "Umgebung",
	"vibration": "Vibration",
	"open_res": "Rohstoffe offen",
	"hold_to_show": "Entwicklungskarten nur beim Halten zeigen",
	"bot_speed": "Spielgeschwindigkeit",
	"yield_table": "Ertragstafel",
	"language": "Sprache / Language",
	"keys": "Tastenbelegung …",
	"text_size": "Schriftgröße",
	"piece_symbols": "Volkssymbole auf Figuren",
	"reduce_motion": "Bewegung reduzieren",
	"key_reset": "Grundbelegung wiederherstellen",
	"key_accept": "Bestätigen",
	"key_back": "Zurück / Abbrechen",
	"key_x": "Taste X (z. B. + Computer)",
	"key_y": "Taste Y (z. B. Karten zeigen)",
	"key_start": "Pause / Start",
	"key_up": "Nach oben",
	"key_down": "Nach unten",
	"key_left": "Links",
	"key_right": "Rechts",
	"key_lb": "Zoom weg (halten: Gesamtansicht)",
	"key_rb": "Zoom heran",
	"key_lt": "Handeln",
	"key_rt": "Zug beenden",
	"window_mode": "Fenstermodus",
	"resolution": "Auflösung",
	"vsync": "VSync",
	"quality": "Grafikqualität",
	"msaa": "Kantenglättung",
	"fps_limit": "Bildratenlimit",
	"ui_scale": "UI-Größe",
	"back": "Zurück",
	"achievements": "Erfolge & Statistik",
	"credits": "Mitwirkende",
}
## Je Zeile: Erklärung (darf leer sein) und Tastenhinweis in der Grundschreibweise (als Tastenbilder).
## Hoch/Runter und Zurück stehen schon in der Fußzeile des Hauptmenüs.
const HINTS := {
	"music": ["", "Links/Rechts: leiser / lauter"],
	"sfx": ["", "Links/Rechts: leiser / lauter"],
	"ambient": ["Meer, Wind und Möwen, leise unter der Musik.", "Links/Rechts: leiser / lauter"],
	"vibration": ["Controller vibriert kurz, wenn du am Zug bist, bei einer 7 und beim Sieg.", "A oder Links/Rechts: an / aus"],
	"open_res": ["Rohstoffkarten aller Spieler offen neben ihren Tafeln. Aus: klassisch verdeckt.", "A oder Links/Rechts: an / aus"],
	"hold_to_show": ["Eigene Entwicklungskarten nur sichtbar, solange Y gehalten wird.", "A oder Links/Rechts: an / aus"],
	"bot_speed": ["", "Links/Rechts: langsamer / schneller"],
	"yield_table": ["Übersicht nach dem Würfeln. Immer: bleibt stehen, bis du bestätigst. Nur bei Sturm: schließt von selbst.", "A oder Links/Rechts: wechseln"],
	"language": ["Systemsprache: Deutsch, wenn das System Deutsch spricht, sonst Englisch.", "Links/Rechts: wechseln"],
	"keys": ["Tastatur frei belegen. Controller-Tasten bleiben fest.", "A: öffnen"],
	"text_size": ["Größere Schrift in Menüs und im Spiel. Gilt ab dem nächsten Bildschirm.", "Links/Rechts: kleiner / größer"],
	"piece_symbols": ["Zeigt das Symbol des Volks (Kreis, Dreieck, Raute, Quadrat) auf Siedlungen, Städten und Straßen.", "A oder Links/Rechts: an / aus"],
	"reduce_motion": ["Wind, Wellen, Möwen und Schafe stehen still; Effekte ohne Wackeln und Pulsieren.", "A oder Links/Rechts: an / aus"],
	"key_reset": ["Alle Tasten wieder wie beim ersten Start.", "A: zurücksetzen"],
	"key": ["Esc bleibt immer „Zurück“. Ist die Taste schon vergeben, tauschen die beiden.", "A: neue Taste wählen"],
	"key_wait": ["Jetzt die neue Taste drücken. Esc bricht ab.", ""],
	"window_mode": ["Fenster, Vollbild oder randloses Fenster in Bildschirmgröße. F11 schaltet um.", "Links/Rechts: wechseln"],
	"resolution": ["Fenstergröße im Fenstermodus; nie größer als der Bildschirm.", "Links/Rechts: wechseln"],
	"vsync": ["Bildaufbau an den Bildschirm koppeln: kein Bildreißen.", "A oder Links/Rechts: an / aus"],
	"quality": ["Schatten, 3D-Auflösung und Kantenglättung. Niedriger läuft flüssiger und spart Akku.", "Links/Rechts: wechseln"],
	"msaa": ["Glättet die Kanten von Figuren und Feldern. Kostet bei hoher Auflösung Leistung.", "Links/Rechts: wechseln"],
	"fps_limit": ["Höchstens so viele Bilder pro Sekunde; spart Strom.", "Links/Rechts: wechseln"],
	"ui_scale": ["Größe von Schrift, Knöpfen und Tafeln.", "Links/Rechts: kleiner / größer"],
	"back": ["", "A: speichern und zurück"],
	"achievements": ["Freigeschaltete Erfolge, dazu Partien, Siege und schnellster Sieg je Volk.", "A: öffnen"],
	"credits": ["Wer an Inselvölker mitgewirkt hat.", "A: öffnen"],
}
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const ValueCell = preload("res://scripts/ui/value_cell.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const InputRouterScript = preload("res://scripts/autoload/input_router.gd")
const WebEnv = preload("res://scripts/platform/web_env.gd")
const TouchScale = preload("res://scripts/ui/touch_scale.gd")
## Browser: Größe und Bildtakt bestimmt der Tab, darum ohne diese Zeilen.
const WEB_HIDDEN_ROWS: Array = ["resolution", "vsync"]
const WEB_WINDOW_HINT := "Fenster oder Vollbild."

## Controller-Typ für die Tastenbilder.
var kind := "generic"

var values: Dictionary = Settings.defaults()
## Pfad zum Speichern; leer = nicht speichern (Tests).
var save_path := Settings.PATH
var _index := 0
## Erste sichtbare Zeile (lange Seiten blättern).
var _first := 0
## Zahl der gerade sichtbaren Zeilen.
var _shown := MAX_VISIBLE
## Befehl, für den gerade eine neue Taste abgefragt wird (&"" = keiner).
var _capturing: StringName = &""
## Aktuelle Seite: "main" oder "keys" (Tastenbelegung).
var page := "main"
## Zeilen dieser Liste; mit show_credits kommen „Erfolge & Statistik“ und „Mitwirkende“ vor „Zurück“ dazu (Hauptmenü).
var rows: Array = ROWS.duplicate()
var show_credits := false:
	set(v):
		show_credits = v
		_set_rows()
var _list: VBoxContainer
var _title: Label
var _hint: Label
var _keys: HBoxContainer
## Bereichsspalte links; _groups = [{id, text, start, size}] der Hauptseite (Lage in rows).
var _cats: BoxContainer
var _groups: Array = []
var _outer: VBoxContainer
var _body: HBoxContainer
## Niedriges Bild (Handy quer, große Schrift): Die Spalte passt nicht in die Höhe. Dann stehen die Bereiche als
## Leiste oben, an der Stelle des Titels; „Zurück“ ist ihr letztes Feld.
var _strip := false
## Platz von „Zurück“ unter den Kindern von _cats (-1 = nicht da).
var _back_at := -1
## Zeilenbereich, in dem das Fenster blättert: auf der Hauptseite der Bereich der Auswahl, sonst die ganze Seite.
var _lo := 0
var _hi := 0
## Bereich unter dem Mauszeiger (Index in _groups, -1 = keiner): ein Klick dort springt hinein.
var _hover_cat := -1


func _init() -> void:
	custom_minimum_size = Vector2(LIST_W + CAT_W + UITheme.GAP_XL, 0)
	UITheme.menu_panel(self)
	var outer := VBoxContainer.new()
	_outer = outer
	outer.add_theme_constant_override("separation", UITheme.GAP_L)
	add_child(outer)
	_title = UITheme.title_label("Optionen", UITheme.FS_HEADING)
	_title.draw.connect(UITheme.draw_head_divider.bind(_title))
	outer.add_child(_title)
	var body := HBoxContainer.new()
	_body = body
	body.add_theme_constant_override("separation", UITheme.GAP_XL)
	outer.add_child(body)
	_cats = BoxContainer.new()
	_cats.vertical = true
	_cats.name = "Bereiche"  # i18n: aus
	_cats.custom_minimum_size.x = CAT_W
	_cats.add_theme_constant_override("separation", ROW_GAP)
	_cats.draw.connect(_draw_cat_rule)
	body.add_child(_cats)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 14 statt 8: Die Blätter-Pfeile (_draw_more, 9 px hoch) stehen frei im Abstand und berühren weder Titel noch Erklärung.
	box.add_theme_constant_override("separation", UITheme.GAP_L)
	body.add_child(box)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", ROW_GAP)
	_list.draw.connect(_draw_more)
	box.add_child(_list)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	_hint.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(UITheme.fixed_slot(_hint, 0))
	_keys = HBoxContainer.new()
	_keys.name = "Tasten"
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_keys.add_theme_constant_override("separation", 6)
	box.add_child(UITheme.fixed_slot(_keys, 30))


func _enter_tree() -> void:
	# Fenster- oder UI-Größe geändert: Zahl der sichtbaren Zeilen neu bestimmen.
	get_viewport().size_changed.connect(_render)
	var r := get_node_or_null("/root/InputRouter")
	if r != null:
		r.wheel.connect(_on_wheel)
		r.window_mode_changed.connect(_on_window_mode)
		r.touch_mode_changed.connect(_on_touch_mode)
	_render.call_deferred()


## Finger kommt (oder geht): die Zeile „Karten nur beim Halten“ sofort aus- bzw. einblenden, nicht erst beim nächsten
## Aufbau der Liste; die Zeilen bekommen die Höhe für den Finger. Verzögert, damit das Tippen, das den Finger erkennt, noch die Zeile unter dem Finger trifft.
func _on_touch_mode(_on: bool) -> void:
	_refresh_rows.call_deferred()


func _refresh_rows() -> void:
	if not is_inside_tree():
		return
	# Auch die Zeilenhöhe hängt am Finger (row_h): immer neu zeichnen.
	if page == "main" and rows.has("hold_to_show") == TouchScale.finger():
		var cur: String = rows[_index] if _index >= 0 and _index < rows.size() else ""
		_set_rows()
		_index = maxi(0, rows.find(cur)) if cur != "hold_to_show" else clampi(_index, 0, rows.size() - 1)
	_render()


## F11/Alt+Enter bei offenen Optionen: angezeigten (und beim Schließen gespeicherten) Modus nachziehen.
func _on_window_mode(mode: String) -> void:
	values.window_mode = mode
	if is_visible_in_tree():
		_render()


## Mausrad blättert zeilenweise (ohne Umlauf).
func _on_wheel(dir: int, _pos: Vector2) -> void:
	if _capturing != &"" or not is_visible_in_tree():
		return
	_index = clampi(_index - dir, 0, rows.size() - 1)
	_render()


## So viele Zeilen passen ganz ins Bild: Bildhöhe minus Rand, Fußzeile und alles in der Tafel außer der Liste.
func visible_rows(view_h: float) -> int:
	var box := _list.get_parent() as VBoxContainer
	var rest := get_theme_stylebox("panel").get_minimum_size().y
	for c in box.get_children():
		if c != _list and c.visible:
			rest += (c as Control).get_combined_minimum_size().y + box.get_theme_constant("separation")
	# Der Kopf steht über Spalte und Liste.
	var head := row_h() if _strip and page == "main" else _title.get_combined_minimum_size().y
	rest += head + float(_outer.get_theme_constant("separation"))
	# Mit Finger lieber eine Zeile weniger als eine verkleinerte Tafel (die Zeilen blieben sonst unter 44 Punkten).
	var least := MIN_VISIBLE_FINGER if TouchScale.finger() else MIN_VISIBLE
	return clampi(int((view_h - OUTER_SPACE - rest + ROW_GAP) / (row_h() + ROW_GAP)), least, MAX_VISIBLE)


## Zeilenhöhe: bei größerer Schrift (115/130 %) höher, sonst ragt der Text unten aus dem Kasten. Fest je Einstellung.
## Mit Finger auf kleinem Bild so hoch, dass jede Zeile mindestens 44 Punkte trifft (am PC unverändert).
static func row_h() -> float:
	var h := UITheme.ROW_H + float(UITheme.fs(UITheme.FS_SUBHEAD) - UITheme.FS_SUBHEAD)
	var tree := Engine.get_main_loop() as SceneTree
	return maxf(h, TouchScale.pitch_px(tree.root if tree != null else null) - ROW_GAP)


## Finger: Ein Tippen auf den Pfeil über bzw. unter der Liste (eine Zeilenhöhe breit) blättert eine Zeile weiter
## (ein Mausrad gibt es am Handy nicht). Liefert &"up"/&"down" und stellt die Auswahl an den Rand des Fensters,
## damit der Befehl das Fenster schiebt; sonst &"".
func _more_at(pos: Vector2) -> StringName:
	if not TouchScale.finger():
		return &""
	var r := _list.get_global_rect()
	if pos.x < r.position.x or pos.x > r.end.x:
		return &""
	var zone := TouchScale.pitch_px(get_tree().root) * _list.get_global_transform().get_scale().y
	# Ein Viertel Zeile Abstand zur Liste: Die Fingerkuppe trifft am Rand noch die Zeile, nicht das Blättern.
	var gap := zone * 0.25
	if pos.y >= r.end.y + gap and pos.y < r.end.y + gap + zone and _first + _shown < _hi:
		if _index != _first + _shown - 1:
			_index = _first + _shown - 1
			_render()
		return &"down"
	if pos.y < r.position.y - gap and pos.y >= r.position.y - gap - zone and _first > _lo:
		if _index != _first:
			_index = _first
			_render()
		return &"up"
	return &""


## Kleine Pfeile über und unter der Liste, wenn dort weitere Zeilen folgen (verschieben nichts).
func _draw_more() -> void:
	var x := _list.size.x * 0.5
	if _first > _lo:
		_list.draw_colored_polygon(PackedVector2Array([Vector2(x - 8, -2), Vector2(x + 8, -2), Vector2(x, -9)]), UITheme.GOLD)
	if _first + _shown < _hi:
		var y := _list.size.y
		_list.draw_colored_polygon(PackedVector2Array([Vector2(x - 8, y + 2), Vector2(x + 8, y + 2), Vector2(x, y + 9)]), UITheme.GOLD)


func setup(current: Dictionary) -> void:
	values = Settings.sanitize(current)
	# Per F11 gewechselt, seit die Kopie entstand: angezeigt wird der echte Modus.
	if Settings.shown_mode() != "":
		values.window_mode = Settings.shown_mode()
	page = "main"
	_set_rows()
	_index = 0
	_render()


func _set_rows() -> void:
	if page == "keys":
		rows = KEY_CMDS.map(func(c): return "key_" + String(c))
		rows.append_array(["key_reset", "back"])
	else:
		rows = ROWS.duplicate()
		# Browser: Größe und Bildtakt bestimmt der Tab.
		if WebEnv.is_web():
			rows = rows.filter(func(r): return not (r in WEB_HIDDEN_ROWS))
		# Finger: Karten nur beim Halten gibt es nicht (kein Y zum Halten), die Zeile entfällt.
		if TouchScale.finger():
			rows.erase("hold_to_show")
		if show_credits:
			rows.insert(rows.size() - 1, "achievements")
			rows.insert(rows.size() - 1, "credits")
	_set_groups()


## Bereiche der Hauptseite samt Lage in rows (auch auf Unterseiten: die Spalte zeigt sie weiter).
func _set_groups() -> void:
	var main_rows: Array = rows
	if page != "main":
		main_rows = ROWS.duplicate()
		if show_credits:
			main_rows.insert(main_rows.size() - 1, "achievements")
	_groups = []
	for cat in CATS:
		var start := -1
		var n := 0
		for r in cat.rows:
			var at := main_rows.find(r)
			if at >= 0:
				start = at if start < 0 else mini(start, at)
				n += 1
		if n > 0:
			_groups.append({"id": cat.id, "text": cat.text, "start": start, "size": n})


## Bereich (Index in _groups), in dem Zeile i der Hauptseite liegt; „Zurück“ zählt zum letzten.
func _group_at(i: int) -> int:
	for g in _groups.size():
		if i >= int(_groups[g].start) and i < int(_groups[g].start) + int(_groups[g].size):
			return g
	return _groups.size() - 1


## Auf der Hauptseite: zur ersten Zeile des Bereichs g springen (LB/RB, Klick auf den Bereich).
func _jump_cat(g: int) -> void:
	if page != "main" or _groups.is_empty():
		return
	_index = int(_groups[posmod(g, _groups.size())].start)


## Wechselt die Seite; zurück auf der Hauptseite steht die Auswahl auf „Anzeige …“.
func _open_page(p: String) -> void:
	page = p
	_set_rows()
	_index = 0 if p != "main" else maxi(0, rows.find(_from_page))
	_first = 0
	if _title != null:
		_title.text = {"keys": "Tastenbelegung"}.get(p, "Optionen")


## Von welcher Unterseite zurück: dort steht dann die Auswahl.
var _from_page := "keys"


func _back_to_main() -> void:
	_from_page = page
	_cancel_capture()
	_open_page("main")
	_render()


## Nach der Sicherheitsfrage: Seite Tastenbelegung, Auswahl auf „Grundbelegung wiederherstellen“.
func show_keys() -> void:
	_open_page("keys")
	_index = rows.find("key_reset")
	_render()


## „Ja, zurücksetzen“: alle Tasten wie beim ersten Start, sofort angewendet und gespeichert.
func reset_keys() -> void:
	values.keys = {}
	_apply_keys()
	_save()
	_render()


func current_row() -> String:
	return rows[_index]


func handle(cmd: StringName) -> void:
	if _capturing != &"":
		# Warten auf eine Taste: Controller-Zurück (oder ein anderer Befehl) bricht ab.
		_cancel_capture()
		_render()
		return
	match cmd:
		&"up":
			_index = wrapi(_index - 1, 0, rows.size())
		&"down":
			_index = wrapi(_index + 1, 0, rows.size())
		&"left":
			_change(-1)
		&"right":
			_change(1)
		&"lb":
			_jump_cat(_group_at(_index) - (1 if current_row() != "back" else 0))
		&"rb":
			_jump_cat(_group_at(_index) + 1)
		&"cat":
			# Klick auf einen Bereich der Spalte (hover hat ihn gemerkt).
			if _hover_cat < 0:
				return
			_jump_cat(_hover_cat)
		&"accept":
			if current_row() == "keys":
				_open_page(current_row())
				_render()
				return
			if current_row().begins_with("key_") and current_row() != "key_reset":
				_start_capture(StringName(current_row().substr(4)))
				_render()
				return
			if current_row() == "key_reset":
				_save()
				key_reset_requested.emit(values.duplicate())
				return
			if current_row() == "back":
				if page != "main":
					_back_to_main()
					return
				_close()
				return
			if current_row() == "credits":
				_save()
				credits_requested.emit(values.duplicate())
				return
			if current_row() == "achievements":
				_save()
				achievements_requested.emit(values.duplicate())
				return
			_change(1)
		&"back":
			if page != "main":
				_back_to_main()
				return
			_close()
			return
		_:
			return
	_render()
	if cmd in [&"accept", &"left", &"right"]:
		PressFlash.row(_list, _index - _first)
	elif cmd == &"cat":
		PressFlash.row(_cats, _hover_cat)


## Maus: markiert die Zeile unter dem Zeiger. Klick auf die linke Hälfte des Werts (⯇) verringert,
## sonst wie A (erhöhen, umschalten, Zurück/Beenden).
## Liefert den Befehl, den ein Linksklick dort auslöst (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	if _capturing != &"":
		return &""
	var more := _more_at(pos)
	if more != &"":
		return more
	_hover_cat = -1
	if page == "main":
		var c := Pointer.index_at(_cats, pos)
		if c >= 0 and c < _groups.size():
			_hover_cat = c
			return &"cat"
		if c >= 0 and c == _back_at:
			# „Zurück“ unten in der Spalte: wie die Zeile markieren, ein Klick schließt.
			if current_row() != "back":
				_index = rows.find("back")
				_render()
			return &"accept"
	var i := Pointer.index_at(_list, pos)
	if i >= 0:
		i += _first
	if i < 0 or i >= rows.size():
		return &""
	if i != _index:
		_index = i
		_render()
	return Pointer.value_row_cmd(_list.get_child(i - _first), pos)


func _change(step: int) -> void:
	match current_row():
		"music", "sfx", "ambient":
			var key := current_row()
			values[key] = clampi(int(values.get(key, Settings.DEFAULTS[key])) + step, 0, Settings.VOLUME_MAX)
			Settings.apply_audio(values)
		"hold_to_show", "open_res", "vibration":
			values[current_row()] = not values.get(current_row(), Settings.DEFAULTS[current_row()])
		"bot_speed":
			var si := posmod(Settings.speed_index(str(values.get("bot_speed", "normal"))) + step, Settings.BOT_SPEEDS.size())
			values.bot_speed = Settings.BOT_SPEEDS[si][0]
			Settings.apply_speed(values)
		"yield_table":
			var yi := posmod(Settings.yield_table_index(str(values.get("yield_table", "storm"))) + step, Settings.YIELD_TABLES.size())
			values.yield_table = Settings.YIELD_TABLES[yi][0]
		"language":
			var li := posmod(Settings.language_index(values.language) + step, Settings.LANGUAGES.size())
			values.language = Settings.LANGUAGES[li][0]
			I18n.apply(values.language)
			# Tastenzeilen (HUD, Pause, Menüs) wurden beim Aufbau übersetzt: in der neuen Sprache neu füllen.
			if is_inside_tree():
				KeyHints.refresh_all(get_tree())
		"window_mode":
			if WebEnv.is_web():
				values.window_mode = "fullscreen" if values.window_mode == "window" else "window"
			else:
				var w := posmod(Settings.window_mode_index(values.window_mode) + step, Settings.WINDOW_MODES.size())
				values.window_mode = Settings.WINDOW_MODES[w][0]
			Settings.apply_display(values)
		"resolution":
			values.resolution = Settings.cycle(Settings.RESOLUTIONS, values.resolution, step)
			Settings.apply_display(values)
		"quality":
			var q := posmod(Settings.quality_index(values.quality) + step, Settings.QUALITIES.size())
			Settings.set_quality(values, Settings.QUALITIES[q][0])
			Settings.apply_display(values)
		"msaa":
			values.msaa = Settings.cycle(Settings.MSAA_LEVELS, int(values.msaa), step)
			Settings.apply_display(values)
		"vsync":
			values.vsync = not values.get("vsync", true)
			Settings.apply_display(values)
		"fps_limit":
			values.fps_limit = Settings.cycle(Settings.FPS_LIMITS, int(values.fps_limit), step)
			Settings.apply_display(values)
		"ui_scale":
			values.ui_scale = Settings.cycle(Settings.UI_SCALES, int(values.ui_scale), step)
			Settings.apply_display(values)
		"text_size":
			values.text_size = Settings.cycle(Settings.TEXT_SIZES, int(values.text_size), step)
			Settings.apply_display(values)
		"piece_symbols", "reduce_motion":
			values[current_row()] = not values.get(current_row(), false)


## Neue Taste für cmd abfragen: der nächste Tastendruck wird die Haupttaste (Esc bricht ab).
func _start_capture(cmd: StringName) -> void:
	_capturing = cmd
	_router().capture_next_key(func(code: int):
		var c := _capturing
		_capturing = &""
		if c != &"" and code != KEY_NONE:
			values.keys = InputRouterScript.rebind(values.keys, c, code)
			_apply_keys()
		if is_inside_tree():
			_render())


## Das Autoload InputRouter (im Baum); über den Pfad, damit das Skript auch ohne Autoload übersetzt.
func _router() -> Node:
	return Engine.get_main_loop().root.get_node("InputRouter")


func _cancel_capture() -> void:
	if _capturing != &"":
		_capturing = &""
		_router().cancel_capture()


func _apply_keys() -> void:
	_router().set_key_bindings(values.keys)


func _exit_tree() -> void:
	_cancel_capture()
	get_viewport().size_changed.disconnect(_render)
	var r := get_node_or_null("/root/InputRouter")
	if r != null:
		r.wheel.disconnect(_on_wheel)
		r.window_mode_changed.disconnect(_on_window_mode)
		r.touch_mode_changed.disconnect(_on_touch_mode)


func _close() -> void:
	_cancel_capture()
	_save()
	closed.emit(values.duplicate())


func _save() -> void:
	if save_path != "":
		var err := Settings.save_settings(values, save_path)
		if err != OK:
			push_warning("Optionen nicht gespeichert (%s)" % error_string(err))


func value_text(key: String) -> String:
	match key:
		"music", "sfx", "ambient":
			var v := int(values.get(key, Settings.DEFAULTS[key]))
			return "⯇ %s ⯈" % ("aus" if v == 0 else "%d / %d" % [v, Settings.VOLUME_MAX])
		"hold_to_show", "open_res", "vsync", "vibration":
			return "⯇ %s ⯈" % ("an" if values.get(key, Settings.DEFAULTS[key]) else "aus")
		"bot_speed":
			return "⯇ %s ⯈" % Settings.speed_name(str(values.get(key, "normal")))
		"yield_table":
			return "⯇ %s ⯈" % Settings.yield_table_name(str(values.get(key, "storm")))
		"window_mode":
			return "⯇ %s ⯈" % Settings.window_mode_name(values.window_mode)
		"language":
			return "⯇ %s ⯈" % Settings.language_name(values.language)
		"resolution":
			return "⯇ %s ⯈" % String(values.resolution).replace("x", " × ")
		"quality":
			return "⯇ %s ⯈" % Settings.quality_name(values.quality)
		"msaa":
			return "⯇ %s ⯈" % ("aus" if int(values.msaa) == 0 else "%d×" % int(values.msaa))
		"fps_limit":
			return "⯇ %s ⯈" % ("unbegrenzt" if int(values.fps_limit) == 0 else "%d" % int(values.fps_limit))
		"ui_scale":
			return "⯇ %d %% ⯈" % int(values.ui_scale)
		"text_size":
			return "⯇ %d %% ⯈" % int(values.text_size)
		"piece_symbols", "reduce_motion":
			return "⯇ %s ⯈" % ("an" if values.get(key, false) else "aus")
	if key.begins_with("key_") and key != "key_reset":
		var cmd := StringName(key.substr(4))
		if cmd == _capturing:
			return "… Taste drücken"
		return ControllerType.keycode_label(InputRouterScript.primary_key(values.keys, cmd))
	return ""


func _render() -> void:
	for c in _list.get_children():
		# Nicht sofort entfernen: Bis zum Ende des Bildes trifft die Maus noch die alten, angeordneten Zeilen (hover).
		c.queue_free()
	UITheme.reserve_lines(_hint, HINTS.values().map(func(x): return x[0]), LIST_W - 60.0)
	# Fenster aus _shown Zeilen, das der Auswahl folgt.
	_strip = false
	_shown = visible_rows(get_viewport_rect().size.y) if is_inside_tree() else MAX_VISIBLE
	if is_inside_tree():
		# Passt die Spalte (Bereiche und „Zurück“) nicht neben Liste, Erklärung und Tasten, stehen die Bereiche oben.
		var pitch := row_h() + ROW_GAP
		var side := float(_shown) * pitch - ROW_GAP
		var box := _list.get_parent() as VBoxContainer
		for c in box.get_children():
			if c != _list and c.visible:
				side += (c as Control).get_combined_minimum_size().y + box.get_theme_constant("separation")
		if float(_groups.size() + 1) * pitch - ROW_GAP > side:
			_strip = true
			_shown = visible_rows(get_viewport_rect().size.y)
	_place_cats()
	# Die Liste ist auf jeder Seite gleich hoch: Die Tafel wächst und schrumpft nicht beim Wechseln.
	_list.custom_minimum_size.y = _shown * (row_h() + ROW_GAP) - ROW_GAP
	_lo = 0
	_hi = rows.size()
	if page == "main" and not _groups.is_empty():
		# Hauptseite: nur die Zeilen des Bereichs, in dem die Auswahl steht („Zurück“ steht bei den Bereichen).
		# Hat ein Bereich mehr Zeilen, als ins Bild passen, blättert er in sich.
		var g: Dictionary = _groups[_group_at(_index)]
		_lo = int(g.start)
		_hi = _lo + int(g.size)
	var at := clampi(_index, _lo, _hi - 1)
	_first = clampi(_first, maxi(_lo, at - _shown + 1), mini(at, maxi(_lo, _hi - _shown)))
	var last := mini(_hi, _first + _shown)
	_render_cats()
	for i in range(_first, last):
		var key: String = rows[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.row_box(i == _index))
		var line := HBoxContainer.new()
		# Inhalt in festem Platzhalter: Schriftzeichen aus Ersatzschriften (⯇ ✎) ändern die Zeilenhöhe nicht.
		row.add_child(UITheme.fixed_slot(line, row_h() - 8.0))
		var name_l := Label.new()
		name_l.text = LABELS[key]
		name_l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.add_theme_color_override("font_color", UITheme.row_text_color(i == _index))
		var val_l := ValueCell.make(value_text(key), UITheme.fs(UITheme.FS_SUBHEAD), UITheme.row_text_color(i == _index), i == _index,
			ValueCell.WIDTH_WIDE if key in GRAPHICS_ROWS or key in DISPLAY_ROWS else ValueCell.WIDTH)
		line.add_child(name_l)
		line.add_child(val_l)
		_list.add_child(row)
		# Lange Namen (Englisch, große Schrift) werden kleiner statt über den Rahmen zu ragen.
		UITheme.fit_text(name_l, UITheme.fs(UITheme.FS_SUBHEAD), UITheme.MIN_FONT)
	var hk := current_row()
	if hk.begins_with("key_") and hk != "key_reset":
		hk = "key_wait" if _capturing != &"" else "key"
	var h: Array = HINTS[hk]
	var web_hint := {"window_mode": WEB_WINDOW_HINT}
	_hint.text = ControllerType.hint_text(kind, web_hint[hk] if web_hint.has(hk) and WebEnv.is_web() else h[0])

	KeyHints.fill(_keys, kind, h[1])
	_list.queue_redraw()


## Bereichsspalte: je Bereich eine Zeile (der aktuelle in Goldlicht mit Rahmen), unten auf der Hauptseite „Zurück“.
func _render_cats() -> void:
	for c in _cats.get_children():
		c.queue_free()
	var cur := -1
	if page == "main":
		cur = _group_at(_index) if current_row() != "back" else -1
	else:
		for g in _groups.size():
			if str(_groups[g].id) == str(PAGE_CAT.get(page, "")):
				cur = g
	for g in _groups.size():
		_cats.add_child(_cat_row(str(_groups[g].text), g == cur, false))
	_back_at = -1
	if page == "main":
		if not _strip:
			var gap := Control.new()
			gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_cats.add_child(gap)
		_back_at = _groups.size() + (0 if _strip else 1)
		_cats.add_child(_cat_row(LABELS["back"], current_row() == "back", true))
	_cats.queue_redraw()


## Spalte links neben der Liste oder – auf niedrigem Bild – Leiste an der Stelle des Titels (nur Hauptseite; auf
## der Unterseite steht dort wieder der Titel).
func _place_cats() -> void:
	var want: Node = _outer if _strip else _body
	if _cats.get_parent() != want:
		_cats.get_parent().remove_child(_cats)
		want.add_child(_cats)
		want.move_child(_cats, 1 if _strip else 0)
	_cats.vertical = not _strip
	_cats.custom_minimum_size.x = 0.0 if _strip else CAT_W
	_cats.visible = not _strip or page == "main"
	_title.visible = not _strip or page != "main"


## Zeile der Spalte. Bereich: schlicht, der aktuelle mit Goldlicht und Rahmen. „Zurück“: wie ein Knopf, gewählt
## wie jede gewählte Zeile. Feste Höhe wie die Zeilen rechts.
func _cat_row(text: String, current: bool, button: bool) -> Control:
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBox
	if button:
		sb = UITheme.row_button_box(current)
	else:
		sb = UITheme.row_box(false).duplicate()
		if current:
			sb.bg_color = Color(UITheme.LEATHER, 0.9)
			sb.border_color = UITheme.OLD_GOLD
		else:
			sb.bg_color = Color(UITheme.LEATHER, 0.0)
			sb.border_color = Color(UITheme.BRASS_DARK, 0.0)
	if _strip:
		# Leiste: sieben Felder nebeneinander, der Text braucht die Breite.
		sb = sb.duplicate()
		sb.content_margin_left = 4
		sb.content_margin_right = 4
	row.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if button or _strip:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _strip:
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
	l.add_theme_color_override("font_color", UITheme.row_text_color(current) if button or current else UITheme.PARCHMENT_DIM)
	row.add_child(UITheme.fixed_slot(l, row_h() - 8.0))
	UITheme.fit_text(l, UITheme.fs(UITheme.FS_SUBHEAD), UITheme.MIN_FONT)
	return row


## Feine Linie zwischen Spalte und Liste (im Abstand, verschiebt nichts).
func _draw_cat_rule() -> void:
	if _strip:
		return
	var x := _cats.size.x + UITheme.GAP_XL * 0.5
	_cats.draw_line(Vector2(x, 2), Vector2(x, _cats.size.y - 2), Color(UITheme.GOLD_SHADE, 0.7), 1.0)
