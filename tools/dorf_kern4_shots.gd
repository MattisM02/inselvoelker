extends Node
## Aufbau Runde 4: Standbilder der eingehängten Inhalte (Truppen mit Pfeil, Kulissenwald vorher/nachher, Tiere, Deko).
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_kern4_shots.tscn -- --out=<ordner> [--nur=truppen,kulisse,tiere,deko]

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const BiProps = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")

var _out := ""
var _nur: Array = ["truppen", "kulisse", "tiere", "deko"]
var scr


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--nur="):
			_nur = Array(a.get_slice("=", 1).split(","))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_kern4_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	get_window().size = Vector2i(1600, 900)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Mattis"}], {"test": true, "wild": "mittel"}, 7)
	scr.set_process(false)
	_run.call_deferred()


func _frames(n: int) -> void:
	for k in n:
		scr.world.update(1.0, 0.016, true)
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	var path := _out.path_join(shot_name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("dorf_kern4_shots: %s" % path)


func _look(at: Vector2, dist: float, pitch := -1.0, yaw := -999.0) -> void:
	var w = scr.world
	scr.game._reveal(0, at, dist * 2.0 + 10.0)
	w.cam_at = at
	w.cam_dist = dist
	if pitch > 0.0:
		w.cam_pitch = pitch
	if yaw > -999.0:
		w.cam_yaw = yaw
	w._place_camera(true)


func _run() -> void:
	await _frames(10)
	var g = scr.game
	scr.hud.visible = false
	if "truppen" in _nur:
		await _truppen(g)
	if "kulisse" in _nur:
		await _kulisse(g)
	if "tiere" in _nur:
		await _tiere(g)
	if "deko" in _nur:
		await _deko(g)
	get_tree().quit(0)


func _truppe(g, kind: String, at: Vector2) -> Dictionary:
	var isl: Dictionary = g._add_islander(0, g._hall(0))
	isl.task = "guard"
	isl.kind = kind
	isl.hp = g.max_hp(isl)
	isl.x = at.x
	isl.z = at.y
	return isl


func _truppen(g) -> void:
	var s: Vector2 = g.players[0].start + Vector2(6, 8)
	var k := 0
	for kind in ["wache", "bogenschuetze", "speertraeger", "spaeher"]:
		_truppe(g, kind, s + Vector2(k * 1.6, 0))
		k += 1
	scr.world.remember()
	_look(s + Vector2(2.4, 0), 9.0, 30.0, 0.0)
	await _shot("truppen_stehen")
	if g.camps.is_empty():
		push_error("kein Räuberlager")
		return
	var c: Dictionary = g.camps[0]
	var cc := Vector2(c.x, c.z)
	g._reveal(0, cc, 30.0)
	var dir := (Vector2(g.players[0].start) - cc).normalized()
	var ring := float(g.cfg.bandits.siege_r) - 1.0
	var made: Array = []
	k = 0
	for kind in ["bogenschuetze", "speertraeger", "spaeher", "bogenschuetze"]:
		var at := cc + dir.rotated((k - 1.5) * 0.35) * (ring + (3.0 if kind == "bogenschuetze" else 0.0))
		var isl := _truppe(g, kind, at)
		isl.post = true
		isl.px = cc.x
		isl.pz = cc.y
		made.append(isl)
		k += 1
	scr.world.remember()
	_look(cc + dir * ring * 0.6, 14.0, 32.0, atan2(dir.x, dir.y))
	# Warten, bis ein Pfeil in der Luft ist.
	var shot := 0
	for f in 600:
		scr.world.update(1.0, 0.016, true)
		await get_tree().process_frame
		if not scr.world._arrows.is_empty() and float(scr.world._arrows[0].t) > 0.12:
			await RenderingServer.frame_post_draw
			var path := _out.path_join("truppen_kampf_%d.png" % shot)
			get_viewport().get_texture().get_image().save_png(path)
			print("dorf_kern4_shots: %s" % path)
			shot += 1
			if shot >= 2:
				break
			for n in 40:
				scr.world.update(1.0, 0.016, true)
				await get_tree().process_frame
	print("dorf_kern4_shots: Pfeile in der Luft %d" % scr.world._arrows.size())


func _kulisse(g) -> void:
	g._reveal(0, Vector2(0, g.play_r * 0.85), 60.0)
	_look(Vector2(0, g.play_r * 0.92), 34.0, 35.0, PI)
	await _shot("kulisse_nachher")
	var fern := BiProps.fern("tree", 0)
	var voll := BiProps.mesh("tree", BiProps.VOLL, 0)
	for n in scr.world.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh != null and mmi.multimesh.mesh == fern:
			mmi.multimesh.mesh = voll
	await _shot("kulisse_vorher")
	for n in scr.world.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh != null and mmi.multimesh.mesh == voll and mmi.multimesh.instance_count >= 2000:
			mmi.multimesh.mesh = fern


func _tiere(g) -> void:
	# Je Schafart der Heide eine Nahaufnahme (scherbare Quellen).
	var w = scr.world
	if "SHEEP_KEYS" in w:
		var done := {}
		for sid in w._sheep:
			var nd: Dictionary = g.nodes[int(sid)]
			var key: String = w.sheep_key(nd)
			if done.has(key):
				continue
			done[key] = true
			_look(Vector2(nd.x, nd.z), 5.0, 32.0)
			await _shot("schaf_" + key)
	for kind in ["wiese", "wald", "fels", "lehm", "korn", "heide", "teich"]:
		var at := _patch(g, kind)
		if at.x > 1e5:
			continue
		_look(at, 16.0, 40.0)
		await _shot("tiere_" + kind)


func _deko(g) -> void:
	var w = scr.world
	if not "props" in w:
		return
	var done := {}
	print("dorf_kern4_shots: Beiwerk %d Teile" % w.props.size())
	for p in w.props:
		if done.has(p.typ):
			continue
		done[p.typ] = true
		_look(p.at, 22.0, 40.0)
		await _shot("deko_" + str(p.typ))


func _patch(g, kind: String) -> Vector2:
	if kind == "wiese":
		return Vector2(g.players[0].start) + Vector2(14, 10)
	if kind == "wald":
		for nd in g.nodes:
			if str(nd.kind) == "tree" and g.biome_at(nd.x, nd.z) == "wald":
				return Vector2(nd.x, nd.z) + Vector2(2, 2)
	for pt in g.patches:
		if str(pt.kind) == kind:
			return Vector2(pt.x, pt.z)
	return Vector2(1e6, 1e6)
