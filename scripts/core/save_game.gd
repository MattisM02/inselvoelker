extends RefCounted
## Spielstand: vollständiger Zustand einer Partie (Spiellogik) als Wörterbuch und zurück.
## Der Zustand wird mit var_to_str abgelegt (verlustfrei: ganze Zahlen, Vector2i, Schlüssel bleiben erhalten);
## str_to_var legt dabei keine Objekte an, eine fremde Datei kann also keinen Code ausführen.
## Abgeleitete Daten (Ecken, Kanten, Volkswerte) werden beim Laden neu berechnet bzw. aus balance.json gelesen.

const Game = preload("res://scripts/core/game.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const Res = preload("res://scripts/core/res.gd")

## Version des Zustandsformats. Ältere oder neuere Stände gelten als nicht ladbar (Platz „beschädigt“).
const VERSION := 1

## Felder der Spiellogik, die 1:1 gesichert werden (alles außer cfg, rng, board, players).
const GAME_FIELDS: Array[String] = [
	"bank", "dev_deck", "phase", "active", "start_player", "turn_number", "setup_order", "turn_order",
	"start_groups", "start_pending", "start_rolls", "start_round", "setup_step", "last_setup_settlement",
	"storm_hex", "last_roll", "pending_dice", "discard_queue", "discard_needed", "return_phase",
	"steal_candidates", "free_roads", "free_roads_source", "pending_trade", "buildings", "roads",
	"longest_road_holder", "largest_army_holder", "winner",
]
const PLAYER_FIELDS: Array[String] = [
	"index", "people_id", "res", "dev_cards", "played_guards", "roads_left", "settlements_left",
	"cities_left", "ability_charge", "ability_used_this_turn", "dev_played_this_turn", "player_name",
]
## Felder, die ältere Spielstände noch nicht kennen (fehlen = Standardwert, z. B. Name "").
const OPTIONAL_PLAYER_FIELDS: Array[String] = ["player_name"]


## Zustand der Partie als Wörterbuch (nur Grundtypen).
static func to_dict(g) -> Dictionary:
	var d := {"version": VERSION, "rng_seed": g.rng.seed, "rng_state": g.rng.state}
	for f in GAME_FIELDS:
		d[f] = _copy(g.get(f))
	var pl: Array = []
	for p in g.players:
		var pd := {}
		for f in PLAYER_FIELDS:
			pd[f] = _copy(p.get(f))
		pl.append(pd)
	d.players = pl
	d.board = board_to_dict(g.board)
	return d


static func board_to_dict(b) -> Dictionary:
	var terrains: Array = []
	var numbers: Array = []
	for h in b.hexes:
		terrains.append(str(h.terrain))
		numbers.append(int(h.number))
	return {
		"radius": b.radius, "terrains": terrains, "numbers": numbers, "desert_hex": b.desert_hex,
		"desert_hexes": Array(b.desert_hexes), "harbors": _copy(b.harbors),
	}


## Baut eine Partie aus einem Zustand. cfg = balance.json (mit aufgelöstem Brett). Liefert {game, err}.
static func from_dict(d: Dictionary, cfg: Dictionary) -> Dictionary:
	if int(d.get("version", -1)) != VERSION:
		return {"game": null, "err": "Unbekannte Version des Spielstands."}
	var g = Game.new()
	g.cfg = cfg
	var err := _restore_board(g.board, d.get("board", {}))
	if err != "":
		return {"game": null, "err": err}
	var peoples: Dictionary = cfg.get("peoples", {})
	g.players.clear()
	for pd in d.get("players", []):
		if not pd is Dictionary:
			return {"game": null, "err": "Spielerdaten fehlen."}
		var p := PlayerState.new()
		for f in PLAYER_FIELDS:
			if not pd.has(f):
				if f in OPTIONAL_PLAYER_FIELDS:
					continue
				return {"game": null, "err": "Spielerdaten unvollständig."}
			if typeof(pd[f]) != typeof(p.get(f)) and not (pd[f] is Array and p.get(f) is Array):
				return {"game": null, "err": "Spielerdaten fehlerhaft (%s)." % f}
			p.set(f, _copy(pd[f]))
		p.people = peoples.get(p.people_id, {"name": "Spieler %d" % (p.index + 1)})
		g.players.append(p)
	if g.players.size() < 2:
		return {"game": null, "err": "Zu wenige Spieler."}
	for f in GAME_FIELDS:
		if not d.has(f):
			return {"game": null, "err": "Spielstand unvollständig (%s)." % f}
		var v = _copy(d[f])
		var cur = g.get(f)
		if typeof(cur) != typeof(v) and not (cur is Array and v is Array):
			return {"game": null, "err": "Spielstand fehlerhaft (%s)." % f}
		g.set(f, v)
	g.rng.seed = int(d.get("rng_seed", 0))
	g.rng.state = int(d.get("rng_state", 0))
	if g.active < 0 or g.active >= g.players.size():
		return {"game": null, "err": "Spielstand fehlerhaft (am Zug)."}
	return {"game": g, "err": ""}


## Brett aus gesicherten Feldern: Koordinaten wie HexBoard.generate, Ecken/Kanten neu, Häfen gesetzt.
static func _restore_board(b, bd: Dictionary) -> String:
	var radius := int(bd.get("radius", -1))
	var terrains: Array = bd.get("terrains", [])
	var numbers: Array = bd.get("numbers", [])
	if radius < 1 or radius > 8:
		return "Brett fehlt."
	b.hexes.clear()
	b.hex_at.clear()
	b.vertices.clear()
	b.edges.clear()
	b.harbors.clear()
	b.desert_hexes.clear()
	b.radius = radius
	var land_coords: Array[Vector2i] = []
	var sea_coords: Array[Vector2i] = []
	for q in range(-radius - 1, radius + 2):
		for r in range(-radius - 1, radius + 2):
			var c := Vector2i(q, r)
			var dist := HexBoard.hex_distance(c)
			if dist <= radius:
				land_coords.append(c)
			elif dist == radius + 1:
				sea_coords.append(c)
	if terrains.size() != land_coords.size() + sea_coords.size() or numbers.size() != terrains.size():
		return "Brett passt nicht."
	var i := 0
	for c in land_coords + sea_coords:
		b.hex_at[c] = b.hexes.size()
		var land: bool = i < land_coords.size()
		b.hexes.append({"coord": c, "pos": HexBoard.hex_center(c), "terrain": str(terrains[i]),
			"number": int(numbers[i]), "land": land, "vertices": []})
		i += 1
	for dh in bd.get("desert_hexes", []):
		b.desert_hexes.append(int(dh))
	b.desert_hex = int(bd.get("desert_hex", -1))
	b._build_topology()
	for hb in bd.get("harbors", []):
		if not hb is Dictionary or int(hb.get("edge", -1)) < 0 or int(hb.edge) >= b.edges.size():
			return "Häfen passen nicht."
		var hid: int = b.harbors.size()
		b.harbors.append(_copy(hb))
		var e = b.edges[int(hb.edge)]
		e.harbor = hid
		b.vertices[e.a].harbor = hid
		b.vertices[e.b].harbor = hid
	return ""


## Prüfsumme des Zustands (gleicher Zustand = gleicher Wert).
static func state_hash(g) -> String:
	return var_to_str(to_dict(g)).sha256_text()


static func encode(d: Dictionary) -> String:
	return var_to_str(d)


## Text -> Wörterbuch; {} bei kaputtem Text.
static func decode(text: String) -> Dictionary:
	if text.strip_edges() == "":
		return {}
	var v = str_to_var(text)
	return v if v is Dictionary else {}


static func _copy(v):
	if v is Array or v is Dictionary:
		return v.duplicate(true)
	if v is PackedInt32Array or v is PackedStringArray:
		return Array(v)
	return v
