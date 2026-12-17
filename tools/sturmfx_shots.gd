extends Node
## Bildfolge des Sturms mit Bildfolge-Wolke (storm_cloud_fx.gd) aus einer echten Partie: eine 7 würfeln
## (Wolke über dem Sturmfeld), dann den Sturm versetzen (Wolke über dem neuen Feld). Jedes Bild wird mit
## seiner Spielzeit gespeichert (zeiten.txt), daraus baut ffmpeg ein Video in Echtzeit.
## Aufruf (mit Fenster): godot --path . --resolution 1280x720 --audio-driver Dummy res://tools/sturmfx_shots.tscn -- --out=<ordner>

const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")

## Zeitlupe während der Aufnahme, damit jedes Bild ein eigener Zeitpunkt ist.
const SLOW := 0.25

var _out := ""
var _gs
var _no := 0
var _times: Array = []
var _game_t := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("sturmfx_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_gs = GameScreen.new()
	add_child(_gs)
	var seats: Array = []
	for i in 4:
		seats.append({"device": 100 + i, "people": ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"][i]})
	_gs.start(seats, {"board": "standard", "start_roll": false}, 7)
	_run.call_deferred()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_no += 1
	img.save_png(_out.path_join("sturm_%03d.png" % _no))
	_times.append(_game_t)


## Bilder aufnehmen, solange cond wahr ist (höchstens max_s Spielsekunden).
func _record(cond: Callable, max_s: float) -> void:
	var t0 := Time.get_ticks_usec()
	var start := _game_t
	Engine.time_scale = SLOW
	while cond.call() and _game_t - start < max_s:
		await _shot()
		_game_t = start + float(Time.get_ticks_usec() - t0) / 1e6 * SLOW
	Engine.time_scale = 1.0


func _run() -> void:
	var g = _gs.game
	await _wait(0.6)
	while g.phase == Game.Phase.SETUP_SETTLEMENT or g.phase == Game.Phase.SETUP_ROAD:
		if g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	_gs.revealed_for = g.active
	_gs._advance()
	_gs._refresh()
	var fx = _gs.fx
	# Nah an das Sturmfeld heran, damit man die Wolke gut sieht.
	_gs.view.set_focus(_gs.view.world_pos("hex", int(g.storm_hex)))
	_gs.view.zoom_by(-0.35)
	await _wait(1.5)
	await _shot()
	# Eine 7 mit echtem Wurf.
	_gs.forced_roll = 7
	if _gs.mode == "rolling":
		_gs._throw()
	for i in 900:
		if fx.storm_cloud.active():
			break
		await get_tree().process_frame
	await _record(func(): return fx.storm_cloud.active(), 3.0)
	await _record(func(): return true, 0.4)
	# Tafel bestätigen, Abwürfe erledigen, dann den Sturm auf ein Feld in der Nähe versetzen.
	if fx.yield_seq.busy:
		fx.yield_seq.confirm()
	await _wait(0.3)
	while g.phase == Game.Phase.DISCARD:
		var p: int = g.discard_queue[0]
		var need: int = int(g.discard_needed[p])
		var cards: Array = [0, 0, 0, 0, 0]
		for r in 5:
			var take := mini(need, int(g.players[p].res[r]))
			cards[r] = take
			need -= take
		g.discard(p, cards)
	var targets: Array = g.valid_storm_hexes()
	var from := int(g.storm_hex)
	var best := int(targets[0])
	for h in targets:
		if _gs.view.world_pos("hex", int(h)).distance_to(_gs.view.world_pos("hex", from)) < _gs.view.world_pos("hex", best).distance_to(_gs.view.world_pos("hex", from)):
			best = int(h)
	_gs.view.set_focus(_gs.view.world_pos("hex", best))
	await _wait(0.8)
	_gs._do(g.move_storm(best))
	await _record(func(): return fx.storm_cloud.active() or fx.storm_mark.active(), 3.0)
	await _record(func(): return true, 0.5)
	var f := FileAccess.open(_out.path_join("zeiten.txt"), FileAccess.WRITE)
	for t in _times:
		f.store_line("%.4f" % t)
	print("sturmfx_shots: %d Bilder" % _no)
	get_tree().quit()
