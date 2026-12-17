extends RefCounted
## Spieleinstellungen: laden, prüfen, speichern (user://settings.cfg) und auf Audio-Busse anwenden.
## Nutzung: const Settings = preload("res://scripts/core/settings.gd")
##          var s := Settings.load_settings()   # fehlende/kaputte Werte -> Standard
##          Settings.save_settings(s)

const InputRouterScript = preload("res://scripts/autoload/input_router.gd")
const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")

const PATH := "user://settings.cfg"
const SECTION := "optionen"
## Lautstärke in Stufen 0..VOLUME_MAX (0 = stumm).
const VOLUME_MAX := 10
const BUS_MUSIC := "Musik"
const BUS_SFX := "Effekte"
## Brettgrößen wie in der Lobby: [Preset, Anzeigename].
const BOARD_SIZES: Array = [["standard", "Normal"], ["gross", "Groß"], ["riesig", "Sehr groß"]]
## Tempo der Computer: [Wert, Anzeigename]; die Faktoren stehen in balance.json (bot_pace).
const BOT_SPEEDS: Array = [["slow", "Langsam"], ["normal", "Normal"], ["fast", "Schnell"], ["very_fast", "Sehr schnell"]]
## Ertragstafel: immer (ausführlich, wartet auf A), nur bei Sturm (kurz, schließt von selbst), nie.
const YIELD_TABLES: Array = [["always", "immer"], ["storm", "nur bei Sturm"], ["never", "nie"]]

## Anzeige: Fenstermodus [Wert, Anzeigename].
const WINDOW_MODES: Array = [["window", "Fenster"], ["fullscreen", "Vollbild"], ["borderless", "Randloses Fenster"]]
## Fenstergrößen im Fenstermodus (Breite x Höhe).
const RESOLUTIONS: Array = ["1280x720", "1600x900", "1920x1080", "2560x1440", "3840x2160"]
## Bildratenlimit; 0 = unbegrenzt.
const FPS_LIMITS: Array = [30, 60, 120, 144, 0]
## Größe der Bedienoberfläche in Prozent.
const UI_SCALES: Array = [90, 100, 110, 125]
## Schriftgröße (Barrierefreiheit) in Prozent der normalen Größe.
const TEXT_SIZES: Array = [100, 115, 130]
## Sprache: [Wert, Anzeigename]; "auto" = Systemsprache (Deutsch, sonst Englisch).
const LANGUAGES: Array = [["auto", "Systemsprache"], ["de", "Deutsch"], ["en", "English"]]

const DEFAULTS := {
	"music": 7,
	"sfx": 8,
	"hold_to_show": false,
	"open_res": true,
	"board": "standard",
	"bot_speed": "normal",
	## Erster Start bildschirmfüllend (randlos); gespeicherte Einstellungen bleiben.
	"window_mode": "borderless",
	"resolution": "1280x720",
	"vsync": true,
	"fps_limit": 0,
	"ui_scale": 100,
	"language": "auto",
	"text_size": 100,
	## Kleine Volkssymbole auf Siedlungen, Städten und Straßen (Hilfe bei Farbsehschwäche).
	"piece_symbols": false,
	## Bewegung reduzieren: Umgebung steht still, Effekte ohne Wackeln (BoardView.set_calm(0)).
	"reduce_motion": false,
	## Tafel „Ertrag dieser Runde“ nach dem Würfeln (YIELD_TABLES).
	"yield_table": "storm",
	## Frage „Zum ersten Mal hier?“ beim ersten Start schon beantwortet (main_menu.gd).
	"welcomed": false,
	## Geänderte Tastaturbelegung {Befehl: Keycode}; leer = Grundbelegung.
	"keys": {},
}


static func defaults() -> Dictionary:
	return DEFAULTS.duplicate(true)


## Bringt beliebige Werte in einen gültigen Zustand (falsche Typen/Bereiche -> Standard bzw. begrenzt).
static func sanitize(raw: Dictionary) -> Dictionary:
	var s := defaults()
	for key in ["music", "sfx"]:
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
	if typeof(raw.get("resolution")) == TYPE_STRING and raw.resolution in RESOLUTIONS:
		s.resolution = raw.resolution
	if typeof(raw.get("language")) == TYPE_STRING and language_index(raw.language) >= 0:
		s.language = raw.language
	if typeof(raw.get("vsync")) == TYPE_BOOL:
		s.vsync = raw.vsync
	for key in ["piece_symbols", "reduce_motion", "welcomed"]:
		if typeof(raw.get(key)) == TYPE_BOOL:
			s[key] = raw[key]
	if typeof(raw.get("keys")) == TYPE_DICTIONARY:
		var used := {}
		for cmd in raw.keys:
			var code = raw.keys[cmd]
			if InputRouterScript.PRIMARY.has(StringName(str(cmd))) and (typeof(code) == TYPE_INT or typeof(code) == TYPE_FLOAT) \
					and int(code) > 0 and not int(code) in InputRouterScript.FIXED_KEYS and not used.has(int(code)):
				used[int(code)] = true
				s.keys[str(cmd)] = int(code)
	for key in ["fps_limit", "ui_scale", "text_size"]:
		var v = raw.get(key)
		var allowed: Array = FPS_LIMITS if key == "fps_limit" else (UI_SCALES if key == "ui_scale" else TEXT_SIZES)
		if (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and int(v) in allowed:
			s[key] = int(v)
	return s


static func load_settings(path := PATH) -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return defaults()
	var raw := {}
	for key in DEFAULTS:
		if cf.has_section_key(SECTION, key):
			raw[key] = cf.get_value(SECTION, key)
	# Optionsdatei aus einer älteren Version: kein erster Start mehr, die Frage entfällt.
	if not raw.is_empty() and not raw.has("welcomed"):
		raw["welcomed"] = true
	return sanitize(raw)


## Speichert die (geprüften) Einstellungen. Liefert den Godot-Fehlercode.
static func save_settings(s: Dictionary, path := PATH) -> int:
	var clean := sanitize(s)
	var cf := ConfigFile.new()
	for key in clean:
		cf.set_value(SECTION, key, clean[key])
	return cf.save(path)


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


## Wendet Fenstermodus, Fenstergröße, VSync, Bildratenlimit und UI-Größe an.
## Ohne Fenster (headless, Tests) wird nur die UI-Größe und das Bildratenlimit gesetzt.
static func apply_display(s: Dictionary) -> void:
	var c := sanitize(s)
	Engine.max_fps = int(c.fps_limit)
	UIThemeScript.text_scale = float(c.text_size) / 100.0
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.content_scale_factor = float(c.ui_scale) / 100.0
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if c.vsync else DisplayServer.VSYNC_DISABLED)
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
			var screen := DisplayServer.window_get_current_screen()
			var usable := DisplayServer.screen_get_usable_rect(screen)
			var want := resolution_size(c.resolution)
			# Nie größer als der Bildschirm.
			want = Vector2i(mini(want.x, usable.size.x), mini(want.y, usable.size.y))
			DisplayServer.window_set_size(want)
			DisplayServer.window_set_position(usable.position + (usable.size - want) / 2)


## Lautstärkestufe -> Dezibel (0 = stumm).
static func volume_db(level: int) -> float:
	if level <= 0:
		return -80.0
	return linear_to_db(float(clampi(level, 0, VOLUME_MAX)) / VOLUME_MAX)


## Legt die Busse "Musik" und "Effekte" an, falls nötig, und setzt ihre Lautstärke.
## Spätere Sounds spielen einfach auf diesen Bussen.
static func apply_audio(s: Dictionary) -> void:
	for pair in [[BUS_MUSIC, int(s.get("music", DEFAULTS.music))], [BUS_SFX, int(s.get("sfx", DEFAULTS.sfx))]]:
		var idx := AudioServer.get_bus_index(pair[0])
		if idx < 0:
			AudioServer.add_bus()
			idx = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, pair[0])
			AudioServer.set_bus_send(idx, "Master")
		AudioServer.set_bus_volume_db(idx, volume_db(pair[1]))
		AudioServer.set_bus_mute(idx, pair[1] <= 0)
