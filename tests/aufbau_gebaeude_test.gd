extends Node
## Aufbau-Inhalt, Gebäude: lädt nur die Demo (scenes/aufbau/demo_gebaeude.tscn), rendert sie und prüft die
## Bibliothek: jede Art in jedem Bau-Zustand, Schnittstelle des Aufbaus, Maße, ein Material.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/aufbau_gebaeude_test.tscn

const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")

## Typnamen und Radien, die der Aufbau erwartet (Schnittstelle des Lead-Workers).
## Runde 3: Der Kern verdrahtet die Wirkung über genau diese Typnamen.
const RUNDE3: Array[String] = ["kornspeicher", "jaegerhuette", "ziegelei", "heilerhaus"]
const AUFBAU := {"dorfplatz": 3.4, "huette": 2.0, "lager": 2.1, "acker": 2.8, "pferch": 2.8, "schmiede": 2.2, "kaserne": 2.6, "wachturm": 1.6, "wahrzeichen": 4.0}

var _fails := 0
var _checks := 0


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)


func _ready() -> void:
	var demo: Node3D = (load("res://scenes/aufbau/demo_gebaeude.tscn") as PackedScene).instantiate()
	add_child(demo)
	for i in 4:
		await get_tree().process_frame
	check(demo.ansichten.size() == 9, "Demo hat 9 Ansichten (ist %d)" % demo.ansichten.size())
	for i in demo.ansichten.size():
		demo.zeige(i)
		await get_tree().process_frame
	check(demo.gebaeude.size() >= Gebaeude.ARTEN.size() * 3 - 3, "Demo zeigt alle Arten in drei Zuständen (%d Gebäude)" % demo.gebaeude.size())

	for typ in AUFBAU:
		check(Gebaeude.ARTEN.has(typ), "Typname des Aufbaus fehlt: %s" % typ)
		check(is_equal_approx(Gebaeude.radius(typ), AUFBAU[typ]), "Radius %s" % typ)

	for typ in RUNDE3:
		check(Gebaeude.ARTEN.has(typ), "Typname der Runde 3 fehlt: %s" % typ)
		var art: Dictionary = Gebaeude.ARTEN.get(typ, {})
		check(art.has("name") and art.has("r") and art.has("gruppe"), "%s: name, r und gruppe" % typ)
		check((Gebaeude.mesh(typ, Gebaeude.VOELKER.bergvolk) as ArrayMesh).surface_get_array_len(0) > 600, "%s: eigenes Modell, nicht die Ersatzhütte" % typ)
	check(Gebaeude.rauch("ziegelei").y > 4.0 and Gebaeude.rauch("huette").y > 3.5 and Gebaeude.rauch("lager") == Vector3.ZERO, "rauch(): Schlot der Ziegelei und der Hütte, kein Rauch am Lager")

	for volk in Gebaeude.VOELKER:
		var col: Color = Gebaeude.VOELKER[volk]
		check(Gebaeude.volk_von(col) == volk, "Farbe -> Volk: %s" % volk)
		for typ in Gebaeude.ARTEN:
			var r := Gebaeude.radius(typ)
			var hoch := [0.0, 0.0, 0.0]
			for stufe in 3:
				var m := Gebaeude.mesh_stufe(typ, col, stufe) as ArrayMesh
				var wo := "%s/%s/%s" % [typ, volk, Gebaeude.STUFEN[stufe]]
				if m == null or m.get_surface_count() != 1:
					check(false, "%s: genau eine Fläche (ein Material)" % wo)
					continue
				var box := m.get_aabb()
				hoch[stufe] = box.end.y
				# Fels, Ofen und Heu sind Kugeln, die ein Stück im Boden stecken (hilft auf welligem Gelände).
				check(box.position.y > -1.3 and box.position.y < 0.05, "%s: steht auf dem Boden (unten %.2f)" % [wo, box.position.y])
				# Dachüberstand und Beiwerk dürfen etwas über den Radius hinaus, das Gebäude nicht.
				var weit := maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))
				check(weit <= r + 0.45, "%s: passt in den Radius %.1f (reicht bis %.2f)" % [wo, r, weit])
				var tris := m.surface_get_array_len(0) / 3
				check(tris > 20 and tris <= 5000, "%s: 20 bis 5.000 Dreiecke (ist %d)" % [wo, tris])
			check(hoch[0] < 1.2, "%s/%s: Grundriss bleibt flach (%.2f)" % [typ, volk, hoch[0]])
			# Die Palisade ist halbfertig schon voll hoch, nur noch nicht voll lang.
			check(hoch[1] <= hoch[2] and hoch[1] > hoch[0], "%s/%s: halbfertig liegt zwischen Grundriss und fertig (%.2f / %.2f / %.2f)" % [typ, volk, hoch[0], hoch[1], hoch[2]])
			check(is_equal_approx(Gebaeude.hoehe(typ, col), hoch[2]), "%s/%s: hoehe()" % [typ, volk])
		check(Gebaeude.mesh("wahrzeichen", col) == Gebaeude.mesh("wahrzeichen", col), "mesh() ist je Typ und Farbe nur einmal gebaut")
		check((Gebaeude.mesh("wahrzeichen", col) as ArrayMesh).surface_get_array_len(0) == (Gebaeude.mesh("wahrzeichen_" + volk, col) as ArrayMesh).surface_get_array_len(0), "wahrzeichen folgt der Volksfarbe: %s" % volk)

	# Feinheit: Häuser tragen Schindelreihen, Beschläge und Läden, bleiben aber leicht genug für iPad/WebGL2.
	var summe := 0
	for typ in Gebaeude.ARTEN:
		summe += (Gebaeude.mesh(typ, Gebaeude.VOELKER.handelsliga) as ArrayMesh).surface_get_array_len(0) / 3
	check(summe / Gebaeude.ARTEN.size() < 2200, "im Schnitt unter 2.200 Dreiecken je Gebäude (ist %d)" % (summe / Gebaeude.ARTEN.size()))
	for typ in ["huette", "wohnhaus_mittel", "lager", "wachturm", "dorfplatz"]:
		var n: int = (Gebaeude.mesh(typ, Gebaeude.VOELKER.handelsliga) as ArrayMesh).surface_get_array_len(0) / 3
		check(n >= 900, "%s: fein modelliert (mindestens 900 Dreiecke, ist %d)" % [typ, n])
	# MultiMesh im Web/iPad (GLES3): Die Farbe steht zusätzlich roh in CUSTOM0 (wie bei den Figuren, #486).
	var arrays := (Gebaeude.mesh("huette", Gebaeude.VOELKER.bergvolk) as ArrayMesh).surface_get_arrays(0)
	var roh = arrays[Mesh.ARRAY_CUSTOM0]
	var farben: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	check(roh is PackedByteArray and (roh as PackedByteArray).size() == farben.size() * 4, "CUSTOM0 trägt je Ecke eine Farbe")
	if roh is PackedByteArray and (roh as PackedByteArray).size() == farben.size() * 4:
		var gleich := true
		for i in range(0, farben.size(), 97):
			var c := farben[i]
			if absi(int(roh[i * 4]) - int(round(c.r * 255.0))) > 1 or absi(int(roh[i * 4 + 2]) - int(round(c.b * 255.0))) > 1 or int(roh[i * 4 + 3]) != 255:
				gleich = false
		check(gleich, "CUSTOM0 ist dieselbe Farbe wie COLOR, a = 1")

	var mat := Gebaeude.material_schnitt(1.5)
	check(is_equal_approx(float(mat.get_shader_parameter("cut")), 1.5), "Schnitt-Material trägt die Uniform cut")
	check(Gebaeude.material() == Gebaeude.material(), "ein gemeinsames Material")

	print("Gebäude-Bibliothek: %d Prüfungen, %d Fehler" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
