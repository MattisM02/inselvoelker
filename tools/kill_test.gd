extends SceneTree
## Hart-Abbruch-Test fürs Speichern (tools/kill_test.py startet und beendet diesen Prozess per PID).
## Beim Start: alle Dateien im Ordner --dir prüfen und eine Zeile CHECK ausgeben. Danach endlos schreiben
## (Spielstand, Archipel, Optionen, Statistik, Erfolge, Namen) mit steigendem Zähler, bis der Prozess beendet wird.
## Nur die öffentlichen Lade- und Speicherwege, damit derselbe Test auch auf älteren Fassungen läuft.
## Aufruf: Godot --headless --audio-driver Dummy -s res://tools/kill_test.gd -- --dir=user://kill_test

const Game = preload("res://scripts/core/game.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")
const Settings = preload("res://scripts/core/settings.gd")
const PlayerStats = preload("res://scripts/core/player_stats.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const SteamLayer = preload("res://scripts/platform/steam.gd")

const P4: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]


func _initialize() -> void:
	var dir := "user://kill_test"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			dir = a.trim_prefix("--dir=")
	DirAccess.make_dir_recursive_absolute(dir)
	SaveSlots.dir = dir + "/saves"
	ASave.dir = dir + "/saves"
	var settings_path := dir + "/settings.cfg"
	PlayerStats.path = dir + "/statistik.cfg"
	PlayerStats.reset()
	SteamLayer.path = dir + "/achievements.cfg"
	SteamLayer.reset()
	PlayerNames.path = dir + "/spielernamen.json"

	# Prüfen: Zähler je Datei, -1 = kein gültiger Stand (fehlt beim ersten Lauf, sonst ein Fehler).
	var slot := SaveSlots.read(1)
	var c_slot := int(slot.data.get("state", {}).get("turn_number", -1)) if slot.status == "ok" else -1
	var ar := ASave.read()
	var c_arch := int(ar.get("bot_seed", -1)) if not ar.is_empty() else -1
	var s := Settings.load_settings(settings_path)
	var c_set := int(s.window_rect[0]) if s.welcomed and s.window_rect is Array and s.window_rect.size() == 4 else -1
	var c_stats := int(PlayerStats.of("handelsliga").games)
	if c_stats == 0:
		c_stats = -1
	var c_ach := -1
	for id in SteamLayer.unlocked():
		if str(id).begins_with("K"):
			c_ach = maxi(c_ach, int(str(id).trim_prefix("K")))
	var names := PlayerNames.recent()
	var c_names := int(str(names[0]).trim_prefix("N")) if not names.is_empty() else -1
	print("CHECK slot=%d archipel=%d settings=%d stats=%d erfolge=%d namen=%d" % [c_slot, c_arch, c_set, c_stats, c_ach,
		c_names])

	# Schreiben: Zähler weiter ab dem größten gelesenen Stand.
	var n := maxi(1, [c_slot, c_arch, c_set, c_stats, c_ach, c_names].max() + 1)
	var g = Game.new()
	g.setup(Game.load_config(), P4, 7, 0)
	g.setup_step = g.setup_order.size()
	g.phase = Game.Phase.MAIN
	var seats: Array = []
	for i in 4:
		seats.append({"device": i, "people": P4[i], "bot": false})
	var ag := AGame.new()
	ag.setup(AGame.load_config(), P4, 11)
	var astate := ag.to_dict()
	var aseats: Array = []
	for i in 4:
		aseats.append({"people": P4[i], "bot": i > 0})
	print("LOOP")
	while true:
		g.turn_number = n
		SaveSlots.write(1, {"meta": SaveSlots.make_meta(g, seats), "state": SaveGame.to_dict(g), "seats": seats,
			"options": {}})
		ASave.write(astate, aseats, {}, n)
		var st := Settings.defaults()
		st.welcomed = true
		st.window_rect = [n, 40, 1280, 720]
		Settings.save_settings(st, settings_path)
		PlayerStats._data = {"handelsliga": {"games": n, "wins": 0, "fastest": 0}}
		PlayerStats._save()
		SteamLayer._local = {"K%d" % n: n}
		SteamLayer._save()
		PlayerNames.remember("N%d" % n)
		n += 1
