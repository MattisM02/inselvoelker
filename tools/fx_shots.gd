extends Node
## Bildfolge der Spielgefühl-Effekte (scripts/view/fx.gd) aus einer echten Partie: Zugwechsel, Bauen,
## Ertrag, Sturm, Handel, Siegpunkt-Jubel und Banner – jeweils mitten im Effekt aufgenommen.
## Aufruf (mit Fenster): godot --path . --resolution 1280x720 res://tools/fx_shots.tscn -- --out=<ordner>

const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")

var _out := ""
var _gs
var _no := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("fx_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_gs = GameScreen.new()
	add_child(_gs)
	var seats: Array = []
	for i in 4:
		seats.append({"device": 100 + i, "people": ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"][i]})
	_gs.roll_seconds = 1000.0  # Würfeln steuert das Werkzeug selbst.
	_gs.start(seats, {"board": "standard"}, 7)
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_no += 1
	var path := _out.path_join("spielgefuehl_%d_%s.png" % [_no, name])
	if img.save_png(path) != OK:
		push_error("fx_shots: %s nicht gespeichert" % path)
	else:
		print("fx_shots: ", path)


func _reveal() -> void:
	_gs.revealed_for = _gs.game.active
	_gs._advance()


func _run() -> void:
	var g = _gs.game
	await _wait(0.6)
	# Zugwechsel: Abdeckung des Startspielers poppt mit Farbband auf.
	_gs._cover(g.active)
	await _wait(0.12)
	await _shot("zugwechsel")
	# Aufbau ohne Effekte im Bild überspringen.
	while g.phase == Game.Phase.SETUP_SETTLEMENT or g.phase == Game.Phase.SETUP_ROAD:
		if g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	_reveal()
	await _wait(1.0)
	# Ertrag: eine Zahl würfeln, an der der aktive Spieler baut.
	var sum := 0
	for v in g.buildings:
		if int(g.buildings[v].player) != g.active:
			continue
		for h in g.board.hexes:
			if h.land and int(h.number) > 0 and h.vertices.has(v) and int(h.number) != 7:
				sum = int(h.number)
				break
		if sum > 0:
			break
	_gs._roll_token += 1
	_gs._do(g.roll(sum))
	await _wait(0.2)
	await _shot("ertrag_aufsteigen")
	await _wait(0.2)
	await _shot("ertrag_ankunft")
	await _wait(0.8)
	# Bauen: Siedlung fällt, staucht und staubt.
	var p = g.current()
	for r in Res.COUNT:
		p.res[r] += 4
	var spots: Array = g.affordable_settlement_spots(g.active)
	if spots.is_empty():
		var road: Array = g.valid_road_spots(g.active)
		if not road.is_empty():
			_gs._do(g.build_road(road[0]))
			await _wait(0.12)
			await _shot("bauen_strasse")
			await _wait(0.8)
		spots = g.affordable_settlement_spots(g.active)
	if not spots.is_empty():
		_gs._do(g.build_settlement(spots[0]))
		await _wait(0.1)
		await _shot("bauen_fall")
		await _wait(0.16)
		await _shot("bauen_staub")
		await _wait(0.8)
	# Stadt: Siegpunkt-Jubel am Spielerbanner.
	for r in Res.COUNT:
		p.res[r] += 4
	var cities: Array = g.valid_city_spots(g.active)
	if not cities.is_empty():
		_gs._do(g.build_city(cities[0]))
		await _wait(0.2)
		await _shot("jubel")
		await _wait(0.8)
	# Handel mit der Bank: Karten wandern.
	_gs._do(g.bank_trade(0, 4))
	await _wait(0.22)
	await _shot("handel")
	await _wait(0.8)
	# Banner: Längster Handelsweg (nachgestellt).
	g.event.emit("longest_road", {"player": g.active, "length": 5})
	await _wait(0.25)
	await _shot("banner")
	await _wait(0.8)
	# Sturm bei der 7: nächster Zug, dann eine 7 würfeln.
	_gs._do(g.end_turn())
	_reveal()
	await _wait(0.3)
	_gs._roll_token += 1
	_gs._do(g.roll(7))
	await _wait(0.3)
	await _shot("sturm_wolke")
	await _wait(0.12)
	await _shot("sturm_blitz")
	get_tree().quit()
