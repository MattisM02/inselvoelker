extends RefCounted
## Einträge der Aktionsleiste (ActionBar) für den Zug eines Spielers: alle Aktionen mit Kosten, gesperrte mit
## Grund. Partie und Anleitung nutzen dieselbe Liste, damit die Anleitung genau die echte Bedienung übt.

const Res = preload("res://scripts/core/res.gd")
const CostChip = preload("res://scripts/ui/cost_chip.gd")

## Bild der Kachel je Aktion (assets/baubilder/<volk>/<name>.webp, gerendert mit tools/baubilder.gd).
const PICTURES := {"road": "road", "settlement": "village", "city": "city", "dev": "cards_buy", "trade_menu": "trade", "play": "cards_play"}
const UNDO_NAMES := {"road": "Straße", "settlement": "Siedlung", "city": "Stadt", "bank_trade": "Tausch"}


static func items(game, p: int) -> Array:
	var pl = game.players[p]
	var out: Array = []
	var road_cost: Array = game.cost_of(p, "road")
	# block: Kurzgrund auf der Schaltfläche, wenn nicht Rohstoffe fehlen (sonst wirkt „alles bezahlt, aber
	# gesperrt“ wie ein Fehler – Mattis: „Ich habe Rohstoffe, kann aber nicht bauen“).
	var road_why := ""
	var road_block := ""
	if pl.roads_left <= 0:
		road_why = "keine Straßen mehr übrig"
		road_block = "alle gebaut"
	elif not game.can_afford(p, road_cost):
		road_why = CostChip.missing_text(pl.res, road_cost)
	elif game.valid_road_spots(p).is_empty():
		road_why = "kein freier Platz"
		road_block = "kein Platz"
	out.append({"id": "road", "text": "Straße", "enabled": road_why == "", "reason": road_why, "block": road_block, "icon": "strasse", "cost": road_cost, "have": pl.res})
	var set_cost: Array = game.cost_of(p, "settlement")
	var set_hint := ""
	if pl.mod("inland_settlement_extra", null) != null:
		set_hint = "abseits der Küste +1 Holz"
	var set_why := ""
	var set_block := ""
	if game.affordable_settlement_spots(p).is_empty():
		if pl.settlements_left <= 0:
			set_why = "keine Siedlungen mehr übrig – baue eine Stadt daraus"
			set_block = "alle gebaut"
		elif not game.can_afford(p, set_cost) or not game.valid_settlement_spots(p).is_empty():
			# Gültige Plätze gibt es, aber keiner ist bezahlbar (z. B. Aufpreis abseits der Küste).
			set_why = CostChip.missing_text(pl.res, set_cost)
		else:
			set_why = "kein freier Platz – erst eine Straße bauen (2 Felder Abstand, an eigener Straße)"
			set_block = "kein Platz"
	out.append({"id": "settlement", "text": "Siedlung", "enabled": set_why == "", "reason": set_why, "block": set_block, "hint": set_hint, "icon": "siedlung", "cost": set_cost, "have": pl.res})
	var city_cost: Array = game.cost_of(p, "city")
	var city_why := ""
	var city_block := ""
	if pl.cities_left <= 0:
		city_why = "alle %d Städte sind gebaut" % int(game.cfg.get("pieces", {}).get("city", 4))
		city_block = "alle gebaut"
	elif not game.can_afford(p, city_cost):
		city_why = CostChip.missing_text(pl.res, city_cost)
	elif game.valid_city_spots(p).is_empty():
		city_why = "keine Siedlung zum Ausbauen"
		city_block = "keine Siedlung"
	out.append({"id": "city", "text": "Stadt", "enabled": city_why == "", "reason": city_why, "block": city_block, "icon": "stadt", "cost": city_cost, "have": pl.res})
	var dev_cost: Array = game.cost_of(p, "dev")
	var dev_why := ""
	var dev_block := ""
	if game.dev_deck.is_empty():
		dev_why = "der Stapel ist leer"
		dev_block = "Stapel leer"
	elif not game.can_afford(p, dev_cost):
		dev_why = CostChip.missing_text(pl.res, dev_cost)
	out.append({"id": "dev", "text": "Karte kaufen", "enabled": dev_why == "", "reason": dev_why, "block": dev_block,
		"hint": "noch %d im Stapel" % game.dev_deck.size(), "icon": "karte_kaufen", "cost": dev_cost, "have": pl.res})
	var can_bank := false
	for r in Res.COUNT:
		if pl.res[r] >= game.trade_rate(p, r):
			can_bank = true
	var can_trade: bool = pl.card_count() > 0
	out.append({"id": "trade_menu", "text": "Handeln", "enabled": can_trade, "reason": "" if can_trade else "du hast keine Karten",
		"hint": "Bank, Hafen oder Mitspieler", "icon": "handel"})
	var playable: Array = game.playable_dev_types(p)
	var play_why := ""
	if pl.dev_played_this_turn:
		play_why = "diesen Zug schon eine Karte ausgespielt"
	elif playable.is_empty() and not pl.dev_cards.is_empty():
		play_why = "neue Karten erst ab dem nächsten Zug; Siegpunkte zählen von selbst"
	elif playable.is_empty():
		play_why = "du hast keine Entwicklungskarte"
	out.append({"id": "play", "text": "Karte spielen", "enabled": play_why == "", "reason": play_why, "icon": "karte_spielen"})
	var ab: Dictionary = pl.ability()
	if not ab.is_empty():
		var reason: String = game.ability_block_reason(p)
		var wait: int = game.ability_cooldown(p) - int(pl.ability_charge)
		out.append({"id": "ability", "text": str(ab.get("name", "Fähigkeit")), "enabled": reason == "", "reason": reason,
			"hint": str(ab.get("text", "")), "people": pl.people_id, "badge": str(wait) if wait > 0 else ""})
	# Immer da (fester Platz, Knöpfe bewegen sich nie); nur aktiv, solange es etwas zurückzunehmen gibt.
	var undo_kind: String = game.undo_kind()
	out.append({"id": "undo", "text": "Zurück", "icon": "zurueck", "compact": true, "enabled": undo_kind != "",
		"reason": "" if undo_kind != "" else "nichts zum Zurücknehmen (geht nur bis zum letzten Würfeln, Kartenziehen oder Handel)",
		"hint": ("%s zurücknehmen" % UNDO_NAMES.get(undo_kind, "letzte Aktion")) if undo_kind != "" else "letzte Bauaktion zurücknehmen"})
	out.append({"id": "end", "text": "Zug beenden", "icon": "sanduhr", "primary": true})
	# Bilder der echten Modelle in der Volksfarbe, dieselben wie im Archipel-Modus (picture_tile.gd).
	for it in out:
		if PICTURES.has(it.id):
			it["picture_key"] = PICTURES[it.id]
			it["picture_people"] = str(pl.people_id)
	return out
