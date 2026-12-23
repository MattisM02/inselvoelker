extends SceneTree
## Erzeugt Spielstände und eine Optionsdatei mit dem Code des aktuellen Stands (auch in einem git worktree
## eines älteren Commits): klassisch auf allen Brettgrößen (laufend, Abwurf, Räuber, Klau, offenes Angebot)
## und Archipel. Daraus entstehen die eingefrorenen Alt-Dateien unter tests/fixtures/altstaende/.
##   godot --headless --audio-driver Dummy --path <worktree> -s res://tools/altstaende_erzeugen.gd -- --out=<Ordner>

const SaveSlots = preload("res://scripts/core/save_slots.gd")
const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Res = preload("res://scripts/core/res.gd")
const Settings = preload("res://scripts/core/settings.gd")
const TestSetup = preload("res://scripts/ui/test_setup.gd")

var out := ""
var _main: Node


func _init() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/core/player_names.gd").path = ""
	# Optionsdatei: Lautstärken bewusst abseits der Vorgabe, dazu ein paar andere Werte.
	var s: Dictionary = Settings.defaults()
	s.music = 7
	s.sfx = 3
	s.ambient = 10
	s.board = "gross"
	s.bot_speed = "fast"
	s.ui_scale = 110
	s.welcomed = true
	Settings.save_settings(s, out.path_join("settings.cfg"))
	var s2: Dictionary = Settings.defaults()
	s2.music = 1
	s2.sfx = 5
	s2.ambient = 0
	Settings.save_settings(s2, out.path_join("settings_leise.cfg"))
	for board in ["standard", "gross", "riesig"]:
		await _classic(board)
	await _archipel()
	print("ALTSTAENDE fertig: ", out)
	quit(0)


func _new_main(dir: String) -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await _frames(3)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.set("game_seed", 4242)
	_main.settings_path = ""
	_main.saves_dir = dir
	root.add_child(_main)
	await _frames(3)


func _wait_screen(name: String) -> bool:
	for i in 400:
		if _main.screen() == name:
			return true
		await process_frame
	return false


func _start(dir: String, values: Dictionary):
	await _new_main(dir)
	SaveSlots.dir = dir
	for s in range(1, SaveSlots.SLOTS + 1):
		SaveSlots.delete(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var built: Array = TestSetup.build(0, values, rng)
	_main.call("_start_game", built[0], built[1])
	if not await _wait_screen("game"):
		push_error("Partie startet nicht: %s" % str(values))
		return null
	await _frames(10)
	return _main.get("_game")


## Bot spielt (nur Logik), bis cond(g) wahr ist.
func _advance(g, cond: Callable, bot) -> bool:
	for i in 20000:
		if cond.call(g):
			return true
		if g.phase == Game.Phase.GAME_OVER:
			return false
		if g.phase == Game.Phase.START_ROLL:
			g.roll_for_order()
		else:
			bot.step(g)
	return false


func _hand(g, p: int) -> int:
	var n := 0
	for r in Res.COUNT:
		n += g.players[p].res[r]
	return n


func _give(g, p: int, count: int) -> void:
	var r := 0
	while count > 0:
		if g.bank[r % Res.COUNT] > 0:
			g.bank[r % Res.COUNT] -= 1
			g.players[p].res[r % Res.COUNT] += 1
			count -= 1
		r += 1


func _save(gs, slot: int, dir: String, name: String) -> void:
	gs.save_slot = slot
	var err: String = gs.save_now()
	if err != "":
		push_error("%s: %s" % [name, err])
		return
	DirAccess.copy_absolute(dir.path_join("slot_%d.json" % slot), out.path_join("%s.json" % name))
	print("  ", name, ": Phase ", gs.game.phase, ", Zug ", gs.game.turn_number)


func _classic(board: String) -> void:
	var dir := "user://alt_gen_%s_%d" % [board, OS.get_process_id()]
	var gs = await _start(dir, {"mode": "bots", "opponents": 3, "board": board, "speed": "fast"})
	if gs == null:
		return
	var g = gs.game
	if g.is_connected("event", gs._on_event):
		g.event.disconnect(gs._on_event)
	var bot = Bot.new(5)
	# Laufend: ein paar Runden, dann vor dem Wurf.
	_advance(g, func(x): return x.turn_number >= 9 and x.phase == Game.Phase.ROLL, bot)
	_advance(g, func(x): return x.phase == Game.Phase.MAIN, bot)
	_save(gs, 1, dir, "%s_laufend" % board)
	# Offenes Angebot an den nächsten Spieler.
	var me: int = g.active
	var give := Res.empty()
	for r in Res.COUNT:
		if g.players[me].res[r] > 0:
			give[r] = 1
			break
	if not give.has(1):
		_give(g, me, 1)
		give[0] = 1
	var to: int = (me + 1) % g.players.size()
	var want := Res.empty()
	var wr: int = (give.find(1) + 1) % Res.COUNT
	if g.players[to].res[wr] == 0:
		g.bank[wr] -= 1
		g.players[to].res[wr] += 1
	want[wr] = 1
	var r1: Dictionary = g.propose_trade(to, give, want)
	if g.phase == Game.Phase.TRADE_PENDING:
		_save(gs, 2, dir, "%s_handel" % board)
	else:
		push_error("%s: kein offenes Angebot (%s)" % [board, str(r1)])
		g.cancel_trade()
	# Abwurf: weiter bis zum nächsten Wurf, zwei Spielern viele Karten, eine 7.
	_advance(g, func(x): return x.phase == Game.Phase.ROLL, bot)
	var a: int = g.active
	_give(g, a, maxi(0, 9 - _hand(g, a)))
	_give(g, (a + 2) % g.players.size(), maxi(0, 10 - _hand(g, (a + 2) % g.players.size())))
	g.roll(7)
	if g.phase == Game.Phase.DISCARD:
		_save(gs, 3, dir, "%s_abwurf" % board)
	else:
		push_error("%s: kein Abwurf (Phase %d)" % [board, g.phase])
	# Räuber (Sturm versetzen) und Klau.
	_advance(g, func(x): return x.phase == Game.Phase.MOVE_STORM, bot)
	_save(gs, 4, dir, "%s_raeuber" % board)
	_advance(g, func(x): return x.phase in [Game.Phase.STEAL, Game.Phase.MAIN], bot)
	if g.phase == Game.Phase.STEAL:
		SaveSlots.delete(1)
		_save(gs, 1, dir, "%s_klau" % board)
	await _frames(2)


func _archipel() -> void:
	var dir := "user://alt_gen_archipel_%d" % OS.get_process_id()
	await _new_main(dir)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var built: Array = TestSetup.build(0, {"mode": "bots", "opponents": 2}, rng)
	var options: Dictionary = built[1]
	options["mode"] = "archipel"
	_main.call("_start_game", built[0], options)
	if not await _wait_screen("game"):
		push_error("Archipel startet nicht")
		return
	await _frames(20)
	var gs = _main.get("_game")
	var ABot = load("res://scripts/archipel/a_bot.gd")
	var bot = ABot.new(3)
	var g = gs.game
	for i in 400:
		if int(g.round_no) >= 4:
			break
		bot.step(g)
	var err: String = gs.save_now()
	if err != "":
		push_error("Archipel: " + err)
		return
	var ASave = load("res://scripts/archipel/a_save.gd")
	DirAccess.copy_absolute(ASave.path(false), out.path_join("archipel.json"))
	print("  archipel: Runde ", g.round_no, ", Phase ", g.phase)
	await _frames(2)
