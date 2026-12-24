extends Node
## Aufbau-Inhalt, Dekor: lädt nur die Demo (scenes/aufbau/demo_dekor.tscn), rendert jede Ansicht und prüft die
## Bibliothek: jeder Typ baut, eine Fläche, Maße, Volksfarbe, Licht, Wegstücke, Lager-Füllung, ein Material.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/aufbau_dekor_test.tscn

const Dekor = preload("res://scripts/aufbau/inhalt/dekor/dekor.gd")
const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")

var _fails := 0
var _checks := 0


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)


## Anteil der Ecken, die abends leuchten (Alpha unter 0,75).
func _glut(m: ArrayMesh) -> int:
	var n := 0
	for c in m.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray:
		if c.a < 0.75:
			n += 1
	return n


func _farben(m: ArrayMesh) -> PackedColorArray:
	return m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]


func _ready() -> void:
	var demo: Node3D = (load("res://scenes/aufbau/demo_dekor.tscn") as PackedScene).instantiate()
	add_child(demo)
	for i in 4:
		await get_tree().process_frame
	check(demo.ansichten.size() == 8, "Demo hat 8 Ansichten (ist %d)" % demo.ansichten.size())
	for i in demo.ansichten.size():
		demo.zeige(i)
		await get_tree().process_frame
		for l in demo.lichter:
			check(l.visible == bool(demo.ansichten[i].abend), "Lichter nur am Abend (%s)" % demo.ansichten[i].id)
	check(demo.lichter.size() >= 6, "Demo setzt Lichter an Fackel, Laterne und Feuer (%d)" % demo.lichter.size())
	var gezeigt := {}
	for mi in demo.teile:
		gezeigt[str(mi.name).rsplit("_", true, 1)[0]] = true
	for typ in Dekor.ARTEN:
		check(gezeigt.has(typ), "Demo zeigt %s" % typ)

	var orange: Color = Gebaeude.VOELKER.handelsliga
	var blau: Color = Gebaeude.VOELKER.seefahrerbund
	for gruppe in Dekor.GRUPPEN:
		check(Dekor.typen(gruppe).size() >= 3, "Gruppe %s hat Teile" % gruppe)
	check(Dekor.typen().size() == Dekor.ARTEN.size() and Dekor.ARTEN.size() >= 60, "typen() nennt alle %d Teile" % Dekor.ARTEN.size())
	for typ in Dekor.ARTEN:
		var m := Dekor.dekor_mesh(typ, orange) as ArrayMesh
		if m == null or m.get_surface_count() != 1:
			check(false, "%s: genau eine Fläche (ein Material)" % typ)
			continue
		check(Dekor.GRUPPEN.has(Dekor.gruppe(typ)) and Dekor.name_von(typ) != typ, "%s: Gruppe und Name" % typ)
		var box := m.get_aabb()
		# Kugeln (Heu, Steine, Laub) stecken ein Stück im Boden, das hilft auf welligem Gelände.
		check(box.position.y > -0.5 and box.position.y < 0.05, "%s: steht auf dem Boden (unten %.2f)" % [typ, box.position.y])
		check(box.end.y > 0.04 and box.end.y < 5.0 and is_equal_approx(Dekor.hoehe(typ, orange), box.end.y), "%s: Höhe %.2f" % [typ, box.end.y])
		var weit_x := maxf(absf(box.position.x), absf(box.end.x))
		var weit_z := maxf(absf(box.position.z), absf(box.end.z))
		var lang := Dekor.laenge(typ)
		if lang > 0.0:
			# Abschnitte und Kacheln enden an der Kante, damit sie sich aneinanderreihen lassen.
			check(weit_x <= lang * 0.5 + 0.16, "%s: endet an der Kante (X bis %.2f bei Länge %.1f)" % [typ, weit_x, lang])
			check(weit_x >= lang * 0.5 - 0.25, "%s: reicht bis zur Kante (X bis %.2f)" % [typ, weit_x])
			check(weit_z <= maxf(lang * 0.5, 2.0) + 0.16, "%s: bleibt in der Kachel (Z bis %.2f)" % [typ, weit_z])
		else:
			check(maxf(weit_x, weit_z) <= Dekor.radius(typ) + 0.35, "%s: passt in den Radius %.1f (reicht bis %.2f)" % [typ, Dekor.radius(typ), maxf(weit_x, weit_z)])
		var tris := m.surface_get_array_len(0) / 3
		check(tris >= 12 and tris <= 1200, "%s: 12 bis 1.200 Dreiecke (ist %d)" % [typ, tris])
		check(Dekor.dekor_mesh(typ, orange) == m and Dekor.mesh(typ, orange) == m, "%s: je Typ und Farbe nur einmal gebaut" % typ)
		check((_glut(m) > 0) == Dekor.LICHT.has(typ), "%s: leuchtet genau dann, wenn es ein Licht hat" % typ)

	# Volksfarbe: Tuch und Bänder wechseln die Farbe, die Form bleibt (außer beim Symbol).
	for typ in ["banner", "fahne", "wimpel", "wimpelkette", "marktstand", "verkaufstisch_korn", "pflanzkuebel", "marktmitte", "mauertor", "vogelscheuche", "lager_wolle_2"]:
		check(_farben(Dekor.dekor_mesh(typ, orange)) != _farben(Dekor.dekor_mesh(typ, blau)), "%s trägt die Volksfarbe" % typ)
	check((Dekor.dekor_mesh("banner", orange) as ArrayMesh).surface_get_array_len(0) != (Dekor.dekor_mesh("banner", Gebaeude.VOELKER.bergvolk) as ArrayMesh).surface_get_array_len(0), "Banner zeigt das Symbol des Volks")
	check(Dekor.dekor_mesh("holzzaun") != null, "dekor_mesh ohne Volksfarbe")

	# Licht.
	for typ in Dekor.LICHT:
		var l := Dekor.licht(typ)
		check(Dekor.ARTEN.has(typ) and (l.pos as Vector3).y > 0.3 and (l.pos as Vector3).y <= Dekor.hoehe(typ) + 0.5 and float(l.weite) > 2.0, "Lichtpunkt %s" % typ)
	check(Dekor.licht("bank").is_empty(), "Bank hat kein Licht")
	check(Dekor.knoten("fackel", orange, true).get_child_count() == 1 and Dekor.knoten("bank", orange, true).get_child_count() == 0, "knoten() setzt das Licht nur an leuchtende Teile")

	# Wegstücke: jede Kombination der vier Anschlüsse ergibt ein Stück, dessen gedrehte Arme genau dorthin zeigen.
	for bits in 16:
		var soll := [bits & 1 != 0, bits & 2 != 0, bits & 4 != 0, bits & 8 != 0]
		var k := Dekor.weg_kachel("pflaster", soll[0], soll[1], soll[2], soll[3])
		check(Dekor.ARTEN.has(k.typ), "weg_kachel %d: Typ %s" % [bits, k.typ])
		if bits == 0:
			continue
		var form := str(k.typ).get_slice("_", 1)
		var ist := [false, false, false, false]
		var richtungen := [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1)]
		for i in 4:
			if Dekor.WEG_MUSTER[form][i]:
				var d: Vector3 = Basis(Vector3.UP, float(k.dreh)) * richtungen[i]
				for j in 4:
					if d.distance_to(richtungen[j]) < 0.01:
						ist[j] = true
		check(ist == soll, "weg_kachel %d: %s um %.0f° passt zu den Anschlüssen" % [bits, k.typ, rad_to_deg(k.dreh)])
	# Das Mesh selbst reicht genau an die Kanten mit Anschluss.
	for art in Dekor.WEG_ARTEN:
		for form in Dekor.WEG_FORMEN:
			var box := Dekor.dekor_mesh("%s_%s" % [art, form]).get_aabb()
			var muster: Array = Dekor.WEG_MUSTER[form]
			var kanten := [-box.position.x, box.end.z, box.end.x, -box.position.z]
			for i in 4:
				check((kanten[i] > 1.75) == muster[i], "%s_%s: Kante %d %s (reicht bis %.2f)" % [art, form, i, "mit Anschluss" if muster[i] else "frei", kanten[i]])

	# Lager-Füllung wächst mit der Stufe.
	for ware in Dekor.WAREN:
		var davor := 0
		for stufe in [1, 2, 3]:
			var tris := (Dekor.dekor_mesh("lager_%s_%d" % [ware, stufe]) as ArrayMesh).surface_get_array_len(0)
			check(tris > davor, "lager_%s_%d ist voller als die Stufe davor" % [ware, stufe])
			davor = tris
		check(Dekor.lager_typ(ware, 0.0) == "" and Dekor.lager_typ(ware, 0.2) == "lager_%s_1" % ware and Dekor.lager_typ(ware, 0.5) == "lager_%s_2" % ware and Dekor.lager_typ(ware, 1.0) == "lager_%s_3" % ware, "lager_typ %s" % ware)
	check(Dekor.lager_typ("gold", 1.0) == "", "lager_typ kennt nur die fünf Rohstoffe")

	for biom in Dekor.BIOME:
		check(Dekor.fuer_biom(biom).size() >= 2, "Beiwerk für %s" % biom)
		for typ in Dekor.fuer_biom(biom):
			check(Dekor.ARTEN.has(typ), "Beiwerk %s gibt es" % typ)

	check(Dekor.material() == Gebaeude.material(), "dasselbe Material wie die Gebäude")
	check(Dekor.material_abend() == Dekor.material_abend(), "ein gemeinsames Abend-Material")
	demo.zeige(7)
	check(is_equal_approx(float(Dekor.material_abend().get_shader_parameter("abend")), 1.0), "Abend-Material trägt die Uniform abend")

	print("Dekor-Bibliothek: %d Prüfungen, %d Fehler" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
