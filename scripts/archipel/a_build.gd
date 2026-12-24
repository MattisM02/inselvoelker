extends RefCounted
## Bauen im Archipel: die Baukacheln der Aktionsleiste mit Kosten und Grund, die Auswahl des Platzes auf der Karte
## und die Ansicht des Heimatfelds mit den fünf Werkstatt-Plätzen. Gehört zu a_screen.gd (s).

const AGame = preload("res://scripts/archipel/a_game.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const Bauten = preload("res://scripts/archipel/a_bauten.gd")
const Bar = preload("res://scripts/archipel/a_action_bar.gd")

## Baukacheln der Leiste. Ein Seeweg wird wie ein Weg gebaut: Kachel wählen, Ziel auf der Karte wählen.
const ORDER: Array = ["work", "upgrade", "road", "village", "harbor", "sealane", "post", "monument"]
const TEXTS := {
	"work": "Werkstatt", "prod": "Feld", "upgrade": "Feld ausbauen", "road": "Weg", "village": "Dorf",
	"harbor": "Hafen", "sealane": "Seeweg", "ships": "Schiff", "post": "Handelsposten", "monument": "Monument",
}
const NEED_TEXTS := {
	"level3": "Braucht ein Feld auf Stufe 3.",
	"fields": "Braucht %d eigene Felder.",
	"main_village": "Braucht ein Dorf auf der Hauptinsel.",
	"harbor_islands": "Braucht Häfen auf %d Inseln.",
	"routes": "Braucht %d Seewege.",
}

var s


func _init(screen) -> void:
	s = screen


func _p() -> int:
	return s.game.current


# ---------------------------------------------------------------- Mögliche Plätze

## Plätze des Heimatfelds, auf denen der Spieler am Zug jetzt eine Werkstatt bauen kann (Platz = Ware).
func work_slots() -> Array:
	var out: Array = []
	var hf: int = s.game.home_field(_p())
	for i in AGame.RAW:
		if s.game.can_build_workshop(_p(), hf, i):
			out.append(i)
	return out


func upgrade_hexes() -> Array:
	var out: Array = []
	for b in s.game.buildings_of(_p()):
		if s.game.can_upgrade(_p(), int(b.hex), int(b.slot)) and not out.has(int(b.hex)):
			out.append(int(b.hex))
	return out


## Erster Seeweg: Zielinseln zur Wahl, ein Feld je Insel ({hex: island}). Ab dem zweiten Seeweg und bei nur einer
## erreichbaren Insel leer: dann gibt es keine Inselabfrage.
func sea_island_hexes(spots: Array = []) -> Dictionary:
	var g: AGame = s.game
	if not g.players[_p()].routes.is_empty():
		return {}
	var out := {}
	var islands := {}
	for vi in (spots if not spots.is_empty() else targets("sealane")):
		islands[int(g.board.vertex_island[int(vi)])] = true
	if islands.size() < 2:
		return {}
	for island in islands:
		var isl: Dictionary = g.board.islands[island]
		out[int(g.board.hex_at.get(isl.anchor, isl.hexes[0]))] = island
	return out


## Seeweg bauen: beim ersten erst die Insel wählen (mehrere erreichbar), dann die Küste dort; hat die gewählte Insel
## nur eine mögliche Küste, wird sie ohne weitere Abfrage angefahren.
func _choose_sealane(spots: Array, back: Callable) -> void:
	var g: AGame = s.game
	var p := _p()
	var from: Dictionary = g.sealane_targets(p)
	var build := func(vi: int):
		g.build_sealane(p, int(from[vi]), vi)
		_done()
	var isles := sea_island_hexes(spots)
	if isles.is_empty():
		s.pick_board("vertex", spots, "Wähle eine Küste für den Seeweg. Dort entsteht ein Dorf mit Hafen.", build, back)
		return
	var again := func(): _choose_sealane(spots, back)
	s.pick_board("hex", isles.keys(), "Wähle die Insel für den Seeweg.", func(hi: int):
		var island: int = int(isles[hi])
		var coasts: Array = spots.filter(func(vi): return int(g.board.vertex_island[int(vi)]) == island)
		if coasts.size() == 1:
			build.call(int(coasts[0]))
		else:
			s.pick_board("vertex", coasts, "Wähle eine Küste für den Seeweg. Dort entsteht ein Dorf mit Hafen.", build, again), back)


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
		"work":
			return [g.home_field(_p())] if not work_slots().is_empty() else []
		"upgrade":
			return upgrade_hexes()
		"road":
			return Array(g.legal_roads(_p()))
		"village":
			return Array(g.legal_villages(_p()))
		"harbor":
			return Array(g.legal_harbors(_p()))
		"post":
			return post_hexes().keys() if g.can_afford(_p(), g.cost_of("post")) and g.builds_left > 0 else []
		"sealane":
			return g.sealane_targets(_p()).keys() if g.can_afford(_p(), g.sealane_cost(_p())) and g.builds_left > 0 else []
		"monument":
			return [0] if g.can_build_monument(_p()) else []
	return []


func cost(id: String) -> Array:
	var g: AGame = s.game
	match id:
		"work":
			return g.workshop_cost(_p())
		"upgrade":
			# Kosten des Gebäudes, das die Kachel zeigt (Stufe 3 kostet anderes als Stufe 2).
			var b := _upgrade_target()
			return g.cost_of("upgrade2", _p()) if b.is_empty() else g.upgrade_cost(_p(), int(b.hex), int(b.slot))
		"sealane":
			return g.sealane_cost(_p())
		"monument":
			return g.monument_cost(_p()) if g.players[_p()].monument < g.monument_stages(_p()) else AGame.empty()
	return g.cost_of(id)


## Bedingung der nächsten Monument-Stufe von Spieler p (sonst des Spielers am Zug) als Text ("" ohne Bedingung).
func need_text(p := -1) -> String:
	var g: AGame = s.game
	if p < 0:
		p = _p()
	if g.players[p].monument >= g.monument_stages(p):
		return ""
	var need: Dictionary = g.monument_stage_cfg(p, g.players[p].monument).get("need", {})
	var parts: Array = []
	for key in need:
		if NEED_TEXTS.has(key):
			var t: String = s.tr(NEED_TEXTS[key])
			parts.append(t % int(need[key]) if t.contains("%d") else t)
	return " ".join(parts)


## Hinweis zur Werkstatt für Ware i: Name und was sie herstellt.
func work_text(i: int) -> String:
	var g: AGame = s.game
	return s.tr("%s: macht aus %d %s 1 %s.") % [s.tr(AGame.WORKSHOP_NAMES[i]), int(g.rules.get("workshop_in", 2)), s.tr(AGame.NAMES[i]), s.tr(AGame.one_name(AGame.RAW + i))]


# ---------------------------------------------------------------- Aktionsleiste

## Alle Baukacheln der Leiste, immer dieselben in derselben Reihenfolge (siehe a_action_bar.gd).
func items() -> Array:
	return ORDER.map(_item)


func _item(id: String) -> Dictionary:
	var g: AGame = s.game
	var p := _p()
	var it := {"id": id, "text": TEXTS[id], "have": g.players[p].stock, "reason": "", "picture": Bar.picture(_people(), picture_key(id))}
	it["cost"] = cost(id)
	it["enabled"] = not targets(id).is_empty()
	if not it.enabled:
		it.reason = reason(id)
	if id == "upgrade":
		it["up"] = true
	if id == "monument":
		it.text = g.monument_name(p)
		it["stage"] = int(g.players[p].monument)
		it["stages"] = g.monument_stages(p)
	return it


func _people() -> String:
	return str(s.game.players[_p()].people)


## Bild einer Kachel: das Gebäude, das der nächste Bau wirklich auf die Karte stellt, in der Volksfarbe.
func picture_key(id: String) -> String:
	var g: AGame = s.game
	var p := _p()
	match id:
		"sealane":
			return "assign"
		"monument":
			return "monument_%d" % mini(int(g.players[p].monument) + 1, g.monument_stages(p))
		"work":
			# Die nächste Werkstatt, die noch fehlt.
			for ware in AGame.RAW:
				if not g.has_workshop(p, ware):
					return "work_%d_1" % ware
			return "work_0_1"
		"upgrade":
			var b := _upgrade_target()
			return "prod_0_2" if b.is_empty() else "%s_%d_%d" % [b.kind, int(b.ware), int(b.level) + 1]
	return id


## Kurzer Grund, warum id gerade nicht geht. Was am Platz oder an einer Bedingung hängt, kommt vor „zu teuer“:
## Fehlende Rohstoffe zeigt die Kachel schon rot an den Kosten.
func reason(id: String) -> String:
	var g: AGame = s.game
	var p := _p()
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
		"work":
			if g.workshops_of(p).size() >= AGame.RAW:
				return "alle fünf gebaut"
		"upgrade":
			if _upgrade_target().is_empty():
				return "nichts auszubauen"
		"road":
			if g.legal_roads(p).is_empty():
				return "kein Wegstück frei"
		"village":
			if g.legal_villages(p).is_empty():
				# Eingebaut (kein Wegstück und kein Dorfplatz frei): „erst Weg bauen“ wäre eine falsche Spur.
				return "kein freier Platz" if g.legal_roads(p).is_empty() else "erst Weg bauen"
		"harbor":
			if g.legal_harbors(p).is_empty():
				return "schon ein Hafen" if g.villages_of(p).any(func(vi: int): return g.board.vertices[vi].coastal) else "kein Küstendorf"
		"sealane":
			if g.harbors_of(p).is_empty():
				return "erst Hafen bauen"
			if g.sealane_targets(p).is_empty():
				return "kein Ziel in Reichweite"
		"post":
			if g.post_islands(p).is_empty():
				return "kein Ziel"
		"monument":
			if not g.need_ok(p, g.monument_stage_cfg(p, g.players[p].monument).get("need", {})):
				return need_text()
	return ""


## Gebäude, das die Kachel „Gebäude ausbauen“ zeigt: das erste bezahlbare, sonst das erste, das noch wachsen kann.
func _upgrade_target() -> Dictionary:
	var later := {}
	for b in s.game.buildings_of(_p()):
		if s.game.can_upgrade(_p(), int(b.hex), int(b.slot)):
			return b
		if later.is_empty() and b.kind == "prod" and int(b.level) < AGame.MAX_LEVEL:
			later = b
	return later


## Nach einem Bau: zurück zur Leiste, dieselbe Kachel bleibt gewählt.
func _done() -> void:
	s.after_build()
	if s.game.phase == AGame.Phase.MAIN:
		s.show_main()


## Feld hi des Spielers am Zug ausbauen. Ein Weg für die Kachel „Feld ausbauen“ und den Knopf der Feldkarte
## (a_explain.gd); Kosten und Regeln prüft der Regelkern.
func upgrade_field(hi: int) -> bool:
	if not s.game.upgrade(_p(), hi, AGame.CENTER_SLOT):
		return false
	_done()
	return true


func choose(item: Dictionary) -> void:
	var g: AGame = s.game
	var p := _p()
	var id := str(item.id)
	var back: Callable = s.show_main
	var spots := targets(id)
	match id:
		"sealane":
			_choose_sealane(spots, back)
		"work":
			var hf := g.home_field(p)
			s.pick_slot(hf, work_slots(), "Wähle die Werkstatt.", func(i: int): return Bauten.werkstatt(i, 1, s.color_of(p)),
				func(i: int):
					g.build_workshop(p, hf, i)
					_done(), back, Callable(), func(i: int): return work_text(i))
		"upgrade":
			var info := {}
			for hi in g.fields_of(p):
				if not spots.has(hi):
					info[hi] = {"text": s.tr("Dieses Feld ist schon auf Stufe 3.") if g.field_level(hi) >= AGame.MAX_LEVEL else s.tr("Hier geht gerade kein Ausbau."), "blocked": true}
				else:
					info[hi] = {"text": s.tr("Stufe %d: bringt dann %d statt %d.") % [g.field_level(hi) + 1, g.field_yield(p, hi, g.field_level(hi) + 1), g.field_yield(p, hi)], "blocked": false}
			s.pick_board("hex", spots, "Wähle ein eigenes Feld zum Ausbauen.", func(hi: int): upgrade_field(hi), back, info)
		"road":
			s.pick_board("edge", spots, "Wähle eine Kante für den Weg.", func(ei: int):
				g.build_road(p, ei)
				_done(), back)
		"village":
			s.pick_board("vertex", spots, "Wähle eine Ecke für das Dorf.", func(vi: int):
				g.build_village(p, vi)
				_done(), back)
		"harbor":
			s.pick_board("vertex", spots, "Wähle ein Dorf an der Küste für den Hafen.", func(vi: int):
				g.build_harbor(p, vi)
				_done(), back)
		"post":
			var map := post_hexes()
			s.pick_board("hex", spots, "Wähle die Heimatinsel für den Handelsposten.", func(hi: int):
				g.build_post(p, int(map[hi]))
				_done(), back)
		"monument":
			g.build_monument(p)
			_done()
