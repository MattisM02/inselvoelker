extends RefCounted
## Spieleinstellungen: laden, prüfen, speichern (user://settings.cfg) und auf Audio-Busse anwenden.
## Nutzung: const Settings = preload("res://scripts/core/settings.gd")
##          var s := Settings.load_settings()   # fehlende/kaputte Werte -> Standard
##          Settings.save_settings(s)

const InputRouterScript = preload("res://scripts/autoload/input_router.gd")
const SafeFile = preload("res://scripts/core/safe_file.gd")
const Tempo = preload("res://scripts/core/tempo.gd")
const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")
const TouchScale = preload("res://scripts/ui/touch_scale.gd")
const WebEnv = preload("res://scripts/platform/web_env.gd")

const PATH := "user://settings.cfg"
const SECTION := "optionen"
## Lautstärke in Stufen 0..VOLUME_MAX (0 = stumm).
const VOLUME_MAX := 10
const BUS_MUSIC := "Musik"
const BUS_SFX := "Effekte"
## Meer, Wind und Möwen (Audio-Autoload), leise unter der Musik.
const BUS_AMBIENT := "Umgebung"
## Brettgrößen wie in der Lobby: [Preset, Anzeigename].
const BOARD_SIZES: Array = [["sehr_klein", "Sehr klein"], ["klein", "Klein"], ["standard", "Normal"], ["gross", "Groß"], ["riesig", "Sehr groß"]]
## Spielgeschwindigkeit (Schlüssel „bot_speed“): [Wert, Anzeigename]; die Faktoren stehen in tempo.gd.
const BOT_SPEEDS: Array = [["slow", "Langsam"], ["normal", "Normal"], ["fast", "Schnell"], ["very_fast", "Sehr schnell"]]
## Ertragstafel: immer (ausführlich, wartet auf A), nur bei Sturm (kurz, schließt von selbst), nie.
const YIELD_TABLES: Array = [["always", "immer"], ["storm", "nur bei Sturm"], ["never", "nie"]]

## Anzeige: Fenstermodus [Wert, Anzeigename].
const WINDOW_MODES: Array = [["window", "Fenster"], ["fullscreen", "Vollbild"], ["borderless", "Randloses Fenster"]]
## Fenstergrößen im Fenstermodus (Breite x Höhe).
const RESOLUTIONS: Array = ["1280x720", "1600x900", "1920x1080", "2560x1440", "3840x2160"]
## Bildratenlimit; 0 = unbegrenzt.
const FPS_LIMITS: Array = [30, 60, 120, 144, 0]
## Grafikstufen: [Wert, Anzeigename, Kantenglättung, 3D-Auflösung, Schattenkarte, Schattenfilter].
## Die Stufe setzt auch die Kantenglättung; diese bleibt danach einzeln wählbar.
const QUALITIES: Array = [
	["low", "Niedrig", 0, 0.75, 2048, RenderingServer.SHADOW_QUALITY_SOFT_LOW],
	["medium", "Mittel", 2, 1.0, 3072, RenderingServer.SHADOW_QUALITY_SOFT_LOW],
	["high", "Hoch", 4, 1.0, 4096, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM],
]
## Kantenglättung (MSAA) der 3D-Ansicht; 0 = aus.
const MSAA_LEVELS: Array = [0, 2, 4]
const MSAA_MODES := {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}
## Größe der Bedienoberfläche in Prozent.
const UI_SCALES: Array = [90, 100, 110, 125]
## Schriftgröße (Barrierefreiheit) in Prozent der normalen Größe.
const TEXT_SIZES: Array = [100, 115, 130]
## Sprache: [Wert, Anzeigename]; "auto" = Systemsprache (Deutsch, sonst Englisch).
const LANGUAGES: Array = [["auto", "Systemsprache"], ["de", "Deutsch"], ["en", "English"]]

## Version der Optionsdatei. Ältere wandelt load_settings um:
##   1 (ohne Eintrag): Lautstärke linear in der Amplitude (bis 23.12.2026, #337) · 2: Stufen zu je 3 dB
const FILE_VERSION := 2
## Unix-Zeit, ab der die 3-dB-Stufen galten (#337, 23.12.2026 10:35 MEZ).
const LINEAR_UNTIL := 1798018516

const DEFAULTS := {
	"version": FILE_VERSION,
	"music": 8,
	"sfx": 9,
	"ambient": 8,
	## Controller-Vibration bei eigenem Zug, einer 7 und beim Sieg (game_screen.gd).
	"vibration": true,
	"hold_to_show": false,
	"open_res": true,
	"board": "standard",
	"bot_speed": "normal",
	## Erster Start bildschirmfüllend (randlos); gespeicherte Einstellungen bleiben.
	"window_mode": "borderless",
	"resolution": "1280x720",
	"vsync": true,
	"fps_limit": 0,
	"quality": "high",
	"msaa": 4,
	"ui_scale": 100,
	"language": "auto",
	"text_size": 100,
	## Kleine Volkssymbole auf Siedlungen, Städten und Straßen (Hilfe bei Farbsehschwäche).
	"piece_symbols": true,
	## Bewegung reduzieren: Umgebung steht still, Effekte ohne Wackeln (BoardView.set_calm(0)).
	"reduce_motion": false,
	## Tafel „Ertrag dieser Runde“ nach dem Würfeln (YIELD_TABLES).
	"yield_table": "storm",
	## Frage „Zum ersten Mal hier?“ beim ersten Start schon beantwortet (main_menu.gd).
	"welcomed": false,
	## Geänderte Tastaturbelegung {Befehl: Keycode}; leer = Grundbelegung.
	"keys": {},
	## Fenster beim letzten Beenden im Fenstermodus: [x, y, Breite, Höhe]; leer = mittig in Auflösungsgröße.
	"window_rect": [],
	## Bildschirm beim letzten Beenden (zweiter Monitor); -1 = wo das System das Fenster öffnet.
	"screen": -1,
	## Zuletzt in „Neues Spiel“ gewählt: {mode, controllers, players, board, win, win_touched}; leer = Vorgaben.
	"last_game": {},
	## Zuletzt gestartete Runde je Modus ("classic", "archipel"): Plätze [{people, bot, level}] in Sitzreihenfolge.
	## Die Lobby schlägt damit dasselbe Volk und dieselben Computer vor (lobby.gd, defaults.last_seats).
	"last_seats": {},
}


static func defaults() -> Dictionary:
	return DEFAULTS.duplicate(true)


## Bringt beliebige Werte in einen gültigen Zustand (falsche Typen/Bereiche -> Standard bzw. begrenzt).
static func sanitize(raw: Dictionary) -> Dictionary:
	var s := defaults()
	for key in ["music", "sfx", "ambient"]:
		var v = raw.get(key)
		if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
			s[key] = clampi(int(v), 0, VOLUME_MAX)
	if typeof(raw.get("hold_to_show")) == TYPE_BOOL:
		s.hold_to_show = raw.hold_to_show
	if typeof(raw.get("open_res")) == TYPE_BOOL:
		s.open_res = raw.open_res
	if typeof(raw.get("board")) == TYPE_STRING and board_index(raw.board) >= 0:
		s.board = raw.board
	if typeof(raw.get("bot_speed")) == TYPE_STRING and speed_index(raw.bot_speed) >= 0:
		s.bot_speed = raw.bot_speed
	if typeof(raw.get("yield_table")) == TYPE_STRING and yield_table_index(raw.yield_table) >= 0:
		s.yield_table = raw.yield_table
	if typeof(raw.get("window_mode")) == TYPE_STRING and window_mode_index(raw.window_mode) >= 0:
		s.window_mode = raw.window_mode
	if typeof(raw.get("quality")) == TYPE_STRING and quality_index(raw.quality) >= 0:
		s.quality = raw.quality
	if typeof(raw.get("resolution")) == TYPE_STRING and raw.resolution in RESOLUTIONS:
		s.resolution = raw.resolution
	if typeof(raw.get("language")) == TYPE_STRING and language_index(raw.language) >= 0:
		s.language = raw.language
	if typeof(raw.get("vsync")) == TYPE_BOOL:
		s.vsync = raw.vsync
	for key in ["piece_symbols", "reduce_motion", "welcomed", "vibration"]:
		if typeof(raw.get(key)) == TYPE_BOOL:
			s[key] = raw[key]
	if typeof(raw.get("keys")) == TYPE_DICTIONARY:
		var used := {}
		for cmd in raw.keys:
			var code = raw.keys[cmd]
			if InputRouterScript.PRIMARY.has(StringName(str(cmd))) and (typeof(code) == TYPE_INT or typeof(code) == TYPE_FLOAT) \
					and int(code) > 0 and not int(code) in InputRouterScript.FIXED_KEYS and not int(code) in InputRouterScript.UNBINDABLE_KEYS and not used.has(int(code)):
				used[int(code)] = true
				s.keys[str(cmd)] = int(code)
	var wr = raw.get("window_rect")
	if typeof(wr) == TYPE_ARRAY and wr.size() == 4 and wr.all(func(v): return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) \
			and int(wr[2]) >= MIN_WINDOW.x and int(wr[3]) >= MIN_WINDOW.y and absi(int(wr[0])) < 100000 and absi(int(wr[1])) < 100000:
		s.window_rect = [int(wr[0]), int(wr[1]), int(wr[2]), int(wr[3])]
	if (typeof(raw.get("screen")) == TYPE_INT or typeof(raw.get("screen")) == TYPE_FLOAT) and int(raw.screen) >= -1 and int(raw.screen) < 64:
		s.screen = int(raw.screen)
	if typeof(raw.get("last_game")) == TYPE_DICTIONARY:
		s.last_game = clean_last_game(raw.last_game)
	if typeof(raw.get("last_seats")) == TYPE_DICTIONARY:
		for m in ["classic", "archipel"]:
			var seats := clean_last_seats(raw.last_seats.get(m))
			if not seats.is_empty():
				s.last_seats[m] = seats
	var lists := {"fps_limit": FPS_LIMITS, "msaa": MSAA_LEVELS, "ui_scale": UI_SCALES, "text_size": TEXT_SIZES}
	for key in lists:
		var v = raw.get(key)
		var allowed: Array = lists[key]
		if (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and int(v) in allowed:
			s[key] = int(v)
	return s


## Gemerkte Wahl aus „Neues Spiel“: nur bekannte Felder mit gültigen Werten (sonst fehlt das Feld).
static func clean_last_game(raw: Dictionary) -> Dictionary:
	var out := {}
	if str(raw.get("mode", "")) in ["classic", "archipel"]:
		out["mode"] = str(raw.mode)
	for key in ["controllers", "players", "win"]:
		var v = raw.get(key)
		if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
			out[key] = clampi(int(v), 1, 4 if key != "win" else 99)
	if typeof(raw.get("board")) == TYPE_STRING and board_index(raw.board) >= 0:
		out["board"] = raw.board
	if typeof(raw.get("win_touched")) == TYPE_BOOL:
		out["win_touched"] = raw.win_touched
	return out


## Gemerkte Plätze einer Runde: höchstens 4 Einträge {people, bot, level, name (nur selbst gewählte Namen
## von Menschen)}; alles andere fällt weg.
static func clean_last_seats(raw) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for st in raw:
		if out.size() >= 4 or typeof(st) != TYPE_DICTIONARY or typeof(st.get("people")) != TYPE_STRING:
			continue
		var e := {"people": str(st.people), "bot": typeof(st.get("bot")) == TYPE_BOOL and st.bot}
		if e.bot:
			e["level"] = str(st.get("level", ""))
		elif typeof(st.get("name")) == TYPE_STRING and st.name != "":
			e["name"] = str(st.name).left(24)
		out.append(e)
	return out


static func load_settings(path := PATH) -> Dictionary:
	var cf := ConfigFile.new()
	if SafeFile.load_config(cf, path) != OK:
		var first := defaults()
		if OS.get_environment("SteamDeck") == "1":  # setzt Steam auf dem Deck: dort Mittel als Vorgabe
			set_quality(first, "medium")
		if WebEnv.is_web() and DisplayServer.is_touchscreen_available():  # Handy und Tablet im Browser ebenso
			set_quality(first, "medium")
		return first
	var raw := {}
	for key in DEFAULTS:
		if cf.has_section_key(SECTION, key):
			raw[key] = cf.get_value(SECTION, key)
	# Optionsdatei aus einer älteren Version: kein erster Start mehr, die Frage entfällt.
	if not raw.is_empty() and not raw.has("welcomed"):
		raw["welcomed"] = true
	if not raw.is_empty() and not raw.has("version"):
		raw = upgrade(raw, FileAccess.get_modified_time(path))
	return sanitize(raw)


## Optionsdatei ohne Versionseintrag, zuletzt geschrieben zum Zeitpunkt written_at (Unix-Zeit): Bis #337
## (LINEAR_UNTIL) galt die alte Lautstärkekurve, die Regler werden auf gleich laut umgerechnet. Danach
## geschrieben (noch ohne Eintrag) gelten sie schon in 3-dB-Stufen.
static func upgrade(raw: Dictionary, written_at: int) -> Dictionary:
	var out := raw.duplicate()
	if written_at < LINEAR_UNTIL:
		for key in ["music", "sfx", "ambient"]:
			if typeof(out.get(key)) == TYPE_INT or typeof(out.get(key)) == TYPE_FLOAT:
				out[key] = level_from_linear(int(out[key]))
	out["version"] = FILE_VERSION
	return out


## Stufe der alten Lautstärkekurve (Amplitude Stufe/10) -> Stufe, die jetzt gleich laut klingt.
static func level_from_linear(old: int) -> int:
	if old <= 0:
		return 0
	var db := linear_to_db(float(mini(old, VOLUME_MAX)) / VOLUME_MAX)
	return clampi(roundi(VOLUME_MAX + db / VOLUME_STEP_DB), 1, VOLUME_MAX)


## Speichert die (geprüften) Einstellungen. Liefert den Godot-Fehlercode.
## Im echten Fenster gilt für Fenstermodus, -lage und Bildschirm immer, was gerade zu sehen ist: so überschreibt
## eine ältere Kopie der Einstellungen (Menü, Partie) nie einen Wechsel per F11 oder ein verschobenes Fenster.
static func save_settings(s: Dictionary, path := PATH) -> int:
	var clean := sanitize(s)
	if not _shown.is_empty():
		_remember_window()
		clean.window_mode = _shown.window_mode
		if _window_rect.size.x > 0:
			clean.window_rect = [_window_rect.position.x, _window_rect.position.y, _window_rect.size.x, _window_rect.size.y]
		clean.screen = DisplayServer.window_get_current_screen()
	var cf := ConfigFile.new()
	for key in clean:
		cf.set_value(SECTION, key, clean[key])
	return SafeFile.save_config(cf, path)


static func board_index(preset: String) -> int:
	for i in BOARD_SIZES.size():
		if BOARD_SIZES[i][0] == preset:
			return i
	return -1


static func speed_index(speed: String) -> int:
	for i in BOT_SPEEDS.size():
		if BOT_SPEEDS[i][0] == speed:
			return i
	return -1


static func yield_table_index(value: String) -> int:
	for i in YIELD_TABLES.size():
		if YIELD_TABLES[i][0] == value:
			return i
	return -1

static func yield_table_name(value: String) -> String:
	var i := yield_table_index(value)
	return YIELD_TABLES[i][1] if i >= 0 else value

## Spielgeschwindigkeit sofort für alles übernehmen, was ab jetzt abläuft.
static func apply_speed(s: Dictionary) -> void:
	var v := str(s.get("bot_speed", DEFAULTS.bot_speed))
	Tempo.stage = v if speed_index(v) >= 0 else str(DEFAULTS.bot_speed)


static func speed_name(speed: String) -> String:
	var i := speed_index(speed)
	return BOT_SPEEDS[i][1] if i >= 0 else speed


static func board_name(preset: String) -> String:
	var i := board_index(preset)
	return BOARD_SIZES[i][1] if i >= 0 else preset


static func language_index(lang: String) -> int:
	for i in LANGUAGES.size():
		if LANGUAGES[i][0] == lang:
			return i
	return -1


static func language_name(lang: String) -> String:
	var i := language_index(lang)
	return LANGUAGES[i][1] if i >= 0 else lang


static func quality_index(quality: String) -> int:
	for i in QUALITIES.size():
		if QUALITIES[i][0] == quality:
			return i
	return -1


static func quality_name(quality: String) -> String:
	var i := quality_index(quality)
	return QUALITIES[i][1] if i >= 0 else quality


## Auflösung der 3D-Welt setzen (nach einer Änderung der Grafikstufe und im Browser nach jeder Größenänderung).
## Geringere 3D-Auflösung nur über 1080p: darunter wären die Zahlen auf den Feldern unlesbar. Im Browser auf Handy
## und Tablet zusätzlich die Grenze aus WebEnv.cap_3d.
static func apply_3d_scale(root: Window) -> void:
	var s := scale_3d(_quality_scale, root.size.y)
	if WebEnv.is_web():
		s = minf(s, WebEnv.cap_3d(root.size, DisplayServer.is_touchscreen_available()))
	root.scaling_3d_scale = s


static func scale_3d(scale: float, height: int) -> float:
	return scale if height > 1080 else 1.0


## Grafikstufe wählen: setzt auch die passende Kantenglättung.
static func set_quality(s: Dictionary, quality: String) -> void:
	s.quality = quality
	s.msaa = QUALITIES[quality_index(quality)][2]


static func window_mode_index(mode: String) -> int:
	for i in WINDOW_MODES.size():
		if WINDOW_MODES[i][0] == mode:
			return i
	return -1


static func window_mode_name(mode: String) -> String:
	var i := window_mode_index(mode)
	return WINDOW_MODES[i][1] if i >= 0 else mode


## "1920x1080" -> Vector2i(1920, 1080); Unsinn -> 1280 x 720.
static func resolution_size(res: String) -> Vector2i:
	var parts := res.split("x")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		return Vector2i(int(parts[0]), int(parts[1]))
	return Vector2i(1280, 720)


## Nächster Wert einer Liste im Kreis (für Links/Rechts in den Optionen).
static func cycle(list: Array, current, step: int):
	var i := list.find(current)
	return list[posmod((i if i >= 0 else 0) + step, list.size())]


## Wendet Grafikstufe, Fenstermodus, Fenstergröße, VSync, Bildratenlimit und UI-Größe an.
## Ohne Fenster (headless, Tests) wird nur die UI-Größe und das Bildratenlimit gesetzt.
## F11: aus dem Vollbild (egal welcher Art) ins Fenster, aus dem Fenster ins randlose Vollbild.
static func toggled_window_mode(mode: String) -> String:
	return "window" if mode != "window" else "borderless"


## Schaltet den Fenstermodus um (F11, Alt+Enter) und merkt ihn sich in der Optionsdatei des Spiels (live_path).
## Liefert den neuen Modus.
static func toggle_fullscreen() -> String:
	var s: Dictionary = _shown.duplicate() if not _shown.is_empty() else load_settings(live_path if live_path != "" else PATH)
	s.window_mode = toggled_window_mode(s.window_mode)
	apply_display(s)
	if WebEnv.is_web():
		return shown_mode()  # im Browser gilt immer „Fenster“ beim Start; nichts merken
	if live_path != "":
		# Nur der Modus ändert sich in der Datei; andere, noch offene Änderungen speichern die Optionen selbst.
		var stored := load_settings(live_path)
		stored.window_mode = s.window_mode
		save_settings(stored, live_path)
	return s.window_mode


## Browser: Fenstermodi sind nur „Fenster“ und „Vollbild“ (der Tab bestimmt die Größe).
static func web_window_modes() -> Array:
	return ["window", "fullscreen"]


## Browser: Fenster/Vollbild der Seite. Beim Start bleibt es beim Fenster, weil Browser das Vollbild nur auf
## einen Klick oder Tastendruck hin erlauben; Größe, Lage und Bildschirm bestimmt der Browser.
static func _apply_web(c: Dictionary) -> void:
	var first := _shown.is_empty()
	var want_full: bool = c.window_mode != "window" and not first
	_shown = c.duplicate(true)
	_shown.window_mode = "fullscreen" if want_full else "window"
	var is_full := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED
	if want_full != is_full and not first:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if want_full else DisplayServer.WINDOW_MODE_WINDOWED)


## Browser: Die Seite zeigt etwas anderes als gewählt (Esc hat das Vollbild beendet oder der Browser hat es
## verweigert). Liefert den Modus, der jetzt gilt.
static func web_mode_seen(full: bool) -> String:
	_shown["window_mode"] = "fullscreen" if full else "window"
	return str(_shown.window_mode)


## Fenstermodus, der gerade zu sehen ist ("" ohne echtes Fenster, z. B. headless).
static func shown_mode() -> String:
	return str(_shown.get("window_mode", ""))


## Optionsdatei der laufenden Partie (main.gd); "" = Tests und Werkzeuge ohne Datei: F11 speichert nichts.
static var live_path := ""
## Zuletzt angewandte Einstellungen im echten Fenster (leer bis zum ersten apply_display, headless immer leer).
static var _shown := {}
## Lage und Größe des Fensters im Fenstermodus (beim Verlassen und beim Speichern gemerkt).
static var _window_rect := Rect2i()
## Kleinste Fenstergröße (Bildpunkte, auch die kleinste gemerkte Lage): 3/4 der Grundgröße 1280 × 720, kleiner
## gezogen würde die Schrift unlesbar.
const MIN_WINDOW := Vector2i(960, 540)


## Index des Bildschirms (usable: nutzbare Flächen), auf dem die Titelleiste des Fensters liegt, sonst -1.
## rect ist die Innenfläche (wie window_get_position/-size), title die Höhe der Titelleiste darüber.
static func rect_screen(rect: Rect2i, title: int, usable: Array) -> int:
	var grip := Vector2i(rect.position.x + rect.size.x / 2, rect.position.y - maxi(title, 0) / 2 - 1)
	for i in usable.size():
		var u: Rect2i = usable[i]
		if u.has_point(grip) and rect.position.y - title >= u.position.y:
			return i
	return -1


## Start mit --screen N (Tests, Probespiele auf dem Zweitbildschirm): dann keinen gemerkten Bildschirm und keine
## gemerkte Lage erzwingen. Godot reicht --screen nicht an OS.get_cmdline_args() weiter; ohne die Angabe öffnet das
## Fenster aber immer auf dem Hauptbildschirm. -1 = noch nicht bestimmt, 1 = Startbildschirm vorgegeben, 0 = frei.
static var start_screen_given := -1


static func _screen_from_cmdline() -> bool:
	if start_screen_given < 0:
		start_screen_given = 1 if DisplayServer.window_get_current_screen() != DisplayServer.get_primary_screen() else 0
	return start_screen_given == 1


static func _remember_window() -> void:
	if _shown.get("window_mode", "") == "window" and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		_window_rect = Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())


## Setzt das Fenster auf keep (falls sichtbar auf einem Bildschirm), sonst mittig in Größe want.
static func _place_window(keep: Rect2i, want: Vector2i) -> void:
	var title := maxi(0, DisplayServer.window_get_size_with_decorations().y - DisplayServer.window_get_size().y)
	if title == 0:
		title = 32  # vor dem ersten Bild meldet Windows noch keinen Rahmen
	if keep.size.x > 0 and not _screen_from_cmdline():
		var usable := []
		for i in DisplayServer.get_screen_count():
			usable.append(DisplayServer.screen_get_usable_rect(i))
		var on := rect_screen(keep, title, usable)
		if on >= 0:
			var u: Rect2i = usable[on]
			var size := Vector2i(mini(keep.size.x, u.size.x), mini(keep.size.y, u.size.y - title))
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(keep.position)
			return
	var screen := DisplayServer.window_get_current_screen()
	var area := DisplayServer.screen_get_usable_rect(screen)
	# Nie größer als der Bildschirm, Titelleiste immer sichtbar.
	var room := area.size - Vector2i(0, title)
	want = Vector2i(mini(want.x, room.x), mini(want.y, room.y))
	DisplayServer.window_set_size(want)
	DisplayServer.window_set_position(area.position + Vector2i(0, title) + (room - want) / 2)


## Bildtakt, solange das Fenster im Hintergrund ist (rausgetabbt, verdeckt, minimiert).
const BACKGROUND_FPS := 60
## Fenster hat den Fokus verloren. Windows bremst verdeckte oder minimierte Fenster mit Vsync auf wenige
## Bilder pro Sekunde; dann liefen Netz, Bots und Spiellogik kaum noch und Gäste online hingen fest.
## Im Hintergrund daher ohne Vsync mit festem Takt (BACKGROUND_FPS) weiterlaufen.
static var background := false
static var _fps_limit := 0
static var _vsync := true
## 3D-Auflösung der gewählten Grafikstufe (vor den Grenzen aus apply_3d_scale).
static var _quality_scale := 1.0


static func apply_display(s: Dictionary) -> void:
	var c := sanitize(s)
	_fps_limit = int(c.fps_limit)
	_vsync = bool(c.vsync)
	_apply_pacing()
	var tree := Engine.get_main_loop() as SceneTree
	UIThemeScript.text_scale = TouchScale.text_for(float(c.text_size) / 100.0, tree.root if tree != null else null)
	if tree != null and tree.root != null:
		TouchScale.user = float(c.ui_scale) / 100.0
		TouchScale.apply(tree.root)
		var q: Array = QUALITIES[quality_index(c.quality)]
		tree.root.msaa_3d = MSAA_MODES[c.msaa]
		_quality_scale = q[3]
		apply_3d_scale(tree.root)
		RenderingServer.directional_shadow_atlas_set_size(q[4], true)
		RenderingServer.directional_soft_shadow_filter_set_quality(q[5])
	if DisplayServer.get_name() == "headless":
		return
	if WebEnv.is_web():
		_apply_web(c)
		return
	# Kleiner gezogen würde die Schrift unlesbar (das Bild skaliert mit, siehe canvas_items).
	DisplayServer.window_set_min_size(MIN_WINDOW)
	var before: Dictionary = _shown
	if before.get("window_mode", "") == "window":
		_remember_window()
	_shown = c.duplicate(true)
	if before.is_empty() and c.screen >= 0 and c.screen < DisplayServer.get_screen_count() and not _screen_from_cmdline() \
			and c.window_mode != "window":
		# Vollbild auf dem Bildschirm vom letzten Mal (zweiter Monitor); im Fenster entscheidet die gemerkte Lage.
		DisplayServer.window_set_current_screen(c.screen)
	match c.window_mode:
		"fullscreen":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"borderless":
			# Randloses Fenster in Bildschirmgröße (kein exklusiver Vollbildmodus, schneller Fensterwechsel).
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var same_res: bool = before.get("resolution", "") == c.resolution
			if before.get("window_mode", "") == "window" and same_res:
				return  # schon im Fenster (z. B. VSync geändert): Fenster bleibt, wo und wie groß es ist
			var keep := Rect2i()
			if before.is_empty():
				var r: Array = c.window_rect
				if r.size() == 4:
					keep = Rect2i(r[0], r[1], r[2], r[3])
			elif same_res:
				keep = _window_rect  # aus dem Vollbild zurück: dieselbe Lage wie vorher
			_place_window(keep, resolution_size(c.resolution))


## Abstand zweier Lautstärkestufen (dB): Jede Stufe klingt gleich viel leiser, Stufe 1 liegt 27 dB unter voll.
## Vorher linear in der Amplitude: oben kaum hörbare Schritte (10→9: 0,9 dB), unten Sprünge (2→1: 6 dB).
const VOLUME_STEP_DB := 3.0


## Lautstärkestufe -> Dezibel (0 = stumm).
static func volume_db(level: int) -> float:
	if level <= 0:
		return -80.0
	return (clampi(level, 0, VOLUME_MAX) - VOLUME_MAX) * VOLUME_STEP_DB


## Legt die Busse "Musik", "Effekte" und "Umgebung" an, falls nötig, und setzt ihre Lautstärke.
## Spätere Sounds spielen einfach auf diesen Bussen.
static func apply_audio(s: Dictionary) -> void:
	for pair in [[BUS_MUSIC, int(s.get("music", DEFAULTS.music))], [BUS_SFX, int(s.get("sfx", DEFAULTS.sfx))],
			[BUS_AMBIENT, int(s.get("ambient", DEFAULTS.ambient))]]:
		var idx := AudioServer.get_bus_index(pair[0])
		if idx < 0:
			AudioServer.add_bus()
			idx = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, pair[0])
			AudioServer.set_bus_send(idx, "Master")
		AudioServer.set_bus_volume_db(idx, volume_db(pair[1]))
		AudioServer.set_bus_mute(idx, pair[1] <= 0)


## Fokus verloren/zurück (main.gd): Takt und Vsync passend setzen.
static func set_background(on: bool) -> void:
	background = on
	_apply_pacing()


## Im Vordergrund gilt die Einstellung; im Hintergrund kein Vsync und höchstens BACKGROUND_FPS
## (nie weniger als 30, damit Netz und Bots flüssig weiterlaufen).
static func _apply_pacing() -> void:
	if background:
		Engine.max_fps = maxi(30, mini(_fps_limit, BACKGROUND_FPS)) if _fps_limit > 0 else BACKGROUND_FPS
	else:
		Engine.max_fps = _fps_limit
	if DisplayServer.get_name() == "headless":
		return
	var vsync := _vsync and not background
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
