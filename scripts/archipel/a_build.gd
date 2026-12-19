extends RefCounted
## Bauen im Testmodus Archipel: die Bauliste mit Kosten und Vorschau, die Auswahl des Platzes auf der
## Karte und die Feld-Ansicht mit den sieben Bauplätzen. Gehört zu a_screen.gd (s).

const AGame = preload("res://scripts/archipel/a_game.gd")
const Models = preload("res://scripts/archipel/a_models.gd")

const ORDER: Array = ["prod", "work", "upgrade", "road", "village", "harbor", "ship", "assign", "cross", "post", "monument"]
const TEXTS := {
	"prod": "Ertragsgebäude", "work": "Werkstatt", "upgrade": "Gebäude ausbauen", "road": "Weg", "village": "Dorf",
	"harbor": "Hafen", "ship": "Schiff", "assign": "Schiff einsetzen", "cross": "Überfahrt",
	"post": "Handelsposten", "monument": "Monument",
}
const NOTES := {
	"prod": "Bringt den Rohstoff des Felds, sobald dessen Zahl gewürfelt wird.",
	"work": "Hier stellst du in deinem Zug von Hand Waren her: 2 Rohstoffe werden 1 Ware. +1 Ware, wenn sie zum Feld passt und dort dein Ertragsgebäude steht.",
	"upgrade": "Stufe 2 und 3: mehr Ertrag oder mehr Waren je Zug.",
	"road": "Verbindet deine Dörfer mit neuen Bauplätzen.",
	"village": "Öffnet die Felder ringsum für deine Gebäude.",
	"harbor": "An der Küste. Der erste Hafen bringt ein Schiff und lichtet den Nebel.",
	"ship": "Für eine Überfahrt oder für mehr Fracht auf einem Seeweg.",
	"assign": "Ein freies Schiff fährt auf einem Seeweg mit. Kostet keine Bauaktion.",
	"cross": "Ein Schiff gründet ein Dorf mit Hafen auf einer anderen Insel. Dort beginnt ein Seeweg.",
	"post": "Auf der Heimatinsel eines anderen Volks: bringt bei jedem Wurf dort Ertrag.",
	"monument": "Drei Stufen. Wer sein Monument vollendet, gewinnt.",
}
const NEED_TEXTS := {
	"level3": "Braucht %d Gebäude der Stufe 3.",
	"built_hexes": "Braucht Gebäude auf %d Feldern.",
	"main_village": "Braucht ein Dorf auf der Hauptinsel.",
	"harbor_islands": "Braucht Häfen auf %d Inseln.",
	"routes": "Braucht %d Seewege.",
}

var s
var _last := "prod"


func _init(screen) -> void:
	s = screen


func _p() -> int:
	return s.game.current


# ---------------------------------------------------------------- Mögliche Plätze

func prod_hexes() -> Array:
	var g: AGame = s.game
	var out: Array = []
	for hi in g.access_hexes(_p()):
		if not prod_slots(hi).is_empty():
			out.append(hi)
	return out


func prod_slots(hi: int) -> Array:
	var out: Array = []
	for i in s.game.slots[hi].size():
		if s.game.can_build_prod(_p(), hi, i):
			out.append(i)
	return out


func work_hexes() -> Array:
	var out: Array = []
	for hi in s.game.access_hexes(_p()):
		if not work_slots(hi).is_empty():
			out.append(hi)
	return out


func work_slots(hi: int) -> Array:
	var out: Array = []
	for i in s.game.slots[hi].size():
		if s.game.can_build_workshop(_p(), hi, i, 0 if not s.game.workshop_universal() else -1):
			out.append(i)
	return out


## Alle eigenen Felder für die Feldwahl (id "prod" oder "work"): Belegung und, wenn es dort nicht geht, warum.
func field_info(id: String, spots: Array) -> Dictionary:
	var g: AGame = s.game
	var p := _p()
	var out := {}
	for hi in g.access_hexes(p):
		var used := 0
		var free := 0
		for i in g.slots[hi].size():
			if g.slots[hi][i] != null:
				used += 1
			elif g.slot_allowed(p, hi, i):
				free += 1
		var prods := g.prod_count(p, hi)
		var text := ""
		if free == 0:
			text = s.tr("Hier ist kein Bauplatz mehr frei.")
		elif id == "prod" and prods >= g.prod_cap(p):
			text = s.tr("Hier stehen schon %d Ertragsgebäude, mehr gehen nicht. Eine Werkstatt geht noch.") % prods
		else:
			text = s.tr("Ertragsgebäude: %d von %d, freie Plätze: %d") % [prods, g.prod_cap(p), free]
		out[hi] = {"text": text, "blocked": not spots.has(hi), "used": used, "total": used + free}
	return out


func upgrade_hexes() -> Array:
	var out: Array = []
	for b in s.game.buildings_of(_p()):
		if s.game.can_upgrade(_p(), int(b.hex), int(b.slot)) and not out.has(int(b.hex)):
			out.append(int(b.hex))
	return out


func upgrade_slots(hi: int) -> Array:
	var out: Array = []
	for i in s.game.slots[hi].size():
		if s.game.can_upgrade(_p(), hi, i):
			out.append(i)
	return out


## Ein Feld je Insel, auf der ein Handelsposten möglich ist: {hex: island}.
func post_hexes() -> Dictionary:
	var g: AGame = s.game
	var out := {}
	for island in g.post_islands(_p()):
		var isl: Dictionary = g.board.islands[island]
		out[int(g.board.hex_at.get(isl.anchor, isl.hexes[0]))] = island
	return out


func targets(id: String) -> Array:
	var g: AGame = s.game
	# Die Listen des Regelkerns nennen nur passende Plätze; Bauaktion und Kosten prüfen wir hier.
	if ["road", "village", "harbor"].has(id) and (g.builds_left <= 0 or not g.can_afford(_p(), g.cost_of(id))):
		return []
	match id:
		"prod":
			return prod_hexes()
		"work":
			return work_hexes()
		"upgrade":
			return upgrade_hexes()
		"road":
			return Array(g.legal_roads(_p()))
		"village":
			return Array(g.legal_villages(_p()))
		"harbor":
			return Array(g.legal_harbors(_p()))
		"cross":
			return g.cross_targets(_p()).keys() if g.can_afford(_p(), g.cost_of("village")) and g.builds_left > 0 and g.players[_p()].ships_free > 0 else []
		"post":
			return post_hexes().keys() if g.can_afford(_p(), g.cost_of("post")) and g.builds_left > 0 else []
		"ship":
			return [0] if g.can_buy_ship(_p()) else []
		"assign":
			return g.players[_p()].routes.keys() if g.players[_p()].ships_free > 0 else []
		"monument":
			return [0] if g.can_build_monument(_p()) else []
	return []


func cost(id: String) -> Array:
	var g: AGame = s.game
	match id:
		"work":
			return g.cost_of("workshop")
		"upgrade":
			return g.cost_of("upgrade2", _p())
		"cross":
			return g.cost_of("village")
		"assign":
			return AGame.empty()
		"monument":
			return g.monument_cost(_p()) if g.players[_p()].monument < g.monument_stages(_p()) else AGame.empty()
	return g.cost_of(id)


## Bedingung der nächsten Monument-Stufe als Text ("" ohne Bedingung).
func need_text() -> String:
	var g: AGame = s.game
	var p := _p()
	if g.players[p].monument >= g.monument_stages(p):
		return ""
	var need: Dictionary = g.monument_stage_cfg(p, g.players[p].monument).get("need", {})
	var parts: Array = []
	for key in need:
		if NEED_TEXTS.has(key):
			var t: String = s.tr(NEED_TEXTS[key])
			parts.append(t % int(need[key]) if t.contains("%d") else t)
	return " ".join(parts)


# ---------------------------------------------------------------- Bauliste

func items() -> Array:
	var g: AGame = s.game
	var p := _p()
	var out: Array = []
	for id in ORDER:
		if id == "assign" and (g.players[p].ships_free <= 0 or g.players[p].routes.is_empty()):
			continue
		var c := cost(id)
		var spots := targets(id)
		var free: bool = id == "assign"
		var note: String = s.tr(NOTES[id])
		var text: String = TEXTS[id]
		var right := ""
		if id == "monument":
			var stage := int(g.players[p].monument)
			text = s.tr("%s: Stufe %d von %d") % [s.tr(g.monument_name(p)), mini(stage + 1, g.monument_stages(p)), g.monument_stages(p)]
			var nt := need_text()
			if nt != "":
				note = nt
		elif id == "prod":
			note += " " + s.tr("Höchstens %d je Feld.") % g.prod_cap(p)
		if spots.is_empty():
			if g.builds_left <= 0 and not free:
				note = s.tr("Keine Bauaktion mehr in diesem Zug.")
			elif not g.can_afford(p, c):
				right = "zu teuer"
			elif id == "cross" and g.players[p].ships_free <= 0:
				right = "kein freies Schiff"
			elif id == "ship" and g.harbors_of(p).is_empty():
				right = "kein Hafen"
			elif id == "monument" and need_text() != "":
				right = "Bedingung fehlt"
			else:
				var why := no_spot_reason(id)
				right = str(why[0])
				note = s.tr(str(why[1]))
		out.append({"id": id, "text": text, "cost": c, "have": g.players[p].stock, "right": right, "enabled": not spots.is_empty(), "note": note})
	return out


## Warum es für diesen Eintrag keinen Platz gibt: [Kurzgrund, ganzer Satz mit dem nächsten Schritt].
func no_spot_reason(id: String) -> Array:
	var g: AGame = s.game
	var p := _p()
	match id:
		"prod", "work":
			# Platz gäbe es noch, aber jedes Feld hat schon die Höchstzahl an Ertragsgebäuden.
			if id == "prod" and g.access_hexes(p).any(func(hi: int): return g.free_slot(p, hi) >= 0):
				return ["Höchstzahl erreicht", "Alle deine Felder haben schon die Höchstzahl an Ertragsgebäuden. Baue ein Dorf an einem neuen Feld."]
			return ["kein Feld frei", "Kein Feld mit freiem Bauplatz in Reichweite. Baue ein Dorf oder einen Weg näher an ein Feld."]
		"upgrade":
			return ["nichts auszubauen", "Kein Gebäude lässt sich weiter ausbauen. Baue zuerst ein Gebäude."]
		"road":
			return ["kein Wegstück frei", "Neben deinen Dörfern und Wegen ist keine Kante frei."]
		"village":
			return ["erst Weg bauen", "Ein Dorf braucht eine freie Ecke an deinem eigenen Weg mit Abstand zu anderen Dörfern. Baue zuerst einen Weg."]
		"harbor":
			for vi in g.villages_of(p):
				if g.board.vertices[vi].coastal:
					return ["schon ein Hafen", "Alle deine Küstendörfer haben schon einen Hafen. Jedes Dorf kann nur einen haben."]
			return ["kein Küstendorf", "Du hast kein Dorf an der Küste. Ein Hafen braucht ein eigenes Dorf am Wasser."]
		"cross":
			return ["kein Ziel", "Von deinen Häfen aus ist keine freie Küstenecke erreichbar."]
		"post":
			return ["kein Ziel", "Du erreichst keine Heimatinsel eines anderen Volks. Erkunde zuerst mit einer Überfahrt."]
	return ["kein Platz", NOTES.get(id, "")]


func open() -> void:
	var list := items()
	var index := 0
	for i in list.size():
		if list[i].id == _last:
			index = i
	s.open_list(s.tr("Bauen  ·  noch %d von %d") % [s.game.builds_left, int(s.game.rules.get("builds_per_turn", 3))], list, choose, s.show_main, index)


## Nach einem Bau: die Liste wieder öffnen, solange Bauaktionen übrig sind.
func _done() -> void:
	s.after_build()
	if s.game.phase != AGame.Phase.MAIN:
		return
	if s.game.builds_left > 0 or (s.game.players[_p()].ships_free > 0 and not s.game.players[_p()].routes.is_empty()):
		open()
	else:
		s.show_main()


func choose(item: Dictionary) -> void:
	var g: AGame = s.game
	var p := _p()
	var id := str(item.id)
	_last = id
	var spots := targets(id)
	match id:
		"prod":
			s.pick_board("hex", spots, "Wähle ein Feld für das Ertragsgebäude.", func(hi: int):
				s.pick_slot(hi, prod_slots(hi), "Wähle einen Bauplatz.", func(_i: int): return Models.prod_building(g.board.hex_res(hi), 1, s.color_of(p)),
					func(i: int):
						g.build_prod(p, hi, i)
						_done(), open), open, field_info(id, spots))
		"work":
			s.pick_board("hex", spots, "Wähle ein Feld für die Werkstatt.", func(hi: int):
				s.pick_slot(hi, work_slots(hi), "Wähle einen Bauplatz.", func(_i: int): return Models.workshop(g.board.hex_res(hi), 1, s.color_of(p)),
					func(i: int): _build_workshop(hi, i), open), open, field_info(id, spots))
		"upgrade":
			s.pick_board("hex", spots, "Wähle ein Feld mit einem Gebäude zum Ausbauen.", func(hi: int):
				s.pick_slot(hi, upgrade_slots(hi), "Wähle das Gebäude.", func(i: int):
					var b: Dictionary = g.slots[hi][i]
					return Models.prod_building(b.ware, int(b.level) + 1, s.color_of(p)) if b.kind == "prod" else Models.workshop(b.ware, int(b.level) + 1, s.color_of(p)),
					func(i: int):
						g.upgrade(p, hi, i)
						_done(), open), open)
		"road":
			s.pick_board("edge", spots, "Wähle eine Kante für den Weg.", func(ei: int):
				g.build_road(p, ei)
				_done(), open)
		"village":
			s.pick_board("vertex", spots, "Wähle eine Ecke für das Dorf.", func(vi: int):
				g.build_village(p, vi)
				_done(), open)
		"harbor":
			s.pick_board("vertex", spots, "Wähle ein Dorf an der Küste für den Hafen.", func(vi: int):
				g.build_harbor(p, vi)
				_done(), open)
		"cross":
			var from: Dictionary = g.cross_targets(p)
			s.pick_board("vertex", spots, "Wähle eine fremde Küste für das neue Dorf.", func(vi: int):
				g.cross(p, int(from[vi]), vi)
				_done(), open)
		"post":
			var map := post_hexes()
			s.pick_board("hex", spots, "Wähle die Heimatinsel für den Handelsposten.", func(hi: int):
				g.build_post(p, int(map[hi]))
				_done(), open)
		"ship":
			g.buy_ship(p)
			_done()
		"assign":
			_choose_route()
		"monument":
			g.build_monument(p)
			_done()


## Stellt jede Werkstatt alles her, wird sofort gebaut; sonst folgt die Wahl der Ware.
func _build_workshop(hi: int, slot: int) -> void:
	if s.game.workshop_universal():
		s.game.build_workshop(_p(), hi, slot)
		_done()
	else:
		_choose_ware(hi, slot)


func _choose_ware(hi: int, slot: int) -> void:
	var g: AGame = s.game
	var p := _p()
	var list: Array = []
	for raw in AGame.RAW:
		var right := "+1 durch kurze Wege" if g.board.hex_res(hi) == raw and g.prod_count(p, hi) > 0 else ""
		list.append({"id": str(raw), "text": s.tr("%s: %s wird %s") % [s.tr(AGame.WORKSHOP_NAMES[raw]), s.tr(AGame.NAMES[raw]), s.tr(AGame.NAMES[AGame.RAW + raw])],
			"right": right, "enabled": true, "note": s.tr("Du hast %d %s.") % [g.players[p].stock[raw], s.tr(AGame.NAMES[raw])]})
	s.open_list("Welche Werkstatt?", list, func(item: Dictionary):
		g.build_workshop(p, hi, slot, int(item.id))
		_done(), open, g.board.hex_res(hi))


func _choose_route() -> void:
	var g: AGame = s.game
	var p := _p()
	var list: Array = []
	for island in g.players[p].routes:
		var r: Dictionary = g.players[p].routes[island]
		var depot: Array = g.players[p].depots.get(island, AGame.empty())
		list.append({"id": str(island), "text": s.tr("Seeweg %d: %d Schiffe") % [list.size() + 1, int(r.ships)], "enabled": true,
			"right": s.tr("%d Güter warten") % AGame.total(depot), "note": s.tr("Jedes Schiff bringt je Zug bis zu %d Güter heim.") % g.cargo_of(p), "focus_v": int(r.far_v)})
	s.open_list("Schiff einsetzen", list, func(item: Dictionary):
		g.assign_ship(p, int(item.id))
		_done(), open)
