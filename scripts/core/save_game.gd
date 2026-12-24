extends RefCounted
## Spielstand: vollständiger Zustand einer Partie (Spiellogik) als Wörterbuch und zurück.
## Der Zustand wird mit var_to_str abgelegt (verlustfrei: ganze Zahlen, Vector2i, Schlüssel bleiben erhalten);
## str_to_var legt dabei keine Objekte an, eine fremde Datei kann also keinen Code ausführen.
## Abgeleitete Daten (Ecken, Kanten, Volkswerte) werden beim Laden neu berechnet bzw. aus balance.json gelesen.

const Game = preload("res://scripts/core/game.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const Res = preload("res://scripts/core/res.gd")

## Version des Zustandsformats. Ältere Stände wandelt upgrade() schrittweise um; neuere sind nicht ladbar.
## Neues oder geändertes Feld in GAME_FIELDS/PLAYER_FIELDS? VERSION erhöhen, Schritt in _STEPS ergänzen und
## einen Stand der neuen Version unter tests/spielstaende/ einfrieren (test_save_versions prüft alle).
##   1: 0.9 (16.12.2026), anfangs ohne player_name · 2: player_name immer vorhanden
##   3: ability_bought (Stufen der Volksfähigkeit, 22.12.2026)
##   4: win_points (Siegziel je Brettgröße, 22.12.2026; ältere Stände spielen auf 10)
##   5: vp_seen, vp_turn (Gleichstand, wenn keine Punkte mehr zu holen sind, 23.12.2026)
##   6: Bank je Brettgröße (Groß 24, Sehr groß 29 je Rohstoff statt 19, 23.12.2026)
const VERSION := 6

## Felder der Spiellogik, die 1:1 gesichert werden (alles außer cfg, rng, board, players); dieselben Listen
## nutzt Rückgängig (game.gd).
const GAME_FIELDS: Array[String] = Game.STATE_FIELDS
const PLAYER_FIELDS: Array[String] = Game.PLAYER_STATE_FIELDS
## Umwandlung je Version: Schritt N macht aus Version N die Version N + 1 (ändert das Wörterbuch).
static var _STEPS := {1: _from_1, 2: _from_2, 3: _from_3, 4: _from_4, 5: _from_5}


## Zustand der Partie als Wörterbuch (nur Grundtypen).
static func to_dict(g) -> Dictionary:
	var d := {"version": VERSION, "rng_seed": g.rng.seed, "rng_state": g.rng.state,
		"win_points": int(g.cfg.get("win_points", 10))}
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
	var out := {
		"radius": b.radius, "terrains": terrains, "numbers": numbers, "desert_hex": b.desert_hex,
		"desert_hexes": Array(b.desert_hexes), "harbors": _copy(b.harbors),
	}
	# Nur bei gekappten Ecken („Klein“), damit Spielstände der übrigen Bretter unverändert bleiben.
	if b.trim:
		out["trim"] = true
	return out


## Zustand einer älteren Version in die aktuelle umwandeln (Kopie). {} bei unbekannter oder neuerer Version.
static func upgrade(state: Dictionary) -> Dictionary:
	var v := int(state.get("version", -1))
	if v == VERSION:
		return state
	var d := state.duplicate(true)
	while v != VERSION:
		if not _STEPS.has(v):
			return {}
		_STEPS[v].call(d)
		v += 1
		d.version = v
	return d


static func _from_1(d: Dictionary) -> void:
	for pd in d.get("players", []):
		if pd is Dictionary and not pd.has("player_name"):
			pd["player_name"] = ""


static func _from_2(d: Dictionary) -> void:
	for pd in d.get("players", []):
		if pd is Dictionary and not pd.has("ability_bought"):
			pd["ability_bought"] = 0


## Vor Version 4 galt auf jedem Brett das Ziel 10. „Sehr groß“ (Radius 4) hatte noch 15 Straßen, 5 Siedlungen und
## 4 Städte statt 25/9/8: Die fehlenden Teile kommen in den Vorrat, sonst nennte das Spiel falsche Grenzen.
static func _from_3(d: Dictionary) -> void:
	if not d.has("win_points"):
		d["win_points"] = 10
	_add_pieces(d, 4, 10, 4, 4)


## Vor Version 5: Punkte-Verlauf unbekannt, er beginnt beim Laden neu. „Groß“ (Radius 3) hatte noch 15/5/4 Teile
## statt 20/7/6.
static func _from_4(d: Dictionary) -> void:
	_add_pieces(d, 3, 5, 2, 2)
	for pd in d.get("players", []):
		if pd is Dictionary:
			if not pd.has("vp_seen"):
				pd["vp_seen"] = 0
			if not pd.has("vp_turn"):
				pd["vp_turn"] = -1


## Vor Version 6 hatte die Bank auf jedem Brett 19 Karten je Rohstoff; „Groß“ (Radius 3) hat jetzt 24,
## „Sehr groß“ (Radius 4) 29. Die zusätzlichen Karten kommen in die Bank.
static func _from_5(d: Dictionary) -> void:
	var bd = d.get("board")
	var bank = d.get("bank")
	if not bd is Dictionary or not bank is Array:
		return
	var extra: int = {3: 5, 4: 10}.get(int(bd.get("radius", -1)), 0)
	for r in bank.size():
		if bank[r] is int or bank[r] is float:
			bank[r] = int(bank[r]) + extra


## Mehr Teile je Spieler auf einem Brett mit diesem Radius (Teile im Vorrat; gebaute bleiben, wo sie sind).
static func _add_pieces(d: Dictionary, radius: int, roads: int, settlements: int, cities: int) -> void:
	var bd = d.get("board")
	if not bd is Dictionary or int(bd.get("radius", -1)) != radius:
		return
	for pd in d.get("players", []):
		if not pd is Dictionary:
			continue
		for pair in [["roads_left", roads], ["settlements_left", settlements], ["cities_left", cities]]:
			var v = pd.get(pair[0])
			if v is int or v is float:
				pd[pair[0]] = int(v) + int(pair[1])


## Baut eine Partie aus einem Zustand (auch aus älteren Versionen). cfg = balance.json (mit aufgelöstem
## Brett). Liefert {game, err}.
static func from_dict(d: Dictionary, cfg: Dictionary) -> Dictionary:
	d = upgrade(d)
	if d.is_empty():
		return {"game": null, "err": "Unbekannte Version des Spielstands."}
	var g = Game.new()
	g.cfg = with_win_points(cfg, d)
	var err := _restore_board(g.board, d.get("board", {}))
	if err != "":
		return {"game": null, "err": err}
	g.players.clear()
	for pd in d.get("players", []):
		if not pd is Dictionary:
			return {"game": null, "err": "Spielerdaten fehlen."}
		var p := PlayerState.new()
		for f in PLAYER_FIELDS:
			if not pd.has(f):
				return {"game": null, "err": "Spielerdaten unvollständig."}
			if typeof(pd[f]) != typeof(p.get(f)) and not (pd[f] is Array and p.get(f) is Array):
				return {"game": null, "err": "Spielerdaten fehlerhaft (%s)." % f}
			p.set(f, _copy(pd[f]))
		g.players.append(p)
	for p in g.players:
		p.people = Game.people_for(cfg, p.people_id, g.players.size(), {"name": "Spieler %d" % (p.index + 1)})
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


## cfg mit dem Siegziel des Zustands d (Spielstand oder Online-Zustand), sonst cfg unverändert.
static func with_win_points(cfg: Dictionary, d: Dictionary) -> Dictionary:
	var wp = d.get("win_points")
	if not (wp is int or wp is float) or int(wp) < 3 or int(wp) > 99 or int(wp) == int(cfg.get("win_points", 10)):
		return cfg
	var out := cfg.duplicate()
	out["win_points"] = int(wp)
	return out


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
	b.trim = bool(bd.get("trim", false)) and radius >= 2
	var both := HexBoard.coords(radius, b.trim)
	var land_coords: Array[Vector2i] = both[0]
	var sea_coords: Array[Vector2i] = both[1]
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
