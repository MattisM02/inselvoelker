extends RefCounted
## Aufbau online. Der Aufbau läuft in Echtzeit, darum geht nicht der Stand über die Leitung, sondern die Mitschrift
## des Hosts (b_game.gd, journal): jeder ausgeführte Befehl und jeder Zeitschritt, dazu der Zufall, der dabei fiel.
## Der Gast spielt sie auf seinem Abbild nach (b_replica.gd) und hat danach denselben Stand – ohne den Zufall des
## Hosts im Voraus zu kennen. Das kostet fast keine Bandbreite, und die Insulaner laufen beim Gast so weich wie
## am Host. Alle 5 Sekunden geht eine Prüfsumme mit; stimmt sie beim Gast nicht, holt er sich den ganzen Stand neu.
## Der Gast entscheidet nie selbst: Seine Befehle sind Wünsche, der Host prüft sie (Name, Angaben, Regeln) und
## schickt sie mit der Mitschrift an alle zurück.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const BReplica = preload("res://scripts/aufbau/b_replica.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const Tempo = preload("res://scripts/core/tempo.gd")

const BALANCE := "res://data/balance.json"
## So viele Zeitschritte liegen zwischen zwei Prüfsummen.
const CHECK_EVERY := 25
## Wunsch eines Gastes: den ganzen Stand neu schicken (sein Abbild weicht ab).
const RESYNC := "resync"
const ERR_NOT_YOU := "Das ist nicht dein Platz."
const ERR_NO := "Das geht gerade nicht."
const ERR_BAD := "Ungültige Angaben"
const ERR_OVER := "Die Partie ist vorbei."
const JOBS: Array[String] = ["harvest", "idle", "guard"]
const ACTS: Array[String] = ["out", "work", "back", "to_site", "build", "home", "idle", "guard"]
const PHASES: Array[String] = ["setup", "run", "over"]

var game: BGame
## Brettgröße (Preset aus balance.json): Der Gast lädt damit dieselben Werte.
var preset := "standard"
var _seq := 0
var _checked := 0


func _init(g: BGame = null, board_preset := "standard") -> void:
	game = g
	preset = board_preset
	if game != null and game.journal == null:
		game.journal = []


## Die Ereignisse des Regelkerns entstehen beim Gast selbst (er spielt nach): Sie gehen nicht über die Leitung.
func wants_events() -> bool:
	return false


# ---------------------------------------------------------------- Wünsche

func check(_seat: int, a: String, args: Array) -> String:
	if a == RESYNC:
		return "" if args.is_empty() else ERR_BAD
	return "" if game.args_ok(a, args) else ERR_BAD


func may(seat: int, _a: String) -> String:
	if seat < 0 or seat >= game.players.size():
		return ERR_NOT_YOU
	return ""


## Wunsch prüfen und ausführen: {ok, err}. Der Befehl steht danach in der Mitschrift und geht so an alle.
func apply(seat: int, a: String, args: Array) -> Dictionary:
	var no := may(seat, a)
	if no == "":
		no = check(seat, a, args)
	if no != "":
		return {"ok": false, "err": no}
	if a == RESYNC:
		return {"ok": true, "err": "", "resync": true}
	if game.phase == "over":
		return {"ok": false, "err": ERR_OVER}
	var ok := bool(game.command(seat, a, args).ok)
	return {"ok": ok, "err": "" if ok else ERR_NO}


# ---------------------------------------------------------------- Mitschrift

## Was seit dem letzten Mal geschah. Leert die Mitschrift: Der Host verschickt jeden snap, in dem etwas steht
## (change_hash ändert sich), und nimmt für einen Rückkehrer zuerst snap und dann full_for.
func snap() -> Dictionary:
	var ops: Array = game.journal
	game.journal = []
	if not ops.is_empty() and game.tick - _checked >= CHECK_EVERY:
		_checked = game.tick
		ops.append(["h", game.tick, game.checksum()])
	_seq += ops.size()
	return {"ops": ops, "at": _seq, "rate": roundi(Tempo.rate() * 1000.0)}


func change_hash(s: Dictionary) -> int:
	return int(s.at)


func state_for(s: Dictionary, _seat: int, _open: bool) -> Dictionary:
	return {"ops": s.ops, "rate": s.rate}


func event_for(_kind: String, _data: Dictionary, _seat: int, _open: bool) -> Dictionary:
	return {}


## Stand ohne den Zufall (für Gäste und für die Prüfung im Test).
func public_state() -> Dictionary:
	var d := game.snapshot()
	d.erase("rng")
	return d


## Anfangsstand für einen Gast: Brett, Völker, Siegziel und der ganze Stand – nie der Zufall.
func full_for(_seat: int, _open: bool) -> Dictionary:
	return full_of(game, preset)


## Der ganze Stand einer Partie ohne ihren Zufall (auch für den Spielstand auf der Platte, b_save.gd).
static func full_of(g: BGame, board_preset: String) -> Dictionary:
	var people: Array = []
	for pl in g.players:
		people.append(str(pl.people_id))
	var d := g.snapshot()
	d.erase("rng")
	return {"mode": "aufbau", "preset": board_preset, "win": g.win_points(), "people": people,
		"board": SaveGame.board_to_dict(g.board), "state": NetArchipel.pack(d)}


# ---------------------------------------------------------------- Abbild beim Gast

## Abbild der Partie aus dem Anfangsstand des Hosts: [Abbild, ""] oder [null, Fehler].
static func mirror_from(st: Dictionary) -> Array:
	return build_from(st, true)


## Partie aus einem ganzen Stand (full_of), geprüft: replica = Abbild beim Gast, sonst eine eigene Partie (geladener
## Spielstand; ihren Zufall setzt b_save.gd). [Partie, ""] oder [null, Fehler].
static func build_from(st: Dictionary, as_replica: bool) -> Array:
	var bad := "Ungültige Nachricht vom Host."
	var people = st.get("people")
	if not st.get("preset") is String or not people is Array or people.size() < 2 or people.size() > 8 \
			or not st.get("board") is Dictionary or not st.get("state") is Dictionary:
		return [null, bad]
	if not _preset_known(str(st.preset)):
		return [null, bad]
	var cfg: Dictionary = Game.load_config(BALANCE, str(st.preset)).duplicate()
	if cfg.is_empty():
		return [null, "Konfiguration fehlerhaft."]
	var seen := {}
	for id in people:
		if not id is String or not cfg.get("peoples", {}).has(id) or seen.has(id):
			return [null, bad]
		seen[id] = true
	if st.get("win") is int:
		cfg["win_points"] = clampi(st.win, 2, 60)
	var g: BGame = BReplica.new() if as_replica else BGame.new()
	if SaveGame._restore_board(g.board, st.board) != "":
		return [null, bad]
	g.setup_on_board(cfg, BGame.load_aufbau(), people)
	g.replica = as_replica
	var d := NetArchipel.unpack(st.state)
	if not state_ok(g, d):
		return [null, "Ungültiger Spielzustand vom Host."]
	g.restore(d)
	return [g, ""]


## Gibt es diese Brettgröße in data/balance.json? (Ein fremder Name wäre sonst ein Fehler im Protokoll des Spiels.)
static func _preset_known(preset: String) -> bool:
	var f := FileAccess.open(BALANCE, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f != null else null
	return data is Dictionary and data.get("board") is Dictionary and data.board.get("presets") is Dictionary \
		and data.board.presets.has(preset)


static func _int_in(v, lo: int, hi: int) -> bool:
	return v is int and v >= lo and v < hi


static func _num(v) -> bool:
	return v is int or v is float


## Passt der Stand zur Partie g (Brett und Spieler stehen schon)? Erst dann darf restore ihn übernehmen.
static func state_ok(g: BGame, d: Dictionary) -> bool:
	var n := g.players.size()
	var nv := g.board.vertices.size()
	var ne := g.board.edges.size()
	var nh := g.board.hexes.size()
	for k in BGame.STATE_FIELDS:
		if not d.has(k):
			return false
	for k in ["buildings", "roads", "landmarks"]:
		if not d.get(k) is Dictionary:
			return false
	for k in ["islanders", "sites", "px", "players", "setup_order", "storm_plan"]:
		if not d.get(k) is Array:
			return false
	if not PHASES.has(d.phase) or not _int_in(d.tick, 0, 1 << 40) or not _int_in(d.winner, -1, n) or not _int_in(d.storm_hex, -1, nh) \
			or not _int_in(d.next_id, 1, 1 << 30) or not _int_in(d.storm_move_tick, 0, 1 << 40) \
			or not _int_in(d.longest_road_holder, -1, n) or not _int_in(d.guard_holder, -1, n):
		return false
	if d.setup_order.size() > 2 * n or not _int_in(d.setup_step, 0, d.setup_order.size() + 1) or d.storm_plan.size() > 6:
		return false
	if d.phase == "setup" and (d.setup_order.size() != 2 * n or d.setup_step >= 2 * n):
		return false
	for x in d.setup_order:
		if not _int_in(x, 0, n):
			return false
	for x in d.storm_plan:
		if not _int_in(x, 0, nh):
			return false
	if d.players.size() != n or d.px.size() != n or d.islanders.size() > 600 or d.sites.size() > 200:
		return false
	for pd in d.players:
		if not pd is Dictionary or not pd.get("res") is Array or pd.res.size() != Res.COUNT or not pd.get("name") is String \
				or pd.name.length() > 40:
			return false
		for x in pd.res:
			if not _int_in(x, 0, 100000):
				return false
		for k in ["roads_left", "settlements_left", "cities_left"]:
			if not _int_in(pd.get(k), -100, 1000):
				return false
	for e in d.px:
		if not e is Dictionary or not e.get("free_road") is bool:
			return false
		for k in ["charge", "market_until", "market_left", "shaft_until", "harvested", "offer_until"]:
			if not _int_in(e.get(k), 0, 1 << 40):
				return false
		# Angebot an die Mitspieler: beide Rohstoffe oder keiner.
		if not _int_in(e.get("offer_give"), -1, Res.COUNT) or not _int_in(e.get("offer_get"), -1, Res.COUNT) \
				or (e.offer_give < 0) != (e.offer_get < 0) or (e.offer_give >= 0 and e.offer_give == e.offer_get):
			return false
	for v in d.buildings:
		var b = d.buildings[v]
		if not _int_in(v, 0, nv) or not b is Dictionary or not _int_in(b.get("player"), 0, n) or not b.get("city") is bool:
			return false
	for e in d.roads:
		if not _int_in(e, 0, ne) or not _int_in(d.roads[e], 0, n):
			return false
	for p in d.landmarks:
		if not _int_in(p, 0, n) or not _int_in(d.landmarks[p], 0, nv):
			return false
	var site_ids := {}
	for s in d.sites:
		if not s is Dictionary or not BGame.KINDS.has(s.get("kind")) or not _int_in(s.get("id"), 1, 1 << 30) \
				or not _int_in(s.get("at"), 0, ne if s.kind == "road" else nv) or not _int_in(s.get("player"), 0, n) \
				or not _int_in(s.get("worker"), -1, 1 << 30) or not _int_in(s.get("progress"), 0, 1 << 30) or not _int_in(s.get("need"), 1, 1 << 30):
			return false
		if s.kind in ["city", "landmark"] and not d.buildings.has(s.at):
			return false
		site_ids[s.id] = true
	for isl in d.islanders:
		if not isl is Dictionary or not _int_in(isl.get("id"), 1, 1 << 30) or not _int_in(isl.get("player"), 0, n) \
				or not _int_in(isl.get("home"), 0, nv) or not d.buildings.has(isl.home) or not JOBS.has(isl.get("job")) \
				or not _int_in(isl.get("hex"), -1, nh) or not isl.get("manual") is bool or not ACTS.has(isl.get("act")) \
				or not _int_in(isl.get("t"), 0, 1 << 30) or not _int_in(isl.get("dur"), 1, 1 << 30) \
				or not _int_in(isl.get("carry"), -1, Res.COUNT) or not _int_in(isl.get("site"), -1, 1 << 30):
			return false
		for k in ["x0", "y0", "x1", "y1"]:
			if not _num(isl.get(k)) or absf(float(isl[k])) > 1000.0:
				return false
		# Wer erntet oder arbeitet, braucht ein Feld; wer baut, eine Baustelle, die es gibt.
		if (isl.job == "harvest" or isl.act in ["out", "work"]) and isl.hex < 0:
			return false
		if isl.act in ["to_site", "build"] and not site_ids.has(isl.site):
			return false
	return true
