extends SceneTree
## Lädt Alt-Dateien (aus tools/altstaende_erzeugen.gd) über den echten Ladeweg des Hauptmenüs und meldet je
## Datei, was nicht stimmt: Ladefehler, verlorene oder veränderte Werte, falsches Brett/Siegziel, nicht zu Ende
## spielbar. Optionsdateien: Lautstärke vorher/nachher in dB.
##   godot --headless --audio-driver Dummy -s res://tools/altstaende_pruefen.gd -- --in=<Ordner mit Unterordnern>

const SaveSlots = preload("res://scripts/core/save_slots.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Settings = preload("res://scripts/core/settings.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")

const RADIUS := {"standard": 2, "gross": 3, "riesig": 4}
var _main: Node


func _init() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var src := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			src = a.trim_prefix("--in=")
	load("res://scripts/core/player_names.gd").path = ""
	var dir := "user://alt_check_%d" % OS.get_process_id()
	for sub in DirAccess.get_directories_at(src):
		var base := src.path_join(sub)
		for f in DirAccess.get_files_at(base):
			var p := base.path_join(f)
			if f.ends_with(".cfg"):
				_settings(sub, f, p)
			elif f == "archipel.json":
				await _archipel(sub, p, dir)
			elif f.ends_with(".json"):
				await _classic(sub, f, p, dir)
	print("ALTCHECK fertig")
	quit(0)


func _out(sub: String, f: String, ok: bool, text: String) -> void:
	print("ALT|%s|%s|%s|%s" % [sub, f.get_basename(), "ok" if ok else "FEHLER", text])


func _settings(sub: String, f: String, p: String) -> void:
	var cf := ConfigFile.new()
	cf.load(p)
	# Die erzeugten Dateien sind frisch geschrieben: Zeitpunkt wie zur Zeit ihres Commits (vor/nach #337).
	var raw := {}
	for key in Settings.DEFAULTS:
		if cf.has_section_key(Settings.SECTION, key):
			raw[key] = cf.get_value(Settings.SECTION, key)
	var t: int = Settings.LINEAR_UNTIL - 60 if sub in ["vor284", "vor307", "vor324", "vor337"] else Settings.LINEAR_UNTIL + 60
	var s: Dictionary = Settings.sanitize(Settings.upgrade(raw, t) if not raw.has("version") else raw)
	var parts: Array = []
	for k in ["music", "sfx", "ambient"]:
		var old := int(cf.get_value(Settings.SECTION, k, -1))
		parts.append("%s %d (%.1f dB) -> %d (%.1f dB)" % [k, old, linear_to_db(old / 10.0) if old > 0 else -80.0,
			int(s[k]), Settings.volume_db(int(s[k]))])
	var same: bool = str(s.board) == str(cf.get_value(Settings.SECTION, "board", "")) \
		and int(s.ui_scale) == int(cf.get_value(Settings.SECTION, "ui_scale", 0))
	_out(sub, f, same, ", ".join(parts) + ("" if same else " · andere Werte verloren"))


func _new_main(dir: String) -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await _frames(3)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.saves_dir = dir
	root.add_child(_main)
	await _frames(3)


func _wait_screen(name: String) -> bool:
	for i in 400:
		if _main.screen() == name:
			return true
		await process_frame
	return false


func _diff(a: Dictionary, b: Dictionary, prefix := "") -> Array:
	var out: Array = []
	for k in a:
		if str(k) == "version":
			continue
		if not b.has(k):
			out.append(prefix + str(k) + " fehlt")
		elif a[k] is Dictionary and b[k] is Dictionary:
			out.append_array(_diff(a[k], b[k], prefix + str(k) + "."))
		elif a[k] is Array and b[k] is Array and a[k].size() == b[k].size() and k == "players":
			for i in a[k].size():
				if a[k][i] is Dictionary and b[k][i] is Dictionary:
					out.append_array(_diff(a[k][i], b[k][i], "%splayers[%d]." % [prefix, i]))
		elif var_to_str(a[k]) != var_to_str(b[k]):
			out.append(prefix + str(k))
	return out


func _classic(sub: String, f: String, p: String, dir: String) -> void:
	var board := f.get_basename().get_slice("_", 0)
	await _new_main(dir)
	SaveSlots.dir = dir
	for s in range(1, SaveSlots.SLOTS + 1):
		SaveSlots.delete(s)
	DirAccess.make_dir_recursive_absolute(dir)
	DirAccess.copy_absolute(p, SaveSlots.path(1))
	var info: Dictionary = SaveSlots.read(1)
	if info.status != "ok":
		_out(sub, f, false, "nicht lesbar: %s %s" % [info.status, info.err])
		return
	var raw_doc = JSON.parse_string(FileAccess.get_file_as_string(p))
	var raw: Dictionary = SaveGame.decode(str(raw_doc.payload)).state
	var before: Dictionary = info.data.state
	var seats: Array = []
	for st in info.data.seats:
		var c: Dictionary = st.duplicate()
		c["device"] = -10 if bool(c.get("bot", false)) else 0
		seats.append(c)
	_main.call("_start_loaded", seats, info.data, 1)
	if not await _wait_screen("game"):
		_out(sub, f, false, "Partie startet nicht")
		return
	await _frames(5)
	var gs = _main.get("_game")
	if gs == null or gs.game == null:
		_out(sub, f, false, "keine Partie")
		return
	var g = gs.game
	var notes: Array = []
	var ok := true
	var after: Dictionary = SaveGame.to_dict(g)
	var d := _diff(before, after)
	if int(before.phase) == Game.Phase.TRADE_PENDING:
		d = d.filter(func(x): return not (x in ["phase", "pending_trade", "return_phase"] or x.begins_with("pending_trade.")))
		if g.phase == Game.Phase.TRADE_PENDING:
			d.append("Angebot noch offen")
	if not d.is_empty():
		ok = false
		notes.append("verändert: " + ", ".join(d.slice(0, 6)))
	if int(raw.get("version", 0)) != SaveGame.VERSION:
		notes.append("v%d->v%d" % [int(raw.get("version", 0)), SaveGame.VERSION])
	if RADIUS.has(board) and g.board.radius != RADIUS[board]:
		ok = false
		notes.append("Brett %d statt %d" % [g.board.radius, RADIUS[board]])
	var wp := int(g.cfg.get("win_points", 0))
	var want_wp := int(raw.get("win_points", 10))
	if wp != want_wp:
		ok = false
		notes.append("Siegziel %d statt %d" % [wp, want_wp])
	if wp > Game.max_win_points(g.cfg):
		ok = false
		notes.append("Siegziel %d nicht erreichbar" % wp)
	var pieces: Dictionary = g.cfg.get("pieces", {})
	var left := [g.players[0].settlements_left, g.players[0].cities_left, g.players[0].roads_left]
	notes.append("Teile Spieler 1 übrig %s, Regel %d/%d/%d" % [str(left), int(pieces.get("settlement", 5)),
		int(pieces.get("city", 4)), int(pieces.get("road", 15))])
	notes.append("Phase %d->%d, Ziel %d" % [int(before.phase), g.phase, wp])
	# Logik zu Ende spielen (ohne Bildschirm).
	if g.is_connected("event", gs._on_event):
		g.event.disconnect(gs._on_event)
	var bot = Bot.new(3)
	for i in 30000:
		if g.phase == Game.Phase.GAME_OVER:
			break
		bot.step(g)
	if g.phase != Game.Phase.GAME_OVER:
		ok = false
		notes.append("nicht zu Ende spielbar (Phase %d)" % g.phase)
	_out(sub, f, ok, "; ".join(notes))


func _archipel(sub: String, p: String, dir: String) -> void:
	await _new_main(dir)
	ASave.dir = dir.path_join("archipel")
	DirAccess.make_dir_recursive_absolute(ASave.dir)
	for s in [".tmp", ".bak", ".broken", ""]:
		if FileAccess.file_exists(ASave.path(false) + s):
			DirAccess.remove_absolute(ASave.path(false) + s)
	DirAccess.copy_absolute(p, ASave.path(false))
	var doc: Dictionary = ASave.read(false)
	if doc.is_empty():
		_out(sub, "archipel", false, "nicht ladbar: %s" % ASave.message(false))
		return
	var saved_state: Dictionary = doc.state.duplicate(true)
	_main.call("_start_archipel_loaded", doc, 0, false, [])
	if not await _wait_screen("game"):
		_out(sub, "archipel", false, "Partie startet nicht")
		return
	await _frames(10)
	var gs = _main.get("_game")
	var AGame = load("res://scripts/archipel/a_game.gd")
	var probe = AGame.new()
	var err: String = probe.from_dict(AGame.load_config(), saved_state.duplicate(true))
	var d := _diff(saved_state, JSON.parse_string(JSON.stringify(probe.to_dict()))).filter(func(x): return x != "map_rev") if err == "" else ["Fehler " + err]
	var ABot = load("res://scripts/archipel/a_bot.gd")
	var bot = ABot.new(3)
	var g = gs.game
	for i in 20000:
		if g.phase == g.Phase.GAME_OVER:
			break
		bot.step(g)
	var notes: Array = ["Runde %d" % int(doc.state.get("round", 0))]
	if not d.is_empty():
		notes.append("verändert: " + ", ".join(d.slice(0, 6)))
	var ended: bool = g.phase == g.Phase.GAME_OVER
	if not ended:
		notes.append("nicht zu Ende spielbar")
	_out(sub, "archipel", d.is_empty() and ended, "; ".join(notes))
