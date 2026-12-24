extends SceneTree
## Regel-Invarianten über viele Zufallspartien (klassisch: alle Brettgrößen, 3 und 4 Spieler, alle Völker und
## Stufen; Archipel: 2–4 Spieler). Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/invarianten.gd -- [--partien=2000] [--seed=1]
##     [--nur=klassisch|archipel] [--kurz]
## Je Schritt (Computer oder Zufallsspieler) wird geprüft:
## - Rohstoffe erhalten: Bank + Hände je Rohstoff = Bankvorrat, nichts negativ; Entwicklungskarten: Stapel + Hände +
##   ausgespielt = Anfangsstapel; Figuren: gebaut + übrig = Vorrat.
## - Siegpunkte = Summe der Quellen (Siedlungen, Städte, Titel, Siegpunktkarten), unabhängig nachgerechnet; der
##   Längste Handelsweg (eigene Wegsuche) und die Stärkste Wache stimmen mit den Regeln überein.
## - Bauabstände (kein Gebäude neben einem anderen), jede Straße hängt am eigenen Netz, jedes Gebäude an einer
##   eigenen Straße; der Sturm liegt auf genau einem Landfeld und zieht bei jedem Versetzen weiter.
## - Handel im Gleichgewicht: Spielerhandel tauscht genau das Angebot, Bankhandel genau den Kurs.
## - Abgelehnte Aktionen ändern nichts (gleiche Prüfsumme); Speichern und Laden ergibt in jedem Zug dieselbe
##   Prüfsumme, und von einem geladenen Stand aus läuft die Partie Schritt für Schritt identisch weiter.
## Ende mit Code 0, wenn keine Invariante verletzt wurde.

const Res = preload("res://scripts/core/res.gd")
const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const BOARDS: Array = ["standard", "gross", "riesig"]
const LEVELS: Array = ["easy", "medium", "hard"]
const STEP_CAP := 60000
const TURN_CAP := 700
## Schritte, die eine geladene Kopie neben dem Original weiterläuft (Fortgang identisch).
const FOLLOW := 40
## Anteil der Schritte, in denen statt des Computers ein Zufallsspieler eine beliebige (oft ungültige) Aktion versucht.
const FUZZ := 0.25


func _initialize() -> void:
	ErrorGuard.install()
	var opt := {"partien": "", "seed": "1", "nur": ""}
	var short := false
	for a in OS.get_cmdline_user_args():
		if a == "--kurz":
			short = true
			continue
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	var n := int(opt.partien) if opt.partien != "" else (24 if short else 2000)
	if opt.has("partie"):
		# Eine einzelne Partie nachspielen (Nummer aus der Fehlermeldung: Seed - 100003 * seed).
		var cfgs := {}
		for b in BOARDS:
			cfgs[b] = Game.load_config("res://data/balance.json", b)
		var one: Dictionary = _classic_game(cfgs, Bot.load_weights(), int(opt.seed), int(opt.partie)) if opt.nur != "archipel" \
			else _archipel_game(AGame.load_config(), int(opt.seed), int(opt.partie))
		print(one.errors)
		quit(ErrorGuard.code(one.errors.is_empty()))
		return
	var seed_value := int(opt.seed)
	var errors: Array = []
	var t0 := Time.get_ticks_msec()
	if opt.nur != "archipel":
		var r := run_classic(n, seed_value)
		errors.append_array(r.errors)
		print("Klassisch: %d Partien, %d Schritte, %d Speicherproben, %d Fortsetzungen, %d abgelehnte Aktionen geprüft, %d Fehler" % [
			r.games, r.steps, r.saves, r.follows, r.rejected, r.errors.size()])
	if opt.nur != "klassisch":
		var r := run_archipel(maxi(1, n / 2), seed_value)
		errors.append_array(r.errors)
		print("Archipel: %d Partien, %d Schritte, %d Speicherproben, %d Fortsetzungen, %d abgelehnte Aktionen geprüft, %d Fehler" % [
			r.games, r.steps, r.saves, r.follows, r.rejected, r.errors.size()])
	for e in errors.slice(0, 30):
		print("  FEHLER: ", e)
	print("Invarianten: %d Fehler (%.1f s)" % [errors.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	quit(ErrorGuard.code(errors.is_empty()))


## Spielt n Partien parallel (alle Kerne). f(gi) -> {errors, steps, saves, follows, rejected}.
static func _parallel(n: int, f: Callable) -> Dictionary:
	var out := {"games": n, "steps": 0, "saves": 0, "follows": 0, "rejected": 0, "errors": []}
	var lock := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(gi: int):
		var r: Dictionary = f.call(gi)
		lock.lock()
		for k in ["steps", "saves", "follows", "rejected"]:
			out[k] += int(r[k])
		out.errors.append_array(r.errors)
		lock.unlock(), n)
	WorkerThreadPool.wait_for_group_task_completion(task)
	out.errors.sort()
	return out


# ============================================================== Klassisch

static func run_classic(n: int, seed_value := 1) -> Dictionary:
	var cfgs := {}
	for b in BOARDS:
		cfgs[b] = Game.load_config("res://data/balance.json", b)
	var weights := Bot.load_weights()
	return _parallel(n, func(gi: int): return _classic_game(cfgs, weights, seed_value, gi))


## Aufbau einer Partie aus ihrer Nummer: Brett, Spielerzahl, Völker, Stufen und Startwurf reihum gestreut.
static func _classic_game(cfgs: Dictionary, weights: Dictionary, seed_value: int, gi: int) -> Dictionary:
	var rg := RandomNumberGenerator.new()
	rg.seed = seed_value * 7919 + gi * 31 + 5
	var board: String = BOARDS[gi % BOARDS.size()]
	var count := 3 + (gi / BOARDS.size()) % 2
	var peoples: Array = PEOPLES.duplicate()
	for i in range(peoples.size() - 1, 0, -1):
		var j := rg.randi_range(0, i)
		var t = peoples[i]
		peoples[i] = peoples[j]
		peoples[j] = t
	peoples = peoples.slice(0, count)
	var cfg: Dictionary = cfgs[board]
	var g = Game.new()
	g.setup(cfg, peoples, seed_value * 100003 + gi)
	if gi % 3 == 0:
		g.begin_start_roll()
	var seats: Array = []
	for i in count:
		seats.append({"bot": true, "level": LEVELS[(gi + i) % LEVELS.size()]})
	var bot = Bot.new(seed_value * 31 + gi, weights)
	bot.set_levels_from_seats(seats)
	var tag := "Klassisch %s, %d Spieler, Seed %d" % [board, count, seed_value * 100003 + gi]
	var st := {"errors": [], "steps": 0, "saves": 0, "follows": 0, "rejected": 0, "played": {}, "events": [],
		"deck": g.dev_deck.size(), "tag": tag}
	var on_event := func(kind: String, data: Dictionary): st.events.append([kind, data.duplicate(true)])
	g.event.connect(on_event)
	var follow_turns := {}
	for k in 3:
		follow_turns[rg.randi_range(2, 60)] = true
	var last_turn := -1
	while g.phase != Game.Phase.GAME_OVER and st.errors.is_empty():
		st.steps += 1
		if st.steps > STEP_CAP or g.turn_number > TURN_CAP:
			st.errors.append("%s: Partie endet nicht (Zug %d)" % [tag, g.turn_number])
			break
		var before := _classic_before(g)
		st.events.clear()
		if g.turn_number != last_turn and not g.is_setup() and g.phase == Game.Phase.ROLL:
			last_turn = g.turn_number
			# In jedem Zug: Speichern und Laden ergibt dieselbe Prüfsumme; an einigen Zügen läuft die Kopie mit.
			_classic_save_check(g, cfg, st, follow_turns.has(g.turn_number), weights, seats, seed_value * 977 + gi)
		var fuzz: bool = rg.randf() < FUZZ and not g.is_setup() and g.phase != Game.Phase.START_ROLL
		var r: Dictionary
		if g.phase == Game.Phase.START_ROLL:
			# Den Startwurf würfelt der Bildschirm, nicht der Computer.
			r = g.roll_for_order()
		else:
			r = _classic_fuzz(g, rg) if fuzz else bot.step(g)
		if not r.ok and not (fuzz and r.has("no_check")):
			if not fuzz and g.phase != Game.Phase.MAIN and g.phase != Game.Phase.TRADE_PENDING:
				st.errors.append("%s: Computer hängt in Phase %d: %s" % [tag, g.phase, r.err])
			elif SaveGame.state_hash(g) != before.hash:
				st.errors.append("%s: Abgelehnte Aktion (%s) hat den Zustand geändert" % [tag, str(r.get("what", "Computer"))])
			st.rejected += 1
		_classic_events(g, before, st)
		var err := classic_check(g, st)
		if err != "":
			st.errors.append("%s, Zug %d, Phase %d: %s (nach %s)" % [tag, g.turn_number, g.phase, err, str(r.get("what", "Computer"))])
	g.event.disconnect(on_event)
	if st.errors.is_empty():
		var err := _classic_end(g)
		if err != "":
			st.errors.append("%s: %s" % [tag, err])
	return st


static func _classic_before(g) -> Dictionary:
	var res: Array = []
	for p in g.players:
		res.append(p.res.duplicate())
	return {"hash": SaveGame.state_hash(g), "res": res, "bank": g.bank.duplicate(), "storm": g.storm_hex,
		"phase": g.phase, "active": g.active, "trade": g.pending_trade.duplicate(true)}


## Ereignisse des letzten Schritts gegen die Zustandsänderung prüfen (Handel, Sturm, Abwurf, Karten).
static func _classic_events(g, before: Dictionary, st: Dictionary) -> void:
	var traded := false
	for ev in st.events:
		var kind: String = ev[0]
		var d: Dictionary = ev[1]
		match kind:
			"dev_played":
				st.played[d.type] = int(st.played.get(d.type, 0)) + 1
			"trade_done":
				traded = true
				for r in Res.COUNT:
					var df: int = g.players[d.from].res[r] - before.res[d.from][r]
					var dt: int = g.players[d.to].res[r] - before.res[d.to][r]
					if df != int(d.want[r]) - int(d.give[r]) or dt != int(d.give[r]) - int(d.want[r]):
						st.errors.append("%s: Spielerhandel nicht im Gleichgewicht bei %s" % [st.tag, Res.KEYS[r]])
						return
				if before.trade.is_empty() or before.trade.give != d.give or before.trade.want != d.want:
					st.errors.append("%s: Handel weicht vom Angebot ab" % st.tag)
			"bank_trade":
				var p: int = d.player
				for r in Res.COUNT:
					var want := (1 if r == int(d.get) else 0) - (int(d.rate) if r == int(d.give) else 0)
					if g.players[p].res[r] - before.res[p][r] != want or before.bank[r] - g.bank[r] != want:
						st.errors.append("%s: Bankhandel %d:1 nicht im Gleichgewicht" % [st.tag, int(d.rate)])
						return
				if int(d.rate) != g.trade_rate(p, int(d.give)):
					st.errors.append("%s: Bankhandel zum falschen Kurs %d statt %d" % [st.tag, int(d.rate), g.trade_rate(p, int(d.give))])
			"storm":
				if int(d.hex) == int(d.from) or int(d.from) != before.storm:
					st.errors.append("%s: Sturm bleibt stehen oder springt (%d -> %d)" % [st.tag, int(d.from), int(d.hex)])
			"seven":
				for h in d.hands:
					var must := int(h.cards) / 2 if int(h.cards) > int(h.limit) else 0
					if int(h.discard) != must or int(h.limit) != g.discard_limit(int(h.player)):
						st.errors.append("%s: Abwurf bei der 7 falsch (Spieler %d)" % [st.tag, int(h.player)])
			"discarded":
				var p: int = d.player
				var lost := 0
				for r in Res.COUNT:
					lost += before.res[p][r] - g.players[p].res[r]
				if lost != int(d.count):
					st.errors.append("%s: Abwurf %d statt %d Karten" % [st.tag, lost, int(d.count)])
			"stolen":
				var total := 0
				for r in Res.COUNT:
					total += before.res[d.victim][r] - g.players[d.victim].res[r]
				if total != int(d.count) or int(d.count) < 0:
					st.errors.append("%s: Diebstahl nimmt %d statt %d Karten" % [st.tag, total, int(d.count)])
	if not traded and before.phase == Game.Phase.TRADE_PENDING and g.phase != Game.Phase.TRADE_PENDING:
		for p in g.players.size():
			if g.players[p].res != before.res[p]:
				st.errors.append("%s: Abgelehnter Handel verschiebt Karten" % st.tag)
				return


## Alle Zustands-Invarianten der klassischen Partie. "" = in Ordnung.
static func classic_check(g, st: Dictionary) -> String:
	var per := int(g.cfg.get("bank_per_resource", 19))
	var pieces: Dictionary = g.cfg.get("pieces", {})
	# Rohstoffe und Bank.
	for r in Res.COUNT:
		var sum: int = g.bank[r]
		if g.bank[r] < 0 or g.bank[r] > per:
			return "Bank bei %s: %d" % [Res.KEYS[r], g.bank[r]]
		for p in g.players:
			if p.res[r] < 0:
				return "Spieler %d hat %d %s" % [p.index, p.res[r], Res.KEYS[r]]
			sum += p.res[r]
		if sum != per:
			return "Rohstoffe nicht erhalten bei %s: %d statt %d" % [Res.KEYS[r], sum, per]
	# Entwicklungskarten: Stapel + Hände + ausgespielt (Siegpunktkarten bleiben auf der Hand).
	var cards: int = g.dev_deck.size()
	for p in g.players:
		cards += p.dev_cards.size()
		if p.played_guards < 0 or p.played_guards > int(st.played.get("guard", 0)):
			return "Wächter ausgespielt: %d" % p.played_guards
	for t in st.played:
		cards += int(st.played[t])
	if cards != int(st.deck):
		return "Entwicklungskarten nicht erhalten: %d statt %d" % [cards, int(st.deck)]
	var guards := 0
	for p in g.players:
		guards += p.played_guards
	if guards != int(st.played.get("guard", 0)):
		return "Wächter: %d gezählt, %d ausgespielt" % [guards, int(st.played.get("guard", 0))]
	# Figuren, Bauabstand, Anschluss.
	var on_board := []
	for p in g.players:
		on_board.append({"road": 0, "settlement": 0, "city": 0})
	for v in g.buildings:
		var b: Dictionary = g.buildings[v]
		on_board[b.player]["city" if b.city else "settlement"] += 1
		for nb in g.board.vertices[v].neighbors:
			if g.buildings.has(nb):
				return "Gebäude %d und %d stehen nebeneinander" % [v, nb]
		var linked := false
		for ei in g.board.vertices[v].edges:
			linked = linked or g.roads.get(ei, -1) == b.player
		if not linked and not (g.phase == Game.Phase.SETUP_ROAD and v == g.last_setup_settlement):
			return "Gebäude %d hängt an keiner eigenen Straße" % v
	for ei in g.roads:
		var p: int = g.roads[ei]
		on_board[p].road += 1
		var e = g.board.edges[ei]
		var linked := false
		for v in [e.a, e.b]:
			if g.buildings.has(v) and g.buildings[v].player == p:
				linked = true
			for e2 in g.board.vertices[v].edges:
				linked = linked or (e2 != ei and g.roads.get(e2, -1) == p)
		if not linked:
			return "Straße %d hängt nicht am Netz von Spieler %d" % [ei, p]
	for p in g.players:
		var left := {"road": p.roads_left, "settlement": p.settlements_left, "city": p.cities_left}
		for kind in left:
			if int(left[kind]) < 0 or on_board[p.index][kind] + int(left[kind]) != int(pieces.get(kind, -1)):
				return "Figuren %s bei Spieler %d: %d gebaut + %d übrig" % [kind, p.index, on_board[p.index][kind], int(left[kind])]
	# Sturm: genau ein Feld, immer Land.
	if g.storm_hex < 0 or g.storm_hex >= g.board.hexes.size() or not g.board.hexes[g.storm_hex].land:
		return "Sturm liegt nicht auf einem Landfeld (%d)" % g.storm_hex
	# Titel.
	var road_min := int(g.cfg.get("longest_road_min", 5))
	var lengths: Array = []
	var top := 0
	for p in g.players.size():
		lengths.append(_road_length(g, p))
		top = maxi(top, lengths[p])
		if lengths[p] != g.road_length(p):
			return "Handelsweg von Spieler %d: %d statt %d" % [p, g.road_length(p), lengths[p]]
	var leaders := lengths.count(top)
	var lr: int = g.longest_road_holder
	if lr >= 0 and (lengths[lr] != top or top < road_min):
		return "Längster Handelsweg bei Spieler %d mit %d (längster %d)" % [lr, lengths[lr], top]
	if lr < 0 and top >= road_min and leaders == 1 and not g.is_setup():
		return "Längster Handelsweg (%d) ohne Inhaber" % top
	var army_min := int(g.cfg.get("largest_army_min", 3))
	var la: int = g.largest_army_holder
	var most := 0
	for p in g.players:
		most = maxi(most, p.played_guards)
	if la >= 0 and (g.players[la].played_guards != most or most < army_min):
		return "Stärkste Wache bei Spieler %d mit %d (meiste %d)" % [la, g.players[la].played_guards, most]
	if la < 0 and most >= army_min:
		return "Stärkste Wache (%d) ohne Inhaber" % most
	# Siegpunkte = Summe der Quellen.
	var bonus := int(g.cfg.get("bonus_points", 2))
	for p in g.players.size():
		var vp: int = on_board[p].settlement + 2 * on_board[p].city
		vp += bonus if lr == p else 0
		vp += bonus if la == p else 0
		if g.public_vp(p) != vp:
			return "Sichtbare Punkte von Spieler %d: %d statt %d" % [p, g.public_vp(p), vp]
		for c in g.players[p].dev_cards:
			vp += 1 if c.type == "victory_point" else 0
		if g.total_vp(p) != vp:
			return "Punkte von Spieler %d: %d statt %d" % [p, g.total_vp(p), vp]
	# Zug und Phase.
	if g.active < 0 or g.active >= g.players.size() or (g.has_left(g.active) and g.phase != Game.Phase.GAME_OVER):
		return "Ungültiger Spieler am Zug: %d" % g.active
	if g.phase == Game.Phase.DISCARD:
		if g.discard_queue.is_empty():
			return "Abwerfen ohne Abwerfende"
		for p in g.discard_queue:
			if int(g.discard_needed.get(p, 0)) <= 0 or int(g.discard_needed[p]) > g.players[p].card_count():
				return "Spieler %d soll %d Karten abwerfen" % [p, int(g.discard_needed.get(p, 0))]
	if g.phase == Game.Phase.STEAL:
		for v in g.steal_candidates:
			if v == g.active or g.players[v].card_count() <= 0:
				return "Unzulässiges Diebstahlopfer %d" % v
	if g.phase == Game.Phase.ROAD_BUILDING and (g.free_roads <= 0 or g.free_roads > 2 * 2):
		return "Gratis-Straßen: %d" % g.free_roads
	if g.phase == Game.Phase.TRADE_PENDING and (g.pending_trade.is_empty() or int(g.pending_trade.from) != g.active):
		return "Offenes Angebot passt nicht"
	if g.phase != Game.Phase.TRADE_PENDING and not g.pending_trade.is_empty():
		return "Angebot bleibt nach dem Handel offen"
	for p in g.players:
		# Grundwert: Stufe 3 kürzt die Abklingzeit, eine schon volle Ladung bleibt dann bis zum Einsatz stehen.
		var cd := int(p.people.get("ability", {}).get("cooldown", 0))
		if p.ability_charge < 0 or p.ability_charge > cd:
			return "Fähigkeit von Spieler %d bei %d/%d" % [p.index, p.ability_charge, cd]
		if p.ability_level() < 1 or p.ability_level() > p.ability_max_level():
			return "Stufe der Fähigkeit von Spieler %d: %d" % [p.index, p.ability_level()]
	return ""


## Am Ende: ein Sieger mit genug Punkten im eigenen Zug, oder niemand kann mehr Punkte holen.
static func _classic_end(g) -> String:
	if g.winner < 0 or g.winner >= g.players.size():
		return "Kein Sieger"
	var target := int(g.cfg.get("win_points", 10))
	if g.total_vp(g.winner) >= target:
		return "" if g.winner == g.active else "Sieg außerhalb des eigenen Zugs"
	if not g.no_points_left():
		return "Sieger mit %d Punkten, obwohl noch Punkte zu holen sind" % g.total_vp(g.winner)
	for p in g.players.size():
		if not g.has_left(p) and g.total_vp(p) > g.total_vp(g.winner):
			return "Sieger ohne Ziel hat nicht die meisten Punkte"
	return ""


## Längster zusammenhängender Weg, unabhängig von game.gd gerechnet: Tiefensuche über Kanten, fremde Gebäude
## unterbrechen.
static func _road_length(g, p: int) -> int:
	var best := 0
	for ei in g.roads:
		if g.roads[ei] != p:
			continue
		var e = g.board.edges[ei]
		for v in [e.a, e.b]:
			best = maxi(best, _walk(g, p, v, {}))
	return best


static func _walk(g, p: int, v: int, used: Dictionary) -> int:
	var best := 0
	for ei in g.board.vertices[v].edges:
		if used.has(ei) or g.roads.get(ei, -1) != p:
			continue
		var e = g.board.edges[ei]
		var o: int = e.b if e.a == v else e.a
		used[ei] = true
		var further := 0
		if not (g.buildings.has(o) and g.buildings[o].player != p):
			further = _walk(g, p, o, used)
		used.erase(ei)
		best = maxi(best, 1 + further)
	return best


## Speichern und Laden (auch als Text) ergibt dieselbe Prüfsumme; mit follow laufen Original und Kopie mit gleich
## gesetzten Computern weiter und müssen nach jedem Schritt gleich sein.
static func _classic_save_check(g, cfg: Dictionary, st: Dictionary, follow: bool, weights: Dictionary, seats: Array, seed_value: int) -> void:
	st.saves += 1
	var h := SaveGame.state_hash(g)
	var text := SaveGame.encode(SaveGame.to_dict(g))
	var r := SaveGame.from_dict(SaveGame.decode(text), cfg)
	if r.game == null:
		st.errors.append("%s: Laden schlägt fehl: %s" % [st.tag, r.err])
		return
	var g2 = r.game
	if SaveGame.state_hash(g2) != h:
		st.errors.append("%s, Zug %d: Geladener Stand hat eine andere Prüfsumme" % [st.tag, g.turn_number])
		return
	if not follow:
		return
	st.follows += 1
	var g1 = SaveGame.from_dict(SaveGame.decode(text), cfg).game
	var b1 = Bot.new(seed_value, weights)
	var b2 = Bot.new(seed_value, weights)
	b1.set_levels_from_seats(seats)
	b2.set_levels_from_seats(seats)
	var log1: Array = []
	var log2: Array = []
	g1.event.connect(func(k, d): log1.append([k, d.duplicate(true)]))
	g2.event.connect(func(k, d): log2.append([k, d.duplicate(true)]))
	for i in FOLLOW:
		if g1.phase == Game.Phase.GAME_OVER:
			break
		var r1: Dictionary = b1.step(g1)
		var r2: Dictionary = b2.step(g2)
		if r1 != r2 or SaveGame.state_hash(g1) != SaveGame.state_hash(g2) or var_to_str(log1) != var_to_str(log2):
			st.errors.append("%s, Zug %d: Geladener Stand läuft nach %d Schritten anders weiter" % [st.tag, g.turn_number, i + 1])
			return


## Zufallsspieler: versucht eine beliebige Aktion mit zufälligen (oft unzulässigen) Werten.
static func _classic_fuzz(g, rg: RandomNumberGenerator) -> Dictionary:
	var nv: int = g.board.vertices.size()
	var ne: int = g.board.edges.size()
	var pick := rg.randi_range(0, 17)
	var r: Dictionary
	var what := ""
	match pick:
		0:
			what = "Straße"
			r = g.build_road(rg.randi_range(-1, ne))
		1:
			what = "Siedlung"
			r = g.build_settlement(rg.randi_range(-1, nv))
		2:
			what = "Stadt"
			r = g.build_city(rg.randi_range(-1, nv))
		3:
			what = "Karte kaufen"
			r = g.buy_dev()
		4:
			what = "Bankhandel"
			r = g.bank_trade(rg.randi_range(0, Res.COUNT - 1), rg.randi_range(0, Res.COUNT - 1))
		5:
			what = "Angebot"
			var give := Res.empty()
			var want := Res.empty()
			give[rg.randi_range(0, Res.COUNT - 1)] = rg.randi_range(0, 2)
			want[rg.randi_range(0, Res.COUNT - 1)] = rg.randi_range(0, 2)
			r = g.propose_trade(rg.randi_range(-1, g.players.size()), give, want)
		6:
			r = g.respond_trade(rg.randf() < 0.5)
			r["no_check"] = true
		7:
			what = "Karte ausspielen"
			var t: String = Res.DEV_TYPES[rg.randi_range(0, Res.DEV_TYPES.size() - 1)]
			var args := {"res": [rg.randi_range(0, Res.COUNT - 1), rg.randi_range(0, Res.COUNT - 1)]} if t == "discovery" else {"res": rg.randi_range(-1, Res.COUNT - 1)}
			r = g.play_dev(t, args)
		8:
			what = "Fähigkeit"
			r = g.use_ability({"give": rg.randi_range(-1, Res.COUNT - 1), "get": rg.randi_range(-1, Res.COUNT - 1),
				"victim": rg.randi_range(-1, g.players.size())})
		9:
			what = "Stufe kaufen"
			r = g.buy_ability_level()
		10:
			what = "Sturm"
			r = g.move_storm(rg.randi_range(-1, g.board.hexes.size()))
		11:
			what = "Diebstahl"
			r = g.steal(rg.randi_range(-1, g.players.size()))
		12:
			what = "Abwerfen"
			var p := rg.randi_range(0, g.players.size() - 1)
			var a := Res.empty()
			for k in int(g.discard_needed.get(p, 1)):
				a[rg.randi_range(0, Res.COUNT - 1)] += 1
			r = g.discard(p, a)
		13:
			what = "Gratis-Straße"
			r = g.build_free_road(rg.randi_range(-1, ne))
		14:
			what = "Würfeln"
			r = g.roll()
		15:
			what = "Zugende"
			r = g.end_turn()
		16:
			what = "Angebot zurückziehen"
			r = g.cancel_trade()
		17:
			what = "Aussteigen"
			# Selten, sonst endet jede Partie mit zwei Spielern.
			r = g.leave(rg.randi_range(0, g.players.size() - 1)) if rg.randf() < 0.02 else g.leave(-1)
	r["what"] = what
	return r


# ============================================================== Archipel

static func run_archipel(n: int, seed_value := 1) -> Dictionary:
	var cfg := AGame.load_config()
	return _parallel(n, func(gi: int): return _archipel_game(cfg, seed_value, gi))


static func _archipel_game(cfg: Dictionary, seed_value: int, gi: int) -> Dictionary:
	var rg := RandomNumberGenerator.new()
	rg.seed = seed_value * 6151 + gi * 17 + 3
	var count := 2 + gi % 3
	var peoples: Array = PEOPLES.duplicate()
	for i in range(peoples.size() - 1, 0, -1):
		var j := rg.randi_range(0, i)
		var t = peoples[i]
		peoples[i] = peoples[j]
		peoples[j] = t
	peoples = peoples.slice(0, count)
	var tag := "Archipel %d Spieler, Seed %d" % [count, seed_value * 100003 + gi]
	var st := {"errors": [], "steps": 0, "saves": 0, "follows": 0, "rejected": 0, "tag": tag}
	var g := AGame.new()
	var err := g.setup(cfg, peoples, seed_value * 100003 + gi)
	if err != "":
		st.errors.append("%s: Aufbau: %s" % [tag, err])
		return st
	var seats: Array = []
	for i in count:
		seats.append({"bot": true, "level": LEVELS[(gi + i) % LEVELS.size()]})
	var bot := ABot.new(seed_value * 31 + gi)
	bot.set_levels_from_seats(seats)
	var follow_turns := {}
	for k in 3:
		follow_turns[rg.randi_range(2, 80)] = true
	var last_turn := -1
	var limit := int(g.rules.get("stock_limit", 12))
	var steps_this_turn := 0
	while g.phase != AGame.Phase.GAME_OVER and st.errors.is_empty():
		st.steps += 1
		steps_this_turn += 1
		if st.steps > STEP_CAP or steps_this_turn > 400:
			st.errors.append("%s: Partie hängt (Zug %d)" % [tag, g.turn])
			break
		if g.turn != last_turn and g.phase == AGame.Phase.ROLL:
			last_turn = g.turn
			steps_this_turn = 0
			_archipel_save_check(g, cfg, st, follow_turns.has(g.turn), seats, seed_value * 977 + gi)
		var before := _a_hash(g)
		var before_stock: Array = []
		for p in g.players:
			before_stock.append(p.stock.duplicate())
		var last := "Computer"
		if rg.randf() < FUZZ:
			var f := _archipel_fuzz(g, rg)
			last = f.what
			if not f.ok and _a_hash(g) != before:
				st.errors.append("%s: Abgelehnte Aktion (%s) hat den Zustand geändert" % [tag, f.what])
			if not f.ok:
				st.rejected += 1
		else:
			bot.step(g)
		var e := archipel_check(g, limit)
		if e != "":
			st.errors.append("%s, Zug %d, Phase %d: %s (nach %s)" % [tag, g.turn, g.phase, e, last])
	if st.errors.is_empty() and not g.stalled:
		var w := g.winner
		if w < 0 or w >= g.players.size() or g.players[w].monument < g.monument_stages(w) or w != g.current:
			st.errors.append("%s: Sieger %d ohne fertiges Monument im eigenen Zug" % [tag, w])
	return st


## Prüfsumme des Archipel-Zustands (Spielstand als Text).
static func _a_hash(g) -> String:
	return var_to_str(g.to_dict()).sha256_text()


static func archipel_check(g, limit: int) -> String:
	var n: int = g.players.size()
	for p in g.players:
		for i in AGame.GOODS:
			if p.stock[i] < 0:
				return "Spieler %d hat %d %s" % [p.index, p.stock[i], AGame.KEYS[i]]
			if p.stock[i] > limit:
				return "Spieler %d hat %d %s über dem Lager (%d)" % [p.index, p.stock[i], AGame.KEYS[i], limit]
		if p.monument < 0 or p.monument > g.monument_stages(p.index):
			return "Monument von Spieler %d auf Stufe %d" % [p.index, p.monument]
		if p.fleiss < 0 or p.fleiss >= int(g.rules.get("fleiss_for_resource", 3)):
			return "Fleiß von Spieler %d: %d" % [p.index, p.fleiss]
		if bool(p.get("left", false)) and AGame.total(p.stock) != 0:
			return "Ausgestiegener Spieler %d hat noch Waren" % p.index
	# Dörfer: Abstand und Besitzer, Häfen nur an eigenen Küstendörfern.
	for vi in g.village.size():
		var o: int = g.village[vi]
		if o < -1 or o >= n:
			return "Dorf %d mit Besitzer %d" % [vi, o]
		if g.harbor[vi] and (o < 0 or not g.board.vertices[vi].coastal):
			return "Hafen an Ecke %d ohne eigenes Küstendorf" % vi
		if o < 0:
			continue
		for nb in g.board.vertices[vi].neighbors:
			if g.village[nb] >= 0:
				return "Dörfer %d und %d stehen nebeneinander" % [vi, nb]
	# Wege hängen am eigenen Netz.
	for ei in g.road.size():
		var p: int = g.road[ei]
		if p < -1 or p >= n:
			return "Weg %d mit Besitzer %d" % [ei, p]
		if p < 0:
			continue
		var linked := false
		for v in [g.board.edges[ei].a, g.board.edges[ei].b]:
			linked = linked or g.village[v] == p
			for e2 in g.board.vertices[v].edges:
				linked = linked or (e2 != ei and g.road[e2] == p)
		if not linked:
			return "Weg %d hängt nicht am Netz von Spieler %d" % [ei, p]
	# Felder und Werkstätten.
	for hi in g.slots.size():
		for s in g.slots[hi].size():
			var b = g.slots[hi][s]
			if b == null:
				continue
			if int(b.owner) < 0 or int(b.owner) >= n or int(b.level) < 1 or int(b.level) > AGame.MAX_LEVEL:
				return "Bau auf Feld %d/%d: Besitzer %d, Stufe %d" % [hi, s, int(b.owner), int(b.level)]
			if b.kind == "prod" and (s != AGame.CENTER_SLOT or g.board.hex_res(hi) < 0):
				return "Zahlenfeld-Bau an falscher Stelle %d/%d" % [hi, s]
			if b.kind == "work" and (hi != g.home_field(int(b.owner)) or s >= AGame.RAW or int(b.ware) != s):
				return "Werkstatt an falscher Stelle %d/%d" % [hi, s]
	for p in n:
		for isl in g.players[p].routes:
			var rt: Dictionary = g.players[p].routes[isl]
			if g.village[int(rt.far_v)] != p or not g.harbor[int(rt.far_v)]:
				return "Seeweg von Spieler %d nach Insel %d ohne Hafendorf" % [p, int(isl)]
	# Sturm, Zug, Bauaktionen.
	if g.storm_hex < 0 or g.storm_hex >= g.board.hexes.size() or not g.board.hexes[g.storm_hex].land:
		return "Sturm nicht auf Land (%d)" % g.storm_hex
	if g.current < 0 or g.current >= n or (g.has_left(g.current) and g.phase != AGame.Phase.GAME_OVER):
		return "Ungültiger Spieler am Zug: %d" % g.current
	if g.phase == AGame.Phase.MAIN and g.builds_left < 0:
		return "Bauaktionen negativ: %d" % g.builds_left
	if g.merchant_left < 0:
		return "Händler-Tausche negativ: %d" % g.merchant_left
	if g.winner >= 0 and g.phase != AGame.Phase.GAME_OVER:
		return "Sieger %d, aber die Partie läuft" % g.winner
	return ""


static func _archipel_save_check(g, cfg: Dictionary, st: Dictionary, follow: bool, seats: Array, seed_value: int) -> void:
	st.saves += 1
	var h := _a_hash(g)
	var d: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	var g2 := AGame.new()
	var err := g2.from_dict(cfg, d)
	if err != "":
		st.errors.append("%s: Laden schlägt fehl: %s" % [st.tag, err])
		return
	if _a_hash(g2) != h:
		st.errors.append("%s, Zug %d: Geladener Stand hat eine andere Prüfsumme" % [st.tag, g.turn])
		return
	if not follow:
		return
	st.follows += 1
	var g1 := AGame.new()
	g1.from_dict(cfg, JSON.parse_string(JSON.stringify(g.to_dict())))
	var b1 := ABot.new(seed_value)
	var b2 := ABot.new(seed_value)
	b1.set_levels_from_seats(seats)
	b2.set_levels_from_seats(seats)
	var log1: Array = []
	var log2: Array = []
	g1.event.connect(func(k, dd): log1.append([k, dd.duplicate(true)]))
	g2.event.connect(func(k, dd): log2.append([k, dd.duplicate(true)]))
	for i in FOLLOW:
		if g1.phase == AGame.Phase.GAME_OVER:
			break
		var w1 := b1.step(g1)
		var w2 := b2.step(g2)
		if w1 != w2 or _a_hash(g1) != _a_hash(g2) or var_to_str(log1) != var_to_str(log2):
			st.errors.append("%s, Zug %d: Geladener Stand läuft nach %d Schritten anders weiter (%s/%s)" % [st.tag, g.turn, i + 1, w1, w2])
			return


## Zufallsspieler im Archipel: eine beliebige Aktion mit zufälligen Werten. {ok, what}
static func _archipel_fuzz(g, rg: RandomNumberGenerator) -> Dictionary:
	var p: int = g.current if rg.randf() < 0.85 else rg.randi_range(-1, g.players.size())
	var nv: int = g.village.size()
	var ne: int = g.road.size()
	var nh: int = g.slots.size()
	var ok := false
	var what := ""
	match rg.randi_range(0, 13):
		0:
			what = "Weg"
			ok = g.build_road(p, rg.randi_range(-1, ne))
		1:
			what = "Dorf"
			ok = g.build_village(p, rg.randi_range(-1, nv))
		2:
			what = "Werkstatt"
			ok = g.build_workshop(p, g.home_field(maxi(0, mini(p, g.players.size() - 1))) if rg.randf() < 0.8 else rg.randi_range(0, nh - 1), rg.randi_range(-1, 7))
		3:
			what = "Ausbau"
			var hi := rg.randi_range(0, nh - 1)
			ok = g.upgrade(p, hi, AGame.CENTER_SLOT if rg.randf() < 0.8 else rg.randi_range(-1, 7))
		4:
			what = "Hafen"
			ok = g.build_harbor(p, rg.randi_range(-1, nv))
		5:
			what = "Seeweg"
			var hs: Array = g.harbors_of(p) if p >= 0 and p < g.players.size() else []
			var from_v: int = hs[rg.randi_range(0, hs.size() - 1)] if not hs.is_empty() else rg.randi_range(-1, nv)
			ok = g.build_sealane(p, from_v, rg.randi_range(-1, nv))
		6:
			what = "Handelsposten"
			ok = g.build_post(p, rg.randi_range(-1, g.board.islands.size()))
		7:
			what = "Monument"
			ok = g.build_monument(p)
		8:
			what = "Bankhandel"
			ok = g.bank_trade(p, rg.randi_range(-1, AGame.RAW), rg.randi_range(-1, AGame.RAW), rg.randf() < 0.5)
		9:
			what = "Spielerhandel"
			var give := AGame.empty()
			var get := AGame.empty()
			give[rg.randi_range(0, AGame.GOODS - 1)] = rg.randi_range(0, 2)
			get[rg.randi_range(0, AGame.GOODS - 1)] = rg.randi_range(0, 2)
			ok = g.player_trade(p, give, rg.randi_range(-1, g.players.size()), get)
		10:
			what = "Herstellen"
			var pp := maxi(0, mini(p, g.players.size() - 1))
			var rec: Dictionary = g.craft(p, g.home_field(pp), rg.randi_range(-1, AGame.RAW), rg.randi_range(0, AGame.GOODS - 1))
			ok = bool(rec.get("ok", not rec.is_empty()))
		11:
			what = "Quader"
			ok = g.extra_build(p)
		12:
			what = "Sturm"
			ok = g.move_storm(rg.randi_range(-1, nh))
		13:
			what = "Würfeln/Zugende"
			ok = g.roll() if g.phase == AGame.Phase.ROLL else g.end_turn()
	return {"ok": ok, "what": what}
