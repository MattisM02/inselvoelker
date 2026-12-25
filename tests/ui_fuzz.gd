extends Node
## Bedienungstest: startet die echte Hauptszene und drückt zufällige Tasten über InputRouter,
## so wie Spieler an der Tastatur (im Debug-Build darf die Tastatur alle Plätze belegen).
## Ablauf: Hauptmenü, Optionen, Tutorial (komplett), Lobby, Partie mit Pausemenü- und Halten-Test; ab Zug 2
## einmal Pause -> Hauptmenü (speichert) -> Fortsetzen -> Geräte zuordnen -> gleicher Zustand -> weiterspielen.
## Aufruf: godot --path . res://tests/ui_fuzz.tscn -- --steps=3000 --seed=1 --shots=<ordner> --players=4
##   [--game-seed=<n>] (Standard: gleich --seed, damit ein Lauf reproduzierbar ist)
##   [--lose-at=<schritt>] Controller-Verlust in der Partie simulieren (Pause, dann Übernahme mit A)
##   [--board-size=<0|1|2>] Brettgröße in der Lobby wählen: Normal, Groß, Sehr groß (Standard 0)
##   [--pad=<xbox|playstation|joycon_r|steamdeck|pro>] alles mit einem Controller (Gerät 0) statt Tastatur und
##     Maus: ein Mensch, die übrigen Plätze füllt er mit X als Computer (Steam Deck / nur Gamepad)
##   [--mouse=<0..1>] Anteil der Schritte, in denen zusätzlich die Maus über die Oberfläche fährt (Standard 0)
## Ohne --headless entstehen Screenshots im angegebenen Ordner.

const Game = preload("res://scripts/core/game.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
## Frames, die nach dem Sieg bis zur wieder bedienbaren Auswahl vergehen dürfen.
const RETURN_TIMEOUT := 300
## Erwarteter Brettradius je Lobby-Auswahl (Normal, Groß, Sehr groß).
const BOARD_RADII: Array[int] = [2, 3, 4]

var _main: Node
var _rng := RandomNumberGenerator.new()
## Eigener Zufall für Mausbewegungen, damit die Tastenfolge je Seed gleich bleibt.
var _mouse_rng := RandomNumberGenerator.new()
## Anteil der Schritte mit Mausbewegung (--mouse=0.25); 0 = aus, damit Standardläufe reproduzierbar bleiben.
var _mouse := 0.0
var _steps := 3000
var _shots := ""
var _players := 4
## Gerät für alle Eingaben: Tastatur oder (--pad) Controller 0.
var _dev := -1
var _pad := ""
var _board_size := 0
var _board_checked := false
var _step := 0
var _shot_no := 0
var _lobby_script: Array = []
var _max_turn := 0
var _seen_phases := {}
var _seen_views := {}
var _pending_shot := ""
var _wait := 0
var _rich := false
var _returned := false
var _return_deadline := 0
## Test "Karten nur beim Halten": 0 = offen, 1–3 = läuft (über mehrere Frames), -1 = bestanden.
var _hold_test := 0
var _script_frames := 0
var _script_end := 0
var _quit_msg := ""
## Controller-Verlust: ab diesem Schritt (in der Partie) trennt sich das Gerät; 0 = aus.
var _lose_at := 0
## Leistung: längster Abstand zwischen zwei Schritten (ms), ab Schritt 30. Die zwei Schritte nach dem
## Start einer Partie (Brett aufbauen, erstes Bild) zählen getrennt als Ladezeit.
var _slowest_ms := 0
## --slow-log=N: jeden Schritt über N ms mit Ansicht, letzter Eingabe und Dauer der Eingabe ausgeben.
var _slow_log := 0
var _last_action := ""
var _last_view := ""
var _last_input_us := 0
var _input_started_us := 0
var _slowest_load_ms := 0
var _last_ms := 0
var _last_game: Object = null
var _load_steps := 0
## 0 = offen, >0 = Frame der Trennung, -1 = wieder übernommen.
var _lost_frame := 0
var _lost_ms := 0
var _tutorial_steps := {}
var _tutorial_paused := false
## Pausemenü-Test in der Partie: 0 = offen, >0 = Schritt, -1 = bestanden.
var _pause_test := 0
## Laden-Test: 0 = offen, 1 = läuft, -1 = bestanden.
var _load_test := 0
var _save_dir := ""
var _expected_hash := ""
## Sammelt Engine-Meldungen; ein SCRIPT ERROR irgendwo im Lauf macht den Fuzz rot.
var _script_log = preload("res://tests/error_log.gd").new()


func _ready() -> void:
	preload("res://tests/error_log.gd").add(_script_log)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# Zufallstasten sollen keinen Host im Netz öffnen; das Online-Spiel prüfen online_test und online_game_test.
	load("res://scripts/ui/main_menu.gd").online_enabled = false
	var input_seed := 1
	var game_seed := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--steps="):
			_steps = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			input_seed = int(a.get_slice("=", 1))
		elif a.begins_with("--game-seed="):
			game_seed = int(a.get_slice("=", 1))
		elif a.begins_with("--shots="):
			_shots = a.get_slice("=", 1)
		elif a.begins_with("--lose-at="):
			_lose_at = int(a.get_slice("=", 1))
		elif a.begins_with("--slow-log="):
			_slow_log = int(a.get_slice("=", 1))
		elif a == "--rich":
			_rich = true
		elif a.begins_with("--players="):
			_players = int(a.get_slice("=", 1))
		elif a.begins_with("--board-size="):
			_board_size = int(a.get_slice("=", 1))
		elif a.begins_with("--pad="):
			_pad = a.get_slice("=", 1)
		elif a.begins_with("--mouse="):
			_mouse = clampf(float(a.get_slice("=", 1)), 0.0, 1.0)
	if _pad != "":
		_dev = 0
		InputRouter._kinds[0] = _pad
		_mouse = 0.0
		_players = 1
	_rng.seed = input_seed
	_mouse_rng.seed = input_seed + 1
	if game_seed < 0:
		game_seed = absi(input_seed)
	print("UI_FUZZ Seeds: Eingaben %d, Spiel %d" % [input_seed, game_seed])
	if _shots != "" and DisplayServer.get_name() != "headless":
		var err := DirAccess.make_dir_recursive_absolute(_shots)
		if err != OK:
			_finish("FEHLER: Screenshot-Ordner %s nicht anlegbar (%s)" % [_shots, error_string(err)])
			return
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = game_seed
	_main.settings_path = ""  # echte Optionen des Nutzers weder lesen noch überschreiben
	# Spielstände in eigenem Ordner (leer zu Beginn), damit das Hauptmenü wie gewohnt beginnt.
	# Eigener Ordner je Lauf (Seed + Prozess), damit parallele Läufe sich nicht stören; am Ende entfernt.
	_save_dir = "user://fuzz_saves_%d_%d" % [input_seed, OS.get_process_id()]
	SaveSlots.dir = _save_dir
	for sl in range(1, SaveSlots.SLOTS + 1):
		SaveSlots.delete(sl)
	_main.saves_dir = _save_dir
	add_child(_main)
	# Hauptmenü (Neues Spiel, Anleitung, Optionen | Spiel beenden; Neues Spiel → Modus-Karte → Tafel) -> Optionen durchblättern -> Tutorial komplett
	# -> Neues Spiel -> Lobby (Gerät ist schon beigetreten): B verlässt den Platz, B zurück ins Menü -> Neues Spiel.
	_lobby_script.append_array([
		"wait:menu", "shot:menu",
		&"up", &"accept", "check:options_open", "shot:options",
		&"right", &"left", &"down", &"down", &"accept", &"accept", &"down", &"right", &"left", &"back",
		"check:options_closed",
		&"up", &"accept", "wait:tutorial", "tutorial",
		"wait:menu", &"accept", &"accept", &"accept", "wait:lobby", &"back", &"back", "wait:menu", &"accept", &"accept",
	])
	# Brettgröße wählt die Tafel „Neues Spiel“ (Mattis 22.12.2026): sie steht auf „Weiter“, zwei Zeilen höher
	# (über den Siegpunkten) liegt „Brett“.
	if _board_size > 0:
		_lobby_script.append_array([&"up", &"up"])
		for k in _board_size:
			_lobby_script.append(&"right")
		_lobby_script.append_array([&"down", &"down"])
	_lobby_script.append_array([
		&"accept", "wait:lobby",
		# Die Tastenfolge unten tritt selbst bei: den gleich belegten Platz wieder freigeben.
		&"back",
	])
	# Lobby: beitreten, Volk wählen (nach rechts weiter, falls vergeben), bestätigen; dann Start.
	for i in _players:
		_lobby_script.append(&"accept")
		for k in i:
			_lobby_script.append(&"right")
		_lobby_script.append(&"accept")
	if _pad != "":
		# Controller: drei Computer mit X holen, Stufe mit ⯅ ändern, mit A fertig.
		for k in 3:
			_lobby_script.append_array([&"x", &"up", &"accept"])
	# Lobby: einmal ⯇ ⯈ (darf nichts verstellen; die Brettgröße kommt aus „Neues Spiel“).
	_lobby_script.append_array([&"right", &"left"])
	_lobby_script.append(&"start")


## Führt den nächsten Eintrag des Ablaufs aus. Einträge: StringName = Taste drücken,
## "wait:<bildschirm>" = warten, bis main.screen() passt, "shot:<name>" = Screenshot,
## "check:<name>" = Prüfung, "tutorial" = Tutorial mit A bis zum Ende durchspielen.
## Liefert eine Fehlermeldung oder "".
func _script_step() -> String:
	var item = _lobby_script[0]
	_last_view = "Ablauf %d übrig" % _lobby_script.size()
	if item is StringName:
		_lobby_script.pop_front()
		_press(item)
		return ""
	var s := str(item)
	if s.begins_with("wait:"):
		_script_frames += 1
		if _main.screen() == s.trim_prefix("wait:"):
			_lobby_script.pop_front()
			_script_frames = 0
		elif _script_frames > RETURN_TIMEOUT:
			return "Bildschirm %s nicht erreicht (ist %s)." % [s.trim_prefix("wait:"), _main.screen()]
		return ""
	if s.begins_with("shot:"):
		_lobby_script.pop_front()
		_pending_shot = s.trim_prefix("shot:")
		if _shots != "":
			_wait = 3
		return ""
	if s.begins_with("check:"):
		# Unter Last steht das Menü evtl. erst ein paar Bilder später: warten statt abstürzen.
		var layer = _main.get("_menu_layer")
		if layer == null or layer.get_child_count() == 0:
			_script_frames += 1
			if _script_frames > RETURN_TIMEOUT:
				return "Menü für %s nicht da." % s
			return ""
		_script_frames = 0
		_lobby_script.pop_front()
		var menu = layer.get_child(0)
		match s.trim_prefix("check:"):
			"options_open":
				if menu.page != "options":
					return "Optionen öffnen sich nicht (Seite %s)." % menu.page
			"options_closed":
				if menu.page != "main" or not menu.settings.has("music"):
					return "Optionen schließen nicht zurück ins Hauptmenü (Seite %s)." % menu.page
		return ""
	if s == "remember_save":
		_lobby_script.pop_front()
		var slot := SaveSlots.latest()
		var info: Dictionary = SaveSlots.read(slot)
		if info.status != "ok":
			return "Nach Pause -> Hauptmenü kein lesbarer Spielstand (Platz %d: %s)." % [slot, info.status]
		var cfg: Dictionary = Game.load_config("res://data/balance.json", str(info.data.options.get("board", "")))
		_expected_hash = SaveGame.state_hash(SaveGame.from_dict(info.data.state, cfg).game)
		return ""
	if s == "check_loaded":
		_lobby_script.pop_front()
		var lg = _main.get("_game")
		if lg == null:
			return "Fortsetzen startet keine Partie."
		if SaveGame.state_hash(lg.game) != _expected_hash:
			return "Geladener Zustand weicht vom Spielstand ab."
		_load_test = -1
		_board_checked = true
		print("UI_FUZZ Speichern/Fortsetzen bestanden (Zug %d)." % lg.game.turn_number)
		return ""
	if s == "tutorial":
		return _tutorial_step()
	return "Unbekannter Ablaufschritt %s" % s


## Spielt das Tutorial mit A durch, Screenshot je Schritt; prüft am Ende, dass alle Schritte kamen.
func _tutorial_step() -> String:
	_script_frames += 1
	if _script_frames > 400:
		return "Tutorial endet nicht (Schritt %s)." % str(_tutorial_steps.keys())
	var tut = _main.get("_tutorial")
	if tut == null:
		for need in load("res://scripts/game/tutorial.gd").STEPS:
			if not _tutorial_steps.has(need):
				return "Tutorial-Schritt %s fehlte (gesehen: %s)." % [need, ", ".join(_tutorial_steps.keys())]
		print("UI_FUZZ Tutorial durchgespielt: %s" % ", ".join(_tutorial_steps.keys()))
		_lobby_script.pop_front()
		_script_frames = 0
		return ""
	if not _tutorial_steps.has(tut.step):
		_tutorial_steps[tut.step] = true
		_pending_shot = "tutorial_" + tut.step
		if _shots != "":
			_wait = 3
			return ""
	if tut.step == "trade" and not _tutorial_paused:
		# Pause im Tutorial: öffnen, Regeln ansehen, weiter.
		_tutorial_paused = true
		_press(&"start")
		if not tut.is_paused():
			return "Pause im Tutorial öffnet nicht."
		_press(&"start")
		if tut.is_paused():
			return "Pause im Tutorial schließt nicht."
		return ""
	var sounds_before := _ui_sounds(&"accept")
	# Wirft A die Würfel, gibt es den Würfelklang statt des Bestätigungstons (_press prüft das).
	var throws: bool = Audio.quiet_accept.is_valid() and Audio.quiet_accept.call()
	_press(&"accept")
	if not throws and _ui_sounds(&"accept") != sounds_before + 1:
		return "Kein Menüton im Tutorial."
	return ""


## Wie oft der Menüton zu cmd bisher gespielt wurde (Autoload Audio).
func _ui_sounds(cmd: StringName) -> int:
	return int(Audio.played.get(Audio.UI_SOUNDS.get(cmd, ""), 0))


func _press(cmd: StringName) -> void:
	_last_action = str(cmd)
	# Kein Piepen beim Würfeln: wirft A die Würfel, darf kein Bestätigungston kommen.
	var throws: bool = cmd == &"accept" and Audio.quiet_accept.is_valid() and Audio.quiet_accept.call()
	var confirms := _ui_sounds(&"accept")
	InputRouter.pressed.emit(_dev, cmd)
	InputRouter.released.emit(_dev, cmd)
	if throws:
		_dice_presses += 1
		if _ui_sounds(&"accept") != confirms:
			_dice_beeps += 1


func _process(_delta: float) -> void:
	_step_body()
	_last_input_us = Time.get_ticks_usec() - _input_started_us


func _step_body() -> void:
	# Würfelflug (Spiel oder Tutorial): im Zeitraffer abwarten, zählt nicht als Schritt – sonst fräße jeder
	# Wurf (1,25 s) rund 200 Schritte und die Partie käme nicht weit. Eingaben ruhen währenddessen.
	var flying := _dice_flying()
	Engine.time_scale = 4.0 if flying else 1.0
	if not flying:
		_step += 1
	var now := Time.get_ticks_msec()
	var cur = _main.get("_game") if _main else null
	if cur != _last_game:
		_last_game = cur
		if cur != null:
			_load_steps = 3
	if _last_ms > 0 and _step > 30:
		if _load_steps > 0:
			_slowest_load_ms = maxi(_slowest_load_ms, now - _last_ms)
		else:
			_slowest_ms = maxi(_slowest_ms, now - _last_ms)
		if _slow_log > 0 and now - _last_ms >= _slow_log:
			# Render-CPU des Viewports (ms): klein = die Zeit steckt in Skripten, nicht im Zeichnen.
			var vp := get_viewport().get_viewport_rid()
			print("UI_FUZZ langsam: %d ms (Schritt %d%s, Ansicht %s, Eingabe %s davor %.1f ms, Render-CPU %.1f ms)" % [now - _last_ms, _step,
				", Laden" if _load_steps > 0 else "", _last_view, _last_action, _last_input_us / 1000.0,
				RenderingServer.viewport_get_measured_render_time_cpu(vp)])
	_input_started_us = Time.get_ticks_usec()
	_last_action = ""
	_load_steps = maxi(_load_steps - 1, 0)
	_last_ms = now
	if flying:
		return
	if not _lobby_script.is_empty():
		if _wait > 0:
			_wait -= 1
			if _wait == 0:
				_shot(_pending_shot)
			return
		var err := _script_step()
		if err != "":
			_finish("FEHLER: " + err)
		elif _lobby_script.is_empty():
			_shot("lobby_done")
			_script_end = _step
		return
	var gs = _main.get("_game")
	if _returned and _step > _return_deadline:
		_finish("FEHLER: nach dem Sieg nicht innerhalb von %d Frames zurück in der Auswahl." % RETURN_TIMEOUT)
		return
	if gs == null and _returned:
		if _lobby_ready():
			_finish(_ok_or_hold_error("OK: Partie bis zum Sieg gespielt und zurück in der Auswahl."))
		return
	if gs == null and _quit_msg != "":
		print("UI_FUZZ Pause -> Hauptmenü bestanden.")
		_finish(_quit_msg)
		return
	if gs == null:
		if _step > _script_end + 200 and _load_test != 1:
			_finish("FEHLER: Partie startete nicht.")
		return
	var game = gs.game
	if not _board_checked:
		_board_checked = true
		var want: int = BOARD_RADII[clampi(_board_size, 0, BOARD_RADII.size() - 1)]
		if game.board.radius != want:
			_finish("FEHLER: Brettgröße aus der Lobby nicht übernommen (Radius %d statt %d)." % [game.board.radius, want])
			return
		print("UI_FUZZ Brett aus der Lobby: Radius %d, %d Häfen" % [game.board.radius, game.board.harbors.size()])
		var vis_err := _board_visible_error(gs)
		if vis_err != "":
			_finish("FEHLER: " + vis_err)
			return
	_seen_phases[game.phase] = true
	_max_turn = maxi(_max_turn, game.turn_number)
	var view_key := "%s_%s" % [gs.mode, Game.Phase.keys()[game.phase]]
	_last_view = view_key
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_shot(_pending_shot)
		return
	if not _seen_views.has(view_key):
		_seen_views[view_key] = _step
		_pending_shot = view_key
		if _shots != "":
			_wait = 3
			return
	if game.phase == Game.Phase.GAME_OVER:
		if not _returned:
			_returned = true
			_return_deadline = _step + RETURN_TIMEOUT
			print("UI_FUZZ Sieger %s nach %d Zügen, zurück zur Auswahl ..." % [game.players[game.winner].display_name(), game.turn_number])
		# Siegtafel: bis „Lobby“ nach rechts, dann A (Revanche wäre die Vorauswahl).
		var vb = gs._victory
		_press(&"right" if is_instance_valid(vb) and vb.focused_id() == "rematch" else &"accept")
		return
	if _rich and game.phase == Game.Phase.MAIN and game.current().card_count() < 12:
		for r in 5:
			if game.bank[r] > 0:
				game.bank[r] -= 1
				game.current().res[r] += 1
	# Vor der Schlussprüfung: eine laufende Übernahme erst abschließen und verbuchen.
	if _lose_step(gs):
		return
	if _step >= _steps:
		# Zum Schluss: Pause -> „Zurück zum Hauptmenü“ (vorletzter Eintrag, unter ihm „Spiel beenden“) -> Ja muss
		# im Hauptmenü landen.
		if gs.mode != "lost" and gs.mode != "gameover" and not gs.is_paused():
			_quit_msg = _ok_or_hold_error("OK: %d Schritte ohne Absturz, Zug %d erreicht, Phasen gesehen: %s" % [_step, _max_turn, _phase_names()])
			_lobby_script.append_array([&"start", &"up", &"up", &"accept", "shot:pause_quit", &"down", &"accept", "wait:menu"])
			return
	if _load_test == 0 and _pause_test == -1 and game.turn_number >= 2 and gs.mode == "widget" and game.phase == Game.Phase.MAIN:
		# Speichern und Fortsetzen: Pause -> Hauptmenü (speichert) -> Fortsetzen -> jedes Volk der Tastatur zuordnen.
		_load_test = 1
		_lobby_script.append_array([&"start", &"up", &"up", &"accept", &"down", &"accept", "wait:menu",
			"remember_save", "shot:menu_saved", &"accept"])  # „Fortsetzen“ steht ganz oben und ist vorgewählt
		# Ein Mensch allein sitzt sofort wieder in der Partie; mehrere ordnen sich erst zu.
		if _players > 1:
			_lobby_script.append_array(["wait:lobby", "shot:assign", &"accept", &"accept"])
		for k in _players - 1:
			_lobby_script.append_array([&"up", &"accept"])
		_lobby_script.append_array(["wait:game", "check_loaded"])
		return
	if _pause_step(gs):
		return
	if _hold_step(gs):
		return
	_mouse_hover(gs)
	_press(_choose(gs))


## Maus über die Oberfläche bewegen (nur Hover, eigener Zufall, mit --mouse): markiert Einträge und
## Bauplätze unter dem Zeiger. Die Tastenfolge bleibt gleich, die Auswahl nicht. Prüft, dass das auf
## keinem Bildschirm abstürzt.
func _mouse_hover(gs) -> void:
	if _mouse <= 0.0 or _mouse_rng.randf() >= _mouse:
		return
	var ev := InputEventMouseMotion.new()
	var size: Vector2 = gs.get_viewport().get_visible_rect().size
	ev.position = Vector2(_mouse_rng.randf() * size.x, _mouse_rng.randf() * size.y)
	InputRouter._input(ev)


## Brett vollständig sichtbar: alle Feldecken (echte Kamera) liegen im Bereich, den die Oberfläche frei
## lässt (Spielerleiste, linke Spalte, Aktionsmenü, Handkarten), und das Brett füllt ihn gut aus.
func _board_visible_error(gs) -> String:
	var size: Vector2 = gs.get_viewport().get_visible_rect().size
	var m: Array = gs.view.fit_margins
	var free := Rect2(m[0], m[1], size.x - m[0] - m[2], size.y - m[1] - m[3])
	var pts: PackedVector3Array = gs.view.board_points()
	# Gesamtansicht (ganz herausgezoomt); große Inseln starten näher dran und folgen der Auswahl.
	var ov: Dictionary = gs.view.overview()
	var b: Rect2 = gs.view.projected_bounds(pts, ov.position, ov.target, gs.view.camera().fov, size)
	if gs.view.zoom() >= 1.0:
		# Bei voller Ansicht muss die echte Kamera genau dort stehen.
		var cam: Camera3D = gs.view.camera()
		var real := Rect2(cam.unproject_position(pts[0]), Vector2.ZERO)
		for p in pts:
			real = real.expand(cam.unproject_position(p))
		if real.position.distance_to(b.position) > 2.0 or real.end.distance_to(b.end) > 2.0:
			return "Kamera steht nicht in der Gesamtansicht: %s statt %s." % [real, b]
	# Samt Hafenschildern (feste Größe im Bild) und nichts unter dem Protokoll (fit_blocks).
	var fov: float = gs.view.camera().fov
	var shape: Dictionary = gs.view.fit_shape()
	var sign_px: Vector2 = gs.view.sign_pixels(fov, size, float(shape.get("sign_k", 1.0)))
	var bs: Rect2 = gs.view.projected_bounds(shape.points, ov.position, ov.target, fov, size, shape.signs, sign_px)
	print("UI_FUZZ Brettausschnitt: Brett %s (mit Schildern %s) im freien Bereich %s (Bild %s)" % [b, bs, free, size])
	if not free.grow(1.0).encloses(b) or not free.grow(1.0).encloses(bs):
		return "Brett ragt aus dem freien Bereich: Brett %s, frei %s." % [bs, free]
	var blocks: Array = gs.view.block_rects(gs.view.fit_blocks, size)
	if gs.view.shape_hits(shape, ov, fov, size, blocks):
		return "Brett liegt unter dem Protokoll: Brett %s, Sperrflächen %s." % [bs, blocks]
	# Groß genug: mindestens 85 % der Größe, die es ohne Protokoll hätte (die füllt den Bereich).
	var inner := free.grow(-gs.view.fit_pad() * size.y)
	var open: Dictionary = gs.view.fit_view_free(shape, gs.view.CAMERA_DIR, fov, size, inner, [])
	var ratio: float = (open.position as Vector3).distance_to(open.target) / (ov.position as Vector3).distance_to(ov.target)
	if ratio < 0.85:
		return "Brett nutzt den freien Bereich nicht aus: Brett %s, frei %s (%.2f)." % [bs, free, ratio]
	return ""


## Neue Auswahl ist da und nimmt Eingaben an.
func _lobby_ready() -> bool:
	var layer = _main.get("_lobby_layer")
	if layer == null or not is_instance_valid(layer) or not layer.is_inside_tree() or layer.get_child_count() == 0:
		return false
	var lobby = layer.get_child(0)
	if not lobby.is_visible_in_tree() or lobby.get("_people_ids").is_empty():
		return false
	if not InputRouter.pressed.is_connected(lobby.handle_pressed):
		return false
	# Probeeingabe über InputRouter: A tritt bei, B verlässt den Platz wieder.
	var before: int = lobby.get("_seats").size()
	InputRouter.pressed.emit(_dev, &"accept")
	var joined: bool = lobby.get("_seats").size() == before + 1
	InputRouter.pressed.emit(_dev, &"back")
	return joined and lobby.get("_seats").size() == before


func _ok_or_hold_error(msg: String) -> String:
	if _hold_test != -1:
		return "FEHLER: Test \"Karten nur beim Halten\" lief nicht vollständig (Stand %d)." % _hold_test
	if _pause_test != -1:
		return "FEHLER: Pausemenü-Test lief nicht vollständig (Stand %d)." % _pause_test
	if _lose_at > 0 and _lost_frame > 0:
		return "FEHLER: Controller-Verlust nicht abgeschlossen."
	return msg


## Controller-Verlust: Gerät trennen, Pause-Anzeige prüfen, mit A übernehmen (Tastatur: Platz für Platz).
func _lose_step(gs) -> bool:
	if _lose_at <= 0 or _lost_frame == -1 or _step < _lose_at:
		return false
	if _lost_frame == 0:
		# Nicht mitten in Pausemenü- oder Halten-Test und nicht mehr in der Schlussphase trennen.
		if gs.mode == "gameover" or gs.is_paused() or _pause_test > 0 or _hold_test > 0 or _step >= _steps:
			return false
		InputRouter.device_connection.emit(_dev, false)
		if gs.mode != "lost":
			_finish("FEHLER: Controller-Verlust zeigt keine Pause (Modus %s)." % gs.mode)
			return true
		if not gs.hud._overlay.visible or not gs.hud._overlay_title.text.contains(gs._name(gs._lost_seats[0])):
			_finish("FEHLER: Controller-Verlust nennt den Spieler nicht: %s" % gs.hud._overlay_title.text)
			return true
		_lost_frame = _step
		_lost_ms = Time.get_ticks_msec()
		_shot("controller_lost")
		return true
	if gs.mode != "lost":
		if gs.hud._overlay.visible and gs.hud._overlay_extra.has_node("lost_keys"):
			_finish("FEHLER: Hinweis „Platz übernehmen“ bleibt nach der Übernahme stehen.")
			return true
		_lost_frame = -1
		print("UI_FUZZ Controller-Verlust bestanden (Schritt %d)." % _step)
		return false
	# Je getrenntem Platz wartet die Übernahme die Schutzzeit ab (LostSeats.GUARD_MS).
	if _step - _lost_frame > 20 and Time.get_ticks_msec() - _lost_ms > 1000 + 800 * 4:
		_finish("FEHLER: Nach Controller-Verlust nicht wieder übernommen (%d Plätze offen)." % gs._lost_seats.size())
		return true
	_press(&"accept")
	return true


## Pausemenü in der Partie: +, Regeln, zurück, „Neu starten“ -> Nein, „Hauptmenü“ -> Nein, „Spiel beenden“
## -> Nein, + schließt. Je Frame ein Schritt. Einträge mit "restart" entfallen, wo es kein „Neu starten“ gibt.
const PAUSE_SEQ: Array = [
	[&"start", "main", "pause"],
	[&"down", "main", ""],
	[&"accept", "rules", "pause_rules"],
	[&"back", "main", ""],
	[&"down", "main", ""],
	[&"accept", "closed", "verlauf"],
	[&"back", "closed", ""],
	[&"start", "main", ""],
	[&"down", "main", ""],
	[&"down", "main", ""],
	[&"down", "main", ""],
	[&"accept", "options", "pause_options"],
	[&"back", "main", ""],
	[&"down", "main", ""],
	[&"accept", "main", "pause_saved"],
	[&"down", "main", ""],
	[&"accept", "resign", "pause_resign"],
	[&"back", "main", ""],
	[&"down", "main", "", "restart"],
	[&"accept", "restart", "pause_restart", "restart"],
	[&"accept", "main", "", "restart"],
	[&"down", "main", ""],
	[&"accept", "confirm", "pause_confirm"],
	[&"accept", "main", ""],
	[&"down", "main", ""],
	[&"accept", "exit", "pause_exit"],
	[&"accept", "main", ""],
	[&"start", "closed", ""],
]


func _pause_step(gs) -> bool:
	if _pause_test == -1:
		return false
	if _pause_test == 0 and (gs.mode != "widget" or gs.game.phase != Game.Phase.MAIN):
		return false
	var entry: Array = PAUSE_SEQ[_pause_test]
	if entry.size() > 3 and entry[3] == "restart" and gs.is_paused() and not gs.pause_menu.can_restart:
		_pause_test += 1
		return true
	var sounds_before := _ui_sounds(entry[0])
	_press(entry[0])
	if _ui_sounds(entry[0]) != sounds_before + 1:
		_finish("FEHLER: Kein Menüton im Pausemenü nach %s." % entry[0])
		return true
	var page: String = "closed" if not gs.is_paused() else gs.pause_menu.page
	var want: String = entry[1]
	# Nur ein Platz an diesem Gerät (z. B. ein Controller gegen Computer): „Wer gibt auf?“ entfällt,
	# es folgt gleich die Sicherheitsfrage.
	if want == "resign" and gs.pause_menu.resign_seats.size() == 1:
		want = "resign_confirm"
	if page != want:
		_finish("FEHLER: Pausemenü nach %s auf Seite %s statt %s." % [entry[0], page, want])
		return true
	if entry[2] != "":
		_pending_shot = entry[2]
		if _shots != "":
			_wait = 3
	_pause_test += 1
	if _pause_test >= PAUSE_SEQ.size():
		_pause_test = -1
		print("UI_FUZZ Pausemenü-Test bestanden (Schritt %d)." % _step)
	return true


## Hält Y über mehrere Frames: Karten nur während des Haltens sichtbar. Liefert true, solange der Test läuft.
func _hold_step(gs) -> bool:
	if _hold_test == -1:
		return false
	var p: int = gs.revealed_for
	var hand_visible: bool = gs.hud.private_cards_shown()
	match _hold_test:
		0:
			if gs.mode != "widget" or p < 0 or gs.mode_player != p or gs.game.phase != Game.Phase.MAIN:
				return false
			gs.options["hold_to_show"] = true
			gs._refresh()
			if gs.hud.private_cards_shown():
				_finish("FEHLER: Halten-Test: Karten sichtbar, obwohl Y nicht gehalten wird.")
				return true
			InputRouter.pressed.emit(int(gs.seats[p].device), &"y")
			_hold_test = 1
		1, 2:
			if not hand_visible:
				_finish("FEHLER: Halten-Test: Karten nicht sichtbar, obwohl Y gehalten wird (Frame %d)." % _hold_test)
				return true
			if _hold_test == 2:
				InputRouter.released.emit(int(gs.seats[p].device), &"y")
			_hold_test += 1
		3:
			if hand_visible:
				_finish("FEHLER: Halten-Test: Karten nach dem Loslassen noch sichtbar.")
				return true
			gs.options["hold_to_show"] = false
			gs._refresh()
			_hold_test = -1
			print("UI_FUZZ Halten-Test bestanden (Schritt %d)." % _step)
	return true


func _dice_flying() -> bool:
	if _main == null:
		return false
	var gs = _main.get("_game")
	if gs != null and is_instance_valid(gs) and gs.get("mode") == "throwing":
		return true
	var tut = _main.get("_tutorial")
	return tut != null and is_instance_valid(tut) and bool(tut.get("_throwing"))


func _choose(gs) -> StringName:
	var r := _rng.randf()
	if gs.mode == "cover":
		return &"accept"
	if gs.mode == "widget" and gs._widget and gs._widget.get("mode") == "counts":
		# Abwerfen und Handel: Mengen erhöhen, dann bestätigen.
		if r < 0.35:
			return &"up"
		if r < 0.6:
			return &"right"
		if r < 0.9:
			return &"accept"
		return &"back"
	if r < 0.45:
		return &"accept"
	if r < 0.7:
		return &"down"
	if r < 0.8:
		return &"up"
	if r < 0.88:
		return [&"left", &"right"][_rng.randi_range(0, 1)]
	if r < 0.96:
		return &"back"
	return &"y"


func _phase_names() -> String:
	var names: Array[String] = []
	for k in _seen_phases:
		names.append(Game.Phase.keys()[k])
	return ", ".join(names)


func _shot(label: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	_shot_no += 1
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%02d_%s.png" % [_shots, _shot_no, label]
	var err := img.save_png(path)
	if err != OK:
		_finish("FEHLER: Screenshot %s nicht gespeichert (%s)" % [path, error_string(err)])


## A-Drücke, die Würfel warfen, und wie oft dabei trotzdem der Bestätigungston kam (muss 0 sein).
var _dice_presses := 0
var _dice_beeps := 0


func _finish(msg: String) -> void:
	# Ton: Während einer gespielten Partie müssen Spiel- und Menütöne ausgelöst worden sein.
	var played: Dictionary = Audio.played
	if msg.begins_with("OK") and _max_turn >= 2:
		for s in ["dice_shake", "dice", "dice_roll", "dice_settle", "build_settlement", "build_road", "ui_confirm"]:
			if int(played.get(s, 0)) == 0:
				msg = "FEHLER: Ton %s nie ausgelöst (gespielt: %s)" % [s, str(played)]
				break
	if msg.begins_with("OK") and _dice_beeps > 0:
		msg = "FEHLER: Bestätigungston beim Würfeln (%d von %d Würfen per A)" % [_dice_beeps, _dice_presses]
	# Headless (Dummy-Treiber) darf der echte Abspielweg nichts starten: solche Wiedergaben enden
	# nie und hinterlassen beim Beenden „ObjectDB instances were leaked“. Hier hängt Audio im Baum.
	if msg.begins_with("OK") and Audio.is_headless():
		for c in Audio.get_children():
			if c is AudioStreamPlayer and c.is_inside_tree() and c.playing:
				msg = "FEHLER: Headless läuft ein Abspieler (%s), Audio.play muss should_play beachten." % c.name
				break
	if msg.begins_with("OK"):
		var errs := _script_log.take().filter(func(l: String) -> bool: return l.begins_with("SCRIPT ERROR"))
		if not errs.is_empty():
			msg = "FEHLER: %d SCRIPT ERROR im Log, zuerst: %s" % [errs.size(), errs[0]]
	print("UI_FUZZ Töne: ", played, " · Würfe per A: %d, davon mit Bestätigungston: %d" % [_dice_presses, _dice_beeps])
	print("UI_FUZZ Leistung: Speicher max %.1f MB, längster Schritt %d ms (Partiestart/Laden %d ms)" % [OS.get_static_memory_peak_usage() / 1048576.0, _slowest_ms, _slowest_load_ms])
	print("UI_FUZZ ", msg)
	_remove_save_dir()
	set_process(false)
	preload("res://tests/error_log.gd").release_all()
	Audio.quit_game(0 if msg.begins_with("OK") else 1)


## Löscht die Spielstände dieses Laufs samt Ordner.
func _remove_save_dir() -> void:
	if _save_dir == "":
		return
	for sl in range(1, SaveSlots.SLOTS + 1):
		SaveSlots.delete(sl)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_dir))
