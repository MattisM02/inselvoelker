extends RefCounted
## Aufbau-Inhalt, Gebäude: Prüfungen der Ausbau-Stufen (mesh_ausbau, hoehe_ausbau, max_ausbau, rauch_ausbau).
## Lädt nur die Gebäude-Bibliothek. Aufgerufen vom eigenen Test (ausbau_test.tscn) und vom Test der Bibliothek
## (tests/aufbau_gebaeude_test.gd, CI-Reihe „aufbau“): pruefe(check) mit check(bedingung: bool, meldung: String).

const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")
const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")

## Dreiecke je Ausbau-Modell: 500 bis 3.000. Die Bibliothek bleibt mit den Ausbau-Modellen im Schnitt unter
## 2.200; die Ausbau-Modelle allein (größer und reicher als die Grundmodelle) unter 2.500.
const DREIECKE_MIN := 500
const DREIECKE_MAX := 3000
const DREIECKE_SCHNITT := 2200
const DREIECKE_SCHNITT_AUSBAU := 2500
## Jede Stufe ist mindestens so viel höher als die vorige (auf einen Blick mächtiger).
const HOEHER := 0.8
## Türme sind Mauerglieder: halbe Breite des Fußes entlang der Mauer (X) auf Mauerhöhe, in jeder Stufe gleich.
const TURMFUSS := {"wachturm": 1.05, "steinturm": 1.35, "bogenturm": 0.96}  # i18n: aus
## Typen ohne Ausbau-Variante (Stichprobe für den Rückfall auf mesh()).
const OHNE: Array[String] = ["lager", "kaserne", "palisade", "wahrzeichen", "brunnen"]  # i18n: aus


static func pruefe(check: Callable) -> void:
	var stufen: Dictionary = Gebaeude.Ausbau.STUFEN
	check.call(stufen.size() >= 15, "mindestens 15 Typen mit Ausbau-Stufen (sind %d)" % stufen.size())  # i18n: aus
	check.call(Gebaeude.max_ausbau("dorfplatz") == 5, "Rathaus (dorfplatz) hat fünf Ausbau-Stufen")  # i18n: aus
	for typ in OHNE:
		var col: Color = Gebaeude.VOELKER.bergvolk
		check.call(Gebaeude.max_ausbau(typ) == 1, "%s: keine Ausbau-Variante (max_ausbau 1)" % typ)  # i18n: aus
		check.call(Gebaeude.mesh_ausbau(typ, col, 3) == Gebaeude.mesh(typ, col), "%s: mesh_ausbau fällt auf mesh() zurück" % typ)  # i18n: aus
		check.call(is_equal_approx(Gebaeude.hoehe_ausbau(typ, col, 3), Gebaeude.hoehe(typ, col)), "%s: hoehe_ausbau fällt auf hoehe() zurück" % typ)  # i18n: aus
		check.call(Gebaeude.rauch_ausbau(typ, 2) == Gebaeude.rauch(typ), "%s: rauch_ausbau fällt auf rauch() zurück" % typ)  # i18n: aus
		check.call(Gebaeude.ausbau_text(typ, 2) == "", "%s: kein Ausbau-Text" % typ)  # i18n: aus
	check.call(Gebaeude.max_ausbau("gibt_es_nicht") == 1, "unbekannter Typ: max_ausbau 1")  # i18n: aus

	var summe := 0
	var anzahl := 0
	for typ in stufen:
		var n := Gebaeude.max_ausbau(typ)
		var r := Gebaeude.radius(typ)
		check.call(Gebaeude.ARTEN.has(typ), "%s: Ausbau nur für bekannte Typen" % typ)  # i18n: aus
		check.call(n == int(stufen[typ]) and n >= 2, "%s: max_ausbau %d" % [typ, n])  # i18n: aus
		for volk in Gebaeude.VOELKER:
			var col: Color = Gebaeude.VOELKER[volk]
			check.call(Gebaeude.mesh_ausbau(typ, col, 1) == Gebaeude.mesh(typ, col), "%s/%s: Stufe 1 ist das heutige Modell" % [typ, volk])  # i18n: aus
			check.call(Gebaeude.mesh_ausbau(typ, col, 0) == Gebaeude.mesh(typ, col), "%s/%s: Stufe 0 wird auf 1 geklemmt" % [typ, volk])  # i18n: aus
			check.call(Gebaeude.mesh_ausbau(typ, col, -7) == Gebaeude.mesh(typ, col), "%s/%s: negative Stufe wird auf 1 geklemmt" % [typ, volk])  # i18n: aus
			check.call(Gebaeude.mesh_ausbau(typ, col, n + 5) == Gebaeude.mesh_ausbau(typ, col, n), "%s/%s: zu hohe Stufe wird auf %d geklemmt" % [typ, volk, n])  # i18n: aus
			var davor := 0.0
			for stufe in range(1, n + 1):
				var wo := "%s/%s/Ausbau %d" % [typ, volk, stufe]  # i18n: aus
				var m := Gebaeude.mesh_ausbau(typ, col, stufe) as ArrayMesh
				if m == null or m.get_surface_count() != 1:
					check.call(false, "%s: genau eine Fläche (ein Material)" % wo)  # i18n: aus
					continue
				check.call(m == Gebaeude.mesh_ausbau(typ, col, stufe), "%s: je Typ, Farbe und Stufe nur einmal gebaut" % wo)  # i18n: aus
				var box := m.get_aabb()
				var hoch := Gebaeude.hoehe_ausbau(typ, col, stufe)
				check.call(is_equal_approx(hoch, box.end.y), "%s: hoehe_ausbau()" % wo)  # i18n: aus
				check.call(box.position.y > -1.3 and box.position.y < 0.05, "%s: steht auf dem Boden (unten %.2f)" % [wo, box.position.y])  # i18n: aus
				var weit := maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))
				check.call(weit <= r + 0.45, "%s: bleibt auf dem Bauplatz, Radius %.1f (reicht bis %.2f)" % [wo, r, weit])  # i18n: aus
				var tris := m.surface_get_array_len(0) / 3
				if stufe >= 2:
					check.call(tris >= DREIECKE_MIN and tris <= DREIECKE_MAX, "%s: %d bis %d Dreiecke (ist %d)" % [wo, DREIECKE_MIN, DREIECKE_MAX, tris])  # i18n: aus
					check.call(hoch >= davor + HOEHER, "%s: sichtbar höher als die Stufe davor (%.2f nach %.2f)" % [wo, hoch, davor])  # i18n: aus
					check.call(m != Gebaeude.mesh_ausbau(typ, col, stufe - 1), "%s: eigenes Modell" % wo)  # i18n: aus
					if volk == "handelsliga":  # i18n: aus
						summe += tris
						anzahl += 1
				davor = hoch
				if volk == "bergvolk":  # i18n: aus
					_pruefe_rauch(check, typ, stufe, hoch, r)
					if stufe >= 2:
						_pruefe_gleich(check, typ, col, stufe, m)
					if TURMFUSS.has(typ):
						_pruefe_turmfuss(check, typ, stufe, m)
		for stufe in range(2, n + 1):
			check.call(Gebaeude.ausbau_text(typ, stufe) != "", "%s: Text zur Ausbau-Stufe %d" % [typ, stufe])  # i18n: aus
		check.call(Gebaeude.ausbau_text(typ, 1) == "", "%s: Stufe 1 hat keinen Ausbau-Text" % typ)  # i18n: aus
	check.call(anzahl > 0 and summe / maxi(1, anzahl) < DREIECKE_SCHNITT_AUSBAU, "Ausbau-Modelle im Schnitt unter %d Dreiecken (ist %d)" % [DREIECKE_SCHNITT_AUSBAU, summe / maxi(1, anzahl)])  # i18n: aus
	var alle := summe
	for typ in Gebaeude.ARTEN:
		alle += (Gebaeude.mesh(typ, Gebaeude.VOELKER.handelsliga) as ArrayMesh).surface_get_array_len(0) / 3
	var schnitt := alle / (anzahl + Gebaeude.ARTEN.size())
	check.call(schnitt < DREIECKE_SCHNITT, "Bibliothek mit Ausbau-Stufen im Schnitt unter %d Dreiecken (ist %d)" % [DREIECKE_SCHNITT, schnitt])  # i18n: aus

	# MultiMesh im Web/iPad (GLES3): Die Farbe steht auch in den Ausbau-Modellen roh in CUSTOM0.
	var arrays := (Gebaeude.mesh_ausbau("wachturm", Gebaeude.VOELKER.bergvolk, 3) as ArrayMesh).surface_get_arrays(0)  # i18n: aus
	var roh = arrays[Mesh.ARRAY_CUSTOM0]
	var farben: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	check.call(roh is PackedByteArray and (roh as PackedByteArray).size() == farben.size() * 4, "Ausbau: CUSTOM0 trägt je Ecke eine Farbe")  # i18n: aus


## Rauch: Typen mit Kamin rauchen in jeder Stufe am Kaminkopf (knapp unter der Spitze, innerhalb des Radius).
static func _pruefe_rauch(check: Callable, typ: String, stufe: int, hoch: float, r: float) -> void:
	var rauch := Gebaeude.rauch_ausbau(typ, stufe)
	if stufe == 1:
		check.call(rauch == Gebaeude.rauch(typ), "%s: rauch_ausbau(1) ist rauch()" % typ)  # i18n: aus
	if Gebaeude.rauch(typ) == Vector3.ZERO:
		check.call(rauch == Vector3.ZERO, "%s/Ausbau %d: kein Rauch wie in Stufe 1" % [typ, stufe])  # i18n: aus
	else:
		check.call(rauch.y > 2.0 and rauch.y <= hoch + 0.35 and maxf(absf(rauch.x), absf(rauch.z)) < r, "%s/Ausbau %d: Rauch am Kaminkopf (%s, Bau %.2f hoch)" % [typ, stufe, rauch, hoch])  # i18n: aus


## Gleiche Eingabe, gleiches Modell: zweimal frisch gebaut (am Zwischenspeicher vorbei) ergibt dieselben Ecken.
static func _pruefe_gleich(check: Callable, typ: String, col: Color, stufe: int, m: ArrayMesh) -> void:
	var b := Kit.new(Gebaeude.stil(col), Gebaeude.FERTIG)
	Gebaeude.Ausbau.bauen(b, typ, stufe)
	var neu := b.mesh()
	var a: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var c: PackedVector3Array = neu.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var fa: PackedColorArray = m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var fc: PackedColorArray = neu.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	check.call(a == c and fa == fc, "%s/Ausbau %d: gleiche Eingabe ergibt dasselbe Modell" % [typ, stufe])  # i18n: aus


## Halbe Breite des Modells entlang der Mauer (X) dort, wo die Mauer anschließt: das größte |x| aller Dreiecke, die
## in die Mauerflucht (|z| < 0,5) und auf Mauerhöhe (0,6 bis 2,8) reichen.
static func mauerbreite(m: ArrayMesh) -> float:
	var arrays := m.surface_get_arrays(0)
	var ecken: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index = arrays[Mesh.ARRAY_INDEX]
	var n := ecken.size()
	if index != null and (index as PackedInt32Array).size() > 0:
		n = (index as PackedInt32Array).size()
	var weit := 0.0
	for i in range(0, n - 2, 3):
		var a := ecken[index[i]] if n != ecken.size() else ecken[i]
		var b := ecken[index[i + 1]] if n != ecken.size() else ecken[i + 1]
		var c := ecken[index[i + 2]] if n != ecken.size() else ecken[i + 2]
		if minf(a.y, minf(b.y, c.y)) > 2.8 or maxf(a.y, maxf(b.y, c.y)) < 0.6:
			continue
		if minf(a.z, minf(b.z, c.z)) > 0.5 or maxf(a.z, maxf(b.z, c.z)) < -0.5:
			continue
		weit = maxf(weit, maxf(absf(a.x), maxf(absf(b.x), absf(c.x))))
	return weit


## Türme bleiben bündige Mauerglieder: Auf Mauerhöhe und in der Mauerflucht ist der Turm entlang X in jeder Stufe
## so breit wie in Stufe 1 – nicht breiter (sonst steckt er in der Mauer) und nicht schmaler (sonst klafft eine
## Lücke).
static func _pruefe_turmfuss(check: Callable, typ: String, stufe: int, m: ArrayMesh) -> void:
	var soll: float = TURMFUSS[typ]
	var weit := mauerbreite(m)
	if stufe == 1:
		# Am Grundmodell darf Beiwerk (Leiter, Zielscheibe) seitlich überstehen; der Fuß selbst ist „soll“ breit.
		check.call(weit >= soll - 0.06, "%s/Ausbau 1: Fuß mindestens %.2f breit (ist %.2f)" % [typ, soll, weit])  # i18n: aus
	else:
		check.call(absf(weit - soll) <= 0.06, "%s/Ausbau %d: Fuß bündig zur Mauer wie Stufe 1 (halbe Breite %.2f, soll %.2f)" % [typ, stufe, weit, soll])  # i18n: aus
