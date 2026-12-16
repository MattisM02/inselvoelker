extends RefCounted
## Spieleinstellungen: laden, prüfen, speichern (user://settings.cfg) und auf Audio-Busse anwenden.
## Nutzung: const Settings = preload("res://scripts/core/settings.gd")
##          var s := Settings.load_settings()   # fehlende/kaputte Werte -> Standard
##          Settings.save_settings(s)

const PATH := "user://settings.cfg"
const SECTION := "optionen"
## Lautstärke in Stufen 0..VOLUME_MAX (0 = stumm).
const VOLUME_MAX := 10
const BUS_MUSIC := "Musik"
const BUS_SFX := "Effekte"
## Brettgrößen wie in der Lobby: [Preset, Anzeigename].
const BOARD_SIZES: Array = [["standard", "Normal"], ["gross", "Groß"], ["riesig", "Sehr groß"]]
## Tempo der Computer: [Wert, Anzeigename]; die Faktoren stehen in balance.json (bot_pace).
const BOT_SPEEDS: Array = [["slow", "Langsam"], ["normal", "Normal"], ["fast", "Schnell"]]

const DEFAULTS := {
	"music": 7,
	"sfx": 8,
	"hold_to_show": false,
	"open_res": true,
	"board": "standard",
	"bot_speed": "normal",
	# Prototyp Brett-Stil (Stimmung wie Tiny Glade): weiches Sonnenlicht, Pastell, Gras, Tilt-Shift.
	# Umschalten: hier, per Startparameter -- --stil=tinyglade|heute oder im Spiel mit F7.
	"stil_tinyglade": false,
}


static func defaults() -> Dictionary:
	return DEFAULTS.duplicate()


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
	if typeof(raw.get("stil_tinyglade")) == TYPE_BOOL:
		s.stil_tinyglade = raw.stil_tinyglade
	return s


static func load_settings(path := PATH) -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return defaults()
	var raw := {}
	for key in DEFAULTS:
		if cf.has_section_key(SECTION, key):
			raw[key] = cf.get_value(SECTION, key)
	return sanitize(raw)


## Speichert die (geprüften) Einstellungen. Liefert den Godot-Fehlercode.
static func save_settings(s: Dictionary, path := PATH) -> int:
	var clean := sanitize(s)
	var cf := ConfigFile.new()
	for key in clean:
		cf.set_value(SECTION, key, clean[key])
	return cf.save(path)


## Brett-Stil-Prototyp an? Startparameter -- --stil=tinyglade bzw. --stil=heute gehen der Einstellung vor.
static func tinyglade(s: Dictionary) -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--stil=tinyglade":
			return true
		if a == "--stil=heute":
			return false
	return bool(s.get("stil_tinyglade", false))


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


static func speed_name(speed: String) -> String:
	var i := speed_index(speed)
	return BOT_SPEEDS[i][1] if i >= 0 else speed


static func board_name(preset: String) -> String:
	var i := board_index(preset)
	return BOARD_SIZES[i][1] if i >= 0 else preset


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
