extends RefCounted
## Was ein Gast sehen darf: Der Host schickt jedem Gast nur seine Sicht auf die Partie.
## Nie verschickt: der Zufallsgenerator (künftige Würfe und Diebstähle), die Reihenfolge des
## Entwicklungskarten-Stapels, fremde Entwicklungskarten. Bei „Rohstoffe offen: aus“ außerdem keine fremden
## Rohstoffarten (nur die Kartenzahl). Nach Spielende ist alles offen (Siegtafel).

const Game = preload("res://scripts/core/game.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")

## Platzhalter für eine Karte, deren Art der Gast nicht kennen darf.
const HIDDEN := "hidden"


## Laufender Zustand (wie Game.snapshot, ohne Zufall) aus Sicht von Platz seat (-1 = Zuschauer).
static func state_for(snap: Dictionary, seat: int, open_res: bool) -> Dictionary:
	var d: Dictionary = snap.duplicate(true)
	_strip(d, seat, open_res)
	return d


## Vollständiger Anfangszustand (wie ein Spielstand, mit Brett) aus Sicht von Platz seat.
static func full_for(game, seat: int, open_res: bool) -> Dictionary:
	var d: Dictionary = SaveGame.to_dict(game)
	_strip(d, seat, open_res)
	return d


static func _strip(d: Dictionary, seat: int, open_res: bool) -> void:
	d.erase("rng_state")
	d.erase("rng_seed")
	var over: bool = int(d.get("phase", 0)) == Game.Phase.GAME_OVER
	var deck: Array = []
	for c in d.get("dev_deck", []):
		deck.append(HIDDEN)
	d["dev_deck"] = deck
	if over:
		return
	var players: Array = d.get("players", [])
	for i in players.size():
		if i == seat:
			continue
		var pd: Dictionary = players[i]
		var cards: Array = []
		for c in pd.get("dev_cards", []):
			cards.append({"type": HIDDEN, "turn": int(c.get("turn", 0))})
		pd["dev_cards"] = cards
		if not open_res:
			var total := 0
			for n in pd.get("res", []):
				total += int(n)
			pd["res"] = [total, 0, 0, 0, 0]


## Ereignis aus Sicht von Platz seat (Kopie): gezogene und abgeworfene Karten nur für Beteiligte,
## wenn die Rohstoffe verdeckt sind.
static func event_for(kind: String, data: Dictionary, seat: int, open_res: bool) -> Dictionary:
	var d: Dictionary = data.duplicate(true)
	if open_res:
		return d
	match kind:
		"stolen":
			if seat != int(d.get("player", -1)) and seat != int(d.get("victim", -1)):
				d["cards"] = []
		"discarded":
			if seat != int(d.get("player", -1)):
				d.erase("amounts")
	return d
