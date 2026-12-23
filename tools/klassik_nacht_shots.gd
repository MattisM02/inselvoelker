extends Node
## Klassik-Feinschliff: eine ganze klassische Partie gegen Computer mit 2, 3 oder 4 Spielern auf einem der drei
## Bretter, Bilder an festen Stellen; zu jedem Brettbild dazu eine Simulation für Deuteranopie und Protanopie
## (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 --audio-driver Dummy --screen 1 res://tools/klassik_nacht_shots.tscn --
##     --out=entwuerfe/x --players=3 --board=gross [--seed=7] [--cb=1] [--quick] (--quick: nur bis Bild 03)

## Echte 1080er Bilder: nach „--“ zusätzlich --size=1920x1080 (siehe tools/shot_size.gd).
const ShotSize = preload("res://tools/shot_size.gd")

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")

const PEOPLE := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
## Machado/Oliveira/Fernandes 2009, Schweregrad 1.0 (lineares RGB).
const CB := {
	"deut": Basis(Vector3(0.367322, 0.280085, -0.011820), Vector3(0.860646, 0.672501, 0.042940), Vector3(-0.227968, 0.047413, 0.968881)),
	"prot": Basis(Vector3(0.152286, 0.114503, -0.003882), Vector3(1.052583, 0.786281, -0.048116), Vector3(-0.204868, 0.099216, 1.051998)),
}

var _out := "entwuerfe/klassik_nacht"
var _players := 4
var _board := "standard"
var _seed := 7
var _cb := true
var _quick := false
var _main: Node
var _me := Bot.new(99)
var _gs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--players="):
			_players = clampi(int(a.trim_prefix("--players=")), 2, 4)
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--board="):
			_board = a.trim_prefix("--board=")
		elif a == "--quick":
			_quick = true
		elif a.begins_with("--cb="):
			_cb = a.trim_prefix("--cb=") != "0"
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = _seed
	_main.settings_path = ""
	# Eigener, neuer Speicherordner je Lauf: user:// teilen sich alle Worker, bei vier belegten Plätzen hing der Lauf
	# sonst am Dialog „Alle Plätze belegt“.
	_main.saves_dir = OS.get_user_data_dir().path_join("klassik_nacht_saves_%d" % int(Time.get_unix_time_from_system() * 1000.0))
	add_child(_main)
	ShotSize.apply(get_window(), ShotSize.wanted())
	await _frames(40)
	var seats := [{"device": InputRouter.KEYBOARD, "people": PEOPLE[0], "bot": false, "name": "Mattis"}]
	for i in range(1, _players):
		seats.append({"device": -10, "people": PEOPLE[i], "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"board": _board, "speed": "fast"})
	for i in 600:
		if _main.get("_game") != null:
			break
		await get_tree().process_frame
	_gs = _main._game
	await _frames(30)
	await _shot("01_flug")
	# Aufbau bis zum ersten Hauptzug des Menschen.
	await _until(func(): return _gs.game.phase == Game.Phase.MAIN and _gs.game.active == 0 and _gs.mode == "widget")
	await _frames(20)
	await _shot("02_erster_zug", true)
	await _play_turns(12)
	await _until(func(): return _gs.game.phase == Game.Phase.MAIN and _gs.game.active == 0 and _gs.mode == "widget")
	await _frames(20)
	await _shot("03_mitte", true)
	# Handelstafel und Entwicklungskarten (Karten zugeteilt, damit die Tafeln etwas zeigen).
	var pl = _gs.game.players[0]
	pl.res.assign([3, 2, 2, 2, 1])
	for t in ["guard", "guard", "road_building", "discovery", "monopoly", "victory_point"]:
		pl.dev_cards.append({"type": t, "turn": 0})
	_gs.hud.update_players(_gs.game)
	_gs._on_main_choice("trade")
	await _frames(30)
	await _shot("03b_handel")
	for i in 4:
		_press(&"back")
		await _frames(8)
	_gs._on_main_choice("play")
	await _frames(30)
	await _shot("03c_karten")
	for i in 3:
		_press(&"back")
		await _frames(8)
	if _quick:
		_dump_log()
		get_tree().quit()
		return
	_press(&"lb")
	_press(&"lb")
	await _frames(60)
	await _shot("04_mitte_nah", true)
	_press(&"rb")
	_press(&"rb")
	await _frames(40)
	await _play_turns(28)
	await _until(func(): return _gs.game.phase == Game.Phase.MAIN and _gs.game.active == 0 and _gs.mode == "widget")
	await _frames(20)
	await _shot("05_spaet", true)
	await _until(func(): return _gs.game.phase == Game.Phase.GAME_OVER, 60000)
	await _frames(90)
	await _shot("06_sieg")
	# Echtzeit abwarten: Bilder laufen schneller als 60 fps, die Standarte rollt erst nach 0,9 s aus.
	await get_tree().create_timer(2.5).timeout
	await _shot("06b_sieg_standarte")
	for i in 400:
		if _gs.hud._overlay.visible:
			break
		_press(&"accept")
		await _frames(4)
	await _frames(60)
	await _shot("07_siegtafel")
	await get_tree().create_timer(4.0).timeout
	await _shot("07b_siegtafel_fertig")
	_dump_log()
	print("Fertig: ", _out)
	get_tree().quit()


## Lässt die Partie laufen (der Mensch spielt per Bot), bis cond() gilt.
func _until(cond: Callable, cap := 30000) -> void:
	_gs.bot_delay = 0.0
	for i in cap:
		if cond.call() or _gs.game.phase == Game.Phase.GAME_OVER:
			break
		_step()
		await get_tree().process_frame
		_collect_log()
	_gs.bot_delay = -1.0


func _play_turns(n: int) -> void:
	var target: int = _gs.game.turn_number + n
	await _until(func(): return _gs.game.turn_number >= target)


func _step() -> void:
	var g = _gs.game
	match _gs.mode:
		"intro":
			InputRouter.pressed.emit(_gs.intro_device(), &"accept")
			InputRouter.released.emit(_gs.intro_device(), &"accept")
		"cover", "rolling":
			_press(&"accept")
		"offer":
			_press(&"back")
		"board":
			if _gs._board_sel >= 0:
				_press(&"accept")
			else:
				_me.step(g)
				_gs._advance()
		"widget":
			_me.step(g)
			_gs._advance()


var _log: Array = []
var _log_seen: Array = []


func _collect_log() -> void:
	var now: Array = _gs.hud.log_texts()
	for t in now:
		if not _log_seen.has(t):
			_log.append(t)
	_log_seen = now


func _dump_log() -> void:
	var lines := _log
	var f := FileAccess.open(_out.path_join("%dp_%s_protokoll.txt" % [_players, _board]), FileAccess.WRITE)
	if f:
		for l in lines:
			f.store_line(str(l))


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String, cb := false) -> void:
	if ShotSize.apply(get_window(), ShotSize.wanted()):
		for i in 3:
			await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var base := _out.path_join("%dp_%s_%s" % [_players, _board, shot_name])
	img.save_png(base + ".png")
	print("Bild: ", base + ".png")
	if cb and _cb:
		for k in CB:
			_simulate(img, CB[k]).save_png("%s_%s.png" % [base, k])


## Farbsehschwäche nachbilden (halbe Größe genügt zum Vergleichen).
static func _simulate(src: Image, m: Basis) -> Image:
	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGB8)
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y).srgb_to_linear()
			var v := m * Vector3(c.r, c.g, c.b)
			img.set_pixel(x, y, Color(clampf(v.x, 0, 1), clampf(v.y, 0, 1), clampf(v.z, 0, 1)).linear_to_srgb())
	return img
