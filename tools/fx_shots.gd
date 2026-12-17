extends Node
## Bildfolge der Spielgefühl-Effekte (scripts/view/fx.gd) aus einer echten Partie: Zugwechsel, Bauen,
## Ertrag, Sturm, Handel, Siegpunkt-Jubel und Banner – jeweils mitten im Effekt aufgenommen.
## Aufruf (mit Fenster): godot --path . --resolution 1280x720 res://tools/fx_shots.tscn -- --out=<ordner>
## Mit --ertrag: nur die Ertragsanimation nach dem Würfeln als dichte Bildfolge (Felder, Flüge, Zähler, Tafel),
## dazu die Bildrate während der Animation (bildrate.txt im Ausgabeordner).

const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")

var _out := ""
var _gs
var _no := 0
var _ertrag := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		if a == "--ertrag":
			_ertrag = true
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
	_gs.start(seats, {"board": "standard", "start_roll": false}, 7)
	if _ertrag:
		_run_ertrag.call_deferred()
	else:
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


## Ertrag nach dem Würfeln: eine Zahl mit zwei Feldern, daran Siedlungen und Städte mehrerer Spieler; eines der
## Felder liegt unter dem Sturm, dort steht eine Siedlung der Waldläufer (ernten trotzdem). Bilder alle 0,15 s.
func _run_ertrag() -> void:
	var g = _gs.game
	await _wait(0.6)
	while g.phase == Game.Phase.SETUP_SETTLEMENT or g.phase == Game.Phase.SETUP_ROAD:
		if g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	# Zahl mit mindestens zwei Feldern wählen.
	var by_num := {}
	for i in g.board.hexes.size():
		var h = g.board.hexes[i]
		if h.land and int(h.number) > 0 and Res.TERRAIN_RES.has(h.terrain):
			if not by_num.has(int(h.number)):
				by_num[int(h.number)] = []
			by_num[int(h.number)].append(i)
	var sum := 0
	for n in [6, 8, 5, 9, 4, 10, 3, 11]:
		if by_num.get(n, []).size() >= 2:
			sum = n
			break
	var hexes: Array = by_num[sum]
	var wl := 2  # Waldläufer
	var a = g.board.hexes[hexes[0]]
	var b = g.board.hexes[hexes[1]]
	g.buildings[a.vertices[0]] = {"player": g.active, "city": true}
	g.buildings[a.vertices[2]] = {"player": (g.active + 1) % 4, "city": false}
	g.buildings[a.vertices[4]] = {"player": (g.active + 3) % 4, "city": true}
	g.buildings[b.vertices[1]] = {"player": wl, "city": false}
	g.buildings[b.vertices[4]] = {"player": (wl + 1) % 4, "city": true}
	g.storm_hex = hexes[1]
	_reveal()
	_gs._refresh()
	await _wait(1.2)
	var fx = _gs.fx
	await _shot("ertrag_00_vorher")
	# Bilder alle 0,15 s ab dem Ende der Summe; die Bildzeiten zählen ohne die Bilder direkt nach einer Aufnahme.
	# Echter Wurf wie im Spiel (Würfel fliegen und landen), Ergebnis festgelegt; warten bis die Sequenz läuft.
	_gs.forced_roll = sum
	if _gs.mode == "rolling":
		_gs._throw()
	for i in 900:
		if fx.yield_seq.busy:
			break
		await get_tree().process_frame
	if not fx.yield_seq.busy:
		_yield_roll(g, sum)
	var times: Array = []
	var k := 1
	var t0 := Time.get_ticks_msec()
	var last_shot := 0
	var last := Time.get_ticks_usec()
	var skip := false
	while fx.yield_seq.busy and not fx.yield_seq.table_open() and k < 40:
		var ms := Time.get_ticks_msec() - t0
		if ms > 1500 and ms - last_shot >= 150:
			last_shot = ms
			await _shot("ertrag_%02d" % k)
			k += 1
			skip = true
		else:
			await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if not skip:
			times.append(float(now - last) / 1000.0)
		skip = false
		last = now
	await _wait(0.3)
	await _shot("ertrag_%02d_tafel" % k)
	times.sort()
	var sum_ms := 0.0
	for x in times:
		sum_ms += x
	var avg := sum_ms / maxf(1.0, times.size())
	var p99: float = times[int(times.size() * 0.99)] if not times.is_empty() else 0.0
	var txt := "Bilder: %d\nMittlere Bildzeit: %.2f ms (%.0f fps)\n99%%-Bildzeit: %.2f ms\nLängstes Bild: %.2f ms\nAuflösung: %s\n" % [times.size(), avg, 1000.0 / maxf(0.01, avg), p99, times.back() if not times.is_empty() else 0.0, str(get_viewport().get_visible_rect().size) + " / Fenster " + str(DisplayServer.window_get_size())]
	var f := FileAccess.open(_out.path_join("bildrate.txt"), FileAccess.WRITE)
	f.store_string(txt)
	f.close()
	print(txt)
	get_tree().quit()


## Würfeln wie game_screen._land (Sequenz mit Tafel, Mensch bestätigt).
func _yield_roll(g, sum: int) -> void:
	var fx = _gs.fx
	fx.yield_seq.scale = 1.0
	fx.yield_seq.confirm_kind = "keyboard"
	fx.yield_seq.auto_confirm = -1.0
	_gs._rolling_now = true
	var r: Dictionary = g.roll(sum)
	_gs._rolling_now = false
	_gs.mode = "yielding"
	_gs.mode_player = g.active
	_gs._yield_result = r
	if not fx.yield_done.is_connected(_gs._on_yield_done):
		fx.yield_done.connect(_gs._on_yield_done)
	_gs._refresh()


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
