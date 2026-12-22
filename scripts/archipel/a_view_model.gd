extends RefCounted
## Brücke zwischen dem Archipel-Regelkern und der heutigen Brett-Ansicht (scripts/view/board_view.gd).
## Die Ansicht liest board, roads, buildings, storm_hex und players; hier bekommt sie genau das.
## Felder im Nebel erscheinen als Meer; deckt jemand etwas auf, wird die Ansicht neu gebaut.

const HexBoard = preload("res://scripts/core/hex_board.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AMonumentSite = preload("res://scripts/archipel/a_monument_site.gd")

var board: HexBoard
var roads := {}
var buildings := {}
var storm_hex := -1
var players: Array = []
var winner := -1
## Monument-Stufen je Spieler: der Siegfortschritt, nach dem die Siegtafel ordnet (total_vp).
var stages: Array = []
var cfg := {}
var _shown := {}


static func load_peoples() -> Dictionary:
	var f := FileAccess.open("res://data/balance.json", FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d.get("peoples", {}) if d is Dictionary else {}


func setup(g: AGame) -> void:
	var peoples := load_peoples()
	players.clear()
	for p in g.players.size():
		var ps := PlayerState.new()
		ps.index = p
		ps.player_name = str(g.players[p].name)
		ps.people_id = str(g.players[p].people)
		ps.people = peoples.get(ps.people_id, {})
		players.append(ps)
	refresh(g)


## Gleicht mit dem Spielstand ab. Liefert true, wenn neues Land sichtbar wurde (Ansicht neu bauen).
func refresh(g: AGame) -> bool:
	roads.clear()
	for ei in g.road.size():
		if g.road[ei] >= 0:
			roads[ei] = g.road[ei]
	buildings.clear()
	for vi in g.village.size():
		if g.village[vi] >= 0:
			buildings[vi] = {"player": g.village[vi], "city": false}
	storm_hex = g.storm_hex
	stages = g.players.map(func(pl): return int(pl.monument))
	winner = g.winner
	var changed := board == null
	for hi in g.board.hexes.size():
		var vis: bool = g.board.hexes[hi].land and g.visible.has(hi)
		if vis != _shown.has(hi):
			changed = true
	if changed:
		_rebuild_board(g)
	return changed


func total_vp(i: int) -> int:
	return int(stages[i]) if i >= 0 and i < stages.size() else 0


func _rebuild_board(g: AGame) -> void:
	board = HexBoard.new()
	board.radius = g.board.radius
	board.hex_at = g.board.hex_at
	board.vertices = g.board.vertices
	board.edges = g.board.edges
	board.harbors = []
	board.deco_boats = false
	for pl in g.players:
		board.no_deco.append(AMonumentSite.sea_hex(g.board, int(pl.home)))
	# Der Handelshafen der Hauptinsel erscheint mit Steg und Schild wie im klassischen Spiel, sobald sein Ufer aufgedeckt ist.
	if g.port_visible():
		board.harbors.append(g.board.trade_port)
	_shown.clear()
	for hi in g.board.hexes.size():
		var h: Dictionary = g.board.hexes[hi].duplicate()
		if h.land and g.visible.has(hi):
			_shown[hi] = true
			if h.terrain == "market" or h.terrain == "homefield":
				h.terrain = "desert"
		else:
			h.land = false
			h.terrain = "sea"
			h.number = 0
		board.hexes.append(h)
