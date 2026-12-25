extends Node
## Aufbau: Standbilder der Truppen (Kasernen-Profil je Truppenart, Truppen am Räuberlager). Braucht ein Fenster.
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_truppen_shots.tscn -- --out=<ordner>

const DScreen = preload("res://scripts/dorf/d_screen.gd")

var _out := ""
var scr


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_truppen_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Mattis"}], {"test": true, "wild": "mittel"}, 7)
	scr.set_process(false)
	_run.call_deferred()


func _shot(shot_name: String) -> void:
	scr.world.update(1.0, 0.016, true)
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("dorf_truppen_shots: %s" % path)


func _run() -> void:
	for k in 10:
		await get_tree().process_frame
	var g = scr.game
	g.players[0].res = [10, 6, 4, 4, 2]
	g.players[0].arms = 2
	var at: Vector2 = g.players[0].start + Vector2(10, 4)
	for k in 48:
		var c: Vector2 = g.players[0].start + Vector2.from_angle(TAU * k / 16.0) * (9.0 + k / 16 * 3.0)
		if g.why_not_place(0, "kaserne", c.x, c.y, false) == "":
			at = c
			break
	var kas: Dictionary = g._add_building("kaserne", 0, at.x, at.y, 0, true)
	# Je Art eine fertige Truppe vor der Kaserne.
	var k := 0
	for kind in g.troop_kinds():
		var isl: Dictionary = g._add_islander(0, g._hall(0))
		isl.task = "guard"
		isl.kind = kind
		isl.hp = g.max_hp(isl)
		isl.x = at.x - 3.0 + k * 2.0
		isl.z = at.y + 4.0
		k += 1
	scr.world.sync()
	scr.world.cam_at = at
	scr.world._place_camera(true)
	scr._select(int(kas.id))
	scr._aim()
	for kind in g.troop_kinds():
		scr.hud.troop = kind
		await _shot("kaserne_" + kind)
	# Zwei Rekruten in der Ausbildung (einer halb, einer fast fertig): Balken im Profil.
	for f in [0.45, 0.85]:
		var r: Dictionary = g._add_islander(0, g._hall(0))
		r.task = "drill"
		r.kind = "wache"
		r.tk = "b"
		r.t = int(kas.id)
		r.st = "work"
		r.w = int(round(float(g.unit_of(r).drill) * f))
	scr.hud.troop = "wache"
	await _shot("kaserne_ausbildung")
	get_tree().quit(0)
