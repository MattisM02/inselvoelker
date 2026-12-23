extends PanelContainer
## Abspann „Mitwirkende“ aus dem Hauptmenü: Entwicklung, Grafik, Musik, Töne, Schriften, Engine.
## Der Text läuft langsam nach oben; Hoch/Runter scrollt von Hand. A, B oder „Zurück“ schließt.

signal closed

const UITheme = preload("res://scripts/ui/ui_theme.gd")

## Geschwindigkeit des automatischen Laufs in Pixel pro Sekunde.
const AUTO_SPEED := 22.0
## Pause nach einem Hoch/Runter von Hand, bevor der Text wieder von selbst läuft.
const MANUAL_PAUSE := 4.0
const STEP := 60.0

## Abschnitte: [Überschrift, [Zeilen]]. Zeilen sind Spielertexte und werden übersetzt.
const SECTIONS: Array = [
	["Idee und Spielleitung", ["Mattis"]],
	["Programmierung", ["Claude (Anthropic) im Auftrag von Mattis", "Godot Engine 4.8, GDScript"]],
	["3D-Modelle", ["Landfelder, Spielfiguren, Würfel und Hafen: mit Higgsfield erzeugt (Tripo 3D)"]],
	["Bilder", ["Karten, Porträts und Wappen: mit Higgsfield erzeugt (GPT Image 2.6, Nano Banana)"]],
	["Musik", ["Alle Stücke: mit Higgsfield erzeugt (ElevenLabs Music)"]],
	["Töne", [
		"Kenney (kenney.nl), CC0 1.0: Casino Audio, Impact Sounds, Interface Sounds, Music Jingles, RPG Audio",
		"Weitere Töne: mit Higgsfield erzeugt (Mirelo)",
	]],
	["Schriften", [
		"Alegreya – The Alegreya Project Authors, SIL Open Font License 1.1",
		"Cinzel Decorative – Natanael Gama, SIL Open Font License 1.1",
		"Noto Sans Symbols 2 – The Noto Project Authors, SIL Open Font License 1.1",
	]],
	["Engine", [
		"Godot Engine – godotengine.org",
		"© 2014-present Godot Engine contributors, © 2007-2014 Juan Linietsky, Ariel Manzur",
		"MIT-Lizenz; weitere Lizenzen der Engine: godotengine.org/license",
	]],
	["Danke", ["an alle, die Probe gespielt haben"]],
]

var _scroll: ScrollContainer
var _pause := 0.0
## Laufender Bildlauf als Kommazahl (ScrollContainer kennt nur ganze Pixel).
var _pos := 0.0


## Platz für die Tafel (vom Hauptmenü): auf kleiner Fläche (1024×576) niedriger, der Abspann läuft dann
## in einem kürzeren Fenster; die Fußzeile bleibt im Bild.
func fit_room(room: Vector2) -> void:
	var h := clampf(room.y, 320.0, 520.0)
	custom_minimum_size.y = h
	_scroll.custom_minimum_size.y = 400.0 - (520.0 - h)


func _init() -> void:
	custom_minimum_size = Vector2(760, 520)
	UITheme.menu_panel(self)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title := UITheme.title_label("Mitwirkende", UITheme.FS_HEADING)
	title.draw.connect(UITheme.draw_head_divider.bind(title))
	box.add_child(title)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, 400)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_scroll)
	var list := VBoxContainer.new()
	list.name = "Liste"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	_scroll.add_child(list)
	for sec in SECTIONS:
		var head := UITheme.label(sec[0], "bold", UITheme.GOLD)
		head.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(head)
		for line in sec[1]:
			var l := UITheme.label(line, "body", UITheme.PARCHMENT)
			l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			list.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 14)
		list.add_child(gap)
	var ver := UITheme.label(version_text(), "body", UITheme.PARCHMENT_DIM)
	ver.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(ver)


## Versionsnummer aus project.godot (application/config/version).
static func version_text() -> String:
	return "Version %s" % str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## Alle Texte des Abspanns (für die Übersetzungsprüfung).
static func all_texts() -> Array:
	var out: Array = ["Mitwirkende"]
	for sec in SECTIONS:
		out.append(sec[0])
		out.append_array(sec[1])
	return out


func _process(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		return
	var bar := _scroll.get_v_scroll_bar()
	var max_v := maxf(bar.max_value - bar.page, 0.0)
	if max_v <= 0.0:
		return
	_pos += AUTO_SPEED * delta
	if _pos > max_v + 80.0:
		_pos = 0.0
	_scroll.scroll_vertical = int(minf(_pos, max_v))


func handle(cmd: StringName) -> void:
	match cmd:
		&"up", &"down":
			_pos = clampf(float(_scroll.scroll_vertical) + (STEP if cmd == &"down" else -STEP), 0.0, 100000.0)
			_scroll.scroll_vertical = int(_pos)
			_pos = float(_scroll.scroll_vertical)
			_pause = MANUAL_PAUSE
		&"accept", &"back", &"start":
			closed.emit()


## Maus: Klick irgendwo schließt (wie A).
func hover(_pos_unused: Vector2) -> StringName:
	return &"accept"
