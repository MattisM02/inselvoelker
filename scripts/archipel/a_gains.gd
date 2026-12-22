extends RefCounted
## Die eine Stelle, an der aus einem Ereignis des Regelkerns (a_game.gd) wird, was bei wem angekommen ist. Schilder,
## Protokoll, „Seit deinem Zug“ und Statistik lesen nur hier, damit alle dasselbe zeigen: genau das, was im Lager liegt.
## Geprüft in tests/ertrag_tests.gd gegen die wirkliche Änderung des Vorrats.

const AGame = preload("res://scripts/archipel/a_game.gd")

## Ereignisse, die Güter schenken (Schild an der Tafel). Tausch und Herstellung zeigt das Spiel als Kartenflug.
const FREE: Array[String] = ["yield", "fleiss", "ship_arrived", "revealed"]
## Kurze Namen der Zugänge, die nicht vom gewürfelten Feld kommen (eigene Zeile auf Schild und im Protokoll).
const POST := "Posten"
const FLEISS := "Fleiß"


## Je betroffenem Spieler {player, stock: [10] jetzt im Lager, lost: [10] verfallen (kein Platz),
## harbor: {Insel: [10]} wartet im fremden Hafen, harbor_lost: {Insel: [10]}, extra: {kurzer Name: [10]}}.
## extra ist ein Teil von stock, der nicht vom gewürfelten Feld kommt: „Posten“ (Handelsposten) und „Fleiß“.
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
					if bool(e.get("post", false)):
						_harbor(row.extra, POST)[int(e.good)] += kept
		"fleiss":
			_row(by, p).stock[int(d.good)] += 1
			_harbor(_row(by, p).extra, FLEISS)[int(d.good)] += 1
		"ship_arrived":
			_add(_row(by, p).stock, d.goods)
		"revealed":
			_add(_row(by, p).stock, d.get("bonus", AGame.empty()))
			_add(_row(by, p).lost, d.get("bonus_lost", AGame.empty()))
		"bank_trade":
			_row(by, p).stock[int(d.get("get"))] += 1
		"player_trade":
			_add(_row(by, p).stock, d.get("get"))
			_add(_row(by, int(d.other)).stock, d.give)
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
		by[p] = {"player": p, "stock": AGame.empty(), "lost": AGame.empty(), "harbor": {}, "harbor_lost": {}, "extra": {}}
	return by[p]


## key: Insel (Zahl) oder kurzer Name eines Zugangs (extra).
static func _harbor(d: Dictionary, island) -> Array:
	if not d.has(island):
		d[island] = AGame.empty()
	return d[island]


static func _add(a: Array, b: Array) -> void:
	for i in a.size():
		a[i] += int(b[i])
