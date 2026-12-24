extends Node
## Archipel-Feldkarte (24.12.2026): Besitzrahmen, Karte zu freiem Feld, Meer, eigenem Feld mit Ausbauen-Knopf
## (an und aus), fremdem Feld. Braucht ein Fenster, nicht --headless:
##   godot --path . --audio-driver Dummy --screen 1 res://tools/archipel_feldinfo_shots.tscn -- --out=entwuerfe/archipel_feldinfo --size=1920x1080

const ShotSize = preload("res://tools/shot_size.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")

var _out := "entwuerfe/archipel_feldinfo"
var _main: Node
var _screen


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 5
	_main.settings_path = ""
	_main.saves_dir = OS.get_user_data_dir().path_join("feldinfo_saves_%d" % int(Time.get_unix_time_from_system() * 1000.0))
	add_child(_main)
	ShotSize.apply(get_window(), ShotSize.wanted())
	await _frames(40)
	var seats := [{"device": InputRouter.KEYBOARD, "people": "handelsliga", "bot": false, "name": "Mattis"}]
	for i in 3:
		seats.append({"device": -10, "people": ["bergvolk", "waldlaeufer", "seefahrerbund"][i], "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	await _frames(60)
	_screen = _main._game
	_screen.bot_delay = 0.0
	for i in 4000:
		if _screen.mode == "main" and not _screen.is_bot(_screen.game.current):
			break
		if _screen.mode in ["roll", "pick", "yield"]:
			InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
			InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
		await get_tree().process_frame
	var g: AGame = _screen.game
	var ex = _screen.explain
	# Etwas näher heran, auf das eigene Heimatfeld.
	_screen.view.set_focus(_screen.view.world_pos("hex", g.home_field(0)))
	await _frames(60)
	await _shot("01_besitz")
	var pick := {"mine": -1, "free": -1, "sea": -1, "theirs": -1}
	for hi in g.board.hexes.size():
		if not g.visible.has(hi):
			continue
		if pick.mine < 0 and g.field_owner(hi) == 0:
			pick.mine = hi
		elif pick.free < 0 and g.board.hexes[hi].land and g.field_owner(hi) < 0 and g.board.hex_res(hi) >= 0:
			pick.free = hi
		elif pick.sea < 0 and not g.board.hexes[hi].land:
			pick.sea = hi
		elif pick.theirs < 0 and g.field_owner(hi) > 0:
			pick.theirs = hi
	print("Felder: ", pick)
	g.builds_left = 3
	g.players[0].stock.fill(0)
	await _card("02_eigenes_feld_zu_teuer", pick.mine)
	g.players[0].stock.fill(6)
	await _card("03_eigenes_feld_ausbauen", pick.mine)
	ex.upgrade()
	await _frames(40)
	await _shot("04_nach_ausbau")
	await _card("05_freies_feld", pick.free)
	await _card("06_meer", pick.sea)
	if pick.theirs >= 0:
		await _card("07_fremdes_feld", pick.theirs)
	await _card("08_heimatfeld", g.home_field(0))
	print("Fertig: ", _out)
	get_tree().quit()


func _card(name: String, hi: int) -> void:
	if hi < 0:
		return
	var pos: Vector2 = _screen.view.screen_pos("hex", hi)
	_screen.view.set_focus(_screen.view.world_pos("hex", hi))
	await _frames(50)
	pos = _screen.view.screen_pos("hex", hi)
	var ok: bool = _screen.explain.open_at(pos)
	print(name, " Karte offen: ", ok, " bei ", pos)
	await _frames(20)
	await _shot(name)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	if ShotSize.apply(get_window(), ShotSize.wanted()):
		for i in 3:
			await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join("%s.png" % shot_name)
	get_viewport().get_texture().get_image().save_png(path)
	print("Bild: ", path)
