extends Node
## Misst, wie lange die Würfel nach dem Wurf groß in der Bildmitte stehen (braucht ein Fenster):
##   godot --path . --audio-driver Dummy --screen 1 res://tools/wuerfel_mess.tscn -- --out=entwuerfe/x --size=1920x1080 [--shots] [--sieg]
## Gibt je Modus aus: Zeit bis die Würfel aus der Bildmitte sind, bis sie fast Ruhegröße haben, bis sie liegen.
## Mit --shots zusätzlich Bilder bei 0,15 / 0,3 / 0,5 s nach dem Wurf, mit --sieg stattdessen ein Archipel-Sieg
## eines Computers (Feier, Siegtafel, Bild dahinter). Umgebungsvariable WM_TRACE=1 gibt die Bahn je Würfel aus.

const ShotSize = preload("res://tools/shot_size.gd")

var _out := "entwuerfe/wuerfel_mess"
var _tag := "720"
var _shots := false
var _sieg := false
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
		elif a == "--shots":
			_shots = true
		elif a == "--sieg":
			_sieg = true
	if ShotSize.wanted() != Vector2i.ZERO:
		_tag = "%dx%d" % [ShotSize.wanted().x, ShotSize.wanted().y]
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var seats := []
	for p in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	await _start(seats, {"mode": "archipel", "speed": "normal"})
	if _sieg:
		await _archipel_sieg()
		get_tree().quit()
		return
	await _measure("archipel")
	_main.queue_free()
	await _wait(0.3)
	await _start(seats, {"speed": "normal"})
	for i in 60:
		if _main._game.view._game.buildings.size() >= 8:
			break
		await _wait(0.5)
	await _wait(1.0)
	await _measure("klassisch")
	get_tree().quit()


func _measure(mode: String) -> void:
	var s = _main._game
	var view = s.view
	s.set_process(false)
	view.set_dice(5, 3)
	await _wait(0.3)
	var rest: Rect2 = view.dice_screen_rect()
	view.await_dice()
	await _wait(0.6)
	var hover: Rect2 = view.dice_screen_rect()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var mid := Rect2(vp * Vector2(0.3, 0.25), vp * Vector2(0.4, 0.5))
	# In Spielzeit gemessen (feste Schritte), damit eine langsame Maschine nichts verfälscht.
	view.set_process(false)
	view.throw_dice(5, 3, 1.0, 0.0)
	var t := 0.0
	var t_mid := -1.0
	var t_small := -1.0
	var shot_at := [0.15, 0.3, 0.5]
	while view.dice_mode() == "throw":
		view._update_dice(1.0 / 60.0)
		t += 1.0 / 60.0
		var r: Rect2 = view.dice_screen_rect()
		if OS.has_environment("WM_TRACE") and int(round(t * 60.0)) % 3 == 0:
			var ds := []
			for n in view._die_nodes():
				var px: Vector2 = view.camera().unproject_position(n.global_position)
				var ed: Vector2 = view.camera().unproject_position(n.global_position + view.camera().global_basis.x * 0.5 * n.global_basis.get_scale().x)
				ds.append("%s/%d" % [px.round(), int(px.distance_to(ed))])
			print("  t=%.2f %s" % [t, " ".join(ds)])
		if t_mid < 0.0 and not r.intersects(mid):
			t_mid = t
		if t_small < 0.0 and r.size.y <= rest.size.y * 1.5:
			t_small = t
		if _shots and not shot_at.is_empty() and t >= shot_at[0]:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%03d_%s.png" % [mode, int(shot_at[0] * 100), _tag]))
			shot_at.pop_front()
	var t_land := t
	view.set_process(true)
	print("MESS %s %s: schwebend %.0f px, liegend %.0f px | aus der Mitte %.2f s | fast Ruhegröße %.2f s | liegt %.2f s" % [mode, _tag, hover.size.y, rest.size.y, t_mid, t_small, t_land])


## Archipel: Computer 1 gewinnt mit fertigem Monument; Bilder der Feier, der Tafel und dahinter.
func _archipel_sieg() -> void:
	var s = _main._game
	var g = s.game
	g.players[1].monument = g.monument_stages(1)
	g.winner = 1
	s.vm.refresh(g)
	s.extras.sync()
	await _wait(0.5)
	s._show_over()
	await _wait(1.5)
	await _shot("archipel_feier")
	s._show_over_panel()
	for i in 600:
		if not is_instance_valid(s._party) or not s._party._moving:
			break
		await get_tree().process_frame
	await _wait(0.3)
	await _shot("archipel_tafel")
	s.hud.visible = false
	if is_instance_valid(s._victory):
		s._victory.visible = false
	await _shot("archipel_dahinter")


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%s.png" % [n, _tag]))


func _start(seats: Array, opts: Dictionary) -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = ""
	add_child(_main)
	await _wait(0.5)
	_main._start_game(seats, opts)
	for i in 100:
		if _main._game != null:
			break
		await _wait(0.2)
	await _wait(2.0)
	if ShotSize.apply(get_window(), ShotSize.wanted()):
		await _wait(1.0)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
