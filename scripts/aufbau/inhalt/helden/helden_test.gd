extends SceneTree
## Test der Helden-Bibliothek. Lädt nur die eigenen Dateien, die Figuren-Bibliothek und die Vorschau-Szene.
## Aufruf: godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/helden/helden_test.gd

const Held = preload("res://scripts/aufbau/inhalt/helden/held.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

const FARBEN := {
	"handelsliga": Color("#E07A2E"), "bergvolk": Color("#76132F"),
	"waldlaeufer": Color("#FFAEC9"), "seefahrerbund": Color("#2F62AE"),
}

var _fehler := 0
var _geprueft := 0


func _initialize() -> void:
	_lauf.call_deferred()


func _ok(bedingung: bool, text: String) -> void:
	_geprueft += 1
	if not bedingung:
		_fehler += 1
		printerr("FEHLER: ", text)


func _lauf() -> void:
	_test_meshes()
	_test_staerken()
	_test_titel()
	_test_tatigkeiten()
	await _test_demo()
	if _fehler == 0:
		print("HELDEN-TEST OK (%d Prüfungen)" % _geprueft)
	else:
		printerr("HELDEN-TEST: %d von %d Prüfungen fehlgeschlagen" % [_fehler, _geprueft])
	quit(1 if _fehler > 0 else 0)


## Höchste Spitze und Breite eines Meshes in der Ruhepose.
func _rand(mesh: Mesh) -> AABB:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var box := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box = box.expand(v)
	return box


func _test_meshes() -> void:
	var wacht := FigNetz.waechter(FARBEN["bergvolk"], "triangle")
	var wacht_flaechen := FigNetz.flaechen(wacht)
	var ids := {}
	for volk in Held.VOELKER:
		var farbe: Color = FARBEN[volk]
		var m := Held.mesh(volk, farbe)
		_ok(m != null and m.get_surface_count() == 1, "%s: ein Mesh mit einer Fläche" % volk)  # i18n: aus
		_ok(Held.mesh(volk, farbe) == m, "%s: Mesh wird gemerkt" % volk)  # i18n: aus
		ids[m.get_rid()] = true
		var n := FigNetz.flaechen(m)
		# Held auf dem Niveau der neuen Figuren: mindestens so fein wie ein Wächter, aber im Rahmen für Web/iPad.
		_ok(n >= int(wacht_flaechen * 1.1) and n <= 3000, "%s: %d Flächen (Wächter %d), muss mindestens 1,1-mal so viele haben und höchstens 3000" % [volk, n, wacht_flaechen])  # i18n: aus
		var arrays := m.surface_get_arrays(0)
		_ok((arrays[Mesh.ARRAY_COLOR] as PackedColorArray).size() > 0, "%s: Farbe je Ecke" % volk)  # i18n: aus
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var maxg := 0.0
		for u in uv:
			maxg = maxf(maxg, u.x)
		_ok(maxg <= float(P.FR) and maxg >= float(P.K), "%s: Gelenknummern liegen im Gerüst (max %.0f)" % [volk, maxg])  # i18n: aus
		# Ursprung am Boden, Blick +Z, Held über dem Wächter, aber im Rahmen
		var box := _rand(m)
		_ok(absf(box.position.y) < 0.02, "%s: Sohle am Boden (%.3f)" % [volk, box.position.y])  # i18n: aus
		var hoch := (box.position.y + box.size.y) * Held.GROESSE
		_ok(hoch >= 1.8 and hoch > _rand(wacht).end.y * 1.05, "%s: Held mit Größenfaktor %.2f m, höher als der Wächter" % [volk, hoch])  # i18n: aus
		_ok(box.size.x < 1.6 and box.size.x > 0.6, "%s: Breite plausibel (%.2f)" % [volk, box.size.x])  # i18n: aus
		_ok(box.position.z < -0.1 and box.position.z + box.size.z > 0.9, "%s: reicht nach vorn und hinten (Waffe +Z, Umhang -Z)" % volk)  # i18n: aus
		_ok(m.custom_aabb.encloses(box), "%s: custom_aabb umschließt das Mesh" % volk)  # i18n: aus
		# Umhang: es gibt Fläche hinter dem Rücken
		var hinten := 0
		for v in arrays[Mesh.ARRAY_VERTEX]:
			if v.z < -0.26 and v.y > 0.4 and v.y < 1.1:
				hinten += 1
		_ok(hinten > 12, "%s: Umhang hinter dem Rücken (%d Ecken)" % [volk, hinten])  # i18n: aus
		_erkennung(volk, arrays)
	_ok(ids.size() == Held.VOELKER.size(), "jedes Volk hat ein eigenes Mesh")  # i18n: aus
	# Sichtbar anders als der Wächter: Mehr Fläche, höher oder breiter
	var mat := Held.material()
	_ok(mat is ShaderMaterial and mat.shader != null, "Material mit Shader")  # i18n: aus
	_ok(Held.mesh("unbekannt", Color.WHITE) != null, "unbekanntes Volk liefert ein Ersatz-Mesh")  # i18n: aus


## Erkennungsmerkmale eines Anführers: Zier über dem Kopf, Volkszeichen groß auf dem Schild (weit außen am
## linken Unterarm) und auf dem Umhang (Rumpf, hinter dem Rücken).
func _erkennung(volk: String, arrays: Array) -> void:
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var kopf := 0.0
	var schild_x := 0.0
	var rueck := 0
	for i in vs.size():
		var g := int(uv[i].x)
		if g == P.K:
			kopf = maxf(kopf, vs[i].y)
		elif g == P.UL:
			schild_x = maxf(schild_x, vs[i].x)
		elif g == P.R and vs[i].z < -0.3:
			rueck += 1
	_ok(kopf > 1.64, "%s: Zier über dem Kopf (%.2f m)" % [volk, kopf])  # i18n: aus
	_ok(schild_x > 0.42, "%s: Schild mit Volkszeichen steht weit genug heraus (%.2f m)" % [volk, schild_x])  # i18n: aus
	_ok(rueck > 80, "%s: Volkszeichen und Umhang auf dem Rücken (%d Ecken)" % [volk, rueck])  # i18n: aus


func _test_staerken() -> void:
	var arten := {}
	for volk in Held.VOELKER:
		var s := Held.staerke(volk)
		for k in ["art", "wert", "radius", "ziel", "text"]:
			_ok(s.has(k), "%s: Stärke hat %s" % [volk, k])  # i18n: aus
		_ok(str(s.get("art", "")) != "" and not arten.has(s.get("art")), "%s: eigene Art %s" % [volk, s.get("art")])  # i18n: aus
		arten[s.get("art")] = true
		var w := float(s.get("wert", -1.0))
		_ok(w > 0.0 and w <= 0.3, "%s: Wert %.2f leicht und fair (0 bis 0,3)" % [volk, w])  # i18n: aus
		var r := float(s.get("radius", -1.0))
		_ok(r >= 0.0 and r <= 15.0, "%s: Radius %.1f" % [volk, r])  # i18n: aus
		_ok(str(s.get("text", "")).length() > 20, "%s: Text" % volk)  # i18n: aus
		# Kopie: Ändern wirkt nicht auf die Daten
		s["wert"] = 99.0
		_ok(float(Held.staerke(volk)["wert"]) < 1.0, "%s: staerke() gibt eine Kopie" % volk)  # i18n: aus
	_ok(Held.staerke("bergvolk")["art"] == "panzerung", "Bergvolk: Panzerung")  # i18n: aus
	_ok(Held.staerke("handelsliga")["art"] == "baukosten", "Handelsliga: Baukosten")  # i18n: aus
	_ok(Held.staerke("waldlaeufer")["art"] == "tempo_sicht" and float(Held.staerke("waldlaeufer")["sicht"]) > 0.0, "Waldläufer: Tempo und Sicht")  # i18n: aus
	_ok(Held.staerke("seefahrerbund")["art"] == "ansturm", "Seefahrerbund: Ansturm")  # i18n: aus
	_ok(Held.staerke("nichts").is_empty(), "unbekanntes Volk: leere Stärke")  # i18n: aus


func _test_titel() -> void:
	var titel := {}
	for volk in Held.VOELKER:
		var t := Held.name_vorschlag(volk)
		_ok(t.length() >= 4 and not titel.has(t), "%s: eigener Titel %s" % [volk, t])  # i18n: aus
		titel[t] = true
		_ok(Held.form(volk) in FigNetz.FORMEN, "%s: Form" % volk)  # i18n: aus
	_ok(Held.form("bergvolk") == "triangle" and Held.form("handelsliga") == "circle", "Formen wie bei den Figuren")  # i18n: aus
	_ok(Held.GROESSE > 1.0 and Held.GROESSE < 1.3, "Größenfaktor")  # i18n: aus
	var xf := Held.transform(Vector3(1, 0, 2), 0.5)
	_ok(is_equal_approx(xf.basis.get_scale().y, Held.GROESSE) and xf.origin == Vector3(1, 0, 2), "transform()")  # i18n: aus


func _test_tatigkeiten() -> void:
	var rig := P.rig()
	for name in Held.TAETIGKEITEN:
		var nr: int = Held.TAETIGKEITEN[name]
		_ok(P.NAMEN[nr] == name, "Tätigkeit %s hat die Nummer %d" % [name, nr])  # i18n: aus
	for must in ["wache", "marsch", "angriff", "block", "jubeln", "winken", "gehen"]:
		_ok(Held.TAETIGKEITEN.has(must), "Held kann %s" % must)  # i18n: aus
	_ok(rig.has("gelenke"), "Gerüst der Figuren")  # i18n: aus


func _test_demo() -> void:
	var szene: PackedScene = load("res://scenes/aufbau/demo_helden.tscn")
	_ok(szene != null, "Vorschau-Szene lädt")  # i18n: aus
	if szene == null:
		return
	var demo: Node = szene.instantiate()
	root.add_child(demo)
	for i in 6:
		await process_frame
	var mm_ok := 0
	for k in demo.find_children("*", "MultiMeshInstance3D", true, false):
		mm_ok += 1
	_ok(mm_ok == 6, "Vorschau zeichnet 6 Meshes (vier Helden, Wächter, Insulaner), gefunden %d" % mm_ok)  # i18n: aus
	_ok(demo.get_node_or_null("Bild") != null and demo.get_node_or_null("Streifen") != null, "Bild und Beschriftungsstreifen")  # i18n: aus
	demo.queue_free()
	await process_frame
