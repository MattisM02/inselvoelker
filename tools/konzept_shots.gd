extends Node
## Bilder zum Spielkonzept vom 22.12. aus der echten Partie (Heimatfeld mit Werkstätten und Monument, Feldstufen,
## Feldbesitz, größere Mitte, Seeweg als Bauaktion); braucht ein Fenster:
##   godot --path . --resolution 1920x1080 --audio-driver Dummy --screen 1 res://tools/konzept_shots.tscn -- --out=../entwuerfe/crs_2212/einbau
## --players=2|3|4 wählt die Spielerzahl (Vorgabe 4).

const AGame = preload("res://scripts/archipel/a_game.gd")

var _out := "entwuerfe"
var _players := 4
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--players="):
			_players = clampi(int(a.trim_prefix("--players=")), 2, 4)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://konzept_shots_saves"
	add_child(_main)
	await _frames(30)
	var seats := [
		{"device": InputRouter.KEYBOARD, "people": "bergvolk", "bot": false, "name": "Mattis"},
		{"device": -10, "people": "handelsliga", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"},
	].slice(0, _players)
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	await _frames(90)
	var screen = _main._game
	screen.bot_delay = 0.0
	var g: AGame = screen.game
	var tag := "" if _players == 4 else "_%d" % _players
	# 1) Start: fünf eigene Felder, Werkstatt des starken Rohstoffs auf dem Heimatfeld.
	# Echt würfeln, bis der Mensch bauen darf (ein Sturm wird gleich gesetzt).
	for i in 60:
		if screen.mode == "main" and g.current == 0:
			break
		if g.current == 0:
			screen._on_pressed(InputRouter.KEYBOARD, &"accept")
			screen._on_released(InputRouter.KEYBOARD, &"accept")
		await _frames(30)
	g.builds_left = 3
	g.players[0].stock = [6, 5, 4, 4, 5, 2, 3, 1, 1, 2]
	screen._refresh()
	screen.show_main()
	await _frames(120)
	await _shot("start" + tag)
	if _players != 4:
		# Nur die Karte: alles aufgedeckt, damit die Mitte dieser Spielerzahl zu sehen ist.
		for hi in g.board.hexes.size():
			g.visible[hi] = true
		for isl in g.board.islands:
			g.discovered[isl.id] = true
		screen._refresh()
		screen.view.zoom_by(5.0)
		await _frames(150)
		await _shot("karte" + tag)
		get_tree().quit()
		return
	# 2) Werkstatt bauen: Ansicht des Heimatfelds mit den freien Plätzen.
	screen.bar.select("work")
	screen.builder.choose({"id": "work"})
	await _frames(140)
	await _shot("werkstatt_bauen")
	screen._on_pressed(InputRouter.KEYBOARD, &"right")
	await _frames(30)
	screen._on_pressed(InputRouter.KEYBOARD, &"accept")
	await _frames(100)
	# 3) Feld ausbauen: eigene Felder auf der Karte, das gewählte nennt den neuen Ertrag.
	screen.bar.select("upgrade")
	screen.builder.choose({"id": "upgrade"})
	await _frames(120)
	await _shot("feld_ausbauen")
	screen._on_pressed(InputRouter.KEYBOARD, &"accept")
	await _frames(60)
	# 4) Spätere Heimat: alle fünf Werkstätten, Felder auf Stufe 1 bis 3, Monument auf Stufe 2.
	var hf := g.home_field(0)
	for r in AGame.RAW:
		if not g.has_workshop(0, r):
			g.slots[hf][r] = g._workshop_entry(0, r)
	var levels := [3, 2, 1, 2, 3]
	var fields := g.fields_of(0)
	for i in fields.size():
		g.slots[fields[i]][AGame.CENTER_SLOT].level = levels[i % levels.size()]
	g.players[0].monument = 2
	g.players[0].stock = [6, 5, 4, 4, 5, 4, 3, 2, 3, 2]
	g.builds_left = 3
	screen._refresh()
	screen.show_main()
	var h: Dictionary = g.board.hexes[hf]
	screen.view.zoom_by(-5.0)
	screen.view.set_focus(Vector3(h.pos.x, 0.0, h.pos.y))
	await _frames(150)
	await _shot("heimatinsel")
	# 5) Erklärkarte eines Feldes und der Kachel „Seeweg“.
	screen.bar.select("sealane")
	screen.explain.toggle(InputRouter.KEYBOARD)
	await _frames(40)
	await _shot("karte_seeweg")
	screen.explain.close()
	var field_t: Dictionary = screen.explain.on_map().filter(func(t): return t.has("slot") and int(t.p) == 0 and t.id == "prod")[0]
	field_t["mouse"] = true
	screen.explain.hovered = field_t
	screen.explain.toggle(InputRouter.KEYBOARD)
	await _frames(40)
	await _shot("karte_feld")
	screen.explain.close()
	screen.explain.hovered = {}
	# 6) Seeweg: Hafen steht, Ziele auf der Karte wählen.
	var coast: Array = g.villages_of(0).filter(func(v): return g.board.vertices[v].coastal)
	if not coast.is_empty():
		g.harbor[coast[0]] = true
		g._reveal(0, coast[0], true)
	g.players[0].stock = [6, 5, 4, 4, 5, 4, 3, 2, 3, 2]
	screen._refresh()
	screen.show_main()
	screen.view.zoom_by(5.0)
	screen.view.set_focus(Vector3.ZERO)
	await _frames(60)
	screen.bar.select("sealane")
	if not screen.builder.targets("sealane").is_empty():
		screen.builder.choose({"id": "sealane"})
		await _frames(150)
		await _shot("seeweg_waehlen")
		screen._on_pressed(InputRouter.KEYBOARD, &"accept")
		await _frames(150)
		await _shot("seeweg_gebaut")
	# 7) Ganze Karte, alles aufgedeckt: Mitte zu viert, kleine Inseln, Feldbesitz in der Mitte.
	for hi in g.board.hexes.size():
		g.visible[hi] = true
	for isl in g.board.islands:
		g.discovered[isl.id] = true
	var main_isl: Dictionary = g.board.islands.filter(func(isl): return isl.kind == "main")[0]
	var owner := 0
	for vi in g.island_vertices(main_isl.id):
		if g.village[vi] < 0 and g.claimable(owner, vi).size() >= 2 and g.board.vertices[vi].neighbors.all(func(n): return g.village[n] < 0):
			g.village[vi] = owner
			g._claim(owner, vi)
			owner += 1
			if owner >= _players:
				break
	screen._refresh()
	screen.show_main()
	await _frames(150)
	await _shot("karte")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("Bild: ", path)
