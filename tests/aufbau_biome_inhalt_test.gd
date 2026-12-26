extends Node
## Aufbau-Inhalt, Biome: kleiner Test. Lädt nur die Biom-Bibliothek und ihre Vorschau, ohne Fenster.
## Prüft Namen und Bodenfarben, jeden Prop in jeder Stufe (ein Material, Vertexfarben, Budget, Ursprung am
## Boden), den Boden, die Effekt-Szenen, die Übergänge beim Abbau und lässt die Demo laufen.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/aufbau_biome_inhalt_test.tscn

const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const F = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")
const P = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")
const Boden = preload("res://scripts/aufbau/inhalt/biome/bi_boden.gd")
const Quelle = preload("res://scripts/aufbau/inhalt/biome/bi_quelle.gd")
const Flicken = preload("res://scripts/aufbau/inhalt/biome/bi_flicken.gd")
const Bogen = preload("res://scripts/aufbau/inhalt/biome/werkzeug/beiwerk_bogen.gd")
const DEMO := "res://scenes/aufbau/demo_biome.tscn"
const FX_ORDNER := "res://scripts/aufbau/inhalt/biome/fx/"
const FX: Array = ["fx_staub", "fx_splitter", "fx_rauch", "fx_blaetter", "fx_voegel", "fx_insekten", "fx_wind"]
const BUDGET := 1500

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
	_props()
	_boden()
	_beiwerk()
	await _effekte()
	await _abbau()
	await _demo()
	print("BIOME: %d Prüfungen, %d fehlgeschlagen" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _farben() -> void:
	check(F.BIOME == ["wiese", "wald", "fels", "lehm", "korn", "heide"], "Biom-Namen wie mit dem Lead vereinbart")
	for biom in F.BIOME:
		check(F.BODEN.has(biom), "Bodenfarbe für %s" % biom)
		check(F.PALETTE[biom].size() == 4 and F.PALETTE[biom][0] == F.BODEN[biom], "Palette %s beginnt mit der Grundfarbe" % biom)
		check(F.ROHSTOFF.has(biom), "Rohstoff für %s" % biom)
	# Jedes Biom ist am Boden allein an der Farbe zu unterscheiden.
	for a in F.BIOME.size():
		for b in range(a + 1, F.BIOME.size()):
			var ca: Color = F.BODEN[F.BIOME[a]]
			var cb: Color = F.BODEN[F.BIOME[b]]
			var d := Vector3(ca.r - cb.r, ca.g - cb.g, ca.b - cb.b).length()
			check(d > 0.12, "Boden %s und %s unterscheiden sich (%.2f)" % [F.BIOME[a], F.BIOME[b], d])


func _props() -> void:
	for art in ["tree", "rock", "clay", "grain", "schaf"]:
		check(P.ist_rohstoff(art), "Rohstoff-Prop %s vorhanden" % art)
	for art in ["busch", "blume", "stein"]:
		check(P.varianten(art) > 0, "Deko %s vorhanden" % art)
	for art in P.arten():
		var stufen: int = P.STUFEN if P.ist_rohstoff(art) else 1
		for v in P.varianten(art):
			var groessen: Array = []
			for s in stufen:
				var wo := "%s/%d/%d" % [art, s, v]
				var mesh: ArrayMesh = P.mesh(art, s, v)
				if not check(mesh != null and mesh.get_surface_count() == 1, "%s: ein Mesh mit einer Fläche" % wo):
					continue
				check(mesh.surface_get_material(0) == M.material(), "%s: das gemeinsame Material" % wo)
				var n: int = M.flaechen(mesh)
				check(n > 0 and n <= BUDGET, "%s: %d Flächen (höchstens %d)" % [wo, n, BUDGET])
				check(mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != null, "%s: Vertexfarben" % wo)
				var box: AABB = mesh.get_aabb()
				check(box.position.y > (-0.6 if art == "rock" else -0.12) and box.position.y < 0.2, "%s: steht auf dem Boden (%.2f)" % [wo, box.position.y])
				check(absf(box.get_center().z) < 1.0 and box.position.x < 0.1 and box.end.x > -0.1, "%s: Ursprung in der Mitte" % wo)
				check(P.mesh(art, s, v) == mesh, "%s: aus dem Zwischenspeicher" % wo)
				groessen.append(box.size.y)
			if stufen == 3 and art != "schaf":
				check(groessen[2] < groessen[0], "%s/%d: leer ist niedriger als voll" % [art, v])
	check(P.mesh("gibtsnicht") == null, "unbekannte Art liefert nichts")
	# Fernformen der Bäume: deutlich sparsamer, gleicher Umriss, dasselbe Material.
	for v in P.varianten("tree"):
		var nah: ArrayMesh = P.mesh("tree", P.VOLL, v)
		var weit: ArrayMesh = P.fern("tree", v)
		check(weit != null and weit.surface_get_material(0) == M.material(), "Fernbaum %d: das gemeinsame Material" % v)
		check(M.flaechen(weit) <= 120 and M.flaechen(weit) * 2 <= M.flaechen(nah), "Fernbaum %d: %d statt %d Flächen" % [v, M.flaechen(weit), M.flaechen(nah)])
		check(absf(weit.get_aabb().size.y - nah.get_aabb().size.y) < nah.get_aabb().size.y * 0.2, "Fernbaum %d: gleiche Höhe" % v)
		check(P.fern("tree", v) == weit, "Fernbaum %d: aus dem Zwischenspeicher" % v)
	check(P.fern("stein", 1) == P.mesh("stein", 0, 1), "Fernform anderer Arten ist das gewöhnliche Mesh")
	check(P.mesh("tree", 9, 99) == P.mesh("tree", P.LEER, 99 % 4), "Stufe und Variante werden eingegrenzt")


## Neues Beiwerk: Die Vorschaubögen nennen nur, was es gibt; jeder Flicken bleibt sparsam (wenige MultiMeshes,
## überschaubare Flächenzahl), damit das Beiwerk auf dem iPad nichts kostet.
func _beiwerk() -> void:
	for art in ["wurzel", "moos", "geroell", "scholle", "schilf", "blumeninsel", "rain"]:
		check(P.varianten(art) >= 2 and not P.ist_rohstoff(art), "Beiwerk %s vorhanden" % art)
	for name_ in Bogen.SAETZE:
		var satz: Dictionary = Bogen.SAETZE[name_]
		check(F.BIOME.has(satz.biom), "Bogen %s: Biom %s" % [name_, satz.biom])
		for t in satz.teile:
			check(int(t[1]) < P.varianten(t[0]), "Bogen %s: %s/%d gibt es" % [name_, t[0], t[1]])
		var b: Node3D = Bogen.buehne(satz)
		check(b.get_node_or_null("Kamera") != null and b.get_child_count() >= satz.teile.size() + 3, "Bogen %s baut seine Bühne" % name_)
		b.free()
	for biom in F.BIOME:
		var f = Flicken.neu(biom, 11.0, 3, false)
		var zuege := 0
		var instanzen := 0
		var flaechen := 0
		for c in f.get_children():
			if c is MultiMeshInstance3D:
				zuege += 1
				instanzen += c.multimesh.instance_count
				flaechen += c.multimesh.instance_count * M.flaechen(c.multimesh.mesh)
		print("  Flicken %s: %d Deko-MultiMeshes, %d Instanzen, %d Flächen" % [biom, zuege, instanzen, flaechen])
		check(zuege <= 45 and flaechen <= 40000, "Flicken %s: Deko bleibt sparsam (%d Züge, %d Flächen)" % [biom, zuege, flaechen])
		f.free()


func _boden() -> void:
	for biom in F.BIOME:
		var mesh: ArrayMesh = Boden.flicken(biom, 11.0, 2)
		var n: int = M.flaechen(mesh)
		check(n > 300 and n < 3000, "Boden %s: %d Flächen" % [biom, n])
		var box: AABB = mesh.get_aabb()
		check(box.position.y >= 0.0, "Boden %s liegt über null" % biom)
		check(box.size.x > 19.0 and box.size.x < 22.5, "Boden %s: Durchmesser %.1f" % [biom, box.size.x])
		check(Boden.flicken(biom, 11.0, 2).get_aabb() == box, "Boden %s: gleicher Startwert, gleicher Boden" % biom)
		var bunt := {}
		for k in 60:
			bunt[Boden.farbe(biom, k * 0.7 - 20.0, k * 0.37, 2).to_html()] = true
			check(Boden.hoehe(biom, k * 0.7 - 20.0, k * 0.37, 2) >= 0.0, "Boden %s: Höhe nie unter null" % biom)
		check(bunt.size() >= 3, "Boden %s: mehrere Töne (%d)" % [biom, bunt.size()])
	check(Boden.flicken("fels", 11.0, 2).get_aabb().size.y > Boden.flicken("wiese", 11.0, 2).get_aabb().size.y * 2.0, "Felsland ist bewegter als die Wiese")


func _effekte() -> void:
	for name_ in FX:
		var szene: PackedScene = load(FX_ORDNER + name_ + ".tscn")
		if not check(szene != null, "%s lädt" % name_):
			continue
		var fx: Node3D = szene.instantiate()
		fx.position = Vector3(3, 1, 2)
		add_child(fx)
		await frames(3)
		check(fx.get_child_count() > 0, "%s baut sich auf" % name_)
		if name_ in ["fx_staub", "fx_splitter"]:
			await warte(2.0)
			check(not is_instance_valid(fx), "%s räumt sich selbst weg" % name_)
		else:
			fx.queue_free()
	check(M.wind() > 0.0, "Wind ist gesetzt (%.2f)" % M.wind())
	M.setze_wind(0.0)
	check(M.wind() == 0.0, "Wind lässt sich abstellen")
	M.setze_wind(1.0)
	await frames(2)


func _abbau() -> void:
	for art in P.ROHSTOFFE:
		var q = Quelle.neu(art, 0)
		add_child(q)
		var gemeldet: Array = []
		q.stufe_geaendert.connect(func(s): gemeldet.append(s))
		check(q.koerper.mesh == P.mesh(art, P.VOLL, 0), "%s beginnt voll" % art)
		q.treffer()
		await warte(0.5)
		check(q.stufe == P.VOLL and q.koerper.rotation.is_zero_approx(), "%s: Treffer ändert die Stufe nicht" % art)
		check(q.abbauen(), "%s: abbauen" % art)
		check(q.stufe == P.HALB and q.ist_bewegt(), "%s: Übergang läuft" % art)
		await warte(2.6)
		check(not q.ist_bewegt() and q.koerper.mesh == P.mesh(art, P.HALB, 0), "%s: halb" % art)
		check(q.koerper.position.is_zero_approx() and q.koerper.scale.is_equal_approx(Vector3.ONE), "%s: steht wieder ruhig" % art)
		q.abbauen()
		await warte(0.9)
		check(q.ist_leer() and q.koerper.mesh == P.mesh(art, P.LEER, 0), "%s: leer" % art)
		check(not q.abbauen(), "%s: leer bleibt leer" % art)
		q.nachwachsen(0.6)
		await warte(1.4)
		check(q.stufe == P.VOLL and q.koerper.mesh == P.mesh(art, P.VOLL, 0), "%s: wächst nach" % art)
		check(gemeldet == [P.HALB, P.LEER, P.VOLL], "%s: meldet jede Stufe (%s)" % [art, str(gemeldet)])
		# Mitten im Sturz umschalten: kein Rest bleibt hängen.
		q.abbauen()
		await frames(3)
		q.setze_stufe(P.LEER, false)
		await frames(3)
		var reste := 0
		for c in q.get_children():
			if c is MeshInstance3D:
				reste += 1
		check(reste == 1 and q.koerper.mesh == P.mesh(art, P.LEER, 0), "%s: sofort setzen räumt den Übergang ab" % art)
		q.queue_free()
	await frames(2)


func _demo() -> void:
	var szene: PackedScene = load(DEMO)
	if not check(szene != null, "Demo lädt"):
		return
	var demo = szene.instantiate()
	add_child(demo)
	await frames(5)
	check(demo.flicken.size() == 6, "Demo zeigt sechs Biome")
	for biom in F.BIOME:
		var f = demo.flicken.get(biom)
		if not check(f != null, "Flicken %s" % biom):
			continue
		check(f.boden.mesh != null, "Flicken %s hat Boden" % biom)
		var art: String = F.ROHSTOFF[biom]
		if art == "":
			check(f.quellen.is_empty(), "Wiese ist Bauland ohne Quellen")
		else:
			check(f.quellen.size() >= 5, "Flicken %s: %d Quellen" % [biom, f.quellen.size()])
			for q in f.quellen:
				if q.art != art:
					check(false, "Flicken %s: nur %s" % [biom, art])
					break
	# Abbau reihum laufen lassen: jede Stufe kommt vor, nichts bleibt hängen.
	for k in 60:
		demo.schritt()
		await frames(2)
	var stufen := {}
	for biom in F.BIOME:
		for q in demo.flicken[biom].quellen:
			stufen[q.stufe] = true
	check(stufen.size() == 3, "Demo: voll, halb und leer sind zu sehen")
	for was in ["wald", "katalog", ""]:
		demo.zeige(was)
		await frames(4)
	await warte(2.5)
	demo.queue_free()
	await frames(3)
