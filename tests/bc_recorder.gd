extends RefCounted
## Zeichnet Entscheidungen des Heuristik-Bots als Codec-Aktionen auf (für tests/bc_record.gd und
## tools/ml/pretrain.py). Getrennt vom Kommandozeilen-Skript, damit run_tests.gd es prüfen kann.

const Game = preload("res://scripts/core/game.gd")
const Codec = preload("res://scripts/ai/rl_codec.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Res = preload("res://scripts/core/res.gd")

const TURN_CAP := 300

var _events: Array = []


## Spielt games Partien mit vier Bots und liefert die Entscheidungen als flache Arrays.
func record(cfg: Dictionary, weights: Dictionary, games: int, seed0: int) -> Dictionary:
	var obs := PackedFloat32Array()
	var masks := PackedByteArray()
	var acts := PackedInt32Array()
	var who := PackedInt32Array()  # Partie × 4 + Sitz, für die Wert-Ziele in pretrain.py
	var results: Array = []  # je Partie: [Sieger, Siegpunkte je Sitz]
	var skipped := {}
	var obs_size := 0
	var n_actions := 0
	for gi in games:
		var s := seed0 * 1_000_000 + gi
		var ids: Array = cfg.peoples.keys()
		var rng := RandomNumberGenerator.new()
		rng.seed = s * 7919 + 13
		for i in range(ids.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = ids[i]
			ids[i] = ids[j]
			ids[j] = t
		var g = Game.new()
		g.setup(cfg, ids, s)
		var codec = Codec.new(g)
		obs_size = codec.obs_size
		n_actions = codec.n_actions
		var bot = Bot.new(s * 31 + 7, weights)
		g.event.connect(func(kind, data): _events.append([kind, data]))
		var guard := 0
		while g.phase != Game.Phase.GAME_OVER and g.turn_number <= TURN_CAP and guard < 40000:
			guard += 1
			var p: int = codec.actor()
			var phase: int = g.phase
			var o: PackedFloat32Array = codec.observe(p)
			var m: PackedByteArray = codec.mask(p)
			var hands := []
			for pl in g.players:
				hands.append(pl.res.duplicate())
			_events.clear()
			var res: Dictionary = bot.step(g)
			if not res.get("ok", false):
				continue
			var a := infer(codec, g, p, phase, hands)
			if a < 0:
				skipped[str(phase)] = int(skipped.get(str(phase), 0)) + 1
				continue
			if a >= m.size() or m[a] == 0:
				skipped["maske"] = int(skipped.get("maske", 0)) + 1
				continue
			if phase == Game.Phase.MAIN and a != Codec.A_END:
				codec._main_actions += 1
			obs.append_array(o)
			masks.append_array(m)
			acts.append(a)
			who.append(gi * 4 + p)
		var vp: Array = []
		for i in g.players.size():
			vp.append(g.total_vp(i))
		results.append([g.winner, vp])
	return {"obs": obs, "mask": masks, "act": acts, "who": who, "results": results, "skipped": skipped,
		"obs_size": obs_size, "n_actions": n_actions}


func _event(kind: String) -> Variant:
	for e in _events:
		if e[0] == kind:
			return e[1]
	return null


## Welche Codec-Aktion entspricht dem, was der Bot eben getan hat? -1, wenn keine passt.
func infer(c, g, p: int, phase: int, hands: Array) -> int:
	var built = _event("built")
	match phase:
		Game.Phase.SETUP_SETTLEMENT:
			if built != null and built.kind == "settlement":
				return c.off_settle + int(built.vertex)
		Game.Phase.SETUP_ROAD:
			if built != null and built.kind == "road":
				return c.off_road + int(built.edge)
		Game.Phase.ROLL:
			if _event("rolled") != null:
				return Codec.A_ROLL
		Game.Phase.MOVE_STORM:
			var st = _event("storm")
			if st != null:
				return c.off_storm + int(st.hex)
		Game.Phase.STEAL:
			var v := _victim(g, p, hands)
			if v >= 0:
				return c.off_target + c._rel(p, v) - 1
		Game.Phase.ROAD_BUILDING:
			if built != null and built.kind == "road":
				return c.off_road + int(built.edge)
			return Codec.A_END
		Game.Phase.TRADE_PENDING:
			if _event("trade_done") != null:
				return Codec.A_ACCEPT
			if _event("trade_declined") != null:
				return Codec.A_DECLINE
		Game.Phase.MAIN:
			return _infer_main(c, g, p, hands)
	return -1


func _infer_main(c, g, p: int, hands: Array) -> int:
	var built = _event("built")
	if built != null:
		match built.kind:
			"settlement":
				return c.off_settle + int(built.vertex)
			"city":
				return c.off_city + int(built.vertex)
			"road":
				return c.off_road + int(built.edge)
	if _event("dev_bought") != null:
		return Codec.A_BUY_DEV
	if _event("ability_level") != null:
		return Codec.A_BUY_LEVEL
	var bt = _event("bank_trade")
	if bt != null:
		return c.off_bank + Codec.pair_index(int(bt.give), int(bt.get))
	var dp = _event("dev_played")
	if dp != null:
		match dp.type:
			"guard":
				return Codec.A_GUARD
			"road_building":
				return Codec.A_ROAD_BUILDING
			"monopoly":
				var mo = _event("monopoly")
				return c.off_monopoly + int(mo.resource) if mo != null else -1
			"discovery":
				var gained := []
				for r in Res.COUNT:
					for k in maxi(0, int(g.players[p].res[r]) - int(hands[p][r])):
						gained.append(r)
				gained.sort()
				for i in c._discovery_pairs.size():
					if c._discovery_pairs[i] == gained:
						return c.off_discovery + i
				return -1
		return -1
	var ab = _event("ability")
	if ab != null:
		match ab.id:
			"market_day":
				var give := -1
				var get_res := -1
				for r in Res.COUNT:
					var d := int(g.players[p].res[r]) - int(hands[p][r])
					if d < 0:
						give = r
					elif d > 0:
						get_res = r
				if give < 0 or get_res < 0:
					return -1
				return c.off_market + Codec.pair_index(give, get_res)
			"privateer":
				var v := _victim(g, p, hands)
				return c.off_target + c._rel(p, v) - 1 if v >= 0 else -1
		return Codec.A_ABILITY
	var to = _event("trade_offer")
	if to != null:
		if Res.total(to.give) != 1 or Res.total(to.want) != 1:
			return -1
		var gr: int = to.give.find(1)
		var wr: int = to.want.find(1)
		return c.off_offer + Codec.pair_index(gr, wr) * (g.players.size() - 1) + c._rel(p, int(to.to)) - 1
	if _event("turn") != null or _event("win") != null:
		return Codec.A_END
	return -1


## Wer hat eben Karten an p verloren?
func _victim(g, p: int, hands: Array) -> int:
	for i in g.players.size():
		if i != p and Res.total(g.players[i].res) < Res.total(hands[i]):
			return i
	return -1
