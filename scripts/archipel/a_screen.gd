extends Node3D
## Spielbildschirm des Testmodus Archipel (Inselvölker 2.0). Eigene Steuerung neben dem heutigen
## game_screen.gd: gleiche Signale und Eigenschaften, damit main.gd beide gleich startet.
## Die Karte zeigt die heutige Brett-Ansicht (über a_view_model.gd), alles Zusätzliche a_extras.gd.

signal finished
signal quit_to_menu
signal rematch_requested
signal settings_changed(values: Dictionary)

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const AViewModel = preload("res://scripts/archipel/a_view_model.gd")
const AExtras = preload("res://scripts/archipel/a_extras.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const BoardNav = preload("res://scripts/game/board_nav.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const WoodButton = preload("res://scripts/ui/wood_button.gd")

## Sekunden, die der Ertrag nach dem Wurf stehen bleibt.
const YIELD_SECONDS := 1.7
const BOT_STEP := 0.55
const BOT_BUILD := 0.9
## Namen der Monumente (stehen in data/archipel.json; hier für die Übersetzung aufgeführt).
const MONUMENT_NAMES: Array = ["Bergfried", "Baumhalle", "Großes Kontor", "Leuchtturm"]
const BUILT_NAMES := {
	"road": "einen Weg", "village": "ein Dorf", "prod": "ein Ertragsgebäude", "workshop": "eine Werkstatt",
	"upgrade": "einen Ausbau", "harbor": "einen Hafen", "ship": "ein Schiff", "cross": "ein Dorf in der Ferne",
	"post": "einen Handelsposten", "monument": "eine Stufe des Monuments",
}

var settings := {}
var settings_path := ""
var save_slot := 0
var fly_in := false
var seats: Array = []
var options := {}
var game: AGame
var vm: AViewModel
var view: BoardView
var extras: AExtras
var hud: AHud
var bot: ABot
## "roll", "dice", "yield", "pick", "main", "bot", "over"
var mode := ""
## Tests setzen 0: dann läuft alles ohne Wartezeiten und ohne Würfel-Animation.
var bot_delay := -1.0
var pause_menu: PauseMenu
var _pause_layer: CanvasLayer
var _pause_device := 0
var _canvas: CanvasLayer
var _token := 0
var _pending := Callable()
var _nav := BoardNav.new()
var _pick_kind := ""
var _pick_ids: Array = []
var _pick_fn := Callable()
var _pick_back := Callable()
var _sel := -1
var _throwing: Array = []
var _over_buttons: Array = []
var _over_index := 0
var _over_panel: Control


func start(seat_list: Array, opts: Dictionary, seed_value := -1) -> void:
	seats = seat_list
	options = opts
	var peoples: Array = []
	var names: Array = []
	for s in seats:
		peoples.append(str(s.people))
		names.append(str(s.get("name", "")))
	var sd: int = seed_value if seed_value >= 0 else int(randi() >> 1)
	game = AGame.new()
	var err := game.setup(AGame.load_config(), peoples, sd, names)
	if err != "":
		push_error("Archipel: " + err)
		finished.emit.call_deferred()
		return
	bot = ABot.new(sd + 1)
	_begin()


func _begin() -> void:
	if bot_delay < 0.0:
		bot_delay = speed_scale()
	vm = AViewModel.new()
	vm.setup(game)
	for p in seats.size():
		vm.players[p].player_name = PlayerState.BOT_NAME if is_bot(p) else str(seats[p].get("name", ""))
	view = BoardView.new()
	view.fit_margins = [AHud.LEFT + AHud.PANEL_W + 10.0, 56, 12, 130]
	view.piece_symbols = bool(settings.get("piece_symbols", true))
	add_child(view)
	view.dice_rest = Vector2(get_viewport().get_visible_rect().size.x - 150.0, 150.0)
	view.build(vm)
	view.dice_landed.connect(_land)
	view.dice_hit.connect(func(strength: float): Audio.play_dice_hit(strength))
	var colors: Array = []
	var names: Array = []
	for ps in vm.players:
		colors.append(ps.color())
		names.append(ps.people_name() if ps.is_computer() else ps.short_name())
	extras = AExtras.new()
	extras.reduced = bool(settings.get("reduce_motion", false))
	extras.setup(game, colors)
	add_child(extras)
	extras.sync()
	_canvas = CanvasLayer.new()
	add_child(_canvas)
	hud = AHud.new()
	_canvas.add_child(hud)
	hud.setup(game, colors, names)
	game.event.connect(_on_event)
	InputRouter.pressed.connect(_on_pressed)
	InputRouter.pointer_moved.connect(_on_pointer)
	InputRouter.wheel.connect(_on_wheel)
	InputRouter.pointer_drag.connect(_on_drag)
	InputRouter.camera_home.connect(_on_camera_home)
	Audio.attach(null)
	Audio.set_music("game")
	_advance()


func _exit_tree() -> void:
	for pair in [[InputRouter.pressed, _on_pressed], [InputRouter.pointer_moved, _on_pointer], [InputRouter.wheel, _on_wheel],
			[InputRouter.pointer_drag, _on_drag], [InputRouter.camera_home, _on_camera_home]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])


# ---------------------------------------------------------------- Hilfen

func is_bot(p: int) -> bool:
	return p >= 0 and p < seats.size() and bool(seats[p].get("bot", false))


func speed_scale() -> float:
	match str(options.get("speed", "normal")):
		"very_fast":
			return 0.25
		"fast":
			return 0.5
		"slow":
			return 2.0
	return 1.0


func instant() -> bool:
	return bot_delay <= 0.0


func victory_open() -> bool:
	return mode == "over"


func player_name(p: int) -> String:
	var ps = vm.players[p]
	return ps.people_name() if ps.is_computer() else ps.short_name()


func _owns(device: int) -> bool:
	var p := game.current
	if mode == "over":
		for s in seats:
			if not bool(s.get("bot", false)) and int(s.device) == device:
				return true
		return false
	return not is_bot(p) and int(seats[p].device) == device


func _kind() -> String:
	var p := game.current
	if is_bot(p):
		for s in seats:
			if not bool(s.get("bot", false)):
				return InputRouter.device_kind(int(s.device))
		return "keyboard"
	return InputRouter.device_kind(int(seats[p].device))


## Führt fn nach secs aus; ein neuer Aufruf verdrängt den alten. Während der Pause wartet der Schritt.
func _after(secs: float, fn: Callable) -> void:
	_token += 1
	var token := _token
	var run := func():
		if token != _token or not is_inside_tree():
			return
		if is_paused():
			_pending = fn
			return
		fn.call()
	if secs <= 0.0:
		run.call_deferred()
	else:
		get_tree().create_timer(secs).timeout.connect(run)


func _world_px(pos: Vector3) -> Vector2:
	var cam := view.camera()
	if cam == null or not cam.is_inside_tree():
		return get_viewport().get_visible_rect().size * 0.5
	return cam.unproject_position(pos)


## Gleicht Karte, Figuren und HUD mit dem Spielstand ab; neu entdecktes Land baut die Karte neu.
func _refresh() -> void:
	if vm.refresh(game):
		var z := view.zoom()
		view.build(vm)
		view.zoom_by(z - view.zoom())
	else:
		view.sync(vm)
	extras.sync()
	hud.refresh()
	var who := player_name(game.current)
	hud.set_top(tr("Runde %d  ·  Am Zug: %s") % [game.round_no + 1, who])


# ---------------------------------------------------------------- Ablauf

func _advance() -> void:
	_refresh()
	view.set_targets("", [], Color.WHITE)
	match game.phase:
		AGame.Phase.GAME_OVER:
			_show_over()
		AGame.Phase.ROLL:
			_start_roll()
		AGame.Phase.STORM:
			_start_storm()
		AGame.Phase.MAIN:
			if is_bot(game.current):
				mode = "bot"
				view.set_dice(0, 0)
				hud.set_actions([])
				hud.set_hints(_kind(), "LB/RB: Zoom · +: Pause")
				_after(BOT_STEP * bot_delay, _bot_step)
			else:
				_show_main()


func _start_roll() -> void:
	mode = "roll"
	hud.set_actions([])
	if not instant():
		view.await_dice()
	if is_bot(game.current):
		hud.set_info(tr("%s würfelt …") % player_name(game.current))
		hud.set_hints(_kind(), "LB/RB: Zoom · +: Pause")
		_after(0.5 * bot_delay, _throw)
	else:
		hud.set_info(tr("%s: Würfeln!") % player_name(game.current))
		hud.set_hints(_kind(), "A: würfeln · LB/RB: Zoom · +: Pause")
		Audio.play("your_turn")


func _throw() -> void:
	if mode != "roll":
		return
	mode = "dice"
	_throwing = [game.rng.randi_range(1, 6), game.rng.randi_range(1, 6)]
	if instant():
		_land()
		return
	Audio.play_dice_shake()
	view.throw_dice(_throwing[0], _throwing[1], 1.0 / maxf(0.4, bot_delay) if is_bot(game.current) else 1.0)


func _land() -> void:
	if mode != "dice":
		return
	mode = "yield"
	game.roll_with(_throwing[0], _throwing[1])
	hud.refresh()
	if game.phase == AGame.Phase.STORM:
		_advance()
		return
	hud.set_hints(_kind(), "A: weiter · LB/RB: Zoom · +: Pause")
	_after(YIELD_SECONDS * bot_delay, _advance)


func _start_storm() -> void:
	var p := game.current
	if is_bot(p):
		mode = "bot"
		hud.set_info(tr("%s versetzt den Sturm …") % player_name(p))
		_after(BOT_BUILD * bot_delay, func():
			bot.step(game)
			_advance())
		return
	_pick_board("hex", game.storm_targets(), "Sieben! Wähle ein Feld für den Sturm.", func(hi: int):
		game.move_storm(hi)
		_advance())


func _bot_step() -> void:
	if mode != "bot" or game.phase != AGame.Phase.MAIN:
		return
	var what := bot.step(game)
	if what == "end" or what == "over" or game.phase != AGame.Phase.MAIN:
		_advance()
		return
	_refresh()
	var slow := what != "trade" and what != "assign"
	_after((BOT_BUILD if slow else BOT_STEP) * bot_delay, _bot_step)


func _show_main() -> void:
	mode = "main"
	view.set_dice(0, 0)
	hud.set_actions(_main_actions(), true)
	hud.set_hints(_kind(), "A: wählen · LB/RB: Zoom · +: Pause")


func _main_actions() -> Array:
	return [
		{"id": "end", "text": "Zug beenden", "info": "Der nächste Spieler ist dran."},
	]


func _do_action(id: String) -> void:
	match id:
		"end":
			Audio.play("end_turn")
			game.end_turn()
			_advance()


# ---------------------------------------------------------------- Auswahl auf der Karte

func _pick_board(kind: String, ids: Array, prompt: String, on_pick: Callable, on_back := Callable()) -> void:
	mode = "pick"
	_pick_kind = kind
	_pick_ids = ids
	_pick_fn = on_pick
	_pick_back = on_back
	_nav.reset()
	hud.set_actions([])
	hud.set_info(prompt)
	hud.set_hints(_kind(), "A: wählen · B: zurück · LB/RB: Zoom" if on_back.is_valid() else "A: wählen · LB/RB: Zoom · +: Pause")
	view.set_targets(kind, ids, vm.players[game.current].color())
	_sel = view.step_selection(kind, ids, -1, Vector2.ZERO) if not ids.is_empty() else -1
	view.set_selected(_sel)
	if ids.is_empty() and on_back.is_valid():
		on_back.call()


func _pick_input(cmd: StringName, device: int) -> void:
	if BoardNav.is_dir(cmd):
		_sel = _nav.step(view, _pick_kind, _pick_ids, _sel, device, InputRouter.nav_vector(device, cmd))
		view.set_selected(_sel)
	elif cmd == &"x":
		_sel = view.cycle_selection(_pick_kind, _pick_ids, _sel)
		view.set_selected(_sel)
	elif cmd == &"accept" and _sel >= 0:
		var fn := _pick_fn
		view.set_targets("", [], Color.WHITE)
		fn.call(_sel)
	elif cmd == &"back" and _pick_back.is_valid():
		view.set_targets("", [], Color.WHITE)
		_pick_back.call()


# ---------------------------------------------------------------- Ereignisse des Regelkerns

func _on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"yield":
			_show_yield(d)
		"storm_pending":
			Audio.play_storm_sting()
		"storm_moved":
			hud.toast(tr("%s versetzt den Sturm.") % player_name(int(d.player)))
			Audio.play("storm")
		"merchant":
			hud.toast(tr("Pasch! Der Händler besucht %s.") % player_name(int(d.player)))
		"route_blocked":
			hud.toast(tr("Der Sturm blockiert einen Seeweg von %s.") % player_name(int(d.player)))
		"built":
			_show_built(d)
		"revealed":
			if not (d.get("islands", []) as Array).is_empty():
				hud.toast(tr("%s entdeckt neues Land!") % player_name(int(d.player)))
				Audio.play("bonus")
		"game_over":
			if int(d.winner) >= 0:
				Audio.play("win")


func _show_yield(d: Dictionary) -> void:
	var gains: Array = d.get("gains", [])
	var sum := int(d.get("sum", 0))
	if gains.is_empty():
		hud.set_info(tr("Gewürfelt: %d – kein Ertrag.") % sum)
		return
	hud.set_info(tr("Gewürfelt: %d – Ertrag!") % sum)
	if instant():
		return
	var shown := 0
	for g in gains:
		var hi := int(g.get("hex", -1))
		var n := int(g.get("kept", g.get("n", 0))) + int(g.get("depot", 0))
		if hi < 0 or n <= 0 or not game.visible.has(hi):
			continue
		var s := int(g.get("slot", AGame.CENTER_SLOT))
		var pos := extras.slot_pos(hi, s if s >= 0 else AGame.CENTER_SLOT) + Vector3(0, 0.25, 0)
		hud.pop(_world_px(pos), int(g.good), n, int(g.player), 0.06 * shown)
		shown += 1
	if shown > 0:
		Audio.play("card_gain")


func _show_built(d: Dictionary) -> void:
	var p := int(d.get("player", game.current))
	var what := str(d.get("what", ""))
	match what:
		"road":
			Audio.play("build_road")
		"monument":
			Audio.play("vp")
		_:
			Audio.play("build_settlement")
	if is_bot(p) and BUILT_NAMES.has(what):
		hud.toast(tr("%s baut %s.") % [player_name(p), tr(BUILT_NAMES[what])], 1.8)


# ---------------------------------------------------------------- Spielende

func _show_over() -> void:
	mode = "over"
	_token += 1
	hud.set_actions([])
	hud.set_hints(_kind(), "A: wählen")
	var w := game.winner
	_over_panel = PanelContainer.new()
	UITheme.menu_panel(_over_panel)
	AHud._place(_over_panel, 0.5, 0.5, Rect2(-280, -160, 560, 320))
	_over_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_over_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_over_panel.add_child(box)
	var title := UITheme.title_label(tr("%s gewinnt!") % player_name(w) if w >= 0 else "Unentschieden", 34)
	box.add_child(title)
	var text := UITheme.label(tr("Das Monument „%s“ ist vollendet.") % tr(game.monument_name(w)) if w >= 0 else "Niemand hat sein Monument vollendet.", "body")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(text)
	_over_buttons.clear()
	for item in [["rematch", "Nochmal"], ["lobby", "Zur Lobby"], ["menu", "Hauptmenü"]]:
		var b := WoodButton.new()
		b.custom_minimum_size = Vector2(300, 50)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.setup(item[0], item[1])
		box.add_child(b)
		_over_buttons.append(b)
	_over_index = 0
	_over_focus()


func _over_focus() -> void:
	for i in _over_buttons.size():
		_over_buttons[i].focused = i == _over_index


func _over_choose() -> void:
	var id: String = _over_buttons[_over_index].id
	_over_buttons[_over_index].press()
	match id:
		"rematch":
			rematch_requested.emit()
		"lobby":
			finished.emit()
		"menu":
			quit_to_menu.emit()


# ---------------------------------------------------------------- Pause

func is_paused() -> bool:
	return pause_menu != null


func open_pause(device: int) -> void:
	if is_paused():
		return
	_pause_device = device
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 10
	add_child(_pause_layer)
	pause_menu = PauseMenu.new()
	pause_menu.can_save = false
	pause_menu.kind = InputRouter.device_kind(device)
	pause_menu.settings = settings
	pause_menu.settings_path = settings_path
	pause_menu.show_main()
	_pause_layer.add_child(pause_menu)
	pause_menu.resumed.connect(close_pause)
	pause_menu.options_changed.connect(func(v: Dictionary):
		settings = v
		extras.reduced = bool(v.get("reduce_motion", false))
		settings_changed.emit(v))
	pause_menu.quit_confirmed.connect(func():
		close_pause()
		quit_to_menu.emit())
	Audio.play("pause")


func close_pause() -> void:
	if not is_paused():
		return
	_pause_layer.queue_free()
	_pause_layer = null
	pause_menu = null
	if _pending.is_valid():
		var fn := _pending
		_pending = Callable()
		_after(0.2, fn)


# ---------------------------------------------------------------- Eingabe

func _on_pressed(device: int, cmd: StringName) -> void:
	if game == null or hud == null:
		return
	if is_paused():
		if device == _pause_device:
			pause_menu.handle(cmd)
		return
	if cmd == &"start" or (cmd == &"back" and InputRouter.is_escape(device, cmd) and mode != "pick"):
		open_pause(device)
		return
	if cmd == &"lb":
		view.zoom_by(-BoardView.ZOOM_STEP)
		return
	if cmd == &"rb":
		view.zoom_by(BoardView.ZOOM_STEP)
		return
	if not _owns(device):
		return
	match mode:
		"roll":
			if cmd == &"accept":
				_throw()
		"yield":
			if cmd == &"accept":
				_token += 1
				_advance()
		"pick":
			_pick_input(cmd, device)
		"main":
			match cmd:
				&"left":
					hud.move_action(-1)
				&"right":
					hud.move_action(1)
				&"accept":
					if hud.action_enabled():
						hud.press_action()
						_do_action(hud.current_action())
					else:
						Audio.play("not_allowed")
		"over":
			match cmd:
				&"up":
					_over_index = wrapi(_over_index - 1, 0, _over_buttons.size())
					_over_focus()
				&"down":
					_over_index = wrapi(_over_index + 1, 0, _over_buttons.size())
					_over_focus()
				&"accept":
					_over_choose()


func _on_pointer(pos: Vector2) -> void:
	if game == null or hud == null:
		return
	if is_paused():
		var cmd: StringName = pause_menu.hover(pos)
		if cmd != &"":
			InputRouter.claim_pointer(cmd)
		return
	match mode:
		"roll":
			if not is_bot(game.current):
				InputRouter.claim_pointer()
		"main":
			if hud.hover_action(pos):
				InputRouter.claim_pointer()
		"pick":
			var id: int = view.target_at(pos)
			if id >= 0:
				if id != _sel:
					_sel = id
					view.set_selected(id, false)
				InputRouter.claim_pointer()
		"over":
			for i in _over_buttons.size():
				if _over_buttons[i].get_global_rect().has_point(pos):
					_over_index = i
					_over_focus()
					InputRouter.claim_pointer()


func _on_wheel(step: int, pos: Vector2) -> void:
	if view != null and not is_paused():
		view.zoom_at(pos, -BoardView.ZOOM_STEP * step)


func _on_drag(button: int, rel: Vector2, pos: Vector2) -> void:
	if view == null or is_paused():
		return
	if button == MOUSE_BUTTON_RIGHT:
		view.rotate_by(-rel.x * BoardView.YAW_PER_PX)
	else:
		view.pan_screen(pos - rel, pos)


func _on_camera_home() -> void:
	if view != null:
		view.reset_view()
