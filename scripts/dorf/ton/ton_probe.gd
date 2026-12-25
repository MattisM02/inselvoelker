extends SceneTree
## Spielt alle Ereignisse des Ton-Busses nacheinander vor (Klang aus dem Code, echte Datei oder Platzhalter), danach
## die ruhige Ebene: Tag im Wald, Morgengrauen, Abend auf der Wiese, Nacht, Regen, Sturm von oben.
##   godot --path . --audio-driver WASAPI --screen 1 -s res://scripts/dorf/ton/ton_probe.gd [-- nur_atmo | nur_toene]
## Mit Fenster starten – ohne Fenster (--headless) bleibt es still.

const DorfTon = preload("res://scripts/dorf/ton/dorf_ton.gd")
const Geraeusche = preload("res://scripts/dorf/ton/ton_geraeusche.gd")
const PAUSE := 0.75
## Szenen der Atmosphäre: [Name, Kamera-Abstand, Stunde, Wetter, Stärke, Landschaft, Sekunden].
const SZENEN := [
	["Tag im Wald, nah", 25.0, 11.0, "klar", 1.0, "wald", 4.0],
	["Morgengrauen auf der Wiese", 30.0, 5.8, "klar", 1.0, "wiese", 12.0],
	["Abend auf der Wiese", 28.0, 19.2, "klar", 1.0, "wiese", 10.0],
	["Nacht im Wald", 30.0, 23.0, "klar", 1.0, "wald", 14.0],
	["Regen", 40.0, 13.0, "regen", 0.8, "wiese", 10.0],
	["Sturm, weit oben", 165.0, 15.0, "sturm", 1.0, "fels", 10.0],
]


func _initialize() -> void:
	var was_hoeren := ""
	for a in OS.get_cmdline_user_args():
		was_hoeren = a
	var ton := DorfTon.new()
	root.add_child(ton)
	if was_hoeren != "nur_atmo" and was_hoeren != "kurz":
		for n in DorfTon.EREIGNISSE:
			var spec: Dictionary = DorfTon.EREIGNISSE[n]
			var arten: Array = [""]
			arten.append_array((spec.get("arten", {}) as Dictionary).keys())
			var voelker: Array = DorfTon.VOLK_LAGE.keys() if bool(spec.get("volk", false)) else [""]
			for art in arten:
				for volk in voelker:
					var paar: Array = ton.ton_fuer(n, art, volk)
					print("%s %s %s  (%s)" % [n, art, volk, str(paar[2])])
					# Klänge mit Geschwistern dreimal hintereinander, damit man die Abwechslung hört.
					var mal := 3 if paar[2] == "code" and Geraeusche.varianten(n, art) > 1 else 1
					for k in mal:
						ton.uhr_ms = -1
						ton.melde(n, {"art": art, "volk": volk})
						await create_timer(maxf(0.32, (paar[0] as AudioStream).get_length() * 0.6) if k < mal - 1
							else maxf(PAUSE, (paar[0] as AudioStream).get_length() + 0.3)).timeout
	if was_hoeren != "nur_toene":
		for s in (SZENEN.slice(0, 1) if was_hoeren == "kurz" else SZENEN):
			print("Atmosphäre: %s" % s[0])
			var ende := Time.get_ticks_msec() + int(float(s[6]) * 1000.0)
			while Time.get_ticks_msec() < ende:
				ton.umgebung(float(s[1]), float(s[2]), str(s[3]), float(s[4]), str(s[5]))
				await process_frame
	quit()
