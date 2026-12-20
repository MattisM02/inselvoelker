extends RefCounted
## Die eine Stelle, an der aus einem Ereignis des Regelkerns (a_game.gd) wird, was bei wem angekommen ist. Schilder,
## Protokoll, „Seit deinem Zug“ und Statistik lesen nur hier, damit alle dasselbe zeigen: genau das, was im Lager liegt.
## Geprüft in tests/ertrag_tests.gd gegen die wirkliche Änderung des Vorrats.

const AGame = preload("res://scripts/archipel/a_game.gd")

## Ereignisse, die Güter schenken (Schild an der Tafel). Tausch und Herstellung zeigt das Spiel als Kartenflug.
const FREE: Array[String] = ["yield", "fleiss", "shipped", "ship_arrived", "provisioned", "revealed"]


## Je betroffenem Spieler {player, stock: [10] jetzt im Lager, lost: [10] verfallen (kein Platz),
## harbor: {Insel: [10]} wartet im fremden Hafen, harbor_lost: {Insel: [10]}}.
static func of(g: AGame, kind: String, d: Dictionary) -> Array:
	var by := {}
	var p := int(d.get("player", -1))
	match kind:
		"yield":
			for e in d.get("gains", []):
				var row := _row(by, int(e.player))
				var kept := int(e.kept)
				var lost := int(e.n) - kept
				if bool(e.get("depot", false)):
					var island := int(g.board.hexes[int(e.hex)].island)
					_harbor(row.harbor, island)[int(e.good)] += kept
					_harbor(row.harbor_lost, island)[int(e.good)] += lost
				else:
					row.stock[int(e.good)] += kept
					row.lost[int(e.good)] += lost
		"fleiss":
			_row(by, p).stock[int(d.good)] += 1
		"shipped", "ship_arrived":
			_add(_row(by, p).stock, d.goods)
		"provisioned":
			for island in d.get("gains", {}):
				_add(_row(by, p).stock, d.gains[island])
		"revealed":
			_add(_row(by, p).stock, d.get("bonus", AGame.empty()))
			_add(_row(by, p).lost, d.get("bonus_lost", AGame.empty()))
		"bank_trade":
			var kept := int(d.get("kept", 1))
			_row(by, p).stock[int(d.get("get"))] += kept
			_row(by, p).lost[int(d.get("get"))] += 1 - kept
		"player_trade":
			for side in [[p, d.get("get"), d.get("kept", d.get("get"))], [int(d.other), d.give, d.get("other_kept", d.give)]]:
				_add(_row(by, side[0]).stock, side[2])
				for i in AGame.GOODS:
					_row(by, side[0]).lost[i] += int(side[1][i]) - int(side[2][i])
		"crafted":
			_row(by, p).stock[AGame.RAW + int(d.ware)] += int(d.made)
			_row(by, p).lost[AGame.RAW + int(d.ware)] += int(d.get("lost", 0))
	return by.values()


## Güter, die der Spieler bei diesem Ereignis abgegeben hat (nur Tausch und Herstellung; Bauen kostet immer).
static func paid(kind: String, d: Dictionary, p: int) -> Array:
	var out := AGame.empty()
	if kind == "bank_trade" and p == int(d.player):
		out[int(d.give)] = int(d.rate)
	elif kind == "player_trade" and p in [int(d.player), int(d.other)]:
		_add(out, d.give if p == int(d.player) else d.get("get"))
	elif kind == "crafted" and p == int(d.player):
		out[int(d.ware)] = int(d.used)
	return out


static func _row(by: Dictionary, p: int) -> Dictionary:
	if not by.has(p):
		by[p] = {"player": p, "stock": AGame.empty(), "lost": AGame.empty(), "harbor": {}, "harbor_lost": {}}
	return by[p]


static func _harbor(d: Dictionary, island: int) -> Array:
	if not d.has(island):
		d[island] = AGame.empty()
	return d[island]


static func _add(a: Array, b: Array) -> void:
	for i in a.size():
		a[i] += int(b[i])
