extends Node
## Bilder des Meeres für Vorher/Nachher: Gesamtansicht und Nahaufnahme einer Küste, ohne HUD.
## Aufruf (mit Fenster, ohne Ton):
##   godot --audio-driver Dummy --path . res://tools/sea_shots.tscn -- --out=<ordner> [--tag=nachher] [--board=gross]

const GameScreen = preload("res://scripts/game/game_screen.gd")

var _out := ""
var _tag := "bild"
var _board := "standard"
var _gs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			_tag = a.get_slice("=", 1)
		elif a.begins_with("--board="):
			_board = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("sea_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_gs = GameScreen.new()
	add_child(_gs)
	var seats: Array = []
	for i in 3:
		seats.append({"device": 100 + i, "people": ["handelsliga", "bergvolk", "waldlaeufer"][i]})
	_gs.start(seats, {"board": _board, "start_roll": false}, 7)
	_run.call_deferred()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%s.png" % [_tag, name])
	img.save_png(path)
	print("sea_shots: ", path)


func _run() -> void:
	_gs.hud.visible = false
	await get_tree().create_timer(2.0).timeout
	await _shot("gesamt")
	# GPU-Zeit je Bild (Mittel über 120 Bilder) in der Gesamtansicht.
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await get_tree().create_timer(0.3).timeout
	var sum := 0.0
	var worst := 0.0
	for i in 120:
		await RenderingServer.frame_post_draw
		var g := RenderingServer.viewport_get_measured_render_time_gpu(vp)
		sum += g
		worst = maxf(worst, g)
	print("sea_shots GPU: Mittel %.2f ms, max %.2f ms" % [sum / 120.0, worst])
	# Nahaufnahme: Küste des am weitesten außen liegenden Landfelds.
	var view = _gs.view
	var best := Vector2.ZERO
	for h in _gs.game.board.hexes:
		if h.land and h.pos.length() > best.length():
			best = h.pos
	var p := best + best.normalized() * 0.9
	view.set_focus(Vector3(p.x, 0.1, p.y))
	view.zoom_by(-1.0)
	await get_tree().create_timer(2.5).timeout
	await _shot("kueste")
	get_tree().quit()
