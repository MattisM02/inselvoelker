extends SceneTree
## Trainiert die Bot-Gewichte je Volk per Evolutionsstrategie (Co-Evolution). Ändert KEINE Spielwerte.
## Aufruf (ein einziger Godot-Prozess, läuft lange):
##   godot --headless --path . --script res://tests/evolve.gd -- [--hours=10] [--rounds=0] [--games=300]
##       [--lambda=8] [--confirm=600] [--seed=1] [--fresh] [--dir=user://evolve] [--out=res://data/bot_weights.json]
##
## Ablauf je Runde und Volk X:
##   1. Eltern-Gewichte von X und λ Mutationen (Gauß, Schrittweite relativ zur Spanne je Gewicht).
##   2. Fitness = Siegquote von X auf denselben --games Partien (feste Seeds je Runde und Volk, Sitzplätze
##      zufällig); die anderen Völker spielen mit ihren aktuell besten Gewichten.
##   3. Ist der beste Kandidat besser als die Eltern, spielen beide noch --confirm frische Partien.
##      Nur wenn er auch dort gewinnt, wird er übernommen (gegen Zufallstreffer).
##   4. Schrittweite: bei Erfolg größer, sonst kleiner (je Volk).
## Nach jedem Schritt: Zustand in user://evolve/state.json (Fortsetzen ist Standard, --fresh beginnt neu),
## Fortschritt in user://evolve/evolve.log, beste Gewichte in data/bot_weights.json.

const Sim = preload("res://tests/sim.gd")
const Bot = preload("res://tests/bot.gd")

const DEFAULT_DIR := "user://evolve"
const DEFAULT_OUT := "res://data/bot_weights.json"
const SIGMA_START := 0.15
const SIGMA_MIN := 0.02
const SIGMA_MAX := 0.5
const SIGMA_UP := 1.25
const SIGMA_DOWN := 0.85

var hours := 10.0
var max_rounds := 0
var games := 300
var lam := 8
var confirm := 600
var base_seed := 1
var fresh := false
var state_path := DEFAULT_DIR + "/state.json"
var log_path := DEFAULT_DIR + "/evolve.log"
var out_path := DEFAULT_OUT

var state := {}
var _start_ms := 0
## Übernommene Gewichte, die noch nicht ausgegeben sind (Ausgabe erst nach gespeichertem Zwischenstand).
var _export_pending := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hours="):
			hours = float(a.get_slice("=", 1))
		elif a.begins_with("--rounds="):
			max_rounds = int(a.get_slice("=", 1))
		elif a.begins_with("--games="):
			games = maxi(10, int(a.get_slice("=", 1)))
		elif a.begins_with("--lambda="):
			lam = maxi(1, int(a.get_slice("=", 1)))
		elif a.begins_with("--confirm="):
			confirm = maxi(10, int(a.get_slice("=", 1)))
		elif a.begins_with("--seed="):
			base_seed = int(a.get_slice("=", 1))
		elif a == "--fresh":
			fresh = true
		elif a.begins_with("--dir="):
			var d := a.trim_prefix("--dir=")
			state_path = d + "/state.json"
			log_path = d + "/evolve.log"
		elif a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
		else:
			printerr("Unbekanntes Argument: " + a)
			quit(2)
			return
	_start_ms = Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(state_path.get_base_dir()))
	_load_state()
	_log("Start: Runde %d, Volk %d, %d Partien je Kandidat, λ=%d, Bestätigung %d, bis %.1f h" % [
		state.round, state.people_idx, games, lam, confirm, hours])
	while true:
		if max_rounds > 0 and int(state.round) >= max_rounds:
			_log("Fertig: %d Runden erreicht." % max_rounds)
			break
		if _elapsed_h() >= hours:
			_log("Fertig: Zeitlimit %.1f h erreicht." % hours)
			break
		_step()
	_log("Beste Gewichte in %s" % out_path)
	quit(0)


## Ein Schritt: ein Volk in der aktuellen Runde verbessern, danach Zustand speichern.
func _step() -> void:
	var r := int(state.round)
	var idx := int(state.people_idx)
	var id: String = Sim.PEOPLES[idx]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([base_seed, r, idx, "mut"])
	var parent: Dictionary = state.best[id]
	var sigma := float(state.sigma[id])
	var set_seed := 1_000_000 + base_seed * 100_000 + r * 100 + idx * 10
	var f_parent := fitness(id, parent, set_seed, games)
	var best_c: Dictionary = {}
	var best_f := -1.0
	for k in lam:
		var cand := mutate(parent, sigma, rng)
		var f := fitness(id, cand, set_seed, games)
		if f > best_f:
			best_f = f
			best_c = cand
	var accepted := false
	var conf_txt := ""
	# -1 = Messung mit Fehler (z. B. Zuggrenze): dann wird nichts übernommen.
	if f_parent >= 0.0 and best_f > f_parent:
		var cp := fitness(id, parent, set_seed + 5, confirm)
		var cc := fitness(id, best_c, set_seed + 5, confirm)
		conf_txt = "  Bestätigung %.1f %% vs %.1f %%" % [100.0 * cc, 100.0 * cp]
		if cp >= 0.0 and cc >= 0.0 and cc > cp:
			accepted = true
			state.best[id] = best_c
			state.fitness[id] = cc
	sigma = clampf(sigma * (SIGMA_UP if accepted else SIGMA_DOWN), SIGMA_MIN, SIGMA_MAX)
	state.sigma[id] = sigma
	_log("Runde %d %-14s Eltern %.1f %%  bester Kandidat %.1f %%%s  -> %s  σ=%.3f  (%.2f h)" % [
		r, id, 100.0 * f_parent, 100.0 * best_f, conf_txt, "übernommen" if accepted else "verworfen", sigma, _elapsed_h()])
	state.history.append({"round": r, "people": id, "parent": f_parent, "best": best_f, "accepted": accepted})
	idx += 1
	if idx >= Sim.PEOPLES.size():
		idx = 0
		state.round = r + 1
	state.people_idx = idx
	if accepted:
		_export_pending = true
	var saved := _save_state()
	if not saved:
		_log("  Zwischenstand nicht gespeichert, Gewichte werden erst nach dem nächsten Speichern ausgegeben")
	if saved and _export_pending:
		if save_weights(state.best, out_path):
			_export_pending = false
		else:
			_log("  Konnte %s nicht schreiben (nächster Versuch nach dem nächsten Speichern)" % out_path)


## Siegquote von Volk id mit Gewichten w; die anderen Völker spielen mit ihren besten Gewichten.
func fitness(id: String, w: Dictionary, seed_value: int, n: int) -> float:
	var all: Dictionary = state.best.duplicate()
	all[id] = w
	var res := Sim.run_games(n, seed_value, false, "", all)
	if not res.errors.is_empty():
		_log("  Fehler in der Simulation (%s): %s" % [id, str(res.errors[0])])
		return -1.0
	return float(res.wins[id]) / maxf(1.0, float(res.finished))


## Gauß-Mutation je Gewicht, Schrittweite sigma × Spanne des Gewichts, danach in die Grenzen.
static func mutate(w: Dictionary, sigma: float, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	for k in Bot.WEIGHT_SPEC:
		var spec: Array = Bot.WEIGHT_SPEC[k]
		var span := float(spec[2]) - float(spec[1])
		out[k] = float(w.get(k, spec[0])) + rng.randfn(0.0, sigma * span)
	return Bot.clamp_weights(out)


## Schreibt die besten Gewichte als JSON. Rückgabe: true bei Erfolg.
static func save_weights(best: Dictionary, path: String) -> bool:
	var out := {}
	for id in Sim.PEOPLES:
		var w := {}
		for k in Bot.WEIGHT_SPEC:
			w[k] = snappedf(float(best[id][k]), 0.0001)
		out[id] = w
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Kann %s nicht schreiben" % path)
		return false
	var text := JSON.stringify(out, "  ", false) + "\n"
	f.store_string(text)
	f.close()
	# Erst nach close() ist alles geschrieben: Datei zurücklesen und prüfen.
	return FileAccess.get_file_as_string(path) == text


## Liest einen Zustand; null, wenn die Datei fehlt oder unbrauchbar ist.
static func _read_state(path: String):
	if not FileAccess.file_exists(path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary and data.has("best") and data.best is Dictionary:
		return data
	return null


func _load_state() -> void:
	# Reihenfolge: Zustand, sonst die unterbrochene neue Fassung (.tmp), sonst die vorige (.bak).
	for path in ([] if fresh else [state_path, state_path + ".tmp", state_path + ".bak"]):
		var data = _read_state(path)
		if data == null:
			continue
		state = data
		for id in Sim.PEOPLES:
			state.best[id] = Bot.clamp_weights(state.best.get(id, {}))
		_log("Zustand geladen aus %s" % path)
		if path == state_path + ".tmp":
			# Einzige gültige Kopie nicht neu schreiben, sondern an ihren Platz verschieben.
			var target := ProjectSettings.globalize_path(state_path)
			if FileAccess.file_exists(state_path):
				DirAccess.remove_absolute(target)
			DirAccess.rename_absolute(ProjectSettings.globalize_path(path), target)
		elif path != state_path:
			_save_state()  # Wiederhergestellten Stand sofort zum Hauptstand machen.
		# Übernommene Gewichte erneut ausgeben, falls der Lauf vor dem Schreiben endete.
		if state.get("history", []).any(func(h): return h.get("accepted", false)):
			_export_pending = true
			if save_weights(state.best, out_path):
				_export_pending = false
			else:
				_log("  Konnte %s nicht schreiben (nächster Versuch nach dem nächsten Speichern)" % out_path)
		return
	var start := Bot.load_weights(out_path)
	state = {"round": 0, "people_idx": 0, "best": {}, "sigma": {}, "fitness": {}, "history": []}
	for id in Sim.PEOPLES:
		state.best[id] = start.get(id, Bot.default_weights())
		state.sigma[id] = SIGMA_START
		state.fitness[id] = -1.0


## Speichert den Zustand; true, wenn er vollständig an seinem Platz liegt.
func _save_state() -> bool:
	var tmp := state_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Kann Zustand nicht speichern")
		return false
	f.store_string(JSON.stringify(state))
	f.close()
	if _read_state(tmp) == null:
		push_error("Zustand unvollständig geschrieben")
		return false
	# Austausch ohne Lücke: alte Fassung erst zur Sicherung (.bak) umbenennen, dann die neue an ihren
	# Platz. Endet der Prozess dazwischen, findet _load_state() .tmp oder .bak.
	var target := ProjectSettings.globalize_path(state_path)
	var bak := ProjectSettings.globalize_path(state_path + ".bak")
	if _read_state(state_path) != null:  # nur einen gültigen Stand zur Sicherung machen
		if FileAccess.file_exists(state_path + ".bak"):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(target, bak)
	elif FileAccess.file_exists(state_path):
		DirAccess.remove_absolute(target)  # unbrauchbarer Stand, sonst scheitert das Umbenennen
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), target) != OK:
		push_error("Zustand konnte nicht ersetzt werden")
		return false
	return true


func _log(line: String) -> void:
	var stamp := Time.get_datetime_string_from_system(false, true)
	var text := "%s  %s" % [stamp, line]
	print(text)
	var f: FileAccess
	if FileAccess.file_exists(log_path):
		f = FileAccess.open(log_path, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	else:
		f = FileAccess.open(log_path, FileAccess.WRITE)
	if f != null:
		f.store_line(text)


func _elapsed_h() -> float:
	return (Time.get_ticks_msec() - _start_ms) / 3_600_000.0
