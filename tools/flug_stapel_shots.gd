extends Node
## Bilder vom Münzstapel am Ziel (nur für Vorher/Nachher-Vergleiche, nicht im Spiel): 14 Münzen fliegen kurz
## nacheinander an dieselbe Münze und warten dort. Gespeichert wird das Bild mit dem höchsten Stapel, als Ausschnitt
## um das Ziel (dreifach vergrößert) und ganz.
## Start (mit Fenster):
##   godot --path . --audio-driver Dummy --screen 1 res://tools/flug_stapel_shots.tscn --
##     --mode=klassisch|archipel --out=ORDNER --name=vorher [--size=1920x1080] [--ui=125]

const KB := -1
const N := 14

var _mode := "klassisch"
var _out := "user://flug_stapel"
var _name := "bild"
var _size := Vector2i(1280, 720)
var _ui := 100
var _main: Node
var _gs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--mode": _mode = v
			"--out": _out = v
			"--name": _name = v
			"--size": _size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
			"--ui": _ui = int(v)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(_size)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.saves_dir = "user://flug_stapel_%d" % int(Time.get_unix_time_from_system())
	_main.game_seed = 11
	add_child(_main)
	await _frames(10)
	get_tree().root.content_scale_factor = _ui / 100.0
	_main.fly_in = 0
	if _mode == "archipel":
		await _archipel()
	else:
		await _classic()
	get_tree().quit()


func _tag() -> String:
	return "%s_%s_%dx%d_ui%d" % [_name, _mode, _size.x, _size.y, _ui]


## Wartet Bild für Bild, bis der Stapel am höchsten ist, und speichert dann. count: Zahl der wartenden Münzen.
func _shoot(label: String, target: Callable, count: Callable) -> void:
	var best := -1
	var img: Image
	var at := Vector2.ZERO
	for i in 400:
		await RenderingServer.frame_post_draw
		var c: int = count.call()
		if c > best:
			best = c
			img = get_viewport().get_texture().get_image()
			at = target.call()
	if img == null:
		return
	var k := float(img.get_width()) / get_viewport().get_visible_rect().size.x
	var px := at * k
	var half := Vector2(90, 70) * k
	var r := Rect2i(Vector2i(px - half), Vector2i(half * 2.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var crop := img.get_region(r)
	crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
	var base := _out.path_join("%s_%s" % [_tag(), label])
	crop.save_png(base + "_ausschnitt.png")
	img.save_png(base + ".png")
	print("BILD %s Stapel %d" % [base, best])


func _classic() -> void:
	_main.start_test_game(KB, {"mode": "bots", "opponents": 3, "people": "waldlaeufer", "board": "standard", "name": "Mattis", "speed": "normal"})
	_gs = _main._game
	if _gs.intro != null:
		_gs.intro.queue_free()
		_gs.intro = null
	_gs._intro_done = true
	_gs.bot_delay = 1000.0
	var g = _gs.game
	while g.phase == g.Phase.START_ROLL:
		g.roll_for_order()
	while g.phase == g.Phase.SETUP_SETTLEMENT or g.phase == g.Phase.SETUP_ROAD:
		if g.phase == g.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	for p in g.players.size():
		g.players[p].res = [3, 3, 3, 3, 3]
	g.active = 0
	g.turn_number = 5
	g.phase = g.Phase.ROLL
	_gs.revealed_for = 0
	_gs.view.sync(g)
	_gs._refresh()
	await _frames(60)
	var fx = _gs.fx
	var from: Vector2 = get_viewport().get_visible_rect().size * Vector2(0.55, 0.45)
	# Offene Leiste eines Computers (mittlere Zeile) und die eigene Hand.
	for job in [["leiste", 1, 2], ["hand", 0, 2]]:
		var p: int = job[1]
		var r: int = job[2]
		var to: Callable = fx._res_target(p, r)
		for i in N:
			fx._launch(r, from, to, i * 0.03, false, "", p, r)
		var waiting := func() -> int:
			var n := 0
			for f in fx._flyers:
				if f.active and f.t >= f.delay + f.dur:
					n += 1
			return n
		await _shoot(job[0], to, waiting)
		await _frames(60)


func _archipel() -> void:
	var seats := [{"device": KB, "people": "handelsliga", "bot": false, "name": "Mattis"}]
	for p in ["bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal", "test": true})
	await _frames(90)
	_gs = _main._game
	_gs.bot_delay = 1000.0
	var hud = _gs.hud
	if hud.gains != null:
		hud.gains.dismiss()
	await _frames(30)
	var from: Vector2 = get_viewport().get_visible_rect().size * Vector2(0.55, 0.45)
	for job in [["rohstoff", 1, 2], ["ware", 0, 6]]:
		var p: int = job[1]
		var good: int = job[2]
		for i in N:
			hud.pop(from, good, 1, p, i * 0.03)
		var to := func() -> Vector2: return hud.base.good_anchor(p, good)
		var waiting := func() -> int:
			var n := 0
			# Angekommen = am Ziel und nicht mehr vergrößert (in der Luft ist die Marke etwas größer).
			for f in hud._floats.get_children():
				if f.held and f.position.distance_to(to.call() - Vector2(17, 17)) < 45.0 and f.scale.x < 1.01:
					n += 1
			return n
		await _shoot(job[0], to, waiting)
		await _frames(90)
