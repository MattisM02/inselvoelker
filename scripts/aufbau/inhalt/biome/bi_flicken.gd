extends Node3D
## Aufbau-Inhalt, Biome: ein fertiger Flicken Landschaft eines Bioms.
## Boden (BiBoden), Rohstoffquellen (BiQuelle, einzeln abbaubar), Deko (je Art ein MultiMesh) und
## Belebung (Blätter, Vögel, Schmetterlinge, Rauch). Aus einem Startwert: gleiche Zahl, gleicher Flicken.
##
## Aufruf: add_child(BiFlicken.neu("wald", 11.0, 3))
## Die Quellen stehen in `quellen`; wer nur die Teile braucht, nimmt BiProps, BiBoden und die fx-Szenen direkt.

const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const F = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")
const P = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")
const Boden = preload("res://scripts/aufbau/inhalt/biome/bi_boden.gd")
const Quelle = preload("res://scripts/aufbau/inhalt/biome/bi_quelle.gd")
const RAUCH := preload("res://scripts/aufbau/inhalt/biome/fx/fx_rauch.tscn")
const BLAETTER := preload("res://scripts/aufbau/inhalt/biome/fx/fx_blaetter.tscn")
const VOEGEL := preload("res://scripts/aufbau/inhalt/biome/fx/fx_voegel.tscn")
const INSEKTEN := preload("res://scripts/aufbau/inhalt/biome/fx/fx_insekten.tscn")

var biom := "wiese"
var radius := 11.0
var startwert := 1
## Blätter, Vögel, Schmetterlinge, Rauch dazu.
var belebt := true

var boden: MeshInstance3D
## Alle Rohstoffquellen dieses Flickens (BiQuelle).
var quellen: Array = []

var _rng := RandomNumberGenerator.new()
var _belegt: Array = []
var _deko := {}


static func neu(biom_: String, radius_ := 11.0, startwert_ := 1, belebt_ := true) -> Node3D:
	var f = load("res://scripts/aufbau/inhalt/biome/bi_flicken.gd").new()
	f.biom = biom_
	f.radius = radius_
	f.startwert = startwert_
	f.belebt = belebt_
	f.baue()
	return f


func baue() -> void:
	name = StringName("Flicken_" + biom)
	_rng.seed = startwert * 7919 + F.BIOME.find(biom) * 131
	boden = MeshInstance3D.new()
	boden.name = &"Boden"
	boden.mesh = Boden.flicken(biom, radius, startwert)
	add_child(boden)
	match biom:
		"wiese":
			_wiese()
		"wald":
			_wald()
		"fels":
			_fels()
		"lehm":
			_lehm()
		"korn":
			_korn()
		"heide":
			_heide()
	_deko_bauen()


# --- Verteilen ----------------------------------------------------------------------------------

func _hoehe(x: float, z: float) -> float:
	return Boden.hoehe_im_flicken(biom, x, z, radius, startwert)


## Sucht einen freien Platz im Ring r0..r1 (Anteile des Radius) mit Abstand zu allem Bisherigen.
func _platz(abstand: float, r0 := 0.0, r1 := 0.82) -> Vector3:
	for versuch in 40:
		var a := _rng.randf() * TAU
		var d := radius * lerpf(r0, r1, sqrt(_rng.randf()))
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		var frei := true
		for b in _belegt:
			if Vector2(p.x - b.x, p.z - b.z).length() < abstand + b.y:
				frei = false
				break
		if frei:
			_belegt.append(Vector3(p.x, abstand, p.z))
			p.y = _hoehe(p.x, p.z)
			return p
	return Vector3.INF


func _lage(p: Vector3, groesse_min := 0.88, groesse_max := 1.15, dreh := -1.0) -> Transform3D:
	var s := _rng.randf_range(groesse_min, groesse_max)
	var yaw := _rng.randf() * TAU if dreh < 0.0 else dreh
	return Transform3D(Basis.from_euler(Vector3(0, yaw, 0)).scaled(Vector3(s, s, s)), p)


func _quelle(art: String, variante: int, p: Vector3, groesse_min := 0.9, groesse_max := 1.12, dreh := -1.0) -> void:
	if p == Vector3.INF:
		return
	var q = Quelle.neu(art, variante)
	q.transform = _lage(p, groesse_min, groesse_max, dreh)
	q.name = StringName("%s_%d" % [art, quellen.size()])
	add_child(q)
	quellen.append(q)


func _schmuck(art: String, variante: int, p: Vector3, groesse_min := 0.85, groesse_max := 1.2) -> void:
	if p == Vector3.INF:
		return
	var key := "%s/%d" % [art, variante]
	if not _deko.has(key):
		_deko[key] = []
	_deko[key].append(_lage(p, groesse_min, groesse_max))


func _streue(art: String, n: int, abstand: float, r0 := 0.0, r1 := 0.9, groesse_min := 0.85, groesse_max := 1.2) -> void:
	var v := P.varianten(art)
	for k in n:
		_schmuck(art, k % v, _platz(abstand, r0, r1), groesse_min, groesse_max)


func _deko_bauen() -> void:
	for key in _deko:
		var teile: PackedStringArray = key.split("/")
		var liste: Array = _deko[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = P.mesh(teile[0], 0, int(teile[1]))
		mm.instance_count = liste.size()
		for i in liste.size():
			mm.set_instance_transform(i, liste[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = StringName("Deko_%s_%s" % [teile[0], teile[1]])
		mi.multimesh = mm
		add_child(mi)


func _fx(szene: PackedScene, werte: Dictionary, wo := Vector3.ZERO) -> void:
	if not belebt:
		return
	var fx = szene.instantiate()
	for k in werte:
		fx.set(k, werte[k])
	fx.position = wo
	add_child(fx)


# --- Die sechs Biome ----------------------------------------------------------------------------

## Wiese: Bauland. Die Mitte bleibt frei, am Rand Blumeninseln, Blumen, Gras, ein paar Büsche und Steine;
## an einer Stelle des Rands eine feuchte Senke mit Weide, Schilf und Binsen.
func _wiese() -> void:
	_belegt.append(Vector3(0, radius * 0.34, 0))
	var feucht := _rng.randf() * TAU
	var senke := Vector3(cos(feucht), 0, sin(feucht)) * radius * 0.7
	_belegt.append(Vector3(senke.x, 1.3, senke.z))
	_schmuck("tree", 9, Vector3(senke.x, _hoehe(senke.x, senke.z), senke.z), 0.8, 0.9)
	for k in 5:
		var a := feucht + 1.6 + k * 0.75
		var p := senke + Vector3(cos(a), 0, sin(a)) * (1.9 + 0.5 * (k % 2))
		_belegt.append(Vector3(p.x, 0.5, p.z))
		_schmuck("schilf", k % 3, Vector3(p.x, _hoehe(p.x, p.z), p.z), 0.85, 1.1)
	_streue("busch", 5, 1.2, 0.55, 0.88)
	_streue("stein", 4, 0.8, 0.5, 0.9)
	_streue("blumeninsel", 4, 1.1, 0.45, 0.88, 0.9, 1.15)
	_belegt.pop_front()
	_streue("blume", 26, 0.45, 0.1, 0.9)
	_streue("gras", 46, 0.3, 0.0, 0.92)
	_fx(INSEKTEN, {"anzahl": 7, "radius": radius * 0.55})

## Wald: Tannen als Grundton, dazwischen Laubbäume, Birken, Fichte, Eiche, Pappel und Zwiesel-Buche; am Boden
## Farn, Moos, Wurzeln, Stümpfe, Reisig, Pilze und Hasel.
func _wald() -> void:
	var folge: Array = [0, 1, 0, 2, 6, 3, 11, 0, 8, 0, 5, 3, 0, 2, 4, 7, 0, 3]
	for k in folge.size():
		_quelle("tree", folge[k], _platz(1.25, 0.0, 0.8), 0.88, 1.18)
	_schmuck("holzstapel", 0, _platz(1.0, 0.45, 0.8), 1.0, 1.0)
	_schmuck("wurzel", 1, _platz(1.3, 0.3, 0.8), 0.9, 1.05)
	_schmuck("busch", 6, _platz(0.9, 0.5, 0.88), 0.85, 1.05)
	_streue("stumpf", 3, 0.7, 0.2, 0.85)
	_streue("totholz", 3, 0.9, 0.2, 0.85, 0.8, 1.0)
	_streue("wurzel", 3, 0.6, 0.0, 0.8, 0.8, 1.1)
	_streue("farn", 16, 0.45, 0.0, 0.9)
	_streue("moos", 9, 0.4, 0.0, 0.9, 0.8, 1.3)
	_streue("pilz", 5, 0.35, 0.1, 0.88)
	_streue("busch", 4, 0.8, 0.3, 0.9, 0.7, 1.0)
	_streue("gras", 16, 0.3, 0.0, 0.92)
	_fx(BLAETTER, {"radius": radius * 0.6, "hoehe": 4.6, "menge": 16})
	_fx(VOEGEL, {"anzahl": 1, "radius": radius * 0.6, "hoehe": 9.5})

## Felsland: Felsgruppen mit Erzadern in vier Formen (breit, Platten, Nadeln, Tafel), Geröll und Schutt, ein
## Steinmann, Moos im Schatten, karges Gras und am Rand eine windschiefe Kiefer.
func _fels() -> void:
	for k in 8:
		_quelle("rock", k % 4, _platz(2.0, 0.0, 0.78), 0.85, 1.3)
	_schmuck("findling", 3, _platz(0.9, 0.4, 0.85), 0.9, 1.1)
	_schmuck("tree", 10, _platz(1.4, 0.72, 0.88), 0.85, 1.0)
	_streue("geroell", 6, 1.1, 0.2, 0.9, 0.8, 1.2)
	_streue("stein", 22, 0.6, 0.0, 0.92, 0.8, 1.6)
	_streue("moos", 6, 0.4, 0.0, 0.9, 0.7, 1.1)
	_streue("gras", 10, 0.3, 0.0, 0.92)
	_streue("busch", 2, 0.9, 0.5, 0.9, 0.6, 0.8)

## Lehmhügel, brachliegend: kahle, trockene Erde mit Lehmgruben in den Kuppen; kein Bewuchs, nur Erdschollen,
## rissige Trockenplatten und ein paar kleine Steine.
func _lehm() -> void:
	for k in 6:
		_quelle("clay", k % 2, _platz(2.3, 0.0, 0.78), 0.85, 1.15)
	for k in 4:
		_schmuck("stein", k % 3, _platz(0.6, 0.0, 0.9), 0.45, 0.7)
	_streue("scholle", 12, 0.75, 0.0, 0.9, 0.8, 1.3)

## Kornaue: Korn in Reihen entlang der Furchen, Garben am Rand, ein paar Blumen.
func _korn() -> void:
	var laengs := Vector3(0.91, 0, -0.42).normalized()
	var quer := Vector3(0.42, 0, 0.91).normalized()
	var n := int(radius / 1.5) + 1
	for b in range(-n, n + 1):
		for a in range(-n, n + 1):
			var p := laengs * (a * 1.55 + (b & 1) * 0.5) + quer * (b * 1.8)
			if p.length() > radius * 0.76:
				continue
			# Ein Weg quer durchs Feld bleibt frei.
			if absf(p.dot(laengs) - 0.8) < 0.9:
				continue
			p += Vector3(_rng.randf_range(-0.15, 0.15), 0, _rng.randf_range(-0.15, 0.15))
			_belegt.append(Vector3(p.x, 0.7, p.z))
			p.y = _hoehe(p.x, p.z)
			_quelle("grain", (a + b) & 1, p, 0.92, 1.1)
	_streue("garbe", 4, 0.6, 0.78, 0.9, 1.0, 1.1)
	# Feldrain: Mohn und Kornblumen, Lesesteinhaufen, Disteln.
	_streue("rain", 10, 0.8, 0.79, 0.93, 0.9, 1.15)
	_streue("blume", 8, 0.4, 0.76, 0.92)
	_streue("gras", 14, 0.3, 0.78, 0.93)
	_fx(INSEKTEN, {"anzahl": 4, "radius": radius * 0.5})
	_fx(VOEGEL, {"anzahl": 1, "radius": radius * 0.5, "hoehe": 7.5, "tempo": 1.2})


## Heide als Schafwiese, schlicht wie die Wiese am Dorfstart: Gras, wenige Büsche, die Schafe darauf.
func _heide() -> void:
	for k in 6:
		_quelle("schaf", k % 2, _platz(1.3, 0.0, 0.7), 0.9, 1.1)
	_streue("busch", 3, 1.2, 0.5, 0.88, 0.7, 1.0)
	# Wenige Tupfer am Rand: Ginster, ein hoher Heidebusch, ein Steinmann.
	_schmuck("busch", 7, _platz(1.0, 0.6, 0.88), 0.85, 1.05)
	_schmuck("busch", 7, _platz(1.0, 0.6, 0.88), 0.7, 0.9)
	_schmuck("heidekraut", 4, _platz(0.8, 0.55, 0.88), 0.9, 1.1)
	_schmuck("findling", 3, _platz(0.9, 0.6, 0.88), 0.8, 0.95)
	_streue("gras", 30, 0.3, 0.0, 0.92)
	_streue("blume", 6, 0.45, 0.2, 0.9)
	_fx(INSEKTEN, {"anzahl": 5, "radius": radius * 0.5})
