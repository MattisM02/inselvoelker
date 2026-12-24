extends Node
## Standbilder von Hügel und Teich im Dorf (Kontrolle des Geländes). Mit Fenster:
##   godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_gelaende_shots.tscn -- --out=<ordner>

const DScreen = preload("res://scripts/dorf/d_screen.gd")

var _out := "user://"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	get_viewport().get_texture().get_image().save_png(_out.path_join(name))
	print("Bild: ", _out.path_join(name))


func _run() -> void:
	get_window().size = Vector2i(1920, 1080)
	var scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Eins"},
		{"device": -10, "people": "bergvolk", "bot": true, "level": "medium"}], {"test": true, "fresh": true}, 7)
	await _frames(20)
	var s: Vector2 = scr.game.players[0].start
	# Nebel: Blick von oben über das eigene Dorf, ringsum Wolken.
	var k0 = scr.world.view_kam(0)
	k0.at = s
	k0.dist = 120.0
	scr.world.cam_at = s
	scr.world.cam_dist = 120.0
	scr.world._place_camera(true)
	await _frames(30)
	await _shot("nebel.png")
	for kind in ["teich", "huegel"]:
		var best = null
		for pt in scr.game.patches:
			if str(pt.kind) == kind and (best == null or s.distance_to(Vector2(pt.x, pt.z)) < s.distance_to(Vector2(best.x, best.z))):
				best = pt
		if best == null:
			continue
		scr.game._reveal(0, Vector2(best.x, best.z), float(best.r) + 30.0)
		var k = scr.world.view_kam(0)
		k.at = Vector2(best.x, best.z)
		k.dist = 34.0 if kind == "teich" else 60.0
		scr.world.cam_at = k.at
		scr.world.cam_dist = k.dist
		scr.world._place_camera(true)
		await _frames(30)
		await _shot("gelaende_%s.png" % kind)
	# Räuberlager: eines am Feuer, dann ein Trupp unterwegs.
	if not scr.game.camps.is_empty():
		var c: Dictionary = scr.game.camps[0]
		scr.game._reveal(0, Vector2(c.x, c.z), 26.0)
		var k2 = scr.world.view_kam(0)
		k2.at = Vector2(c.x, c.z)
		k2.dist = 22.0
		scr.world.cam_at = k2.at
		scr.world.cam_dist = k2.dist
		scr.world._place_camera(true)
		await _frames(30)
		await _shot("lager.png")
		c.pt = 0
		c.px = float(c.x) + 5.0
		c.pz = float(c.z) + 2.0
		scr.world.remember()
		c.px = float(c.x) + 5.3
		await _frames(20)
		await _shot("lager_trupp.png")
	var h: Dictionary = scr.game.hero_of(0)
	if not h.is_empty():
		var k3 = scr.world.view_kam(0)
		k3.at = Vector2(h.x, h.z)
		k3.dist = 12.0
		scr.world.cam_at = k3.at
		scr.world.cam_dist = 12.0
		scr.world._place_camera(true)
		await _frames(30)
		await _shot("anfuehrer.png")
	scr._show_won(0)
	await _frames(4)
	await _shot("sieg.png")
	get_tree().quit()
