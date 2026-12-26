extends "res://tools/dorf_shots.gd"
## Aufbau NEU, Grafik: dieselben Standbilder einmal ohne und einmal mit dem Look-Modul (scripts/dorf/look.gd).
## Aufruf (Fenster, Zweitbildschirm):
##   godot --audio-driver Dummy --screen 1 --path . res://tools/aufbau_look_shots.tscn -- --out=<ordner> [--look] [--stufe=low]
## Ohne --look entsteht das Vorher-Bild, mit --look das Nachher-Bild. Kontaktbogen: tools/aufbau_look_bogen.py.

const Look = preload("res://scripts/dorf/look.gd")

var _look := false
var _stufe := "high"
var _baum := false
var _l


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--look":
			_look = true
		if a.begins_with("--stufe="):
			_stufe = a.get_slice("=", 1)
		if a == "--baum":
			_baum = true
	super._ready()


func _run() -> void:
	get_window().size = Vector2i(1600, 900)
	if _look:
		_l = Look.setup(scr.world, _stufe)
		print("look: Boden umbauen %.0f ms" % _l.glaetten_ms)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--tm="):
				_l.umgebung.tonemap_mode = {"filmic": Environment.TONE_MAPPER_FILMIC, "aces": Environment.TONE_MAPPER_ACES, "agx": Environment.TONE_MAPPER_AGX}[a.get_slice("=", 1)]
			if a.begins_with("--exp="):
				_l.umgebung.tonemap_exposure = float(a.get_slice("=", 1))
	if _baum:
		_zeige(scr.world, 0)
	# Wolkenschatten wandern mit der echten Zeit: für gleiche Vorher-/Nachher-Bilder aus.
	scr.world.wetter.wolken.schatten = false
	var s: Vector2 = game.players[0].start
	scr.world.hour = 15.5
	scr.world.wetter.setze_zeit(15.5)
	scr.world.wetter.sofort()
	_cam(s, 0.6, 52.0, 62.0)
	await _shot("01_start", false)
	_cam(s, 0.6, 62.0, 140.0)
	await _shot("02_weit", false)

	game.players[0].res = [60, 40, 20, 20, 10]
	var tree := _nearest("tree", s)
	var clay := _nearest("clay", s)
	game.cmd(0, "send", ["n", tree])
	game.cmd(0, "send", ["n", clay])
	_build("huette", s + Vector2(7, 3), 1)
	_forward(22.0)
	_build("huette", s + Vector2(-7, 5), 7)
	_build("acker", s + Vector2(2, 10), 0, 3.0)
	for k in 5:
		game.cmd(0, "train", [])
		_forward(16.0)
		if k == 1:
			_build("pferch", s + Vector2(-9, -4), 0, 3.0)
		if k == 3:
			_build("huette", s + Vector2(9, 8), 2)
	_forward(30.0)
	_cam(s + Vector2(0.5, 1.5), 0.75, 52.0, 58.0)
	await _shot("03_dorf", false)
	_cam(s + Vector2(1, 2), 3.6, 40.0, 30.0)
	await _shot("04_nah", false)
	_cam(s + Vector2(4, 2), 2.2, 38.0, 22.0)
	await _shot("05_ganz_nah", false)
	if _l != null:
		var t0 := Time.get_ticks_usec()
		_l.kontakt_neu()
		print("look: neu %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		t0 = Time.get_ticks_usec()
		_l._signatur = -1
		_l._pruefe()
		print("look: kontakt %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		_l.kontakt_bild.save_png(_out.path_join("kontakt.png"))
	var wald := Vector2(game.nodes[tree].x, game.nodes[tree].z)
	_cam(wald.lerp(s, 0.25), s.angle_to_point(wald) + PI * 0.5, 42.0, 34.0)
	await _shot("06_waldrand", false)
	scr.world.hour = 19.2
	scr.world.wetter.setze_zeit(19.2)
	scr.world.wetter.sofort()
	_cam(s + Vector2(0.5, 1.5), 2.0, 48.0, 50.0)
	await _shot("07_abend", false)
	get_tree().quit()


func _shot(shot_name: String, with_hud: bool) -> void:
	await super._shot(shot_name, with_hud)
	if _l != null:
		var cam := get_viewport().get_camera_3d()
		print("look: %s reichweite=%.0f kamera=%s welt=%s" % [shot_name, _l.sonne.directional_shadow_max_distance, cam, scr.world.camera])


func _zeige(n: Node, tiefe: int) -> void:
	if tiefe > 3:
		return
	var extra := ""
	if n is GeometryInstance3D:
		extra = " schatten=%d" % (n as GeometryInstance3D).cast_shadow
	if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
		extra += " mm=%d" % (n as MultiMeshInstance3D).multimesh.instance_count
	print("  ".repeat(tiefe), n.name, " <", n.get_class(), ">", extra, " kinder=", n.get_child_count())
	var k := 0
	for c in n.get_children():
		k += 1
		if k > 12:
			print("  ".repeat(tiefe + 1), "…")
			break
		_zeige(c, tiefe + 1)
