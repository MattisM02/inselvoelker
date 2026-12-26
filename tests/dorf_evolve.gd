extends SceneTree
## Aufbau NEU („Dorf“): trainiert die Gewichte der Stufe Brutal (scripts/dorf/d_bot.gd WEIGHT_SPEC) per
## Evolutionsstrategie. Ändert KEINE Spielwerte, nur data/dorf_bot_weights.json.
##   godot --headless --audio-driver Dummy --path . --script res://tests/aufbau_evolve.gd -- [--hours=8] [--rounds=0]
##       [--games=24] [--lambda=6] [--confirm=40] [--seed=1] [--fresh] [--dir=user://aufbau_evolve]
##       [--out=res://data/dorf_bot_weights.json]
## Je Runde: λ Mutationen der besten Gewichte (Gauß, Schrittweite relativ zur Spanne). Fitness eines Kandidaten = sein
## Anteil an den Siegen gegen die besten Gewichte, Brutal gegen Brutal, --games Partien mit getauschten Plätzen (feste
## Welten je Runde, tests/aufbau_sim.gd). Der beste Kandidat muss über 50 % liegen und das in --confirm frischen
## Partien bestätigen, dann wird er übernommen. Schrittweite bei Erfolg größer, sonst kleiner.
## Zustand in <dir>/state.json (Fortsetzen ist Standard, --fresh beginnt neu), Fortschritt in <dir>/evolve.log.

const DBot = preload("res://scripts/dorf/d_bot.gd")
const DGame = preload("res://scripts/dorf/d_game.gd")
const Sim = preload("res://tests/aufbau_sim.gd")

const SIGMA_START := 0.12
const SIGMA_MIN := 0.02
const SIGMA_MAX := 0.4
const SIGMA_UP := 1.25
const SIGMA_DOWN := 0.85

var hours := 8.0
var max_rounds := 0
var games := 24
var lam := 6
var confirm := 40
var base_seed := 1
var fresh := false
var dir := "user://aufbau_evolve"
var out_path := DBot.WEIGHTS_PATH
var state := {}
var _cfg := {}
var _start_ms := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hours="):
			hours = float(a.get_slice("=", 1))
		elif a.begins_with("--rounds="):
			max_rounds = int(a.get_slice("=", 1))
		elif a.begins_with("--games="):
			games = maxi(2, int(a.get_slice("=", 1)))
		elif a.begins_with("--lambda="):
			lam = maxi(1, int(a.get_slice("=", 1)))
		elif a.begins_with("--confirm="):
			confirm = maxi(2, int(a.get_slice("=", 1)))
		elif a.begins_with("--seed="):
			base_seed = int(a.get_slice("=", 1))
		elif a == "--fresh":
			fresh = true
		elif a.begins_with("--dir="):
			dir = a.trim_prefix("--dir=")
		elif a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
		else:
			printerr("Unbekanntes Argument: " + a)
			quit(2)
			return
	_start_ms = Time.get_ticks_msec()
	_cfg = DGame.load_config()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_load_state()
	_log("Start: Runde %d, %d Partien je Kandidat, λ=%d, Bestätigung %d, bis %.1f h" % [int(state.round), games, lam, confirm, hours])
	while true:
		if max_rounds > 0 and int(state.round) >= max_rounds:
			_log("Fertig: %d Runden." % max_rounds)
			break
		if (Time.get_ticks_msec() - _start_ms) / 3_600_000.0 >= hours:
			_log("Fertig: Zeitgrenze.")
			break
		_step()
	quit(0)


func _load_state() -> void:
	var path := dir + "/state.json"
	if not fresh and FileAccess.file_exists(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary and d.get("best") is Dictionary:
			state = {"round": int(d.get("round", 0)), "sigma": float(d.get("sigma", SIGMA_START)), "best": DBot.clamp_weights(d.best)}
			return
	var start := DBot.load_weights(out_path)
	state = {"round": 0, "sigma": SIGMA_START, "best": DBot.clamp_weights(start)}


## Anteil der Siege von Gewichten w gegen die besten (Brutal gegen Brutal, getauschte Plätze).
func fitness(w: Dictionary, seed_value: int, n: int) -> float:
	var res := Sim.run_games(_cfg, n, seed_value, ["brutal", "brutal"], [w, state.best])
	if not res.errors.is_empty():
		_log("  Fehler: %s" % str(res.errors[0]))
		return -1.0
	var both := int(res.wins[0]) + int(res.wins[1])
	return float(res.wins[0]) / maxf(1.0, float(both)) if both > 0 else 0.5


static func mutate(w: Dictionary, sigma: float, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	for k in DBot.WEIGHT_SPEC:
		var spec: Array = DBot.WEIGHT_SPEC[k]
		out[k] = float(w.get(k, spec[0])) + rng.randfn(0.0, sigma * (float(spec[2]) - float(spec[1])))
	return DBot.clamp_weights(out)


func _step() -> void:
	var r := int(state.round)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([base_seed, r, "aufbau"])
	var set_seed := 5_000_000 + base_seed * 10_000 + r * 50
	var best_c := {}
	var best_f := -1.0
	for k in lam:
		var cand := mutate(state.best, float(state.sigma), rng)
		var f := fitness(cand, set_seed, games)
		if f > best_f:
			best_f = f
			best_c = cand
	var accepted := false
	var conf := -1.0
	if best_f > 0.5:
		conf = fitness(best_c, set_seed + 25, confirm)
		if conf > 0.5:
			accepted = true
			state.best = best_c
			_save_weights(best_c)
	state.sigma = clampf(float(state.sigma) * (SIGMA_UP if accepted else SIGMA_DOWN), SIGMA_MIN, SIGMA_MAX)
	state.round = r + 1
	_log("Runde %d: bester Kandidat %.0f %%%s, %s, Schrittweite %.3f" % [r + 1, 100.0 * best_f,
		("  Bestätigung %.0f %%" % (100.0 * conf)) if conf >= 0.0 else "", "übernommen" if accepted else "verworfen", float(state.sigma)])
	_write(dir + "/state.json", JSON.stringify(state, "  ", false) + "\n")


func _save_weights(w: Dictionary) -> void:
	var out := {}
	for k in DBot.WEIGHT_SPEC:
		out[k] = snappedf(float(w[k]), 0.0001)
	if not _write(out_path, JSON.stringify({"weights": out}, "  ", false) + "\n"):
		_log("  Kann %s nicht schreiben" % out_path)


static func _write(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) == OK


func _log(line: String) -> void:
	print(line)
	var path := dir + "/evolve.log"
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line("%s  %s" % [Time.get_datetime_string_from_system(), line])
		f.close()
