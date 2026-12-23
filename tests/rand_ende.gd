extends RefCounted
## Randfälle Spielende und Brett (Paket rand_ende, 23.12.2026): Prüfungen über viele Seeds.
## Jede Funktion liefert eine Liste von Fehlermeldungen (leer = in Ordnung) und eine Kurzinfo.
## Aufruf aus tests/run_tests.gd (test_board_fair_many_seeds, test_archipel_board_fair_many_seeds).

const HexBoard = preload("res://scripts/core/hex_board.gd")
const ABoard = preload("res://scripts/archipel/a_board.gd")


## Klassisches Brett: count Seeds je Brettgröße. 6/8 nie benachbart, gleiche Zahlen nie benachbart,
## kein Rohstoffklumpen über MAX_TERRAIN_CLUMP, jeder Rohstoff fair (min_resource_pip_share).
static func classic_boards(board_raw: Dictionary, trade_cfg: Dictionary, preset: String, count: int) -> Dictionary:
	var bcfg := HexBoard.resolve_config(board_raw, preset)
	var share := float(board_raw.get("min_resource_pip_share", HexBoard.MIN_RESOURCE_PIP_SHARE))
	var fails: Array = []
	var worst_clump := 0
	var t0 := Time.get_ticks_msec()
	for s in count:
		var b = HexBoard.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var err: String = b.generate(bcfg, trade_cfg, rng)
		var why := ""
		if err != "":
			why = err
		elif not b._hot_numbers_apart():
			why = "6/8 benachbart"
		elif not b.numbers_spread():
			why = "gleiche Zahlen benachbart"
		elif b.largest_terrain_clump() > HexBoard.MAX_TERRAIN_CLUMP:
			why = "Rohstoffklumpen %d" % b.largest_terrain_clump()
		elif b.fairness() < share:
			why = "Rohstoff zu schwach (%.2f)" % b.fairness()
		worst_clump = maxi(worst_clump, b.largest_terrain_clump())
		if why != "" and fails.size() < 5:
			fails.append("%s Seed %d: %s" % [preset, s, why])
		elif why != "":
			fails.append("")
	return {"fails": fails, "info": "%s: %d Seeds, größter Klumpen %d, %d ms" % [preset, count, worst_clump, Time.get_ticks_msec() - t0]}


## Archipel-Karte: count Seeds je Spielerzahl. Auf jeder Insel 6/8 nie benachbart und gleiche Zahlen
## nie benachbart (auch über Inselgrenzen, falls Felder aneinanderstoßen).
static func archipel_boards(cfg: Dictionary, peoples: Array, count: int) -> Dictionary:
	var fails: Array = []
	var t0 := Time.get_ticks_msec()
	for n in range(2, peoples.size() + 1):
		for s in count:
			var b = ABoard.new()
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			var err: String = b.build(cfg, peoples.slice(0, n), rng)
			var why := err
			if why == "":
				why = archipel_number_problem(b)
			if why != "":
				fails.append("%d Spieler, Seed %d: %s" % [n, s, why] if fails.size() < 5 else "")
	return {"fails": fails, "info": "Archipel: %d Seeds je Spielerzahl, %d ms" % [count, Time.get_ticks_msec() - t0]}


static func archipel_number_problem(b) -> String:
	for i in b.hexes.size():
		var a := int(b.hexes[i].get("number", 0))
		if a == 0:
			continue
		for d in HexBoard.DIRS:
			var j = b.hex_at.get(b.hexes[i].coord + d, -1)
			if j < 0 or j <= i:
				continue
			var c := int(b.hexes[j].get("number", 0))
			if c == 0:
				continue
			if (a == 6 or a == 8) and (c == 6 or c == 8):
				return "rote Zahlen %d/%d benachbart" % [a, c]
			if a == c:
				return "gleiche Zahl %d benachbart (%s/%s)" % [a, b.hexes[i].kind, b.hexes[j].kind]
	return ""
