extends Node
## Ganze Partie nur mit der Maus: Hauptmenü → Testpartie → Sieg, jeder Schritt als echter Mausklick
## (Input.parse_input_event, also über Fenster, Viewport und InputRouter wie beim Spieler).
## Start (immer ohne Ton):
##   Godot --audio-driver Dummy --screen 1 --path . --resolution 1920x1080 res://tools/maus_partie.tscn --
##     --out=<ordner> [--brett=0|1|2] [--seed=N] [--speed=1.0]
## Ausgabe: „MAUS_PARTIE OK: …“ oder „MAUS_PARTIE FEHLER: …“; Hänger (Eingabe des Menschen ohne Wirkung)
## werden mit Bild gemeldet und zählen als Fehler.

const Game = preload("res://scripts/core/game.gd")
const P = Game.Phase
const Res = preload("res://scripts/core/res.gd")

var _out := "user://maus_partie"
var _board := 0
var _seed := 5
var _speed := 1.0
var _main: Node
var _gs
var _shots := {}
var _errors: Array = []
var _clicks := 0
var _turn_actions := 0
var _turn_seen := -1
var _own_turns := 0
var _traded_turn := -1
## Was der Mensch per Klick ausgelöst hat (Aktions-Kennung → Anzahl), für die Ausgabe.
var _did := {}
var _last_sig := ""
var _same_since := 0
var _tag := ""


## Echte Tasten (nicht vom Treiber): würden die Partie verfälschen, deshalb melden.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		print("MAUS_PARTIE Hinweis: echte Taste %s ins Fenster" % OS.get_keycode_string(event.keycode))


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--brett="):  # nicht --board: das liest game.gd als Brett-Preset
			_board = int(v)
		elif a.begins_with("--seed="):
			_seed = int(v)
		elif a.begins_with("--speed="):
			_speed = float(v)
	DirAccess.make_dir_recursive_absolute(_out)
	var sz := DisplayServer.window_get_size()
	_tag = "maus_%dx%d_b%d" % [sz.x, sz.y, _board]
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Spielpixel (Viewport, 1280×720-Basis) → Fensterpixel: Ereignisse kommen wie echte Mausereignisse vom Fenster.
func _win(pos: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * pos


func move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _win(pos)
	ev.global_position = _win(pos)
	Input.parse_input_event(ev)


func click(pos: Vector2, right := false) -> void:
	move(pos)
	await frames(2)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		ev.position = _win(pos)
		ev.global_position = _win(pos)
		ev.pressed = down
		Input.parse_input_event(ev)
		await frames(1)
	_clicks += 1
	await frames(3)


func center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


func _shot(name: String, limit := 1) -> void:
	var n := int(_shots.get(name, 0))
	if n >= limit:
		return
	_shots[name] = n + 1
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_out.path_join("%s_%s%s.png" % [_tag, name, "" if n == 0 else "_%d" % n]))


func _fail(msg: String) -> void:
	_errors.append(msg)
	print("MAUS_PARTIE Befund: ", msg)
	await _shot("befund_%d" % _errors.size())


func _run() -> void:
	# „Testpartie“ steht nur im Entwicklermodus im Hauptmenü (sonst träfe der Klick „Spiel beenden“).
	load("res://scripts/ui/main_menu.gd").force_dev = true
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = _seed
	_main.settings_path = ""
	add_child(_main)
	for i in 600:
		if _main.screen() == "menu":
			break
		await frames(1)
	await frames(30)
	var menu = _main.get("_menu_layer").get_child(0)
	var MainMenu = load("res://scripts/ui/main_menu.gd")
	var ids: Array = MainMenu.items().map(func(it): return it.id)
	var tb: Control = menu._buttons[ids.find("test")]
	await click(center(tb))
	for i in 60:
		if menu.page == "test":
			break
		await frames(1)
	if menu.page != "test":
		await _shot("menue_klick")
		_finish("FEHLER: Klick auf „Testpartie“ öffnet die Seite nicht (page=%s, index=%d)" % [menu.page, menu._index])
		return
	var page = menu._widget
	var rows: Array = page.rows()
	# Brettgröße: Klick rechts auf den Wert.
	var bi := rows.find("board")
	for k in _board:
		var row: Control = page._list.get_child(bi)
		var r := row.get_global_rect()
		await click(Vector2(r.end.x - 30.0, r.get_center().y))
	await frames(5)
	await _shot("testpartie_seite")
	rows = page.rows()
	await click(center(page._list.get_child(rows.find("start"))))
	for i in 600:
		if _main.screen() == "game":
			break
		await frames(1)
	if _main.screen() != "game":
		_finish("FEHLER: Partie startet nicht per Klick")
		return
	_gs = _main.get("_game")
	Engine.time_scale = _speed
	var frame := 0
	while _gs.game.phase != P.GAME_OVER and frame < 200000:
		frame += 1
		await frames(1)
		await _step()
	await frames(60)
	await _shot("spielende")
	# Spielende: ein Klick bestätigt (Mensch an der Tastatur/Maus).
	Engine.time_scale = 1.0
	var g = _gs.game
	var msg := "OK: Sieger %s nach %d Zügen, %d Klicks, %d Befunde; Mensch %d SP, Aktionen %s" % [g.players[g.winner].display_name() if g.winner >= 0 else "-", g.turn_number, _clicks, _errors.size(), g.total_vp(0), _did]
	if g.phase != P.GAME_OVER:
		msg = "FEHLER: Partie nicht beendet"
	elif not _errors.is_empty():
		msg = "FEHLER: " + msg
	_finish(msg)


func _mine() -> bool:
	return _gs.mode_player >= 0 and not _gs.is_ai(_gs.mode_player)


## Hängt die Eingabe des Menschen? Gleicher Zustand über 6 s, obwohl er dran ist. Ein neues Fenster und jede Karte
## im Handelsfenster zählen als Wirkung. Die 6 s gelten bei jedem --speed: Der Mensch klickt nicht schneller.
func _watch() -> bool:
	var g = _gs.game
	var w = _gs._widget if is_instance_valid(_gs._widget) else null
	var inner := ""
	if w != null:
		inner = str(w.get_instance_id())
		if w.get_script().resource_path.get_file() == "trade_panel.gd":
			inner += str(w.give()) + str(w.want()) + str(w.target)
	var sig := "%s|%d|%d|%d|%d|%s" % [_gs.mode, g.phase, g.active, g.turn_number, _clicks / 6, inner]
	if sig != _last_sig:
		_last_sig = sig
		_same_since = Time.get_ticks_msec()
		return false
	if _mine() and Time.get_ticks_msec() - _same_since > 6000 and _gs.mode in ["board", "widget", "offer", "cover"]:
		_same_since = Time.get_ticks_msec()
		return true
	return false


var _beat := 0


func _step() -> void:
	var g = _gs.game
	if Time.get_ticks_msec() - _beat > 30000:
		_beat = Time.get_ticks_msec()
		var wcls := ""
		if is_instance_valid(_gs._widget):
			wcls = _gs._widget.get_script().resource_path.get_file()
		print("MAUS_PARTIE Stand: Zug %d mode=%s phase=%s aktiv=%d dran=%d widget=%s Klicks %d" % [g.turn_number, _gs.mode, P.keys()[g.phase], g.active, _gs.mode_player, wcls, _clicks])
	if g.turn_number != _turn_seen:
		_turn_seen = g.turn_number
		_turn_actions = 0
		if _mine() and g.active == _gs.mode_player:
			_own_turns += 1
	if _watch():
		await _fail("Klick ohne Wirkung: mode=%s phase=%s" % [_gs.mode, P.keys()[g.phase]])
		# Weiter per Rechtsklick (Zurück), damit die Partie nicht steht.
		await _back()
		return
	if _turn_actions == 80:
		_turn_actions += 1
		await _fail("80 Klicks in einem Zug ohne Zugende (Schleife?): mode=%s" % _gs.mode)
	if _turn_actions > 80:
		await _back()
		return
	var anywhere := Vector2(_gs.get_viewport().get_visible_rect().size.x * 0.5, 200)
	match _gs.mode:
		"gameover":
			await click(anywhere if _gs.in_finale() or not is_instance_valid(_gs._victory) else center(_gs._victory.buttons[-1]))
		"intro", "start_wait":
			await click(anywhere)
		"cover", "rolling", "summary":
			if _mine():
				await _shot(_gs.mode)
				await click(anywhere)
		"yielding":
			if _mine() and _gs.fx.yield_seq.table_open():
				await frames(int(40 * _speed))
				await click(anywhere)
		"offer":
			if _mine():
				await _shot("angebot")
				var b = _gs.hud._offer_buttons.get(&"back")
				if b != null and is_instance_valid(b):
					await click(center(b))
				else:
					await click(anywhere, true)
		"debug":
			await _fail("Testhilfen offen (Gerät %d) – nur per Taste X/F8 erreichbar, nicht per Maus" % int(_gs._debug_device))
			await _back()
		"board":
			if _mine():
				await _board_click()
		"widget":
			if _mine():
				await _widget_click()


func _board_click() -> void:
	var ids: Array = _gs._board_ids
	if ids.is_empty():
		return
	var view = _gs.view
	var kind: String = _gs._board_kind
	# Feld mit dem besten Ertrag wie ein Mensch: hier einfach ein gültiger Platz, wechselnd.
	var order := ids.duplicate()
	order.shuffle()
	for id in order:
		var pos := _target_px(view, kind, int(id))
		if pos != Vector2.INF:
			await _shot("brett_" + kind)
			await click(pos)
			return
	await _fail("kein gültiger %s-Platz per Maus erreichbar (%d Plätze)" % [kind, ids.size()])
	await _back()


## Bildpunkt, an dem ein Klick genau dieses Ziel trifft (und nicht auf Oberfläche liegt), sonst INF.
func _target_px(view, kind: String, id: int) -> Vector2:
	var base: Vector2 = view.screen_pos(kind, id)
	var hud = _gs.hud
	for r in [0.0, 6.0, 12.0, 20.0]:
		for k in (1 if r == 0.0 else 8):
			var p: Vector2 = base + Vector2.from_angle(TAU * k / 8.0) * r
			if view.target_at(p) != id:
				continue
			if hud.log_rect().has_point(p) or _over_ui(p):
				continue
			return p
	return Vector2.INF


## Liegt p unter einer sichtbaren Tafel der Oberfläche (Spielerleiste, Hand, Aktionsleiste)?
func _over_ui(p: Vector2) -> bool:
	var hud = _gs.hud
	for n in ["_hand_panel", "_bar_area", "_action_area"]:
		var c = hud.get(n)
		if c is Control and c.is_visible_in_tree():
			for ch in c.get_children():
				if ch is Control and ch.is_visible_in_tree() and ch.get_global_rect().has_point(p):
					return true
			if n == "_hand_panel" and c.get_global_rect().has_point(p):
				return true
	if p.x < 330.0:  # Spielerspalte
		return true
	return false


func _widget_click() -> void:
	var w = _gs._widget
	if not is_instance_valid(w):
		return
	await frames(2)
	var cls: String = w.get_script().resource_path.get_file()
	match cls:
		"action_bar.gd":
			await _bar(w)
		"menu_list.gd":
			await _menu(w)
		"res_picker.gd":
			await _picker(w)
		"trade_panel.gd":
			await _trade(w)
		"steal_fan.gd":
			await _steal(w)
		_:
			await _back()


func _bar(w) -> void:
	_turn_actions += 1
	var items: Array = w._items
	var want := "end"
	var g = _gs.game
	if _turn_actions <= 6:
		for id in ["city", "settlement", "dev", "play", "ability", "road", "trade_menu"]:
			var i := _find(items, id)
			if i < 0 or not items[i].get("enabled", true):
				continue
			if id == "trade_menu" and _traded_turn == g.turn_number:
				continue
			if id == "trade_menu":
				_traded_turn = g.turn_number
			want = id
			break
	var idx := _find(items, want)
	if OS.get_cmdline_user_args().has("--debug"):
		print("MAUS dbg turn=%d acts=%d want=%s enabled=%s" % [g.turn_number, _turn_actions, want, items.filter(func(it): return it.get("enabled", true)).map(func(it): return it.id)])
	_did[want] = int(_did.get(want, 0)) + 1
	await _shot("leiste", 3)
	await frames(3)
	var row: Control = w._row
	await click(center(row.get_child(idx)))


func _find(items: Array, id: String) -> int:
	for i in items.size():
		if str(items[i].get("id", "")) == id:
			return i
	return -1


func _menu(w) -> void:
	_turn_actions += 1
	await _shot("menue_liste", 3)
	if _turn_actions > 10:
		await _back()
		return
	for i in w._items.size():
		if w._items[i].get("enabled", true):
			await click(center(w._list.get_child(i)))
			return
	await _back()


func _picker(w) -> void:
	_turn_actions += 1
	await _shot("rohstoffwahl", 3)
	if w.mode == "single":
		for i in 5:
			if w._enabled[i]:
				await click(center(w._row.get_child(i)))
				return
		await _back()
		return
	if w._valid():
		# Freie Stelle der Tafel (Überschrift) bestätigt.
		# Bildpunkte über die Canvas-Transformation wie center(): Die Oberfläche kann skaliert sein.
		await click(w.get_global_transform_with_canvas() * Vector2(w.size.x * 0.5, 14))
		return
	if _turn_actions > 30:
		await _back()
		return
	for i in 5:
		if int(w._counts[i]) < int(w._max[i]) and (w._required < 0 or Res.total(w._counts) < w._required):
			await click(center(w._row.get_child(i)))
			return
	await _back()


var _trade_panel := 0
var _trade_skip := {}


## Handelsfenster: je eine Karte geben und wünschen, anbieten; nach einer Absage Gegenvorschlag oder Zurück.
func _trade(w) -> void:
	_turn_actions += 1
	await _shot("handelsfenster", 3)
	if not w.counter().is_empty():
		await click(center(w._x_btn))
		return
	# Reicht ein Rohstoff nicht für den Kurs (Klick zeigt „Dafür brauchst du 3 …“), nimmt der Mensch den nächsten.
	if _trade_panel != w.get_instance_id():
		_trade_panel = w.get_instance_id()
		_trade_skip.clear()
	for r in 5:
		if Res.total(w.give()) == 0 and int(w._hand[r]) > 0 and not _trade_skip.has(r):
			await click(center(w._give_cards[r]))
			if is_instance_valid(w) and Res.total(w.give()) == 0:
				_trade_skip[r] = true
			return
	for r in 5:
		if Res.total(w.want()) == 0 and int(w._cap(w.target)[r]) > 0 and w.net[r] == 0:
			await click(center(w._want_cards[r]))
			return
	await click(center(w._offer_btn if w.can_offer() else w._back_btn))


## Klau-Fächer (K-05): eine Karte anklicken zieht sie heraus. Ohne Klick auf eine Karte geht es nicht weiter
## (Zurück ist meist nicht erlaubt).
func _steal(w) -> void:
	_turn_actions += 1
	var s = w.show_layer
	if s.busy() or s._cards.is_empty():
		await frames(10)
		return
	await _shot("klau_faecher", 3)
	var c: Dictionary = s._cards[s._cards.size() / 2]
	await click(s._stage.global_position + c.pos)


## Rechtsklick auf eine freie Stelle = Zurück (auf einem Rohstoff hieße Rechtsklick „−1“).
func _back() -> void:
	await click(Vector2(5, 5), true)


func _finish(msg: String) -> void:
	print("MAUS_PARTIE %s" % msg)
	for e in _errors:
		print("  - ", e)
	get_tree().quit(0 if msg.begins_with("OK") else 1)
