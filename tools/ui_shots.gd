extends Node
## Screenshots der Spiel-UI für Vorher/Nachher-Vergleiche: Hauptmenü, Optionen, Testpartie-Seite, Lobby,
## Spiel (Aktionsleiste), Pause, Handel (Rohstoffwahl), Abwerfen bei einer 7, Zugwechsel, Angebot, Sieg.
## Aufruf (mit Fenster): godot --path . --resolution 1920x1080 res://tools/ui_shots.tscn --audio-driver Dummy --
##   --out=<ordner> [--prefix=ui_fertig_vorher] [--size=1280x720] [--lang=en] [--text=130] [--ui=125]
## Zu jedem Bild prüft tools/text_fit.gd die sichtbaren Texte (mit --lang=en auch auf deutschen Rest); Befunde stehen in
## <ordner>/<prefix>_textfit.txt.

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const TextFit = preload("res://tools/text_fit.gd")

var _out := ""
var _prefix := "ui"
var _size := Vector2i.ZERO
var _lang := ""
var _text := 0
var _ui := 0
var _fit: Array[String] = []
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--prefix="):
			_prefix = v
		elif a.begins_with("--lang="):
			_lang = v
		elif a.begins_with("--text="):
			_text = int(v)
		elif a.begins_with("--ui="):
			_ui = int(v)
		elif a.begins_with("--size="):
			_size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("ui_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_apply_size()
	InputRouter._kinds[0] = "joycon_r"
	InputRouter._kinds[1] = "xbox"
	InputRouter._kinds[2] = "playstation"
	_run.call_deferred()


func _run() -> void:
	# Fester Zufall: Völker der Computer und ihre Züge sind bei jedem Lauf gleich (Vorher/Nachher aus derselben Lage).
	seed(7)
	# Testpartie-Seite gibt es nur mit --dev; für die Bilder immer einschalten.
	load("res://scripts/ui/main_menu.gd").force_dev = true
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	# Eigener Spielstand-Ordner, damit „Spiel laden“ und „Wer spielt welches Volk?“ etwas zeigen.
	var saves := OS.get_user_data_dir().path_join("ui_shots_saves")
	_clear_dir(saves)
	_main.saves_dir = saves
	add_child(_main)
	# Die Anzeige-Optionen setzen beim Start die Fenstergröße aus den Optionen: danach die gewünschte erzwingen.
	_apply_size()
	if _text > 0:
		preload("res://scripts/ui/ui_theme.gd").text_scale = _text / 100.0
	if _ui > 0:
		get_tree().root.content_scale_factor = _ui / 100.0
	if _lang != "":
		preload("res://scripts/core/i18n.gd").apply(_lang)
		TextFit.german_check = _lang == "en"
	await _frames(45)
	await _shot("hauptmenue")
	# Seiten des Hauptmenüs direkt über ihre Kennung öffnen (die Reihenfolge der Einträge ändert sich mit
	# Spielständen und Testpartie; früher landete „zweimal runter“ seit #103 in der Anleitung).
	await _menu_page("options", "optionen")
	# Unterseiten der Optionen: Tastenbelegung (gescrollt bis „Zurücksetzen“) und Anzeige/Barrierefreiheit.
	var m0 = _main.get("_menu_layer").get_child(0)
	m0._on_main_choice("options")
	await _frames(10)
	var ol = m0._widget
	while ol.current_row() != "keys":
		ol.handle(&"down")
	ol.handle(&"accept")
	await _frames(10)
	await _shot("optionen_tasten")
	for k in 12:
		ol.handle(&"down")
	await _frames(10)
	await _shot("optionen_tasten_unten")
	# „Grundbelegung wiederherstellen“: Sicherheitsfrage wie beim Löschen; B führt zur Tastenbelegung zurück.
	while ol.current_row() != "key_reset":
		ol.handle(&"down")
	ol.handle(&"accept")
	await _frames(10)
	await _shot("optionen_tasten_frage")
	_press(&"back")
	await _frames(10)
	ol = m0._widget
	ol.handle(&"back")
	while ol.current_row() != "display":
		ol.handle(&"down")
	ol.handle(&"accept")
	for k in 7:
		ol.handle(&"down")
	await _frames(10)
	await _shot("optionen_anzeige")
	ol.setup(ol.values)
	_press(&"back")
	await _frames(20)
	# Mitwirkende stehen in den Optionen; „Zurück“ führt dort hin, ein zweites ins Hauptmenü.
	_main.get("_menu_layer").get_child(0)._show_credits()
	await _frames(90)
	await _shot("mitwirkende")
	_press(&"back")
	await _frames(10)
	_press(&"back")
	await _frames(20)
	await _achievement_shots()
	await _menu_page("test", "testpartie")
	# Anleitung: erste Seite der ersten Lektion.
	_main._start_tutorial()
	await _frames(90)
	await _shot("anleitung")
	_main._show_menu()
	await _frames(30)
	# Lobby: Xbox bereit, Joy-Con wählt noch, Xbox stellt einen Computer ein.
	_main._show_lobby()
	await _frames(30)
	InputRouter.pressed.emit(1, &"accept")
	await _frames(5)
	InputRouter.pressed.emit(1, &"accept")
	InputRouter.any_button.emit(0)
	await _frames(5)
	InputRouter.pressed.emit(1, &"x")
	await _frames(40)
	await _shot("lobby")
	_main._show_menu()
	await _frames(20)
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	await _frames(30)
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var me := Bot.new(3)
	for i in 20000:
		await get_tree().process_frame
		var g = gs.game
		if g.turn_number >= 12 and g.active == 0 and g.phase == Game.Phase.MAIN and gs.mode == "widget" and gs._widget_bar:
			break
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"board", "rolling", "cover":
				if gs.mode == "board" and gs._board_sel < 0:
					me.step(g)
					gs._advance()
				else:
					_press(&"accept")
			"offer":
				_press(&"back")
			"widget":
				me.step(g)
				gs._advance()
	var g = gs.game
	# Etwas Hand, damit Karten und Kosten sichtbar sind.
	for r in Res.COUNT:
		g.players[0].res[r] = maxi(g.players[0].res[r], 2)
	if g.dev_deck.size() > 2:
		g.players[0].dev_cards.append({"type": "guard", "turn": 0})
		g.players[0].dev_cards.append({"type": "victory_point", "turn": 0})
	gs._advance()
	await _frames(150)
	await _shot("spiel")
	# Barrierefreiheit: Volkssymbole auf Siedlungen, Städten und Straßen.
	gs.view.set_piece_symbols(true)
	await _frames(10)
	await _shot("spiel_symbole")
	gs.view.set_piece_symbols(false)
	# Ertrag: „+N“-Schilder an der Spielerspalte (yield_fx aus #41), von Hand angestoßen.
	var ys = gs.fx.yield_seq
	ys.scale = 1.0
	ys.start({"sum": 6, "dice": [2, 4], "player": 0})
	ys.set_gains([[0, 1, 0, 2, 0], [1, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 1, 0, 1]])
	for i in 600:
		await get_tree().process_frame
		if (ys._signs.size() >= 3 and ys._phase != "sum") or ys._phase == "table":
			break
	await _frames(40)
	await _shot("ertrag")
	ys.finish()
	await _frames(10)
	# QA2 S4: Würfelsumme mit Einsen („1 + 1 = 2“, nicht mehr „I + I“).
	ys.start({"sum": 2, "dice": [1, 1], "player": 0})
	ys.set_gains([[0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0]])
	await _frames(45)
	await _shot("summe_eins")
	ys.finish()
	await _frames(10)
	# QA2 S2: „Seit deinem Zug“ mit Textzeile unter den Symbolen.
	var rec = gs._since[0]
	rec.begin(g, 0, true)
	rec.acts = {1: {"city": 1, "road": 2}, 2: {"trade": 1}, 3: {"settlement": 1, "dev_bought": 1}}
	rec.vp[1] -= 1
	rec.vp[3] -= 1
	rec.res[0] = [1, 2, 1, 2, 3]
	rec.ledger = [{"why": "yield", "who": 1, "sum": 8, "plus": [1, 0, 1, 0, 0], "minus": [0, 0, 0, 0, 0], "hidden": 0},
		{"why": "stolen", "who": 2, "sum": 0, "plus": [0, 0, 0, 0, 0], "minus": [0, 0, 0, 0, 1], "hidden": 0}]
	gs.fx.bot_stage.show_summary(rec.board(g), gs._kind_for(0))
	await _frames(20)
	await _shot("seit_deinem_zug")
	gs.fx.bot_stage.hide_summary()
	gs._since_reset(0)
	await _frames(10)
	# QA2 S5: „+1 SP“ auf der Tafel des Spielers (hier Spieler 2), mitten im Aufsteigen.
	gs.fx._cheer(1, 1)
	await _frames(25)
	await _shot("punkt")
	await _frames(150)
	# Kosten: Siedlung bezahlbar, Stadt und Karte nicht (fehlende Rohstoffe rot markiert), Stadt gewählt.
	var keep: Array = g.players[0].res.duplicate()
	g.players[0].res = [1, 1, 0, 1, 1]
	gs._advance()
	await _frames(10)
	_press(&"right")
	_press(&"right")
	await _frames(30)
	await _shot("kosten")
	g.players[0].res = keep
	gs._advance()
	await _frames(20)
	# Kartenbilder: Kartenansicht (K-09) und Einblendung beim Ausspielen.
	g.players[0].dev_cards = [{"type": "guard", "turn": 0}, {"type": "road_building", "turn": 0},
		{"type": "discovery", "turn": 0}, {"type": "monopoly", "turn": 0}, {"type": "victory_point", "turn": 0}]
	gs._advance()
	await _frames(10)
	gs._play_dev_flow(0)
	await _frames(20)
	await _shot("karten_menue")
	# Kartenansicht: weiterblättern (die Karte gleitet herein) und die Siegpunktkarte ganz rechts.
	_press(&"right")
	await _frames(30)
	await _shot("karten_menue_2")
	for i in 4:
		_press(&"right")
	await _frames(30)
	await _shot("karten_menue_ende")
	_press(&"back")
	await _frames(10)
	gs.fx.showcase(0, "card", Res.DEV_NAMES.guard, Res.DEV_TEXTS.guard, "guard")
	await _frames(40)
	await _shot("karte_ausgespielt")
	await _frames(200)
	# Pausemenü.
	_press(&"start")
	await _frames(30)
	await _shot("pause")
	_press(&"start")
	await _frames(20)
	# Handelsfenster: leer, mit Angebot, mit Gegenvorschlag.
	gs._on_main_choice("trade")
	await _frames(20)
	await _shot("handel_leer")
	for cmd in [&"rb", &"up", &"left", &"left", &"left", &"up"]:
		_press(cmd)
	await _frames(20)
	await _shot("handel")
	var tp = gs._widget
	for o in [1, 2]:
		tp._answers[o] = {"give": tp.give(), "want": tp.want(), "reason": "braucht nichts davon",
			"counter": {"give": [1, 1, 0, 0, 0], "want": tp.want()} if o == 2 else {}}
	tp._open_counter(-1)
	tp._update()
	await _frames(20)
	await _shot("handel_gegenvorschlag")
	_press(&"back")
	await _frames(5)
	# Abwerfen bei einer 7.
	for r in Res.COUNT:
		g.players[0].res[r] = 3
	g.discard_queue = [0]
	g.discard_needed = {0: 7}
	g.return_phase = Game.Phase.MAIN
	g.phase = Game.Phase.DISCARD
	gs.revealed_for = 0
	gs._advance()
	await _frames(5)
	_press(&"accept")
	_press(&"up")
	_press(&"up")
	_press(&"right")
	_press(&"up")
	await _frames(20)
	await _shot("abwurf")
	# Überblendungen: Zugwechsel, Handelsangebot, Sieg (nur Anzeige). Abwurf-Leiste vorher schließen.
	gs._clear_interaction()
	var p0 = g.players[0]
	var p1 = g.players[1]
	gs.hud.show_overlay("%s ist am Zug" % p1.display_name(), "", "", p1.color(), p1.people_id)
	gs.hud.overlay_keys(gs._kind_for(), "A: weiter")
	await _frames(30)
	await _shot("zugwechsel")
	# Angebot an p1: bezahlbar (Annehmen frei), Maus über Ablehnen; dann nicht bezahlbar.
	var keep1: Array = p1.res.duplicate()
	p1.res = [0, 1, 2, 3, 1]
	gs.hud.show_offer(p0, p1, [1, 1, 0, 0, 0], [0, 0, 0, 2, 0], true, "keyboard")
	await _frames(36)
	await _shot("angebot_gleiten")
	await _frames(80)
	await _shot("angebot")
	var back_btn: Control = gs.hud._offer_buttons[&"back"]
	gs.hud.offer_hover(back_btn.get_global_rect().get_center())
	await _frames(10)
	await _shot("angebot_maus")
	p1.res = [0, 1, 2, 1, 0]
	gs.hud.show_offer(p0, p1, [0, 0, 0, 0, 2], [0, 0, 1, 2, 1], false, "xbox")
	await _frames(90)
	await _shot("angebot_knapp")
	p1.res = keep1
	var opts := {"humans": [0], "choices": ["rematch", "lobby", "menu"], "unlocked": ["FIRST_WIN", "FINISH_GAME", "FAST_WIN"]}
	var full := _simulate(g)
	g = full[0]
	opts.humans = [g.winner]
	gs.hud.show_victory(g, g.winner, "", full[1], opts)
	gs.hud.overlay_keys(gs._kind_for(), "Links/Rechts: wählen · A: bestätigen")
	await _frames(30)
	await _shot("sieg")
	opts.unlocked = []
	opts.humans = [(g.winner + 1) % 4]
	gs.hud.show_victory(g, g.winner, "", full[1], opts)
	gs.hud.overlay_keys(gs._kind_for(), "Links/Rechts: wählen · A: bestätigen")
	await _frames(30)
	await _shot("niederlage")
	# Partie gespeichert verlassen: Hauptmenü mit „Fortsetzen“, „Spiel laden“, Zuordnung beim Laden.
	print("ui_shots: speichern ", gs.save_now())
	_main._show_menu()
	await _frames(40)
	await _shot("hauptmenue_mit_stand")
	var menu = _main.get("_menu_layer").get_child(0)
	menu._on_main_choice("load")
	await _frames(30)
	await _shot("laden")
	_press(&"accept")
	await _frames(40)
	await _shot("laden_zuordnung")
	_clear_dir(OS.get_user_data_dir().path_join("ui_shots_saves"))
	get_tree().quit()


## Erfolge & Statistik (beide Seiten) und die Meldung beim Freischalten, mit Beispieldaten (nichts gespeichert).
func _achievement_shots() -> void:
	var SL = load("res://scripts/platform/steam.gd")
	var PS = load("res://scripts/core/player_stats.gd")
	for id in ["FINISH_GAME", "FIRST_WIN", "TUTORIAL", "WIN_BERGVOLK", "FIRST_CITY", "TRADE_PLAYERS", "STORM"]:
		SL.unlock(id)
	_main.toast.queue.clear()
	for r in [["bergvolk", true, 17], ["bergvolk", true, 14], ["bergvolk", false, 20], ["waldlaeufer", false, 19], ["handelsliga", true, 22]]:
		PS.record([r[0]], r[0] if r[1] else "", r[2])
	var menu = _main.get("_menu_layer").get_child(0)
	menu._show_achievements()
	await _frames(30)
	await _shot("erfolge")
	menu._widget.handle(&"right")
	await _frames(30)
	await _shot("statistik")
	_press(&"back")
	_press(&"back")
	SL.unlock("ABILITY")
	await _frames(40)
	await _shot("erfolg_meldung")
	SL.reset()
	PS.reset()


## Ganze Partie nur mit Bots (Völker wie in g) für die Siegtafel: [Spiel, Statistik].
func _simulate(g) -> Array:
	var s := Game.new()
	s.setup(Game.load_config("res://data/balance.json"), g.players.map(func(p): return p.people_id), 5)
	for i in 4:
		s.players[i].player_name = "Spieler 1" if i == 0 else "Computer"
	var st := {"rolls": range(13).map(func(_i): return 0), "gained": [0, 0, 0, 0], "vp": []}
	s.event.connect(func(kind, d):
		if kind == "rolled":
			st.rolls[int(d.sum)] += 1
		elif kind == "produced":
			for i in 4:
				st.gained[i] += Res.total(d.gains[i])
		elif kind in ["turn", "win"]:
			st.vp.append([s.turn_number] + range(4).map(func(i): return s.total_vp(i))))
	var b := Bot.new(5, Bot.load_weights())
	for i in 100000:
		if s.phase == Game.Phase.GAME_OVER:
			break
		b.step(s)
	return [s, st]


func _clear_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))


## Fenster auf --size bringen (randlos, damit Windows es nicht auf die Bildschirmgröße begrenzt).
func _apply_size() -> void:
	if _size == Vector2i.ZERO:
		return
	load("res://tools/shot_size.gd").apply(get_window(), _size)


## Hauptmenü-Seite öffnen, aufnehmen, mit „Zurück“ verlassen.
func _menu_page(id: String, shot_name: String, wait := 30) -> void:
	var menu = _main.get("_menu_layer").get_child(0)
	menu._on_main_choice(id)
	await _frames(wait)
	await _shot(shot_name)
	_press(&"back")
	await _frames(20)


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%s_%dx%d.png" % [_prefix, name, img.get_width(), img.get_height()])
	img.save_png(path)
	print("ui_shots: ", path)
	for f in TextFit.check(get_tree().root):
		_fit.append("%s | %s" % [name, f])
	var rep := FileAccess.open(_out.path_join("%s_textfit.txt" % _prefix), FileAccess.WRITE)
	rep.store_string("\n".join(_fit) + "\n")
