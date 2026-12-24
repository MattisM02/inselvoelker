extends Node
## Einstieg: Hauptmenü -> Beitritts- und Volksauswahl -> Partie -> zurück zur Auswahl.
## Menü und Lobby teilen sich einen Hintergrund (menu_backdrop.gd), der beim Wechsel stehen bleibt.
## Aus dem Hauptmenü auch Tutorial und Optionen; aus der Partie über das Pausemenü zurück ins Hauptmenü.
## Jeder Bildschirm wird neu erzeugt, damit nie zwei gleichzeitig auf Controller reagieren.

const MainMenu = preload("res://scripts/ui/main_menu.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const SteamLayer = preload("res://scripts/platform/steam.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")
const BSave = preload("res://scripts/aufbau/b_save.gd")
const Settings = preload("res://scripts/core/settings.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const MenuBackdrop = preload("res://scripts/ui/menu_backdrop.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const TestSetup = preload("res://scripts/ui/test_setup.gd")
## Schnelles Spiel: so viele Computer (Mittel) neben dem einen Menschen.
const QUICK_OPPONENTS := 3
const PlayerNames = preload("res://scripts/core/player_names.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const SeatAssign = preload("res://scripts/ui/seat_assign.gd")
const UserFiles = preload("res://scripts/platform/user_files.gd")
const QaAutoplay = preload("res://scripts/platform/qa_autoplay.gd")
const PlayerStats = preload("res://scripts/core/player_stats.gd")
const AchievementToast = preload("res://scripts/ui/achievement_toast.gd")
## Lobby, Partie, Archipel, Anleitung und Online übersetzt LateLoad erst nach dem ersten Bild des Menüs.
const LateLoad = preload("res://scripts/core/late_load.gd")
const WebMusik = preload("res://scripts/platform/web_musik.gd")
const Game = preload("res://scripts/core/game.gd")
const WebEnv = preload("res://scripts/platform/web_env.gd")

## Überblendung beim Bildschirmwechsel (Sekunden), unter 250 ms.
const FADE_TIME := UiTheme.T_STD

var _menu_layer: CanvasLayer
var _lobby_layer: CanvasLayer
## Hintergrund für Menü und Lobby (Insel, Holzrahmen); bleibt zwischen beiden bestehen.
var _backdrop_layer: CanvasLayer
var _fade_layer: CanvasLayer
var _fade: ColorRect
## Meldung „Erfolg freigeschaltet“ über allen Bildschirmen.
var toast: CanvasLayer
var _fade_tween: Tween
var _game
var _tutorial
## Fester Spiel-Seed für Tests; -1 = zufällig (normales Spiel).
var game_seed := -1
## Speicherort der Optionen; leer = nicht laden/speichern (Tests).
var settings_path := Settings.PATH
var settings: Dictionary = Settings.defaults()
## Ordner der Spielstände; "auto" = user://saves, außer ohne Optionsdatei (Tests): dann aus.
var saves_dir := "auto"
## Kameraflug in die Partie: 1 an, 0 aus, -1 = nur im echten Spiel (Tests ohne Optionsdatei: aus).
var fly_in := -1
## Letzter Plan aus „Neues Spiel“ {controllers, players, device}: gilt auch für die Lobby nach einer Partie.
var _plan: Dictionary = {}
## Laufende Online-Sitzung (Host oder Gast); null = lokales Spiel.
var _online = null  # online_session.gd (über LateLoad)


func _notification(what: int) -> void:
	# Rausgetabbt oder minimiert: weiter im festen Takt statt von Windows auf wenige Bilder gebremst,
	# damit Netz, Bots und Animationen laufen und Gäste online weiterspielen können.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Settings.set_background(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Settings.set_background(false)


func _ready() -> void:
	_ready_ms = Time.get_ticks_msec()
	var qa := QaAutoplay.wanted()
	if qa:
		QaAutoplay.isolate(self)
	elif settings_path == Settings.PATH:
		UserFiles.take_over()
	if settings_path != "":
		settings = Settings.load_settings(settings_path)
	else:
		settings.window_mode = "window"  # Tests und Werkzeuge ohne Optionsdatei bleiben im Fenster
	if saves_dir == "auto":
		saves_dir = SaveSlots.DEFAULT_DIR if settings_path != "" else ""
	if fly_in < 0:
		fly_in = 1 if settings_path != "" else 0
	SaveSlots.dir = saves_dir
	# Testmodus Archipel: eigener Unterordner, die vier Speicherplätze des heutigen Spiels bleiben unberührt.
	ASave.dir = "" if saves_dir == "" else saves_dir.path_join("archipel")
	BSave.dir = "" if saves_dir == "" else saves_dir.path_join("aufbau")
	load("res://scripts/dorf/d_save.gd").dir = "" if saves_dir == "" else saves_dir.path_join("dorf")
	# Erfolge: nur im echten Spiel lokal merken; Steam nur, wenn GodotSteam eingebaut ist.
	if settings_path != "":
		SteamLayer.path = SteamLayer.LOCAL_PATH
		SteamLayer.reset()
		SteamLayer.init()
		PlayerStats.path = PlayerStats.LOCAL_PATH
		PlayerStats.reset()
	# Zuletzt benutzte Namen nur im echten Spiel merken (Tests ohne Einstellungsdatei: nichts schreiben).
	PlayerNames.path = PlayerNames.DEFAULT_PATH if settings_path != "" else ""
	if qa:
		QaAutoplay.redirect_files()
	Settings.live_path = settings_path if settings_path != "" and not qa else ""
	Settings.apply_audio(settings)
	Settings.apply_display(settings)
	Settings.apply_speed(settings)
	InputRouter.set_key_bindings(settings.keys)
	# Sprache: Tests ohne Optionsdatei laufen immer auf Deutsch.
	I18n.apply(settings.language if settings_path != "" else "de")
	# Figurenmodelle ab sofort im Hintergrund laden (eins nach dem anderen), damit Menü und Spielstart nicht warten.
	BoardView.preload_models()
	LateLoad.begin()
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = UiTheme.WOOD_DARK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 0.0
	_fade_layer.add_child(_fade)
	toast = AchievementToast.new()
	# Schon ab dem Sieg stumm, nicht erst ab der Siegtafel: Das Band läge sonst über dem Porträt des Siegers.
	toast.muted = func(): return is_instance_valid(_game) and (_game.victory_open() or _game.ending())
	toast.held = func(): return is_instance_valid(_game) and _game.has_method("toast_held") and _game.toast_held()
	toast.reduced = func(): return bool(settings.get("reduce_motion", false))
	add_child(toast)
	SteamLayer.on_unlock = toast.push
	if WebEnv.is_web():
		_add_web_env()
	_show_menu()
	_late_load.call_deferred()
	if "--ladezeit" in OS.get_cmdline_user_args():
		_print_start_time.call_deferred()
	if qa:
		add_child(QaAutoplay.new())


## Browser: Vollbild mit den Optionen abgleichen (Esc beendet es dort am Spiel vorbei), Hinweis bei privatem
## Fenster ins Menü, Tafel „Gerät drehen“, Pause im verdeckten Tab (web_env.gd).
func _add_web_env() -> void:
	var web := WebEnv.new()
	web.name = "WebEnv"  # i18n: aus
	web.mode_wanted = func(): return Settings.shown_mode() != "window"
	web.mode_seen = func(full: bool): InputRouter.window_mode_changed.emit(Settings.web_mode_seen(full))
	web.storage_note_changed.connect(func():
		if is_instance_valid(_menu_layer) and _menu_layer.get_child_count() > 0 and _menu_layer.get_child(0).has_method("refresh_storage_note"):
			_menu_layer.get_child(0).refresh_storage_note())
	add_child(web)
	get_tree().root.size_changed.connect(func(): Settings.apply_3d_scale(get_tree().root))


## Nach dem ersten Bild des Menüs: Lobby, Partie und Archipel im Hintergrund übersetzen.
func _late_load() -> void:
	if DisplayServer.get_name() == "headless":
		return  # ohne Fenster übersetzt LateLoad bei Bedarf (siehe late_load.gd)
	await RenderingServer.frame_post_draw
	LateLoad.start()
	# Im Browser: Musik erst jetzt nachladen (nicht im ersten Download, siehe web_musik.gd).
	if WebMusik.wanted():
		add_child(WebMusik.new())


## Messung (`-- --ladezeit`): Zeit seit Programmstart, bis das Hauptmenü sein erstes Bild gezeigt hat.
var _ready_ms := 0


func _print_start_time() -> void:
	await RenderingServer.frame_post_draw
	print("LADEZEIT Hauptmenü nach %d ms (Engine und Skripte bis main._ready %d ms)" % [Time.get_ticks_msec(), _ready_ms])  # i18n: aus
	# Bildzeiten im Menü, bis der Hintergrund fertig ist (mindestens 3 s): längstes Bild und Bilder über 33 ms.
	var t := Time.get_ticks_msec()
	var last := Time.get_ticks_usec()
	var worst := 0.0
	var slow := 0
	var done := -1
	while done < 0 or Time.get_ticks_msec() - t < 3000:
		await RenderingServer.frame_post_draw
		if done < 0 and LateLoad.idle():
			done = Time.get_ticks_msec() - t
		var dt := (Time.get_ticks_usec() - last) / 1000.0
		last = Time.get_ticks_usec()
		worst = maxf(worst, dt)
		slow += 1 if dt > 33.4 else 0
	print("LADEZEIT Hintergrund (Lobby, Partie, Archipel) fertig nach %d ms; Menü %d ms: längstes Bild %d ms, %d Bilder über 33 ms" % [done, Time.get_ticks_msec() - t, worst, slow])  # i18n: aus


func _exit_tree() -> void:
	# Beim Beenden Fensterlage, -größe und Bildschirm merken (save_settings nimmt sie vom echten Fenster).
	if Settings.live_path != "" and Settings.live_path == settings_path:
		Settings.save_settings(settings, settings_path)
	SteamLayer.on_unlock = Callable()
	Crest.clear_cache()
	# Freigabe im Router, die beim Verlassen der Online-Sitzung noch im Hintergrund entfernt wird: vor dem Ende abwarten.
	# Nur falls die Online-Sitzung überhaupt übersetzt ist (sonst gibt es nichts aufzuräumen).
	if ResourceLoader.has_cached(LateLoad.ONLINE):
		load(LateLoad.ONLINE).finish_cleanup(true)


## Aktueller Bildschirm: "menu", "lobby", "game" oder "tutorial".
func screen() -> String:
	if _game != null:
		return "game"
	if _tutorial != null:
		return "tutorial"
	if _lobby_layer != null:
		return "lobby"
	return "menu"


## Hintergrund für Menü und Lobby anlegen (falls noch nicht da).
func _ensure_backdrop() -> void:
	if is_instance_valid(_backdrop_layer):
		_set_backdrop_active(true)
		return
	_backdrop_layer = CanvasLayer.new()
	_backdrop_layer.layer = -1
	add_child(_backdrop_layer)
	_backdrop_layer.add_child(MenuBackdrop.new())
	_backdrop_layer.get_child(0).still = bool(settings.get("reduce_motion", false))


## Im Spiel und Tutorial: Hintergrund parken statt freigeben (kein Rendern, kein Verarbeiten), damit die
## Rückkehr ins Menü das Brett nicht neu bauen muss.
func _free_backdrop() -> void:
	_set_backdrop_active(false)


func _set_backdrop_active(on: bool) -> void:
	if not is_instance_valid(_backdrop_layer):
		return
	_backdrop_layer.visible = on
	_backdrop_layer.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if _backdrop_layer.get_child_count() > 0:
		_backdrop_layer.get_child(0).set_active(on)


## Insel scharf neben dem Menü (soft = false) oder unscharf hinter Tafeln und Lobby.
func _soften_backdrop(soft: bool) -> void:
	var b = backdrop()
	if b != null:
		b.still = bool(settings.get("reduce_motion", false))
		b.set_soft(soft)


## Hintergrund-Ansicht (für Tests); null im Spiel und Tutorial (dort geparkt).
func backdrop():
	if is_instance_valid(_backdrop_layer) and _backdrop_layer.visible and _backdrop_layer.get_child_count() > 0:
		return _backdrop_layer.get_child(0)
	return null


## Kurz aus dunklem Holz einblenden (neuer Bildschirm), ohne Eingaben zu blockieren.
func _fade_in(from := 1.0) -> void:
	if _fade == null:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade.modulate.a = from
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "modulate:a", 0.0, FADE_TIME).set_ease(Tween.EASE_OUT)


func _clear_screens() -> void:
	for layer in [_menu_layer, _lobby_layer]:
		if is_instance_valid(layer):
			layer.queue_free()
	_menu_layer = null
	_lobby_layer = null
	if is_instance_valid(_game):
		_game.queue_free()
	_game = null
	if is_instance_valid(_tutorial):
		_tutorial.queue_free()
	_tutorial = null


func _show_menu(keep_online := false) -> void:
	if not keep_online:
		_close_online()
	_clear_screens()
	_ensure_backdrop()
	Audio.attach(null)
	Audio.set_music("menu")
	_fade_in(0.5)
	_menu_layer = CanvasLayer.new()
	add_child(_menu_layer)
	var menu = MainMenu.new()
	MainMenu.test_values.speed = settings.bot_speed
	menu.settings = settings
	menu.settings_path = settings_path
	_menu_layer.add_child(menu)
	_soften_backdrop(not menu.is_side())
	menu.layout_changed.connect(func(side: bool):
		settings = menu.settings
		_soften_backdrop(not side))
	menu.new_game_requested.connect(func(device: int, plan: Dictionary):
		settings = menu.settings
		_plan = plan.duplicate()
		_plan["device"] = device
		if str(plan.get("mode", "")) in ["archipel_load", "archipel_online_load"]:
			_plan["mode"] = "archipel"
			_load_archipel.call_deferred(device, str(plan.mode) == "archipel_online_load")
			return
		if str(plan.get("mode", "")) == "aufbau_load":
			_plan["mode"] = "aufbau"
			_load_aufbau.call_deferred(device)
			return
		_show_lobby.call_deferred())
	menu.tutorial_requested.connect(func(device: int):
		settings = menu.settings
		_start_tutorial.call_deferred(1, device))
	menu.quit_requested.connect(func(): Audio.quit_game())
	menu.test_requested.connect(func(device: int, values: Dictionary):
		settings = menu.settings
		start_test_game.call_deferred(device, values))
	menu.load_requested.connect(func(slot: int, device: int):
		settings = menu.settings
		show_assign.call_deferred(slot, device))
	menu.online_host_requested.connect(func(device: int, values: Dictionary):
		settings = menu.settings
		_host_online.call_deferred(device, values))
	menu.online_join_requested.connect(func(device: int, code: String):
		settings = menu.settings
		_join_online(device, code))
	menu.online_resume_requested.connect(func(device: int, slot: int):
		settings = menu.settings
		_resume_online.call_deferred(device, slot))


# --- Online -----------------------------------------------------------------------

func online():
	return _online


## Gast: Der Host hat die Partie gestartet (oder der Gast ist nach einem Abbruch wieder da).
func _launch_guest() -> void:
	if _online == null or _online.role != "guest" or _online.client.game == null:
		return
	var c = _online.client
	if str(c.kind) == "archipel":
		_launch_guest_archipel(c)
		return
	if str(c.kind) == "aufbau":
		_launch_guest_aufbau(c)
		return
	if str(c.kind) == "dorf":
		_launch_guest_dorf(c)
		return
	var seats: Array = []
	var list: Array = c.info.get("seats", [])
	for i in c.game.players.size():
		var e: Dictionary = list[i] if i < list.size() and list[i] is Dictionary else {}
		var mine: bool = i == int(c.seat)
		seats.append({"device": int(_plan.get("device", InputRouter.KEYBOARD)) if mine else TestSetup.BOT_DEVICE,
			"people": str(c.game.players[i].people_id), "bot": false, "net": not mine,
			"cpu": bool(e.get("bot", false)), "name": str(c.game.players[i].player_name)})
	var opts: Dictionary = {}
	var given = c.info.get("options", {})
	for k in ["board", "hold_to_show"]:
		if given is Dictionary and given.has(k):
			opts[k] = given[k]
	opts["open_res"] = bool(c.open_res)
	opts = _with_speed(opts)
	_clear_screens()
	_free_backdrop()
	_fade_in()
	_game = LateLoad.script(LateLoad.GAME_SCREEN).new()
	add_child(_game)
	_game.finished.connect(_show_lobby.call_deferred)
	_game.quit_to_menu.connect(_show_menu.call_deferred)
	_game.settings = settings
	_game.settings_path = settings_path
	_game.settings_changed.connect(func(v: Dictionary): settings = v)
	_game.save_slot = 0
	_game.fly_in = fly_in == 1 and c.game.phase == Game.Phase.START_ROLL
	_game.start_net(seats, opts, c)


## Gast im Archipel: derselbe Bildschirm wie am Tisch, die Partie ist der Spiegel des Hosts.
func _launch_guest_archipel(c) -> void:
	var seats: Array = []
	var list: Array = c.info.get("seats", [])
	for i in c.game.players.size():
		var e: Dictionary = list[i] if i < list.size() and list[i] is Dictionary else {}
		var mine: bool = i == int(c.seat)
		seats.append({"device": int(_plan.get("device", InputRouter.KEYBOARD)) if mine else TestSetup.BOT_DEVICE,
			"people": str(c.game.players[i].people), "bot": bool(e.get("bot", false)) and not mine, "net": not mine,
			"name": PlayerNames.clean(str(c.game.players[i].name))})
	var opts: Dictionary = _with_speed({"mode": "archipel"})
	_clear_screens()
	_free_backdrop()
	_fade_in()
	_game = LateLoad.script(LateLoad.A_SCREEN).new()
	add_child(_game)
	_game.finished.connect(_show_lobby.call_deferred)
	_game.quit_to_menu.connect(_show_menu.call_deferred)
	_game.settings = settings
	_game.settings_path = settings_path
	_game.settings_changed.connect(func(v: Dictionary): settings = v)
	_game.save_slot = 0
	_game.start_net(seats, opts, c)


## Gast im Aufbau: derselbe Bildschirm wie am Tisch, die Partie ist das Abbild, das die Mitschrift des Hosts nachspielt.
func _launch_guest_aufbau(c) -> void:
	var seats: Array = []
	var list: Array = c.info.get("seats", [])
	for i in c.game.players.size():
		var e: Dictionary = list[i] if i < list.size() and list[i] is Dictionary else {}
		var mine: bool = i == int(c.seat)
		seats.append({"device": int(_plan.get("device", InputRouter.KEYBOARD)) if mine else TestSetup.BOT_DEVICE,
			"people": str(c.game.players[i].people_id), "bot": bool(e.get("bot", false)) and not mine, "net": not mine,
			"name": PlayerNames.clean(str(c.game.players[i].player_name))})
	var opts: Dictionary = _with_speed({"mode": "aufbau"})
	_clear_screens()
	_free_backdrop()
	_fade_in()
	_game = load("res://scripts/aufbau/b_screen.gd").new()
	add_child(_game)
	_game.finished.connect(_show_lobby.call_deferred)
	_game.quit_to_menu.connect(_show_menu.call_deferred)
	_game.settings = settings
	_game.settings_path = settings_path
	_game.settings_changed.connect(func(v: Dictionary): settings = v)
	_game.save_slot = 0
	_game.start_net(seats, opts, c)


## Gast im Dorf (Aufbau NEU): derselbe Bildschirm wie allein, die Partie ist das Abbild der Mitschrift des Hosts.
func _launch_guest_dorf(c) -> void:
	var seats: Array = []
	var list: Array = c.info.get("seats", [])
	for i in c.game.players.size():
		var e: Dictionary = list[i] if i < list.size() and list[i] is Dictionary else {}
		var mine: bool = i == int(c.seat)
		seats.append({"device": int(_plan.get("device", InputRouter.KEYBOARD)) if mine else TestSetup.BOT_DEVICE,
			"people": str(c.game.players[i].people), "bot": bool(e.get("bot", false)) and not mine, "net": not mine,
			"name": PlayerNames.clean(str(e.get("name", "")))})
	var opts: Dictionary = _with_speed({"mode": "dorf"})
	_clear_screens()
	_free_backdrop()
	_fade_in()
	_game = load("res://scripts/dorf/d_screen.gd").new()
	add_child(_game)
	_game.finished.connect(_show_lobby.call_deferred)
	_game.quit_to_menu.connect(_show_menu.call_deferred)
	_game.settings = settings
	_game.settings_path = settings_path
	_game.settings_changed.connect(func(v: Dictionary): settings = v)
	_game.save_slot = 0
	_game.start_net(seats, opts, c)


## Gast: Der Host hat die Partie beendet – zurück in die Lobby.
func _guest_game_ended() -> void:
	if _online != null and _online.role == "guest" and is_instance_valid(_game):
		_show_lobby()


func _close_online() -> void:
	if _online != null:
		_online.close()
		_online.queue_free()
		_online = null


func _new_online():
	_close_online()
	_online = LateLoad.script(LateLoad.ONLINE).new()
	add_child(_online)
	return _online


## „Online hosten“: Lobby öffnen, Gäste kommen mit dem Einladungscode dazu. values: Modus und Brettgröße
## aus der Tafel davor (leer: klassisch, Brett aus den Einstellungen).
func _host_online(device: int, values := {}) -> void:
	var s = _new_online()
	if s.start_host() != OK:
		_close_online()
		_show_menu()
		return
	_plan = {"mode": "online", "controllers": 1, "players": 1, "device": device,
		"board": str(values.get("board", settings.board)), "archipel": str(values.get("mode", "")) == "archipel",
		"aufbau": str(values.get("mode", "")) == "aufbau"}
	if values.get("win") is int:
		_plan["win"] = int(values.win)
	_show_lobby()


## „Online fortsetzen“: gespeicherte Online-Partie (klassisch: slot; Archipel: slot 0) wieder online hosten. Die
## Plätze der früheren Gäste warten in der Platzwahl; wer mit dem neuen Code kommt, fragt an und bekommt nach dem
## Annehmen seinen alten Platz. Fehlt jemand, kann der Computer übernehmen (der Platz bleibt seiner).
func _resume_online(device: int, slot: int) -> void:
	var archipel := slot <= 0
	var doc: Dictionary = ASave.read(true) if archipel else {}
	if not archipel:
		var info: Dictionary = SaveSlots.read(slot)
		doc = info.data if info.status == "ok" else {}
	if doc.is_empty() or not saved_online(doc):
		_show_menu()
		return
	var s = _new_online()
	if s.start_host() != OK:
		_close_online()
		_show_menu()
		return
	var opts: Dictionary = doc.get("options", {})
	_plan = {"mode": "online", "controllers": 1, "players": 1, "device": device,
		"board": str(opts.get("board", settings.board)), "archipel": archipel}
	_clear_screens()
	_ensure_backdrop()
	_soften_backdrop(true)
	_fade_in(0.35)
	_lobby_layer = CanvasLayer.new()
	add_child(_lobby_layer)
	var assign = SeatAssign.new()
	assign.net = true
	_lobby_layer.add_child(assign)
	assign.setup(_saved_seats(doc, archipel))
	var banner = LateLoad.script(LateLoad.ONLINE_BANNER).new()
	banner.session = s
	_lobby_layer.add_child(banner)
	assign.copy_banner = banner
	var gids: Dictionary = s.attach_resume(assign)
	assign.cancelled.connect(func():
		_close_online()
		_show_menu.call_deferred())
	assign.done.connect(func(seats: Array): _start_resumed.call_deferred(seats, doc, slot, gids))


## Hat in diesem Spielstand jemand online mitgespielt (Plätze mit "online")?
static func saved_online(doc: Dictionary) -> bool:
	for st in doc.get("seats", []):
		if st is Dictionary and bool(st.get("online", false)) and not bool(st.get("bot", false)):
			return true
	return false


## Plätze eines Spielstands für die Platzwahl: Name des Menschen (klassisch aus dem Zustand), Computer ohne Namen.
func _saved_seats(doc: Dictionary, archipel: bool) -> Array:
	var players: Array = [] if archipel else doc.get("state", {}).get("players", [])
	var out: Array = []
	for i in doc.get("seats", []).size():
		var c: Dictionary = (doc.seats[i] as Dictionary).duplicate()
		var pn := str(c.get("name", ""))
		if i < players.size() and players[i] is Dictionary:
			pn = str(players[i].get("player_name", ""))
		c["name"] = "" if (bool(c.get("bot", false)) and not bool(c.get("resigned", false))) or pn == "Computer" else pn
		out.append(c)
	return out


## Platzwahl fertig: Partie laden, als Host führen; Plätze ohne Gast spielt bis zu seiner Rückkehr der Computer.
func _start_resumed(seats: Array, doc: Dictionary, slot: int, gids: Dictionary) -> void:
	if _online == null or _online.host == null:
		_show_menu()
		return
	for i in seats.size():
		if gids.has(i):
			seats[i]["gid"] = int(gids[i])
			seats[i]["net"] = true
			seats[i]["device"] = TestSetup.BOT_DEVICE
	if slot <= 0:
		_start_archipel_loaded(doc, int(_plan.get("device", InputRouter.KEYBOARD)), true, seats, true)
	else:
		_start_loaded(seats, doc, slot, true)
	if not is_instance_valid(_game) or _game.game == null:
		return
	var opts: Dictionary = _game.options.duplicate()
	if slot <= 0:
		opts["mode"] = "archipel"
	_online.begin_game(_game, _game.seats, opts)
	for i in gids:
		if not _online.host.is_online(int(gids[i])):
			_game.net_away(int(i))


## „Online beitreten“: verbinden; die Meldungen stehen in der Code-Eingabe, bis die Lobby des Hosts da ist.
func _join_online(device: int, code: String) -> void:
	var menu = _menu_layer.get_child(0) if is_instance_valid(_menu_layer) else null
	var s = _new_online()
	var names: Array = PlayerNames.recent()
	var err: String = s.join(code, str(names[0]) if not names.is_empty() else "")
	if err != "":
		_close_online()
		if menu != null:
			menu.join_note(err)
		return
	if menu != null:
		menu.join_note("Verbinde …", false)
	# Das Menü nicht im Lambda festhalten: Es ist nach dem Start längst freigegeben, wenn der Gast neu verbindet
	# (dann meldete Godot „Lambda capture … was freed“). Bei jeder Meldung neu holen.
	s.guest_waiting.connect(func(): _join_menu_note("Verbunden – warte, bis der Gastgeber dich annimmt …"))
	# Fortgesetzte Partie: Nach dem Annehmen kommt keine Lobby, sondern gleich der Spielstand.
	s.client.joined.connect(func():
		if _game == null and not is_instance_valid(_lobby_layer):
			_plan = {"mode": "online", "device": device}
		_join_menu_note("Angenommen – warte auf den Start …"))
	s.guest_ready.connect(func():
		_plan = {"mode": "online", "device": device}
		_show_lobby.call_deferred())
	s.client.started.connect(_launch_guest.call_deferred)
	s.client.ended.connect(func(_note: String): _guest_game_ended.call_deferred())
	s.guest_closed.connect(func(why: String): _online_lost.call_deferred(code, why))
	s.reconnecting.connect(func(active: bool):
		if active and is_instance_valid(_game):
			_game.net_reconnecting())
	s.client.stall.connect(func(active: bool):
		if is_instance_valid(_game) and _game.has_method("net_stalled"):
			_game.net_stalled(active))


## Gast: Zwischenstand des Beitritts im Hauptmenü zeigen, falls es noch offen ist.
func _join_menu_note(text: String) -> void:
	if not is_instance_valid(_menu_layer) or _menu_layer.get_child_count() == 0:
		return
	var menu = _menu_layer.get_child(0)
	if menu.is_inside_tree() and menu.has_method("join_note"):
		menu.join_note(text, false)


## Gast: Verbindung gescheitert oder beendet – zurück zur Code-Eingabe mit dem Grund.
func _online_lost(code: String, why: String) -> void:
	if _online == null or _online.role != "guest":
		return
	_close_online()
	if not is_instance_valid(_menu_layer):
		_show_menu()
	_menu_layer.get_child(0).show_join(code, why)


func _show_lobby() -> void:
	_clear_screens()
	_ensure_backdrop()
	Audio.attach(null)
	Audio.set_music("lobby")
	_soften_backdrop(true)
	_fade_in(0.35)
	_lobby_layer = CanvasLayer.new()
	add_child(_lobby_layer)
	var lobby = LateLoad.script(LateLoad.LOBBY).new()
	lobby.theme = UiTheme.make_theme()
	# Brettgröße und Siegpunkte aus „Neues Spiel“ (bzw. „Online hosten“); die Lobby zeigt sie nur an.
	lobby.defaults = {"hold_to_show": settings.hold_to_show, "board": str(_plan.get("board", settings.board)), "speed": settings.bot_speed}
	if _plan.get("win") is int:
		lobby.defaults["win_points"] = int(_plan.win)
	var archipel := str(_plan.get("mode", "")) == "archipel"
	var net: bool = _online != null and _online.is_open()
	# Wie zuletzt: Volk je Mensch, Zahl und Stufe der Computer aus der letzten Runde dieses Modus.
	lobby.defaults["last_seats"] = settings.get("last_seats", {}).get("archipel" if archipel else "classic", [])
	if not net:
		_close_online()
	elif _online.role == "host":
		# Zurück aus einer Partie: Die Gäste kommen mit in die Lobby.
		_online.end_game()
	if archipel:
		lobby.archipel = true
	# Aufbau (dritter Modus, Vorschau): nur mit --dev wählbar.
	lobby.aufbau_choice = MainMenu.dev_mode()
	lobby.aufbau = str(_plan.get("mode", "")) == "aufbau"
	if net and _online.role == "host":
		lobby.dorf = bool(_plan.get("dorf", false))
		# Online wählt der Gastgeber den Modus in der Lobby (Platz 1: ◀ ▶).
		lobby.mode_choice = true
		lobby.archipel = bool(_plan.get("archipel", false))
		lobby.aufbau = bool(_plan.get("aufbau", false)) and not lobby.archipel
	_lobby_layer.add_child(lobby)
	if net:
		lobby.net_device = int(_plan.get("device", InputRouter.KEYBOARD))
		_online.attach_lobby(lobby)
		var banner = LateLoad.script(LateLoad.ONLINE_BANNER).new()
		banner.session = _online
		_lobby_layer.add_child(banner)
		lobby.copy_banner = banner
		_online.status_changed.connect(lobby.refresh_footer)
		lobby.refresh_footer()
		# Die Tafel liegt an Stelle der Überschrift (unsichtbar, Platz bleibt): Die Karten stehen wie immer.
		lobby.title_label.modulate.a = 0.0
	if not _plan.is_empty() and not (net and _online.role == "guest"):
		lobby.apply_plan(int(_plan.get("controllers", 1)), int(_plan.get("players", 1)), int(_plan.get("device", InputRouter.KEYBOARD)))
	lobby.start_requested.connect(func(seats: Array, options: Dictionary):
		# Brettgröße und Tempo aus der Lobby gelten beim nächsten Mal als Vorbelegung.
		_plan["archipel"] = str(options.get("mode", "")) == "archipel"
		_plan["aufbau"] = str(options.get("mode", "")) == "aufbau"
		_plan["dorf"] = str(options.get("mode", "")) == "dorf"
		if archipel or bool(_plan.archipel):
			options["mode"] = "archipel"
			options["board"] = settings.board
		settings.board = str(options.get("board", settings.board))
		if not str(options.get("mode", "")) in ["aufbau", "dorf"]:
			_keep_seats(seats, str(options.get("mode", "")) == "archipel")
		_keep_speed(str(options.get("speed", "")))
		_start_game(seats, options))
	lobby.back_requested.connect(func():
		# Beim Gast zeigt die Lobby die Stufe des Hosts: die eigene bleibt.
		if _online == null or _online.role != "guest":
			_keep_speed(lobby.speed)
		_close_online()
		_show_menu.call_deferred())
	lobby.test_requested.connect(func(device: int, people: String):
		var v: Dictionary = MainMenu.test_values.duplicate()
		v.mode = "bots"
		v.people = people
		v.board = lobby.get_options().board
		v.speed = lobby.speed
		start_test_game.call_deferred(device, v))


## Schnelles Spiel: echte Partie (wird gespeichert, keine Testhilfen) für ein Gerät gegen 3 Computer
## der Stufe Mittel auf dem Standardbrett; Volk zufällig, Name wie zuletzt in der Testpartie.
func start_quick_game(device: int) -> void:
	var values := {"mode": "bots", "opponents": QUICK_OPPONENTS, "people": "", "board": "standard", "speed": settings.bot_speed,
		"name": str(MainMenu.test_values.get("name", ""))}
	var built: Array = TestSetup.build(device, values)
	for s in built[0]:
		if s.bot:
			s["level"] = "medium"
	var options: Dictionary = built[1]
	options.test = false
	options.hold_to_show = bool(settings.get("hold_to_show", false))
	_start_game(built[0], options)


## Testpartie: ein Gerät gegen Computer (oder reihum für alle); nach dem Ende zurück ins Hauptmenü.
func start_test_game(device: int, values: Dictionary) -> void:
	var built: Array = TestSetup.build(device, values)
	if str(values.get("mode", "")) == "aufbau":
		# Aufbau (dritter Modus, Vorschau, nur mit --dev): ein Mensch gegen Computer, eigener Bildschirm.
		built[1]["mode"] = "aufbau"
	elif str(values.get("mode", "")) == "dorf":
		# Aufbau NEU (Vorschau, nur mit --dev): Dorf in Bodenperspektive, eigener Bildschirm (scripts/dorf).
		built[1]["mode"] = "dorf"
		if values.has("fresh"):
			built[1]["fresh"] = bool(values.fresh)
	_start_game(built[0], built[1])


## Neue Partie: nächster freier Speicherplatz; sind alle 4 belegt, erst wählen, welcher überschrieben wird.
func _start_game(seats: Array, options: Dictionary) -> void:
	# Option „Rohstoffe offen“ gilt für jede neue Partie (Lobby, Testpartie, Zu zweit).
	if not options.has("open_res"):
		options["open_res"] = bool(settings.get("open_res", true))
	if str(options.get("mode", "")) in ["archipel", "aufbau", "dorf"]:
		# Archipel und Aufbau: eigener Bildschirm, belegt keinen Speicherplatz des heutigen Spiels.
		_launch(seats, options, 0)
		return
	if not SaveSlots.enabled():
		_launch(seats, options, 0)
		return
	var slot := SaveSlots.next_free()
	if slot > 0:
		_launch(seats, options, slot)
		return
	_show_menu(true)
	var menu = _menu_layer.get_child(0)
	menu.show_overwrite(func(chosen: int):
		SaveSlots.delete(chosen)
		_launch.call_deferred(seats, options, chosen))


## Runde aus der Lobby merken (Volk je Platz, Computer mit Stufe): Vorbelegung der nächsten Lobby dieses Modus.
## Gäste am anderen Rechner zählen nicht mit; online merkt sich so jeder nur die eigene Wahl.
func _keep_seats(seats: Array, archipel: bool) -> void:
	var kept: Array = []
	for st in seats:
		if st.has("net"):
			continue
		var e := {"people": str(st.get("people", "")), "bot": bool(st.get("bot", false))}
		if e.bot:
			e["level"] = str(st.get("level", ""))
		elif str(st.get("name", "")) != "" and not PlayerNames.is_default(str(st.get("name", ""))):
			# Nur ein selbst gewählter Name („Spieler N“ ergibt sich aus dem Platz).
			e["name"] = str(st.get("name", ""))
		kept.append(e)
	var all: Dictionary = settings.get("last_seats", {}).duplicate()
	all["archipel" if archipel else "classic"] = kept
	settings["last_seats"] = all


## In der Lobby gewählte Spielgeschwindigkeit: dieselbe Einstellung wie in den Optionen, dauerhaft gespeichert.
func _keep_speed(speed: String) -> void:
	if Settings.speed_index(speed) >= 0:
		settings.bot_speed = speed
	Settings.apply_speed(settings)
	if settings_path != "":
		Settings.save_settings(settings, settings_path)


## Spielgeschwindigkeit für eine neue Partie: options.speed (Lobby, Testpartie) wird zur Einstellung, sonst gilt diese.
func _with_speed(options: Dictionary) -> Dictionary:
	var out := options.duplicate()
	if Settings.speed_index(str(out.get("speed", ""))) >= 0:
		settings["bot_speed"] = str(out.speed)
	out["speed"] = str(settings.get("bot_speed", "normal"))
	return out


func _launch(seats: Array, options: Dictionary, slot: int) -> void:
	options = _with_speed(options)
	_clear_screens()
	_free_backdrop()
	_fade_in()
	if str(options.get("mode", "")) == "aufbau":
		_game = load("res://scripts/aufbau/b_screen.gd").new()
	elif str(options.get("mode", "")) == "dorf":
		_game = load("res://scripts/dorf/d_screen.gd").new()
	else:
		_game = LateLoad.script(LateLoad.A_SCREEN).new() if str(options.get("mode", "")) == "archipel" else LateLoad.script(LateLoad.GAME_SCREEN).new()
	add_child(_game)
	_game.finished.connect((_show_menu if options.get("test", false) or options.get("menu_return", false) else _show_lobby).call_deferred)
	_game.quit_to_menu.connect(_show_menu.call_deferred)
	_game.rematch_requested.connect(_rematch.call_deferred)
	_game.settings = settings
	_game.settings_path = settings_path
	_game.settings_changed.connect(func(v: Dictionary): settings = v)
	_game.save_slot = slot
	_game.fly_in = fly_in == 1
	var hosting: bool = _online != null and _online.role == "host"
	if hosting:
		# Online: Plätze der Gäste spielt niemand an diesem Rechner (Gerät wie ein Computerplatz).
		for s in seats:
			s.erase("away")
			if s.has("net"):
				# Aus der Lobby trägt "net" die Nummer des Gastes; bei einer Revanche steht sie schon in "gid".
				if not s.has("gid"):
					s["gid"] = int(s.net)
				s["net"] = true
				s["device"] = TestSetup.BOT_DEVICE
		_game.net_host = _online.host
	_game.start(seats, options, game_seed)
	if hosting and _game.game != null:
		_online.begin_game(_game, seats, options)


## Testmodus Archipel: gespeicherte Partie fortsetzen; alle Menschen spielen am Gerät, das sie geladen hat.
func _load_archipel(device: int, online := false) -> void:
	var doc: Dictionary = ASave.read(online)
	# Beschädigt, neuere Version oder ältere Fassung der Regeln (die Moduswahl hat es gesagt): Es geht in die
	# Aufstellung für eine neue Partie; die alte Datei wird beim ersten Speichern beiseitegelegt, nicht überschrieben.
	if doc.is_empty():
		_show_lobby()
		return
	# Mehrere Menschen am Tisch: erst „Wer spielt welches Volk?“ wie im klassischen Spiel, sonst spielten alle
	# am Gerät, das geladen hat, und die übrigen Controller blieben stumm.
	var saved: Array = doc.get("seats", [])
	if not online and saved.filter(func(st): return not bool(st.get("bot", false))).size() >= 2:
		_assign_archipel(doc, device)
		return
	_start_archipel_loaded(doc, device, online)


## Aufbau (dritter Modus): gespeicherte Partie fortsetzen. Mehrere Menschen wählen erst ihre Geräte.
func _load_aufbau(device: int) -> void:
	var doc: Dictionary = BSave.read()
	if doc.is_empty():
		_show_menu()
		return
	var saved: Array = doc.get("seats", [])
	if saved.filter(func(st): return not bool(st.get("bot", false))).size() >= 2:
		_assign_archipel(doc, device, func(seats: Array): _start_aufbau_loaded.call_deferred(doc, device, seats))
		return
	_start_aufbau_loaded(doc, device)


## assigned: Plätze aus der Platzwahl (Gerät je Mensch); leer = alle Menschen an device.
func _start_aufbau_loaded(doc: Dictionary, device: int, assigned: Array = []) -> void:
	var g = BSave.build(doc)
	if g == null:
		_show_menu()
		return
	var seats: Array = []
	for i in (doc.get("seats", []) as Array).size():
		var s: Dictionary = (doc.seats[i] as Dictionary).duplicate()
		s["bot"] = bool(s.get("bot", false))
		s["device"] = TestSetup.BOT_DEVICE if s.bot else (int(assigned[i].get("device", device)) if i < assigned.size() else device)
		seats.append(s)
	var options: Dictionary = _with_speed(doc.get("options", {}))
	options["mode"] = "aufbau"
	_clear_screens()
	_free_backdrop()
	_fade_in()
	_game = load("res://scripts/aufbau/b_screen.gd").new()
	add_child(_game)
	_game.finished.connect((_show_menu if options.get("test", false) or options.get("menu_return", false) else _show_lobby).call_deferred)
	_game.quit_to_menu.connect(_show_menu.call_deferred)
	_game.rematch_requested.connect(_rematch.call_deferred)
	_game.settings = settings
	_game.settings_path = settings_path
	_game.settings_changed.connect(func(v: Dictionary): settings = v)
	_game.start_loaded(seats, options, g, BSave.preset_of(doc))


## done: was nach der Platzwahl geschieht (leer: Archipel fortsetzen).
func _assign_archipel(doc: Dictionary, device: int, done := Callable()) -> void:
	_clear_screens()
	_ensure_backdrop()
	_soften_backdrop(true)
	_fade_in(0.35)
	_lobby_layer = CanvasLayer.new()
	add_child(_lobby_layer)
	var assign = SeatAssign.new()
	_lobby_layer.add_child(assign)
	var saved: Array = []
	for st in doc.get("seats", []):
		var c: Dictionary = (st as Dictionary).duplicate()
		c["name"] = "" if bool(c.get("bot", false)) else str(c.get("name", ""))
		saved.append(c)
	assign.setup(saved)
	assign.cancelled.connect(_show_menu.call_deferred)
	if done.is_valid():
		assign.done.connect(done)
	else:
		assign.done.connect(func(seats: Array): _start_archipel_loaded.call_deferred(doc, device, false, seats))


## assigned: Plätze aus der Platzwahl (Gerät je Mensch); leer = alle Menschen an device.
func _start_archipel_loaded(doc: Dictionary, device: int, online := false, assigned: Array = [], hosting := false) -> void:
	_clear_screens()
	_free_backdrop()
	_fade_in()
	_game = LateLoad.script(LateLoad.A_SCREEN).new()
	add_child(_game)
	if hosting:
		_game.net_host = _online.host
	_game.finished.connect(_show_lobby.call_deferred)
	_game.quit_to_menu.connect(_show_menu.call_deferred)
	_game.rematch_requested.connect(_rematch.call_deferred)
	_game.settings = settings
	_game.settings_path = settings_path
	_game.settings_changed.connect(func(v: Dictionary): settings = v)
	_game.start_loaded(doc, device, online, assigned)


## Revanche von der Siegtafel: gleiche Plätze (Geräte, Namen, Völker, Computerstufen) und Optionen, neue Insel;
## die Vorstellungstafel entfällt, weil sich alle schon kennen.
func _rematch() -> void:
	if _game == null:
		return
	var seats: Array = _game.seats.duplicate(true)
	var options: Dictionary = _game.options.duplicate(true)
	options["intro"] = false
	_start_game(seats, options)


## Spielstand laden: erst „Wer spielt welches Volk?“, dann die Partie fortsetzen.
## device = Gerät, das den Spielstand gewählt hat: Sitzt nur ein Mensch am Tisch, ist es seins und die Tafel
## entfällt (wie beim Archipel); NO_DEVICE = unbekannt, die Tafel fragt immer.
const NO_DEVICE := -999


func show_assign(slot: int, device := NO_DEVICE) -> void:
	var info: Dictionary = SaveSlots.read(slot)
	if info.status != "ok":
		_show_menu()
		return
	_clear_screens()
	_ensure_backdrop()
	_soften_backdrop(true)
	_fade_in(0.35)
	_lobby_layer = CanvasLayer.new()
	add_child(_lobby_layer)
	var assign = SeatAssign.new()
	_lobby_layer.add_child(assign)
	# Spielernamen aus dem Zustand (ältere Spielstände ohne Namen: Vorschlag „Spieler N“).
	var players: Array = info.data.get("state", {}).get("players", [])
	var saved: Array = []
	for i in info.data.seats.size():
		var s: Dictionary = info.data.seats[i].duplicate()
		var pn := ""
		if i < players.size() and players[i] is Dictionary:
			pn = str(players[i].get("player_name", ""))
		s.name = "" if (bool(s.get("bot", false)) and not bool(s.get("resigned", false))) or pn == "Computer" else pn
		saved.append(s)
	assign.setup(saved)
	assign.cancelled.connect(_show_menu.call_deferred)
	assign.done.connect(func(seats: Array): _start_loaded.call_deferred(seats, info.data, slot))
	if device != NO_DEVICE:
		assign.take_single(device)
	if assign.all_assigned() or assign.humans().is_empty():
		_start_loaded.call_deferred(assign.result(), info.data, slot)


func _start_loaded(seats: Array, data: Dictionary, slot: int, hosting := false) -> void:
	_clear_screens()
	_free_backdrop()
	_fade_in()
	_game = LateLoad.script(LateLoad.GAME_SCREEN).new()
	add_child(_game)
	if hosting:
		_game.net_host = _online.host
	var opts: Dictionary = data.get("options", {})
	_game.finished.connect((_show_menu if opts.get("test", false) or opts.get("menu_return", false) else _show_lobby).call_deferred)
	_game.quit_to_menu.connect(_show_menu.call_deferred)
	_game.rematch_requested.connect(_rematch.call_deferred)
	_game.settings = settings
	_game.settings_path = settings_path
	_game.settings_changed.connect(func(v: Dictionary): settings = v)
	_game.fly_in = fly_in == 1
	var loaded := data.duplicate()
	# Das Tempo im Spielstand (ältere Versionen) zählt nicht mehr: Es gilt die Einstellung.
	opts = opts.duplicate()
	opts.erase("speed")
	loaded["options"] = _with_speed(opts)
	_game.start_loaded(seats, loaded, slot)


## device: Gerät, das die Anleitung gestartet hat (dessen Tasten nennen die Hinweise von Anfang an).
func _start_tutorial(lesson := 1, device := InputRouter.KEYBOARD) -> void:
	_clear_screens()
	_free_backdrop()
	_fade_in()
	var Tutorial = LateLoad.script(LateLoad.TUTORIAL)
	_tutorial = Tutorial.new()
	_tutorial.device = device
	add_child(_tutorial)
	_tutorial.finished.connect(_show_menu.call_deferred)
	_tutorial.lesson_requested.connect(func(n: int): _start_tutorial.call_deferred(n, _tutorial.device))
	_tutorial.start(Tutorial.DEFAULT_SEED, lesson)


func _process(_delta: float) -> void:
	SteamLayer.tick()
