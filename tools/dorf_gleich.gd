extends SceneTree
## Rechnet das Dorf nach einem Umbau noch bitgleich, und wie teuer ist ein Schritt? (Werkzeug, Leistung)
## Spielt eine feste Partie (drei Computer) ohne Fenster und bildet alle EVERY Takte eine Prüfsumme über den ganzen Stand
## (to_dict, Kommazahlen genau, nicht gerundet wie in checksum()). Vor und nach dem Umbau aufrufen: Die Zeile GLEICH muss
## dieselbe sein. Die Zeile SCHRITT nennt die Rechenzeit von step() ab der halben Partie.
##   godot --headless --audio-driver Dummy --path . --script res://tools/dorf_gleich.gd -- [--seed=7] [--minuten=8]
##       [--karte=lichtung] [--mauern] (Palisadenring mit einem Tor um jedes Dorf) [--fight=alle] [--wild=mittel]

const DGame = preload("res://scripts/dorf/d_game.gd")
const DBot = preload("res://scripts/dorf/d_bot.gd")
const PEOPLES: Array = ["waldlaeufer", "bergvolk", "handelsliga"]
## Takte zwischen zwei Prüfsummen.
const EVERY := 25
## Halbe Seite des Palisadenrings in Abschnitten (je 4 m).
const RING_HALF := 5
const RING_LEN := 4.0


func _initialize() -> void:
	var opt := {"seed": "7", "minuten": "8", "karte": DGame.MAP_DEFAULT, "fight": "alle", "wild": "mittel"}
	for a in OS.get_cmdline_user_args():
		opt[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	var g := DGame.new()
	g.setup(DGame.load_config(), PEOPLES, int(opt.seed), opt.wild, "frei", 0, opt.fight, true, opt.karte)
	if opt.has("mauern"):
		for pl in g.players:
			_ring(g, g.players.find(pl), pl.start)
	var bots: Array = []
	for p in g.players.size():
		bots.append(DBot.new(g, p, "brutal"))
	var limit := int(float(opt.minuten) * 60.0 * DGame.TICKS_PER_SECOND)
	var sum := 0
	var times: Array = []
	for t in limit:
		var t0 := Time.get_ticks_usec()
		g.step()
		if t >= limit / 2:
			times.append(Time.get_ticks_usec() - t0)
		for b in bots:
			b.tick()
		if t % EVERY == 0:
			sum = hash([sum, var_to_bytes(g.to_dict())])
	times.sort()
	var total := 0
	for v in times:
		total += int(v)
	var name := "seed=%s karte=%s mauern=%s minuten=%s" % [opt.seed, opt.karte, opt.has("mauern"), opt.minuten]
	print("GLEICH %s summe=%d gebaeude=%d bewohner=%d" % [name, sum, g.buildings.size(), g.islanders.size()])
	print("SCHRITT %s mittel=%.2f median=%.2f p95=%.2f p99=%.2f ms" % [name, total / 1000.0 / times.size(), times[times.size() / 2] / 1000.0,
		times[int(times.size() * 0.95)] / 1000.0, times[int(times.size() * 0.99)] / 1000.0])
	quit(0)


static func _ring(g, p: int, c: Vector2) -> void:
	var r := RING_HALF * RING_LEN
	for k in RING_HALF * 2:
		var o := -r + RING_LEN * (k + 0.5)
		g._add_building("palisadentor" if k == RING_HALF else "palisade", p, c.x + o, c.y + r, 0, true)
		g._add_building("palisade", p, c.x + o, c.y - r, 0, true)
		g._add_building("palisade", p, c.x + r, c.y + o, 2, true)
		g._add_building("palisade", p, c.x - r, c.y + o, 2, true)
