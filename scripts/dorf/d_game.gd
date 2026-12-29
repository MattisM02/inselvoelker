extends RefCounted
## Aufbau NEU („Dorf“): Regelkern ohne Anzeige. Eine Lichtung im Wald, kein Wasser, kein Sechseckbrett.
## Insulaner holen Rohstoffe an Quellen (Baum, Fels, Lehmgrube, Wildkorn, später Acker und Pferch), tragen sie ins
## Lager und bauen frei gesetzte Gebäude. Alles läuft in festen Schritten und nur über cmd(), damit Computer,
## Spielstand und Leitung (Mitschrift wie im alten Aufbau) denselben Weg nehmen. Konzept: docs/aufbau_neu.md.

signal event(kind: String, data: Dictionary)

const Res = preload("res://scripts/core/res.gd")
const Dekor = preload("res://scripts/aufbau/inhalt/dekor/dekor.gd")

const TICKS_PER_SECOND := 10
const CONFIG_PATH := "res://data/dorf.json"
## Abstand, ab dem ein Insulaner an Quelle, Baustelle oder Lager „da“ ist.
const REACH := 0.6
## Freier Streifen zwischen zwei Gebäuden.
const GAP := 0.5
## Höchster Höhenunterschied unter einem Gebäude.
const MAX_SLOPE := 0.9
## Kante einer Wegkachel.
const PATH_CELL := 4.0
## Höchster Höhenunterschied unter einer Wegkachel bzw. zwischen den Enden eines Zaunabschnitts.
const PATH_SLOPE := 1.6
const LINE_SLOPE := 2.2
## Feierabend im Computer-Dorf: So oft (Takte) sucht sich ein freier Bewohner einen neuen Platz im Dorf.
const STROLL_TICKS := 320
## Anteil des Teich-Halbmessers, der Wasser ist (der Rest ist flaches Ufer).
const POND_WATER := 0.8
## Gelände ohne eigene Landschaft (biome_at sieht sie nicht): Hügel und Teiche.
const RELIEF := ["huegel", "teich"]
## Richtung eines Abschnitts je Achtelschritt (so dreht auch die Ansicht: um die Hochachse, X nach −Z).
const DIRS: Array = [
	Vector2(1.0, 0.0), Vector2(0.7071, -0.7071), Vector2(0.0, -1.0), Vector2(-0.7071, -0.7071),
	Vector2(-1.0, 0.0), Vector2(-0.7071, 0.7071), Vector2(0.0, 1.0), Vector2(0.7071, 0.7071),
]
## Zwölf feste Richtungen (Einheitsvektoren) für Warteplätze am Dorfplatz; ohne Winkelfunktionen im Schritt.
const RING: Array = [
	Vector2(1.0, 0.0), Vector2(0.866, 0.5), Vector2(0.5, 0.866), Vector2(0.0, 1.0), Vector2(-0.5, 0.866), Vector2(-0.866, 0.5),
	Vector2(-1.0, 0.0), Vector2(-0.866, -0.5), Vector2(-0.5, -0.866), Vector2(0.0, -1.0), Vector2(0.5, -0.866), Vector2(0.866, -0.5),
]

var cfg := {}
var seed_value := 0
## Karte der Partie (data/dorf_karten.json): Sie bestimmt Größe, Startplätze und Landschaften. "lichtung" ist die Welt,
## wie sie immer war (Standard für alte Spielstände, Online und das Training).
var karte := MAP_DEFAULT
const MAP_DEFAULT := "lichtung"
const MAPS_PATH := "res://data/dorf_karten.json"
static var _maps: Dictionary = {}
## Küste (Karte mit map.coast, Anteil am Spielland): Mittlerer Halbmesser des Lands in m, 0 = keine Küste (Wald bis
## zum Rand wie auf der Lichtung). Dahinter Meer auf SEA_LEVEL: nicht bebaubar, man läuft am Strand entlang.
var _coast := 0.0
const SEA_LEVEL := 0.9
## Wie stark die Küste ein- und ausbuchtet (Anteil des Halbmessers).
const COAST_WOBBLE := 0.09
## Seen: Teiche ab diesem Halbmesser (m). Ihr Spiegel liegt knapp unter dem niedrigsten Ufer, der Grund flach darunter
## (kleine Teiche bleiben Mulden wie immer). _lake_w: Spiegel je Landschaft (Index in patches), sonst NAN.
const LAKE_R := 9.0
var _lake_w: Array = []
## Klassisches Brett (Karte mit map.board): 19 Waben in Reihen 3-4-5-4-3 (Spitze nach oben), Halbmesser _hex_r (m).
## _hexes: [{q, r, c: Mitte, kind}] – Landschaften wie im Brettspiel (4 Wald, 4 Heide, 4 Korn, 3 Lehm, 3 Fels), in der
## Mitte Wiese statt Wüste; die Verteilung kommt aus dem Startwert. Meer rundum, die Küste folgt dem Umriss der Waben.
var _hex_r := 0.0
## Zahl der Dörfer (für faire Waben rund um die Startecken).
var _board_n := 0
var _hexes: Array = []
var _hex_at: Dictionary = {}
const HEX_KINDS := ["wald", "wald", "wald", "wald", "heide", "heide", "heide", "heide", "korn", "korn", "korn", "korn",
	"lehm", "lehm", "lehm", "fels", "fels", "fels"]
const HEX_DIRS := [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]
var tick := 0
var phase := "run"
## Online (scripts/net/net_dorf.gd): Mitschrift des Hosts – jeder ausgeführte Befehl ["c", p, name, args] und jeder
## Zeitschritt ["s"]. Der Gast spielt sie auf seinem Abbild nach (d_replica.gd). null = keine Mitschrift.
var journal = null
## Je Spieler: {"people": Volk, "res": [5 Zahlen], "start": Vector2, "auto": Computer-Dorf}
var players: Array = []
## Quellen in der Landschaft: {"id", "kind", "x", "z", "left", "var"}; left 0 = abgeerntet (bleibt als Stumpf stehen).
var nodes: Array = []
## Gebäude: {"id", "type", "p", "x", "z", "rot", "done", "work", "queue", "train", "lvl"} (lvl: Stufe ab 1, Ausbau)
var buildings: Array = []
var islanders: Array = []
## Landschaften außer Wiese und Wald: {"kind": "fels"/"lehm"/"korn"/"heide", "x", "z", "r"}. Jede hat ihren Rohstoff.
var patches: Array = []
## Räuberlager (neutrale Gegner): "aus", "leicht", "mittel" oder "schwer". Lager liegen weit weg von den Dörfern,
## schicken ab und zu einen Trupp, der aus dem größten Vorrat stiehlt, und lassen sich mit Wachen am Banner räumen.
var wild := "aus"
var camps: Array = []
## Kampf-Schalter: "friedlich" (keine Räuber, keine Anführer), "raeuber" (Räuber, die sich wehren), "alle" (dazu
## Plündern bei den Nachbarn). Mit Kampf hat jedes Volk genau einen Anführer (Helden-Bibliothek: Stärke je Volk).
const FIGHTS: Array = ["friedlich", "raeuber", "alle"]
var fight := "raeuber"
## Siegziel: "frei" (kein Ende), "wahrzeichen" (zuerst fertig gebaut), "dorf" (zuerst goal_n Bewohner), "reich" (zuerst
## goal_n im Vorrat), "raeuber" (alle Lager geräumt: wer die meisten geräumt hat). Weitere Ziele (etwa „letztes Volk“ mit
## dem Kampf) kommen in GOALS und _goal_winner dazu. Gewonnen ist einmal; die Partie läuft danach frei weiter.
const GOALS: Array = ["frei", "wahrzeichen", "dorf", "reich", "raeuber"]
var goal := "frei"
## Himmel: Tageszeit und Wetter folgen aus der Uhr (sky0, wx0: Sekunden in Tag und Wetterfolge beim Schritt 0). So sehen
## alle dasselbe und die leichten Wirkungen (Nacht, Regen, Nebel) sind für alle gleich.
var sky0 := 0.0
var wx0 := 0.0
## Wetter je Partie (Mattis 26.12.2026: „das Wetter ist jedes Mal gleich“): Die Folge aus dorf.json (sky.weather) wird
## aus dem Seed der Partie gemischt, ihre Längen und Stärken leicht verändert. Alle Rechner leiten dieselbe Folge ab
## (nur aus dem Seed, ohne eigenen Zufall). Ältere Stände ohne „wxs“ behalten die feste Folge.
var wx_seeded := true
## Spielraum der Änderung je Abschnitt (Richtwerte): Länge ×(1 ± WX_LEN_JITTER), Stärke ± WX_STRENGTH_JITTER.
const WX_LEN_JITTER := 0.3
const WX_STRENGTH_JITTER := 0.15
var _wx_plan: Array = []
## Wofür _wx_plan gilt: [seed_value, wx_seeded, Zahl der Einträge in cfg.sky.weather].
var _wx_seed := 0
var _wx_mix := false
var _wx_n := -1
## Die Wetterart gilt einen ganzen Schritt lang; jede Figur fragt sie (weather_art).
var _wx_art := ""
var _wx_art_tick := -1
var _wx_art_wx0 := 0.0
var goal_n := 0
var winner := -1
## Nebel: je Spieler ein Raster (FOG_CELL Meter) mit 1 = erkundet. Was einmal gesehen ist, bleibt offen.
## Folgt nur aus dem Stand (Bewohner, Gebäude), Host und Gäste rechnen gleich. Computer sehen alles.
const FOG_CELL := 4.0
const FOG_EVERY := 10
## Wie oft (Takte) nachgesehen wird, ob eine leere Quelle nachwächst.
const REGROW_EVERY := 50
var fog_n := 0
var seen: Array = []
## Zählt hoch, sobald sich der Nebel eines Spielers lichtet (die Ansicht malt dann neu).
var seen_rev: Array = []
## Vom Spieler gesetzter Schmuck: Zäune, Mauern, Tore (Abschnitte entlang ihrer Richtung) und Einzelteile.
## {"id", "type", "p", "x", "z", "rot"}; rot in Achtelschritten. Ohne Baustelle, ohne Arbeit: steht sofort.
var decor: Array = []
## Geräumtes Beiwerk der Landschaft (Bank, Laubhaufen, Findling …; die Welt streut es aus dem Startwert): je Stelle
## [x, z] auf zwei Stellen gerundet. Die Welt blendet Beiwerk an diesen Stellen aus (Auswahl-System, Kern 6).
var cleared: Array = []
const CLEARED_MAX := 4096
const CLEARED_NEAR := 0.5
## Gelegte Wege: Zelle (Vector2i, Raster PATH_CELL) -> {"art", "p"}. Auf Wegen läuft es sich schneller.
var paths := {}
## Zählt jede Änderung an Schmuck und Wegen (die Ansicht baut dann neu; steht nicht im Stand).
var decor_rev := 0
var _next_b := 0
var _next_i := 0
var _next_d := 0

# Gelände: Höhen an den Gitterpunkten, n × n, Mitte der Welt im Ursprung.
var grid_n := 0
var cell := 1.5
var half := 0.0
var play_r := 48.0
var _h := PackedFloat32Array()
## Höchster Punkt des Geländes (height() liegt nie darüber): Sehstrahlen überspringen alles oberhalb.
var height_top := INF


## Alle Karten: {"reihe": [Namen in Menü-Reihenfolge], "karten": {Name: {name, info, map}}}. Fehlt die Datei, gibt es
## nur die Lichtung.
static func maps() -> Dictionary:
	if _maps.is_empty():
		var doc = null
		if FileAccess.file_exists(MAPS_PATH):
			doc = JSON.parse_string(FileAccess.get_file_as_string(MAPS_PATH))
		if not (doc is Dictionary) or not (doc.get("karten") is Dictionary) or not (doc.karten as Dictionary).has(MAP_DEFAULT):
			doc = {"reihe": [MAP_DEFAULT], "karten": {MAP_DEFAULT: {"name": "Lichtung", "map": {}}}}
		var order: Array = []
		for k in doc.get("reihe", []):
			if (doc.karten as Dictionary).has(str(k)) and not order.has(str(k)):
				order.append(str(k))
		if not order.has(MAP_DEFAULT):
			order.push_front(MAP_DEFAULT)
		_maps = {"reihe": order, "karten": doc.karten}
	return _maps


## Küste aus der Karte (nach cfg und Startwert).
func _set_coast() -> void:
	play_r = float(cfg.map.size) * 0.5
	_coast = clampf(float(cfg.map.get("coast", 0.0)), 0.0, 1.0) * play_r
	_set_board()


func _set_board() -> void:
	_hexes = []
	_hex_at = {}
	var b = cfg.map.get("board", null)
	_hex_r = float(b.get("hex", 0.0)) if b is Dictionary else 0.0
	if _hex_r <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 53 + 11
	var cells: Array = []
	for r in range(-2, 3):
		for q in range(maxi(-2, -r - 2), mini(2, -r + 2) + 1):
			_hex_at[Vector2i(q, r)] = cells.size()
			cells.append(Vector2i(q, r))
	# Gemischt wie im Brettspiel, aber fair: Jede Startecke hat in den Waben ringsum (bis zwei Waben weit) Fels, Lehm,
	# Korn und Heide. Sonst neu mischen (fest aus dem Startwert).
	var starts: Array = hex_starts(_board_n) if _board_n > 1 else []
	var kinds: Array = HEX_KINDS.duplicate()
	var best: Array = []
	var best_miss := 1e18
	for attempt in 4000:
		for i in range(kinds.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = kinds[i]
			kinds[i] = kinds[j]
			kinds[j] = t
		var miss := _board_miss(cells, kinds, starts)
		if miss < best_miss:
			best_miss = miss
			best = kinds.duplicate()
		if miss <= 0.0:
			break
	kinds = best
	var k := 0
	for c in cells:
		var kind := "wiese"
		if c != Vector2i.ZERO:
			kind = str(kinds[k])
			k += 1
		_hexes.append({"q": c.x, "r": c.y, "c": hex_center(c.x, c.y), "kind": kind})
	# Das Brett ist die Küste: _coast > 0 schaltet Meer, Strand und Ufergleiten ein (Abstand zum Ufer aus shore()).
	_coast = play_r


## Wie unfair eine Mischung ist: je Startecke und Rohstoff-Landschaft, wie weit die nächste solche Wabe über zwei
## Wabenbreiten hinaus liegt (m; 0 = fair).
func _board_miss(cells: Array, kinds: Array, starts: Array) -> float:
	var miss := 0.0
	for st in starts:
		var near := {}
		var k := 0
		for c in cells:
			if c == Vector2i.ZERO:
				continue
			var d := hex_center(c.x, c.y).distance_to(st)
			var kind := str(kinds[k])
			near[kind] = minf(float(near.get(kind, 1e9)), d)
			k += 1
		for need in ["fels", "lehm", "korn", "heide"]:
			miss += maxf(0.0, float(near.get(need, 1e9)) - _hex_r * 2.05)
	return miss


func hex_center(q: int, r: int) -> Vector2:
	return Vector2(_hex_r * sqrt(3.0) * (q + r * 0.5), _hex_r * 1.5 * r)


## Wabe unter einer Stelle (Index in _hexes) oder -1 außerhalb des Bretts.
func hex_of(x: float, z: float) -> int:
	if _hex_r <= 0.0:
		return -1
	var fq := (sqrt(3.0) / 3.0 * x - z / 3.0) / _hex_r
	var fr := (2.0 / 3.0 * z) / _hex_r
	var fs := -fq - fr
	var rq := roundi(fq)
	var rr := roundi(fr)
	var rs := roundi(fs)
	var dq := absf(rq - fq)
	var dr := absf(rr - fr)
	var ds := absf(rs - fs)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return int(_hex_at.get(Vector2i(rq, rr), -1))


## Abstand einer Stelle zum Rand der Wabe (q, r) (positiv innen, m; außen etwa der Abstand).
func _hex_inside(q: int, r: int, x: float, z: float) -> float:
	var o: Vector2 = (Vector2(x, z) - hex_center(q, r)).abs()
	return _hex_r * sqrt(3.0) * 0.5 - maxf(o.x, o.x * 0.5 + o.y * sqrt(3.0) * 0.5)


## Abstand zum Ufer (m): positiv im Land, negativ im Meer; ohne Küste sehr groß.
func shore(x: float, z: float) -> float:
	if _coast <= 0.0:
		return 1e9
	if _hex_r <= 0.0:
		return coast_at(x, z) - Vector2(x, z).length()
	# Brett: im Land der Abstand zur nächsten Meereswabe, im Meer der zur nächsten Landwabe; leicht ausgefranst.
	var fq := (sqrt(3.0) / 3.0 * x - z / 3.0) / _hex_r
	var fr := (2.0 / 3.0 * z) / _hex_r
	var fs := -fq - fr
	var rq := roundi(fq)
	var rr := roundi(fr)
	var rs := roundi(fs)
	if absf(rq - fq) > absf(rr - fr) and absf(rq - fq) > absf(rs - fs):
		rq = -rr - rs
	elif absf(rr - fr) > absf(rs - fs):
		rr = -rq - rs
	var home := Vector2i(rq, rr)
	var land := _hex_at.has(home)
	var best := 1e9 if land else -1e9
	# Nur die Nachbarwaben: Weiter als eine Wabe vom Ufer zählt nur „weit“ (Höhe und Abstände brauchen höchstens 10 m).
	for d in [Vector2i.ZERO] + HEX_DIRS:
		var h: Vector2i = home + d
		if _hex_at.has(h) == land:
			continue
		var v := _hex_inside(h.x, h.y, x, z)
		if land:
			best = minf(best, -v)
		else:
			best = maxf(best, v)
	if land and best > 1e8:
		best = _hex_r * sqrt(3.0) * 0.5
	elif not land and best < -1e8:
		best = -(Vector2(x, z).length() - _hex_r * 4.4)
	return best + (_noise(x * 0.09 + 13.0, z * 0.09 + 29.0) - 0.5) * 2.4


## Halbmesser des Lands in Richtung der Stelle: weich ein- und ausgebuchtet (Buchten, Landzungen), aus dem Startwert.
func coast_at(x: float, z: float) -> float:
	if _coast <= 0.0:
		return 1e9
	var a := atan2(z, x)
	var w := (_noise(cos(a) * 2.2 + 61.0, sin(a) * 2.2 + 23.0) - 0.5) * 1.4 + (_noise(cos(a) * 5.5 + 7.0, sin(a) * 5.5 + 91.0) - 0.5) * 0.6
	return _coast * (1.0 + COAST_WOBBLE * w)


## Liegt die Stelle im Meer (mit Abstand pad zum Strand)?
func at_sea(x: float, z: float, pad := 0.0) -> bool:
	return _coast > 0.0 and shore(x, z) < pad


## Startplätze auf dem Brett: Ecken, an denen drei Waben zusammenstoßen (wie Siedlungen), so weit außen wie möglich,
## gleichmäßig verteilt.
func hex_starts(n: int) -> Array:
	var count := {}
	for cell in _hex_at:
		for k in 6:
			var v: Vector2 = hex_center(cell.x, cell.y) + Vector2.from_angle(deg_to_rad(30.0 + 60.0 * k)) * _hex_r
			var key := Vector2i(roundi(v.x * 10.0), roundi(v.y * 10.0))
			count[key] = int(count.get(key, 0)) + 1
	var far := 0.0
	for key in count:
		if int(count[key]) == 3:
			far = maxf(far, (Vector2(key) / 10.0).length())
	var ring: Array = []
	for key in count:
		if int(count[key]) == 3 and (Vector2(key) / 10.0).length() > far - 0.5:
			ring.append(Vector2(key) / 10.0)
	ring.sort_custom(func(a, b): return a.angle() < b.angle())
	var out: Array = []
	for i in n:
		out.append(ring[int(floor(float(i) * ring.size() / n)) % ring.size()])
	return out


## Gibt es diese Karte?
static func has_map(name: String) -> bool:
	return (maps().karten as Dictionary).has(name)


## Regeln für eine Karte: dorf.json, darin unter map ersetzt, was die Karte anders macht. Die Lichtung (und jede
## unbekannte Karte) gibt die Regeln unverändert zurück – Bit für Bit dieselbe Welt wie vor den Karten.
static func with_map(config: Dictionary, name: String) -> Dictionary:
	if name == MAP_DEFAULT or not has_map(name) or not (config.get("map") is Dictionary):
		return config
	var over = (maps().karten[name] as Dictionary).get("map", {})
	if not (over is Dictionary) or (over as Dictionary).is_empty():
		return config
	var out := config.duplicate()
	var m: Dictionary = (config.map as Dictionary).duplicate(true)
	for k in over:
		m[k] = over[k]
	out["map"] = m
	return out


static func load_config() -> Dictionary:
	var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		push_error("dorf.json fehlt")
		return {}
	var doc = JSON.parse_string(f.get_as_text())
	if not doc is Dictionary:
		return {}
	# Bauzeit: „build_time“ dehnt die Arbeit (Takte je Erbauer) aller Gebäude gleichmäßig (Mattis 25.12.2026: „Die
	# Baugeschwindigkeit ist zu hoch“). Die Werte je Gebäude bleiben das Verhältnis untereinander.
	var slow := float(doc.get("build_time", 1.0))
	if slow != 1.0 and doc.get("buildings") is Dictionary:
		for type in doc.buildings:
			var spec: Dictionary = doc.buildings[type]
			if int(spec.get("work", 0)) > 0:
				spec.work = maxi(1, roundi(float(spec.work) * slow))
	# Wirtschaft (Mattis 25.12.2026: teurer bauen, knappere Rohstoffe): „cost_scale“ hebt alle Baukosten (aufgerundet),
	# „node_scale“ kürzt je Quellenart, was eine Quelle hergibt. Die Werte je Gebäude/Quelle bleiben das Verhältnis.
	var dear := float(doc.get("cost_scale", 1.0))
	if dear != 1.0 and doc.get("buildings") is Dictionary:
		for type in doc.buildings:
			var cost = (doc.buildings[type] as Dictionary).get("cost")
			if cost is Dictionary:
				for k in cost:
					cost[k] = ceili(float(cost[k]) * dear - 0.001)
		# Truppen (Bogen, Speer, Späher) kosten im selben Maß mehr.
		var units = doc.get("units", {})
		if units is Dictionary:
			for kind in units:
				var ucost = (units[kind] as Dictionary).get("cost")
				if ucost is Dictionary:
					for k in ucost:
						ucost[k] = ceili(float(ucost[k]) * dear - 0.001)
		# Der Computer spart entsprechend mehr an, bevor er den Überschuss verbaut.
		var bot = doc.get("bot", {})
		if bot is Dictionary and bot.get("stock_max") is Dictionary:
			for lv in bot.stock_max:
				bot.stock_max[lv] = ceili(float(bot.stock_max[lv]) * dear - 0.001)
	var lean = doc.get("node_scale", {})
	if lean is Dictionary and doc.get("nodes") is Dictionary:
		for kind in lean:
			if (doc.nodes as Dictionary).has(kind):
				doc.nodes[kind].amount = maxi(1, roundi(float(doc.nodes[kind].amount) * float(lean[kind])))
	return doc


# --- Aufbau der Welt --------------------------------------------------------------

func setup(config: Dictionary, people_ids: Array, world_seed: int, wild_level := "aus", goal_name := "frei", goal_value := 0,
		fight_mode := "raeuber", with_heroes := false, map_name := MAP_DEFAULT) -> void:
	# Ohne Regeln (dorf.json nicht geladen) kein Spiel: lieber laut melden als an einem fehlenden Schlüssel abstürzen.
	if config.is_empty() or not (config.get("map") is Dictionary):
		push_error("DGame.setup: keine Regeln (data/dorf.json)")
		return
	karte = map_name if has_map(map_name) else MAP_DEFAULT
	cfg = with_map(config, karte)
	seed_value = world_seed
	_board_n = people_ids.size()
	_set_coast()
	fight = fight_mode if fight_mode in FIGHTS else "raeuber"
	wild = wild_level if not bandit_level(wild_level).is_empty() and fight != "friedlich" else "aus"
	var m: Dictionary = cfg.map
	play_r = float(m.size) * 0.5
	var n := people_ids.size()
	for i in n:
		var at := Vector2.ZERO
		if n > 1:
			at = Vector2.from_angle(TAU * i / n + 0.6) * float(m.start_ring)
			if _hex_r > 0.0:
				at = hex_starts(n)[i]
		players.append({"people": str(people_ids[i]), "res": Res.from_dict(cfg.start.res), "start": at,
			"arms": int(cfg.start.get("arms", 0)), "rally": false, "rx": 0.0, "rz": 0.0, "auto": false, "offer": [], "yb": 0, "yr": 0})
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	_place_patches(rng)
	_build_ground()
	_scatter(rng)
	# Gleich beim Anlegen, nicht erst mitten in der Partie (rund 10 ms).
	_node_sync()
	_place_camps()
	_set_goal(goal_name, goal_value)
	sky0 = _sky_seconds_of(float(cfg.get("sky", {}).get("start_hour", 9.0)))
	wx_seeded = true
	wx0 = _wx_start()
	_reset_fog()
	for p in n:
		var s: Vector2 = players[p].start
		var b := _add_building("dorfplatz", p, s.x, s.y, 0, true)
		for k in int(cfg.start.islanders):
			_add_islander(p, b)
		if with_heroes and fight != "friedlich":
			var hero := _add_islander(p, b)
			hero.hero = true
			hero.task = "guard"
		# Jedes Volk beginnt mit seinen eigenen Dingen vor dem Dorfplatz (nur Aussehen). Sie sind geschenkt ("gift"):
		# Abreißen geht, bringt aber nichts ein.
		for e in (cfg.get("start_decor", {}) as Dictionary).get(str(players[p].people), []):
			if decor_spec(str(e[0])).is_empty():
				continue
			decor.append({"id": _next_d, "type": str(e[0]), "p": p, "x": s.x + float(e[1]), "z": s.y + float(e[2]), "rot": posmod(int(e[3]), 8), "gift": true})
			_next_d += 1
		decor_rev += 1


func _build_ground() -> void:
	var m: Dictionary = cfg.map
	cell = float(m.cell)
	half = play_r + float(m.border)
	grid_n = int(round(half * 2.0 / cell)) + 1
	_h.resize(grid_n * grid_n)
	_lake_w = []
	for pt in patches:
		_lake_w.append(NAN)
	for k in patches.size():
		var pt: Dictionary = patches[k]
		if str(pt.kind) == "teich" and float(pt.r) >= LAKE_R:
			var w := 1e9
			for a in 20:
				var o := Vector2(pt.x, pt.z) + Vector2.from_angle(TAU * a / 20.0) * float(pt.r) * 1.05
				w = minf(w, _gen_height(o.x, o.y, false))
			_lake_w[k] = w - 0.2
	for j in grid_n:
		for i in grid_n:
			_h[j * grid_n + i] = _gen_height(-half + i * cell, -half + j * cell)
	height_top = -INF
	for v in _h:
		height_top = maxf(height_top, v)


func _hash(ix: int, iz: int) -> float:
	var v := (ix * 374761393 + iz * 668265263 + seed_value * 1442695041) & 0xFFFFFFFF
	v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
	v = v ^ (v >> 16)
	return float(v & 0xFFFF) / 65535.0


func _noise(x: float, z: float) -> float:
	var ix := int(floor(x))
	var iz := int(floor(z))
	var fx := x - ix
	var fz := z - iz
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	return lerpf(lerpf(_hash(ix, iz), _hash(ix + 1, iz), fx), lerpf(_hash(ix, iz + 1), _hash(ix + 1, iz + 1), fx), fz)


## Sanfte Wellen in der Lichtung, flach um jeden Dorfplatz, zum Rand hin bewaldete Höhen (dort endet die Welt).
func _gen_height(x: float, z: float, lakes := true) -> float:
	var h := _gen_land(x, z)
	if lakes:
		for k in _lake_w.size():
			if is_nan(float(_lake_w[k])):
				continue
			var pt: Dictionary = patches[k]
			var dl := Vector2(x, z).distance_to(Vector2(pt.x, pt.z))
			var r := float(pt.r)
			if dl < r * 1.05:
				h = lerpf(h, minf(h, float(_lake_w[k]) - 0.9), 1.0 - smoothstep(r * 0.62, r * 0.98, dl))
	return h


## Spiegel eines Sees (Landschaft aus patches) oder NAN (kein See, nur Teich).
func lake_level(pt: Dictionary) -> float:
	var k := patches.find(pt)
	return float(_lake_w[k]) if k >= 0 and k < _lake_w.size() else NAN


func _gen_land(x: float, z: float) -> float:
	var base := (_noise(x * 0.045, z * 0.045) - 0.5) * 3.0 + (_noise(x * 0.13 + 40.0, z * 0.13) - 0.5) * 0.8
	var flat := 1.0
	var clearing := float(cfg.map.clearing)
	for pl in players:
		flat = minf(flat, smoothstep(clearing * 0.45, clearing * 1.4, Vector2(x, z).distance_to(pl.start)))
	# Freie Wiesen im Land sind Bauland und ebenso flach.
	for pt in patches:
		if str(pt.kind) == "wiese":
			flat = minf(flat, smoothstep(float(pt.r) * 0.5, float(pt.r) * 1.3, Vector2(x, z).distance_to(Vector2(pt.x, pt.z))))
	# Felsland liegt höher und ist schroff, Lehmhügel wölben sich sanft.
	for pt in patches:
		var k := 1.0 - smoothstep(float(pt.r) * 0.55, float(pt.r) * 1.15, Vector2(x, z).distance_to(Vector2(pt.x, pt.z)))
		if k <= 0.0:
			continue
		if str(pt.kind) == "fels":
			base += k * (1.2 + _noise(x * 0.35 + 5.0, z * 0.35 + 8.0) * 2.4)
		elif str(pt.kind) == "lehm":
			base += k * (0.3 + _noise(x * 0.2 + 2.0, z * 0.2) * 0.9)
		elif str(pt.kind) == "huegel":
			# Runde Kuppe: zur Mitte hin sanft ansteigend, oben weit genug flach zum Bauen.
			var kk := 1.0 - smoothstep(0.0, float(pt.r) * 1.25, Vector2(x, z).distance_to(Vector2(pt.x, pt.z)))
			base += kk * kk * (3.0 - 2.0 * kk) * (3.2 + _noise(x * 0.08 + 7.0, z * 0.08 + 1.0) * 1.6)
		elif str(pt.kind) == "teich" and float(pt.r) < LAKE_R:
			var kw := 1.0 - smoothstep(float(pt.r) * 0.3, float(pt.r) * 1.0, Vector2(x, z).distance_to(Vector2(pt.x, pt.z)))
			base -= kw * 1.2
	var d := sqrt(x * x + z * z)
	if _coast > 0.0:
		# Küste: Das Land fällt am Strand sanft unter den Meeresspiegel, statt zum Wald hin anzusteigen.
		var land := 2.0 + base * (0.25 + 0.75 * flat)
		# Genau auf der Küstenlinie erreicht der Boden den Meeresspiegel: Die sichtbare Wasserlinie ist die Grenze,
		# an der Bauen, Quellen und Laufen enden.
		var sh := shore(x, z)
		if sh > 0.0:
			return lerpf(maxf(land, SEA_LEVEL + 0.35), SEA_LEVEL, 1.0 - smoothstep(0.0, 10.0, sh))
		return lerpf(SEA_LEVEL, 0.2, smoothstep(0.0, 6.0, -sh))
	var rise := smoothstep(play_r * 0.86, half, d)
	var ridge := (_noise(x * 0.07 + 9.0, z * 0.07 + 3.0) - 0.3) * 7.0
	# Nie unter null: Teiche sind Mulden im Land, kein Meer.
	return maxf(0.2, 2.0 + base * (0.25 + 0.75 * flat) + rise * rise * (15.0 + ridge) + rise * 2.0)


## Höhe des Bodens an einer Stelle (dieselben Dreiecke, die die Ansicht zeichnet).
func height(x: float, z: float) -> float:
	var gx := clampf((x + half) / cell, 0.0, grid_n - 1.001)
	var gz := clampf((z + half) / cell, 0.0, grid_n - 1.001)
	var i := int(gx)
	var j := int(gz)
	var fx := gx - i
	var fz := gz - j
	var h00 := _h[j * grid_n + i]
	var h10 := _h[j * grid_n + i + 1]
	var h01 := _h[(j + 1) * grid_n + i]
	var h11 := _h[(j + 1) * grid_n + i + 1]
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


func grid_height(i: int, j: int) -> float:
	return _h[j * grid_n + i]


func _near_start(at: Vector2) -> float:
	var d := 1e9
	for pl in players:
		d = minf(d, at.distance_to(pl.start))
	return d


func _free_spot(at: Vector2, keep: float) -> bool:
	for nd in nodes:
		if at.distance_to(Vector2(nd.x, nd.z)) < keep + float(cfg.nodes[nd.kind].radius):
			return false
	return true


func _add_node(kind: String, at: Vector2, rng: RandomNumberGenerator) -> void:
	# Auf 1 mm gerundet: so übersteht die Stelle den Spielstand (JSON) Ziffer für Ziffer.
	nodes.append({"id": nodes.size(), "kind": kind, "x": snappedf(at.x, 0.001), "z": snappedf(at.y, 0.001), "left": int(cfg.nodes[kind].amount),
		"var": rng.randi() % 1000, "dry": -1})


## Legt die Landschaften: Jeder Dorfplatz bekommt Felsland, Lehmhügel, Kornaue und Heide in Laufweite rings um
## seine Wiese, weitere liegen tiefer im Wald (wer dorthin will, baut ein Lager).
func _place_patches(rng: RandomNumberGenerator) -> void:
	if _hex_r > 0.0:
		# Brett: je Wabe eine Landschaft (Wald bleibt ohne, wie überall), so groß wie die Wabe.
		for h in _hexes:
			if str(h.kind) != "wald":
				patches.append({"kind": str(h.kind), "x": snappedf((h.c as Vector2).x, 0.001), "z": snappedf((h.c as Vector2).y, 0.001),
					"r": _hex_r * 0.86})
		_place_relief()
		return
	var m: Dictionary = cfg.map
	var clearing := float(m.clearing)
	var kinds: Array = (cfg.biomes as Dictionary).keys()
	for pl in players:
		var turn := rng.randf() * TAU
		var order := kinds.duplicate()
		for k in range(order.size() - 1, 0, -1):
			var j := rng.randi() % (k + 1)
			var tmp = order[k]
			order[k] = order[j]
			order[j] = tmp
		for k in order.size():
			var r := rng.randf_range(float(m.patch_r[0]), float(m.patch_r[1]))
			for attempt in 240:
				# Erst am eigenen Viertel, dann immer freier und etwas weiter weg, zuletzt kleiner.
				var loose := attempt / 240.0
				var a := turn + TAU * (k + rng.randf_range(-0.22, 0.22) * (1.0 + loose * 8.0)) / order.size()
				if attempt > 160:
					r = maxf(6.0, r * 0.99)
				var at: Vector2 = pl.start + Vector2.from_angle(a) * (clearing + r * rng.randf_range(0.85, 1.25 + loose * 1.2))
				if _patch_fits(at, r, pl.start):
					patches.append({"kind": str(order[k]), "x": at.x, "z": at.y, "r": r})
					break
	var extra := int(m.extra_patches)
	# Weitere Landschaften tiefer im Wald: reihum alle Arten, oder (Karte mit map.extra_kinds) nur die genannten – etwa
	# viel Kornaue und Heide im Kornland. Der Zufall läuft gleich: Karten ohne extra_kinds bleiben Bit für Bit dieselben.
	var extra_kinds: Array = m.get("extra_kinds", kinds)
	if extra_kinds.is_empty():
		extra_kinds = kinds
	var guard := 0
	while extra > 0 and guard < 600:
		guard += 1
		var r2 := rng.randf_range(float(m.patch_r[0]), float(m.patch_r[1])) * 1.15
		var at2 := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (play_r - r2 - 3.0)
		if _near_start(at2) > clearing + r2 + 6.0 and _patch_fits(at2, r2, Vector2(1e6, 1e6)):
			patches.append({"kind": str(extra_kinds[extra % extra_kinds.size()]), "x": at2.x, "z": at2.y, "r": r2})
			extra -= 1
	# Weites Land: freie Wiesen als Bauplatz für ein großes Dorf, verstreut zwischen Wald und Rohstoffen.
	var meadows := int(m.get("meadows", 0))
	guard = 0
	while meadows > 0 and guard < 1500:
		guard += 1
		var mr: Array = m.get("meadow_r", [14.0, 20.0])
		# Wird es eng (mehrere Dörfer), dürfen die Wiesen kleiner ausfallen.
		var r3 := maxf(7.0, rng.randf_range(float(mr[0]), float(mr[1])) * (1.0 - guard / 2200.0))
		var at3 := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (play_r - r3 - 3.0)
		if _near_start(at3) > clearing + r3 and _patch_fits(at3, r3, Vector2(1e6, 1e6)):
			patches.append({"kind": "wiese", "x": at3.x, "z": at3.y, "r": r3})
			meadows -= 1
	_place_relief()


## Abwechslung im Gelände: Hügel (höher, sanft) und kleine Teiche (nicht bebaubar, man läuft drumherum), weit weg
## von den Dorfplätzen. Eigener Zufall aus dem Startwert: Die übrige Welt bleibt dieselbe.
func _place_relief() -> void:
	var m: Dictionary = cfg.map
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + 977
	var clearing := float(m.clearing)
	# Seen (Karte mit map.lakes) sind große Teiche: zuletzt gelegt, damit Karten ohne Seen dieselbe Welt behalten.
	for spec in [["huegel", int(m.get("hills", 0)), m.get("hill_r", [12.0, 18.0])], ["teich", int(m.get("ponds", 0)), m.get("pond_r", [4.0, 6.5])],
			["teich", int(m.get("lakes", 0)), m.get("lake_r", [10.0, 16.0])]]:
		var left: int = spec[1]
		var guard := 0
		while left > 0 and guard < 800:
			guard += 1
			var r := rng.randf_range(float(spec[2][0]), float(spec[2][1]))
			var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (play_r - r - 4.0)
			if _near_start(at) > clearing + r + 8.0 and _relief_fits(at, r):
				patches.append({"kind": spec[0], "x": at.x, "z": at.y, "r": r})
				left -= 1


## Hügel und Teiche dürfen in Wald und an den Rand anderer Landschaften reichen, nur nicht ineinander.
func _relief_fits(at: Vector2, r: float) -> bool:
	if at.length() > play_r - r - 4.0:
		return false
	if _coast > 0.0 and at.length() > _coast * (1.0 - COAST_WOBBLE) - r - 8.0:
		return false
	for pt in patches:
		var gap := r + float(pt.r) + 2.0 if str(pt.kind) in RELIEF or str(pt.kind) == "wiese" else r * 0.6 + float(pt.r) * 0.6
		if at.distance_to(Vector2(pt.x, pt.z)) < gap:
			return false
	return true


## Liegt die Stelle im Wasser eines Teichs (mit Abstand pad)?
func in_pond(x: float, z: float, pad := 0.0) -> bool:
	if _coast > 0.0 and at_sea(x, z, pad):
		return true
	for pt in patches:
		if str(pt.kind) == "teich" and Vector2(x, z).distance_to(Vector2(pt.x, pt.z)) < float(pt.r) * POND_WATER + pad:
			return true
	return false


func _patch_fits(at: Vector2, r: float, own: Vector2) -> bool:
	if at.length() > play_r - r - 2.0:
		return false
	if _coast > 0.0 and at.length() > _coast * (1.0 - COAST_WOBBLE) - r * 0.7 - 4.0:
		return false
	for pl in players:
		if pl.start != own and at.distance_to(pl.start) < float(cfg.map.clearing) + r:
			return false
	for pt in patches:
		if at.distance_to(Vector2(pt.x, pt.z)) < r + float(pt.r) + 2.0:
			return false
	return true


## Raster der Landschaftsflecken für biome_at: je Zelle (m) die Flecken, die sie erreichen können, in der Reihenfolge
## von patches (der erste gewinnt). Entsteht neu, sobald patches eine andere Liste ist oder wächst.
const BIOME_CELL := 8.0
## So weit reicht ein Fleck höchstens über seinen Halbmesser hinaus (größtes Ausfransen in biome_at: 0,82 + 0,36).
const BIOME_REACH := 1.18
var _biome_grid := {}
var _biome_of: Array = []
var _biome_n := -1


func _biome_index() -> void:
	_biome_grid = {}
	_biome_of = patches
	_biome_n = patches.size()
	for pt in patches:
		if str(pt.kind) in RELIEF:
			continue
		var at := Vector2(pt.x, pt.z)
		var weit := float(pt.r) * BIOME_REACH + 0.1
		for j in range(floori((at.y - weit) / BIOME_CELL), floori((at.y + weit) / BIOME_CELL) + 1):
			for i in range(floori((at.x - weit) / BIOME_CELL), floori((at.x + weit) / BIOME_CELL) + 1):
				var c := Vector2i(i, j)
				if not _biome_grid.has(c):
					_biome_grid[c] = []
				(_biome_grid[c] as Array).append([at, float(pt.r), str(pt.kind)])


## Landschaft an einer Stelle: "wiese" (um die Dorfplätze), "fels", "lehm", "korn", "heide", sonst "wald".
## Die Ränder sind unregelmäßig (Rauschen), nicht kreisrund.
func biome_at(x: float, z: float) -> String:
	var at := Vector2(x, z)
	var wobble := 0.82 + 0.36 * _noise(x * 0.11 + 31.0, z * 0.11 + 17.0)
	if _hex_r > 0.0:
		# Brett: Die Landschaft ist die der Wabe (Kanten nur leicht ausgefranst), um die Dörfer Wiese.
		if _near_start(at) < float(cfg.map.clearing) * wobble:
			return "wiese"
		var h := hex_of(x + (_noise(x * 0.3 + 3.0, z * 0.3) - 0.5) * 1.6, z + (_noise(x * 0.3, z * 0.3 + 5.0) - 0.5) * 1.6)
		return str(_hexes[h].kind) if h >= 0 else "wald"
	if _biome_n != patches.size() or not is_same(_biome_of, patches):
		_biome_index()
	for pt in _biome_grid.get(Vector2i(floori(x / BIOME_CELL), floori(z / BIOME_CELL)), []):
		if at.distance_to(pt[0]) < float(pt[1]) * wobble:
			return pt[2]
	if _near_start(at) < float(cfg.map.clearing) * wobble:
		return "wiese"
	return "wald"


## Verteilt die Quellen nach Landschaft: Fels im Felsland, Gruben im Lehmhügel, Wildkorn in der Kornaue, Schafe auf
## der Heide, Bäume im Wald (dicht) und vereinzelt am Rand der anderen Landschaften.
func _scatter(rng: RandomNumberGenerator) -> void:
	for pt in patches:
		if str(pt.kind) == "wiese" or str(pt.kind) in RELIEF:
			continue
		var spec: Dictionary = cfg.biomes[pt.kind]
		var kind := str(spec.node)
		var made := 0
		var tries := 0
		# Große Landschaften (Waben des Bretts) tragen mehr Quellen: map.patch_nodes (Standard 1).
		var want_n := int(round(float(spec.count) * float(cfg.map.get("patch_nodes", 1.0))))
		while made < want_n and tries < 300 * maxi(1, want_n / maxi(1, int(spec.count))):
			tries += 1
			var at := Vector2(pt.x, pt.z) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(pt.r) * 0.72
			if at.length() < play_r - 3.0 and _free_spot(at, float(spec.get("keep", 2.0))) and not in_pond(at.x, at.y, 1.5):
				_add_node(kind, at, rng)
				made += 1
	var want := int(cfg.map.trees)
	var tries2 := 0
	var trees: Array = []
	var cells := {}
	while trees.size() < want and tries2 < want * 40:
		tries2 += 1
		var at3 := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (play_r + 2.0)
		var chance := 0.0
		match biome_at(at3.x, at3.y):
			"wald":
				# Am Rand der Wiese licht, dahinter dicht.
				chance = 0.35 + 0.6 * smoothstep(float(cfg.map.clearing), float(cfg.map.clearing) * 1.8, _near_start(at3))
			"fels", "heide":
				chance = 0.05
			"lehm":
				chance = 0.03
		# Wasser und Strand (keine Bäume) vor dem teuren Abstand zu allen Quellen; der Zufall läuft gleich.
		if rng.randf() > chance or in_pond(at3.x, at3.y, 1.2) or (_coast > 0.0 and at_sea(at3.x, at3.y, 6.0)) or not _free_spot(at3, 1.6):
			continue
		# Mindestabstand über ein grobes Raster (schnell auch bei vielen Bäumen).
		var cx := int(floor(at3.x / 2.0))
		var cz := int(floor(at3.y / 2.0))
		var ok := true
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for t in cells.get(Vector2i(cx + dx, cz + dz), []):
					if at3.distance_to(t) < 1.9:
						ok = false
		if ok:
			trees.append(at3)
			if not cells.has(Vector2i(cx, cz)):
				cells[Vector2i(cx, cz)] = []
			cells[Vector2i(cx, cz)].append(at3)
	for t in trees:
		_add_node("tree", t, rng)


# --- Abfragen ---------------------------------------------------------------------

func building(id: int) -> Dictionary:
	for b in buildings:
		if int(b.id) == id:
			return b
	return {}


## Hat der Spieler dieses einmalige Gebäude (Wahrzeichen) schon, fertig oder im Bau?
func has_unique(p: int, type: String) -> bool:
	if not bool((cfg.buildings.get(type, {}) as Dictionary).get("unique", false)):
		return false
	for b in buildings:
		if int(b.p) == p and str(b.type) == type:
			return true
	return false


func btype(b: Dictionary) -> Dictionary:
	return cfg.buildings[b.type]


## Form je Gebäudeart für die heißen Schleifen (Laufen, Ausweichen): [Halbmesser, Mauer?]. Aus cfg, das sich nach dem
## Laden nicht mehr ändert; eine neue cfg legt den Speicher neu an. Spart je Gebäude und Schritt mehrere Nachschläge.
var _shapes := {}
var _shapes_of: Dictionary = {}


func _shape(type: String) -> Array:
	if not is_same(_shapes_of, cfg.buildings):
		_shapes_of = cfg.buildings
		_shapes = {}
	var sh = _shapes.get(type)
	if sh == null:
		var bt: Dictionary = cfg.buildings.get(type, {})
		sh = [float(bt.get("radius", 0.0)), bool(bt.get("wall", false))]
		_shapes[type] = sh
	return sh


# --- Raster für die heißen Schleifen --------------------------------------------------
# Laufen und Wegsuche fragen je Figur und Takt, welche Gebäude an einem Punkt oder auf einer Strecke liegen. Statt jedes
# Mal alle durchzugehen, liegt je Rasterzelle eine Liste bereit. Das Raster wählt nur vor (mit Rand); entschieden wird
# weiter mit den genauen Maßen und in der Reihenfolge von buildings, das Ergebnis ist also bitgleich zur vollen Schleife.
# Ort, Art und Drehung eines Gebäudes ändern sich nach dem Setzen nie; „fertig“ wird immer frisch gelesen.
## Kantenlänge einer Zelle (m; nur Leistung, ändert kein Ergebnis).
const NEAR_CELL := 4.0
## Rand (m), um den Gebäude größer eingetragen werden als ihr Maß.
const NEAR_PAD := 0.1
const NEAR_NONE: PackedInt32Array = []
## Abstand der Hausform, den _outside hält (m).
const OUTSIDE_GAP := 0.25
var _near_grid := {}
var _wall_grid := {}
## Je Mauer: [Gebäude, Tor?, Ende, Ende, Ende − Ende, Kappe].
var _wall_list: Array = []
var _wall_last := -1
## Gebäude, die auf ihre Umgebung wirken (near: Brunnen, Heilerhaus …), in der Reihenfolge von buildings.
var _boost_list: Array = []
var _near_of: Array = []
var _near_cfg: Dictionary = {}
var _near_n := -1
var _near_next := -1
## Zählt jede Neuanlage des Rasters (Schlüssel für den Wegegraphen).
## Zählt weiter, wenn sich Mauern oder Tore ändern. Ein neues Haus lässt den Wegegraphen (_route_nodes) stehen.
var _wall_rev := 0
var _wall_sig: Array = []


## Raster neu anlegen, wenn Gebäude dazukamen oder wegfielen.
func _near_sync() -> void:
	if _near_n == buildings.size() and _near_next == _next_b and is_same(_near_of, buildings) and is_same(_near_cfg, cfg.buildings):
		return
	_near_n = buildings.size()
	_near_next = _next_b
	if not is_same(_near_of, buildings):
		_wall_sig = []  # Geladener Stand: Andere Mauern können fertig sein, der Graph entsteht neu.
	_near_of = buildings
	_near_cfg = cfg.buildings
	_near_grid = {}
	_wall_grid = {}
	_wall_list = []
	_wall_last = -1
	_boost_list = []
	var walls: Array = []
	for k in buildings.size():
		var b: Dictionary = buildings[k]
		if btype(b).has("near"):
			_boost_list.append(b)
		var at := Vector2(b.x, b.z)
		var sh := _shape(b.type)
		if sh[1]:
			var e := wall_ends(str(b.type), float(b.x), float(b.z), int(b.rot))
			var reach := _wall_reach(str(b.type))
			var box := Rect2(e[0], Vector2.ZERO).expand(e[1]).grow(reach + NEAR_PAD)
			_near_add(_near_grid, box, k)
			_near_add(_wall_grid, box, _wall_list.size())
			_wall_list.append([b, is_gate(b), e[0], e[1], (e[1] as Vector2) - (e[0] as Vector2), reach])
			walls.append([int(b.id), int(b.p), is_gate(b), e[0], e[1], int(b.rot), reach])
		else:
			_near_add(_near_grid, Rect2(at, Vector2.ZERO).grow(float(sh[0]) * 0.9 + OUTSIDE_GAP + NEAR_PAD), k)
	if walls != _wall_sig:
		_wall_sig = walls
		_wall_rev += 1


func _near_add(grid: Dictionary, box: Rect2, k: int) -> void:
	for cz in range(floori(box.position.y / NEAR_CELL), floori(box.end.y / NEAR_CELL) + 1):
		for cx in range(floori(box.position.x / NEAR_CELL), floori(box.end.x / NEAR_CELL) + 1):
			var c := Vector2i(cx, cz)
			if not grid.has(c):
				grid[c] = PackedInt32Array()
			grid[c].append(k)


## Nummern (in buildings, aufsteigend) der Gebäude, die eine Figur an diesem Punkt berühren könnte. Vorher _near_sync().
func _near(at: Vector2) -> PackedInt32Array:
	return _near_grid.get(Vector2i(floori(at.x / NEAR_CELL), floori(at.y / NEAR_CELL)), NEAR_NONE)


# --- Befestigung und Hilfsbauten -----------------------------------------------------
# Mauern und Tore (wall) sind Abschnitte: Sie sperren als Kapsel entlang ihrer Mittellinie. Tore (gate) lassen das
# eigene Volk durch, Fremde (Räuber, Wächter anderer Dörfer) nicht. Türme (joins) dürfen in Mauern stehen.

func is_wall(type: String) -> bool:
	return bool((cfg.buildings.get(type, {}) as Dictionary).get("wall", false))


## Turm, der auf dem Mauerabschnitt wall_id steht ({} = keiner; „on_wall“ am Turm, Kern 6).
func tower_on(wall_id: int) -> Dictionary:
	for b in buildings:
		if int(b.get("on_wall", -1)) == wall_id:
			return b
	return {}


func is_gate(b: Dictionary) -> bool:
	return bool(btype(b).get("gate", false))


func wall_thick(type: String) -> float:
	return float((cfg.buildings.get(type, {}) as Dictionary).get("thick", 0.8))


## Enden einer Mauer (Mittellinie), rot in Achtelschritten wie beim Bauen.
func wall_ends(type: String, x: float, z: float, rot: int) -> Array:
	var half := float((cfg.buildings.get(type, {}) as Dictionary).get("len", 4.0)) * 0.5
	var dir: Vector2 = DIRS[posmod(rot, 8)]
	return [Vector2(x, z) - dir * half, Vector2(x, z) + dir * half]


## Kern einer Mauer: ohne die Enden, damit Abschnitte bündig aneinanderstoßen und Ecken bilden dürfen.
func _wall_core(type: String, x: float, z: float, rot: int) -> Array:
	var e := wall_ends(type, x, z, rot)
	var dir: Vector2 = DIRS[posmod(rot, 8)]
	return [(e[0] as Vector2) + dir * 0.9, (e[1] as Vector2) - dir * 0.9]


static func _seg_point(a: Vector2, b: Vector2, q: Vector2) -> float:
	return q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b))


static func _seg_seg(a1: Vector2, a2: Vector2, b1: Vector2, b2: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a1, a2, b1, b2) != null:
		return 0.0
	return minf(minf(_seg_point(b1, b2, a1), _seg_point(b1, b2, a2)), minf(_seg_point(a1, a2, b1), _seg_point(a1, a2, b2)))


## Abstand eines Punkts zum Grundriss (Mauer: zur Mittellinie, sonst zur Mitte).
func _gap_to(type: String, x: float, z: float, rot: int, q: Vector2) -> float:
	if is_wall(type):
		var e := wall_ends(type, x, z, rot)
		return _seg_point(e[0], e[1], q)
	return q.distance_to(Vector2(x, z))


## Passt der neue Bau neben das stehende Gebäude b?
func _room_for(type: String, x: float, z: float, rot: int, b: Dictionary) -> bool:
	var wall := is_wall(type)
	var other := is_wall(str(b.type))
	var joins := bool((cfg.buildings.get(type, {}) as Dictionary).get("joins", false))
	if wall and other:
		var a := _wall_core(type, x, z, rot)
		var o := _wall_core(str(b.type), float(b.x), float(b.z), int(b.rot))
		return _seg_seg(a[0], a[1], o[0], o[1]) >= (wall_thick(type) + wall_thick(str(b.type))) * 0.5
	if (wall and bool(btype(b).get("joins", false))) or (other and joins):
		return true
	if wall:
		return _gap_to(type, x, z, rot, Vector2(b.x, b.z)) >= float(btype(b).radius) + wall_thick(type) * 0.5 + GAP
	if other:
		var e := wall_ends(str(b.type), float(b.x), float(b.z), int(b.rot))
		return _seg_point(e[0], e[1], Vector2(x, z)) >= float(cfg.buildings[type].radius) + wall_thick(str(b.type)) * 0.5 + GAP
	return Vector2(x, z).distance_to(Vector2(b.x, b.z)) >= float(cfg.buildings[type].radius) + float(btype(b).radius) + GAP


## Rastet eine Mauer an das Ende einer stehenden Mauer oder in die Mitte eines Turms ein; sonst an die Kante einer
## eigenen Bodenplatte von p (p < 0: keine); sonst bleibt die Stelle.
func snap_wall(type: String, x: float, z: float, rot: int, p := -1) -> Vector2:
	if not is_wall(type):
		return Vector2(x, z)
	var mine := wall_ends(type, x, z, rot)
	var best := Vector2.ZERO
	var best_d := 1.7
	for b in buildings:
		var spots: Array = []
		var reach := 1.7
		if is_wall(str(b.type)):
			spots = wall_ends(str(b.type), float(b.x), float(b.z), int(b.rot))
		elif bool(btype(b).get("joins", false)):
			spots = [Vector2(b.x, b.z)]
			reach = 2.4
		for e in spots:
			for m in mine:
				var dist := (m as Vector2).distance_to(e)
				if dist < minf(best_d, reach) or (dist < reach and best_d >= 1.7 and dist < best_d):
					best_d = dist
					best = (e as Vector2) - (m as Vector2)
	if best != Vector2.ZERO or p < 0:
		return Vector2(x, z) + best
	return _snap_plate(p, x, z, rot)


## Mauer an Bodenplatte (magnetisch, Mattis 26.12.2026): Steht die Mauer parallel zu einer Kante einer eigenen Platte
## und liegt ihre Mitte höchstens so weit (m) von der Kanten-Mitte, rastet sie mit der Mittellinie auf die Kante
## (Dekor.kanten). Platten liegen im Wege-Raster (PATH_CELL 4 = Dekor.RASTER), Mauern sind 4 lang: Eine gezogene
## Linie läuft danach Kante für Kante weiter.
const PLATE_SNAP := 1.6


func _snap_plate(p: int, x: float, z: float, rot: int) -> Vector2:
	var at := Vector2(x, z)
	var best := at
	var best_d := PLATE_SNAP
	if paths.is_empty():
		return best
	var c0 := path_cell(x, z)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var c := c0 + Vector2i(dx, dz)
			var w: Dictionary = paths.get(c, {})
			if w.is_empty() or int(w.p) != p or not bool(decor_spec(str(w.art)).get("plate", false)):
				continue
			for k in Dekor.kanten(str(w.art)):
				var edge_rot := posmod(roundi(float(k.dreh) / (PI * 0.25)), 8)
				if posmod(edge_rot - rot, 4) != 0:
					continue
				var mid: Vector2 = path_mid(c) + (k.mitte as Vector2)
				var d := mid.distance_to(at)
				if d < best_d:
					best_d = d
					best = mid
	return best


## Mauer ziehen (Mattis 25.12.2026): Höchstens so viele Abschnitte setzt ein Zug auf einmal.
const WALL_LINE_MAX := 16


## Eine Mauerlinie von a (Anfang) Richtung b: Abschnitte in der nächsten der acht Richtungen, bündig hintereinander;
## der erste rastet an stehende Mauern und Türme an. [{"x", "z", "rot"}, …], mindestens einer.
func wall_line(type: String, a: Vector2, b: Vector2, p := -1) -> Array:
	var span := float((cfg.buildings.get(type, {}) as Dictionary).get("len", 4.0))
	var d := b - a
	var rot := posmod(roundi(-atan2(d.y, d.x) / (PI * 0.25)), 8)
	var dir: Vector2 = DIRS[rot]
	var n := clampi(roundi(maxf(0.0, d.dot(dir)) / span), 1, WALL_LINE_MAX)
	var first := snap_wall(type, a.x + dir.x * span * 0.5, a.y + dir.y * span * 0.5, rot, p)
	var out: Array = []
	for k in n:
		var c := first + dir * span * k
		out.append({"x": c.x, "z": c.y, "rot": rot})
	return out


## Wie die Welt Mauern verbindet: An jeder Stelle, an der Mauerenden liegen, steht ein Pfeiler – außer, wo genau zwei
## Abschnitte gerade durchlaufen (Mitte einer Linie) oder ein Tor angrenzt (das bringt eigene Pfosten mit).
## [{"x", "z", "type", "n"}]; n = wie viele Enden dort zusammenkommen (1 Ende, 2 Ecke, 3 T, 4 Kreuz).
func wall_joints() -> Array:
	var spots := {}
	for b in buildings:
		if not is_wall(str(b.type)):
			continue
		var e := wall_ends(str(b.type), float(b.x), float(b.z), int(b.rot))
		var dir: Vector2 = DIRS[posmod(int(b.rot), 8)]
		for k in 2:
			var at: Vector2 = e[k]
			var key := Vector2i(roundi(at.x * 2.0), roundi(at.y * 2.0))
			if not spots.has(key):
				spots[key] = {"x": at.x, "z": at.y, "type": str(b.type), "dirs": [], "gate": false}
			(spots[key].dirs as Array).append(dir if k == 1 else -dir)
			if is_gate(b):
				spots[key].gate = true
	var out: Array = []
	for key in spots:
		var sp: Dictionary = spots[key]
		var dirs: Array = sp.dirs
		if bool(sp.gate):
			continue
		if dirs.size() == 2 and (dirs[0] as Vector2).dot(dirs[1]) < -0.99:
			continue
		out.append({"x": float(sp.x), "z": float(sp.z), "type": str(sp.type), "n": dirs.size()})
	out.sort_custom(func(p1, p2): return p1.x < p2.x or (p1.x == p2.x and p1.z < p2.z))
	return out


## Mauerecken von p (Mattis 26.12.2026: Die Ecke ist ein eigenes Teil und lässt sich gezielt zum Turm aufwerten): Stellen,
## an denen fertige eigene Abschnitte im Winkel zusammenlaufen und noch kein Turm steht. {"x", "z", "type", "rot"}.
func wall_corners(p: int) -> Array:
	var out: Array = []
	for j in wall_joints():
		if int(j.n) < 2:
			continue
		var at := Vector2(float(j.x), float(j.z))
		var spot := {"x": at.x, "z": at.y, "type": str(j.type), "rot": 0}
		var ok := true
		var first := true
		for b in buildings:
			var q := Vector2(float(b.x), float(b.z))
			if bool(btype(b).get("joins", false)):
				ok = ok and q.distance_to(at) > CORNER_REACH
			elif is_wall(str(b.type)) and q.distance_to(at) < 4.0:
				var e := wall_ends(str(b.type), q.x, q.y, int(b.rot))
				if minf((e[0] as Vector2).distance_to(at), (e[1] as Vector2).distance_to(at)) < CORNER_REACH:
					ok = ok and int(b.p) == p and bool(b.done)
					if first:
						spot.rot = int(b.rot)
						first = false
		if ok:
			out.append(spot)
	return out


## So nah (m) an der Ecke zählt eine Stelle als dieselbe.
const CORNER_REACH := 0.6


## Die eigene Mauerecke an dieser Stelle ({} = keine).
func wall_corner(p: int, x: float, z: float) -> Dictionary:
	for c in wall_corners(p):
		if Vector2(float(c.x), float(c.z)).distance_to(Vector2(x, z)) < CORNER_REACH:
			return c
	return {}


## Stärkste Beschleunigung einer Gebäudeart des Dorfs (fertig; mehrere zählen nicht doppelt): Faktor auf die Takte.
func speed_of(p: int, key: String) -> float:
	var f := 1.0
	for b in buildings:
		if int(b.p) == p and bool(b.done) and not btype(b).has("near"):
			f = minf(f, float((btype(b).get("boost", {}) as Dictionary).get(key, 1.0)))
	return f


## Größter Zuschlag einer Gebäudeart des Dorfs (Handel: Stück mehr, Moral: Anteil mehr Abwehr).
func bonus_of(p: int, key: String) -> float:
	var n := 0.0
	for b in buildings:
		if int(b.p) == p and bool(b.done):
			n = maxf(n, float((btype(b).get("boost", {}) as Dictionary).get(key, 0.0)))
	return n


## Abwehr eines Dorfs: die Wächter daheim (die Taverne hebt die Moral), dazu jeder fertige Turm.
func defense(p: int) -> int:
	var n := float(_power(_home_guards(p), "panzerung")) * (1.0 + bonus_of(p, "moral"))
	for b in buildings:
		if int(b.p) == p and bool(b.done):
			n += float(btype(b).get("defend", 0))
	return roundi(n)


## Wege um Mauern (Mattis 26.12.2026: Figuren blieben in Toren hängen). Liegt eine Mauer zwischen einer Figur und ihrem
## Ziel, plant sie über einen kleinen Graphen: Punkte vor und hinter jedem eigenen Tor und um die Ecken und Enden der
## Mauern; Kanten, wo keine sperrende Mauer (samt Kappe) dazwischen liegt; kürzester Weg (Dijkstra, ohne Zufall). Die
## nächste Zwischenstation steht in der Figur („via“, im Stand), neu geplant wird an der Station, beim neuen Ziel und alle
## ROUTE_REPLAN Takte. So pendelt niemand zwischen Tor und Ziel, und alle Rechner gehen denselben Weg.
const ROUTE_REPLAN := 20
## Abstand der Punkte vor und hinter dem Tor und um Mauerecken (Meter, über die Kappe hinaus; Richtwerte).
const GATE_APPROACH := 2.0
const ROUTE_CLEAR := 0.55
var _route_key := {}
var _route_graph := {}


## Kappe, mit der _move eine Mauer sperrt.
func _wall_reach(type: String) -> float:
	return wall_thick(type) * 0.5 + 0.35


## Sperrt eine Mauer die Strecke a → b für Spieler p? Nur wer von einer Seite ihrer Linie auf die andere will, nahe an
## Mauer oder Kappe vorbei (am Rand entlang gleitet _move ohnehin).
func _wall_between(p: int, a: Vector2, b: Vector2) -> bool:
	_near_sync()
	if _wall_list.is_empty():
		return false
	# Zuerst die Mauer, die zuletzt im Weg stand: Bei vielen Strecken nacheinander sperrt oft dieselbe.
	if _wall_last >= 0 and _wall_blocks(_wall_list[_wall_last], p, a, b):
		return true
	# Alle Rasterzellen unter der Strecke, Spalte für Spalte.
	var lo := a if a.x <= b.x else b
	var hi := b if a.x <= b.x else a
	var c0 := floori(lo.x / NEAR_CELL)
	var c1 := floori(hi.x / NEAR_CELL)
	var slope := (hi.y - lo.y) / (hi.x - lo.x) if c1 > c0 else 0.0
	for cx in range(c0, c1 + 1):
		var ya := lo.y if cx == c0 else lo.y + (cx * NEAR_CELL - lo.x) * slope
		var yb := hi.y if cx == c1 else lo.y + ((cx + 1) * NEAR_CELL - lo.x) * slope
		for cz in range(floori((minf(ya, yb) - NEAR_PAD * 0.5) / NEAR_CELL), floori((maxf(ya, yb) + NEAR_PAD * 0.5) / NEAR_CELL) + 1):
			for k in _wall_grid.get(Vector2i(cx, cz), NEAR_NONE):
				if _wall_blocks(_wall_list[k], p, a, b):
					_wall_last = k
					return true
	return false


## Sperrt die Mauer w (Eintrag aus _wall_list) die Strecke a–b für den Spieler p?
func _wall_blocks(w: Array, p: int, a: Vector2, b: Vector2) -> bool:
	var e0: Vector2 = w[2]
	var ab: Vector2 = w[4]
	if signf(ab.cross(a - e0)) == signf(ab.cross(b - e0)) or not bool(w[0].done) or (w[1] and int(w[0].p) == p):
		return false
	return _seg_seg(a, b, e0, w[3]) < float(w[5]) - 0.05


## Graph der Wegpunkte für Spieler p (zwischengespeichert, solange sich keine Mauer ändert). Welche Punkte einander
## sehen, prüft erst _route_open, wenn die Wegsuche danach fragt („see“: 0 = offen gelassen, 1 = frei, 2 = gesperrt).
## „shut“: Punktmengen, von denen aus nachweislich kein anderer Punkt erreichbar ist.
func _route_nodes(p: int) -> Dictionary:
	_near_sync()
	var ready := 0
	for w in _wall_list:
		if w[0].done:
			ready += 1
	var key := Vector2i(_wall_rev, ready)
	if _route_graph.has(p) and _route_key[p] == key:
		return _route_graph[p]
	var pts := PackedVector2Array()
	var taken := {}
	var add := func(q: Vector2) -> void:
		var c := Vector2i(floori(q.x), floori(q.y))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for o in taken.get(c + Vector2i(dx, dz), []):
					if (o as Vector2).distance_to(q) < 0.4:
						return
		# Der Rand des Rasters deckt die 0,1 m über der Kappe nicht sicher ab: Nachbarzellen über die vier Ecken mitnehmen.
		for off in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var at: Vector2 = q + off * NEAR_PAD
			for k in _wall_grid.get(Vector2i(floori(at.x / NEAR_CELL), floori(at.y / NEAR_CELL)), NEAR_NONE):
				var w: Array = _wall_list[k]
				if bool(w[0].done) and not (w[1] and int(w[0].p) == p) and _seg_point(w[2], w[3], q) < float(w[5]) + 0.1:
					return
		pts.append(q)
		if not taken.has(c):
			taken[c] = []
		taken[c].append(q)
	for wl in _wall_list:
		var w: Dictionary = wl[0]
		if not bool(w.done):
			continue
		var along: Vector2 = DIRS[posmod(int(w.rot), 8)]
		var n := Vector2(-along.y, along.x)
		var c := Vector2(float(w.x), float(w.z))
		if wl[1] and int(w.p) == p:
			add.call(c + n * GATE_APPROACH)
			add.call(c - n * GATE_APPROACH)
			continue
		var r := float(wl[5]) + ROUTE_CLEAR
		for j in 2:
			var out: Vector2 = -along if j == 0 else along
			add.call((wl[2 + j] as Vector2) + out * r + n * r)
			add.call((wl[2 + j] as Vector2) + out * r - n * r)
	var see := PackedByteArray()
	see.resize(pts.size() * pts.size())
	_route_key[p] = key
	_route_graph[p] = {"pts": pts, "see": see, "shut": []}
	return _route_graph[p]


## Sehen sich die Wegpunkte a und b im Graphen von Spieler p? (Einmal geprüft, dann gemerkt.)
func _route_open(gr: Dictionary, p: int, a: int, b: int) -> bool:
	var lo := mini(a, b)
	var hi := maxi(a, b)
	var k: int = lo * gr.pts.size() + hi
	if gr.see[k] == 0:
		gr.see[k] = 2 if _wall_between(p, gr.pts[lo], gr.pts[hi]) else 1
	return gr.see[k] == 1


## Sehen sich der Ort at und der Wegpunkt k? memo merkt sich die Antwort (0 offen, 1 ja, 2 nein) für eine Wegsuche.
## back prüft vom Punkt zum Ort: Die Richtung bleibt fest, damit die Rundung überall dieselbe ist.
func _route_sees(memo: PackedByteArray, p: int, at: Vector2, pts: PackedVector2Array, k: int, back := false) -> bool:
	if memo[k] == 0:
		memo[k] = 2 if (_wall_between(p, pts[k], at) if back else _wall_between(p, at, pts[k])) else 1
	return memo[k] == 1


## Erste Station auf dem kürzesten Weg von at nach to (to selbst, wenn kein Weg bekannt ist).
func _route_first(p: int, at: Vector2, to: Vector2) -> Vector2:
	return _route_plan(p, at, to)[0]


## Kürzester Weg um die Mauern: [erste Station, Länge]; ohne Weg [to, INF].
## Erst nennt _route_length die Länge, dann sucht Dijkstra die Station nur unter den Punkten, die auf einem so kurzen Weg
## liegen können (Rand ROUTE_SLACK); bei gleicher Strecke gilt der Punkt mit der kleineren Nummer.
const ROUTE_SLACK := 0.01


func _route_plan(p: int, at: Vector2, to: Vector2) -> Array:
	var gr := _route_nodes(p)
	var pts: PackedVector2Array = gr.pts
	# Sicht von at und von to auf jeden Punkt, einmal geprüft für beide Durchgänge (_route_sees).
	var from_at := PackedByteArray()
	from_at.resize(pts.size())
	var from_to := from_at.duplicate()
	var limit := _route_length(gr, p, at, to, from_at, from_to) + ROUTE_SLACK
	if limit == INF:
		return [to, INF]
	# Punkte im Rennen, aufsteigend nach Nummer; alle Listen darunter zählen nach dem Platz in open.
	var open := PackedInt32Array()
	var key: Array = []
	var spare := PackedFloat64Array()  # So lang darf der Weg bis zu diesem Punkt höchstens sein.
	for k in pts.size():
		var d := at.distance_to(pts[k])
		var rest := pts[k].distance_to(to)
		if d + rest <= limit:
			open.append(k)
			spare.append(limit - rest)
			key.append(d if _route_sees(from_at, p, at, pts, k) else INF)
	var n := open.size()
	var dist := key.duplicate()
	var first := open.duplicate()
	var best := INF
	var best_first := -1
	while true:
		var du: float = key.min()
		if du >= best:
			break
		var u := key.find(du)
		var q := pts[open[u]]
		key[u] = INF
		var total := du + q.distance_to(to)
		if total < best and _route_sees(from_to, p, to, pts, open[u], true):
			best = total
			best_first = first[u]
		for v in n:
			var nd := du + q.distance_to(pts[open[v]])
			# Über spare hinaus ist der Weg schon länger als der kürzeste: Er gewinnt nie, die Sicht muss niemand prüfen.
			if nd < float(dist[v]) - 0.0001 and nd <= spare[v] and _route_open(gr, p, open[u], open[v]):
				dist[v] = nd
				key[v] = nd
				first[v] = first[u]
	return [to, INF] if best_first < 0 else [pts[best_first], best]


## Nach so vielen Runden je Wegpunkt klärt _route_length zuerst, ob das Ziel überhaupt erreichbar ist.
const ROUTE_PATIENCE := 4


## Führt überhaupt ein Weg von at nach to? Breitet sich von at über freie Sicht von Punkt zu Punkt aus, bis ein Punkt
## to sieht. Bleibt der Bereich zu, merkt sich ihn der Graph (shut).
func _route_exists(gr: Dictionary, p: int, at: Vector2, to: Vector2, from_at: PackedByteArray, from_to: PackedByteArray) -> bool:
	var pts: PackedVector2Array = gr.pts
	var see: PackedByteArray = gr.see
	var n := pts.size()
	var area: Array = []
	var left := PackedInt32Array()
	for k in n:
		if _route_sees(from_at, p, at, pts, k):
			if _route_sees(from_to, p, to, pts, k, true):
				return true
			area.append(k)
		else:
			left.append(k)
	# Je Punkt die Mittellinie der Mauer, die ihn zuletzt verdeckt hat: Vom nächsten Punkt aus ist es meist dieselbe,
	# und schneidet die Strecke sie, ist sie gesperrt (_wall_blocks) – ein Aufruf statt der ganzen Prüfung.
	var wa := PackedVector2Array()
	wa.resize(n)
	wa.fill(Vector2.INF)
	var wb := wa.duplicate()
	var i := 0
	while i < area.size() and not left.is_empty():
		var u: int = area[i]
		var q := pts[u]
		i += 1
		var still := PackedInt32Array()
		for v in left:
			var k := u * n + v if u < v else v * n + u
			var s := see[k]
			if s == 0:
				if wa[v] != Vector2.INF and Geometry2D.segment_intersects_segment(q, pts[v], wa[v], wb[v]) != null:
					see[k] = 2
					s = 2
				elif _route_open(gr, p, u, v):
					s = 1
				else:
					s = 2
					wa[v] = _wall_list[_wall_last][2]
					wb[v] = _wall_list[_wall_last][3]
			if s == 2:
				still.append(v)
				continue
			if _route_sees(from_to, p, to, pts, v, true):
				return true
			area.append(v)
		left = still
	if not area.is_empty():
		gr.shut.append(area)
	return false


## Länge des kürzesten Wegs von at über Wegpunkte nach to (INF = keiner). A* mit der Luftlinie als Schätzung; ob eine
## Strecke frei ist, wird erst geprüft, wenn ihr Ende an der Reihe ist. Solange der gerade Weg von at zu einem Punkt nicht
## als gesperrt bekannt ist, kann kein Umweg ihn schlagen: Nur gesperrte Punkte (loose) brauchen einen Vorgänger.
func _route_length(gr: Dictionary, p: int, at: Vector2, to: Vector2, from_at: PackedByteArray, from_to: PackedByteArray) -> float:
	var pts: PackedVector2Array = gr.pts
	var n := pts.size()
	if n == 0:
		return INF
	var see: PackedByteArray = gr.see
	var key: Array = []
	key.resize(n)
	for k in n:
		key[k] = at.distance_to(pts[k]) + pts[k].distance_to(to)
	var from := PackedInt32Array()
	from.resize(n)
	from.fill(-1)
	# Bekannte abgeschlossene Bereiche (etwa alles außerhalb eines Rings ohne Tor): Sieht to keinen ihrer Punkte, führt
	# von dort auch kein Weg hin.
	for area in gr.shut:
		var seen := false
		for c in area:
			if _route_sees(from_to, p, to, pts, c, true):
				seen = true
				break
		if not seen:
			for c in area:
				key[c] = INF
	var loose := {}
	var done := {}
	var rounds := 0
	while true:
		rounds += 1
		if rounds == n * ROUTE_PATIENCE:
			# Das dauert: Gibt es überhaupt einen Weg? Ohne Weg probierte die Suche sonst jedes Punktepaar einzeln.
			if not _route_exists(gr, p, at, to, from_at, from_to):
				return INF
		var f: float = key.min()
		if f == INF:
			# Kein Weg: Alles, was von at aus erreichbar ist, wurde abgesucht und hängt mit nichts sonst zusammen.
			if not done.is_empty():
				gr.shut.append(done.keys())
			return INF
		var u := key.find(f)
		var q := pts[u]
		var rest := q.distance_to(to)
		if not _route_sees(from_at, p, at, pts, u) if from[u] < 0 else not _route_open(gr, p, from[u], u):
			# Gesperrt: der nächstbeste Vorgänger unter den fertigen Punkten.
			loose[u] = true
			key[u] = INF
			for c in done:
				var fc: float = done[c] + pts[c].distance_to(q) + rest
				if fc < key[u] and see[mini(c, u) * n + maxi(c, u)] != 2:
					key[u] = fc
					from[u] = c
			continue
		if _route_sees(from_to, p, to, pts, u, true):
			return f
		key[u] = INF
		loose.erase(u)
		done[u] = f - rest
		for v in loose:
			var fv: float = done[u] + q.distance_to(pts[v]) + pts[v].distance_to(to)
			if fv < key[v] and see[mini(u, v) * n + maxi(u, v)] != 2:
				key[v] = fv
				from[v] = u
	return INF


## Eigene Leute: Liegt eine Mauer zwischen ihnen und dem Ziel, gehen sie über die geplante Station (durchs Tor, um Ecken).
func _gate_via(p: int, at: Vector2, to: Vector2, isl: Dictionary = {}) -> Vector2:
	if not _wall_between(p, at, to):
		isl.erase("via")
		return to
	var via = isl.get("via", [])
	var goal := [snappedf(to.x, 0.01), snappedf(to.y, 0.01)]
	if via is Array and (via as Array).size() == 2 and isl.get("vg", []) == goal and tick < int(isl.get("vt", 0)):
		var v := Vector2(float(via[0]), float(via[1]))
		if at.distance_to(v) > 0.3 and not _wall_between(p, at, v):
			return v
	var wp := _route_first(p, at, to)
	if wp == to:
		isl.erase("via")
		return to
	# Auf Millimeter: so übersteht die Station den Stand (JSON) genau.
	wp = Vector2(snappedf(wp.x, 0.001), snappedf(wp.y, 0.001))
	isl["via"] = [snappedf(wp.x, 0.001), snappedf(wp.y, 0.001)]
	isl["vg"] = goal
	isl["vt"] = tick + ROUTE_REPLAN
	return wp


## Räuber und Mauern (Mattis 26.12.2026: Sie liefen stumpf dagegen und zitterten). Liegt eine Mauer im Weg, geht der Trupp
## um sie herum oder durch eine Lücke, wenn der Umweg klein ist. Sonst nimmt er sich einen Abschnitt vor („wl“ im Stand),
## stellt sich davor und schlägt zu, bis er fällt. Ohne Zufall, feste Reihenfolge: gleich auf allen Rechnern.
## Größter Umweg (m) auf dem Weg ins Dorf und mit Beute nach Hause (da nimmt er die Lücke, durch die er kam).
const RAID_DETOUR := 16.0
const RAID_DETOUR_HOME := 80.0
## Abstand zur Kappe der Mauer, aus dem der Trupp zuschlägt.
const RAID_STRIKE := 0.35
## So weit (m) um den Abschnitt im Weg sucht der Trupp einen besseren: ohne Turm darauf und ohne Türme an den Enden.
const RAID_PICK_R := 9.0


## Ein Schritt des Trupps auf to zu; Abstand zum Ziel, INF solange er einen Umweg geht oder eine Mauer einschlägt.
## detour < 0: Er schlägt keine Mauern ein (Streifzug, Flanke); ohne Weg gilt das Ziel als erreicht (0).
func _party_move(c: Dictionary, to: Vector2, skip: int, detour: float) -> float:
	var at := Vector2(float(c.px), float(c.pz))
	var aim := to
	var wall := {}
	var goal := [snappedf(to.x, 0.01), snappedf(to.y, 0.01)]
	if c.get("wg", goal) != goal:
		_party_forget(c)
	if c.has("wl"):
		wall = building(int(c.wl))
		if wall.is_empty():
			_party_forget(c)
	if wall.is_empty() and _wall_between(-1, at, to):
		c["wg"] = goal
		var via = c.get("via", [])
		var keep: bool = via is Array and (via as Array).size() == 2 and tick < int(c.get("vt", 0))
		if keep:
			aim = Vector2(float(via[0]), float(via[1]))
			keep = at.distance_to(aim) > 0.3 and not _wall_between(-1, at, aim)
		if not keep:
			var plan := _route_plan(-1, at, to)
			var longer := float(plan[1]) - at.distance_to(to)
			if detour < 0.0 and float(plan[1]) == INF:
				_party_forget(c)
				return 0.0
			if detour < 0.0 or longer <= detour:
				c["via"] = [snappedf((plan[0] as Vector2).x, 0.001), snappedf((plan[0] as Vector2).y, 0.001)]
				c["vt"] = tick + ROUTE_REPLAN
				aim = Vector2(float(c.via[0]), float(c.via[1]))
			else:
				wall = _wall_to_break(at, to)
				aim = to
				if not wall.is_empty():
					c["wl"] = int(wall.id)
	elif wall.is_empty() and c.has("wg"):
		_party_forget(c)
	if not wall.is_empty():
		var e := _wall_core(str(wall.type), float(wall.x), float(wall.z), int(wall.rot))
		aim = Geometry2D.get_closest_point_to_segment(at, e[0], e[1])
		var ends := wall_ends(str(wall.type), float(wall.x), float(wall.z), int(wall.rot))
		if _seg_point(ends[0], ends[1], at) <= _wall_reach(str(wall.type)) + RAID_STRIKE:
			if tick % int(_combat().get("strike_every", 50)) == 0:
				_hit_wall(int(wall.id), party_men(c) * int(cfg.bandits.get("wall_hit", 10)), int(c.id))
			return INF
	var mover := {"x": at.x, "z": at.y}
	var left := _move(mover, aim, skip if aim == to else -1)
	if mover.has("hit") and not wall.is_empty():
		# Ein anderer Abschnitt steht davor (Ecke): Er ist jetzt das Ziel.
		c["wl"] = int(mover.hit)
	c.px = mover.x
	c.pz = mover.z
	return left if aim == to else INF


func _party_forget(c: Dictionary) -> void:
	for key in ["wl", "wg", "via", "vt"]:
		c.erase(key)


## Abschnitt, den der Trupp einschlägt: der nächste zwischen ihm und dem Ziel; steht ein Turm darauf oder daneben, lieber
## einer in der Nähe, hinter dem wirklich eine Lücke entsteht. {} = keiner im Weg.
func _wall_to_break(at: Vector2, to: Vector2) -> Dictionary:
	var first := {}
	var first_d := INF
	for w in buildings:
		if bool(w.done) and is_wall(str(w.type)) and _wall_crosses(w, at, to):
			var e := wall_ends(str(w.type), float(w.x), float(w.z), int(w.rot))
			if _seg_seg(at, to, e[0], e[1]) < _wall_reach(str(w.type)) and _seg_point(e[0], e[1], at) < first_d:
				first = w
				first_d = _seg_point(e[0], e[1], at)
	if first.is_empty():
		return {}
	var best := first
	var best_s := INF
	for w in buildings:
		if not bool(w.done) or not is_wall(str(w.type)) or not _wall_crosses(w, at, to) \
				or Vector2(float(w.x), float(w.z)).distance_to(Vector2(float(first.x), float(first.z))) > RAID_PICK_R:
			continue
		var e := wall_ends(str(w.type), float(w.x), float(w.z), int(w.rot))
		var score := _seg_point(e[0], e[1], at)
		if not tower_on(int(w.id)).is_empty():
			score += 12.0
		for b in buildings:
			if bool(b.done) and bool(btype(b).get("joins", false)):
				for q in e:
					if (q as Vector2).distance_to(Vector2(float(b.x), float(b.z))) < 1.0:
						score += 4.0
		if score < best_s - 0.001:
			best_s = score
			best = w
	return best


## Liegen at und to auf verschiedenen Seiten der Mauerlinie?
func _wall_crosses(w: Dictionary, at: Vector2, to: Vector2) -> bool:
	var e := wall_ends(str(w.type), float(w.x), float(w.z), int(w.rot))
	var ab: Vector2 = (e[1] as Vector2) - (e[0] as Vector2)
	return signf(ab.cross(at - (e[0] as Vector2))) != signf(ab.cross(to - (e[0] as Vector2)))


## Räuber schlagen auf die Mauer ein, die sie aufhält; fällt sie, ist der Weg frei. camp: Lager des Trupps (Ansicht).
func _hit_wall(id: int, dmg: int, camp_id := -1) -> void:
	var b := building(id)
	if b.is_empty():
		return
	b.hp = int(b.get("hp", 0)) - dmg
	event.emit("wall_hit", {"b": id, "p": int(b.p), "n": dmg, "camp": camp_id})
	if int(b.hp) <= 0:
		buildings.erase(b)
		event.emit("wall_broken", {"b": id, "p": int(b.p), "type": str(b.type), "x": float(b.x), "z": float(b.z), "rot": int(b.rot)})


## Steinbau (mehr Lehm als Holz) nahe einer eigenen fertigen Ziegelei: geht schneller (Anteil der Bauzeit, 1 = normal).
func stone_boost(p: int, site: Dictionary) -> float:
	var c := cost_of(str(site.type))
	if int(c[Res.BRICK]) <= int(c[Res.WOOD]):
		return 1.0
	var f := 1.0
	for b in buildings:
		if int(b.p) == p and bool(b.done) and btype(b).has("near") and Vector2(b.x, b.z).distance_to(Vector2(site.x, site.z)) <= float(btype(b).near):
			f = minf(f, float((btype(b).get("boost", {}) as Dictionary).get("stone", 1.0)))
	return f


## Vorrat, den Räuber und Nachbarn nicht holen können (Kornspeicher: Getreide und Wolle).
func safe_res(p: int) -> Array:
	var out: Array = []
	for b in buildings:
		if int(b.p) == p and bool(b.done):
			for k in btype(b).get("safe", []):
				var r := Res.KEYS.find(str(k))
				if r >= 0 and not out.has(r):
					out.append(r)
	return out


## Größter Vorrat, den man stehlen kann (-1 = nichts).
func _loot_pick(p: int) -> int:
	var res: Array = players[p].res
	var safe := safe_res(p)
	var best := -1
	for r in Res.COUNT:
		if not safe.has(r) and (best < 0 or int(res[r]) > int(res[best])):
			best = r
	return best


func cost_of(type: String) -> Array:
	return Res.from_dict(cfg.buildings[type].get("cost", {}))


# --- Ausbau und Abriss ------------------------------------------------------------
# Gebäude mit „up“ in dorf.json lassen sich ausbauen (Stufe 2, 3 …): je Stufe mehr Schlafplätze bzw.
# Arbeitsplätze. Der Ausbau kostet den Baupreis mal upgrade.cost[Stufe - 1] (aufgerundet) und gilt sofort.
# Abreißen nimmt ein fertiges eigenes Gebäude weg (nie den Dorfplatz) und gibt raze_refund des Baupreises zurück.

func level(b: Dictionary) -> int:
	return maxi(1, int(b.get("lvl", 1)))


## Höchste Stufe dieser Art (1 = kein Ausbau). Mit „up“.„costs“ (feste Preise je Stufe, das Rathaus) so viele Stufen
## mehr, wie Preise dastehen.
func max_level(type: String) -> int:
	var up = (cfg.buildings.get(type, {}) as Dictionary).get("up")
	if not (up is Dictionary):
		return 1
	if (up as Dictionary).get("costs") is Array:
		return 1 + (up.costs as Array).size()
	return 1 + _up_factors(type).size()


# --- Rathaus-Stufen ---------------------------------------------------------------
# Der Dorfplatz ist das Rathaus: Er lässt sich bis Stufe MAX_HALL ausbauen (dorf.json dorfplatz.up: costs = Preis je
# Stufe, time = Bauzeit in Sekunden je Stufe, scale = Größe je Stufe in der Welt). Jede Gebäudeart trägt „stufe“ (fehlt:
# 1): Gebaut werden darf nur, was die eigene Rathaus-Stufe schon erreicht hat (why_not „stufe“).

const MAX_HALL := 5


## Rathaus-Stufe des Spielers (Stufe seines fertigen Dorfplatzes; ohne Dorfplatz 1).
func hall_level(p: int) -> int:
	for b in buildings:
		if int(b.p) == p and str(b.type) == "dorfplatz" and bool(b.done):
			return level(b)
	return 1


## Ab welcher Rathaus-Stufe eine Art gebaut werden darf (dorf.json „stufe“, 1 bis MAX_HALL).
func stage_of(type: String) -> int:
	return clampi(int((cfg.buildings.get(type, {}) as Dictionary).get("stufe", 1)), 1, MAX_HALL)


## Noch gesperrt für diesen Spieler?
func locked(p: int, type: String) -> bool:
	return stage_of(type) > hall_level(p)


## Läuft gerade ein Ausbau (mit Bauzeit)? Bis zu diesem Takt; 0 = nein.
func upgrading(b: Dictionary) -> int:
	return int(b.get("ut", 0))


## Bauzeit des nächsten Ausbaus in Takten (0 = sofort; dorf.json up.time je Stufe in Sekunden).
func upgrade_ticks(b: Dictionary) -> int:
	var times = (btype(b).get("up", {}) as Dictionary).get("time")
	var k := level(b) - 1
	if times is Array and k >= 0 and k < (times as Array).size():
		return maxi(0, int(float(times[k]) * TICKS_PER_SECOND))
	return 0


## Preisfaktoren der Ausbaustufen: je Art eigene („up“.„cost“, z. B. Türme teurer), sonst die allgemeinen.
func _up_factors(type: String) -> Array:
	var up = (cfg.buildings.get(type, {}) as Dictionary).get("up", {})
	if up is Dictionary and (up as Dictionary).get("cost") is Array:
		return up.cost
	return (cfg.get("upgrade", {}) as Dictionary).get("cost", []) as Array


## Preis des nächsten Ausbaus (leer, wenn keiner mehr geht).
func upgrade_cost(b: Dictionary) -> Array:
	var lv := level(b)
	if lv >= max_level(str(b.type)):
		return Res.empty()
	var costs = (btype(b).get("up", {}) as Dictionary).get("costs")
	if costs is Array and (costs[lv - 1] is Dictionary):
		return Res.from_dict(costs[lv - 1])
	var f := float(_up_factors(str(b.type))[lv - 1])
	var base := cost_of(str(b.type))
	var out := Res.empty()
	for r in Res.COUNT:
		out[r] = ceili(int(base[r]) * f)
	return out


## Was das Abreißen zurückgibt.
func raze_refund(b: Dictionary) -> Array:
	var f := float((cfg.get("upgrade", {}) as Dictionary).get("raze_refund", 0.5))
	var base := cost_of(str(b.type))
	var out := Res.empty()
	for r in Res.COUNT:
		out[r] = floori(int(base[r]) * f)
	return out


## Zusatz einer Stufe: Wert „key“ aus „up“ mal (Stufe - 1).
func level_bonus(b: Dictionary, key: String) -> int:
	return int((btype(b).get("up", {}) as Dictionary).get(key, 0)) * (level(b) - 1)


func islander_cost() -> Array:
	return Res.from_dict(cfg.islander.cost)


## Bewohner (der Anführer zählt nicht mit und braucht kein Bett).
func pop(p: int) -> int:
	var n := 0
	for isl in islanders:
		if int(isl.p) == p and not bool(isl.get("hero", false)):
			n += 1
	for b in buildings:
		if int(b.p) == p:
			n += int(b.queue)
	return n


func beds(p: int) -> int:
	var n := 0
	for b in buildings:
		if int(b.p) == p and bool(b.done):
			n += int(btype(b).get("beds", 0)) + level_bonus(b, "beds")
	return n


## Wächter des Spielers (ausgebildet in der Kaserne).
func guards(p: int) -> Array:
	var out: Array = []
	for isl in islanders:
		if int(isl.p) == p and str(isl.task) == "guard":
			out.append(isl)
	return out


func arms(p: int) -> int:
	return int(players[p].arms)


## Fertige Kaserne des Spielers ({} = keine).
func barracks(p: int) -> Dictionary:
	for b in buildings:
		if int(b.p) == p and bool(b.done) and bool(btype(b).get("guards", false)):
			return b
	return {}


## Kann an diesem Gebäude gearbeitet werden, ohne dass es eine Quelle ist? (Schmiede: Waffen schmieden.)
func crafts(b: Dictionary) -> bool:
	return not b.is_empty() and bool(b.done) and btype(b).has("craft")


func craft_cost(b: Dictionary) -> Array:
	return Res.from_dict(btype(b).craft.get("in", {}))


## Wo der k-te Wächter steht: im Ring um das Sammelbanner, sonst vor der Kaserne (ohne Kaserne am Dorfplatz).
## Eigene Einheiten zu einer Liste von Nummern (leer, wenn die Liste ungültig ist oder ein Fremder darin steht).
func units_of(p: int, ids) -> Array:
	if not (ids is Array) or (ids as Array).is_empty() or (ids as Array).size() > 64:
		return []
	var out: Array = []
	for v in ids:
		if not _is_num(v):
			return []
		var isl := islander(int(v))
		if isl.is_empty() or int(isl.p) != p or out.has(isl):
			return []
		out.append(isl)
	return out


func islander(id: int) -> Dictionary:
	for isl in islanders:
		if int(isl.id) == id:
			return isl
	return {}


## Arbeiter: sammelt und baut (nicht Wächter, Anführer oder wer gerade übt).
func _worker(isl: Dictionary) -> bool:
	return not (str(isl.task) in ["guard", "drill"]) and not bool(isl.get("hero", false))


## Eigener Posten eines Wächters (statt Ring um Kaserne bzw. Banner).
func _post(isl: Dictionary, at: Vector2) -> void:
	isl.post = true
	isl.px = at.x
	isl.pz = at.y


func guard_spot(p: int, k: int) -> Vector2:
	var pl: Dictionary = players[p]
	var ring := float(cfg.guard.ring)
	var c: Vector2 = pl.start
	if bool(pl.rally):
		c = Vector2(pl.rx, pl.rz)
	else:
		var home := barracks(p)
		if not home.is_empty():
			c = Vector2(home.x, home.z)
			ring += float(btype(home).radius)
		else:
			ring += float(cfg.buildings.dorfplatz.radius) + 3.0
	return c + (RING[(k * 5) % RING.size()] as Vector2) * (ring + 1.4 * float(k / RING.size()))


## Wo dieser Wächter jetzt steht: auf seinem Posten (im Ring mit allen, die denselben haben), sonst im Ring (guard_spot).
func _guard_place(isl: Dictionary) -> Vector2:
	var p := int(isl.p)
	var post := bool(isl.get("post", false))
	var here := Vector2(float(isl.px), float(isl.pz)) if post else Vector2.ZERO
	var j := 0
	for m in islanders:
		if is_same(m, isl):
			break
		if int(m.p) == p and str(m.task) == "guard" and (not post
				or (bool(m.get("post", false)) and Vector2(float(m.px), float(m.pz)).distance_to(here) < 0.5)):
			j += 1
	if not post:
		return guard_spot(p, j)
	return here if j == 0 else here + (RING[(j * 5) % RING.size()] as Vector2) * (1.6 + 1.4 * float(j / RING.size()))


## Computer-Dorf: Wer frei ist, steht nicht am Dorfplatz herum, sondern schlendert durchs Dorf (_leisure).
## Ertragsvorteil eines Computer-Dorfs in Prozent (nur die Stufe Brutal, offen angesagt): Was seine Leute heimbringen,
## zählt so viel mehr; Bruchteile sammeln sich (yr, Tausendstel) und kommen ganz dazu. Steht in der Mitschrift.
func set_bonus(p: int, percent: int) -> void:
	if p >= 0 and p < players.size():
		players[p].yb = clampi(percent, 0, 100)
		if journal != null:
			journal.append(["y", p, int(players[p].yb)])


## Bei Menschen warten die Freien sichtbar am Dorfplatz, dort sucht man sie.
func set_auto(p: int, on: bool) -> void:
	if p >= 0 and p < players.size():
		players[p].auto = on
		if journal != null:
			journal.append(["a", p, on])


func idle_count(p: int) -> int:
	var n := 0
	for isl in islanders:
		if int(isl.p) == p and str(isl.task) == "idle":
			n += 1
	return n


## Ziel eines Insulaners: Quelle in der Landschaft ("n") oder Gebäude ("b").
func target_pos(tk: String, t: int) -> Vector2:
	if tk == "n":
		return Vector2(nodes[t].x, nodes[t].z)
	var b := building(t)
	return Vector2(b.x, b.z) if not b.is_empty() else Vector2.ZERO


func target_radius(tk: String, t: int) -> float:
	if tk == "n":
		return float(cfg.nodes[nodes[t].kind].radius)
	var b := building(t)
	return float(btype(b).radius) if not b.is_empty() else 0.0


## Liefert die Quelle noch etwas? (Gebäude: fertig gebauter Acker oder Pferch.)
func source_alive(tk: String, t: int) -> bool:
	if t < 0:
		return false
	if tk == "n":
		return t < nodes.size() and int(nodes[t].left) > 0
	var b := building(t)
	return not b.is_empty() and bool(b.done) and btype(b).has("res")


func source_spec(tk: String, t: int) -> Dictionary:
	return cfg.nodes[nodes[t].kind] if tk == "n" else btype(building(t))


## Nächste Quelle derselben Art wie t mit freiem Platz (bis SPILL_R entfernt, erkundet), sonst -1.
const SPILL_R := 14.0


func _free_node_near(p: int, t: int) -> int:
	var nd0: Dictionary = nodes[t]
	var at := Vector2(nd0.x, nd0.z)
	var best := -1
	var best_d := SPILL_R * SPILL_R
	for nd in nodes:
		if str(nd.kind) != str(nd0.kind) or int(nd.id) == t or not source_alive("n", int(nd.id)):
			continue
		var d := at.distance_squared_to(Vector2(nd.x, nd.z))
		if d < best_d and workers_at("n", int(nd.id)) < slots_at("n", int(nd.id)) and explored(p, float(nd.x), float(nd.z)):
			best_d = d
			best = int(nd.id)
	return best


func workers_at(tk: String, t: int, p := -1) -> int:
	var n := 0
	for isl in islanders:
		if str(isl.task) != "idle" and str(isl.tk) == tk and int(isl.t) == t and not bool(isl.quit) and (p < 0 or int(isl.p) == p):
			n += 1
	return n


func slots_at(tk: String, t: int) -> int:
	if tk == "n":
		return int(cfg.nodes[nodes[t].kind].slots)
	var b := building(t)
	if b.is_empty():
		return 0
	return 3 if not bool(b.done) else int(btype(b).get("slots", 0)) + (level_bonus(b, "slots") if int(btype(b).get("slots", 0)) > 0 else 0)


## Raster über die Quellen (nodes) für die Platzprüfung: je Zelle (m) die Nummern. Quellen wandern nie, es kommen nur
## welche dazu; eine neue Liste (Laden) oder ihre Länge baut es neu.
const NODE_CELL := 6.0
var _node_grid := {}
var _node_of: Array = []
var _node_n := -1
var _node_cfg := {}
var _node_reach := 0.0
## Nummern der leeren Quellen, für das Nachwachsen; geleert wird nur über empty_source.
var _empty: Array[int] = []
## Dasselbe je Quellenart (Art -> Zelle -> Nummern) und die belegten Zellen, für nearest_source.
var _kind_grid := {}
var _kind_cells := {}


## Leert die Quelle t; ab jetzt läuft ihre Frist zum Nachwachsen.
func empty_source(t: int) -> void:
	nodes[t].left = 0
	nodes[t].dry = tick
	if not _empty.has(t):
		_empty.append(t)


func _node_sync() -> void:
	if _node_n == nodes.size() and is_same(_node_of, nodes) and is_same(_node_cfg, cfg.nodes):
		return
	_node_n = nodes.size()
	_node_of = nodes
	_node_cfg = cfg.nodes
	_node_grid = {}
	_kind_grid = {}
	_kind_cells = {}
	_empty = []
	_node_reach = 0.0
	for kind in _node_cfg:
		_node_reach = maxf(_node_reach, float(_node_cfg[kind].radius) * 0.6)
	for k in nodes.size():
		var c := Vector2i(floori(float(nodes[k].x) / NODE_CELL), floori(float(nodes[k].z) / NODE_CELL))
		if not _node_grid.has(c):
			_node_grid[c] = PackedInt32Array()
		_node_grid[c].append(k)
		var kind := str(nodes[k].kind)
		if not _kind_grid.has(kind):
			_kind_grid[kind] = {}
			_kind_cells[kind] = Rect2i(c, Vector2i.ZERO)
		if not _kind_grid[kind].has(c):
			_kind_grid[kind][c] = PackedInt32Array()
		_kind_grid[kind][c].append(k)
		if int(nodes[k].left) <= 0:
			_empty.append(k)
		_kind_cells[kind] = (_kind_cells[kind] as Rect2i).expand(c)


## Steht dem Bau eine Quelle im Weg, die noch etwas hergibt? box umschließt seine Mittellinie, body ist die halbe Breite.
func _node_in_way(type: String, x: float, z: float, rot: int, body: float, box: Rect2) -> bool:
	_node_sync()
	box = box.grow(body + _node_reach + 0.01)
	for cz in range(floori(box.position.y / NODE_CELL), floori(box.end.y / NODE_CELL) + 1):
		for cx in range(floori(box.position.x / NODE_CELL), floori(box.end.x / NODE_CELL) + 1):
			for k in _node_grid.get(Vector2i(cx, cz), NEAR_NONE):
				var nd: Dictionary = nodes[k]
				if int(nd.left) > 0 and _gap_to(type, x, z, rot, Vector2(nd.x, nd.z)) < body + float(cfg.nodes[nd.kind].radius) * 0.6:
					return true
	return false


## Wie _node_in_way, aber für einen Punkt q mit Umkreis body (Schmuck, Wege).
func _node_near(q: Vector2, body: float) -> bool:
	_node_sync()
	var far := body + _node_reach + 0.01
	for cz in range(floori((q.y - far) / NODE_CELL), floori((q.y + far) / NODE_CELL) + 1):
		for cx in range(floori((q.x - far) / NODE_CELL), floori((q.x + far) / NODE_CELL) + 1):
			for k in _node_grid.get(Vector2i(cx, cz), NEAR_NONE):
				var nd: Dictionary = nodes[k]
				if int(nd.left) > 0 and q.distance_to(Vector2(nd.x, nd.z)) < float(cfg.nodes[nd.kind].radius) * 0.6 + body:
					return true
	return false


## Quelle dieser Art mit freiem Platz, die einem der Punkte am nächsten liegt (näher als reach), sonst -1. Bei gleicher
## Entfernung gewinnt die kleinere Nummer. Sucht um jeden Punkt Ring für Ring im Raster, bis nichts Näheres mehr kommt.
func nearest_source(kind: String, points: PackedVector2Array, reach: float) -> int:
	_node_sync()
	var best := -1
	if not _kind_grid.has(kind):
		return best
	var grid: Dictionary = _kind_grid[kind]
	var cells: Rect2i = _kind_cells[kind]
	var best_d := reach
	for at in points:
		var c := Vector2i(floori(at.x / NODE_CELL), floori(at.y / NODE_CELL))
		var ring := 0
		# Weiter draußen gibt es keine Quellen dieser Art mehr.
		var last := maxi(maxi(absi(cells.position.x - c.x), absi(cells.end.x - c.x)), maxi(absi(cells.position.y - c.y), absi(cells.end.y - c.y)))
		# Alles im Ring liegt mindestens ring - 1 Zellen weit weg (0.01: Rundung).
		while ring <= last and (ring - 1) * NODE_CELL <= best_d + 0.01:
			for dz in range(-ring, ring + 1):
				# Obere und untere Kante ganz, dazwischen nur die beiden Enden.
				for dx in range(-ring, ring + 1, 1 if absi(dz) == ring else 2 * ring):
					for k in grid.get(Vector2i(c.x + dx, c.y + dz), NEAR_NONE):
						var nd: Dictionary = nodes[k]
						if int(nd.left) <= 0:
							continue
						# Erst die Entfernung, dann zählen, wer dort arbeitet: Das Zählen geht alle Figuren durch.
						var d := at.distance_to(Vector2(nd.x, nd.z))
						if (d < best_d or (d == best_d and k < best)) and workers_at("n", k) < slots_at("n", k):
							best_d = d
							best = k
			ring += 1
	return best


## Warum ein Gebäude hier nicht stehen kann: "" = geht, sonst "cost", "edge", "steep", "blocked" (Gebäude),
## "tree" (Baum, Fels, Grube im Weg), "one" (das Wahrzeichen gibt es je Dorf nur einmal).
func why_not_place(p: int, type: String, x: float, z: float, check_cost := true, rot := 0) -> String:
	if not cfg.buildings.has(type) or type == "dorfplatz":
		return "blocked"
	if has_unique(p, type):
		return "one"
	var r := float(cfg.buildings[type].radius)
	var wall := is_wall(type)
	var ends: Array = wall_ends(type, x, z, rot) if wall else []
	var body := wall_thick(type) * 0.5 if wall else r
	# Mauern prüfen ihre Mittellinie (Mitte und beide Enden), alle anderen ihre Mitte.
	var pts: Array = [Vector2(x, z), ends[0], ends[1]] if wall else [Vector2(x, z)]
	for pt in pts:
		var q: Vector2 = pt
		if q.length() > play_r - body - 2.0:
			return "edge"
		if in_pond(q.x, q.y, body + 0.6):
			return "water"
		if in_camp(q.x, q.y, body + 1.0):
			return "blocked"
	for b in buildings:
		if not _room_for(type, x, z, rot, b):
			return "blocked"
	var box := Rect2(pts[0], Vector2.ZERO)
	for pt in pts:
		box = box.expand(pt)
	if _node_in_way(type, x, z, rot, body, box):
		return "tree"
	for d in decor:
		if is_floor(str(d.type)):
			continue
		for pt in decor_points(d):
			if _gap_to(type, x, z, rot, pt) < body + 0.3:
				return "blocked"
	if wall:
		if absf(height(ends[0].x, ends[0].y) - height(ends[1].x, ends[1].y)) > LINE_SLOPE:
			return "steep"
		if check_cost and not Res.covers(players[p].res, cost_of(type)):
			return "cost"
		return ""
	var lo := 1e9
	var hi := -1e9
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		var hgt := height(x + o.x, z + o.y)
		lo = minf(lo, hgt)
		hi = maxf(hi, hgt)
	if hi - lo > MAX_SLOPE:
		return "steep"
	if check_cost and not Res.covers(players[p].res, cost_of(type)):
		return "cost"
	return ""


# --- Schmuck und Wege -------------------------------------------------------------

func decor_spec(type: String) -> Dictionary:
	return (cfg.get("decor", {}) as Dictionary).get(type, {})


func decor_cost(type: String) -> Array:
	return Res.from_dict(decor_spec(type).get("cost", {}))


## Länge eines Abschnitts (Zaun, Mauer, Tor); 0 bei Einzelteilen.
func decor_len(type: String) -> float:
	return float(decor_spec(type).get("len", 0.0))


func path_cell(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor(x / PATH_CELL)), int(floor(z / PATH_CELL)))


func path_mid(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * PATH_CELL


## Beide Enden eines Abschnitts.
func line_ends(type: String, x: float, z: float, rot: int) -> Array:
	var half_len := (DIRS[posmod(rot, 8)] as Vector2) * decor_len(type) * 0.5
	return [Vector2(x, z) - half_len, Vector2(x, z) + half_len]


## Punkte, an denen ein Teil den Boden belegt (Abschnitt: Mitte und beide Enden etwas eingerückt).
func decor_points(d: Dictionary) -> Array:
	var at := Vector2(d.x, d.z)
	var ln := decor_len(str(d.type))
	if ln <= 0.0:
		return [at]
	var dir := (DIRS[posmod(int(d.rot), 8)] as Vector2) * ln * 0.4
	return [at, at - dir, at + dir]


func decor_by_id(id: int) -> Dictionary:
	for d in decor:
		if int(d.id) == id:
			return d
	return {}


## Rastet einen Abschnitt an das Ende eines schon stehenden ein (Zäune und Mauern schließen bündig an);
## Pfosten rasten auf ein Ende. Sonst bleibt die Stelle, wie sie ist.
func snap_decor(type: String, x: float, z: float, rot: int) -> Vector2:
	var spec := decor_spec(type)
	var mine: Array = []
	if decor_len(type) > 0.0:
		mine = line_ends(type, x, z, rot)
	elif bool(spec.get("post", false)):
		mine = [Vector2(x, z)]
	else:
		return Vector2(x, z)
	var best := Vector2.ZERO
	var best_d := 1.7
	for d in decor:
		if decor_len(str(d.type)) <= 0.0:
			continue
		for e in line_ends(str(d.type), float(d.x), float(d.z), int(d.rot)):
			for m in mine:
				var dist := (m as Vector2).distance_to(e)
				if dist < best_d:
					best_d = dist
					best = (e as Vector2) - (m as Vector2)
	return Vector2(x, z) + best


## Richtwerte fürs Setzen von Zierteilen (Mattis 25.12.2026: „zu grobes Raster“): Zwei Einzelteile dürfen sich bis auf
## DECOR_GAP x (Radius + Radius) nähern (vorher 0,5), ein Einzelteil belegt DECOR_BODY x Radius (vorher 0,7) – so
## stehen Bänke, Laternen und Blumen dicht beieinander und nah an Haus und Weg. Gedreht wird in 45°-Schritten.
const DECOR_GAP := 0.3
const DECOR_BODY := 0.5


## Warum Schmuck hier nicht stehen kann: "" = geht, sonst "args", "edge", "blocked", "tree", "steep", "cost".
func why_not_decor(p: int, type: String, x: float, z: float, rot: int, check_cost := true) -> String:
	var spec := decor_spec(type)
	if spec.is_empty() or bool(spec.get("path", false)):
		return "args"
	var at := Vector2(x, z)
	var r := float(spec.get("r", 1.0))
	var ln := decor_len(type)
	var probe := {"type": type, "x": x, "z": z, "rot": rot}
	var pts := decor_points(probe)
	var body := 0.3 if ln > 0.0 else r * DECOR_BODY
	var floor := is_floor(type)
	if hall_level(p) < int(spec.get("stufe", 1)):
		return "stufe"
	for pt in pts:
		if (pt as Vector2).length() > play_r - 2.0:
			return "edge"
		if in_pond((pt as Vector2).x, (pt as Vector2).y, body):
			return "water"
		if in_camp((pt as Vector2).x, (pt as Vector2).y, body + 0.5):
			return "blocked"
		# Belag (Boden an der Mauer) liegt unter Häusern, Mauern und Schmuck.
		if floor:
			continue
		for b in buildings:
			if (pt as Vector2).distance_to(Vector2(b.x, b.z)) < float(btype(b).radius) * 0.9 + body:
				return "blocked"
		if _node_near(pt, body):
			return "tree"
	# Nicht mitten auf einen gelegten Weg (Mattis 25.12.2026: Fässer mitten auf dem Weg); am Rand darf es stehen, ein
	# Tor („way“) gehört quer auf den Weg.
	if not bool(spec.get("way", false)) and not floor:
		for pt in pts:
			if _in_way(pt as Vector2, body):
				return "blocked"
	for d in decor:
		if floor or is_floor(str(d.type)):
			continue
		var other := Vector2(d.x, d.z)
		var oln := decor_len(str(d.type))
		if ln > 0.0 and oln > 0.0:
			# Zwei Abschnitte dürfen sich kreuzen und aneinanderstoßen, aber nicht aufeinanderliegen.
			if posmod(int(d.rot) - rot, 4) == 0 and at.distance_to(other) < minf(ln, oln) * 0.6:
				return "blocked"
		elif ln <= 0.0 and oln <= 0.0:
			if at.distance_to(other) < (r + float(decor_spec(str(d.type)).get("r", 1.0))) * DECOR_GAP:
				return "blocked"
	if ln > 0.0:
		var ends := line_ends(type, x, z, rot)
		if absf(height(ends[0].x, ends[0].y) - height(ends[1].x, ends[1].y)) > LINE_SLOPE:
			return "steep"
	else:
		var lo := 1e9
		var hi := -1e9
		for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
			var hgt := height(x + o.x * 0.6, z + o.y * 0.6)
			lo = minf(lo, hgt)
			hi = maxf(hi, hgt)
		if hi - lo > MAX_SLOPE:
			return "steep"
	if check_cost and not Res.covers(players[p].res, decor_cost(type)):
		return "cost"
	return ""


## Warum hier kein Weg liegen kann: "" = geht, sonst "args", "edge", "blocked", "tree", "steep", "cost".
## Belag: Pflaster, Bodenplatten und Boden an der Mauer. Eine Bodenschicht, auf der Häuser und Schmuck stehen.
func is_floor(type: String) -> bool:
	var spec := decor_spec(type)
	return bool(spec.get("floor", false)) or bool(spec.get("plate", false))


## Boden an der Mauer (Bordkante, Wehrgang, Sockel …): rastet bündig an eine Mauer in der Nähe, auf die Seite des Zeigers.
const WALLPIECE_SNAP := 2.5


## Stelle und Drehung eines Mauer-Bodenteils nahe (x, z): {x, z, rot}; ohne Mauer in WALLPIECE_SNAP die Stelle selbst.
## Mauern sind eigene Wehrmauern (Spieler p) und Zier-Mauern; das Teil läuft entlang der Mauer, „mauer“ in der
## Bibliothek sagt, wo die Mittellinie im Teil liegt. Die Eckplatte setzt sich unter ein Mauerende.
func wallpiece_snap(type: String, x: float, z: float, rot: int, p := -1) -> Dictionary:
	var at := Vector2(x, z)
	var best := {"x": x, "z": z, "rot": rot}
	var best_d := WALLPIECE_SNAP
	var anchor: Vector2 = Dekor.mauer_anker(type)
	var corner := type == "mauer_eckplatte"
	var lines: Array = []
	for b in buildings:
		if is_wall(str(b.type)) and (p < 0 or int(b.p) == p):
			lines.append([wall_ends(str(b.type), float(b.x), float(b.z), int(b.rot)), int(b.rot)])
	for d in decor:
		if decor_len(str(d.type)) > 0.0 and str(d.type).contains("mauer") and not is_floor(str(d.type)):
			lines.append([line_ends(str(d.type), float(d.x), float(d.z), int(d.rot)), int(d.rot)])
	for ln in lines:
		var e: Array = ln[0]
		var wr: int = ln[1]
		if corner:
			for q in e:
				var dq := at.distance_to(q)
				if dq < best_d:
					best_d = dq
					best = {"x": (q as Vector2).x, "z": (q as Vector2).y, "rot": wr}
			continue
		var q := Geometry2D.get_closest_point_to_segment(at, e[0], e[1])
		var dist := at.distance_to(q)
		if dist >= best_d:
			continue
		best_d = dist
		var mid: Vector2 = ((e[0] as Vector2) + (e[1] as Vector2)) * 0.5
		var along: Vector2 = DIRS[posmod(wr, 8)]
		var n := Vector2(-along.y, along.x)
		var r2 := wr
		if n.dot(at - q) < 0.0:
			r2 = wr + 4
			along = -along
			n = -n
		var c := mid - (along * anchor.x + n * anchor.y)
		best = {"x": c.x, "z": c.y, "rot": posmod(r2, 8)}
	return best


## Rand einer Wegkachel (m), auf dem Schmuck noch stehen darf: Laterne, Bank und Zaun gehören an den Weg, nicht darauf.
const WAY_EDGE := 0.6


## Ragt ein Teil (Mitte q, halbe Breite body) weiter als bis WAY_EDGE auf eine gelegte Wegkachel?
func _in_way(q: Vector2, body: float) -> bool:
	var c0 := path_cell(q.x, q.y)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var c := c0 + Vector2i(dx, dz)
			if paths.has(c) and not is_floor(str(paths[c].art)) and _in_way_cell(q, body, c):
				return true
	return false


## Wie _in_way, aber für eine (noch nicht gelegte) Kachel c.
func _in_way_cell(q: Vector2, body: float, c: Vector2i) -> bool:
	var m := path_mid(c)
	var h := PATH_CELL * 0.5 - WAY_EDGE + body
	return absf(q.x - m.x) < h and absf(q.y - m.y) < h


## Halbe Breite eines Schmuckteils am Boden (Abschnitte schmal, sonst nach Radius).
func _decor_body(type: String) -> float:
	return 0.3 if decor_len(type) > 0.0 else float(decor_spec(type).get("r", 1.0)) * DECOR_BODY


func why_not_path(p: int, art: String, cx: int, cz: int, check_cost := true) -> String:
	var spec := decor_spec(art)
	if spec.is_empty() or not bool(spec.get("path", false)):
		return "args"
	var c := Vector2i(cx, cz)
	var mid := path_mid(c)
	# Bodenplatten tragen „stufe“ wie die Gebäude: erst mit dem Rathaus so weit.
	if hall_level(p) < int(spec.get("stufe", 1)):
		return "stufe"
	if mid.length() > play_r - PATH_CELL:
		return "edge"
	if in_pond(mid.x, mid.y, PATH_CELL * 0.5):
		return "water"
	if in_camp(mid.x, mid.y, PATH_CELL * 0.5):
		return "blocked"
	if paths.has(c) and str(paths[c].art) == art:
		return "blocked"
	# Belag (Pflaster, Platten) ist eine Bodenschicht: Er liegt auch unter Häusern und Schmuck (Mattis 25.12.2026).
	if is_floor(art):
		return _why_not_ground(p, art, mid, check_cost)
	# Umgekehrt: kein Pfad unter stehenden Schmuck (Tore und Belag ausgenommen).
	for d in decor:
		if bool(decor_spec(str(d.type)).get("way", false)) or is_floor(str(d.type)):
			continue
		for pt in decor_points(d):
			if (pt as Vector2).distance_to(mid) < PATH_CELL * 1.5 and _in_way_cell(pt as Vector2, _decor_body(str(d.type)), c):
				return "blocked"
	for b in buildings:
		# Durch ein Tor läuft der Weg hindurch (Mattis 25.12.2026).
		if is_gate(b):
			continue
		if mid.distance_to(Vector2(b.x, b.z)) < float(btype(b).radius) + 0.4:
			return "blocked"
	return _why_not_ground(p, art, mid, check_cost)


## So weit (m) bleibt die Mitte einer Kachel vom Rand einer Quelle weg.
const PATH_NODE_GAP := 1.2


## Gemeinsamer Rest für Wege und Belag: Bäume und Felsen, Hang, Preis.
func _why_not_ground(p: int, art: String, mid: Vector2, check_cost: bool) -> String:
	if _node_near(mid, PATH_NODE_GAP):
		return "tree"
	var lo := 1e9
	var hi := -1e9
	var e := PATH_CELL * 0.5
	for o in [Vector2.ZERO, Vector2(e, e), Vector2(-e, e), Vector2(e, -e), Vector2(-e, -e)]:
		var hgt := height(mid.x + o.x, mid.y + o.y)
		lo = minf(lo, hgt)
		hi = maxf(hi, hgt)
	if hi - lo > PATH_SLOPE:
		return "steep"
	if check_cost and not Res.covers(players[p].res, decor_cost(art)):
		return "cost"
	return ""


func _refund(p: int, cost: Array) -> void:
	for r in Res.COUNT:
		players[p].res[r] = int(players[p].res[r]) + int(cost[r])


static func _is_num(v) -> bool:
	return v is float or v is int


func why_not(p: int, name: String, args: Array) -> String:
	if phase != "run" or p < 0 or p >= players.size():
		return "phase"
	match name:
		"send":
			if args.size() != 2 or not (args[0] is String) or not (args[1] is float or args[1] is int):
				return "args"
			var tk: String = args[0]
			var t := int(args[1])
			if tk == "n":
				if t < 0 or t >= nodes.size() or int(nodes[t].left) <= 0:
					return "gone"
			elif tk == "b":
				var b := building(t)
				if b.is_empty() or int(b.p) != p or (bool(b.done) and not btype(b).has("res") and not btype(b).has("craft")):
					return "nothing"
			else:
				return "args"
			if workers_at(tk, t) >= slots_at(tk, t):
				return "full"
			if idle_count(p) == 0:
				return "none_idle"
		"recall":
			if args.size() != 2 or not (args[0] is String) or not (args[1] is float or args[1] is int):
				return "args"
			if workers_at(str(args[0]), int(args[1]), p) == 0:
				return "nothing"
		"build":
			if args.size() != 4 or not (args[0] is String):
				return "args"
			for k in [1, 2, 3]:
				if not (args[k] is float or args[k] is int):
					return "args"
			# Unerkundetes Land (nie gesehen) bleibt unbebaubar; erkundet, aber gerade außer Sicht geht.
			if not explored(p, float(args[1]), float(args[2])):
				return "fog"
			if cfg.buildings.has(str(args[0])) and locked(p, str(args[0])):
				return "stufe"
			return why_not_place(p, str(args[0]), float(args[1]), float(args[2]), true, posmod(int(args[3]), 8))
		"train":
			if not Res.covers(players[p].res, islander_cost()):
				return "cost"
			if pop(p) >= beds(p):
				return "beds"
		"enlist":
			# [] = Wächter, [Truppe] = eine Truppe aus units (bogenschuetze, speertraeger, spaeher …).
			if args.size() > 1 or (args.size() == 1 and not (args[0] is String and troop_kinds().has(str(args[0])))):
				return "args"
			if barracks(p).is_empty():
				return "nothing"
			var u := unit_spec(str(args[0]) if args.size() == 1 else "wache")
			if arms(p) < int(u.arms) or not Res.covers(players[p].res, Res.from_dict(u.cost)):
				return "cost"
			if idle_count(p) == 0:
				return "none_idle"
		"order":
			# [Nummern, Ziel-Art, Ziel]: gewählte Insulaner an eine Quelle/Baustelle („n“, „b“), gewählte Wächter an ein
			# Räuberlager („c“).
			if args.size() != 3 or not (args[1] is String) or not _is_num(args[2]):
				return "args"
			var units := units_of(p, args[0])
			if units.is_empty():
				return "args"
			var tk2: String = args[1]
			var t2 := int(args[2])
			if tk2 == "c":
				if t2 < 0 or t2 >= camps.size() or int(camps[t2].men) <= 0 or bool(camps[t2].get("gone", false)):
					return "gone"
				if not units.any(func(i): return str(i.task) == "guard"):
					return "nothing"
				return ""
			if tk2 == "n":
				if t2 < 0 or t2 >= nodes.size() or int(nodes[t2].left) <= 0:
					return "gone"
			elif tk2 == "b":
				var b2 := building(t2)
				if b2.is_empty() or int(b2.p) != p or (bool(b2.done) and not btype(b2).has("res") and not btype(b2).has("craft")):
					return "nothing"
			else:
				return "args"
			if not units.any(func(i): return _worker(i)):
				return "nothing"
			if workers_at(tk2, t2) >= slots_at(tk2, t2) and (tk2 != "n" or _free_node_near(p, t2) < 0):
				return "full"
		"move":
			# [Nummern, x, z]: gewählte Einheiten gehen dorthin (Insulaner warten dort, Wächter stehen dort Wache).
			if args.size() != 3 or not _is_num(args[1]) or not _is_num(args[2]):
				return "args"
			if units_of(p, args[0]).is_empty():
				return "args"
			if Vector2(float(args[1]), float(args[2])).length() > play_r - 2.0:
				return "edge"
		"home":
			# Banner einholen: Die Wächter kehren heim und schützen wieder das Dorf.
			if not args.is_empty():
				return "args"
			if not bool(players[p].rally):
				return "nothing"
		"rally":
			if args.size() != 2 or not (args[0] is float or args[0] is int) or not (args[1] is float or args[1] is int):
				return "args"
			if guards(p).is_empty():
				return "nothing"
			if Vector2(float(args[0]), float(args[1])).length() > play_r - 2.0:
				return "edge"
		"offer":
			if args.size() != 2 or not _is_num(args[0]) or not _is_num(args[1]):
				return "args"
			var give := int(args[0])
			var want := int(args[1])
			if give < 0 or give >= Res.COUNT or want < 0 or want >= Res.COUNT or give == want:
				return "args"
			if int(players[p].res[give]) < trade_lot():
				return "cost"
		"accept":
			if args.size() != 1 or not _is_num(args[0]):
				return "args"
			var from := int(args[0])
			if from < 0 or from >= players.size() or from == p or not has_offer(from):
				return "nothing"
			if int(players[p].res[int(players[from].offer[1])]) < trade_lot():
				return "cost"
		"withdraw":
			if not args.is_empty() or not has_offer(p):
				return "nothing"
		"cancel":
			if args.size() != 1 or not (args[0] is float or args[0] is int):
				return "args"
			var site := building(int(args[0]))
			if site.is_empty() or int(site.p) != p or bool(site.done):
				return "nothing"
		"tower":
			# Mauer → Turm: Auf einen fertigen eigenen Mauerabschnitt (kein Tor, noch ohne Turm) kommt ein Turm. Der
			# Abschnitt bleibt darunter, die Mauer läuft durch den Turm (Mattis 26.12.2026: kein Loch in der Mauer).
			if args.size() != 2 or not _is_num(args[0]) or not (args[1] is String):
				return "args"
			var wall := building(int(args[0]))
			if wall.is_empty() or int(wall.p) != p or not bool(wall.done) or not is_wall(str(wall.type)) or is_gate(wall) \
					or not tower_on(int(wall.id)).is_empty():
				return "nothing"
			if not is_tower(str(args[1])):
				return "type"
			if not Res.covers(players[p].res, cost_of(str(args[1]))):
				return "cost"
		"corner":
			# Mauerecke → Turm: [x, z, Turmart]. Die Abschnitte bleiben stehen und laufen in den Turm hinein (kein Loch).
			if args.size() != 3 or not _is_num(args[0]) or not _is_num(args[1]) or not (args[2] is String):
				return "args"
			var spot := wall_corner(p, float(args[0]), float(args[1]))
			if spot.is_empty():
				return "nothing"
			if not bool((cfg.buildings.get(str(args[2]), {}) as Dictionary).get("joins", false)):
				return "type"
			for b in buildings:
				if not is_wall(str(b.type)) and not _room_for(str(args[2]), float(spot.x), float(spot.z), int(spot.rot), b):
					return "blocked"
			if not Res.covers(players[p].res, cost_of(str(args[2]))):
				return "cost"
		"gate":
			# Mauer → Tor: ein fertiger eigener Mauerabschnitt wird an seiner Stelle, gleich ausgerichtet, zum Tor.
			if args.size() != 2 or not _is_num(args[0]) or not (args[1] is String):
				return "args"
			var wall := building(int(args[0]))
			if wall.is_empty() or int(wall.p) != p or not bool(wall.done) or not is_wall(str(wall.type)) or is_gate(wall) \
					or not tower_on(int(wall.id)).is_empty():
				return "nothing"
			if not bool((cfg.buildings.get(str(args[1]), {}) as Dictionary).get("gate", false)):
				return "type"
			if not Res.covers(players[p].res, cost_of(str(args[1]))):
				return "cost"
		"upgrade":
			if args.size() != 1 or not _is_num(args[0]):
				return "args"
			var b := building(int(args[0]))
			if b.is_empty() or int(b.p) != p or not bool(b.done):
				return "nothing"
			if level(b) >= max_level(str(b.type)):
				return "max"
			if upgrading(b) > 0:
				return "busy"
			if not Res.covers(players[p].res, upgrade_cost(b)):
				return "cost"
		"decor":
			if args.size() != 4 or not (args[0] is String) or not _is_num(args[1]) or not _is_num(args[2]) or not _is_num(args[3]):
				return "args"
			return why_not_decor(p, str(args[0]), float(args[1]), float(args[2]), posmod(int(args[3]), 8))
		"path":
			if args.size() != 3 or not (args[0] is String) or not _is_num(args[1]) or not _is_num(args[2]):
				return "args"
			return why_not_path(p, str(args[0]), int(args[1]), int(args[2]))
		"raze":
			# ["d", Nummer] nimmt ein Schmuckteil weg, ["w", cx, cz] eine Wegkachel; nur eigene.
			if args.size() < 2 or not (args[0] is String) or not _is_num(args[1]):
				return "args"
			if str(args[0]) == "d":
				var piece := decor_by_id(int(args[1]))
				if args.size() != 2 or piece.is_empty() or int(piece.p) != p:
					return "nothing"
			elif str(args[0]) == "b":
				# ["b", Nummer]: ein fertiges eigenes Gebäude (der Dorfplatz bleibt immer).
				var house := building(int(args[1]))
				if args.size() != 2 or house.is_empty() or int(house.p) != p or not bool(house.done) or str(house.type) == "dorfplatz":
					return "nothing"
				# Ein Mauerabschnitt unter einem Turm bleibt, solange der Turm steht.
				if not tower_on(int(house.id)).is_empty():
					return "nothing"
			elif str(args[0]) == "w":
				if args.size() != 3 or not _is_num(args[2]):
					return "args"
				var cell_ := Vector2i(int(args[1]), int(args[2]))
				if not paths.has(cell_) or int(paths[cell_].p) != p:
					return "nothing"
			elif str(args[0]) == "p":
				# ["p", x, z]: Beiwerk der Landschaft an dieser Stelle räumen (erkundet, auf der Karte, noch nicht geräumt).
				if args.size() != 3 or not _is_num(args[2]):
					return "args"
				var at := Vector2(float(args[1]), float(args[2]))
				if at.length() > play_r or not explored(p, at.x, at.y):
					return "nothing"
				if is_cleared(at.x, at.y) or cleared.size() >= CLEARED_MAX:
					return "nothing"
			else:
				return "args"
		_:
			return "args"
	return ""


# --- Befehle ----------------------------------------------------------------------

## Zählt jede Änderung des Spiels (Schritt, Befehl, Laden): Die Oberfläche zeichnet nur neu, wenn er weiterläuft.
## Kein Teil des Spielstands (nicht in to_dict, nicht in der Prüfsumme).
var rev := 0


func cmd(p: int, name: String, args: Array) -> bool:
	if journal != null:
		args = _wire_args(args)
	if why_not(p, name, args) != "":
		return false
	if journal != null:
		journal.append(["c", p, name, args])
	rev += 1
	match name:
		"send":
			_send(p, str(args[0]), int(args[1]))
		"recall":
			_recall(p, str(args[0]), int(args[1]))
		"build":
			_pay(p, cost_of(str(args[0])))
			var b := _add_building(str(args[0]), p, float(args[1]), float(args[2]), posmod(int(args[3]), 8), false)
			b.work = maxi(1, roundi(int(b.work) * stone_boost(p, b)))
			# Wege unter dem neuen Haus weichen; unter einem Tor bleiben sie, der Weg läuft hindurch. Eine Mauer ist schmal:
			# Sie verdrängt nur Kacheln, durch deren Mitte sie läuft, nicht die Platten, an deren Kante sie steht.
			var ends: Array = wall_ends(str(b.type), float(b.x), float(b.z), int(b.rot)) if is_wall(str(b.type)) else []
			for c in paths.keys():
				var hit := path_mid(c).distance_to(Vector2(b.x, b.z)) < float(btype(b).radius) + 0.4
				if not ends.is_empty():
					hit = _seg_point(ends[0], ends[1], path_mid(c)) < wall_thick(str(b.type)) * 0.5 + 0.4
				if not is_gate(b) and hit and not is_floor(str(paths[c].art)):
					paths.erase(c)
					decor_rev += 1
			event.emit("placed", {"b": int(b.id), "p": p})
			if idle_count(p) > 0:
				_send(p, "b", int(b.id))
		"train":
			_pay(p, islander_cost())
			var hall := _hall(p)
			if int(hall.queue) == 0:
				hall.train = int(cfg.islander.train_ticks)
			hall.queue = int(hall.queue) + 1
		"enlist":
			var home := barracks(p)
			var at := Vector2(home.x, home.z)
			var best := {}
			var best_d := 1e9
			for isl in islanders:
				if int(isl.p) == p and str(isl.task) == "idle":
					var d := at.distance_to(Vector2(isl.x, isl.z))
					if d < best_d:
						best_d = d
						best = isl
			var kind := str(args[0]) if args.size() == 1 else "wache"
			var u := unit_spec(kind)
			players[p].arms = arms(p) - int(u.arms)
			_pay(p, Res.from_dict(u.cost))
			best.kind = kind
			best.hp = int(u.hp)
			best.task = "drill"
			best.tk = "b"
			best.t = int(home.id)
			best.st = "go"
			best.w = 0
			event.emit("enlisted", {"isl": int(best.id), "p": p})
		"order":
			var units := units_of(p, args[0])
			var tk2 := str(args[1])
			var t2 := int(args[2])
			if tk2 == "c":
				for isl in units:
					if str(isl.task) == "guard":
						var cp := Vector2(camps[t2].x, camps[t2].z)
						var rr := float(unit_of(isl).range)
						var from := Vector2(isl.x, isl.z)
						# Bogenschützen bleiben auf Schussweite stehen, alle anderen gehen ans Lager.
						if rr > 0.0 and from.distance_to(cp) > 0.5:
							cp += (from - cp).normalized() * minf(rr * 0.75, float(cfg.bandits.siege_r) - 1.0)
						_post(isl, cp)
				event.emit("ordered", {"p": p, "n": units.size()})
				return true
			var at := target_pos(tk2, t2)
			units.sort_custom(func(a, b): return at.distance_squared_to(Vector2(a.x, a.z)) < at.distance_squared_to(Vector2(b.x, b.z)))
			var sent := 0
			for isl in units:
				if not _worker(isl):
					continue
				if str(isl.tk) == tk2 and int(isl.t) == t2 and str(isl.task) != "idle":
					continue
				# Ist die Quelle voll (ein Schaf nimmt einen Scherer), geht der Nächste an die nächste freie Quelle
				# derselben Art in der Nähe: viele gewählt, ein Schaf angeklickt = jeder an ein eigenes Schaf.
				var t3 := t2
				if workers_at(tk2, t3) >= slots_at(tk2, t3):
					t3 = _free_node_near(p, t2) if tk2 == "n" else -1
					if t3 < 0:
						continue
				var carrying := int(isl.n) > 0
				isl.task = "gather" if source_alive(tk2, t3) else ("craft" if tk2 == "b" and crafts(building(t3)) else "build")
				if carrying and str(isl.task) != "gather":
					# Wer etwas trägt, bringt es erst heim und geht dann an die neue Arbeit nur, wenn es eine Quelle ist.
					continue
				isl.tk = tk2
				isl.t = t3
				isl.st = "back" if carrying else "go"
				isl.w = 0
				isl.quit = false
				sent += 1
				event.emit("sent", {"isl": int(isl.id), "p": p})
		"move":
			var units := units_of(p, args[0])
			var to := Vector2(float(args[1]), float(args[2]))
			var k := 0
			for isl in units:
				if str(isl.task) == "guard":
					_post(isl, to)
					continue
				if not _worker(isl):
					continue
				# Insulaner stellen sich im kleinen Ring um den Punkt; was einer trägt, bringt er vorher heim.
				var spot := to + (RING[k % RING.size()] as Vector2) * (1.2 + 1.1 * float(k / RING.size())) if k > 0 else to
				k += 1
				if int(isl.n) > 0 and str(isl.task) == "gather":
					isl.quit = true
					isl.st = "back"
				else:
					_idle(isl)
				isl.hx = spot.x
				isl.hz = spot.y
			event.emit("ordered", {"p": p, "n": units.size()})
		"home":
			for isl in guards(p):
				isl.post = false
			players[p].rally = false
			event.emit("rally_home", {"p": p})
		"rally":
			for isl in guards(p):
				isl.post = false
			players[p].rally = true
			players[p].rx = float(args[0])
			players[p].rz = float(args[1])
			event.emit("rally", {"p": p, "x": float(args[0]), "z": float(args[1])})
		"offer":
			# Ein Angebot gilt allen Nachbarn; ein neues ersetzt das alte. Bezahlt wird erst beim Handel.
			players[p].offer = [int(args[0]), int(args[1]), tick + int(float(_trade_cfg().get("offer_seconds", 45.0)) * TICKS_PER_SECOND)]
			event.emit("offer", {"p": p, "give": int(args[0]), "want": int(args[1])})
		"accept":
			var from := int(args[0])
			var o: Array = players[from].offer
			var lot := trade_lot()
			var give := int(o[0])
			var want := int(o[1])
			players[from].res[give] = int(players[from].res[give]) - lot
			# Ein Markt legt beim Handel etwas drauf (für sein Dorf).
			players[p].res[give] = int(players[p].res[give]) + lot + roundi(bonus_of(p, "trade"))
			players[p].res[want] = int(players[p].res[want]) - lot
			players[from].res[want] = int(players[from].res[want]) + lot + roundi(bonus_of(from, "trade"))
			players[from].offer = []
			event.emit("deal", {"from": from, "to": p, "give": give, "want": want, "n": lot})
		"withdraw":
			_end_offer(p)
		"cancel":
			var site := building(int(args[0]))
			var back := cost_of(str(site.type))
			for r in Res.COUNT:
				players[p].res[r] = int(players[p].res[r]) + int(back[r])
			for isl in islanders:
				if str(isl.tk) == "b" and int(isl.t) == int(site.id):
					_idle(isl)
			buildings.erase(site)
			event.emit("canceled", {"b": int(site.id), "p": p})
		"decor":
			_pay(p, decor_cost(str(args[0])))
			var piece := {"id": _next_d, "type": str(args[0]), "p": p, "x": float(args[1]), "z": float(args[2]), "rot": posmod(int(args[3]), 8), "gift": false}
			_next_d += 1
			decor.append(piece)
			decor_rev += 1
			event.emit("decor", {"d": int(piece.id), "p": p})
		"path":
			var c2 := Vector2i(int(args[1]), int(args[2]))
			if paths.has(c2):
				_refund(int(paths[c2].p), decor_cost(str(paths[c2].art)))
			_pay(p, decor_cost(str(args[0])))
			paths[c2] = {"art": str(args[0]), "p": p}
			decor_rev += 1
			event.emit("path", {"cx": c2.x, "cz": c2.y, "p": p})
		"tower":
			var wall := building(int(args[0]))
			_pay(p, cost_of(str(args[1])))
			var tw := _add_building(str(args[1]), p, float(wall.x), float(wall.z), int(wall.rot), false)
			tw["on_wall"] = int(wall.id)
			tw.work = maxi(1, roundi(int(tw.work) * stone_boost(p, tw)))
			event.emit("placed", {"b": int(tw.id), "p": p})
			if idle_count(p) > 0:
				_send(p, "b", int(tw.id))
		"corner":
			var spot := wall_corner(p, float(args[0]), float(args[1]))
			_pay(p, cost_of(str(args[2])))
			var ct := _add_building(str(args[2]), p, float(spot.x), float(spot.z), int(spot.rot), false)
			ct.work = maxi(1, roundi(int(ct.work) * stone_boost(p, ct)))
			event.emit("placed", {"b": int(ct.id), "p": p})
			if idle_count(p) > 0:
				_send(p, "b", int(ct.id))
		"gate":
			var wall := building(int(args[0]))
			_pay(p, cost_of(str(args[1])))
			buildings.erase(wall)
			event.emit("razed", {"p": p, "b": int(args[0])})
			var gt := _add_building(str(args[1]), p, float(wall.x), float(wall.z), int(wall.rot), false)
			gt.work = maxi(1, roundi(int(gt.work) * stone_boost(p, gt)))
			event.emit("placed", {"b": int(gt.id), "p": p})
			if idle_count(p) > 0:
				_send(p, "b", int(gt.id))
		"upgrade":
			var b := building(int(args[0]))
			_pay(p, upgrade_cost(b))
			var wait := upgrade_ticks(b)
			if wait > 0:
				# Mit Bauzeit (das Rathaus): Die Stufe gilt, wenn die Zeit um ist (step).
				b.ut = tick + wait
				event.emit("upgrading", {"b": int(b.id), "p": p, "lvl": level(b) + 1, "until": int(b.ut)})
			else:
				b.lvl = level(b) + 1
				event.emit("upgraded", {"b": int(b.id), "p": p, "lvl": int(b.lvl)})
		"raze":
			if str(args[0]) == "b":
				var house := building(int(args[1]))
				_refund(p, raze_refund(house))
				for isl in islanders:
					if str(isl.tk) == "b" and int(isl.t) == int(house.id):
						_idle(isl)
				buildings.erase(house)
				event.emit("razed", {"p": p, "b": int(args[1])})
				return true
			if str(args[0]) == "p":
				cleared.append([snappedf(float(args[1]), 0.01), snappedf(float(args[2]), 0.01)])
				decor_rev += 1
				event.emit("razed", {"p": p})
				return true
			if str(args[0]) == "d":
				var gone := decor_by_id(int(args[1]))
				if not bool(gone.get("gift", false)):
					_refund(p, decor_cost(str(gone.type)))
				decor.erase(gone)
			else:
				var c3 := Vector2i(int(args[1]), int(args[2]))
				_refund(p, decor_cost(str(paths[c3].art)))
				paths.erase(c3)
			decor_rev += 1
			event.emit("razed", {"p": p})
	return true


# --- Handel unter den Dörfern -----------------------------------------------------
# Ein Angebot gilt allen Nachbarn: trade.lot Stück eines Rohstoffs gegen ebenso viele eines anderen, eine Zeit lang
# (trade.offer_seconds). Wer zuerst annimmt, bekommt es. Je Dorf steht höchstens eins. Es verfällt auch, wenn der
# Anbieter das Gebotene nicht mehr hat.

func _trade_cfg() -> Dictionary:
	return cfg.get("trade", {}) as Dictionary


## Stück je Seite eines Handels.
func trade_lot() -> int:
	return maxi(1, int(_trade_cfg().get("lot", 5)))


func has_offer(p: int) -> bool:
	return p >= 0 and p < players.size() and (players[p].get("offer", []) as Array).size() == 3


## Angebot des Dorfs p: {"give", "want", "until"} (aus seiner Sicht); leer = keins.
func offer_of(p: int) -> Dictionary:
	if not has_offer(p):
		return {}
	var o: Array = players[p].offer
	return {"give": int(o[0]), "want": int(o[1]), "until": int(o[2])}


func _end_offer(p: int) -> void:
	players[p].offer = []
	event.emit("offer_end", {"p": p})


func _pay(p: int, cost: Array) -> void:
	for r in Res.COUNT:
		players[p].res[r] = int(players[p].res[r]) - int(cost[r])


func _hall(p: int) -> Dictionary:
	for b in buildings:
		if int(b.p) == p and str(b.type) == "dorfplatz":
			return b
	return {}


func _add_building(type: String, p: int, x: float, z: float, rot: int, done: bool) -> Dictionary:
	var b := {"id": _next_b, "type": type, "p": p, "x": x, "z": z, "rot": rot, "done": done,
		"work": 0 if done else int(cfg.buildings[type].work), "queue": 0, "train": 0, "lvl": 1,
		"hp": int((cfg.buildings[type] as Dictionary).get("hp", 0))}
	_next_b += 1
	buildings.append(b)
	return b


func _add_islander(p: int, hall: Dictionary) -> Dictionary:
	var k := _next_i
	var spot := _wait_spot(hall, k)
	var isl := {"id": k, "p": p, "x": spot.x, "z": spot.y, "task": "idle", "tk": "", "t": -1, "st": "idle",
		"res": -1, "n": 0, "w": 0, "quit": false, "hx": spot.x, "hz": spot.y, "hero": false,
		"post": false, "px": 0.0, "pz": 0.0, "kind": "", "hp": max_hp({})}
	_next_i += 1
	islanders.append(isl)
	return isl


func _wait_spot(hall: Dictionary, k: int) -> Vector2:
	var r := float(btype(hall).radius) + 1.3 + 1.1 * float((k / RING.size()) % 3)
	return Vector2(hall.x, hall.z) + (RING[k % RING.size()] as Vector2) * r


func _idle(isl: Dictionary) -> void:
	isl.task = "idle"
	isl.st = "idle"
	isl.tk = ""
	isl.t = -1
	isl.w = 0
	isl.quit = false


## Der nächste freie Insulaner des Spielers geht zum Ziel (Quelle: ernten, Baustelle: bauen).
func _send(p: int, tk: String, t: int) -> void:
	var at := target_pos(tk, t)
	var best := {}
	var best_d := 1e9
	for isl in islanders:
		if int(isl.p) == p and str(isl.task) == "idle":
			var d := at.distance_to(Vector2(isl.x, isl.z))
			if d < best_d:
				best_d = d
				best = isl
	if best.is_empty():
		return
	best.task = "gather" if source_alive(tk, t) else ("craft" if tk == "b" and crafts(building(t)) else "build")
	best.tk = tk
	best.t = t
	best.st = "go"
	best.w = 0
	best.quit = false
	event.emit("sent", {"isl": int(best.id), "p": p})


func _recall(p: int, tk: String, t: int) -> void:
	for i in range(islanders.size() - 1, -1, -1):
		var isl: Dictionary = islanders[i]
		if int(isl.p) == p and str(isl.task) != "idle" and str(isl.tk) == tk and int(isl.t) == t and not bool(isl.quit):
			if int(isl.n) > 0:
				# Was er trägt, bringt er noch ins Lager.
				isl.quit = true
				isl.st = "back"
			else:
				_idle(isl)
			event.emit("recalled", {"isl": int(isl.id), "p": p})
			return


# --- Nachwachsen --------------------------------------------------------------------

## Leere Quellen wachsen langsam nach (Mattis 25.12.2026: Die Karte darf nach 20 Minuten nicht leer sein): Wald,
## Lehm und Fels kommen „regrow“[Art] Takte nach dem letzten Abbau an derselben Stelle voll zurück, nur wenn dort
## nichts gebaut, gelegt oder gesetzt ist. Ohne Zufall, nur am Takt: online und im Test gleich.
## Nachwachsen am Gebäude (Kern 6, Mattis: „Die Sägemühle soll dafür sorgen, dass im näheren Umkreis Bäume
## respawnen“): Ein fertiges Gebäude mit „grow“ {kind, near, ticks} in dorf.json lässt diese Quellen in seinem Umkreis
## schon nach „ticks“ Takten nachwachsen, auch in der Dorf-Zone; nur wo gebaut, gelegt oder ein Weg ist, nicht.
## Abgeleitet aus den Gebäuden, kein eigener Zustand: im Spielstand und online von selbst gleich.
func grow_ticks(nd: Dictionary) -> int:
	var best := -1
	var q := Vector2(float(nd.x), float(nd.z))
	for b in buildings:
		if not bool(b.done):
			continue
		var gw: Dictionary = btype(b).get("grow", {})
		if gw.is_empty() or str(gw.get("kind", "")) != str(nd.kind):
			continue
		if q.distance_to(Vector2(float(b.x), float(b.z))) <= float(gw.get("near", 0.0)):
			var t := int(gw.get("ticks", 0))
			best = t if best < 0 else mini(best, t)
	return best


## Aus den Regeln (cfg) gelesen, sobald sie wechseln: welche Quellenarten ein Gebäude nachwachsen lässt und die
## kürzeste Frist dafür (-1: keine).
var _grow_kinds := {}
var _grow_min := -1
var _grow_src = null


func _grow_rules() -> void:
	if is_same(_grow_src, cfg):
		return
	_grow_src = cfg
	_grow_kinds = {}
	_grow_min = -1
	for t in cfg.get("buildings", {}):
		var gw: Dictionary = (cfg.buildings[t] as Dictionary).get("grow", {})
		if gw.is_empty():
			continue
		_grow_kinds[str(gw.get("kind", ""))] = true
		_grow_min = int(gw.get("ticks", 0)) if _grow_min < 0 else mini(_grow_min, int(gw.get("ticks", 0)))


func _regrow() -> void:
	_grow_rules()
	var rg: Dictionary = cfg.get("regrow", {})
	if rg.is_empty() and _grow_min < 0:
		return
	_node_sync()
	# In der Reihenfolge der Nummern, wie beim Durchgehen aller Quellen.
	_empty.sort()
	for id in _empty.duplicate():
		var nd: Dictionary = nodes[id]
		if int(nd.left) > 0:
			_empty.erase(id)
			continue
		var wild := int(rg.get(str(nd.kind), -1))
		if wild < 0 and not _grow_kinds.has(str(nd.kind)):
			continue
		if int(nd.get("dry", -1)) < 0:
			nd.dry = tick
			continue
		var waited := tick - int(nd.dry)
		# Erst die schnellste denkbare Frist prüfen, dann (selten) die Gebäude in der Nähe.
		var soonest := _grow_min if _grow_kinds.has(str(nd.kind)) else wild
		if wild >= 0 and soonest >= 0:
			soonest = mini(soonest, wild)
		if waited < soonest:
			continue
		var aura := grow_ticks(nd) if _grow_kinds.has(str(nd.kind)) else -1
		if aura >= 0 and waited >= aura:
			if not regrow_free(nd, true):
				continue
		elif wild < 0 or waited < wild or not regrow_free(nd):
			continue
		nd.left = int(cfg.nodes[nd.kind].amount)
		nd.dry = -1
		event.emit("regrow", {"node": int(nd.id)})


## Dorf-Zone (Mattis 26.12.2026: „Auf Fläche, die zum Bauen erschlossen wurde, wachsen die Ressourcen nicht nach“):
## erschlossen ist, was nahe an einem fertigen Gebäude liegt (REGROW_VILLAGE_R Meter über seinen Rand hinaus), auf oder
## neben einem Weg oder Pflaster (REGROW_PATH_CELLS Felder) oder innerhalb eines geschlossenen Mauerrings (Mauern und Tore,
## auch im Bau). Nachwachsen gibt es nur draußen in der Wildnis. Richtwerte zum Nachjustieren.
const REGROW_VILLAGE_R := 8.0
const REGROW_PATH_CELLS := 1
## Raster für den Mauerring (Meter je Feld).
const RING_CELL := 1.0
var _ring_key := 0
var _ring_out := PackedByteArray()
var _ring_nx := 0
var _ring_nz := 0
var _ring_lo := Vector2.ZERO


func village_zone(q: Vector2) -> bool:
	for b in buildings:
		if bool(b.done) and not is_wall(str(b.type)) and q.distance_to(Vector2(float(b.x), float(b.z))) < float(btype(b).radius) + REGROW_VILLAGE_R:
			return true
	if not paths.is_empty():
		var c := path_cell(q.x, q.y)
		for dx in range(-REGROW_PATH_CELLS, REGROW_PATH_CELLS + 1):
			for dz in range(-REGROW_PATH_CELLS, REGROW_PATH_CELLS + 1):
				if paths.has(c + Vector2i(dx, dz)):
					return true
	return walled_in(q)


## Liegt q innerhalb eines geschlossenen Rings aus Mauern und Toren (oder auf der Mauer)? Raster wird nur neu gefüllt,
## wenn sich eine Mauer ändert: Von außen her flutet die Fläche; was die Flut nicht erreicht, ist umschlossen.
func walled_in(q: Vector2) -> bool:
	var key: Array = []
	for w in buildings:
		if is_wall(str(w.type)):
			key.append_array([int(w.id), roundi(float(w.x) * 100.0), roundi(float(w.z) * 100.0), int(w.rot)])
	if key.is_empty():
		return false
	var k := hash(key)
	if k != _ring_key or _ring_out.is_empty():
		_ring_key = k
		_fill_ring()
	var ix := floori((q.x - _ring_lo.x) / RING_CELL)
	var iz := floori((q.y - _ring_lo.y) / RING_CELL)
	if ix < 0 or iz < 0 or ix >= _ring_nx or iz >= _ring_nz:
		return false
	return _ring_out[iz * _ring_nx + ix] != 1


## Raster über den Mauern (mit Rand): 0 = noch offen, 1 = von außen erreicht, 2 = Mauer.
func _fill_ring() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for w in buildings:
		if is_wall(str(w.type)):
			for e in wall_ends(str(w.type), float(w.x), float(w.z), int(w.rot)):
				lo = Vector2(minf(lo.x, e.x), minf(lo.y, e.y))
				hi = Vector2(maxf(hi.x, e.x), maxf(hi.y, e.y))
	_ring_lo = lo - Vector2.ONE * 4.0
	_ring_nx = ceili((hi.x - lo.x + 8.0) / RING_CELL)
	_ring_nz = ceili((hi.y - lo.y + 8.0) / RING_CELL)
	var nx := _ring_nx
	_ring_out = PackedByteArray()
	_ring_out.resize(nx * _ring_nz)
	_ring_out.fill(0)
	for w in buildings:
		if not is_wall(str(w.type)):
			continue
		var e := wall_ends(str(w.type), float(w.x), float(w.z), int(w.rot))
		# Breit genug, dass die Flut nicht schräg durch eine Mauer sickert; schmal genug, dass eine fehlende 4-m-Lücke offen bleibt.
		var reach := wall_thick(str(w.type)) * 0.5 + RING_CELL * 0.75
		var a := Vector2(minf(e[0].x, e[1].x), minf(e[0].y, e[1].y)) - Vector2.ONE * reach - _ring_lo
		var b := Vector2(maxf(e[0].x, e[1].x), maxf(e[0].y, e[1].y)) + Vector2.ONE * reach - _ring_lo
		for iz in range(maxi(0, floori(a.y / RING_CELL)), mini(_ring_nz, floori(b.y / RING_CELL) + 1)):
			for ix in range(maxi(0, floori(a.x / RING_CELL)), mini(nx, floori(b.x / RING_CELL) + 1)):
				var c := _ring_lo + Vector2((ix + 0.5) * RING_CELL, (iz + 0.5) * RING_CELL)
				if _seg_point(e[0], e[1], c) < reach:
					_ring_out[iz * nx + ix] = 2
	var todo: Array[int] = []
	for ix in nx:
		for at in [ix, (_ring_nz - 1) * nx + ix]:
			if _ring_out[at] == 0:
				_ring_out[at] = 1
				todo.append(at)
	for iz in _ring_nz:
		for at in [iz * nx, iz * nx + nx - 1]:
			if _ring_out[at] == 0:
				_ring_out[at] = 1
				todo.append(at)
	while not todo.is_empty():
		var at: int = todo.pop_back()
		var x := at % nx
		var z := at / nx
		if x > 0 and _ring_out[at - 1] == 0:
			_ring_out[at - 1] = 1
			todo.append(at - 1)
		if x < nx - 1 and _ring_out[at + 1] == 0:
			_ring_out[at + 1] = 1
			todo.append(at + 1)
		if z > 0 and _ring_out[at - nx] == 0:
			_ring_out[at - nx] = 1
			todo.append(at - nx)
		if z < _ring_nz - 1 and _ring_out[at + nx] == 0:
			_ring_out[at + nx] = 1
			todo.append(at + nx)


## Ist die Stelle einer leeren Quelle frei genug, dass sie nachwachsen darf (und liegt sie in der Wildnis)?
## Darf die Quelle hier nachwachsen? in_village: auch in der Dorf-Zone (am Sägewerk), nur nicht unter Gebautem.
func regrow_free(nd: Dictionary, in_village := false) -> bool:
	var q := Vector2(float(nd.x), float(nd.z))
	if not in_village and village_zone(q):
		return false
	var r := float(cfg.nodes[nd.kind].radius)
	for b in buildings:
		var room := wall_thick(str(b.type)) * 0.5 if is_wall(str(b.type)) else float(btype(b).radius)
		if _gap_to(str(b.type), float(b.x), float(b.z), int(b.rot), q) < room + r:
			return false
	for dc in decor:
		var spec: Dictionary = cfg.decor.get(str(dc.type), {})
		if q.distance_to(Vector2(float(dc.x), float(dc.z))) < float(spec.get("r", 0.5)) + r * 0.6:
			return false
	return not paths.has(path_cell(q.x, q.y))


# --- Zeit -------------------------------------------------------------------------

func step() -> void:
	rev += 1
	if journal != null:
		journal.append(["s"])
	if phase != "run":
		return
	tick += 1
	for b in buildings:
		if upgrading(b) > 0 and tick >= upgrading(b):
			b.ut = 0
			b.lvl = mini(level(b) + 1, max_level(str(b.type)))
			event.emit("upgraded", {"b": int(b.id), "p": int(b.p), "lvl": int(b.lvl)})
	for b in buildings:
		if int(b.queue) > 0:
			b.train = int(b.train) - 1
			if int(b.train) <= 0:
				b.queue = int(b.queue) - 1
				b.train = int(cfg.islander.train_ticks) if int(b.queue) > 0 else 0
				var isl := _add_islander(int(b.p), b)
				isl.x = float(b.x)
				isl.z = float(b.z) + float(btype(b).radius) * 0.9
				event.emit("born", {"isl": int(isl.id), "p": int(b.p)})
	for isl in islanders:
		_step_islander(isl)
	for c in camps:
		_step_camp(c)
	if fight == "alle" and tick % int(_combat().get("plunder_every", 100)) == 0:
		_plunder()
	if tick % FOG_EVERY == 0:
		for p in players.size():
			_scout(p)
	if tick % REGROW_EVERY == 0:
		_regrow()
	var every := int((cfg.get("stock", {}) as Dictionary).get("upkeep_every", 0))
	if every > 0 and tick % every == 0:
		_upkeep()
	_towers_shoot()
	if winner < 0 and goal != "frei":
		var w := _goal_winner()
		if w >= 0:
			winner = w
			event.emit("won", {"p": w, "goal": goal})
	for p in players.size():
		if has_offer(p) and (tick >= int(players[p].offer[2]) or int(players[p].res[int(players[p].offer[0])]) < trade_lot()):
			_end_offer(p)


func _step_islander(isl: Dictionary) -> void:
	match str(isl.task):
		"idle":
			if bool(players[int(isl.p)].auto) and (tick + int(isl.id) * 23) % STROLL_TICKS == 0:
				_leisure(isl)
			_move(isl, Vector2(isl.hx, isl.hz), -1)
		"gather":
			_gather(isl)
		"craft":
			_craft(isl)
		"drill":
			_drill(isl)
		"guard":
			var spot := _guard_place(isl)
			var far := _move(isl, spot, -1)
			isl.st = "go" if far > 0.15 else "idle"
			_heal(isl)
		"build":
			var b := building(int(isl.t))
			if b.is_empty() or bool(b.done):
				_after_build(isl)
				return
			if _move(isl, Vector2(b.x, b.z), int(b.id)) <= float(btype(b).radius) + REACH:
				isl.st = "work"
				b.work = int(b.work) - 1
				if int(b.work) <= 0:
					b.done = true
					_builder_bonus(b)
					event.emit("built", {"b": int(b.id), "p": int(b.p)})
					_after_build(isl)
			else:
				isl.st = "go"


## Feierabend: Der freie Bewohner geht zu einem Treffpunkt seines Dorfs (Hütte, Lager, Brunnen, Bank, Feuer) und
## bleibt dort, bis er wieder wechselt. Ohne Zufall: Platz und Seite folgen aus Nummer und Uhr.
func _leisure(isl: Dictionary) -> void:
	var p := int(isl.p)
	var spots: Array = []
	for b in buildings:
		if int(b.p) == p and bool(b.done) and (btype(b).has("beds") or bool(btype(b).get("store", false))):
			spots.append([Vector2(b.x, b.z), float(btype(b).radius) + 1.3])
	for d in decor:
		if int(d.p) == p and decor_len(str(d.type)) <= 0.0:
			spots.append([Vector2(d.x, d.z), float(decor_spec(str(d.type)).get("r", 1.0)) + 0.9])
	if spots.is_empty():
		return
	var id := int(isl.id)
	var turn := (tick + id * 23) / STROLL_TICKS
	var pick: Array = spots[posmod(id * 7 + turn * (3 + id % 4), spots.size())]
	for k in RING.size():
		var at: Vector2 = (pick[0] as Vector2) + (RING[posmod(id * 5 + turn + k, RING.size())] as Vector2) * float(pick[1])
		var free := true
		for b in buildings:
			if at.distance_to(Vector2(b.x, b.z)) < float(btype(b).radius) + 0.4:
				free = false
				break
		if free:
			isl.hx = at.x
			isl.hz = at.y
			return


## Schmieden: Der Schmied nimmt Erz und Holz aus dem Vorrat und macht daraus eine Waffe. Fehlt etwas, wartet er.
func _craft(isl: Dictionary) -> void:
	var b := building(int(isl.t))
	if not crafts(b):
		_idle(isl)
		return
	if _move(isl, Vector2(b.x, b.z), int(b.id)) > float(btype(b).radius) + REACH:
		isl.st = "go"
		return
	var p := int(isl.p)
	if int(isl.w) == 0:
		var cost := craft_cost(b)
		if not Res.covers(players[p].res, cost):
			isl.st = "wait"
			return
		_pay(p, cost)
	isl.st = "work"
	isl.w = int(isl.w) + 1
	if int(isl.w) > maxi(1, roundi(float(btype(b).craft.ticks) * float(people_trait(p, "craft", 1.0)) * speed_of(p, "craft"))):
		isl.w = 0
		players[p].arms = arms(p) + 1
		event.emit("forged", {"p": p, "b": int(b.id)})


## Wie weit die Ausbildungen an diesem Gebäude sind (je 0..1, die weiteste zuerst): am Dorfplatz die Neuen in der
## Warteschlange, an der Kaserne die Rekruten (wer noch hingeht, steht bei 0). Nur Anzeige.
func training(b: Dictionary) -> Array:
	var out: Array = []
	if b.is_empty():
		return out
	if int(b.get("queue", 0)) > 0:
		var full := maxf(1.0, float(cfg.islander.train_ticks))
		out.append(clampf(1.0 - float(b.train) / full, 0.0, 1.0))
		for k in int(b.queue) - 1:
			out.append(0.0)
	for isl in islanders:
		if str(isl.task) == "drill" and int(isl.t) == int(b.id):
			var need := maxi(1, roundi(float(unit_of(isl).drill) * speed_of(int(isl.p), "drill")))
			out.append(clampf(float(isl.w) / float(need), 0.0, 1.0) if str(isl.st) == "work" else 0.0)
	out.sort()
	out.reverse()
	return out


## Ausbildung: zur Kaserne gehen, üben, dann ist der Insulaner Wächter.
func _drill(isl: Dictionary) -> void:
	var b := building(int(isl.t))
	var p := int(isl.p)
	if b.is_empty():
		players[p].arms = arms(p) + int(unit_of(isl).arms)
		_idle(isl)
		isl.kind = ""
		return
	if _move(isl, Vector2(b.x, b.z), int(b.id)) > float(btype(b).radius) + REACH:
		isl.st = "go"
		return
	isl.st = "work"
	isl.w = int(isl.w) + 1
	if int(isl.w) >= maxi(1, roundi(float(unit_of(isl).drill) * speed_of(p, "drill"))):
		isl.task = "guard"
		isl.tk = ""
		isl.t = -1
		isl.st = "go"
		isl.w = 0
		event.emit("guard", {"isl": int(isl.id), "p": p})


## Nach dem Bauen: Acker und Pferch bewirtschaftet der Erbauer gleich selbst, sonst zur nächsten eigenen Baustelle.
func _after_build(isl: Dictionary) -> void:
	var was := building(int(isl.t))
	if not was.is_empty() and source_alive("b", int(was.id)) and workers_at("b", int(was.id)) <= slots_at("b", int(was.id)):
		isl.task = "gather"
		isl.st = "go"
		isl.w = 0
		return
	var best := {}
	var best_d := 1e9
	for b in buildings:
		if int(b.p) == int(isl.p) and not bool(b.done) and workers_at("b", int(b.id)) < slots_at("b", int(b.id)):
			var d := Vector2(b.x, b.z).distance_to(Vector2(isl.x, isl.z))
			if d < best_d:
				best_d = d
				best = b
	if best.is_empty():
		_idle(isl)
	else:
		isl.task = "build"
		isl.t = int(best.id)
		isl.st = "go"


func _gather(isl: Dictionary) -> void:
	var tk := str(isl.tk)
	var t := int(isl.t)
	match str(isl.st):
		"go":
			if not source_alive(tk, t):
				_retarget(isl)
				return
			if _move(isl, target_pos(tk, t), t if tk == "b" else -1) <= target_radius(tk, t) + REACH:
				isl.st = "work"
				isl.w = 0
		"work":
			if not source_alive(tk, t):
				_retarget(isl)
				return
			isl.w = int(isl.w) + 1
			var spec := source_spec(tk, t)
			if int(isl.w) >= work_ticks(int(isl.p), spec, target_pos(tk, t)):
				isl.w = 0
				isl.res = Res.KEYS.find(str(spec.res))
				isl.n = int(isl.n) + 1
				if tk == "n":
					nodes[t].left = int(nodes[t].left) - 1
					if int(nodes[t].left) <= 0:
						empty_source(t)
						event.emit("gone", {"node": t})
				if int(isl.n) >= carry(int(isl.p)) or not source_alive(tk, t):
					isl.st = "back"
		"back":
			var store := _nearest_store(isl)
			if store.is_empty():
				return
			if _move(isl, Vector2(store.x, store.z), int(store.id)) <= float(btype(store).radius) + REACH:
				var p := int(isl.p)
				if int(isl.n) > 0:
					# Lagerplatz (stock_cap): Was nicht mehr hineinpasst, verdirbt.
					var got := int(isl.n) + _bonus_yield(p, int(isl.n))
					var room := maxi(0, stock_cap(p, int(isl.res)) - int(players[p].res[int(isl.res)]))
					players[p].res[int(isl.res)] = int(players[p].res[int(isl.res)]) + mini(got, room)
					event.emit("stored", {"p": p, "res": int(isl.res), "n": int(isl.n), "x": float(isl.x), "z": float(isl.z), "full": got > room})
				isl.n = 0
				isl.res = -1
				if bool(isl.quit):
					_idle(isl)
				elif source_alive(tk, t):
					isl.st = "go"
				else:
					_retarget(isl)


## Quelle erschöpft: zur nächsten gleichen Quelle in der Nähe, sonst (nach dem Abliefern) frei.
func _retarget(isl: Dictionary) -> void:
	var found := -1
	if str(isl.tk) == "n" and int(isl.t) >= 0:
		var old: Dictionary = nodes[int(isl.t)]
		var at := Vector2(old.x, old.z)
		found = nearest_source(str(old.kind), PackedVector2Array([at]), float(cfg.islander.seek))
	if found >= 0:
		isl.t = found
		isl.w = 0
		isl.st = "back" if int(isl.n) >= carry(int(isl.p)) else "go"
	elif int(isl.n) > 0:
		isl.quit = true
		isl.st = "back"
	else:
		_idle(isl)


func _nearest_store(isl: Dictionary) -> Dictionary:
	var best := {}
	var best_d := 1e9
	for b in buildings:
		if int(b.p) == int(isl.p) and bool(b.done) and bool(btype(b).get("store", false)):
			# Kornspeicher nehmen nur Getreide und Wolle an.
			var only: Array = btype(b).get("store_only", [])
			if not only.is_empty() and (int(isl.res) < 0 or not only.has(Res.KEYS[int(isl.res)])):
				continue
			var d := Vector2(b.x, b.z).distance_to(Vector2(isl.x, isl.z))
			if d < best_d:
				best_d = d
				best = b
	return best


## Liegt ein Zielpunkt in einem Gebäude (außer dem Zielgebäude), gilt der nächste Punkt knapp vor dessen Rand. Sonst
## liefe die Figur ewig um das Haus herum und zappelte am Rand hin und her (Mattis 25.12.2026).
func _outside(to: Vector2, skip: int) -> Vector2:
	_near_sync()
	for pass_no in 3:
		var moved := false
		var near := _near(to)
		var k := 0
		while k < near.size():
			var j := near[k]
			k += 1
			var b: Dictionary = buildings[j]
			var sh := _shape(b.type)
			if sh[1] or int(b.id) == skip:
				continue
			var r: float = float(sh[0]) * 0.9 + OUTSIDE_GAP
			var c := Vector2(b.x, b.z)
			var off := to - c
			var ln := off.length()
			if ln < r:
				# Mitten im Haus: deterministisch nach Süden hinaus.
				to = c + (off / ln if ln > 0.001 else Vector2(0, 1)) * r
				moved = true
				# Neuer Ort: mit den Gebäuden dort weiter, die in der Reihe noch kommen.
				near = _near(to)
				k = near.bsearch(j, false)
		if not moved:
			break
	return to


## Ein Schritt auf das Ziel zu, um Gebäude herum (außer dem Zielgebäude). Gibt den Abstand zum Ziel zurück.
## Figuren nehmen gelegte Wege mit Augenmaß (Mattis 25.12.2026): Eine Wegkachel in Reichweite (WAY_REACH m) wird
## angesteuert, wenn der Weg über sie höchstens WAY_DETOUR (Anteil der Strecke, höchstens WAY_DETOUR_MAX m) länger
## ist; der Rest ab dort zählt mit WAY_PULL (Weg ist bequemer). Sonst geht die Figur direkt quer. Nur die 5×5 Kacheln
## um die Figur, feste Reihenfolge: gleich auf allen Rechnern.
const WAY_REACH := 7.0
const WAY_DETOUR := 0.2
const WAY_DETOUR_MAX := 4.0
const WAY_PULL := 0.85


func _way_aim(at: Vector2, to: Vector2) -> Vector2:
	if paths.is_empty():
		return to
	var d := at.distance_to(to)
	if d < PATH_CELL:
		return to
	var here := path_cell(at.x, at.y)
	var best := d
	var aim := to
	var cap := minf(d * WAY_DETOUR, WAY_DETOUR_MAX)
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var c := here + Vector2i(dx, dz)
			if c == here or not paths.has(c):
				continue
			var m := path_mid(c)
			var a := at.distance_to(m)
			var b := m.distance_to(to)
			if a > WAY_REACH or b > d - 0.5 or a + b - d > cap:
				continue
			var score := a + b * WAY_PULL
			if score < best - 0.001:
				best = score
				aim = m
	return aim


func _move(isl: Dictionary, to: Vector2, skip: int) -> float:
	var at := Vector2(isl.x, isl.z)
	to = _outside(to, skip)
	var d := at.distance_to(to)
	if d < 0.05:
		return d
	var pace := float(cfg.islander.speed) / TICKS_PER_SECOND
	if str(isl.get("task", "")) == "guard":
		pace *= float(people_trait(int(isl.p), "guard_speed", 1.0)) * unit_speed(isl)
	if bool(isl.get("hero", false)) and str(hero_power(int(isl.p)).get("art", "")) == "tempo_sicht":
		pace *= 1.0 + float(hero_power(int(isl.p)).wert)
	if weather_art() in ["regen", "sturm"]:
		pace *= float(_sky().get("rain_speed", 1.0))
	if not paths.is_empty():
		var road: Dictionary = paths.get(path_cell(at.x, at.y), {})
		if not road.is_empty():
			pace *= float(decor_spec(str(road.art)).get("speed", 1.0))
	var aim := to
	var own := int(isl.get("p", -1))
	if own >= 0:
		aim = _gate_via(own, at, to, isl)
		if aim == to and str(isl.get("task", "")) != "guard":
			aim = _way_aim(at, to)
	var da := maxf(at.distance_to(aim), 0.001)
	pace = minf(pace, da)
	var dir := (aim - at) / da
	at += dir * pace
	var near := _near(at)
	var k := 0
	while k < near.size():
		var j := near[k]
		k += 1
		var b: Dictionary = buildings[j]
		var sh := _shape(b.type)
		if not sh[1]:
			# Grob vorab mit Rand; das genaue Maß unten entscheidet.
			var rr: float = float(sh[0]) * 0.9 + 0.01
			if absf(at.x - float(b.x)) > rr or absf(at.y - float(b.z)) > rr:
				continue
		if int(b.id) == skip:
			continue
		if sh[1]:
			# Mauer: Kapsel um die Mittellinie; Baustellen sperren nicht, das eigene Tor auch nicht.
			if not bool(b.done) or (own == int(b.p) and is_gate(b)):
				continue
			var e := wall_ends(str(b.type), float(b.x), float(b.z), int(b.rot))
			var q := Geometry2D.get_closest_point_to_segment(at, e[0], e[1])
			var wr := wall_thick(str(b.type)) * 0.5 + 0.35
			var wo := at - q
			var wl := wo.length()
			if wl < wr:
				var along: Vector2 = ((e[1] as Vector2) - (e[0] as Vector2)).normalized()
				if wl < 0.001:
					wo = Vector2(-along.y, along.x)
					if wo.dot(dir) > 0.0:
						wo = -wo
					wl = 1.0
				var slide := along if along.dot(dir) >= 0.0 else -along
				at = q + wo / wl * wr + slide * pace * 0.6
				near = _near(at)
				k = near.bsearch(j, false)
				if own < 0:
					isl["hit"] = int(b.id)
			continue
		var c := Vector2(b.x, b.z)
		var r: float = float(sh[0]) * 0.9
		var off := at - c
		var ln := off.length()
		if ln < r:
			if ln < 0.001:
				off = Vector2(dir.y, -dir.x)
				ln = 1.0
			# Am Rand entlang weiter: radial hinaus und ein Stück quer zur Laufrichtung.
			var side := Vector2(-off.y, off.x) / ln
			if side.dot(dir) < 0.0:
				side = -side
			at = c + off / ln * r + side * pace * 0.6
			near = _near(at)
			k = near.bsearch(j, false)
	for pt in patches:
		if str(pt.kind) != "teich":
			continue
		var pc := Vector2(pt.x, pt.z)
		var pr := float(pt.r) * POND_WATER + 0.4
		var po := at - pc
		var pl := po.length()
		if pl < pr:
			if pl < 0.001:
				po = Vector2(dir.y, -dir.x)
				pl = 1.0
			# Am Ufer entlang, wie um ein Haus.
			var ps := Vector2(-po.y, po.x) / pl
			if ps.dot(dir) < 0.0:
				ps = -ps
			at = pc + po / pl * pr + ps * pace * 0.6
	if _coast > 0.0:
		# Am Strand entlang, wie am Teichufer: nie ins Meer. Zurück entlang des Gefälles zum Land, dazu ein Stück quer.
		var sh := shore(at.x, at.y) - 0.6
		if sh < 0.0:
			var e := 0.4
			var gr := Vector2(shore(at.x + e, at.y) - shore(at.x - e, at.y), shore(at.x, at.y + e) - shore(at.x, at.y - e))
			if gr.length() < 0.0001:
				gr = -at
			gr = gr.normalized()
			var cs := Vector2(-gr.y, gr.x)
			if cs.dot(dir) < 0.0:
				cs = -cs
			at += gr * (-sh) + cs * pace * 0.6
			if shore(at.x, at.y) < 0.3:
				at = Vector2(isl.x, isl.z)
	isl.x = at.x
	isl.z = at.y
	return at.distance_to(to)


# --- Himmel -----------------------------------------------------------------------

func _sky() -> Dictionary:
	return cfg.get("sky", {})


func _day_len() -> float:
	return float(_sky().get("day_seconds", 600.0)) + float(_sky().get("night_seconds", 90.0))


## Sekunden seit dem Morgen für eine Uhrzeit (der Tag dauert day_seconds, die Nacht night_seconds).
func _sky_seconds_of(h: float) -> float:
	var s := _sky()
	var dawn := float(s.get("dawn", 6.0))
	var dusk := float(s.get("dusk", 21.0))
	var day := float(s.get("day_seconds", 600.0))
	var night := float(s.get("night_seconds", 90.0))
	if h >= dawn and h < dusk:
		return (h - dawn) / (dusk - dawn) * day
	return day + fposmod(h - dusk, 24.0) / (24.0 - dusk + dawn) * night


## Uhrzeit jetzt (0 bis 24).
func hour() -> float:
	var s := _sky()
	var dawn := float(s.get("dawn", 6.0))
	var dusk := float(s.get("dusk", 21.0))
	var day := float(s.get("day_seconds", 600.0))
	var night := float(s.get("night_seconds", 90.0))
	var t := fposmod(sky0 + tick / float(TICKS_PER_SECOND), day + night)
	if t < day:
		return dawn + t / day * (dusk - dawn)
	return fposmod(dusk + (t - day) / night * (24.0 - dusk + dawn), 24.0)


## Uhr stellen (Spielstand der Ansicht, Bilder): ab jetzt ist es h Uhr.
func set_hour(h: float) -> void:
	sky0 = fposmod(_sky_seconds_of(clampf(h, 0.0, 23.99)) - tick / float(TICKS_PER_SECOND), _day_len())


func is_night() -> bool:
	var h := hour()
	return h < float(_sky().get("dawn", 6.0)) or h >= float(_sky().get("dusk", 21.0))


## Wetterfolge dieser Partie: [[Art, Stärke, Sekunden], …]. Der erste Abschnitt bleibt der aus dorf.json (die Partie
## beginnt bei gutem Wetter); die übrigen werden gemischt.
func weather_plan() -> Array:
	var base: Array = _sky().get("weather", [])
	if _wx_n == base.size() and _wx_seed == seed_value and _wx_mix == wx_seeded:
		return _wx_plan
	_wx_n = base.size()
	_wx_seed = seed_value
	_wx_mix = wx_seeded
	_wx_art_tick = -1
	_wx_plan = []
	for w in base:
		_wx_plan.append([str(w[0]), float(w[1]), float(w[2])])
	if not wx_seeded or _wx_plan.size() < 2:
		return _wx_plan
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("wetter:%d" % seed_value)  # i18n: aus
	for i in range(_wx_plan.size() - 1, 1, -1):
		var j := rng.randi_range(1, i)
		var tmp = _wx_plan[i]
		_wx_plan[i] = _wx_plan[j]
		_wx_plan[j] = tmp
	for w in _wx_plan:
		w[2] = roundf(float(w[2]) * rng.randf_range(1.0 - WX_LEN_JITTER, 1.0 + WX_LEN_JITTER))
		if str(w[0]) != "klar":
			w[1] = snappedf(clampf(float(w[1]) + rng.randf_range(-WX_STRENGTH_JITTER, WX_STRENGTH_JITTER), 0.2, 1.0), 0.01)
	return _wx_plan


## Wo die Partie in der Folge beginnt: irgendwo in der ersten Hälfte des ersten (klaren) Abschnitts.
func _wx_start() -> float:
	var plan := weather_plan()
	if plan.is_empty() or not wx_seeded:
		return 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("wetterstart:%d" % seed_value)  # i18n: aus
	return roundf(rng.randf_range(0.0, float(plan[0][2]) * 0.5))


## Wetter jetzt: [Art, Stärke, Sekunden bis zum Wechsel, Nummer in der Folge].
func weather_now() -> Array:
	var list: Array = weather_plan()
	if list.is_empty():
		return ["klar", 1.0, 1e9, 0]
	var total := 0.0
	for w in list:
		total += float(w[2])
	var t := fposmod(wx0 + tick / float(TICKS_PER_SECOND), total)
	for k in list.size():
		var len := float(list[k][2])
		if t < len:
			return [str(list[k][0]), float(list[k][1]), len - t, k]
		t -= len
	return [str(list[-1][0]), float(list[-1][1]), 0.0, list.size() - 1]


func weather_art() -> String:
	if weather_plan().is_empty():
		return "klar"
	if _wx_art_tick != tick or _wx_art_wx0 != wx0:
		_wx_art = str(weather_now()[0])
		_wx_art_tick = tick
		_wx_art_wx0 = wx0
	return _wx_art


## Wetter stellen: Abschnitt k der Folge, noch left Sekunden.
func set_weather(k: int, left: float) -> void:
	var list: Array = weather_plan()
	if list.is_empty():
		return
	k = posmod(k, list.size())
	var before := 0.0
	var total := 0.0
	for i in list.size():
		if i < k:
			before += float(list[i][2])
		total += float(list[i][2])
	var into := clampf(float(list[k][2]) - left, 0.0, float(list[k][2]) - 0.01)
	wx0 = fposmod(before + into - tick / float(TICKS_PER_SECOND), total)


# --- Völker -----------------------------------------------------------------------

## Leichte Vorteile je Volk (`traits` in data/dorf.json): Waldläufer fällen schneller, Bergvolk bricht Erz und schmiedet
## schneller, Handelsliga trägt eins mehr, Seefahrerbund sieht weiter und marschiert schneller. Fehlt ein Wert: 1 bzw. 0.
func people_trait(p: int, key: String, fallback):
	if p < 0 or p >= players.size():
		return fallback
	var t: Dictionary = (cfg.get("traits", {}) as Dictionary).get(str(players[p].people), {})
	return t.get(key, fallback)


## Arbeitstakte an einer Quelle für diesen Spieler.
func work_ticks(p: int, spec: Dictionary, at := Vector2.INF) -> int:
	var f: Dictionary = people_trait(p, "work", {})
	var night := float(_sky().get("night_work", 1.0)) if is_night() else 1.0
	# Ein Brunnen in der Nähe: Es geht leichter von der Hand.
	var well := 1.0
	if at != Vector2.INF:
		_near_sync()
		for b in _boost_list:
			if int(b.p) == p and bool(b.done) and at.distance_to(Vector2(b.x, b.z)) <= float(btype(b).near):
				var bo: Dictionary = btype(b).get("boost", {})
				well = minf(well, float(bo.get("work", 1.0)) * float(bo.get(str(spec.get("res", "")), 1.0)))
	# Jägerhütte: Mit genug Wald in der Nähe geht die Jagd schneller.
	var wild := 1.0
	if spec.has("wild") and at != Vector2.INF:
		var w: Dictionary = spec.wild
		var n := 0
		for nd in nodes:
			if str(nd.kind) == "tree" and int(nd.left) > 0 and at.distance_to(Vector2(nd.x, nd.z)) <= float(w.r):
				n += 1
		if n >= int(w.trees):
			wild = float(w.f)
	return maxi(1, roundi(float(spec.ticks) * float(f.get(str(spec.get("res", "")), 1.0)) * night * well * wild * field_factor(spec, at) * (float((cfg.get("stock", {}) as Dictionary).get("hungry", 1.0)) if hungry(p) else 1.0)))


## Feld-Bonus (Kern 6): Ein Gebäude, das eine Ware herstellt (Acker, Pferch, Jägerhütte, Göpel), arbeitet auf der
## passenden Landschaft schneller – Getreide in der Kornaue, Wolle auf der Heide (field_bonus in data/dorf.json: Ware →
## Landschaft, f = Faktor auf die Arbeitstakte). Quellen (Bäume, Felsen …) zählen nicht. Hängt nur an Lage und Daten.
func field_factor(spec: Dictionary, at: Vector2) -> float:
	var fb: Dictionary = cfg.get("field_bonus", {})
	if fb.is_empty() or at == Vector2.INF or not spec.has("cost") or not spec.has("res"):
		return 1.0
	var want := str((fb.get("res", {}) as Dictionary).get(str(spec.res), ""))
	if want == "" or biome_at(at.x, at.y) != want:
		return 1.0
	return float(fb.get("f", 1.0))


## Landschaft, auf der ein Gebäudetyp den Feld-Bonus bekommt ("" = keine).
func field_biome(type: String) -> String:
	var spec = cfg.buildings.get(type)
	if not spec is Dictionary or not (spec as Dictionary).has("res"):
		return ""
	return str(((cfg.get("field_bonus", {}) as Dictionary).get("res", {}) as Dictionary).get(str(spec.res), ""))


## Feld-Bonus eines Gebäudetyps an einer Stelle in Prozent mehr Ware (0 = keiner), für die Anzeige.
func field_bonus_pct(type: String, at: Vector2) -> int:
	var spec = cfg.buildings.get(type)
	if not spec is Dictionary:
		return 0
	var f := field_factor(spec, at)
	return roundi((1.0 / f - 1.0) * 100.0) if f > 0.0 and f < 1.0 else 0


# --- Lager und Unterhalt (Kern 6, Balance Schritt 1) ----------------------------------------------------------

## Lagerplatz je Ware: Grundwert, je Ausbaustufe des Dorfplatzes mehr, dazu jedes fertige Lagergebäude je Stufe
## (stock in data/dorf.json; store_only begrenzt, welche Waren es aufnimmt). Gesammeltes darüber verdirbt beim Abliefern.
## Ohne stock in den Daten: kein Deckel.
func stock_cap(p: int, r: int) -> int:
	var st: Dictionary = cfg.get("stock", {})
	if st.is_empty():
		return 1 << 30
	var n := int(st.get("base", 0))
	var key: String = Res.KEYS[r]
	var per_type: Dictionary = st.get("store", {})
	for b in buildings:
		if int(b.p) != p or not bool(b.done):
			continue
		if str(b.type) == "dorfplatz":
			n += int(st.get("hall", 0)) * (level(b) - 1)
			continue
		var per := int(per_type.get(str(b.type), 0))
		if per > 0:
			var only: Array = btype(b).get("store_only", [])
			if only.is_empty() or only.has(key):
				n += per * level(b)
	return n


## Unterhalt: alle upkeep_every Takte isst das Dorf Getreide, eins je upkeep_per Bewohner (aufgerundet). Reicht es nicht,
## hungert es hunger_ticks lang: Die Arbeit dauert dann „hungry“-mal so lange.
func _upkeep() -> void:
	var st: Dictionary = cfg.stock
	var g := Res.KEYS.find("grain")
	for p in players.size():
		var need := ceili(float(pop(p)) / maxf(1.0, float(st.get("upkeep_per", 5))))
		if need <= 0:
			continue
		var take := mini(need, int(players[p].res[g]))
		players[p].res[g] = int(players[p].res[g]) - take
		if take < need:
			players[p].hg = tick + int(st.get("hunger_ticks", 600))
		event.emit("upkeep", {"p": p, "n": take, "short": need - take})


## Hungert das Dorf gerade (Unterhalt nicht bezahlt)?
func hungry(p: int) -> bool:
	return p >= 0 and p < players.size() and tick < int(players[p].get("hg", 0))


## Getreide, das das Dorf beim nächsten Unterhalt isst.
func upkeep_need(p: int) -> int:
	var st: Dictionary = cfg.get("stock", {})
	if int(st.get("upkeep_every", 0)) <= 0:
		return 0
	return ceili(float(pop(p)) / maxf(1.0, float(st.get("upkeep_per", 5))))


## Wie viel ein Bewohner auf einmal trägt.
func carry(p: int) -> int:
	return int(cfg.islander.carry) + int(people_trait(p, "carry", 0))


# --- Siegziel ---------------------------------------------------------------------

## Schwellen, die man vor der Partie wählen kann (leer: das Ziel hat keine).
func goal_choices(name: String) -> Array:
	var out: Array = []
	for v in ((cfg.get("goals", {}) as Dictionary).get(name, {}) as Dictionary).get("choices", []):
		out.append(int(v))
	return out


func _set_goal(name: String, value: int) -> void:
	goal = name if name in GOALS else "frei"
	if goal == "raeuber" and camps.is_empty():
		goal = "frei"
	var choices := goal_choices(goal)
	goal_n = 0
	if not choices.is_empty():
		var spec: Dictionary = cfg.goals[goal]
		goal_n = value if value in choices else int(spec.get("default", choices[0]))


## Wohlstand: alles im Vorrat zusammen.
func wealth(p: int) -> int:
	var n := 0
	for r in players[p].res:
		n += int(r)
	return n


## Wie weit ein Spieler beim Ziel ist (für die Anzeige): [jetzt, Ziel].
func goal_progress(p: int) -> Array:
	match goal:
		"dorf":
			return [pop(p), goal_n]
		"reich":
			return [wealth(p), goal_n]
		"wahrzeichen":
			for b in buildings:
				if int(b.p) == p and str(b.type) == "wahrzeichen":
					var full := int(cfg.buildings.wahrzeichen.work)
					return [full - int(b.work), full]
			return [0, int(cfg.buildings.wahrzeichen.work)]
		"raeuber":
			var mine := 0
			for c in camps:
				if int(c.get("by", -1)) == p:
					mine += 1
			return [mine, camps.size()]
	return [0, 0]


## Wer das Ziel gerade erreicht hat (-1: noch niemand). Gleichstand: der kleinere Platz.
func _goal_winner() -> int:
	match goal:
		"wahrzeichen":
			for p in players.size():
				for b in buildings:
					if int(b.p) == p and str(b.type) == "wahrzeichen" and bool(b.done):
						return p
		"dorf":
			for p in players.size():
				if pop(p) >= goal_n:
					return p
		"reich":
			for p in players.size():
				if wealth(p) >= goal_n:
					return p
		"raeuber":
			var count: Array = []
			count.resize(players.size())
			count.fill(0)
			for c in camps:
				if not bool(c.gone):
					return -1
				if int(c.get("by", -1)) >= 0:
					count[int(c.by)] += 1
			var best := 0
			for p in players.size():
				if int(count[p]) > int(count[best]):
					best = p
			return best
	return -1


# --- Nebel ------------------------------------------------------------------------

func _reset_fog() -> void:
	fog_n = int(ceil(half * 2.0 / FOG_CELL))
	seen = []
	seen_rev = []
	for p in players.size():
		var a := PackedByteArray()
		a.resize(fog_n * fog_n)
		seen.append(a)
		seen_rev.append(0)
		_reveal(p, players[p].start, float(cfg.map.clearing) * 1.35)


func fog_cell(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int(floor((x + half) / FOG_CELL)), 0, fog_n - 1), clampi(int(floor((z + half) / FOG_CELL)), 0, fog_n - 1))


## Hat der Spieler diese Stelle schon gesehen? (Ohne Nebel-Raster: ja.)
func explored(p: int, x: float, z: float) -> bool:
	if p < 0 or p >= seen.size():
		return true
	var c := fog_cell(x, z)
	return (seen[p] as PackedByteArray)[c.y * fog_n + c.x] != 0


## Wie weit man sieht (Meter): Bewohner, Wächter weiter, Gebäude um ihren Grundriss.
func sight_of(isl: Dictionary) -> float:
	var f: Dictionary = cfg.get("fog", {})
	var r := float(unit_of(isl).sight) if str(isl.task) == "guard" else float(f.get("islander", 10.0))
	# Der Anführer erkundet weiter als alle anderen (mit „Tempo und Sicht“ noch weiter, siehe unten).
	if bool(isl.get("hero", false)):
		r = maxf(r, float(f.get("hero", r)))
	if weather_art() == "nebel":
		r *= float(_sky().get("fog_sight", 1.0))
	if bool(isl.get("hero", false)) and hero_power(int(isl.p)).has("sicht"):
		r *= 1.0 + float(hero_power(int(isl.p)).sicht)
	return r * float(people_trait(int(isl.p), "sight", 1.0))


func _reveal(p: int, at: Vector2, r: float) -> void:
	var a: PackedByteArray = seen[p]
	var lo := fog_cell(at.x - r, at.y - r)
	var hi := fog_cell(at.x + r, at.y + r)
	var changed := false
	# Nur die noch verdeckten Zellen ansehen: find springt zur nächsten, meist ist längst alles offen.
	var last := hi.y * fog_n + hi.x
	var k := a.find(0, lo.y * fog_n + lo.x)
	while k >= 0 and k <= last:
		var i := k % fog_n
		if i < lo.x:
			k = a.find(0, k - i + lo.x)
			continue
		if i > hi.x:
			k = a.find(0, k - i + fog_n + lo.x)
			continue
		@warning_ignore("integer_division")
		var j := k / fog_n
		var mid := Vector2(-half + (i + 0.5) * FOG_CELL, -half + (j + 0.5) * FOG_CELL)
		if mid.distance_to(at) <= r + FOG_CELL * 0.5:
			a[k] = 1
			changed = true
		k = a.find(0, k + 1)
	if changed:
		seen[p] = a
		seen_rev[p] = int(seen_rev[p]) + 1


func _scout(p: int) -> void:
	for spot in sight_spots(p):
		_reveal(p, spot[0], float(spot[1]))


## Was das Volk gerade sieht: [Ort, Reichweite] je Bewohner und Gebäude (Türme weiter). Erkunden und die Anzeige
## „in Sicht“ benutzen dieselbe Liste.
func sight_spots(p: int) -> Array:
	var out: Array = []
	for isl in islanders:
		if int(isl.p) == p:
			out.append([Vector2(isl.x, isl.z), sight_of(isl)])
	# Das eigene Dorf liegt nie im Nebel: Jedes Gebäude (auch eine Baustelle) hält einen weiten Umkreis offen, der
	# Dorfplatz die ganze Lichtung. Nebel bleibt so nur über der Wildnis.
	var f: Dictionary = cfg.get("fog", {})
	var extra := float(f.get("building", 8.0))
	for b in buildings:
		if int(b.p) == p:
			var rr := float(btype(b).radius) + extra
			if str(b.type) == "dorfplatz":
				rr = maxf(rr, float(f.get("hall", 0.0)))
			if bool(b.done):
				rr = maxf(rr, float(btype(b).get("sight", 0.0)))
			out.append([Vector2(b.x, b.z), rr])
	return out


# --- Kampf ------------------------------------------------------------------------

const Held = preload("res://scripts/aufbau/inhalt/helden/held.gd")


func _combat() -> Dictionary:
	return cfg.get("combat", {})


## Der Anführer eines Volks ({} = keiner, etwa friedlich).
func hero_of(p: int) -> Dictionary:
	for isl in islanders:
		if int(isl.p) == p and bool(isl.get("hero", false)):
			return isl
	return {}


## Stärke des Anführers aus der Helden-Bibliothek ({} ohne Anführer).
func hero_power(p: int) -> Dictionary:
	if hero_of(p).is_empty():
		return {}
	return Held.staerke(str(players[p].people))


## Wächter eines Spielers am Lager (in Reichweite des Banners).
func _siege_squad(c: Dictionary, p: int) -> Array:
	return _siege_squad_of(c, p, guards(p))


## Alle, die gerade ein Lager belagern: Nummer der Figur -> Ort des Lagers. Für die Anzeige in jedem Bild: Die Wachen
## werden je Spieler einmal gesucht statt je Lager und Spieler.
func siege_fighters() -> Dictionary:
	var out := {}
	for p in players.size():
		var squad := guards(p)
		if squad.is_empty():
			continue
		for c in camps:
			for isl in _siege_squad_of(c, p, squad):
				out[int(isl.id)] = Vector2(c.x, c.z)
	return out


func _siege_squad_of(c: Dictionary, p: int, squad: Array) -> Array:
	if _besiegers_of(c, p, squad) == 0:
		return []
	var reach := float(cfg.bandits.siege_r) + float(cfg.guard.ring) + 3.0
	return squad.filter(func(isl): return Vector2(isl.x, isl.z).distance_to(Vector2(c.x, c.z)) <= reach + float(unit_of(isl).range))


func _home_guards(p: int) -> Array:
	return [] if bool(players[p].rally) else guards(p)


## Kraft einer Gruppe: Wächter 10, Anführer 15 (Werte unter combat); die Stärke des Anführers (Ansturm im Angriff, Panzerung in der
## Abwehr) wirkt auf alle in ihrem Umkreis. Gleichartige Stärken zählen nicht doppelt (je Volk ein Anführer).
func _power(squad: Array, art: String, outnumbered := false) -> int:
	var cb := _combat()
	var n := 0
	for isl in squad:
		var u := unit_of(isl)
		var base := float(cb.get("hero", 20)) if bool(isl.get("hero", false)) else float(u.atk if art == "ansturm" else u.arm)
		# Speerträger halten gegen eine Übermacht besonders gut dagegen.
		if outnumbered and not bool(isl.get("hero", false)):
			base *= 1.0 + float(u.vs_strong)
		var st := hero_power(int(isl.p))
		var hero := hero_of(int(isl.p))
		if str(st.get("art", "")) == art and not hero.is_empty() and Vector2(isl.x, isl.z).distance_to(Vector2(hero.x, hero.z)) <= float(st.radius) + 0.01:
			base *= 1.0 + float(st.wert)
		n += roundi(base)
	return n


## Lebenspunkte einer Einheit (Wächter: combat.guard_hp, Truppen: units; der Anführer verliert keine).
func max_hp(isl: Dictionary) -> int:
	return maxi(1, int(unit_of(isl).hp))


## Truppenarten, die die Kaserne ausbildet (Wächter zuerst).
func troop_kinds() -> Array:
	var out: Array = ["wache"]
	for k in (cfg.get("units", {}) as Dictionary).keys():
		if not out.has(k):
			out.append(k)
	return out


## Werte einer Truppenart: „wache“ aus combat/fog/guard, die anderen überschreiben das in units.
func unit_spec(kind: String) -> Dictionary:
	var cb := _combat()
	var u := {"hp": int(cb.get("guard_hp", 100)), "atk": int(cb.get("guard", 10)), "arm": int(cb.get("guard", 10)), "speed": 1.0,
		"sight": float((cfg.get("fog", {}) as Dictionary).get("guard", 14.0)), "range": 0.0, "arms": int(cfg.guard.arms),
		"drill": int(cfg.guard.drill_ticks), "cost": {}, "vs_strong": 0.0}
	u.merge((cfg.get("units", {}) as Dictionary).get(kind, {}), true)
	return u


func unit_of(isl: Dictionary) -> Dictionary:
	return unit_spec(str(isl.get("kind", "")))


## Nur das Tempo aus unit_of, ohne die ganze Tabelle zu bauen: Jede Wache fragt es in jedem Schritt.
func unit_speed(isl: Dictionary) -> float:
	return float(((cfg.get("units", {}) as Dictionary).get(str(isl.get("kind", "")), {}) as Dictionary).get("speed", 1.0))


## Räuber, die noch kämpfen: Ein angeschlagenes Lager schlägt schwächer zurück.
func camp_fighters(c: Dictionary) -> int:
	var per := maxi(1, int(cfg.bandits.hp_per_man))
	return clampi(ceili(float(c.hp) / per), 1, int(c.men))


## Gegenschlag des Lagers: trifft den angeschlagensten Wächter der Gruppe (nie den Anführer). Panzerung des Anführers
## mildert den Schlag; fällt die Lebenskraft auf null, gibt der Wächter auf und die Waffe ist verloren.
func _strike_back(c: Dictionary, p: int, squad: Array, fighters := -1) -> void:
	var target := {}
	# Zuerst trifft es die Nahkämpfer; Schützen auf Abstand erst, wenn niemand mehr vor ihnen steht.
	var melee := squad.any(func(i): return not bool(i.get("hero", false)) and float(unit_of(i).range) <= 0.0)
	for isl in squad:
		if bool(isl.get("hero", false)) or (melee and float(unit_of(isl).range) > 0.0):
			continue
		if target.is_empty() or int(isl.hp) < int(target.hp) or (int(isl.hp) == int(target.hp) and int(isl.id) < int(target.id)):
			target = isl
	if target.is_empty():
		return
	var cb := _combat()
	var base := float(cb.get("guard", 10))
	var armor := float(_power([target], "panzerung")) / base
	# Schwache Panzerung (Bogenschütze, Späher) heißt: Der Schlag trifft härter.
	var dmg := maxi(1, roundi((camp_fighters(c) if fighters < 0 else fighters) * float(cb.get("bandit_hit", 12)) / maxf(0.25, armor)))
	target.hp = int(target.hp) - dmg
	event.emit("guard_hit", {"p": p, "isl": int(target.id), "n": dmg})
	if int(target.hp) <= 0:
		_lose_guard(p, [target])


## Wächter außerhalb des Kampfs kommen langsam wieder zu Kräften.
func _heal(isl: Dictionary) -> void:
	var cb := _combat()
	if tick % maxi(1, int(cb.get("heal_every", 20))) != 0 or int(isl.hp) >= max_hp(isl):
		return
	for c in camps:
		if not bool(c.gone) and Vector2(isl.x, isl.z).distance_to(Vector2(c.x, c.z)) <= float(cfg.bandits.siege_r) + float(cfg.guard.ring) + 3.0:
			return
	# Heilerhaus in der Nähe: schneller wieder bei Kräften.
	var f := 1.0
	for b in buildings:
		if int(b.p) == int(isl.p) and bool(b.done) and btype(b).has("near") and Vector2(isl.x, isl.z).distance_to(Vector2(b.x, b.z)) <= float(btype(b).near):
			f = maxf(f, float((btype(b).get("boost", {}) as Dictionary).get("heal", 1.0)))
	isl.hp = mini(max_hp(isl), int(isl.hp) + roundi(float(cb.get("heal", 2)) * f))


## Ein Wächter (nie der Anführer) gibt auf und wird wieder ein freier Bewohner; die Waffe ist verloren.
func _lose_guard(p: int, squad: Array) -> void:
	for k in range(squad.size() - 1, -1, -1):
		var isl: Dictionary = squad[k]
		if not bool(isl.get("hero", false)):
			_idle(isl)
			isl.kind = ""
			isl.hp = max_hp(isl)
			event.emit("guard_lost", {"p": p, "isl": int(isl.id), "x": float(isl.x), "z": float(isl.z)})
			return


## Plündern (nur „alle“): Steht das Banner nah am Dorfplatz eines Nachbarn und sind die Angreifer stärker als seine
## Wächter zu Hause, wandern regelmäßig ein paar Waren vom größten Vorrat herüber; sonst fällt ein Angreifer zurück.
func _plunder() -> void:
	var cb := _combat()
	var reach := float(cb.get("plunder_r", 14.0))
	for p in players.size():
		var pl: Dictionary = players[p]
		if not bool(pl.rally):
			continue
		var flag := Vector2(pl.rx, pl.rz)
		for q in players.size():
			if q == p or flag.distance_to(players[q].start) > reach:
				continue
			var squad := guards(p).filter(func(isl): return Vector2(isl.x, isl.z).distance_to(flag) <= float(cfg.guard.ring) + 4.0)
			if squad.is_empty():
				continue
			var atk := _power(squad, "ansturm")
			var dfn := defense(q)
			if atk > dfn:
				var res: Array = players[q].res
				var best := _loot_pick(q)
				var got := mini(int(cb.get("plunder_take", 2)), int(res[best])) if best >= 0 else 0
				if got > 0:
					res[best] = int(res[best]) - got
					players[p].res[best] = int(players[p].res[best]) + got
					event.emit("plundered", {"p": p, "from": q, "res": best, "n": got})
			else:
				_lose_guard(p, squad)


## Zusatz aus dem Ertragsvorteil (set_bonus) für n heimgebrachte Stück: ganze Stück jetzt, der Rest wartet.
func _bonus_yield(p: int, n: int) -> int:
	var yb := int(players[p].get("yb", 0))
	if yb <= 0:
		return 0
	var acc := int(players[p].get("yr", 0)) + n * yb * 10
	players[p].yr = acc % 1000
	return acc / 1000


## Marktmeister: Ein Bau, der in seiner Nähe fertig wird, gibt einen Teil der Kosten zurück.
func _builder_bonus(b: Dictionary) -> void:
	var p := int(b.p)
	var st := hero_power(p)
	var hero := hero_of(p)
	if str(st.get("art", "")) != "baukosten" or hero.is_empty():
		return
	if Vector2(hero.x, hero.z).distance_to(Vector2(b.x, b.z)) > float(st.radius):
		return
	var cost := cost_of(str(b.type))
	var back := Res.empty()
	for r in Res.COUNT:
		back[r] = int(floor(int(cost[r]) * float(st.wert)))
		players[p].res[r] = int(players[p].res[r]) + int(back[r])
	event.emit("discount", {"p": p, "b": int(b.id), "res": back})


# --- Räuberlager -------------------------------------------------------------------

## Werte der Räuber für eine Stufe ({} = keine Räuber).
func bandit_level(level: String) -> Dictionary:
	var b: Dictionary = cfg.get("bandits", {})
	if b.is_empty() or not (b.get("levels", {}) as Dictionary).has(level):
		return {}
	var lv: Dictionary = b.levels[level]
	return {"camps": maxi(0, int(b.camps) + int(lv.get("camps", 0))), "men": maxi(2, int(b.men) + int(lv.get("men", 0))),
		"grow_men": maxi(2, int(b.grow_men) + int(lv.get("men", 0))), "take": maxi(1, int(b.take) + int(lv.get("take", 0))),
		"grow_take": maxi(1, int(b.grow_take) + int(lv.get("take", 0))),
		"every": maxi(100, roundi(float(b.raid_every) * float(lv.get("every", 1.0)))),
		"first": maxi(100, roundi(float(b.first_raid) * float(lv.get("every", 1.0))))}


## Lager weit weg von allen Dorfplätzen, auf ebenem freiem Boden, nicht im Teich. Eigener Zufall aus dem Startwert:
## Die übrige Welt bleibt dieselbe, ob mit oder ohne Räuber.
func _place_camps() -> void:
	camps = []
	var lv := bandit_level(wild)
	if lv.is_empty():
		return
	var b: Dictionary = cfg.bandits
	var r := float(b.r)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 53 + 11
	var guard := 0
	while camps.size() < int(lv.camps) and guard < 4000:
		guard += 1
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (play_r - r - 6.0)
		# Wird es eng, darf ein Lager etwas näher heran (nie näher als die halbe Weite).
		var keep := float(b.keep) * (1.0 - 0.5 * guard / 4000.0)
		if _near_start(at) < keep or in_pond(at.x, at.y, r + 1.0) or not _free_spot(at, r + 1.0):
			continue
		var ok := true
		for c in camps:
			if at.distance_to(Vector2(c.x, c.z)) < float(b.spacing):
				ok = false
		var lo := 1e9
		var hi := -1e9
		for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
			var hgt := height(at.x + o.x, at.y + o.y)
			lo = minf(lo, hgt)
			hi = maxf(hi, hgt)
		if not ok or hi - lo > MAX_SLOPE:
			continue
		var men := int(lv.men)
		camps.append({"id": camps.size(), "x": at.x, "z": at.y, "men": men, "hp": men * int(b.hp_per_man), "born": tick,
			"next": tick + int(lv.first) + camps.size() * 150, "raids": 0, "gone": false, "by": -1, "loot": Res.empty(),
			"pt": -1, "px": at.x, "pz": at.y, "pb": false, "pr": -1, "pn": 0, "pm": 0, "php": 0,
			"ro": 0, "wx": at.x, "wz": at.y, "wp": 0, "rn": tick + ROAM_GAP / 2 + camps.size() * 37, "rs": 0, "fl": false})


func camp(id: int) -> Dictionary:
	if id >= 0 and id < camps.size():
		return camps[id]
	return {}


## Liegt die Stelle in einem bewohnten Lager (mit Abstand pad)?
func in_camp(x: float, z: float, pad := 0.0) -> bool:
	for c in camps:
		if not bool(c.gone) and Vector2(x, z).distance_to(Vector2(c.x, c.z)) < float(cfg.bandits.r) + pad:
			return true
	return false


## Wie viele Räuber im Trupp gehen (einer bleibt immer am Feuer).
## Räuber im Trupp: je Raubzug verschieden groß (PARTY_VARY), sonst einer weniger, als das Lager hat.
func party_men(c: Dictionary) -> int:
	if int(c.get("pm", 0)) > 0:
		return int(c.pm)
	return maxi(1, int(c.men) - 1)


## Mattis 25.12.2026 (Räuber abwechslungsreicher): Abweichung der Truppgröße je Raubzug, der Reihe nach.
const PARTY_VARY := [0, 1, -1, 1, 0, -1]
## So nah (Meter, dazu die Schussweite) müssen Wächter oder Anführer an einen Trupp, um ihn unterwegs zu stellen.
const INTERCEPT_R := 3.5
const INTERCEPT_HOME := 16.0


## Wer einen Trupp unterwegs stellt: der Anführer und hingeschickte Wächter (mit Posten), alle Völker, nach Nummer.
## Am Dorf selbst (bis INTERCEPT_HOME) gilt weiter die Abwehr der Wächter zu Hause.
func _interceptors(c: Dictionary) -> Array:
	var at := Vector2(float(c.px), float(c.pz))
	var out: Array = []
	if int(c.pt) >= 0 and at.distance_to(players[int(c.pt)].start) <= INTERCEPT_HOME:
		return out
	for isl in islanders:
		if not bool(isl.get("hero", false)) and not (str(isl.task) == "guard" and bool(isl.get("post", false))):
			continue
		if Vector2(isl.x, isl.z).distance_to(at) <= INTERCEPT_R + float(unit_of(isl).range):
			out.append(isl)
	return out


## Ein Trupp unterwegs wird gestellt: Er bleibt stehen und kämpft; Wächter und Anführer zehren an ihm, er schlägt zurück.
## Fällt er, verliert das Lager die Männer, und die Beute geht an das Volk mit den meisten Kämpfern dort. true = gestellt.
func _intercept(c: Dictionary) -> bool:
	var squad := _interceptors(c)
	if squad.is_empty():
		return false
	var per := maxi(1, int(cfg.bandits.hp_per_man))
	if int(c.get("php", 0)) <= 0:
		c.php = party_men(c) * per
	var by_p := {}
	for isl in squad:
		by_p[int(isl.p)] = int(by_p.get(int(isl.p), 0)) + 1
	c.php = int(c.php) - maxi(1, _power(squad, "ansturm") / int(_combat().get("guard", 10)))
	if int(c.php) <= 0:
		var win := -1
		for q in by_p:
			if win < 0 or int(by_p[q]) > int(by_p[win]) or (int(by_p[q]) == int(by_p[win]) and int(q) < win):
				win = int(q)
		_break_party(c, win)
		return true
	if tick % int(_combat().get("strike_every", 40)) == 0:
		event.emit("camp_hit", {"camp": int(c.id), "party": true})
		for q in by_p:
			var mine: Array = squad.filter(func(i): return int(i.p) == int(q))
			_strike_back(c, int(q), mine, clampi(ceili(float(c.php) / per), 1, party_men(c)))
	return true


## Der Trupp unterwegs ist zerschlagen: Das Lager verliert die Männer, die Beute geht an win.
func _break_party(c: Dictionary, win: int) -> void:
	var per := maxi(1, int(cfg.bandits.hp_per_man))
	if int(c.pr) >= 0 and int(c.pn) > 0:
		players[win].res[int(c.pr)] = int(players[win].res[int(c.pr)]) + int(c.pn)
	var lost := party_men(c)
	c.men = maxi(1, int(c.men) - lost)
	c.hp = clampi(int(c.hp) - lost * per, per, int(c.men) * per)
	event.emit("raid_broken", {"camp": int(c.id), "p": win, "res": int(c.pr), "n": int(c.pn)})
	c.pt = -1
	c.pr = -1
	c.pn = 0
	c.pm = 0
	c.php = 0
	c.pb = false
	c.px = float(c.x)
	c.pz = float(c.z)
	c.ro = 0
	c.fl = false
	c.rn = tick + ROAM_GAP


# --- Türme -------------------------------------------------------------------------

## Türme schießen selbst (Mattis 25.12.2026): Ein fertiger Turm mit „shoot“ trifft alle reload[Stufe] Takte den
## nächsten Räubertrupp unterwegs in range[Stufe] Metern mit dmg[Stufe]. Der Takt hängt an der Nummer des Turms, nicht
## am Zufall: online und im Test gleich. Ein zerschossener Trupp ist zerschlagen; die Beute geht ans Turmvolk.
func is_tower(type: String) -> bool:
	return (cfg.buildings.get(type, {}) as Dictionary).has("shoot")


## Werte eines Turms in seiner Stufe: {"range", "dmg", "reload"}.
func tower_stats(b: Dictionary) -> Dictionary:
	var sh: Dictionary = btype(b).get("shoot", {})
	var k := level(b) - 1
	var out := {}
	for key in ["range", "dmg", "reload"]:
		var arr: Array = sh.get(key, [0])
		out[key] = arr[mini(k, arr.size() - 1)]
	return out


func _towers_shoot() -> void:
	for b in buildings:
		if not bool(b.done) or not is_tower(str(b.type)):
			continue
		var st := tower_stats(b)
		if (tick + int(b.id) * 7) % maxi(1, int(st.reload)) != 0:
			continue
		var at := Vector2(float(b.x), float(b.z))
		var best: Dictionary = {}
		var best_d := float(st.range)
		for c in camps:
			if bool(c.gone) or not (int(c.pt) >= 0 or int(c.get("ro", 0)) > 0):
				continue
			var d := at.distance_to(Vector2(float(c.px), float(c.pz)))
			if d <= best_d:
				best_d = d
				best = c
		if best.is_empty():
			continue
		var per := maxi(1, int(cfg.bandits.hp_per_man))
		if int(best.get("php", 0)) <= 0:
			best.php = party_men(best) * per
		best.php = int(best.php) - int(st.dmg)
		event.emit("tower_shot", {"b": int(b.id), "camp": int(best.id), "x": float(best.px), "z": float(best.pz)})
		if int(best.php) <= 0:
			_break_party(best, int(b.p))


## Wächter eines Spielers, die ein Lager belagern: Ihr Banner steht nah am Lager, und sie sind schon dort.
func besiegers(c: Dictionary, p: int) -> int:
	return _besiegers_of(c, p, guards(p))


func _besiegers_of(c: Dictionary, p: int, squad: Array) -> int:
	var pl: Dictionary = players[p]
	var reach := float(cfg.bandits.siege_r)
	var flag := bool(pl.rally) and Vector2(pl.rx, pl.rz).distance_to(Vector2(c.x, c.z)) <= reach
	var n := 0
	for isl in squad:
		# Am Lager zählt, wer dem Banner dorthin folgt oder dort seinen eigenen Posten hat.
		var posted := bool(isl.get("post", false)) and Vector2(float(isl.px), float(isl.pz)).distance_to(Vector2(c.x, c.z)) <= reach
		if (flag and not bool(isl.get("post", false))) or posted:
			if Vector2(isl.x, isl.z).distance_to(Vector2(c.x, c.z)) <= reach + float(cfg.guard.ring) + 3.0:
				n += 1
	return n


## Wächter, die zu Hause stehen (kein Banner gesetzt) und einen Trupp abwehren.
func defenders(p: int) -> int:
	return 0 if bool(players[p].rally) else guards(p).size()


func _step_camp(c: Dictionary) -> void:
	if bool(c.gone):
		return
	var lv := bandit_level(wild)
	if lv.is_empty():
		return
	var b: Dictionary = cfg.bandits
	# Sanfte Steigerung: Ein Lager, das lange steht, holt sich einen Räuber mehr und nimmt mehr mit.
	if int(c.men) < int(lv.grow_men) and tick - int(c.born) >= int(b.grow_after):
		c.men = int(c.men) + 1
		c.hp = int(c.hp) + int(b.hp_per_man)
		event.emit("camp_grew", {"camp": int(c.id)})
	var siege: Array = []
	var total := 0
	for p in players.size():
		var n := besiegers(c, p)
		siege.append(n)
		total += n
	if total > 0:
		var power := 0
		for p in players.size():
			if int(siege[p]) > 0:
				var sq := _siege_squad(c, p)
				power += _power(sq, "ansturm", camp_fighters(c) > sq.size())
		c.hp = int(c.hp) - maxi(1, power / int(_combat().get("guard", 10)))
		if int(c.hp) <= 0:
			_clear_camp(c, siege)
			return
		# Die Räuber wehren sich: Jeder Gegenschlag kostet einen Wächter Lebenskraft, bis er aufgibt.
		if tick % int(_combat().get("strike_every", 40)) == 0:
			event.emit("camp_hit", {"camp": int(c.id), "party": false})
			for p in players.size():
				var squad := _siege_squad(c, p)
				if not squad.is_empty():
					_strike_back(c, p, squad)
	if int(c.pt) < 0:
		if total == 0 and tick >= int(c.next):
			var p := _raid_target(c)
			c.next = tick + int(lv.every)
			if p >= 0:
				c.pt = p
				# Wer gerade herumstreift, zieht von dort los; sonst vom Lager.
				if int(c.ro) <= 0:
					c.px = float(c.x)
					c.pz = float(c.z)
				c.ro = 0
				c.wp = 0
				_flank(c, p)
				c.pb = false
				c.pr = -1
				c.pn = 0
				c.raids = int(c.raids) + 1
				var base := maxi(1, int(c.men) - 1)
				# Der erste Raubzug eines Lagers kommt in Grundgröße, danach wechselt es.
				var vary := 0 if int(c.raids) <= 1 else int(PARTY_VARY[(int(c.raids) + int(c.id)) % PARTY_VARY.size()])
				c.pm = clampi(base + vary, 1, int(c.men))
				c.php = int(c.pm) * maxi(1, int(cfg.bandits.hp_per_man))
				event.emit("raid_out", {"camp": int(c.id), "p": p})
		if int(c.pt) < 0 and total == 0:
			_roam(c)
		return
	var tp := int(c.pt)
	if _intercept(c):
		return
	if bool(c.pb):
		var left := _party_move(c, Vector2(c.x, c.z), -1, RAID_DETOUR_HOME)
		if left <= 1.0:
			if int(c.pr) >= 0:
				c.loot[int(c.pr)] = int(c.loot[int(c.pr)]) + int(c.pn)
			c.pt = -1
			c.pr = -1
			c.pn = 0
			c.pm = 0
			c.php = 0
		return
	var hall := _hall(tp)
	var skip := int(hall.id) if not hall.is_empty() else -1
	var reach := float(btype(hall).radius) if not hall.is_empty() else 2.0
	# Erst über die Flanke, dann aufs Dorf: Der Trupp kommt nicht immer auf geradem Weg.
	if bool(c.fl):
		var to_flank := _party_move(c, Vector2(float(c.wx), float(c.wz)), -1, -1.0)
		if to_flank <= 1.5:
			c.fl = false
		return
	var far := _party_move(c, players[tp].start, skip, RAID_DETOUR)
	if far > reach:
		return
	c.pb = true
	if defense(tp) >= party_men(c) * int(_combat().get("guard", 10)):
		event.emit("raid_repelled", {"camp": int(c.id), "p": tp})
		return
	var res: Array = players[tp].res
	var best := _loot_pick(tp)
	var take := int(lv.grow_take) if int(c.men) > int(lv.men) else int(lv.take)
	var got := mini(take, int(res[best])) if best >= 0 else 0
	if got > 0:
		res[best] = int(res[best]) - got
		c.pr = best
		c.pn = got
	event.emit("raided", {"camp": int(c.id), "p": tp, "res": best, "n": got})


## Mattis 25.12.2026 (Räuber lungern wie Barbaren): Zwischen den Raubzügen streift ein kleiner Trupp ums Lager –
## ein paar Wegpunkte mit Pausen, mal weiter weg, jedes dritte Mal ein Stück aufs nächste Dorf zu – und kehrt heim.
## Alles der Reihe nach aus festen Listen, ohne Zufall: online und im Test gleich.
const ROAM_GAP := 260
const ROAM_LEGS := 3
const ROAM_PAUSE := [40, 70, 25, 55, 35]
const ROAM_ANG := [0.0, 2.2, 4.4, 1.1, 3.3, 5.5, 0.5]
const ROAM_DIST := [7.0, 11.0, 15.0, 9.0, 18.0, 6.0]
## Anteil des Wegs zum nächsten Dorf, den ein „neugieriger“ Streifzug geht.
const ROAM_PEEK := 0.45
## Seitlicher Versatz (m) des Anflugs eines Raubzugs, der Reihe nach; 0 = geradewegs.
const FLANK := [0.0, 12.0, -12.0, 7.0, -7.0]


func _roam(c: Dictionary) -> void:
	if int(c.ro) <= 0:
		if tick < int(c.rn) or int(c.men) < 1:
			return
		c.rs = int(c.rs) + 1
		c.ro = ROAM_LEGS
		c.pm = mini(int(c.men), 1 + int(c.rs) % 2)
		c.php = int(c.pm) * maxi(1, int(cfg.bandits.hp_per_man))
		c.px = float(c.x)
		c.pz = float(c.z)
		c.wp = 0
		_roam_point(c)
		event.emit("roam_out", {"camp": int(c.id)})
		return
	if _intercept(c):
		return
	if int(c.wp) > 0:
		c.wp = int(c.wp) - 1
		return
	var left := _party_move(c, Vector2(float(c.wx), float(c.wz)), -1, -1.0)
	if left > 1.0:
		return
	c.ro = int(c.ro) - 1
	if int(c.ro) <= 0:
		c.pm = 0
		c.php = 0
		c.px = float(c.x)
		c.pz = float(c.z)
		c.rn = tick + ROAM_GAP + int(ROAM_PAUSE[(int(c.rs) + int(c.id)) % ROAM_PAUSE.size()]) * 2
		return
	c.wp = int(ROAM_PAUSE[(int(c.rs) * 3 + int(c.ro) + int(c.id)) % ROAM_PAUSE.size()])
	_roam_point(c)


## Nächster Wegpunkt eines Streifzugs; der letzte führt heim ans Lager.
func _roam_point(c: Dictionary) -> void:
	var home := Vector2(float(c.x), float(c.z))
	if int(c.ro) == 1:
		c.wx = home.x
		c.wz = home.y
		return
	var k := int(c.rs) * 2 + int(c.ro) + int(c.id)
	var to := home + Vector2.from_angle(float(ROAM_ANG[k % ROAM_ANG.size()]) + float(c.id)) * float(ROAM_DIST[k % ROAM_DIST.size()])
	if int(c.rs) % 3 == 0 and int(c.ro) == ROAM_LEGS:
		var p := -1
		for q in players.size():
			if p < 0 or home.distance_to(players[q].start) < home.distance_to(players[p].start):
				p = q
		if p >= 0:
			to = home.lerp(players[p].start, ROAM_PEEK)
	c.wx = to.x
	c.wz = to.y


## Flankenpunkt eines Raubzugs: halber Weg, seitlich versetzt; bei 0 geht es geradewegs aufs Dorf.
func _flank(c: Dictionary, p: int) -> void:
	var off := float(FLANK[(int(c.raids) + int(c.id)) % FLANK.size()])
	var from := Vector2(float(c.px), float(c.pz))
	var to: Vector2 = players[p].start
	c.fl = off != 0.0 and from.distance_to(to) > 20.0
	if bool(c.fl):
		var mid := from.lerp(to, 0.5) + (to - from).normalized().orthogonal() * off
		c.wx = mid.x
		c.wz = mid.y


## Der Trupp nimmt sich ein Dorf in Reichweite vor, der Reihe nach (nächstes zuerst).
func _raid_target(c: Dictionary) -> int:
	var at := Vector2(c.x, c.z)
	var near: Array = []
	for p in players.size():
		if at.distance_to(players[p].start) <= float(cfg.bandits.reach):
			near.append(p)
	if near.is_empty():
		return -1
	near.sort_custom(func(a, b2): return at.distance_to(players[a].start) < at.distance_to(players[b2].start))
	return int(near[int(c.raids) % near.size()])


## Geräumt: Die Beute (Grundbeute und alles Gestohlene) geht an das Dorf mit den meisten Wächtern am Lager.
func _clear_camp(c: Dictionary, siege: Array) -> void:
	var win := 0
	for p in siege.size():
		if int(siege[p]) > int(siege[win]):
			win = p
	var loot := Res.from_dict(cfg.bandits.get("loot", {}))
	for r in Res.COUNT:
		loot[r] = int(loot[r]) + int(c.loot[r])
		if int(c.pt) >= 0 and bool(c.pb) and int(c.pr) == r:
			loot[r] = int(loot[r]) + int(c.pn)
		players[win].res[r] = int(players[win].res[r]) + int(loot[r])
	c.gone = true
	c.by = win
	c.hp = 0
	c.pt = -1
	c.pn = 0
	c.pr = -1
	event.emit("camp_cleared", {"camp": int(c.id), "p": win, "loot": loot})


# --- Stand ------------------------------------------------------------------------

## Angaben so, wie sie über die Leitung ankommen: Kommazahlen auf 1/1024 (exakt im Text darstellbar), ganze
## Kommazahlen als ganze Zahl (JSON kennt den Unterschied nicht). So rechnen Host und Gast mit denselben Werten.
static func _wire_args(args: Array) -> Array:
	var out: Array = []
	for a in args:
		if a is float:
			var v := snappedf(a, 1.0 / 1024.0)
			out.append(int(v) if v == floorf(v) and absf(v) < 1.0e9 else v)
		else:
			out.append(a)
	return out


## Prüfsumme des Stands aus ganzen Zahlen (Orte auf Tausendstel): gleich auf jedem Rechner mit gleichem Stand.
## Ist an (x, z) Beiwerk geräumt (CLEARED_NEAR)?
func is_cleared(x: float, z: float) -> bool:
	for c in cleared:
		if absf(float(c[0]) - x) < CLEARED_NEAR and absf(float(c[1]) - z) < CLEARED_NEAR:
			return true
	return false


func checksum() -> int:
	var a: Array = [tick, phase.hash(), _next_b, _next_i, _next_d, paths.size(), decor.size()]
	# Geräumtes Beiwerk zählt erst, wenn es welches gibt: Prüfsummen ohne bleiben, wie sie waren.
	if not cleared.is_empty():
		a.append(hash(cleared))
	for pl in players:
		a.append_array(pl.res)
		a.append_array([int(pl.arms), int(pl.rally), int(pl.auto)])
		if int(pl.get("yb", 0)) > 0:
			a.append_array([int(pl.yb), int(pl.yr)])
		# Hunger zählt erst, wenn es einmal welchen gab: Prüfsummen ohne bleiben, wie sie waren.
		if int(pl.get("hg", 0)) > 0:
			a.append(int(pl.hg))
		a.append_array(pl.offer)
	for nd in nodes:
		a.append(int(nd.left))
	for b in buildings:
		a.append_array([int(b.id), str(b.type).hash(), int(b.p), roundi(float(b.x) * 1000.0), roundi(float(b.z) * 1000.0),
			int(b.done), int(b.work), int(b.queue), int(b.train), level(b), int(b.get("hp", 0))])
		if upgrading(b) > 0:
			a.append(upgrading(b))
	a.append_array([fight.hash(), wild.hash(), goal.hash(), goal_n, winner, roundi(sky0 * 1000.0), roundi(wx0 * 1000.0), int(wx_seeded)])
	# Die Lichtung zählt nicht mit: Prüfsummen von Partien ohne Kartenwahl bleiben, wie sie waren.
	if karte != MAP_DEFAULT:
		a.append(karte.hash())
	for c in camps:
		a.append_array([int(c.men), int(c.hp), int(c.next), int(c.raids), int(c.gone), int(c.pt), roundi(float(c.px) * 1000.0),
			roundi(float(c.pz) * 1000.0), int(c.pb), int(c.pr), int(c.pn), int(c.get("pm", 0)), int(c.get("php", 0)),
			int(c.get("ro", 0)), int(c.get("wp", 0)), int(c.get("rn", 0)), int(c.get("rs", 0)), int(c.get("fl", false))])
		# Eine Mauer im Visier zählt erst, wenn es eine gibt: Prüfsummen ohne Mauern bleiben, wie sie waren.
		if c.has("wl"):
			a.append(int(c.wl))
		a.append_array(c.loot)
	for i in islanders:
		a.append_array([int(i.id), int(i.p), str(i.task).hash(), str(i.tk).hash(), int(i.t), str(i.st).hash(), int(i.res), int(i.n),
			int(i.w), roundi(float(i.x) * 1000.0), roundi(float(i.z) * 1000.0), int(bool(i.get("post", false))),
			roundi(float(i.get("px", 0.0)) * 1000.0), roundi(float(i.get("pz", 0.0)) * 1000.0), int(i.get("hp", 0)), str(i.get("kind", "")).hash()])
	return hash(a)

func to_dict() -> Dictionary:
	var ps: Array = []
	for pl in players:
		ps.append({"people": pl.people, "res": (pl.res as Array).duplicate(), "sx": pl.start.x, "sz": pl.start.y,
			"arms": int(pl.arms), "rally": bool(pl.rally), "rx": float(pl.rx), "rz": float(pl.rz), "auto": bool(pl.auto),
			"offer": (pl.offer as Array).duplicate(), "yb": int(pl.get("yb", 0)), "yr": int(pl.get("yr", 0))})
		if int(pl.get("hg", 0)) > 0:
			ps[-1]["hg"] = int(pl.hg)
	var ways: Array = []
	for c in paths:
		ways.append([c.x, c.y, str(paths[c].art), int(paths[c].p)])
	var out := {"v": 1, "sv": SAVE_VERSION, "seed": seed_value, "tick": tick, "phase": phase, "players": ps, "patches": patches.duplicate(true), "nodes": nodes.duplicate(true),
		"buildings": buildings.duplicate(true), "islanders": islanders.duplicate(true), "next_b": _next_b, "next_i": _next_i,
		"decor": decor.duplicate(true), "paths": ways, "next_d": _next_d, "wild": wild, "fight": fight, "goal": goal, "goal_n": goal_n, "winner": winner, "sky0": sky0, "wx0": wx0, "wxs": wx_seeded, "camps": camps.duplicate(true), "seen": _fog_out(), "karte": karte}
	# Geräumtes Beiwerk nur, wenn es welches gibt (Stände ohne bleiben gleich).
	if not cleared.is_empty():
		out["cleared"] = cleared.duplicate(true)
	return out


## Baut eine Partie aus einem Stand (Spielstand, Anfangsstand für Gäste). false, wenn der Stand nicht passt.
func _fog_out() -> Array:
	var out: Array = []
	for a in seen:
		out.append(Marshalls.raw_to_base64(a))
	return out


## Fassung des Stands (Mattis 26.12.2026: Spielstände halten über Versionen). Sie steigt, wenn sich die Bedeutung eines
## Felds ändert; _migrate hebt ältere Stände Schritt für Schritt an. Neue Felder brauchen keine neue Fassung: Sie werden
## beim Laden mit get(…, Standard) gelesen. Unbekannte Inhalte aus neueren Fassungen (Gebäude, Schmuck, Wege, Quellen,
## Truppen, Landschaften, Schalterwerte) werden übersprungen oder fallen auf den Standard zurück, statt den Stand
## abzulehnen. Abgelehnt wird nur, was kaputt ist (falsche Typen, fehlende Pflichtfelder, Spieler außerhalb).
const SAVE_VERSION := 2
## Was beim letzten from_dict übersprungen wurde (für Meldungen und Tests): {"buildings": n, "decor": n, …}.
var load_skipped: Dictionary = {}


## Hebt einen Stand auf SAVE_VERSION an (jede Stufe klein und rein additiv, ohne Zufall).
static func _migrate(d: Dictionary) -> Dictionary:
	var sv := int(d.get("sv", 1))
	if sv < 2:
		# 1 → 2: Die Fassung steht ab jetzt im Stand; sonst ändert sich nichts.
		d["sv"] = 2
	return d


func _skip(what: String) -> void:
	load_skipped[what] = int(load_skipped.get(what, 0)) + 1


## Baut das Dorf aus einem Spielstand; false, wenn er nicht passt.
func from_dict(config: Dictionary, d: Dictionary) -> bool:
	if not read_state(config, d):
		return false
	d = _migrate(d.duplicate())
	_build_ground()
	# Nebel (fehlt in älteren Ständen: dann vom Dorfplatz und vom heutigen Stand aus neu erkundet).
	_reset_fog()
	var fog = d.get("seen", [])
	if fog is Array and (fog as Array).size() == players.size():
		for p in players.size():
			var raw := Marshalls.base64_to_raw(str(fog[p])) if fog[p] is String else PackedByteArray()
			if raw.size() == fog_n * fog_n:
				for k in raw.size():
					raw[k] = 1 if raw[k] != 0 or (seen[p] as PackedByteArray)[k] != 0 else 0
				seen[p] = raw
	for p in players.size():
		_scout(p)
	return true


## Erster Teil von from_dict(): liest und prüft den Stand. Hier fällt jede Ablehnung; Gelände und Nebel folgen nur noch
## daraus und fehlen danach. Allein genügt das zum Prüfen einer Datei (d_save.gd), das Gelände kostet rund 0,6 s.
func read_state(config: Dictionary, d: Dictionary) -> bool:
	if int(d.get("v", 0)) != 1 or not (d.get("players") is Array) or (d.players as Array).is_empty():
		return false
	d = _migrate(d.duplicate())
	rev += 1
	load_skipped = {}
	for key in ["patches", "nodes", "buildings", "islanders"]:
		if not (d.get(key) is Array):
			return false
		# Jeder Eintrag muss ein Wörterbuch sein (ein beschädigter Stand lädt nicht, statt mitten im Laden abzubrechen).
		for e in d[key]:
			if not (e is Dictionary):
				return false
	if config.is_empty() or not (config.get("buildings") is Dictionary):
		return false
	for pl in d.players:
		if not (pl is Dictionary) or not (pl.get("res") is Array) or (pl.res as Array).size() < Res.COUNT:
			return false
		for key in ["people", "sx", "sz"]:
			if not pl.has(key):
				return false
	# Stände ohne Karte (vor den Karten) sind die Lichtung; eine unbekannte Karte (neuere Fassung) auch.
	karte = str(d.get("karte", MAP_DEFAULT))
	if not has_map(karte):
		if d.has("karte"):
			_skip("karte")
		karte = MAP_DEFAULT
	cfg = with_map(config, karte)
	seed_value = int(d.get("seed", 0))
	tick = int(d.get("tick", 0))
	phase = str(d.get("phase", "run"))
	play_r = float(cfg.map.size) * 0.5
	_board_n = (d.players as Array).size()
	_set_coast()
	players = []
	for pl in d.players:
		var res: Array = []
		for r in Res.COUNT:
			res.append(int(pl.res[r]))
		players.append({"people": str(pl.people), "res": res, "start": Vector2(float(pl.sx), float(pl.sz)),
			"arms": maxi(0, int(pl.get("arms", 0))), "rally": bool(pl.get("rally", false)), "rx": float(pl.get("rx", 0.0)), "rz": float(pl.get("rz", 0.0)),
			"auto": bool(pl.get("auto", false)), "offer": [], "yb": clampi(int(pl.get("yb", 0)), 0, 100),
			"yr": clampi(int(pl.get("yr", 0)), 0, 999), "hg": maxi(0, int(pl.get("hg", 0)))})
		var o = pl.get("offer", [])
		if o is Array and (o as Array).size() == 3:
			var give := int(o[0])
			var want := int(o[1])
			if give < 0 or give >= Res.COUNT or want < 0 or want >= Res.COUNT or give == want:
				return false
			players[-1].offer = [give, want, int(o[2])]
	patches = []
	for pt in d.patches:
		if not cfg.biomes.has(str(pt.kind)) and str(pt.kind) != "wiese" and not str(pt.kind) in RELIEF:
			_skip("patches")
			continue
		patches.append({"kind": str(pt.kind), "x": float(pt.x), "z": float(pt.z), "r": float(pt.r)})
	nodes = []
	# Quellen tragen ihre Stelle als Nummer: Fällt eine unbekannte heraus, rücken die übrigen nach (node_map alt → neu).
	var node_map := {}
	var n_old := 0
	for nd in d.nodes:
		n_old += 1
		if not cfg.nodes.has(str(nd.kind)):
			_skip("nodes")
			continue
		node_map[n_old - 1] = nodes.size()
		nodes.append({"id": nodes.size(), "kind": str(nd.kind), "x": float(nd.x), "z": float(nd.z), "left": int(nd.left), "var": int(nd["var"]),
			"dry": int(nd.get("dry", -1))})
	_node_sync()
	buildings = []
	var gone_b := {}
	for b in d.buildings:
		if int(b.p) < 0 or int(b.p) >= players.size():
			return false
		if not cfg.buildings.has(str(b.type)):
			_skip("buildings")
			gone_b[int(b.id)] = true
			continue
		buildings.append({"id": int(b.id), "type": str(b.type), "p": int(b.p), "x": float(b.x), "z": float(b.z), "rot": int(b.rot),
			"done": bool(b.done), "work": int(b.work), "queue": int(b.queue), "train": int(b.train),
			"lvl": clampi(int(b.get("lvl", 1)), 1, max_level(str(b.type))),
			"hp": clampi(int(b.get("hp", (cfg.buildings[str(b.type)] as Dictionary).get("hp", 0))), 0, int((cfg.buildings[str(b.type)] as Dictionary).get("hp", 0)))})
		# Laufender Ausbau (Rathaus) kommt mit; ist die Stufe schon die höchste, gibt es nichts mehr auszubauen.
		if int(b.get("ut", 0)) > 0 and level(buildings[-1]) < max_level(str(b.type)):
			buildings[-1].ut = int(b.ut)
		if b.has("on_wall") and _is_num(b.on_wall):
			buildings[-1].on_wall = int(b.on_wall)
	# Turm auf der Mauer: nur, solange der Abschnitt darunter noch da ist.
	for b in buildings:
		if b.has("on_wall"):
			var under := building(int(b.on_wall))
			if under.is_empty() or not is_wall(str(under.type)):
				b.erase("on_wall")
	islanders = []
	for i in d.islanders:
		if int(i.p) < 0 or int(i.p) >= players.size():
			return false
		var task := str(i.task)
		var tk := str(i.tk)
		var t := int(i.t)
		var st := str(i.st)
		if tk == "n" and (t < -1 or t >= n_old):
			return false
		# Ziel weggefallen (unbekannte Quelle oder Gebäude) oder unbekannte Aufgabe: Der Insulaner steht frei.
		var lost := not (task in ["idle", "gather", "build", "craft", "drill", "guard"])
		if tk == "n" and t >= 0:
			if node_map.has(t):
				t = int(node_map[t])
			else:
				lost = true
		if tk == "b" and gone_b.has(t):
			lost = true
		if lost:
			_skip("tasks")
			task = "idle"
			tk = ""
			t = -1
			st = "idle"
		islanders.append({"id": int(i.id), "p": int(i.p), "x": float(i.x), "z": float(i.z), "task": task, "tk": tk,
			"t": t, "st": st, "res": clampi(int(i.res), -1, Res.COUNT - 1), "n": int(i.n), "w": int(i.w),
			"quit": bool(i.quit), "hx": float(i.hx), "hz": float(i.hz), "hero": bool(i.get("hero", false)),
			"post": bool(i.get("post", false)), "px": float(i.get("px", 0.0)), "pz": float(i.get("pz", 0.0))})
		var kind := str(i.get("kind", ""))
		if kind != "" and not troop_kinds().has(kind):
			# Unbekannte Truppe: ein Wächter.
			_skip("troops")
			kind = "wache" if troop_kinds().has("wache") else ""
		islanders[-1].kind = kind if str(i.task) in ["guard", "drill"] else ""
		islanders[-1].hp = clampi(int(i.get("hp", max_hp(islanders[-1]))), 1, max_hp(islanders[-1]))
		# Geplante Station um Mauern (fehlt in älteren Ständen: dann wird neu geplant).
		var via = i.get("via", [])
		var vg = i.get("vg", [])
		if via is Array and vg is Array and (via as Array).size() == 2 and (vg as Array).size() == 2:
			islanders[-1].via = [float(via[0]), float(via[1])]
			islanders[-1].vg = [float(vg[0]), float(vg[1])]
			islanders[-1].vt = int(i.get("vt", 0))
	_next_b = int(d.get("next_b", buildings.size()))
	_next_i = int(d.get("next_i", islanders.size()))
	# Schmuck und Wege (fehlen in älteren Ständen).
	decor = []
	paths = {}
	cleared = []
	if d.get("cleared", []) is Array:
		for c in d.get("cleared", []):
			if c is Array and (c as Array).size() == 2 and _is_num(c[0]) and _is_num(c[1]) and cleared.size() < CLEARED_MAX:
				cleared.append([float(c[0]), float(c[1])])
	var top_d := 0
	if d.get("decor", []) is Array:
		for piece in d.get("decor", []):
			if not (piece is Dictionary):
				return false
			if decor_spec(str(piece.get("type", ""))).is_empty() or bool(decor_spec(str(piece.type)).get("path", false)):
				_skip("decor")
				continue
			if int(piece.get("p", -1)) < 0 or int(piece.p) >= players.size():
				return false
			decor.append({"id": int(piece.id), "type": str(piece.type), "p": int(piece.p), "x": float(piece.x), "z": float(piece.z), "rot": posmod(int(piece.rot), 8),
				"gift": bool(piece.get("gift", false))})
			top_d = maxi(top_d, int(piece.id) + 1)
	if d.get("paths", []) is Array:
		for w in d.get("paths", []):
			if not (w is Array) or (w as Array).size() != 4:
				return false
			if not bool(decor_spec(str(w[2])).get("path", false)):
				_skip("paths")
				continue
			if int(w[3]) < 0 or int(w[3]) >= players.size():
				return false
			paths[Vector2i(int(w[0]), int(w[1]))] = {"art": str(w[2]), "p": int(w[3])}
	_next_d = maxi(top_d, int(d.get("next_d", 0)))
	# Räuberlager (fehlen in älteren Ständen: dann ohne Räuber).
	fight = str(d.get("fight", "raeuber"))
	if not fight in FIGHTS:
		_skip("switches")
		fight = "raeuber"
	wild = str(d.get("wild", "aus"))
	if wild != "aus" and bandit_level(wild).is_empty():
		_skip("switches")
		wild = "mittel" if not bandit_level("mittel").is_empty() else "aus"
	camps = []
	if not (d.get("camps", []) is Array):
		return false
	for c in d.get("camps", []):
		if not (c is Dictionary) or not (c.get("loot") is Array) or (c.loot as Array).size() != Res.COUNT:
			return false
		var pt := int(c.get("pt", -1))
		var pr := int(c.get("pr", -1))
		if pt < -1 or pt >= players.size() or pr < -1 or pr >= Res.COUNT:
			return false
		var loot: Array = []
		for r in Res.COUNT:
			loot.append(maxi(0, int(c.loot[r])))
		camps.append({"id": camps.size(), "x": float(c.x), "z": float(c.z), "men": maxi(1, int(c.men)), "hp": int(c.hp), "born": int(c.born),
			"next": int(c.next), "raids": maxi(0, int(c.raids)), "gone": bool(c.gone), "by": clampi(int(c.get("by", -1)), -1, players.size() - 1), "loot": loot, "pt": pt, "px": float(c.px),
			"pz": float(c.pz), "pb": bool(c.pb), "pr": pr, "pn": maxi(0, int(c.pn)), "pm": maxi(0, int(c.get("pm", 0))), "php": int(c.get("php", 0)),
			"ro": maxi(0, int(c.get("ro", 0))), "wx": float(c.get("wx", c.x)), "wz": float(c.get("wz", c.z)), "wp": maxi(0, int(c.get("wp", 0))),
			"rn": int(c.get("rn", 0)), "rs": maxi(0, int(c.get("rs", 0))), "fl": bool(c.get("fl", false))})
		# Umweg oder Mauer, die der Trupp gerade einschlägt (_party_move).
		for key in ["wg", "via"]:
			var q = c.get(key)
			if q is Array and (q as Array).size() == 2 and _is_num(q[0]) and _is_num(q[1]):
				camps[-1][key] = [float(q[0]), float(q[1])]
		for key in ["wl", "vt"]:
			if _is_num(c.get(key)):
				camps[-1][key] = int(c[key])
	decor_rev += 1
	# Siegziel (fehlt in älteren Ständen: frei).
	goal = str(d.get("goal", "frei"))
	goal_n = int(d.get("goal_n", 0))
	if not goal in GOALS:
		_skip("switches")
		goal = "frei"
		goal_n = 0
	if not goal_choices(goal).is_empty() and not goal_n in goal_choices(goal):
		_skip("switches")
		goal_n = int(goal_choices(goal)[0])
	sky0 = float(d.get("sky0", _sky_seconds_of(float(_sky().get("start_hour", 9.0)))))
	wx0 = float(d.get("wx0", 0.0))
	wx_seeded = bool(d.get("wxs", false))
	if is_nan(sky0) or is_inf(sky0) or is_nan(wx0) or is_inf(wx0):
		return false
	winner = int(d.get("winner", -1))
	if winner < -1 or winner >= players.size():
		return false
	return true
