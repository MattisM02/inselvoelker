extends Node
## Bilder der Tafel „Seit deinem Zug“: normal, viel los, wenig los, verdeckte Rohstoffe, Abdeckbild zu zweit, Einblenden.
## Aufruf (mit Fenster): godot --path . res://tools/rueckblick_shots.tscn --audio-driver Dummy --
##   --out=<ordner> [--size=1280x720] [--lang=en] [--text=130] [--ui=130]

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")

var _out := ""
var _size := Vector2i(1280, 720)
var _lang := "de"
var _text := 100
var _ui := 100
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--out": _out = v
			"--lang": _lang = v
			"--text": _text = int(v)
			"--ui": _ui = int(v)
			"--size": _size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("rueckblick_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	add_child(_main)
	preload("res://scripts/ui/ui_theme.gd").text_scale = _text / 100.0
	preload("res://scripts/core/i18n.gd").apply(_lang)
	await _game("bots")
	var gs = _main.get("_game")
	var g = gs.game
	_scene_normal(gs)
	gs._advance()
	for i in 4:
		await get_tree().create_timer(0.15).timeout
		await _shot("einblenden_%d" % i)
	await get_tree().create_timer(1.0).timeout
	await _shot("normal")
	_scene_busy(gs)
	gs._advance()
	await get_tree().create_timer(1.0).timeout
	await _shot("viel")
	_scene_little(gs)
	gs._advance()
	await get_tree().create_timer(1.0).timeout
	await _shot("wenig")
	gs.options["open_res"] = false
	_scene_normal(gs)
	gs._advance()
	await get_tree().create_timer(1.0).timeout
	await _shot("verdeckt")
	await _game("duo")
	gs = _main.get("_game")
	_scene_normal(gs)
	gs.revealed_for = 1
	gs._advance()
	await get_tree().create_timer(1.0).timeout
	await _shot("abdeckbild")
	_scene_busy(gs)
	gs.revealed_for = 1
	gs._advance()
	await get_tree().create_timer(1.0).timeout
	await _shot("abdeckbild_viel")
	get_tree().quit(0)


func _game(mode: String) -> void:
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": mode, "opponents": 3 if mode == "bots" else 2, "speed": "normal"})
	await _frames(30)
	_window()
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	gs._intro_done = true
	if gs.intro != null:
		gs.intro.queue_free()
		gs.intro = null
	var g = gs.game
	var me := Bot.new(3)
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
	for i in 4000:
		if g.turn_number >= 24 and g.active == 0 and g.phase == Game.Phase.ROLL:
			break
		me.step(g)
	gs.bot_delay = 0.9
	gs.revealed_for = 0
	# Würfel, Bänder und Meldungen der Schnellpartie auslaufen lassen.
	Engine.time_scale = 6.0
	await get_tree().create_timer(40.0).timeout
	Engine.time_scale = 1.0


## Merkliste von Platz 0 so füllen, dass die Summen zur Hand passen.
func _fill(gs, ledger: Array, acts: Dictionary, vp: Dictionary, hands: Dictionary) -> void:
	var g = gs.game
	gs.mode = ""
	gs.fx.bot_stage.hide_summary()
	gs.fx.stage.clear_sequence()
	gs.fx.start_seq.clear()
	g.players[0].res = [3, 1, 0, 4, 2]
	var rec = gs._since[0]
	rec.begin(g, 0, gs._res_open())
	for e in ledger:
		rec._book(e[0], e[1], e[2], e[3], e[4] if e.size() > 4 else 0)
	var sum: Array = rec.booked()
	for r in 5:
		rec.res[0][r] -= sum[r]
	rec.acts = acts
	for q in vp:
		rec.vp[q] -= vp[q]
	for q in hands:
		if gs._res_open():
			for r in 5:
				rec.res[q][r] -= hands[q][r]
		else:
			rec.res[q][0] -= hands[q].reduce(func(a, b): return a + b, 0)


func _scene_normal(gs) -> void:
	_fill(gs, [["yield", 1, [1, 0, 0, 2, 0], [0, 0, 0, 0, 0], 8], ["stolen", 2, [0, 0, 0, 0, 0], [0, 0, 0, 0, 1]],
		["trade", 3, [0, 1, 0, 0, 0], [0, 0, 2, 0, 0]]],
		{1: {"city": 1, "road": 2}, 2: {"dev_played": 1, "trade": 1}, 3: {"settlement": 1, "dev_bought": 1, "trade": 1}},
		{1: 1, 3: 1}, {1: [-1, 0, 0, -2, -3], 2: [0, 0, 1, 0, 1], 3: [-1, -1, 1, -1, 0]})


func _scene_busy(gs) -> void:
	_fill(gs, [["yield", 1, [1, 0, 0, 2, 0], [0, 0, 0, 0, 0], 8], ["yield", 2, [0, 1, 0, 0, 1], [0, 0, 0, 0, 0], 5],
		["yield", 3, [1, 0, 1, 0, 0], [0, 0, 0, 0, 0], 10], ["stolen", 2, [0, 0, 0, 0, 0], [0, 0, 0, 0, 1]],
		["raid", 1, [0, 0, 0, 0, 0], [0, 1, 0, 0, 0]], ["discard", -1, [0, 0, 0, 0, 0], [1, 1, 2, 0, 0]],
		["monopoly", 3, [0, 0, 0, 0, 0], [0, 0, 3, 0, 0]], ["trade", 3, [0, 1, 0, 0, 0], [0, 0, 2, 0, 0]], ["trade", 1, [0, 0, 0, 1, 0], [1, 0, 0, 0, 0]]],
		{1: {"city": 1, "settlement": 2, "road": 3, "dev_played": 1, "trade": 3, "dev_bought": 2}, 2: {"dev_played": 1, "trade": 1, "dev_bought": 1}, 3: {"settlement": 1, "road": 1, "dev_bought": 1, "dev_played": 1, "trade": 1}},
		{0: -2, 1: 3, 2: 2, 3: 1}, {1: [-1, 2, 3, -2, -3], 2: [1, -1, 1, 2, 1], 3: [-1, -1, 3, -1, 2]})
	var rec = gs._since[0]
	gs.game.largest_army_holder = 2
	gs.game.longest_road_holder = 1
	rec.army_holder = 0
	rec.road_holder = -1
	for q in 3:
		rec.vp[q] = gs.game.public_vp(q) - [-2, 5, 2][q]


func _scene_little(gs) -> void:
	_fill(gs, [["yield", 1, [0, 0, 0, 1, 0], [0, 0, 0, 0, 0], 6]], {2: {"road": 1}}, {}, {2: [-1, -1, 0, 0, 0]})
	gs._since[0].army_holder = gs.game.largest_army_holder
	gs._since[0].road_holder = gs.game.longest_road_holder


func _window() -> void:
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = _size
	get_tree().root.content_scale_factor = _ui / 100.0


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%s_%dx%d%s.png" % [_lang, name, _size.x, _size.y,
		"_gross" if _ui > 100 or _text > 100 else ""]))
