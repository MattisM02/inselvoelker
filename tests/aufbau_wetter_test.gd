extends Node
## Aufbau-Inhalt, Wetter: kleiner Test. Lädt nur die Wetter-Bibliothek und ihre Vorschau, ohne Fenster.
## Prüft Farbverläufe (nie schwarz, nie ungültig), Sonnenlauf und Nacht, Wolken, Regen und Schnee,
## die Decke (Nässe, Schnee, Jahreszeit), die Lichter, alle Wetterarten mit Übergang, Wind, Blitz,
## Spielstand und lässt die Demo einmal durch ihren Ablauf laufen.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/aufbau_wetter_test.tscn

const Farben = preload("res://scripts/aufbau/inhalt/wetter/we_farben.gd")
const Himmel = preload("res://scripts/aufbau/inhalt/wetter/we_himmel.gd")
const Wolken = preload("res://scripts/aufbau/inhalt/wetter/we_wolken.gd")
const Niederschlag = preload("res://scripts/aufbau/inhalt/wetter/we_niederschlag.gd")
const Decke = preload("res://scripts/aufbau/inhalt/wetter/we_decke.gd")
const Lichter = preload("res://scripts/aufbau/inhalt/wetter/we_lichter.gd")
const Wetter = preload("res://scripts/aufbau/inhalt/wetter/wetter.gd")
const DEMO := "res://scenes/aufbau/demo_wetter.tscn"

var _fails := 0
var _checks := 0


func check(cond: bool, msg: String) -> bool:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)
	return cond


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func warte(sekunden: float) -> void:
	await get_tree().create_timer(sekunden).timeout


func _ready() -> void:
	_farben()
	await _himmel()
	await _wolken()
	await _niederschlag()
	await _decke()
	await _lichter()
	await _wetter()
	await _demo()
	print("WETTER: %d Prüfungen, %d fehlgeschlagen" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


static func _gueltig(c: Color) -> bool:
	return is_finite(c.r) and is_finite(c.g) and is_finite(c.b) and c.r >= 0.0 and c.g >= 0.0 and c.b >= 0.0


func _farben() -> void:
	var stil: Dictionary = Farben.tag(17.0)
	check((stil["sonne"] as Color).is_equal_approx(Color("#ffd3a3")) and is_equal_approx(stil["sonne_staerke"], 2.15),
		"17 Uhr ist das Licht der Stilrichtlinie")
	var t := 0.0
	while t <= 24.0:
		var f: Dictionary = Farben.tag(t)
		for k in ["oben", "horizont", "sonne", "umgebung"]:
			check(_gueltig(f[k]), "Tagesfarbe %s um %.1f gültig" % [k, t])
		# Die Nacht ist nie schwarz: Das Dorf bleibt lesbar.
		check(Farben.helligkeit(f["umgebung"]) * float(f["umgebung_staerke"]) > 0.2, "Umgebungslicht um %.1f hell genug" % t)
		check(float(f["sonne_staerke"]) >= 0.0, "Sonnenstärke um %.1f" % t)
		t += 0.25
	check(is_zero_approx(Farben.tag(0.0)["sonne_staerke"]) and Farben.tag(13.0)["sonne_staerke"] > 1.5, "Sonne nachts aus, mittags an")
	check((Farben.tag(0.0)["oben"] as Color).is_equal_approx(Farben.tag(24.0)["oben"]), "Mitternacht schließt den Tag ohne Sprung")
	var j := 0.0
	while j <= 4.0:
		var s: Dictionary = Farben.saison(j)
		check(_gueltig(s["ton"]), "Jahreszeit %.2f: Ton gültig (%s)" % [j, str(s["ton"])])
		check(s["staerke"] >= 0.0 and s["staerke"] <= 1.0, "Jahreszeit %.2f: Stärke" % j)
		check(s["untergang"] > s["aufgang"] + 6.0, "Jahreszeit %.2f: Tag hat Länge" % j)
		j += 0.125
	check(is_zero_approx(Farben.saison(1.0)["staerke"]), "Sommer färbt nichts um")
	check(Farben.saison(2.0)["staerke"] > 0.5 and Farben.saison(3.0)["staerke"] > 0.5, "Herbst und Winter färben um")
	check(Farben.JAHRESZEITEN == ["fruehling", "sommer", "herbst", "winter"], "Namen der Jahreszeiten")


func _himmel() -> void:
	var h: Himmel = Himmel.new()
	add_child(h)
	await frames(1)
	check(is_equal_approx(h.zeit, Himmel.STIL_STUNDE) and h.nacht() < 0.01, "Himmel beginnt am späten Nachmittag")
	check(absf(h.sonnenhoehe() - 36.0) < 8.0, "Sonne steht zur Stilstunde tief (%.1f°)" % h.sonnenhoehe())
	var vorher := -1.0
	var t := 0.0
	while t < 24.0:
		h.setze_zeit(t)
		var wo := "um %.1f" % t
		check(h.sonnenrichtung().is_normalized() and h.mondrichtung().is_normalized(), "Richtungen " + wo)
		check(h.nacht() >= 0.0 and h.nacht() <= 1.0, "Nacht 0..1 " + wo)
		check(not (h.sonne.shadow_enabled and h.mond.shadow_enabled), "nur ein Schattenlicht " + wo)
		# Das Licht kommt nie flacher als 6° (basis.z zeigt zum Licht).
		check(not h.sonne.visible or h.sonne.basis.z.y > sin(deg_to_rad(6.0)), "Sonnenlicht nicht zu flach " + wo)
		check(not h.mond.visible or h.mond.basis.z.y > sin(deg_to_rad(6.0)), "Mondlicht nicht zu flach " + wo)
		check(h.sonne.visible or h.mond.visible or h.umgebung.environment.ambient_light_energy > 0.4, "nie ohne Licht " + wo)
		check(_gueltig(h.horizontfarbe()) and _gueltig(h.zenitfarbe()), "Himmelsfarben " + wo)
		# Nacht hell genug fürs iPad (Mattis 26.12.2026), aber Nacht: Mindestwerte aus den Konstanten.
		if h.nacht() > 0.99:
			check(h.umgebung.environment.ambient_light_energy >= Himmel.NACHT_UMGEBUNG_MIN - 0.001, "Nacht nicht zu dunkel " + wo)
			check(h.fuell.light_energy >= Himmel.NACHT_FUELL_MIN - 0.001, "Fülllicht nachts " + wo)
			check(h.fuell.light_color.b > h.fuell.light_color.r, "nachts kühl blau " + wo)
		if t > 13.0 and t <= 23.0:
			check(h.nacht() >= vorher - 0.0001, "es wird zum Abend hin nur dunkler " + wo)
		vorher = h.nacht()
		t += 0.5
	h.setze_zeit(13.0)
	check(is_zero_approx(h.nacht()) and h.sonnenhoehe() > 40.0 and h.sonne.visible and not h.mond.visible, "Mittag: hohe Sonne, kein Mond")
	check(is_zero_approx(h.material.get_shader_parameter("sterne")), "Mittag: keine Sterne")
	h.setze_zeit(8.0)
	check(h.sonnenrichtung().x > 0.3, "Morgensonne im Osten (+X)")
	h.setze_zeit(19.0)
	check(h.sonnenrichtung().x < -0.3, "Abendsonne im Westen (-X)")
	h.setze_zeit(1.0)
	check(is_equal_approx(h.nacht(), 1.0) and not h.sonne.visible and h.mond.visible, "Nacht: Mond statt Sonne")
	check(h.material.get_shader_parameter("sterne") > 0.9 and h.material.get_shader_parameter("mond_sichtbar") > 0.9, "Nacht: Sterne und Mond am Himmel")
	check(h.sonnenhoehe() < 0.0 and h.mondrichtung().y > 0.2, "Nacht: Sonne unter, Mond über dem Horizont")
	# Jahreszeit: Wintertag kürzer und flacher.
	h.setze_zeit(12.5)
	h.setze_jahreszeit(1.0)
	var sommer := h.sonnenhoehe()
	var sommer_tag := h.untergang() - h.aufgang()
	h.setze_jahreszeit(3.0)
	check(h.sonnenhoehe() < sommer - 15.0 and h.untergang() - h.aufgang() < sommer_tag - 4.0, "Winter: Sonne tiefer, Tag kürzer")
	h.setze_jahreszeit(1.0)
	# Bedeckung und Nebel.
	var hell := h.sonne.light_energy
	var dunst: float = h.umgebung.environment.fog_density
	h.setze_bedeckung(1.0)
	check(h.sonne.light_energy < hell * 0.5 and h.sonne.shadow_opacity < 0.4, "bedeckt: Sonne schwach, Schatten blass")
	check(is_zero_approx(h.material.get_shader_parameter("sonne_sichtbar")), "bedeckt: keine Sonnenscheibe")
	h.setze_bedeckung(0.0)
	h.setze_nebel(1.0)
	check(h.umgebung.environment.fog_density > dunst * 4.0 and h.umgebung.environment.fog_sky_affect > 0.8, "Nebel verdichtet den Dunst")
	h.setze_nebel(0.0)
	check(is_equal_approx(h.umgebung.environment.fog_density, dunst), "Nebel geht wieder ganz weg")
	check(is_equal_approx(h.umgebung.environment.adjustment_saturation, 0.82), "Sättigung wie in der Stilrichtlinie")
	h.setze_blitz(1.0, 40.0)
	check(h.blitzlicht.visible and h.blitzlicht.light_energy > 1.0, "Blitzlicht an")
	h.setze_blitz(0.0)
	check(not h.blitzlicht.visible, "Blitzlicht aus")
	h.queue_free()
	await frames(1)


func _wolken() -> void:
	for i in Wolken.FORMEN:
		var m: ArrayMesh = Wolken.form(i)
		var n := m.get_faces().size() / 3
		check(m.get_surface_count() == 1 and n >= 20 and n <= Wolken.BUDGET, "Wolkenform %d: %d Flächen" % [i, n])
		check(m.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != null, "Wolkenform %d: Vertexfarben" % i)
		check(m.get_aabb().position.y > -0.01, "Wolkenform %d: unten gerade" % i)
	var w: Wolken = Wolken.new()
	# d_kamera.gd: höchste Kamera = DIST_MAX 175 · sin(PITCH_MAX 70°) ≈ 165.
	check(w.hoehe > 175.0 * sin(deg_to_rad(70.0)) + 20.0, "Wolken liegen klar über der höchsten Kamera (%.0f)" % w.hoehe)
	add_child(w)
	w.setze_dichte(0.0, true)
	check(w.sichtbare() == 0, "Dichte 0: keine Wolke")
	w.setze_dichte(1.0, true)
	check(w.sichtbare() >= Wolken.ANZAHL / 2, "Dichte 1: viele Wolken (%d)" % w.sichtbare())
	var werfer := 0
	for k in w.get_children():
		check((k as MeshInstance3D).material_override == w.material, "Wolke trägt das eine Material")
		if (k as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			werfer += 1
	check(werfer == Wolken.SCHATTEN_WOLKEN, "nur die Schönwetterwolken werfen Schatten (%d)" % werfer)
	# Ziehen: mit dem Wind, innerhalb des Kreises.
	w.mitte = Vector3(30, 0, -20)
	w.setze_wind(3.0, Vector2(1, 0))
	await frames(2)
	var erste: MeshInstance3D = null
	for k in w.get_children():
		if (k as MeshInstance3D).visible:
			erste = k
			break
	if check(erste != null, "eine Wolke zum Verfolgen"):
		var x0 := erste.global_position.x
		await warte(0.3)
		var dx := erste.global_position.x - x0
		check(dx > 0.5 or dx < -w.radius, "Wolke zieht mit dem Wind (%.2f)" % dx)
	# Welt-verankert: Die Kamera (mitte) wählt nur den Ausschnitt. Wolken und damit ihre Schatten am Boden
	# bleiben beim Kamerafahren stehen; nur der Wind bewegt sie.
	w.setze_wind(0.0)
	w.set_process(false)
	w.mitte = Vector3.ZERO
	w._stelle(0.0, true)
	var vorher := {}
	for k in w.get_children():
		if (k as MeshInstance3D).visible:
			vorher[k] = (k as MeshInstance3D).global_transform
	var fest := 0
	var gewandert := 0
	var groesse := 0
	for schritt in 40:
		# Kleine Fahrt, Schwenk und Zoom verschieben den Blickpunkt um einige Meter.
		w.mitte = Vector3(0.9 * float(schritt + 1), 0, -0.6 * float(schritt + 1))
		w._stelle(0.0, true)
		for k in vorher:
			var m := k as MeshInstance3D
			if not m.visible:
				continue
			var t: Transform3D = vorher[k]
			var weg := Vector2(m.global_position.x - t.origin.x, m.global_position.z - t.origin.z).length()
			# Erlaubt ist nur der Wechsel auf die nächste Kopie am Rand (ein ganzes Feld weiter, dort unsichtbar klein).
			if weg < 0.001:
				fest += 1
				var innen := Vector2(m.global_position.x - w.mitte.x, m.global_position.z - w.mitte.z).length() < w.radius * 0.72
				var innen_vorher := Vector2(t.origin.x, t.origin.z).length() < w.radius * 0.72
				if innen and innen_vorher and not is_equal_approx(m.global_transform.basis.get_scale().x, t.basis.get_scale().x):
					groesse += 1
			else:
				var feld := w.radius * 2.0
				var dx2 := m.global_position.x - t.origin.x
				var dz2 := m.global_position.z - t.origin.z
				if absf(dx2 - roundf(dx2 / feld) * feld) > 0.01 or absf(dz2 - roundf(dz2 / feld) * feld) > 0.01:
					gewandert += 1
	check(fest > 200 and gewandert == 0, "Kamerafahrt: Wolken bleiben in der Welt stehen (%d fest, %d gewandert)" % [fest, gewandert])
	check(groesse == 0, "Kamerafahrt: Wolken im Blick ändern ihre Größe nicht (%d)" % groesse)
	# Gleicher Wind, gleiche Zeit: gleicher Ort in der Welt, egal wo die Kamera steht.
	var a: Wolken = Wolken.new()
	var b: Wolken = Wolken.new()
	add_child(a)
	add_child(b)
	for x in [a, b]:
		x.set_process(false)
		x.setze_dichte(1.0, true)
		x.setze_wind(2.0, Vector2(0.6, -0.8))
	b.mitte = Vector3(57, 0, 211)
	for schritt in 30:
		b.mitte += Vector3(1.7, 0, -0.4)
		a._stelle(0.1, false)
		b._stelle(0.1, false)
	var gleich := true
	for i in Wolken.ANZAHL:
		gleich = gleich and a.welt_ort(i).is_equal_approx(b.welt_ort(i))
		var wb: MeshInstance3D = b.get_child(i)
		if wb.visible:
			var d := Vector2(wb.global_position.x, wb.global_position.z) - b.welt_ort(i)
			var r2 := b.radius * 2.0
			gleich = gleich and absf(d.x - roundf(d.x / r2) * r2) < 0.01 and absf(d.y - roundf(d.y / r2) * r2) < 0.01
	check(gleich, "gleicher Wind: gleiche Wolken in der Welt, wo auch immer die Kamera steht")
	var still: Wolken = Wolken.new()
	check(a.welt_ort(0).distance_to(still.welt_ort(0)) > 5.0, "der Wind verschiebt das Wolkenraster")
	still.free()
	a.queue_free()
	b.queue_free()
	for k in w.get_children():
		var mi := k as MeshInstance3D
		if mi.visible:
			var d := Vector2(mi.global_position.x - w.mitte.x, mi.global_position.z - w.mitte.z).length()
			check(d <= w.radius + 0.01 and mi.global_position.y > 30.0, "Wolke bleibt im Kreis über dem Land")
	w.schatten = false
	check((w.get_child(0) as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Wolkenschatten abschaltbar")
	w.queue_free()
	await frames(1)


func _niederschlag() -> void:
	var m: ArrayMesh = Niederschlag.teile_mesh()
	check(m.get_surface_count() == 1 and m.get_faces().size() / 3 == Niederschlag.TEILE * 2, "Regen ist ein Mesh aus %d Teilen" % Niederschlag.TEILE)
	var regen = Niederschlag.neu("regen")
	var schnee = Niederschlag.neu("schnee")
	add_child(regen)
	add_child(schnee)
	check(regen.mesh == schnee.mesh and regen.material != schnee.material, "Regen und Schnee teilen das Mesh, nicht das Material")
	check(not regen.visible and is_zero_approx(regen.menge), "ohne Menge unsichtbar")
	regen.setze_menge(0.6)
	check(regen.visible and is_equal_approx(regen.material.get_shader_parameter("menge"), 0.6), "Menge erreicht das Material")
	regen.setze_wind(0.0)
	var gerade: float = regen.neigung()
	regen.setze_wind(3.0, Vector2(1, 0))
	check(is_zero_approx(gerade) and regen.neigung() > 20.0 and regen.neigung() < 50.0, "Sturm neigt den Regen (%.0f°)" % regen.neigung())
	await frames(3)
	var v: Vector3 = regen.material.get_shader_parameter("versatz")
	var fall: Vector3 = regen.material.get_shader_parameter("fallrichtung")
	check(v.y < 0.0 and v.x > 0.0, "Regen fällt und driftet mit dem Wind")
	check(fall.is_normalized() and fall.y < -0.7, "Fallrichtung zeigt nach unten")
	check(Niederschlag.ARTEN["schnee"]["fall"] < Niederschlag.ARTEN["regen"]["fall"] * 0.2, "Schnee fällt viel langsamer")
	check(is_equal_approx(schnee.material.get_shader_parameter("flocke"), 1.0), "Schnee sind Flocken")
	check(regen.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Regen wirft keinen Schatten")
	regen.setze_menge(0.0)
	check(not regen.visible, "Regen aus")
	regen.queue_free()
	schnee.queue_free()
	await frames(1)


func _decke() -> void:
	var wurzel := Node3D.new()
	add_child(wurzel)
	var a := MeshInstance3D.new()
	a.mesh = BoxMesh.new()
	wurzel.add_child(a)
	var gruppe := Node3D.new()
	wurzel.add_child(gruppe)
	var b := MultiMeshInstance3D.new()
	gruppe.add_child(b)
	var frei := MeshInstance3D.new()
	frei.set_meta(&"wetter_frei", true)
	gruppe.add_child(frei)
	var haus := MeshInstance3D.new()
	add_child(haus)

	var d: Decke = Decke.new()
	check(d.belege(wurzel, true) == 2 and d.belege(haus) == 1 and d.belegte() == 3, "belegt Meshes und MultiMeshes, lässt Freies aus")
	check(not d.liegt() and a.material_overlay == null, "trocken im Sommer: keine Decke, keine Kosten")
	d.setze_nass(0.5)
	check(d.liegt() and a.material_overlay == d.materialien[1] and b.material_overlay == d.materialien[1], "nass: wiegende Decke auf dem Gelände")
	check(haus.material_overlay == d.materialien[0] and frei.material_overlay == null, "nass: feste Decke auf dem Haus, Freies bleibt frei")
	check(is_equal_approx(d.materialien[0].get_shader_parameter("nass"), 0.5), "Nässe erreicht das Material")
	check(is_equal_approx(d.materialien[1].get_shader_parameter("wiegen"), 1.0) and is_zero_approx(d.materialien[0].get_shader_parameter("wiegen")), "nur die eine Decke wiegt")
	d.setze_nass(0.0)
	check(not d.liegt() and a.material_overlay == null and haus.material_overlay == null, "trocken: Decke wieder ab")
	d.setze_schnee(0.7)
	check(d.liegt() and haus.material_overlay != null, "Schnee legt die Decke auf")
	d.setze_schnee(0.0)
	d.setze_saison(0.8, Color("#d98a34"))
	check(d.liegt(), "Herbst legt die Decke auf")
	# Später belegte Meshes bekommen die Decke sofort.
	var neu := MeshInstance3D.new()
	add_child(neu)
	d.belege(neu)
	check(neu.material_overlay == d.materialien[0], "nachträglich belegt, sofort bedeckt")
	d.loese(wurzel)
	check(a.material_overlay == null and b.material_overlay == null and d.belegte() == 2, "lösen nimmt die Decke ab")
	# Gelöschte Meshes stören nicht.
	haus.free()
	d.setze_saison(0.0, Color.WHITE)
	d.setze_nass(1.0)
	check(d.belegte() == 1 and neu.material_overlay != null, "gelöschte Meshes werden vergessen")
	d.setze_wind(2.0, Vector2(0, 3))
	check(is_equal_approx(d.materialien[1].get_shader_parameter("wind"), 2.0) and (d.materialien[1].get_shader_parameter("wind_richtung") as Vector2).is_equal_approx(Vector2(0, 1)), "Wind der Decke")
	wurzel.queue_free()
	neu.queue_free()
	await frames(1)


func _lichter() -> void:
	var l: Lichter = Lichter.new()
	add_child(l)
	var scheibe: MeshInstance3D = l.fenster(0.5, 0.6)
	var fackel: Node3D = l.fackel()
	var feuer: Node3D = l.feuerstelle()
	var kalt: Node3D = l.fackel(false)
	for n in [scheibe, fackel, feuer, kalt]:
		add_child(n)
	check(scheibe.has_meta(&"wetter_frei") and l.fenster_materialien.has(scheibe.material_override), "Fenster trägt eines der Fenster-Materialien")
	check(scheibe.scale.is_equal_approx(Vector3(0.5, 0.6, 1.0)), "Fenster in gewünschter Größe")
	check(l.fenster_gebaut() == 1 and l.scheine() == 2, "zwei Lichtscheine (Fackel ohne Licht zählt nicht)")
	for n in [fackel, feuer]:
		var teile := 0
		for k in n.get_children():
			if k is MeshInstance3D:
				teile += 1
				var mesh: ArrayMesh = (k as MeshInstance3D).mesh
				check(mesh.get_faces().size() / 3 <= 200 and mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != null, "%s: kleines Mesh mit Vertexfarben" % n.name)
		check(teile == 2 and n.get_node_or_null("Schein") is OmniLight3D, "%s: Körper, Flamme, Schein" % n.name)
	check(kalt.get_node_or_null("Schein") == null, "Fackel ohne Licht hat keinen Schein")
	# Am Tag: Fenster dunkel, kein Schein. In der Nacht: alles an, früh/mittel/spät gestaffelt.
	l.setze_nacht(0.0)
	await frames(2)
	var schein: OmniLight3D = fackel.get_node("Schein")
	check(is_zero_approx(l.fenster_hell(0)) and not schein.visible, "Tag: Fenster aus, kein Fackelschein")
	check(l.flamme_material.get_shader_parameter("leuchten") > 1.0, "die Flamme brennt auch am Tag")
	l.setze_nacht(0.35)
	check(l.fenster_hell(0) > l.fenster_hell(1) and l.fenster_hell(1) > l.fenster_hell(2) and is_zero_approx(l.fenster_hell(2)), "Dämmerung: Fenster gehen nacheinander an")
	var vorher := -1.0
	for i in 11:
		l.setze_nacht(i / 10.0)
		var summe := l.fenster_hell(0) + l.fenster_hell(1) + l.fenster_hell(2)
		check(summe >= vorher, "Fenster werden zur Nacht hin nur heller (%.1f)" % (i / 10.0))
		vorher = summe
	l.setze_nacht(1.0)
	await frames(2)
	check(is_equal_approx(l.fenster_hell(2), Lichter.FENSTER_HELL), "Nacht: alle Fenster voll")
	check(is_equal_approx(l.fenster_materialien[0].get_shader_parameter("leuchten"), Lichter.FENSTER_HELL), "Fensterlicht erreicht das Material")
	check(schein.visible and schein.light_energy > 1.0 and schein.light_energy < 2.2, "Nacht: Fackelschein flackert um seine Stärke (%.2f)" % schein.light_energy)
	check(schein.shadow_enabled == false, "Lichtscheine ohne Schatten (billig)")
	fackel.free()
	await frames(2)
	check(l.scheine() == 1, "gelöschte Fackel wird vergessen")
	for n in [scheibe, feuer, kalt, l]:
		n.queue_free()
	await frames(1)


func _wetter() -> void:
	var w: Wetter = Wetter.new()
	add_child(w)
	await frames(2)
	check(w.art == "klar" and w.ruht() and is_zero_approx(w.wert("regen")), "beginnt klar")
	check(Wetter.ARTEN == ["klar", "wolkig", "regen", "schnee", "nebel", "sturm"], "Wetterarten")
	var gemeldet: Array = []
	w.art_geaendert.connect(func(a, _s): gemeldet.append(a))
	for art in Wetter.ARTEN:
		w.setze(art, 1.0, 0.0)
		await frames(2)
		check(w.ruht() and w.art == art, "%s: sofort da" % art)
		check((w.wert("regen") > 0.5) == (art in ["regen", "sturm"]), "%s: Regen" % art)
		check((w.wert("schnee") > 0.5) == (art == "schnee"), "%s: Schnee" % art)
		check((w.wert("nebel") > 0.5) == (art == "nebel"), "%s: Nebel" % art)
		check((w.wert("blitz") > 0.5) == (art == "sturm"), "%s: Blitz" % art)
		check(w.regen.visible == (art in ["regen", "sturm"]) and w.schnee.visible == (art == "schnee"), "%s: Niederschlag sichtbar" % art)
		check((w.naesse > 0.9) == (art in ["regen", "sturm"]), "%s: Boden nass" % art)
		check((w.schneedecke > 0.5) == (art == "schnee"), "%s: Schneeschicht" % art)
		check(w.wolken.sichtbare() >= (15 if art in ["regen", "schnee", "sturm"] else 1), "%s: Wolken (%d)" % [art, w.wolken.sichtbare()])
		check(is_equal_approx(w.himmel.nebel, w.wert("nebel")) and is_equal_approx(w.himmel.bedeckung, w.wert("dunkel")), "%s: Himmel folgt" % art)
		check(w.himmel.umgebung.environment.ambient_light_energy > 0.3, "%s: nicht finster" % art)
	check(gemeldet == Wetter.ARTEN, "jede Wetterart wird gemeldet")
	check(w.wind() > 2.5, "Sturm treibt den Wind hoch (%.1f)" % w.wind())
	for art in Wetter.ARTEN:
		for s in [0.0, 0.5, 1.0]:
			var z: Dictionary = Wetter.ziel(art, s)
			for k in Wetter.KANAELE:
				check(z.has(k) and z[k] >= 0.0 and z[k] <= 2.0, "Ziel %s/%s bei %.1f" % [art, k, s])
	check(Wetter.ziel("regen", 1.0)["regen"] > Wetter.ziel("regen", 0.2)["regen"], "Stärke steuert die Menge")

	# Übergang gleitet, Nässe sammelt sich und trocknet.
	w.setze("klar", 1.0, 0.0)
	w.setze_wind(1.0)
	await frames(2)
	check(is_zero_approx(w.naesse) and not w.decke.liegt(), "klar im Sommer: trocken, keine Decke")
	w.setze("regen", 1.0, 0.6)
	await frames(3)
	check(not w.ruht() and w.wert("regen") > 0.0 and w.wert("regen") < 0.6, "Regen setzt allmählich ein (%.2f)" % w.wert("regen"))
	await warte(1.2)
	check(w.ruht() and w.naesse > 0.05 and w.naesse < 0.6 and w.decke.liegt(), "nach dem Übergang regnet es, der Boden wird nass (%.2f)" % w.naesse)
	w.setze("klar", 1.0, 0.1)
	await warte(0.2)
	var nass := w.naesse
	await warte(0.5)
	check(w.naesse < nass and w.naesse > 0.0, "der Boden trocknet langsam")
	w.setze_naesse(0.0)

	# Schnee bleibt im Winter liegen und schmilzt im Sommer.
	w.setze_jahreszeit("winter")
	check(w.jahreszeit_name() == "winter" and w.himmel.sonnenhoehe() < 30.0, "Winter gesetzt")
	w.setze_schneedecke(0.5)
	await warte(0.4)
	check(is_equal_approx(w.schneedecke, 0.5), "Winter: Schnee bleibt liegen")
	w.setze_jahreszeit("sommer")
	await warte(0.4)
	check(w.schneedecke < 0.5, "Sommer: Schnee schmilzt")
	w.setze_schneedecke(0.0)
	w.setze_jahreszeit("fruehling")
	w.setze_jahreszeit("sommer", 0.5)
	await frames(3)
	check(w.jahreszeit > 0.0 and w.jahreszeit < 1.0, "Jahreszeit gleitet (%.2f)" % w.jahreszeit)
	await warte(0.7)
	check(is_equal_approx(w.jahreszeit, 1.0), "Jahreszeit am Ziel")
	w.setze_jahreszeit(3.0)
	w.setze_jahreszeit(0.0, 0.4)
	await frames(3)
	check(w.jahreszeit > 3.0, "vom Winter in den Frühling geht es vorwärts durchs Jahr")
	await warte(0.6)
	w.setze_jahreszeit("sommer")

	# Wind erreicht gemeldete Materialien.
	var sh := Shader.new()
	sh.code = "shader_type spatial; uniform float wind = 1.0; uniform vec2 wind_richtung = vec2(1.0, 0.0);"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	w.melde_windmaterial(mat)
	w.setze_wind(2.0, Vector2(0, -5))
	check(is_equal_approx(mat.get_shader_parameter("wind"), 2.0) and (mat.get_shader_parameter("wind_richtung") as Vector2).is_equal_approx(Vector2(0, -1)), "Wind erreicht das gemeldete Material")
	w.setze("sturm", 1.0, 0.0)
	await frames(2)
	check(mat.get_shader_parameter("wind") > 3.5 and w.regen.neigung() > 30.0, "Sturm: Bäume und Regen im starken Wind")
	check(w.lichter.unruhe > 0.5, "Sturm: Flammen züngeln stärker")
	check(w.lichter.nacht > 0.3, "Sturm am Tag: Fenster leuchten schon")

	# Blitz und Donner.
	var blitze: Array = []
	var donner: Array = []
	w.blitz.connect(func(s): blitze.append(s))
	w.donner.connect(func(s): donner.append(s))
	w.blitze(1.0)
	await frames(2)
	check(blitze.size() >= 1 and w.himmel.blitzlicht.visible, "Blitz zuckt und leuchtet")
	await warte(2.8)
	check(donner.size() >= 1, "Donner folgt dem Blitz")
	check(not w.himmel.blitzlicht.visible or w.himmel.blitz < 1.0, "Blitz klingt ab")
	w.blitz_hell = 0.0
	w.blitze(1.0)
	await frames(2)
	check(not w.himmel.blitzlicht.visible and blitze.size() >= 2, "ohne Aufblitzen: Signal ja, Licht nein")
	w.blitz_hell = 1.0

	# Uhr.
	w.setze("klar", 1.0, 0.0)
	w.setze_zeit(23.5)
	check(is_equal_approx(w.nacht(), 1.0) and w.lichter.nacht > 0.99, "Nacht erreicht die Lichter")
	w.tageslaenge = 4.8
	await warte(0.5)
	check(w.zeit > 0.5 and w.zeit < 6.0, "die Uhr läuft über Mitternacht (%.1f)" % w.zeit)
	w.tageslaenge = 0.0
	var steht := w.zeit
	await frames(3)
	check(is_equal_approx(w.zeit, steht), "die Uhr steht")

	# Spielstand.
	w.setze_zeit(7.25)
	w.setze_jahreszeit("herbst")
	w.setze_wind(1.5, Vector2(0, 1))
	w.setze("schnee", 0.7, 0.0)
	w.setze_schneedecke(0.4)
	var stand: Dictionary = w.stand()
	check(JSON.parse_string(JSON.stringify(stand)) is Dictionary, "Stand passt in einen Spielstand")
	var w2: Wetter = Wetter.new()
	add_child(w2)
	w2.lade(JSON.parse_string(JSON.stringify(stand)))
	await frames(2)
	check(is_equal_approx(w2.zeit, 7.25) and w2.art == "schnee" and is_equal_approx(w2.staerke, 0.7), "geladen: Zeit und Wetter")
	check(is_equal_approx(w2.jahreszeit, 2.0) and is_equal_approx(w2.wind_grund, 1.5) and w2.wind_richtung.is_equal_approx(Vector2(0, 1)), "geladen: Jahreszeit und Wind")
	check(absf(w2.schneedecke - 0.4) < 0.02 and w2.ruht() and w2.schnee.visible, "geladen: Schneeschicht, Wetter sofort da")
	w2.lade({})
	check(w2.art == "schnee", "leerer Stand ändert nichts")
	w2.queue_free()
	w.queue_free()
	await frames(2)


func _demo() -> void:
	var szene: PackedScene = load(DEMO)
	if not check(szene != null, "Demo lädt"):
		return
	var demo = szene.instantiate()
	add_child(demo)
	await frames(5)
	check(demo.wetter != null and demo.kamera != null, "Demo hat Wetter und Kamera")
	check(demo.wetter.decke.belegte() > 20, "Demo: Gelände und Dorf belegt (%d)" % demo.wetter.decke.belegte())
	check(demo.wetter.lichter.fenster_gebaut() == 6 and demo.wetter.lichter.scheine() == 5, "Demo: sechs Fenster, vier Fackeln und ein Feuer")
	check(demo.abschnitt == 0 and demo.wetter.tageslaenge > 0.0, "Demo beginnt mit dem Tageslauf")
	check(demo.uhr(7.5) == "7:30" and demo.uhr(23.999) == "0:00", "Uhrzeit als Text")
	var arten := {}
	var naechte := 0
	for k in demo.ABLAUF.size():
		demo.schritt()
		demo.wetter.sofort()
		await frames(4)
		arten[demo.wetter.art] = true
		if demo.wetter.nacht() > 0.9:
			naechte += 1
		check(demo.abschnitt == (k + 1) % demo.ABLAUF.size(), "Demo: Abschnitt %d" % demo.abschnitt)
	check(arten.size() == Wetter.ARTEN.size(), "Demo zeigt jede Wetterart (%s)" % str(arten.keys()))
	check(naechte >= 1, "Demo zeigt die Nacht")
	check(demo.abschnitt == 0, "Demo beginnt wieder von vorn")
	demo.queue_free()
	await frames(2)
