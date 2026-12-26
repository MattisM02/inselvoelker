extends Node
## Aufbau („Dorf“): Standbilder der Tierwelt zum Nachstellen der Dichte (TierArt.DICHTE in
## scripts/aufbau/inhalt/tiere/tier_art.gd). Deckt das ganze Land auf, zählt die Tiere und legt je Landschaft ein
## Bild ohne Beschriftung ab; die Kamera steht bei jedem Lauf an denselben Stellen. Braucht ein Fenster.
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/tiere_dichte_shots.tscn -- --out=<ordner>

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const TierArt = preload("res://scripts/aufbau/inhalt/tiere/tier_art.gd")

var _out := ""
var scr


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("tiere_dichte_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "bergvolk", "bot": false, "name": "Mattis"}], {"test": true}, 7)
	scr.set_process(false)
	_run.call_deferred()


func _run() -> void:
	var game = scr.game
	var wd = scr.world
	# Alles aufdecken: Sonst liegt die Wolkendecke über dem Wild.
	for p in game.seen.size():
		var alles: PackedByteArray = game.seen[p]
		alles.fill(1)
		game.seen[p] = alles
		game.seen_rev[p] = int(game.seen_rev[p]) + 1
	wd.hour = 10.0
	wd.wetter.setze("klar", 1.0, 0.0)
	wd.wetter.setze_naesse(0.0)
	wd.wetter.setze_zeit(10.0)
	wd.wetter.sofort()
	wd.sync()
	if wd.has_node("Nebel"):  # i18n: aus
		wd.get_node("Nebel").visible = false  # i18n: aus
	var je_art := {}
	for id in wd.leben.ids():
		je_art[wd.leben.art_von(id)] = int(je_art.get(wd.leben.art_von(id), 0)) + 1
	var schafe := 0
	for art in wd.SHEEP_KEYS:
		schafe += int(je_art.get(art, 0))
	print("TIERE_DICHTE %.2f TIERE %d ARTEN %d (davon %d scherbare Schafe)" % [TierArt.DICHTE, wd.leben.anzahl(), je_art.size(), schafe])
	# Feste Stellen: der erste Waldfleck des Wilds (gleiche Würfelfolge wie d_world) und je Landschaft der erste Fleck.
	var orte := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for k in 200:
		var at := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, game.half - 20.0)
		if game.biome_at(at.x, at.y) == "wald":
			orte["wald"] = at
			break
	for pt in game.patches:
		if str(pt.kind) in ["wiese", "heide", "fels", "korn", "teich"] and not orte.has(str(pt.kind)):
			orte[str(pt.kind)] = Vector2(pt.x, pt.z)
	for kind in orte:
		wd.cam_at = orte[kind]
		wd.cam_yaw = 0.6
		wd.cam_pitch = 42.0
		wd.cam_dist = 34.0
		wd._place_camera(true)
		scr.hud.visible = false
		wd.mark("", -1)
		for k in 20:
			wd.update(1.0, 0.016, true)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := _out.path_join("tiere_%s.png" % kind)
		get_viewport().get_texture().get_image().save_png(path)
		print("tiere_dichte_shots: ", path)
	get_tree().quit()
