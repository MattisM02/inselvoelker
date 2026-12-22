extends Node
## Schiffe ansehen: alte (oben) und neue (unten) Frachter je Volk nebeneinander im echten Archipel, rechts der Händler.
##   godot --path . --resolution 1280x720 --audio-driver Dummy --screen 1 res://tools/schiffe_entwurf.tscn -- --out=<ordner>

const Models = preload("res://scripts/archipel/a_models.gd")
const ShipModels = preload("res://scripts/archipel/a_ship_models.gd")
const AMerchant = preload("res://scripts/archipel/a_merchant.gd")
const AFleet = preload("res://scripts/archipel/a_fleet.gd")
const BoardView = preload("res://scripts/view/board_view.gd")

var _out := "entwuerfe/schiffe_entwurf"
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://schiffe_entwurf_saves"
	_main.settings.music = 0
	add_child(_main)
	await _wait(0.5)
	var seats := []
	for p in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": InputRouter.KEYBOARD if seats.is_empty() else -10, "people": p, "bot": not seats.is_empty(), "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "slow"})
	while _main._game == null:
		await _wait(0.2)
	await _wait(2.5)
	var s = _main._game
	var g = s.game
	for hi in g.board.hexes.size():
		g.visible[hi] = true
	s._refresh()
	await _wait(1.0)
	# Freies Wasser nahe der Heimatinsel von Spieler 0.
	var home: Vector3 = s.home_center(0)
	var lanes = s.extras.fleet.lanes
	var spot := Vector2(home.x, home.z)
	var best := -1.0
	for k in 64:
		var q := Vector2(home.x, home.z) + Vector2.from_angle(k * TAU / 64.0) * (2.6 + (k % 4) * 0.6)
		var d: float = lanes.land_dist(q)
		if d > best and q.y > home.z:
			best = d
			spot = q
	var row := Node3D.new()
	s.view.add_child(row)
	var colors: Array = range(4).map(func(p): return s.color_of(p))
	for p in 4:
		for v in 2:
			var m: Node3D = Models.ship(colors[p]) if v == 0 else ShipModels.ship(colors[p])
			m.scale = Vector3.ONE * AFleet.SHIP_SCALE
			m.position = Vector3(spot.x - 1.8 + p * 1.2, BoardView.SEA_H, spot.y - 0.6 + v * 1.3)
			m.rotation.y = 0.9
			row.add_child(m)
	var t: Node3D = AMerchant.ship()
	t.scale = Vector3.ONE * AFleet.SHIP_SCALE
	t.position = Vector3(spot.x + 3.2, BoardView.SEA_H, spot.y + 0.1)
	t.rotation.y = 0.9
	row.add_child(t)
	for c in _main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	s.view.glide_to(Vector3(spot.x + 0.6, 0.0, spot.y + 0.1), 0.45, 0.0)
	await _wait(2.0)
	await _shot("schiffe_spielentfernung")
	# Nahaufnahme mit eigener Kamera, gleiche Neigung wie im Spiel (62°).
	var cam := Camera3D.new()
	cam.fov = 30.0
	add_child(cam)
	var aim := Vector3(spot.x + 0.6, BoardView.SEA_H, spot.y + 0.1)
	cam.position = aim + Vector3(0, sin(deg_to_rad(62.0)), cos(deg_to_rad(62.0))) * 9.0
	cam.look_at(aim)
	cam.make_current()
	await _wait(0.5)
	await _shot("schiffe_nah")
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name_])
