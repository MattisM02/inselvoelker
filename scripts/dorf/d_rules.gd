extends RefCounted
## „Regeln kurz“ für den Aufbau als Tafel (scripts/ui/rules_board.gd): links die ersten Gebäude mit den Bildern der
## Bauleiste und ihren Kosten, rechts die Handgriffe. Zahlen aus data/dorf.json.

const Res = preload("res://scripts/core/res.gd")
const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")

## Gebäude: [Schlüssel in dorf.json, kurzer Zusatz].
const BUILD_ROWS := [
	["huette", "Schlafplätze für neue Insulaner"],
	["lager", "Kürzere Wege beim Tragen"],
	["acker", "Getreide ohne Ende"],
	["pferch", "Wolle ohne Ende"],
	["kaserne", "Wächter gegen Räuber"],
]


## Spalten für RulesBoard.setup(); hud liefert die fertigen Bilder der Bauleiste (fehlt eines noch: Haus-Symbol).
static func columns(game, hud) -> Array:
	var left: Array = []
	for b in BUILD_ROWS:
		var pic: Variant = hud.thumb(b[0])
		left.append({"icon": pic if pic != null else "siedlung", "title": Gebaeude.name_von(b[0]), "note": _t(b[1]),
			"coins": _coins(game.cost_of(b[0]))})
	return [
		{"head": _t("Dein Dorf"), "rows": left},
		{"head": _t("So geht’s"), "rows": [
			{"icon": "res:%d" % Res.WOOD, "title": "Ernten", "note": _t("Auf Baum, Fels, Lehm oder Korn zeigen und schicken")},
			{"icon": "hammer", "title": "Bauen", "note": _t("In der Leiste wählen, dann den Platz zeigen")},
			{"icon": "figur", "title": "Neuer Insulaner", "note": _t("Braucht einen freien Schlafplatz"),
				"coins": _coins(game.islander_cost())},
		]},
	]


## Kosten als Münzen mit Zahl: Im Aufbau sind sie zu hoch für einzelne Münzen.
static func _coins(cost: Array) -> Array:
	var out: Array = []
	for r in cost.size():
		if int(cost[r]) > 0:
			out.append(["res:%d" % r, int(cost[r])])
	return out


static func _t(s: String) -> String:
	return str(TranslationServer.translate(s))
