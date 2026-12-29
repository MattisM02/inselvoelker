extends Node
## Feste Knöpfe (Regel von Mattis): „Knöpfe sollen sich nicht bewegen, schon gar nicht durchs Hovern.“
## Für alle Bildschirme: Lage und Größe aller Bedienflächen vor und nach Hover, Fokuswechsel und Textänderung
## vergleichen – 0 px Abweichung. Texte (Labels) selbst dürfen sich ändern, ihre Kästen nicht verschieben.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const LobbyScript = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const TextFit = preload("res://tools/text_fit.gd")
const LayoutAudit = preload("res://tools/layout_audit.gd")
const WebEnv = preload("res://scripts/platform/web_env.gd")
const KB := -1
const TOL := 0.5

var router: Node
var passed := 0
var failed := 0


func _ready() -> void:
	var saves := TestSaves.isolate("layout_test_saves")
	router = get_tree().root.get_node("InputRouter")
	await test_options_fit()
	await test_join_keys_fit()
	await test_ui_scales_fit()
	await test_odd_screens()
	await test_workbench_low()
	await test_main_menu()
	await test_backdrop_parked()
	await test_frames()
	await test_menu_corner()
	await test_lobby()
	await test_game()
	TestSaves.clear(saves)
	print("LAYOUT_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - FEHLER: ", msg)
	return cond


func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


func press(cmd: StringName, device := KB) -> void:
	router.pressed.emit(device, cmd)
	router.released.emit(device, cmd)


func move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	router._input(ev)


func center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


## Lage aller sichtbaren Bedienflächen (alles außer Text und Tastenbildern) unter root: Knoten -> Rect.
func snap(root: Node) -> Dictionary:
	var out := {}
	_snap(root, out)
	return out


func _snap(n: Node, out: Dictionary) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Control and not (n is Label or n is RichTextLabel):
		var c := n as Control
		var t := c.get_global_transform_with_canvas()
		out[c] = Rect2(t.origin, c.size * t.get_scale())
	for ch in n.get_children():
		_snap(ch, out)


## Vergleicht zwei Schnappschüsse: gemeinsame Knoten müssen exakt gleich liegen.
func same(a: Dictionary, b: Dictionary, what: String) -> void:
	var moved: Array[String] = []
	for k in a:
		if not is_instance_valid(k) or not b.has(k):
			continue
		var ra: Rect2 = a[k]
		var rb: Rect2 = b[k]
		if absf(ra.position.x - rb.position.x) > TOL or absf(ra.position.y - rb.position.y) > TOL \
				or absf(ra.size.x - rb.size.x) > TOL or absf(ra.size.y - rb.size.y) > TOL:
			if moved.size() < 4:
				moved.append("%s %s -> %s" % [_name(k), str(ra), str(rb)])
			else:
				moved.append("…")
				break
	check(moved.is_empty(), "%s: Flächen verschoben: %s" % [what, "; ".join(moved)])


func _name(n: Node) -> String:
	var p := n.get_parent()
	var s := "%s(%s)" % [n.name, n.get_class()]
	if p != null:
		s = "%s/%s" % [p.name, s]
	if n.get_script() != null:
		s += "[" + str(n.get_script().resource_path.get_file()) + "]"
	return s


## Führt act aus und prüft, dass unter root nichts verrutscht.
func stable(root: Node, what: String, act: Callable) -> void:
	await frames(2)
	var a := snap(root)
	act.call()
	await frames(3)
	same(a, snap(root), what)


## Zeiger über jede Fläche der Liste fahren, danach zurück; Fokus mit den Richtungen durchschalten.
func hover_all(root: Node, items: Array, what: String) -> void:
	for i in items.size():
		if not is_instance_valid(items[i]):
			continue  # Zeile wurde inzwischen neu gebaut
		var c: Control = items[i]
		if c.is_visible_in_tree():
			await stable(root, "%s: Hover %d" % [what, i], func(): move(center(c)))
	await stable(root, "%s: Zeiger weg" % what, func(): move(Vector2(2, 2)))


func cycle(root: Node, cmds: Array, what: String) -> void:
	for cmd in cmds:
		await stable(root, "%s: %s" % [what, cmd], func(): press(cmd))


# --- Hauptmenü ----------------------------------------------------------------------

## Der 3D-Hintergrund des Menüs hält während einer Partie keine Zeichenpuffer in voller Größe, auch nicht, wenn
## sich dabei das Fenster ändert. Zurück im Menü hat er im selben Bild wieder die volle Größe.
func test_backdrop_parked() -> void:
	var b = load("res://scripts/ui/menu_backdrop.gd").new()
	add_child(b)
	await frames(2)
	var full: Vector2i = b._viewport.size
	check(full.x >= 320 and full.y >= 180, "Menü-Hintergrund in voller Größe (%s)" % full)
	b.set_active(false)
	check(b._viewport.size == b.PARKED_SIZE, "geparkt ohne große Zeichenpuffer (%s)" % b._viewport.size)
	b._resize()
	check(b._viewport.size == b.PARKED_SIZE, "geparkt: neue Fenstergröße ändert daran nichts (%s)" % b._viewport.size)
	b.set_active(true)
	check(b._viewport.size == full, "zurück im Menü wieder volle Größe (%s)" % b._viewport.size)
	b.queue_free()
	await frames(2)


func test_main_menu() -> void:
	MainMenu.force_dev = true  # Testpartie-Tafel mitprüfen
	var menu = MainMenu.new()
	menu.settings_path = ""
	add_child(menu)
	await frames(8)
	await hover_all(menu, menu._buttons, "Hauptmenü")
	await cycle(menu, [&"down", &"down", &"down", &"right", &"left", &"right", &"up", &"up", &"up", &"down"], "Hauptmenü Fokus")
	# Neues Spiel: Controller/Spieler ändern (Erklärungstext wechselt), nichts verrutscht.
	menu._index = MainMenu.items().map(func(it): return it.id).find("new")
	press(&"accept")
	await frames(10)
	# Modus-Karten: Fokus und Maus ändern nur Rahmen und Helligkeit, keine Karte rückt.
	if check(menu.page == "mode", "Modus-Karten offen"):
		await cycle(menu, [&"right", &"right", &"left", &"right", &"right"], "Modus-Karten")
		await hover_all(menu, menu._widget._cards, "Modus-Karten")
		menu._widget.select("classic")
		press(&"accept")
		await frames(10)
	if check(menu.page == "new", "Neues-Spiel-Tafel offen"):
		await cycle(menu, [&"up", &"right", &"right", &"right", &"up", &"right", &"right", &"left", &"down", &"right", &"down"], "Neues Spiel")
		await hover_all(menu, menu._widget._list.get_children(), "Neues Spiel")
		press(&"back")
		await frames(10)
	if menu.page == "mode":
		press(&"back")
		await frames(10)
	# Optionen: Werte ändern (Text wechselt) und Zeilen wechseln.
	var ids: Array = MainMenu.items().map(func(it): return it.id)
	menu._index = ids.find("options")
	press(&"accept")
	await frames(10)
	if check(menu.page == "options", "Optionen offen"):
		var o = menu._widget
		await cycle(menu, [&"right", &"right", &"left", &"down", &"right", &"left", &"down", &"right", &"down", &"right", &"left", &"down", &"right", &"up"], "Optionen")
		var rows: Array = o._list.get_children() if o.get("_list") != null else []
		await hover_all(menu, rows, "Optionen")
		press(&"back")
		await frames(10)
	menu._index = ids.find("test")
	press(&"accept")
	await frames(10)
	if check(menu.page == "test", "Testpartie-Einstellungen offen"):
		await cycle(menu, [&"right", &"left", &"down", &"right", &"right", &"down", &"right", &"down", &"left", &"up", &"up"], "Testpartie")
		# Namenseingabe: Buchstaben tippen (Text wächst), Tasten wechseln.
		var ts = menu._widget
		ts.values.mode = "bots"
		ts._index = ts.rows().find("name")
		ts._render()
		press(&"accept")
		await frames(6)
		if check(ts.is_naming(), "Namenseingabe offen"):
			await cycle(menu, [&"accept", &"right", &"accept", &"down", &"accept", &"right", &"right", &"accept", &"up", &"left"], "Namenseingabe")
			press(&"back")
			press(&"back")
			await frames(4)
		press(&"back")
		await frames(10)
	remove_child(menu)
	menu.free()
	MainMenu.force_dev = false


# --- Lobby -------------------------------------------------------------------------

## Gegenprobe zur Rahmenprüfung des Audits: Ein Text, der über seine Tafel oder deren innere Linie ragt, fällt auf.
func test_frames() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	add_child(vp)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", UITheme.kt("tafel"))
	panel.position = Vector2(200, 200)
	panel.size = Vector2(200, 60)
	vp.add_child(panel)
	var l := UITheme.label("Text", "body", UITheme.PARCHMENT)
	panel.add_child(l)
	for c in [["Text", Vector2(30, 15), 0], ["Text", Vector2(30, -20), 1], ["Text", Vector2(1, 15), 1], ["Ein viel zu langer Text für diese Tafel", Vector2(30, 15), 1]]:
		l.text = c[0]
		l.position = c[1]
		l.reset_size()
		await frames(2)
		var found: Array = LayoutAudit.check(vp).filter(func(f): return "Rahmen" in f)
		check(found.size() == c[2], "Rahmenprüfung „%s“ bei %s: %d Befunde (%s)" % [c[0], c[1], c[2], found])
	vp.queue_free()
	await frames(2)


## Ecke unten rechts im Menü (Versionsnummer, Speicherhinweis des Browsers), auch mit langer Versionsnummer: ganz im Bild,
## nichts überschneidet sich, auch nicht mit Knöpfen und Tastenhinweisen.
func test_menu_corner() -> void:
	var key := "application/config/version"
	var old = ProjectSettings.get_setting(key)
	var keep := UITheme.text_scale
	ProjectSettings.set_setting(key, "0.9.0 (Build 999)")
	WebEnv.force = 1
	WebEnv.private_window = true
	for scale in [1.0, 1.3]:
		UITheme.text_scale = scale
		for sz in [Vector2i(1280, 720), Vector2i(1024, 576), Vector2i(1024, 768), Vector2i(1720, 720)]:
			var vp := SubViewport.new()
			vp.size = sz
			add_child(vp)
			var menu = MainMenu.new()
			menu.settings_path = ""
			vp.add_child(menu)
			await frames(4)
			for page in ["main", "options", "credits"]:
				if page == "credits":
					menu._show_credits()
				elif page != "main":
					menu._on_main_choice(page)
				await frames(8)
				var tag := "Ecke %dx%d Schrift %.1f %s" % [sz.x, sz.y, scale, page]
				var v: Label = menu._version
				var n: Label = menu._storage_note
				var view := Rect2(Vector2.ZERO, Vector2(sz)).grow(-12.0)
				var spots: Array = [v] if page != "main" else [v, n]
				check(n.visible == (page == "main"), "%s: Speicherhinweis nur neben der Spalte" % tag)
				for l in spots:
					var r: Rect2 = l.get_global_rect()
					check(view.encloses(r) and r.size.x >= 1.0, "%s: %s im Rahmen des Bildes (%s)" % [tag, l.name, r])
					check(not r.intersects(menu._hints.get_global_rect()), "%s: %s nicht auf den Tastenhinweisen (%s)" % [tag, l.name, r])
					check(not r.intersects(menu._widget.get_global_rect()), "%s: %s nicht auf der Tafel (%s, %s)" % [tag, l.name, r, menu._widget.get_global_rect()])
				if page == "main":
					check(not v.get_global_rect().intersects(n.get_global_rect()), "%s: Version und Hinweis getrennt" % tag)
					var w := v.get_theme_font("font").get_string_size(v.text, HORIZONTAL_ALIGNMENT_LEFT, -1, v.get_theme_font_size("font_size")).x
					check(v.size.x >= w, "%s: Version ungekürzt (%.0f von %.0f)" % [tag, v.size.x, w])
			vp.queue_free()
			await frames(2)
	UITheme.text_scale = keep
	WebEnv.force = -1
	WebEnv.private_window = false
	ProjectSettings.set_setting(key, old)


func test_lobby() -> void:
	var lobby = LobbyScript.new()
	add_child(lobby)
	await frames(4)
	press(&"accept", 0)
	press(&"accept", 1)
	press(&"accept", KB)
	await frames(6)
	# Volk wechseln (Namen unterschiedlich lang), Bot hinzufügen, Brettgröße.
	for dev in [0, KB]:
		await cycle(lobby, [&"right", &"right", &"right", &"left", &"right"].map(func(c): return c), "Lobby Volk Gerät %d" % dev) if dev == KB else null
	await stable(lobby, "Lobby: Controller wechselt Volk", func(): press(&"right", 0))
	await stable(lobby, "Lobby: Controller wechselt Volk zurück", func(): press(&"left", 0))
	await stable(lobby, "Lobby: Controller 2 wechselt Volk", func(): press(&"right", 1))
	var cards: Array = []
	for c in lobby._cards:
		cards.append(c.panel)
		for k in ["arrow_l", "arrow_r"]:
			if c.has(k) and c[k] is Control:
				cards.append(c[k])
	await hover_all(lobby, cards, "Lobby")
	# Völker-Infos: Tafel über der Karte, blättern durch alle Völker (auch das längste), schließen.
	await stable(lobby, "Lobby: Völker-Infos auf", func(): press(&"y", 0))
	await cycle(lobby, [&"right", &"right", &"right", &"right", &"left"], "Lobby Völker-Infos")
	await stable(lobby, "Lobby: Völker-Infos zu", func(): press(&"back", 0))
	# Namenseingabe in der eigenen Karte, zwei gleichzeitig, auch bei 130 % Schrift: Nichts verschiebt sich, keine
	# andere Karte wird verdeckt, alle Tasten passen in die Karte.
	for scale in [1.0, 1.3]:
		UITheme.text_scale = scale
		await stable(lobby, "Lobby: Namenseingabe auf", func(): press(&"up", 0))
		await stable(lobby, "Lobby: zweite Namenseingabe auf", func(): press(&"up", KB))
		await cycle(lobby, [&"accept", &"right", &"accept", &"down", &"accept", &"down", &"down", &"right", &"accept"], "Lobby Namenseingabe")
		await stable(lobby, "Lobby: Meldung in der Eingabe", func(): lobby.name_entry(KB)._set_note("Dieser Name ist für Computergegner reserviert."))
		for e in [[0, lobby.name_entry(0)], [2, lobby.name_entry(KB)]]:
			var card: Rect2 = lobby._cards[e[0]].panel.get_global_rect()
			check(card.encloses(e[1].get_global_rect()), "Eingabe bleibt in ihrer Karte (Platz %d)" % (e[0] + 1))
			for line in e[1]._rows:
				for key in line:
					check(card.encloses(key.get_global_rect()) and key.size.x >= 28.0 and key.size.y >= 28.0, "Taste groß genug und in der Karte: %s" % key.get_global_rect())
		await stable(lobby, "Lobby: Namenseingabe zu", func(): lobby.close_name_entry(0))
		await stable(lobby, "Lobby: zweite Namenseingabe zu", func(): lobby.close_name_entry(KB))
	UITheme.text_scale = 1.0
	await stable(lobby, "Lobby: bereit", func(): press(&"accept", 0))
	await stable(lobby, "Lobby: nicht mehr bereit", func(): press(&"back", 0))
	# Die Fußzeile (Tasten unten) liegt ganz im Bild, auch bei 1280×720 mit drei belegten Plätzen.
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var foot: Control = lobby._footer.get_parent()
	check(foot.get_global_rect().end.y <= vp.y + TOL, "Lobby: Fußzeile im Bild (%.0f ≤ %.0f)" % [foot.get_global_rect().end.y, vp.y])
	check(lobby.get_child(0).get_combined_minimum_size().y <= vp.y + TOL, "Lobby: Inhalt passt in %d px Höhe" % int(vp.y))
	# Ein Hinweis („Controller getrennt“) ersetzt kurz die Tastenzeile und verschiebt nichts.
	await stable(lobby, "Lobby: Hinweis erscheint", func(): lobby._show_hint("Controller getrennt – Platz wurde frei."))
	await stable(lobby, "Lobby: Hinweis verschwindet", func(): lobby._show_hint(""))
	remove_child(lobby)
	lobby.free()
	await frames(2)


# --- Partie ------------------------------------------------------------------------

func test_game() -> void:
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([{"device": KB, "people": "handelsliga"}, {"device": 0, "people": "bergvolk"}, {"device": 1, "people": "waldlaeufer"}], {"start_roll": false}, 5)
	await frames(4)
	var g = gs.game
	g.setup_step = g.setup_order.size()
	g.active = 0
	g.turn_number = 3
	g.phase = Game.Phase.MAIN
	g.players[0].res = [3, 2, 1, 0, 4]
	gs.revealed_for = 0
	gs._advance()
	await frames(6)
	var bar = gs._widget
	if check(bar != null and bar.get("_row") != null, "Aktionsleiste offen"):
		await cycle(gs.hud, [&"right", &"right", &"right", &"right", &"right", &"right", &"right", &"right", &"left", &"left"], "Aktionsleiste Fokus")
		await hover_all(gs.hud, bar._row.get_children(), "Aktionsleiste")
		await stable(gs.hud, "Aktionsleiste: A auf gesperrte Aktion (Meldung)", func():
			bar.select("city")
			press(&"accept"))
	# Handelsfenster: Partner wechseln, Karten, gesperrter Hauptknopf, Gegenvorschlag.
	gs._player_trade_flow(0)
	await frames(4)
	await cycle(gs.hud, [&"lb", &"rb", &"rb", &"up", &"up", &"right", &"up", &"down", &"accept", &"left", &"left", &"up", &"lb", &"lb", &"up", &"down", &"rb"], "Handelsfenster")
	var tw = gs._widget
	await hover_all(gs.hud, tw._want_cards + tw._give_cards + tw._tiles + [tw._offer_btn, tw._back_btn, tw._x_btn], "Handelsfenster")
	await stable(gs.hud, "Handelsfenster: Gegenvorschlag erscheint", func():
		tw._answers[1] = {"give": tw.give(), "want": tw.want(), "reason": "", "counter": {"give": [2, 1, 0, 0, 1], "want": [0, 0, 1, 1, 0]}}
		tw._open_counter(-1)
		tw._update())
	var area: Vector2 = get_viewport().get_visible_rect().size
	check(tw.get_global_rect().end.x <= area.x + TOL and tw.get_global_rect().position.y >= 0.0, "Handelsfenster im Bild (%s)" % tw.get_global_rect())
	# Handelsangebot an die Tastatur: Hover über Annehmen/Ablehnen.
	g.active = 1
	g.players[1].res = [2, 0, 0, 0, 0]
	g.players[0].res = [0, 0, 1, 0, 0]
	if check(g.propose_trade(0, [1, 0, 0, 0, 0], [0, 0, 1, 0, 0]).ok, "Angebot gestellt"):
		gs.revealed_for = -1
		gs._advance()
		await frames(6)
		if check(gs.mode == "offer", "Angebot offen (%s)" % gs.mode):
			# Die Karten gleiten beim Öffnen einmal (1,1 s, siehe Hud._offer_side); erst danach messen.
			await get_tree().create_timer(1.3).timeout
			await hover_all(gs.hud, gs.hud._offer_buttons.values(), "Handelsangebot")
		g.respond_trade(false)
	g.active = 0
	gs.revealed_for = 0
	# Pause.
	gs._advance()
	await frames(4)
	press(&"start")
	await frames(6)
	if check(gs.is_paused(), "Pause offen"):
		await cycle(gs, [&"down", &"down", &"down", &"up", &"up"], "Pause")
		press(&"start")
		await frames(4)
	remove_child(gs)
	gs.free()
	await frames(2)


## Bildschirmtastatur „Online beitreten“: Jede Taste, das Code-Feld und die Tastenhinweise liegen ganz im Bild,
## bei vielen Bildgrößen (auch 1024×576 = 1280×720 mit UI-Größe 125 %, 4:3, sehr klein) und Textgröße 100/130 %.
func test_join_keys_fit() -> void:
	const UITheme = preload("res://scripts/ui/ui_theme.gd")
	var keep := UITheme.text_scale
	for scale in [1.0, 1.3]:
		UITheme.text_scale = scale
		for sz in [Vector2i(1280, 720), Vector2i(1024, 576), Vector2i(1093, 614), Vector2i(1366, 768), Vector2i(1600, 900),
				Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1024, 768), Vector2i(800, 450)]:
			var vp := SubViewport.new()
			vp.size = sz
			add_child(vp)
			var menu = MainMenu.new()
			menu.settings_path = ""
			vp.add_child(menu)
			await frames(4)
			menu.show_join("K7P")
			await frames(30)
			var e = menu._widget
			var view := Rect2(Vector2.ZERO, Vector2(sz))
			var cut: Array = []
			var keys := 0
			for line in e._rows:
				for b in line:
					keys += 1
					if not view.encloses(b.get_global_rect()):
						cut.append(b.get_child(0).text)
			var tag := "%dx%d Schrift %.1f" % [sz.x, sz.y, scale]
			check(keys == 40, "Code-Tastatur %s: 40 Tasten (%d)" % [tag, keys])
			check(cut.is_empty(), "Code-Tastatur %s: alle Tasten ganz im Bild %s" % [tag, cut])
			check(view.encloses(e._text_l.get_global_rect()), "Code-Tastatur %s: Code-Feld im Bild" % tag)
			check(view.encloses(e.get_global_rect()), "Code-Tastatur %s: Tafel im Bild" % tag)
			# Kleinste einstellbare Fläche ist 1024×576; darunter prüfen wir nur Tasten und Tafel.
			if sz.x >= 1024:
				check(view.encloses(menu._hints.get_global_rect()), "Code-Tastatur %s: Tastenhinweise im Bild" % tag)
			check(not e.get_global_rect().intersects(menu._hints.get_global_rect()), "Code-Tastatur %s: Hinweise nicht verdeckt" % tag)
			vp.queue_free()
			await frames(2)
	UITheme.text_scale = keep


## UI-Größe 90/100/110/125 % ergibt logisch 1422×800, 1280×720, 1164×655 und 1024×576 (canvas_items skaliert schon
## auf 1280×720). Bei jeder Größe liegt jeder Text jedes Bildschirms ganz im Bild und nirgends abgeschnitten:
## Hauptmenü und seine Seiten, Lobby mit vier Plätzen, Spiel mit Aktionsleiste, Handel, Entwicklungskarten, Siegtafel.
func test_ui_scales_fit() -> void:
	for pct in [90, 100, 110, 125]:
		var sz := Vector2i(roundi(1280.0 * 100.0 / pct), roundi(720.0 * 100.0 / pct))
		var tag := "UI %d %% (%dx%d)" % [pct, sz.x, sz.y]
		# Hauptmenü und Seiten.
		var vp := SubViewport.new()
		vp.size = sz
		add_child(vp)
		var menu = MainMenu.new()
		menu.settings_path = ""
		vp.add_child(menu)
		await frames(4)
		await _fits(vp, menu, tag + " Hauptmenü")
		for page in ["new", "options"]:
			menu._on_main_choice(page)
			await _fits(vp, menu, "%s %s" % [tag, page])
		menu._show_credits()
		await _fits(vp, menu, tag + " Mitwirkende")
		menu._show_achievements()
		await _fits(vp, menu, tag + " Erfolge")
		menu._widget.handle(&"right")
		await _fits(vp, menu, tag + " Statistik")
		menu._show_load()
		await _fits(vp, menu, tag + " Laden")
		vp.queue_free()
		await frames(2)
		# Pause, „Regeln kurz“: beide Sprachen, normale und große Schrift.
		for lang in ["de", "en"]:
			for big in [1.0, 1.3]:
				TranslationServer.set_locale(lang)
				UITheme.text_scale = big
				vp = SubViewport.new()
				vp.size = sz
				add_child(vp)
				var pm = load("res://scripts/ui/pause_menu.gd").new()
				vp.add_child(pm)
				pm.cfg = Game.load_config("res://data/balance.json", "")
				pm.show_rules()
				await frames(4)
				await _fits(vp, pm, "%s Regeln kurz %s, Schrift %d %%" % [tag, lang, roundi(big * 100)])
				vp.queue_free()
		TranslationServer.set_locale("de")
		UITheme.text_scale = 1.0
		# Lobby mit vier Plätzen.
		vp = SubViewport.new()
		vp.size = sz
		add_child(vp)
		var lobby = LobbyScript.new()
		vp.add_child(lobby)
		await frames(4)
		for d in [0, 1, 2, KB]:
			press(&"accept", d)
		await _fits(vp, lobby, tag + " Lobby")
		vp.queue_free()
		await frames(2)
		# Spiel: Aktionsleiste, Handel, Entwicklungskarten, Siegtafel.
		vp = SubViewport.new()
		vp.size = sz
		vp.own_world_3d = true
		add_child(vp)
		var gs = GameScreen.new()
		vp.add_child(gs)
		gs.start([{"device": KB, "people": "handelsliga"}, {"device": 0, "people": "bergvolk"},
			{"device": 1, "people": "waldlaeufer"}, {"device": 2, "people": "seefahrerbund"}], {"start_roll": false}, 5)
		await frames(4)
		var g = gs.game
		g.setup_step = g.setup_order.size()
		g.active = 0
		g.turn_number = 3
		g.phase = Game.Phase.MAIN
		g.players[0].res = [3, 2, 1, 0, 4]
		gs.revealed_for = 0
		gs._advance()
		await _fits(vp, gs, tag + " Aktionsleiste")
		gs._player_trade_flow(0)
		await _fits(vp, gs, tag + " Handel")
		g.players[0].dev_cards = [{"type": "guard", "turn": 0}, {"type": "road_building", "turn": 0}, {"type": "victory_point", "turn": 0}]
		gs._play_dev_flow(0)
		await _fits(vp, gs, tag + " Entwicklungskarten")
		var stats := {"rolls": range(13).map(func(i): return 7 - absi(7 - i)), "gained": [40, 30, 20, 10],
			"vp": [[1, 2, 2, 2, 2], [10, 6, 8, 9, 7], [20, 10, 9, 9, 8]]}
		gs.hud.show_victory(g, 0, "", stats, {"humans": [0], "choices": ["rematch", "lobby", "menu"], "unlocked": ["FIRST_WIN", "FINISH_GAME", "FAST_WIN"]})
		gs.hud.overlay_keys("keyboard", "Links/Rechts: wählen · A: bestätigen")
		await _fits(vp, gs, tag + " Siegtafel")
		vp.queue_free()
		await frames(2)


## Ungewöhnliche Bildschirme als logische Bildgröße (canvas_items skaliert auf 720 Zeilen bzw. 1280 Spalten):
## 21:9 (2560×1080, 3440×1440), 32:9 (5120×1440), 16:10 (1280×800, 1920×1200), 4:3 (1024×768), dazu dieselben mit
## UI-Größe 125 %. Über 16:9 steht die Oberfläche mittig in 16:9 (UITheme.hud_inset), die Insel in derselben Lage
## wie bei 16:9; nichts liegt außerhalb des Bildes, Hand und Leiste, Spielertafeln und Protokoll überlappen nicht.
func test_odd_screens() -> void:
	var ref_center := -1.0
	# Dazu Handy quer (T3): ohne Finger 100 %, mit Finger 125 % und Schrift 115 % (TouchScale).
	var shots := [[1280, 720], [2560, 1080], [3440, 1440], [5120, 1440], [1280, 800], [1920, 1200], [1024, 768],
		[844, 390], [932, 430], [740, 360]]
	var keep_text := UITheme.text_scale
	for pct in [100, 125]:
		for s in shots:
			var k: float = minf(s[0] / 1280.0, s[1] / 720.0) * pct / 100.0
			var sz := Vector2i(floori(float(s[0]) / k), floori(float(s[1]) / k))
			var phone: bool = s[1] < 500 and pct == 125
			UITheme.text_scale = 1.15 if phone else keep_text
			var tag := "%dx%d UI %d %%%s (%dx%d)" % [s[0], s[1], pct, " Finger" if phone else "", sz.x, sz.y]
			var vp := SubViewport.new()
			vp.size = sz
			vp.own_world_3d = true
			add_child(vp)
			var gs = GameScreen.new()
			vp.add_child(gs)
			gs.start([{"device": KB, "people": "handelsliga"}, {"device": 0, "people": "bergvolk"},
				{"device": 1, "people": "waldlaeufer"}, {"device": 2, "people": "seefahrerbund"}], {"start_roll": false}, 5)
			await frames(4)
			var g = gs.game
			g.setup_step = g.setup_order.size()
			g.active = 0
			g.turn_number = 3
			g.phase = Game.Phase.MAIN
			gs.revealed_for = 0
			gs._advance()
			await frames(8)
			var view := Rect2(Vector2.ZERO, Vector2(sz))
			var inset := UITheme.hud_inset(Vector2(sz))
			var ui := Rect2(inset, 0.0, sz.x - 2.0 * inset, sz.y)
			check(ui.size.x <= maxf(sz.y * UITheme.HUD_MAX_ASPECT, UITheme.HUD_MIN_W) + 1.0, "%s: Oberfläche höchstens 16:9 breit (%.0f)" % [tag, ui.size.x])
			var hud = gs.hud
			var parts := {"Spielertafel 1": hud.player_rect(0), "Spielertafel 4": hud.player_rect(3),
				"Protokoll": hud._log_panel.get_global_rect(), "Hand": hud._hand_panel.get_global_rect(),
				"Aktionsleiste": gs._widget._row.get_global_rect(), "Tastenhinweise": hud._hint_row.get_global_rect()}
			for p in parts:
				check(ui.grow(TOL).encloses(parts[p]), "%s: %s im Bild und in der Oberfläche (%s)" % [tag, p, parts[p]])
			check(not parts["Hand"].intersects(parts["Aktionsleiste"]), "%s: Hand und Aktionsleiste getrennt" % tag)
			check(not parts["Spielertafel 1"].intersects(parts["Protokoll"]), "%s: Spielertafeln und Protokoll getrennt" % tag)
			check(not parts["Spielertafel 4"].intersects(parts["Hand"]), "%s: letzte Spielertafel über der Hand" % tag)
			# Insel: Mitte der freien Fläche relativ zur Oberfläche wie bei 1280×720.
			var c: float = gs.view._dice_center_px.x - inset
			if ref_center < 0.0:
				ref_center = c
			elif pct == 100:
				check(absf(c - ref_center) <= 2.0, "%s: Insel mittig wie bei 16:9 (%.0f statt %.0f)" % [tag, c, ref_center])
			# Brett-Ziele treffen: Bildpunkt eines Felds zeigt wieder auf dasselbe Feld.
			var hc: Vector2 = gs.view.screen_pos("hex", 9)
			check(view.has_point(hc), "%s: Mittelfeld im Bild (%s)" % [tag, hc])
			await _fits(vp, gs, tag + " Spiel")
			gs._player_trade_flow(0)
			await frames(6)
			var tw = gs._widget
			check(tw != null and view.encloses(tw.get_global_rect()), "%s: Handelsfenster im Bild" % tag)
			await _fits(vp, gs, tag + " Handel")
			vp.queue_free()
			await frames(2)
			# Hauptmenü und Lobby.
			vp = SubViewport.new()
			vp.size = sz
			add_child(vp)
			var menu = MainMenu.new()
			menu.settings_path = ""
			vp.add_child(menu)
			await frames(4)
			await _fits(vp, menu, tag + " Hauptmenü")
			vp.queue_free()
			await frames(2)
			vp = SubViewport.new()
			vp.size = sz
			add_child(vp)
			var lobby = LobbyScript.new()
			vp.add_child(lobby)
			await frames(4)
			for d in [0, 1, 2, KB]:
				press(&"accept", d)
			await _fits(vp, lobby, tag + " Lobby")
			vp.queue_free()
			await frames(2)
	UITheme.text_scale = keep_text


func _fits(vp: SubViewport, root: Node, what: String) -> void:
	await frames(8)
	var bad := TextFit.check(root)
	check(bad.is_empty(), "%s: alles im Bild %s" % [what, bad.slice(0, 3)])


## Archipel-Werkbank (gezeichnete Tafel für 1280×720): bei 576 Zeilen (UI-Größe 125 %, Handy mit Finger) ganz im
## Bild statt oben abgeschnitten; bei 720 Zeilen an der alten Stelle.
func test_workbench_low() -> void:
	const AWorkbench = preload("res://scripts/archipel/a_workbench.gd")
	for sz in [Vector2i(1280, 720), Vector2i(1246, 576), Vector2i(1184, 576), Vector2i(1024, 576)]:
		var vp := SubViewport.new()
		vp.size = sz
		add_child(vp)
		var w = AWorkbench.new()
		vp.add_child(w)
		await frames(3)
		var o: Vector2 = w._origin()
		var panel := Rect2(w.to_canvas(AWorkbench.PANEL.position), AWorkbench.PANEL.size * w.scale.x)
		check(Rect2(Vector2.ZERO, Vector2(sz)).encloses(panel), "Werkbank %dx%d ganz im Bild (%s)" % [sz.x, sz.y, panel])
		# Der Schleier deckt immer das ganze Bild, auch verkleinert.
		check((w.size * w.scale.x).is_equal_approx(Vector2(sz)), "Werkbank %dx%d: Schleier über das ganze Bild (%s)" % [sz.x, sz.y, w.size * w.scale.x])
		if sz.x >= 1184:
			eq_v(w.scale, Vector2.ONE, "Werkbank %dx%d in voller Größe" % [sz.x, sz.y])
		else:
			check(w.scale.x < 1.0 and panel.position.x >= 12.0 - 0.5, "Werkbank %dx%d auf den freien Platz verkleinert (%.3f)" % [sz.x, sz.y, w.scale.x])
			# Zeiger trifft auch verkleinert die richtige Karte und den richtigen Knopf.
			check(w.hover(w.to_canvas(w._button_rect(1).get_center())) == &"back", "Werkbank %dx%d: Zeiger auf Fertig" % [sz.x, sz.y])
		if sz == Vector2i(1280, 720):
			eq_v(o, Vector2.ZERO, "Werkbank 1280×720 an der alten Stelle")
		vp.queue_free()
		await frames(1)


func eq_v(a: Vector2, b: Vector2, msg: String) -> void:
	check(a.is_equal_approx(b), "%s (erwartet %s, ist %s)" % [msg, b, a])


## Alle Optionsseiten passen mit Fußzeile ins Bild, die gewählte Zeile ist immer ganz zu sehen und kein Text
## ragt über den Rahmen. Nur im Szenenbaum aussagekräftig: Erst dort gelten Schrift und Bildhöhe.
func test_options_fit() -> void:
	const OptionsList = preload("res://scripts/ui/options_list.gd")
	const UITheme = preload("res://scripts/ui/ui_theme.gd")
	var keep := UITheme.text_scale
	for scale in [1.0, 1.3]:
		UITheme.text_scale = scale
		for h in [576, 720, 800]:
			var vp := SubViewport.new()
			vp.size = Vector2i(1280, h)
			add_child(vp)
			var o = OptionsList.new()
			o.theme = UITheme.make_theme()
			o.save_path = ""
			o.show_credits = true
			o.setup({})
			vp.add_child(o)
			for p in ["main", "keys"]:
				o._open_page(p)
				for k in o.rows.size():
					o._index = k
					o._render()
					await frames(1)
					if p == "main" and o.rows[k] == "back":
						# „Zurück“ steht seit 25.12.2026 bei den Bereichen (Spalte oder Leiste), nicht in der Liste.
						check(o._back_at >= 0 and o._cats.get_child_count() > o._back_at, "main: „Zurück“ steht bei den Bereichen")
					else:
						check(k >= o._first and k < o._first + o._list.get_child_count(), "%s: Zeile %d sichtbar" % [p, k])
					var need: Vector2 = o.get_combined_minimum_size()
					check(need.y + OptionsList.OUTER_SPACE <= h, "%s bei %d Zeilen, Schrift %.1f: passt (%.0f)" % [p, h, scale, need.y + OptionsList.OUTER_SPACE])
					check(need.x <= o.custom_minimum_size.x, "%s: kein Text ragt über den Rahmen (%.0f)" % [p, need.x])
			vp.queue_free()
			await frames(1)
	UITheme.text_scale = keep
