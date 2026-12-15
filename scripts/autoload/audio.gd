extends Node
## Soundeffekte und Musik (Autoload "Audio").
## Effekte laufen über den Bus "Effekte", Musik über "Musik" (Namen aus settings.gd, Busse in
## default_bus_layout.tres). Die Lautstärke regeln die Optionen über Settings.apply_audio().
## Spielereignisse: attach(game) verbindet game.event; welche Datei zu welchem Ereignis gehört,
## steht in sound_for(). Dateien: assets/sfx/<name>.ogg, Quellen in assets/sfx/LICENSES.md.

const SFX_DIR := "res://assets/sfx/"
const Settings = preload("res://scripts/core/settings.gd")
const SFX_BUS: String = Settings.BUS_SFX
const MUSIC_BUS: String = Settings.BUS_MUSIC
const POOL_SIZE := 8
const NAMES: Array[String] = [
	"dice", "build_road", "build_settlement", "build_city",
	"card_gain", "card_draw", "card_discard", "trade_ok", "trade_no",
	"storm", "steal", "ability", "bonus", "win",
	"ui_move", "ui_confirm", "ui_back", "join",
]
## Menütöne je Eingabebefehl (InputRouter).
const UI_SOUNDS := {
	&"up": "ui_move", &"down": "ui_move", &"left": "ui_move", &"right": "ui_move",
	&"accept": "ui_confirm", &"start": "ui_confirm", &"back": "ui_back",
}

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _game = null
## Wie oft jeder Effekt ausgelöst wurde (für Tests, z. B. ui_fuzz).
var played := {}


## Welcher Effekt gehört zu einem Spielereignis (game.event)? "" = keiner.
static func sound_for(kind: String, data: Dictionary) -> String:
	match kind:
		"rolled":
			return "dice"
		"built":
			return {"road": "build_road", "settlement": "build_settlement", "city": "build_city"}.get(data.get("kind", ""), "")
		"produced":
			for g in data.get("gains", []):
				for n in g:
					if int(n) > 0:
						return "card_gain"
			return ""
		"dev_bought", "dev_played":
			return "card_draw"
		"discarded":
			return "card_discard"
		"trade_done", "bank_trade":
			return "trade_ok"
		"trade_declined":
			return "trade_no"
		"storm":
			return "storm"
		"stolen", "monopoly":
			return "steal"
		"ability":
			return "ability"
		"longest_road", "largest_army":
			return "bonus"
		"win":
			return "win"
	return ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup()
	var router := get_node_or_null("/root/InputRouter")
	if router != null and not router.pressed.is_connected(_on_input):
		router.pressed.connect(_on_input)


## Busse, Effekte und Abspieler einmalig anlegen (auch bei Aufruf vor _ready, z. B. in Tests).
func _setup() -> void:
	if _music != null:
		return
	for n in NAMES:
		var path := SFX_DIR + n + ".ogg"
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
		else:
			push_warning("Audio: %s fehlt" % path)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = MUSIC_BUS
	add_child(_music)


## Spielt einen Effekt aus NAMES. Unbekannte Namen werden ignoriert.
func play(sound: String, volume_db := 0.0) -> void:
	_setup()
	var stream = _streams.get(sound)
	if stream == null:
		return
	played[sound] = int(played.get(sound, 0)) + 1
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.volume_db = volume_db
	# Headless (Tests, Dummy-Audiotreiber) wird nichts ausgegeben: Wiedergaben dort enden nie und
	# blieben beim Beenden als Speicherrest übrig („ObjectDB instances were leaked“).
	if should_play(p.is_inside_tree()):
		p.play()


## Verbindet die Effekte mit den Ereignissen einer Partie (die vorherige wird getrennt).
func attach(game) -> void:
	if _game != null and is_instance_valid(_game) and _game.event.is_connected(_on_game_event):
		_game.event.disconnect(_on_game_event)
	_game = game
	if game != null:
		game.event.connect(_on_game_event)


## Musik abspielen (Endlosschleife, wenn die Datei loop gesetzt hat). Leerer Pfad = Musik stoppen.
func play_music(path: String) -> void:
	if path == "" or not ResourceLoader.exists(path):
		_music.stop()
		return
	_music.stream = load(path)
	if should_play(_music.is_inside_tree()):
		_music.play()


func stop_music() -> void:
	_music.stop()


func _on_game_event(kind: String, data: Dictionary) -> void:
	var s := sound_for(kind, data)
	if s != "":
		play(s)


func _on_input(_device: int, cmd: StringName) -> void:
	var s: String = UI_SOUNDS.get(cmd, "")
	if s != "":
		play(s, -6.0)


## Läuft das Spiel ohne Fenster und Tonausgabe (headless)?
static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Darf ein Abspieler jetzt wirklich abspielen? Nur im Baum und nicht headless.
static func should_play(in_tree: bool) -> bool:
	return in_tree and not is_headless()
