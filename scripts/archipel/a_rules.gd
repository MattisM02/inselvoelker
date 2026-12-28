extends RefCounted
## „Regeln kurz“ für das Archipel als Tafel (scripts/ui/rules_board.gd): links, was man baut, mit denselben Bildern
## wie in der Aktionsleiste und den Grundkosten als Münzen, rechts der Zug. Zahlen aus data/archipel.json.

const AGame = preload("res://scripts/archipel/a_game.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const Tile = preload("res://scripts/archipel/a_picture_tile.gd")

## Bauwerke: [Schlüssel in costs, Bild (assets/baubilder), Name, kurzer Zusatz].
const BUILD_ROWS := [
	["road", "road", "Weg", ""],
	["village", "village", "Dorf", "Erschließt die Felder ringsum"],
	["upgrade2", "prod_0_2", "Feld ausbauen", "Mehr Ertrag, bis Stufe 3"],
	["workshop", "work_0_1", "Werkstatt", "Steht auf dem Heimatfeld"],
	["harbor", "harbor", "Hafen", "Hier beginnen Seewege"],
	["sealane", "assign", "Seeweg", "Bringt deinen fehlenden Rohstoff. Jeder weitere kostet mehr"],
]


## Spalten für RulesBoard.setup(); people = Volk, dessen Bilder gezeigt werden.
static func columns(g: AGame, people: String) -> Array:
	var r: Dictionary = g.rules
	var port: Dictionary = g.cfg.get("trade_port", {})
	var left: Array = [{"icon": Tile.picture(people, "monument_3"), "title": "Monument", "note": _t("Drei Stufen auf dem Heimatfeld, gebaut aus Waren")}]
	for b in BUILD_ROWS:
		var coins: Array = []
		var cost := g.cost_of(b[0])
		for k in cost.size():
			for i in int(cost[k]):
				coins.append(AHud.good_icon(k))
		left.append({"icon": Tile.picture(people, b[1]), "title": b[2], "note": _t(b[3]) if b[3] != "" else "", "coins": coins})
	return [
		{"head": _t("Ziel: dein Monument"), "rows": left},
		{"head": _t("Dein Zug"), "rows": [
			{"icon": "wuerfel", "title": "Würfeln", "note": _t("Deine Felder mit der Zahl bringen Rohstoffe")},
			{"icon": "hammer", "title": "Bauen", "note": _t("%d-mal je Zug, für 1 Quader einmal mehr") % int(r.get("builds_per_turn", 3))},
			{"icon": Tile.picture(people, "craft"), "title": "Werkbank", "note": _t("Aus %d Rohstoffen wird %d Ware, beliebig oft") % [
				int(r.get("workshop_in", 2)), int(r.get("workshop_out", 1))]},
			{"icon": Tile.picture(people, "trade"), "title": "Handeln", "note": _t("Bank %d:1 · Hafen %d:1 oder %d:1") % [
				int(r.get("bank_rate", 4)), int(port.get("generic_rate", 3)), int(port.get("specific_rate", 2))]
				+ "\n" + _t("Marktplatz %d:1 · Händler bei Pasch %d:1") % [int(r.get("market_rate", 2)), int(r.get("merchant_rate", 2))]},
			{"icon": "sturm", "title": "Bei einer 7", "note": _t("Sturm versetzen, sein Feld bringt nichts")},
		]},
	]


static func _t(s: String) -> String:
	return str(TranslationServer.translate(s))
