extends SceneTree
## Umgebung für das Reinforcement Learning (tools/ml): Godot führt die Partie mit den echten Regeln,
## Python wählt die Aktionen der Netz-Sitze. Verbindung über TCP auf 127.0.0.1, eine JSON-Zeile je
## Nachricht. Sitze mit Heuristik-Bot (tests/bot.gd, Gewichte aus data/bot_weights.json) spielt der
## Server selbst weiter, bis ein Netz-Sitz entscheiden muss oder die Partie endet.
##   godot --headless --path . --script res://tests/rl_env_server.gd -- --port=5555 [--board=standard]
##
## Befehle:
##   {"cmd": "spec"}  -> Größen von Beobachtung und Aktionsraum
##   {"cmd": "reset", "seed": s, "peoples": [..4 ids..] | null, "bots": [bool ×4]}  -> Zustand
##   {"cmd": "step", "action": a}  -> Zustand (Aktion für den Sitz, der gerade entscheidet)
##   {"cmd": "quit"}
## Zustand: {actor, obs (Base64, float32), mask (Base64, uint8), done, winner, vp, discarded, invalid,
##           turn, peoples}

const Game = preload("res://scripts/core/game.gd")
const Codec = preload("res://scripts/ai/rl_codec.gd")
const Bot = preload("res://scripts/ai/bot.gd")

const TURN_CAP := 300
const STEP_CAP := 40000

var port := 5555
var board := ""
var cfg := {}
var bot_weights := {}
var game
var codec
var bot
var bots: Array = []
var discarded: Array = [0, 0, 0, 0]
var steps := 0
var truncated := false
var _hand_before: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.trim_prefix("--port="))
		elif a.begins_with("--board="):
			board = a.trim_prefix("--board=")
	cfg = Game.load_config("res://data/balance.json", board)
	if cfg.is_empty():
		quit(2)
		return
	bot_weights = Bot.load_weights()
	var server := TCPServer.new()
	if server.listen(port, "127.0.0.1") != OK:
		printerr("Port %d nicht frei" % port)
		quit(2)
		return
	print("rl_env_server bereit auf Port %d" % port)
	var peer: StreamPeerTCP = null
	var waited := 0
	while peer == null:
		if server.is_connection_available():
			peer = server.take_connection()
		else:
			OS.delay_msec(10)
			waited += 10
			if waited > 120_000:
				printerr("Kein Client nach 120 s")
				quit(2)
				return
	peer.set_no_delay(true)
	_serve(peer)
	server.stop()
	quit(0)


func _serve(peer: StreamPeerTCP) -> void:
	var buf := PackedByteArray()
	while true:
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return
		var avail := peer.get_available_bytes()
		if avail <= 0:
			OS.delay_usec(200)
			continue
		var chunk: Array = peer.get_partial_data(avail)
		if chunk[0] != OK:
			return
		buf.append_array(chunk[1])
		while true:
			var nl := buf.find(10)
			if nl < 0:
				break
			var line := buf.slice(0, nl).get_string_from_utf8()
			buf = buf.slice(nl + 1)
			var msg = JSON.parse_string(line)
			if not msg is Dictionary:
				_send(peer, {"error": "unlesbare Nachricht"})
				continue
			if msg.get("cmd", "") == "quit":
				return
			_send(peer, handle(msg))


func _send(peer: StreamPeerTCP, data: Dictionary) -> void:
	peer.put_data((JSON.stringify(data) + "\n").to_utf8_buffer())


func handle(msg: Dictionary) -> Dictionary:
	match msg.get("cmd", ""):
		"spec":
			var g = Game.new()
			g.setup(cfg, cfg.peoples.keys(), 1)
			var c = Codec.new(g)
			return {"obs_size": c.obs_size, "n_actions": c.n_actions, "peoples": c.peoples, "seats": g.players.size()}
		"reset":
			return reset(int(msg.get("seed", 0)), msg.get("peoples"), msg.get("bots", [false, false, false, false]))
		"step":
			return step(int(msg.get("action", -1)))
	return {"error": "unbekannter Befehl"}


func reset(seed_value: int, people_ids, bot_seats: Array) -> Dictionary:
	var ids: Array = people_ids if people_ids is Array else cfg.peoples.keys()
	if not people_ids is Array:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value * 7919 + 13
		for i in range(ids.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = ids[i]
			ids[i] = ids[j]
			ids[j] = t
	game = Game.new()
	game.setup(cfg, ids, seed_value)
	codec = Codec.new(game)
	bot = Bot.new(seed_value * 31 + 7, bot_weights)
	bots = bot_seats.duplicate()
	discarded = [0, 0, 0, 0]
	steps = 0
	truncated = false
	_advance()
	return state(false)


func step(a: int) -> Dictionary:
	if game == null or game.phase == Game.Phase.GAME_OVER or truncated:
		return {"error": "keine laufende Partie"}
	var p: int = codec.actor()
	_track_discard_begin()
	var r: Dictionary = codec.apply(p, a)
	_track_discard_end()
	steps += 1
	if r.ok:
		_advance()
	return state(not r.ok)


## Heuristik-Sitze spielen lassen, bis ein Netz-Sitz entscheiden muss oder die Partie endet.
func _advance() -> void:
	while game.phase != Game.Phase.GAME_OVER:
		if game.turn_number > TURN_CAP or steps > STEP_CAP:
			truncated = true
			return
		var p: int = codec.actor()
		if not bots[p]:
			return
		_track_discard_begin()
		bot.step(game)
		_track_discard_end()
		steps += 1


func _track_discard_begin() -> void:
	_hand_before = []
	if game.phase == Game.Phase.DISCARD:
		for pl in game.players:
			_hand_before.append(pl.card_count())


func _track_discard_end() -> void:
	if _hand_before.is_empty():
		return
	for i in game.players.size():
		var lost: int = _hand_before[i] - game.players[i].card_count()
		if lost > 0:
			discarded[i] += lost


func state(invalid: bool) -> Dictionary:
	var done: bool = game.phase == Game.Phase.GAME_OVER or truncated
	var p: int = codec.actor() if not done else -1
	var vp: Array = []
	for i in game.players.size():
		vp.append(game.total_vp(i))
	var out := {
		"actor": p, "done": done, "truncated": truncated, "winner": game.winner, "vp": vp,
		"discarded": discarded.duplicate(), "invalid": invalid, "turn": game.turn_number,
		"peoples": game.players.map(func(pl): return pl.people_id),
	}
	if not done:
		out.obs = Marshalls.raw_to_base64(codec.observe(p).to_byte_array())
		out.mask = Marshalls.raw_to_base64(codec.mask(p))
	else:
		# Letzter Zustand aus Sicht jedes Sitzes: Bei einem Abbruch (truncated) schätzt PPO den Wert
		# daraus, statt aus einem künstlichen Nullzustand.
		var finals: Array = []
		for i in game.players.size():
			finals.append(Marshalls.raw_to_base64(codec.observe(i).to_byte_array()))
		out.final_obs = finals
	return out
