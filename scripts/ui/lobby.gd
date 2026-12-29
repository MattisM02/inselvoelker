extends Control
## Lobby (Designkonzept v2, „Controller-Beitritt“): Beitritt, Volk und Bereit auf einem Bildschirm.
## Wird komplett per InputRouter-Signalen pro Gerät gesteuert (kein GUI-Fokus).
##
## Ablauf je Spieler: beliebige Taste (außer Zurück) → Platz belegt, ein freies Volk ist schon gewählt
## → ⯇ ⯈ Volk ändern → Bestätigen = Bereit. Zurück löst Bereit, nochmal Zurück verlässt den Platz.
## Sind alle Beigetretenen bereit (mindestens min_seats()), füllt sich der Balken „Los geht's“ in
## COUNTDOWN Sekunden; Start/+ startet sofort, Zurück bricht ab. Vier Spieler: je 2 Tastendrücke.
## Die Geräteart (Joy-Con, Pro Controller, Xbox, PlayStation, Tastatur …) erkennt InputRouter beim
## Verbinden; Tastenbilder zeigen die Lage der Taste (button_glyph.gd).
## Computergegner: X füllt den nächsten freien Platz mit einem Computer (zufälliges freies Volk, Stufe
## Mittel); er ist sofort bereit. Das Gerät, das ihn geholt hat, hat den Rahmen gleich auf seiner Karte:
## ⯇ ⯈ Volk, ⯅ Stufe (Leicht, Mittel, Schwer), B entfernt ihn; ⯆ geht zur nächsten Karte zurück. Computer zählen
## zu min_seats(), es muss aber mindestens ein Mensch dabei sein. Start/+ mit zu wenigen Plätzen füllt mit
## Computern (Mittel) auf: Ein Mensch allein kann so sofort spielen.
## Weiterer Spieler am selben Gerät (Mattis 24.12.): RB (oder der Knopf „+ Spieler“ auf der freien Karte).
## Maus und Finger: jede Karte hat ihre eigenen Knöpfe (Befehle „slot:<Karte>:<Aktion>“, siehe _slot_cmd).
## F9 startet sofort eine Testpartie (test_requested).
## Plan aus „Neues Spiel“ (apply_plan): so viele Menschen auf so viele Geräte verteilt; das Gerät, das „Weiter“
## gedrückt hat, ist gleich beigetreten. Mehrere Plätze an einem Gerät wählen nacheinander (erster offener Platz).
## Die Brettgröße steht schon in „Neues Spiel“ fest (defaults.board, Mattis 22.12.): Die Lobby zeigt sie nur an.
## Platz 1 wählt, sobald bereit, die Spielgeschwindigkeit (⯅, reihum); online wechselt ⯇ ⯈ den Modus.
## Platz wechseln (K-02/K-03, Mattis 22.12.): ⯆ wechselt am eigenen Gerät reihum zwischen seinen Plätzen und
## einem freien Platz; dort fügt A einen weiteren Spieler an diesem Gerät hinzu, B kehrt zurück. Teilen sich
## mehrere Spieler ein Gerät, trägt der Platz, den es gerade einstellt, einen pulsierenden Goldrahmen und
## die goldene Gerätezeile; seine anderen, noch offenen Plätze sind gedimmt.
## Völker-Infos (Mattis 18.12.): Y (Tastatur I/F1/Y, Maus: i-Symbol) legt über die eigene Karte eine Tafel mit
## Porträt, Spielweise, Passiv, Aktiv mit Abklingzeit und Schwäche (aus balance.json); ⯇ ⯈ blättert durch alle
## Völker, A wählt das gezeigte (wenn frei), Zurück schließt. Jeder Platz für sich, niemand wird blockiert.

signal start_requested(seats: Array, options: Dictionary)
## B ohne eigenen Platz (und niemand beigetreten): zurück zum Hauptmenü.
signal back_requested
## F9: Testpartie mit diesem Gerät und Volk ("" = zufällig) starten.
signal test_requested(device: int, people: String)
## Online-Host: Der Stand der Lobby hat sich geändert (an die Gäste schicken: net_state()).
signal net_changed
## Host: Antwort des Gastgebers auf eine Beitrittsanfrage (OnlineSession.answer_join).
signal net_answer(key: int, yes: bool)

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const VolkSymbol := preload("res://scripts/ui/volk_symbol.gd")
const ButtonGlyph := preload("res://scripts/ui/button_glyph.gd")
const ControllerType := preload("res://scripts/ui/controller_type.gd")
const Pointer := preload("res://scripts/ui/pointer.gd")
const Crest := preload("res://scripts/ui/crest.gd")
const Medallion := preload("res://scripts/ui/medallion.gd")
const KtArt := preload("res://scripts/ui/kt_art.gd")
const VolkCard := preload("res://scripts/ui/volk_card.gd")
const HexBoard := preload("res://scripts/core/hex_board.gd")
const GameRules := preload("res://scripts/core/game.gd")
const PlayerNames := preload("res://scripts/core/player_names.gd")
const NameEntry := preload("res://scripts/ui/name_entry.gd")
const TouchScale := preload("res://scripts/ui/touch_scale.gd")

const BALANCE_PATH := "res://data/balance.json"
const MAX_SEATS := 4
## Plätze auf dem Brett „Sehr klein“ (siehe max_seats).
const SEATS_SEHR_KLEIN := 3
## Kleinste Runde: klassisch 3, im Archipel 2 (Werte je Spielerzahl in data/archipel.json).
const MIN_SEATS := 3
const MIN_SEATS_ARCHIPEL := 2
## Vorsilbe der Befehle, die eine Karte meinen (siehe _slot).
const SLOT := "slot"
const KEYBOARD := -1  # entspricht InputRouter.KEYBOARD
## Gerätenummer eines Computerplatzes (wie GameScreen.BOT_DEVICE).
const BOT_DEVICE := -10
## Online: Geräte-Nummern ab hier abwärts sind Mitspieler an anderen Rechnern.
const NET_DEVICE := -100
const Bot := preload("res://scripts/ai/bot.gd")
const HINT_SECONDS := 3.0
## „Los geht's“-Balken: so lange, bis die Partie von selbst startet.
const COUNTDOWN := 1.5
## Befehle, mit denen ein freies Gerät beitritt (alles außer Zurück und Richtungen).
const JOIN_CMDS: Array[StringName] = [&"accept", &"x", &"y", &"lb", &"rb", &"lt", &"rt", &"start", &"volk"]
## Wählbare Brettgrößen: Preset aus balance.json und Name in der Lobby. Der erste Eintrag ist Standard.
const BOARD_SIZES: Array = [["sehr_klein", "Sehr klein"], ["klein", "Klein"], ["standard", "Normal"], ["gross", "Groß"], ["riesig", "Sehr groß"]]
const Settings := preload("res://scripts/core/settings.gd")
const Game := preload("res://scripts/core/game.gd")
const AGame := preload("res://scripts/archipel/a_game.gd")

var _peoples: Dictionary = {}
var _people_ids: Array = []
# Jeder Platz: {"device": int, "idx": int (Index in _people_ids), "locked": bool, "bot": bool}
# Computer sind immer bereit (locked = true) und tragen zusätzlich "level" (Bot.LEVELS).
var _seats: Array = []
## Online: "" = lokales Spiel, "host" = Gäste sitzen als eigene Plätze dabei (Gerät NET_DEVICE - Gast-Nummer),
## "guest" = Spiegel der Lobby des Hosts; Eingaben gehen als Befehl an den Host (net_send).
var net_role := ""
## Gast: schickt (Befehl, Zahl) an den Host. Befehle: left, right, accept, back, pick (Zahl = Volk).
var net_send := Callable()
## Gast: eigene Nummer beim Host und das Gerät, mit dem er beigetreten ist.
var net_gid := -1
var net_device := KEYBOARD
var _hold_to_show := false
## Vorgaben: {"hold_to_show": bool, "board": Preset, "speed": Tempo, "last_seats": Plätze der letzten Runde
## [{people, bot, level}] (wie zuletzt: Volk je Mensch, Zahl und Stufe der Computer)}. Vor dem Einfügen setzen.
var defaults: Dictionary = {}
var _board_idx := 0
## Spielgeschwindigkeit (Settings.BOT_SPEEDS).
var speed := "normal"
## Siegpunkt-Ziel der klassischen Partie (WIN_MIN–WIN_MAX). Gewählt wird es in „Neues Spiel“ bzw. „Online
## hosten“ (defaults.win_points, Mattis 23.12.2026); die Lobby zeigt es nur an, Gäste übernehmen den Wert des Hosts.
var win_points := 10
const WIN_MIN := 4
const WIN_MAX := 25
## Plätze je Gerät in Beitrittsreihenfolge (apply_plan); leer = je Gerät ein Platz.
var _shares: Array = []
## Je Eintrag aus BOARD_SIZES: {fields, harbors, win_points} oder leer, wenn das Preset fehlt oder fehlerhaft ist.
var _board_info: Array = []
## Restzeit bis zum Start (< 0 = Balken läuft nicht).
var countdown := -1.0
## Automatischer Start mit Zurück abgebrochen: bleibt aus, bis jemand neu „bereit“ meldet (oder reset).
## Start/+ startet weiterhin sofort.
var auto_cancelled := false
var _started := false
## Offene Namenseingaben: Gerät -> {entry (NameEntry), seat (Eintrag aus _seats)}. Jede liegt auf der Karte ihres
## Platzes und bekommt nur die Tasten ihres Geräts; alle anderen spielen in der Lobby weiter.
var _editors := {}

var _cards: Array = []
## Gerät -> Platz (Dictionary aus _seats), den es gerade einstellt, oder "free" (freier Platz gewählt).
## Ohne Eintrag gilt der erste noch nicht bereite Platz des Geräts.
var _focus := {}
## Online: Der Gastgeber wechselt bereit mit ⯇ ⯈ den Modus (Klassisch / Archipel); die Brettgröße bleibt.
var mode_choice := false
## Gewählt ist der Modus Archipel (beim Gast: vom Host übernommen).
var archipel := false
## Gewählt ist der Modus Aufbau (dritter Modus, Vorschau); aufbau_choice: Er steht beim Moduswechsel zur Wahl.
var aufbau := false
var aufbau_choice := false
## Online: Aufbau NEU (Dorf, scripts/dorf) ist gewählt. Steht mit dem Aufbau zur Wahl (Vorschau, nur mit --dev).
var dorf := false
const DORF_NOTE := "Aufbau NEU (Vorschau)"
const AUFBAU_NOTE := "Aufbau (Vorschau)"
var _archipel_styles := {}  # Volk -> Satz aus data/archipel.json
const ARCHIPEL_NOTE := "Archipel: Heimatinseln, Seewege, Monument"
## Überschrift; online liegt an ihrer Stelle die Tafel mit dem Einladungscode (online_banner.gd).
var title_label: Label
## Online-Tafel des Gastgebers (online_banner.gd): Klick auf Code/Knopf, LT oder Strg+C kopiert den Code.
var copy_banner: Control
var _board_label: Label
var _who_label: Label
var _option_label: Label
var _speed_arrow: Label
## Ziel neben dem Tempo: „Ziel: N Punkte“ (nur Anzeige, feste Breite).
var _goal_label: Label
var _hint_label: Label
var _bar: ProgressBar
var _bar_label: Label
var _footer: HBoxContainer
## Host: wartende Beitrittsanfragen [[key, Name], …]; die erste steht in der Tafel (feste Größe).
var _asks: Array = []
var _ask_panel: PanelContainer = null
var _ask_title: Label = null
var _ask_chips: Array = []
const ASK_SIZE := Vector2(660, 150)
var _hint_time := 0.0
var _pulse := 0.0
## Inhalt der Lobby (Rand mit Titel, Karten, Fußzeile); bei kleiner Fläche verkleinert (siehe _fit_view).
var _margin: MarginContainer
## Kleinste Fläche, für die die Lobby gebaut ist (vier Karten nebeneinander).
const DESIGN_SIZE := Vector2(1280, 720)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.make_theme()
	_load_peoples()
	_build_ui()
	resized.connect(_fit_view)
	_margin.minimum_size_changed.connect(_fit_view, CONNECT_DEFERRED)
	_fit_view()
	InputRouter.pressed.connect(handle_pressed)
	InputRouter.any_button.connect(_on_any_button)
	InputRouter.pointer_moved.connect(handle_pointer)
	InputRouter.device_connection.connect(_on_device_connection)
	InputRouter.touch_mode_changed.connect(_on_touch_mode)
	Audio.auto_ui = false
	_refresh()


func _exit_tree() -> void:
	Audio.auto_ui = true
	if InputRouter.pressed.is_connected(handle_pressed):
		InputRouter.pressed.disconnect(handle_pressed)
	if InputRouter.any_button.is_connected(_on_any_button):
		InputRouter.any_button.disconnect(_on_any_button)
	if InputRouter.pointer_moved.is_connected(handle_pointer):
		InputRouter.pointer_moved.disconnect(handle_pointer)
	if InputRouter.touch_mode_changed.is_connected(_on_touch_mode):
		InputRouter.touch_mode_changed.disconnect(_on_touch_mode)
	if InputRouter.device_connection.is_connected(_on_device_connection):
		InputRouter.device_connection.disconnect(_on_device_connection)


func _on_touch_mode(_on: bool) -> void:
	if is_inside_tree():
		_refresh()


## Leert alle Plätze und Optionen (z. B. nach einer beendeten Partie).
func reset() -> void:
	_seats.clear()
	_focus.clear()
	_started = false
	countdown = -1.0
	auto_cancelled = false
	_apply_defaults()
	_show_hint("")
	_refresh()


## Aktuelle Plätze im Format von start_requested.
func get_seats() -> Array:
	var out: Array = []
	for s in _seats:
		out.append({"device": s.device, "people": _people_ids[s.idx], "bot": bool(s.get("bot", false)),
			"name": "" if s.get("bot", false) else seat_name(out.size())})
		if s.get("bot", false):
			out[-1]["level"] = str(s.get("level", Bot.DEFAULT_LEVEL))
		elif int(s.device) <= NET_DEVICE:
			out[-1]["net"] = NET_DEVICE - int(s.device)
	return out


# --- Online ----------------------------------------------------------------------

func _is_net(device: int) -> bool:
	return device <= NET_DEVICE


## Geräteart für Tastenbilder und Gerätebild; Mitspieler an anderen Rechnern: "online".
func _kind(device: int) -> String:
	return "online" if _is_net(device) else InputRouter.device_kind(device)


func _net_seat(gid: int) -> int:
	for i in _seats.size():
		if int(_seats[i].device) == NET_DEVICE - gid:
			return i
	return -1


## Menschen an diesem Rechner.
func local_humans() -> int:
	var n := 0
	for s in _seats:
		if not s.get("bot", false) and not _is_net(int(s.device)):
			n += 1
	return n


## Host: Gast setzt sich dazu. Ist alles voll, macht der zuletzt geholte Computer Platz. false = kein Platz.
func net_add(gid: int, guest_name: String) -> bool:
	if _net_seat(gid) >= 0:
		return true
	if _seats.size() >= max_seats() and not remove_bot():
		return false
	_join_one(NET_DEVICE - gid)
	_seats[-1]["name"] = guest_name
	_show_hint("%s ist beigetreten." % guest_name)
	_refresh()
	return true


## Host: Gast ist weg, sein Platz wird frei.
func net_remove(gid: int) -> void:
	var i := _net_seat(gid)
	if i < 0:
		return
	var who := seat_name(i)
	close_detail(i)
	_seats.remove_at(i)
	_cancel_countdown()
	_show_hint("%s hat die Lobby verlassen." % who)
	Audio.play("leave", -4.0)
	_refresh()


## Host: Befehl eines Gastes. Ein Gast steuert nur seinen eigenen Platz (Volk, bereit).
func net_cmd(gid: int, cmd: String, value := 0) -> void:
	var seat := _net_seat(gid)
	if seat < 0 or _started:
		return
	match cmd:
		"left", "right", "accept":
			handle_pressed(NET_DEVICE - gid, StringName(cmd))
		"back":
			if _seats[seat].locked:
				handle_pressed(NET_DEVICE - gid, &"back")
		"pick":
			if not _seats[seat].locked and value >= 0 and value < _people_ids.size() and not _blocked_for(value, seat):
				_seats[seat].idx = value
				_bump(seat)
				_refresh()


## Host: Stand der Lobby für die Gäste (nur einfache Daten).
func net_state() -> Dictionary:
	var seats: Array = []
	for i in _seats.size():
		var st: Dictionary = _seats[i]
		var bot: bool = st.get("bot", false)
		seats.append({"i": int(st.idx), "l": bool(st.locked), "b": bot, "lv": str(st.get("level", "")),
			"n": seat_name(i), "g": -1 if bot else (NET_DEVICE - int(st.device) if _is_net(int(st.device)) else 0)})
	return {"seats": seats, "board": _board_idx, "speed": speed, "win": win_points, "cancel": auto_cancelled, "mode": mode_id()}


## Gast: Stand der Lobby vom Host übernehmen. Ungültiges wird ausgelassen.
func net_apply(d: Dictionary) -> void:
	var list = d.get("seats")
	if not list is Array or _people_ids.is_empty():
		return
	var seats: Array = []
	for e in list:
		if seats.size() >= max_seats() or not e is Dictionary or not e.get("i") is int or not e.get("g") is int:
			continue
		if e.i < 0 or e.i >= _people_ids.size():
			continue
		var bot := bool(e.get("b", false))
		var st := {"idx": int(e.i), "locked": bool(e.get("l", false)), "name": PlayerNames.clean(str(e.get("n", "")))}
		if bot:
			st["bot"] = true
			st["device"] = BOT_DEVICE
			var lv := str(e.get("lv", ""))
			st["level"] = lv if Bot.is_level(lv) else Bot.DEFAULT_LEVEL
			st["locked"] = true
		else:
			st["device"] = net_device if int(e.g) == net_gid else NET_DEVICE - maxi(int(e.g), 0)
		seats.append(st)
	var was := _seats.size()
	_seats = seats
	if d.get("board") is int and _board_valid(d.board):
		_board_idx = d.board
	archipel = str(d.get("mode", "")) == "archipel"
	aufbau = str(d.get("mode", "")) == "aufbau"
	dorf = str(d.get("mode", "")) == "dorf"
	if Settings.speed_index(str(d.get("speed", speed))) >= 0:
		speed = str(d.get("speed", speed))
	if d.get("win") is int and int(d.win) >= WIN_MIN and int(d.win) <= WIN_MAX:
		win_points = int(d.win)
	auto_cancelled = bool(d.get("cancel", false))
	if _seats.size() > was:
		Audio.play("join", -6.0)
	_refresh()


## Gast: Eingaben gehen an den Host; nur die Völker-Tafel blättert hier.
func _guest_pressed(cmd: StringName) -> void:
	var seat := _net_seat_mine()
	if seat >= 0 and seat < _cards.size() and _cards[seat].detail.visible:
		if cmd == &"accept":
			if net_send.is_valid():
				net_send.call("pick", int(_cards[seat].detail_idx))
			close_detail(seat)
			Audio.play("ui_confirm", -6.0)
		else:
			_detail_input(seat, cmd)
		_refresh()
		return
	match cmd:
		&"left", &"right", &"accept":
			if net_send.is_valid():
				net_send.call(String(cmd), 0)
			Audio.play("ui_move", -6.0, randf_range(0.97, 1.03))
		&"back":
			if seat >= 0 and _seats[seat].locked:
				if net_send.is_valid():
					net_send.call("back", 0)
				Audio.play("ui_back", -6.0)
			else:
				Audio.play("ui_back", -6.0)
				back_requested.emit()
		&"y", &"info", &"volk":
			if seat >= 0:
				open_detail(seat)
				_refresh()


## Gast: Knöpfe auf der eigenen Karte (Maus, Finger) wirken wie die Tasten.
func _guest_slot(cmd: String) -> void:
	var parts := cmd.split(":")
	var seat := _net_seat_mine()
	if parts.size() != 3 or seat < 0 or int(parts[1]) != seat:
		return
	match StringName(parts[2]):
		&"volk-":
			_guest_pressed(&"left")
		&"volk+":
			_guest_pressed(&"right")
		&"ready":
			_guest_pressed(&"back" if _seats[seat].locked else &"accept")
		&"info":
			_guest_pressed(&"info")


func _net_seat_mine() -> int:
	for i in _seats.size():
		if not _seats[i].get("bot", false) and not _is_net(int(_seats[i].device)):
			return i
	return -1


func get_options() -> Dictionary:
	var out := {"hold_to_show": _hold_to_show, "board": BOARD_SIZES[_board_idx][0], "speed": speed}
	if archipel:
		out["mode"] = "archipel"
	else:
		out["win_points"] = win_points
		if aufbau:
			out["mode"] = "aufbau"
		elif dorf:
			out["mode"] = "dorf"
	return out


## Gewählter Modus: "" (klassisch), "archipel" oder "aufbau".
func mode_id() -> String:
	if dorf:
		return "dorf"
	return "archipel" if archipel else ("aufbau" if aufbau else "")


## Plan aus „Neues Spiel“: players Menschen auf controllers Geräte verteilen (die ersten Geräte bekommen die
## übrigen Plätze) und device gleich beitreten lassen.
func apply_plan(controllers: int, players: int, device: int) -> void:
	controllers = clampi(controllers, 1, max_seats())
	players = clampi(players, controllers, max_seats())
	_shares.clear()
	for k in controllers:
		_shares.append(players / controllers + (1 if k < players % controllers else 0))
	if device != BOT_DEVICE and not _people_ids.is_empty():
		_join(device)
	_refresh()


## Wie viele Plätze bekommt das nächste neue Gerät?
func _next_share() -> int:
	var devices := {}
	for s in _seats:
		if not s.get("bot", false):
			devices[s.device] = true
	var k := devices.size()
	return int(_shares[k]) if k < _shares.size() else 1


## Höchstes Ziel der gewählten Brettgröße: was mit allen Gebäuden und beiden Titeln sicher erreichbar ist.
func win_max() -> int:
	var info: Dictionary = _board_info[_board_idx] if _board_idx < _board_info.size() else {}
	return clampi(int(info.get("win_max", WIN_MAX)), WIN_MIN, WIN_MAX)


## Vorgabe der gewählten Brettgröße (balance.json), in den Grenzen der Lobby.
func _board_win_points() -> int:
	var info: Dictionary = _board_info[_board_idx] if _board_idx < _board_info.size() else {}
	return clampi(int(info.get("win_points", 10)), WIN_MIN, win_max())


## Spielgeschwindigkeit wechseln (Langsam, Normal, Schnell, Sehr schnell; umlaufend).
func cycle_speed(step: int) -> void:
	var i := posmod(Settings.speed_index(speed) + step, Settings.BOT_SPEEDS.size())
	speed = Settings.BOT_SPEEDS[i][0]


## Höchstzahl der Plätze: auf dem „Sehr kleinen“ Brett (7 Felder) nur 3. Bei vier Spielern könnten sich die
## Startsiedlungen gegenseitig so verbauen, dass die Aufbauphase nicht zu Ende geht (bei drei geht das nie).
func max_seats() -> int:
	if not (archipel or aufbau or dorf) and _board_idx >= 0 and _board_idx < BOARD_SIZES.size() \
			and str(BOARD_SIZES[_board_idx][0]) == "sehr_klein":
		return SEATS_SEHR_KLEIN
	return MAX_SEATS


func min_seats() -> int:
	return MIN_SEATS_ARCHIPEL if archipel or aufbau or dorf else MIN_SEATS


## Der eine Satz zum Volk; im Archipel zählen andere Stärken als im klassischen Spiel.
func _playstyle(idx: int) -> String:
	return str(_archipel_styles.get(_people_ids[idx], "")) if archipel else str(_people(idx).get("playstyle", ""))


## Sind alle Beigetretenen bereit und genug Spieler da?
func all_ready() -> bool:
	if _seats.size() < min_seats() or human_count() == 0:
		return false
	for s in _seats:
		if not s.locked:
			return false
	return true


func _humans_ready() -> bool:
	for s in _seats:
		if not s.get("bot", false) and not s.locked:
			return false
	return true


func human_count() -> int:
	var n := 0
	for s in _seats:
		if not s.get("bot", false):
			n += 1
	return n


# --- Namen -----------------------------------------------------------------------

## Name von Platz i: selbst gewählt oder „Spieler i+1“; Computer heißen „Computer“.
func seat_name(i: int) -> String:
	if i < 0 or i >= _seats.size():
		return ""
	if _seats[i].get("bot", false):
		return "Computer"
	var n := str(_seats[i].get("name", ""))
	return n if n != "" else PlayerNames.default_name(i)


## Namenstafel für Platz seat öffnen (nur solange er noch nicht bereit ist).
func open_name_entry(seat: int) -> void:
	if seat < 0 or seat >= _seats.size() or _seats[seat].get("bot", false):
		return
	var st: Dictionary = _seats[seat]
	if st.locked or seat >= _cards.size():
		return
	var device := int(st.device)
	close_name_entry(device)
	var e := NameEntry.new()
	# Finger (Handy): große Tafel mittig über der Lobby; die kleine in der Karte hätte Tasten von 20 Punkten.
	var big := device == KEYBOARD and TouchScale.finger()
	e.compact = not big
	e.finger = big
	e.typing = device == KEYBOARD
	e.kind = InputRouter.device_kind(device)
	e.setup(tr("Name für Spieler %d") % (seat + 1) if big else "", str(st.get("name", "")), PlayerNames.default_name(seat))
	e.done.connect(func(n: String):
		# Nur ein selbst gewählter Name bleibt am Platz (der Vorschlag richtet sich nach der Platznummer).
		st["name"] = "" if n == e.suggestion else n
		close_name_entry(device))
	e.cancelled.connect(close_name_entry.bind(device))
	_editors[device] = {"entry": e, "seat": st}
	if big:
		add_child(e)
	else:
		_cards[seat].panel.add_child(e)
	Audio.play("ui_confirm", -6.0)


## Eingabe dieses Geräts schließen (ohne den Namen zu übernehmen).
func close_name_entry(device: int) -> void:
	if not _editors.has(device):
		return
	_editors[device].entry.queue_free()
	_editors.erase(device)
	_refresh()


## Tippt gerade jemand seinen Namen?
func is_naming() -> bool:
	return not _editors.is_empty()


## Offene Eingabe dieses Geräts (null = keine).
func name_entry(device: int) -> NameEntry:
	return _editors[device].entry if _editors.has(device) else null


## Eingaben folgen ihrem Platz: Rückt er auf eine andere Karte, rückt die Eingabe mit; ist er weg, schließt sie.
func _place_name_entries() -> void:
	for device in _editors.keys():
		var e: NameEntry = _editors[device].entry
		var seat := -1
		for i in _seats.size():
			if is_same(_seats[i], _editors[device].seat):
				seat = i
		if seat < 0:
			e.queue_free()
			_editors.erase(device)
			continue
		e.suggest(PlayerNames.default_name(seat))
		if e.compact and e.get_parent() != _cards[seat].panel:
			e.reparent(_cards[seat].panel, false)


# --- Mehrere Menschen an einem Gerät -------------------------------------------


## Hat ein Gerät mehr als einen Platz?
func _shares_device() -> bool:
	var seen := {}
	for s in _seats:
		if s.get("bot", false):
			continue
		if seen.has(s.device):
			return true
		seen[s.device] = true
	return false


## Karten, die ein Gerät mit ⯆ erreicht: seine eigenen Menschen und alle Computer (Indizes in _seats).
## Ein Gerät ohne eigenen Platz erreicht keine.
func _cursor_seats(device: int) -> Array:
	var out: Array = []
	if _own_seats(device).is_empty():
		return out
	for i in _seats.size():
		if _seats[i].get("bot", false) or int(_seats[i].device) == device:
			out.append(i)
	return out


## Menschliche Plätze dieses Geräts (Indizes in _seats).
func _own_seats(device: int) -> Array:
	var out: Array = []
	for i in _seats.size():
		if int(_seats[i].device) == device and not _seats[i].get("bot", false):
			out.append(i)
	return out


## Selbst gewählter Platz dieses Geräts: Index, -2 = freier Platz, -1 = keiner (dann gilt der erste offene).
func _focus_index(device: int) -> int:
	if not _focus.has(device):
		return -1
	var f = _focus[device]
	if f is String:
		if _seats.size() < max_seats():
			return -2
	else:
		for i in _seats.size():
			if is_same(_seats[i], f):
				return i
	_focus.erase(device)
	return -1


## Platz, den dieses Gerät gerade einstellt: selbst gewählt, sonst der erste noch nicht bereite (-1 = keiner).
func editing_seat(device: int) -> int:
	var f := _focus_index(device)
	if f != -1:
		return f
	for i in _own_seats(device):
		if not _seats[i].locked:
			return i
	return -1


## Zeigt die Lobby, welchen Platz dieses Gerät einstellt? Nur wenn es mehrere Karten erreicht (eigene Spieler,
## Computer) oder selbst gewechselt hat.
func _marks_focus(device: int) -> bool:
	return _cursor_seats(device).size() > 1 or _focus.has(device)


const NO_FOCUS := -1000


## Gerät, das gerade den (ersten) freien Platz gewählt hat, sonst NO_FOCUS.
func _free_focus_device() -> int:
	for d in _focus.keys():
		if _focus_index(int(d)) == -2:
			return int(d)
	return NO_FOCUS


func _set_focused(c: Dictionary, on: bool) -> void:
	if c.focused != on:
		c.focused = on
		c.panel.queue_redraw()


## ⯆ wechselt die Karte (eigene Spieler, Computer, freier Platz); auf einem freien Platz fügt A dort einen
## Spieler hinzu, B kehrt zurück. true = Taste verbraucht.
func _focus_input(device: int, cmd: StringName) -> bool:
	if device == BOT_DEVICE or _is_net(device) or net_role == "guest":
		return false
	var own := _cursor_seats(device)
	if own.is_empty():
		return false
	var f := _focus_index(device)
	if cmd == &"down":
		var opts: Array = own.duplicate()
		if _seats.size() < max_seats():
			opts.append(-2)
		if opts.size() < 2:
			return false
		var cur := f
		if cur == -1:
			cur = editing_seat(device)
			if cur < 0:
				cur = own[0]
		var next = opts[(opts.find(cur) + 1) % opts.size()]
		_focus[device] = "free" if next == -2 else _seats[next]
		Audio.play("ui_move", -6.0, randf_range(0.97, 1.03))
		if next >= 0:
			_bump(next)
		return true
	if f != -2:
		return false
	match cmd:
		&"accept":
			_join_one(device)
			_focus[device] = _seats[-1]
			return true
		&"back":
			_focus.erase(device)
			Audio.play("ui_back", -6.0)
			return true
		&"left", &"right", &"up", &"y", &"info":
			return true
	return false


# --- Computergegner ------------------------------------------------------------

## Nächsten freien Platz mit einem Computer füllen: zufälliges Volk, das noch niemand hat, Stufe Mittel. Er ist
## sofort bereit. editor = Gerät, dessen Rahmen auf die neue Karte springt (Volk und Stufe gleich einstellen).
func add_bot(editor := BOT_DEVICE) -> bool:
	if _seats.size() >= max_seats():
		_show_hint("Alle %d Plätze sind belegt." % max_seats())
		Audio.play("trade_no", -10.0)
		return false
	# Nur Völker, die kein anderer Platz hat oder ansieht: eine menschliche Wahl bleibt unangetastet.
	var free: Array = []
	for i in _people_ids.size():
		if not _used_by_other(i, -1):
			free.append(i)
	if free.is_empty():
		_show_hint("Kein Volk mehr frei.")
		return false
	_cancel_countdown()
	auto_cancelled = false
	var idx: int = free[randi() % free.size()]
	# Stufe wie beim letzten Mal an dieser Stelle (erster, zweiter, dritter Computer), sonst Mittel.
	var bots := 0
	for s in _seats:
		if s.get("bot", false):
			bots += 1
	var level := str(_last_seat(true, bots).get("level", Bot.DEFAULT_LEVEL))
	if not Bot.LEVELS.any(func(e): return e[0] == level):
		level = Bot.DEFAULT_LEVEL
	var seat := {"device": BOT_DEVICE, "idx": idx, "locked": true, "bot": true, "level": level}
	_seats.append(seat)
	if editor != BOT_DEVICE and not _is_net(editor):
		_focus[editor] = seat
	_push_viewers(idx, _seats.size() - 1)
	Audio.play("join", -4.0, 0.8)
	_pop(_seats.size() - 1, 0.9)
	return true


## n-ter Mensch (bot = false) bzw. n-ter Computer der letzten Runde (defaults.last_seats); leer = gab es nicht.
func _last_seat(bot: bool, n: int) -> Dictionary:
	var last = defaults.get("last_seats", [])
	if not last is Array:
		return {}
	for st in last:
		if st is Dictionary and bool(st.get("bot", false)) == bot:
			if n == 0:
				return st
			n -= 1
	return {}


## So viele Plätze füllt Start auf: die kleinste Runde, oder so viele wie zuletzt, wenn wieder gleich viele
## Menschen am Tisch sitzen (wer zuletzt gegen drei Computer spielte, bekommt wieder drei).
func _fill_seats() -> int:
	var last = defaults.get("last_seats", [])
	if net_role != "" or not last is Array:
		return min_seats()
	var humans := 0
	for st in last:
		if st is Dictionary and not bool(st.get("bot", false)):
			humans += 1
	if humans != human_count() or humans == last.size():
		return min_seats()
	return clampi(last.size(), min_seats(), max_seats())


## Letzten Bot entfernen.
func remove_bot() -> bool:
	for i in range(_seats.size() - 1, -1, -1):
		if _seats[i].get("bot", false):
			_cancel_countdown()
			_seats.remove_at(i)
			Audio.play("leave", -4.0)
			return true
	return false


## Stufe des Computers auf Platz seat wechseln (Leicht → Mittel → Schwer → Leicht).
func cycle_level(seat: int, step: int) -> void:
	if seat < 0 or seat >= _seats.size() or not _seats[seat].get("bot", false):
		return
	var ids: Array = Bot.LEVELS.map(func(e): return e[0])
	var i := ids.find(str(_seats[seat].get("level", Bot.DEFAULT_LEVEL)))
	var n := posmod((i if i >= 0 else 1) + step, ids.size())
	_seats[seat].level = ids[n]
	Audio.play("ui_move", -6.0, 0.9 + 0.1 * n)
	_bump(seat)


## Computer, auf dem der Rahmen dieses Geräts steht (-1 = keiner).
func editing_bot(device: int) -> int:
	var f := _focus_index(device)
	return f if f >= 0 and _seats[f].get("bot", false) else -1


## Wer (noch nicht bereit) dasselbe Volk wie Platz seat ansieht, wird weitergeschoben.
func _push_viewers(idx: int, seat: int) -> void:
	for i in _seats.size():
		if i != seat and not _seats[i].locked and _seats[i].idx == idx:
			_cycle(i, 1)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _started or _people_ids.is_empty() or is_naming():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C \
			and (event.ctrl_pressed or event.meta_pressed) and _can_copy():
		get_viewport().set_input_as_handled()
		copy_banner.copy_code()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		get_viewport().set_input_as_handled()
		var device := KEYBOARD
		var people := ""
		for s in _seats:
			if not s.get("bot", false):
				device = s.device
				people = _people_ids[s.idx]
				break
		_started = true
		test_requested.emit(device, people)


# --- Beitrittsanfragen (Host) ------------------------------------------------

## Jemand möchte online mitspielen: Tafel zeigen (weitere Anfragen warten dahinter).
func net_ask(key: int, guest_name: String) -> void:
	for a in _asks:
		if int(a[0]) == key:
			return
	_asks.append([key, guest_name])
	Audio.play("join", -4.0)
	_show_ask()


func net_ask_gone(key: int) -> void:
	_asks = _asks.filter(func(a): return int(a[0]) != key)
	_show_ask()


## Gastgeber antwortet auf die erste Anfrage.
func answer_ask(yes: bool) -> void:
	if _asks.is_empty():
		return
	var a: Array = _asks.pop_front()
	Audio.play("ui_confirm" if yes else "ui_back", -6.0)
	_show_ask()
	net_answer.emit(int(a[0]), yes)


func asking() -> String:
	return str(_asks[0][1]) if not _asks.is_empty() else ""


func _show_ask() -> void:
	if _ask_panel == null:
		_build_ask()
	_ask_panel.visible = not _asks.is_empty()
	if _asks.is_empty():
		return
	_ask_title.text = tr("%s möchte mitspielen") % str(_asks[0][1])
	var kind := _footer_kind()
	for chip in _ask_chips:
		var glyph: Control = chip.get_child(0)
		var fresh: Control = ButtonGlyph.make(kind, chip.get_meta("cmd"), UITheme.KEY_GLYPH_LARGE)
		if glyph.get_meta("kind", "") != kind:
			chip.remove_child(glyph)
			glyph.queue_free()
			fresh.set_meta("kind", kind)
			chip.add_child(fresh)
			chip.move_child(fresh, 0)
		else:
			fresh.free()


## Tafel fester Größe unter dem Code: Name, ein Satz, zwei Knöpfe (bewegen sich nie).
func _build_ask() -> void:
	_ask_panel = PanelContainer.new()
	_ask_panel.z_index = 20
	_ask_panel.custom_minimum_size = ASK_SIZE
	_ask_panel.anchor_left = 0.5
	_ask_panel.anchor_right = 0.5
	_ask_panel.offset_left = -ASK_SIZE.x * 0.5
	_ask_panel.offset_right = ASK_SIZE.x * 0.5
	_ask_panel.offset_top = 92
	_ask_panel.offset_bottom = 92 + ASK_SIZE.y
	_ask_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ask_panel.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.GOLD, Color(UITheme.WOOD_DARK, 0.97), 3, UITheme.R_L, Vector2(18, 10)))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ask_panel.add_child(box)
	_ask_title = _label("", UITheme.FS_LEAD, UITheme.GOLD)
	_ask_title.add_theme_font_override("font", UITheme.font_bold())
	_ask_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ask_title.clip_text = true
	_ask_title.custom_minimum_size = Vector2(ASK_SIZE.x - 40, 34)
	box.add_child(_ask_title)
	var sub := _label("Nimm nur an, wen du kennst.", UITheme.FS_BODY, UITheme.PARCHMENT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", UITheme.GAP_XXL)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	_ask_chips.clear()
	for pair in [[&"accept", "Annehmen"], [&"back", "Ablehnen"]]:
		var chip := HBoxContainer.new()
		chip.custom_minimum_size = Vector2(200, 40)
		chip.alignment = BoxContainer.ALIGNMENT_CENTER
		chip.add_theme_constant_override("separation", 8)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.set_meta("cmd", pair[0])
		var glyph: Control = ButtonGlyph.make(_footer_kind(), pair[0], UITheme.KEY_GLYPH_LARGE)
		glyph.set_meta("kind", _footer_kind())
		chip.add_child(glyph)
		chip.add_child(_label(pair[1], UITheme.FS_SUBHEAD, UITheme.PARCHMENT))
		row.add_child(chip)
		_ask_chips.append(chip)
	add_child(_ask_panel)


# --- Daten -------------------------------------------------------------------

func _load_peoples() -> void:
	var f := FileAccess.open(BALANCE_PATH, FileAccess.READ)
	if f == null:
		push_error("Lobby: %s nicht lesbar" % BALANCE_PATH)
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("peoples")) != TYPE_DICTIONARY:
		push_error("Lobby: 'peoples' fehlt in %s" % BALANCE_PATH)
		return
	_peoples = data["peoples"]
	_people_ids = _peoples.keys()
	var own: Dictionary = AGame.load_config().get("peoples", {})
	for id in own:
		_archipel_styles[id] = str(own[id].get("playstyle", ""))
	_board_info = board_infos(data)
	_apply_defaults()


## Je Eintrag aus BOARD_SIZES: {fields, harbors, win_points} oder leer (Preset fehlt oder ist fehlerhaft).
## data = balance.json; leer liest die Datei selbst (für „Neues Spiel“).
static func board_infos(data: Dictionary = {}) -> Array:
	if data.is_empty():
		var f := FileAccess.open(BALANCE_PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text()) if f != null else null
		data = parsed if parsed is Dictionary else {}
	var out: Array = []
	for size in BOARD_SIZES:
		var bcfg := HexBoard.resolve_config(data.get("board", {}), size[0])
		if HexBoard.validate_config(bcfg) != "":
			out.append({})
		else:
			var rules := {"pieces": data.get("pieces", {}).duplicate(), "bonus_points": data.get("bonus_points", 2)}
			rules.pieces.merge(bcfg.get("pieces", {}), true)
			out.append({"fields": HexBoard.land_count(int(bcfg.radius), bool(bcfg.get("trim", false))), "harbors": HexBoard.harbor_count(bcfg),
				"win_points": int(bcfg.get("win_points", data.get("win_points", 10))), "win_max": GameRules.max_win_points(rules)})
	return out


## Option „Karten nur beim Halten“ und Brettgröße aus den Vorgaben (sonst aus / erste gültige Größe).
func _apply_defaults() -> void:
	_hold_to_show = bool(defaults.get("hold_to_show", false))
	speed = str(defaults.get("speed", "normal"))
	if Settings.speed_index(speed) < 0:
		speed = "normal"
	_board_idx = _first_valid_board()
	var want := str(defaults.get("board", ""))
	for i in BOARD_SIZES.size():
		if BOARD_SIZES[i][0] == want and _board_valid(i):
			_board_idx = i
	win_points = _board_win_points()
	if defaults.get("win_points") is int:
		win_points = clampi(int(defaults.win_points), WIN_MIN, win_max())


# --- Eingabe -----------------------------------------------------------------

## Verarbeitet einen Befehl eines Geräts (verbunden mit InputRouter.pressed).
func handle_pressed(device: int, cmd: StringName) -> void:
	if not is_visible_in_tree() or _people_ids.is_empty() or _started:
		return
	if _editors.has(device):
		_editors[device].entry.handle(cmd)
		return
	if String(cmd).begins_with(SLOT + ":"):
		if net_role == "guest":
			_guest_slot(String(cmd))
		else:
			_slot_cmd(device, String(cmd))
			_refresh()
		return
	if net_role == "guest":
		_guest_pressed(cmd)
		return
	# LT (Tastatur H, Maus auf Code/Knopf): Einladungscode kopieren.
	if cmd == &"lt" and not _is_net(device) and _can_copy():
		copy_banner.copy_code()
		return
	# Beitrittsanfrage: A nimmt an, B lehnt ab (jedes Gerät am Rechner des Gastgebers).
	if not _asks.is_empty() and not _is_net(device) and cmd in [&"accept", &"back"]:
		answer_ask(cmd == &"accept")
		return
	# Offene Völker-Tafel dieses Geräts bekommt alle Tasten.
	for k in mini(_cards.size(), _seats.size()):
		if _cards[k].detail.visible and int(_cards[k].detail_dev) == device:
			_detail_input(k, cmd)
			_refresh()
			return
	if _focus_input(device, cmd):
		_refresh()
		return
	var seat := _seat_for(device, cmd)
	if seat < 0:
		# Tastatur: jede Taste außer Zurück tritt bei (auch Pfeile/WASD), wie ein Controllerknopf.
		if cmd in JOIN_CMDS or (device == KEYBOARD and cmd != &"back"):
			_join(device)
		elif cmd == &"back":
			if human_count() == 0 or (net_role == "host" and local_humans() == 0 and not _is_net(device)):
				_seats.clear()
				Audio.play("ui_back", -6.0)
				back_requested.emit()
				return
			_cancel_countdown()
		else:
			return
		_refresh()
		return
	match cmd:
		&"accept":
			if _seats[seat].get("bot", false):
				return
			elif not _seats[seat].locked:
				_lock(seat)
			elif _solo_start():
				# Allein und schon bereit: ein zweites A startet (wie Start), statt still nichts zu tun.
				_try_start()
		&"back":
			_cancel_countdown()
			if _seats[seat].locked and not _seats[seat].get("bot", false):
				_seats[seat].locked = false
				Audio.play("ui_back", -6.0)
			else:
				_leave(seat)
		&"left", &"right":
			var step := -1 if cmd == &"left" else 1
			if not _seats[seat].locked or _seats[seat].get("bot", false):
				_cycle(seat, step)
				Audio.play("ui_move", -6.0, randf_range(0.97, 1.03))
				_bump(seat)
			elif _is_host(device) and mode_choice:
				_toggle_mode()
				Audio.play("ui_move", -6.0, randf_range(0.97, 1.03))
		&"y", &"info", &"volk":
			if _seats[seat].get("bot", false):
				return
			open_detail(seat)
		&"x":
			add_bot(device)
		&"up" when _seats[seat].get("bot", false):
			cycle_level(seat, 1)
		&"up" when not _seats[seat].locked:
			# Noch nicht bereit: ⯅ ändert den Namen.
			open_name_entry(seat)
			return
		&"up", &"down":
			# Bereit: Platz 1 stellt die Spielgeschwindigkeit ein (⯅ reihum; ⯆ wechselt sonst den Platz).
			if _is_host(device):
				cycle_speed(1 if cmd == &"up" else -1)
				Audio.play("ui_move", -6.0)
			else:
				return
		&"rb":
			_add_human(device)
		&"start":
			_try_start()
		_:
			return
	_refresh()


## Maus (gehört zur Tastatur): ohne Platz tritt ein Klick bei. Mit Platz wechselt ein Klick auf ⯇/⯈ das
## Volk, ein Klick auf die eigene Karte meldet bereit; online wechselt der Gastgeber bereit per Klick den Modus.
func handle_pointer(pos: Vector2) -> void:
	if not is_visible_in_tree() or _people_ids.is_empty() or _started:
		return
	if _editors.has(KEYBOARD):
		var cmd: StringName = _editors[KEYBOARD].entry.hover(pos)
		if cmd != &"":
			InputRouter.claim_pointer(cmd)
		return
	if copy_banner != null and is_instance_valid(copy_banner):
		var on_copy: bool = copy_banner.over_copy(pos)
		copy_banner.set_hover(on_copy)
		if on_copy:
			InputRouter.claim_pointer(&"lt")
			return
	if _ask_panel != null and _ask_panel.visible:
		for chip in _ask_chips:
			if Pointer.over(chip, pos):
				InputRouter.claim_pointer(chip.get_meta("cmd"))
				return
		if Pointer.over(_ask_panel, pos):
			InputRouter.claim_pointer()
			return
	# Die Tastenzeile ist anklickbar: Nur so kommen mit der Maus Computer dazu und die Partie los.
	for part in _footer.get_children():
		if part.has_meta("cmd") and not part.is_queued_for_deletion() and Pointer.over(part, pos):
			InputRouter.claim_pointer(part.get_meta("cmd"))
			return
	# Knöpfe der Karten (Platz, Stufe, ✕, Pfeile …): jeder meint seine Karte („slot:<Karte>:<Aktion>“).
	var slot := _card_target(pos)
	if slot != "":
		InputRouter.claim_pointer(StringName(slot))
		return
	var seat := _seat_for(KEYBOARD, &"left")
	for k in mini(_cards.size(), _seats.size()):
		if _cards[k].detail.visible and int(_cards[k].detail_dev) == KEYBOARD:
			seat = k
	if seat < 0:
		# Noch niemand an der Maus: ein Klick irgendwo tritt bei.
		InputRouter.claim_pointer()
		return
	if seat >= _cards.size():
		return
	var c: Dictionary = _cards[seat]
	if c.detail.visible:
		if Pointer.over_target(c.d_arrow_l, pos):
			InputRouter.claim_pointer(&"left")
		elif Pointer.over_target(c.d_arrow_r, pos):
			InputRouter.claim_pointer(&"right")
		elif Pointer.over(c.panel, pos):
			InputRouter.claim_pointer(&"back")
		return
	if mode_choice and _is_host(KEYBOARD) and _seats[seat].locked and (Pointer.over(_board_label, pos) or Pointer.over(_who_label, pos)):
		InputRouter.claim_pointer(&"right")


## Befehl „slot:<Karte>:<Aktion>“ für das, was Maus oder Finger an pos auf einer Karte trifft; "" = nichts.
func _card_target(pos: Vector2) -> String:
	for k in mini(_cards.size(), max_seats()):
		var c: Dictionary = _cards[k]
		if not c.panel.visible or c.detail.visible:
			continue
		for part in [c.remove_slot, c.empty_btns, c.keys]:
			if part.is_visible_in_tree():
				var hit := _chip_at(part, pos)
				if hit != "":
					return hit
		if k >= _seats.size():
			continue
		var st: Dictionary = _seats[k]
		var bot: bool = st.get("bot", false)
		var can_pick: bool = bot or not st.locked
		if can_pick and Pointer.over_target(c.arrow_l, pos):
			return _slot(k, &"volk-")
		if can_pick and Pointer.over_target(c.arrow_r, pos):
			return _slot(k, &"volk+")
		if not bot and Pointer.over_target(c.info_btn, pos):
			return _slot(k, &"info")
		if not bot and not st.locked and net_role != "guest" and Pointer.over(c.title, pos):
			return _slot(k, &"name")
		# Klick auf die eigene (Maus-)Karte meldet bereit; die Knöpfe der Karten gelten für jede Karte am Rechner.
		if not bot and not st.locked and int(st.device) == KEYBOARD and Pointer.over(c.panel, pos):
			return _slot(k, &"ready")
	return ""


## Taste ohne Befehl (Stickdruck, Home …): ein freies Gerät tritt bei.
func _on_any_button(device: int) -> void:
	if not is_visible_in_tree() or _people_ids.is_empty() or _started or net_role == "guest":
		return
	for s in _seats:
		if s.device == device:
			return
	_join(device)
	_refresh()


## Welcher Platz gehört zu diesem Gerät für diesen Befehl? -1 = keiner.
func _seat_for(device: int, cmd: StringName) -> int:
	# Selbst gewählter Platz oder Computer (⯆, X): Er bekommt alle Tasten des Platzes.
	var f := _focus_index(device)
	# A gehört auch bei einem Computer dem eigenen Platz des Geräts: „Bereit“ geht ohne vorher ⯆.
	if f >= 0 and cmd in [&"accept", &"back", &"left", &"right", &"up", &"y", &"info"] \
			and not (cmd == &"accept" and _seats[f].get("bot", false)):
		return f
	var mine: Array = []
	for i in _seats.size():
		if _seats[i].device == device:
			mine.append(i)
	if mine.is_empty():
		return -1
	if mine.size() == 1 and (device != KEYBOARD or not OS.is_debug_build()):
		return mine[0]
	# Mehrere Plätze an einem Gerät (zu zweit an einem Controller; Debug: Tastatur auch per A).
	var first_unlocked := -1
	for i in mine:
		if not _seats[i].locked:
			first_unlocked = i
			break
	match cmd:
		&"accept":
			if first_unlocked < 0 and not (device == KEYBOARD and OS.is_debug_build()):
				return mine[0]
			return first_unlocked  # -1 => neuen Platz belegen (nur Debug-Tastatur)
		&"back":
			return mine[-1]
		&"left", &"right", &"up", &"y", &"info", &"volk":
			return first_unlocked if first_unlocked >= 0 else mine[0]
	return mine[0]


## Gerät tritt bei: ein Platz, beim ersten Beitritt nach dem Plan aus „Neues Spiel“ auch mehrere.
func _join(device: int) -> void:
	var count := 1
	var seated := false
	for s in _seats:
		if s.device == device:
			seated = true
	if not seated:
		count = _next_share()
	for k in count:
		if _seats.size() >= max_seats():
			if k == 0:
				_show_hint("Alle %d Plätze sind belegt." % max_seats())
				Audio.play("trade_no", -10.0)
			return
		_join_one(device)


func _join_one(device: int) -> void:
	_cancel_countdown()
	# Wie zuletzt: Der n-te Mensch bekommt wieder sein Volk vom letzten Mal, wenn es noch frei ist.
	var idx := -1
	var last_name := ""
	if not _is_net(device):
		var mine := 0
		for s in _seats:
			if not s.get("bot", false) and not _is_net(int(s.device)):
				mine += 1
		var last := _last_seat(false, mine)
		var was := _people_ids.find(str(last.get("people", "")))
		if was >= 0 and not _used_by_other(was, -1):
			idx = was
		# Auch der selbst gewählte Name kommt wieder mit (solange ihn nicht schon jemand am Tisch trägt).
		var named := str(last.get("name", ""))
		if named != "" and not _seats.any(func(s): return str(s.get("name", "")) == named):
			last_name = named
	# Sonst bevorzugt ein Volk, das noch niemand gewählt oder angesehen hat.
	for i in (_people_ids.size() if idx < 0 else 0):
		var used := false
		for s in _seats:
			if s.idx == i:
				used = true
				break
		if not used:
			idx = i
			break
	if idx < 0:
		for i in _people_ids.size():
			if not _blocked_for(i, -1):
				idx = i
				break
	_seats.append({"device": device, "idx": max(idx, 0), "locked": false})
	if last_name != "":
		_seats[-1]["name"] = last_name
	var n := _seats.size() - 1
	Audio.play("join", -2.0, Audio.JOIN_PITCH[n % Audio.JOIN_PITCH.size()])
	if device >= 0:
		Input.start_joy_vibration(device, 0.3, 0.5, 0.08)
	_pop(n, 0.9)


## Platz seat verlassen (Mensch geht, Computer wird entfernt).
func _leave(seat: int) -> void:
	_cancel_countdown()
	close_detail(seat)
	_seats.remove_at(seat)
	Audio.play("leave", -4.0)


## Bereit melden bzw. lösen (Karte seat, Maus und Finger).
func _toggle_ready(seat: int) -> void:
	if _seats[seat].get("bot", false):
		return
	if _seats[seat].locked:
		_cancel_countdown()
		_seats[seat].locked = false
		Audio.play("ui_back", -6.0)
	else:
		_lock(seat)


## Weiterer Mensch an diesem Gerät (RB, Knopf „+ Spieler“). Ein Gerät ohne Platz tritt wie sonst bei; der Rahmen
## springt auf den neuen Platz.
func _add_human(device: int) -> void:
	if net_role == "guest" or _is_net(device):
		return
	if not _seats.any(func(s): return s.device == device):
		_join(device)
		return
	if _seats.size() >= max_seats():
		_show_hint("Alle %d Plätze sind belegt." % max_seats())
		Audio.play("trade_no", -10.0)
		return
	_join_one(device)
	_focus[device] = _seats[-1]


## Befehl „slot:<Karte>:<Aktion>“ (Knöpfe der Karten).
func _slot(card: int, act: StringName) -> String:
	return "%s:%d:%s" % [SLOT, card, act]


## Befehle von Maus und Finger, die eine bestimmte Karte meinen: „slot:<Karte>:<Aktion>“ (handle_pointer).
## Aktionen: human, bot (freie Karte), x (entfernen), ready, volk-, volk+, lvl-, lvl+, name, info.
func _slot_cmd(device: int, cmd: String) -> void:
	var parts := cmd.split(":")
	if parts.size() != 3:
		return
	var i := int(parts[1])
	var act := StringName(parts[2])
	if act == &"human":
		_add_human(device)
		return
	if act == &"bot":
		if human_count() == 0:
			_join(device)
		if human_count() > 0:
			add_bot(device)
		return
	if i < 0 or i >= _seats.size() or _is_net(int(_seats[i].device)):
		return
	var st: Dictionary = _seats[i]
	var is_bot: bool = st.get("bot", false)
	match act:
		&"x":
			_leave(i)
		&"ready":
			_toggle_ready(i)
		&"volk-", &"volk+":
			if is_bot or not st.locked:
				_cycle(i, 1 if act == &"volk+" else -1)
				Audio.play("ui_move", -6.0, randf_range(0.97, 1.03))
				_bump(i)
		&"lvl-", &"lvl+":
			cycle_level(i, 1 if act == &"lvl+" else -1)
		&"name":
			open_name_entry(i)
		&"info":
			open_detail(i)


func _lock(seat: int) -> void:
	var idx: int = _seats[seat].idx
	if _locked_by_other(idx, seat):
		_show_hint("%s ist schon vergeben." % _people_name(idx))
		Audio.play("trade_no", -10.0)
		return
	_seats[seat].locked = true
	auto_cancelled = false
	# Bereit: Das Gerät geht von selbst zu seinem nächsten offenen Platz.
	for d in _focus.keys():
		if is_same(_focus[d], _seats[seat]):
			_focus.erase(d)
	Audio.play("ready", -3.0)
	_pop(seat, 1.06)
	# Andere, die dasselbe Volk ansehen, weiterschieben.
	_push_viewers(idx, seat)


func _cycle(seat: int, step: int) -> void:
	var n := _people_ids.size()
	var start: int = _seats[seat].idx
	var idx := start
	for k in n:
		idx = posmod(idx + step, n)
		if not _blocked_for(idx, seat):
			_seats[seat].idx = idx
			return
	# Nichts frei: bleibt, wo er ist.
	_seats[seat].idx = start


## Platz 1 (wer zuerst beigetreten ist) stellt, sobald er bereit ist, Tempo (online auch den Modus) ein.
func _is_host(device: int) -> bool:
	var h := _host_seat()
	return h >= 0 and _seats[h].device == device and _seats[h].locked


## Erster menschlicher Platz (-1 = keiner).
func _host_seat() -> int:
	for i in _seats.size():
		if not _seats[i].get("bot", false):
			return i
	return -1


func _board_valid(idx: int) -> bool:
	return idx >= 0 and idx < _board_info.size() and not _board_info[idx].is_empty()


## Erste gültige Brettgröße (Normal, wenn vorhanden); 0, wenn keine gültig ist (Start ist dann gesperrt).
func _first_valid_board() -> int:
	for i in BOARD_SIZES.size():
		if BOARD_SIZES[i][0] == "standard" and _board_valid(i):
			return i
	for i in BOARD_SIZES.size():
		if _board_valid(i):
			return i
	return 0


## Online (Gastgeber, bereit): Klassisch -> Archipel (-> Aufbau, wenn er zur Wahl steht) -> Klassisch.
## Die Brettgröße aus „Neues Spiel“ bleibt.
func _toggle_mode() -> void:
	var modes: Array = ["", "archipel"] + (["aufbau", "dorf"] if aufbau_choice or aufbau or dorf else [])
	var next := str(modes[(modes.find(mode_id()) + 1) % modes.size()])
	archipel = next == "archipel"
	aufbau = next == "aufbau"
	dorf = next == "dorf"
	net_changed.emit()


## Hat oder sieht ein anderer Platz dieses Volk an (egal ob bereit)?
func _used_by_other(idx: int, seat: int) -> bool:
	for j in _seats.size():
		if j != seat and _seats[j].idx == idx:
			return true
	return false


## Darf Platz seat dieses Volk nicht ansehen? Computer nehmen nur völlig freie Völker; Menschen überspringen
## Völker, die ein anderer bereit gemeldet hat oder die ein Computer hält.
func _blocked_for(idx: int, seat: int) -> bool:
	if seat >= 0 and seat < _seats.size() and _seats[seat].get("bot", false):
		return _used_by_other(idx, seat)
	for j in _seats.size():
		if j != seat and _seats[j].idx == idx and (_seats[j].locked or _seats[j].get("bot", false)):
			return true
	return false


func _locked_by_other(idx: int, seat: int) -> bool:
	for j in _seats.size():
		if j != seat and _seats[j].locked and _seats[j].idx == idx:
			return true
	return false


## Ein einzelner Mensch am Rechner (nicht online), bereit: dann startet auch A.
func _solo_start() -> bool:
	return net_role == "" and human_count() == 1 and _humans_ready()


## Start sofort (Start/+ oder Balken voll). Liefert, ob gestartet wurde.
func _try_start() -> bool:
	# Zu wenige Plätze, aber alle Menschen bereit: mit Computern (Mittel) auffüllen.
	if _seats.size() < min_seats() and human_count() > 0 and _humans_ready():
		var fill := _fill_seats()
		while _seats.size() < fill and add_bot():
			pass
	if _seats.size() < min_seats():
		_show_hint(ControllerType.hint_text(_footer_kind(), "Mindestens %d Spieler nötig – weitere Controller: beliebige Taste, Computergegner: X." % min_seats()))
		Audio.play("trade_no", -10.0)
		return false
	if not all_ready():
		_show_hint("Noch nicht alle sind bereit.")
		Audio.play("trade_no", -10.0)
		return false
	if not _board_valid(_board_idx):
		_show_hint("Keine gültige Brettgröße in balance.json.")
		return false
	_show_hint("")
	_started = true
	countdown = -1.0
	Audio.play("start", -2.0)
	start_requested.emit(get_seats(), get_options())
	return true


func _cancel_countdown() -> void:
	if countdown >= 0.0 or all_ready():
		auto_cancelled = true
	countdown = -1.0


func _on_device_connection(device: int, connected: bool) -> void:
	if connected or device == KEYBOARD:
		_refresh()
		return
	var removed := false
	_focus.erase(device)
	for i in range(_seats.size() - 1, -1, -1):
		if _seats[i].device == device:
			_seats.remove_at(i)
			removed = true
	if removed:
		_cancel_countdown()
		_show_hint("Controller getrennt – Platz wurde frei.")
		Audio.play("leave", -4.0)
		_refresh()


func _show_hint(text: String) -> void:
	if _hint_label == null:
		return
	_hint_label.text = text
	_hint_label.visible = text != ""
	# Der Hinweis steht kurz an Stelle der Tastenzeile (gleiche Höhe): nichts darüber verschiebt sich.
	_footer.get_parent().visible = text == ""
	_hint_time = HINT_SECONDS if text != "" else 0.0


func _process(delta: float) -> void:
	if _hint_time > 0.0:
		_hint_time -= delta
		if _hint_time <= 0.0:
			_show_hint("")
	_pulse = fmod(_pulse + delta, 1.6)
	var a := 0.55 + 0.45 * (0.5 + 0.5 * cos(_pulse / 1.6 * TAU))
	for i in range(_seats.size(), _cards.size()):
		# Nur das „+“ und der Aufruf pulsieren, nie die Knöpfe.
		var pa := 1.0 if _cards[i].focused else a
		_cards[i].plus.modulate.a = pa
		_cards[i].join_text.modulate.a = pa
	for c in _cards:
		if c.focused:
			c.ring_a = 0.65 + 0.35 * a
			c.panel.queue_redraw()
	if _started or _bar == null:
		return
	if all_ready() and not auto_cancelled:
		if countdown < 0.0:
			countdown = COUNTDOWN
		countdown -= delta
		_bar.value = clampf(1.0 - countdown / COUNTDOWN, 0.0, 1.0)
		_bar.modulate.a = 1.0
		if countdown <= 0.0 and net_role != "guest":
			_try_start()
	else:
		countdown = -1.0
		_bar.value = 0.0
		# Der Balken zählt nur den Start herunter; leer sähe er aus wie ein Fortschritt, der hängt.
		# Ausgeblendet bleibt sein Platz (die Zeile darüber springt nicht).
		_bar.modulate.a = 0.0


# --- Darstellung -------------------------------------------------------------

func _people(idx: int) -> Dictionary:
	return _peoples[_people_ids[idx]]


func _people_name(idx: int) -> String:
	return str(_people(idx).get("name", _people_ids[idx]))


func _people_color(idx: int) -> Color:
	return Color.from_string(str(_people(idx).get("color", "#ffffff")), Color.WHITE)


## Breite des längsten Texts in der Schrift von l (für feste Spaltenbreiten).
func _widest(l: Label, texts: Array) -> float:
	var font: Font = l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var w := 0.0
	for t in texts:
		w = maxf(w, font.get_string_size(str(t), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	return w


func _label(text: String, font_size: int, color: Color = UITheme.PARCHMENT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


## Kleiner als 1280×720 (z. B. UI-Größe 125 % = 1024×576) oder Inhalt breiter als das Bild (vier Karten mit
## langen Tastenzeilen): Die Lobby wird mindestens 1280×720 groß gebaut und als Ganzes verkleinert, statt dass
## die vierte Karte, Titel und Fußzeile aus dem Bild ragen.
func _fit_view() -> void:
	if _margin == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var base := DESIGN_SIZE.max(_margin.get_combined_minimum_size())
	var f := minf(1.0, minf(size.x / base.x, size.y / base.y))
	# Nur wenn der Inhalt wirklich ganz passt, ungeskaliert; schon 1 px zu viel ragte sonst aus dem Bild.
	if base.x <= size.x + 0.5 and base.y <= size.y + 0.5:
		_margin.scale = Vector2.ONE
		_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	_margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_margin.position = Vector2.ZERO
	_margin.size = size / f
	_margin.scale = Vector2(f, f)


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 52)
	margin.add_theme_constant_override("margin_right", 52)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)
	_margin = margin

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)

	title_label = UITheme.title_label("Wer spielt mit?", UITheme.FS_DISPLAY)
	root.add_child(title_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UITheme.GAP_L)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)
	for i in MAX_SEATS:
		var card := _build_card(i)
		row.add_child(card.panel)
		_cards.append(card)

	# Unten: Brett und Option links, Start-Balken rechts, darunter Hinweise.
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.BRASS, UITheme.WOOD, 3, UITheme.R_L, Vector2(16, 6)))
	UITheme.studs(info)
	root.add_child(info)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 4)
	info.add_child(info_box)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", UITheme.GAP_XL)
	line.custom_minimum_size.y = 74  # feste Höhe: Startbalken/Hinweise ändern die Kartenhöhe darüber nicht
	info_box.add_child(line)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(left)
	# Eine Helligkeit je Rolle: was eingestellt ist (Brett, Tempo, Ziel) hell, der Hinweis auf den Modus matt.
	var board_row := HBoxContainer.new()
	board_row.add_theme_constant_override("separation", UITheme.GAP_XL)
	left.add_child(board_row)
	_board_label = _label("", UITheme.FS_BODY, UITheme.PARCHMENT)
	# Feste Höhe: Mit Pfeilzeichen (bereit) wäre die Zeile höher, die Zielpfeile darunter wanderten.
	_board_label.custom_minimum_size.y = 38
	board_row.add_child(_board_label)
	_who_label = _label("", UITheme.FS_BODY, UITheme.PARCHMENT_DIM)
	_who_label.custom_minimum_size.y = 38
	_who_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_who_label.clip_text = true
	board_row.add_child(_who_label)
	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 0)
	left.add_child(opt_row)
	# Tempo und dahinter die Taste, die es stellt. Der Pfeil ist ein eigenes Feld, damit die Schrift nicht rückt, wenn
	# er erscheint; das Paar ist fest breit, damit das Ziel daneben stehen bleibt.
	var speed_box := HBoxContainer.new()
	speed_box.add_theme_constant_override("separation", UITheme.GAP_S)
	opt_row.add_child(speed_box)
	_option_label = _label("", UITheme.FS_BODY, UITheme.PARCHMENT)
	speed_box.add_child(_option_label)
	_speed_arrow = _label(UITheme.ARROW_U, UITheme.FS_BODY, UITheme.PARCHMENT_DIM)
	speed_box.add_child(_speed_arrow)
	speed_box.custom_minimum_size.x = _widest(_option_label, Settings.BOT_SPEEDS.map(
		func(e): return tr("Tempo: %s") % Settings.speed_name(e[0]))) + _widest(_speed_arrow, [UITheme.ARROW_U]) + 28.0
	# Ziel: „Ziel: N Punkte“ – feste Breite, damit nichts wandert.
	_goal_label = _label("", UITheme.FS_BODY, UITheme.PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER)
	_goal_label.custom_minimum_size.x = _widest(_goal_label, [tr("Ziel: %d Punkte") % 88]) + 4.0
	opt_row.add_child(_goal_label)

	var start_box := VBoxContainer.new()
	start_box.custom_minimum_size = Vector2(330, 0)
	start_box.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(start_box)
	_bar_label = _label("", UITheme.FS_SUBHEAD, UITheme.PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER)
	_bar_label.add_theme_font_override("font", UITheme.font_bold())
	start_box.add_child(_bar_label)
	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 14)
	# Balkenbett in Mulde, Füllung in Blattgold (Kartentisch).
	var bg := UITheme.frame_box(UITheme.GOLD_SHADE, UITheme.HOLLOW, 2, UITheme.R_XS, Vector2.ZERO)
	var fg := UITheme.frame_box(UITheme.LEAF_GOLD_EDGE, UITheme.LEAF_GOLD, 2, UITheme.R_XS, Vector2.ZERO)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fg)
	start_box.add_child(_bar)

	_hint_label = _label("", UITheme.FS_BODY, UITheme.WARN, HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label.visible = false
	_hint_label.custom_minimum_size.y = 32
	info_box.add_child(_hint_label)

	var foot := CenterContainer.new()
	foot.custom_minimum_size.y = 32
	info_box.add_child(foot)
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 8)
	foot.add_child(_footer)


func _build_card(i: int) -> Dictionary:
	var c := {}
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 200
	panel.resized.connect(func(): panel.pivot_offset = panel.size * 0.5)
	c.panel = panel
	# Platz, den ein geteiltes Gerät gerade einstellt: pulsierender Goldrahmen um die Karte (K-03).
	c.focused = false
	c.ring_a = 1.0
	c.cone = false
	panel.draw.connect(_draw_card_light.bind(c))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	var head := HBoxContainer.new()
	head.custom_minimum_size.y = CHIP_H  # feste Kopfzeile: der Entfernen-Knopf ändert die Höhe nicht
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)
	c.title = _label("Spieler %d" % (i + 1), UITheme.FS_SUBHEAD, UITheme.GOLD)
	c.title.add_theme_font_override("font", UITheme.font_title())
	c.title.uppercase = true
	c.title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Spielername wechselt: feste Breite, zu lange Namen werden gekürzt (nichts verschiebt sich).
	c.title.clip_text = true
	c.title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	c.title.custom_minimum_size.x = 60
	head.add_child(c.title)
	# Rechts: ✕ (Spieler oder Computer entfernen); leer bei freien Plätzen und online. Etwas von der rechten
	# Kante weg: Sonst reicht er in die eingezogene Ecke und über die innere Zierlinie der Karte.
	var x_box := MarginContainer.new()
	x_box.add_theme_constant_override("margin_right", int(X_CORNER_CLEAR))
	head.add_child(x_box)
	c.remove_slot = HBoxContainer.new()
	c.remove_slot.alignment = BoxContainer.ALIGNMENT_END
	x_box.add_child(c.remove_slot)
	c.remove_state = ""

	var dev_row := HBoxContainer.new()
	dev_row.add_theme_constant_override("separation", 8)
	box.add_child(dev_row)
	c.device_icon = Control.new()
	c.device_icon.custom_minimum_size = Vector2(34, 22)
	c.device_icon.draw.connect(_draw_device.bind(c))
	c.device_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dev_row.add_child(c.device_icon)
	c.device = _label("", UITheme.FS_BODY, UITheme.PARCHMENT_DIM)
	c.device.clip_text = true
	c.device.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	c.device.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_row.add_child(c.device)
	c.kind = ""
	box.add_child(HSeparator.new())

	# Leerer Platz: erste freie Karte mit den Knöpfen „+ Spieler“ und „+ Computer“, die anderen leise.
	c.empty = CenterContainer.new()
	c.empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(c.empty)
	c.join_box = VBoxContainer.new()
	c.join_box.add_theme_constant_override("separation", UITheme.GAP_L)
	c.empty.add_child(c.join_box)
	c.plus = _label("+", 56, UITheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	c.plus.add_theme_font_override("font", UITheme.font_title())
	c.join_box.add_child(c.plus)
	c.empty_btns = VBoxContainer.new()
	c.empty_btns.add_theme_constant_override("separation", UITheme.GAP_M)
	c.join_box.add_child(c.empty_btns)
	c.empty_state = ""
	c.join_text = _label(_join_prompt(), UITheme.FS_BODY, UITheme.PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	c.join_box.add_child(c.join_text)

	# Belegter Platz
	c.info = VBoxContainer.new()
	c.info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.info.add_theme_constant_override("separation", 8)
	box.add_child(c.info)

	# Wappen groß in der Mitte, links/rechts die Wahlpfeile.
	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", UITheme.GAP_L)
	c.info.add_child(name_row)
	c.arrow_l = _label(UITheme.ARROW_L, UITheme.FS_HEADING, UITheme.GOLD)
	c.arrow_l.add_theme_font_override("font", UITheme.font_body())
	c.arrow_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_row.add_child(c.arrow_l)
	# Wappen des Volks (assets/ui/wappen_<volk>.png); ohne Bild die große Form als Ersatz.
	# Porträt des Volks im Medaillon (Low-Poly-Porträts; ohne Porträt zeigt das Medaillon das Wappen).
	c.crest = Medallion.make("", UITheme.BRASS, 120.0)
	c.crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Das Wappenschild steht vor dem Namen (Entwurf Lobby), nicht noch einmal am Porträt.
	c.crest.shield = false
	name_row.add_child(c.crest)
	c.symbol = VolkSymbol.new()
	c.symbol.custom_minimum_size = Vector2(84, 84)
	c.symbol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(c.symbol)
	c.arrow_r = _label(UITheme.ARROW_R, UITheme.FS_HEADING, UITheme.GOLD)
	c.arrow_r.add_theme_font_override("font", UITheme.font_body())
	c.arrow_r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_row.add_child(c.arrow_r)

	# Name mit kleiner Form davor (Hilfe ohne Farbsehen).
	var name_line := HBoxContainer.new()
	name_line.alignment = BoxContainer.ALIGNMENT_CENTER
	name_line.add_theme_constant_override("separation", 8)
	c.info.add_child(name_line)
	# Wappenschild des Volks vor dem Namen (Form und Farbe: auch ohne Farbsehen erkennbar).
	c.mini = KtArt.rect(null, Vector2(MINI_SHIELD, roundf(MINI_SHIELD * 1.2)))
	c.mini.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_line.add_child(c.mini)
	c.name = _label("", UITheme.FS_HEADING, UITheme.PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER)
	c.name.add_theme_font_override("font", UITheme.font_title())
	c.name.uppercase = true
	# Feste Breite: die Form davor bleibt stehen, lange Namen werden kleiner geschrieben.
	c.name.custom_minimum_size.x = PEOPLE_NAME_W
	# Alle Völker in derselben Größe (Cinzel-Versalien): die größte, in der auch der längste Name passt.
	var names: Array = []
	for k in _people_ids.size():
		names.append(c.name.atr(_people_name(k)).to_upper())
	var name_fs := UITheme.fs(UITheme.FS_LEAD)
	var title_font := UITheme.font_title()
	while name_fs > UITheme.MIN_FONT and names.any(func(t): return title_font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs).x > PEOPLE_NAME_W):
		name_fs -= 1
	UITheme.fit_text(c.name, name_fs, UITheme.MIN_FONT)
	# Zeile so hoch wie früher (Alegreya fett in Überschriftgröße): „i“, Spielstil und Leiste bleiben an ihrem Platz.
	c.name.custom_minimum_size.y = UITheme.font_bold().get_height(UITheme.fs(UITheme.FS_HEADING))
	c.name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_line.add_child(c.name)
	# i-Symbol: Völker-Infos (Klick oder Y); steht immer da, damit der Name nicht springt.
	c.info_btn = _label("i", UITheme.FS_BODY, UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	c.info_btn.add_theme_font_override("font", UITheme.font_bold())
	c.info_btn.add_theme_stylebox_override("normal", _badge_style("plakette"))
	c.info_btn.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	c.info_btn.custom_minimum_size = Vector2(26, 26)
	c.info_btn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.info_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_line.add_child(c.info_btn)

	c.playstyle = _label("", UITheme.FS_SUBHEAD, UITheme.PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	c.playstyle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Feste Höhe für den Spielstil (längster aller Völker): der Volkswechsel verschiebt nichts.
	c.info.add_child(UITheme.fixed_slot(c.playstyle, 0))
	var styles: Array = []
	for k in _people_ids.size():
		styles.append(str(_people(k).get("playstyle", "")))
		styles.append(str(_archipel_styles.get(_people_ids[k], "")))
	# Breite wie die Karte bei 1280 px (≈ 250 px Text): meist zwei Zeilen statt drei, damit die
	# Fußzeile der Lobby auch bei 1280×720 ganz im Bild bleibt.
	UITheme.reserve_lines(c.playstyle, styles, 236.0, 3)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.info.add_child(fill)

	# Völker-Leiste: alle Völker als kleine Wappenschilde, vergebene matt; das gewählte golden gerahmt, nicht größer.
	c.strip = HBoxContainer.new()
	c.strip.alignment = BoxContainer.ALIGNMENT_CENTER
	c.strip.add_theme_constant_override("separation", 12)
	c.info.add_child(c.strip)
	c.strip_syms = []
	for k in _people_ids.size():
		var s := KtArt.rect(null, Vector2(STRIP_SHIELD, roundf(STRIP_SHIELD * 1.2)))
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.draw.connect(_draw_strip_pick.bind(s))
		c.strip.add_child(s)
		c.strip_syms.append(s)

	# Tastenzeile des Platzes: [Bestätigen] Bereit  [Zurück] Verlassen – umbrechend in fester Höhe (zwei
	# Zeilen), damit sie die Karte weder breiter macht noch Inhalte darüber verschiebt.
	_build_detail(c, panel)
	c.keys = HFlowContainer.new()
	c.keys.alignment = FlowContainer.ALIGNMENT_CENTER
	c.keys.add_theme_constant_override("h_separation", UITheme.GAP_L)
	c.keys.add_theme_constant_override("v_separation", 2)
	box.add_child(UITheme.fixed_slot(c.keys, KEYS_H))
	c.keys_state = ""
	return c


## Kleine Marke im Kopf der Karte („Bereit ✓“: Moos, „i“: Plakette) aus den Kartentisch-Vorlagen.
func _badge_style(preset: String) -> StyleBox:
	var s: StyleBox = UITheme.kt(preset).duplicate()
	s.shadow_size = 0.0
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	return s


## Kurzes Aufspringen einer Tafel (Beitritt, Bereit).
func _pop(seat: int, from: float) -> void:
	if seat < 0 or seat >= _cards.size() or not is_inside_tree():
		return
	# Feste Tafeln: kurzes Aufleuchten statt Größenänderung.
	var p: Control = _cards[seat].panel
	# Nur die Farbe leuchtet auf; die Deckkraft gehört der Dimmung wartender Plätze (_refresh_card) und bleibt.
	var a := p.modulate.a
	p.modulate = Color(1.25, 1.2, 1.1, a) if from >= 1.0 else Color(0.8, 0.8, 0.8, a)
	var t := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_parallel()
	for ch in ["r", "g", "b"]:
		t.tween_property(p, "modulate:" + ch, 1.0, UITheme.T_STD)


## Volkswechsel: Wappen kurz aufspringen lassen.
func _bump(seat: int) -> void:
	if seat < 0 or seat >= _cards.size() or not is_inside_tree():
		return
	# Feste Lage: Wappen leuchtet kurz auf statt zu springen.
	for s: Control in [_cards[seat].symbol, _cards[seat].crest]:
		s.modulate = Color(1.35, 1.3, 1.2)
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(s, "modulate", Color.WHITE, UITheme.T_STD)


func _refresh() -> void:
	if _cards.is_empty():
		return
	_place_name_entries()
	for i in MAX_SEATS:
		_cards[i].panel.visible = i < max_seats()
		_refresh_card(i)
	_board_label.text = _board_text()
	_who_label.text = _who_text()
	_option_label.text = "Tempo: %s" % Settings.speed_name(speed)
	_speed_arrow.modulate.a = 1.0 if _host_ready() else 0.0
	# Ziel nur im klassischen Spiel. Die Pfeile gibt es nur, wenn hier jemand das Ziel stellt (Platz bleibt frei).
	_goal_label.modulate.a = 0.0 if archipel else 1.0
	_goal_label.text = "Ziel: %d Punkte" % win_points
	var ready_n := 0
	for s in _seats:
		if s.locked:
			ready_n += 1
	if all_ready() and auto_cancelled:
		_bar_label.text = "Alle bereit – der Host startet" if net_role == "guest" else "Alle bereit – Start drücken"
		_bar_label.add_theme_color_override("font_color", UITheme.GOLD)
	elif all_ready():
		_bar_label.text = "Los geht's!"
		_bar_label.add_theme_color_override("font_color", UITheme.GOLD)
	elif _seats.size() < min_seats():
		_bar_label.text = "Noch %d Spieler nötig" % (min_seats() - _seats.size())
		if human_count() > 0 and _humans_ready():
			_bar_label.text = "Start füllt mit Computern auf"
		_bar_label.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	else:
		_bar_label.text = "%d von %d bereit" % [ready_n, _seats.size()]
		_bar_label.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_refresh_footer()
	if net_role == "host":
		net_changed.emit()


func _refresh_footer() -> void:
	var kind := _footer_kind()
	var choose := net_role != "guest" and _has_card_choice()
	var key := "%s|%s|%s|%s|%s|%s|%s" % [kind, all_ready(), _seats.is_empty(), choose, _humans_ready() and _seats.size() < min_seats(), _can_copy(), net_role]
	if _footer.get_meta("key", "") == key:
		return
	_footer.set_meta("key", key)
	for ch in _footer.get_children():
		ch.queue_free()
	var pairs: Array = []
	if all_ready():
		pairs = [[&"start", "Sofort starten"], [&"back", "Abbrechen"]]
	elif _seats.is_empty():
		pairs = [[&"back", "Hauptmenü"]]
	elif human_count() > 0 and _humans_ready() and _seats.size() < min_seats():
		pairs = [[&"start", "Mit Computern starten"]]
	if net_role == "guest":
		pairs = [[&"y", "Völker-Infos"], [&"back", "Lobby verlassen"]]
	if _can_copy():
		pairs.push_front([&"lt", "Code kopieren"])
	if choose and not all_ready():
		pairs.append([&"down", "Karte wechseln"])
	for pair in pairs:
		# Kopieren: auf der Tastatur „Strg+C“ (H geht auch), am Controller LT.
		var glyph_cmd: StringName = &"copy" if pair[0] == &"lt" else pair[0]
		for part in [ButtonGlyph.make(kind, glyph_cmd, UITheme.KEY_GLYPH_LARGE), _label(pair[1], UITheme.FS_BODY, UITheme.PARCHMENT_DIM)]:
			part.set_meta("cmd", pair[0])
			_footer.add_child(part)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(14, 0)
		_footer.add_child(gap)


## Erreicht ein Gerät mehrere Karten (mehrere eigene Spieler oder Computer neben sich)? Dann gilt ⯆.
func _has_card_choice() -> bool:
	var seen := {}
	for s in _seats:
		if not s.get("bot", false) and not _is_net(int(s.device)) and not seen.has(s.device):
			seen[s.device] = true
			if _cursor_seats(int(s.device)).size() > 1:
				return true
	return false


func _can_copy() -> bool:
	return copy_banner != null and is_instance_valid(copy_banner) and net_role != "guest" and copy_banner.can_copy()


func refresh_footer() -> void:
	if _footer != null:
		_refresh_footer()


func _footer_kind() -> String:
	for st in _seats:
		if not st.get("bot", false) and not _is_net(int(st.device)):
			return InputRouter.device_kind(st.device)
	var pads := InputRouter.connected_joypads()
	return InputRouter.device_kind(int(pads[0])) if not pads.is_empty() else "keyboard"


## Zeile der Brettgröße, z. B. "Brett: Normal" (Felder und Häfen zeigt „Neues Spiel“, das Ziel steht darunter beim Tempo).
func _board_text() -> String:
	if archipel:
		return ARCHIPEL_NOTE
	var info: Dictionary = _board_info[_board_idx] if _board_idx < _board_info.size() else {}
	var detail := "nicht verfügbar"
	if not info.is_empty():
		detail = "%d Felder · %d Häfen" % [info.fields, info.harbors]
	if dorf:
		return tr(DORF_NOTE)
	if aufbau:
		return "%s  ·  %s  ·  %s" % [tr(AUFBAU_NOTE), tr(BOARD_SIZES[_board_idx][1]), tr(detail)]
	if info.is_empty():
		return "Brett: %s  ·  %s" % [BOARD_SIZES[_board_idx][1], detail]
	return tr("Brett: %s") % tr(BOARD_SIZES[_board_idx][1])


## Platz 1 ist bereit und stellt jetzt Tempo (und online den Modus).
func _host_ready() -> bool:
	return _host_seat() >= 0 and _seats[_host_seat()].locked


## Online: Platz 1 wechselt bereit den Modus (matter Hinweis neben dem Brett).
func _who_text() -> String:
	return "%s %s %s" % [UITheme.ARROW_L, UITheme.ARROW_R, tr("Modus")] if mode_choice and _host_ready() else ""


## Freier Platz: wie man beitritt (Finger: Tippen, sonst eine beliebige Taste).
func _join_prompt() -> String:
	return "Zum Mitspielen\ntippen" if ControllerType.touch else "Beliebige Taste\ndrücken"


func _refresh_card(i: int) -> void:
	var c: Dictionary = _cards[i]
	if i >= _seats.size():
		var first := i == _seats.size()
		c.panel.add_theme_stylebox_override("panel", _card_style("frei"))
		_set_cone(c, false)
		c.title.modulate = Color(1, 1, 1, 0.6)
		c.title.text = "Spieler %d" % (i + 1)
		# Wo Knöpfe oder „+“ stehen, ist „frei“ klar; der Gast hat beides nicht.
		c.device.text = "frei" if net_role == "guest" else ""
		c.kind = ""
		c.device_icon.queue_redraw()
		_set_remove(c, i, "", "")
		c.empty.visible = true
		# Gast: Freie Plätze vergibt der Host (keine Knöpfe, kein „Taste drücken“).
		c.join_box.visible = net_role != "guest"
		var by := _free_focus_device() if first else NO_FOCUS
		_set_focused(c, by != NO_FOCUS)
		c.panel.modulate = Color.WHITE
		c.join_text.text = _join_prompt()
		# Nur die erste freie Karte trägt die Knöpfe: Beide Knöpfe füllen immer sie.
		var kind := InputRouter.device_kind(by) if by != NO_FOCUS else _footer_kind()
		var want := first and net_role != "guest"
		c.plus.visible = not want
		c.empty_btns.visible = want
		# Einmal reicht, unter den Knöpfen. Er bleibt dort immer stehen, sonst rutschten die Knöpfe.
		c.join_text.visible = want
		var key := "%s|%s|%s" % [want, kind, ControllerType.touch]
		if c.empty_state != key:
			c.empty_state = key
			for ch in c.empty_btns.get_children():
				ch.queue_free()
			if want:
				c.empty_btns.add_child(_chip(kind, &"rb", "+ Spieler", _slot(i, &"human"), "neutral", Vector2(CHIP_W, CHIP_H + 8)))
				c.empty_btns.add_child(_chip(kind, &"x", "+ Computer", _slot(i, &"bot"), "neutral", Vector2(CHIP_W, CHIP_H + 8)))
		c.info.visible = false
		close_detail(i)
		c.keys.modulate.a = 0.0
		c.keys_state = ""
		for ch in c.keys.get_children():
			ch.queue_free()
		return
	var seat: Dictionary = _seats[i]
	# Völker-Tafel gehört dem Gerät, das sie geöffnet hat: Platz frei oder anderes Gerät -> zu.
	if c.detail.visible and (seat.get("bot", false) or int(seat.device) != int(c.detail_dev)):
		close_detail(i)
	var idx: int = seat.idx
	var p := _people(idx)
	var col := _people_color(idx)
	var locked: bool = seat.locked
	var taken := not locked and _locked_by_other(idx, i)
	var is_bot: bool = seat.get("bot", false)
	var kind := "bot" if is_bot else _kind(int(seat.device))

	# Kartentisch: Völkerkarte mit eingezogenen Ecken und Stufe; wer gerade wählt, hat die helle Karte (kartewahl)
	# und steht im Lichtkegel. Die Volksfarbe steht nur im Wappenschild.
	c.title.modulate = Color.WHITE
	c.title.text = seat_name(i)
	# Computer: Die Stufe steht nur auf ihrem Knopf unten. Das „i“ öffnet bei Computern nichts und fehlt dort (sein
	# Platz bleibt, damit der Volksname nicht rückt).
	c.info_btn.modulate.a = 0.0 if is_bot else 1.0
	c.device.text = "" if is_bot else ("Online" if kind == "online" else ControllerType.display_name(kind))
	# Wer mehrere Karten erreicht, hat einen Rahmen auf der Karte, die er gerade einstellt; die anderen offenen
	# Plätze desselben Geräts warten gedimmt.
	var dev := int(seat.device)
	var shown := not is_bot and kind != "online" and _marks_focus(dev)
	var current := _bot_cursor(i) if is_bot else (shown and editing_seat(dev) == i)
	_set_focused(c, current)
	var choosing := not is_bot and not locked and (current or not shown)
	c.panel.add_theme_stylebox_override("panel", _card_style("kartewahl" if choosing else "karte"))
	_set_cone(c, choosing)
	c.panel.modulate = Color(1, 1, 1, 0.62) if shown and not current and not locked else Color.WHITE
	c.device.add_theme_color_override("font_color", UITheme.GOLD if current else UITheme.PARCHMENT_DIM)
	c.kind = kind
	c.device_icon.queue_redraw()
	c.empty.visible = false
	c.info.visible = true

	c.symbol.shape = str(p.get("symbol", "circle"))
	c.symbol.color = col
	c.mini.texture = KtArt.shield(str(_people_ids[idx]), MINI_SHIELD, col, c.symbol.shape)
	var pid := str(_people_ids[idx])
	var has_face: bool = Medallion.avatar(pid) != null or Crest.texture(pid) != null
	c.crest.people_id = pid
	c.crest.color = col
	c.crest.visible = has_face
	c.symbol.visible = not has_face
	UITheme.set_fit_text(c.name, _people_name(idx))
	c.name.add_theme_color_override("font_color", UITheme.PARCHMENT)
	# Pfeile nur ausblenden (unsichtbar, Platz bleibt): Wappen und Karte stehen fest.
	var can_pick := is_bot or not locked
	c.arrow_l.modulate.a = 1.0 if can_pick else 0.0
	c.arrow_r.modulate.a = 1.0 if can_pick else 0.0
	c.playstyle.text = _playstyle(idx)
	for k in c.strip_syms.size():
		var s: TextureRect = c.strip_syms[k]
		var pk: Dictionary = _people(k)
		s.texture = KtArt.shield(str(_people_ids[k]), STRIP_SHIELD, _people_color(k), str(pk.get("symbol", "circle")))
		var other := _locked_by_other(k, i)
		s.modulate = Color(UITheme.OFF_TINT, 0.6) if other else (Color.WHITE if k == idx else Color(1, 1, 1, 0.8))
		s.set_meta("picked", k == idx)
		s.queue_redraw()

	# Wer die Karte bedient: der Rahmen-Inhaber, sonst das Gerät des Platzes (Computer: das erste Gerät am Tisch).
	var pad := _footer_kind()
	if is_bot:
		for d in _focus.keys():
			if _focus_index(int(d)) == i:
				pad = InputRouter.device_kind(int(d))
	# ✕ rechts oben: Mensch oder Computer entfernen (nicht der Online-Mitspieler, nicht beim Gast). B entfernt nur
	# Computer und offene Plätze; bei einem bereiten Menschen löst es zuerst „Bereit“ (kein Tastenbild).
	var show_x := net_role != "guest" and kind != "online"
	var x_pad := pad if is_bot else (kind if not locked else "")
	_set_remove(c, i, x_pad if show_x else "", "x" if show_x else "")

	var state := "%s|%s|%s|%s|%s|%s|%s" % [kind, "locked" if locked else ("taken" if taken else "open"), i, pad,
		str(seat.get("level", "")), net_role, ControllerType.touch]
	c.keys.modulate.a = 1.0
	if c.keys_state != state:
		c.keys_state = state
		for ch in c.keys.get_children():
			ch.queue_free()
		var half := Vector2((CHIP_W - 4.0) * 0.5, CHIP_H)
		var full := Vector2(CHIP_W, CHIP_H)
		if is_bot:
			c.keys.add_child(_chip(pad, &"", UITheme.ARROW_L, _slot(i, &"lvl-"), "neutral", Vector2(CHIP_H, CHIP_H)))
			c.keys.add_child(_chip(pad, &"up", Bot.level_name(str(seat.get("level", Bot.DEFAULT_LEVEL))), _slot(i, &"lvl+"), "neutral", Vector2(CHIP_W - 2.0 * CHIP_H - 8.0, CHIP_H)))
			c.keys.add_child(_chip(pad, &"", UITheme.ARROW_R, _slot(i, &"lvl+"), "neutral", Vector2(CHIP_H, CHIP_H)))
		elif kind == "online":
			c.keys.add_child(_label("Bereit" if locked else "Wählt noch …", UITheme.FS_BODY, UITheme.GOLD if locked else UITheme.PARCHMENT_DIM))
		elif locked:
			c.keys.add_child(_chip(kind, &"accept", "Bereit ✓", _slot(i, &"ready"), "ja", full))
		elif taken:
			c.keys.add_child(_label("Schon vergeben – %s %s wählen" % [UITheme.ARROW_L, UITheme.ARROW_R], UITheme.FS_BODY, UITheme.WARN))
		else:
			c.keys.add_child(_chip(kind, &"accept", "Bereit", _slot(i, &"ready"), "haupt", full))
			if net_role != "guest":
				c.keys.add_child(_chip(kind, &"up", "Name", _slot(i, &"name"), "neutral", half))
			c.keys.add_child(_chip(kind, &"y", "Infos", _slot(i, &"info"), "neutral", half if net_role != "guest" else full))


## ✕-Knopf in der Kopfzeile der Karte i (kind = Tastenbild-Art, "" = keiner; act "x" = entfernen).
func _set_remove(c: Dictionary, i: int, kind: String, act: String) -> void:
	var key := "%s|%s|%s|%s" % [kind, act, i, ControllerType.touch]
	if act == "":
		key = ""
	if c.remove_state == key:
		return
	c.remove_state = key
	for ch in c.remove_slot.get_children():
		ch.queue_free()
	if act != "":
		var glyph := kind != "" and not ControllerType.touch
		c.remove_slot.add_child(_chip(kind, &"back" if glyph else &"", "✕", _slot(i, &"x"), "nein", Vector2(CHIP_H if ControllerType.touch else X_CHIP_W, CHIP_H)))


## Steht der Rahmen eines Geräts auf dem Computer dieser Karte?
func _bot_cursor(seat: int) -> bool:
	for d in _focus.keys():
		if _focus_index(int(d)) == seat:
			return true
	return false


## Knopf mit Tastenbild und Wort: feste Größe (der Text ändert sie nie), Klick und Fingertipp über handle_pointer
## (Meta „cmd“ = Befehl „slot:…“). kind "" oder mit Finger: ohne Tastenbild.
func _chip(kind: String, glyph_cmd: StringName, text: String, slot_cmd: String, role := "neutral", size := Vector2(0, CHIP_H)) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = size
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.add_theme_stylebox_override("panel", UITheme.button_box("normal", UITheme.R_M, role))
	p.set_meta("cmd", slot_cmd)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	if glyph_cmd != &"" and kind != "" and not ControllerType.touch:
		var g := ButtonGlyph.make(kind, glyph_cmd, UITheme.KEY_GLYPH_SMALL)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(g)
	var l := _label(text, UITheme.FS_BODY, UITheme.button_text("normal", role), HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	return p


## Alle Knöpfe unter node (Meta „cmd“), die Maus oder Finger an pos trifft; "" = keiner.
func _chip_at(node: Node, pos: Vector2) -> String:
	for ch in node.get_children():
		if ch.is_queued_for_deletion():
			continue
		if ch is Control and ch.has_meta("cmd") and Pointer.over_target(ch, pos):
			return str(ch.get_meta("cmd"))
		var inner := _chip_at(ch, pos)
		if inner != "":
			return inner
	return ""


## Wappenschilde in der Lobby: vor dem Namen und in der Leiste der Völker (Breite in Pixeln bei 720 Zeilen).
const MINI_SHIELD := 22.0
## Platz für den Volksnamen auf der Karte. Mit Schild, „i“ und Abständen füllt er die Karte fast ganz; der längste Name
## („Seefahrerbund“) bestimmt die Schriftgröße aller (nie unter UITheme.MIN_FONT).
const PEOPLE_NAME_W := 186.0
## Knöpfe auf den Karten: mindestens 44 Punkte hoch (Finger), feste Größe (Text verändert sie nie).
const CHIP_H := 44.0
## Zusätzlicher Abstand des ✕ zur rechten Kartenkante: Ecke (14,7) + innere Zierlinie (5,3) + Luft, gemessen ab
## dem Inhaltsrand der Karte (16 rechts, 12 oben).
const X_CORNER_CLEAR := 14.0
## Breite des ✕ mit Tastenbild (Controller, Tastatur); mit Finger ein Quadrat CHIP_H. Schmal genug, dass der Name
## daneben auch in schmalen Karten ganz steht („COMPUTER“ bei 1280 × 720).
const X_CHIP_W := 80.0
## Tastenbereich einer belegten Karte: zwei Knopfzeilen.
const KEYS_H := 92.0
## Breite der Knöpfe auf den Karten.
const CHIP_W := 226.0
const STRIP_SHIELD := 22.0
## Lichtkegel auf das Porträt des Wählenden: oben so breit, unten so breit, Deckkraft oben.
const CONE_W := Vector2(44, 200)
const CONE_ALPHA := 0.26


## Rahmen der Völkerkarte: "karte", "kartewahl" (wählt gerade) oder "frei" (leerer Platz, leise).
func _card_style(kind: String) -> StyleBox:
	var key := "lobby|" + kind
	if _card_styles.has(key):
		return _card_styles[key]
	var s: StyleBox = UITheme.kt("karte" if kind == "frei" else kind).duplicate()
	if kind == "frei":
		s.bg_color = Color(UITheme.NIGHT, 0.72)
		s.border_color = Color(UITheme.BRASS_DARK, 0.8)
		s.inner_gap = 0.0
		s.shadow_size = 0.0
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	_card_styles[key] = s
	return s


func _set_cone(c: Dictionary, on: bool) -> void:
	if c.cone != on:
		c.cone = on
		c.panel.queue_redraw()


## Über der Kartenfläche, unter dem Inhalt: Lichtkegel vom oberen Rand auf das Porträt (mit hellem Fleck darunter)
## und der Rahmen, der bei geteiltem Gerät den Platz zeigt, der gerade einstellt (pulsiert über ring_a).
func _draw_card_light(c: Dictionary) -> void:
	var panel: Control = c.panel
	if c.cone and c.crest.visible and c.info.visible:
		var m := Rect2(c.crest.global_position - panel.global_position, c.crest.size)
		var cx := m.get_center().x
		var lit := Color(UITheme.PARCHMENT, CONE_ALPHA)
		var off := Color(UITheme.PARCHMENT, 0.0)
		var bottom := m.end.y + 8.0
		panel.draw_polygon(PackedVector2Array([Vector2(cx - CONE_W.x * 0.5, 2.0), Vector2(cx + CONE_W.x * 0.5, 2.0),
			Vector2(cx + CONE_W.y * 0.5, bottom), Vector2(cx - CONE_W.y * 0.5, bottom)]), PackedColorArray([lit, lit, off, off]))
		# Lichtfleck unter dem Porträt: flache Ellipse, nach außen weich.
		for k in 4:
			var rx := CONE_W.y * 0.5 * (1.0 - k * 0.12)
			var pts := PackedVector2Array()
			for a in 24:
				pts.append(Vector2(cx, bottom) + Vector2(cos(a * TAU / 24.0) * rx, sin(a * TAU / 24.0) * 9.0 * (1.0 - k * 0.12)))
			panel.draw_colored_polygon(pts, Color(UITheme.PARCHMENT, 0.07))
	if c.focused:
		if _ring_box == null:
			_ring_box = UITheme.kt("kartewahl").duplicate()
			_ring_box.draw_center = false
			_ring_box.shadow_size = 0.0
			_ring_box.inner_gap = 0.0
		_ring_box.border_color = Color(UITheme.GOLD_LIGHT, c.ring_a)
		_ring_box.border_width = 2.0
		panel.draw_style_box(_ring_box, Rect2(Vector2(-6, -6), panel.size + Vector2(12, 12)))


## Gewähltes Volk in der Leiste: feiner Goldrahmen um das Schild (gleiche Größe wie die anderen).
func _draw_strip_pick(s: TextureRect) -> void:
	if s.get_meta("picked", false):
		s.draw_style_box(_pick_box(), Rect2(Vector2(-4, -4), s.size + Vector2(8, 8)))


func _pick_box() -> StyleBox:
	if not _card_styles.has("pick"):
		var b: StyleBox = UITheme.kt("plakette").duplicate()
		b.bg_color = Color(UITheme.HOLLOW, 0.0)
		b.draw_center = false
		b.shadow_size = 0.0
		_card_styles["pick"] = b
	return _card_styles["pick"]


var _card_styles := {}
var _ring_box = null


## Tastenbild und Wort als untrennbares Paar: beim Umbruch wandern beide gemeinsam in die nächste Zeile.
func _key_pair(kind: String, cmd: StringName, text: String, color: Color, glyph := UITheme.KEY_GLYPH_LARGE, font := UITheme.FS_BODY) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ButtonGlyph.make(kind, cmd, glyph))
	h.add_child(_label(text, font, color))
	return h


## Kleines neutrales Gerätebild je Art: Tastatur, Joy-Con quer, Paar oder Gamepad.
func _draw_device(c: Dictionary) -> void:
	var ci: Control = c.device_icon
	var kind: String = c.kind
	if kind == "":
		return
	var s := ci.size
	var ink := UITheme.INK
	var body := UITheme.PARCHMENT_DIM
	match kind:
		"bot":
			# Kleiner Holzkopf mit zwei Augen: Computerplatz.
			var r := Rect2(4, 3, s.x - 8, s.y - 6)
			ci.draw_rect(r, body)
			ci.draw_rect(r, ink, false, 2.0)
			ci.draw_circle(Vector2(r.position.x + r.size.x * 0.3, r.get_center().y), 2.5, ink)
			ci.draw_circle(Vector2(r.position.x + r.size.x * 0.7, r.get_center().y), 2.5, ink)
		"online":
			# Kleine Weltkugel: Mitspieler an einem anderen Rechner.
			var mid := s * 0.5
			var rad := minf(s.x, s.y) * 0.5 - 2.0
			ci.draw_circle(mid, rad, body)
			ci.draw_arc(mid, rad, 0.0, TAU, 24, ink, 2.0, true)
			ci.draw_line(mid - Vector2(rad, 0), mid + Vector2(rad, 0), ink, 1.5, true)
			ci.draw_arc(mid, rad * 0.5, -PI * 0.5, PI * 0.5, 12, ink, 1.5, true)
			ci.draw_arc(mid, rad * 0.5, PI * 0.5, PI * 1.5, 12, ink, 1.5, true)
		"keyboard":
			var r := Rect2(1, 4, s.x - 2, s.y - 8)
			ci.draw_rect(r, body)
			ci.draw_rect(r, ink, false, 2.0)
			for row in 2:
				for k in 4:
					ci.draw_rect(Rect2(4 + k * 7, 7 + row * 5, 5, 3), ink)
		"joycon_l", "joycon_r":
			var r := Rect2(2, 5, s.x - 4, s.y - 10)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("#3fa7d6") if kind == "joycon_l" else Color("#e0533e")
			sb.border_color = ink
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(UITheme.R_XS)
			ci.draw_style_box(sb, r)
			ci.draw_circle(Vector2(r.position.x + 8, r.get_center().y), 3.0, ink)
			ci.draw_circle(Vector2(r.end.x - 8, r.get_center().y), 2.0, ink)
		"joycon_pair":
			for k in 2:
				var r := Rect2(2 + k * (s.x * 0.5 - 1), 1, s.x * 0.5 - 3, s.y - 2)
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color("#3fa7d6") if k == 0 else Color("#e0533e")
				sb.border_color = ink
				sb.set_border_width_all(2)
				sb.set_corner_radius_all(UITheme.R_XS)
				ci.draw_style_box(sb, r)
		_:
			var pts := PackedVector2Array([Vector2(4, 6), Vector2(s.x - 4, 6), Vector2(s.x - 1, s.y - 3), Vector2(s.x * 0.65, s.y - 6), Vector2(s.x * 0.35, s.y - 6), Vector2(1, s.y - 3)])
			ci.draw_colored_polygon(pts, body)
			pts.append(pts[0])
			ci.draw_polyline(pts, ink, 2.0, true)
			ci.draw_circle(Vector2(9, 11), 2.2, ink)
			ci.draw_circle(Vector2(s.x - 9, 11), 2.2, ink)


# --- Völker-Infos ----------------------------------------------------------------

## Tafel über der Karte (Mattis 18.12.): wird beim Bauen angelegt und nur ein-/ausgeblendet. Die Hülle hat
## keine Mindestgröße und schneidet ab: die Karte ändert ihre Größe nie.
func _build_detail(c: Dictionary, panel: PanelContainer) -> void:
	var holder := Control.new()
	holder.name = "VolkInfo"
	holder.clip_contents = true
	holder.visible = false
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(holder)
	c.detail = holder
	c.detail_idx = 0
	c.detail_dev = BOT_DEVICE
	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.BRASS_DARK, UITheme.WOOD_DARK, 2, UITheme.R_S, Vector2.ZERO))
	holder.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 6
	v.offset_right = -6
	v.offset_top = 4
	v.offset_bottom = -4
	v.add_theme_constant_override("separation", 2)
	holder.add_child(v)
	# Die Volkskarte (dieselbe wie im Spiel), so breit wie der Platz; ist sie zu hoch, wird sie verkleinert.
	var slot := Control.new()
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot.clip_contents = true
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(slot)
	c.d_card = VolkCard.new()
	slot.add_child(c.d_card)
	slot.resized.connect(_fit_detail_card.bind(c))
	# Unten: ⯇ Tasten ⯈ (Pfeile auch für die Maus).
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	v.add_child(foot)
	c.d_arrow_l = _label(UITheme.ARROW_L, UITheme.FS_LEAD, UITheme.GOLD)
	c.d_arrow_l.add_theme_font_override("font", UITheme.font_body())
	c.d_arrow_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(c.d_arrow_l)
	c.d_keys = HFlowContainer.new()
	c.d_keys.alignment = FlowContainer.ALIGNMENT_CENTER
	c.d_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.d_keys.add_theme_constant_override("h_separation", UITheme.GAP_L)
	foot.add_child(c.d_keys)
	c.d_arrow_r = _label(UITheme.ARROW_R, UITheme.FS_LEAD, UITheme.GOLD)
	c.d_arrow_r.add_theme_font_override("font", UITheme.font_body())
	c.d_arrow_r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(c.d_arrow_r)


## Karte an den Platz anpassen: volle Breite, bei Bedarf kleiner, damit sie ganz zu sehen ist.
func _fit_detail_card(c: Dictionary) -> void:
	var card: Control = c.d_card
	var slot: Control = card.get_parent()
	if slot.size.x <= 0.0:
		return
	card.card_width = slot.size.x
	var f := minf(1.0, slot.size.y / maxf(1.0, card.size.y))
	card.scale = Vector2(f, f)
	card.position = Vector2((slot.size.x - card.size.x * f) * 0.5, 0.0).round()


## Ist die Völker-Tafel von Platz seat offen?
func detail_open(seat: int) -> bool:
	return seat >= 0 and seat < _cards.size() and _cards[seat].detail.visible


## Völker-Tafel für Platz seat öffnen; zeigt zuerst das Volk des Platzes.
func open_detail(seat: int) -> void:
	if seat < 0 or seat >= _seats.size() or seat >= _cards.size() or _seats[seat].get("bot", false):
		return
	var c: Dictionary = _cards[seat]
	c.detail_idx = int(_seats[seat].idx)
	c.detail_dev = int(_seats[seat].device)
	c.detail.visible = true
	_fill_detail(seat)
	Audio.play("ui_confirm", -8.0)


func close_detail(seat: int) -> void:
	if seat >= 0 and seat < _cards.size():
		_cards[seat].detail.visible = false
		_cards[seat].detail_dev = BOT_DEVICE


## Tafel offen: ⯇ ⯈ blättert durch alle Völker, A wählt das gezeigte (wenn frei und noch nicht bereit),
## Zurück/Y/I schließt.
func _detail_input(seat: int, cmd: StringName) -> void:
	var c: Dictionary = _cards[seat]
	match cmd:
		&"left", &"right":
			c.detail_idx = posmod(int(c.detail_idx) + (1 if cmd == &"right" else -1), _people_ids.size())
			_fill_detail(seat)
			Audio.play("ui_move", -6.0)
		&"accept":
			var want := int(c.detail_idx)
			if not _seats[seat].locked and want != int(_seats[seat].idx):
				if _blocked_for(want, seat):
					_show_hint("%s ist schon vergeben." % _people_name(want))
					Audio.play("trade_no", -10.0)
					return
				_seats[seat].idx = want
				_bump(seat)
			close_detail(seat)
			Audio.play("ui_confirm", -6.0)
		&"back", &"y", &"info", &"volk":
			close_detail(seat)
			Audio.play("ui_back", -6.0)


## Inhalt der Völker-Tafel aus balance.json.
func _fill_detail(seat: int) -> void:
	var c: Dictionary = _cards[seat]
	var idx := int(c.detail_idx)
	var pid := str(_people_ids[idx])
	# Werte für die gewählte Brettgröße und die Spielerzahl (Anpassungen "tuning" in balance.json).
	var board := {"preset": str(BOARD_SIZES[_board_idx][0]) if _board_idx < BOARD_SIZES.size() else "standard"}
	var p := Game.people_for({"peoples": _peoples, "board": board}, pid, _seats.size(), _people(idx))
	# Dieselbe Karte wie im Spiel; im Archipel mit den Werten des Archipels.
	if archipel:
		var arc := VolkCard.archipel_cfg()
		c.d_card.content = VolkCard.archipel(p, arc.get("peoples", {}).get(pid, {}), arc.get("rules", {}), arc.get("monuments", {}).get(pid, {}), pid)
	else:
		c.d_card.content = VolkCard.classic(p, VolkCard.balance(), pid)
	_fit_detail_card(c)
	var kind := InputRouter.device_kind(int(c.detail_dev))
	for ch in c.d_keys.get_children():
		ch.queue_free()
	c.d_keys.add_child(_key_pair(kind, &"left", "Blättern", UITheme.PARCHMENT_DIM, UITheme.KEY_GLYPH_SMALL, UITheme.FS_SMALL))
	if not _seats[seat].locked:
		c.d_keys.add_child(_key_pair(kind, &"accept", "Wählen", UITheme.PARCHMENT, UITheme.KEY_GLYPH_SMALL, UITheme.FS_SMALL))
	c.d_keys.add_child(_key_pair(kind, &"back", "Schließen", UITheme.PARCHMENT_DIM, UITheme.KEY_GLYPH_SMALL, UITheme.FS_SMALL))
