extends "res://tools/dorf_shots.gd"
## Aufbau NEU, Grafik Runde 3: feste Standbilder für Boden und Schatten (Vorher-/Nachher-Vergleich).
## Boden hoch, mittel und nah je Landschaft; dazu laufende Insulaner und Tiere nah und aus Spielabstand.
## Aufruf (Fenster, Zweitbildschirm):
##   godot --audio-driver Dummy --screen 1 --path . res://tools/aufbau_grafik3_shots.tscn -- --out=<ordner>
## Vergleichsbogen mit Streifen unter dem Bild: tools/aufbau_grafik3_bogen.py.


func _run() -> void:
	get_window().size = Vector2i(1600, 900)
	# Wolkenschatten wandern mit der echten Zeit: für gleiche Vorher-/Nachher-Bilder aus.
	scr.world.wetter.wolken.schatten = false
	var s: Vector2 = game.players[0].start
	_zeit(15.5)
	_cam(s, 0.6, 62.0, 140.0)
	await _shot("01_hoch", false)
	_cam(s, 0.6, 52.0, 62.0)
	await _shot("02_mittel", false)
	var orte := {"03_wald_nah": "tree", "04_fels_nah": "rock", "05_lehm_nah": "clay", "06_korn_nah": "grain", "07_heide_nah": "schaf"}
	for name in orte:
		var id := _nearest(str(orte[name]), s)
		if id < 0:
			continue
		var at := Vector2(game.nodes[id].x, game.nodes[id].z)
		_zeige(at)
		_cam(at, s.angle_to_point(at) + PI * 0.5, 40.0, 24.0)
		await _shot(name, false)
	_cam(s + Vector2(9, -7), 0.9, 44.0, 22.0)
	await _shot("08_wiese_nah", false)

	# Bewegte Figuren: Insulaner zu Holz und Lehm schicken, kurz laufen lassen, dann einen Läufer suchen.
	var tree := _nearest("tree", s)
	var clay := _nearest("clay", s)
	if tree >= 0:
		game.cmd(0, "send", ["n", tree])
	if clay >= 0:
		game.cmd(0, "send", ["n", clay])
	_forward(2.5)
	var wer := _laeufer()
	if wer != Vector2.INF:
		_cam(wer, 0.8, 42.0, 22.0)
		await _shot("09_figur_nah", false)
		_cam(wer, 0.8, 50.0, 40.0)
		await _shot("10_figur_mittel", false)
		_cam(wer, 0.8, 52.0, 62.0)
		await _shot("11_figur_spiel", false)
		_zeit(18.6)
		_cam(wer, 2.2, 42.0, 24.0)
		await _shot("12_figur_abend", false)
		_zeit(15.5)
	# Tiere: das nächste Tier am Dorf, nah und aus Spielabstand.
	var tier := _tier(s)
	if tier != Vector2.INF:
		_cam(tier, 0.4, 42.0, 22.0)
		await _shot("13_tier_nah", false)
		_cam(tier, 0.4, 52.0, 50.0)
		await _shot("14_tier_spiel", false)
	_zeit(8.0)
	_cam(s, 1.2, 46.0, 44.0)
	await _shot("15_morgen", false)
	get_tree().quit()


## Deckt das Land um einen Ort auf (sonst liegt es am Anfang unter dem Nebel des Unerkundeten).
func _zeige(at: Vector2) -> void:
	game._reveal(0, at, 34.0)
	game.tick += 3
	scr.world._update_fog()


func _zeit(stunde: float) -> void:
	scr.world.hour = stunde
	scr.world.wetter.setze_zeit(stunde)
	scr.world.wetter.sofort()


func _laeufer() -> Vector2:
	for isl in game.islanders:
		if str(isl.st) != "work" and str(isl.st) != "idle":
			return Vector2(isl.x, isl.z)
	for isl in game.islanders:
		return Vector2(isl.x, isl.z)
	return Vector2.INF


func _tier(nah: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d := 1e9
	for id in scr.world.leben.ids():
		var o: Vector3 = scr.world.leben.ort(id)
		# Nur Tiere am Boden (keine Vögel in der Luft).
		if o.y - scr.world.ground(o.x, o.z) > 0.6:
			continue
		var d := nah.distance_to(Vector2(o.x, o.z))
		if d > 2.0 and d < best_d and scr.world.in_sight(0, o.x, o.z):
			best_d = d
			best = Vector2(o.x, o.z)
	return best
