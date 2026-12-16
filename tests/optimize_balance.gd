extends SceneTree
## Stufe 3: Sucht Volkswerte (balance.json → peoples) für ein ausgeglichenes Spiel. Schreibt NIE in
## balance.json, sondern einen Vorschlag nach user://balance_opt/proposal.json (Entscheidung: Mattis).
##   godot --headless --path . --script res://tests/optimize_balance.gd -- [--hours=9] [--games=1000] [--focus=handelsliga] [--rounds=1]
##       [--lambda=6] [--confirm=2000] [--seed=1] [--fresh] [--dir=user://balance_opt] [--plain-bots]
##
## Grenzen (docs/ml_konzept.md): jeder Wert höchstens ±1 vom heutigen Stand; neue kleine Stärken oder
## Schwächen nur über vorhandene Regeln (Abwurfgrenze, Bankkurs); keine Fähigkeit wird abgeschafft.
## Verfahren: (1+λ)-Suche auf ganzen Zahlen (bei so kleinen Spannen passender als CMA-ES). Je Runde
## spielen Eltern und λ Nachbarn (1–2 Werte um ±1 verschoben) dieselben Partien; der beste Nachbar wird nur
## übernommen, wenn er auch auf frischen Partien besser abschneidet. Gespielt wird mit den trainierten
## Bots aus data/bot_weights.json (Stufe 1); --plain-bots nimmt den einfachen Standard-Bot.

const Sim = preload("res://tests/sim.gd")
const Bot = preload("res://tests/bot.gd")
const Game = preload("res://scripts/core/game.gd")

## Einstellbare Werte: Volk, Pfad im Volk, Wert wenn nicht gesetzt (= heutige Regel), absolute Grenzen.
const PARAMS := [
	["handelsliga", "modifiers.bank_rate", 4, 2, 5],
	["handelsliga", "modifiers.discard_more_than", 7, 5, 11],
	["handelsliga", "ability.cooldown", 0, 1, 8],
	["handelsliga", "ability.amount", 1, 1, 3],
	["bergvolk", "modifiers.bank_rate", 4, 2, 6],
	["bergvolk", "modifiers.discard_more_than", 7, 5, 11],
	["bergvolk", "modifiers.costs.city.ore", 3, 1, 6],
	["bergvolk", "modifiers.costs.city.grain", 2, 1, 4],
	["bergvolk", "ability.cooldown", 0, 1, 8],
	["bergvolk", "ability.amount", 1, 1, 3],
	["waldlaeufer", "modifiers.bank_rate", 4, 2, 6],
	["waldlaeufer", "modifiers.discard_more_than", 7, 5, 11],
	["waldlaeufer", "modifiers.storm_yield_per_building", 0, 1, 2],
	["waldlaeufer", "modifiers.costs.city.ore", 3, 1, 6],
	["waldlaeufer", "modifiers.costs.city.grain", 2, 1, 4],
	["waldlaeufer", "ability.cooldown", 0, 1, 8],
	["waldlaeufer", "ability.amount", 1, 1, 3],
	["seefahrerbund", "modifiers.bank_rate", 4, 2, 6],
	["seefahrerbund", "modifiers.discard_more_than", 7, 5, 11],
	["seefahrerbund", "modifiers.inland_settlement_extra.wood", 0, 1, 3],
	["seefahrerbund", "ability.cooldown", 0, 1, 8],
	["seefahrerbund", "ability.amount", 1, 1, 3],
]

# Gewichte der Zielfunktion (kleiner = besser), Begründung in docs/ml_konzept.md.
const W_WIN := 1.0  # je Prozentpunkt mittlere Abweichung der Siegquoten von 25 % (hoch)
const W_SEAT := 0.4  # je Prozentpunkt mittlere Abweichung der Sitzsiege von 25 % (mittel)
const W_LENGTH := 0.4  # je Zug außerhalb von 50–80 Zügen (mittel)
const W_SUSPENSE := 0.05  # je Prozent weniger Führungswechsel als heute (mittel)
const W_CHANGE := 0.3  # je geänderter Einheit (mittel)
const W_ABILITY := 0.2  # je fehlendem Einsatz unter 2 pro Partie und Volk (niedrig)
const LENGTH_MIN := 50.0
const LENGTH_MAX := 80.0
const ABILITY_MIN := 2.0

var hours := 9.0
var games := 1000
var lam := 6
var confirm := 2000
var base_seed := 1
var fresh := false
var plain_bots := false
var focus := ""  # Volk, auf dessen Werte sich die Suche konzentriert
var max_rounds := 0  # 0 = nur Zeitlimit; sonst nach so vielen Runden dieses Aufrufs aufhören
var check_games := 0  # > 0: nur den besten Stand (oder mit --check-base die heutigen Werte) nachmessen
var check_base := false
var dir := "user://balance_opt"

var base_cfg := {}
var base_vec: Array = []
var weights := {}
var state := {}
var _start_ms := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hours="):
			hours = float(a.get_slice("=", 1))
		elif a.begins_with("--games="):
			games = maxi(50, int(a.get_slice("=", 1)))
		elif a.begins_with("--lambda="):
			lam = maxi(1, int(a.get_slice("=", 1)))
		elif a.begins_with("--confirm="):
			confirm = maxi(50, int(a.get_slice("=", 1)))
		elif a.begins_with("--seed="):
			base_seed = int(a.get_slice("=", 1))
		elif a.begins_with("--dir="):
			dir = a.trim_prefix("--dir=")
		elif a == "--fresh":
			fresh = true
		elif a == "--plain-bots":
			plain_bots = true
		elif a.begins_with("--focus="):
			focus = a.trim_prefix("--focus=")
		elif a.begins_with("--rounds="):
			max_rounds = maxi(0, int(a.get_slice("=", 1)))
		elif a.begins_with("--check="):
			check_games = maxi(50, int(a.get_slice("=", 1)))
		elif a == "--check-base":
			check_base = true
		else:
			printerr("Unbekanntes Argument: " + a)
			quit(2)
			return
	_start_ms = Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	base_cfg = Game.load_config("res://data/balance.json", "standard")
	if base_cfg.is_empty():
		quit(2)
		return
	base_vec = read_vector(base_cfg)
	weights = {} if plain_bots else Bot.load_weights()
	_load_state()
	_log("Start: Runde %d, %d Partien je Kandidat, λ=%d, Bestätigung %d, Bots: %s, bis %.1f h" % [
		state.round, games, lam, confirm, "Standard" if plain_bots else "trainiert", hours])
	if check_games > 0:
		_check()
		quit(0)
		return
	var done := 0
	while _elapsed_h() < hours and (max_rounds == 0 or done < max_rounds):
		_round()
		done += 1
	_log("Fertig (%d Runden in diesem Aufruf). Vorschlag in %s/proposal.json" % [done, dir])
	quit(0)


# --- Werte lesen und setzen --------------------------------------------------------

static func _get_path(d: Dictionary, path: String, fallback):
	var cur = d
	for k in path.split("."):
		if not cur is Dictionary or not cur.has(k):
			return fallback
		cur = cur[k]
	return cur


static func _set_path(d: Dictionary, path: String, value) -> void:
	var keys := path.split(".")
	var cur: Dictionary = d
	for i in keys.size() - 1:
		if not cur.has(keys[i]) or not cur[keys[i]] is Dictionary:
			cur[keys[i]] = {}
		cur = cur[keys[i]]
	cur[keys[keys.size() - 1]] = value


static func read_vector(cfg: Dictionary) -> Array:
	var out: Array = []
	for p in PARAMS:
		out.append(int(_get_path(cfg.peoples[p[0]], p[1], p[2])))
	return out


## Konfiguration mit den Werten aus vec (tiefe Kopie, balance.json bleibt unberührt).
static func apply_vector(cfg: Dictionary, vec: Array) -> Dictionary:
	var out: Dictionary = cfg.duplicate(true)
	var base := read_vector(cfg)
	for i in PARAMS.size():
		if vec[i] != base[i]:
			_set_path(out.peoples[PARAMS[i][0]], PARAMS[i][1], vec[i])
	return out


## Erlaubte Spanne je Wert: heutiger Wert ±1, innerhalb der absoluten Grenzen.
static func bounds(base: Array, i: int) -> Array:
	return [maxi(int(PARAMS[i][3]), base[i] - 1), mini(int(PARAMS[i][4]), base[i] + 1)]


static func change_size(base: Array, vec: Array) -> int:
	var n := 0
	for i in vec.size():
		n += absi(vec[i] - base[i])
	return n


## Nachbar: 1 oder 2 Werte um ±1 verschoben (innerhalb der Grenzen).
## Nachbar: ein oder zwei Werte um ±1 verschoben. Mit focus_id (Volks-ID) kommen 70 % der Schritte aus
## den Werten dieses Volks, der Rest aus allen.
static func neighbor(base: Array, vec: Array, rng: RandomNumberGenerator, focus_id := "") -> Array:
	var out: Array = vec.duplicate()
	var k := 1 if rng.randf() < 0.6 else 2
	var tries := 0
	var own: Array = []
	for j in PARAMS.size():
		if PARAMS[j][0] == focus_id:
			own.append(j)
	while k > 0 and tries < 100:
		tries += 1
		var i := rng.randi_range(0, PARAMS.size() - 1)
		if not own.is_empty() and rng.randf() < 0.7:
			i = own[rng.randi_range(0, own.size() - 1)]
		var b := bounds(base, i)
		var v: int = out[i] + (1 if rng.randf() < 0.5 else -1)
		if v < b[0] or v > b[1]:
			continue
		out[i] = v
		k -= 1
	return out


# --- Zielfunktion ------------------------------------------------------------------

## Kennzahlen und Zielwert (kleiner = besser) einer Messung.
static func score(r: Dictionary, vec: Array, base: Array, base_lead: float) -> Dictionary:
	if not r.errors.is_empty() or r.finished <= 0:
		return {"total": INF, "error": str(r.errors[0]) if not r.errors.is_empty() else "keine Partie beendet"}
	var fin := float(r.finished)
	var win_pp := 0.0
	for id in Sim.PEOPLES:
		win_pp += absf(float(r.wins[id]) / fin - 0.25) * 100.0
	win_pp /= Sim.PEOPLES.size()
	var seat_pp := 0.0
	for k in r.seat_wins.size():
		seat_pp += absf(float(r.seat_wins[k]) / fin - 0.25) * 100.0
	seat_pp /= r.seat_wins.size()
	var t: float = r.avg_turns
	var length := maxf(0.0, LENGTH_MIN - t) + maxf(0.0, t - LENGTH_MAX)
	var suspense := 0.0
	if base_lead > 0.0:
		suspense = maxf(0.0, (base_lead - float(r.lead_changes)) / base_lead * 100.0)
	var ability := 0.0
	for id in Sim.PEOPLES:
		ability += maxf(0.0, ABILITY_MIN - float(r.ability_uses.get(id, 0.0)))
	var change := change_size(base, vec)
	var total := W_WIN * win_pp + W_SEAT * seat_pp + W_LENGTH * length + W_SUSPENSE * suspense \
		+ W_CHANGE * change + W_ABILITY * ability
	return {"total": total, "win_pp": win_pp, "seat_pp": seat_pp, "turns": t, "lead_changes": r.lead_changes,
		"ability": r.ability_uses, "change": change,
		"rates": Sim.PEOPLES.map(func(id): return float(r.wins[id]) / fin)}


func evaluate(vec: Array, seed_value: int, n: int) -> Dictionary:
	var r := Sim.run_games(n, seed_value, false, "", weights, apply_vector(base_cfg, vec))
	return score(r, vec, base_vec, float(state.base_lead))


## Nachmessung auf frischen Seeds, die die Suche nie benutzt: Siegquoten mit 95-%-Intervall.
func _check() -> void:
	var vec: Array = base_vec if check_base else state.best
	var r := Sim.run_games(check_games, 77_000_000 + base_seed, false, "", weights, apply_vector(base_cfg, vec))
	var s := score(r, vec, base_vec, float(state.base_lead))
	var fin := maxf(1.0, float(r.finished))
	var parts: Array = []
	for i in Sim.PEOPLES.size():
		var k := float(r.wins[Sim.PEOPLES[i]])
		var ci := _wilson(k, fin)
		parts.append("%s %.1f %% (%.1f–%.1f)" % [Sim.PEOPLES[i], 100.0 * k / fin, 100.0 * ci[0], 100.0 * ci[1]])
	_log("Nachmessung %s, %d Partien (beendet %d): %s; Sitz-Abw. %.1f pp, Ø %.1f Züge, Ziel %.2f  [%s]" % [
		"heutige Werte" if check_base else "Vorschlag", check_games, r.finished, ", ".join(parts),
		s.get("seat_pp", 0.0), s.get("turns", 0.0), s.total, _describe(vec)])


static func _wilson(k: float, n: float) -> Array:
	var z := 1.96
	var p := k / n
	var d := 1.0 + z * z / n
	var c := (p + z * z / (2.0 * n)) / d
	var h := z * sqrt(p * (1.0 - p) / n + z * z / (4.0 * n * n)) / d
	return [c - h, c + h]


# --- Suche -------------------------------------------------------------------------

func _round() -> void:
	var r := int(state.round)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([base_seed, r, "balance"])
	var set_seed := 50_000_000 + base_seed * 1_000_000 + r * 1000
	var parent: Array = state.best
	var fp := evaluate(parent, set_seed, games)
	var best_c: Array = []
	var best_s := {"total": INF}
	var seen := {str(parent): true}
	for k in lam:
		var c := neighbor(base_vec, parent, rng, focus)
		if seen.has(str(c)):
			c = neighbor(base_vec, parent, rng, focus)
		seen[str(c)] = true
		var s := evaluate(c, set_seed, games)
		if s.total < best_s.total:
			best_s = s
			best_c = c
	var accepted := false
	var conf := ""
	if not best_c.is_empty() and best_s.total < fp.total:
		var cp := evaluate(parent, set_seed + 500, confirm)
		var cc := evaluate(best_c, set_seed + 500, confirm)
		conf = "  Bestätigung %.2f vs %.2f" % [cc.total, cp.total]
		if cc.total < cp.total:
			accepted = true
			state.best = best_c
			state.best_score = cc
	_log("Runde %d  Eltern %.2f  bester Nachbar %.2f%s  -> %s  %s" % [
		r, fp.total, best_s.total, conf, "übernommen" if accepted else "verworfen", _describe(state.best)])
	state.history.append({"round": r, "parent": fp.total, "best": best_s.total, "accepted": accepted})
	state.round = r + 1
	_save_state()
	_write_proposal()


## Änderungen gegenüber heute als Text.
func _describe(vec: Array) -> String:
	var parts: Array = []
	for i in PARAMS.size():
		if vec[i] != base_vec[i]:
			parts.append("%s.%s %d→%d" % [PARAMS[i][0], PARAMS[i][1], base_vec[i], vec[i]])
	return "keine Änderung" if parts.is_empty() else ", ".join(parts)


func _write_proposal() -> void:
	var changes: Array = []
	for i in PARAMS.size():
		if state.best[i] != base_vec[i]:
			changes.append({"people": PARAMS[i][0], "path": PARAMS[i][1], "from": base_vec[i], "to": state.best[i]})
	var out := {"changes": changes, "score": state.get("best_score", {}), "baseline": state.baseline,
		"rounds": state.round, "bots": "Standard" if plain_bots else "trainiert"}
	var f := FileAccess.open(dir + "/proposal.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(out, "  ", false) + "\n")


func _load_state() -> void:
	var path := dir + "/state.json"
	if not fresh and FileAccess.file_exists(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary and data.has("best") and data.best.size() == PARAMS.size():
			state = data
			state.best = state.best.map(func(x): return int(x))
			_log("Zustand geladen aus %s" % path)
			return
	state = {"round": 0, "best": base_vec.duplicate(), "history": [], "base_lead": 0.0}
	# Ausgangslage messen (Führungswechsel heute = Maßstab für Spannung).
	var r := Sim.run_games(confirm, 40_000_000 + base_seed, false, "", weights, base_cfg)
	state.base_lead = float(r.lead_changes)
	state.baseline = score(r, base_vec, base_vec, state.base_lead)
	state.best_score = state.baseline
	_log("Ausgangslage: Ziel %.2f, Siegquoten %s, Sitz-Abw. %.1f pp, Ø %.1f Züge, Führungswechsel %.2f, Fähigkeit %s" % [
		state.baseline.total, str(state.baseline.rates.map(func(x): return snappedf(x * 100.0, 0.1))),
		state.baseline.seat_pp, state.baseline.turns, state.base_lead, str(state.baseline.ability)])
	_save_state()


func _save_state() -> void:
	var f := FileAccess.open(dir + "/state.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(state))


func _log(line: String) -> void:
	var text := "%s  %s" % [Time.get_datetime_string_from_system(false, true), line]
	print(text)
	var path := dir + "/optimize.log"
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(text)


func _elapsed_h() -> float:
	return (Time.get_ticks_msec() - _start_ms) / 3_600_000.0
