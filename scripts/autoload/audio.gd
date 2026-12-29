extends Node
## Soundeffekte und Musik (Autoload "Audio").
## Effekte laufen über den Bus "Effekte", Musik über "Musik" (Namen aus settings.gd, Busse in
## default_bus_layout.tres). Die Lautstärke regeln die Optionen über Settings.apply_audio().
## Spielereignisse: attach(game) verbindet game.event; welche Datei zu welchem Ereignis gehört,
## steht in sound_for(). Dateien: assets/sfx/<name>.ogg, Quellen in assets/sfx/LICENSES.md.

const SFX_DIR := "res://assets/sfx/"
const Settings = preload("res://scripts/core/settings.gd")
const LateLoad = preload("res://scripts/core/late_load.gd")
const SFX_BUS: String = Settings.BUS_SFX
const MUSIC_BUS: String = Settings.BUS_MUSIC
const POOL_SIZE := 8
## Höchstens so viele gleichzeitige Wiedergaben desselben Tons: Schnelles Klicken startet die älteste neu,
## statt bis zu acht Kopien übereinander zu legen (gemessen: Kartenton alle 40 ms +9,9 dB Spitze, jetzt +5,2).
const MAX_SAME := 2
const NAMES: Array[String] = [
	"dice", "dice_shake", "dice_roll", "dice_settle", "build_road", "build_settlement", "build_city",
	"card_gain", "card_draw", "card_discard", "trade_ok", "trade_no",
	"storm", "steal", "bonus", "win",
	"ui_move", "ui_confirm", "ui_back", "join", "leave", "ready", "start",
	# Higgsfield Mirelo SFX (17.12.2026): eigene Töne für mehr Ereignisse.
	"not_allowed", "your_turn", "end_turn", "dev_bought", "notify", "pause", "vp",
	"res_wood", "res_brick", "res_wool", "res_grain", "res_ore",
	# Volksfähigkeiten: ability_<id aus balance.json> (tools/make_ability_sfx.py).
	"ability_market_day", "ability_deep_shaft", "ability_pathfinder", "ability_privateer",
	# Erkennungsmelodie des Händlers (tools/make_ship_sfx.py).
	"merchant",
	# Klau-Minispiel: gezogene Karte dreht sich um (aus card_draw und ui_confirm gemischt).
	"card_flip",
]
## Ertragston je Rohstoff (Reihenfolge wie Res.KEYS).
const RES_SOUNDS: Array[String] = ["res_wood", "res_brick", "res_wool", "res_grain", "res_ore"]
## Musikstücke je Anlass (Designkonzept v2, Abschnitt 7). Die Dateien erzeugt der Grafik-Worker
## (assets/music/, siehe LIESMICH.md dort). Je Anlass zählt die erste vorhandene Datei; fehlt alles,
## bleibt es still. „midgame“ fällt ohne eigene Datei auf das Spielstück zurück.
const MUSIC_DIR := "res://assets/music/"
const MUSIC := {
	"menu": ["1_aufbruch", "aufbruch", "menu"],
	"lobby": ["7_hafenabend", "hafenabend", "1_aufbruch", "aufbruch", "menu"],
	"game": ["2_erste_siedler", "erste_siedler", "game"],
	"midgame": ["3_bluehende_insel", "bluehende_insel", "2_erste_siedler", "erste_siedler", "game"],
	"endgame": ["4_um_die_krone", "um_die_krone", "endgame"],
	"victory": ["6_sieg", "sieg", "victory"],
}
## Musiksystem für stundenlanges Hören: Je Anlass eine Auswahl an Stücken (je Stück: Dateinamen,
## die erste vorhandene zählt). Beim Betreten eines Anlasses kommt sein erstes Stück (Erkennungsstück),
## danach zufällig, aber keines der zuletzt gespielten. Kein Stück läuft als harte Schleife: Es klingt
## vor seinem Ende aus, dann folgt eine ruhige Pause (nur Meer und Wind), dann das nächste.
const PLAYLIST := {
	"menu": [["1_aufbruch", "aufbruch", "menu"], ["7_hafenabend", "hafenabend"], ["9_sternennacht_am_hafen"]],
	"lobby": [["7_hafenabend", "hafenabend"], ["1_aufbruch", "aufbruch", "menu"], ["9_sternennacht_am_hafen"]],
	"game": [["2_erste_siedler", "erste_siedler", "game"], ["8_felder_im_wind", "felder_im_wind"], ["10_morgennebel"], ["11_fischerboote"]],
	"midgame": [["3_bluehende_insel", "bluehende_insel"], ["8_felder_im_wind", "felder_im_wind"], ["2_erste_siedler", "erste_siedler", "game"], ["12_markttag"], ["13_regen_auf_dem_strohdach"]],
	"endgame": [["4_um_die_krone", "um_die_krone", "endgame"], ["14_wettstreit_der_voelker"]],
	"victory": [["6_sieg", "sieg", "victory"]],
	# Aufbau (Dorf): ruhiger Anfang, belebtes Dorf, Dorf mit Wächtern.
	"dorf": [["10_morgennebel"], ["11_fischerboote"]],
	"dorf_markt": [["12_markttag"], ["11_fischerboote"], ["10_morgennebel"]],
	"dorf_wehr": [["14_wettstreit_der_voelker"], ["12_markttag"], ["11_fischerboote"]],
}
## Nach dem Siegstück geht es mit den ruhigen Stücken dieses Anlasses weiter.
const AFTER_VICTORY := "lobby"
## So viele zuletzt gespielte Stücke kommen nicht gleich wieder (sofern die Auswahl es zulässt).
const HISTORY := 3
## Stille zwischen zwei Stücken je Anlass (Sekunden, von–bis). Die Umgebung (Meer, Möwen) läuft weiter.
const PAUSE := {
	"menu": Vector2(12.0, 30.0), "lobby": Vector2(12.0, 30.0), "game": Vector2(20.0, 60.0),
	"midgame": Vector2(20.0, 50.0), "endgame": Vector2(10.0, 25.0), "victory": Vector2(15.0, 30.0),
	"dorf": Vector2(25.0, 60.0), "dorf_markt": Vector2(20.0, 50.0), "dorf_wehr": Vector2(20.0, 45.0),
}
## Einblenden eines Stücks nach einer Pause und Ausklingen vor seinem Ende (Sekunden).
const FADE_IN := 3.0
const TAIL_FADE := 6.0
## Leichte Abwechslung je Durchlauf: Lautstärke (dB, von–bis) und Wärme (Tiefpass auf dem Stücke-Bus).
const VOLUME_VARIATION := Vector2(-1.5, 0.0)
const WARMTH_CUTOFF: Array[float] = [20000.0, 13000.0, 9000.0]
## Kurzer Einwurf bei einer 7 („Sturm zieht auf“, kein Loop); die laufende Musik wird solange leiser.
const STORM_STING := ["5_sturm", "sturm"]
const STING_DUCK_DB := -12.0
## Eigener Bus nur für die Musikstücke (sendet in „Musik“): Die Sturm-Absenkung wirkt hier, die
## Überblendung auf den Abspielern. So stören sich beide nicht, und der Einwurf selbst (direkt auf
## „Musik“) bleibt laut. Die Musiklautstärke der Optionen gilt über „Musik“ für alles.
const PIECES_BUS := "Musikstuecke"
## Überblendung zwischen zwei Stücken bei einem Anlasswechsel (Sekunden).
const CROSSFADE := 4.0
## Ab so vielen Siegpunkten beim Führenden: Mittelspiel- bzw. Endspiel-Musik.
const MIDGAME_VP := 5
const ENDGAME_VP := 8
const SILENT_DB := -60.0
## Tonhöhen der Beitrittstöne je Platz (Motivtöne 1–4, D-Dur: d e fis a).
const JOIN_PITCH: Array[float] = [1.0, 1.122, 1.26, 1.498]
## Menütöne je Eingabebefehl (InputRouter).
## Lautstärke einzelner Spielereignis-Töne (dB, sonst 0).
const EVENT_DB := {"card_gain": -5.0, "res_wood": -4.0, "res_brick": -4.0, "res_wool": -4.0, "res_grain": -4.0, "res_ore": -4.0, "vp": -4.0}
## Ausgleich je Datei (dB), gilt bei jedem Abspielen: gleicht die gemessene Lautheit der Aufnahmen an
## (K-gewichtet, lautestes 100-ms-Fenster, tools/sfx_loudness.py). Ohne Ausgleich lag Holz-Ertrag 15 dB
## unter Erz und die Siedlung 7 dB unter der Stadt. Die Werte an den Aufrufstellen bleiben die gewollte Mischung.
const TRIM_DB := {
	"res_wood": 7.5, "res_brick": 2.5, "res_wool": 0.5, "res_grain": -3.0, "res_ore": -6.5,
	"build_road": 2.0, "build_settlement": 5.5, "build_city": -1.0,
	"card_draw": -3.0, "card_discard": -3.0, "vp": -2.0, "win": -5.0, "start": -5.0,
	"your_turn": 3.0, "end_turn": 6.0, "card_gain": 4.0, "ready": 3.0,
}
## Wichtige Töne: Die Musikstücke weichen für die Dauer des Tons kurz aus (dB). Fähigkeiten
## (ability_*) zählen wie ABILITY_DUCK_DB.
const DUCK_DB := {
	"build_road": -3.0, "build_settlement": -4.0, "build_city": -5.0, "your_turn": -4.0,
	"vp": -5.0, "win": -9.0, "dev_bought": -3.0, "steal": -4.0, "card_flip": -4.0, "bonus": -3.0,
	"dice": -3.0, "dice_roll": -2.0,
}
const ABILITY_DUCK_DB := -4.0
## Ausweichen: in 80 ms abwärts, nach dem Ton in 450 ms zurück.
const DUCK_ATTACK := 0.08
const DUCK_RELEASE := 0.45
const TRADE_DB := -3.0
const UI_SOUNDS := {
	&"up": "ui_move", &"down": "ui_move", &"left": "ui_move", &"right": "ui_move",
	&"more": "ui_move", &"less": "ui_move", &"pick": "ui_move",
	&"accept": "ui_confirm", &"start": "ui_confirm", &"back": "ui_back",
}

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
## Startzeit je Abspieler im Pool (ms), für MAX_SAME und das Ablösen der ältesten Wiedergabe.
var _started: Array[int] = []
var _music: AudioStreamPlayer
## Zweiter und dritter Abspieler für Überblendungen; _music ist immer der aktuelle. Der dritte fängt einen
## Wechsel mitten in einer Überblendung ab: Sonst würde das noch hörbare ausklingende Stück hart abgebrochen (Knacks).
var _music_old: AudioStreamPlayer
var _music_spare: AudioStreamPlayer
var _music_tween: Tween
## Einwurf (Sturm) auf dem Musik-Bus.
var _sting: AudioStreamPlayer
var _sting_tween: Tween
## Aktuelle Absenkung der Musikstücke (dB, 0 = keine).
var duck_db := 0.0
var _quitting := false
## Aktueller Musikanlass ("menu", "lobby", "game", "midgame", "endgame", "victory" oder "").
var music_mood := ""
## Pfad des laufenden Stücks ("" = Pause, Ausklingen oder Stille).
var piece_path := ""
## Lautstärke des laufenden Durchlaufs (dB, aus VOLUME_VARIATION).
var piece_db := 0.0
## Zuletzt gespielte Stücke (Pfade, neuestes zuletzt).
var history: Array[String] = []
## Gestartete Stücke seit dem letzten Anlasswechsel.
var _mood_plays := 0
## Startet das Ausklingen kurz vor Stückende bzw. das nächste Stück nach der Pause.
var _tail_timer: Timer
var _pause_timer: Timer
## Tiefpass auf dem Stücke-Bus (Wärme je Durchlauf).
var _warmth: AudioEffectLowPassFilter
## Spielt Menütöne automatisch zu jeder Eingabe (UI_SOUNDS). Bildschirme mit eigenen Tönen
## (Lobby) schalten das ab und spielen selbst.
var auto_ui := true
## Liefert true, solange A die Würfel wirft (Spiel oder Tutorial): dann kein Bestätigungston, der Wurf
## hat seinen eigenen Klang (dice_shake, dann je Aufprall dice/dice_roll/dice_settle).
var quiet_accept := Callable()
## Klau-Minispiel: dreht sich die gezogene Karte gerade um, klingt nur ihr eigener Ton (card_flip), nicht „steal“.
var quiet_steal := Callable()
## Liefert true, wenn die Brettanzeige den Bauton selbst beim Aufprall der Figur spielt (fx.gd).
var defer_build := Callable()
var _last_dice_sound := ""
var _last_dice_ms := -1000
var _game = null
## Umgebung: nahtlose Schleife Meer + Wind und gelegentliche Möwen (Bus „Umgebung“, Regler in den Optionen).
const AMBIENT_LOOP := SFX_DIR + "ambient_sea_wind.ogg"
const AMBIENT_GULL := SFX_DIR + "ambient_gull.ogg"
## Abstand zwischen zwei Möwenrufen in Sekunden.
const GULL_GAP := Vector2(18.0, 45.0)
var _ambient: AudioStreamPlayer
## Wie stark Meer und Möwen klingen (0 … 1), vorgegeben von der Szene: Archipel und Menü voll, der Aufbau nur nah am
## Wasser (Mattis 26.12.2026: kein Meeresrauschen ohne Wasser). Der Pegel gleitet weich dorthin (SEA_GLIDE je s).
var sea_level := 1.0
var sea_now := 1.0
const SEA_GLIDE := 0.5
## Darunter rufen keine Möwen.
const SEA_GULLS := 0.3
var _gull: AudioStreamPlayer
var _gull_timer: Timer
## Wie oft jeder Effekt ausgelöst wurde (für Tests, z. B. ui_fuzz).
var played := {}


## Welcher Effekt gehört zu einem Spielereignis (game.event)? "" = keiner.
static func sound_for(kind: String, data: Dictionary) -> String:
	match kind:
		"rolled":
			return ""  # Würfelklang spielt beim Aufprall der Würfel (BoardView.dice_hit), nicht beim Ergebnis
		"built":
			return {"road": "build_road", "settlement": "build_settlement", "city": "build_city"}.get(data.get("kind", ""), "")
		"produced":
			# Ertrag: Klang des Rohstoffs, von dem insgesamt am meisten ausgeschüttet wurde.
			var total := [0, 0, 0, 0, 0]
			for g in data.get("gains", []):
				for r in mini(g.size(), total.size()):
					total[r] += int(g[r])
			var best := -1
			for r in total.size():
				if total[r] > 0 and (best < 0 or total[r] > total[best]):
					best = r
			return RES_SOUNDS[best] if best >= 0 else ""
		"dev_bought", "ability_level":
			return "dev_bought"
		"dev_played":
			return "card_draw"
		"discarded":
			return "card_discard"
		"bank_trade", "trade_done", "player_trade":
			return "trade_ok"
		"trade_declined", "trade_withdrawn":
			return "trade_no"
		"storm":
			return "storm"
		"stolen":
			# Bei der Kaperfahrt steckt der Griff in den Beutel schon im Ton der Fähigkeit.
			return "" if data.get("by", "") == "ability" else "steal"
		"monopoly":
			return "steal"
		"ability":
			return ""  # Ton läuft mit der Einblendung (fx.gd bzw. tutorial.gd -> play_ability)
		"longest_road", "largest_army":
			return "vp"
		"win":
			return "win"
	return ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup()
	# Fenster schließen läuft über quit_game(), damit laufende Musik vorher sauber endet.
	get_tree().auto_accept_quit = false
	start_ambient()
	var router := get_node_or_null("/root/InputRouter")
	if router != null and not router.pressed.is_connected(_on_input):
		router.pressed.connect(_on_input)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


## Spiel beenden: Musik anhalten und dem Audio-Server zwei Frames geben, die Wiedergaben freizugeben;
## sonst bleiben laufende Ogg-Wiedergaben (z. B. mitten in einer Überblendung) als Speicherrest übrig.
func quit_game(code := 0) -> void:
	if _quitting:
		return
	_quitting = true
	_release_players()
	var tree := get_tree()
	if tree == null:
		return
	await tree.process_frame
	await tree.process_frame
	load("res://scripts/ui/static_caches.gd").clear()
	tree.quit(code)


## Beim Beenden: laufende Musik und Überblendungen lösen, sonst bleiben die Ogg-Wiedergaben als
## Speicherrest übrig („resources still in use at exit“).
func _exit_tree() -> void:
	_release_players()
	_stream_cache.clear()
	# Auch wenn das Spiel (z. B. ein Test) ohne quit_game endet: Zwischenspeicher leeren, Ladeaufträge abholen.
	load("res://scripts/ui/static_caches.gd").clear()


func _release_players() -> void:
	for t in [_music_tween, _sting_tween, _event_tween]:
		if t != null and t.is_valid():
			t.kill()
	for t in [_tail_timer, _pause_timer]:
		if t != null:
			t.stop()
	if _gull_timer != null:
		_gull_timer.stop()
	for p in [_music, _music_old, _music_spare, _sting, _ambient, _gull]:
		if p != null:
			p.stop()
			p.stream = null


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
		_started.append(-100000)
	_ensure_pieces_bus()
	_music = AudioStreamPlayer.new()
	_music.bus = PIECES_BUS
	add_child(_music)
	_music_old = AudioStreamPlayer.new()
	_music_old.bus = PIECES_BUS
	add_child(_music_old)
	_music_spare = AudioStreamPlayer.new()
	_music_spare.bus = PIECES_BUS
	add_child(_music_spare)
	# Der Browser spielt sonst alles als „Sample“ und entpackt dafür das ganze Stück am Anfang: rund 200 ms Halt und
	# bis 58 MB je Stück. Als Strom entpackt er laufend; damit lange Bilder nicht zu hören sind, ist der Tonpuffer
	# dort größer (project.godot, audio/driver/output_latency.web). Klänge bleiben Samples und kommen sofort.
	for p in [_music, _music_old, _music_spare]:
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	_sting = AudioStreamPlayer.new()
	_sting.bus = MUSIC_BUS
	add_child(_sting)
	_sting.finished.connect(_unduck)
	_tail_timer = Timer.new()
	_tail_timer.one_shot = true
	add_child(_tail_timer)
	_tail_timer.timeout.connect(_on_piece_tail)
	_pause_timer = Timer.new()
	_pause_timer.one_shot = true
	add_child(_pause_timer)
	_pause_timer.timeout.connect(_on_pause_end)
	var bus := _ensure_pieces_bus()
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectLowPassFilter:
			_warmth = AudioServer.get_bus_effect(bus, i)
	if _warmth == null:
		_warmth = AudioEffectLowPassFilter.new()
		_warmth.cutoff_hz = WARMTH_CUTOFF[0]
		AudioServer.add_bus_effect(bus, _warmth)
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = Settings.BUS_AMBIENT
	add_child(_ambient)
	_gull = AudioStreamPlayer.new()
	_gull.bus = Settings.BUS_AMBIENT
	add_child(_gull)
	_gull_timer = Timer.new()
	_gull_timer.one_shot = true
	add_child(_gull_timer)
	_gull_timer.timeout.connect(_play_gull)


## Startet die Umgebungsschleife (läuft durchgehend in Menü und Partie) und den Möwen-Zeitgeber.
func start_ambient() -> void:
	_setup()
	if _ambient.playing or not ResourceLoader.exists(AMBIENT_LOOP):
		return
	var loop = load(AMBIENT_LOOP)
	if loop is AudioStreamOggVorbis:
		loop.loop = true
	_ambient.stream = loop
	if ResourceLoader.exists(AMBIENT_GULL):
		_gull.stream = load(AMBIENT_GULL)
	if not should_play(_ambient.is_inside_tree()):
		return
	_ambient.play()
	_gull_timer.start(randf_range(GULL_GAP.x * 0.5, GULL_GAP.y * 0.5))


func _process(delta: float) -> void:
	if _ambient == null:
		return
	sea_now = move_toward(sea_now, clampf(sea_level, 0.0, 1.0), delta * SEA_GLIDE)
	_ambient.volume_db = linear_to_db(maxf(sea_now, 0.0001))


func _play_gull() -> void:
	if _gull.stream != null and should_play(_gull.is_inside_tree()) and sea_now >= SEA_GULLS:
		_gull.pitch_scale = randf_range(0.9, 1.12)
		_gull.volume_db = randf_range(-9.0, -2.0)
		_gull.play()
	_gull_timer.start(randf_range(GULL_GAP.x, GULL_GAP.y))


## Bus „Musikstuecke“ anlegen, falls das Bus-Layout ihn nicht hat; sendet in „Musik“.
static func _ensure_pieces_bus() -> int:
	var idx := AudioServer.get_bus_index(PIECES_BUS)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, PIECES_BUS)
	AudioServer.set_bus_send(idx, MUSIC_BUS)
	return idx


## Spielt einen Effekt aus NAMES. Unbekannte Namen werden ignoriert.
func play(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	_setup()
	var stream = _streams.get(sound)
	if stream == null:
		return
	played[sound] = int(played.get(sound, 0)) + 1
	var busy: Array = []
	var same: Array = []
	for q in _pool:
		busy.append(q.playing)
		same.append(q.playing and q.stream == stream)
	var i := pick_voice(busy, same, _started, MAX_SAME)
	var p := _pool[i]
	_started[i] = Time.get_ticks_msec()
	p.stop()
	p.stream = stream
	p.volume_db = volume_db + float(TRIM_DB.get(sound, 0.0))
	p.pitch_scale = pitch
	# Headless (Tests, Dummy-Audiotreiber) wird nichts ausgegeben: Wiedergaben dort enden nie und
	# blieben beim Beenden als Speicherrest übrig („ObjectDB instances were leaked“).
	if should_play(p.is_inside_tree()):
		p.play()
	var duck := duck_for(sound)
	# Leise gestellte Töne (z. B. ferne Ereignisse) lassen die Musik in Ruhe.
	if duck < 0.0 and volume_db > -8.0:
		_event_duck(duck, stream.get_length() / maxf(pitch, 0.1))


## Welcher Abspieler des Pools spielt den nächsten Ton? Läuft derselbe Ton schon max_same-mal, löst er
## dessen älteste Wiedergabe ab; sonst ein freier Abspieler, sonst der am längsten laufende.
static func pick_voice(busy: Array, same: Array, started: Array, max_same: int) -> int:
	var same_idx: Array[int] = []
	for i in busy.size():
		if same[i]:
			same_idx.append(i)
	if same_idx.size() >= max_same:
		return _oldest(same_idx, started)
	for i in busy.size():
		if not busy[i]:
			return i
	return _oldest(range(busy.size()), started)


static func _oldest(idx: Array, started: Array) -> int:
	var best: int = idx[0]
	for i in idx:
		if int(started[i]) < int(started[best]):
			best = i
	return best


## Wie weit die Musik unter einem Ton ausweicht (dB, 0 = gar nicht).
static func duck_for(sound: String) -> float:
	if sound.begins_with("ability_"):
		return ABILITY_DUCK_DB
	return float(DUCK_DB.get(sound, 0.0))


## Verbindet die Effekte mit den Ereignissen einer Partie (die vorherige wird getrennt).
func attach(game) -> void:
	if _game != null and is_instance_valid(_game) and _game.event.is_connected(_on_game_event):
		_game.event.disconnect(_on_game_event)
	_game = game
	if game != null:
		game.event.connect(_on_game_event)
		set_music("game")
		prefetch_music()


## Musik abspielen (Endlosschleife, wenn die Datei loop gesetzt hat). Leerer Pfad = Musik stoppen.
func play_music(path: String) -> void:
	if path == "" or not ResourceLoader.exists(path):
		_music.stop()
		return
	_music.stream = _stream_at(path)
	if should_play(_music.is_inside_tree()):
		_music.play()


func stop_music() -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_tail_timer.stop()
	_pause_timer.stop()
	_music.stop()
	_music_old.stop()
	_music_spare.stop()
	_sting.stop()
	_set_duck_db(0.0)
	music_mood = ""
	piece_path = ""


## Datei für einen Musikanlass ("" = keine vorhanden).
static func music_path(mood: String) -> String:
	return _first_file(MUSIC.get(mood, []))


## Geladene Musikstücke und Einwürfe (Pfad -> Stream): ein Stimmungswechsel mitten in der Partie
## (z. B. Längster Handelsweg -> Mittelspiel) lädt nicht mehr synchron von der Platte (~10 ms Ruckler).
var _stream_cache := {}


## Meldet alle Stimmungsstücke und den Sturm-Einwurf bei der Ladereihe an (bei Partiestart): Sie laden im
## Hintergrund eins nach dem anderen, nie neben einem anderen Ladeauftrag (siehe late_load.gd).
func prefetch_music() -> void:
	var paths: Array = []
	for path in [_first_file(STORM_STING)] + _all_playlist_paths():
		if path != "" and not _stream_cache.has(path) and not paths.has(path):
			paths.append(path)
	LateLoad.want(paths)


func _all_playlist_paths() -> Array:
	var out: Array = []
	for mood in PLAYLIST:
		out.append_array(playlist_paths(mood))
	return out


## Stream zu path: aus dem Cache; bei der Ladereihe angemeldet von dort (fertig vorgeladen oder es wartet genau
## darauf); sonst direkt geladen wie bisher (Menü, Lobby und erstes Partiestück starten sofort, ohne auf den
## Hintergrund zu warten).
func _stream_at(path: String) -> AudioStream:
	if path == "":
		return null
	if not _stream_cache.has(path):
		_stream_cache[path] = LateLoad.fetch(path) if LateLoad.has(path) else load(path)
	return _stream_cache[path]


static func _first_file(names: Array) -> String:
	for n in names:
		for ext in [".ogg", ".mp3", ".wav"]:
			var path: String = MUSIC_DIR + n + ext
			if ResourceLoader.exists(path):
				return path
	return ""


## Vorhandene Stücke eines Anlasses (Pfade, Erkennungsstück zuerst).
static func playlist_paths(mood: String) -> Array[String]:
	var out: Array[String] = []
	for names in PLAYLIST.get(mood, []):
		var path := _first_file(names)
		if path != "" and not out.has(path):
			out.append(path)
	return out


## Stücke, aus denen jetzt gewählt wird: nach dem Siegstück die ruhigen Stücke.
func _mood_pool(mood: String) -> Array[String]:
	if mood == "victory" and _mood_plays > 0:
		return playlist_paths(AFTER_VICTORY)
	return playlist_paths(mood)


## Nächstes Stück: beim Betreten des Anlasses sein Erkennungsstück, danach zufällig ohne die zuletzt
## gespielten (bei kleiner Auswahl wenigstens nicht dasselbe zweimal hintereinander).
func pick_piece(mood: String) -> String:
	var pool := _mood_pool(mood)
	if pool.is_empty():
		return ""
	var last: String = history[-1] if not history.is_empty() else ""
	if _mood_plays == 0 and pool[0] != last:
		return pool[0]
	# Gesperrt: die zuletzt gespielten Stücke dieser Auswahl, höchstens so viele, dass eins frei bleibt.
	var keep := mini(HISTORY, pool.size() - 1)
	var recent: Array[String] = []
	for i in range(history.size() - 1, -1, -1):
		if recent.size() >= keep:
			break
		if pool.has(history[i]) and not recent.has(history[i]):
			recent.append(history[i])
	var fresh := pool.filter(func(p): return not recent.has(p) and p != last)
	if fresh.is_empty():
		fresh = pool
	return fresh[randi() % fresh.size()]


## Spiel und Mittelspiel gehen sanft ineinander über: Das laufende Stück spielt zu Ende (bzw. die
## Pause läuft weiter), erst das nächste kommt aus der neuen Auswahl.
static func gentle_step(from: String, to: String) -> bool:
	if (from == "game" and to == "midgame") or (from == "midgame" and to == "game"):
		return true
	# Im Dorf unterbricht nur der erste Wächter (Übergang zur Wehr) das laufende Stück.
	return from.begins_with("dorf") and to.begins_with("dorf") and to != "dorf_wehr"


## Wechselt die Musik zum Anlass. Gleicher Anlass: nichts tun. Läuft ein Stück, das auch zum neuen
## Anlass gehört, spielt es weiter; sonst Überblendung zum Erkennungsstück. Fehlt jede Datei, klingt
## das bisherige Stück aus (Platzhalter: Stille).
func set_music(mood: String) -> void:
	if _quitting:
		return  # Spiel beendet sich gerade (z. B. „Spiel beenden“ im Pausemenü): keine neue Musik mehr anstoßen.
	_setup()
	if mood == music_mood:
		return
	var prev := music_mood
	music_mood = mood
	_mood_plays = 0
	if piece_path != "" and _mood_pool(mood).has(piece_path):
		return
	var resting := piece_path == "" and _pause_timer.time_left > 0.0
	if gentle_step(prev, mood) and (piece_path != "" or resting):
		return
	_start_piece(pick_piece(mood))


## Musik ist nachträglich da (Browser, web_musik.gd): Läuft gerade kein Stück, kommt das des aktuellen Anlasses
## mit dem üblichen sanften Einblenden.
func music_arrived() -> void:
	if piece_path != "" or music_mood == "":
		return
	var mood := music_mood
	music_mood = ""
	set_music(mood)


## Startet ein Stück ("" = Stille): überblendet vom laufenden, sonst sanft eingeblendet. Jeder
## Durchlauf bekommt leicht andere Lautstärke und Wärme; kurz vor dem Ende klingt es aus.
func _start_piece(path: String) -> void:
	_tail_timer.stop()
	_pause_timer.stop()
	_mood_plays += 1
	piece_path = path
	if path != "":
		history.append(path)
		if history.size() > 8:
			history.pop_front()
	var stream: AudioStream = _stream_at(path)
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	# Aktuelles Stück wird zum ausklingenden, ein freier Abspieler übernimmt das neue. Ist keiner frei
	# (Wechsel mitten in einer Überblendung), nimmt es den leisesten; alle anderen klingen weiter aus.
	var fresh := next_music_player(_music_old, _music_spare)
	var fading: Array[AudioStreamPlayer] = []
	for p in [_music, _music_old, _music_spare]:
		if p != fresh and p.playing:
			fading.append(p)
	_music_spare = _music_old if fresh == _music_spare else _music_spare
	_music_old = _music
	_music = fresh
	_music.stop()
	_music.stream = stream
	piece_db = randf_range(VOLUME_VARIATION.x, VOLUME_VARIATION.y)
	_music.volume_db = SILENT_DB
	if stream != null and should_play(_music.is_inside_tree()):
		_music.play()
	if not is_inside_tree():
		for p in fading:
			p.stop()
		_music.volume_db = piece_db
		return
	var crossing := not fading.is_empty()
	_music_tween = create_tween().set_parallel(true)
	for p in fading:
		_music_tween.tween_property(p, "volume_db", SILENT_DB, CROSSFADE)
	if _music.playing:
		_music_tween.tween_property(_music, "volume_db", piece_db, CROSSFADE * 0.6 if crossing else FADE_IN).set_ease(Tween.EASE_OUT)
		_music_tween.tween_property(_warmth, "cutoff_hz", WARMTH_CUTOFF[randi() % WARMTH_CUTOFF.size()], FADE_IN)
		_tail_timer.start(maxf(stream.get_length() - TAIL_FADE, 1.0))
	_music_tween.chain().tween_callback(func():
		for p in fading:
			p.stop())


## Abspieler für das nächste Stück: ein freier, sonst der leisere der beiden ausklingenden.
static func next_music_player(a: AudioStreamPlayer, b: AudioStreamPlayer) -> AudioStreamPlayer:
	if not a.playing:
		return a
	if not b.playing:
		return b
	return a if a.volume_db <= b.volume_db else b


## Kurz vor Stückende: ausklingen lassen, dann Pause.
func _on_piece_tail() -> void:
	piece_path = ""
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", SILENT_DB, TAIL_FADE).set_ease(Tween.EASE_IN)
	_music_tween.tween_callback(_music.stop)
	_music_tween.tween_callback(_begin_pause)


## Ruhige Pause zwischen zwei Stücken (Länge aus PAUSE, zufällig).
func _begin_pause() -> void:
	var r: Vector2 = PAUSE.get(music_mood, Vector2(20.0, 60.0))
	if music_mood != "" and _pause_timer.is_inside_tree():
		_pause_timer.start(randf_range(r.x, r.y))


func _on_pause_end() -> void:
	if music_mood != "":
		_start_piece(pick_piece(music_mood))


## Musikanlass passend zum Spielstand: Sieg, Endspiel (Führender ab ENDGAME_VP), Mittelspiel
## (ab MIDGAME_VP) oder Spiel. Zählt nur öffentliche Siegpunkte, damit die Musik verdeckte
## Siegpunktkarten nicht verrät.
static func mood_for(game) -> String:
	if game == null:
		return "menu"
	if int(game.winner) >= 0:
		return "victory"
	var lead := 0
	for p in game.players.size():
		lead = maxi(lead, int(game.public_vp(p)))
	if lead >= ENDGAME_VP:
		return "endgame"
	if lead >= MIDGAME_VP:
		return "midgame"
	return "game"


## Sturm-Einwurf bei einer 7: laufende Musik leiser, Einwurf spielen, danach zurück.
func play_storm_sting() -> void:
	_setup()
	var path := _first_file(STORM_STING)
	if path == "" or not should_play(_sting.is_inside_tree()):
		return
	_sting.stream = _stream_at(path)
	_sting.play()
	_duck(STING_DUCK_DB)


func _duck(db: float) -> void:
	if _sting_tween != null and _sting_tween.is_valid():
		_sting_tween.kill()
	if not is_inside_tree():
		_set_sting_db(db)
		return
	_sting_tween = create_tween()
	_sting_tween.tween_method(_set_sting_db, _sting_db, db, 0.3)


## Absenkung durch den Sturm-Einwurf und durch wichtige Töne; der Bus folgt der tieferen.
var _sting_db := 0.0
var _event_db := 0.0
var _event_tween: Tween


func _set_sting_db(db: float) -> void:
	_sting_db = db
	_apply_duck()


func _set_event_db(db: float) -> void:
	_event_db = db
	_apply_duck()


func _apply_duck() -> void:
	duck_db = minf(_sting_db, _event_db)
	AudioServer.set_bus_volume_db(_ensure_pieces_bus(), duck_db)


## Alle Absenkungen auf einmal setzen (Musik gestoppt).
func _set_duck_db(db: float) -> void:
	if _event_tween != null and _event_tween.is_valid():
		_event_tween.kill()
	_sting_db = db
	_event_db = db
	_apply_duck()


## Musik weicht einem wichtigen Ton aus: schnell abwärts, hält für die Tondauer, dann sanft zurück.
## Ein zweiter Ton währenddessen verlängert bzw. vertieft die Absenkung, nie stapelt sie sich.
func _event_duck(db: float, hold: float) -> void:
	if music_mood == "":
		return
	var target := minf(db, _event_db) if _event_tween != null and _event_tween.is_valid() else db
	if _event_tween != null and _event_tween.is_valid():
		_event_tween.kill()
	if not is_inside_tree():
		_set_event_db(target)
		return
	_event_tween = create_tween()
	_event_tween.tween_method(_set_event_db, _event_db, target, DUCK_ATTACK)
	_event_tween.tween_interval(clampf(hold - DUCK_ATTACK, 0.1, 2.0))
	_event_tween.tween_method(_set_event_db, target, 0.0, DUCK_RELEASE).set_ease(Tween.EASE_IN_OUT)


func _unduck() -> void:
	_duck(0.0)


func _on_game_event(kind: String, data: Dictionary) -> void:
	var s := sound_for(kind, data)
	if kind == "stolen" and quiet_steal.is_valid() and bool(quiet_steal.call(data)):
		s = ""
	if kind == "built" and defer_build.is_valid() and bool(defer_build.call()):
		s = ""
	if s == "trade_ok":
		play_trade()
	elif s == "trade_no" and _between_computers(data):
		pass  # Absagen unter Computern sieht man nicht, also hört man sie auch nicht.
	elif s != "":
		# Ertrag nach dem Wurf: Kartenrascheln gedämpft, damit es neben dem Würfelklang nicht hervorsticht.
		play(s, EVENT_DB.get(s, 0.0))
	if kind == "rolled" and int(data.get("sum", 0)) == 7:
		play_storm_sting()
	if _game != null and is_instance_valid(_game):
		set_music(mood_for(_game))


## Ton einer Volksfähigkeit (id aus balance.json).
func play_ability(id: String) -> void:
	play("ability_" + id)


## Abschlusston jedes Handels, in beiden Modi derselbe und genau einmal: Der Menüton des Tastendrucks und ein
## Hinweiston, die den Handel ausgelöst haben, verstummen dafür.
func play_trade() -> void:
	_setup()
	for p in _pool:
		if p.playing and p.stream != null and p.stream in [_streams.get("ui_confirm"), _streams.get("ui_move"), _streams.get("notify")]:
			p.stop()
	play("trade_ok", TRADE_DB)


func _between_computers(d: Dictionary) -> bool:
	if _game == null or not is_instance_valid(_game):
		return false
	return _game.players[int(d.get("from", 0))].is_computer() and _game.players[int(d.get("to", 0))].is_computer()


## Würfelklang je Aufprall der Wurfanimation (BoardView.dice_hit, Stärke 1 → 0,3): erst beide Würfel
## auf Holz, dann Rollen, dann Ausrollen; je Aufprall leiser.
static func dice_sound(strength: float) -> String:
	if strength > 0.8:
		return "dice"
	return "dice_roll" if strength > 0.4 else "dice_settle"


func play_dice_hit(strength: float) -> void:
	# Beide Würfel melden ihren Aufprall im selben Moment: ein Klang je Aufprall (die Aufnahme enthält beide).
	var s := dice_sound(strength)
	var now := Time.get_ticks_msec()
	if s == _last_dice_sound and now - _last_dice_ms < 60:
		return
	_last_dice_sound = s
	_last_dice_ms = now
	play(dice_sound(strength), linear_to_db(clampf(strength, 0.05, 1.0)), randf_range(0.95, 1.05))


## Klappern in der Hand beim Auslösen des Wurfs (vor dem ersten Aufprall).
func play_dice_shake() -> void:
	play("dice_shake", -5.0, randf_range(0.96, 1.04))


## Würfel in der Hand geschüttelt (Taste gehalten): leises Klappern, mit der Kraft (0..1) lauter und heller.
func play_dice_rattle(power: float) -> void:
	play("dice_shake", lerpf(-15.0, -9.0, power), randf_range(0.97, 1.05) + 0.1 * power)


func _on_input(_device: int, cmd: StringName) -> void:
	if not auto_ui:
		return
	if cmd == &"accept" and quiet_accept.is_valid() and quiet_accept.call():
		return
	var s: String = UI_SOUNDS.get(cmd, "")
	if s != "":
		# Fokus-Tick leicht variiert, damit schnelles Blättern nicht mechanisch klingt.
		play(s, -6.0, randf_range(0.97, 1.03) if s == "ui_move" else 1.0)


## Läuft das Spiel ohne Fenster und Tonausgabe (headless)?
static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Darf ein Abspieler jetzt wirklich abspielen? Nur im Baum und nicht headless.
static func should_play(in_tree: bool) -> bool:
	return in_tree and not is_headless()
