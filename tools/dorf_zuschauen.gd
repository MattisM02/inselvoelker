extends Node
## Zuschauen: eine Aufbau-Partie, in der alle Plätze Computer sind (Mattis 26.12.2026: „ein echtes Aufbau-Spiel eines
## Bots sehen“). Man sieht aus dem Dorf des ersten Computers zu, die ganze Karte ist aufgedeckt; Kamera wie im Spiel
## (Maus, Finger, Controller). Der Spielstand des Spielers wird weder gelesen noch überschrieben.
## Aufruf mit Fenster:
##   godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_zuschauen.tscn -- [--stufen=brutal,brutal]
##     [--seed=7] [--zeitraffer=1] [--rundgang=0] [--ziel=frei] [--kampf=alle] [--raeuber=mittel] [--minuten=0]
##     [--karte=lichtung]
## --blick=x,z[,abstand]: Die Kamera fährt gleich zu Beginn dorthin (z. B. an die Küste), statt beim ersten Dorf.
## --karte: Landkarte aus data/dorf_karten.json (lichtung, weite, klein, …).
## --stufen: je Platz easy|medium|hard|brutal (auch leicht|mittel|schwer), 2 bis 4 Plätze.
## --ziel: frei (Vorgabe, läuft offen), dorf:20 (wer zuerst 20 Bewohner hat), reich:N, wahrzeichen, raeuber.
## --zeitraffer: Faktor auf die Spielzeit (2 = doppelt so schnell). --rundgang=N: alle N Sekunden fährt die Kamera
## zum nächsten Dorf (0 = aus). --minuten=N: nach N Minuten Spielzeit beenden (0 = offen).
## --bild=datei.png: beim Ende (--minuten) ein Bildschirmfoto.
## Jede Sekunde steht eine Zeile „ZUSCHAUEN min=… bewohner=…“ in der Konsole (für Aufnahmen und Auswertung).

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DSave = preload("res://scripts/dorf/d_save.gd")
const DGame = preload("res://scripts/dorf/d_game.gd")
const PEOPLES: Array = ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]
const NAMES := {"leicht": "easy", "mittel": "medium", "schwer": "hard"}

var scr
var _levels: Array = ["brutal", "brutal"]
var _seed := 7
var _tour := 0.0
var _limit := 0.0
var _opts := {"fresh": true, "goal": "frei", "fight": "alle", "wild": "mittel"}
var _t := 0.0
var _next := 0
var _log := 0.0
var _shot := ""
var _view: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--stufen="):
			_levels = []
			for s in v.split(",", false):
				_levels.append(str(NAMES.get(s.strip_edges(), s.strip_edges())))
		elif a.begins_with("--seed="):
			_seed = int(v)
		elif a.begins_with("--zeitraffer="):
			Engine.time_scale = clampf(float(v), 0.25, 8.0)
		elif a.begins_with("--rundgang="):
			_tour = maxf(0.0, float(v))
		elif a.begins_with("--minuten="):
			_limit = maxf(0.0, float(v))
		elif a.begins_with("--ziel="):
			_opts.goal = v
		elif a.begins_with("--kampf="):
			_opts.fight = v
		elif a.begins_with("--raeuber="):
			_opts.wild = v
		elif a.begins_with("--karte="):
			_opts["karte"] = v
		elif a.begins_with("--blick="):
			_view = Array(v.split(",")).map(func(e): return float(e))
		elif a.begins_with("--bild="):
			_shot = v
	_levels = _levels.slice(0, 4)
	while _levels.size() < 2:
		_levels.append("brutal")
	# Nichts lesen, nichts schreiben: Der Spielstand des Spielers bleibt, wie er ist.
	DSave.dir = ""
	var seats: Array = []
	for p in _levels.size():
		seats.append({"device": DScreen.BOT_DEVICE, "people": PEOPLES[p], "bot": true, "level": _levels[p],
			"name": "Computer %d" % (p + 1)})
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start(seats, _opts, _seed)
	# Die ganze Karte aufgedeckt: Zuschauer sehen alle Dörfer.
	scr.game._reveal(0, Vector2.ZERO, scr.game.play_r + 40.0)
	print("ZUSCHAUEN start stufen=%s seed=%d" % [",".join(_levels), _seed])


func _process(delta: float) -> void:
	if scr == null or scr.game == null:
		return
	_t += delta
	var g: DGame = scr.game
	if _view.size() >= 2 and _t > 0.5 and scr.steuerung != null and scr.steuerung.kam != null:
		scr.steuerung.kam.ride_to(Vector2(_view[0], _view[1]), -1.0, float(_view[2]) if _view.size() > 2 else -1.0)
		_view = []
	if _tour > 0.0 and _t >= _tour:
		_t = 0.0
		_next = (_next + 1) % g.players.size()
		if scr.steuerung != null and scr.steuerung.kam != null:
			scr.steuerung.kam.ride_to(g.players[_next].start)
	_log += delta
	if _log >= 1.0:
		_log = 0.0
		var folk: Array = []
		for p in g.players.size():
			folk.append(g.islanders.filter(func(i): return int(i.p) == p).size())
		var mins := float(g.tick) / DGame.TICKS_PER_SECOND / 60.0
		print("ZUSCHAUEN min=%.1f bewohner=%s sieger=%d" % [mins, str(folk), g.winner])
		if (_limit > 0.0 and mins >= _limit) or g.winner >= 0 and _limit > 0.0:
			print("ZUSCHAUEN ende")
			if _shot != "":
				get_viewport().get_texture().get_image().save_png(_shot)
			get_tree().quit()
