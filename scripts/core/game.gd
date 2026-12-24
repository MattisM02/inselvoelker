extends RefCounted
## Spiellogik ohne Grafik. Jede Aktion prüft ihre Regeln und liefert {ok: bool, err: String}.
## Alle Zahlen kommen aus data/balance.json, Volkswerte aus dem Abschnitt "peoples".

const Res = preload("res://scripts/core/res.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")

## Öffentliche Ereignisse für Anzeige und Protokoll. Enthalten nie verdeckte Informationen.
signal event(kind: String, data: Dictionary)

enum Phase { SETUP_SETTLEMENT, SETUP_ROAD, ROLL, DISCARD, MOVE_STORM, STEAL, MAIN, ROAD_BUILDING, TRADE_PENDING, GAME_OVER, START_ROLL }

var cfg: Dictionary = {}
var rng := RandomNumberGenerator.new()
var board := HexBoard.new()
var players: Array = []
var bank: Array = Res.empty()
var dev_deck: Array = []

var phase: int = Phase.SETUP_SETTLEMENT
var active := 0
var start_player := 0
var turn_number := 0
var setup_order: Array = []
## Zugreihenfolge der Partie (Spielerindizes); ohne Startwurf die Sitzreihenfolge ab start_player.
var turn_order: Array = []
## Startwurf: Ränge als Gruppen (vorne = höher gewürfelt); Gruppen mit mehr als einem Spieler würfeln neu.
var start_groups: Array = []
## Wer in der laufenden Startwurf-Runde noch würfeln muss, und die Würfe dieser Runde (Spieler → Summe).
var start_pending: Array = []
var start_rolls: Dictionary = {}
var start_round := 0
var setup_step := 0
var last_setup_settlement := -1
var storm_hex := -1
var last_roll: Array = [0, 0]
## Vorab gezogene Augen des nächsten Wurfs (draw_dice), [] = noch nicht gezogen.
var pending_dice: Array = []
var discard_queue: Array = []
var discard_needed := {}
var return_phase: int = Phase.MAIN
var steal_candidates: Array = []
## Plätze, die nach dem Sturm selbst eine Karte ziehen (Klau-Minispiel, K-05): Auch bei nur einem Gegner bleibt
## die Partie in STEAL, bis steal() kommt. Wird vom Bildschirm gesetzt (Menschen), nicht gespeichert; leer =
## wie bisher (ein Gegner: sofort ziehen), so bleiben Computer, Simulation und Tests unverändert.
var steal_pick: Array = []
var free_roads := 0
var free_roads_source := ""
var pending_trade := {}
## Rohstoffe verdeckt (Option „Rohstoffe offen“ aus): Ein Angebot geht dann auch an Mitspieler, die es nicht
## bezahlen könnten, sonst verriete schon das Anbieten (oder „kann nicht zahlen“) etwas über ihre Hand. Sie lehnen
## dann einfach ab. Vom Bildschirm bzw. Host gesetzt, nicht gespeichert.
var hidden_hands := false
var buildings := {}  # Ecke -> {player, city}
var roads := {}  # Kante -> Spieler
var longest_road_holder := -1
var largest_army_holder := -1
var winner := -1
## Wer das Siegziel mit sichtbaren Punkten außerhalb seines Zugs schon erreicht hat (Hinweis nur einmal; nicht gespeichert).
var win_waiting := {}

## Felder des Spielzustands (alles außer cfg, rng, board, players) – für Spielstand und Rückgängig.
const STATE_FIELDS: Array[String] = [
	"bank", "dev_deck", "phase", "active", "start_player", "turn_number", "setup_order", "turn_order",
	"start_groups", "start_pending", "start_rolls", "start_round", "setup_step", "last_setup_settlement",
	"storm_hex", "last_roll", "pending_dice", "discard_queue", "discard_needed", "return_phase",
	"steal_candidates", "free_roads", "free_roads_source", "pending_trade", "buildings", "roads",
	"longest_road_holder", "largest_army_holder", "winner",
]
const PLAYER_STATE_FIELDS: Array[String] = [
	"index", "people_id", "res", "dev_cards", "played_guards", "roads_left", "settlements_left",
	"cities_left", "ability_charge", "ability_used_this_turn", "ability_bought", "dev_played_this_turn", "player_name",
	"vp_seen", "vp_turn",
]
## Rückgängig: nur diese Aktionen lassen sich zurücknehmen (Bauen, Bank-/Hafenhandel). Jedes andere Ereignis
## (Würfeln, Karte ziehen, Diebstahl, Spielerhandel, Titelvergabe, Zugwechsel …) deckt etwas auf und leert den Stapel.
const UNDO_EVENTS: Array[String] = ["built", "bank_trade", "ability_level", "undo"]
const UNDO_MAX := 30
## Schnappschüsse vor jeder rücknehmbaren Aktion im laufenden Zug: [{state, kind, player}], neueste zuletzt.
var undo_stack: Array = []
## Nur der Spielbildschirm schaltet Rückgängig ein (Simulationen und Bots sparen sich die Schnappschüsse).
var undo_enabled := false
## Zählt Ereignisse, die Rückgängig sperren; ändert er sich während einer Aktion, wird sie nicht rücknehmbar.
var _undo_epoch := 0


## Lädt balance.json und löst das Brett-Preset auf: board_preset, sonst "--board=<name>" auf der
## Kommandozeile, sonst board.preset. Eine unpassende Brettkonfiguration ist ein Ladefehler ({}).
static func load_config(path := "res://data/balance.json", board_preset := "") -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Konfiguration fehlt: " + path)
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if not data is Dictionary:
		push_error("Konfiguration unlesbar: " + path)
		return {}
	if board_preset == "":
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--board="):
				board_preset = a.trim_prefix("--board=")
	data.board = HexBoard.resolve_config(data.get("board", {}), board_preset)
	var err := HexBoard.validate_config(data.board)
	if err != "":
		push_error(err)
		return {}
	# Ziel, Figurenvorrat und Bank je Brettgröße: Werte im Preset überschreiben die allgemeinen.
	for k in PRESET_RULES:
		if data.board.has(k):
			data[k] = _merged(data.get(k), data.board[k])
			data.board.erase(k)
	# Vorgabe des Bretts: Lobby und Spielstand dürfen win_points ändern, dieser Wert bleibt (Erfolge).
	data["win_points_board"] = int(data.get("win_points", 10))
	return data


## Regelwerte, die ein Brett-Preset in balance.json selbst festlegen darf (z. B. "win_points": 15).
const PRESET_RULES: Array[String] = ["win_points", "pieces", "bank_per_resource"]


## Volkswerte für eine Partie: der Eintrag aus "peoples", dazu jede passende Anpassung aus seiner
## Liste "tuning" (in Reihenfolge, tief zusammengeführt). Eine Anpassung passt, wenn ihr "board"
## (Brett-Preset) und ihre "players" (Spielerzahl) fehlen oder zur Partie passen.
static func people_for(cfg: Dictionary, id: String, player_count: int, fallback := {}) -> Dictionary:
	var base = cfg.get("peoples", {}).get(id)
	if not base is Dictionary:
		return fallback
	var out: Dictionary = base.duplicate(true)
	out.erase("tuning")
	if out.get("ability") is Dictionary and not out.ability.is_empty() and cfg.get("ability_levels") is Array:
		out.ability["levels"] = cfg.ability_levels.duplicate(true)
	var board := str(cfg.get("board", {}).get("preset", "standard"))
	for t in base.get("tuning", []):
		if not t is Dictionary:
			continue
		if t.has("board") and str(t.board) != board:
			continue
		if t.has("players") and int(t.players) != player_count:
			continue
		for k in t:
			if k != "board" and k != "players":
				out[k] = _merged(out.get(k), t[k])
	return out


static func _merged(a, b):
	if a is Dictionary and b is Dictionary:
		var out: Dictionary = a.duplicate(true)
		for k in b:
			out[k] = _merged(out.get(k), b[k])
		return out
	return b.duplicate(true) if (b is Dictionary or b is Array) else b


## Startet eine neue Partie. people_ids in Sitzreihenfolge. start = -1 lost den Startspieler aus.
func setup(config: Dictionary, people_ids: Array, seed_value: int, start := -1) -> void:
	cfg = config
	rng.seed = seed_value
	board.generate(cfg.get("board", {}), cfg.get("trade", {}), rng)
	storm_hex = board.desert_hex
	var per := int(cfg.get("bank_per_resource", 19))
	bank = [per, per, per, per, per]
	dev_deck.clear()
	var deck_cfg: Dictionary = cfg.get("dev_deck", {})
	for t in Res.DEV_TYPES:
		for n in int(deck_cfg.get(t, 0)):
			dev_deck.append(t)
	HexBoard.shuffle(dev_deck, rng)
	players.clear()
	var pieces: Dictionary = cfg.get("pieces", {})
	for i in people_ids.size():
		var p := PlayerState.new()
		p.index = i
		p.people_id = people_ids[i]
		p.people = people_for(cfg, people_ids[i], people_ids.size(), {"name": "Spieler %d" % (i + 1)})
		p.roads_left = int(pieces.get("road", 15))
		p.settlements_left = int(pieces.get("settlement", 5))
		p.cities_left = int(pieces.get("city", 4))
		players.append(p)
	start_player = start if start >= 0 else rng.randi_range(0, players.size() - 1)
	setup_order.clear()
	for k in players.size():
		setup_order.append((start_player + k) % players.size())
	_set_order(setup_order.slice(0, players.size()))
	setup_step = 0
	active = setup_order[0]
	phase = Phase.SETUP_SETTLEMENT
	turn_number = 0
	buildings.clear()
	roads.clear()
	longest_road_holder = -1
	largest_army_holder = -1
	winner = -1
	win_waiting.clear()
	pending_trade = {}
	_emit("start", {"player": active})


# --- Hilfen ------------------------------------------------------------------

func _ok() -> Dictionary:
	return {"ok": true, "err": ""}


func _fail(msg: String) -> Dictionary:
	return {"ok": false, "err": msg}


func _emit(kind: String, data := {}) -> void:
	if not kind in UNDO_EVENTS:
		_undo_epoch += 1
		undo_stack.clear()
	event.emit(kind, data)


# --- Rückgängig -----------------------------------------------------------------

## Vollständiger Zustand (tiefe Kopie) für Rückgängig: Spielfelder, Spieler, Zufallsgenerator.
func snapshot() -> Dictionary:
	var d := {"rng_state": rng.state, "players": []}
	for f in STATE_FIELDS:
		d[f] = _deep(get(f))
	for p in players:
		var pd := {}
		for f in PLAYER_STATE_FIELDS:
			pd[f] = _deep(p.get(f))
		d.players.append(pd)
	return d


func restore(d: Dictionary) -> void:
	for f in STATE_FIELDS:
		set(f, _deep(d[f]))
	for i in players.size():
		for f in PLAYER_STATE_FIELDS:
			players[i].set(f, _deep(d.players[i][f]))
	rng.state = int(d.rng_state)


static func _deep(v):
	return v.duplicate(true) if v is Array or v is Dictionary else v


func _undo_begin() -> Dictionary:
	if not undo_enabled or phase != Phase.MAIN:
		return {}
	return {"state": snapshot(), "epoch": _undo_epoch}


## Nach einer gelungenen Aktion: rücknehmbar, wenn dabei nichts aufgedeckt wurde und der Zug weiterläuft.
func _undo_push(begin: Dictionary, kind: String) -> void:
	if begin.is_empty() or begin.epoch != _undo_epoch or phase != Phase.MAIN:
		return
	undo_stack.append({"state": begin.state, "kind": kind, "player": active})
	while undo_stack.size() > UNDO_MAX:
		undo_stack.pop_front()


## Kann der Spieler am Zug die letzte Aktion zurücknehmen?
func can_undo() -> bool:
	return phase == Phase.MAIN and not undo_stack.is_empty() and int(undo_stack[-1].player) == active


## Art der letzten rücknehmbaren Aktion ("road", "settlement", "city", "bank_trade") oder "".
func undo_kind() -> String:
	return str(undo_stack[-1].kind) if can_undo() else ""


## Nimmt die letzte Bau- oder Bankhandelsaktion des laufenden Zugs zurück (Zustand exakt wie vorher).
func undo() -> Dictionary:
	if not can_undo():
		return _fail("Nichts zum Zurücknehmen.")
	var u: Dictionary = undo_stack.pop_back()
	var rest := undo_stack
	restore(u.state)
	undo_stack = rest
	_emit("undo", {"player": active, "kind": u.kind})
	return _ok()


func player(i: int):
	return players[i]


func current():
	return players[active]


func is_setup() -> bool:
	return phase == Phase.SETUP_SETTLEMENT or phase == Phase.SETUP_ROAD


# --- Debug (nur Testpartie) ----------------------------------------------------

## Gibt Spieler p bis zu n Karten jedes Rohstoffs aus der Bank (die Bank bleibt stimmig).
func debug_give(p: int, n: int) -> Dictionary:
	if phase == Phase.GAME_OVER or p < 0 or p >= players.size():
		return _fail("Jetzt nicht möglich.")
	var gained := Res.empty()
	for r in Res.COUNT:
		var k: int = mini(n, int(bank[r]))
		bank[r] -= k
		players[p].res[r] += k
		gained[r] = k
	_emit("debug_give", {"player": p, "gained": gained})
	return _ok()


## Beendet die Partie sofort mit Spieler p als Sieger.
func debug_win(p: int) -> Dictionary:
	if phase == Phase.GAME_OVER or p < 0 or p >= players.size():
		return _fail("Jetzt nicht möglich.")
	winner = p
	phase = Phase.GAME_OVER
	# debug: Testhilfe, zählt nicht für Erfolge und Statistik (achievements.gd).
	_emit("win", {"player": p, "vp": total_vp(p), "debug": true})
	return _ok()


## Baukosten eines Spielers, Volksabweichungen eingerechnet. vertex nur für Siedlungen.
func cost_of(p: int, kind: String, vertex := -1) -> Array:
	var base: Dictionary = cfg.get("costs", {}).get(kind, {})
	var over: Dictionary = players[p].mod("costs", {})
	if over.has(kind):
		base = over[kind]
	var c := Res.from_dict(base)
	if kind == "settlement" and vertex >= 0 and not board.vertices[vertex].coastal:
		var extra = players[p].mod("inland_settlement_extra", null)
		if extra is Dictionary:
			c = Res.add(c, Res.from_dict(extra))
	return c


func can_afford(p: int, cost: Array) -> bool:
	return Res.covers(players[p].res, cost)


func _pay(p: int, cost: Array) -> void:
	for i in Res.COUNT:
		players[p].res[i] -= cost[i]
		bank[i] += cost[i]


func _take_from_bank(p: int, r: int, n: int) -> int:
	var got := mini(n, bank[r])
	bank[r] -= got
	players[p].res[r] += got
	return got


func public_vp(p: int) -> int:
	var vp := 0
	for v in buildings:
		if buildings[v].player == p:
			vp += 2 if buildings[v].city else 1
	var bonus := int(cfg.get("bonus_points", 2))
	if longest_road_holder == p:
		vp += bonus
	if largest_army_holder == p:
		vp += bonus
	return vp


func total_vp(p: int) -> int:
	return public_vp(p) + players[p].dev_count("victory_point")


## Höchstes sicher erreichbares Siegziel: alle Siedlungen und Städte gebaut, dazu beide Titel
## (ohne Siegpunktkarten). Die Lobby lässt kein höheres Ziel zu.
static func max_win_points(c: Dictionary) -> int:
	var pieces: Dictionary = c.get("pieces", {})
	var bonus := int(c.get("bonus_points", 2))
	return 2 * int(pieces.get("city", 4)) + int(pieces.get("settlement", 5)) + 2 * bonus


func _check_win() -> void:
	if phase == Phase.GAME_OVER or is_setup():
		return
	for pl in players:
		var vp := total_vp(pl.index)
		if vp > pl.vp_seen:
			pl.vp_seen = vp
			pl.vp_turn = turn_number
	var target := int(cfg.get("win_points", 10))
	if total_vp(active) >= target:
		winner = active
		phase = Phase.GAME_OVER
		_emit("win", {"player": active, "vp": total_vp(active)})
		return
	# Sieg nur im eigenen Zug: wer das Ziel jetzt (z. B. durch einen Titelwechsel) außerhalb seines Zugs
	# erreicht, gewinnt erst zu Beginn seines Zugs. Gemeldet nur mit sichtbaren Punkten, damit keine
	# verdeckte Siegpunktkarte verraten wird.
	for pi in players.size():
		if pi == active:
			continue
		if public_vp(pi) >= target:
			if not win_waiting.has(pi):
				win_waiting[pi] = true
				_emit("win_waiting", {"player": pi, "vp": public_vp(pi)})
		else:
			win_waiting.erase(pi)


# --- Bauplätze ---------------------------------------------------------------

func _distance_ok(v: int) -> bool:
	if buildings.has(v):
		return false
	for n in board.vertices[v].neighbors:
		if buildings.has(n):
			return false
	return true


func _touches_own_road(p: int, v: int) -> bool:
	for ei in board.vertices[v].edges:
		if roads.get(ei, -1) == p:
			return true
	return false


func _blocked_for(p: int, v: int) -> bool:
	return buildings.has(v) and buildings[v].player != p


func valid_settlement_spots(p: int) -> Array:
	var out: Array = []
	for v in board.vertices.size():
		if not _distance_ok(v):
			continue
		if is_setup() or _touches_own_road(p, v):
			out.append(v)
	return out


func valid_city_spots(p: int) -> Array:
	var out: Array = []
	for v in buildings:
		if buildings[v].player == p and not buildings[v].city:
			out.append(v)
	return out


func valid_road_spots(p: int) -> Array:
	var out: Array = []
	if phase == Phase.SETUP_ROAD:
		for ei in board.vertices[last_setup_settlement].edges:
			if not roads.has(ei):
				out.append(ei)
		return out
	for ei in board.edges.size():
		if roads.has(ei):
			continue
		var e = board.edges[ei]
		for v in [e.a, e.b]:
			if buildings.has(v) and buildings[v].player == p:
				out.append(ei)
				break
			if not _blocked_for(p, v) and _touches_own_road(p, v):
				out.append(ei)
				break
	return out


## Wo der Cursor beim Siedlungsbau starten soll: der Platz aus ids, der über eigene Straßen am weitesten
## von den eigenen Gebäuden entfernt liegt – das Ende der zuletzt verlängerten Straßenkette, nicht ein Platz
## mitten in der Kette. -1, wenn keiner der Plätze an einer eigenen Straße liegt.
func settlement_start_spot(p: int, ids: Array) -> int:
	var dist := {}
	var queue: Array = []
	for v in buildings:
		if buildings[v].player == p:
			dist[v] = 0
			queue.append(v)
	while not queue.is_empty():
		var v: int = queue.pop_front()
		for ei in board.vertices[v].edges:
			if roads.get(ei, -1) != p:
				continue
			var e = board.edges[ei]
			var n: int = e.b if e.a == v else e.a
			if not dist.has(n):
				dist[n] = dist[v] + 1
				queue.append(n)
	var best := -1
	for v in ids:
		if dist.has(int(v)) and (best < 0 or dist[int(v)] > dist[best]):
			best = int(v)
	return best


## Siedlungsplätze, die der Spieler gerade bezahlen kann (Kosten hängen beim Seefahrerbund vom Platz ab).
func affordable_settlement_spots(p: int) -> Array:
	var out: Array = []
	if players[p].settlements_left <= 0:
		return out
	for v in valid_settlement_spots(p):
		if can_afford(p, cost_of(p, "settlement", v)):
			out.append(v)
	return out


# --- Aufbau ------------------------------------------------------------------

## Reihenfolge festlegen: Zug- und Startaufstellungsreihenfolge (Schlange 1, 2, 3, 3, 2, 1).
func _set_order(order: Array) -> void:
	turn_order = order.duplicate()
	start_player = int(order[0])
	setup_order = order.duplicate()
	for k in range(order.size() - 1, -1, -1):
		setup_order.append(order[k])
	setup_step = 0
	active = setup_order[0]


# --- Startwurf ------------------------------------------------------------------

## Vor der Startaufstellung: Jeder würfelt reihum (Sitzreihenfolge); die höchste Summe setzt zuerst und beginnt.
func begin_start_roll() -> void:
	if phase != Phase.SETUP_SETTLEMENT or setup_step != 0:
		return
	var all: Array = []
	for i in players.size():
		all.append(i)
	start_groups = [all]
	start_round = 0
	_next_start_round()
	phase = Phase.START_ROLL


func _next_start_round() -> void:
	start_round += 1
	start_rolls.clear()
	start_pending.clear()
	for g in start_groups:
		if g.size() > 1:
			for p in g:
				start_pending.append(p)
	start_pending.sort()
	active = int(start_pending[0])


## Wurf um die Reihenfolge für den aktiven Spieler (Augen aus draw_dice, wie beim normalen Wurf).
func roll_for_order(forced := 0) -> Dictionary:
	if phase != Phase.START_ROLL:
		return _fail("Jetzt wird nicht um die Reihenfolge gewürfelt.")
	var dd := draw_dice(forced)
	pending_dice = []
	var sum: int = int(dd[0]) + int(dd[1])
	last_roll = [dd[0], dd[1]]
	var p := active
	start_rolls[p] = sum
	start_pending.erase(p)
	_emit("start_rolled", {"player": p, "dice": [dd[0], dd[1]], "sum": sum, "round": start_round})
	if not start_pending.is_empty():
		active = int(start_pending[0])
		return _ok()
	# Runde vorbei: offene Gruppen nach den neuen Summen aufteilen (absteigend, Gleichstand bleibt zusammen).
	var groups: Array = []
	var ties: Array = []
	for g in start_groups:
		if g.size() <= 1:
			groups.append(g)
			continue
		var sums: Array = []
		for q in g:
			if not sums.has(start_rolls[q]):
				sums.append(start_rolls[q])
		sums.sort()
		sums.reverse()
		for sv in sums:
			var part: Array = []
			for q in g:
				if start_rolls[q] == sv:
					part.append(q)
			groups.append(part)
			if part.size() > 1:
				ties.append(part)
	start_groups = groups
	if not ties.is_empty():
		_emit("start_tie", {"groups": ties})
		_next_start_round()
		return _ok()
	var order: Array = []
	for g in start_groups:
		order.append(g[0])
	_set_order(order)
	phase = Phase.SETUP_SETTLEMENT
	_emit("start_order", {"order": order})
	return _ok()


func place_setup_settlement(v: int) -> Dictionary:
	if phase != Phase.SETUP_SETTLEMENT:
		return _fail("Jetzt wird keine Siedlung gesetzt.")
	if v < 0 or v >= board.vertices.size() or not _distance_ok(v):
		return _fail("Hier darf keine Siedlung stehen.")
	buildings[v] = {"player": active, "city": false}
	players[active].settlements_left -= 1
	last_setup_settlement = v
	var gained := Res.empty()
	if setup_step >= players.size():
		for hi in board.vertices[v].hexes:
			var h = board.hexes[hi]
			if h.land and Res.TERRAIN_RES.has(h.terrain):
				var r: int = Res.TERRAIN_RES[h.terrain]
				gained[r] += _take_from_bank(active, r, 1)
	_emit("built", {"player": active, "kind": "settlement", "vertex": v, "gained": gained})
	phase = Phase.SETUP_ROAD
	return _ok()


func place_setup_road(ei: int) -> Dictionary:
	if phase != Phase.SETUP_ROAD:
		return _fail("Jetzt wird keine Straße gesetzt.")
	if not valid_road_spots(active).has(ei):
		return _fail("Die Straße muss an die neue Siedlung grenzen.")
	roads[ei] = active
	players[active].roads_left -= 1
	_emit("built", {"player": active, "kind": "road", "edge": ei})
	setup_step += 1
	if setup_step >= setup_order.size():
		active = start_player
		turn_number = 1
		_begin_turn()
	else:
		active = setup_order[setup_step]
		phase = Phase.SETUP_SETTLEMENT
	return _ok()


func _next_in_turn(p: int) -> int:
	var k := turn_order.find(p)
	if k < 0:
		return (p + 1) % players.size()
	return int(turn_order[(k + 1) % turn_order.size()])


## Alle Spieler ab p in Zugreihenfolge (p zuerst). Feste Reihenfolge, wenn mehrere gleichzeitig dran sind.
func players_from(p: int) -> Array:
	var out: Array = [p]
	var q := _next_in_turn(p)
	while q != p and out.size() < players.size():
		out.append(q)
		q = _next_in_turn(q)
	for i in players.size():
		if not out.has(i):
			out.append(i)
	return out


## Wer vor p am Zug war (Zugreihenfolge nach dem Startwurf, nicht die Sitzreihenfolge).
func prev_in_turn(p: int) -> int:
	var k := turn_order.find(p)
	if k < 0:
		return (p - 1 + players.size()) % players.size()
	return int(turn_order[(k - 1 + turn_order.size()) % turn_order.size()])


func _begin_turn() -> void:
	var p = players[active]
	p.ability_used_this_turn = false
	p.dev_played_this_turn = false
	var cd := int(p.ability().get("cooldown", 0))
	if cd > 0:
		p.ability_charge = mini(p.ability_charge + 1, cd)
	phase = Phase.ROLL
	_emit("turn", {"player": active, "turn": turn_number})
	_check_win()
	if phase != Phase.GAME_OVER and no_points_left():
		_end_by_points()


## Kann niemand mehr Punkte holen? Stapel leer, keine Siedlung und Stadt mehr baubar und kein Titel mehr
## zu gewinnen (Straßen und Wächter auf der Hand reichen nicht mehr). Dann endet die Partie ohne Ziel.
func no_points_left() -> bool:
	if not dev_deck.is_empty():
		return false
	var free_spot := false
	for v in board.vertices.size():
		if _distance_ok(v):
			free_spot = true
			break
	var road_min := int(cfg.get("longest_road_min", 5))
	var army_min := int(cfg.get("largest_army_min", 3))
	for pl in players:
		var p: int = pl.index
		if has_left(p):
			continue
		if pl.cities_left > 0 and not valid_city_spots(p).is_empty():
			return false
		var can_road: bool = pl.roads_left > 0 and not valid_road_spots(p).is_empty()
		if pl.settlements_left > 0 and free_spot and (can_road or not valid_settlement_spots(p).is_empty()):
			return false
		if can_road and longest_road_holder != p:
			var top := road_min - 1
			for o in players:
				if o.index != p:
					top = maxi(top, road_length(o.index))
			if road_length(p) + pl.roads_left > top:
				return false
		var guards: int = pl.dev_count("guard")
		if guards > 0 and largest_army_holder != p:
			var most := army_min - 1
			for o in players:
				if o.index != p:
					most = maxi(most, o.played_guards)
			if pl.played_guards + guards > most:
				return false
	return true


## Partie ohne erreichbares Ziel beenden: es gewinnt, wer die meisten Punkte hat, bei Gleichstand wer
## sie zuletzt erreicht hat.
func _end_by_points() -> void:
	var best := -1
	for pl in players:
		var p: int = pl.index
		if has_left(p):
			continue
		if best < 0 or total_vp(p) > total_vp(best) or (total_vp(p) == total_vp(best) and pl.vp_turn > players[best].vp_turn):
			best = p
	if best < 0:
		return
	winner = best
	phase = Phase.GAME_OVER
	_emit("win", {"player": best, "vp": total_vp(best), "no_points_left": true})


# --- Würfeln, Produktion, Sturm ---------------------------------------------

## Zieht die Augen des nächsten Wurfs vorab aus dem Spiel-Zufall, damit die Anzeige die Würfel mit
## dieser Augenzahl landen lassen kann; roll() übernimmt sie. Mehrfacher Aufruf liefert dieselben Augen.
## forced (2–12) legt die Summe fest (Tutorial).
func draw_dice(forced := 0) -> Array:
	if pending_dice.is_empty():
		var d1 := rng.randi_range(1, 6)
		var d2 := rng.randi_range(1, 6)
		if forced >= 2 and forced <= 12:
			d1 = clampi(forced - 1, 1, 6)
			d2 = forced - d1
		pending_dice = [d1, d2]
	return pending_dice.duplicate()


func roll(forced := 0) -> Dictionary:
	if phase != Phase.ROLL:
		return _fail("Jetzt wird nicht gewürfelt.")
	var dd := draw_dice(forced)
	pending_dice = []
	var d1: int = dd[0]
	var d2: int = dd[1]
	last_roll = [d1, d2]
	var sum := d1 + d2
	_emit("rolled", {"player": active, "dice": [d1, d2], "sum": sum})
	if sum == 7:
		_start_seven()
	else:
		_produce(sum)
		phase = Phase.MAIN
	return _ok()


func _produce(sum: int) -> void:
	var demand: Array = []
	for p in players:
		demand.append(Res.empty())
	for hi in board.hexes.size():
		var h = board.hexes[hi]
		if not h.land or h.number != sum or not Res.TERRAIN_RES.has(h.terrain):
			continue
		var r: int = Res.TERRAIN_RES[h.terrain]
		for v in h.vertices:
			if v < 0 or not buildings.has(v):
				continue
			var b = buildings[v]
			var amount := 2 if b.city else 1
			if hi == storm_hex:
				amount = int(players[b.player].mod("storm_yield_per_building", 0))
			demand[b.player][r] += amount
	var gains: Array = []
	var lost: Array = []
	for p in players:
		gains.append(Res.empty())
		lost.append(Res.empty())
	for r in Res.COUNT:
		var bank_before: int = bank[r]
		var need := 0
		var takers := 0
		for pi in players.size():
			need += demand[pi][r]
			if demand[pi][r] > 0:
				takers += 1
		if need == 0:
			continue
		if need <= bank[r] or takers == 1:
			for pi in players.size():
				if demand[pi][r] > 0:
					gains[pi][r] = _take_from_bank(pi, r, demand[pi][r])
					lost[pi][r] = demand[pi][r] - gains[pi][r]
			if need > bank_before:
				_emit("shortage", {"resource": r, "part": true})
		else:
			for pi in players.size():
				lost[pi][r] = demand[pi][r]
			_emit("shortage", {"resource": r})
	# lost: stünde zu, aber die Bank hat es nicht.
	_emit("produced", {"gains": gains, "lost": lost})


func discard_limit(p: int) -> int:
	return int(players[p].mod("discard_more_than", cfg.get("discard_more_than", 7)))


func _start_seven() -> void:
	discard_queue.clear()
	discard_needed.clear()
	var hands: Array = []
	for pi in players.size():
		var n: int = players[pi].card_count()
		var lim := discard_limit(pi)
		var must := n / 2 if n > lim else 0
		if must > 0:
			discard_needed[pi] = must
		hands.append({"player": pi, "cards": n, "limit": lim, "discard": must})
	# Feste Reihenfolge (docs/reihenfolge.md): wer würfelt zuerst, dann in Zugreihenfolge weiter.
	for pi in players_from(active):
		if discard_needed.has(pi):
			discard_queue.append(pi)
	# Für Protokoll und Tests: wer bei dieser 7 wie viele Karten hat, ab wann er abwirft und wie viele.
	_emit("seven", {"hands": hands})
	return_phase = Phase.MAIN
	if discard_queue.is_empty():
		phase = Phase.MOVE_STORM
	else:
		phase = Phase.DISCARD
		_emit("discard_needed", {"players": discard_queue.duplicate()})


func discarding_player() -> int:
	return discard_queue[0] if phase == Phase.DISCARD and not discard_queue.is_empty() else -1


func discard(p: int, amounts: Array) -> Dictionary:
	if discarding_player() != p:
		return _fail("Dieser Spieler wirft gerade nicht ab.")
	if Res.total(amounts) != int(discard_needed[p]):
		return _fail("Es müssen genau %d Karten abgeworfen werden." % discard_needed[p])
	if not Res.covers(players[p].res, amounts):
		return _fail("So viele Karten hast du nicht.")
	_pay(p, amounts)
	discard_queue.pop_front()
	_emit("discarded", {"player": p, "count": Res.total(amounts), "amounts": amounts.duplicate()})
	if discard_queue.is_empty():
		phase = Phase.MOVE_STORM
	return _ok()


func valid_storm_hexes() -> Array:
	var out: Array = []
	for hi in board.land_hexes():
		if hi != storm_hex:
			out.append(hi)
	return out


func move_storm(hi: int) -> Dictionary:
	if phase != Phase.MOVE_STORM:
		return _fail("Der Sturm wird gerade nicht versetzt.")
	if not valid_storm_hexes().has(hi):
		return _fail("Der Sturm muss auf ein anderes Landfeld.")
	var old := storm_hex
	storm_hex = hi
	_emit("storm", {"player": active, "hex": hi, "from": old})
	steal_candidates.clear()
	for v in board.hexes[hi].vertices:
		if v >= 0 and buildings.has(v):
			var owner: int = buildings[v].player
			if owner != active and not steal_candidates.has(owner) and players[owner].card_count() > 0:
				steal_candidates.append(owner)
	if steal_candidates.is_empty():
		phase = return_phase
	elif steal_candidates.size() == 1 and not steal_pick.has(active):
		_steal_from(steal_candidates[0])
		phase = return_phase
	else:
		phase = Phase.STEAL
	_check_win()
	return _ok()


func steal(victim: int) -> Dictionary:
	if phase != Phase.STEAL or not steal_candidates.has(victim):
		return _fail("Von diesem Spieler kann nicht gezogen werden.")
	_steal_from(victim)
	phase = return_phase
	return _ok()


## Zieht dem Opfer bis zu count zufällige Karten (Sturm: immer 1).
func _steal_from(victim: int, count := 1, by := "") -> void:
	var got := 0
	var cards: Array = []
	for i in count:
		var r := _random_card(victim)
		if r < 0:
			break
		players[victim].res[r] -= 1
		players[active].res[r] += 1
		got += 1
		cards.append(r)
	# cards: welche Rohstoffe gezogen wurden. Öffentlich nur bei „Rohstoffe offen“, sonst nur für Dieb/Opfer (Anzeige entscheidet).
	# by: "ability" bei der Kaperfahrt (eigener Ton), sonst leer.
	_emit("stolen", {"player": active, "victim": victim, "count": got, "cards": cards, "by": by})


func _random_card(p: int) -> int:
	var n: int = players[p].card_count()
	if n == 0:
		return -1
	var pick := rng.randi_range(0, n - 1)
	for r in Res.COUNT:
		pick -= players[p].res[r]
		if pick < 0:
			return r
	return -1


# --- Bauen -------------------------------------------------------------------

func _require_main() -> String:
	if phase != Phase.MAIN:
		return "Das geht gerade nicht."
	return ""


func build_road(ei: int) -> Dictionary:
	var u := _undo_begin()
	var r := _build_road(ei)
	if r.ok:
		_undo_push(u, "road")
	return r


func _build_road(ei: int) -> Dictionary:
	var e := _require_main()
	if e != "":
		return _fail(e)
	if players[active].roads_left <= 0:
		return _fail("Keine Straßen mehr übrig.")
	if not valid_road_spots(active).has(ei):
		return _fail("Hier kann keine Straße gebaut werden.")
	var cost := cost_of(active, "road")
	if not can_afford(active, cost):
		return _fail("Zu wenig Rohstoffe.")
	_pay(active, cost)
	_place_road(ei)
	return _ok()


func _place_road(ei: int) -> void:
	roads[ei] = active
	players[active].roads_left -= 1
	_emit("built", {"player": active, "kind": "road", "edge": ei})
	_update_longest_road()
	_check_win()


func build_settlement(v: int) -> Dictionary:
	var u := _undo_begin()
	var r := _build_settlement(v)
	if r.ok:
		_undo_push(u, "settlement")
	return r


func _build_settlement(v: int) -> Dictionary:
	var e := _require_main()
	if e != "":
		return _fail(e)
	if players[active].settlements_left <= 0:
		return _fail("Keine Siedlungen mehr übrig.")
	if not valid_settlement_spots(active).has(v):
		return _fail("Hier kann keine Siedlung gebaut werden.")
	var cost := cost_of(active, "settlement", v)
	if not can_afford(active, cost):
		return _fail("Zu wenig Rohstoffe.")
	_pay(active, cost)
	buildings[v] = {"player": active, "city": false}
	players[active].settlements_left -= 1
	_emit("built", {"player": active, "kind": "settlement", "vertex": v})
	_update_longest_road()
	_check_win()
	return _ok()


func build_city(v: int) -> Dictionary:
	var u := _undo_begin()
	var r := _build_city(v)
	if r.ok:
		_undo_push(u, "city")
	return r


func _build_city(v: int) -> Dictionary:
	var e := _require_main()
	if e != "":
		return _fail(e)
	if players[active].cities_left <= 0:
		return _fail("Keine Städte mehr übrig.")
	if not valid_city_spots(active).has(v):
		return _fail("Eine Stadt ersetzt eine eigene Siedlung.")
	var cost := cost_of(active, "city")
	if not can_afford(active, cost):
		return _fail("Zu wenig Rohstoffe.")
	_pay(active, cost)
	buildings[v].city = true
	players[active].settlements_left += 1
	players[active].cities_left -= 1
	_emit("built", {"player": active, "kind": "city", "vertex": v})
	_check_win()
	return _ok()


func buy_dev() -> Dictionary:
	var e := _require_main()
	if e != "":
		return _fail(e)
	if dev_deck.is_empty():
		return _fail("Keine Entwicklungskarten mehr.")
	var cost := cost_of(active, "dev")
	if not can_afford(active, cost):
		return _fail("Zu wenig Rohstoffe.")
	_pay(active, cost)
	var t: String = dev_deck.pop_back()
	players[active].dev_cards.append({"type": t, "turn": turn_number})
	_emit("dev_bought", {"player": active})
	_check_win()
	return _ok()


# --- Handel ------------------------------------------------------------------

func has_harbor(p: int, h: int) -> bool:
	var harbor = board.harbors[h]
	for v in harbor.vertices:
		if buildings.has(v) and buildings[v].player == p:
			return true
	if players[p].mod("harbor_via_road", false):
		for v in harbor.vertices:
			if _touches_own_road(p, v):
				return true
	return false


## Tauschkurs für einen Rohstoff: Bank, Volk und Häfen eingerechnet.
func trade_rate(p: int, r: int) -> int:
	var rate := int(players[p].mod("bank_rate", cfg.get("trade", {}).get("bank_rate", 4)))
	for h in board.harbors.size():
		var harbor = board.harbors[h]
		if (harbor.resource == -1 or harbor.resource == r) and has_harbor(p, h):
			rate = mini(rate, int(harbor.rate))
	return rate


func bank_trade(give: int, get_res: int) -> Dictionary:
	var u := _undo_begin()
	var r := _bank_trade(give, get_res)
	if r.ok:
		_undo_push(u, "bank_trade")
	return r


func _bank_trade(give: int, get_res: int) -> Dictionary:
	var e := _require_main()
	if e != "":
		return _fail(e)
	if give == get_res:
		return _fail("Wähle zwei verschiedene Rohstoffe.")
	var rate := trade_rate(active, give)
	if players[active].res[give] < rate:
		return _fail("Du brauchst %d %s." % [rate, Res.NAMES[give]])
	if bank[get_res] < 1:
		return _fail("Die Bank hat kein %s mehr." % Res.NAMES[get_res])
	var cost := Res.empty()
	cost[give] = rate
	_pay(active, cost)
	_take_from_bank(active, get_res, 1)
	_emit("bank_trade", {"player": active, "give": give, "rate": rate, "get": get_res})
	return _ok()


func propose_trade(to: int, give: Array, want: Array) -> Dictionary:
	var e := _require_main()
	if e != "":
		return _fail(e)
	if to == active or to < 0 or to >= players.size() or has_left(to):
		return _fail("Ungültiger Handelspartner.")
	if give.size() != Res.COUNT or want.size() != Res.COUNT or give.min() < 0 or want.min() < 0:
		return _fail("Ungültige Mengen.")
	if Res.total(give) == 0 or Res.total(want) == 0:
		return _fail("Beide Seiten müssen etwas geben.")
	if not can_afford(active, give):
		return _fail("So viel hast du nicht.")
	if not hidden_hands and not can_afford(to, want):
		return _fail("%s kann das nicht bezahlen." % players[to].display_name())
	# Kennung "n" des Angebots: Eine Antwort, die sie nennt, gilt nur für genau dieses Angebot – online kommt so
	# kein „Ja“ zu einem zurückgezogenen, inzwischen anderen Angebot an. Aus dem Inhalt abgeleitet (Zug, Partner,
	# Mengen), damit sie mit dem Spielstand übereinstimmt; ein gleiches Angebot neu gestellt ist dasselbe Angebot.
	var n := hash([turn_number, active, to, give, want]) & 0x3fffffff
	pending_trade = {"from": active, "to": to, "give": give.duplicate(), "want": want.duplicate(), "n": n}
	phase = Phase.TRADE_PENDING
	_emit("trade_offer", {"from": active, "to": to, "give": give, "want": want})
	return _ok()


## Mitspieler des aktiven Spielers, die want bezahlen können (nur an sie geht ein Angebot).
func trade_partners(want: Array) -> Array:
	var out: Array = []
	for o in players:
		if o.index != active and can_afford(o.index, want):
			out.append(o.index)
	return out


func trade_target_can_pay() -> bool:
	return phase == Phase.TRADE_PENDING and can_afford(pending_trade.to, pending_trade.want)


## reason: kurze Begründung des Empfängers (Computer), steht im Ereignis fürs Protokoll.
## n: Nummer des Angebots, auf das geantwortet wird (-1 = das offene, wie es ist).
func respond_trade(accept: bool, reason := "", n := -1) -> Dictionary:
	if phase != Phase.TRADE_PENDING:
		return _fail("Es gibt kein offenes Angebot.")
	if n >= 0 and n != int(pending_trade.get("n", -1)):
		return _fail("Dieses Angebot gilt nicht mehr.")
	var t := pending_trade
	phase = Phase.MAIN
	pending_trade = {}
	if accept:
		if not can_afford(t.to, t.want) or not can_afford(t.from, t.give):
			_emit("trade_declined", {"from": t.from, "to": t.to})
			return _fail("Der Handel kann nicht bezahlt werden.")
		for r in Res.COUNT:
			players[t.from].res[r] += t.want[r] - t.give[r]
			players[t.to].res[r] += t.give[r] - t.want[r]
		_emit("trade_done", {"from": t.from, "to": t.to, "give": t.give, "want": t.want, "reason": reason})
	else:
		_emit("trade_declined", {"from": t.from, "to": t.to, "reason": reason})
	return _ok()


## Der Anbieter zieht sein offenes Angebot zurück (der Gefragte antwortet nicht, ist weg oder überlegt zu lange).
func cancel_trade() -> Dictionary:
	if phase != Phase.TRADE_PENDING:
		return _fail("Es gibt kein offenes Angebot.")
	var t := pending_trade
	phase = Phase.MAIN
	pending_trade = {}
	_emit("trade_withdrawn", {"from": t.from, "to": t.to})
	return _ok()


# --- Entwicklungskarten -------------------------------------------------------

func playable_dev_types(p: int) -> Array:
	var out: Array = []
	if phase != Phase.MAIN or p != active or players[p].dev_played_this_turn:
		return out
	var strict: bool = cfg.get("dev_not_in_turn_bought", true)
	for c in players[p].dev_cards:
		if c.type == "victory_point" or out.has(c.type):
			continue
		if strict and int(c.turn) >= turn_number:
			continue
		out.append(c.type)
	return out


## Warum eine spielbare Karte gerade nichts bewirken könnte ("" = geht): Wegebau ohne Straße oder Platz,
## Fund bei fast leerer Bank. Die Kartenansicht graut sie damit aus, statt erst beim Ausspielen abzulehnen.
func dev_block_reason(p: int, type: String) -> String:
	match type:
		"road_building":
			if players[p].roads_left <= 0:
				return "keine Straßen mehr übrig"
			if valid_road_spots(p).is_empty():
				return "kein freier Platz für eine Straße"
		"discovery":
			if Res.total(bank) < 2:
				return "die Bank hat zu wenig Rohstoffe"
	return ""


## args: discovery -> {"res": [r1, r2]}, monopoly -> {"res": r}
func play_dev(type: String, args := {}) -> Dictionary:
	if not playable_dev_types(active).has(type):
		return _fail("Diese Karte kann jetzt nicht ausgespielt werden.")
	var p = players[active]
	match type:
		"discovery":
			var picks: Array = args.get("res", [])
			if picks.size() != 2:
				return _fail("Wähle zwei Rohstoffe.")
			var need := Res.empty()
			for r in picks:
				need[int(r)] += 1
			if not Res.covers(bank, need):
				return _fail("Die Bank hat diese Rohstoffe nicht.")
		"monopoly":
			if int(args.get("res", -1)) < 0:
				return _fail("Wähle einen Rohstoff.")
		"road_building":
			if p.roads_left <= 0 or valid_road_spots(active).is_empty():
				return _fail("Du kannst gerade keine Straße bauen.")
	for i in p.dev_cards.size():
		if p.dev_cards[i].type == type:
			p.dev_cards.remove_at(i)
			break
	p.dev_played_this_turn = true
	_emit("dev_played", {"player": active, "type": type})
	match type:
		"guard":
			p.played_guards += 1
			_update_largest_army()
			return_phase = Phase.MAIN
			phase = Phase.MOVE_STORM
			_check_win()
		"road_building":
			_start_free_roads(2, "dev")
		"discovery":
			var gained := Res.empty()
			for r in args.res:
				gained[int(r)] += _take_from_bank(active, int(r), 1)
			_emit("discovered", {"player": active, "gained": gained})
		"monopoly":
			var r := int(args.res)
			var got := 0
			var taken: Array = []
			for o in players:
				taken.append(0)
				if o.index != active:
					taken[o.index] = int(o.res[r])
					got += o.res[r]
					o.res[r] = 0
			p.res[r] += got
			_emit("monopoly", {"player": active, "resource": r, "count": got, "taken": taken})
	return _ok()


func _start_free_roads(n: int, source: String) -> void:
	free_roads = mini(n, players[active].roads_left)
	free_roads_source = source
	phase = Phase.ROAD_BUILDING if free_roads > 0 else Phase.MAIN


func build_free_road(ei: int) -> Dictionary:
	if phase != Phase.ROAD_BUILDING:
		return _fail("Jetzt gibt es keine Gratis-Straße.")
	if not valid_road_spots(active).has(ei):
		return _fail("Hier kann keine Straße gebaut werden.")
	_place_road(ei)
	free_roads -= 1
	if phase == Phase.ROAD_BUILDING and (free_roads <= 0 or players[active].roads_left <= 0 or valid_road_spots(active).is_empty()):
		free_roads = 0
		phase = Phase.MAIN
	return _ok()


func finish_free_roads() -> Dictionary:
	if phase != Phase.ROAD_BUILDING:
		return _fail("Jetzt gibt es keine Gratis-Straße.")
	free_roads = 0
	phase = Phase.MAIN
	return _ok()


# --- Volksfähigkeiten ----------------------------------------------------------

func ability_cooldown(p: int) -> int:
	return int(players[p].ability().get("cooldown", 0))


func ability_ready(p: int) -> bool:
	var cd := ability_cooldown(p)
	return cd > 0 and players[p].ability_charge >= cd and not players[p].ability_used_this_turn


## Warum die Fähigkeit gerade nicht geht; leer, wenn sie nutzbar ist.
func ability_block_reason(p: int) -> String:
	var pl = players[p]
	if pl.ability().is_empty():
		return "Keine Fähigkeit."
	if pl.ability_used_this_turn:
		return "Diesen Zug schon genutzt."
	var left := ability_cooldown(p) - int(pl.ability_charge)
	if left > 0:
		return "Noch %d %s." % [left, "Zug" if left == 1 else "Züge"]
	if p == active and phase == Phase.ROAD_BUILDING:
		return "Erst die Gratis-Straßen bauen."
	if phase != Phase.MAIN or p != active:
		return "Nur im eigenen Zug nach dem Würfeln."
	match pl.ability().get("id", ""):
		"market_day":
			var n := ability_amount(p)
			if not range(Res.COUNT).any(func(r): return pl.res[r] >= n):
				return "Keine Rohstoffe zum Tauschen." if n == 1 else "Von keinem Rohstoff %d Karten zum Tauschen." % n
		"deep_shaft":
			if not _has_building_at_terrain(p, "mountains"):
				return "Kein eigenes Gebäude am Gebirge."
			if bank[Res.ORE] <= 0:
				return "Die Bank hat kein Erz mehr."
		"pathfinder":
			if pl.roads_left <= 0 or valid_road_spots(p).is_empty():
				return "Keine Straße möglich."
		"privateer":
			if privateer_targets(p).is_empty():
				return "Niemand mit mehr Siegpunkten und Karten."
	return ""


## Menge einer Volksfähigkeit ("amount" in balance.json, Standard 1).
func ability_amount(p: int) -> int:
	return maxi(1, int(players[p].ability().get("amount", 1)))


func _has_building_at_terrain(p: int, terrain: String) -> bool:
	for v in buildings:
		if buildings[v].player != p:
			continue
		for hi in board.vertices[v].hexes:
			if board.hexes[hi].terrain == terrain:
				return true
	return false


## Kaperfahrt: Ziele mit mehr sichtbaren Siegpunkten und mindestens 1 Karte.
func privateer_targets(p: int) -> Array:
	var out: Array = []
	for o in players:
		if o.index != p and public_vp(o.index) > public_vp(p) and o.card_count() > 0:
			out.append(o.index)
	return out


## args: market_day -> {"give": r, "get": r}, privateer -> {"victim": i}
func use_ability(args := {}) -> Dictionary:
	var reason := ability_block_reason(active)
	if reason != "":
		return _fail(reason)
	var p = players[active]
	var id: String = p.ability().get("id", "")
	var n := ability_amount(active)
	var gained := Res.empty()
	var paid := Res.empty()
	match id:
		"market_day":
			var give := int(args.get("give", -1))
			var get_res := int(args.get("get", -1))
			if give < 0 or get_res < 0 or give == get_res:
				return _fail("Wähle zwei verschiedene Rohstoffe.")
			if p.res[give] < n:
				return _fail("Du hast zu wenig %s." % Res.NAMES[give])
			if bank[get_res] < n:
				return _fail("Die Bank hat zu wenig %s." % Res.NAMES[get_res])
			var c := Res.empty()
			c[give] = n
			_pay(active, c)
			paid = c
			gained[get_res] += _take_from_bank(active, get_res, n)
		"deep_shaft":
			gained[Res.ORE] += _take_from_bank(active, Res.ORE, n)
		"pathfinder":
			_start_free_roads(n, "ability")
		"privateer":
			var victim := int(args.get("victim", -1))
			if not privateer_targets(active).has(victim):
				return _fail("Von diesem Spieler kann nicht gezogen werden.")
			_steal_from(victim, n, "ability")
		_:
			return _fail("Unbekannte Fähigkeit.")
	p.ability_charge = 0
	p.ability_used_this_turn = true
	_emit("ability", {"player": active, "id": id, "gained": gained, "paid": paid})
	return _ok()


## Preis der nächsten Stufe der Volksfähigkeit ("level_costs" in balance.json); leer auf der höchsten Stufe.
func ability_level_cost(p: int) -> Array:
	var pl = players[p]
	var costs: Array = pl.people.get("ability", {}).get("level_costs", [])
	var i: int = pl.ability_level() - 1
	if pl.ability_level() >= pl.ability_max_level() or i >= costs.size():
		return []
	return Res.from_dict(costs[i])


## Warum die nächste Stufe gerade nicht gekauft werden kann; leer, wenn es geht.
func ability_level_block_reason(p: int) -> String:
	var cost := ability_level_cost(p)
	if cost.is_empty():
		return "Höchste Stufe erreicht."
	if phase != Phase.MAIN or p != active:
		return "Nur im eigenen Zug nach dem Würfeln."
	if not can_afford(p, cost):
		return "Zu wenig Rohstoffe."
	return ""


## Nächste Stufe der Volksfähigkeit kaufen (wie ein Bau).
func buy_ability_level() -> Dictionary:
	var u := _undo_begin()
	var r := _buy_ability_level()
	if r.ok:
		_undo_push(u, "ability_level")
	return r


func _buy_ability_level() -> Dictionary:
	var e := _require_main()
	if e != "":
		return _fail(e)
	var reason := ability_level_block_reason(active)
	if reason != "":
		return _fail(reason)
	var cost := ability_level_cost(active)
	_pay(active, cost)
	players[active].ability_bought += 1
	_emit("ability_level", {"player": active, "level": players[active].ability_level(), "paid": cost})
	return _ok()


# --- Zugende -------------------------------------------------------------------

func end_turn() -> Dictionary:
	var e := _require_main()
	if e != "":
		return _fail(e)
	active = _next_in_turn(active)
	turn_number += 1
	_begin_turn()
	return _ok()


## Hat Spieler p die Partie verlassen („ohne ihn weiter“)? Seine Figuren bleiben, er ist nie mehr am Zug.
func has_left(p: int) -> bool:
	return phase != Phase.SETUP_SETTLEMENT and phase != Phase.SETUP_ROAD and phase != Phase.START_ROLL \
		and not turn_order.is_empty() and not turn_order.has(p)


## Warum Spieler p jetzt nicht ohne Ersatz aussteigen kann; "" = es geht.
func leave_block(p: int) -> String:
	if p < 0 or p >= players.size() or has_left(p):
		return "Das geht gerade nicht."
	if phase in [Phase.SETUP_SETTLEMENT, Phase.SETUP_ROAD, Phase.START_ROLL] or turn_order.is_empty():
		return "Erst nach dem Aufbau möglich."
	if turn_order.size() <= 2:
		return "Mindestens zwei Spieler müssen weiterspielen."
	if phase == Phase.GAME_OVER:
		return "Die Partie ist vorbei."
	if p == active and phase != Phase.ROLL and phase != Phase.MAIN:
		return "Erst nach diesem Schritt möglich."
	if phase == Phase.DISCARD and discard_queue.has(p):
		return "Erst nach dem Abwerfen möglich."
	if phase == Phase.TRADE_PENDING:
		return "Erst nach dem Handelsangebot möglich."
	return ""


## Spieler p steigt aus, ohne dass jemand übernimmt (Brettspiel-Konvention): Figuren und Siegpunkte bleiben auf
## dem Brett, Rohstoffe gehen zurück in die Bank, nicht ausgespielte Entwicklungskarten unter den Stapel. War er
## am Zug, ist der Nächste dran.
func leave(p: int) -> Dictionary:
	var e := leave_block(p)
	if e != "":
		return _fail(e)
	var pl = players[p]
	var back: Array = pl.res.duplicate()
	for r in pl.res.size():
		bank[r] += int(pl.res[r])
		pl.res[r] = 0
	for c in pl.dev_cards:
		dev_deck.insert(0, str(c.type))
	pl.dev_cards.clear()
	var was_active := p == active
	var next := _next_in_turn(p)
	turn_order.erase(p)
	# Stieg er aus, während der Dieb sein Opfer wählt, ist er (ohne Karten) kein Opfer mehr.
	steal_candidates.erase(p)
	if phase == Phase.STEAL and steal_candidates.is_empty():
		phase = return_phase
	_emit("left", {"player": p, "res": back})
	if was_active:
		active = next
		turn_number += 1
		_begin_turn()
	return _ok()


# --- Sonderpunkte ---------------------------------------------------------------

func road_length(p: int) -> int:
	var best := 0
	var starts := {}
	for ei in roads:
		if roads[ei] == p:
			starts[board.edges[ei].a] = true
			starts[board.edges[ei].b] = true
	for v in starts:
		best = maxi(best, _dfs(p, v, {}))
	return best


func _dfs(p: int, v: int, used: Dictionary) -> int:
	var best := 0
	for ei in board.vertices[v].edges:
		if roads.get(ei, -1) != p or used.has(ei):
			continue
		var o := board.other_end(ei, v)
		used[ei] = true
		var length := 1
		if not _blocked_for(p, o):
			length += _dfs(p, o, used)
		used.erase(ei)
		best = maxi(best, length)
	return best


func _update_longest_road() -> void:
	var minimum := int(cfg.get("longest_road_min", 5))
	var lengths: Array = []
	var top := 0
	for pi in players.size():
		lengths.append(road_length(pi))
		top = maxi(top, lengths[pi])
	var old := longest_road_holder
	if old >= 0 and lengths[old] == top and top >= minimum:
		return
	var leaders: Array = []
	for pi in players.size():
		if lengths[pi] == top:
			leaders.append(pi)
	longest_road_holder = leaders[0] if top >= minimum and leaders.size() == 1 else -1
	if longest_road_holder != old:
		_emit("longest_road", {"player": longest_road_holder, "length": top})


func _update_largest_army() -> void:
	var minimum := int(cfg.get("largest_army_min", 3))
	var p = players[active]
	if p.played_guards < minimum or largest_army_holder == active:
		return
	if largest_army_holder >= 0 and players[largest_army_holder].played_guards >= p.played_guards:
		return
	largest_army_holder = active
	_emit("largest_army", {"player": active, "count": p.played_guards})
