extends RefCounted
## Aufbau NEU („Dorf“): Computer, der sein EIGENES Dorf aufbaut – sammeln, bauen, wachsen – und ab Mittel auch
## angreift. Er spielt über dieselben Befehle wie ein Mensch (d_game.gd cmd) und prüft jeden Wunsch vorher mit why_not;
## er kennt keinen Zufall (gleiche Partie, gleiche Züge).
## Vier Stufen (LEVELS: Leicht, Mittel, Schwer, Brutal) unterscheiden sich nur in Werten aus dorf.json
## (bot.<Wert>.<Stufe>), geprüft in tests/dorf_bot_test.gd:
##   think_seconds  wie oft er nachdenkt
##   grow_seconds   Abstand zwischen zwei neuen Bewohnern (sein Tempo: Leicht wächst gemächlich)
##   max_pop        so groß wird sein Dorf höchstens
##   stock_cap      ab diesem Vorrat sammelt nur noch einer weiter
##   stock_max      ab diesem Vorrat sammelt niemand mehr (Obergrenze: Er hortet nicht endlos); wer nichts zu tun
##                  hat, hat Feierabend und schlendert durchs Dorf (d_game.gd _leisure)
##   actions        wie viele Insulaner er je Nachdenken einteilt (Leicht lässt Leute lange stehen)
##   reach          wie weit vom Lager er Quellen noch nutzt
##   farm_pop       ab so vielen Bewohnern legt er Acker und Pferch an (Leicht spät: lebt lange vom Wildkorn)
##   lager          baut ein zweites Lager an der fernsten genutzten Landschaft (kürzere Wege)
##   craft_pop      ab so vielen Bewohnern Schmiede, danach Kaserne (0 = nie)
##   guards         so viele Wächter stellt er auf
##   wahrzeichen    krönt das ausgewachsene Dorf mit dem Wahrzeichen seines Volks
##   schmuck        schmückt sein Dorf (Brunnen, Fackeln, Bank, Beete), wenn Vorrat übrig ist
##   ausbau         baut danach weiter aus dem Überschuss: Pflasterwege vom Dorfplatz zu jedem Haus, eine Fackel
##                  an jeder Hütte, Marktstände und Vorräte am Platz (so viele Teile; 0 = nie)
##   offer_gap      Abstand zwischen zwei eigenen Angeboten an die Nachbarn (0 = bietet nie an). Angebote der
##                  Nachbarn nimmt jede Stufe an, wenn ihr das Gebotene fehlt und das Verlangte reichlich da ist.
##   raid_gap       Sekunden zwischen zwei Angriffen (0 = greift nie an: Leicht). Ein Angriff ist entweder Plündern
##                  bei einem Nachbarn (nur mit Kampf „alle“: Banner an dessen Dorfplatz) oder ein Räuberlager räumen.
##   raid_men       so viele Wächter braucht er mindestens für einen Angriff
##   raid_margin    so viel stärker als die Abwehr des Ziels muss er sein (1,5 = vorsichtig, 1,0 = wagt es knapp)
##   raid_seconds   so lange steht sein Banner beim Nachbarn, dann holt er die Wächter heim
##   yield_bonus    Ertragsvorteil in Prozent (nur Brutal; in der Wahl der Stufe genannt)

## Trainierbare Gewichte der stärksten Stufe (Brutal): Name → [Standard, kleinster, größter Wert]. Jedes Gewicht ist
## ein Faktor auf den gleichnamigen Stufenwert aus dorf.json (bot.<Wert>.brutal); need_* gewichten den Grundbedarf je
## Rohstoff (BASE_NEED). Alle 1,0 = spielt genau wie ohne Gewichte. Trainiert mit tests/dorf_evolve.gd, gespielt mit
## tests/dorf_sim.gd; die besten stehen in WEIGHTS_PATH (fehlt die Datei: Standard). Der Ertragsvorteil
## (yield_bonus) ist bewusst nicht trainierbar: Er bleibt so, wie die Wahl der Stufe ihn ansagt.
## farm_pop reicht bis 4,0 (= ab 20 Bewohnern, das Ziel der Trainingspartien): Höher ändert dort nichts mehr.
const WEIGHT_SPEC := {
	"need_wood": [1.0, 0.2, 3.0], "need_clay": [1.0, 0.2, 3.0], "need_wool": [1.0, 0.2, 3.0],
	"need_grain": [1.0, 0.2, 3.0], "need_ore": [1.0, 0.2, 3.0],
	"grow_seconds": [1.0, 0.6, 1.5],
	"max_pop": [1.0, 0.8, 1.3],
	"farm_pop": [1.0, 0.5, 4.0],
	"craft_pop": [1.0, 0.5, 2.0],
	"guards": [1.0, 0.5, 2.0],
	"stock_cap": [1.0, 0.5, 2.0],
	"stock_max": [1.0, 0.6, 2.0],
	"reach": [1.0, 0.7, 1.3],
	"ausbau": [1.0, 0.0, 1.5],
	"raid_gap": [1.0, 0.4, 3.0],
	"raid_men": [1.0, 0.5, 2.0],
	"raid_margin": [1.0, 0.6, 2.0],
	"raid_seconds": [1.0, 0.5, 2.0],
}
const NEED_KEYS: Array = ["need_wood", "need_clay", "need_wool", "need_grain", "need_ore"]
const WEIGHTS_PATH := "res://data/dorf_bot_weights.json"
static var _file_weights = null

## Längster Marsch zum Banner beim Nachbarn (Sekunden), danach kehren sie um.
const RAID_MARCH := 180
## Stufen mit Namen für die Wahl (Aufbau): leicht bis brutal.
const LEVELS: Array = [["easy", "Leicht"], ["medium", "Mittel"], ["hard", "Schwer"], ["brutal", "Brutal"]]

const DGame = preload("res://scripts/dorf/d_game.gd")
const Res = preload("res://scripts/core/res.gd")

## Grundbedarf je Rohstoff (Holz, Lehm, Wolle, Getreide, Erz): So verteilt er seine Leute ohne besonderes Ziel.
const BASE_NEED: Array = [3.0, 2.0, 1.4, 1.4, 0.3]
## Quelle je Rohstoff in der Landschaft und das Gebäude, das ihn ohne Ende liefert ("" = keins).
const WILD: Array = ["tree", "clay", "schaf", "grain", "rock"]
const FARM: Array = ["", "", "pferch", "acker", ""]
## Freier Streifen zwischen zwei Gebäuden des Computers.
const GASSE := 2.4
## Schmuck in dieser Reihenfolge: Typ und Platz vor dem Dorfplatz (x quer, z nach vorn).
const SCHMUCK: Array = [
	["brunnen", Vector2(0.0, 7.5)], ["fackel", Vector2(-3.2, 5.6)], ["fackel", Vector2(3.2, 5.6)],
	["bank", Vector2(-3.0, 9.0)], ["blumenbeet", Vector2(4.2, 9.2)], ["pflanzkuebel", Vector2(-1.8, 5.0)],
]
## Ausbau am Dorfplatz, wenn das Dorf steht (nach den Wegen und den Fackeln an den Hütten).
const AUSBAU: Array = [
	["marktstand", Vector2(-6.5, 7.0)], ["marktstand_tuch", Vector2(6.5, 7.0)], ["fahne", Vector2(0.0, 11.5)],
	["lagerfeuer", Vector2(-7.5, 12.0)], ["bank", Vector2(-9.6, 13.4)], ["bank", Vector2(-5.4, 14.2)],
	["wegweiser", Vector2(2.6, 12.5)], ["holzstapel", Vector2(8.6, 10.4)], ["faesser", Vector2(7.2, 12.6)],
	["kisten", Vector2(9.4, 12.8)], ["sackstapel", Vector2(-9.2, 8.6)], ["laterne", Vector2(-2.6, 11.6)],
	["laterne", Vector2(2.6, 9.4)], ["heuhaufen", Vector2(10.6, 7.4)], ["pflanzkuebel", Vector2(1.8, 5.0)],
	["blumenbeet", Vector2(-5.0, 11.0)],
]

var game: DGame
var player := 0
var level := "medium"
## Online am Gast (Tests): (Befehl, Angaben) geht als Wunsch an den Host statt direkt in die Partie.
var act := Callable()
var _next := 0
var _grow_next := 0
var _offer_next := 0
## Gewichte (WEIGHT_SPEC), nur für Brutal; leer = Standard.
var weights := {}
## Wie oft er angegriffen hat (Banner beim Nachbarn oder Wächter an ein Räuberlager; Tests).
var raids := 0
var _raid_next := 0
var _raid_home := 0
## Räuberlager, das seine Wächter gerade räumen (-1 = keins).
var _camp := -1
## Was er als Nächstes bauen will und noch nicht bezahlen kann ("" = nichts): Dafür sammelt er gezielt.
var goal := ""
## Zählt abgelehnte Befehle (Tests: muss 0 bleiben, er fragt vorher).
var refused := 0
## Ausbau-Teile, für die sich kein Platz fand.
var _skipped := 0


func _init(g: DGame, p: int, lv := "medium", w := {}) -> void:
	game = g
	player = p
	level = lv if is_level(lv) else "medium"
	if level == "brutal":
		weights = clamp_weights(w if not w.is_empty() else load_weights())
	if not bool(game.players[p].get("auto", false)):
		game.set_auto(p, true)
	var yb := int(_opt("yield_bonus", 0.0))
	if yb != int(game.players[p].get("yb", 0)):
		game.set_bonus(p, yb)
	# Der erste Angriff kommt frühestens nach einer vollen Pause (niemand wird in den ersten Minuten überrannt).
	_raid_next = game.tick + int(_opt("raid_gap", 0.0) * DGame.TICKS_PER_SECOND)


static func is_level(lv: String) -> bool:
	return LEVELS.any(func(e): return e[0] == lv)


static func default_weights() -> Dictionary:
	var out := {}
	for k in WEIGHT_SPEC:
		out[k] = float(WEIGHT_SPEC[k][0])
	return out


## In die Grenzen von WEIGHT_SPEC; fehlende oder unlesbare Schlüssel = Standard, fremde fallen weg.
static func clamp_weights(w: Dictionary) -> Dictionary:
	var out := default_weights()
	for k in out:
		var v = w.get(k)
		if v is float or v is int:
			out[k] = clampf(float(v), float(WEIGHT_SPEC[k][1]), float(WEIGHT_SPEC[k][2]))
	return out


## Gewichte aus WEIGHTS_PATH ({"weights": {Name: Wert}}); fehlt die Datei oder ist sie unlesbar: {} (= Standard).
## Einmal gelesen und gemerkt.
static func load_weights(path := WEIGHTS_PATH) -> Dictionary:
	if path == WEIGHTS_PATH and _file_weights != null:
		return _file_weights
	var out := {}
	if FileAccess.file_exists(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary and data.get("weights") is Dictionary:
			out = clamp_weights(data.weights)
		else:
			push_warning("Aufbau-Bot-Gewichte unlesbar: " + path)
	if path == WEIGHTS_PATH:
		_file_weights = out
	return out


## Wert der Stufe aus dorf.json (bot.<key>.<Stufe>).
func _opt(key: String, fallback: float) -> float:
	var v := float((game.cfg.get("bot", {}) as Dictionary).get(key, {}).get(level, fallback))
	return v * float(weights.get(key, 1.0))


func _do(name: String, args: Array) -> bool:
	if game.why_not(player, name, args) != "":
		return false
	if act.is_valid():
		act.call(name, args)
		return true
	if not game.cmd(player, name, args):
		refused += 1
		return false
	return true


## Nach jedem Schritt der Partie aufrufen; er denkt nur alle think_seconds.
func tick() -> void:
	if game.phase != "run" or game.tick < _next:
		return
	_next = game.tick + maxi(1, int(_opt("think_seconds", 4.0) * DGame.TICKS_PER_SECOND))
	_plan()
	_trade()
	_military()
	_offense()
	_staff(int(_opt("actions", 2.0)))


# --- Zählen -----------------------------------------------------------------------

func _count(type: String, only_done := false) -> int:
	var n := 0
	for b in game.buildings:
		if int(b.p) == player and str(b.type) == type and (bool(b.done) or not only_done):
			n += 1
	return n


func _first(type: String, only_done := true) -> Dictionary:
	for b in game.buildings:
		if int(b.p) == player and str(b.type) == type and (bool(b.done) or not only_done):
			return b
	return {}


func _sites() -> int:
	var n := 0
	for b in game.buildings:
		if int(b.p) == player and not bool(b.done):
			n += 1
	return n


func _stock(r: int) -> int:
	return int(game.players[player].res[r])


## Obergrenze und Sparschwelle je Ware (stock_max, stock_cap), höchstens bis kurz unter den Lagerplatz des Dorfs
## (DGame.stock_cap): Darüber verdirbt Gesammeltes, Sammeln lohnt nicht.
func _max_of(r: int) -> int:
	return mini(int(_opt("stock_max", 90.0)), game.stock_cap(player, r) - 4)


func _cap_of(r: int) -> int:
	return mini(int(_opt("stock_cap", 40.0)), _max_of(r))


func _hall() -> Vector2:
	return game.players[player].start


## Wie viele eigene Insulaner holen gerade diesen Rohstoff?
func _gathering(r: int) -> int:
	var n := 0
	for isl in game.islanders:
		if int(isl.p) != player or str(isl.task) != "gather" or bool(isl.quit):
			continue
		var tk := str(isl.tk)
		var t := int(isl.t)
		if tk == "n" and t >= 0 and t < game.nodes.size():
			if Res.KEYS.find(str(game.cfg.nodes[game.nodes[t].kind].res)) == r:
				n += 1
		elif tk == "b":
			var b := game.building(t)
			if not b.is_empty() and Res.KEYS.find(str(game.btype(b).get("res", ""))) == r:
				n += 1
	return n


# --- Bauen ------------------------------------------------------------------------

## Was das Dorf als Nächstes braucht ("" = nichts, "insulaner" = einen Bewohner rufen).
func _want() -> String:
	var pop := game.pop(player)
	var beds := game.beds(player)
	var farm_pop := int(_opt("farm_pop", 6.0))
	var grows := pop < int(_opt("max_pop", 24.0))
	# Betten zuerst: Ohne Schlafplatz wächst nichts. Hütten im Bau zählen schon mit.
	var coming := _count("huette") - _count("huette", true)
	if grows and coming == 0 and pop >= beds:
		return "huette"
	if pop >= farm_pop and _count("acker") < 1 + int(pop >= farm_pop + 8):
		return "acker"
	if pop >= farm_pop and _count("pferch") < 1 + int(pop >= farm_pop + 8):
		return "pferch"
	if _opt("lager", 0.0) > 0.0 and pop >= 9 and _count("lager") < 1:
		return "lager"
	var craft_pop := int(_opt("craft_pop", 0.0))
	if craft_pop > 0 and pop >= craft_pop and _opt("guards", 0.0) > 0.0:
		if _count("schmiede") < 1:
			return "schmiede"
		if _count("kaserne") < 1 and pop >= craft_pop + 2:
			return "kaserne"
	if grows and pop < beds and game.tick >= _grow_next:
		return "insulaner"
	# Ist das Dorf ausgewachsen, krönt er es mit dem Wahrzeichen seines Volks.
	if not grows and _opt("wahrzeichen", 0.0) > 0.0 and game.cfg.buildings.has("wahrzeichen") and not game.has_unique(player, "wahrzeichen"):
		return "wahrzeichen"
	return ""


func _plan() -> void:
	goal = ""
	var want := _want()
	if want == "":
		_decorate()
		return
	# Noch nicht freigeschaltet: zuerst das Rathaus ausbauen (das Wahrzeichen hält auch dabei den Schmuck nicht auf).
	if want != "insulaner" and game.locked(player, want):
		_raise_hall()
		if want == "wahrzeichen":
			_decorate()
		return
	if want == "wahrzeichen":
		# Das Wahrzeichen hält den Ausbau nie auf: Geht es gerade nicht (Vorrat, Platz, Baustellen), schmückt er weiter.
		if _sites() < 2 and Res.covers(game.players[player].res, game.cost_of(want)):
			var spot := _spot(want)
			if spot.x < 1e5 and _do("build", [want, spot.x, spot.y, _facing(spot)]):
				return
		_decorate()
		return
	if want == "insulaner":
		if _do("train", []):
			_grow_next = game.tick + int(_opt("grow_seconds", 30.0) * DGame.TICKS_PER_SECOND)
		else:
			goal = want
		return
	# Nie mehr als zwei Baustellen zugleich: Sonst steht alles halb fertig herum.
	if _sites() >= 2:
		return
	if not Res.covers(game.players[player].res, game.cost_of(want)):
		goal = want
		return
	var at := _spot(want)
	if at.x > 1e5:
		return
	_do("build", [want, at.x, at.y, _facing(at)])


## Rathaus eine Stufe höher: sofort, wenn es geht, sonst wird der Preis sein Sammelziel ("rathaus").
func _raise_hall() -> void:
	var hall := _first("dorfplatz")
	if hall.is_empty():
		return
	var why := game.why_not(player, "upgrade", [int(hall.id)])
	if why == "":
		_do("upgrade", [int(hall.id)])
	elif why == "cost":
		goal = "rathaus"


## Kosten des Ziels, das er gerade nicht bezahlen kann (sonst leer).
func _goal_cost() -> Array:
	if goal == "":
		return Res.empty()
	if goal == "rathaus":
		var hall := _first("dorfplatz")
		return game.upgrade_cost(hall) if not hall.is_empty() else Res.empty()
	return game.islander_cost() if goal == "insulaner" else game.cost_of(goal)


## Drehung, mit der die Vorderseite (+Z) zum Dorfplatz zeigt.
# --- Handel -----------------------------------------------------------------------

## Nimmt ein passendes Angebot eines Nachbarn an, sonst bietet er selbst an, was ihm fürs Ziel fehlt.
func _trade() -> void:
	var cost := _goal_cost()
	var lot := game.trade_lot()
	for from in game.players.size():
		if from == player or not game.has_offer(from):
			continue
		var o := game.offer_of(from)
		var give := int(o.give)
		var want := int(o.want)
		var spare := _stock(want) - int(cost[want])
		if spare < lot * 2:
			continue
		# Er braucht das Gebotene fürs Ziel, oder davon liegt weniger als seine Sparschwelle im Lager.
		if _stock(give) < int(cost[give]) or _stock(give) < int(_opt("stock_cap", 40.0)):
			if _do("accept", [from]):
				return
	var gap := _opt("offer_gap", 0.0)
	if gap <= 0.0 or game.tick < _offer_next or game.has_offer(player):
		return
	# Fehlt etwas fürs Ziel, will er das; sonst die Ware, von der unter der halben Sparschwelle liegt.
	# Er gibt, wovon nach dem Ziel am meisten übrig ist (mindestens zwei Lose).
	var cap := int(_opt("stock_cap", 40.0))
	var lack_r := -1
	var lack := 0
	var give_r := -1
	var most := lot * 2 - 1
	for r in Res.COUNT:
		var d := _stock(r) - int(cost[r])
		var short := maxi(-d, cap / 2 - _stock(r))
		if short > lack:
			lack = short
			lack_r = r
		if d > most:
			most = d
			give_r = r
	if lack_r >= 0 and give_r >= 0 and lack_r != give_r and _do("offer", [give_r, lack_r]):
		_offer_next = game.tick + int(gap * DGame.TICKS_PER_SECOND)


func _facing(at: Vector2) -> int:
	var to := _hall() - at
	if to.length() < 0.01:
		return 0
	return posmod(int(round(atan2(to.x, to.y) / (PI * 0.25))), 8)


## Bauplatz: in Ringen um den Dorfplatz, zuerst auf der Wiese; Felder etwas weiter draußen. Lager an der
## fernsten eigenen Landschaft. Vector2(1e6, 1e6), wenn nichts frei ist.
func _spot(type: String) -> Vector2:
	var center := _hall()
	var from := 9.5
	if type in ["acker", "pferch"]:
		from = 14.0
	elif type in ["schmiede", "kaserne"]:
		from = 11.0
	elif type == "wahrzeichen":
		from = 13.0
	elif type == "lager":
		center = _far_patch()
		from = 3.0
	for meadow_only in [true, false]:
		for ring in 16:
			var r := from + ring * 2.2
			for k in 16:
				# Abwechselnd rechts und links herum, damit das Dorf nicht nur in eine Richtung wächst.
				var a := TAU * (k * 5 % 16) / 16.0 + ring * 0.39
				var at := center + Vector2.from_angle(a) * r
				# Zuerst nur Wiese, dann der Rest: Was auf der Wiese nicht ging, geht auch im zweiten Durchgang nicht.
				if (game.biome_at(at.x, at.y) == "wiese") != meadow_only:
					continue
				# Nur auf schon gesehenem Land (wie für Menschen: Unerkundetes ist unbebaubar).
				if game.explored(player, at.x, at.y) and _roomy(type, at) and game.why_not_place(player, type, at.x, at.y, false) == "":
					return at
	return Vector2(1e6, 1e6)


## Luft zwischen den Häusern: Er baut großzügig, mit Gassen, nicht Wand an Wand.
func _roomy(type: String, at: Vector2) -> bool:
	var r := float(game.cfg.buildings[type].radius)
	for b in game.buildings:
		if at.distance_to(Vector2(b.x, b.z)) < r + float(game.btype(b).radius) + GASSE:
			return false
	return true


## Rand der fernsten Rohstoff-Landschaft in Reichweite (dort lohnt ein zweites Lager), zum Dorfplatz hin.
func _far_patch() -> Vector2:
	var hall := _hall()
	var best := hall
	var best_d := 0.0
	var reach := _opt("reach", 70.0)
	for pt in game.patches:
		if str(pt.kind) == "wiese":
			continue
		var c := Vector2(pt.x, pt.z)
		var d := c.distance_to(hall)
		# Nur im eigenen Land: näher am eigenen Dorfplatz als an jedem anderen.
		var own := true
		for pl in game.players:
			if (pl.start as Vector2) != hall and c.distance_to(pl.start) < d * 1.6:
				own = false
		if own and d > best_d and d < reach:
			best_d = d
			best = c + (hall - c).normalized() * (float(pt.r) + 3.0)
	return best


# --- Schmuck ----------------------------------------------------------------------

func _decorate() -> void:
	if _opt("schmuck", 0.0) <= 0.0 or game.pop(player) < 7 or game.decor_spec("brunnen").is_empty():
		return
	var mine := 0
	for d in game.decor:
		if int(d.p) == player and not bool(d.get("gift", false)):
			mine += 1
	if mine < SCHMUCK.size():
		_put(str(SCHMUCK[mine][0]), _hall() + (SCHMUCK[mine][1] as Vector2))
		return
	# Das Dorf steht: weiter ausbauen, ein Teil je Nachdenken, solange Überschuss da ist.
	var more := int(_opt("ausbau", 0.0))
	if more <= 0 or game.pop(player) < int(_opt("max_pop", 24.0)):
		return
	if _pave() or _torch():
		return
	# Passt ein Teil nirgends hin, lässt er es aus (sonst bliebe er daran hängen).
	var k := mine - SCHMUCK.size() - _torches() + _skipped
	if k >= 0 and k < mini(more, AUSBAU.size()) and _spare(game.decor_cost(str(AUSBAU[k][0]))):
		if not _put(str(AUSBAU[k][0]), _hall() + (AUSBAU[k][1] as Vector2)):
			_skipped += 1


## Setzt ein Schmuckteil an die Stelle oder dicht daneben; nur aus dem Überschuss (das Dorf geht vor).
func _put(type: String, want: Vector2) -> bool:
	if game.decor_spec(type).is_empty() or not _spare(game.decor_cost(type)):
		return false
	for ring in 6:
		for k in 8:
			var at := want + (Vector2.from_angle(TAU * k / 8.0) * ring * 1.2 if ring > 0 else Vector2.ZERO)
			if game.why_not_decor(player, type, at.x, at.y, 0) == "":
				return _do("decor", [type, at.x, at.y, 0])
			if ring == 0:
				break
	return false


func _spare(cost: Array) -> bool:
	for r in Res.COUNT:
		if int(cost[r]) > 0 and _stock(r) < int(cost[r]) + 8:
			return false
	return true


## Pflastert den Weg vom Dorfplatz zu den eigenen Häusern, eine Kachel je Nachdenken. true = gelegt.
func _pave() -> bool:
	if game.decor_spec("pflaster").is_empty() or not _spare(game.decor_cost("pflaster")):
		return false
	var hall := _hall()
	for b in game.buildings:
		if int(b.p) != player or not bool(b.done) or str(b.type) == "dorfplatz":
			continue
		var to := Vector2(b.x, b.z)
		var steps := int(hall.distance_to(to) / (DGame.PATH_CELL * 0.5))
		for k in range(1, steps):
			var at := hall.lerp(to, float(k) / steps)
			var c: Vector2i = game.path_cell(at.x, at.y)
			if game.paths.has(c):
				continue
			if game.why_not_path(player, "pflaster", c.x, c.y) == "":
				return _do("path", ["pflaster", c.x, c.y])
	return false


## Fackeln an den Hütten: so viele stehen schon (über die zwei am Dorfplatz hinaus).
func _torches() -> int:
	var n := 0
	for d in game.decor:
		# Geschenkte Fackeln vom Start (Völker-Schmuck) zählen nicht: Sie hat er nicht selbst gesetzt.
		if int(d.p) == player and str(d.type) == "fackel" and not bool(d.get("gift", false)):
			n += 1
	return maxi(0, n - 2)


## Eine Fackel neben die Tür jeder Hütte, die noch keine hat. true = gesetzt.
func _torch() -> bool:
	if not _spare(game.decor_cost("fackel")):
		return false
	for b in game.buildings:
		if int(b.p) != player or not bool(b.done) or str(b.type) != "huette":
			continue
		var c := Vector2(b.x, b.z)
		var r := float(game.btype(b).radius)
		var lit := false
		for d in game.decor:
			if str(d.type) == "fackel" and c.distance_to(Vector2(d.x, d.z)) < r + 1.8:
				lit = true
				break
		if lit:
			continue
		var front := (_hall() - c).normalized()
		var side := Vector2(-front.y, front.x)
		for off in [front * (r + 0.5) + side * 1.2, front * (r + 0.5) - side * 1.2, side * (r + 0.6), -side * (r + 0.6)]:
			var at: Vector2 = c + off
			if game.why_not_decor(player, "fackel", at.x, at.y, 0) == "":
				return _do("decor", ["fackel", at.x, at.y, 0])
	return false


# --- Wehr -------------------------------------------------------------------------

func _military() -> void:
	var want := int(_opt("guards", 0.0))
	var smithy := _first("schmiede")
	if want <= 0 or smithy.is_empty():
		return
	var have := game.guards(player).size()
	for isl in game.islanders:
		if int(isl.p) == player and str(isl.task) == "drill":
			have += 1
	var need_arms := have + game.arms(player) < want
	var at_work := game.workers_at("b", int(smithy.id), player)
	if need_arms and at_work == 0 and _stock(Res.ORE) >= 1 and _stock(Res.WOOD) >= 3:
		_do("send", ["b", int(smithy.id)])
	elif not need_arms and at_work > 0:
		_do("recall", ["b", int(smithy.id)])
	if have < want and game.arms(player) >= int(game.cfg.guard.arms):
		_do("enlist", [])


# --- Angriff ----------------------------------------------------------------------

## Leicht greift nie an. Ab Mittel alle raid_gap Sekunden: Plündern beim schwächsten Nachbarn, den er sicher schlägt
## (Kampf „alle“), sonst ein Räuberlager räumen, dem seine Wächter gewachsen sind. Danach holt er sie heim.
func _offense() -> void:
	var gap := _opt("raid_gap", 0.0)
	if gap <= 0.0:
		return
	var pl: Dictionary = game.players[player]
	if bool(pl.rally):
		# Die Zeit beim Nachbarn zählt erst, wenn die Wächter am Banner stehen (der Weg ist weit); kommen sie nicht an
		# (RAID_MARCH), holt er sie trotzdem heim.
		if _raid_home < 0:
			var flag := Vector2(pl.rx, pl.rz)
			var near := float(game.cfg.guard.ring) + 4.0
			if game.guards(player).any(func(i): return Vector2(i.x, i.z).distance_to(flag) <= near):
				_raid_home = game.tick + int(_opt("raid_seconds", 40.0) * DGame.TICKS_PER_SECOND)
			elif game.tick >= _raid_next - int(gap * DGame.TICKS_PER_SECOND) + RAID_MARCH * DGame.TICKS_PER_SECOND:
				_raid_home = game.tick
		if _raid_home >= 0 and game.tick >= _raid_home:
			_do("home", [])
		return
	if _camp >= 0:
		var c: Dictionary = game.camps[_camp]
		if bool(c.get("gone", false)) or int(c.men) <= 0:
			_camp = -1
			_bring_home()
		return
	if game.tick < _raid_next:
		return
	var squad := game.guards(player)
	if squad.size() < int(_opt("raid_men", 3.0)):
		return
	var margin := _opt("raid_margin", 1.5)
	if game.fight == "alle":
		var atk := game._power(squad, "ansturm")
		var best := -1
		var best_d := INF
		for q in game.players.size():
			if q == player:
				continue
			var dfn := game.defense(q)
			if float(atk) > float(dfn) * margin + 0.5:
				var d := _hall().distance_to(game.players[q].start)
				if d < best_d:
					best_d = d
					best = q
		if best >= 0:
			var at: Vector2 = game.players[best].start
			if _do("rally", [at.x, at.y]):
				raids += 1
				_raid_home = -1
				_raid_next = game.tick + int(gap * DGame.TICKS_PER_SECOND)
				return
	if game.fight != "friedlich":
		var ids: Array = squad.map(func(i): return int(i.id))
		var pick := -1
		var pick_d := INF
		for k in game.camps.size():
			var c: Dictionary = game.camps[k]
			if bool(c.get("gone", false)) or int(c.men) <= 0:
				continue
			if float(squad.size()) < float(game.camp_fighters(c)) * margin + 1.0:
				continue
			var d := _hall().distance_to(Vector2(c.x, c.z))
			if d < pick_d:
				pick_d = d
				pick = k
		if pick >= 0 and _do("order", [ids, "c", pick]):
			raids += 1
			_camp = pick
			_raid_next = game.tick + int(gap * DGame.TICKS_PER_SECOND)


## Wächter nach dem Räumen wieder ans Dorf.
func _bring_home() -> void:
	var ids: Array = game.guards(player).map(func(i): return int(i.id))
	if not ids.is_empty():
		var h := _hall()
		_do("move", [ids, h.x, h.y + 6.0])


# --- Leute einteilen --------------------------------------------------------------

## Wie dringend der Rohstoff ist: Grundbedarf, mehr für das wartende Ziel, weniger bei vollem Vorrat und wenn
## schon viele daran arbeiten.
func _need(r: int, extra: Array) -> float:
	var w := float(BASE_NEED[r]) * float(weights.get(NEED_KEYS[r], 1.0))
	if r == Res.ORE and _count("schmiede") > 0 and _opt("guards", 0.0) > 0.0:
		w = 1.2
	var lack := int(_goal_cost()[r]) - _stock(r)
	if lack > 0:
		w += 3.0 + lack
	elif _stock(r) >= _cap_of(r):
		# Voller Vorrat: Einer bleibt dabei (das Dorf soll nicht stillstehen), mehr nicht.
		if _stock(r) >= _max_of(r):
			return 0.0
		return 0.05 if _gathering(r) + int(extra[r]) == 0 else 0.0
	# Fehlt nur wenig bis zur Sparschwelle, gehen auch nur wenige: Sonst holen nach einer großen Ausgabe alle Freien
	# zugleich denselben Rohstoff und der Vorrat schießt weit über die Obergrenze.
	if lack <= 0 and (_gathering(r) + int(extra[r])) * 3 >= _cap_of(r) - _stock(r) + 3:
		return 0.0
	w /= 1.0 + _stock(r) / 14.0
	return w / (1.0 + float(_gathering(r)) + float(extra[r]))


## Beste Quelle für den Rohstoff: eigener Acker oder Pferch mit freiem Platz, sonst die nächste wilde Quelle am
## Lager. {} = keine in Reichweite.
func _source(r: int) -> Dictionary:
	if str(FARM[r]) != "":
		for b in game.buildings:
			if int(b.p) == player and str(b.type) == str(FARM[r]) and bool(b.done) and game.workers_at("b", int(b.id)) < game.slots_at("b", int(b.id)):
				return {"tk": "b", "t": int(b.id)}
	var stores: Array = []
	for b in game.buildings:
		if int(b.p) == player and bool(b.done) and bool(game.btype(b).get("store", false)):
			stores.append(Vector2(b.x, b.z))
	var reach := _opt("reach", 70.0)
	var best := -1
	var best_d := reach
	for nd in game.nodes:
		if str(nd.kind) != str(WILD[r]) or int(nd.left) <= 0:
			continue
		var at := Vector2(nd.x, nd.z)
		var d := 1e9
		for s in stores:
			d = minf(d, at.distance_to(s))
		if d < best_d and game.workers_at("n", int(nd.id)) < game.slots_at("n", int(nd.id)):
			best_d = d
			best = int(nd.id)
	return {} if best < 0 else {"tk": "n", "t": best}


func _staff(actions: int) -> void:
	# Baustellen ohne Bauleute zuerst.
	for b in game.buildings:
		if actions <= 0 or game.idle_count(player) == 0:
			break
		if int(b.p) == player and not bool(b.done) and game.workers_at("b", int(b.id)) == 0:
			if _do("send", ["b", int(b.id)]):
				actions -= 1
	var extra: Array = [0, 0, 0, 0, 0]
	while actions > 0 and game.idle_count(player) > 0:
		var order: Array = [0, 1, 2, 3, 4]
		var needs: Array = []
		for r in Res.COUNT:
			needs.append(_need(r, extra))
		order.sort_custom(func(a, b): return float(needs[a]) > float(needs[b]) or (float(needs[a]) == float(needs[b]) and a < b))
		var sent := false
		for r in order:
			if float(needs[r]) <= 0.0:
				continue
			var src := _source(int(r))
			if not src.is_empty() and _do("send", [str(src.tk), int(src.t)]):
				extra[int(r)] = int(extra[int(r)]) + 1
				sent = true
				break
		if not sent:
			break
		actions -= 1
	# Volle Vorräte: Wer daran noch sammelt, hört auf (einer je Nachdenken); an der Obergrenze auch der Letzte.
	for r in Res.COUNT:
		var keep := 0 if _stock(r) >= _max_of(r) else 1
		if _stock(r) >= _cap_of(r) + 4 and int(_goal_cost()[r]) <= _stock(r) and _gathering(r) > keep and _recall_from(r):
			break
	# Steht eine Baustelle still, weil alle sammeln: einen vom vollsten Vorrat abziehen.
	if game.idle_count(player) == 0:
		for b in game.buildings:
			if int(b.p) == player and not bool(b.done) and game.workers_at("b", int(b.id)) == 0:
				_free_one()
				break


## Rohstoff, den dieser Insulaner gerade holt (-1 = keinen).
func _res_of(isl: Dictionary) -> int:
	if int(isl.p) != player or str(isl.task) != "gather" or bool(isl.quit) or int(isl.t) < 0:
		return -1
	if str(isl.tk) == "n":
		return Res.KEYS.find(str(game.cfg.nodes[game.nodes[int(isl.t)].kind].res))
	var b := game.building(int(isl.t))
	return -1 if b.is_empty() else Res.KEYS.find(str(game.btype(b).get("res", "")))


## Ruft einen Sammler dieses Rohstoffs ab; false, wenn keiner daran sammelt.
func _recall_from(r: int) -> bool:
	for isl in game.islanders:
		if _res_of(isl) == r:
			return _do("recall", [str(isl.tk), int(isl.t)])
	return false


## Ruft einen Sammler ab, und zwar vom Rohstoff mit dem größten Vorrat.
func _free_one() -> void:
	var best := -1
	for isl in game.islanders:
		var r := _res_of(isl)
		if r >= 0 and (best < 0 or _stock(r) > _stock(best)):
			best = r
	if best >= 0:
		_recall_from(best)
