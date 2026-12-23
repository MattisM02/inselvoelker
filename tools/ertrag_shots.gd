extends Node
## Misst, wie lange der Ertrag eines Menschen nach einem Wurf ruhig und voll lesbar im Bild steht, und macht Bilder.
## Aufruf (mit Fenster): godot --path . res://tools/ertrag_shots.tscn --audio-driver Dummy --
##   --out=<ordner> --tag=vorher [--modes=klassisch,archipel] [--speeds=normal,fast]
## Ausgabe je Fall: Millisekunden, in denen ein Schild des Menschen vollständig, deckend und still steht.

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")

var _out := ""
var _tag := "neu"
var _modes: PackedStringArray = ["klassisch", "archipel"]
var _speeds: PackedStringArray = ["slow", "normal", "fast", "very_fast"]
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--out": _out = v
			"--tag": _tag = v
			"--modes": _modes = v.split(",")
			"--speeds": _speeds = v.split(",")
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("ertrag_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	add_child(_main)
	await _frames(20)
	for speed in _speeds:
		_main.settings["bot_speed"] = speed
		if "klassisch" in _modes:
			for roller in [0, 1]:
				await _classic(speed, roller)
		if "archipel" in _modes:
			for roller in [0, 1]:
				await _archipel(speed, roller)
	if "hafen" in _modes:
		await _harbor()
	if "handel" in _modes:
		await _full_trade()
	if "tafel" in _modes:
		await _board()
	get_tree().quit(0)


func _window() -> void:
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(1280, 720)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _classic(speed: String, roller: int) -> void:
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": speed})
	await _frames(30)
	while _main.get("_game") == null:
		await get_tree().process_frame
	_window()
	var gs = _main.get("_game")
	var pace: float = gs.bot_delay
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
		if g.turn_number >= 12 and g.active == roller and g.phase == Game.Phase.ROLL:
			break
		me.step(g)
	gs.bot_delay = pace
	gs.revealed_for = 0
	gs.fx.cancel_flights()
	gs.fx.start_seq.clear()
	Engine.time_scale = 6.0
	await get_tree().create_timer(30.0).timeout
	Engine.time_scale = 1.0
	# Zahl, die dem Menschen (Platz 0) etwas bringt.
	for v in g.buildings:
		if int(g.buildings[v].player) != 0:
			continue
		for hi in g.board.hexes.size():
			var h = g.board.hexes[hi]
			if v in h.vertices and h.land and Res.TERRAIN_RES.has(h.terrain) and hi != int(g.storm_hex):
				gs.forced_roll = int(h.number)
	for s in gs._since.values():
		s.shown = true
	gs._advance()
	if roller == 0:
		await _frames(10)
		InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
		InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
	var last := [0]
	g.event.connect(func(kind, _d): if kind == "rolled": last[0] = Time.get_ticks_msec())
	await _measure("klassisch", speed, roller, last, func() -> Array:
		var out: Array = []
		for c in gs.fx.layer.find_children("*", "PanelContainer", true, false):
			var sb = c.get_theme_stylebox("panel")
			if c.is_visible_in_tree() and sb != null and "border_color" in sb and sb.border_color == gs.fx._color(0) and not c.find_children("*", "Label", true, false).filter(func(l): return l.visible and l.text.begins_with("+")).is_empty():
				out.append(c)
		return out)


## Ertrag läuft noch, während sich „Seit deinem Zug“ öffnet: Schilder müssen über der Tafel und ihrer Abdunkelung liegen.
func _board() -> void:
	await _classic("normal", 1)
	var gs = _main.get("_game")
	gs.fx.gains.dismiss()
	for p in gs.seats.size():
		var s = gs.fx.gains.open(p, gs.fx._color(p), range(Res.COUNT).map(func(r): return Res.icon(r)), gs.fx.yield_seq.sign_anchor(p))
		s.set_count(1, 2)
		s.set_count(4, 2)
		gs.fx.gains.rest(s, 3.0)
	gs.fx.bot_stage.show_summary(gs._since[0].board(gs.game), "keyboard")
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_tafel.png" % _tag))


## Handelsfenster im Archipel bei vollem Lager: Holz ist beim Mitspieler voll, Lehm bei mir.
func _full_trade() -> void:
	var seats := [{"device": InputRouter.KEYBOARD, "people": "seefahrerbund", "bot": false, "name": "Spieler 1"}]
	for p in ["bergvolk", "waldlaeufer", "handelsliga"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal", "test": true})
	await _frames(60)
	_window()
	var s = _main._game
	var g = s.game
	g.roll_with(1, 1)
	g.players[0].stock = [6, 12, 3, 4, 2, 0, 0, 0, 0, 0]
	g.players[1].stock = [12, 5, 4, 1, 3, 0, 0, 0, 0, 0]
	s._token += 1
	s.hud.base.hide_dice_call()
	s._refresh()
	s.show_main()
	s._do_action("trade")
	var panel = s.trade.panel
	panel._pick(1)
	panel.index = panel._index_of(1, true)
	panel.handle(&"up")
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_handel.png" % _tag))


## Archipel mit Ertrag zu Hause, im fremden Hafen und in ein volles Lager zugleich.
func _harbor() -> void:
	var seats := [{"device": InputRouter.KEYBOARD, "people": "seefahrerbund", "bot": false, "name": "Spieler 1"}]
	for p in ["bergvolk", "waldlaeufer", "handelsliga"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal", "test": true})
	await _frames(60)
	_window()
	var s = _main._game
	var g = s.game
	var bot = load("res://scripts/archipel/a_bot.gd").new(3)
	s.bot_delay = 0.0
	s.mode = "shot"
	var sum := -1
	for i in 4000:
		bot.step(g)
		if g.current != 0 or g.phase != g.Phase.ROLL:
			continue
		# Eine Zahl, die Spieler 1 zu Hause und in der Ferne etwas bringt.
		for k in [2, 3, 4, 5, 6, 8, 9, 10, 11, 12]:
			var at := {}
			for b in g.buildings_of(0):
				if b.kind == "prod" and int(g.board.hexes[b.hex].number) == k and b.hex != g.storm_hex:
					at[int(g.board.hexes[b.hex].island) == g.players[0].home] = b
			if at.has(true) and at.has(false):
				sum = k
				for d in g.players[0].depots.values():
					d.fill(0)
				g.players[0].stock = g.empty()
				g.players[0].stock[at[true].ware] = 12 if "voll" in _tag else 3
		if sum > 0:
			break
	s.bot_delay = 1.0
	s._refresh()
	for v in g.harbors_of(0):
		if g.board.vertex_island[v] != g.players[0].home:
			s.view.set_focus(s.extras.vertex_pos(v))
	await _frames(90)
	s.hud.gains.dismiss()
	g.roll_with(clampi(sum - 1, 1, 6), sum - clampi(sum - 1, 1, 6))
	s._refresh()
	await get_tree().create_timer(1.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_hafen.png" % _tag))
	print("Hafen: Zahl %d, Schilder %s" % [sum, s.hud.gains.signs.map(func(x): return [x.seat, x.counts, x.position])])


func _archipel(speed: String, roller: int) -> void:
	var seats := [{"device": InputRouter.KEYBOARD, "people": "handelsliga", "bot": false, "name": "Spieler 1"}]
	for p in ["bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": speed, "test": true})
	await _frames(60)
	_window()
	var s = _main._game
	var g = s.game
	var last := [0]
	# Eine Zahl suchen, die dem Menschen etwas bringt.
	for sum in [2, 3, 4, 5, 6, 8, 9, 10, 11, 12]:
		if not _archipel_hits(g, sum):
			continue
		s._token += 1
		g.current = roller
		s.mode = "roll"
		s._refresh()
		s.mode = "dice"
		var a := clampi(sum - 1, 1, 6) if sum != 4 else 3
		s._throwing = [a, sum - a]
		last[0] = Time.get_ticks_msec()
		s._land()
		break
	await _measure("archipel", speed, roller, last, func() -> Array:
		var out: Array = []
		for c in s.hud.find_children("*", "Control", true, false):
			if c.is_queued_for_deletion() or not c.is_visible_in_tree():
				continue
			if ("amount" in c and "good" in c and c.color == s.hud.colors[0]) or ("seat" in c and "counts" in c and c.seat == 0):
				out.append(c)
		return out)


func _archipel_hits(g, sum: int) -> bool:
	for hi in g.board.hexes.size():
		if int(g.board.hexes[hi].number) == sum and hi != g.storm_hex:
			for b in g.slots[hi]:
				if b != null and b.kind == "prod" and int(b.owner) == 0:
					return true
	return false


## Verfolgt bis 9 s lang alle Schilder des Menschen; zählt je Schild die Zeit, in der es deckend ist und stillsteht.
func _measure(mode: String, speed: String, roller: int, last: Array, find: Callable) -> void:
	var still := {}
	var pos := {}
	var wait := Time.get_ticks_msec()
	while last[0] == 0 and Time.get_ticks_msec() - wait < 12000:
		await get_tree().process_frame
	var t0: int = last[0]
	var prev := Time.get_ticks_msec()
	var first := -1
	var gone := -1
	var shots := 0
	while Time.get_ticks_msec() - t0 < 9000:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		for c in find.call():
			var id: int = c.get_instance_id()
			var alpha: float = c.modulate.a
			if first < 0 and alpha > 0.5:
				first = now - t0
			gone = now - t0
			if alpha >= 0.98 and pos.has(id) and c.global_position.distance_to(pos[id]) < 0.5 and c.scale.is_equal_approx(Vector2.ONE):
				still[id] = int(still.get(id, 0)) + now - prev
			pos[id] = c.global_position
		prev = now
		if speed == "normal" and shots < 14 and now - t0 >= shots * 400:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%s_%s_%04d.png" % [_tag, mode, "selbst" if roller == 0 else "computer", shots * 400]))
			shots += 1
	var best := 0
	for v in still.values():
		best = maxi(best, v)
	print("MESSUNG %s %s %s %s: zuerst %d ms, weg %d ms nach dem Wurf, ruhig lesbar %d ms" % [_tag, mode, speed, "selbst" if roller == 0 else "computer", first, gone, best])
