extends RefCounted
## Bauen im Testmodus Archipel: die Karten des Baumenüs mit Kosten und Grund, die Auswahl des Platzes auf der
## Karte und die Feld-Ansicht mit den sieben Bauplätzen. Gehört zu a_screen.gd (s).

const AGame = preload("res://scripts/archipel/a_game.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const Menu = preload("res://scripts/archipel/a_build_menu.gd")

const ORDER: Array = ["prod", "work", "upgrade", "road", "village", "harbor", "ship", "assign", "cross", "post", "monument"]
const TEXTS := {
	"prod": "Ertragsgebäude", "work": "Werkstatt", "upgrade": "Gebäude ausbauen", "road": "Weg", "village": "Dorf",
	"harbor": "Hafen", "ship": "Schiff", "assign": "Schiff einsetzen", "cross": "Überfahrt",
	"post": "Handelsposten", "monument": "Monument",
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
			# Kosten des Gebäudes, das die Karte zeigt (Stufe 3 kostet anderes als Stufe 2).
			var b := _upgrade_target()
			return g.cost_of("upgrade2", _p()) if b.is_empty() else g.upgrade_cost(_p(), int(b.hex), int(b.slot))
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


# ---------------------------------------------------------------- Baumenü

## Alle Karten des Baumenüs, immer dieselben elf in derselben Reihenfolge (siehe a_build_menu.gd).
func items() -> Array:
	var g: AGame = s.game
	var p := _p()
	var out: Array = []
	for id in ORDER:
		var c := cost(id)
		var it := {"id": id, "text": TEXTS[id], "cost": c, "have": g.players[p].stock, "enabled": not targets(id).is_empty(), "reason": "", "picture": _picture(id)}
		if not it.enabled:
			it.reason = reason(id)
		if id == "monument":
			var n := g.monument_stages(p)
			it.text = g.monument_name(p)
			it["stage"] = int(g.players[p].monument)
			it["stages"] = range(n).map(func(k: int): return Menu.picture(_people(), "monument_%d" % (k + 1)))
		out.append(it)
	return out


func _people() -> String:
	return str(s.game.players[_p()].people)


## Bild einer Karte: das Gebäude, das der nächste Bau wirklich auf die Karte stellt, in der Volksfarbe.
func _picture(id: String) -> Texture2D:
	return null if id == "monument" else Menu.picture(_people(), picture_key(id))


func picture_key(id: String) -> String:
	var g: AGame = s.game
	var p := _p()
	match id:
		"prod", "work":
			# Landschaft des ersten möglichen Felds; geht gerade nichts, die eines eigenen Felds.
			for hi in (prod_hexes() if id == "prod" else work_hexes()) + g.access_hexes(p):
				if g.board.hex_res(hi) >= 0:
					return "%s_%d_1" % [id, g.board.hex_res(hi)]
			return id + "_0_1"
		"upgrade":
			var b := _upgrade_target()
			return "prod_0_2" if b.is_empty() else "%s_%d_%d" % [b.kind, int(b.ware), int(b.level) + 1]
	return id


## Kurzer Grund, warum id gerade nicht geht. Was am Platz oder an einer Bedingung hängt, kommt vor „zu teuer“:
## Fehlende Rohstoffe zeigt die Karte schon rot an den Kosten.
func reason(id: String) -> String:
	var g: AGame = s.game
	var p := _p()
	if id == "assign":
		return "kein Seeweg" if g.players[p].routes.is_empty() else "kein freies Schiff"
	if id == "monument" and g.players[p].monument >= g.monument_stages(p):
		return "Monument vollendet"
	if g.builds_left <= 0:
		return "keine Bauaktion"
	var why := _blocked(id)
	return why if why != "" else "zu teuer"


## Was id unabhängig von Kosten und Bauaktionen verhindert ("" = nichts).
func _blocked(id: String) -> String:
	var g: AGame = s.game
	var p := _p()
	match id:
		"prod", "work":
			var free := g.access_hexes(p).filter(func(hi: int): return g.free_slot(p, hi) >= 0)
			if free.is_empty():
				return "kein Feld frei"
			if id == "prod" and free.all(func(hi: int): return g.prod_count(p, hi) >= g.prod_cap(p)):
				return "Höchstzahl erreicht"
		"upgrade":
			if _upgrade_target().is_empty():
				return "nichts auszubauen"
		"road":
			if g.legal_roads(p).is_empty():
				return "kein Wegstück frei"
		"village":
			if g.legal_villages(p).is_empty():
				return "erst Weg bauen"
		"harbor":
			if g.legal_harbors(p).is_empty():
				return "schon ein Hafen" if g.villages_of(p).any(func(vi: int): return g.board.vertices[vi].coastal) else "kein Küstendorf"
		"ship":
			if g.harbors_of(p).is_empty():
				return "kein Hafen"
		"cross":
			if g.players[p].ships_free <= 0:
				return "kein freies Schiff"
			if g.cross_targets(p).is_empty():
				return "kein Ziel"
		"post":
			if g.post_islands(p).is_empty():
				return "kein Ziel"
		"monument":
			if not g.need_ok(p, g.monument_stage_cfg(p, g.players[p].monument).get("need", {})):
				return need_text()
	return ""


## Gebäude, das die Karte „Gebäude ausbauen“ zeigt: das erste bezahlbare, sonst das erste, das noch wachsen kann.
func _upgrade_target() -> Dictionary:
	var later := {}
	for b in s.game.buildings_of(_p()):
		if s.game.can_upgrade(_p(), int(b.hex), int(b.slot)):
			return b
		if later.is_empty() and int(b.level) < 3:
			later = b
	return later


func open() -> void:
	var list := items()
	var index := 0
	for i in list.size():
		if list[i].id == _last:
			index = i
	s.open_menu("Bauen", list, choose, s.show_main, index, [s.game.builds_left, int(s.game.rules.get("builds_per_turn", 3))])


## Nach einem Bau: das Menü wieder öffnen, solange Bauaktionen übrig sind.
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
		list.append({"id": str(raw), "text": AGame.WORKSHOP_NAMES[raw], "picture": Menu.picture(_people(), "work_%d_1" % raw), "enabled": true,
			"right": "+1 durch kurze Wege" if g.board.hex_res(hi) == raw and g.prod_count(p, hi) > 0 else ""})
	s.open_menu("Welche Werkstatt?", list, func(item: Dictionary):
		g.build_workshop(p, hi, slot, int(item.id))
		_done(), open, g.board.hex_res(hi))


func _choose_route() -> void:
	var g: AGame = s.game
	var p := _p()
	var list: Array = []
	for island in g.players[p].routes:
		var r: Dictionary = g.players[p].routes[island]
		var depot: Array = g.players[p].depots.get(island, AGame.empty())
		list.append({"id": str(island), "text": s.tr("Seeweg %d: %d Schiffe") % [list.size() + 1, int(r.ships)], "picture": Menu.picture(_people(), "assign"),
			"enabled": true, "right": s.tr("%d Güter warten") % AGame.total(depot)})
	s.open_menu("Schiff einsetzen", list, func(item: Dictionary):
		g.assign_ship(p, int(item.id))
		_done(), open)
