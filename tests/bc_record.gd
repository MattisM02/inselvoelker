extends SceneTree
## Zeichnet Partien des Heuristik-Bots (tests/bot.gd) als Codec-Aktionen auf. Damit wird das Netz in
## tools/ml/pretrain.py vortrainiert (Nachahmung), bevor PPO mit den freigegebenen Belohnungen
## weiterlernt. Jede Entscheidung eines Bots wird als (Beobachtung, Maske, Aktion) aus seiner Sicht
## gespeichert. Züge, die der Codec nicht als eine Aktion abbilden kann (Abwurf mehrerer Karten,
## Angebote über mehr als eine Karte), werden übersprungen und gezählt.
##   godot --headless --path . --script res://tests/bc_record.gd -- --games=500 --seed=1 --out=user://bc

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Recorder = preload("res://tests/bc_recorder.gd")


func _initialize() -> void:
	var games := 500
	var seed0 := 1
	var out := "user://bc"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--games="):
			games = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed0 = int(a.get_slice("=", 1))
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var cfg: Dictionary = Game.load_config("res://data/balance.json", "")
	var weights: Dictionary = Bot.load_weights()
	var r: Dictionary = Recorder.new().record(cfg, weights, games, seed0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var fo := FileAccess.open(out + "/obs.f32", FileAccess.WRITE)
	fo.store_buffer(r.obs.to_byte_array())
	fo.close()
	var fm := FileAccess.open(out + "/mask.u8", FileAccess.WRITE)
	fm.store_buffer(r.mask)
	fm.close()
	var fa := FileAccess.open(out + "/act.i32", FileAccess.WRITE)
	fa.store_buffer(r.act.to_byte_array())
	fa.close()
	var fs := FileAccess.open(out + "/who.i32", FileAccess.WRITE)
	fs.store_buffer(r.who.to_byte_array())
	fs.close()
	var meta := {"obs_size": r.obs_size, "n_actions": r.n_actions, "samples": r.act.size(),
		"skipped": r.skipped, "games": games, "seed": seed0, "results": r.results}
	var fj := FileAccess.open(out + "/meta.json", FileAccess.WRITE)
	fj.store_string(JSON.stringify(meta, "  "))
	fj.close()
	print("Aufgezeichnet: %d Entscheidungen aus %d Partien, übersprungen %s" % [r.act.size(), games, str(r.skipped)])
	quit(0)
