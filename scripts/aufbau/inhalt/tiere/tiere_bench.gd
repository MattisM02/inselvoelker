extends SceneTree
## Messung der Tier-Bibliothek: Wie lange dauert TierLeben.schritt() je Bild bei vielen Tieren?
## Eine Kamera sieht nur einen Teil des Lands (wie im Spiel), 24 Störer gehen umher, der Boden ist hügelig.
## Aufruf: godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/tiere/tiere_bench.gd
## Mit `-- --alle` rechnet jedes Tier jedes Bild (TierLeben.sparsam = false), zum Vergleich.

const TierLeben = preload("res://scripts/aufbau/inhalt/tiere/tier_leben.gd")
const BILDER := 600


func _initialize() -> void:
	_lauf.call_deferred()


func _lauf() -> void:
	var kamera := Camera3D.new()
	root.add_child(kamera)
	kamera.look_at_from_position(Vector3(0, 30, 26), Vector3.ZERO)
	kamera.current = true
	var leben := TierLeben.new()
	leben.keim = 11
	leben.dichte = 1.0
	leben.boden = func(x: float, z: float) -> float: return sin(x * 0.11) * 1.5 + cos(z * 0.07) * 1.2
	leben.set_process(false)
	if "sparsam" in leben and OS.get_cmdline_user_args().has("--alle"):
		leben.sparsam = false
	root.add_child(leben)
	# Rund 720 Tiere: Flecken aller Lebensräume des Spiels auf 300 m im Quadrat.
	var raeume: Array = ["wald", "fels", "wiese", "korn", "heide", "teich"]  # i18n: aus
	var k := 0
	while leben.anzahl() < 700:
		var wo := Vector3((k % 6) * 50.0 - 125.0, 0, (k / 6 % 6) * 50.0 - 125.0)
		leben.besiedle(raeume[k % raeume.size()], wo, 14.0, 0.7)
		k += 1
	var tiere := leben.anzahl()
	var stoerer: Array = []
	for i in 24:
		stoerer.append(Vector3(sin(i * 2.4) * 110.0, 0, cos(i * 1.7) * 110.0))
	leben.stoerer = stoerer
	# Einlaufen, dann messen.
	for i in 120:
		leben.schritt(1.0 / 60.0)
		await process_frame
	var summe := 0
	var spitze := 0
	for i in BILDER:
		for j in stoerer.size():
			stoerer[j] = (stoerer[j] as Vector3) + Vector3(0.03, 0, 0.02)
		var t0 := Time.get_ticks_usec()
		leben.schritt(1.0 / 60.0)
		var t := Time.get_ticks_usec() - t0
		summe += t
		spitze = maxi(spitze, t)
		await process_frame
	print("TIERE-BENCH %d Tiere: schritt() im Mittel %.2f ms, Spitze %.2f ms (%d Bilder)" % [tiere, summe / float(BILDER) / 1000.0, spitze / 1000.0, BILDER])
	quit()
