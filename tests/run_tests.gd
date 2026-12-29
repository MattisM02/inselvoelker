extends SceneTree
## Tests der reinen Spiellogik. Aufruf:
##   godot --headless --path . --script res://tests/run_tests.gd
## Exit-Code 0 = alles bestanden, 1 = mindestens ein Fehler.

const NetView = preload("res://scripts/net/net_view.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const AGains = preload("res://scripts/archipel/a_gains.gd")
const ALog = preload("res://scripts/archipel/a_log.gd")
const ARecap = preload("res://scripts/archipel/a_recap.gd")
const Tempo = preload("res://scripts/core/tempo.gd")
const Res = preload("res://scripts/core/res.gd")
const Game = preload("res://scripts/core/game.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")
const Sim = preload("res://tests/sim.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Evolve = preload("res://tests/evolve.gd")
const Codec = preload("res://scripts/ai/rl_codec.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const InputRouterScript = preload("res://scripts/autoload/input_router.gd")
const BcRecorder = preload("res://tests/bc_recorder.gd")
const Opt = preload("res://tests/optimize_balance.gd")
const AudioScript = preload("res://scripts/autoload/audio.gd")
const UiThemeScript = preload("res://scripts/ui/ui_theme.gd")
const Settings = preload("res://scripts/core/settings.gd")
const OptionsList = preload("res://scripts/ui/options_list.gd")
const CreditsView = preload("res://scripts/ui/credits_view.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const I18nScan = preload("res://tools/i18n_scan.gd")
const SteamLayer = preload("res://scripts/platform/steam.gd")
const Achievements = preload("res://scripts/platform/achievements.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const BoardSig = preload("res://tests/board_sig.gd")
const AViewModel = preload("res://scripts/archipel/a_view_model.gd")
const VolkCard = preload("res://scripts/ui/volk_card.gd")
const VolkCardHost = preload("res://scripts/ui/volk_card_host.gd")
const VolkSymbolScript = preload("res://scripts/ui/volk_symbol.gd")
const BoardNav = preload("res://scripts/game/board_nav.gd")
const DiceInput = preload("res://scripts/game/dice_input.gd")
const DiceHand = preload("res://scripts/game/dice_hand.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const ButtonGlyphScript = preload("res://scripts/ui/button_glyph.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const Fx = preload("res://scripts/view/fx.gd")
const StormMarkFx = preload("res://scripts/view/storm_mark_fx.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const SafeFile = preload("res://scripts/core/safe_file.gd")
const RandEnde = preload("res://tests/rand_ende.gd")
const RegelLuecken = preload("res://tests/regel_luecken.gd")
const Invarianten = preload("res://tests/invarianten.gd")

const P4: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const HL := 0
const BV := 1
const WL := 2
const SF := 3

## Schwere Tests mit gemessener Dauer (s, 24.12.2026) für --teil=K/N; nur für die Aufteilung, nicht für die Auswahl.
const HEAVY := {"test_board_extend_matches_build": 30.0, "test_board_nav_reachable": 27.0, "test_board_fair_many_seeds": 25.0,
	"test_board_resource_fairness": 23.0, "test_smoke_sim": 16.0, "test_gains_archipel": 15.0, "test_save_old_builds": 13.0,
	"test_archipel_board_fair_many_seeds": 8.0, "test_bot_thinker_same_moves": 7.0}

var cfg: Dictionary
var passed := 0
var failed := 0
var _fails: Array = []
var _current := ""
var _errlog := ErrorCounter.new()


## Zählt Skriptfehler: Bricht ein Test durch einen Laufzeitfehler ab, gilt er als FAIL.
class ErrorCounter extends Logger:
	var count := 0
	var _mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT or error_type == ERROR_TYPE_ERROR:
			_mutex.lock()
			count += 1
			_mutex.unlock()


## Alle Texte bzw. Symbole der Seite „Regeln kurz“ in der Pause für diese Konfiguration.
func rules_page_texts(c: Dictionary) -> Array:
	return _rules_page(c, func(n): return n.text if n is Label else null)


func rules_page_icons(c: Dictionary) -> Array:
	return _rules_page(c, func(n): return n.get("symbol"))


func _rules_page(c: Dictionary, pick: Callable) -> Array:
	var pm = PauseMenu.new()
	pm.cfg = c
	pm.show_rules()
	var out: Array = pm._widget.find_children("*", "", true, false).map(pick).filter(func(v): return v != null)
	pm.free()
	return out


func _initialize() -> void:
	OS.add_logger(_errlog)
	# Fest Deutsch wie das Spiel ohne Optionsdatei: Sonst gilt die Sprache des Systems, und sobald ein Test die
	# englische Tabelle lädt (I18n.english), übersetzt tr() in allen folgenden Tests – je nach Reihenfolge rot.
	I18n.apply("de")
	var saves := TestSaves.isolate("run_tests_saves")
	cfg = Game.load_config()
	var tests: Array[String] = [
		"test_board_topology", "test_board_numbers_and_config_errors", "test_board_resource_fairness", "test_setup_snake_order", "test_start_roll", "test_setup_rules",
		"test_recap_sums", "test_recap_board", "test_gains_classic", "test_gains_archipel", "test_production", "test_storm_blocks_and_waldlaeufer", "test_production_shortage",
		"test_seven_discard_storm_steal", "test_storm_must_move", "test_steal_pick", "test_steal_random", "test_steal_fan", "test_seven_single_victim_and_no_cards",
		"test_seven_discard_long_sim", "test_seven_log_lines", "test_log_keeps_rows", "test_discard_suggestion", "test_road_start_spot",
		"test_distance_rule_and_road_connectivity", "test_road_blocked_by_opponent",
		"test_building_costs", "test_piece_limits", "test_trade_rates", "test_bank_trade", "test_debug_helpers",
		"test_player_trade", "test_trade_edge_cases", "test_trade_counter", "test_dev_buy_and_timing", "test_dev_guard", "test_dev_road_building",
		"test_dev_discovery", "test_dev_monopoly", "test_dev_victory_point",
		"test_longest_road", "test_undo", "test_undo_blocked", "test_largest_army", "test_win_only_in_own_turn", "test_no_points_left", "test_bank_per_board", "test_win_waiting_out_of_turn", "test_simultaneous_order", "test_board_fair_many_seeds", "test_archipel_board_fair_many_seeds", "test_archipel_win_only_own_turn", "test_win_points_by_board",
		"test_ability_cooldown", "test_ability_market_day", "test_ability_deep_shaft",
		"test_ability_pathfinder", "test_ability_privateer", "test_ability_levels", "test_people_tuning", "test_actions_need_main_phase",
		"test_audio_sounds", "test_bot_weights", "test_bot_levels", "test_bot_fair_trade", "test_rl_codec", "test_save_roundtrip", "test_save_slots", "test_save_recovery", "test_safe_file", "test_save_versions", "test_save_old_builds", "test_user_files", "test_player_names", "test_name_entry", "test_bc_recorder", "test_balance_optimizer", "test_smoke_sim", "test_settings", "test_window_options", "test_hint_language", "test_value_cell_fixed", "test_tempo", "test_options_list", "test_pause_menu",
		"test_card_count_text", "test_hud_kit", "test_ability_mark", "test_tile_shield_above_ring", "test_hud_cleanup", "test_offer_view", "test_board_fits_free_area", "test_harbor_signs_apart", "test_board_centered", "test_large_board_readable", "test_easter_egg_one_forest", "test_bauwagen_smoke_hides",
		"test_theme_fonts_and_panels", "test_design_tokens", "test_board_sync_incremental", "test_board_extend_matches_build", "test_board_extend_camera_ahead", "test_board_view_rim", "test_board_batch_keeps_pieces", "test_board_hills", "test_mountain_peaks_no_symbols", "test_palette_contrast", "test_people_colors_cvd", "test_terrain_colors_cvd", "test_die_rounded", "test_res_icons", "test_master_limiter", "test_save_slots_hints", "test_stil_lowpoly", "test_settlement_start_spot", "test_board_nav_reachable", "test_board_nav_input", "test_camera_home_hold", "test_piece_color_balance",
		"test_dice_draw", "test_dice_throw", "test_dice_input",
		"test_bot_targeted_offers", "test_bot_planner_guard", "test_bot_feinschliff", "test_bot_thinker_same_moves",
		"test_controller_type", "test_apple_keyboard", "test_music_moods", "test_gain_sign_slots", "test_crest_cut_out", "test_fx", "test_coin_flight", "test_coin_stack_cover", "test_ability_showcase", "test_yield_display", "test_yield_signs_stay", "test_stolen_toast", "test_hint_text", "test_coach_place", "test_open_resources", "test_card_images", "test_dev_cards_view", "test_coins", "test_qa2_readability",
		"test_mouse_scene", "test_touch_scene", "test_archipel_input_scene", "test_sofa_scene", "test_controller_scene", "test_layout_scene", "test_credits", "test_menu_release", "test_web_env", "test_web_shell", "test_volk_card", "test_i18n", "test_i18n_table", "test_achievements", "test_achievements_play", "test_victory_headline", "test_victory_stage_warm", "test_victory_wide_camera",
		"test_audio_mix",
		"test_key_bindings", "test_hint_keys", "test_camera_stick", "test_accessibility_options",
		"test_rand_shortage", "test_rand_pieces_out", "test_rand_boxed_in", "test_rand_longest_road",
		"test_kritik_reste", "test_regel_grenzen", "test_online_resume_seats", "test_regel_luecken", "test_invarianten_kurz",
		"test_one_coin_source", "test_coin_becomes_symbol",
		"test_small_boards", "test_victory_empty_columns", "test_discard_numbers", "test_stats_page_calm",
	]
	# Ein Test, der oben fehlt, liefe still nie: lieber gleich ein Fehler.
	for m in get_method_list():
		check(not str(m.name).begins_with("test_") or m.name in tests, "%s steht in der Liste der Tests" % m.name)
	# Teilmenge: -- --only=test_a,test_b (z. B. zum Eingrenzen von Lecks).
	# --failfast: beim ersten Fehler aufhören (Mutationstests, tools/mutation.py); --zeit: Dauer je Test.
	var failfast := false
	var timed := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			var only := arg.trim_prefix("--only=").split(",")
			tests.assign(tests.filter(func(t): return t in only))
		# Auslassen: -- --ohne=test_a,test_b (tools/alle_tests.py startet die Szenen-Tests als eigene Reihen).
		elif arg.begins_with("--ohne="):
			var ohne := arg.trim_prefix("--ohne=").split(",")
			tests.assign(tests.filter(func(t): return not t in ohne))
		failfast = failfast or arg == "--failfast"
		timed = timed or arg == "--zeit"
	# Teil K von N: jeder N-te Test ab K (tools/alle_tests.py startet die Teile zugleich).
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--teil="):
			var k := int(arg.trim_prefix("--teil=").get_slice("/", 0))
			var n := maxi(1, int(arg.get_slice("/", 1)))
			# Die schweren Tests (gemessen, s) reihum nach Last, alle übrigen jeder N-te: die Teile dauern etwa gleich lang.
			var load_of: Array = []
			load_of.resize(n)
			load_of.fill(0.0)
			var owner := {}
			for t in HEAVY:
				var least := 0
				for q in n:
					if load_of[q] < load_of[least]:
						least = q
				owner[t] = least
				load_of[least] += HEAVY[t]
			var picked: Array[String] = []
			var rest := 0
			for t in tests:
				if owner.has(t):
					if owner[t] == k:
						picked.append(t)
				else:
					if rest % n == k:
						picked.append(t)
					rest += 1
			tests = picked
	var slow: Array = []
	for t in tests:
		_current = t
		var before := failed
		var errors_before := _errlog.count
		var t0 := Time.get_ticks_msec()
		call(t)
		slow.append([Time.get_ticks_msec() - t0, t])
		if _errlog.count != errors_before:
			check(false, "Laufzeitfehler, Test abgebrochen")
		var ms := " (%d ms)" % (Time.get_ticks_msec() - t0) if timed else ""
		if failed == before:
			print("PASS  ", t, ms)
		else:
			print("FAIL  ", t, ms)
			if failfast:
				break
	print("")
	slow.sort_custom(func(a, b): return a[0] > b[0])
	print("Langsamste: ", ", ".join(slow.slice(0, 8).map(func(x): return "%s %.1f s" % [x[1], x[0] / 1000.0])))
	for f in _fails:
		print("  - ", f)
	TestSaves.clear(saves)
	print("Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	OS.remove_logger(_errlog)  # selbst abmelden, nicht erst beim Abbau der Skriptsprache (error_log.gd)
	quit(0 if failed == 0 else 1)


# --- Hilfen ------------------------------------------------------------------

## Lücken aus den Mutationstests (tests/regel_luecken.gd, tools/mutation.py).
func test_regel_luecken() -> void:
	RegelLuecken.run(self)


## Regel-Invarianten über einige Zufallspartien (klassisch und Archipel); die lange Fassung: tests/invarianten.gd.
func test_invarianten_kurz() -> void:
	var c: Dictionary = Invarianten.run_classic(9, 11)
	var a: Dictionary = Invarianten.run_archipel(6, 11)
	for e in c.errors + a.errors:
		check(false, str(e))
	check(c.steps > 1000 and a.steps > 500 and c.follows > 0 and a.follows > 0 and c.rejected > 0, "Invarianten: genug geprüft")


## Volkswerte je Brettgröße und Spielerzahl ("tuning" in balance.json).
func test_people_tuning() -> void:
	var c := {"board": {"preset": "gross"}, "peoples": {"x": {"modifiers": {"a": {"wood": 1}, "b": 2}, "ability": {"cooldown": 4, "name": "N"},
		"tuning": [{"board": "gross", "ability": {"cooldown": 5}}, {"board": "gross", "players": 3, "ability": {"cooldown": 6}},
			{"players": 3, "modifiers": {"a": null}}, {"board": "riesig", "modifiers": {"b": 9}}]}}}
	var four := Game.people_for(c, "x", 4)
	check(int(four.ability.cooldown) == 5 and str(four.ability.name) == "N", "Tuning: Brett passt, Rest bleibt")
	check(int(four.modifiers.b) == 2 and four.modifiers.a is Dictionary and not four.has("tuning"), "Tuning: fremdes Brett zählt nicht")
	var three := Game.people_for(c, "x", 3)
	check(int(three.ability.cooldown) == 6 and three.modifiers.a == null, "Tuning: Brett und Spielerzahl, in Reihenfolge")
	check(int(c.peoples.x.ability.cooldown) == 4, "Tuning: Grundwerte unverändert")
	check(Game.people_for(c, "y", 4, {"name": "F"}).name == "F", "Tuning: unbekanntes Volk = Ersatz")
	# Echte Werte: Seefahrer zahlt den Holzaufschlag nur zu viert auf dem normalen Brett.
	var g := Game.new()
	g.setup(Game.load_config("res://data/balance.json", "riesig"), ["seefahrerbund", "bergvolk", "waldlaeufer"], 3)
	check(g.players[0].mod("inland_settlement_extra", null) == null, "Tuning: Seefahrer ohne Aufschlag auf riesigem Brett")
	g.setup(cfg, P4, 3)
	check(g.players[3].mod("inland_settlement_extra", null) is Dictionary, "Tuning: Seefahrer mit Aufschlag zu viert normal")


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		_fails.append("%s: %s" % [_current, msg])
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func ok(r: Dictionary, msg: String) -> bool:
	return check(r.ok, "%s sollte klappen: %s" % [msg, r.err])


func no(r: Dictionary, msg: String) -> bool:
	return check(not r.ok, "%s sollte scheitern" % msg)


## Neue Partie, Aufbau übersprungen: leeres Brett, Phase MAIN, Spieler 0 aktiv, Zug 1.
func fresh(seed_value := 1, peoples: Array = P4):
	var g = Game.new()
	g.setup(cfg, peoples, seed_value, 0)
	g.setup_step = g.setup_order.size()
	g.active = 0
	g.turn_number = 1
	g.phase = Game.Phase.MAIN
	return g


## Gibt Spieler p Rohstoffe aus der Bank (hält die Erhaltung ein).
func give(g, p: int, amounts: Array) -> void:
	for r in Res.COUNT:
		g.bank[r] -= amounts[r]
		g.players[p].res[r] += amounts[r]


## Alle Handkarten zurück in die Bank.
func clear_hands(g) -> void:
	for p in g.players:
		for r in Res.COUNT:
			g.bank[r] += p.res[r]
			p.res[r] = 0


func arr(wood := 0, brick := 0, wool := 0, grain := 0, ore := 0) -> Array:
	return [wood, brick, wool, grain, ore]


func conserved(g) -> bool:
	return Sim.check_invariants(g, int(cfg.bank_per_resource)) == ""


## Einfacher Pfad aus n Kanten über freie Ecken, die nicht in avoid liegen. Liefert {vertices, edges}.
func find_path(g, n: int, avoid: Dictionary = {}) -> Dictionary:
	for start in g.board.vertices.size():
		if avoid.has(start):
			continue
		var res := _path_dfs(g, [start], [], n, avoid)
		if not res.is_empty():
			return res
	return {}


func _path_dfs(g, vs: Array, es: Array, n: int, avoid: Dictionary) -> Dictionary:
	if es.size() == n:
		return {"vertices": vs.duplicate(), "edges": es.duplicate()}
	var last: int = vs[vs.size() - 1]
	for ei in g.board.vertices[last].edges:
		var o: int = g.board.other_end(ei, last)
		if vs.has(o) or avoid.has(o) or g.roads.has(ei):
			continue
		vs.append(o)
		es.append(ei)
		var r := _path_dfs(g, vs, es, n, avoid)
		if not r.is_empty():
			return r
		vs.pop_back()
		es.pop_back()
	return {}


## Ecken in avoid + deren Nachbarn markieren.
func block_around(g, avoid: Dictionary, vs: Array) -> void:
	for v in vs:
		avoid[v] = true
		for n in g.board.vertices[v].neighbors:
			avoid[n] = true


## Ein produzierendes Landfeld mit Zahl, nicht unter dem Sturm.
func producing_hex(g, terrain := "") -> int:
	for hi in g.board.land_hexes():
		var h = g.board.hexes[hi]
		if h.terrain == "desert" or hi == g.storm_hex:
			continue
		if terrain != "" and h.terrain != terrain:
			continue
		return hi
	return -1


## Ecke von Feld hi, an der kein anderes Feld dieselbe Zahl hat.
func clean_vertices(g, hi: int) -> Array:
	var out: Array = []
	var num: int = g.board.hexes[hi].number
	for v in g.board.hexes[hi].vertices:
		var clean := true
		for other in g.board.vertices[v].hexes:
			if other != hi and g.board.hexes[other].number == num:
				clean = false
		if clean:
			out.append(v)
	return out


func vertex_where(g, pred: Callable) -> int:
	for v in g.board.vertices.size():
		if pred.call(v):
			return v
	return -1


# --- Brett ---------------------------------------------------------------------

func test_board_topology() -> void:
	var raw: Dictionary = Game.load_config().get("board", {})
	var presets := ["sehr_klein", "klein", "standard", "gross", "riesig"]
	for preset in presets:
		var bcfg := HexBoard.resolve_config(_raw_board(), preset)
		eq(HexBoard.validate_config(bcfg), "", "Preset %s gültig" % preset)
		_check_boards(bcfg, preset)
	eq(raw.get("preset", ""), "standard", "Standard-Preset aktiv")


## Roher Abschnitt "board" aus balance.json (mit allen Presets).
func _raw_board() -> Dictionary:
	var f := FileAccess.open("res://data/balance.json", FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	return data.board


func _check_boards(bcfg: Dictionary, preset: String) -> void:
	var r := int(bcfg.radius)
	var trim := bool(bcfg.get("trim", false))
	var land_n := HexBoard.land_count(r, trim)
	var sea_n: int = HexBoard.coords(r, trim)[1].size()
	var coast_n := HexBoard.coast_edge_count(HexBoard.coords(r, trim)[0])
	var deserts_cfg := int(bcfg.terrain.get("desert", 0))
	var expected_numbers := HexBoard.number_pool(land_n - deserts_cfg)
	expected_numbers.sort()
	var n_harbors := HexBoard.harbor_count(bcfg)
	var bad := 0
	var storm_spots := {}
	for s in 200:
		var b = HexBoard.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		eq(b.generate(bcfg, cfg.trade, rng), "", "generate ohne Fehler")
		var land := 0
		var sea := 0
		var terrain_count := {}
		var nums: Array = []
		var problems: Array = []
		for h in b.hexes:
			if h.land:
				land += 1
				terrain_count[h.terrain] = terrain_count.get(h.terrain, 0) + 1
				if h.terrain == "desert":
					if h.number != 0:
						problems.append("Wüste mit Zahl")
				else:
					nums.append(h.number)
					if h.number < 2 or h.number > 12 or h.number == 7:
						problems.append("ungültige Zahl")
			else:
				sea += 1
		nums.sort()
		if land != land_n: problems.append("land %d" % land)
		if sea != sea_n or (not trim and sea != 6 * (r + 1)): problems.append("meer %d" % sea)
		for t in bcfg.terrain:
			if terrain_count.get(t, 0) != int(bcfg.terrain[t]): problems.append("anzahl %s" % t)
		if b.desert_hex < 0 or b.hexes[b.desert_hex].terrain != "desert": problems.append("sturm nicht auf wüste")
		storm_spots[b.desert_hex] = true
		if nums != expected_numbers: problems.append("zahlen")
		if not trim and b.vertices.size() != 6 * (r + 1) * (r + 1): problems.append("ecken %d" % b.vertices.size())
		if not trim and b.edges.size() != 9 * r * r + 15 * r + 6: problems.append("kanten %d" % b.edges.size())
		var coastal := 0
		for e in b.edges:
			if e.coastal:
				coastal += 1
		if coastal != coast_n: problems.append("küste %d" % coastal)
		var coastal_v := 0
		for v in b.vertices:
			if v.coastal:
				coastal_v += 1
			var land_v := 0
			for hi in v.hexes:
				if b.hexes[hi].land:
					land_v += 1
			if land_v < 1 or land_v > 3 or v.hexes.size() != 3:
				problems.append("ecke mit %d Feldern" % v.hexes.size())
			if v.neighbors.size() < 2 or v.neighbors.size() > 3:
				problems.append("ecke mit %d Nachbarn" % v.neighbors.size())
		if coastal_v != coast_n: problems.append("küstenecken %d" % coastal_v)
		problems.append_array(_harbor_problems(b, bcfg, n_harbors))
		# 6 und 8 nie benachbart
		for hi in b.hexes.size():
			var n1: int = b.hexes[hi].number
			if n1 != 6 and n1 != 8:
				continue
			for nb in b.neighbors_of_hex(hi):
				var n2: int = b.hexes[nb].number
				if n2 == 6 or n2 == 8:
					problems.append("6/8 benachbart")
		if not problems.is_empty():
			bad += 1
			if bad <= 3:
				check(false, "%s seed %d: %s" % [preset, s, str(problems)])
	eq(bad, 0, "%s: Bretter mit Fehlern (von 200)" % preset)
	check(storm_spots.size() > 1 or deserts_cfg <= 1, "%s: Sturm startet auf wechselnden Wüsten" % preset)


## Häfen: richtige Anzahl und Arten, an der Küste, keine gemeinsamen Ecken (also auch nie an
## benachbarten Kanten) und gleichmäßig verteilt: jeder Winkelabstand zwischen 60 % und 140 % von 360°/n.
func _harbor_problems(b, bcfg: Dictionary, n: int) -> Array:
	var problems: Array = []
	if b.harbors.size() != n:
		return ["häfen %d statt %d" % [b.harbors.size(), n]]
	var hv := {}
	var generic := 0
	var per_res := [0, 0, 0, 0, 0]
	var angles: Array = []
	for h in b.harbors:
		if not b.edges[h.edge].coastal: problems.append("hafen nicht an küste")
		if h.sea_hex < 0 or b.hexes[h.sea_hex].land: problems.append("hafen ohne meer")
		for v in h.vertices:
			if hv.has(v): problems.append("häfen teilen ecke")
			hv[v] = true
		angles.append(fposmod(rad_to_deg(b.edge_mid(h.edge).angle()), 360.0))
		if h.resource < 0:
			generic += 1
			if h.rate != int(cfg.trade.generic_harbor_rate): problems.append("3:1-kurs")
		else:
			per_res[h.resource] += 1
			if h.rate != int(cfg.trade.specific_harbor_rate): problems.append("2:1-kurs")
	var pr := int(bcfg.harbors_per_resource)
	if generic != int(bcfg.harbors_generic) or per_res != [pr, pr, pr, pr, pr]: problems.append("hafenarten")
	angles.sort()
	var ideal := 360.0 / n
	for i in n:
		var gap: float = fposmod(angles[(i + 1) % n] - angles[i], 360.0)
		if gap < ideal * 0.6 or gap > ideal * 1.4:
			problems.append("hafenabstand %.0f° (ideal %.0f°)" % [gap, ideal])
	return problems


## Kein Rohstoff fällt praktisch nie an: Je Brettgröße 2000 Seeds, jeder Rohstoff hat mindestens
## min_resource_pip_share der durchschnittlichen Pips, keiner liegt nur auf 2/3/11/12, 6 und 8 getrennt.
func test_board_resource_fairness() -> void:
	var cfg := Game.load_config()
	var share := float(_raw_board().get("min_resource_pip_share", 0.0))
	check(share >= 0.5, "Mindestanteil in balance.json gesetzt (%.2f)" % share)
	eq(HexBoard.pips(2), 1, "2 hat 1 Pip")
	eq(HexBoard.pips(8), 5, "8 hat 5 Pips")
	eq(HexBoard.pips(7), 0, "7 hat keine Pips")
	for preset in ["sehr_klein", "klein", "standard", "gross", "riesig"]:
		var bcfg := HexBoard.resolve_config(_raw_board(), preset)
		var unfair := 0
		var worst := INF
		var t0 := Time.get_ticks_msec()
		for s in 2000:
			var b = HexBoard.new()
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			b.generate(bcfg, cfg.trade, rng)
			var f: float = b.fairness()
			worst = minf(worst, f)
			if f < share or not b._hot_numbers_apart():
				unfair += 1
		eq(unfair, 0, "%s: alle 2000 Seeds fair (knappster Anteil %.2f, %d ms)" % [preset, worst, Time.get_ticks_msec() - t0])
	# Seed-deterministisch: gleicher Seed, gleiche Zahlen.
	var a = HexBoard.new()
	var b2 = HexBoard.new()
	var r1 := RandomNumberGenerator.new()
	var r2 := RandomNumberGenerator.new()
	r1.seed = 77
	r2.seed = 77
	a.generate(HexBoard.resolve_config(_raw_board(), "standard"), cfg.trade, r1)
	b2.generate(HexBoard.resolve_config(_raw_board(), "standard"), cfg.trade, r2)
	eq(a.hexes.map(func(h): return h.number), b2.hexes.map(func(h): return h.number), "gleicher Seed, gleiches Brett")


func test_board_numbers_and_config_errors() -> void:
	# Zahlenchips: 2..12 ohne 7, 2 und 12 je einmal, die anderen gleich oft (±1).
	for count in [15, 18, 30, 45]:
		var pool := HexBoard.number_pool(count)
		eq(pool.size(), count, "%d Chips" % count)
		eq(pool.count(2), 1, "eine 2 bei %d" % count)
		eq(pool.count(12), 1, "eine 12 bei %d" % count)
		eq(pool.count(7), 0, "keine 7 bei %d" % count)
		var lo := 99
		var hi := 0
		for v in [3, 4, 5, 6, 8, 9, 10, 11]:
			lo = mini(lo, pool.count(v))
			hi = maxi(hi, pool.count(v))
		check(hi - lo <= 1, "gleichmäßig bei %d" % count)
	eq(HexBoard.number_pool(18).count(6), 2, "18 Chips wie das klassische Set")
	# Standard laut Mattis: 19 Felder, Wald/Weide/Acker je 4, Hügel/Gebirge je 3, 1 Wüste.
	var std := HexBoard.resolve_config(_raw_board(), "standard")
	eq(HexBoard.land_count(int(std.radius)), 19, "Standard hat 19 Landfelder")
	var expected := {"forest": 4, "pasture": 4, "fields": 4, "hills": 3, "mountains": 3, "desert": 1}
	for t in expected:
		eq(int(std.terrain.get(t, 0)), expected[t], "Standard: Anzahl " + t)
	eq(HexBoard.harbor_count(std), 9, "Standard: 9 Häfen")
	eq(int(std.harbors_generic), 4, "Standard: 4 Häfen 3:1")
	eq(int(std.harbors_per_resource), 1, "Standard: je 1 Hafen 2:1")
	# Größere Bretter: Mengen aus den Verhältnissen 4:4:4:3:3, ~1 Wüste je 19 Felder, Häfen nach Küstenlänge.
	var big_expected := {
		3: [{"forest": 8, "pasture": 8, "fields": 7, "hills": 6, "mountains": 6, "desert": 2}, 6, 1],
		4: [{"forest": 13, "pasture": 13, "fields": 13, "hills": 10, "mountains": 9, "desert": 3}, 7, 2],
	}
	for r in [2, 3, 4, 5, 6]:
		var raw := _raw_board()
		raw.presets["test"] = {"radius": r}
		var c := HexBoard.resolve_config(raw, "test")
		eq(HexBoard.validate_config(c), "", "Radius %d gültig" % r)
		var sum := 0
		for t in c.terrain:
			sum += int(c.terrain[t])
		eq(sum, HexBoard.land_count(r), "Radius %d: Summe = Feldanzahl" % r)
		check(int(c.terrain.desert) >= 1, "Radius %d: mindestens 1 Wüste" % r)
		for a in ["forest", "pasture", "fields"]:
			for b in ["hills", "mountains"]:
				check(int(c.terrain[a]) >= int(c.terrain[b]), "Radius %d: %s ≥ %s" % [r, a, b])
		check(int(c.harbors_generic) > int(c.harbors_per_resource), "Radius %d: mehr 3:1- als 2:1-Häfen je Rohstoff" % r)
		if big_expected.has(r):
			for t in big_expected[r][0]:
				eq(int(c.terrain[t]), big_expected[r][0][t], "Radius %d: Anzahl %s" % [r, t])
			eq(int(c.harbors_generic), big_expected[r][1], "Radius %d: Häfen 3:1" % r)
			eq(int(c.harbors_per_resource), big_expected[r][2], "Radius %d: Häfen 2:1 je Rohstoff" % r)
	# Ein Preset darf Mengen auch fest angeben.
	var fixed := _raw_board()
	fixed.presets["fest"] = {"radius": 2, "terrain": {"forest": 3, "hills": 3, "pasture": 3, "fields": 3, "mountains": 3, "desert": 4}}
	eq(int(HexBoard.resolve_config(fixed, "fest").terrain.desert), 4, "feste Mengen haben Vorrang")
	# Falsche Konfigurationen sind Ladefehler, keine stille Fehlbelegung.
	var wrong := std.duplicate(true)
	wrong.terrain.desert = 0
	check(HexBoard.validate_config(wrong) != "", "zu wenige Landschaften erkannt")
	wrong.terrain.desert = 2
	check(HexBoard.validate_config(wrong) != "", "zu viele Landschaften erkannt")
	wrong = std.duplicate(true)
	wrong.terrain["vulkan"] = 0
	check(HexBoard.validate_config(wrong) != "", "unbekannte Landschaft erkannt")
	wrong = std.duplicate(true)
	wrong.harbors_generic = 20
	check(HexBoard.validate_config(wrong) != "", "zu viele Häfen erkannt")
	wrong = std.duplicate(true)
	wrong.harbors_generic = 5
	wrong.harbors_per_resource = -1
	check(HexBoard.validate_config(wrong) != "", "negative Hafenzahl erkannt")
	var zero := _raw_board()
	zero.harbor_ratio.coast_edges = 0
	check(HexBoard.validate_config(HexBoard.resolve_config(zero, "standard")) != "", "coast_edges 0 erkannt")
	# Engste Küste: Radius 1 mit 9 Häfen auf 18 Küstenkanten muss trotzdem voll belegt werden.
	var tight := _raw_board()
	tight.presets["eng"] = {"radius": 1, "harbors_generic": 4, "harbors_per_resource": 1}
	var tcfg := HexBoard.resolve_config(tight, "eng")
	eq(HexBoard.validate_config(tcfg), "", "Radius 1 mit 9 Häfen gültig")
	var tight_bad := 0
	for s in 200:
		var b = HexBoard.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		if b.generate(tcfg, cfg.trade, rng) != "" or b.harbors.size() != 9:
			tight_bad += 1
			continue
		var seen := {}
		for h in b.harbors:
			for v in h.vertices:
				if seen.has(v):
					tight_bad += 1
				seen[v] = true
	eq(tight_bad, 0, "Radius 1: alle 9 Häfen ohne gemeinsame Ecke (200 Seeds)")
	check(HexBoard.validate_config(HexBoard.resolve_config(_raw_board(), "gibtsnicht")) != "", "fehlendes Preset erkannt")
	eq(int(Game.load_config("res://data/balance.json", "gross").board.radius), 3, "Preset per Option wählbar")


# --- Aufbau --------------------------------------------------------------------

func test_start_roll() -> void:
	# Eindeutige Würfe: Reihenfolge nach Summe, Schlange 1-2-3-4-4-3-2-1, Startspieler beginnt das Spiel.
	var g = Game.new()
	g.setup(cfg, P4, 5)
	g.begin_start_roll()
	eq(g.phase, Game.Phase.START_ROLL, "Startwurf: Phase")
	eq(g.active, 0, "Startwurf: Sitz 0 würfelt zuerst")
	var sums := {0: 5, 1: 11, 2: 3, 3: 8}
	for k in 4:
		eq(g.active, k, "Startwurf: reihum, Spieler %d" % k)
		check(g.roll_for_order(sums[k]).ok, "Startwurf %d ok" % k)
	eq(g.phase, Game.Phase.SETUP_SETTLEMENT, "Startwurf: danach Aufstellung")
	eq(g.turn_order, [1, 3, 0, 2], "Reihenfolge nach Augen")
	eq(g.setup_order, [1, 3, 0, 2, 2, 0, 3, 1], "Startaufstellung als Schlange")
	eq(g.active, 1, "Höchster Wurf setzt zuerst")
	check(not g.roll().ok and not g.roll_for_order().ok, "kein Wurf während der Aufstellung")
	# Aufstellung durchspielen: zweite Siedlung bringt Ertrag, danach beginnt der Erste.
	for step in 8:
		eq(g.active, g.setup_order[step], "Aufstellung Schritt %d" % step)
		g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		g.place_setup_road(g.valid_road_spots(g.active)[0])
	eq(g.phase, Game.Phase.ROLL, "Aufstellung fertig")
	eq(g.active, 1, "Wer zuerst setzt, beginnt")
	var seen: Array = []
	for k in 4:
		seen.append(g.active)
		g.phase = Game.Phase.MAIN
		g.end_turn()
	eq(seen, [1, 3, 0, 2], "Züge folgen der ausgewürfelten Reihenfolge")
	eq(g.active, 1, "Runde schließt wieder beim Ersten")

	# Gleichstand oben: nur die beiden würfeln erneut, die anderen behalten ihren Rang.
	var t = Game.new()
	t.setup(cfg, P4, 7)
	var log: Array = []
	t.event.connect(func(k, d): log.append(k))
	t.begin_start_roll()
	for v in [9, 4, 9, 6]:
		t.roll_for_order(v)
	eq(t.phase, Game.Phase.START_ROLL, "Gleichstand: weiter würfeln")
	check(log.has("start_tie"), "Gleichstand gemeldet")
	eq(t.start_pending, [0, 2], "nur die Gleichstehenden würfeln")
	eq(t.active, 0, "Gleichstand: erster der beiden")
	t.roll_for_order(3)
	eq(t.active, 2, "Gleichstand: dann der zweite")
	t.roll_for_order(10)
	eq(t.turn_order, [2, 0, 3, 1], "Gleichstand aufgelöst, übrige Ränge bleiben")
	eq(t.phase, Game.Phase.SETUP_SETTLEMENT, "Gleichstand: danach Aufstellung")
	check(log.has("start_order"), "Reihenfolge gemeldet")

	# Gleichstand weiter unten und doppelter Gleichstand: so lange, bis alles eindeutig ist.
	var u = Game.new()
	u.setup(cfg, ["handelsliga", "bergvolk", "waldlaeufer"], 3)
	u.begin_start_roll()
	for v in [6, 6, 12]:
		u.roll_for_order(v)
	eq(u.start_pending, [0, 1], "Gleichstand um Platz 2")
	u.roll_for_order(7)
	u.roll_for_order(7)
	eq(u.start_pending, [0, 1], "erneuter Gleichstand: noch einmal")
	eq(u.start_round, 3, "dritte Runde")
	u.roll_for_order(2)
	u.roll_for_order(5)
	eq(u.turn_order, [2, 1, 0], "3 Spieler: Reihenfolge")
	eq(u.setup_order, [2, 1, 0, 0, 1, 2], "3 Spieler: Schlange")

	# Zufällige Würfe enden immer mit einer vollständigen Reihenfolge.
	for sd in 40:
		var r = Game.new()
		r.setup(cfg, P4, 100 + sd)
		r.begin_start_roll()
		var n := 0
		while r.phase == Game.Phase.START_ROLL and n < 200:
			r.roll_for_order()
			n += 1
		var sorted_order: Array = r.turn_order.duplicate()
		sorted_order.sort()
		check(r.phase == Game.Phase.SETUP_SETTLEMENT and sorted_order == [0, 1, 2, 3], "Zufall %d: vollständige Reihenfolge" % sd)


func test_setup_snake_order() -> void:
	var g = Game.new()
	g.setup(cfg, P4, 5, 1)
	eq(g.setup_order, [1, 2, 3, 0, 0, 3, 2, 1], "Schlangenreihenfolge")
	eq(g.phase, Game.Phase.SETUP_SETTLEMENT, "Startphase")
	var g3 = Game.new()
	g3.setup(cfg, ["handelsliga", "bergvolk", "waldlaeufer"], 5, 2)
	eq(g3.setup_order, [2, 0, 1, 1, 0, 2], "Schlangenreihenfolge 3 Spieler")
	for step in 8:
		eq(g.active, g.setup_order[step], "aktiver Spieler in Schritt %d" % step)
		var spots: Array = g.valid_settlement_spots(g.active)
		var v: int = spots[0]
		var before: Array = g.players[g.active].res.duplicate()
		ok(g.place_setup_settlement(v), "Aufbau-Siedlung")
		var expected := Res.empty()
		if step >= 4:
			for hi in g.board.vertices[v].hexes:
				var h = g.board.hexes[hi]
				if Res.TERRAIN_RES.has(h.terrain):
					expected[Res.TERRAIN_RES[h.terrain]] += 1
		eq(Res.add(g.players[g.active].res, before.map(func(x): return -x)), expected, "Rohstoffe aus Siedlung %d" % step)
		eq(g.phase, Game.Phase.SETUP_ROAD, "danach Straße")
		ok(g.place_setup_road(g.valid_road_spots(g.active)[0]), "Aufbau-Straße")
	eq(g.phase, Game.Phase.ROLL, "nach Aufbau würfeln")
	eq(g.active, 1, "Startspieler beginnt")
	eq(g.turn_number, 1, "Zug 1")
	eq(g.buildings.size(), 8, "8 Siedlungen")
	eq(g.roads.size(), 8, "8 Straßen")
	for p in g.players:
		eq(p.settlements_left, 3, "Siedlungsvorrat")
		eq(p.roads_left, 13, "Straßenvorrat")
	check(conserved(g), "Erhaltung nach Aufbau")


func test_setup_rules() -> void:
	var g = Game.new()
	g.setup(cfg, P4, 9, 0)
	var v: int = g.valid_settlement_spots(0)[0]
	no(g.place_setup_road(0), "Straße vor Siedlung")
	ok(g.place_setup_settlement(v), "erste Siedlung")
	no(g.place_setup_settlement(v), "zweite Siedlung im selben Schritt")
	# Straße muss an die neue Siedlung grenzen
	var far := -1
	for ei in g.board.edges.size():
		var e = g.board.edges[ei]
		if e.a != v and e.b != v:
			far = ei
			break
	no(g.place_setup_road(far), "Straße nicht an der Siedlung")
	ok(g.place_setup_road(g.board.vertices[v].edges[0]), "Straße an der Siedlung")
	# Abstandsregel im Aufbau
	var nb: int = g.board.vertices[v].neighbors[0]
	no(g.place_setup_settlement(nb), "Nachbarecke im Aufbau")
	no(g.place_setup_settlement(v), "besetzte Ecke im Aufbau")
	check(not g.valid_settlement_spots(1).has(nb), "Nachbarecke nicht in valid_settlement_spots")
	eq(Res.total(g.players[0].res), 0, "erste Siedlung bringt nichts")


# --- Produktion ----------------------------------------------------------------

func test_production() -> void:
	var g = fresh(3)
	var hi := producing_hex(g)
	var h = g.board.hexes[hi]
	var r: int = Res.TERRAIN_RES[h.terrain]
	var vs := clean_vertices(g, hi)
	# zwei nicht benachbarte saubere Ecken suchen
	var a := -1
	var b := -1
	for x in vs:
		for y in vs:
			if x != y and not g.board.vertices[x].neighbors.has(y):
				a = x
				b = y
	if not check(a >= 0, "zwei saubere Ecken gefunden"):
		return
	g.buildings[a] = {"player": 0, "city": false}
	g.buildings[b] = {"player": 1, "city": true}
	g.phase = Game.Phase.ROLL
	ok(g.roll(h.number), "würfeln")
	eq(g.phase, Game.Phase.MAIN, "nach Würfeln MAIN")
	eq(g.players[0].res[r], 1, "Siedlung bringt 1")
	eq(g.players[1].res[r], 2, "Stadt bringt 2")
	eq(Res.total(g.players[2].res), 0, "Unbeteiligter bekommt nichts")
	check(conserved(g), "Erhaltung")
	# andere Zahl: nichts vom Feld
	var other := 2 if h.number != 2 else 3
	clear_hands(g)
	g.phase = Game.Phase.ROLL
	g.roll(other)
	var got_other := 0
	for hx in g.board.vertices[a].hexes:
		if g.board.hexes[hx].number == other and Res.TERRAIN_RES.has(g.board.hexes[hx].terrain):
			got_other += 1
	eq(Res.total(g.players[0].res), got_other, "andere Zahl")


func test_storm_blocks_and_waldlaeufer() -> void:
	var g = fresh(4)
	var hi := producing_hex(g)
	var h = g.board.hexes[hi]
	var r: int = Res.TERRAIN_RES[h.terrain]
	var vs := clean_vertices(g, hi)
	var placed: Array = []
	for v in vs:
		var okv := true
		for q in placed:
			if g.board.vertices[q].neighbors.has(v):
				okv = false
		if okv and placed.size() < 2:
			placed.append(v)
	if not check(placed.size() == 2, "zwei Ecken"):
		return
	# Bergvolk-Stadt und Waldläufer-Stadt am Sturmfeld
	g.buildings[placed[0]] = {"player": BV, "city": true}
	g.buildings[placed[1]] = {"player": WL, "city": true}
	g.storm_hex = hi
	g.phase = Game.Phase.ROLL
	g.roll(h.number)
	eq(g.players[BV].res[r], 0, "Sturm blockiert normale Spieler")
	eq(g.players[WL].res[r], 1, "Waldläufer bekommt trotz Sturm 1 pro Gebäude (auch Stadt)")
	check(conserved(g), "Erhaltung")


## Ertrag klassisch, ganze Partien: Schild, fliegende Karten, Protokoll-Ereignis und Merkliste nennen genau das, was
## sich auf der Hand wirklich geändert hat – auch so, wie ein Online-Gast das Ereignis bekommt.
func test_gains_classic() -> void:
	var bad: Array = []
	var seen := {}
	for n in 16:
		var count := 3 + n % 2
		var env := _yield_env(700 + n, P4.slice(n % 2, n % 2 + count) if count == 3 else P4)
		var g = env[0]
		var fx = env[3]
		var seq = fx.yield_seq
		seq.scale = 1.0
		# Knappe Bank: auch leere Vorräte kommen vor.
		if n % 4 == 0:
			for r in Res.COUNT:
				g.bank[r] = 7
		var last := {"res": _res_of(g)}
		g.event.connect(func(kind: String, d: Dictionary):
			var now := _res_of(g)
			seen[kind] = int(seen.get(kind, 0)) + 1
			for p in g.players.size():
				var diff: Array = range(5).map(func(r): return int(now[p][r]) - int(last.res[p][r]))
				match kind:
					"produced":
						if Res.total(d.lost[p]) > 0:
							seen["lost"] = int(seen.get("lost", 0)) + 1
						var flown := Res.empty()
						for j in fx.production_jobs(Res.total(g.last_roll), d.gains):
							flown[j[3]] += 1 if int(j[2]) == p else 0
						var guest: Dictionary = NetView.event_for(kind, d, (p + 1) % count, false)
						if d.gains[p] != diff or flown != diff or guest.gains[p] != diff:
							bad.append("Partie %d Ertrag Platz %d: %s, Flug %s, Hand %s" % [n, p, d.gains[p], flown, diff])
					"built", "ability", "discovered":
						if int(d.player) == p and d.has("gained"):
							var paid: Array = d.get("paid", Res.empty())
							for r in 5:
								if int(d.gained[r]) - int(paid[r]) != diff[r]:
									bad.append("Partie %d %s: %s statt %s" % [n, kind, d, diff])
			# „shortage“ kommt mitten in der Verteilung, der Ertrag selbst erst danach.
			if kind != "shortage":
				last.res = now
			if kind == "produced":
				seq._settle_signs()
				for p in g.players.size():
					var sign = seq._signs.get(p)
					var shown: Array = sign.counts if sign != null else Res.empty()
					var gone: Array = sign.lost if sign != null else Res.empty()
					if shown != d.gains[p] or gone != d.lost[p]:
						bad.append("Partie %d Schild Platz %d: %s/%s statt %s/%s" % [n, p, shown, gone, d.gains[p], d.lost[p]])
				fx.gains.dismiss())
		var bot := Bot.new(90 + n)
		for i in 1500:
			if g.phase == Game.Phase.GAME_OVER:
				break
			last.res = _res_of(g)
			bot.step(g)
		_yield_free(env)
	eq(bad.slice(0, 3), [], "Klassisch: Anzeige = Hand (%d Abweichungen)" % bad.size())
	check(int(seen.get("produced", 0)) > 500, "viele Würfe geprüft (%s)" % seen)
	check(int(seen.get("lost", 0)) > 0, "leere Bank kam vor")


## Ertrag im Archipel, ganze Partien: AGains (Quelle für Schild, Protokoll, Merkliste) gegen die wirkliche Änderung von
## Lager und Hafenlager bei JEDEM Ereignis, in beide Richtungen. Neue Ereignisse fallen auf, wenn sie Güter bringen.
func test_gains_archipel() -> void:
	var bad: Array = []
	var seen := {}
	var cfg := AGame.load_config()
	for n in 36:
		var count := 2 + n % 3
		var people: Array = range(count).map(func(i): return P4[(i + n / 3) % 4])
		var c: Dictionary = cfg.duplicate(true)
		# Jede dritte Partie mit kleinem Lager, damit „voll“ oft vorkommt.
		if n % 4 == 3:
			c.rules.stock_limit = 5
			c.rules.depot_limit = 2
		var g := AGame.new()
		if g.setup(c, people, 300 + n) != "":
			bad.append("Partie %d: kein Aufbau" % n)
			continue
		var stocks := func(): return g.players.map(func(p): return [p.stock.duplicate(), {}])
		var last := {"s": stocks.call()}
		var recs: Array = range(count).map(func(p):
			var r := ARecap.new()
			r.begin(g, p)
			return r)
		var booked: Array = range(count).map(func(_p): return AGame.empty())
		g.event.connect(func(kind: String, d: Dictionary):
			var now: Array = stocks.call()
			var rows := AGains.of(g, kind, d)
			for p in count:
				var row := {"stock": AGame.empty(), "lost": AGame.empty(), "harbor": {}, "harbor_lost": {}}
				for e in rows:
					if int(e.player) == p:
						row = e
				var paid := AGains.paid(kind, d, p)
				var here: Array = range(AGame.GOODS).map(func(i): return int(now[p][0][i]) - int(last.s[p][0][i]))
				var told: Array = range(AGame.GOODS).map(func(i): return int(row.stock[i]) - int(paid[i]))
				# Bauen, Segel und Proviant kosten, ohne dass ein Ertrag angezeigt wird: dort zählt nur jeder Zuwachs.
				if kind == "uncrafted":
					here = AGame.empty()
				elif not (kind in AGains.FREE or kind in ["bank_trade", "player_trade", "crafted"]):
					here = here.map(func(x): return maxi(x, 0))
				if here != told:
					bad.append("Partie %d %s Platz %d: angezeigt %s, im Lager %s" % [n, kind, p, told, here])
				for island in now[p][1]:
					var old: Array = last.s[p][1].get(island, AGame.empty())
					var up := range(AGame.GOODS).map(func(i): return maxi(0, int(now[p][1][island][i]) - int(old[i])))
					if up != row.harbor.get(island, AGame.empty()):
						bad.append("Partie %d %s Platz %d Hafen %d: %s statt %s" % [n, kind, p, island, row.harbor, up])
				if AGame.total(row.lost) > 0:
					seen["lost"] = int(seen.get("lost", 0)) + 1
				if not row.harbor.is_empty():
					seen["harbor"] = int(seen.get("harbor", 0)) + 1
				# „Seit deinem Zug“: Buchung dieses Ereignisses = Änderung im Lager.
				recs[p].ledger.clear()
				recs[p].note(kind, d, g)
				if (kind in AGains.FREE and kind != "ship_arrived") or (kind == "player_trade" and p in [int(d.player), int(d.other)]):
					var sum := AGame.empty()
					var port := AGame.empty()
					for e in recs[p].ledger:
						for i in AGame.GOODS:
							# Zeile „Hafen“ (A-05): wartet noch im fremden Hafen, nicht im Lager.
							if e.why == "harbor":
								port[i] += int(e.plus[i])
							else:
								sum[i] += int(e.plus[i]) - int(e.minus[i])
					if sum != told:
						bad.append("Partie %d %s: Merkliste %s statt %s" % [n, kind, sum, told])
					var waits := AGame.empty()
					for island in row.harbor:
						for i in AGame.GOODS:
							waits[i] += int(row.harbor[island][i])
					if port != waits:
						bad.append("Partie %d %s: Merkliste Hafen %s statt %s" % [n, kind, port, waits])
			# Protokoll: die Zahlen der Zeile ergeben zusammen, was ankam.
			if kind in ["yield", "fleiss", "ship_arrived", "revealed"]:
				var want := 0
				for e in rows:
					want += AGame.total(e.stock)
				var got := 0
				for line in ALog.gain_lines(kind, rows, func(p): return "P" + "abcd"[p], self):
					if not line.begins_with("Wartet") and not line.begins_with("Lager voll"):
						for m in RegEx.create_from_string("\\d+").search_all(line):
							got += int(m.get_string())
				if got != want:
					bad.append("Partie %d %s: Protokoll %d statt %d" % [n, kind, got, want])
			if not rows.is_empty():
				seen[kind] = int(seen.get(kind, 0)) + 1
			last.s = now)
		var bot := ABot.new(40 + n)
		for i in 20000:
			if g.phase == AGame.Phase.GAME_OVER:
				break
			bot.step(g)
	eq(bad.slice(0, 3), [], "Archipel: Anzeige = Lager (%d Abweichungen)" % bad.size())
	for kind in ["yield", "fleiss", "revealed", "bank_trade", "crafted", "lost"]:
		check(int(seen.get(kind, 0)) > 0, "kam vor: %s (%s)" % [kind, seen])
	print("  Archipel geprüft: ", seen)


func test_production_shortage() -> void:
	var g = fresh(6)
	var hi := producing_hex(g)
	var h = g.board.hexes[hi]
	var r: int = Res.TERRAIN_RES[h.terrain]
	var vs := clean_vertices(g, hi)
	var a: int = vs[0]
	var b := -1
	for y in vs:
		if y != a and not g.board.vertices[a].neighbors.has(y):
			b = y
	g.buildings[a] = {"player": 0, "city": true}
	g.buildings[b] = {"player": 1, "city": true}
	# Bank hat nur 3: zwei Empfänger mit Bedarf 4 -> keiner bekommt etwas
	var take := Res.empty()
	take[r] = g.bank[r] - 3
	give(g, 2, take)
	g.phase = Game.Phase.ROLL
	g.roll(h.number)
	eq(g.players[0].res[r] + g.players[1].res[r], 0, "Engpass: niemand bekommt")
	# nur ein Empfänger, Bank hat 1 statt der verlangten 2: er bekommt den Rest
	g.buildings.erase(b)
	var take2 := Res.empty()
	take2[r] = g.bank[r] - 1
	give(g, 2, take2)
	g.phase = Game.Phase.ROLL
	g.roll(h.number)
	eq(g.players[0].res[r], 1, "einziger Empfänger bekommt den Rest der Bank")
	eq(g.bank[r], 0, "Bank leer")
	check(conserved(g), "Erhaltung")


# --- Die 7 ---------------------------------------------------------------------

func test_seven_discard_storm_steal() -> void:
	var g = fresh(7)
	g.active = SF
	give(g, HL, arr(7, 0, 0, 0, 0))    # Handelsliga: 7 Karten -> muss abwerfen (3)
	give(g, BV, arr(0, 7, 0, 0, 0))    # Bergvolk: 7 -> nein
	give(g, WL, arr(2, 2, 2, 2, 1))    # 9 -> 4
	give(g, SF, arr(0, 0, 0, 0, 11))   # Seefahrer (großer Laderaum): erst ab 11 Karten, aktiv: 5
	g.phase = Game.Phase.ROLL
	ok(g.roll(7), "7 würfeln")
	eq(g.phase, Game.Phase.DISCARD, "Abwerfen")
	eq(g.discard_queue, [SF, HL, WL], "Abwerfende: der Würfelnde zuerst, dann in Zugreihenfolge")
	eq(g.discard_needed.get(HL), 3, "Handelsliga wirft 3")
	eq(g.discard_needed.get(WL), 4, "9 Karten -> 4")
	eq(g.discard_needed.get(SF), 5, "Seefahrer: 11 Karten -> 5")
	eq(g.discard_limit(SF), 10, "Seefahrer behalten bis 10 Karten")
	eq(g.discarding_player(), SF, "zuerst der Würfelnde")
	ok(g.discard(SF, arr(0, 0, 0, 0, 5)), "Seefahrer wirft ab")
	no(g.discard(WL, arr(1, 1, 1, 1, 0)), "falscher Spieler")
	no(g.discard(HL, arr(2, 0, 0, 0, 0)), "zu wenig")
	no(g.discard(HL, arr(0, 3, 0, 0, 0)), "nicht vorhanden")
	no(g.end_turn(), "Zug beenden beim Abwerfen")
	ok(g.discard(HL, arr(3, 0, 0, 0, 0)), "Handelsliga wirft ab")
	eq(g.phase, Game.Phase.DISCARD, "noch einer")
	ok(g.discard(WL, arr(1, 1, 1, 1, 0)), "Waldläufer wirft ab")
	eq(g.phase, Game.Phase.MOVE_STORM, "Sturm versetzen")
	eq(Res.total(g.players[HL].res), 4, "Handelsliga hat 4")
	eq(Res.total(g.players[BV].res), 7, "Bergvolk behält 7")
	check(conserved(g), "Erhaltung nach Abwurf")
	# Sturm
	no(g.move_storm(g.storm_hex), "gleiches Feld")
	var sea := -1
	for i in g.board.hexes.size():
		if not g.board.hexes[i].land:
			sea = i
			break
	no(g.move_storm(sea), "Meerfeld")
	var target := producing_hex(g)
	var tv: Array = g.board.hexes[target].vertices
	g.buildings[tv[0]] = {"player": HL, "city": false}
	g.buildings[tv[2]] = {"player": WL, "city": false}
	g.buildings[tv[4]] = {"player": SF, "city": false}  # eigenes Gebäude: kein Ziel
	var evs: Array = []
	g.event.connect(func(k, d): evs.append([k, d]))
	var storm_from: int = g.storm_hex
	ok(g.move_storm(target), "Sturm versetzen")
	eq(g.storm_hex, target, "Sturm steht")
	var st_ev: Array = evs.filter(func(e): return e[0] == "storm")
	check(st_ev.size() == 1 and int(st_ev[0][1].from) == storm_from and int(st_ev[0][1].hex) == target, "Sturm-Ereignis nennt altes und neues Feld")
	eq(g.phase, Game.Phase.STEAL, "Ziel wählen")
	eq(g.steal_candidates.size(), 2, "zwei Kandidaten")
	check(not g.steal_candidates.has(SF), "nicht von sich selbst")
	no(g.steal(BV), "Bergvolk hat kein Gebäude dort")
	var sf_before := Res.total(g.players[SF].res)
	var wl_res: Array = g.players[WL].res.duplicate()
	var stolen := []
	g.event.connect(func(k, d): if k == "stolen": stolen.append(d))
	ok(g.steal(WL), "von Waldläufer ziehen")
	eq(stolen.size(), 1, "Ereignis gestohlen")
	if stolen.size() == 1:
		eq(stolen[0].cards.size(), 1, "Ereignis nennt die gezogene Karte (für offene Rohstoffe)")
		var r := int(stolen[0].cards[0])
		eq(g.players[WL].res[r], int(wl_res[r]) - 1, "genannte Karte fehlt dem Opfer")
	eq(Res.total(g.players[WL].res), 4, "Opfer -1")
	eq(Res.total(g.players[SF].res), sf_before + 1, "Dieb +1")
	eq(g.phase, Game.Phase.MAIN, "danach MAIN")
	check(conserved(g), "Erhaltung")


## K-05: Menschen (steal_pick) ziehen auch bei nur einem Gegner selbst; Computer wie bisher sofort.
func test_steal_pick() -> void:
	for human in [true, false]:
		var g = fresh(21)
		g.active = HL
		g.phase = Game.Phase.ROLL
		if human:
			g.steal_pick = [HL]
		ok(g.roll(7), "7 würfeln")
		# Ein Feld mit genau einem fremden Gebäude (mit Karten) suchen und dort bauen.
		var target := -1
		for hi in g.valid_storm_hexes():
			var v: int = g.board.hexes[hi].vertices[0]
			if v >= 0 and not g.buildings.has(v):
				target = hi
				break
		var vt: int = g.board.hexes[target].vertices[0]
		for v in g.board.hexes[target].vertices:
			g.buildings.erase(v)
		g.buildings[vt] = {"player": WL, "city": false}
		give(g, WL, arr(1, 1, 0, 0, 0))
		var before: int = Res.total(g.players[HL].res)
		ok(g.move_storm(target), "Sturm versetzen")
		if human:
			eq(g.phase, Game.Phase.STEAL, "Mensch: ein Gegner, trotzdem selbst ziehen")
			eq(g.steal_candidates, [WL], "der eine Gegner")
			eq(Res.total(g.players[HL].res), before, "noch nichts gezogen")
			ok(g.steal(WL), "ziehen")
		else:
			eq(g.phase, Game.Phase.MAIN, "Computer: sofort gezogen")
		eq(Res.total(g.players[HL].res), before + 1, "eine Karte gezogen")
		check(conserved(g), "Erhaltung")


## Klau-Minispiel: Die gewählte Position im Fächer verrät nichts. Gezogen wird über den gespeicherten Zufall der
## Partie, jede Position liefert jeden Rohstoff so oft, wie er in der Hand liegt (Chi-Quadrat), auch bei zwei Sorten,
## unabhängig von der vorigen Ziehung; Neuladen ändert das Ergebnis nicht.
func test_steal_random() -> void:
	check(game_method_args("steal") == 1, "steal nimmt nur das Opfer, keine Position im Fächer")
	var g = fresh(31)
	clear_hands(g)
	# Chi-Quadrat-Grenzen (p = 0,001) nach Freiheitsgraden.
	var limit := {1: 10.83, 2: 13.82, 3: 16.27, 4: 18.47}
	for hand in [arr(1, 1, 1, 1, 1), arr(2, 0, 0, 0, 2), arr(3, 0, 0, 1, 0), arr(0, 4, 2, 0, 0), arr(5, 0, 0, 0, 0)]:
		var n: int = Res.total(hand)
		var sorts: int = hand.filter(func(c): return c > 0).size()
		var per_pos: Array = []
		for k in n:
			per_pos.append(Res.empty())
		var pairs := {}
		var prev := -1
		for t in 600 * n:
			var r := _steal_once(g, hand)
			per_pos[t % n][r] += 1
			if prev >= 0:
				pairs[prev * 10 + r] = int(pairs.get(prev * 10 + r, 0)) + 1
			prev = r
		var worst := 0.0
		for k in n:
			var obs: Array = per_pos[k]
			var chi := 0.0
			for r in Res.COUNT:
				check(hand[r] > 0 or obs[r] == 0, "nur Karten aus der Hand")
				if hand[r] > 0:
					var e: float = 600.0 * hand[r] / n
					chi += pow(obs[r] - e, 2) / e
			worst = maxf(worst, chi)
			if sorts > 1:
				check(chi < limit[sorts - 1], "Hand %s, Position %d: Verteilung %s, Chi² %.2f" % [hand, k, obs, chi])
		# Folge: nach jedem Rohstoff kommt jeder andere so oft wie erwartet (kein Muster über die Runden).
		var total := 0
		for v in pairs.values():
			total += v
		var chi2 := 0.0
		for a in Res.COUNT:
			for b in Res.COUNT:
				if hand[a] > 0 and hand[b] > 0:
					var e2: float = float(total) * hand[a] * hand[b] / (n * n)
					chi2 += pow(int(pairs.get(a * 10 + b, 0)) - e2, 2) / e2
		var df := sorts * sorts - 1
		if sorts > 1:
			check(chi2 < 3.0 * df + 10.0, "Hand %s: Folge zweier Ziehungen unabhängig (Chi² %.2f)" % [hand, chi2])
		print("  Klau-Zufall Hand %s: schlechteste Position Chi² %.2f, Folge Chi² %.2f" % [hand, worst, chi2])
	# Neuladen: gleicher Zustand -> gleiche Karte, verrät also nichts Neues.
	for t in 20:
		var snap: Dictionary = g.snapshot()
		var r1 := _steal_once(g, arr(1, 1, 1, 1, 1))
		g.restore(snap)
		eq(_steal_once(g, arr(1, 1, 1, 1, 1)), r1, "nach Neuladen dieselbe Karte")


## Ein Diebstahl von Waldläufer (Hand hand) durch Seefahrer; gibt den gezogenen Rohstoff zurück.
func _steal_once(g, hand: Array) -> int:
	g.players[WL].res = hand.duplicate()
	g.players[SF].res = Res.empty()
	g.active = SF
	g.phase = Game.Phase.STEAL
	g.return_phase = Game.Phase.MAIN
	g.steal_candidates = [WL]
	ok(g.steal(WL), "ziehen")
	for r in Res.COUNT:
		if g.players[SF].res[r] == 1:
			return r
	return -1


func game_method_args(m: String) -> int:
	for d in Game.new().get_method_list():
		if d.name == m:
			return d.args.size()
	return -1


## K-05: Fächer der verdeckten Karten: wählen, ziehen (kurz animiert), dann picked.
func test_steal_fan() -> void:
	var F = load("res://scripts/ui/steal_fan.gd")
	var f = F.new()
	root.add_child(f)
	f.setup("bergvolk", Color.RED, "Bergvolk", 5)
	eq(f.count(), 5, "fünf Karten im Fächer")
	eq(f.index(), 2, "Mitte angehoben")
	f.handle(&"left")
	f.handle(&"left")
	f.handle(&"left")
	eq(f.index(), 0, "links am Rand bleibt stehen")
	var got := []
	f.picked.connect(func(i): got.append(i))
	var back := [0]
	f.cancelled.connect(func(): back[0] += 1)
	f.handle(&"back")
	eq(back[0], 0, "ein Gegner: B führt nicht zurück")
	f.handle(&"accept")
	check(f.busy(), "Karte wird gezogen")
	f.handle(&"right")
	eq(f.index(), 0, "während des Ziehens keine Eingabe")
	eq(got, [], "picked erst nach der Animation")
	var show = f.show_layer
	eq(show.reveal(0), -1.0, "umdrehen erst, wenn die Karte heraus ist")
	# Bis die Karte heraus ist (Animation von Hand weitergeschaltet).
	for i in 40:
		show._process(0.02)
	eq(got, [0], "picked nach dem Herausziehen")
	check(show.get_parent() == root, "Bühne wechselt an die Wurzel und spielt dort zu Ende")
	check(show.revealing(), "Karte wartet verdeckt auf ihren Rohstoff")
	var at: float = show.reveal(2)
	check(at > 0.5 and at < 2.5, "Karte dreht sich um und fliegt zur Hand (%.2f s)" % at)
	f.free()
	check(is_instance_valid(show), "nach dem Ziehen spielt die Bühne zu Ende, auch ohne Fenster")
	for i in 150:
		if is_instance_valid(show) and not show.is_queued_for_deletion():
			show._process(0.02)
	check(show.finished(), "Animation endet, Blur ist aus")
	show.free()
	# Größe: auf 1280×720 ganz, auf iPad-Pro-Flächen (quer 1280×960, hoch 1280×1707) ganz, am Handy quer (676×312) kleiner.
	var SS = load("res://scripts/ui/steal_show.gd")
	eq(SS.scale_for(Vector2(1280, 720)), 1.0, "Fächer: 1280×720 ganz")
	eq(SS.scale_for(Vector2(1280, 960)), 1.0, "Fächer: iPad quer ganz")
	eq(SS.scale_for(Vector2(1280, 1707)), 1.0, "Fächer: iPad hoch ganz")
	var small: float = SS.scale_for(Vector2(676, 312))
	check(small < 1.0 and small >= SS.MIN_SCALE, "Fächer: kleine Fläche schrumpft (%.2f)" % small)
	check(SS.STAGE.y * SS.scale_for(Vector2(844, 390)) + 116.0 <= 390.0 + 0.5 or SS.scale_for(Vector2(844, 390)) == SS.MIN_SCALE, "Fächer: Handy quer passt in die Höhe")
	# Mehrere Gegner: Hoch/Runter wechselt, die Karten werden neu ausgeteilt.
	var g = F.new()
	root.add_child(g)
	g.setup_victims([{"id": 1, "people": "bergvolk", "color": Color.RED, "name": "A", "cards": 3},
		{"id": 3, "people": "bergvolk", "color": Color.BLUE, "name": "B", "cards": 7}])
	eq(g.victim(), 1, "erster Gegner gewählt")
	g.handle(&"down")
	eq(g.victim(), 3, "Runter: nächster Gegner")
	eq(g.count(), 7, "seine sieben Karten")
	g.handle(&"down")
	eq(g.victim(), 1, "Runter am Ende: wieder der erste")
	var gs = g.show_layer
	g.free()
	check(not is_instance_valid(gs), "ohne Ziehen geht die Bühne mit dem Fenster")


## Bei einer 7 (und beim Wächter) muss der Sturm auf ein ANDERES Landfeld; vorher geht nichts anderes.
func test_storm_must_move() -> void:
	var g = fresh(21)
	g.active = HL
	g.phase = Game.Phase.ROLL
	ok(g.roll(7), "7 würfeln")
	eq(g.phase, Game.Phase.MOVE_STORM, "ohne Abwurf gleich Sturm versetzen")
	var old: int = g.storm_hex
	var targets: Array = g.valid_storm_hexes()
	check(not targets.has(old), "aktuelles Sturmfeld ist kein Ziel")
	eq(targets.size(), g.board.land_hexes().size() - 1, "alle anderen Landfelder sind Ziele")
	# Überspringen oder etwas anderes tun geht nicht.
	give(g, HL, arr(5, 5, 5, 5, 5))
	no(g.end_turn(), "Zug beenden statt Sturm versetzen")
	no(g.buy_dev(), "Karte kaufen statt Sturm versetzen")
	no(g.bank_trade(0, 1), "handeln statt Sturm versetzen")
	no(g.use_ability(), "Fähigkeit statt Sturm versetzen")
	no(g.move_storm(old), "gleiches Feld")
	eq(g.storm_hex, old, "Sturm bleibt, bis gültig versetzt")
	eq(g.phase, Game.Phase.MOVE_STORM, "weiter Sturm versetzen")
	ok(g.move_storm(targets[0]), "anderes Feld")
	check(g.storm_hex != old, "Sturm hat sich bewegt")
	# Zweite 7: das neue Feld ist jetzt gesperrt, das alte wieder frei.
	while g.phase == Game.Phase.STEAL:
		ok(g.steal(g.steal_candidates[0]), "ziehen")
	g.phase = Game.Phase.ROLL
	ok(g.roll(7), "nochmal 7")
	while g.phase == Game.Phase.DISCARD:
		var p: int = g.discarding_player()
		var take := Res.empty()
		var need: int = g.discard_needed[p]
		for r in Res.COUNT:
			var k: int = mini(need, g.players[p].res[r])
			take[r] = k
			need -= k
		ok(g.discard(p, take), "abwerfen")
	eq(g.phase, Game.Phase.MOVE_STORM, "wieder Sturm versetzen")
	var now: int = g.storm_hex
	no(g.move_storm(now), "auch beim zweiten Mal nicht dasselbe Feld")
	check(g.valid_storm_hexes().has(old), "früheres Feld ist wieder erlaubt")
	# Wächter: gleiche Regel.
	var g2 = fresh(22)
	g2.active = BV
	g2.phase = Game.Phase.MAIN
	g2.players[BV].dev_cards.append({"type": "guard", "turn": -1})
	ok(g2.play_dev("guard"), "Wächter ausspielen")
	eq(g2.phase, Game.Phase.MOVE_STORM, "Wächter: Sturm versetzen")
	no(g2.end_turn(), "Wächter: nicht überspringen")
	no(g2.move_storm(g2.storm_hex), "Wächter: nicht dasselbe Feld")
	# Bot und KI-Maske wählen nie das aktuelle Feld.
	var g3 = fresh(23)
	var codec = Codec.new(g3)
	var bot = Bot.new(5)
	var moves := 0
	for i in 30:
		g3.active = i % g3.players.size()
		g3.phase = Game.Phase.MOVE_STORM
		g3.return_phase = Game.Phase.MAIN
		var m: PackedByteArray = codec.mask(g3.active)
		check(m[codec.off_storm + g3.storm_hex] == 0, "KI-Maske sperrt das Sturmfeld")
		var before: int = g3.storm_hex
		if ok(bot.step(g3), "Bot versetzt den Sturm"):
			moves += 1
		check(g3.storm_hex != before, "Bot setzt den Sturm nie auf dasselbe Feld")
		while g3.phase == Game.Phase.STEAL:
			bot.step(g3)
	eq(moves, 30, "Bot hat jedes Mal versetzt")


## Regel aus SPEC.md, unabhängig vom Spielcode: höchstens so viele Karten behält man bei einer 7 ohne Abwurf.
const SEVEN_KEEP := {"handelsliga": 6, "seefahrerbund": 10}


## Lange Bot-Partien (alle Völker, alle Sitzplätze, mit Laden mitten im Abwurf): Bei jeder 7 hat
## jeder Spieler danach genau so viele Karten, wie die Regel verlangt – egal wer würfelt.
func test_seven_discard_long_sim() -> void:
	var sevens := 0
	var discards := 0
	var spared_by_people := 0
	var bad: Array = []
	var loads := 0
	for gi in 16:
		var peoples: Array = P4.duplicate()
		for k in gi % 4:
			peoples.push_back(peoples.pop_front())
		if gi >= 8:
			peoples.reverse()
		var g = Game.new()
		g.setup(cfg, peoples, 900 + gi)
		g.begin_start_roll()
		var bot = Bot.new(gi)
		var before: Array = []
		var seen_event := [false]
		var peoples_now: Array = peoples  # Lambdas sehen lokale Variablen nur als Kopie: nur verändern, nie neu zuweisen.
		var listener := func(kind, d):
			if kind == "seven":
				seen_event[0] = true
				for h in d.hands:
					var keep: int = SEVEN_KEEP.get(peoples_now[int(h.player)], 7)
					if int(h.limit) != keep or int(h.cards) != before[int(h.player)]:
						bad.append("Partie %d: Ereignis seven falsch %s" % [gi, str(h)])
		g.event.connect(listener)
		var steps := 0
		while g.phase != Game.Phase.GAME_OVER and steps < 8000:
			steps += 1
			if g.phase == Game.Phase.ROLL:
				before.clear()
				for pl in g.players:
					before.append(pl.card_count())
				seen_event[0] = false
				var r: Dictionary = g.roll()
				if not r.ok or int(g.last_roll[0]) + int(g.last_roll[1]) != 7:
					continue
				sevens += 1
				if not seen_event[0]:
					bad.append("Partie %d: 7 ohne Ereignis seven" % gi)
				# Jede zweite 7 mitten im Abwurf speichern und laden.
				if g.phase == Game.Phase.DISCARD and sevens % 2 == 0:
					var lr: Dictionary = SaveGame.from_dict(SaveGame.decode(SaveGame.encode(SaveGame.to_dict(g))), cfg)
					if lr.game == null:
						bad.append("Partie %d: Laden im Abwurf fehlgeschlagen" % gi)
						break
					g.event.disconnect(listener)
					g = lr.game
					g.event.connect(listener)
					loads += 1
				var guard := 0
				while g.phase == Game.Phase.DISCARD and guard < 10:
					guard += 1
					bot.step(g)
				if g.phase != Game.Phase.MOVE_STORM:
					bad.append("Partie %d: nach dem Abwurf Phase %d statt Sturm" % [gi, g.phase])
				for i in g.players.size():
					var keep: int = SEVEN_KEEP.get(g.players[i].people_id, 7)
					var n: int = before[i]
					var want: int = n - (n / 2 if n > keep else 0)
					if n > keep:
						discards += 1
					elif n > 7 or (n == 7 and keep == 7):
						spared_by_people += 1
					if g.players[i].card_count() != want:
						bad.append("Partie %d Zug %d: %s hatte %d, hat %d statt %d" % [gi, g.turn_number, g.players[i].people_id, n, g.players[i].card_count(), want])
				continue
			_save_drive(bot, g)
		check(conserved(g), "Partie %d: Erhaltung" % gi)
	eq(bad.slice(0, 5), [], "jede 7: Kartenzahl aller Spieler nach Regel (%d Fehler)" % bad.size())
	check(sevens > 100, "genug Siebenen geprüft (%d)" % sevens)
	check(discards > 20, "genug Abwürfe geprüft (%d)" % discards)
	check(loads > 10, "Laden im Abwurf geprüft (%d)" % loads)
	print("    7er: %d, Abwürfe: %d, verschont (7 Karten / Volksschwelle): %d" % [sevens, discards, spared_by_people])


## Protokoll bei der 7: je Spieler, wie viele Karten er abwirft oder ab wann er abwerfen müsste.
## Das Protokollband lässt stehende Zeilen stehen und sieht dabei aus wie ganz neu gebaut.
func test_log_keeps_rows() -> void:
	var hud = load("res://scripts/ui/hud.gd").new()
	root.add_child(hud)
	if hud._players_row == null:
		hud._ready()
	var look := func() -> Array:
		return hud._log.get_children().map(func(row):
			var c = row.get_child(0)
			if row.get_child_count() == 1:
				return [row.modulate.a, row.custom_minimum_size, c._cells.duplicate(true), c.shrink, c.lines]
			var l: Label = row.get_child(1)
			return [row.modulate.a, row.custom_minimum_size, c.texture, c.size_flags_vertical, l.text, l.autowrap_mode,
				l.max_lines_visible, l.custom_minimum_size, l.clip_text, l.get_theme_font_size("font_size")])
	var many: Array = range(4).map(func(p): return {"player": p, "amounts": [3, 12, 1, 2, 4]})
	var kept := 0
	var same := 0
	var steps := 0
	for k in 60:
		var before: Array = hud._log.get_children()
		var tally := {}
		match k % 7:
			2: tally = {"head": "Ertrag: ", "gains": many.slice(0, 1)}
			5: tally = {"head": "Ertrag: ", "gains": many}
		hud.add_log("Meldung %d %s" % [k, "mit viel Text ".repeat([0, 6, 1, 0, 40, 2][k % 6])], -1, k, "", tally)
		while not hud._log_pending.is_empty():
			hud._log_lines[0].shown_at = -100000
			hud._pump_log()
		kept += hud._log.get_children().filter(func(r): return r in before).size()
		var shown: Array = look.call()
		hud._log_made_for = []
		hud._render_log()
		steps += 1
		same += int(shown == look.call())
	eq(same, steps, "Protokollband: gleich wie ganz neu gebaut")
	check(kept > 20, "Protokollband: stehende Zeilen bleiben stehen (%d)" % kept)
	hud.clear_log()
	eq(hud._log.get_child_count(), 0, "Protokollband: leer nach clear_log")
	hud.free()


func test_seven_log_lines() -> void:
	var GS = load("res://scripts/game/game_screen.gd")
	var g = fresh(7)
	g.active = BV
	give(g, HL, arr(7, 0, 0, 0, 0))
	give(g, BV, arr(0, 7, 0, 0, 0))
	give(g, WL, arr(2, 2, 2, 2, 1))
	give(g, SF, arr(0, 0, 0, 0, 9))
	var hands: Array = []
	g.event.connect(func(kind, d):
		if kind == "seven":
			hands.append_array(d.hands))
	g.phase = Game.Phase.ROLL
	ok(g.roll(7), "7 würfeln")
	eq(hands.size(), 4, "alle Spieler im Ereignis")
	var lines: Array = hands.map(func(h): return GS.seven_line(str(g.players[int(h.player)].people_id), h))
	eq(lines, ["handelsliga: 7 Karten, wirft 3 ab.", "bergvolk: 7 Karten, wirft erst ab 8 ab.",
		"waldlaeufer: 9 Karten, wirft 4 ab.", "seefahrerbund: 9 Karten, wirft erst ab 11 ab."], "Protokollzeilen")
	eq(I18n.english("Seefahrerbund: 9 Karten, wirft erst ab 11 ab."), "Seafarers: 9 cards, only discards from 11 cards.", "englisch: verschont")
	eq(I18n.english("Bergvolk: 9 Karten, wirft 4 ab."), I18n.english("Bergvolk") + ": 9 cards, discards 4.", "englisch: wirft ab")
	eq(GS.seven_line("X", {"player": 0, "cards": 1, "limit": 7, "discard": 0}), "X: 1 Karte, wirft erst ab 8 ab.", "Einzahl")
	eq(GS.seven_line("X", {"player": 0, "cards": 4, "limit": 6, "discard": 0}), "X: 4 Karten, wirft schon ab 7 ab.", "früher abwerfen: schon")
	eq(I18n.english("Handelsliga: 4 Karten, wirft schon ab 7 ab."), I18n.english("Handelsliga") + ": 4 cards, already discards from 7 cards.", "englisch: schon")


func test_seven_single_victim_and_no_cards() -> void:
	var g = fresh(8)
	g.phase = Game.Phase.ROLL
	g.roll(7)
	eq(g.phase, Game.Phase.MOVE_STORM, "niemand muss abwerfen")
	var target := producing_hex(g)
	var tv: Array = g.board.hexes[target].vertices
	g.buildings[tv[0]] = {"player": 1, "city": false}
	g.buildings[tv[3]] = {"player": 2, "city": false}
	give(g, 1, arr(0, 0, 1, 0, 0))
	ok(g.move_storm(target), "Sturm")
	eq(g.phase, Game.Phase.MAIN, "einziges Ziel wird automatisch bestohlen")
	eq(g.players[0].res, arr(0, 0, 1, 0, 0), "Karte erhalten")
	eq(Res.total(g.players[1].res), 0, "Opfer leer")
	# keine Produktion bei 7
	var hi := producing_hex(g)
	eq(g.players[2].res, Res.empty(), "keine Produktion bei 7")
	check(hi >= 0, "")


# --- Bauen ---------------------------------------------------------------------

func test_distance_rule_and_road_connectivity() -> void:
	var g = fresh(10)
	var path := find_path(g, 3)
	var v: Array = path.vertices
	var e: Array = path.edges
	g.buildings[v[0]] = {"player": 0, "city": false}
	give(g, 0, arr(10, 10, 5, 5, 0))
	check(g.valid_road_spots(0).has(e[0]), "Straße an eigener Siedlung möglich")
	ok(g.build_road(e[0]), "Straße 1")
	no(g.build_road(e[0]), "doppelte Straße")
	no(g.build_road(e[2]), "unverbundene Straße")
	no(g.build_settlement(v[1]), "Abstandsregel (Nachbar)")
	no(g.build_settlement(v[0]), "besetzte Ecke")
	ok(g.build_road(e[1]), "Straße 2")
	ok(g.build_settlement(v[2]), "Siedlung im Abstand 2 am Netz")
	eq(g.buildings[v[2]].player, 0, "Siedlung steht")
	# unverbundene Ecke weit weg
	var avoid := {}
	block_around(g, avoid, v)
	var far := vertex_where(g, func(x): return not avoid.has(x) and g._distance_ok(x))
	no(g.build_settlement(far), "Siedlung ohne Straßenanschluss")
	check(not g.valid_settlement_spots(0).has(far), "nicht in valid_settlement_spots")
	eq(g.players[0].settlements_left, 4, "Vorrat")
	eq(g.players[0].roads_left, 13, "Straßenvorrat")
	check(conserved(g), "Erhaltung")


func test_road_blocked_by_opponent() -> void:
	var g = fresh(11)
	var path := find_path(g, 3)
	var v: Array = path.vertices
	var e: Array = path.edges
	g.roads[e[0]] = 0
	g.roads[e[1]] = 0          # Straße v0-v1-v2
	g.buildings[v[2]] = {"player": 1, "city": false}  # Gegner sitzt am Ende
	give(g, 0, arr(5, 5, 0, 0, 0))
	check(not g.valid_road_spots(0).has(e[2]), "nicht durch gegnerische Siedlung")
	no(g.build_road(e[2]), "Straße durch Gegner")
	# an der anderen Seite (v0) geht es weiter
	var side := -1
	for ei in g.board.vertices[v[1]].edges:
		if ei != e[0] and ei != e[1]:
			side = ei
	if side >= 0:
		ok(g.build_road(side), "Abzweig an freier Ecke")
	# eigene Siedlung blockiert nicht
	g.buildings[v[2]] = {"player": 0, "city": false}
	check(g.valid_road_spots(0).has(e[2]), "durch eigene Siedlung erlaubt")


func test_building_costs() -> void:
	var g = fresh(12)
	eq(g.cost_of(HL, "city"), arr(0, 0, 0, 2, 3), "Stadt normal")
	eq(g.cost_of(BV, "city"), arr(0, 0, 0, 2, 2), "Stadt Bergvolk")
	eq(g.cost_of(WL, "city"), arr(0, 0, 0, 2, 5), "Stadt Waldläufer")
	eq(g.cost_of(SF, "city"), arr(0, 0, 0, 2, 3), "Stadt Seefahrer")
	eq(g.cost_of(HL, "road"), arr(1, 1, 0, 0, 0), "Straße")
	eq(g.cost_of(HL, "dev"), arr(0, 0, 1, 1, 1), "Entwicklung")
	var coastal := vertex_where(g, func(x): return g.board.vertices[x].coastal)
	var inland := vertex_where(g, func(x): return not g.board.vertices[x].coastal)
	eq(g.cost_of(SF, "settlement", coastal), arr(1, 1, 1, 1, 0), "Seefahrer Küste")
	eq(g.cost_of(SF, "settlement", inland), arr(2, 1, 1, 1, 0), "Seefahrer Inland +1 Holz")
	eq(g.cost_of(HL, "settlement", inland), arr(1, 1, 1, 1, 0), "andere Inland normal")

	# Bergvolk baut Stadt mit 2 Erz

	for p in [BV, WL]:
		var vv := vertex_where(g, func(x): return g._distance_ok(x))
		g.buildings[vv] = {"player": p, "city": false}
	g.active = BV
	var bv_spot: int = g.valid_city_spots(BV)[0]
	give(g, BV, arr(0, 0, 0, 2, 2))
	ok(g.build_city(bv_spot), "Bergvolk-Stadt mit 2 Erz")
	eq(g.players[BV].res, Res.empty(), "bezahlt")
	eq(g.players[BV].cities_left, 3, "Stadtvorrat")
	eq(g.players[BV].settlements_left, 6, "Siedlung zurück in den Vorrat")
	eq(g.public_vp(BV), 2, "Stadt = 2 SP")
	no(g.build_city(bv_spot), "Stadt auf Stadt")
	g.active = WL
	var wl_spot: int = g.valid_city_spots(WL)[0]
	give(g, WL, arr(0, 0, 0, 2, 4))
	no(g.build_city(wl_spot), "Waldläufer braucht 5 Erz")
	give(g, WL, arr(0, 0, 0, 0, 1))
	ok(g.build_city(wl_spot), "Waldläufer-Stadt mit 5 Erz")


	# Seefahrer: Siedlung im Inland braucht 1 Holz extra
	g.active = SF
	var target := -1
	var via := -1
	for x in g.board.vertices.size():
		if g.board.vertices[x].coastal or not g._distance_ok(x):
			continue
		for ei in g.board.vertices[x].edges:
			var o: int = g.board.other_end(ei, x)
			if not g.buildings.has(o):
				target = x
				via = ei
				break
		if target >= 0:
			break
	g.roads[via] = SF
	give(g, SF, arr(1, 1, 1, 1, 0))
	check(not g.affordable_settlement_spots(SF).has(target), "Inland nicht bezahlbar")
	no(g.build_settlement(target), "Inland ohne Extra-Holz")
	give(g, SF, arr(1, 0, 0, 0, 0))
	check(g.affordable_settlement_spots(SF).has(target), "jetzt bezahlbar")
	ok(g.build_settlement(target), "Inland mit Extra-Holz")
	eq(g.players[SF].res, Res.empty(), "alles bezahlt")
	check(conserved(g), "Erhaltung")


func test_piece_limits() -> void:
	var g = fresh(13)
	var path := find_path(g, 2)
	g.buildings[path.vertices[0]] = {"player": 0, "city": false}
	give(g, 0, arr(5, 5, 5, 5, 6))
	g.players[0].roads_left = 0
	no(g.build_road(path.edges[0]), "keine Straßen übrig")
	g.players[0].cities_left = 0
	no(g.build_city(path.vertices[0]), "keine Städte übrig")
	g.players[0].roads_left = 5
	ok(g.build_road(path.edges[0]), "Straße")
	ok(g.build_road(path.edges[1]), "Straße 2")
	g.players[0].settlements_left = 0
	no(g.build_settlement(path.vertices[2]), "keine Siedlungen übrig")
	check(g.affordable_settlement_spots(0).is_empty(), "affordable_settlement_spots leer")


# --- Handel --------------------------------------------------------------------

func test_trade_rates() -> void:
	var g = fresh(14)
	for r in Res.COUNT:
		eq(g.trade_rate(HL, r), 3, "Handelsliga Bank")
		eq(g.trade_rate(BV, r), 6, "Bergvolk Bank")
		eq(g.trade_rate(WL, r), 4, "Waldläufer Bank")
		eq(g.trade_rate(SF, r), 4, "Seefahrer Bank")
	var generic := -1
	var specific := -1
	for h in g.board.harbors.size():
		if g.board.harbors[h].resource < 0 and generic < 0:
			generic = h
		if g.board.harbors[h].resource >= 0 and specific < 0:
			specific = h
	var gh = g.board.harbors[generic]
	var sh = g.board.harbors[specific]
	var sr: int = sh.resource
	# Bergvolk an 3:1-Hafen
	g.buildings[gh.vertices[0]] = {"player": BV, "city": false}
	for r in Res.COUNT:
		eq(g.trade_rate(BV, r), 3, "Bergvolk mit 3:1-Hafen")
	# Waldläufer an 2:1-Hafen
	g.buildings[sh.vertices[1]] = {"player": WL, "city": true}
	eq(g.trade_rate(WL, sr), 2, "2:1 für den Hafenrohstoff")
	eq(g.trade_rate(WL, (sr + 1) % 5), 4, "andere Rohstoffe 4:1")
	# Handelsliga am 2:1-Hafen nur per Straße: zählt nicht
	var road_edge := -1
	for ei in g.board.vertices[sh.vertices[0]].edges:
		if ei != sh.edge:
			road_edge = ei
	g.roads[road_edge] = HL
	eq(g.trade_rate(HL, sr), 3, "Straße allein reicht für andere nicht")
	# Seefahrer: Straße an einer Hafenecke reicht
	g.roads[road_edge] = SF
	eq(g.trade_rate(SF, sr), 2, "Seefahrer: Hafen per Straße")
	eq(g.trade_rate(SF, (sr + 1) % 5), 4, "Seefahrer andere Rohstoffe")
	check(g.has_harbor(SF, specific), "has_harbor per Straße")
	check(not g.has_harbor(HL, specific), "has_harbor ohne Gebäude")


func test_bank_trade() -> void:
	var g = fresh(15)
	g.active = WL
	give(g, WL, arr(4, 0, 0, 0, 0))
	no(g.bank_trade(0, 0), "gleicher Rohstoff")
	no(g.bank_trade(1, 0), "nicht vorhanden")
	ok(g.bank_trade(0, 4), "4 Holz gegen 1 Erz")
	eq(g.players[WL].res, arr(0, 0, 0, 0, 1), "Tausch")
	g.active = HL
	give(g, HL, arr(0, 3, 0, 0, 0))
	ok(g.bank_trade(1, 2), "Handelsliga 3:1")
	eq(g.players[HL].res, arr(0, 0, 1, 0, 0), "Handelsliga hat Wolle")
	g.active = BV
	give(g, BV, arr(4, 0, 0, 0, 0))
	give(g, BV, arr(1, 0, 0, 0, 0))
	no(g.bank_trade(0, 1), "Bergvolk braucht 6")
	give(g, BV, arr(1, 0, 0, 0, 0))
	ok(g.bank_trade(0, 1), "Bergvolk 6:1")
	# Bank leer
	var g2 = fresh(15)
	give(g2, 1, arr(0, 0, 0, 0, 19))
	give(g2, 0, arr(0, 0, 0, 3, 0))
	no(g2.bank_trade(3, 4), "Bank hat kein Erz")
	check(conserved(g) and conserved(g2), "Erhaltung")


## Rückgängig: Bauen und Bankhandel lassen sich im eigenen Zug Schritt für Schritt zurücknehmen; der Zustand
## (Spielstand-Hash inkl. Zufallsgenerator) ist danach exakt wie vorher.
func test_undo() -> void:
	var g = fresh(23)
	g.undo_enabled = true
	var path := find_path(g, 4)
	g.buildings[path.vertices[0]] = {"player": 0, "city": false}
	g.players[0].settlements_left -= 1
	give(g, 0, arr(8, 5, 3, 5, 4))
	var events: Array = []
	g.event.connect(func(k, d): events.append([k, d]))
	check(not g.can_undo(), "am Anfang nichts zurückzunehmen")
	no(g.undo(), "undo ohne Aktion")
	var hashes: Array = [SaveGame.state_hash(g)]
	ok(g.build_road(path.edges[0]), "Straße")
	eq(g.undo_kind(), "road", "Straße zurücknehmbar")
	hashes.append(SaveGame.state_hash(g))
	ok(g.build_road(path.edges[1]), "zweite Straße")
	hashes.append(SaveGame.state_hash(g))
	ok(g.build_settlement(path.vertices[2]), "Siedlung")
	eq(g.undo_kind(), "settlement", "Siedlung zurücknehmbar")
	hashes.append(SaveGame.state_hash(g))
	ok(g.build_city(path.vertices[2]), "Stadt")
	hashes.append(SaveGame.state_hash(g))
	ok(g.bank_trade(0, 4), "Bankhandel")
	eq(g.undo_kind(), "bank_trade", "Bankhandel zurücknehmbar")
	eq(g.undo_stack.size(), 5, "fünf Schritte")
	for i in 5:
		ok(g.undo(), "Schritt %d zurück" % (5 - i))
		eq(SaveGame.state_hash(g), hashes[4 - i], "Zustand exakt wie vor Schritt %d" % (5 - i))
	check(not g.can_undo(), "Stapel leer")
	check(conserved(g), "Erhaltung nach Rückgängig")
	eq(events[-1][0], "undo", "Ereignis undo")
	eq(events[-1][1].kind, "road", "zuletzt die erste Straße")
	# Wieder bauen nach Rückgängig geht normal.
	ok(g.build_road(path.edges[0]), "erneut bauen")
	check(g.can_undo(), "erneut zurücknehmbar")
	# Ohne undo_enabled (Simulation, Bots): keine Schnappschüsse.
	var g2 = fresh(23)
	give(g2, 0, arr(1, 1, 0, 0, 0))
	g2.buildings[path.vertices[0]] = {"player": 0, "city": false}
	ok(g2.build_road(path.edges[0]), "Straße ohne Rückgängig")
	check(not g2.can_undo() and g2.undo_stack.is_empty(), "ohne undo_enabled kein Stapel")


## Rückgängig endet, sobald etwas aufgedeckt wird: Karte ziehen, Würfeln/Zugwechsel, Spielerhandel, Titelwechsel;
## fremde Züge lassen sich nicht zurücknehmen.
func test_undo_blocked() -> void:
	var g = fresh(23)
	g.undo_enabled = true
	var path := find_path(g, 6)
	g.buildings[path.vertices[0]] = {"player": 0, "city": false}
	give(g, 0, arr(8, 8, 4, 4, 4))
	ok(g.build_road(path.edges[0]), "Straße")
	ok(g.buy_dev(), "Karte kaufen")
	check(not g.can_undo(), "nach dem Kartenziehen nichts mehr zurück")
	ok(g.build_road(path.edges[1]), "Straße nach Karte")
	check(g.can_undo(), "neue Aktion wieder zurücknehmbar")
	give(g, 1, arr(0, 0, 1, 0, 0))
	ok(g.propose_trade(1, arr(1, 0, 0, 0, 0), arr(0, 0, 1, 0, 0)), "Angebot")
	check(not g.can_undo(), "Spielerhandel sperrt Rückgängig")
	ok(g.respond_trade(false), "abgelehnt")
	# Titel: die 5. Straße bringt den Längsten Handelsweg -> nicht zurücknehmbar.
	ok(g.build_road(path.edges[2]), "3. Straße")
	ok(g.build_road(path.edges[3]), "4. Straße")
	check(g.can_undo(), "4. Straße zurücknehmbar")
	ok(g.build_road(path.edges[4]), "5. Straße")
	eq(g.longest_road_holder, 0, "Titel vergeben")
	check(not g.can_undo(), "Titelvergabe sperrt Rückgängig")
	ok(g.build_road(path.edges[5]), "6. Straße")
	check(g.can_undo(), "danach wieder")
	g.undo_stack[-1].player = 1
	check(not g.can_undo(), "fremde Aktion nicht zurücknehmbar")
	g.undo_stack[-1].player = 0
	ok(g.end_turn(), "Zug beenden")
	check(g.undo_stack.is_empty(), "Zugwechsel leert den Stapel")


## Testhilfen der Testpartie: Rohstoffe nur aus der Bank, Sieg beendet die Partie.
func test_debug_helpers() -> void:
	var g = fresh(15)
	give(g, 1, arr(0, 0, 0, 0, 18))
	ok(g.debug_give(0, 3), "+3 von jedem Rohstoff")
	eq(g.players[0].res, arr(3, 3, 3, 3, 1), "Bank gibt nur, was sie hat")
	check(conserved(g), "Erhaltung bei der Testhilfe")
	ok(g.debug_win(2), "Sieg auslösen")
	eq(g.phase, Game.Phase.GAME_OVER, "Partie vorbei")
	eq(g.winner, 2, "gewählter Sieger")
	no(g.debug_win(1), "nach Spielende kein zweiter Sieg")
	no(g.debug_give(0, 1), "nach Spielende keine Rohstoffe")


## Randfälle des Handels (rand_handel): Schenken, zurückziehen, alte Antworten, verdeckte Hände, Bank, Klau.
func test_trade_edge_cases() -> void:
	var g = fresh(17)
	give(g, 0, arr(2, 0, 0, 0, 0))
	give(g, 1, arr(0, 0, 0, 0, 1))
	# Verschenken (nur geben) und Betteln (nur wünschen) sind kein Handel.
	no(g.propose_trade(1, arr(1), Res.empty()), "schenken geht nicht")
	no(g.propose_trade(1, Res.empty(), arr(0, 0, 0, 0, 1)), "betteln geht nicht")
	no(g.propose_trade(1, arr(0, 0, 0, 0, 1), arr(0, 0, 0, 0, 1)), "Karten, die man nicht hat, bietet man nicht an")
	eq(g.phase, Game.Phase.MAIN, "kein Angebot offen")
	# Zurückziehen: jederzeit, auch wenn der Gefragte schweigt; danach gilt keine Antwort mehr.
	ok(g.propose_trade(1, arr(1), arr(0, 0, 0, 0, 1)), "Angebot")
	var first := int(g.pending_trade.n)
	no(g.end_turn(), "Zugende erst nach dem Angebot")
	var seen := []
	g.event.connect(func(k, _d): seen.append(k))
	ok(g.cancel_trade(), "Anbieter zieht zurück")
	check(seen.has("trade_withdrawn"), "Ereignis fürs Protokoll")
	eq(g.phase, Game.Phase.MAIN, "wieder im Zug")
	no(g.respond_trade(true), "zurückgezogen: Annahme geht ins Leere")
	no(g.cancel_trade(), "zweimal zurückziehen geht nicht")
	eq([g.players[0].res, g.players[1].res], [arr(2), arr(0, 0, 0, 0, 1)], "nichts getauscht")
	# Neues Angebot an denselben: Ein Ja mit der Nummer des alten gilt nicht (online: Ja kam zu spät).
	ok(g.propose_trade(1, arr(2), arr(0, 0, 0, 0, 1)), "neues, anderes Angebot")
	check(int(g.pending_trade.n) != first, "neue Nummer")
	no(g.respond_trade(true, "", first), "Ja zum alten Angebot gilt nicht")
	eq(g.phase, Game.Phase.TRADE_PENDING, "das neue Angebot bleibt offen")
	ok(g.respond_trade(false, "", int(g.pending_trade.n)), "Antwort zum richtigen Angebot")
	# Wer zuerst antwortet, entscheidet; eine zweite Antwort findet kein Angebot mehr.
	ok(g.propose_trade(1, arr(1), arr(0, 0, 0, 0, 1)), "Angebot 3")
	ok(g.respond_trade(true), "angenommen")
	no(g.respond_trade(true), "zweites Ja: kein Angebot mehr")
	eq([g.players[0].res, g.players[1].res], [arr(1, 0, 0, 0, 1), arr(1)], "genau einmal getauscht")
	check(conserved(g), "Erhaltung nach dem Handel")
	# Verdeckte Rohstoffe: Angebot auch an wen nicht zahlen kann; er lehnt nur ab, ohne Grund.
	no(g.propose_trade(2, arr(1), arr(0, 0, 0, 0, 1)), "offen: kein Angebot an Habenichts")
	g.hidden_hands = true
	ok(g.propose_trade(2, arr(1), arr(0, 0, 0, 0, 1)), "verdeckt: Angebot geht raus")
	check(not g.trade_target_can_pay(), "der Gefragte sieht: kann nicht zahlen")
	no(g.respond_trade(true), "Annahme ohne Deckung scheitert")
	eq(g.players[2].res, Res.empty(), "nichts verschoben")
	g.hidden_hands = false
	var b := Bot.new(3)
	g.hidden_hands = true
	give(g, 2, arr(0, 1, 0, 0, 0))
	ok(g.propose_trade(2, arr(1), arr(0, 0, 0, 0, 1)), "Angebot an einen Computer ohne Erz")
	check(not b._accept_trade(g), "Computer lehnt ab")
	eq(b.last_reason, "", "Begründung verrät nichts über die Hand")
	ok(g.respond_trade(false, b.last_reason), "abgelehnt")
	g.hidden_hands = false
	check(conserved(g), "Erhaltung mit verdeckten Händen")
	# Bank und Hafen: nie mehr abgeben als vorhanden, nie aus leerer Bank.
	clear_hands(g)
	give(g, 0, arr(3))
	var rate: int = g.trade_rate(0, 0)
	if rate > 3:
		no(g.bank_trade(0, 1), "zu wenig für die Bank")
	var stock: int = g.bank[1]
	g.bank[1] = 0
	give(g, 0, arr(5))
	no(g.bank_trade(0, 1), "Bank ohne Lehm")
	g.bank[1] = stock
	no(g.bank_trade(0, 0), "gleicher Rohstoff")
	ok(g.bank_trade(0, 1), "Bankhandel")
	check(conserved(g), "Erhaltung nach dem Bankhandel")
	# Klau: nur von Spielern mit Karten, genau eine Karte, eine zweite Wahl geht ins Leere.
	clear_hands(g)
	give(g, 1, arr(0, 0, 1, 0, 0))
	g.phase = Game.Phase.STEAL
	g.return_phase = Game.Phase.MAIN
	g.steal_candidates = [1]
	no(g.steal(2), "von Unbeteiligten nicht")
	ok(g.steal(1), "ziehen")
	no(g.steal(1), "zweites Ziehen (Doppelklick) geht ins Leere")
	eq([g.players[0].res, g.players[1].res], [arr(0, 0, 1, 0, 0), Res.empty()], "genau eine Karte")
	check(conserved(g), "Erhaltung nach dem Klau")


func test_player_trade() -> void:
	var g = fresh(16)
	give(g, 0, arr(2, 0, 0, 0, 0))
	give(g, 1, arr(0, 0, 0, 0, 1))
	no(g.propose_trade(0, arr(1), arr(0, 0, 0, 0, 1)), "mit sich selbst")
	no(g.propose_trade(1, arr(3), arr(0, 0, 0, 0, 1)), "mehr geben als vorhanden")
	no(g.propose_trade(1, Res.empty(), arr(0, 0, 0, 0, 1)), "nichts geben")
	no(g.propose_trade(1, arr(1), Res.empty()), "nichts wollen")
	no(g.propose_trade(1, arr(-1, 0, 0, 0, 2), arr(0, 0, 0, 0, 1)), "negative Mengen")
	no(g.propose_trade(1, arr(1), arr(0, 0, 0, -1, 2)), "negative Wunschmengen")
	ok(g.propose_trade(1, arr(1), arr(0, 0, 0, 0, 1)), "Angebot")
	eq(g.phase, Game.Phase.TRADE_PENDING, "wartet")
	check(g.trade_target_can_pay(), "Empfänger kann zahlen")
	no(g.end_turn(), "Zugende während Angebot")
	no(g.build_road(0), "Bauen während Angebot")
	ok(g.respond_trade(false), "ablehnen")
	eq(g.phase, Game.Phase.MAIN, "zurück in MAIN")
	eq(g.players[0].res, arr(2), "abgelehnt: unverändert")
	ok(g.propose_trade(1, arr(1), arr(0, 0, 0, 0, 1)), "Angebot 2")
	ok(g.respond_trade(true), "annehmen")
	eq(g.players[0].res, arr(1, 0, 0, 0, 1), "Anbieter")
	eq(g.players[1].res, arr(1, 0, 0, 0, 0), "Empfänger")
	# Angebote gehen nur an Mitspieler, die den Wunsch bezahlen können.
	no(g.propose_trade(2, arr(1), arr(0, 0, 0, 0, 1)), "kein Angebot an Habenichts")
	eq(g.phase, Game.Phase.MAIN, "bleibt in MAIN")
	eq(g.trade_partners(arr(0, 0, 0, 0, 1)), [], "niemand kann Erz zahlen")
	eq(g.trade_partners(arr(1)), [1], "nur Spieler 1 hat Holz")
	# Wird der Empfänger nach dem Angebot zahlungsunfähig, scheitert die Annahme trotzdem sauber.
	ok(g.propose_trade(1, arr(0, 0, 0, 0, 1), arr(1)), "Angebot an Spieler 1")
	g.players[1].res[0] = 0
	check(not g.trade_target_can_pay(), "kann nicht mehr zahlen")
	no(g.respond_trade(true), "Annahme ohne Deckung")
	eq(g.phase, Game.Phase.MAIN, "MAIN nach gescheiterter Annahme")
	eq(g.players[0].res, arr(1, 0, 0, 0, 1), "unverändert")
	g.players[1].res[0] = 1
	no(g.respond_trade(true), "kein offenes Angebot")
	check(conserved(g), "Erhaltung")


# --- Entwicklungskarten ----------------------------------------------------------

func test_dev_buy_and_timing() -> void:
	var g = fresh(17)
	var deck_size: int = g.dev_deck.size()
	eq(deck_size, 25, "Stapelgröße")
	no(g.buy_dev(), "ohne Rohstoffe")
	give(g, 0, arr(0, 0, 1, 1, 1))
	g.dev_deck[g.dev_deck.size() - 1] = "discovery"
	ok(g.buy_dev(), "kaufen")
	eq(g.dev_deck.size(), deck_size - 1, "Stapel -1")
	eq(g.players[0].dev_cards.size(), 1, "Karte auf der Hand")
	eq(g.players[0].res, Res.empty(), "bezahlt")
	eq(g.playable_dev_types(0), [], "nicht im Kaufzug spielbar")
	no(g.play_dev("discovery", {"res": [0, 1]}), "im Kaufzug")
	# Nächster eigener Zug
	for k in 4:
		g.end_turn()
		g.roll(6 if k % 2 == 0 else 8)
	eq(g.active, 0, "wieder Spieler 0")
	eq(g.playable_dev_types(0), ["discovery"], "jetzt spielbar")
	g.phase = Game.Phase.ROLL
	eq(g.playable_dev_types(0), [], "nicht vor dem Würfeln")
	g.phase = Game.Phase.MAIN
	g.players[1].dev_cards.append({"type": "discovery", "turn": 0})
	eq(g.playable_dev_types(1), [], "nicht für andere Spieler")
	g.players[1].dev_cards.pop_back()
	# max 1 pro Zug
	g.players[0].dev_cards.append({"type": "monopoly", "turn": 0})
	ok(g.play_dev("discovery", {"res": [0, 1]}), "Fund")
	eq(g.playable_dev_types(0), [], "zweite Karte im selben Zug nicht")
	no(g.play_dev("monopoly", {"res": 0}), "zweite Karte")
	# leerer Stapel
	g.dev_deck.clear()
	give(g, 0, arr(0, 0, 1, 1, 1))
	no(g.buy_dev(), "leerer Stapel")
	check(conserved(g), "Erhaltung")


func test_dev_guard() -> void:
	var g = fresh(18)
	g.players[0].dev_cards.append({"type": "guard", "turn": 0})
	var target := producing_hex(g)
	var tv: Array = g.board.hexes[target].vertices
	g.buildings[tv[0]] = {"player": 2, "city": false}
	give(g, 2, arr(0, 1, 0, 0, 0))
	ok(g.play_dev("guard"), "Wächter")
	eq(g.phase, Game.Phase.MOVE_STORM, "Sturm versetzen")
	eq(g.players[0].played_guards, 1, "gezählt")
	eq(g.players[0].dev_cards.size(), 0, "Karte weg")
	ok(g.move_storm(target), "Sturm")
	eq(g.phase, Game.Phase.MAIN, "zurück in MAIN")
	eq(g.players[0].res, arr(0, 1, 0, 0, 0), "1 Karte gezogen")
	check(conserved(g), "Erhaltung")


func test_dev_road_building() -> void:
	var g = fresh(19)
	var path := find_path(g, 3)
	g.buildings[path.vertices[0]] = {"player": 0, "city": false}
	g.players[0].dev_cards.append({"type": "road_building", "turn": 0})
	ok(g.play_dev("road_building"), "Wegebau")
	eq(g.phase, Game.Phase.ROAD_BUILDING, "Gratis-Straßen")
	no(g.build_free_road(path.edges[2]), "unverbunden")
	ok(g.build_free_road(path.edges[0]), "Straße 1")
	eq(g.phase, Game.Phase.ROAD_BUILDING, "noch eine")
	ok(g.build_free_road(path.edges[1]), "Straße 2")
	eq(g.phase, Game.Phase.MAIN, "fertig")
	eq(g.players[0].res, Res.empty(), "kostenlos")
	eq(g.players[0].roads_left, 13, "Vorrat")
	# Wegebau ohne mögliche Straße
	var g2 = fresh(19)
	g2.players[0].dev_cards.append({"type": "road_building", "turn": 0})
	no(g2.play_dev("road_building"), "ohne Anschluss")
	eq(g2.players[0].dev_cards.size(), 1, "Karte bleibt")
	# Abbrechen
	var g3 = fresh(19)
	g3.buildings[path.vertices[0]] = {"player": 0, "city": false}
	g3.players[0].dev_cards.append({"type": "road_building", "turn": 0})
	g3.play_dev("road_building")
	ok(g3.build_free_road(path.edges[0]), "eine Straße")
	ok(g3.finish_free_roads(), "abbrechen")
	eq(g3.phase, Game.Phase.MAIN, "MAIN")


func test_dev_discovery() -> void:
	var g = fresh(20)
	g.players[0].dev_cards.append({"type": "discovery", "turn": 0})
	no(g.play_dev("discovery", {"res": [1]}), "nur ein Rohstoff")
	ok(g.play_dev("discovery", {"res": [4, 4]}), "2 Erz")
	eq(g.players[0].res, arr(0, 0, 0, 0, 2), "2 Erz erhalten")
	var g2 = fresh(20)
	give(g2, 1, arr(0, 0, 0, 0, 18))
	g2.players[0].dev_cards.append({"type": "discovery", "turn": 0})
	no(g2.play_dev("discovery", {"res": [4, 4]}), "Bank hat nur 1 Erz")
	eq(g2.players[0].dev_cards.size(), 1, "Karte bleibt")
	check(conserved(g) and conserved(g2), "Erhaltung")


func test_dev_monopoly() -> void:
	var g = fresh(21)
	give(g, 1, arr(0, 0, 3, 0, 1))
	give(g, 2, arr(0, 0, 2, 0, 0))
	give(g, 0, arr(0, 0, 1, 0, 0))
	g.players[0].dev_cards.append({"type": "monopoly", "turn": 0})
	no(g.play_dev("monopoly", {}), "ohne Rohstoff")
	ok(g.play_dev("monopoly", {"res": Res.WOOL}), "Monopol Wolle")
	eq(g.players[0].res[Res.WOOL], 6, "alle Wolle")
	eq(g.players[1].res, arr(0, 0, 0, 0, 1), "Spieler 1 abgegeben")
	eq(g.players[2].res[Res.WOOL], 0, "Spieler 2 abgegeben")
	check(conserved(g), "Erhaltung")


func test_dev_victory_point() -> void:
	var g = fresh(22)
	g.players[0].dev_cards.append({"type": "victory_point", "turn": 0})
	eq(g.playable_dev_types(0), [], "Siegpunkt wird nicht ausgespielt")
	no(g.play_dev("victory_point"), "Siegpunkt spielen")
	eq(g.total_vp(0), 1, "zählt verdeckt")
	eq(g.public_vp(0), 0, "nicht öffentlich")


# --- Sonderpunkte ----------------------------------------------------------------

func test_longest_road() -> void:
	var g = fresh(23)
	var path0 := find_path(g, 5)
	var avoid := {}
	block_around(g, avoid, path0.vertices)
	for i in 4:
		g.roads[path0.edges[i]] = 0
	eq(g.road_length(0), 4, "Länge 4")
	give(g, 0, arr(1, 1, 0, 0, 0))
	ok(g.build_road(path0.edges[4]), "5. Straße")
	eq(g.road_length(0), 5, "Länge 5")
	eq(g.longest_road_holder, 0, "Längster Handelsweg ab 5")
	eq(g.public_vp(0), 2, "2 Punkte")
	# Gleichstand: Halter behält
	var path1 := find_path(g, 7, avoid)
	if not check(not path1.is_empty(), "zweiter Pfad"):
		return
	for i in 4:
		g.roads[path1.edges[i]] = 1
	g.active = 1
	give(g, 1, arr(3, 3, 0, 0, 0))
	ok(g.build_road(path1.edges[4]), "Spieler 1: 5. Straße")
	eq(g.longest_road_holder, 0, "Gleichstand: Halter behält")
	ok(g.build_road(path1.edges[5]), "Spieler 1: 6. Straße")
	eq(g.longest_road_holder, 1, "länger: Wechsel")
	eq(g.public_vp(0), 0, "Spieler 0 verliert Punkte")
	# Zyklus/Verzweigung zählt nicht doppelt: Länge bleibt Pfadlänge
	eq(g.road_length(1), 6, "Länge 6")
	# Unterbrechung durch gegnerische Siedlung an einer inneren Ecke (Index 2..4)
	var mid := -1
	var spur := -1
	var mid_i := -1
	for i in [3, 2, 4]:
		var cand: int = path1.vertices[i]
		for ei in g.board.vertices[cand].edges:
			if not path1.edges.has(ei) and not g.roads.has(ei):
				mid = cand
				spur = ei
				mid_i = i
		if mid >= 0:
			break
	if not check(mid >= 0, "Abzweig an einer inneren Ecke"):
		return
	g.active = 2
	g.roads[spur] = 2
	check(g._distance_ok(mid), "Ecke frei")
	give(g, 2, arr(1, 1, 1, 1, 0))
	ok(g.build_settlement(mid), "Spieler 2 setzt Siedlung in den Weg")
	eq(g.road_length(1), maxi(mid_i, 6 - mid_i), "unterbrochen")
	eq(g.longest_road_holder, 0, "Spieler 0 (5) übernimmt wieder")
	# Spieler 0 verliert seine 5er-Straße ebenfalls -> niemand
	g.roads.erase(path0.edges[2])
	g._update_longest_road()
	eq(g.longest_road_holder, -1, "niemand mehr >= 5")
	check(conserved(g), "Erhaltung")


func test_largest_army() -> void:
	var g = fresh(24)
	var far := producing_hex(g)
	var alt := -1
	for hi in g.board.land_hexes():
		if hi != far and hi != g.storm_hex:
			alt = hi
	var play_guard = func(p: int) -> void:
		g.active = p
		g.phase = Game.Phase.MAIN
		g.players[p].dev_played_this_turn = false
		g.players[p].dev_cards.append({"type": "guard", "turn": 0})
		ok(g.play_dev("guard"), "Wächter von %d" % p)
		g.move_storm(far if g.storm_hex != far else alt)
	g.players[0].played_guards = 1
	play_guard.call(0)
	eq(g.largest_army_holder, -1, "2 Wächter reichen nicht")
	play_guard.call(0)
	eq(g.largest_army_holder, 0, "3 Wächter")
	eq(g.public_vp(0), 2, "2 Punkte")
	g.players[1].played_guards = 2
	play_guard.call(1)
	eq(g.largest_army_holder, 0, "Gleichstand: Halter behält")
	play_guard.call(1)
	eq(g.largest_army_holder, 1, "mehr: Wechsel")
	eq(g.public_vp(0), 0, "Punkte weg")
	eq(g.public_vp(1), 2, "Punkte neu")


## Siegziel je Brettgröße (balance.json, Presets): Normal 10, Groß 15, Sehr groß 20. Spielstand und
## Online-Zustand tragen das Ziel; Stände vor Version 4 spielen auf 10.
func test_win_points_by_board() -> void:
	var want := {"standard": 10, "gross": 15, "riesig": 20}
	for b in want:
		var c: Dictionary = Game.load_config("res://data/balance.json", b)
		eq(int(c.get("win_points", 0)), want[b], "Ziel auf %s" % b)
		check(not c.board.has("win_points"), "%s: Ziel nicht im Brett" % b)
	var big: Dictionary = Game.load_config("res://data/balance.json", "gross")
	var g = Game.new()
	g.setup(big, P4, 3, 0)
	g.setup_step = g.setup_order.size()
	g.active = 0
	g.turn_number = 1
	g.phase = Game.Phase.MAIN
	var d: Dictionary = SaveGame.to_dict(g)
	eq(int(d.win_points), 15, "Spielstand trägt das Ziel")
	var back: Dictionary = SaveGame.from_dict(d, big)
	eq(int(back.game.cfg.win_points), 15, "Ziel nach dem Laden")
	# Alter Stand (Version 3, ohne Ziel) auf großem Brett: weiter auf 10.
	var old := d.duplicate(true)
	old.erase("win_points")
	old.version = 3
	var r: Dictionary = SaveGame.from_dict(old, big)
	eq(int(r.game.cfg.win_points), 10, "alter Spielstand: Ziel 10")
	eq(int(big.win_points), 15, "geladene Konfiguration bleibt unverändert")
	# In der Lobby eingestelltes Ziel (Optionen der Partie, game_screen.start): gilt und wird gespeichert.
	var set7: Dictionary = SaveGame.with_win_points(big, {"board": "gross", "win_points": 7})
	eq(int(set7.win_points), 7, "Ziel aus der Lobby")
	var g7 = Game.new()
	g7.setup(set7, P4, 3, 0)
	eq(int(SaveGame.to_dict(g7).win_points), 7, "Spielstand trägt das eingestellte Ziel")
	eq(int(SaveGame.with_win_points(big, {"board": "gross"}).win_points), 15, "ohne Einstellung: Vorgabe")
	# Sieg erst mit 15: Stadt bringt 14 -> 15.
	var g2 = Game.new()
	g2.setup(big, P4, 4, 0)
	g2.setup_step = g2.setup_order.size()
	g2.active = 0
	g2.turn_number = 1
	g2.phase = Game.Phase.MAIN
	var v := vertex_where(g2, func(x): return g2._distance_ok(x))
	g2.buildings[v] = {"player": 0, "city": false}
	for k in 9:
		g2.players[0].dev_cards.append({"type": "victory_point", "turn": 0})
	eq(g2.total_vp(0), 10, "10 Punkte auf großem Brett")
	ok(g2.end_turn(), "Zugende mit 10 Punkten")
	eq(g2.winner, -1, "10 Punkte reichen auf Groß nicht")
	g2.active = 0
	g2.phase = Game.Phase.MAIN
	for k in 4:
		g2.players[0].dev_cards.append({"type": "victory_point", "turn": 0})
	give(g2, 0, arr(0, 0, 0, 3, 3))
	ok(g2.build_city(v), "Stadt -> 15")
	eq(g2.winner, 0, "15 Punkte gewinnen auf Groß")
	eq(rules_page_texts(big).has("Ziel: 15 Siegpunkte"), true, "Regeltafel nennt 15")


## Bank je Brettgröße (Mattis 23.12.2026): Normal 19, Groß 24, Sehr groß 29 Karten je Rohstoff.
func test_bank_per_board() -> void:
	for pair in [["standard", 19], ["gross", 24], ["riesig", 29]]:
		var c := Game.load_config("res://data/balance.json", pair[0])
		eq(int(c.bank_per_resource), pair[1], "%s: Bank je Rohstoff" % pair[0])
		var g = Game.new()
		g.setup(c, ["handelsliga", "bergvolk", "waldlaeufer"], 5)
		eq(Array(g.bank), [pair[1], pair[1], pair[1], pair[1], pair[1]], "%s: Bank zu Beginn" % pair[0])
		check(not c.board.has("bank_per_resource"), "%s: Bankwert nicht im Brett" % pair[0])


## Kann niemand mehr Punkte holen (Stapel leer, keine Teile), endet die Partie: die meisten Punkte gewinnen,
## bei Gleichstand wer sie zuletzt erreicht hat. Groß hat 7 Siedlungen, 6 Städte, 20 Straßen.
func test_no_points_left() -> void:
	var big := Game.load_config("res://data/balance.json", "gross")
	eq([int(big.pieces.settlement), int(big.pieces.city), int(big.pieces.road)], [7, 6, 20], "Groß: Teile")
	eq(Game.max_win_points(big), 23, "Groß: höchstens 23 sicher erreichbar")
	eq(Game.max_win_points(cfg), 17, "Normal: höchstens 17")
	var stuck := func(seed_value: int):
		var g = fresh(seed_value)
		g.dev_deck.clear()
		for pl in g.players:
			pl.settlements_left = 0
			pl.cities_left = 0
			pl.roads_left = 0
		return g
	var g = stuck.call(25)
	check(g.no_points_left(), "keine Teile, Stapel leer: keine Punkte mehr")
	g.dev_deck.append("guard")
	check(not g.no_points_left(), "Stapel nicht leer: weiter")
	g.dev_deck.clear()
	g.players[2].dev_cards.append({"type": "guard", "turn": 0})
	g.players[2].dev_cards.append({"type": "guard", "turn": 0})
	g.players[2].dev_cards.append({"type": "guard", "turn": 0})
	check(not g.no_points_left(), "Wächter auf der Hand reichen für die Wache: weiter")
	g.players[2].dev_cards.clear()
	g.players[2].dev_cards.append({"type": "victory_point", "turn": 0})
	ok(g.end_turn(), "Zugende")
	eq(g.phase, Game.Phase.GAME_OVER, "Partie endet ohne erreichtes Ziel")
	eq(g.winner, 2, "die meisten Punkte gewinnen")
	# Gleichstand: wer zuletzt Punkte gewann.
	var t = stuck.call(26)
	for p in [1, 3]:
		t.players[p].dev_cards.append({"type": "victory_point", "turn": 0})
		t.players[p].vp_seen = t.total_vp(p)
	t.players[1].vp_turn = 7
	t.players[3].vp_turn = 5
	ok(t.end_turn(), "Zugende")
	eq(t.winner, 1, "Gleichstand: wer die Punkte zuletzt erreichte")
	# Mit Teilen und freiem Platz geht es weiter.
	var free = fresh(27)
	free.dev_deck.clear()
	free.roads[0] = 0
	check(not free.no_points_left(), "Teile übrig: weiter")


func test_win_only_in_own_turn() -> void:
	var g = fresh(25)
	# Spieler 1 hat 10 verdeckte Punkte, ist aber nicht am Zug
	for k in 10:
		g.players[1].dev_cards.append({"type": "victory_point", "turn": 0})
	# Spieler 0: 1 Siedlung + 8 Siegpunktkarten = 9
	var v0 := vertex_where(g, func(x): return g._distance_ok(x))
	g.buildings[v0] = {"player": 0, "city": false}
	for k in 8:
		g.players[0].dev_cards.append({"type": "victory_point", "turn": 0})
	eq(g.total_vp(0), 9, "9 Punkte")
	give(g, 0, arr(0, 0, 0, 3, 3))
	ok(g.build_city(v0), "Stadt -> 10")
	eq(g.phase, Game.Phase.GAME_OVER, "Spielende")
	eq(g.winner, 0, "Spieler 0 gewinnt im eigenen Zug, nicht Spieler 1")
	no(g.end_turn(), "nach Spielende nichts mehr")
	no(g.bank_trade(3, 4), "nach Spielende kein Handel")
	# Spieler 1 gewinnt erst, wenn er dran ist
	var g2 = fresh(25)
	for k in 10:
		g2.players[1].dev_cards.append({"type": "victory_point", "turn": 0})
	give(g2, 0, arr(1, 1, 1, 1, 0))
	g2.phase = Game.Phase.ROLL
	g2.roll(6)
	eq(g2.phase, Game.Phase.MAIN, "Spieler 0 spielt weiter")
	eq(g2.winner, -1, "noch kein Sieger")
	ok(g2.end_turn(), "Zugende")
	eq(g2.winner, 1, "Spieler 1 gewinnt zu Beginn seines Zugs")
	eq(g2.phase, Game.Phase.GAME_OVER, "Spielende")
	# Sieg durch gekaufte Siegpunktkarte
	var g3 = fresh(26)
	for k in 9:
		g3.players[0].dev_cards.append({"type": "victory_point", "turn": 0})
	g3.dev_deck.append("victory_point")
	give(g3, 0, arr(0, 0, 1, 1, 1))
	ok(g3.buy_dev(), "Siegpunktkarte kaufen")
	eq(g3.winner, 0, "Sieg durch Siegpunktkarte")
	# Im Aufbau kein Sieg
	var g4 = Game.new()
	g4.setup(cfg, P4, 27, 0)
	for k in 12:
		g4.players[0].dev_cards.append({"type": "victory_point", "turn": 0})
	g4.place_setup_settlement(g4.valid_settlement_spots(0)[0])
	eq(g4.winner, -1, "kein Sieg im Aufbau")


## Siegziel außerhalb des eigenen Zugs (Titelwechsel o. Ä.): Hinweis im Protokoll, Sieg erst zu Beginn
## des eigenen Zugs; verdeckte Siegpunktkarten werden dabei nie verraten. Gilt auch fürs einstellbare Ziel.
func test_win_waiting_out_of_turn() -> void:
	var g = fresh(41)
	g.cfg = cfg.duplicate(true)
	g.cfg.win_points = 5
	var log: Array = []
	g.event.connect(func(k, d): log.append([k, d]))
	var placed := 0
	for v in g.board.vertices.size():
		if placed < 5 and g._distance_ok(v):
			g.buildings[v] = {"player": 1, "city": false}
			placed += 1
	for k in 6:
		g.players[2].dev_cards.append({"type": "victory_point", "turn": 0})
	eq(g.public_vp(1), 5, "Spieler 1 hat sichtbar 5")
	give(g, 0, arr(0, 0, 1, 1, 1))
	ok(g.buy_dev(), "Spieler 0 handelt in seinem Zug")
	eq(g.winner, -1, "niemand gewinnt im fremden Zug")
	var waiting: Array = log.filter(func(e): return e[0] == "win_waiting").map(func(e): return int(e[1].player))
	eq(waiting, [1], "Hinweis nur für sichtbare Punkte (Spieler 1), nicht für verdeckte Karten (Spieler 2)")
	give(g, 0, arr(0, 0, 1, 1, 1))
	g.buy_dev()
	eq(log.filter(func(e): return e[0] == "win_waiting").size(), 1, "Hinweis nur einmal")
	ok(g.end_turn(), "Zugende")
	eq(g.winner, 1, "Spieler 1 gewinnt zu Beginn seines Zugs, vor Spieler 2 mit verdeckten Punkten")
	eq(g.phase, Game.Phase.GAME_OVER, "Spielende")


## Feste Reihenfolge, wenn mehrere gleichzeitig betroffen sind (docs/reihenfolge.md).
func test_simultaneous_order() -> void:
	# 1) Abwerfen bei einer 7: der Würfelnde zuerst, dann in Zugreihenfolge; Grenzen je Volk.
	var g = fresh(42)
	g.turn_order = [2, 0, 3, 1]
	g.active = 3
	g.phase = Game.Phase.ROLL
	give(g, HL, arr(2, 2, 2, 1, 0))  # 7 Karten: Handelsliga wirft schon ab 7 ab
	give(g, BV, arr(2, 2, 2, 1, 0))  # 7 Karten: Bergvolk noch nicht
	give(g, WL, arr(2, 2, 2, 2, 0))  # 8 Karten
	give(g, SF, arr(3, 3, 3, 1, 0))  # 10 Karten: Seefahrerbund noch nicht
	g.roll(7)
	eq(g.discard_queue, [WL, HL], "Abwerfen: ab dem Würfelnden in Zugreihenfolge")
	eq(g.players_from(3), [3, 1, 2, 0], "Reihenfolge ab Spieler 3")
	give(g, SF, arr(1, 0, 0, 0, 0))
	g.phase = Game.Phase.ROLL
	g.roll(7)
	eq(g.discard_queue, [SF, WL, HL], "11 Karten: Seefahrerbund wirft zuerst ab, er hat gewürfelt")
	# 2) Bank reicht nicht für alle (Waldläufer bekommt auch vom Sturmfeld): niemand bekommt diesen Rohstoff.
	var g2 = fresh(43)
	var forests: Array = []
	for hi in g2.board.hexes.size():
		if g2.board.hexes[hi].terrain == "forest":
			forests.append(hi)
	var a: int = forests[0]
	var b := -1
	for hi in forests:
		if hi != a and not g2.board.hexes[hi].vertices.any(func(v): return g2.board.hexes[a].vertices.has(v)):
			b = hi
			break
	for hi in g2.board.hexes.size():
		if g2.board.hexes[hi].number == 5:
			g2.board.hexes[hi].number = 9
	g2.board.hexes[a].number = 5
	g2.board.hexes[b].number = 5
	g2.storm_hex = a
	g2.buildings[g2.board.hexes[a].vertices[0]] = {"player": WL, "city": false}
	g2.buildings[g2.board.hexes[b].vertices[0]] = {"player": HL, "city": false}
	g2.players[WL].res[Res.WOOD] = 0
	g2.players[HL].res[Res.WOOD] = 0
	g2.bank[Res.WOOD] = 1
	g2.phase = Game.Phase.ROLL
	g2.roll(5)
	eq([g2.players[WL].res[Res.WOOD], g2.players[HL].res[Res.WOOD], g2.bank[Res.WOOD]], [0, 0, 1], "Bank knapp: keiner bekommt Holz")
	g2.bank[Res.WOOD] = 2
	g2.phase = Game.Phase.ROLL
	g2.active = 0
	g2.roll(5)
	eq([g2.players[WL].res[Res.WOOD], g2.players[HL].res[Res.WOOD]], [1, 1], "Bank reicht: Waldläufer auch vom Sturmfeld")
	# 3) Kaperfahrt zählt nur sichtbare Punkte: verdeckte Siegpunktkarten machen niemanden zum Ziel.
	var g3 = fresh(44)
	g3.active = SF
	g3.players[SF].ability_charge = g3.ability_cooldown(SF)
	for k in 3:
		g3.players[BV].dev_cards.append({"type": "victory_point", "turn": 0})
	give(g3, BV, arr(1, 1, 0, 0, 0))
	eq(g3.privateer_targets(SF), [], "verdeckte Punkte zählen nicht")
	g3.buildings[vertex_where(g3, func(x): return g3._distance_ok(x))] = {"player": BV, "city": false}
	eq(g3.privateer_targets(SF), [BV], "sichtbarer Vorsprung zählt")
	# 4) Volksfähigkeit und Entwicklungskarte im selben Zug: beides erlaubt, aber nicht ineinander.
	var g4 = fresh(45)
	g4.active = WL
	g4.players[WL].ability_charge = g4.ability_cooldown(WL)
	g4.players[WL].dev_cards.append({"type": "road_building", "turn": 0})
	var v4 := vertex_where(g4, func(x): return g4._distance_ok(x))
	g4.buildings[v4] = {"player": WL, "city": false}
	ok(g4.play_dev("road_building", {}), "Wegebau")
	eq(g4.ability_block_reason(WL), "Erst die Gratis-Straßen bauen.", "Fähigkeit erklärt, warum nicht während der Gratis-Straßen")
	ok(g4.finish_free_roads(), "Gratis-Straßen beenden")
	ok(g4.use_ability({}), "danach Pfadfinder im selben Zug")
	# 5) Stärkste Wache im eigenen Zug bringt das Siegziel: sofort gewonnen, auch vor dem Sturmversetzen.
	var g5 = fresh(46)
	g5.cfg = cfg.duplicate(true)
	g5.cfg.win_points = 5
	var n5 := 0
	for v in g5.board.vertices.size():
		if n5 < 3 and g5._distance_ok(v):
			g5.buildings[v] = {"player": 0, "city": false}
			n5 += 1
	g5.players[0].played_guards = 2
	g5.players[0].dev_cards.append({"type": "guard", "turn": 0})
	ok(g5.play_dev("guard", {}), "Wächter")
	eq(g5.winner, 0, "Sieg durch Stärkste Wache im eigenen Zug")
	eq(g5.phase, Game.Phase.GAME_OVER, "kein Sturmversetzen mehr nach dem Sieg")


## Faires Startbrett über viele Seeds: 6/8 und gleiche Zahlen nie benachbart, keine Rohstoffklumpen.
func test_board_fair_many_seeds() -> void:
	var counts := {"standard": 10000, "gross": 1500, "riesig": 800}
	for preset in counts:
		var r: Dictionary = RandEnde.classic_boards(_raw_board(), cfg.trade, preset, counts[preset])
		eq(r.fails.size(), 0, r.info + " " + str(r.fails.slice(0, 3)))


func test_archipel_board_fair_many_seeds() -> void:
	var r: Dictionary = RandEnde.archipel_boards(AGame.load_config(), P4, 600)
	eq(r.fails.size(), 0, r.info + " " + str(r.fails.slice(0, 3)))


## Archipel: Das Monument (Siegbedingung) lässt sich nur im eigenen Zug fertigstellen.
func test_archipel_win_only_own_turn() -> void:
	var g := AGame.new()
	g.setup(AGame.load_config(), P4.slice(0, 3), 47)
	g.phase = AGame.Phase.MAIN
	g.current = 0
	g.builds_left = 5
	for p in 3:
		g.players[p].monument = g.monument_stages(p) - 1
		for i in g.players[p].stock.size():
			g.players[p].stock[i] = 99
	check(not g.can_build_monument(1), "fremdes Monument nicht im Zug von Spieler 0")
	check(not g.build_monument(1), "kein Sieg außerhalb des eigenen Zugs")
	eq(g.winner, -1, "noch kein Sieger")


# --- Volksfähigkeiten ------------------------------------------------------------

func _cycle_to(g, p: int) -> void:
	# Zug beenden bis p am Zug ist, nach dem Würfeln (Würfe ohne 7)
	if g.phase == Game.Phase.MAIN:
		g.end_turn()
	while g.active != p:
		g.roll(6)
		g.end_turn()
	g.roll(8)


func test_ability_cooldown() -> void:
	var g = Game.new()
	g.setup(cfg, P4, 30, 0)
	for p in g.players:
		eq(p.ability_charge, 0, "startet leer")
	while g.is_setup():
		var spots: Array = g.valid_settlement_spots(g.active)
		g.place_setup_settlement(spots[0])
		g.place_setup_road(g.valid_road_spots(g.active)[0])
	eq(g.active, 0, "Spieler 0 beginnt")
	eq(g.players[0].ability_charge, 1, "erster eigener Zug: 1")
	eq(g.players[1].ability_charge, 0, "andere zählen nicht mit")
	no(g.use_ability({"give": 0, "get": 1}), "vor dem Würfeln und nicht geladen")
	g.roll(8)
	check(g.ability_block_reason(0).begins_with("Noch 4"), "Noch 4 Züge: " + g.ability_block_reason(0))
	_cycle_to(g, 0)
	eq(g.players[0].ability_charge, 2, "zweiter eigener Zug")
	eq(g.players[1].ability_charge, 1, "Spieler 1 hatte einen Zug")
	_cycle_to(g, 0)
	eq(g.players[0].ability_charge, 3, "dritter eigener Zug")
	_cycle_to(g, 0)
	eq(g.players[0].ability_charge, 4, "vierter eigener Zug")
	check(not g.ability_ready(0), "Abklingzeit 5: noch nicht bereit")
	eq(g.players[1].ability_charge, 3, "Bergvolk (4) noch nicht voll")
	_cycle_to(g, 0)
	eq(g.players[0].ability_charge, 5, "fünfter eigener Zug: voll (Abklingzeit 5)")
	check(g.ability_ready(0), "bereit")
	# Nur in MAIN
	g.phase = Game.Phase.ROLL
	check(g.ability_block_reason(0) != "", "nicht vor dem Würfeln")
	g.phase = Game.Phase.MAIN
	clear_hands(g)
	give(g, 0, arr(2, 0, 0, 0, 0))
	ok(g.use_ability({"give": 0, "get": 4}), "Markttag")
	no(g.use_ability({"give": 0, "get": 4}), "zweimal im selben Zug")
	eq(g.players[0].ability_charge, 0, "geleert")
	_cycle_to(g, 0)
	eq(g.players[0].ability_charge, 1, "lädt wieder")
	no(g.use_ability({"give": 0, "get": 4}), "noch nicht wieder")
	# Volle Ladung bleibt bis zur Nutzung, wächst aber nicht darüber
	g.players[0].ability_charge = 5
	_cycle_to(g, 0)
	eq(g.players[0].ability_charge, 5, "Ladung gedeckelt")
	check(conserved(g), "Erhaltung")


func test_ability_market_day() -> void:
	var g = fresh(31)
	g.players[HL].ability_charge = 5
	check(g.ability_block_reason(HL).begins_with("Keine Rohstoffe"), "ohne Karten")
	give(g, HL, arr(0, 1, 0, 0, 0))
	no(g.use_ability({"give": 1, "get": 1}), "gleicher Rohstoff")
	no(g.use_ability({"give": 0, "get": 1}), "nicht vorhanden")
	ok(g.use_ability({"give": 1, "get": 3}), "1 Lehm -> 1 Getreide")
	eq(g.players[HL].res, arr(0, 0, 0, 1, 0), "getauscht")
	check(conserved(g), "Erhaltung")


func test_ability_deep_shaft() -> void:
	var g = fresh(32)
	g.active = BV
	g.players[BV].ability_charge = g.ability_cooldown(BV)
	check(g.ability_block_reason(BV).begins_with("Kein eigenes"), "ohne Gebirge")
	no(g.use_ability(), "ohne Gebirge")
	var m := producing_hex(g, "mountains")
	if m < 0:
		m = g.board.land_hexes().filter(func(x): return g.board.hexes[x].terrain == "mountains")[0]
	g.buildings[g.board.hexes[m].vertices[0]] = {"player": BV, "city": false}
	ok(g.use_ability(), "Tiefer Stollen")
	eq(g.players[BV].res, arr(0, 0, 0, 0, 1), "1 Erz")
	eq(g.players[BV].ability_charge, 0, "geleert")
	check(conserved(g), "Erhaltung")


func test_ability_levels() -> void:
	var g = fresh(32)
	g.active = BV
	var pl = g.players[BV]
	eq(pl.ability_level(), 1, "startet auf Stufe 1")
	eq(pl.ability_max_level(), 3, "drei Stufen")
	eq(g.ability_amount(BV), 1, "Stufe 1: 1 Erz")
	var cd1: int = g.ability_cooldown(BV)
	clear_hands(g)
	eq(g.ability_level_block_reason(BV), "Zu wenig Rohstoffe.", "ohne Karten kein Kauf")
	no(g.buy_ability_level(), "ohne Karten")
	var c2: Array = g.ability_level_cost(BV)
	eq(c2, arr(2, 1, 1, 1, 0), "Stufe 2 kostet 2 Holz, 1 Lehm, 1 Wolle, 1 Getreide")
	give(g, BV, c2)
	g.phase = Game.Phase.ROLL
	no(g.buy_ability_level(), "nicht vor dem Würfeln")
	g.phase = Game.Phase.MAIN
	g.undo_enabled = true
	ok(g.buy_ability_level(), "Stufe 2 gekauft")
	eq(pl.res, Res.empty(), "bezahlt")
	eq(pl.ability_level(), 2, "Stufe 2")
	eq(g.undo_kind(), "ability_level", "Stufenkauf rücknehmbar")
	ok(g.undo(), "zurück")
	eq(pl.ability_level(), 1, "nach Zurück wieder Stufe 1")
	eq(pl.res, c2, "Rohstoffe zurück")
	ok(g.buy_ability_level(), "Stufe 2 erneut gekauft")
	eq(g.ability_amount(BV), 2, "Stufe 2: 2 Erz")
	eq(g.ability_cooldown(BV), cd1, "Stufe 2: Abklingzeit gleich")
	check(str(pl.ability().text).begins_with("2 Erz"), "Text nennt 2 Erz")
	var m := producing_hex(g, "mountains")
	if m < 0:
		m = g.board.land_hexes().filter(func(x): return g.board.hexes[x].terrain == "mountains")[0]
	g.buildings[g.board.hexes[m].vertices[0]] = {"player": BV, "city": false}
	pl.ability_charge = g.ability_cooldown(BV)
	ok(g.use_ability(), "Stufe 2 nutzen")
	eq(pl.res[Res.ORE], 2, "2 Erz erhalten")
	clear_hands(g)
	give(g, BV, g.ability_level_cost(BV))
	ok(g.buy_ability_level(), "Stufe 3 gekauft")
	eq(pl.ability_level(), 3, "Stufe 3")
	eq(g.ability_cooldown(BV), cd1 - 1, "Stufe 3: 1 Zug kürzer")
	eq(g.ability_level_cost(BV), [], "keine Stufe 4")
	eq(g.ability_level_block_reason(BV), "Höchste Stufe erreicht.", "höchste Stufe")
	check(conserved(g), "Erhaltung")
	var items: Array = preload("res://scripts/game/turn_actions.gd").items(g, BV).filter(func(it): return it.id == "ability")
	eq(items[0].level, 3, "Kachel zeigt Stufe 3")
	# Stufe bleibt im Spielstand
	var r: Dictionary = SaveGame.from_dict(SaveGame.decode(SaveGame.encode(SaveGame.to_dict(g))), cfg)
	eq(r.game.players[BV].ability_level(), 3, "Stufe im Spielstand")


func test_ability_pathfinder() -> void:
	var g = fresh(33)
	g.active = WL
	var cd: int = g.ability_cooldown(WL)
	eq(cd, 4, "Pfadfinder zu viert auf dem normalen Brett")
	g.players[WL].ability_charge = cd
	check(g.ability_block_reason(WL) != "", "ohne Anschluss keine Straße")
	var path := find_path(g, 2)
	g.buildings[path.vertices[0]] = {"player": WL, "city": false}
	g.players[WL].ability_charge = cd - 1
	no(g.use_ability(), "Pfadfinder einen Zug vor Ende der Abklingzeit noch nicht bereit")
	g.players[WL].ability_charge = cd
	ok(g.use_ability(), "Pfadfinder")
	eq(g.phase, Game.Phase.ROAD_BUILDING, "Gratis-Straße")
	ok(g.build_free_road(path.edges[0]), "Straße")
	eq(g.phase, Game.Phase.MAIN, "nur eine")
	eq(g.players[WL].res, Res.empty(), "kostenlos")
	eq(g.roads.get(path.edges[0]), WL, "Straße steht")


func test_ability_privateer() -> void:
	var g = fresh(34)
	g.active = SF
	g.players[SF].ability_charge = 4
	var spots: Array = []
	for v in g.board.vertices.size():
		if g._distance_ok(v) and spots.size() < 3:
			g.buildings[v] = {"player": [HL, BV, SF][spots.size()], "city": spots.size() == 0}
			spots.append(v)
	# HL 2 SP, BV 1 SP (+1 verdeckt), SF 1 SP
	g.players[BV].dev_cards.append({"type": "victory_point", "turn": 0})
	check(g.ability_block_reason(SF) != "", "Ziele ohne Karten")
	give(g, BV, arr(1, 0, 0, 0, 0))
	check(g.ability_block_reason(SF) != "", "Bergvolk hat sichtbar nicht mehr Punkte")
	give(g, HL, arr(0, 0, 0, 1, 0))
	eq(g.privateer_targets(SF), [HL], "nur Handelsliga")
	no(g.use_ability({"victim": BV}), "falsches Ziel")
	var by: Array = []
	g.event.connect(func(k, d): if k == "stolen": by.append(d.by))
	ok(g.use_ability({"victim": HL}), "Kaperfahrt")
	eq(g.players[SF].res, arr(0, 0, 0, 1, 0), "Karte erbeutet")
	eq(by, ["ability"], "Diebstahl als Kaperfahrt gekennzeichnet")
	check(conserved(g), "Erhaltung")


func test_actions_need_main_phase() -> void:
	var g = fresh(35)
	g.phase = Game.Phase.ROLL
	give(g, 0, arr(5, 5, 5, 5, 5))
	no(g.build_road(0), "Straße vor dem Würfeln")
	no(g.buy_dev(), "Karte vor dem Würfeln")
	no(g.bank_trade(0, 1), "Handel vor dem Würfeln")
	no(g.end_turn(), "Zugende vor dem Würfeln")
	ok(g.roll(5), "würfeln")
	no(g.roll(5), "zweimal würfeln")


func test_smoke_sim() -> void:
	var r := Sim.run_games(20, 4242)
	eq(r.errors, [], "Simulationsfehler")
	eq(r.finished, 20, "alle Partien beendet")
	print("      ", Sim.format_result(r).replace("\n", "\n      "))
	# Partielänge (Ziel 50–80 Züge): Der Bot spart nicht mehr an der Stadt vorbei, sucht mit Straßen neue
	# Bauplätze und gibt Karten vor einer drohenden 7 aus. Vorher Median 71 / 90-Perzentil 88 (1000 Partien). 180 Partien, weil das
	# 90-Perzentil von nur 60 je nach Seed zwischen 81 und 96 schwankt.
	var len_r := Sim.run_games(180, 31337)
	check(len_r.median_turns <= 72 and len_r.p90_turns <= 90,
		"Bot-Partien kurz genug (Median %d ≤ 72, 90-Perzentil %d ≤ 90)" % [len_r.median_turns, len_r.p90_turns])
	var big := Sim.run_games(5, 777, false, "gross")
	eq(big.errors, [], "Simulationsfehler auf dem großen Brett")
	eq(big.finished, 5, "alle Partien auf dem großen Brett beendet")


## Klassisch „Klein“ (13 Felder, Ecken gekappt) und „Sehr klein“ (7 Felder, nur zu dritt): knappes, aber gewinnbares
## Rennen. Jedes Brett hat alle fünf Rohstoffe, sieht nach dem Speichern gleich aus, und Computer spielen jede
## Partie bis zum Siegziel (Sieg im eigenen Zug, kein Hänger, keine Zuggrenze).
func test_small_boards() -> void:
	var want := {"sehr_klein": [7, 6, 11, 3], "klein": [13, 8, 14, 4]}
	for preset in want:
		var bcfg := HexBoard.resolve_config(_raw_board(), preset)
		eq(HexBoard.validate_config(bcfg), "", "%s: gültig" % preset)
		eq(HexBoard.land_count(int(bcfg.radius), bool(bcfg.get("trim", false))), want[preset][0], "%s: Feldzahl" % preset)
		var c := Game.load_config("res://data/balance.json", preset)
		eq(int(c.win_points), want[preset][1], "%s: Vorgabe" % preset)
		eq(Game.max_win_points(c), want[preset][2], "%s: höchstes Ziel" % preset)
		var all_res := 0
		for s in 300:
			var b = HexBoard.new()
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			b.generate(bcfg, cfg.trade, rng)
			var seen := {}
			for h in b.hexes:
				if h.land and Res.TERRAIN_RES.has(h.terrain):
					seen[h.terrain] = true
			if seen.size() == Res.COUNT:
				all_res += 1
		eq(all_res, 300, "%s: auf jedem Brett alle fünf Rohstoffe" % preset)
		# Spielstand: Brett kommt unverändert zurück (Ecken gekappt bleiben gekappt).
		var g = Game.new()
		g.setup(c, Sim.PEOPLES.slice(0, want[preset][3]), 11)
		var back: Dictionary = SaveGame.from_dict(SaveGame.decode(SaveGame.encode(SaveGame.to_dict(g))), c)
		if check(back.err == "", "%s: Spielstand lädt (%s)" % [preset, str(back.get("err", ""))]):
			var sig := func(bd): return [bd.radius, bd.trim, bd.hexes.map(func(h): return [h.coord, h.terrain, h.number, h.land]), bd.harbors.size()]
			eq(sig.call(back.game.board), sig.call(g.board), "%s: Brett nach dem Laden gleich" % preset)
		var r := Sim.run_games(30, 90 + want[preset][0], false, preset)
		eq(r.errors, [], "%s: Computer-Partien ohne Fehler" % preset)
		eq(r.finished, 30, "%s: alle 30 Partien beim Siegziel beendet" % preset)
		check(r.max_turns < 400, "%s: keine endlose Partie (längste %d Züge)" % [preset, r.max_turns])


# --- Ton -----------------------------------------------------------------------

func test_audio_sounds() -> void:
	var lic := FileAccess.get_file_as_string("res://assets/sfx/LICENSES.md")
	for n in AudioScript.NAMES:
		check(ResourceLoader.exists("res://assets/sfx/%s.ogg" % n), "Datei %s.ogg vorhanden" % n)
		check(lic.contains("`%s.ogg`" % n), "%s.ogg in LICENSES.md" % n)
	check(lic.contains("CC0"), "Lizenz CC0 genannt")
	var cases := {
		"rolled": [{}, ""],
		"built": [{"kind": "city"}, "build_city"],
		"produced": [{"gains": [[0, 0, 0, 0, 0], [0, 1, 0, 0, 0]]}, "res_brick"],
		"bank_trade": [{"rate": 2}, "trade_ok"],
		"longest_road": [{}, "vp"],
		"dev_bought": [{}, "dev_bought"],
		"discarded": [{}, "card_discard"],
		"trade_done": [{}, "trade_ok"],
		"trade_declined": [{}, "trade_no"],
		"storm": [{}, "storm"],
		"stolen": [{}, "steal"],
		"ability": [{}, ""],
		"win": [{}, "win"],
		"turn": [{}, ""],
	}
	for kind in cases:
		eq(AudioScript.sound_for(kind, cases[kind][0]), cases[kind][1], "Ton für " + kind)
	eq(AudioScript.sound_for("produced", {"gains": [[0, 0, 0, 0, 0]]}), "", "kein Ton ohne Ertrag")
	eq(AudioScript.sound_for("built", {"kind": "road"}), "build_road", "Straße")
	eq(AudioScript.sound_for("built", {"kind": "settlement"}), "build_settlement", "Siedlung")
	# Jeder zugeordnete Ton und jeder Menüton gehört zu NAMES (sonst bliebe es still).
	for kind in ["dev_played", "bank_trade", "monopoly", "longest_road", "largest_army"]:
		check(AudioScript.NAMES.has(AudioScript.sound_for(kind, {})), "Ton für %s bekannt" % kind)
	for cmd in AudioScript.UI_SOUNDS:
		check(AudioScript.NAMES.has(AudioScript.UI_SOUNDS[cmd]), "Menüton für %s bekannt" % cmd)
	# Genau ein Satz Busse: Audio spielt auf den Bussen der Optionen, die Optionen regeln deren Lautstärke.
	eq(AudioScript.SFX_BUS, Settings.BUS_SFX, "Effekte-Bus aus den Einstellungen")
	eq(AudioScript.MUSIC_BUS, Settings.BUS_MUSIC, "Musik-Bus aus den Einstellungen")
	var bus_names := {}
	for i in AudioServer.bus_count:
		var bn := AudioServer.get_bus_name(i)
		check(not bus_names.has(bn), "Bus %s nur einmal" % bn)
		bus_names[bn] = true
	check(bus_names.has(Settings.BUS_SFX) and bus_names.has(Settings.BUS_MUSIC), "Busse aus default_bus_layout.tres")
	for old in ["SFX", "Music"]:
		check(not bus_names.has(old), "kein alter Bus %s" % old)
	var a = AudioScript.new()
	root.add_child(a)
	a.play("dice")
	eq(int(a.played.get("dice", 0)), 1, "play zählt")
	# Würfelklang: Aufpralle der Wurfanimation (Stärke 1 / 0,55 / 0,3) klingen nacheinander nach Aufprall,
	# Rollen und Ausrollen; kein synthetischer Piepton, alles Kenney-Würfelaufnahmen (CC0).
	eq(AudioScript.dice_sound(1.0), "dice", "erster Aufprall")
	eq(AudioScript.dice_sound(0.55), "dice_roll", "zweiter Aufprall: Rollen")
	eq(AudioScript.dice_sound(0.3), "dice_settle", "dritter Aufprall: Ausrollen")
	for n in ["dice", "dice_shake", "dice_roll", "dice_settle"]:
		check(AudioScript.NAMES.has(n), "%s ist ein bekannter Ton" % n)
		check(lic.contains("`%s.ogg` | Kenney casino-audio" % n), "%s aus Kenney casino-audio (Würfelaufnahme)" % n)
	a.play_dice_shake()
	a.play_dice_hit(0.3)
	a.play_dice_hit(0.3)  # zweiter Würfel im selben Moment: kein doppelter Klang
	check(int(a.played.get("dice_shake", 0)) == 1 and int(a.played.get("dice_settle", 0)) == 1, "Schütteln und Ausrollen zählen, je Aufprall einmal")
	# Kein Bestätigungston, solange A die Würfel wirft; sonst schon.
	a.quiet_accept = func() -> bool: return true
	a._on_input(0, &"accept")
	eq(int(a.played.get("ui_confirm", 0)), 0, "kein Piepen beim Würfeln")
	a.quiet_accept = func() -> bool: return false
	a._on_input(0, &"accept")
	eq(int(a.played.get("ui_confirm", 0)), 1, "Bestätigungston sonst wie gewohnt")
	a.quiet_accept = Callable()
	# Headless (Dummy-Treiber) darf nichts abspielen: Wiedergaben enden dort nie und blieben beim
	# Beenden als Speicherrest im Log („ObjectDB instances were leaked“).
	check(AudioScript.is_headless(), "Tests laufen headless")
	# Die Abspieler hängen hier nicht im Baum (root ist in _initialize noch nicht aktiv), darum
	# die Entscheidung selbst prüfen: auch im Baum spielt headless nichts.
	check(not AudioScript.should_play(true), "headless: auch im Baum kein Abspielen")
	check(not AudioScript.should_play(false), "außerhalb des Baums kein Abspielen")
	var any_playing := false
	for c in a.get_children():
		if c is AudioStreamPlayer and c.playing:
			any_playing = true
	check(not any_playing, "headless: kein Abspieler läuft nach play")
	a.play_music(AudioScript.SFX_DIR + "dice.ogg")
	check(not a._music.playing, "headless: Musik läuft nicht")
	var on_sfx := true
	for c in a.get_children():
		if c is AudioStreamPlayer and c != a._music and c != a._music_old and c != a._music_spare and c != a._sting and c != a._ambient and c != a._gull and c.bus != Settings.BUS_SFX:
			on_sfx = false
	check(on_sfx, "Effekte laufen auf dem Effekte-Bus")
	eq(a._ambient.bus, Settings.BUS_AMBIENT, "Meer und Wind auf dem Umgebungs-Bus")
	check(ResourceLoader.exists(AudioScript.AMBIENT_LOOP) and ResourceLoader.exists(AudioScript.AMBIENT_GULL), "Umgebungsgeräusche vorhanden")
	eq(Settings.sanitize({"ambient": 99, "vibration": "ja"}).ambient, Settings.VOLUME_MAX, "Umgebung begrenzt")
	eq(Settings.sanitize({"vibration": "ja"}).vibration, true, "Vibration: falscher Typ -> Standard an")
	eq(str(AudioServer.get_bus_send(AudioServer.get_bus_index(a._music.bus))), Settings.BUS_MUSIC, "Musik läuft über den Musik-Bus (Optionen-Lautstärke)")
	var si := AudioServer.get_bus_index(Settings.BUS_SFX)
	Settings.apply_audio({"music": 5, "sfx": 0})
	check(AudioServer.is_bus_mute(si), "Option Effekte 0 schaltet die Effekte stumm")
	Settings.apply_audio(Settings.defaults())
	check(not AudioServer.is_bus_mute(si), "Standard: Effekte hörbar")
	eq(AudioServer.bus_count, bus_names.size(), "apply_audio legt keine Busse doppelt an")
	a.free()


# --- Menüs und Optionen ------------------------------------------------------------

## Je Prozess eigene Dateien: Tests mehrerer Worktrees laufen parallel im selben user://-Ordner.
var TEST_SETTINGS := "user://test_settings_%d.cfg" % OS.get_process_id()


## Rechter Stick verschiebt die Kamera; Kamerafahrt zu einem Ruhepunkt (Archipel: Heimatinsel am Zug).
func test_camera_stick() -> void:
	var ir = InputRouterScript.new()
	eq(ir.camera_vector(0), Vector2.ZERO, "unbekannter Controller: keine Kamerabewegung")
	ir._state(0)["rstick"] = Vector2(0.2, 0.0)
	eq(ir.camera_vector(0), Vector2.ZERO, "unter der Totzone: nichts")
	ir._state(0)["rstick"] = Vector2(1.0, 0.0)
	eq(ir.camera_vector(0), Vector2(1.0, 0.0), "voller Ausschlag nach rechts")
	ir._state(1)["rstick"] = Vector2(0.0, -1.0)
	check(is_equal_approx(ir.camera_vector_all().length(), 1.0), "mehrere Controller: Summe, höchstens Länge 1")
	ir.free()
	var g := Game.new()
	g.setup(cfg, P4, 5)
	var bv = BoardView.new()
	bv._game = g
	bv._board = g.board
	bv._fit = {"position": Vector3(0, 10, 6), "target": Vector3.ZERO}
	bv.pan_stick(Vector2.ZERO, 0.1)
	eq([bv.zoom(), bv.pan()], [1.0, Vector3.ZERO], "ohne Ausschlag bleibt die Gesamtansicht")
	bv.pan_stick(Vector2(1.0, 0.0), 0.1)
	eq(bv.zoom(), 1.0, "Stick ändert den Zoom nicht")
	check(bv.pan().x > 0.0 and is_zero_approx(bv.pan().z), "Stick rechts: Kamera nach rechts")
	var px: float = bv.pan().x
	bv.pan_stick(Vector2(0.0, -1.0), 0.1)
	check(bv.pan().z < 0.0 and is_equal_approx(bv.pan().x, px), "Stick hoch: Kamera nach hinten")
	for i in 400:
		bv.pan_stick(Vector2(1.0, 0.0), 0.1)
	var far: Vector3 = bv.camera_goal().target
	check(far.length() <= bv._pan_radius() + 0.01, "Kamera bleibt in den Grenzen der Insel")
	bv.pan_stick(Vector2(-1.0, 0.0), 0.1)
	check(bv.camera_goal().target.x < far.x, "am Rand: Gegenrichtung wirkt sofort (kein Nachlauf)")
	bv.reset_view()
	eq([bv.zoom(), bv.pan()], [1.0, Vector3.ZERO], "Gesamtansicht stellt Zoom und Verschiebung zurück")
	bv.glide_to(Vector3(2.0, 0.0, 1.0), 0.55)
	eq(bv.zoom(), 0.55, "Kamerafahrt zoomt heran")
	var tg: Vector3 = bv.camera_goal().target
	check(tg.x > 1.0 and tg.z > 0.5, "Kamerafahrt zielt auf den Ruhepunkt")
	bv.free()


func test_key_bindings() -> void:
	# Grundbelegung: Enter bestätigt, Esc geht zurück.
	var km: Dictionary = InputRouterScript.keymap({})
	eq(km[KEY_ENTER], &"accept", "Grundbelegung: Enter bestätigt")
	# Bestätigen auf J: J bestätigt, Enter nicht mehr, Leertaste weiterhin (Nebentaste).
	var b: Dictionary = InputRouterScript.rebind({}, &"accept", KEY_J)
	eq(b, {"accept": KEY_J}, "nur die Abweichung wird gemerkt")
	km = InputRouterScript.keymap(b)
	check(km.get(KEY_J) == &"accept" and not km.has(KEY_ENTER) and km.get(KEY_SPACE) == &"accept", "J bestätigt, Enter frei, Leertaste bleibt")
	# Bestätigen auf X (schon Haupttaste von x): beide tauschen.
	b = InputRouterScript.rebind({}, &"accept", KEY_X)
	km = InputRouterScript.keymap(b)
	check(km.get(KEY_X) == &"accept" and km.get(KEY_ENTER) == &"x", "belegte Taste: Befehle tauschen")
	# Zurück neu belegt: Esc bleibt trotzdem „Zurück“ (Pause, Abbrechen).
	km = InputRouterScript.keymap(InputRouterScript.rebind({}, &"back", KEY_K))
	check(km.get(KEY_K) == &"back" and km.get(KEY_ESCAPE) == &"back", "Esc bleibt Zurück")
	# Zurück auf Grundbelegung: leere Abweichungen.
	eq(InputRouterScript.rebind({"accept": KEY_J}, &"accept", KEY_ENTER), {}, "Grundtaste wieder gewählt: keine Abweichung")
	# Speichern/Laden prüft: unbekannte Befehle, Esc und Doppelbelegungen fallen weg.
	var s := Settings.sanitize({"keys": {"accept": KEY_J, "fly": KEY_K, "back": KEY_ESCAPE, "x": KEY_J}})
	eq(s.keys, {"accept": KEY_J}, "Tastenbelegung geprüft")
	# Rücktaste ist kein Zurück mehr (Mattis 23.12.): nicht in der Grundbelegung, alte Belegungen damit fallen weg.
	check(not InputRouterScript.KEYS.has(KEY_BACKSPACE), "Rücktaste ist kein Befehl")
	eq(Settings.sanitize({"keys": {"back": KEY_BACKSPACE, "x": KEY_J}}).keys, {"x": KEY_J}, "alte Belegung mit Rücktaste lädt ohne sie")
	eq(ControllerType.button_text("keyboard", &"back"), "Esc", "Tastenbild Zurück: Esc")
	ControllerType.on_board = true
	eq(ControllerType.button_text("keyboard", &"back"), "Esc", "auf dem Brett: Zurück ist Esc")
	eq(ControllerType.button_text("keyboard", &"start"), "Tab", "auf dem Brett: Pause ist Tab")
	ControllerType.on_board = false
	# Anzeige: Hinweise und Tastenbilder zeigen die neue Taste.
	var router = root.get_node("InputRouter")
	router.set_key_bindings({"accept": KEY_J})
	eq(ControllerType.button_text("keyboard", &"accept"), "J", "Hinweis zeigt die neue Taste")
	eq(ControllerType.hint_text("keyboard", "A: weiter"), "J: weiter", "Hinweistext mit neuer Taste")
	router.set_key_bindings({})
	eq(ControllerType.button_text("keyboard", &"accept"), "Enter", "zurückgesetzt: Enter")
	# Optionen: Seite Tastenbelegung, A wartet auf eine Taste, Zurücksetzen leert die Belegung.
	var o = OptionsList.new()
	o.save_path = ""
	root.add_child(o)
	o.setup(Settings.defaults())
	while o.current_row() != "keys":
		o.handle(&"down")
	o.handle(&"accept")
	eq(o.page, "keys", "A öffnet die Tastenbelegung")
	eq(o.current_row(), "key_accept", "erste Zeile: Bestätigen")
	o.handle(&"accept")
	check(router.is_capturing(), "A: wartet auf die neue Taste")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_J
	ev.pressed = true
	router._input(ev)
	eq(o.values.keys, {"accept": KEY_J}, "gedrückte Taste wird Haupttaste")
	check(not router.is_capturing(), "danach keine Abfrage mehr")
	var rows_seen := 1
	var notes := {}
	while o.current_row() != "key_reset" and rows_seen < 30:
		notes[o.current_row()] = o._hint.text
		o.handle(&"down")
		rows_seen += 1
	check(o._first > 0, "lange Seite blättert mit der Auswahl")
	eq([notes.key_x, notes.key_lb], [OptionsList.HINTS.key_x, OptionsList.HINTS.key_lb], "zweite Aufgabe der Taste steht bei ihrer Zeile")
	eq([notes.key_back, notes.key_rb], [OptionsList.HINTS.key, OptionsList.HINTS.key], "sonst der allgemeine Zusatz")
	var asked := [0]
	o.key_reset_requested.connect(func(_v): asked[0] += 1)
	o.handle(&"accept")
	eq([asked[0], o.values.keys], [1, {"accept": KEY_J}], "Grundbelegung erst nach der Sicherheitsfrage (A fragt nur)")
	o.reset_keys()
	eq(o.values.keys, {}, "Grundbelegung wiederhergestellt")
	eq(o.current_row(), "key_reset", "Auswahl bleibt auf „Grundbelegung wiederherstellen“")
	o.handle(&"back")
	eq(o.page, "main", "B: zurück zur Hauptseite")
	eq(o.current_row(), "keys", "Auswahl steht auf Tastenbelegung")
	router.set_key_bindings({})
	o.free()
	# Pause (wie Hauptmenü): Sicherheitsfrage mit „Behalten“ vorgewählt; Nein, B und Ja führen zur Tastenbelegung.
	var pm = PauseMenu.new()
	pm.settings_path = ""
	pm.settings = Settings.sanitize({"keys": {"accept": KEY_J}})
	root.add_child(pm)
	pm.show_options(true)
	eq([pm._widget.page, pm._widget.current_row()], ["keys", "key_reset"], "Tastenbelegung, Auswahl auf Zurücksetzen")
	pm.handle(&"accept")
	eq(pm.page, "key_reset", "Pause: Sicherheitsfrage vor dem Zurücksetzen")
	eq(pm._widget.current().get("id"), "no", "„Behalten“ vorgewählt")
	pm.handle(&"accept")
	eq([pm.page, pm._widget.page, pm._widget.current_row(), pm.settings.keys], ["options", "keys", "key_reset", {"accept": KEY_J}],
		"Nein: zurück zur Tastenbelegung, nichts zurückgesetzt")
	pm.handle(&"accept")
	pm.handle(&"back")
	eq([pm.page, pm._widget.values.keys], ["options", {"accept": KEY_J}], "B bricht die Sicherheitsfrage ab")
	pm.handle(&"accept")
	pm.handle(&"down")
	pm.handle(&"accept")
	eq([pm.page, pm._widget.current_row(), pm._widget.values.keys, pm.settings.keys], ["options", "key_reset", {}, {}],
		"Zurücksetzen: Grundbelegung, Auswahl bleibt")
	router.set_key_bindings({})
	pm.free()


func test_accessibility_options() -> void:
	# Schriftgröße: Faktor für alle Texte, nie unter der Mindestgröße (Steam Deck).
	var keep: float = UiThemeScript.text_scale
	UiThemeScript.text_scale = 1.0
	eq(UiThemeScript.fs(12), UiThemeScript.MIN_FONT, "kleinste Schrift auf Mindestgröße angehoben")
	eq(UiThemeScript.fs(20), 20, "normal unverändert")
	Settings.apply_display(Settings.sanitize({"text_size": 130}))
	eq(UiThemeScript.fs(20), 26, "Schriftgröße 130 %")
	Settings.apply_display(Settings.defaults())
	eq(UiThemeScript.text_scale, 1.0, "Grundeinstellung 100 %")
	UiThemeScript.text_scale = keep
	# Volkssymbole: aus = keine Symbole, an = über jedem Gebäude und auf jeder Straße.
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"], 5)
	var img: Image = VolkSymbolScript.make_image("triangle", Color.RED, 64)
	check(img.get_pixel(32, 36).r > 0.9 and img.get_pixel(1, 1).a == 0.0, "Symbolbild: Form gefüllt, Rand durchsichtig")
	var bv = BoardView.new()
	bv._game = g
	bv._board = g.board
	var b: Node3D = bv._make_building(0, false)
	check(b.get_node_or_null("VolkSymbol") == null, "ohne Option kein Symbol")
	b.free()
	bv.piece_symbols = true
	b = bv._make_building(1, true)
	check(b.get_node_or_null("VolkSymbol") is Sprite3D, "mit Option: Symbol über der Stadt")
	b.free()
	var r: Node3D = bv._make_road(0, 2)
	check(r.get_node_or_null("VolkSymbol") is Sprite3D, "mit Option: Symbol auf der Straße")
	r.free()
	bv.free()
	var s := Settings.sanitize({"piece_symbols": true, "reduce_motion": true, "text_size": 115})
	check(s.piece_symbols and s.reduce_motion and s.text_size == 115, "Barrierefreiheit wird gespeichert")
	eq(Settings.sanitize({"text_size": 999}).text_size, 100, "ungültige Schriftgröße -> Standard")


func test_settings() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	eq(Settings.load_settings(TEST_SETTINGS), Settings.defaults(), "fehlende Datei -> Standard")
	var s := Settings.defaults()
	s.merge({"music": 3, "sfx": 0, "hold_to_show": true, "open_res": false, "board": "riesig", "bot_speed": "fast",
		"window_mode": "borderless", "resolution": "1920x1080", "vsync": false, "fps_limit": 60, "ui_scale": 125}, true)
	eq(Settings.save_settings(s, TEST_SETTINGS), OK, "speichern")
	eq(Settings.load_settings(TEST_SETTINGS), s, "laden = gespeichert")
	var bad := Settings.sanitize({"music": 99, "sfx": -4, "hold_to_show": "ja", "board": "winzig"})
	eq(bad.music, Settings.VOLUME_MAX, "Lautstärke nach oben begrenzt")
	eq(bad.sfx, 0, "Lautstärke nach unten begrenzt")
	eq(bad.hold_to_show, false, "falscher Typ -> Standard")
	eq(bad.open_res, true, "Rohstoffe offen ist Standard")
	eq(bad.board, "standard", "unbekannte Brettgröße -> Standard")
	var f := FileAccess.open(TEST_SETTINGS, FileAccess.WRITE)
	f.store_string("das ist [kein gültiges\nConfigFile")
	f.close()
	eq(Settings.load_settings(TEST_SETTINGS), Settings.defaults(), "kaputte Datei -> Standard")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	# Wie zuletzt: Wahl aus „Neues Spiel“ und die letzte Runde je Modus überstehen Speichern und Laden.
	var s2 := Settings.defaults()
	s2.last_game = {"mode": "archipel", "controllers": 2, "players": 3, "board": "gross", "win": 12, "win_touched": true}
	s2.last_seats = {"classic": [{"people": "bergvolk", "bot": false, "name": "Mia"}, {"people": "handelsliga", "bot": true, "level": "hard"}]}
	eq(Settings.save_settings(s2, TEST_SETTINGS), OK, "speichern mit letzter Runde")
	eq(Settings.load_settings(TEST_SETTINGS), s2, "letzte Wahl und letzte Runde bleiben")
	var odd := Settings.sanitize({"last_game": {"mode": "quatsch", "controllers": 9, "board": "winzig", "fremd": 1},
		"last_seats": {"classic": [{"people": 3}, "x", {"people": "bergvolk", "bot": "ja"}], "fremd": [{"people": "a"}]}})
	eq(odd.last_game, {"controllers": 4}, "letzte Wahl: nur gültige Felder, begrenzt")
	eq(odd.last_seats, {"classic": [{"people": "bergvolk", "bot": false}]}, "letzte Runde: nur gültige Plätze bekannter Modi")
	SafeFile.delete(TEST_SETTINGS)
	check(Settings.volume_db(0) <= -60.0, "Stufe 0 = stumm")
	check(is_equal_approx(Settings.volume_db(Settings.VOLUME_MAX), 0.0), "volle Stufe = 0 dB")
	# Regler hörbar gleichmäßig: jede Stufe gleich viele Dezibel.
	var steps := []
	for lv in range(1, Settings.VOLUME_MAX):
		steps.append(snappedf(Settings.volume_db(lv + 1) - Settings.volume_db(lv), 0.01))
	eq(steps, [3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0], "jede Lautstärkestufe 3 dB")
	check(Settings.volume_db(1) < -20.0, "Stufe 1 deutlich leise")
	Settings.apply_audio({"music": 0, "sfx": 5})
	var mi := AudioServer.get_bus_index(Settings.BUS_MUSIC)
	var si := AudioServer.get_bus_index(Settings.BUS_SFX)
	check(mi >= 0 and si >= 0, "Busse Musik und Effekte angelegt")
	check(AudioServer.is_bus_mute(mi), "Musik stumm")
	check(not AudioServer.is_bus_mute(si), "Effekte hörbar")
	Settings.apply_audio(Settings.defaults())
	eq(AudioServer.get_bus_index(Settings.BUS_MUSIC), mi, "kein doppelter Bus")
	for b in Settings.BOARD_SIZES:
		check(Game.load_config("res://data/balance.json", b[0]).size() > 0, "Brettgröße %s in balance.json" % b[0])


## Fenster (Nachtschicht 23.12.): Lage, Größe und Bildschirm bleiben, nur sichtbare Lagen gelten, Alt+Enter wie F11.
func test_window_options() -> void:
	var s := Settings.sanitize({"window_rect": [100, 80, 1280, 720], "screen": 1})
	eq([s.window_rect, s.screen], [[100, 80, 1280, 720], 1], "Fensterlage und Bildschirm bleiben")
	eq(Settings.sanitize({"window_rect": [0, 0, 20, 10]}).window_rect, [], "winziges Fenster -> mittig")
	eq(Settings.sanitize({"window_rect": "groß", "screen": "zwei"}).window_rect, [], "Unsinn -> mittig")
	eq(Settings.sanitize({"window_rect": [1, 2, 3]}).window_rect, [], "zu wenig Werte -> mittig")
	eq(Settings.sanitize({"window_rect": [1e12, 0, 800, 600]}).window_rect, [], "unmögliche Lage -> mittig")
	eq(Settings.sanitize({"screen": 999}).screen, -1, "unbekannter Bildschirm -> Standard")
	eq(Settings.defaults().window_rect, [], "erster Start: mittig")
	var screens := [Rect2i(0, 0, 2560, 1400), Rect2i(2560, 0, 1920, 1040)]
	eq(Settings.rect_screen(Rect2i(200, 100, 1280, 720), 32, screens), 0, "auf dem Hauptbildschirm")
	eq(Settings.rect_screen(Rect2i(3000, 200, 1280, 720), 32, screens), 1, "auf dem zweiten Monitor")
	eq(Settings.rect_screen(Rect2i(5000, 200, 1280, 720), 32, screens), -1, "Monitor abgesteckt -> mittig neu")
	eq(Settings.rect_screen(Rect2i(200, 10, 1280, 720), 32, screens), -1, "Titelleiste über dem Rand -> mittig neu")
	eq(Settings.rect_screen(Rect2i(-1200, 100, 1280, 720), 32, screens), -1, "großteils links draußen -> mittig neu")
	var saved := Settings.defaults()
	saved.merge({"window_mode": "window", "window_rect": [2700, 60, 1600, 900], "screen": 1}, true)
	eq(Settings.save_settings(saved, TEST_SETTINGS), OK, "Fensterlage speichern")
	eq(Settings.load_settings(TEST_SETTINGS), saved, "Fensterlage laden = gespeichert")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	# Alt+Enter und Alt+Ziffernblock-Enter schalten um wie F11 und lösen kein Bestätigen aus.
	Settings.live_path = ""
	var router = root.get_node("InputRouter")
	var modes := []
	var cmds := []
	var on_mode := func(m: String): modes.append(m)
	var on_cmd := func(_d: int, c: StringName): cmds.append(c)
	router.window_mode_changed.connect(on_mode)
	router.pressed.connect(on_cmd)
	for code in [KEY_ENTER, KEY_KP_ENTER, KEY_F11]:
		for down in [true, false]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			ev.alt_pressed = code != KEY_F11
			ev.pressed = down
			router._input(ev)
	router.window_mode_changed.disconnect(on_mode)
	router.pressed.disconnect(on_cmd)
	eq(modes.size(), 3, "Alt+Enter, Alt+Ziffernblock-Enter und F11 schalten den Fenstermodus um")
	eq(cmds, [], "Alt+Enter bestätigt nichts")
	# Wechsel bei offenen Optionen: Anzeige und Speicherstand folgen.
	var o = OptionsList.new()
	o.save_path = ""
	o.setup(Settings.defaults())
	o._on_window_mode("window")
	eq([o.values.window_mode, o.value_text("window_mode")], ["window", "⯇ Fenster ⯈"], "F11 bei offenen Optionen: angezeigter Modus folgt")
	o.free()


## Sprachwechsel ohne Neustart: Tastenzeilen (beim Aufbau übersetzt) kommen in der neuen Sprache neu.
func test_hint_language() -> void:
	var row := HBoxContainer.new()
	get_root().add_child(row)
	var KH = load("res://scripts/ui/key_hints.gd")
	I18n.apply("en")
	KH.fill(row, "keyboard", "A: bestätigen · +: Pause")
	var texts := func() -> Array:
		return row.get_children().filter(func(c): return c is Label).map(func(l): return l.text)
	eq(texts.call(), ["Confirm", "Pause"], "englisch aufgebaut, Beschriftung beginnt groß")
	I18n.apply("de")
	KH.refresh_all(self)
	eq(texts.call(), ["Bestätigen", "Pause"], "nach dem Wechsel deutsch")
	row.free()
	TranslationServer.set_locale("de")


## Wertzeilen (Optionen, Neues Spiel): Die Pfeile stehen in einem Feld fester Breite, egal wie lang der Wert ist;
## unter der Pause verschwindet die Tastenzeile des Spiels.
func test_value_cell_fixed() -> void:
	var VC = load("res://scripts/ui/value_cell.gd")
	var short: Control = VC.make("⯇ an ⯈", 22, UiThemeScript.PARCHMENT, false)
	var long: Control = VC.make("⯇ nur bei Sturm ⯈", 22, UiThemeScript.PARCHMENT, true)
	eq(short.custom_minimum_size.x, long.custom_minimum_size.x, "Feld gleich breit bei kurzem und langem Wert")
	eq([short.get_child_count(), VC.text_of(short), VC.text_of(long)], [3, "an", "nur bei Sturm"], "Pfeil, Wert, Pfeil")
	check(short.get_meta("value_arrows", false), "als Wert mit Pfeilen erkennbar (Maus: linke Hälfte verringert)")
	var plain: Control = VC.make("Enter", 22, UiThemeScript.PARCHMENT, false)
	check(plain is Label and not plain.has_meta("value_arrows"), "Text ohne Pfeile bleibt schlichter Text")
	for c in [short, long, plain]:
		c.free()
	var hud = load("res://scripts/ui/hud.gd").new()
	get_root().add_child(hud)
	if hud._players_row == null:
		hud._ready()
	hud.set_hint_keys("keyboard", "A: bestätigen · +: Pause")
	hud.cover_hints(true)
	check(not hud._hint_row.visible and hud.hint_hover(Vector2(1200, 700)) == &"", "Pause: Tastenzeile des Spiels weg, kein Klick darauf")
	hud.cover_hints(false)
	check(hud._hint_row.visible, "nach der Pause wieder da")
	hud.free()


## Spielgeschwindigkeit: ein Faktor für alle Dauern; Texte gedeckelt, Lesezeiten nie kürzer als bei „Normal“.
func test_tempo() -> void:
	eq(Settings.BOT_SPEEDS.map(func(x): return x[0]), Tempo.SCALES.keys(), "je Stufe ein Faktor")
	var last := INF
	for sp in Settings.BOT_SPEEDS:
		Settings.apply_speed({"bot_speed": sp[0]})
		check(Tempo.scale() < last, "%s ist kürzer als die Stufe davor" % sp[0])
		last = Tempo.scale()
		check(is_equal_approx(Tempo.rate() * Tempo.scale(), 1.0), "rate ist der Kehrwert")
		check(Tempo.read_scale() >= 1.0, "%s kürzt keine Lesezeit" % sp[0])
		check(Tempo.text_rate() <= Tempo.TEXT_RATE_MAX, "%s: Texte bleiben lesbar" % sp[0])
	Settings.apply_speed({"bot_speed": "slow"})
	check(Tempo.read_scale() > 1.0, "langsam verlängert die Lesezeit")
	Tempo.catch_up = true
	eq(Tempo.scale(), float(Tempo.SCALES.very_fast), "Gast im Rückstand holt im schnellsten Tempo auf")
	Tempo.catch_up = false
	Settings.apply_speed({"bot_speed": "turbo"})
	eq([Tempo.stage, Tempo.scale()], ["normal", 1.0], "Unsinn wird Normal = wie bisher")


func test_options_list() -> void:
	var o = OptionsList.new()
	o.save_path = ""
	o.setup({"music": 5, "sfx": 5, "open_res": true, "hold_to_show": false, "board": "standard"})
	var got := []
	o.closed.connect(func(v): got.append(v))
	eq(o.current_row(), "music", "startet bei Musik")
	o.handle(&"right")
	o.handle(&"right")
	eq(o.values.music, 7, "Musik lauter")
	for k in 20:
		o.handle(&"left")
	eq(o.values.music, 0, "nicht unter 0")
	o.handle(&"down")
	o.handle(&"down")
	eq(o.current_row(), "ambient", "dritte Zeile: Umgebung")
	eq(o.value_text("ambient"), "⯇ 8 / 10 ⯈", "Umgebung Standard 8")
	o.handle(&"down")
	eq(o.current_row(), "open_res", "vierte Zeile: Rohstoffe offen")
	eq(o.value_text("open_res"), "⯇ an ⯈", "Standard an")
	o.handle(&"accept")
	o.handle(&"accept")
	eq(o.values.open_res, true, "A schaltet um und zurück")
	o.handle(&"down")
	eq(o.current_row(), "hold_to_show", "fünfte Zeile")
	o.handle(&"accept")
	eq(o.values.hold_to_show, true, "A schaltet um")
	o.handle(&"down")
	eq(o.current_row(), "bot_speed", "sechste Zeile: Spielgeschwindigkeit")
	eq(o.value_text("bot_speed"), "⯇ Normal ⯈", "Spielgeschwindigkeit: Standard Normal")
	o.handle(&"right")
	eq([o.value_text("bot_speed"), Tempo.stage], ["⯇ Schnell ⯈", "fast"], "Spielgeschwindigkeit wirkt sofort")
	o.handle(&"left")
	eq(Tempo.stage, "normal", "und wieder zurück")
	o.handle(&"down")
	eq(o.current_row(), "yield_table", "siebte Zeile: Ertragstafel")
	eq(o.value_text("yield_table"), "⯇ nur bei Sturm ⯈", "Ertragstafel: Standard nur bei Sturm")
	o.handle(&"right")
	eq(o.value_text("yield_table"), "⯇ nie ⯈", "Ertragstafel: weiter")
	o.handle(&"left")
	# Die Brettgröße steht in der Lobby (Mattis 18.12.), nicht in den Optionen.
	check(not ("board" in o.rows), "Optionen ohne Brettgröße")
	check(not ("quit" in o.rows) and not ("credits" in o.rows), "ohne Beenden; Mitwirkende nur in den Optionen des Hauptmenüs")
	o.handle(&"down")
	eq(o.current_row(), "vibration", "Bereich Steuerung: Vibration")
	eq(o.value_text("vibration"), "⯇ an ⯈", "Vibration Standard an")
	o.handle(&"accept")
	eq(o.values.vibration, false, "A schaltet Vibration aus")
	o.handle(&"accept")
	o.handle(&"down")
	eq(o.current_row(), "keys", "nach der Vibration: Tastenbelegung")
	# Bereiche (25.12.2026): Ton, Spiel, Steuerung, Bild; rechts stehen nur die Zeilen des Bereichs der Auswahl.
	eq(o._groups.map(func(g): return g.id), ["ton", "spiel", "steuerung", "grafik", "anzeige"], "Bereiche ohne „Mehr“ (nur im Hauptmenü)")
	eq([o._first, o._list.get_children().filter(func(c): return not c.is_queued_for_deletion()).size()], [7, 2], "Steuerung zeigt Vibration und Tastenbelegung")
	o.handle(&"rb")
	eq(o.current_row(), "window_mode", "RB: nächster Bereich (Grafik)")
	o.handle(&"rb")
	eq(o.current_row(), "language", "RB: Anzeige")
	o.handle(&"rb")
	eq(o.current_row(), "music", "RB im Kreis: Ton")
	o.handle(&"lb")
	eq(o.current_row(), "language", "LB im Kreis zurück: Anzeige")
	o.handle(&"lb")
	o.handle(&"lb")
	eq(o.current_row(), "vibration", "LB: Steuerung")
	# Klick auf einen Bereich (hover merkt ihn, der Klick kommt als „cat“): erste Zeile des Bereichs.
	o._hover_cat = 1
	o.handle(&"cat")
	eq(o.current_row(), "open_res", "Klick auf „Spiel“: erste Zeile des Bereichs")
	o._hover_cat = -1
	o.handle(&"cat")
	eq(o.current_row(), "open_res", "ohne Bereich unter dem Zeiger ändert sich nichts")
	o._hover_cat = 2
	o.handle(&"cat")
	o.handle(&"down")
	for k in 9:
		o.handle(&"up")
	eq(o.current_row(), "back", "Hoch im Kreis bis Zurück")
	o.handle(&"accept")
	eq(got.size(), 1, "Zurück schließt")
	if got.size() == 1:
		var want := Settings.defaults()
		want.merge({"music": 0, "sfx": 5, "open_res": true, "hold_to_show": true, "board": "standard"}, true)
		eq(got[0], want, "Werte beim Schließen")
	o.handle(&"back")
	eq(got.size(), 2, "B schließt ebenfalls")
	# Bereich „Anzeige“ (bis 25.12.2026 eine Unterseite): steht direkt in den Optionen, über „Zurück“.
	o.handle(&"up")
	eq(o.current_row(), "reduce_motion", "über Zurück: letzte Zeile der Anzeige")
	for k in 4:
		o.handle(&"up")
	eq(o.page, "main", "Anzeige ist ein Bereich der Hauptseite")
	eq(o.current_row(), "language", "erste Zeile Sprache")
	eq([o._first, o._list.get_children().filter(func(c): return not c.is_queued_for_deletion()).size()], [o.rows.find("language"), 5], "rechts stehen genau die fünf Zeilen der Anzeige")
	o.handle(&"right")
	eq(o.values.language, "de", "Systemsprache -> Deutsch")
	o.handle(&"down")
	o.handle(&"right")
	eq(o.values.ui_scale, 110, "UI-Größe 110 %")
	eq(is_equal_approx((Engine.get_main_loop() as SceneTree).root.content_scale_factor, 1.1), true, "UI-Größe angewandt")
	# Bereich „Grafik“ (Mattis 18.12.; bis 25.12.2026 eine Unterseite)
	o.handle(&"lb")
	var gi: int = o.rows.find("window_mode")
	eq(o.rows.slice(gi, gi + 6), ["window_mode", "resolution", "quality", "msaa", "vsync", "fps_limit"], "Zeilen des Bereichs Grafik")
	eq(o.current_row(), "window_mode", "erste Zeile Fenstermodus")
	eq(o.values.window_mode, "borderless", "erster Start: randlos in Bildschirmgröße")
	eq([Settings.toggled_window_mode("borderless"), Settings.toggled_window_mode("fullscreen"), Settings.toggled_window_mode("window")],
		["window", "window", "borderless"], "F11 schaltet Vollbild <-> Fenster")
	o.handle(&"right")
	eq(o.values.window_mode, "window", "randlos -> Fenster")
	o.handle(&"right")
	eq(o.values.window_mode, "fullscreen", "Fenster -> Vollbild")
	o.handle(&"right")
	eq(o.value_text("window_mode"), "⯇ Randloses Fenster ⯈", "randloses Fenster")
	o.handle(&"down")
	o.handle(&"right")
	eq(o.values.resolution, "1600x900", "Auflösung weiter")
	eq(o.value_text("resolution"), "⯇ 1600 × 900 ⯈", "Auflösung lesbar")
	var win := (Engine.get_main_loop() as SceneTree).root
	o.handle(&"down")
	eq([o.value_text("quality"), o.value_text("msaa")], ["⯇ Hoch ⯈", "⯇ 4× ⯈"], "Standard: Hoch mit 4-facher Glättung")
	o.handle(&"right")
	eq([o.values.quality, o.values.msaa], ["low", 0], "Niedrig schaltet die Kantenglättung aus")
	eq(win.msaa_3d, Viewport.MSAA_DISABLED, "Grafikstufe sofort angewandt")
	eq([Settings.scale_3d(0.75, 800), Settings.scale_3d(0.75, 2160)], [1.0, 0.75], "3D-Auflösung sinkt nur über 1080p")
	o.handle(&"down")
	o.handle(&"right")
	eq([o.values.quality, o.values.msaa, win.msaa_3d], ["low", 2, Viewport.MSAA_2X], "Kantenglättung einzeln wählbar")
	o.handle(&"down")
	o.handle(&"accept")
	eq(o.values.vsync, false, "VSync aus")
	o.handle(&"down")
	o.handle(&"left")
	eq(o.values.fps_limit, 144, "Bildratenlimit links von unbegrenzt = 144")
	eq(Engine.max_fps, 144, "Limit sofort angewandt")
	# Einzige Unterseite: Tastenbelegung. B führt von dort zurück, ohne zu schließen.
	o._index = o.rows.find("keys")
	o.handle(&"accept")
	eq(o.page, "keys", "A öffnet die Tastenbelegung")
	o.handle(&"back")
	eq(o.page, "main", "B führt zur Hauptseite zurück")
	eq(o.current_row(), "keys", "Auswahl wieder auf Tastenbelegung")
	eq(got.size(), 2, "B auf der Unterseite schließt nicht")
	o.free()
	Settings.apply_display(Settings.defaults())
	eq(Engine.max_fps, 0, "Standard: kein Limit")
	eq([win.msaa_3d, win.scaling_3d_scale], [Viewport.MSAA_4X, 1.0], "Standard: 4-fache Glättung, volle 3D-Auflösung")
	var bad_q := Settings.sanitize({"quality": "ultra", "msaa": 3})
	eq([bad_q.quality, bad_q.msaa], ["high", 4], "kaputte Grafikwerte -> Standard")
	var bad_d := Settings.sanitize({"window_mode": "kino", "resolution": "12x3", "vsync": 1, "fps_limit": 77, "ui_scale": 300})
	eq([bad_d.window_mode, bad_d.resolution, bad_d.vsync, bad_d.fps_limit, bad_d.ui_scale], ["borderless", "1280x720", true, 0, 100], "kaputte Anzeigewerte -> Standard")
	eq(Settings.resolution_size("1920x1080"), Vector2i(1920, 1080), "Auflösung zerlegen")
	Settings.apply_audio(Settings.defaults())


func test_pause_menu() -> void:
	var pm = PauseMenu.new()
	pm.cfg = cfg
	root.add_child(pm)
	var resumed := [0]
	var quit := [0]
	pm.resumed.connect(func(): resumed[0] += 1)
	pm.quit_confirmed.connect(func(): quit[0] += 1)
	eq(pm.page, "main", "Startseite")
	# Gruppen (25.12.2026): Weiter | Regeln … Optionen | diese Partie | Verlassen – jede Gruppe beginnt mit Abstand.
	var grouped: Array = pm._widget._items.filter(func(it): return it.get("group", false)).map(func(it): return it.id)
	eq(grouped[0], "rules", "Pause: nach „Weiter“ beginnt die Gruppe zum Nachschlagen")
	eq(grouped[-1], "quit", "Pause: die letzte Gruppe beginnt mit „Zurück zum Hauptmenü“")
	var live: Array = pm._widget._list.get_children().filter(func(c): return not c.is_queued_for_deletion())
	eq(live.size(), pm._widget._items.size(), "Pause: je Eintrag genau eine Zeile (der Abstand ist keine eigene Zeile)")
	eq(live.filter(func(c): return c is MarginContainer).size(), grouped.size(), "Pause: Abstand nur vor den Gruppen")
	pm.handle(&"down")
	pm.handle(&"accept")
	eq(pm.page, "rules", "Regeln")
	pm.handle(&"back")
	eq(pm.page, "main", "Regeln -> zurück")
	var hist := [0]
	pm.history_requested.connect(func(): hist[0] += 1)
	pm.handle(&"down")
	pm.handle(&"accept")
	eq(hist[0], 1, "Verlauf gewählt")
	pm.show_main("history")
	pm.handle(&"down")
	pm.handle(&"accept")
	eq(pm.page, "options", "Optionen im Pausemenü")
	var changed := [{}]
	pm.options_changed.connect(func(v: Dictionary): changed[0] = v)
	var open_before := bool(pm._widget.values.open_res)
	for k in 3:
		pm.handle(&"down")
	eq(pm._widget.current_row(), "open_res", "Optionen: Zeile Rohstoffe offen")
	pm.handle(&"accept")
	pm.handle(&"back")
	eq(pm.page, "main", "Optionen -> zurück")
	eq(bool(changed[0].get("open_res", open_before)), not open_before, "Optionen: Änderung gemeldet")
	eq(bool(pm.settings.open_res), not open_before, "Optionen: Pausemenü merkt sich die Werte")
	pm.handle(&"down")
	pm.handle(&"accept")
	eq(pm.page, "confirm", "Sicherheitsfrage")
	pm.handle(&"accept")
	eq(pm.page, "main", "Nein -> zurück")
	eq(quit[0], 0, "Nein verlässt nicht")
	eq(pm.page, "main", "Auswahl steht wieder auf Hauptmenü")
	pm.handle(&"accept")
	pm.handle(&"down")
	pm.handle(&"accept")
	eq(quit[0], 1, "Ja verlässt")
	pm.handle(&"start")
	eq(resumed[0], 1, "+ setzt fort")
	pm.show_main()
	pm.handle(&"back")
	eq(resumed[0], 2, "B auf der Startseite setzt fort")
	check(rules_page_texts(cfg).has("Ziel: %d Siegpunkte" % int(cfg.win_points)), "Ziel aus Konfiguration")
	# Kosten stehen als Münzen da: je Rohstoff so viele wie in der Konfiguration, auch nach einer Änderung.
	var dear: Dictionary = cfg.duplicate(true)
	dear.costs.city = {"ore": 4, "grain": 2}
	for c in [cfg, dear]:
		var want := 0
		for k in c.costs:
			want += int(c.costs[k].get("ore", 0))
		eq(rules_page_icons(c).count("res:%d" % Res.ORE), want, "Regeltafel: Erz-Münzen aus Konfiguration")
	# Neu starten und Spiel beenden: Reihenfolge wie im Hauptmenü (Beenden ganz unten), Sicherheitsfrage mit „Nein“
	# vorgewählt; Nein und B führen auf denselben Knopf zurück, erst Ja meldet.
	var ids := func() -> Array: return pm._widget._items.map(func(it): return it.id)
	pm.show_main()
	eq(ids.call().slice(-2), ["quit", "exit"], "„Spiel beenden“ unter „Zurück zum Hauptmenü“")
	check(not ids.call().has("restart"), "ohne Revanche kein „Neu starten“")
	pm.can_restart = true
	pm.show_main()
	eq(ids.call().slice(-3), ["restart", "quit", "exit"], "„Neu starten“ vor dem Verlassen")
	var restarted := [0]
	var exited := [0]
	pm.restart_confirmed.connect(func(): restarted[0] += 1)
	pm.exit_confirmed.connect(func(): exited[0] += 1)
	for id in ["restart", "exit"]:
		pm.show_main(id)
		pm.handle(&"accept")
		eq(pm.page, id, "%s: Sicherheitsfrage" % id)
		eq(pm._widget.current().get("id"), "no", "%s: „Nein“ vorgewählt" % id)
		pm.handle(&"accept")
		eq([pm.page, pm._widget.current().get("id")], ["main", id], "%s: Nein -> zurück auf den Knopf" % id)
		pm.handle(&"accept")
		pm.handle(&"back")
		eq([pm.page, pm._widget.current().get("id")], ["main", id], "%s: B -> zurück auf den Knopf" % id)
		eq([restarted[0], exited[0]], [0, 0], "%s: Nein und B lösen nichts aus" % id)
	pm.show_main("restart")
	pm.handle(&"accept")
	pm.handle(&"down")
	pm.handle(&"accept")
	eq(restarted[0], 1, "Ja startet neu")
	pm.exit_question = "Spiel beenden? Die Partie wird gespeichert (Platz 2)."
	pm.show_main("exit")
	pm.handle(&"accept")
	eq(pm._widget._title.text, "Spiel beenden?", "Kopf: nur die Frage")
	# Rot warnt nur, wenn etwas verloren geht.
	var roles: Array = []
	for v in [[false, false], [true, false], [true, true]]:
		pm.can_save = v[0]
		pm.leaving_loses = v[1]
		for ask in [pm.show_confirm, pm.show_exit_confirm]:
			ask.call()
			roles.append(str(pm._widget._items[1].role))
	eq(roles, ["nein", "nein", "neutral", "neutral", "nein", "nein"], "Ja ist rot ohne Speichern oder mit Verlust")
	pm.can_save = false
	pm.leaving_loses = false
	pm.show_exit_confirm()
	eq(pm._widget._note.text, "Die Partie wird gespeichert (Platz 2).", "darunter die Folge: Speichern")
	var loc := TranslationServer.get_locale()
	load("res://scripts/core/i18n.gd").apply("en")
	pm._widget.setup(pm.exit_question, [])
	eq([pm._widget._title.text, pm._widget._note.text], ["Quit the game?", "The game will be saved (slot 2)."], "Englisch: Frage und Folge getrennt")
	load("res://scripts/core/i18n.gd").apply("de")
	TranslationServer.set_locale(loc)
	pm.show_main("exit")
	pm.handle(&"accept")
	eq(pm._widget.split_question("Spiel beenden?"), PackedStringArray(["Spiel beenden?", ""]), "Frage ohne Folge bleibt ganz")
	eq(pm._widget.split_question("Pause – Anna"), PackedStringArray(["Pause – Anna", ""]), "Kopf ohne Frage bleibt ganz")
	pm.handle(&"down")
	pm.handle(&"accept")
	eq(exited[0], 1, "Ja beendet")
	pm.free()


# --- Bot-Gewichte ----------------------------------------------------------------

func test_bot_weights() -> void:
	var d: Dictionary = Bot.default_weights()
	eq(d.size(), Bot.WEIGHT_SPEC.size(), "alle Gewichte haben einen Standard")
	for k in Bot.WEIGHT_SPEC:
		var spec: Array = Bot.WEIGHT_SPEC[k]
		check(float(spec[1]) <= float(spec[0]) and float(spec[0]) <= float(spec[2]), "Standard %s in den Grenzen" % k)
	var c: Dictionary = Bot.clamp_weights({"settlement_bias": 99.0, "harbor": -5.0, "unbekannt": 1.0})
	eq(c.settlement_bias, float(Bot.WEIGHT_SPEC.settlement_bias[2]), "nach oben begrenzt")
	eq(c.harbor, float(Bot.WEIGHT_SPEC.harbor[1]), "nach unten begrenzt")
	check(not c.has("unbekannt"), "unbekannte Schlüssel fallen weg")
	eq(c.res_ore, 1.0, "fehlende Schlüssel = Standard")
	eq(Bot.load_weights("res://data/gibt_es_nicht.json"), {}, "fehlende Datei = Standard-Bot")
	# Standardgewichte spielen exakt wie ohne Gewichte (gleiche Partien, gleiche Sieger).
	var none: Dictionary = Sim.run_games(10, 77, false, "", {})
	var all_default := {}
	for id in Sim.PEOPLES:
		all_default[id] = Bot.default_weights()
	var same: Dictionary = Sim.run_games(10, 77, false, "", all_default)
	eq(same.wins, none.wins, "Standardgewichte = bisheriges Verhalten")
	eq(same.avg_turns, none.avg_turns, "gleiche Zuglängen")
	# Mutation bleibt in den Grenzen und verändert etwas.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var m: Dictionary = Evolve.mutate(d, 0.3, rng)
	var changed := false
	for k in Bot.WEIGHT_SPEC:
		var spec: Array = Bot.WEIGHT_SPEC[k]
		check(m[k] >= float(spec[1]) and m[k] <= float(spec[2]), "Mutation %s in den Grenzen" % k)
		if m[k] != d[k]:
			changed = true
	check(changed, "Mutation ändert Gewichte")
	# Andere Gewichte wirken sich auf das Spiel aus.
	var odd := all_default.duplicate(true)
	odd.bergvolk.settlement_bias = 3.0
	odd.bergvolk.res_ore = 0.0
	var diff: Dictionary = Sim.run_games(10, 77, false, "", odd)
	check(diff.avg_turns != none.avg_turns or diff.wins != none.wins, "Gewichte verändern das Spiel")
	# Die eingecheckte Datei (falls vorhanden) passt zu WEIGHT_SPEC.
	if FileAccess.file_exists(Bot.WEIGHTS_PATH):
		var loaded: Dictionary = Bot.load_weights()
		for id in Sim.PEOPLES:
			check(loaded.has(id), "bot_weights.json enthält %s" % id)
	# Sicheres Ersetzen: alte Fassung bleibt erhalten, wenn das Ersetzen scheitert.
	var dir := "user://test_evolve_replace_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var target := dir + "/w.json"
	for p in [target, target + ".bak", target + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var defaults := {}
	for id in Sim.PEOPLES:
		defaults[id] = Bot.default_weights()
	check(Evolve.save_weights(defaults, target), "Gewichte gespeichert")
	var first := FileAccess.get_file_as_string(target)
	check(not Evolve._replace(dir + "/fehlt.tmp", target, true), "Ersetzen ohne Quelle scheitert")
	eq(FileAccess.get_file_as_string(target), first, "alte Fassung bleibt bei fehlgeschlagenem Ersetzen")
	defaults.bergvolk.harbor = 1.5
	check(Evolve.save_weights(defaults, target), "zweites Speichern")
	eq(FileAccess.get_file_as_string(target + ".bak"), first, "vorige Fassung liegt als .bak bereit")
	check(not FileAccess.file_exists(target + ".tmp"), "keine .tmp-Reste")
	eq(Bot.load_weights(target).bergvolk.harbor, 1.5, "neue Fassung wird geladen")


## Kartenzahl in Menüs („Von wem ziehst du?“): Einzahl bei genau einer Karte (Fehlersuche: „1 Karten“).
func test_card_count_text() -> void:
	eq(UiThemeScript.cards(1), "1 Karte", "1 Karte")
	eq(UiThemeScript.cards(0), "0 Karten", "0 Karten")
	eq(UiThemeScript.cards(3), "3 Karten", "3 Karten")
	# Keine fest verdrahtete Mehrzahl hinter einer Kartenzahl in den Auswahlmenüs mehr.
	for path in ["res://scripts/game/game_screen.gd", "res://scripts/game/tutorial.gd"]:
		var src := FileAccess.get_file_as_string(path)
		check(not src.contains("%d Karten)"), "%s: Kartenzahl über UiTheme.cards" % path)


## Brett vollständig sichtbar: Bei jeder Brettgröße und Bildbreite passen alle Feldecken in den Bereich,
## den die Oberfläche frei lässt (Aktionsmenü rechts, linke Spalte, Spielerleiste, Handkarten).
## Osterei (designkonzept.md, Abschnitt 8): jedes Brett hat genau ein Bauwagen-Feld, und das ist ein Wald;
## über viele Bretter landet er nicht immer auf demselben Feld.
func test_easter_egg_one_forest() -> void:
	var spots := {}
	for seed_v in 200:
		var g = Game.new()
		g.setup(Game.load_config("res://data/balance.json", "standard"), ["handelsliga", "bergvolk", "waldlaeufer"], seed_v)
		var bv = BoardView.new()
		bv._board = g.board
		var i: int = bv._easter_egg_hex()
		check(i >= 0 and g.board.hexes[i].terrain == "forest", "Seed %d: Bauwagen auf Wald (Feld %d)" % [seed_v, i])
		eq(bv._easter_egg_hex(), i, "Seed %d: Bauwagen-Feld bleibt gleich" % seed_v)
		spots[i] = true
		bv.free()
	check(spots.size() > 3, "Bauwagen steht nicht immer auf demselben Feld (%d Felder)" % spots.size())


## Spiel-HUD im UI-Kit: Spielerspalte mit Medaillon (statt Volksform) und Kartenrücken, Anker für Effekte
## gleich nach dem Neuaufbau gültig, Aktionen mit Symbolen und Kosten, alle Symbole vorhanden.
## HUD aufgeräumt (Mattis 18.12.): leere Kartenplätze gestrichelt, Leiste ohne Textzeile, keine feste
## Aufforderungszeile, Ereignisse als Band (laufen ab und verschwinden).
func test_hud_cleanup() -> void:
	const ActionBar = preload("res://scripts/ui/action_bar.gd")
	const EventRibbon = preload("res://scripts/ui/event_ribbon.gd")
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5)
	var hud = Hud.new()
	root.add_child(hud)
	if hud._players_row == null:
		hud._ready()
	g.players[0].dev_cards.clear()
	hud.show_hand(g, 0)
	var slots := 0
	for c in hud._hand_dev.get_children():
		slots += 1 if c.get_script() == preload("res://scripts/ui/card_slot.gd") else 0
	eq(slots, Hud.DEV_SLOTS, "Hand ohne Karten: gestrichelte Plätze")
	g.players[0].dev_cards.append({"type": "guard", "turn": 0})
	hud.show_hand(g, 0)
	eq(hud._hand_dev.get_child_count(), Hud.DEV_SLOTS, "eine Karte + ein Platz")
	hud.set_prompt("Spieler: Bauen, handeln – dann Zug beenden.")
	check(not hud._prompt.visible, "keine feste Aufforderungszeile oben")
	eq(hud._prompt.text, "Spieler: Bauen, handeln – dann Zug beenden.", "Text bleibt für Tests/Vorlesen")
	hud.cue("Setze deine erste Siedlung.", 0)
	eq(hud.cue_text(), "Setze deine erste Siedlung.", "Hinweis als Band")
	var first_color: Color = hud._cue.accent
	hud.cue("Setze deine erste Siedlung.", 1)
	check(hud._cue.accent != first_color, "gleicher Text für den nächsten Spieler: Band in seiner Farbe")
	hud.toast("Nichts zum Zurücknehmen.", 1.0)
	check(hud._toast.visible and hud._toast.text == "Nichts zum Zurücknehmen.", "Meldung als Band sichtbar")
	for i in 120:
		hud._process(1.0 / 60.0)
	check(not hud._toast.visible, "Meldung nach ihrer Zeit weg")
	var bar = ActionBar.new()
	bar.setup("Handeln", [{"id": "a", "text": "Bank", "icon": "bank", "hint": "4:1"}, {"id": "b", "text": "Zug beenden", "primary": true}])
	check(not bar.get_child(0).get_node("HeadRow").visible, "Leiste: keine Textzeile über den Knöpfen")
	eq(bar._row.alignment, BoxContainer.ALIGNMENT_CENTER, "Leiste: Knöpfe mittig")
	check(bar._row.get_child(0).tooltip_text.contains("4:1"), "Leiste: Hinweis im Tooltip")
	bar.free()
	var r = EventRibbon.new()
	root.add_child(r)
	r.title = "Längster Handelsweg!"
	r.text = "Anna · 6 Straßen"
	r.play(0.5, 0.2, 0.2)
	check(r.visible and r.size.x >= EventRibbon.MIN_W, "Band: sichtbar mit Mindestbreite")
	var n := 0
	while r.step(1.0 / 60.0):
		n += 1
	check(not r.visible and n <= 60, "Band: läuft nach rein+halten+raus ab (%d Bilder)" % n)
	r.free()
	hud.queue_free()


func test_hud_kit() -> void:
	const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
	const Medallion = preload("res://scripts/ui/medallion.gd")
	const GameCard = preload("res://scripts/ui/game_card.gd")
	const ActionBar = preload("res://scripts/ui/action_bar.gd")
	for name in SymbolIcon.ACTION.values() + SymbolIcon.DEV.values():
		if name in ["sanduhr", "schild", "fund"]:
			continue  # im Code gezeichnet
		check(SymbolIcon.texture(name) != null, "Symbol %s vorhanden" % name)
	for id in P4:
		check(Medallion.avatar(id) != null or Crest.texture(id) != null, "%s: Porträt oder Wappen als Platzhalter" % id)
		eq(Medallion.avatar_path(id), "res://assets/portraits/%s.webp" % id, "%s: Porträt austauschbar über eine Datei" % id)
		check(Medallion.avatar(id) != null, "%s: Low-Poly-Porträt vorhanden" % id)
	for st in ["normal", "hover", "focus", "pressed", "disabled"]:
		for role in ["neutral", "haupt", "ja", "nein"]:
			var kb = UiThemeScript.button_box(st, UiThemeScript.R_M, role)
			check(kb is StyleBox and kb.get_script() == UiThemeScript.KtBox, "Knopfzustand %s (%s)" % [st, role])
			eq(kb.get_minimum_size(), UiThemeScript.button_box("normal").get_minimum_size(), "Knopf %s/%s: Zustand ändert die Größe nicht" % [st, role])
			var kt_text: Color = UiThemeScript.button_text(st, role)
			for kt_bg in [kb.bg_color, kb._edge()]:
				check(UiThemeScript.contrast(kt_text, kt_bg) >= 4.5, "Knopf %s/%s: Text lesbar (%.1f)" % [st, role, UiThemeScript.contrast(kt_text, kt_bg)])
	check(UiThemeScript.button_box("focus").focus and not UiThemeScript.button_box("normal").focus, "Gewählt: zweite Außenlinie mit Rauten")
	check(UiThemeScript.button_box("pressed").pressed and UiThemeScript.button_box("pressed").shadow_size == 0.0, "Gedrückt: Schatten innen, außen keiner")
	check(UiThemeScript.frame_box() == UiThemeScript.frame_box(), "Rahmen wird zwischengespeichert")

	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5)
	var hud = Hud.new()
	root.add_child(hud)
	if hud._players_row == null:
		hud._ready()
	g.active = 2
	g.players[1].res = [2, 1, 0, 0, 3]
	hud.update_players(g)
	var tiles: Array = hud._players_row.get_children()
	eq(tiles.size(), 4, "eine Tafel je Spieler")
	var has_med := false
	var has_shape := false
	for c in tiles[0].get_children():
		has_med = has_med or c is Medallion
		has_shape = has_shape or c.get_script() == load("res://scripts/ui/volk_symbol.gd")
	check(has_med and not has_shape, "Spielertafel: Medaillon statt Volksform")
	var card = null
	for c in tiles[1].get_children():
		if c is GameCard:
			card = c
	check(card != null and card.face == "back" and card.count == 6, "Kartenrücken mit Kartenzahl (6)")
	# Neuaufbau nur bei Änderung: gleiche Anzeige -> dieselben Tafeln, andere Kartenzahl -> nur diese Tafel neu.
	hud.update_players(g)
	var same: Array = hud._players_row.get_children()
	check(same[0] == tiles[0] and same[3] == tiles[3], "unveränderte Tafeln bleiben stehen")
	# Kartenzahl ändert sich ohne Neuaufbau (zählt bei jeder ankommenden Karte), nur die Zahl auf dem Rücken.
	g.players[3].res = [1, 0, 0, 0, 0]
	hud.update_players(g)
	var after: Array = hud._players_row.get_children()
	check(after[3] == tiles[3] and after[0] == tiles[0], "andere Kartenzahl: Tafel bleibt stehen")
	eq(int(after[3].get_node("CardBack").count), 1, "andere Kartenzahl: Zahl auf dem Kartenrücken neu")
	# Mehr Siegpunkte (eine Siedlung): die Tafel bleibt stehen, nur die Zahl der Stern-Plakette ändert sich.
	var free_spot: int = g.valid_settlement_spots(3)[0] if not g.valid_settlement_spots(3).is_empty() else g.board.vertices.size() - 1
	g.buildings[free_spot] = {"player": 3, "city": false}
	hud.update_players(g)
	var after2: Array = hud._players_row.get_children()
	check(after2[3] == tiles[3] and after2[0] == tiles[0], "mehr Siegpunkte: Tafel bleibt stehen")
	var vp_label: Label = after2[3].find_child("VpPlaque", true, false).find_children("*", "Label", true, false)[0]
	eq(vp_label.text, str(g.public_vp(3)), "mehr Siegpunkte: Zahl auf der Stern-Plakette neu")
	# Neuer Marker (Handelsweg): nur diese Tafel wird neu gebaut.
	var road_was: int = g.longest_road_holder
	g.longest_road_holder = 3
	hud.update_players(g)
	var after3: Array = hud._players_row.get_children()
	check(after3[3] != tiles[3] and after3[0] == tiles[0], "nur die Tafel mit neuem Marker wird neu gebaut")
	g.longest_road_holder = road_was
	g.buildings.erase(free_spot)
	hud.update_players(g)
	after = hud._players_row.get_children()
	eq(after.size(), 4, "weiterhin eine Tafel je Spieler")
	tiles = after
	var a1: Vector2 = hud.player_anchor(1)
	var r1: Rect2 = hud.player_rect(1)
	check(r1.has_point(a1), "Anker liegt in der Tafel")
	check(hud.player_rect(2).position.x > r1.position.x, "Tafel am Zug rückt ein")
	# Zugwechsel: alle Tafeln bleiben stehen (nur Rahmen, Name und Einrückung ändern sich), die neue rückt ein.
	var act_was: int = g.active
	g.active = (act_was + 1) % 4
	hud.update_players(g)
	check(hud._players_row.get_children() == tiles, "Zugwechsel: Tafeln bleiben stehen")
	check(hud.player_rect(g.active).position.x > hud.player_rect(act_was).position.x, "Zugwechsel: neue Tafel am Zug rückt ein")
	check(tiles[g.active].has_meta("studs") and not tiles[act_was].has_meta("studs"), "Zugwechsel: Beschläge wandern mit")
	g.active = act_was
	hud.update_players(g)
	check(hud.player_rect(3).position.y > r1.end.y, "Tafeln untereinander")
	eq(hud.player_anchor(9), Vector2.INF, "kein Anker ohne Spieler")
	check(r1.end.x <= Hud.BOARD_MARGINS[0] + 0.5, "Spalte links vom Brett")

	var bar = ActionBar.new()
	bar.setup("", [{"id": "city", "text": "Stadt", "icon": "stadt", "cost": [0, 0, 0, 2, 3], "have": [0, 0, 0, 2, 1], "enabled": false},
		{"id": "end", "text": "Zug beenden", "icon": "sanduhr", "primary": true}])
	var chips: Array = bar._row.get_child(0).find_children("Cost", "", true, false)
	check(chips.size() == 1, "Kostenreihe am Bauknopf")
	var by_res := {}
	if chips.size() == 1:
		for c in chips[0].get_children():
			by_res[c.res] = c
	eq(by_res.size(), 2, "Kosten als Rohstoffsymbole (je Rohstoff eins)")
	if by_res.size() == 2:
		eq(by_res[3].need, 2, "Menge am Symbol")
		eq(by_res[3].missing(), 0, "vorhandener Rohstoff nicht markiert")
		eq(by_res[4].missing(), 2, "fehlender Rohstoff mit Fehlmenge")
	eq(bar._row.get_child(0).custom_minimum_size, ActionBar.TILE, "klassische Kachel in den eigenen Maßen")
	eq(preload("res://scripts/ui/cost_chip.gd").missing_text([0, 0, 0, 2, 1], [0, 0, 0, 2, 3]), "fehlt: 2 Erz", "Grund nennt die Fehlmenge")
	check(bar._row.get_child(1).custom_minimum_size.x > bar._row.get_child(0).custom_minimum_size.x, "Zug beenden ist der große Knopf")
	# Neue Einträge nach einer Eingabe: Schaltflächen bleiben stehen, wenn sich nur Bestand/Freigabe ändern;
	# nur eine geänderte Schaltfläche wird neu gebaut.
	var cells: Array = bar._row.get_children()
	bar.setup("", [{"id": "city", "text": "Stadt", "icon": "stadt", "cost": [0, 0, 0, 2, 3], "have": [0, 0, 0, 2, 3], "enabled": true},
		{"id": "end", "text": "Zug beenden", "icon": "sanduhr", "primary": true}])
	check(bar._row.get_children() == cells, "nur Bestand und Freigabe anders: Schaltflächen bleiben stehen")
	var chip_city = bar._row.get_child(0).find_child("Cost", true, false).get_child(1)
	eq(chip_city.missing(), 0, "Bestand an der stehenden Schaltfläche nachgezogen")
	bar.setup("", [{"id": "city", "text": "Stadt", "icon": "stadt", "cost": [0, 0, 0, 2, 3], "have": [0, 0, 0, 2, 3], "enabled": true},
		{"id": "end", "text": "Zug beenden", "icon": "sanduhr", "primary": true, "hint": "neu"}, {"id": "x", "text": "Mehr", "icon": "stadt"}])
	var cells2: Array = bar._row.get_children()
	check(cells2.size() == 3 and cells2[0] == cells[0] and cells2[1] == cells[1], "neue Schaltfläche am Ende, die anderen bleiben")
	bar.setup("", [{"id": "end", "text": "Zug beenden", "icon": "sanduhr", "primary": true}])
	check(bar._row.get_child_count() == 1 and bar._row.get_child(0) != cells[1] and bool(bar._row.get_child(0).get_meta("item").get("primary")), "anderer Eintrag an der Stelle: neu gebaut")
	bar.free()
	hud.free()


## Volksfähigkeit auf einen Blick: bereit, gesperrt, lädt auf der Kachel; Ring an jeder Spielertafel; einmaliges
## Aufleuchten beim Bereitwerden, das auf das Abdeckbild wartet.
func test_ability_mark() -> void:
	var TurnActions = preload("res://scripts/game/turn_actions.gd")
	var AbilityMark = preload("res://scripts/ui/ability_mark.gd")
	var ActionBar = preload("res://scripts/ui/action_bar.gd")
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json"), ["handelsliga", "bergvolk", "waldlaeufer"], 3)
	g.phase = Game.Phase.MAIN
	g.active = 0
	var cd: int = g.ability_cooldown(0)
	for c in [["loading", cd - 1, 2], ["blocked", cd, 0], ["ready", cd, 2]]:
		g.players[0].ability_charge = c[1]
		g.players[0].res.assign([c[2], 0, 0, 0, 0])
		var bar = ActionBar.new()
		bar.setup("", TurnActions.items(g, 0))
		var mark = bar.find_child("AbilityMark", true, false)
		check(mark != null and mark.state() == c[0], "Kachel der Fähigkeit: %s" % c[0])
		var ids: Array = bar._items.map(func(it): return it.id)
		eq(bar._row.get_child(ids.find("ability")).custom_minimum_size, ActionBar.TILE, "Kachel bleibt gleich groß (%s)" % c[0])
		bar.free()
	check(AbilityMark.Crest.gray("bergvolk") != null, "graues Wappen")
	# Formen in einem Aufruf: ein Stapel mit gültigen Ecken; die Marke baut ihn nur nach einer Änderung neu.
	var stapel = preload("res://scripts/ui/form_stapel.gd").new()
	stapel.kreis(Vector2(20, 20), 10.0, Color.RED)
	stapel.bogen(Vector2(20, 20), 10.0, 0.0, PI, 12, Color.BLUE, 3.0)
	stapel.rechteck(Rect2(0, 0, 4, 4), Color.WHITE)
	check(stapel.ecken.size() % 3 == 0 and stapel.punkte.size() == stapel.farben.size(), "Formen-Stapel: ganze Dreiecke, je Ecke eine Farbe")
	check(Array(stapel.ecken).max() == stapel.punkte.size() - 1 and Array(stapel.ecken).min() == 0, "Formen-Stapel: Ecken im Bereich")
	var ring = AbilityMark.make("bergvolk", Color.RED, 1, 4, 58.0, true, true)
	ring._forme()
	var erst = ring._ring
	ring._forme()
	check(ring._ring == erst and ring._hinten == ring._ring, "Ring am Porträt: ein Stapel, bleibt ohne Änderung stehen")
	ring.charge = 2
	ring._forme()
	check(ring._ring != erst, "Ring am Porträt: nach einem Zug neu gebaut")
	ring.free()

	var hud = Hud.new()
	root.add_child(hud)
	if hud._players_row == null:
		hud._ready()
	var heard: Array = []
	hud.ability_ready.connect(func(p): heard.append(p))
	var states := func() -> Array: return range(3).map(func(i): return hud._players_row.get_child(i).get_node("AbilityMark").state())
	g.players[1].ability_charge = g.ability_cooldown(1) - 1
	g.players[2].ability_charge = 0
	hud.update_players(g)
	eq(states.call(), ["ready", "loading", "loading"], "Ring an jeder Tafel")
	hud._process(1.0)
	eq(heard, [], "schon beim Laden bereit: kein Aufleuchten")
	g.players[1].ability_charge += 1
	g.players[2].ability_charge += 1
	hud.update_players(g)
	hud.show_overlay("Bergvolk ist am Zug", "")
	hud._process(1.0)
	eq(heard, [], "hinter dem Abdeckbild noch nicht")
	hud.hide_overlay()
	hud._process(1.0)
	hud._process(1.0)
	eq(heard, [1], "genau einmal, nur wer bereit wurde")
	hud.free()



## Wappenschild am Porträt der Spielertafel: liegt über dem Ladering der Volksfähigkeit (sonst schnitt der Ring quer
## durchs Wappen) und wird von nichts danach Gezeichnetem überdeckt; bei 2, 3 und 4 Spielern, mit und ohne Ring.
func test_tile_shield_above_ring() -> void:
	var Medallion = preload("res://scripts/ui/medallion.gd")
	for n in [2, 3, 4]:
		for charged in [0, 99]:
			var g = Game.new()
			g.setup(Game.load_config("res://data/balance.json"), P4.slice(0, n), 5)
			g.phase = Game.Phase.MAIN
			for pl in g.players:
				pl.ability_charge = mini(charged, g.ability_cooldown(pl.index))
			var hud = Hud.new()
			root.add_child(hud)
			if hud._players_row == null:
				hud._ready()
			hud.update_players(g)
			for i in n:
				var tile: Control = hud._players_row.get_child(i)
				var med = tile.get_node("TileMedallion")
				var mark = tile.get_node_or_null("AbilityMark")
				var crest = tile.get_node_or_null("TileShield")
				var tag := "%d Spieler, Tafel %d, Ladung %d" % [n, i, charged]
				if mark == null:
					check(crest == null and med.shield, "ohne Ring zeichnet das Medaillon das Schild (%s)" % tag)
					continue
				check(crest != null and not med.shield, "Schild als eigene Lage (%s)" % tag)
				if crest == null:
					continue
				check(crest.get_index() > mark.get_index(), "Schild über dem Ring (%s)" % tag)
				eq(crest.position, med.position, "Schild an der Stelle des Medaillons (%s)" % tag)
				var r: Rect2 = Medallion.shield_rect(crest.size)
				r.position += crest.position
				check(Rect2(Vector2.ZERO, tile.size).encloses(r), "Schild ganz in der Tafel (%s)" % tag)
				for k in range(crest.get_index() + 1, tile.get_child_count()):
					var c = tile.get_child(k)
					if c is Control and c.visible:
						check(not Rect2(c.position, c.size).intersects(r), "%s überdeckt das Schild nicht (%s)" % [c.name, tag])
			hud.free()

## Handelsangebot: Bekommen/Geben als Spuren, Hand vorher -> nachher, Annehmen gesperrt, wenn nicht bezahlbar.
func test_offer_view() -> void:
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5)
	var hud = Hud.new()
	root.add_child(hud)
	if hud._overlay == null:
		hud._ready()
	var to = g.players[1]
	to.res = [0, 1, 2, 3, 1]
	hud.show_offer(g.players[0], to, [1, 1, 0, 0, 0], [0, 0, 0, 2, 0], true, "keyboard")
	check(hud.overlay_visible(), "Angebot als Überblendung")
	var extra: Control = hud._overlay_extra
	check(extra.find_child("Bekommen", true, false) != null and extra.find_child("Geben", true, false) != null, "Spuren Bekommen und Geben")
	var hand: Control = extra.find_child("Hand", true, false)
	check(hand != null, "Hand vorher -> nachher")
	if hand != null:
		eq(hand.find_child("Res0", true, false).find_child("Nachher", true, false).text, "0 → 1", "Holz kommt dazu")
		eq(hand.find_child("Res3", true, false).find_child("Nachher", true, false).text, "3 → 1", "Getreide geht weg")
		eq(hand.find_child("Res2", true, false).find_child("Nachher", true, false).text, "2", "Wolle bleibt")
	check(hud._offer_buttons[&"accept"].get_meta("enabled") == true, "bezahlbar: Annehmen frei")
	check(extra.find_child("NichtBezahlbar", true, false) == null, "bezahlbar: kein Warnhinweis")
	to.res = [0, 1, 2, 1, 0]
	hud.show_offer(g.players[0], to, [0, 0, 0, 0, 2], [0, 0, 1, 2, 1], false, "xbox")
	check(hud._offer_buttons[&"accept"].get_meta("enabled") == false, "nicht bezahlbar: Annehmen gesperrt")
	check(extra.find_child("NichtBezahlbar", true, false) != null, "nicht bezahlbar: roter Hinweis")
	var hand2: Control = extra.find_child("Hand", true, false)
	if hand2 != null:
		var grain: Control = hand2.find_child("Res3", true, false)
		eq(grain.find_child("Nachher", true, false).text, "1 → –", "fehlender Rohstoff: jetzt → –")
		check(grain.find_child("Fehlt", true, false) != null, "fehlender Rohstoff mit Warnzeichen")
	# Anordnung statt Farbe: Bekommen-Karten links (beim Anbieter), Geben-Karten rechts (bei dir).
	var get_lane: Control = extra.find_child("Bekommen", true, false)
	var give_lane: Control = extra.find_child("Geben", true, false)
	eq(get_lane.find_child("Reihe", true, false).get_child(-1).name, "Pfeil", "Bekommen: Pfeil zeigt nach rechts zu dir (hinter den Karten)")
	eq(give_lane.find_child("Reihe", true, false).get_child(0).name, "Pfeil", "Geben: Pfeil zeigt nach links zum Anbieter (vor den Karten)")
	check(get_lane.get_meta("home").x == 0.0 and give_lane.get_meta("home").x > 0.0, "Bekommen liegt links, Geben rechts")
	check(not hud._overlay.has_node("Volksband") or not hud._overlay.get_node("Volksband").visible, "Angebot ohne Zugwechsel-Band")
	var src := FileAccess.get_file_as_string("res://scripts/ui/hud.gd")
	check(not src.contains("OFFER_GET") and not src.contains("OFFER_GIVE"), "Angebot ohne Rot-Grün-Farbcode")
	eq(hud.offer_hover(Vector2(-50, -50)), &"", "Maus neben den Knöpfen: kein Befehl")
	hud.free()


func test_board_fits_free_area() -> void:
	var m: Array = Hud.BOARD_MARGINS
	for preset in ["standard", "gross", "riesig"]:
		var g = Game.new()
		g.setup(Game.load_config("res://data/balance.json", preset), ["handelsliga", "bergvolk", "waldlaeufer"], 5)
		var bv = BoardView.new()
		bv._board = g.board
		var pts: PackedVector3Array = bv.board_points()
		var land := 0
		for h in g.board.hexes:
			land += 1 if h.land else 0
		var lh := 1 if int(BoardView.coast_spots(g.board).lighthouse) >= 0 else 0
		eq(pts.size(), land * 7 + g.board.harbors.size() + lh, "%s: sechs Ecken und Gipfelpunkt je Landfeld, Anleger je Hafen, Leuchtturm" % preset)
		var cs: Dictionary = BoardView.coast_spots(g.board)
		check(int(cs.lighthouse) >= 0 and cs.boats.size() >= 2, "%s: Leuchtturm und mindestens zwei Fischerboote" % preset)
		for hx in cs.boats + [cs.lighthouse]:
			check(not g.board.hexes[hx].land, "%s: Küstenplatz im Wasser" % preset)
			for hb in g.board.harbors:
				check(int(hb.sea_hex) != hx, "%s: Küstenplatz nicht auf einem Hafen" % preset)
		for bp: Vector2 in cs.boat_pos:
			for hb in g.board.harbors:
				check(bp.distance_to(g.board.hexes[int(hb.sea_hex)].pos) >= 2.2, "%s: Fischerboot nicht neben einem Hafen" % preset)
				for vi in hb.vertices:
					check(bp.distance_to(g.board.vertices[int(vi)].pos) >= 2.2, "%s: Fischerboot weit weg vom Anleger" % preset)
		if preset == "standard":
			# Archipel: An jeder Küste kann ein Steg entstehen, also keine Deko-Fischerboote.
			var ag = load("res://scripts/archipel/a_game.gd").new()
			ag.setup(ag.load_config(), ["handelsliga", "bergvolk"], 5)
			var avm = load("res://scripts/archipel/a_view_model.gd").new()
			avm.setup(ag)
			check(BoardView.coast_spots(avm.board).boats.is_empty(), "Archipel: keine Deko-Fischerboote")
		var shape: Dictionary = bv.fit_shape()
		eq(shape.signs.size(), g.board.harbors.size(), "%s: ein Schild je Hafen" % preset)
		check(shape.points.size() < pts.size(), "%s: Fit rechnet nur mit dem Umriss" % preset)
		# 1280x720 (auch 1920x1080: gleicher sichtbarer Bereich) und ein breiteres Bild (aspect expand).
		for view in [Vector2(1280, 720), Vector2(1600, 720)]:
			# Über 16:9 steht die Oberfläche mittig eingerückt (UITheme.hud_inset).
			var inset: float = UiThemeScript.hud_inset(view)
			var free := Rect2(m[0] + inset, m[1], view.x - m[0] - m[2] - 2.0 * inset, view.y - m[1] - m[3])
			var blocks: Array = BoardView.block_rects(Hud.BOARD_BLOCKS, view)
			eq(blocks.size(), 2, "%s %s: Protokoll und Aktionsleiste als Sperrflächen" % [preset, view])
			# Aktionsleiste samt Titelzeile unten rechts (QA3 S1: Hafenschilder lagen darunter).
			var bar_rect := Rect2(inset + 22.0 + Hud.HAND_W, view.y + Hud.BAR_TOP - 22.0, view.x - 2.0 * inset - 34.0 - 22.0 - Hud.HAND_W, -Hud.BAR_TOP + 22.0 + Hud.BAR_BOTTOM)
			check((blocks[1] as Rect2).encloses(bar_rect), "%s %s: Sperrfläche deckt die Aktionsleiste %s" % [preset, view, bar_rect])
			var log_rect := Rect2(view.x - inset - Hud.LOG_RIGHT - Hud.LOG_SIZE.x, Hud.LOG_TOP, Hud.LOG_SIZE.x, Hud.LOG_SIZE.y)
			check((blocks[0] as Rect2).encloses(log_rect), "%s %s: Sperrfläche deckt das Protokoll" % [preset, view])
			var sign_px := BoardView.sign_pixels(BoardView.CAMERA_FOV, view, shape.sign_k)
			var t0 := Time.get_ticks_msec()
			var spread: Dictionary = BoardView.fit_spread(shape, BoardView.CAMERA_DIR, BoardView.CAMERA_FOV, view, free, blocks)
			var fit: Dictionary = spread.fit
			var moved: Dictionary = shape.duplicate()
			moved.signs = PackedVector3Array()
			for i in shape.signs.size():
				moved.signs.append(shape.signs[i] + spread.offsets[i])
			check(Time.get_ticks_msec() - t0 < 400, "%s %s: Fit schnell genug für Fenstergrößen-Wechsel" % [preset, view])
			# Ganzes Brett samt Hafenschildern im freien Bereich, nichts unter dem Protokoll.
			var b: Rect2 = BoardView.projected_bounds(shape.points, fit.position, fit.target, BoardView.CAMERA_FOV, view, moved.signs, sign_px)
			check(free.grow(0.5).encloses(b), "%s %s: Brett %s im freien Bereich %s" % [preset, view, b, free])
			var all: Rect2 = BoardView.projected_bounds(pts, fit.position, fit.target, BoardView.CAMERA_FOV, view)
			check(free.grow(0.5).encloses(all), "%s %s: alle Brettpunkte im freien Bereich" % [preset, view])
			check(not BoardView.shape_hits(moved, fit, BoardView.CAMERA_FOV, view, blocks), "%s %s: kein Feld, Schild oder Gipfel unter Protokoll oder Aktionsleiste" % [preset, view])
			# Groß genug: mindestens 85 % der Größe ohne Protokoll; ohne Sperrfläche füllt es den Bereich.
			var open: Dictionary = BoardView.fit_view_free(shape, BoardView.CAMERA_DIR, BoardView.CAMERA_FOV, view, free, [])
			var ob: Rect2 = BoardView.projected_bounds(shape.points, open.position, open.target, BoardView.CAMERA_FOV, view, shape.signs, sign_px)
			check(ob.size.x >= free.size.x * 0.97 or ob.size.y >= free.size.y * 0.97, "%s %s: Brett füllt den Bereich" % [preset, view])
			var ratio: float = (open.position as Vector3).distance_to(open.target) / (fit.position as Vector3).distance_to(fit.target)
			check(ratio >= 0.85, "%s %s: Brett neben dem Protokoll noch groß (%.2f)" % [preset, view, ratio])
			# Gesamtansicht bleibt beim Wählen eines Feldes stehen (kein Schieben unter die Leisten).
			bv._fit = fit
			bv._focus = bv.world_pos("hex", g.board.hexes.size() - 1)
			var goal: Dictionary = bv.camera_goal()
			check((goal.target as Vector3).distance_to(fit.target) < 0.001, "%s %s: Gesamtansicht folgt der Auswahl nicht" % [preset, view])
			bv._focus = Vector3.INF
			# Würfelplatz: Umkehrung der Projektion trifft den Bildpunkt.
			var px := Vector2(free.end.x - 140.0, free.end.y + 60.0)
			var w: Vector3 = BoardView.unproject_to_plane(px, fit.position, fit.target, BoardView.CAMERA_FOV, view, -0.32)
			check(BoardView.project(w, fit.position, fit.target, BoardView.CAMERA_FOV, view).distance_to(px) < 0.5, "%s %s: Würfelplatz" % [preset, view])
		bv.free()


## Brett mittig im freien Bereich (Regression 23.12.: neben dem Protokoll rückte die Insel bis an den linken Rand,
## rechts nur Wasser), bei allen Brettgrößen und im Archipel; herangezoomt bleibt der Fokus in der Mitte des
## freien Bereichs statt unter die Spielertafeln zu rutschen. 1920x1080 hat denselben sichtbaren Bereich.
func test_board_centered() -> void:
	var lage = load("res://tools/brett_lage.gd")
	for preset in ["standard", "gross", "riesig", "archipel"]:
		for sd in [1, 3, 6, 7, 11, 19]:
			var r: Dictionary = lage.measure(preset, sd)
			# Archipel-Gesamtansicht: Protokoll samt Zieltafel ist so hoch, dass mittig 12 % Größe nicht reichen;
			# sie bleibt links daneben (gespielt wird im Zugbeginn-Zoom, der unten mittig geprüft wird).
			var tol := 100.0 if preset == "archipel" else 20.0
			check(absf(r.dx) <= tol, "%s Seed %d: Brett waagrecht mittig (%+.0f px)" % [preset, sd, r.dx])
			check(r.fill >= 0.78, "%s Seed %d: Brett groß genug (%.2f)" % [preset, sd, r.fill])
	# Heranzoomen: Brettmitte bzw. Heimatinsel (home_focus) mitten im freien Bereich.
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), ["handelsliga", "bergvolk", "waldlaeufer"], 3)
	var bv = BoardView.new()
	bv._board = g.board
	bv.fit_margins = Hud.BOARD_MARGINS
	bv.fit_blocks = Hud.BOARD_BLOCKS
	bv._camera = Camera3D.new()
	bv.fit_camera()
	var view := Vector2(1280, 720)
	var m: Array = Hud.BOARD_MARGINS
	var free_c := Rect2(m[0], m[1], view.x - m[0] - m[2], view.y - m[1] - m[3]).get_center()
	var at := func(p: Vector3) -> Vector2:
		var goal: Dictionary = bv.camera_goal()
		return BoardView.project(p, goal.position, goal.target, BoardView.CAMERA_FOV, view)
	var mid: Vector3 = BoardView.unproject_to_plane(free_c, bv._fit.position, bv._fit.target, BoardView.CAMERA_FOV, view, 0.0)
	bv.zoom_by(-1.0)
	check(at.call(mid).distance_to(free_c) < 2.0, "ganz nah: Brettmitte bleibt mitten im freien Bereich (%s)" % at.call(mid))
	var home := Vector3(g.board.hexes[2].pos.x, 0, g.board.hexes[2].pos.y)
	bv.glide_to(home, 0.72, 0.0)
	check(at.call(home).distance_to(free_c) < 2.0, "Zugbeginn-Zoom: Heimatinsel mitten im freien Bereich (%s)" % at.call(home))
	bv.zoom_by(1.0)
	check((bv.camera_goal().target as Vector3).distance_to(bv._fit.target) < 0.001, "Gesamtansicht bleibt trotz Ruhepunkt")
	bv._camera.free()
	bv.free()


## Hafenschilder (feste Bildgröße) überdecken sich in der Gesamtansicht nie, auch auf der sehr großen Insel:
## gedrängte Schilder rücken auseinander, sonst bleiben sie über ihrem Steg.
func test_harbor_signs_apart() -> void:
	var m: Array = Hud.BOARD_MARGINS
	var dir := BoardView.CAMERA_DIR
	var fov := BoardView.CAMERA_FOV
	# Zwei Schilder am selben Platz weichen auseinander.
	var two := BoardView.spread_signs(PackedVector3Array([Vector3.ZERO, Vector3(0.01, 0, 0)]), dir.normalized() * 20.0, dir)
	var gap: float = absf((0.01 + two[1].x) - two[0].x)
	check(two[0].x < 0.0 and two[1].x > 0.0 and gap >= BoardView.SIGN_TEX.x * BoardView.HARBOR_SIGN_PX * 20.0, "gleicher Platz: Schilder rücken seitlich auseinander (%.3f)" % gap)
	for preset in ["standard", "gross", "riesig"]:
		for sd in [3, 11, 27]:
			var g = Game.new()
			g.setup(Game.load_config("res://data/balance.json", preset), ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"], sd)
			var bv = BoardView.new()
			bv._board = g.board
			var shape: Dictionary = bv.fit_shape()
			for view in [Vector2(1280, 720), Vector2(1600, 720)]:
				var free := Rect2(m[0], m[1], view.x - m[0] - m[2], view.y - m[1] - m[3])
				var res: Dictionary = BoardView.fit_spread(shape, dir, fov, view, free, BoardView.block_rects(Hud.BOARD_BLOCKS, view))
				var fit: Dictionary = res.fit
				var sp := BoardView.sign_pixels(fov, view, shape.sign_k)
				var rects: Array = []
				var far := 0.0
				for i in shape.signs.size():
					var c := BoardView.project(shape.signs[i] + res.offsets[i], fit.position, fit.target, fov, view)
					rects.append(Rect2(c - sp * 0.5, sp))
					far = maxf(far, res.offsets[i].length())
				var hits := 0
				for i in rects.size():
					for j in range(i + 1, rects.size()):
						if (rects[i] as Rect2).grow(-0.5).intersects(rects[j]):
							hits += 1
				eq(hits, 0, "%s Seed %d %s: keine Hafenschilder übereinander" % [preset, sd, view])
				check(far < 1.0, "%s Seed %d %s: Schild höchstens eine Feldbreite vom Steg (%.2f)" % [preset, sd, view, far])
				if preset == "standard":
					check(far < 0.001, "%s Seed %d %s: Schilder bleiben über dem Steg" % [preset, sd, view])
				else:
					# Große Bretter (Nacht 23.12.): Schilder kleiner und vom Land weg, kein Bauplatz an der Küste darunter.
					check(shape.sign_k < 1.0, "%s: kleinere Hafenschilder" % preset)
					var spots := 0
					for c in shape.coast:
						var cp := BoardView.project(c, fit.position, fit.target, fov, view)
						for r in rects:
							if (r as Rect2).grow(-0.5).intersects(Rect2(cp - Vector2(6, 6), Vector2(12, 12))):
								spots += 1
								break
					check(spots <= 1, "%s Seed %d %s: höchstens ein Bauplatz unter einem Hafenschild (%d)" % [preset, sd, view, spots])
			bv.free()


## Große Bretter lesbar (Nacht 23.12.): kleinere Hafenschilder mit noch lesbarer Schrift, Zahlenchips bei weitem
## Zoom größer (bildschirmkonstant mit Ober- und Untergrenze), Schilder unter Tafeln ausgeblendet.
func test_large_board_readable() -> void:
	eq(BoardView.sign_scale(2), 1.0, "Standardbrett: Schilder wie bisher")
	check(BoardView.sign_scale(3) < 1.0 and BoardView.sign_scale(4) < BoardView.sign_scale(3), "größere Bretter, kleinere Schilder")
	# Schrift (40 px Textur) bei 720p: mindestens die kleinste Schrift der Oberfläche.
	var text_px: float = 40.0 * BoardView.HARBOR_SIGN_PX * BoardView.sign_scale(4) / (2.0 * tan(deg_to_rad(BoardView.CAMERA_FOV) * 0.5)) * 720.0
	check(text_px >= UiThemeScript.FS_SMALL, "Hafenschrift lesbar (%.1f px)" % text_px)
	var dir := BoardView.CAMERA_DIR.normalized()
	var near := BoardView.chip_scale(dir * 6.0, Vector3.ZERO, BoardView.CAMERA_FOV)
	var far := BoardView.chip_scale(dir * 25.0, Vector3.ZERO, BoardView.CAMERA_FOV)
	var very_far := BoardView.chip_scale(dir * 200.0, Vector3.ZERO, BoardView.CAMERA_FOV)
	eq(near, 1.0, "nah dran: Chips in Originalgröße")
	check(far > 1.0, "weit weg: Chips größer (%.2f)" % far)
	eq(very_far, BoardView.CHIP_MAX_K, "Obergrenze der Vergrößerung")
	# Im Bild dann mindestens CHIP_MIN_PX (bei 720 Zeilen), solange die Obergrenze nicht greift.
	var px := 2.0 * BoardView.CHIP_R * far * 720.0 / (2.0 * 25.0 * tan(deg_to_rad(BoardView.CAMERA_FOV) * 0.5))
	check(absf(px - BoardView.CHIP_MIN_PX) < 0.5, "Chip im Bild %.1f px" % px)
	# Ein Brett bauen: Chips wachsen mit der Kamera, zusammengefasste Teile ziehen mit.
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "riesig"), ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"], 5)
	var bv = BoardView.new()
	get_root().add_child(bv)
	bv.build(g)
	bv._cam_ready = true
	bv._cam_pos = dir * 40.0
	bv._cam_target = Vector3.ZERO
	bv._scale_chips()
	# (Die Lage im MultiMesh speichert der Dummy-Renderer ohne Fenster nicht; das zeigt tools/grossbrett_shots.)
	var chips := 0
	var grown := 0
	for i in g.board.hexes.size():
		var chip: Node3D = bv._static.get_node_or_null("Chip%d" % i)
		if chip != null:
			chips += 1
			if is_equal_approx(chip.scale.x, BoardView.CHIP_MAX_K):
				grown += 1
	check(chips > 30 and grown == chips, "alle Chips vergrößert (%d von %d)" % [grown, chips])
	bv._cam_pos = dir * 6.0
	bv._scale_chips()
	var first: Node3D = bv._static.get_node_or_null("Chip%d" % g.board.hexes.find_custom(func(h): return int(h.number) > 0))
	check(first != null and is_equal_approx(first.scale.x, 1.0), "nah dran wieder Originalgröße")
	bv.queue_free()


## Mittelalterliche Oberfläche: Schriften, Ziffern, Pfeile und Holzflächen.
func test_theme_fonts_and_panels() -> void:
	var body: FontVariation = UiThemeScript.font_body()
	var title: Font = UiThemeScript.font_title()
	check(body.base_font != null and title != null, "Schriften laden")
	var ts := TextServerManager.get_primary_interface()
	eq(int(body.opentype_features.get(ts.name_to_tag("lnum"), 0)), 1, "Versalziffern (0/1 nicht wie o/ı)")
	var h := body.get_height(UiThemeScript.FONT_SIZE)
	check(h >= 24.0 and h <= 30.0, "Zeilenhöhe wie bisher (%.1f px bei %d px)" % [h, UiThemeScript.FONT_SIZE])
	check(title.has_char("ö".unicode_at(0)), "Titelschrift hat ö")
	# Stick-Pfeile: Alegreya hat ◀ ▶ nur winzig, darum ⯇ ⯈ aus der Symbolschrift.
	var alegreya: FontFile = load(UiThemeScript.FONT_BODY_PATH)
	var symbols: FontFile = load(UiThemeScript.FONT_SYMBOLS_PATH)
	for ch in [UiThemeScript.ARROW_L, UiThemeScript.ARROW_R]:
		check(not alegreya.has_char(ch.unicode_at(0)) and symbols.has_char(ch.unicode_at(0)), "Pfeil %s kommt aus der Symbolschrift" % ch)
	check(body.fallbacks.has(symbols), "Symbolschrift ist Rückfall der Textschrift")
	for path in ["res://scripts/ui/lobby.gd", "res://scripts/ui/options_list.gd", "res://scripts/ui/main_menu.gd", "res://scripts/ui/hud.gd", "res://scripts/game/game_screen.gd"]:
		var src := FileAccess.get_file_as_string(path)
		check(not src.contains("◀") and not src.contains("▶"), "%s: keine winzigen ◀ ▶" % path)
	for f in ["OFL-Alegreya.txt", "OFL-Cinzel.txt", "OFL-CinzelDecorative.txt", "OFL-NotoSansSymbols2.txt"]:
		check(FileAccess.file_exists("res://assets/fonts/" + f), "Lizenz %s liegt bei" % f)
	# Tafel (Kartentisch): eingezogene Ecken, Doppellinie, als Vektor gezeichnet und zwischengespeichert.
	var wp = UiThemeScript.wood_panel(UiThemeScript.GOLD)
	check(wp.get_script() == UiThemeScript.KtBox, "Tafel ist ein Kartentisch-Rahmen")
	check(wp.corner > 0.0 and wp.inner_gap > 0.0, "Tafel: eingezogene Ecken und Doppellinie")
	eq(wp.border_color, UiThemeScript.GOLD, "Tafel: Linie in der gewünschten Farbe")
	check(wp.bg_color.a > 0.9, "Mitte deckend")
	check(UiThemeScript.wood_panel(UiThemeScript.GOLD) == wp, "Tafel wird wiederverwendet")
	check(UiThemeScript.parchment_panel().bg_color.get_luminance() > 0.7, "Pergament ist hell")
	check(UiThemeScript.contrast(UiThemeScript.INK, UiThemeScript.parchment_panel()._edge()) >= 4.5 and UiThemeScript.contrast(UiThemeScript.SEPIA, UiThemeScript.parchment_panel()._edge()) >= 4.5, "Tusche und Sepia auf Pergament lesbar")
	# Fertige Netze werden je Aussehen wiederverwendet: Jede Eigenschaft, die man sieht, gehört in den Schlüssel.
	var kt = UiThemeScript.KtBox.new()
	var kt_ci := RenderingServer.canvas_item_create()
	UiThemeScript.KtBox._netze.clear()
	kt.draw(kt_ci, Rect2(0, 0, 100, 60))
	kt.draw(kt_ci, Rect2(30, 10, 100, 60))
	eq(UiThemeScript.KtBox._netze.size(), 1, "Rahmen: gleiche Größe an anderer Stelle nutzt dasselbe Netz")
	for prop in kt.get_script().get_script_property_list():
		if not prop.usage & PROPERTY_USAGE_EDITOR or prop.name == "anti_aliasing":
			continue
		var before: int = UiThemeScript.KtBox._netze.size()
		var was: Variant = kt.get(prop.name)
		match prop.type:
			TYPE_BOOL: kt.set(prop.name, not was)
			TYPE_FLOAT: kt.set(prop.name, was + 0.5)
			TYPE_COLOR: kt.set(prop.name, Color(0.1, 0.9, 0.3, 0.7))
			TYPE_VECTOR2: kt.set(prop.name, was + Vector2.ONE)
		kt.draw(kt_ci, Rect2(0, 0, 100, 60))
		eq(UiThemeScript.KtBox._netze.size(), before + 1, "Rahmen: %s ändert das Bild" % prop.name)
	RenderingServer.free_rid(kt_ci)
	# Umriss: geschlossen, die Ecke ist nach innen gezogen (der Eckpunkt selbst liegt außerhalb der Fläche).
	var kt_path: PackedVector2Array = UiThemeScript.KtBox.path(Vector2(100, 60), 10.0, 0.0, 0.0)
	eq(kt_path[0], kt_path[kt_path.size() - 1], "Umriss geschlossen")
	check(not Geometry2D.is_point_in_polygon(Vector2(2, 2), kt_path) and Geometry2D.is_point_in_polygon(Vector2(12, 12), kt_path), "Ecke eingezogen")
	check(Geometry2D.is_point_in_polygon(Vector2(50, 1), kt_path), "Kante bleibt gerade")
	# Palette (DESIGN.md): gemessene Kontraste der Texte auf den Flächen.
	for pair in [[UiThemeScript.PARCHMENT, UiThemeScript.NIGHT, 11.0], [UiThemeScript.LINEN, UiThemeScript.NIGHT, 7.0], [UiThemeScript.GOLD_LIGHT, UiThemeScript.NIGHT, 9.0],
			[UiThemeScript.GOLD, UiThemeScript.NIGHT, 6.0], [UiThemeScript.INK_ON_GOLD, UiThemeScript.LEAF_GOLD_EDGE, 5.0], [UiThemeScript.ASH_TEXT, UiThemeScript.ASH, 5.0],
			[UiThemeScript.LINEN, UiThemeScript.MOSS_FIELD, 4.5], [UiThemeScript.PARCHMENT, UiThemeScript.INK_BAND, 14.0]]:
		check(UiThemeScript.contrast(pair[0], pair[1]) >= pair[2], "Kontrast %s auf %s mindestens %.1f (ist %.1f)" % [pair[0].to_html(false), pair[1].to_html(false), pair[2], UiThemeScript.contrast(pair[0], pair[1])])
	# HUD-Holz: eigene Kopie mit knappen Innenrändern (Leistenhöhen und BOARD_MARGINS bleiben gleich),
	# der Zwischenspeicher von wood_panel() wird dabei nicht verändert.
	var hw = Hud.wood()
	eq([hw.content_margin_left, hw.content_margin_top], [12.0, 8.0], "HUD-Holz: knappe Innenränder")
	check(hw != UiThemeScript.wood_panel(Hud.ACCENT, 0.94, 2), "HUD-Holz ist eine Kopie")
	eq(UiThemeScript.wood_panel(Hud.ACCENT, 0.94, 2).content_margin_left, 16.0, "Zwischengespeichertes Holz unverändert")
	eq(hw.border_color, UiThemeScript.wood_panel(Hud.ACCENT, 0.94, 2).border_color, "HUD-Tafel: gleiche Linie wie die Vorlage")
	# Rohstoff-Kacheln: überall dieselbe Gestaltung, Auswahl eindeutig (Goldrand nur bei der gewählten).
	for r in Res.COUNT:
		var plain: StyleBoxFlat = UiThemeScript.res_tile(Res.COLORS[r])
		var sel: StyleBoxFlat = UiThemeScript.res_tile(Res.COLORS[r], true)
		check(sel.border_color == UiThemeScript.GOLD and plain.border_color != UiThemeScript.GOLD, "%s: nur die gewählte Kachel hat Goldrand" % Res.NAMES[r])
		check(plain.border_color.get_luminance() < 0.25, "%s: Normalkontur dunkel (Gold hebt sich ab)" % Res.NAMES[r])
		check(sel.border_width_left > plain.border_width_left, "%s: Auswahl mit dickerem Rand" % Res.NAMES[r])
		var tc: Color = UiThemeScript.res_text_color(Res.COLORS[r])
		for bg in [plain.bg_color, sel.bg_color]:
			check(UiThemeScript.contrast(tc, bg) >= 4.5, "%s: Text lesbar (Kontrast %.1f)" % [Res.NAMES[r], UiThemeScript.contrast(tc, bg)])
		# Zurückgenommene Kachel (keine Karte / nicht wählbar): deckend, Text weiterhin lesbar.
		var mt: StyleBoxFlat = UiThemeScript.res_tile(Res.COLORS[r], false, 4, true)
		eq(mt.bg_color.a, 1.0, "%s: zurückgenommene Kachel deckend" % Res.NAMES[r])
		var mc := UiThemeScript.contrast(UiThemeScript.res_text_color(Res.COLORS[r], true), mt.bg_color)
		check(mc >= 4.5, "%s: Text auf zurückgenommener Kachel lesbar (Kontrast %.1f)" % [Res.NAMES[r], mc])
	for path in ["res://scripts/ui/offer_card.gd", "res://scripts/ui/res_picker.gd"]:
		var src := FileAccess.get_file_as_string(path)
		check(src.contains("GameCard.res_card("), "%s nutzt die gemeinsame Rohstoffkarte" % path)
		check(not src.contains("cell.modulate"), "%s: Kachel nicht durchsichtig (Text bleibt lesbar)" % path)
	# Comicstil: runde Ecken und dunkle Kontur an Kacheln, Panels und Pergament.
	check(UiThemeScript.res_tile(Res.COLORS[0]).corner_radius_top_left > 0, "Rohstoff-Kachel rund")
	eq(UiThemeScript.res_tile(Res.COLORS[0]).border_color, UiThemeScript.INK_BAND, "Rohstoff-Kachel mit Tintenkontur")
	eq(UiThemeScript.panel_style(UiThemeScript.WOOD).corner, float(UiThemeScript.CORNER), "Feld mit eingezogener Ecke")
	check(UiThemeScript.parchment_panel().corner > 0.0, "Pergament mit eingezogener Ecke")


## Leistung: sync() baut nur Geändertes neu, Modelle werden einmal geladen und geteilt.
## Regression: zwei Siedlungen eines Spielers, dann eine Straße (Figuren werden neu zusammengefasst) –
## beide Siedlungen bleiben sichtbar (jedes ausgeblendete Teil steckt in einem MultiMesh).
func test_board_batch_keeps_pieces() -> void:
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), ["handelsliga", "bergvolk", "waldlaeufer"], 5)
	var bv = BoardView.new()
	bv.build(g)
	var spots: Array = g.valid_settlement_spots(0)
	g.buildings[spots[0]] = {"player": 0}
	bv.sync(g)
	for v in g.valid_settlement_spots(0):
		if v != spots[0]:
			g.buildings[v] = {"player": 0}
			break
	bv.sync(g)
	var ei: int = g.board.edges.size() - 1
	g.roads[ei] = 0
	bv.sync(g)
	var batch: Node3D = bv.get_node("PiecesBatch")
	for step in 2:
		# Jedes ausgeblendete Figurenteil (Siedlungen, Straßen) steckt genau einmal in einem MultiMesh.
		var hidden := 0
		var settlement_parts := 0
		for key in bv._piece_nodes:
			for m in bv._piece_nodes[key].find_children("*", "MeshInstance3D", true, false):
				if not m.visible:
					hidden += 1
					if String(key).begins_with("b"):
						settlement_parts += 1
		var batched := 0
		for mmi in batch.get_children():
			batched += (mmi as MultiMeshInstance3D).multimesh.instance_count
		check(settlement_parts > 0, "Schritt %d: Siedlungen sind zusammengefasst" % step)
		eq(batched, hidden, "Schritt %d: alle ausgeblendeten Teile werden als MultiMesh gezeichnet" % step)
		# Noch eine Straße: erneutes Zusammenfassen darf nichts verlieren.
		g.roads[ei - 1] = 0
		bv.sync(g)
	bv.free()


## Archipel: Entdecktes Land ergänzt das Brett (BoardView.extend). Das muss in jedem Schritt exakt das Brett ergeben,
## das ein voller Neuaufbau (build) zeigt – über viele Karten, Spielerzahlen und Reihenfolgen des Aufdeckens, mit
## Dörfern, Straßen, Sturm, gewichenen Requisiten und nach dem Laden eines Spielstands.
func test_board_extend_matches_build() -> void:
	var cfg := AGame.load_config()
	var rng := RandomNumberGenerator.new()
	var steps := 0
	var bad: Array = []
	for n in 30:
		var count := 2 + n % 3
		var g := AGame.new()
		g.setup(cfg, range(count).map(func(i): return P4[(i + n) % 4]), 100 + n * 7)
		rng.seed = 5 + n
		var vm := AViewModel.new()
		vm.setup(g)
		var inc: BoardView = _archipel_view()
		inc.build(vm)
		var hidden: Array = range(g.board.hexes.size()).filter(func(hi): return g.board.hexes[hi].land and not g.visible.has(hi))
		# Inselweise oder Feld für Feld, in zufälliger Folge.
		for k in hidden.size():
			var j := rng.randi_range(k, hidden.size() - 1)
			var tmp = hidden[k]
			hidden[k] = hidden[j]
			hidden[j] = tmp
		if n % 2 == 0:
			hidden.sort_custom(func(a, b): return int(g.board.hexes[a].island) < int(g.board.hexes[b].island))
		var blockers := {}
		var at := 0
		while at < hidden.size() and bad.size() < 3:
			for _k in rng.randi_range(1, 7 if n % 2 == 0 else 3):
				if at < hidden.size():
					g.visible[hidden[at]] = true
					at += 1
			# Dazu, was im Spiel zwischen zwei Entdeckungen passiert: Dorf, Straße, Sturm, Gebäude verdrängt Requisiten.
			var shown: Array = range(g.board.hexes.size()).filter(func(hi): return g.visible.has(hi) and g.board.hexes[hi].land)
			var hx: int = shown[rng.randi() % shown.size()]
			g.storm_hex = hx if rng.randf() < 0.5 else g.storm_hex
			var vi: int = g.board.hexes[hx].vertices[rng.randi() % 6]
			if g.village[vi] < 0:
				g.village[vi] = rng.randi() % count
			var spots: Array = [[Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.3)), 0.2]]
			blockers[hx] = spots
			inc.clear_props(hx, spots, true)
			# Nach dem Laden: frische Ansicht aus dem gelesenen Spielstand, danach wird weiter ergänzt.
			if steps % 5 == 4:
				var g2 := AGame.new()
				var err := g2.from_dict(cfg, g.to_dict())
				if err != "":
					bad.append("Karte %d: Laden scheitert (%s)" % [n, err])
					break
				g = g2
				vm = AViewModel.new()
				vm.setup(g)
				inc.free()
				inc = _archipel_view()
				for b in blockers:
					inc.clear_props(b, blockers[b], true)
				inc.build(vm)
				steps += 1
				continue
			if not vm.refresh(g):
				bad.append("Karte %d: neues Land wurde nicht bemerkt" % n)
				break
			# Jede zweite Karte gestuft wie im Spiel: Schritt für Schritt, dazwischen weicht noch eine Requisite.
			if n % 2 == 1:
				inc.extend(vm, true)
				# Manchmal kommt die nächste Entdeckung, bevor die letzte fertig gebaut ist.
				if n % 4 == 3 and at < hidden.size():
					inc._extend_step(0)
					inc._extend_step(0)
					g.visible[hidden[at]] = true
					at += 1
					vm.refresh(g)
					inc.extend(vm, true)
				var guard := 0
				while inc.extending() and guard < 400:
					inc._extend_step(0)
					guard += 1
					if guard == 2:
						var hx2: int = shown[rng.randi() % shown.size()]
						blockers[hx2] = [[Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.3)), 0.25]]
						inc.clear_props(hx2, blockers[hx2], true)
			else:
				inc.extend(vm)
			var full: BoardView = _archipel_view()
			for b in blockers:
				full.clear_props(b, blockers[b], true)
			full.build(vm)
			var d: String = BoardSig.diff(BoardSig.of(inc), BoardSig.of(full))
			if d != "":
				bad.append("Karte %d (%d Spieler), nach %d Feldern: %s" % [n, count, at, d])
			full.free()
			steps += 1
		inc.free()
	check(steps > 100, "viele Schritte geprüft (%d)" % steps)
	check(bad.is_empty(), "Ergänzen ergibt dasselbe Brett wie ein Neuaufbau: %s" % str(bad).left(2400))
	# Ein Brett anderer Größe oder ein erster Aufruf fällt auf den vollen Aufbau zurück.
	var g3 = Game.new()
	g3.setup(Game.load_config("res://data/balance.json", "standard"), ["handelsliga", "bergvolk", "waldlaeufer"], 5)
	var bv: BoardView = BoardView.new()
	bv.extend(g3)
	var ref: BoardView = BoardView.new()
	ref.build(g3)
	eq(BoardSig.diff(BoardSig.of(bv), BoardSig.of(ref)), "", "extend ohne vorheriges Brett baut alles")
	bv.free()
	ref.free()


## Archipel: Verschwindet der Bauwagen hinter einem Gebäude, verschwindet auch sein Rauch (INSTANCE_CUSTOM.y = 1);
## wird der Platz frei, raucht er wieder.
func test_bauwagen_smoke_hides() -> void:
	var cfg := AGame.load_config()
	var g := AGame.new()
	g.setup(cfg, ["handelsliga", "bergvolk", "waldlaeufer"], 11)
	for hi in g.board.hexes.size():
		g.visible[hi] = true
	var vm := AViewModel.new()
	vm.setup(g)
	var v: BoardView = _archipel_view()
	v.build(vm)
	var hx: int = v._easter_egg_hex()
	var wagon: Array = []
	for e in v._hex_props.get(hx, []):
		if e[0].has_meta("smoke"):
			wagon = e
	check(not wagon.is_empty(), "Bauwagen mit Rauch auf Feld %d" % hx)
	if wagon.is_empty():
		v.free()
		return
	var shade := func() -> float:
		# Headless liefert der Dummy-Renderer keine MultiMesh-Daten zurück: die Ansicht merkt sich denselben Wert.
		return float(wagon[0].get_meta("smoke").get_meta("hidden"))
	eq(shade.call(), 0.0, "Bauwagen frei: Rauch sichtbar (INSTANCE_CUSTOM.y = 0)")
	v.clear_props(hx, [[wagon[1], 0.3]], true)
	check(bool(wagon[0].get_meta("gone", false)), "Gebäude verdrängt den Bauwagen")
	eq(shade.call(), 1.0, "Bauwagen verdeckt: Rauch ausgeblendet")
	v.clear_props(hx, [], true)
	eq(shade.call(), 0.0, "Platz wieder frei: Rauch wieder da")
	# Voller Neuaufbau mit verdrängtem Bauwagen: Rauch gleich ausgeblendet.
	v.clear_props(hx, [[wagon[1], 0.3]], true)
	v.build(vm)
	for e in v._hex_props.get(hx, []):
		if e[0].has_meta("smoke"):
			eq(float(e[0].get_meta("smoke").get_meta("hidden")), 1.0, "Neuaufbau: verdeckter Bauwagen raucht nicht")
	v.free()


## Die Kamerasuche rechnet den Umriss nur aus den Randpunkten (view_rim): dieselbe Lage wie mit allen Punkten.
func test_board_view_rim() -> void:
	var size := Vector2(1280, 720)
	for sd in 4:
		var g := AGame.new()
		g.setup(AGame.load_config(), P4.slice(0, 2 + sd % 3), 100 + sd * 7)
		for hi in g.board.hexes.size():
			if hi % 4 < sd:
				g.visible[hi] = true
		var vm := AViewModel.new()
		vm.setup(g)
		var v := _archipel_view()
		v.build(vm)
		var points: PackedVector3Array = v.fit_shape(false).points
		var rim := BoardView.view_rim(points, BoardView.CAMERA_DIR)
		check(rim.size() < points.size(), "Brett %d: weniger Punkte (%d von %d)" % [sd, rim.size(), points.size()])
		for rect in [Rect2(300, 56, 900, 500), Rect2(500, 200, 400, 200), Rect2(20, 20, 300, 640)]:
			var all: Dictionary = BoardView.fit_view(points, BoardView.CAMERA_DIR, BoardView.CAMERA_FOV, size, rect)
			var few: Dictionary = BoardView.fit_view(points, BoardView.CAMERA_DIR, BoardView.CAMERA_FOV, size, rect,
				PackedVector3Array(), Vector2.ZERO, rim)
			check(all.position.distance_to(few.position) < 0.001, "Brett %d: gleiche Kamera in %s" % [sd, rect])
		v.free()


## Archipel: Beim gestuften Ergänzen sucht die Kamera im Nebenfaden. Sie steht danach genau dort, wo sie ohne ihn
## stünde, auch wenn sich in der Zwischenzeit der freie Bereich ändert oder noch Land dazukommt.
func test_board_extend_camera_ahead() -> void:
	for fall in ["ruhig", "rand", "land"]:
		var g := AGame.new()
		g.setup(AGame.load_config(), P4.slice(0, 3), 107)
		var vm := AViewModel.new()
		vm.setup(g)
		var inc := _archipel_view()
		root.add_child(inc)
		inc.set_process(false)
		inc.build(vm)
		var hidden: Array = range(g.board.hexes.size()).filter(func(hi):
			return g.board.hexes[hi].land and not g.visible.has(hi))
		for k in 3:
			g.visible[hidden[k]] = true
		vm.refresh(g)
		inc.extend(vm, true)
		# Hier gibt es noch keinen Szenenbaum, _extend_step() rechnet dann selbst: die Suche von Hand starten.
		inc._fit_ready()
		check(inc._fit_task >= 0, "%s: Kamerasuche läuft nebenher" % fall)
		if fall == "rand":
			inc.fit_margins = [340, 56, 12, 150]
		elif fall == "land":
			g.visible[hidden[3]] = true
			vm.refresh(g)
			inc.extend(vm, true)
			check(inc._fit_task < 0 and inc._fit_ahead.is_empty(), "land: neue Entdeckung verwirft die alte Suche")
		var guard := 0
		while inc.extending() and guard < 5000:
			inc._extend_step(0)
			OS.delay_msec(1)
			guard += 1
		check(not inc.extending(), "%s: Ergänzen wird fertig" % fall)
		var full := _archipel_view()
		full.fit_margins = inc.fit_margins
		root.add_child(full)
		full.build(vm)
		check(inc._fit == full._fit, "%s: Kamera wie nach dem Neuaufbau" % fall)
		eq(BoardSig.diff(BoardSig.of(inc), BoardSig.of(full)), "", "%s: Brett wie nach dem Neuaufbau" % fall)
		inc.free()
		full.free()


func _archipel_view() -> BoardView:
	var v: BoardView = BoardView.new()
	v.fit_margins = [300, 56, 12, 150]
	v.archipel_props = true
	return v


func test_board_sync_incremental() -> void:
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), ["handelsliga", "bergvolk", "waldlaeufer"], 5)
	var bv = BoardView.new()
	bv.build(g)
	var storm := 1 if g.storm_hex >= 0 else 0
	eq(bv.piece_count(), storm, "Startbrett: nur der Sturm")
	var vi: int = g.valid_settlement_spots(0)[0]
	g.buildings[vi] = {"player": 0}
	var ei: int = g.board.edges.size() - 1
	g.roads[ei] = 1
	bv.sync(g)
	eq(bv.piece_count(), storm + 2, "Siedlung und Straße gebaut")
	var pieces: Node3D = bv.get_node("Pieces")
	var before: Array = pieces.get_children()
	bv.sync(g)
	eq(pieces.get_children(), before, "unveränderter Stand: dieselben Knoten, nichts neu gebaut")
	g.buildings[vi] = {"player": 0, "city": true}
	bv.sync(g)
	eq(bv.piece_count(), storm + 2, "Stadt ersetzt die Siedlung")
	var kept := 0
	for n in before:
		if n in pieces.get_children():
			kept += 1
	eq(kept, storm + 1, "Straße (und Sturm) bleiben als Knoten erhalten")
	var other := 0 if g.storm_hex != 0 else 1
	g.storm_hex = other
	bv.sync(g)
	eq(bv.piece_count(), 3, "Sturm versetzt: genau ein Sturm")
	g.roads.erase(ei)
	bv.sync(g)
	eq(bv.piece_count(), 2, "entfernte Straße verschwindet")
	# Modelle: einmal geladen, dieselbe Vorlage für jedes Brett; fehlende Modelle ergeben null.
	var first = BoardView.model_scene("settlement_bergvolk")
	check(first != null, "Modell lädt")
	check(first == BoardView.model_scene("settlement_bergvolk"), "Modell wird geteilt")
	check(BoardView.model_scene("gibt_es_nicht") == null, "fehlendes Modell: null")
	# Figuren (Vorschlag B): Maße und Flächen je Volk, blaue Schlüsselfarbe nur auf einem Teil des Modells.
	for volk in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		var size := {}
		for kind in ["settlement", "city", "road"]:
			var n: String = kind + "_" + volk
			var node: Node3D = BoardView.model_scene(n).instantiate()
			var mis := node.find_children("*", "MeshInstance3D", true, false)
			eq(mis.size(), 1, n + ": ein Mesh")
			var mi := mis[0] as MeshInstance3D
			eq(mi.mesh.get_surface_count(), 1, n + ": ein Material")
			check(mi.mesh.get_faces().size() / 3 <= (3000 if kind == "city" else 1500), n + ": Flächenlimit")
			var xf := Transform3D.IDENTITY
			var up: Node = mi
			while up != null:
				xf = (up as Node3D).transform * xf
				up = up.get_parent()
			var box: AABB = xf * mi.mesh.get_aabb()
			size[kind] = box.size
			check(absf(box.position.y) < 0.01, n + ": steht auf dem Boden")
			var img := (mi.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture.get_image()
			if img.is_compressed():
				img.decompress()
			check(maxi(img.get_width(), img.get_height()) <= 512, n + ": Textur höchstens 512")
			var blue := 0
			var total := 0
			for y in range(0, img.get_height(), 8):
				for x in range(0, img.get_width(), 8):
					var c := img.get_pixel(x, y).srgb_to_linear()
					total += 1
					if c.b > 0.08 and (c.b - maxf(c.r, c.g)) / c.b > 0.5:
						blue += 1
			var share := float(blue) / total
			check(share > 0.05 and share < 0.9, n + ": Volksfarbe nur auf einem Teil (%.2f)" % share)
			node.free()
		check(size["city"].y > size["settlement"].y * 1.5, volk + ": Stadt deutlich höher als Siedlung")
		check(size["city"].x > size["settlement"].x * 1.5, volk + ": Stadt deutlich breiter als Siedlung")
		check(absf(size["road"].x - 0.62) < 0.01, volk + ": Straße 0,62 lang, längs X")
	bv.free()


## Geländeprofil je Landschaft (designkonzept_v2): Höhenreihenfolge, flache Randzone, Chip-Terrasse.
## Interaktiver Wurf: die Augen kommen vorab aus der Spiel-RNG (draw_dice), roll() übernimmt genau diese;
## gleiche Zufallsfolge wie vorher (zwei Würfe aus derselben RNG).
func test_dice_draw() -> void:
	var cfg := Game.load_config("res://data/balance.json", "standard")
	var a = Game.new()
	a.setup(cfg, ["handelsliga", "bergvolk", "waldlaeufer"], 9)
	var b = Game.new()
	b.setup(cfg, ["handelsliga", "bergvolk", "waldlaeufer"], 9)
	for g in [a, b]:
		g.phase = Game.Phase.ROLL
	var dd: Array = a.draw_dice()
	eq(a.draw_dice(), dd, "zweimal ziehen: dieselben Augen")
	check(dd[0] >= 1 and dd[0] <= 6 and dd[1] >= 1 and dd[1] <= 6, "Augen 1–6")
	check(a.roll().ok, "würfeln")
	eq(a.last_roll, dd, "roll übernimmt die gezogenen Augen")
	eq(a.pending_dice, [], "danach nichts mehr vorgemerkt")
	b.roll()
	eq(b.last_roll, dd, "ohne draw_dice dieselbe Zufallsfolge")
	var c = Game.new()
	c.setup(cfg, ["handelsliga", "bergvolk", "waldlaeufer"], 9)
	c.phase = Game.Phase.ROLL
	var seven: Array = c.draw_dice(7)
	eq(seven[0] + seven[1], 7, "festgelegte Summe (Tutorial)")
	c.roll(7)
	eq(c.last_roll, seven, "roll(7) zeigt die vorab gezogenen Augen")
	var cfg_dice: Dictionary = cfg.get("dice", {})
	check(float(cfg_dice.get("shake_g", 0)) > 0.5, "Schüttel-Schwelle in balance.json")
	check(float(cfg_dice.get("ai_delay", -1)) >= 0.0, "KI-Pause in balance.json")


## Wurf im Brett: Würfel schweben, fliegen in THROW_SECONDS, prallen dreimal je Würfel auf und liegen mit den
## gewürfelten Augen oben.
func test_dice_throw() -> void:
	for v in range(1, 7):
		eq(BoardView.face_on_top(BoardView.face_up(v)), v, "Seite %d oben" % v)
		eq(BoardView.face_on_top(Basis(Vector3.UP, 1.1) * BoardView.face_up(v)), v, "Seite %d oben, gedreht" % v)
	var from := Transform3D(Basis.from_euler(Vector3(0.5, 1.0, 0.3)).scaled(Vector3.ONE * 3.0), Vector3(1, 4, 2))
	var to := Transform3D(BoardView.face_up(5).scaled(Vector3.ONE * 0.8), Vector3(5, 0.3, 6))
	var t0: Transform3D = BoardView.throw_xf(from, to, 0.0)
	var t1: Transform3D = BoardView.throw_xf(from, to, 1.0)
	check(t0.origin.distance_to(from.origin) < 0.4, "Wurf beginnt am Schwebeplatz")
	check(t1.origin.distance_to(to.origin) < 0.001, "Wurf endet auf dem Ruheplatz")
	eq(BoardView.face_on_top(t1.basis), 5, "Endlage zeigt die Augenzahl")
	check(BoardView.face_on_top(t0.basis) == BoardView.face_on_top(from.basis), "Start in Schwebelage")
	# Kräftig geworfen (Taste lange gehalten): gleiche Start- und Endlage, höhere Sprünge.
	for f in [0.25, 0.5, 1.0]:
		var e1: Transform3D = BoardView.throw_xf(from, to, 1.0, f)
		check(e1.origin.distance_to(to.origin) < 0.001 and BoardView.face_on_top(e1.basis) == 5, "kräftiger Wurf endet gleich (%.2f)" % f)
		check(BoardView.throw_xf(from, to, 0.0, f).basis.get_rotation_quaternion().angle_to(t0.basis.get_rotation_quaternion()) < 0.01, "kräftiger Wurf beginnt in Schwebelage (%.2f)" % f)
	var mid := (BoardView.DICE_HITS[0][0] + BoardView.DICE_HITS[1][0]) * 0.5
	check(BoardView.throw_xf(from, to, mid, 1.0).origin.y > BoardView.throw_xf(from, to, mid, 0.0).origin.y, "kräftiger Wurf springt höher")
	eq(DiceInput.hold_force(0.0, 1.2), 0.0, "kurz gedrückt: normaler Wurf")
	eq(DiceInput.hold_force(0.6, 1.2), 0.5, "halb gehalten: halbe Kraft")
	eq(DiceInput.hold_force(9.0, 1.2), 1.0, "Kraft begrenzt")
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), ["handelsliga", "bergvolk", "waldlaeufer"], 5)
	var bv = BoardView.new()
	bv.build(g)
	var hits := [0]
	var landed := [0]
	bv.dice_hit.connect(func(_s): hits[0] += 1)
	bv.dice_landed.connect(func(): landed[0] += 1)
	bv.await_dice()
	eq(bv.dice_mode(), "await", "Würfel schweben")
	bv.hold_dice(true, 0.5)
	check(bv.dice_held(), "Würfel in der Hand")
	eq(bv.get_node("Dice").get_child_count(), 2, "zwei Würfel")
	bv.throw_dice(6, 2, 1.0, 0.8)
	eq(bv.dice_mode(), "throw", "Würfel fliegen")
	check(not bv.dice_held(), "Wurf: aus der Hand")
	var t := 0.0
	while t < BoardView.THROW_SECONDS + 0.2:
		bv._update_dice(0.05)
		t += 0.05
	eq(bv.dice_mode(), "rest", "Würfel liegen")
	eq(landed[0], 1, "einmal gelandet")
	eq(hits[0], 2 * BoardView.DICE_HITS.size(), "Aufprallklänge je Würfel")
	var dice: Array = bv.get_node("Dice").get_children()
	eq(BoardView.face_on_top(dice[0].transform.basis), 6, "erster Würfel zeigt 6")
	eq(BoardView.face_on_top(dice[1].transform.basis), 2, "zweiter Würfel zeigt 2")
	bv.free()


## Würfeln per Schütteln (Ruck über der Schwelle in g) und Hinweistexte je Gerät.
func test_dice_input() -> void:
	var g := Vector3(0, -9.81, 0)
	check(not DiceInput.is_shake(g, g, 9.81, 1.2), "Ruhe ist kein Schütteln")
	check(not DiceInput.is_shake(g + Vector3(5, 0, 0), g, 9.81, 1.2), "leichtes Kippen ist kein Schütteln")
	check(DiceInput.is_shake(g + Vector3(14, 6, 0), g, 9.81, 1.2), "kräftiger Ruck würfelt")
	check(not DiceInput.can_shake(-1), "Tastatur kann nicht schütteln")
	eq(DiceInput.roll_call(-1, false), "Leertaste / Enter: Würfeln", "Hinweis Tastatur")
	eq(DiceInput.roll_call(0, false), "A: Würfeln", "Hinweis Controller")
	eq(DiceInput.roll_call(0, true), "A: Würfeln · oder schütteln", "Hinweis mit Bewegungssensor")
	# Weniger empfindlich (Mattis 22.12.): ein Ruck (Hinlegen, Anstoßen) wirft nicht, erst mehrere kurz hintereinander.
	var cfg: Dictionary = Game.load_config("res://data/balance.json", "standard").get("dice", {})
	check(float(cfg.get("shake_g", 0)) >= 2.0, "Schüttel-Schwelle hoch genug")
	var hand = DiceHand.new(null, cfg)
	var thrown := false
	for i in 20:
		hand.advance(1.0 / 60.0)
		thrown = hand.feed(i < 4) or thrown
	check(not thrown, "ein langer Ruck wirft nicht")
	hand.advance(2.0)
	thrown = false
	for i in 60:
		hand.advance(1.0 / 60.0)
		thrown = hand.feed(i % 8 < 2 and i < 40) or thrown
	check(thrown, "mehrmals kräftig geschüttelt: Wurf")
	hand.advance(2.0)
	thrown = false
	for i in 6:
		hand.advance(1.0 / 60.0)
		thrown = hand.feed(i % 2 == 0) or thrown
	check(not thrown, "kurzes Klappern (unter der Mindestdauer) wirft nicht")


## Anzahl Paare (a, b) aus ids, bei denen b von a aus mit den Richtungen dirs nicht erreichbar ist.
func _nav_unreachable(bv, kind: String, ids: Array, dirs: Array) -> int:
	var adj := {}
	for a in ids:
		var s := {}
		for d in dirs:
			s[bv.step_selection(kind, ids, int(a), d)] = true
		adj[int(a)] = s.keys()
	var bad := 0
	for a in ids:
		var seen := {int(a): true}
		var q := [int(a)]
		while not q.is_empty():
			var c: int = q.pop_front()
			for n in adj[c]:
				if not seen.has(n):
					seen[n] = true
					q.append(n)
		bad += ids.size() - seen.size()
	return bad


## Fehlerbericht Mattis: Auf dem großen Brett waren mit vier Richtungen manche Plätze unerreichbar. Beweis:
## Für alle Brettgrößen und mehrere Seeds ist von jedem gültigen Ziel aus jedes andere erreichbar – nur mit
## dem Steuerkreuz (4 Richtungen) und mit Stick-Richtungen in 8 und 16 Winkeln; Ecken (alle Siedlungsplätze
## und dünne Teilmengen wie mitten in der Partie), Kanten, Felder. Das Weiterschalten (X) deckt alle ab.
func test_board_nav_reachable() -> void:
	var dir_sets := {}
	for n in [4, 8, 16]:
		var ds: Array = []
		for k in n:
			ds.append(Vector2.from_angle(TAU * k / n))
		dir_sets[n] = ds
	var cases := 0
	for preset in ["standard", "gross", "riesig"]:
		for seed in [1, 7, 23]:
			var g = Game.new()
			g.setup(Game.load_config("res://data/balance.json", preset), ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"], seed)
			var bv = BoardView.new()
			bv.build(g)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed
			var edges: Array = []
			for i in g.board.edges.size():
				edges.append(i)
			var verts: Array = g.valid_settlement_spots(0)
			var sets := {
				"Ecken": ["vertex", verts], "Kanten": ["edge", edges], "Felder": ["hex", g.valid_storm_hexes()],
				"Ecken 10 %": ["vertex", verts.filter(func(_v): return rng.randf() < 0.1)],
				"Kanten 10 %": ["edge", edges.filter(func(_v): return rng.randf() < 0.1)],
				"Ecken 30 %": ["vertex", verts.filter(func(_v): return rng.randf() < 0.3)],
			}
			for name in sets:
				var kind: String = sets[name][0]
				var ids: Array = sets[name][1]
				if ids.size() < 2:
					continue
				cases += 1
				for n in [4, 8, 16]:
					var bad := _nav_unreachable(bv, kind, ids, dir_sets[n])
					check(bad == 0, "%s Seed %d, %s, %d Richtungen: %d unerreichbare Paare" % [preset, seed, name, n, bad])
				# Weiterschalten: einmal reihum trifft jedes Ziel genau einmal und kehrt zum Anfang zurück.
				var seen := {}
				var c: int = bv.cycle_selection(kind, ids, -1)
				var first := c
				for i in ids.size():
					seen[c] = true
					c = bv.cycle_selection(kind, ids, c)
				check(seen.size() == ids.size() and c == first, "%s Seed %d, %s: Weiterschalten erreicht alle" % [preset, seed, name])
			bv.free()
	check(cases >= 45, "genug Navigationsfälle (%d)" % cases)


## Eingabe: Stick frei in 360°, zwei Tasten zusammen ergeben einen Diagonalsprung (sofort, ohne Doppelsprung).
func test_board_nav_input() -> void:
	var ir = load("res://scripts/autoload/input_router.gd").new()
	ir._state(2).stick = Vector2(0.6, -0.6)
	check(ir.nav_vector(2, &"right").is_equal_approx(Vector2(1, -1).normalized()), "Stick schräg: Richtung des Sticks")
	ir._state(2).stick = Vector2(0.95, 0.31)
	check(absf(ir.nav_vector(2, &"right").angle() - Vector2(0.95, 0.31).angle()) < 0.001, "Stick in beliebigem Winkel (18°)")
	ir._state(2).stick = Vector2.ZERO
	ir._state(2).active = {&"up": 0.4, &"left": 0.4}
	check(ir.nav_vector(2, &"up").is_equal_approx(Vector2(-1, -1).normalized()), "Steuerkreuz hoch+links: Diagonale")
	ir._held[ir.KEYBOARD] = {KEY_DOWN: &"down", KEY_RIGHT: &"right"}
	check(ir.nav_vector(ir.KEYBOARD, &"right").is_equal_approx(Vector2(1, 1).normalized()), "Tastatur runter+rechts: Diagonale")
	ir.free()
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "gross"), ["handelsliga", "bergvolk"], 3)
	var bv = BoardView.new()
	bv.build(g)
	var ids: Array = g.valid_settlement_spots(0)
	var start: int = ids[ids.size() / 2]
	var nav = BoardNav.new()
	var a: int = nav.step(bv, "vertex", ids, start, 0, Vector2.RIGHT, 1000)
	eq(a, bv.step_selection("vertex", ids, start, Vector2.RIGHT), "erster Druck springt sofort")
	var b: int = nav.step(bv, "vertex", ids, a, 0, Vector2(1, -1).normalized(), 1060)
	eq(b, bv.step_selection("vertex", ids, start, Vector2(1, -1).normalized()), "zweite Taste kurz danach: ein Diagonalsprung vom Ausgangsplatz")
	eq(nav.step(bv, "vertex", ids, b, 0, Vector2(1, -1).normalized(), 1100), b, "gleiche Richtung gleich nochmal: kein Doppelsprung")
	var c: int = nav.step(bv, "vertex", ids, b, 0, Vector2(1, -1).normalized(), 1400)
	eq(c, bv.step_selection("vertex", ids, b, Vector2(1, -1).normalized()), "später: normaler nächster Sprung")
	bv.free()


## Gesamtansicht am Controller: LB kurz zoomt nur weg, LB halten meldet einmal je Druck die Gesamtansicht
## (Tastatur: Q bzw. ihre Taste); andere gehaltene Tasten tun das nie.
func test_camera_home_hold() -> void:
	var ir = InputRouterScript.new()
	var got: Array = []
	ir.camera_home.connect(func(d: int) -> void: got.append(d))
	ir._held[3] = {JOY_BUTTON_LEFT_SHOULDER: &"lb"}
	ir._watch_home_hold(ir.HOME_HOLD * 0.6)
	eq(got, [], "LB kurz: noch keine Gesamtansicht")
	ir._watch_home_hold(ir.HOME_HOLD * 0.6)
	eq(got, [3], "LB gehalten: Gesamtansicht für diesen Controller")
	ir._watch_home_hold(ir.HOME_HOLD * 2.0)
	eq(got, [3], "weiter gehalten: nur einmal je Druck")
	ir._held[3] = {}
	ir._watch_home_hold(0.1)
	ir._held[3] = {JOY_BUTTON_LEFT_SHOULDER: &"lb"}
	ir._watch_home_hold(ir.HOME_HOLD * 1.1)
	eq(got, [3, 3], "neuer Druck: wieder")
	ir._held[ir.KEYBOARD] = {KEY_E: &"rb", KEY_X: &"x"}
	ir._watch_home_hold(ir.HOME_HOLD * 3.0)
	eq(got, [3, 3], "RB oder X halten: keine Gesamtansicht")
	ir._held[ir.KEYBOARD] = {KEY_Q: &"lb"}
	ir._watch_home_hold(ir.HOME_HOLD * 1.1)
	eq(got, [3, 3, ir.KEYBOARD], "Q halten: Gesamtansicht auch per Tastatur")
	ir.free()


## Cursorstart beim Siedlungsbau: das Ende der eigenen Straßenkette (weitester Platz über eigene Straßen),
## nicht ein Platz mitten in der Kette; Kettenende ist gültig (Abstandsregel), Platz neben der Siedlung nicht.
func test_settlement_start_spot() -> void:
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), ["handelsliga", "bergvolk"], 5)
	g.setup_step = g.setup_order.size()
	g.phase = Game.Phase.MAIN
	g.active = 0
	for v0 in [0, 12, 30]:
		g.buildings.clear()
		g.roads.clear()
		g.buildings[v0] = {"player": 0, "city": false}
		var path := [v0]
		var cur: int = v0
		for k in 4:
			for ei in g.board.vertices[cur].edges:
				var e = g.board.edges[ei]
				var nx: int = e.b if e.a == cur else e.a
				if not path.has(nx) and not g.roads.has(ei):
					g.roads[ei] = 0
					cur = nx
					path.append(nx)
					break
		var ids: Array = g.valid_settlement_spots(0)
		if not g._distance_ok(path[-1]):
			continue
		check(ids.has(path[-1]), "Kette ab %d: Ende gültig" % v0)
		check(not ids.has(path[1]), "Kette ab %d: Platz neben der Siedlung ungültig" % v0)
		eq(g.settlement_start_spot(0, ids), path[-1], "Kette ab %d: Cursor beginnt am Kettenende" % v0)
	eq(g.settlement_start_spot(1, g.valid_settlement_spots(0)), -1, "ohne eigene Straße kein Startplatz")


## CIE-L*a*b* einer sRGB-Farbe (D65), für messbare Kontraste der Palette.
func _lab(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	var x := (0.4124 * l.r + 0.3576 * l.g + 0.1805 * l.b) / 0.95047
	var y := 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b
	var z := (0.0193 * l.r + 0.1192 * l.g + 0.9505 * l.b) / 1.08883
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	return Vector3(116.0 * f.call(y) - 16.0, 500.0 * (f.call(x) - f.call(y)), 200.0 * (f.call(y) - f.call(z)))


## Kontrast der Palette (Low-Poly, Pastell; Mattis, 16.12.): Landschaften klar trennbar, Volksfarben heben sich
## vom Brett ab, Strand trennt Insel und Meer (Werte als CIE-L*a*b*, ΔE = Abstand).
## Design-System (DESIGN.md): Oberflächen-Dateien nehmen Schriftgrößen und Farben aus UITheme. Neue Abweichungen
## fallen hier auf, statt sich wieder zu verstreuen.
func test_design_tokens() -> void:
	var T = load("res://scripts/ui/ui_theme.gd")
	var scale := [T.FS_SMALL, T.FS_BODY, T.FS_SUBHEAD, T.FS_LEAD, T.FS_HEADING, T.FS_DISPLAY, T.FONT_SIZE_TITLE]
	for i in range(1, scale.size()):
		check(scale[i] > scale[i - 1], "Schriftstufen steigen: %s" % str(scale))
	eq(T.FS_SMALL, T.MIN_FONT, "kleinste Stufe ist die Mindestschrift")
	check(T.T_FAST < T.T_STD and T.T_STD < T.T_SLOW and T.T_SLOW < T.T_FLASH, "Dauern steigen")
	# Gezeichnete Bilder (Symbole, Schilder, Controller-Bildchen) dürfen eigene Farben tragen.
	var pictures := ["ui_theme.gd", "symbol_icon.gd", "trader_sign.gd", "volk_symbol.gd", "lobby.gd", "kt_art.gd", "kt_box.gd", "button_glyph.gd"]
	var raw_size := RegEx.create_from_string("\\bfs\\(\\d|font_size\", \\d")
	var raw_color := RegEx.create_from_string("Color\\(\"#")
	var raw_radius := RegEx.create_from_string("set_corner_radius_all\\(\\d")
	var bad_size: Array[String] = []
	var bad_color: Array[String] = []
	var bad_radius: Array[String] = []
	for dir in ["res://scripts/ui", "res://scripts/archipel", "res://scripts/view", "res://scripts/game"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd") or f == "ui_theme.gd":
				continue
			var lines := FileAccess.get_file_as_string(dir + "/" + f).split("\n")
			for n in lines.size():
				if raw_size.search(lines[n]) != null:
					bad_size.append("%s:%d" % [f, n + 1])
				if dir == "res://scripts/ui" and not pictures.has(f) and raw_color.search(lines[n]) != null:
					bad_color.append("%s:%d" % [f, n + 1])
				if not pictures.has(f) and raw_radius.search(lines[n]) != null:
					bad_radius.append("%s:%d" % [f, n + 1])
	check(bad_size.is_empty(), "Schriftgrößen nur als UITheme.FS_… (DESIGN.md), nicht als Zahl: %s" % ", ".join(bad_size))
	check(bad_color.is_empty(), "Farben der Oberfläche nur aus UITheme, nicht als Color(\"#…\"): %s" % ", ".join(bad_color))
	check(bad_radius.is_empty(), "Ecken nur als UITheme.R_… (DESIGN.md), nicht als Zahl: %s" % ", ".join(bad_radius))
	check(T.R_XS < T.R_S and T.R_S < T.R_M and T.R_M < T.R_L, "Ecken steigen")
	eq([T.GAP_XS, T.GAP_S, T.GAP_M, T.GAP_L, T.GAP_XL, T.GAP_XXL], [4, 6, 8, 12, 16, 24], "Abstands-Raster")
	# Eingepasster Text geht nie unter die Mindestschrift.
	var l := Label.new()
	T.fit_text(l, T.FS_LEAD, 10)
	eq(int(l.get_meta("fit_min")), T.MIN_FONT, "fit_text unterschreitet MIN_FONT nicht")
	l.free()


func test_palette_contrast() -> void:
	var land := ["forest", "hills", "pasture", "fields", "mountains", "desert"]
	var min_de := 999.0
	var lum := {}
	for i in land.size():
		lum[land[i]] = _lab(BoardView.TERRAIN_COLORS[land[i]]).x
		for j in range(i + 1, land.size()):
			min_de = minf(min_de, _lab(BoardView.TERRAIN_COLORS[land[i]]).distance_to(_lab(BoardView.TERRAIN_COLORS[land[j]])))
	check(min_de >= 20.0, "Landschaften paarweise mindestens ΔE 20 auseinander (ist %.1f)" % min_de)
	check(lum.values().max() - lum.values().min() >= 35.0, "Helligkeitsspanne der Landschaften mindestens 35 L*")
	check(lum["forest"] < lum["hills"] and lum["hills"] < lum["mountains"] and lum["mountains"] < lum["pasture"]
		and lum["pasture"] < lum["fields"] and lum["fields"] < lum["desert"], "Stufen: Wald dunkel … Gebirge mittel … Weide/Acker/Wüste hell")
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	var min_p := 999.0
	for p in data.peoples.values():
		for t in land:
			min_p = minf(min_p, _lab(Color(p.color)).distance_to(_lab(BoardView.TERRAIN_COLORS[t])))
	check(min_p >= 20.0, "Volksfarben mindestens ΔE 20 zu jeder Landschaft (ist %.1f)" % min_p)
	# Handelsliga (Mattis 22.12.): kräftiges Kupferorange statt Weiß, klar von Lehm/Hügel getrennt.
	var liga := _lab(Color(data.peoples.handelsliga.color))
	check(liga.distance_to(_lab(Color("#a35a3a"))) >= 25.0 and liga.distance_to(_lab(BoardView.TERRAIN_COLORS.hills)) >= 25.0, "Handelsliga klar von Lehm getrennt")
	check(liga.x >= 55.0 and Vector2(liga.y, liga.z).length() >= 50.0, "Handelsliga kräftig und gut sichtbar")
	check(_lab(BoardView.BEACH_COLOR).x - _lab(BoardView.TERRAIN_COLORS.sea).x >= 15.0, "Sandrand hebt sich vom Meer ab")
	eq(BoardView.BEACH_COLOR, BoardView.BOARD_SAND, "Fugen und Rand im Brett-Sand")
	check(_lab(BoardView.TERRAIN_COLORS.desert).x > _lab(BoardView.BOARD_SAND).x, "Wüste heller als Fugen und Rand")
	check(_lab(Color("#f2ead6")).x - _lab(BoardView.BOARD_SAND).x >= 15.0, "Figurensockel heben sich vom Sand ab")
	# Farbnamen in Texten kommen aus balance.json (color_name), nie fest im Text.
	for id in data.peoples:
		check(str(data.peoples[id].get("color_name", "")) != "", "%s: Farbname in balance.json" % id)
	var tut := FileAccess.get_file_as_string("res://scripts/game/tutorial.gd")
	check(not tut.contains("(Farbe Orange)"), "Tutorial nennt keine fest verdrahtete Volksfarbe")


## Farbe, wie sie bei voll ausgeprägter Farbsehschwäche erscheint (Machado u. a. 2009, linear gerechnet).
func _cvd(c: Color, m: Array) -> Color:
	var l := c.srgb_to_linear()
	var v := Vector3(l.r, l.g, l.b)
	return Color(clampf(m[0].dot(v), 0, 1), clampf(m[1].dot(v), 0, 1), clampf(m[2].dot(v), 0, 1)).linear_to_srgb()


## Volksfarben bleiben auch bei Rot-, Grün- und Blauschwäche paarweise trennbar (früher Purpur/Königsblau: ΔE 8).
func test_people_colors_cvd() -> void:
	var kinds := {
		"normal": [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		"Rotschwäche": [Vector3(0.152286, 1.052583, -0.204868), Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)],
		"Grünschwäche": [Vector3(0.367322, 0.860646, -0.227968), Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.01182, 0.04294, 0.968881)],
		"Blauschwäche": [Vector3(1.255528, -0.076749, -0.178779), Vector3(-0.078411, 0.930809, 0.147602), Vector3(0.004733, 0.691367, 0.3039)],
	}
	var peoples: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json")).peoples
	var ids := peoples.keys()
	for k in kinds:
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				var de := _lab(_cvd(Color(peoples[ids[i]].color), kinds[k])).distance_to(_lab(_cvd(Color(peoples[ids[j]].color), kinds[k])))
				check(de >= 20.0, "%s: %s und %s mindestens ΔE 20 (ist %.1f)" % [k, ids[i], ids[j], de])
	# Figurenfarbe (board_color) der Waldläufer: auch bei Blauschwäche weit genug von der Handelsliga (im Spielbild unter
	# warmem Licht bleibt davon rund zwei Drittel, gemessen mit tools/farbschwaeche.py: ΔE ≥ 23 je Figurenart).
	for k in kinds:
		var hl := _lab(_cvd(Color(peoples.handelsliga.color), kinds[k]))
		var wl := _lab(_cvd(Color(peoples.waldlaeufer.board_color), kinds[k]))
		check(hl.distance_to(wl) >= 33.0, "%s: Figurenfarbe Waldläufer mindestens ΔE 33 von der Handelsliga (ist %.1f)" % [k, hl.distance_to(wl)])
	check(Settings.defaults().piece_symbols, "Volkssymbole auf Figuren sind standardmäßig an")
	# Wappenfeld der Waldläufer in Volksfarbe.
	var img := (load("res://assets/ui/wappen_waldlaeufer.png") as Texture2D).get_image()
	check(_lab(img.get_pixel(100, 80)).distance_to(_lab(Color(peoples.waldlaeufer.color))) < 8.0, "Wappen der Waldläufer in Volksfarbe")


## Feldarten bleiben auch bei Farbsehschwäche trennbar, vor allem über die Helligkeit (23.12., tools/farbschwaeche.py:
## vorher Wald–Lehm und Acker–Weide bei Rot-/Grünschwäche ΔE 7–8, Acker–Wüste bei Blauschwäche ΔE 9); die rote Zahl
## auf 6/8 hebt sich bei Rotschwäche in der Helligkeit von der dunklen Schrift ab.
func test_terrain_colors_cvd() -> void:
	var kinds := {
		"Rotschwäche": [Vector3(0.152286, 1.052583, -0.204868), Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)],
		"Grünschwäche": [Vector3(0.367322, 0.860646, -0.227968), Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.01182, 0.04294, 0.968881)],
		"Blauschwäche": [Vector3(1.255528, -0.076749, -0.178779), Vector3(-0.078411, 0.930809, 0.147602), Vector3(0.004733, 0.691367, 0.3039)],
	}
	var land := ["forest", "hills", "pasture", "fields", "mountains", "desert"]
	for k in kinds:
		var worst := 999.0
		var pair := ""
		for i in land.size():
			for j in range(i + 1, land.size()):
				var de := _lab(_cvd(BoardView.TERRAIN_COLORS[land[i]], kinds[k])).distance_to(_lab(_cvd(BoardView.TERRAIN_COLORS[land[j]], kinds[k])))
				if de < worst:
					worst = de
					pair = "%s/%s" % [land[i], land[j]]
		check(worst >= 10.0, "%s: Feldarten mindestens ΔE 10 auseinander (%s ist %.1f)" % [k, pair, worst])
	var red := _lab(_cvd(BoardView.HOT_INK, kinds["Rotschwäche"]))
	check(red.distance_to(_lab(_cvd(Color("#2b2118"), kinds["Rotschwäche"]))) >= 32.0, "Rotschwäche: rote Zahl (6/8) hebt sich von der dunklen ab")
	check(red.distance_to(_lab(_cvd(Color("#f1e4c6"), kinds["Rotschwäche"]))) >= 45.0, "Rotschwäche: rote Zahl gut lesbar auf dem Chip")


## Würfel mit leicht abgerundeten Kanten (Mattis 22.12., K-14); die Augen liegen ganz auf der flachen Fläche.
func test_die_rounded() -> void:
	var arr: Array = BoardView.rounded_die_arrays(BoardView.DIE_SIZE, BoardView.DIE_ROUND)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var aabb := AABB(verts[0], Vector3.ZERO)
	var far := 0.0
	for v in verts:
		aabb = aabb.expand(v)
		far = maxf(far, v.length())
	check(aabb.size.is_equal_approx(Vector3.ONE * BoardView.DIE_SIZE), "Würfel behält seine Kantenlänge")
	check(far < BoardView.DIE_SIZE * 0.5 * sqrt(3.0) - 0.01, "Ecken sind abgerundet")
	check(BoardView.DIE_ROUND >= 0.05 and BoardView.DIE_ROUND <= 0.14, "Rundung leicht und Augen auf der flachen Fläche")
	var bv := BoardView.new()
	var mesh: ArrayMesh = bv._die_mesh()
	eq(mesh.get_surface_count(), 3, "Körper, Augen, rote Eins")
	bv.free()


## Rohstoffsymbole (Mattis 22.12., K-11 bis K-13): ein Stil ohne schwarze Kontur, Motiv mittig, unter 32 px die
## vereinfachte Fassung.
func test_res_icons() -> void:
	for r in Res.COUNT:
		var tex: Texture2D = Res.icon(r)
		eq(tex.pick(Vector2(24, 24)), Res.icon_small(r), "%s: klein gezeichnet die einfache Fassung" % Res.KEYS[r])
		eq(tex.pick(Vector2(48, 48)), Res.icon_full(r), "%s: groß die volle Fassung" % Res.KEYS[r])
		for suffix in ["", "_klein"]:
			var src := FileAccess.get_file_as_string("res://assets/icons/res_%s%s.svg" % [Res.KEYS[r], suffix])
			check(not src.contains("#2b1d12") and not src.contains("#000"), "%s%s: keine schwarze Kontur" % [Res.KEYS[r], suffix])
			var img := Image.new()
			img.load_svg_from_string(src, 2.0)
			var mn := Vector2(9999, 9999)
			var mx := Vector2(-1, -1)
			for y in img.get_height():
				for x in img.get_width():
					if img.get_pixel(x, y).a > 0.2:
						mn = mn.min(Vector2(x, y))
						mx = mx.max(Vector2(x, y))
			var c := (mn + mx) * 0.5 / 2.0
			check(c.distance_to(Vector2(31.5, 31.5)) < 2.0, "%s%s: Motiv mittig (Mitte %s)" % [Res.KEYS[r], suffix, c])
			check(maxf(mx.x - mn.x, mx.y - mn.y) / 2.0 > 48.0, "%s%s: Motiv füllt den Rahmen" % [Res.KEYS[r], suffix])


## Begrenzer auf dem Master-Bus: Würfel, Musik und Effekte zusammen übersteuern nicht.
func test_master_limiter() -> void:
	var layout: AudioBusLayout = load("res://default_bus_layout.tres")
	var fx = layout.get("bus/0/effect/0/effect")
	check(fx is AudioEffectHardLimiter, "Master hat einen Begrenzer")
	if fx is AudioEffectHardLimiter:
		check(fx.ceiling_db <= -0.5 and fx.pre_gain_db == 0.0, "Grenze knapp unter 0 dB, keine Anhebung")
	check(AudioServer.get_bus_effect_count(0) == 1 and AudioServer.is_bus_effect_enabled(0, 0), "Begrenzer aktiv")


## „Spiel laden“: Tastenhinweise nur in der Fußzeile, passend zum Platz; auf der Tafel nur Rückfragen.
func test_save_slots_hints() -> void:
	var v = load("res://scripts/ui/save_slots_view.gd").new()
	v.infos = [{"slot": 1, "status": "empty"}, {"slot": 2, "status": "broken", "err": ""}]
	var cmds := func() -> Array: return v.key_hints().map(func(p): return p[0])
	v._render()
	eq(cmds.call(), [&"back"], "freier Platz: nur Zurück")
	var texts := func(info: Dictionary) -> Array:
		var card: Control = v._card(info, false)
		var out: Array = card.find_children("*", "Label", true, false).map(func(l): return l.text)
		card.free()
		return out
	eq(texts.call(v.infos[0]), ["Platz 1"], "Laden: Die leere Karte braucht kein Wort")
	v.mode = "overwrite"
	eq(texts.call(v.infos[0]), ["Platz 1", "Frei"], "Überschreiben: Der freie Platz ist ein Ziel")
	v.mode = "load"
	var saved := {"slot": 1, "status": "ok", "saved_at": 0, "meta": {"turn": 8, "players": [{"people": "bergvolk", "bot": true, "vp": 12}]}}
	eq(texts.call(saved).slice(0, 3), ["Platz 1", "PC", "12"], "Siegpunkte als Zahl im Siegel, ohne „SP“")
	v.handle(&"right")
	eq(cmds.call(), [&"x", &"back"], "beschädigter Platz: löschen, nicht laden")
	var asked: Array = []
	v.delete_requested.connect(func(slot: int): asked.append(slot))
	v.handle(&"x")
	eq(asked, [2], "X fragt das Menü nach dem Löschen (eigene Sicherheitsfrage)")
	var chosen: Array = []
	v.chosen.connect(func(slot: int): chosen.append(slot))
	v.handle(&"accept")
	eq(chosen, [], "A auf beschädigtem Platz lädt nichts")
	v.infos[1] = {"slot": 2, "status": "ok"}
	eq(cmds.call(), [&"accept", &"x", &"back"], "Spielstand: laden, löschen, zurück")
	# Überschreiben-Auswahl: A wählt nicht sofort, sondern fragt das Menü (eigene Sicherheitsfrage wie beim Löschen).
	v.mode = "overwrite"
	var ow: Array = []
	v.overwrite_requested.connect(func(slot: int): ow.append(slot))
	v.handle(&"accept")
	eq([ow, chosen], [[2], []], "A fragt nach dem Überschreiben, nichts gewählt")
	# Laden: Links/Rechts überspringt freie Plätze; beim Überschreiben ist jeder Platz ein Ziel.
	v.mode = "load"
	v.infos = [{"slot": 1, "status": "broken", "err": ""}, {"slot": 2, "status": "empty"}, {"slot": 3, "status": "empty"}, {"slot": 4, "status": "broken", "err": ""}]
	v.index = 0
	v.handle(&"right")
	eq(v.index, 3, "Laden: Rechts springt über freie Plätze zum nächsten Spielstand")
	v.handle(&"right")
	eq(v.index, 0, "Laden: am Ende wieder vorn")
	v.handle(&"left")
	eq(v.index, 3, "Laden: Links ebenso")
	v.mode = "overwrite"
	v.handle(&"left")
	eq(v.index, 2, "Überschreiben: jeder Platz wählbar")
	v.free()


## Fester Stil Low-Poly (Mattis, 16.12.): facettierte Flächen, wenige Büsche, kein Tilt-Shift, warmes tiefes
## Licht mit Dunst und sanftem Bloom; alte Einstellung „stil“ aus dem Prototyp wird beim Laden verworfen.
func test_stil_lowpoly() -> void:
	var old := Settings.sanitize({"stil": "tinyglade", "music": 3, "board": "riesig"})
	check(not old.has("stil"), "alte Einstellung stil wird verworfen")
	eq([old.music, old.board], [3, "riesig"], "übrige Einstellungen bleiben")
	for f in ["toon", "prop_toon", "terrain", "sea"]:
		var src := FileAccess.get_file_as_string("res://assets/shaders/%s.gdshader" % f)
		check(src.contains("cross(dFdx(") and not src.contains("uniform float facet"), "%s: immer facettiert" % f)
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), ["handelsliga", "bergvolk", "waldlaeufer"], 5)
	var bv = BoardView.new()
	bv.build(g)
	var bush := 0
	for f in bv.find_children("Bush*", "MultiMeshInstance3D", true, false):
		bush += (f as MultiMeshInstance3D).multimesh.instance_count
	check(bush > 0 and bush < 120, "wenige Büsche auf Weide und Wald (%d)" % bush)
	check(bv.camera().attributes == null, "keine Tiefenunschärfe")
	var we: WorldEnvironment = bv.find_child("Environment", true, false)
	check(we.environment.fog_enabled and we.environment.glow_blend_mode == Environment.GLOW_BLEND_MODE_SOFTLIGHT, "sanfter Dunst und Bloom")
	var sun: DirectionalLight3D = bv.find_child("Sun", true, false)
	check(sun.rotation_degrees.x > -35.0 and sun.light_color.r > sun.light_color.b, "warme, tief stehende Sonne")
	var tm: ShaderMaterial = bv._terrain_mat("pasture", bv.terrain_color("pasture"))
	check(int(tm.get_shader_parameter("ao_count")) > 0, "Kontaktschatten unter Requisiten")
	bv.free()


## Figurenfarben: gegen das warme Licht ausgeglichen, sodass Volksfarbe mal Lichtfarbe wieder den Farbton aus
## balance.json ergibt (kein Kippen von Purpur ins Magenta); Grundtextur wird vor dem Einfärben entsättigt.
func test_piece_color_balance() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	for id in data.peoples:
		var c := Color(data.peoples[id].color)
		var pc: Color = BoardView.piece_color(c)
		var l := pc.srgb_to_linear()
		check(maxf(l.r, maxf(l.g, l.b)) <= 1.0001, "%s: Figurenfarbe nicht übersteuert" % id)
		var lit := Color(l.r * BoardView.PIECE_LIGHT.r, l.g * BoardView.PIECE_LIGHT.g, l.b * BoardView.PIECE_LIGHT.b).linear_to_srgb()
		var dh := absf(fposmod(lit.h - c.h + 0.5, 1.0) - 0.5) * 360.0
		check(c.s < 0.15 or dh < 2.0, "%s: unter warmem Licht wieder der Farbton aus balance.json (Abweichung %.1f°)" % [id, dh])
	check(BoardView.piece_color(Color("#FFAEC9")).b > Color("#FFAEC9").b, "Rosa bekommt mehr Blau gegen das warme Licht")
	var src := FileAccess.get_file_as_string("res://assets/shaders/toon.gdshader")
	check(src.contains("mix(c, rein(tint.rgb) * (0.4 + 0.6 * shade), key)"), "Toon-Shader färbt nur die blaue Schlüsselfarbe um, aus dem Blau bleibt nur die Helligkeit")
	# Web-Renderer rechnet mit sRGB-Werten: Farben gehen durch rein() und raus() (farbraum.gdshaderinc).
	for s in ["toon", "prop_toon"]:
		var code := FileAccess.get_file_as_string("res://assets/shaders/%s.gdshader" % s)
		check(code.contains("rein(texture(albedo_tex, UV).rgb) * rein(albedo.rgb)") and code.contains("ALBEDO = raus("),
			"%s: gleiche Farben im Browser und unter Windows" % s)


func test_mountain_peaks_no_symbols() -> void:
	# Gebirge: Felsgipfel statt Stollen; die Gipfel tragen eine Schneekappe (oberes Drittel fast weiß).
	var models: Array = BoardView.PROP_LAYOUT["mountains"].map(func(e): return e[0])
	check(models.count(BoardView.ROCK_PEAK) >= 2, "Gebirge: mindestens zwei Felsgipfel")
	check(not models.has("prop_mine"), "Gebirge: kein Stollen mehr")
	var mesh: ArrayMesh = BoardView._rock_peak_mesh(0.0)
	var arr := mesh.surface_get_arrays(0)
	var top := 0.0
	for v in arr[Mesh.ARRAY_VERTEX]:
		top = maxf(top, v.y)
	var snow := 0
	var rock := 0
	for k in arr[Mesh.ARRAY_VERTEX].size():
		var c: Color = arr[Mesh.ARRAY_COLOR][k].linear_to_srgb()
		if arr[Mesh.ARRAY_VERTEX][k].y > top * 0.8:
			snow += 1 if c.get_luminance() > 0.85 else 0
		elif arr[Mesh.ARRAY_VERTEX][k].y < top * 0.3:
			rock += 1 if c.get_luminance() < 0.5 else 0
	check(snow > 0 and rock > 0, "Gipfel: Schneekappe oben, grauer Fels unten")
	# Detailliert: viele Facetten, mehrere Felstöne (Bänder), Geröll und Nadelbäume am Fuß.
	check(arr[Mesh.ARRAY_VERTEX].size() / 3 >= 300, "Gipfel: mindestens 300 Facetten")
	var tones := {}
	for c in arr[Mesh.ARRAY_COLOR]:
		tones[(c as Color).to_html(false)] = true
	check(tones.size() >= 5, "Gipfel: Felsbänder, Schutt und Schnee in mindestens 5 Tönen")
	var other: PackedVector3Array = BoardView._rock_peak_mesh(2.7).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(other != arr[Mesh.ARRAY_VERTEX] and models.has(BoardView.ROCK_PEAK_B), "Zwei Gipfelvarianten mit anderen Graten")
	check(models.count(BoardView.ROCK_BOULDER) >= 3 and models.count(BoardView.ROCK_PINE) >= 3, "Geröll und Nadelbäume am Fuß")
	# Kein Volkssymbol mehr über Gebäuden: das Gebäude besteht nur aus Modell, Sockel und Schatten.
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"], 5)
	var bv = BoardView.new()
	bv._game = g
	for p in 4:
		for city in [false, true]:
			var b: Node3D = bv._make_building(p, city)
			var names: Array = b.get_children().map(func(c): return String(c.name))
			check(names.has("PieceBase") and names.has("GroundShadow") and names.size() == 3, "Volk %d %s: kein Symbol über dem Gebäude (%s)" % [p, "Stadt" if city else "Siedlung", names])
			b.free()
	bv.free()


func test_board_hills() -> void:
	# Höhenreihenfolge und flache Randzone.
	var order := ["fields", "desert", "pasture", "forest", "hills", "mountains"]
	for k in order.size() - 1:
		check(BoardView.relief_max(order[k]) < BoardView.relief_max(order[k + 1]), "%s niedriger als %s" % [order[k], order[k + 1]])
	for t in order:
		var peak := 0.0
		for x in range(-8, 9):
			for z in range(-8, 9):
				var p := Vector2(x, z) / 10.0
				var hgt: float = BoardView.relief(t, p.x, p.y)
				peak = maxf(peak, hgt)
				if p.length() > BoardView.RIM_R:
					eq(hgt, 0.0, "%s: Randzone flach bei %s" % [t, p])
		check(peak <= BoardView.relief_max(t) + 0.03, "%s: nicht höher als im Profil" % t)
		eq(BoardView.relief(t, BoardView.TERRACE_C.x, BoardView.TERRACE_C.y), BoardView.TERRACE_H, "%s: Chip-Terrasse flach" % t)
	check(BoardView.relief("mountains", 0.0, -0.5) > 0.45, "Gebirge: hohe Kuppe hinten")
	# Sanft: nirgends eine Klippe (Steigung höchstens 1,6, Gebirgskuppen 3) und weicher Auslauf zum Rand.
	for t in order:
		var steep := 0.0
		for x in range(-17, 18):
			for z in range(-17, 18):
				var n := BoardView.relief_normal(t, x / 20.0, z / 20.0)
				steep = maxf(steep, Vector2(n.x, n.z).length() / maxf(n.y, 0.001))
		check(steep < (3.0 if t == "mountains" else 1.6), "%s: keine Klippe (größte Steigung %.2f)" % [t, steep])
		check(BoardView.relief(t, 0.0, BoardView.RIM_R - 0.03) < 0.01, "%s: läuft zum Rand weich aus" % t)
	check(BoardView.relief("mountains", 0.0, -0.5) < 0.65 and BoardView.relief_max("fields") <= 0.2, "Relief flach: Gebirge unter 0,65, Acker fast flach")
	# Am Mesh geprüft: kein Hügel-Dreieck ragt in den Chip (alle Ecken nahe der Terrasse liegen flach).
	var bv = BoardView.new()
	for t in order:
		var mesh: ArrayMesh = bv._hill_mesh(t, true)
		var bad := 0
		for v in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if Vector2(v.x, v.z).distance_to(BoardView.TERRACE_C) <= BoardView.TERRACE_R + 0.14 and absf(v.y - (BoardView.TILE_H + 0.002 + BoardView.TERRACE_H)) > 0.001:
				bad += 1
		eq(bad, 0, "%s: Hügel-Mesh rund um den Chip flach" % t)
	bv.free()


# --- Controller und Beitritt ---------------------------------------------------

func test_controller_type() -> void:
	# Namen, wie SDL/Godot sie unter Windows liefern, und GUIDs mit Hersteller-/Produktkennung.
	var cases := [
		[0, "Nintendo Switch Joy-Con (L)", "", "joycon_l"],
		[0, "Nintendo Switch Joy-Con (R)", "", "joycon_r"],
		[0, "Joy-Con (L)", "", "joycon_l"],
		[0, "Joy-Con (R)", "", "joycon_r"],
		[0, "Nintendo Switch Joy-Con (L/R)", "", "joycon_pair"],
		[0, "Nintendo Switch Joy-Con Combined", "", "joycon_pair"],
		[0, "Nintendo Switch Pro Controller", "", "pro"],
		[0, "Pro Controller", "", "pro"],
		[0, "Xbox Series X Controller", "", "xbox"],
		[0, "XInput Controller", "", "xbox"],
		[0, "Xbox 360 Controller", "", "xbox"],
		[0, "PS4 Controller", "", "playstation"],
		[0, "PS5 Controller", "", "playstation"],
		[0, "DualSense Wireless Controller", "", "playstation"],
		[0, "Wireless Controller", "", "playstation"],
		[0, "USB Gamepad", "", "generic"],
		[0, "", "", "generic"],
		[-1, "", "", "keyboard"],
		# Nur GUID bekannt (Name leer oder allgemein): Nintendo 057e / Sony 054c / Microsoft 045e.
		[0, "", "030000007e0500000620000000000000", "joycon_l"],
		[0, "", "030000007e0500000720000000000000", "joycon_r"],
		[0, "", "030000007e0500000920000000000000", "pro"],
		[0, "Controller", "030000004c050000e60c000000000000", "playstation"],
		[0, "Controller", "030000005e040000e002000000000000", "xbox"],
		[0, "Controller", "zz", "generic"],
		# Steam Deck: eingebauter Controller (Valve 28de, Produkt 1205) oder Name.
		[0, "Steam Deck", "", "steamdeck"],
		[0, "Controller", "03000000de2800000512000000000000", "steamdeck"],
		[0, "Steam Virtual Gamepad", "", "generic"],
	]
	for c in cases:
		eq(ControllerType.detect(c[0], c[1], c[2]), c[3], "erkannt: '%s' %s" % [c[1], c[2]])
	var ids: Dictionary = ControllerType.ids_from_guid("030000007e0500000920000000000000")
	eq(ids.vendor, 0x057e, "GUID: Hersteller Nintendo")
	eq(ids.product, 0x2009, "GUID: Produkt Pro Controller")
	ControllerType.force_steam_deck = true
	eq(ControllerType.detect(0, "Steam Virtual Gamepad", ""), "steamdeck", "Steams virtueller Controller auf dem Deck")
	ControllerType.force_steam_deck = false
	# Schultertasten je Gerät (Lobby: „+ Computer ändern“/„– Computer“).
	for c in [["xbox", "RB"], ["playstation", "R1"], ["steamdeck", "R1"], ["pro", "R"], ["joycon_r", "SR"], ["keyboard", "E"]]:
		eq(ControllerType.button_text(c[0], &"rb"), c[1], "Schultertaste rechts: %s" % c[0])
	# Einzelne Richtungen: Gamepads zeigen das Steuerkreuz, die Tastatur die Pfeiltaste.
	var g_up = ButtonGlyphScript.make("xbox", &"up")
	check(not g_up._uses_cap(), "Xbox: ⯅ als Steuerkreuz, nicht „UP“")
	g_up.free()
	var k_up = ButtonGlyphScript.make("keyboard", &"up")
	check(k_up._uses_cap() and k_up._label() == "⯅", "Tastatur: ⯅ als Pfeiltaste")
	k_up.free()
	for kind in ["joycon_l", "joycon_r", "joycon_pair", "pro", "xbox", "playstation", "steamdeck", "generic", "keyboard"]:
		check(ControllerType.display_name(kind) != "", "Anzeigename für %s" % kind)
		check(ControllerType.start_label(kind) != "", "Start-Beschriftung für %s" % kind)
	eq(ControllerType.start_label("joycon_l"), "−", "linker Joy-Con: Minus")
	eq(ControllerType.start_label("joycon_r"), "+", "rechter Joy-Con: Plus")
	check(ControllerType.is_sideways("joycon_l") and not ControllerType.is_sideways("pro"), "quer gehalten nur einzelne Joy-Cons")
	eq(ControllerType.position("xbox", &"accept"), 2, "Xbox: Bestätigen = untere Taste")
	eq(ControllerType.position("xbox", &"back"), 1, "Xbox: Zurück = rechte Taste")
	for kind in ["pro", "joycon_pair", "joycon_l", "joycon_r"]:
		eq(ControllerType.position(kind, &"accept"), 1, "%s: Bestätigen = rechte Taste (A)" % kind)
		eq(ControllerType.position(kind, &"back"), 2, "%s: Zurück = untere Taste (B)" % kind)
	eq(ControllerType.short_label("pro", &"accept"), "rechts", "Lage-Wort Nintendo")
	eq(InputRouterScript.button_command("pro", JOY_BUTTON_B), &"accept", "Pro: rechte Taste bestätigt")
	eq(InputRouterScript.button_command("pro", JOY_BUTTON_A), &"back", "Pro: untere Taste zurück")
	eq(InputRouterScript.button_command("joycon_r", JOY_BUTTON_B), &"accept", "Joy-Con quer: rechts bestätigt")
	eq(InputRouterScript.button_command("xbox", JOY_BUTTON_A), &"accept", "Xbox: untere Taste bestätigt")
	eq(InputRouterScript.button_command("playstation", JOY_BUTTON_B), &"back", "PlayStation: Kreis zurück")
	eq(InputRouterScript.button_command("pro", JOY_BUTTON_X), &"x", "Pro: X unverändert")


## Apple-Tastatur (Mac/iPad): Symbole ⏎ ⎋ ⌘ statt Enter/Esc/Strg; Windows bleibt wie gehabt; Tastenbelegung gleich.
func test_apple_keyboard() -> void:
	var old = ControllerType.apple_override
	ControllerType.apple_override = false
	eq(ControllerType.key_label(&"accept"), "Enter", "Windows: Enter bleibt")
	eq(ControllerType.key_label(&"back"), "Esc", "Windows: Esc bleibt")
	eq(ControllerType.keycode_label(KEY_ENTER), "Enter", "Windows: Keycode Enter")
	eq(ControllerType.keycode_label(KEY_ESCAPE), "Esc", "Windows: Keycode Esc")
	eq(ControllerType.combo("V"), "Strg+V", "Windows: Strg+V")
	var g_win = ButtonGlyphScript.new()
	g_win.cmd = &"paste"
	eq(g_win._label(), "Strg+V", "Windows: Einfügen-Hinweis")
	ControllerType.apple_override = true
	eq(ControllerType.key_label(&"accept"), "⏎", "Apple: Return als ⏎")
	eq(ControllerType.key_label(&"back"), "⌘.", "Apple: Zurück als ⌘. (iPad-Tastaturen ohne Esc)")
	# ⌘. und ⌘⌫ sind auf Apple Zurück; die Rücktaste allein und ⌘ mit anderen Tasten nicht.
	var ev := InputEventKey.new()
	ev.meta_pressed = true
	ev.physical_keycode = KEY_PERIOD
	eq(InputRouterScript.is_apple_back(ev), true, "Apple: ⌘. ist Zurück")
	ev.physical_keycode = KEY_BACKSPACE
	eq(InputRouterScript.is_apple_back(ev), true, "Apple: ⌘⌫ ist Zurück")
	ev.meta_pressed = false
	eq(InputRouterScript.is_apple_back(ev), false, "Apple: Rücktaste allein bleibt Löschen")
	ev.meta_pressed = true
	ev.physical_keycode = KEY_V
	eq(InputRouterScript.is_apple_back(ev), false, "Apple: ⌘V ist kein Zurück")
	ev.physical_keycode = KEY_PERIOD
	ControllerType.apple_override = false
	eq(InputRouterScript.is_apple_back(ev), false, "Windows: Win+. ist kein Zurück")
	ControllerType.apple_override = true
	eq(ControllerType.keycode_label(KEY_ENTER), "⏎", "Apple: Keycode Return")
	eq(ControllerType.keycode_label(KEY_KP_ENTER), "⏎", "Apple: Enter (Ziffernblock)")
	eq(ControllerType.keycode_label(KEY_ESCAPE), "⎋", "Apple: Keycode Esc")
	eq(ControllerType.keycode_label(KEY_BACKSPACE), "⌫", "Apple: Rücktaste ⌫")
	eq(ControllerType.keycode_label(KEY_META), "⌘", "Apple: Befehl ⌘")
	eq(ControllerType.keycode_label(KEY_ALT), "⌥", "Apple: Wahl ⌥")
	eq(ControllerType.keycode_label(KEY_CTRL), "⌃", "Apple: Steuerung ⌃")
	eq(ControllerType.keycode_label(KEY_UP), "⯅", "Apple: Pfeil hoch")
	eq(ControllerType.combo("C"), "⌘C", "Apple: ⌘C")
	var g_mac = ButtonGlyphScript.new()
	g_mac.cmd = &"paste"
	eq(g_mac._label(), "⌘V", "Apple: Einfügen-Hinweis")
	g_mac.cmd = &"enter"
	eq(g_mac._label(), "⏎", "Apple: Enter-Hinweis")
	g_mac.cmd = &"accept"
	g_mac.kind = "keyboard"
	eq(g_mac._label(), "⏎", "Apple: Bestätigen-Taste")
	# Belegung unverändert: Return/Enter/Leertaste bestätigen, Esc zurück, Pfeile bewegen.
	var K = InputRouterScript.KEYS
	eq(K[KEY_ENTER], &"accept", "Return bestätigt")
	eq(K[KEY_KP_ENTER], &"accept", "Enter (Ziffernblock) bestätigt")
	eq(K[KEY_SPACE], &"accept", "Leertaste bestätigt")
	eq(K[KEY_ESCAPE], &"back", "Esc ist Zurück")
	eq(K[KEY_UP], &"up", "Pfeil hoch")
	eq(K[KEY_DOWN], &"down", "Pfeil runter")
	eq(K[KEY_LEFT], &"left", "Pfeil links")
	eq(K[KEY_RIGHT], &"right", "Pfeil rechts")
	ControllerType.apple_override = old
	g_win.free()
	g_mac.free()



class FakeGame:
	var winner := -1
	var players := [0, 0, 0, 0]
	var vps := [0, 0, 0, 0]
	## Verdeckte Siegpunkte (Karten) zählen nicht für die Musik.
	var hidden := [0, 0, 0, 0]

	func public_vp(p: int) -> int:
		return vps[p]

	func total_vp(p: int) -> int:
		return vps[p] + hidden[p]


## Tonmischung: gleiche Töne stapeln sich nicht, Musikwechsel mitten in der Überblendung bricht nichts hart ab.
func test_audio_mix() -> void:
	var busy := [true, true, false, false]
	var same := [true, false, false, false]
	var started := [100, 50, 0, 0]
	eq(AudioScript.pick_voice(busy, same, started, 2), 2, "derselbe Ton einmal: freier Abspieler")
	same = [true, true, false, false]
	eq(AudioScript.pick_voice(busy, same, started, 2), 1, "derselbe Ton schon zweimal: dessen älteste Wiedergabe neu")
	eq(AudioScript.pick_voice([true, true], [false, false], [100, 50], 2), 1, "alles belegt: der am längsten laufende")
	eq(AudioScript.pick_voice([false, false], [false, false], [0, 0], 2), 0, "alles frei: der erste")
	var a := AudioStreamPlayer.new()
	var b := AudioStreamPlayer.new()
	check(AudioScript.next_music_player(a, b) == a, "freier Musik-Abspieler zuerst")
	a.free()
	b.free()
	for s in ["dice", "steal", "card_flip", "win"]:
		check(AudioScript.duck_for(s) < 0.0, "Musik weicht aus unter " + s)
	check(AudioScript.duck_for("ui_move") == 0.0, "Menütick lässt die Musik in Ruhe")
	var au = AudioScript.new()
	au._setup()
	for i in 6:
		au.play("ui_move")
	eq(au._pool.size(), AudioScript.POOL_SIZE, "Pool bleibt gleich groß")
	check(au._music_spare != null and au._music_spare.bus == AudioScript.PIECES_BUS, "dritter Musik-Abspieler auf dem Stücke-Bus")
	# Browser: Musik als Strom (Sample hieße rund 200 ms Halt), Klänge als Sample (sonst kämen sie um den Puffer später).
	check([au._music, au._music_old, au._music_spare].all(func(m): return m.playback_type == AudioServer.PLAYBACK_TYPE_STREAM),
		"Musik wird laufend entpackt")
	check(au._pool.all(func(m): return m.playback_type == AudioServer.PLAYBACK_TYPE_DEFAULT), "Klänge bleiben bei der Vorgabe")
	check(int(ProjectSettings.get_setting("audio/driver/output_latency.web")) >= 250, "Tonpuffer im Browser trägt lange Bilder")
	au.free()


## Ertragsschild: Plätze entstehen erst bei Bedarf und stehen trotzdem in fester Reihenfolge (erst Zuwachs, dann Verfallenes).
func test_gain_sign_slots() -> void:
	var sign = load("res://scripts/ui/gain_sign.gd").new()
	var icons: Array = range(4).map(func(_i): return PlaceholderTexture2D.new())
	sign.setup(0, Color.RED, icons)
	eq(sign._box.get_child_count(), 0, "Schild ohne Ertrag: keine Plätze")
	sign.set_lost(0, 1)
	sign.set_count(3, 2)
	sign.set_count(1, 5)
	var row: Array = sign._box.get_children()
	eq(row.map(func(n): return n.text if n is Label else icons.find(n.texture)), ["+5", 1, "+2", 3, "1", 0], "Plätze in fester Reihenfolge")
	sign.set_count(1, 0)
	sign.set_count(1, 7)
	eq(sign._box.get_children(), row, "Platz bleibt derselbe")
	check(sign.visible and row[0].visible and row[0].text == "+7", "Zuwachs erscheint wieder")
	sign.free()


func test_music_moods() -> void:
	eq(AudioScript.mood_for(null), "menu", "ohne Partie: Menümusik")
	# Stimmungswechsel mitten in der Partie laden nicht neu: einmal vorgeladen, danach aus dem Cache.
	var au = AudioScript.new()
	var mid := AudioScript.music_path("midgame")
	if mid != "":
		var s1 = au._stream_at(mid)
		check(s1 != null and au._stream_at(mid) == s1, "Musikstück kommt beim zweiten Mal aus dem Cache")
	# Vorladen nur über die Ladereihe (late_load.gd), nie eigene gleichzeitige Hintergrund-Anforderungen.
	au.prefetch_music()
	var own := 0
	for p in au._all_playlist_paths():
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			own += 1
	eq(own, 0, "Musik-Vorladen stellt keine eigenen Hintergrund-Anforderungen")
	au.free()
	# Brett-Geometrie (Hügel, Prismen) teilen sich alle Bretter.
	var BV = load("res://scripts/view/board_view.gd")
	var v1 = BV.new()
	var h1 = v1._hill_mesh("forest", true)
	var v2 = BV.new()
	check(v2._hill_mesh("forest", true) == h1, "zweites Brett nutzt dasselbe Hügel-Mesh")
	v1.free()
	v2.free()
	var g := FakeGame.new()
	g.vps = [2, 4, 3, 1]
	eq(AudioScript.mood_for(g), "game", "Führender bis 4 Punkte: Spiel")
	g.hidden = [0, 4, 0, 0]
	eq(AudioScript.mood_for(g), "game", "verdeckte Siegpunkte verraten nichts")
	g.hidden = [0, 0, 0, 0]
	g.vps = [5, 4, 3, 1]
	eq(AudioScript.mood_for(g), "midgame", "Führender 5–7: Mittelspiel")
	g.vps = [5, 8, 3, 1]
	eq(AudioScript.mood_for(g), "endgame", "Führender ab 8: Endspiel")
	g.winner = 1
	eq(AudioScript.mood_for(g), "victory", "Sieger: Siegmusik")
	for mood in ["menu", "lobby", "game", "midgame", "endgame", "victory"]:
		check(AudioScript.MUSIC.has(mood), "Musikanlass %s hat Dateinamen" % mood)
		var path := AudioScript.music_path(mood)
		check(path == "" or ResourceLoader.exists(path), "Musik für %s: vorhandene Datei oder still" % mood)
	var a = AudioScript.new()
	a.set_music("menu")
	eq(a.music_mood, "menu", "Anlass gesetzt")
	a.set_music("game")
	eq(a.music_mood, "game", "Wechsel zum Spiel")
	check(not a._music.playing and not a._music_old.playing, "headless: keine Musikwiedergabe")
	a.play_storm_sting()
	check(not a._sting.playing, "headless: kein Einwurf")
	# Lobby hat ein eigenes ruhiges Stück; jeder Anlass beginnt mit seinem Erkennungsstück.
	check(AudioScript.music_path("lobby") != AudioScript.music_path("menu"), "Lobby-Stück eigenes Stück")
	for mood in AudioScript.PLAYLIST:
		check(AudioScript.PAUSE.has(mood), "Pause für %s festgelegt" % mood)
		var r: Vector2 = AudioScript.PAUSE[mood]
		check(r.x >= 5.0 and r.y <= 60.0 and r.x < r.y, "Pause %s ruhig, aber nicht endlos" % mood)
		for path in AudioScript.playlist_paths(mood):
			check(ResourceLoader.exists(path), "Stück für %s vorhanden" % mood)
	var game_pool: Array = AudioScript.playlist_paths("game")
	check(game_pool.size() >= 2, "Spiel wählt aus mindestens zwei Stücken")
	# Sechs neue Stücke (Storyboard crs_2212): Menü/Lobby 3, Aufbau 4, Mittelspiel 5, Endspiel 2.
	for want in [["menu", 3], ["lobby", 3], ["game", 4], ["midgame", 5], ["endgame", 2]]:
		eq(AudioScript.playlist_paths(want[0]).size(), want[1], "Stücke für %s" % want[0])
	eq(a.piece_path, game_pool[0], "Spiel beginnt mit dem Erkennungsstück")
	# Viele Stücke hintereinander (wie nach jeder Pause): nie zweimal dasselbe direkt nacheinander.
	var seen := {}
	var repeats := 0
	for i in 40:
		var before: String = a.piece_path
		a._on_pause_end()
		seen[a.piece_path] = true
		if a.piece_path == before:
			repeats += 1
	eq(repeats, 0, "kein Stück zweimal direkt hintereinander")
	eq(seen.size(), game_pool.size(), "alle Spielstücke kommen dran")
	var mid_pool: Array = AudioScript.playlist_paths("midgame")
	var mid_seen := {}
	a.set_music("midgame")
	for i in 60:
		var before2: String = a.piece_path
		a._on_pause_end()
		mid_seen[a.piece_path] = true
		if mid_pool.size() >= 3:
			var last3: Array = a.history.slice(a.history.size() - 3)
			check(last3.size() == 3 and last3[0] != last3[1] and last3[1] != last3[2] and last3[0] != last3[2], "Mittelspiel: drei zuletzt gespielte verschieden")
		check(a.piece_path != before2, "Mittelspiel ohne direkte Wiederholung")
	eq(mid_seen.size(), mid_pool.size(), "alle Mittelspielstücke kommen dran")
	# Spiel <-> Mittelspiel unterbricht kein Stück; Endspiel und Sieg kommen sofort.
	var playing: String = a.piece_path
	a.set_music("game")
	eq(a.piece_path, playing, "Wechsel Mittelspiel -> Spiel lässt das Stück ausklingen")
	check(AudioScript.gentle_step("game", "midgame") and not AudioScript.gentle_step("game", "endgame"), "nur Spiel/Mittelspiel ist ein sanfter Übergang")
	a.set_music("endgame")
	eq(a.piece_path, AudioScript.music_path("endgame"), "Endspiel: Spannungsstück sofort")
	a.set_music("victory")
	eq(a.piece_path, AudioScript.music_path("victory"), "Sieg: Siegstück sofort")
	a._on_pause_end()
	check(AudioScript.playlist_paths(AudioScript.AFTER_VICTORY).has(a.piece_path), "nach dem Siegstück ruhige Stücke")
	check(a.piece_db >= AudioScript.VOLUME_VARIATION.x and a.piece_db <= AudioScript.VOLUME_VARIATION.y, "Lautstärke je Durchlauf nur leicht variiert")
	a.set_music("midgame")
	a.set_music("menu")
	eq(a.piece_path, AudioScript.music_path("menu"), "Menü beginnt mit Aufbruch")
	# Sturm-Absenkung auf eigenem Bus, unabhängig von der Überblendung der Abspieler.
	var pieces := AudioServer.get_bus_index(AudioScript.PIECES_BUS)
	check(pieces >= 0, "Bus Musikstuecke vorhanden")
	eq(str(AudioServer.get_bus_send(pieces)), Settings.BUS_MUSIC, "Musikstuecke sendet in Musik")
	eq(a._music.bus, AudioScript.PIECES_BUS, "Stücke laufen über Musikstuecke")
	eq(a._music_old.bus, AudioScript.PIECES_BUS, "auch der ausklingende Abspieler")
	eq(a._sting.bus, Settings.BUS_MUSIC, "Einwurf direkt auf Musik (wird nicht mit abgesenkt)")
	a._duck(AudioScript.STING_DUCK_DB)
	eq(a.duck_db, AudioScript.STING_DUCK_DB, "Absenkung gesetzt")
	eq(AudioServer.get_bus_volume_db(pieces), AudioScript.STING_DUCK_DB, "Absenkung auf dem Bus")
	a.set_music("endgame")
	a.set_music("victory")
	eq(AudioServer.get_bus_volume_db(pieces), AudioScript.STING_DUCK_DB, "Überblendung hebt die Absenkung nicht auf")
	a._unduck()
	eq(AudioServer.get_bus_volume_db(pieces), 0.0, "nach dem Einwurf wieder volle Lautstärke")
	# Wichtige Töne: Musik weicht kurz aus; liegt der Sturm-Einwurf darüber, zählt die tiefere Absenkung.
	a._event_duck(AudioScript.duck_for("build_city"), 0.4)
	eq(a.duck_db, float(AudioScript.DUCK_DB.build_city), "Stadt: Musik weicht aus")
	a._duck(AudioScript.STING_DUCK_DB)
	eq(a.duck_db, AudioScript.STING_DUCK_DB, "Sturm tiefer als Bauton")
	a._unduck()
	eq(a.duck_db, float(AudioScript.DUCK_DB.build_city), "Sturm vorbei, Bauton noch aktiv")
	a._set_event_db(0.0)
	eq(AudioServer.get_bus_volume_db(pieces), 0.0, "danach wieder volle Lautstärke")
	eq(AudioScript.duck_for("ability_market_day"), AudioScript.ABILITY_DUCK_DB, "Fähigkeiten weichen aus")
	eq(AudioScript.duck_for("ui_move"), 0.0, "Menütöne nicht")
	for n in AudioScript.TRIM_DB:
		check(AudioScript.NAMES.has(n), "Ausgleich %s gehört zu einem Ton" % n)
		check(absf(float(AudioScript.TRIM_DB[n])) <= 8.0, "Ausgleich %s höchstens 8 dB" % n)
	for n in AudioScript.DUCK_DB:
		check(AudioScript.NAMES.has(n) and float(AudioScript.DUCK_DB[n]) < 0.0, "Ausweichen %s gültig" % n)
	a.stop_music()
	eq(a.music_mood, "", "Musik gestoppt")
	# Browser (web_musik.gd): Menü still, weil die Musik noch lädt; sobald sie da ist, kommt das Menüstück.
	a.music_mood = "menu"
	a.music_arrived()
	eq(a.piece_path, AudioScript.music_path("menu"), "Musik nachgeladen: Menüstück setzt ein")
	var running: String = a.piece_path
	a.music_arrived()
	eq(a.piece_path, running, "läuft schon ein Stück, bleibt es")
	a.stop_music()
	a.music_arrived()
	eq(a.piece_path, "", "ohne Anlass bleibt es still")
	check(not load("res://scripts/platform/web_musik.gd").wanted(), "Windows: Musik liegt im Paket, nichts nachladen")
	a.free()


func test_crest_cut_out() -> void:
	# Heller Hintergrund, darin ein dunkler Ring (Wappenkontur), innen wieder hell (Wappenfläche).
	var n := Crest.SIZE
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var bg := Color("#fbf3e2")
	img.fill(bg)
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c)
			if d < n * 0.3 and d > n * 0.25:
				img.set_pixel(x, y, Color("#3a2416"))
	var out := Crest.cut_out(img)
	eq(out.get_format(), Image.FORMAT_RGBA8, "Ergebnis mit Alphakanal")
	check(out.get_pixel(2, 2).a == 0.0, "Hintergrund außen durchsichtig")
	check(out.get_pixel(n / 2, n / 2).a == 1.0, "helle Fläche innerhalb der Kontur bleibt")
	check(out.get_pixel(int(c.x + n * 0.275), int(c.y)).a == 1.0, "Kontur bleibt")
	eq(Crest.path_for("bergvolk"), "res://assets/ui/wappen_bergvolk.png", "Pfad je Volk")
	check(Crest.texture("gibt_es_nicht") == null, "fehlendes Wappen: null (Form als Ersatz)")
	# Zentrieren: ein Fleck links oben landet mittig auf einem quadratischen Bild.
	var off := Image.create(40, 20, false, Image.FORMAT_RGBA8)
	off.fill(Color(0, 0, 0, 0))
	off.fill_rect(Rect2i(2, 3, 8, 6), Color.RED)
	var cen := Crest.centered(off, 0.0)
	eq(cen.get_size(), Vector2i(8, 8), "zentriertes Wappen ist quadratisch")
	var u := cen.get_used_rect()
	eq(u.position.x + u.end.x, 8, "zentriertes Wappen waagerecht mittig")
	eq(u.position.y + u.end.y, 8, "zentriertes Wappen senkrecht mittig")
	for id in P4:
		var t: Texture2D = Crest.texture(id)
		if t != null:
			var ui := t.get_image().get_used_rect()
			var sz := t.get_image().get_size()
			check(absi(ui.position.x - (sz.x - ui.end.x)) <= 1 and absi(ui.position.y - (sz.y - ui.end.y)) <= 1, "%s: Wappen mittig im Bild" % id)


# --- Spielgefühl: Effekte ----------------------------------------------------------

func _fx_run(fx, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		fx._process(1.0 / 60.0)
		t += 1.0 / 60.0


## Volksfähigkeit: Einblendung ohne Erklärtext, mittig und breit genug; der Ton des Volks läuft genau einmal, sobald
## die Tafel zu sehen ist (nicht hinter einem Abdeckbild), und wird nicht vom Diebstahl-Ton verdoppelt.
func test_ability_showcase() -> void:
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5)
	var bv = BoardView.new()
	root.add_child(bv)
	bv.build(g)
	var hud = Hud.new()
	root.add_child(hud)
	if hud._players_row == null:
		hud._ready()
	var fx = Fx.new()
	root.add_child(fx)
	fx.attach(g, bv, hud)
	var audio = AudioScript.new()
	root.add_child(audio)
	fx.ability_shown.connect(audio.play_ability)  # wie game_screen
	audio.attach(g)
	var hidden := [false]
	fx.covered_fn = func(): return hidden[0]
	var scale_before: float = UiThemeScript.text_scale
	for text_scale in [1.0, 1.3]:
		UiThemeScript.text_scale = text_scale
		for p in g.players:
			p.player_name = "Maximilianus" if text_scale > 1.0 else ""
			var ab: Dictionary = p.ability()
			var snd := "ability_" + str(ab.id)
			check(AudioScript.NAMES.has(snd), "%s: eigener Ton vorhanden" % ab.name)
			audio.played.clear()
			hidden[0] = true
			if ab.id == "privateer":
				g.event.emit("stolen", {"player": p.index, "victim": 0, "count": 1, "cards": [3], "by": "ability"})
			g.event.emit("ability", {"player": p.index, "id": ab.id, "gained": Res.empty(), "paid": Res.empty()})
			_fx_run(fx, 0.2)
			eq(audio.played, {}, "%s: hinter dem Abdeckbild noch kein Ton" % ab.name)
			hidden[0] = false
			_fx_run(fx, 0.05)
			eq(fx.showcase_title(), ab.name, "Einblendung nennt die Fähigkeit")
			eq(audio.played, {snd: 1}, "%s: Ton beim Erscheinen, sonst keiner" % ab.name)
			var r = fx._show
			eq(r.text, "", "%s: kein Erklärtext" % ab.name)
			check(not r._text_l.visible and r._plank.size == Vector2.ZERO, "%s: keine leere Holzleiste" % ab.name)
			check(r._kick_l.size.x <= r._band.size.x + 0.5 and r._title_l.size.x <= r._band.size.x, "%s: Zeilen passen ins Band" % ab.name)
			check(absf(r._kick_l.position.x + r._kick_l.size.x * 0.5 - r.size.x * 0.5) < 1.0, "%s: Kopfzeile mittig" % ab.name)
			_fx_run(fx, Fx.SHOW_IN + Fx.SHOW_HOLD_ABILITY + Fx.SHOW_OUT)
			eq(fx.showcase_title(), "", "%s: Einblendung vorbei" % ab.name)
			eq(audio.played, {snd: 1}, "%s: Ton genau einmal" % ab.name)
	UiThemeScript.text_scale = scale_before
	# Entwicklungskarten behalten ihren Text und laufen ohne Fähigkeitston.
	fx.showcase(0, "card", "Wächter", "Wirkung", "guard")
	_fx_run(fx, 0.05)
	eq(fx._show.text, "Wirkung", "Karte: Text bleibt")
	eq(fx._show.kicker, fx._name(0), "Kopfzeile: nur der Name")
	fx.clear_showcase()
	audio.attach(null)
	fx.free()
	audio.free()
	hud.free()
	bv.free()


## Ertragsanzeige: Die Zahlen an Spielertafel, offener Leiste und Hand zählen genau beim Ankommen des Symbols hoch,
## nie vorher und nie doppelt; nach jeder Animation (und bei Abbruch mittendrin) gilt Anzeige == Spielstand.
func _yield_env(seed_value: int, people: Array = P4) -> Array:
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), people, seed_value)
	var bv = BoardView.new()
	root.add_child(bv)
	bv.build(g)
	var hud = Hud.new()
	root.add_child(hud)
	if hud._players_row == null:
		hud._ready()
	hud.open_res = true
	var fx = Fx.new()
	root.add_child(fx)
	fx.attach(g, bv, hud)
	fx.yield_seq.confirm_kind = "keyboard"
	fx.yield_seq.auto_confirm = -1.0
	hud.update_players(g)
	return [g, bv, hud, fx]

func _yield_free(env: Array) -> void:
	for n in [env[3], env[2], env[1]]:
		n.get_parent().remove_child(n)
		n.free()

## Angezeigte Rohstoffe aller Spieler (offene Leiste).
func _shown(hud, g) -> Array:
	var out: Array = []
	for i in g.players.size():
		out.append((hud._res_strips[i].counts as Array).duplicate())
	return out

func _res_of(g) -> Array:
	var out: Array = []
	for p in g.players:
		out.append((p.res as Array).duplicate())
	return out

## Ein Bild weiter mit Schrittweite dt; prüft, dass die Leiste genau Spielstand minus Unterwegs zeigt und nie vorauseilt.
func _yield_frame(env: Array, dt: float, msg: String) -> bool:
	var g = env[0]
	var hud = env[2]
	var fx = env[3]
	fx._process(dt)
	var held: Array = fx.held()
	var shown := _shown(hud, g)
	for i in g.players.size():
		for r in Res.COUNT:
			var real := int(g.players[i].res[r])
			if int(shown[i][r]) > real or int(shown[i][r]) != maxi(0, real - int(held[i][r])):
				return check(false, "%s: Spieler %d Rohstoff %d zeigt %d, Spielstand %d, unterwegs %d" % [msg, i, r, shown[i][r], real, held[i][r]])
	return true

## Würfelt sum über die Spiellogik (wie game.roll: „rolled“, dann Ertrag) und zieht die Anzeige nach (wie _refresh).
func _yield_roll(env: Array, sum: int) -> void:
	var g = env[0]
	g.event.emit("rolled", {"player": int(g.active), "dice": [1, sum - 1], "sum": sum})
	if sum != 7:
		g._produce(sum)
	env[2].update_players(g)

## Ertragsschilder überdauern die Sequenz: Beim Wurf eines Computers standen sie nur etwa 0,05 s fertig im Bild.
func test_yield_signs_stay() -> void:
	for reduced in [false, true]:
		var env := _yield_env(11)
		var g = env[0]
		var bv = env[1]
		var fx = env[3]
		bv._calm = 0.0 if reduced else 1.0
		var seq = fx.yield_seq
		var shelf = fx.gains
		var y: Dictionary = g.cfg.dice.yield
		check(float(y.read_seconds) >= 2.5, "Schild: mindestens 2,5 s Lesezeit eingestellt")
		seq.table_mode = "storm"
		seq.watchers = [0]
		seq.scale = float(y.bot_short_scale) * float(Tempo.SCALES.very_fast)
		seq.quiet_scale = 0.1
		seq.auto_confirm = 0.5
		var hi := -1
		for i in g.board.hexes.size():
			if g.board.hexes[i].land and Res.TERRAIN_RES.has(g.board.hexes[i].terrain) and i != int(g.storm_hex):
				hi = i
				break
		var r: int = Res.TERRAIN_RES[g.board.hexes[hi].terrain]
		var num := int(g.board.hexes[hi].number)
		g.buildings[g.board.hexes[hi].vertices[0]] = {"player": 0, "city": true}
		var gains: Array = g.players.map(func(_p): return Res.empty())
		gains[0][r] = 2
		var roll := func():
			g.event.emit("rolled", {"player": 1, "dice": [1, num - 1], "sum": num})
			g.event.emit("produced", {"gains": gains})
			for i in 600:
				if not seq.busy:
					break
				fx._process(1.0 / 60.0)
		roll.call()
		check(not seq.busy, "Schild: Sequenz zu Ende, das Spiel geht weiter")
		eq(shelf.signs.size(), 1, "Schild bleibt nach der Sequenz stehen")
		if shelf.signs.is_empty():
			_yield_free(env)
			return
		var s = shelf.signs[0]
		eq(int(s.counts[r]), 2, "Schild: volle Menge")
		check(shelf.get_index() > fx._root.get_index(), "Schild liegt über Tafeln und Abdunkelung der Bühne")
		var at: Vector2 = s.position
		# Ein Fenster verdeckt die Bühne nicht die Schilder; unter dem Abdeckbild ruht die Zeit.
		fx.covered_fn = func(): return true
		fx.gains_hidden_fn = func(): return false
		_fx_run(fx, 0.5)
		check(shelf.visible and not fx._root.visible, "Schild bleibt bei offenem Fenster sichtbar")
		fx.gains_hidden_fn = func(): return true
		_fx_run(fx, 10.0)
		eq(shelf.signs.size(), 1, "Abdeckbild: die Lesezeit ruht")
		fx.covered_fn = Callable()
		fx.gains_hidden_fn = Callable()
		# Der nächste Wurf verdrängt das Schild nicht.
		roll.call()
		eq(shelf.signs.size(), 2, "Zweiter Ertrag steht daneben")
		if shelf.signs.size() == 2:
			check(shelf.signs[0] == s and s.position == at and s.modulate.a == 1.0, "Erstes Schild steht unverändert")
			check(shelf.signs[1].position.y != at.y, "Zweites Schild am eigenen Platz")
		# Der dritte auch nicht: Die beiden alten rücken zu einem Schild zusammen, alle Mengen bleiben lesbar.
		roll.call()
		eq(shelf.signs.size(), 2, "Höchstens zwei Schilder je Spieler")
		eq(shelf.signs.reduce(func(sum, x): return sum + int(x.counts[r]), 0), 6, "Dritter Ertrag: keine Menge geht verloren")
		check(shelf.signs.size() == 2 and shelf.signs[0].position.y != shelf.signs[1].position.y, "Beide Schilder haben ihren eigenen Platz")
		_fx_run(fx, float(y.read_seconds) - 0.2)
		check(not shelf.signs.is_empty() and shelf.signs[-1].modulate.a == 1.0, "Schild bis zum Ende der Lesezeit voll deckend")
		_fx_run(fx, 0.6)
		eq(shelf.signs.size(), 0, "Danach weg")
		roll.call()
		check(shelf.dismiss() and shelf.signs.is_empty(), "Von Hand wegnehmen")
		_yield_free(env)


func test_yield_display() -> void:
	var env := _yield_env(11)
	var g = env[0]
	var hud = env[2]
	var fx = env[3]
	var seq = fx.yield_seq
	# Ein Feld mit Zahl, daran Siedlung (Spieler 0) und Stadt (Spieler 1).
	var hi := -1
	for i in g.board.hexes.size():
		var h = g.board.hexes[i]
		if h.land and int(h.number) > 0 and Res.TERRAIN_RES.has(h.terrain):
			hi = i
			break
	var h = g.board.hexes[hi]
	var r: int = Res.TERRAIN_RES[h.terrain]
	var num := int(h.number)
	var vs: Array = h.vertices.filter(func(v): return v >= 0)
	g.buildings[vs[0]] = {"player": 0, "city": false}
	g.buildings[vs[3]] = {"player": 1, "city": true}
	g.storm_hex = -1
	hud.update_players(g)
	var before := _res_of(g)
	_yield_roll(env, num)
	check(seq.busy, "Ertrag: Sequenz läuft")
	eq(int(g.players[1].res[r]) - int(before[1][r]), 2, "Stadt bringt 2")
	eq(_shown(hud, g), before, "Direkt nach dem Wurf: noch keine Zahl hochgezählt")
	var ok := true
	var arrivals := 0
	var last := _shown(hud, g)
	while seq.busy and not seq.table_open() and ok:
		ok = _yield_frame(env, 1.0 / 60.0, "Ertrag läuft")
		var now := _shown(hud, g)
		# Zählt genau beim Ankommen: Leiste = vorher + angekommene „+N“.
		for p in 2:
			var got := int(seq._signs[p].counts[r]) if seq._signs.has(p) else 0
			if int(now[p][r]) != int(before[p][r]) + got:
				ok = check(false, "Leiste zählt mit dem Schild: Spieler %d zeigt %d, Schild +%d" % [p, now[p][r], got])
		if now != last:
			arrivals += 1
		last = now
	check(ok, "Ertrag: Anzeige folgt Bild für Bild genau den ankommenden Symbolen")
	eq(arrivals, 3, "Drei Symbole, drei Mal hochgezählt (1 Siedlung + Stadt 2)")
	check(seq.table_open(), "Tafel offen")
	eq(_shown(hud, g), _res_of(g), "Tafel offen: Anzeige == Spielstand")
	seq.skip()
	_yield_frame(env, 1.0 / 60.0, "nach der Tafel")
	eq(_shown(hud, g), _res_of(g), "Nach der Tafel: Anzeige == Spielstand")

	# Abbruch mittendrin (Laden, Partieende): sofort der Spielstand.
	_yield_roll(env, num)
	for k in 150:
		_yield_frame(env, 1.0 / 60.0, "vor dem Abbruch")
		if seq.phase() == "hexes" and not seq._signs.is_empty():
			break
	check(_shown(hud, g) != _res_of(g), "Mitten im Flug: noch nicht alles da")
	fx.cancel_flights()
	check(not seq.busy, "Abbruch beendet die Sequenz")
	eq(_shown(hud, g), _res_of(g), "Abbruch: Anzeige == Spielstand")

	# Zweimal A: sofort zur Tafel; Nachzügler zählen nicht doppelt.
	_yield_roll(env, num)
	for k in 200:
		_yield_frame(env, 1.0 / 60.0, "vor A")
		if seq.phase() == "hexes":
			break
	_yield_frame(env, 0.1, "kurz nach dem Abflug")
	seq.skip()
	seq.skip()
	check(seq.table_open(), "A zweimal: Tafel")
	_yield_frame(env, 1.0 / 60.0, "A zweimal")
	eq(_shown(hud, g), _res_of(g), "A zweimal: Anzeige == Spielstand")
	for k in 120:
		_yield_frame(env, 1.0 / 60.0, "Nachzügler")
	eq(int(seq._signs[1].counts[r]), 2, "Nachzügler: Schild bleibt bei +2 (nicht doppelt)")
	eq(_shown(hud, g), _res_of(g), "Nachzügler: Anzeige bleibt == Spielstand")
	seq.skip()

	# Waldläufer unter dem Sturm: ihr Symbol fliegt auch (früher sprang die Zahl erst an der Tafel).
	var wl := -1
	for p in g.players:
		if p.people_id == "waldlaeufer":
			wl = p.index
	g.buildings[vs[0]] = {"player": wl, "city": false}
	g.buildings[vs[3]] = {"player": 1, "city": true}
	g.storm_hex = hi
	hud.update_players(g)
	before = _res_of(g)
	var flies := int(seq.started.get("fly", 0))
	_yield_roll(env, num)
	eq(int(g.players[wl].res[r]) - int(before[wl][r]), 1, "Waldläufer erntet unter dem Sturm")
	var sign_before_table := 0
	while seq.busy and not seq.table_open():
		_yield_frame(env, 1.0 / 60.0, "Waldläufer")
		if not seq.table_open() and seq._signs.has(wl):
			sign_before_table = int(seq._signs[wl].counts[r])
	eq(int(seq.started.get("fly", 0)), flies + 1, "Sturmfeld: Flug für den Waldläufer")
	eq(sign_before_table, 1, "Waldläufer: +1 kommt vor der Tafel an")
	check(not seq._signs.has(1), "Stadt unter dem Sturm: nichts")
	seq.skip()
	g.storm_hex = -1

	# Knappe Bank, ein Empfänger: die Stadt bekommt nur 1 – es fliegt genau 1 Symbol, das Schild zeigt nie +2.
	g.buildings.erase(vs[0])
	g.bank[r] = 1
	before = _res_of(g)
	_yield_roll(env, num)
	var max_sign := 0
	while seq.busy and not seq.table_open():
		_yield_frame(env, 1.0 / 60.0, "knappe Bank")
		if seq._signs.has(1):
			max_sign = maxi(max_sign, int(seq._signs[1].counts[r]))
	eq(int(g.players[1].res[r]) - int(before[1][r]), 1, "Bank knapp: nur 1")
	eq(max_sign, 1, "Bank knapp: Schild zeigt nie mehr als den echten Ertrag")
	seq.skip()
	g.bank[r] = 19

	# Handel, Diebstahl, Monopol, Fund, zweite Siedlung: die Zahl des Empfängers wartet auf die Karte.
	var cases: Array = [
		func():
			g.players[0].res[0] += 1
			g.players[1].res[0] -= 1
			g.players[1].res[2] += 2
			g.players[0].res[2] -= 2
			g.event.emit("trade_done", {"from": 1, "to": 0, "give": [1, 0, 0, 0, 0], "want": [0, 0, 2, 0, 0]}),
		func():
			g.players[2].res[3] -= 1
			g.players[1].res[3] += 1
			g.event.emit("stolen", {"player": 1, "victim": 2, "count": 1, "cards": [3]}),
		func():
			var taken := [0, int(g.players[1].res[4]), int(g.players[2].res[4]), int(g.players[3].res[4])]
			var got := 0
			for i in [1, 2, 3]:
				got += int(g.players[i].res[4])
				g.players[i].res[4] = 0
			g.players[0].res[4] += got
			g.event.emit("monopoly", {"player": 0, "resource": 4, "count": got, "taken": taken}),
		func():
			g.players[0].res[1] += 2
			g.event.emit("discovered", {"player": 0, "gained": [0, 2, 0, 0, 0]}),
		func():
			var v: int = vs[1]
			var gained := Res.empty()
			for hx in g.board.vertices[v].hexes:
				var hh = g.board.hexes[hx]
				if hh.land and Res.TERRAIN_RES.has(hh.terrain):
					gained[Res.TERRAIN_RES[hh.terrain]] += 1
			for k in Res.COUNT:
				g.players[3].res[k] += gained[k]
			g.buildings[v] = {"player": 3, "city": false}
			g.event.emit("built", {"player": 3, "kind": "settlement", "vertex": v, "gained": gained}),
	]
	var names := ["Handel", "Diebstahl", "Monopol", "Fund", "zweite Siedlung"]
	for p in g.players:
		p.res = [3, 3, 3, 3, 3]
	hud.update_players(g)
	for i in cases.size():
		var shown_before := _shown(hud, g)
		cases[i].call()
		hud.update_players(g)
		var held: Array = fx.held()
		var any_held := false
		for row in held:
			any_held = any_held or Res.total(row) > 0
		check(any_held, "%s: Karten unterwegs werden zurückgehalten" % names[i])
		# Nichts zählt vor dem Ankommen hoch (Abgeben sinkt sofort).
		var early := false
		var shown_now := _shown(hud, g)
		for p in g.players.size():
			for k in Res.COUNT:
				early = early or int(shown_now[p][k]) > int(shown_before[p][k])
		check(not early, "%s: keine Zahl steigt vor der Ankunft" % names[i])
		var t := 0.0
		while t < 1.5 + Fx.REST_SECONDS:
			_yield_frame(env, 1.0 / 60.0, names[i])
			t += 1.0 / 60.0
		eq(_shown(hud, g), _res_of(g), "%s: nach der Animation Anzeige == Spielstand" % names[i])
	# Diebstahl ohne Karte: nichts fliegt.
	var flying: int = fx.active_count()
	g.event.emit("stolen", {"player": 1, "victim": 2, "count": 0, "cards": []})
	eq(fx.active_count(), flying, "Diebstahl ohne Beute: keine Karte fliegt")
	_yield_free(env)

	# Lange Simulation: viele Würfe mit Städten und Siedlungen überall, alle Tempostufen, Bildraten von 30 bis 144,
	# A zufällig, Abbruch zufällig. Nach jeder Animation Anzeige == Spielstand, unterwegs nie voraus.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var env2 := _yield_env(23)
	var g2 = env2[0]
	var hud2 = env2[2]
	var fx2 = env2[3]
	var seq2 = fx2.yield_seq
	var spots: Array = []
	for v in g2.board.vertices.size():
		if v % 3 == 0:
			spots.append(v)
	for v in spots:
		g2.buildings[v] = {"player": rng.randi_range(0, 3), "city": rng.randf() < 0.4}
	hud2.update_players(g2)
	var bad := 0
	var rolls := 0
	for scale in [1.0, 0.35, 0.15]:
		for dt in [1.0 / 30.0, 1.0 / 60.0, 1.0 / 144.0]:
			for k in 8:
				seq2.scale = scale
				g2.storm_hex = g2.board.land_hexes()[rng.randi_range(0, g2.board.land_hexes().size() - 1)]
				var sum: int = [2, 3, 4, 5, 6, 8, 9, 10, 11, 12][rng.randi_range(0, 9)]
				_yield_roll(env2, sum)
				rolls += 1
				var mode := rng.randi_range(0, 3)  # 0 ganz, 1 einmal A, 2 zweimal A, 3 Abbruch
				var frames_run := 0
				var at := rng.randi_range(10, 120)
				while seq2.busy and frames_run < 4000:
					if not _yield_frame(env2, dt, "Simulation %d" % rolls):
						bad += 1
						break
					frames_run += 1
					if frames_run == at:
						if mode == 1:
							seq2.skip()
						elif mode == 2:
							seq2.skip()
							seq2.skip()
						elif mode == 3:
							fx2.cancel_flights()
					if seq2.table_open():
						if _shown(hud2, g2) != _res_of(g2):
							bad += 1
							print("SIM Tafel: Wurf %d Modus %d" % [rolls, mode])
						seq2.skip()
				for j in 60 + ceili(Fx.REST_SECONDS / dt):
					_yield_frame(env2, dt, "Simulation %d danach" % rolls)
				if _shown(hud2, g2) != _res_of(g2) or fx2.active_count() > 0:
					bad += 1
					print("SIM danach: Wurf %d Modus %d aktiv %d busy %s %s/%s" % [rolls, mode, fx2.active_count(), seq2.busy, _shown(hud2, g2), _res_of(g2)])
	eq(bad, 0, "Simulation (%d Würfe, 3 Tempostufen, 3 Bildraten): Anzeige stimmt immer" % rolls)
	_yield_free(env2)

## Diebstahl-Hinweis: offen (mit Rohstoff) nur für den Bildschirm von Dieb oder Opfer; sonst nur die Anzahl.
func test_stolen_toast() -> void:
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5)
	var gs = load("res://scripts/game/game_screen.gd").new()
	gs.game = g
	gs.hud = Hud.new()
	gs.hud._game = g
	var bot := {"device": -1, "people": "x", "bot": true}
	# Ein Mensch (Platz 0) gegen Computer.
	gs.seats = [{"device": 0, "people": "a"}, bot, bot, bot]
	g.active = 1
	var n1: String = gs.hud.player_name(1)
	eq(gs.stolen_toast(1, 0, 1, [Res.WOOL]), "%s hat dir 1 %s gestohlen" % [n1, Res.NAMES[Res.WOOL]], "Opfer Mensch: Rohstoff mit Namen")
	g.active = 0
	eq(gs.stolen_toast(0, 2, 1, [Res.ORE]), "Du ziehst bei %s: 1 %s" % [gs.hud.player_name(2), Res.NAMES[Res.ORE]], "Dieb Mensch: erhaltene Karte")
	eq(gs.stolen_toast(2, 3, 1, [Res.ORE]), "", "Zwischen Computern: kein Hinweis")
	# Zwei Menschen an einem Bildschirm, Rohstoffe verdeckt: das Opfer ist nicht am Zug -> nur die Anzahl.
	gs.seats = [{"device": 0, "people": "a"}, {"device": 1, "people": "b"}, bot, bot]
	g.active = 2
	gs.hud.open_res = false
	var t: String = gs.stolen_toast(2, 1, 1, [Res.WOOL])
	check(t.contains("1 Karte") and not t.contains(Res.NAMES[Res.WOOL]), "Mehrere Menschen: Opfer sieht nur die Anzahl")
	gs.hud.open_res = true
	check(gs.stolen_toast(2, 1, 1, [Res.WOOL]).contains(Res.NAMES[Res.WOOL]), "Rohstoffe offen: alle sehen den Rohstoff")
	gs.hud.open_res = false
	g.active = 0
	check(gs.stolen_toast(0, 1, 1, [Res.WOOL]).contains(Res.NAMES[Res.WOOL]), "Mehrere Menschen: Dieb am Zug sieht seine Karte")
	gs.hud.free()
	gs.free()


## Flug der Rohstoffmünzen (coin_flight.gd): ohne Ruck, ohne Sprung, Stapel nie deckungsgleich.
func test_coin_flight() -> void:
	var CF = load("res://scripts/view/coin_flight.gd")
	eq(CF.glide(0.0), 0.0, "Münzflug: startet am Start")
	eq(CF.glide(1.0), 1.0, "Münzflug: endet am Ziel")
	var from := Vector2(900, 500)
	var to := Vector2(120, 80)
	var mono := true
	var max_step := 0.0
	var max_acc := 0.0
	var last_v := 0.0
	var n := 43  # 0,72 s bei 60 Bildern je Sekunde
	for i in n:
		var a: Vector2 = CF.pos(from, to, float(i) / n)
		var b: Vector2 = CF.pos(from, to, float(i + 1) / n)
		mono = mono and CF.glide(float(i + 1) / n) >= CF.glide(float(i) / n)
		var v := a.distance_to(b)
		max_step = maxf(max_step, v)
		max_acc = maxf(max_acc, absf(v - last_v))
		last_v = v
	check(mono, "Münzflug: läuft nie rückwärts")
	check(CF.pos(from, to, 0.0).is_equal_approx(from) and CF.pos(from, to, 1.0).is_equal_approx(to), "Münzflug: Bahn trifft Start und Ziel")
	check(CF.pos(from, to, 1.0 / n).distance_to(from) < 1.0, "Münzflug: kein Sprung im ersten Bild")
	check(CF.pos(from, to, 1.0 - 1.0 / n).distance_to(to) < 1.0, "Münzflug: kein Bremsstoß im letzten Bild")
	check(max_acc < max_step * 0.2, "Münzflug: Tempo ändert sich von Bild zu Bild nur sanft")
	check(absf(CF.size(1.0, 0.5) - 0.5) < 0.001, "Münzflug: am Ziel genau so groß wie die ruhende Münze")
	check(absf(CF.rest(0.0).x) < 0.001 and absf(CF.rest(1.0).x) < 0.001 and absf(CF.rest(0.0).y - 1.0) < 0.001, "Münzflug: Ruhen schließt ohne Sprung an")
	check(absf(CF.merge(0.0).y - 1.0) < 0.001 and CF.merge(0.0).z == 1.0 and CF.merge(1.0).z == 0.0, "Münzflug: geht weich in der Anzeige auf")
	var apart := true
	for r in CF.STACK_SHOWN - 1:
		apart = apart and CF.stack_offset(r + 1, 20.0).distance_to(CF.stack_offset(r, 20.0)) > 0.4
	check(apart, "Münzflug: die obersten Münzen im Stapel liegen sichtbar versetzt")
	check(CF.stack_offset(40, 20.0) == CF.stack_offset(CF.STACK_SHOWN - 1, 20.0), "Münzflug: weitere Münzen verschmelzen mit der obersten")
	check(CF.stack_offset(40, 20.0, 3.0).length() <= 3.0 + 0.001, "Münzflug: Stapel rückt nie weiter als der freie Platz")
	check(absf(CF.stack_offset(40, 20.0).y) < 0.001, "Münzflug: Stapel wächst nicht nach oben in die Zeile darüber")
	check(CF.stack_offset(0.0, 20.0).x < CF.stack_offset(1.0, 20.0).x and CF.stack_offset(1.0, 20.0).x < 0.0, "Münzflug: die erste wartet am weitesten neben dem Symbol, weitere näher")
	check(CF.stack_offset(0.0, 20.0).length() >= 0.5 * 20.0, "Münzflug: wartet sichtbar neben dem Symbol, nicht deckungsgleich darauf")
	check(CF.stack_offset(CF.STACK_SHOWN - 1, 20.0, 3.0).length() > 0.5, "Münzflug: auch bei wenig Platz wartet keine deckungsgleich auf dem Symbol")
	check(CF.stack_offset(0.0, 20.0, 5.0, 4.0).is_equal_approx(Vector2(-5.0, -4.0)), "Münzflug: mit Platz nach oben wartet sie schräg links oben")
	# Hineingleiten: Tempo und Beschleunigung an beiden Enden 0 – kein Ruck beim Lösen, kein Einrasten im letzten Bild.
	var sink_ok := true
	for i in 10:
		sink_ok = sink_ok and CF.sink((i + 1) / 10.0) > CF.sink(i / 10.0)
	check(sink_ok and CF.sink(0.1) < 0.01 and CF.sink(0.9) > 0.99, "Hineingleiten: weich an beiden Enden")
	check(absf(CF.pulse(0.05)) < CF.PULSE * 0.05, "Puls: beginnt ohne Ruck")
	check(CF.pulse_rest(0.0) == 1.0 and CF.pulse_rest(1.0) == 0.0 and CF.pulse_rest(0.05) > 0.98, "Puls: ein laufender Puls geht ohne Sprung in den nächsten über")
	check(CF.landed(0.0) == 1.0 and CF.landed(1.0) == 0.0, "Übergabe: Bild der angekommenen Münze liegt erst deckend auf dem Symbol und blendet aus")
	# Schnelles Spieltempo kürzt den Flug nicht unter FLY_MIN_REAL (sonst ruckelt er).
	var Fx = load("res://scripts/view/fx.gd")
	check(Fx.FLY_MIN_REAL * 60.0 >= 15.0, "Münzflug: auch bei „Sehr schnell“ mindestens 15 Bilder")


## Eine Quelle für jedes Rohstoff- und Warenbild (Mattis 23.12.: „dass die Bilder aus den gleichen Generationen
## sind“): Die Dateien in assets/icons sind genau die Münzen aus KtArt.COINS, alte Bilder gibt es nicht mehr, und die
## fliegende Münze zeigt dieselbe Textur wie das Symbol, auf dem sie landet.
func test_one_coin_source() -> void:
	var KtArt = load("res://scripts/ui/kt_art.gd")
	var ResStrip = load("res://scripts/ui/res_strip.gd")
	var AHud = load("res://scripts/archipel/a_hud.gd")
	var AGame = load("res://scripts/archipel/a_game.gd")
	for r in Res.COUNT:
		var key: String = Res.KEYS[r]
		eq(FileAccess.get_file_as_string("res://assets/icons/res_%s.svg" % key).strip_edges(), KtArt.coin_svg(key, 64, false).strip_edges(), "Münze %s: Datei ist die aktuelle Zeichnung" % key)
		eq(FileAccess.get_file_as_string("res://assets/icons/res_%s_klein.svg" % key).strip_edges(), KtArt.coin_svg(key, 64, true).strip_edges(), "Münze %s klein: Datei ist die aktuelle Zeichnung" % key)
		# Flug: dieselbe Textur, die die Anzeige am Ziel in ihrer Größe zeichnet.
		eq(Fx.coin_image(r, ResStrip.COIN), Res.icon(r).pick(Vector2(ResStrip.COIN, ResStrip.COIN)), "Flug zur Leiste %s: Bild der Leiste" % key)
		eq(Fx.coin_image(r, Hud.RES_COIN), Res.icon(r).pick(Vector2(Hud.RES_COIN, Hud.RES_COIN)), "Flug zur Hand %s: Bild der Hand" % key)
		eq(AHud.good_icon(r), Res.icon(r), "Archipel %s: dasselbe Bild" % key)
	for i in KtArt.GOODS.size():
		var key: String = KtArt.GOODS[i]
		eq(FileAccess.get_file_as_string("res://assets/icons/ware_%s.svg" % key).strip_edges(), KtArt.coin_svg(key, 64, false).strip_edges(), "Ware %s: Datei ist die aktuelle Zeichnung" % key)
		check(AHud.good_icon(AGame.RAW + i).resource_path.ends_with("ware_%s.svg" % key), "Ware %s: Reihenfolge wie im Spiel" % key)
	# Kein Skript des Spiels greift mehr auf ein anderes Rohstoffbild zu oder malt einen eigenen Rahmen darum.
	var bad := PackedStringArray()
	var dirs := ["res://scripts"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(d):
			dirs.append(d + "/" + sub)
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".gd"):
				continue
			var src := FileAccess.get_file_as_string(d + "/" + f)
			for word in ["coin_texture", "res_texture", "cards/res_", "cards/coin_", "\"coin_\"", "\"res_\" +"]:
				if src.contains(word):
					bad.append("%s: %s" % [f, word])
	check(bad.is_empty(), "kein Skript nutzt alte Rohstoffbilder (%s)" % ", ".join(bad))
	var chip := FileAccess.get_file_as_string("res://scripts/ui/cost_chip.gd")
	check(chip.contains("Res.icon(") and not chip.contains("Res.COLORS") and not chip.contains("draw_circle"), "Kosten: die Münze selbst, kein eigener Kreis darum")


## Die Münze wird zum Symbol (Mattis 23.12.): Sie sinkt deckend auf Mitte und Größe des Symbols der Anzeige; im Bild
## davor ist sie deckungsgleich (Lage, Größe, Drehung, dasselbe Bild), im Bild der Übergabe ist sie weg, die Zahl
## springt und das Symbol pulsiert – beginnend bei genau seiner Größe, ohne aufzublitzen. Leiste und Hand.
func test_coin_becomes_symbol() -> void:
	var CF = load("res://scripts/view/coin_flight.gd")
	var ResStrip = load("res://scripts/ui/res_strip.gd")
	check(CF.sink(0.0) == 0.0 and CF.sink(1.0) == 1.0, "Einsinken: von der ruhenden Münze genau bis zum Symbol")
	check(CF.pulse(0.0) == 0.0 and absf(CF.pulse(1.0)) < 0.0001, "Puls: schließt ohne Sprung an und endet in Ruhe")
	var top := 0.0
	for i in 101:
		top = maxf(top, CF.pulse(i / 100.0))
	check(top > 0.06 and top <= CF.PULSE, "Puls: sichtbar, aber klein (%.3f)" % top)
	check(CF.glow(0.0) == 0.0 and CF.glow(1.0) == 0.0 and CF.glow(0.05) < 0.5, "Glanz: steigt weich an, kein Aufblitzen")
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5)
	for p in g.players.size():
		g.players[p].res = [3, 3, 3, 3, 3]
	var bv = BoardView.new()
	root.add_child(bv)
	bv.build(g)
	var hud = Hud.new()
	root.add_child(hud)
	if hud._players_row == null:
		hud._ready()
	var fx = Fx.new()
	root.add_child(fx)
	fx.attach(g, bv, hud)
	hud.held_fn = fx.held
	hud.update_players(g)
	hud.show_hand(g, 0)
	for n in hud._hand_res.get_child_count():
		var field: Control = hud._hand_res.get_child(n)
		field.position = Vector2(n * (field.size.x + Hud.HAND_RES_SEP), 24.0)  # 24: Rand der Tafel über den Münzen
	# „Hand klein“: Bei enger Anzeige (UI 125 %) ist die Hand verkleinert – die Münze geht in der kleineren Größe
	# auf, zeigt aber weiter die Fassung, die die Hand zeichnet (volle Fassung, in 38 Einheiten gezeichnet).
	for job in [[1, 2, "Leiste", ResStrip.COIN, 1.0], [0, 3, "Hand", Hud.RES_COIN, 1.0], [0, 1, "Hand klein", Hud.RES_COIN, 0.8]]:
		var p: int = job[0]
		var r: int = job[1]
		var px: float = job[3]
		var d: float = px * float(job[4])
		var name: String = job[2]
		# UI-Größe 125 %: logische Breite 1024, die Hand wird auf 0,8 verkleinert (hud._fit_bottom).
		hud._fit_bottom(1280.0 * float(job[4]))
		# Im Testlauf ordnen Container nicht wie im Spiel: die Münzen der Hand hier so wie dort (24 Einheiten unter dem
		# oberen Rand der Tafel, nebeneinander).
		for n in hud._hand_res.get_child_count():
			var field: Control = hud._hand_res.get_child(n)
			field.position = Vector2(n * (field.size.x + Hud.HAND_RES_SEP), 0.0)
			var above: float = (field.get_global_rect().position.y - hud._hand_panel.get_global_rect().position.y) / float(job[4])
			field.position.y = 24.0 - above
		check(is_equal_approx(hud._hand_panel.scale.x, float(job[4])), "%s: Hand im Maßstab %.1f" % [name, float(job[4])])
		var to: Callable = fx._res_target(p, r)
		g.players[p].res[r] += 1
		fx._launch(r, Vector2(640, 360), to, 0.0, false, "", p, r)
		fx._sync_held()
		var f = fx._last_flyer
		eq(int(hud.shown_res(p)[r]), 3, "%s: Zahl wartet, solange die Münze fliegt" % name)
		var same_image := true
		var opaque_sink := true
		var last := {}
		var done := false
		var landed := {}
		var sink_step := 0.0
		for step in 200:
			fx._update_flyers(1.0 / 60.0)
			fx._sync_held()
			if not f.active:
				done = true
				break
			var at_now: Vector2 = f.node.position + Fx.CARD_SIZE * 0.5
			if landed.is_empty() and f.t - f.delay >= f.dur:
				landed = {"c": at_now, "d": Fx.COIN_D * f.node.scale.x, "count": int(hud.shown_res(p)[r])}
			if f.merge >= 0.0 and not last.is_empty():
				sink_step = maxf(sink_step, at_now.distance_to(last.c))
			same_image = same_image and f.icon.texture == Res.icon(r).pick(Vector2(px, px)) and f.icon.visible and not f.bg.visible
			if f.merge >= 0.0:
				opaque_sink = opaque_sink and is_equal_approx(f.node.modulate.a, 1.0)
			last = {"c": f.node.position + Fx.CARD_SIZE * 0.5, "d": Fx.COIN_D * f.node.scale.x, "rot": f.node.rotation, "count": int(hud.shown_res(p)[r]),
				"shadow": f.shadow.modulate.a}
		check(done, "%s: Flug endet" % name)
		check(same_image, "%s: im ganzen Flug das Bild des Symbols, ohne eigenen Rahmen" % name)
		check(opaque_sink, "%s: sinkt deckend ein, kein Überblenden" % name)
		if last.is_empty():
			continue
		var anchor: Vector2 = to.call()
		# Landung: in genau der Größe des Symbols, dicht daneben (nicht darauf); die Zahl wartet.
		check(not landed.is_empty() and absf(float(landed.d) - d) < d * 0.11, "%s: landet in der Größe des Symbols (%.2f statt %.1f px)" % [name, float(landed.get("d", 0.0)), d])
		var beside: float = (landed.get("c", anchor) as Vector2).distance_to(anchor)
		check(beside > d * 0.3 and beside < d * 0.6, "%s: wartet dicht neben dem Symbol (%.1f px bei %.1f px Durchmesser)" % [name, beside, d])
		eq(int(landed.get("count", -1)), 3, "%s: Zahl wartet, solange die Münze neben dem Symbol liegt" % name)
		check(sink_step < d * 0.12, "%s: gleitet ohne Sprung hinein (größter Schritt %.2f px)" % [name, sink_step])
		# Letztes Bild der Münze: deckungsgleich, auf den hundertstel Bildpunkt.
		check((last.c as Vector2).distance_to(anchor) < 0.01, "%s: im letzten Bild auf der Mitte des Symbols (%.3f px)" % [name, (last.c as Vector2).distance_to(anchor)])
		check(absf(float(last.d) - d) < 0.01, "%s: im letzten Bild so groß wie das Symbol (%.3f statt %.1f px)" % [name, float(last.d), d])
		check(absf(float(last.rot)) < 0.001, "%s: im letzten Bild gerade wie das Symbol" % name)
		check(float(last.shadow) < 0.03, "%s: Schatten ist unter die Münze zurückgezogen" % name)
		eq(int(last.count), 3, "%s: Zahl springt nicht vor der Übergabe" % name)
		# Bild der Übergabe: Münze weg, Zahl gesprungen, Symbol pulsiert ab genau seiner Größe.
		check(not f.node.visible, "%s: Münze im Bild der Übergabe weg (kein Doppelbild)" % name)
		eq(int(hud.shown_res(p)[r]), 4, "%s: Zahl springt im Bild der Übergabe" % name)
		if name == "Leiste":
			var strip = hud._res_strips[p]
			eq(int(strip.counts[r]), 4, "Leiste: zeigt die neue Zahl")
			check(float(strip._pulse[r]) > 0.0 and float(strip._pop[r]) > 0.0, "Leiste: Symbol pulsiert, Zahl hüpft im selben Bild")
			check(is_equal_approx(strip.pulse_scale(r), 1.0), "Leiste: Puls beginnt bei genau der Größe der Münze")
			strip._set_frame = -1  # Im Bild der Änderung selbst läuft im Spiel noch keine Zeit.
			strip._process(CF.PULSE_SECONDS * 0.36)
			check(strip.pulse_scale(r) > 1.05 and strip.pulse_scale(r) * strip.coin_px() <= ResStrip.SLOT + 0.01, "Leiste: Puls sichtbar und in der Zeile (%.3f)" % strip.pulse_scale(r))
			strip._process(CF.PULSE_SECONDS)
			check(is_equal_approx(strip.pulse_scale(r), 1.0), "Leiste: Puls endet in Ruhe")
		else:
			var coin = hud._hand_res.get_child(r)
			eq(int(coin.count), 4, "Hand: zeigt die neue Zahl")
			check(is_equal_approx(coin.pulse_scale(), 1.0), "Hand: Puls beginnt bei genau der Größe der Münze")
			coin._set_frame = -1  # Im Bild der Änderung selbst läuft im Spiel noch keine Zeit.
			coin._process(CF.PULSE_SECONDS * 0.36)
			check(coin.pulse_scale() > 1.05, "Hand: Symbol pulsiert (%.3f)" % coin.pulse_scale())
			coin._process(CF.PULSE_SECONDS)
			check(is_equal_approx(coin.pulse_scale(), 1.0), "Hand: Puls endet in Ruhe")
		fx.cancel_flights()
	hud._fit_bottom(1280.0)
	# Archipel: Die Marke landet als reine Münze (Ring ausgeblendet) und sinkt auf die Größe des Symbols ihrer Spalte.
	var AHud = load("res://scripts/archipel/a_hud.gd")
	var fl = AHud.GoodFloat.new()
	check("ring_a" in fl and AHud.FLOAT_D == 28.0, "Archipel-Marke: Maß ist die Münze, der Ring blendet aus")
	fl.free()
	var ware = ResStrip.new()
	ware.icons = AHud.WARE_ICONS
	check(is_equal_approx(ware.coin_px(), ResStrip.COIN * ResStrip.ICON_OVER), "Archipel: Warensymbol meldet seine Größe")
	ware.set_counts([0, 0, 0, 0, 0])
	ware.set_counts([0, 1, 0, 0, 0])
	check(is_equal_approx(ware.pulse_scale(1), 1.0) and float(ware._pulse[1]) > 0.0, "Archipel: Warensymbol pulsiert ab seiner Größe")
	ware._set_frame = -1  # Im Bild der Änderung selbst läuft im Spiel noch keine Zeit.
	ware._process(CF.PULSE_SECONDS * 0.36)
	check(ware.pulse_scale(1) > 1.03 and ware.pulse_scale(1) * ware.coin_px() <= ResStrip.SLOT + 0.01, "Archipel: Puls bleibt in der Zeile")
	ware.free()
	fx.queue_free()
	hud.queue_free()
	bv.queue_free()


## Wie tief ein Kreis (Mitte c, Halbmesser rad) in ein Rechteck ragt (0 = berührt es nicht).
func _circle_into_rect(c: Vector2, rad: float, rect: Rect2) -> float:
	var q := Vector2(clampf(c.x, rect.position.x, rect.end.x), clampf(c.y, rect.position.y, rect.end.y))
	return maxf(0.0, rad - c.distance_to(q))


## Wie tief zwei Kreise ineinander ragen (0 = berühren sich nicht).
func _circle_into_circle(c: Vector2, rad: float, c2: Vector2, rad2: float) -> float:
	return maxf(0.0, rad + rad2 - c.distance_to(c2))


## Münzstapel am Ziel (fx.gd, coin_flight.gd): 14 Münzen fliegen an dieselbe Münze und warten dort. Der Stapel bleibt
## in seiner Zeile – er deckt weder die Zeile darüber oder darunter (Münze, Zahl), noch die eigene Zahl, die Tafel
## daneben, die Nachbarmünze in der Hand oder etwas über der Hand zu. Klassisch mit echtem HUD und echten Flügen,
## Archipel über die Lage der Spalten (dort fliegen die Marken mit Tweens).
func test_coin_stack_cover() -> void:
	const TOL := 1.0  # Kantenglättung: ein Bildpunkt Berührung ist keine Überdeckung
	var CF = load("res://scripts/view/coin_flight.gd")
	var ResStrip = load("res://scripts/ui/res_strip.gd")
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5)
	for p in g.players.size():
		g.players[p].res = [3, 3, 3, 3, 3]
	var bv = BoardView.new()
	root.add_child(bv)
	bv.build(g)
	var hud = Hud.new()
	root.add_child(hud)
	if hud._players_row == null:
		hud._ready()
	hud.update_players(g)
	hud.show_hand(g, 0)
	# Im Testlauf ordnen Container erst im nächsten Bild: die Münzen der Hand hier so nebeneinander wie im Spiel.
	for n in hud._hand_res.get_child_count():
		var field: Control = hud._hand_res.get_child(n)
		field.position = Vector2(n * (field.size.x + Hud.HAND_RES_SEP), 24.0)  # 24: Rand der Tafel über den Münzen
	var fx = Fx.new()
	root.add_child(fx)
	fx.attach(g, bv, hud)
	var half_c: float = ResStrip.COIN * 0.5
	var digit := func(a: Vector2) -> Rect2:  # Zahl der Leiste rechts neben der Münze (Versalziffer)
		return Rect2(a + Vector2(half_c + 3.0, -8.0), Vector2(14.0, 15.0))
	for job in [[1, 2, "Leiste"], [0, 2, "Hand"], [2, 0, "Leiste oben"], [3, 4, "Leiste unten"]]:
		var p: int = job[0]
		var r: int = job[1]
		var hand := String(job[2]) == "Hand"
		check(hud.hand_coin_anchor(p, r).is_finite() == hand, "Münzstapel %s: Ziel ist %s" % [job[2], "die Hand" if hand else "die Leiste"])
		var to: Callable = fx._res_target(p, r)
		for i in 14:
			fx._launch(r, Vector2(640, 360), to, i * 0.03, false, "", p, r)
		var most := 0
		var worst := 0.0
		var what := ""
		for step in 160:
			fx._update_flyers(1.0 / 60.0)
			var waiting := 0
			for f in fx._flyers:
				if not f.active or not f.node.visible or f.t - f.delay < f.dur:
					continue
				waiting += 1
				var c: Vector2 = f.node.position + Fx.CARD_SIZE * 0.5
				var rad: float = Fx.COIN_D * f.node.scale.x * 0.5
				var hits := {}
				if hand:
					var a: Vector2 = hud.hand_coin_anchor(p, r)
					# Was in den Nachbarfeldern wirklich gezeichnet ist: die Münze und die Plakette mit der Zahl (so groß
					# wie beim Hüpfer der Zahl). Die leere Ecke rechts oben im Nachbarfeld darf die wartende Münze nutzen.
					for n in [r - 1, r + 1]:
						if n >= 0 and n < Res.COUNT:
							var field: Control = hud._hand_res.get_child(n)
							var fr: Rect2 = field.get_global_rect()
							var ph: float = (maxi(16, int(Hud.RES_COIN * 0.42)) * 1.3 + 4.0) * fr.size.y / field.size.y
							hits["Nachbarmünze %d" % n] = _circle_into_circle(c, rad, hud.hand_coin_anchor(p, n), hud.hand_coin_d(p, n) * 0.5)
							hits["Nachbarzahl %d" % n] = _circle_into_rect(c, rad, Rect2(fr.end - Vector2(ph, ph), Vector2(ph, ph)))
					hits["über der Hand"] = maxf(0.0, hud._hand_panel.get_global_rect().position.y - (c.y - rad))
					hits["unter der Hand"] = maxf(0.0, c.y + rad - hud._hand_panel.get_global_rect().end.y)
					hits["Stapel weg von der eigenen Münze"] = maxf(0.0, a.distance_to(c) - hud.hand_coin_d(p, r) * 0.5)
				else:
					var a: Vector2 = hud.res_anchor(p, r)
					for n in [r - 1, r + 1]:
						if n >= 0 and n < Res.COUNT:
							var b: Vector2 = hud.res_anchor(p, n)
							hits["Münze Zeile %d" % n] = maxf(0.0, _circle_into_circle(c, rad, b, half_c))
							hits["Zahl Zeile %d" % n] = _circle_into_rect(c, rad, digit.call(b))
					hits["eigene Zahl"] = _circle_into_rect(c, rad, digit.call(a))
					hits["Tafel daneben"] = maxf(0.0, hud.strip_rect(p).position.x - Hud.STRIP_GAP - (c.x - rad))
				for k in hits:
					if float(hits[k]) > worst:
						worst = hits[k]
						what = k
			most = maxi(most, waiting)
		check(most >= 12, "Münzstapel %s: 12+ Münzen warten gleichzeitig am Ziel (%d)" % [job[2], most])
		check(worst <= TOL, "Münzstapel %s: deckt nichts zu (%.1f px: %s)" % [job[2], worst, what])
		fx.cancel_flights()
	# Archipel: Marken landen in Münzgröße auf der Rohstoff- oder Warenspalte (gleiche Leiste, ResStrip) und rücken
	# höchstens um den freien Platz links (Spaltenrand und Abstand zur Nachbarspalte) – nie in eine andere Zeile.
	var AHud = load("res://scripts/archipel/a_hud.gd")
	var ABaseHud = load("res://scripts/archipel/a_base_hud.gd")
	var land_d: float = ResStrip.COIN * ResStrip.ICON_OVER * (1.0 + CF.REST_PULSE)
	var strip = ResStrip.new()
	for col in [["Rohstoff", ResStrip.PAD.x + Hud.STRIP_GAP], ["Ware", ResStrip.PAD.x + ABaseHud.WARE_GAP]]:
		var gap: float = float(col[1]) - ResStrip.PAD.x
		var room: float = float(col[1]) - ResStrip.COIN * ResStrip.ICON_OVER * CF.REST_PULSE * 0.5
		var worst := 0.0
		for row in Res.COUNT:
			var a: Vector2 = strip.coin_center(row)
			for rank in 15:
				var c: Vector2 = a + CF.stack_offset(rank, land_d, room)
				for n in [row - 1, row + 1]:
					if n >= 0 and n < Res.COUNT:
						var b: Vector2 = a + Vector2(0, (n - row) * ResStrip.SLOT)
						worst = maxf(worst, _circle_into_circle(c, land_d * 0.5, b, half_c))
						if col[0] == "Rohstoff":
							worst = maxf(worst, _circle_into_rect(c, land_d * 0.5, digit.call(b)))
				worst = maxf(worst, -gap - (c.x - land_d * 0.5))
		check(worst <= TOL, "Archipel-Marke %s: Stapel deckt keine andere Zeile und nicht die Nachbarspalte zu (%.1f px)" % [col[0], worst])
	strip.free()
	fx.free()
	hud.free()
	bv.free()


func test_fx() -> void:
	# Jede Effektdauer bleibt unter der Grenze.
	check(Fx.DROP_FALL + Fx.DROP_SQUASH + Fx.DROP_SETTLE < Fx.MAX_SECONDS, "Bauen kürzer als 0,8 s")
	check(Fx.FLY_SECONDS + Fx.FLY_STAGGER + 0.12 < Fx.MAX_SECONDS, "Kartenflug kürzer als 0,8 s")
	check(Fx.STORM_SECONDS < Fx.MAX_SECONDS, "Sturm kürzer als 0,8 s")
	check(Fx.BANNER_IN + Fx.BANNER_HOLD + Fx.BANNER_OUT < Fx.MAX_SECONDS, "Banner kürzer als 0,8 s")
	check(is_equal_approx(Fx.BANNER_HOLD_LONG, 1.8), "Wichtige Banner halten 1,8 s")
	check(Fx.BANNER_IN + Fx.BANNER_HOLD_LONG + Fx.BANNER_OUT < Fx.MAX_IMPORTANT_SECONDS, "Wichtige Banner kürzer als 2,2 s")
	check(is_equal_approx(StormMarkFx.SECONDS, 1.5) and StormMarkFx.SECONDS < Fx.MAX_IMPORTANT_SECONDS, "Sturm-Markierung 1,5 s")
	check(Fx.CHEER_SECONDS < Fx.MAX_SECONDS and Fx.TURN_SECONDS < Fx.MAX_SECONDS, "Jubel und Zugwechsel kürzer als 0,8 s")

	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5)
	var bv = BoardView.new()
	root.add_child(bv)
	bv.build(g)
	var hud = Hud.new()
	root.add_child(hud)
	if hud._players_row == null:
		hud._ready()  # Im Testlauf (vor dem ersten Frame) läuft _ready nicht von selbst.
	var fx = Fx.new()
	root.add_child(fx)
	fx.attach(g, bv, hud)

	# Bauen: die neue Figur fällt einzeln (nicht im MultiMesh) und wird danach wieder zusammengefasst.
	var spots: Array = g.valid_settlement_spots(0)
	g.buildings[spots[0]] = {"player": 0, "city": false}
	bv.sync(g)
	eq(int(fx.started.get("drop", 0)), 1, "Bauen: Fall-Effekt gestartet")
	var node: Node3D = bv._piece_nodes["b%d_0_false" % spots[0]]
	check(node.has_meta("fx_moving"), "Bauen: Figur fällt einzeln")
	check(node.position.y > bv.world_pos("vertex", spots[0]).y + 0.5, "Bauen: Figur startet oben")
	_fx_run(fx, Fx.MAX_SECONDS)
	check(not node.has_meta("fx_moving"), "Bauen: Figur steht danach")
	check(node.scale.is_equal_approx(Vector3.ONE * BoardView.PIECE_SCALE), "Bauen: Größe wieder normal")
	check(is_equal_approx(node.position.y, bv.world_pos("vertex", spots[0]).y), "Bauen: Figur steht auf dem Brett")
	eq(fx.active_count(), 0, "Bauen: Effekt vorbei")
	var dust := 0
	for c in bv.get_children():
		if c is CPUParticles3D:
			dust += 1
	check(dust <= Fx.DUST_POOL, "Bauen: Staubwolken nur aus dem Pool")
	# Bauton beim Aufprall der Figur, nicht schon beim Ereignis (sonst 0,24 s zu früh).
	var audio = AudioScript.new()
	fx.audio_node = audio
	audio.defer_build = func() -> bool: return true
	if true:
		var road_before := int(audio.played.get("build_road", 0))
		g.event.emit("built", {"player": 0, "kind": "road"})
		eq(int(audio.played.get("build_road", 0)), road_before, "Bauton: noch nicht beim Ereignis")
		var e2: int = int(g.board.vertices[spots[0]].edges[0])
		g.roads[e2] = 0
		bv.sync(g)
		_fx_run(fx, Fx.DROP_FALL * 0.8)
		eq(int(audio.played.get("build_road", 0)), road_before, "Bauton: Figur fällt noch")
		_fx_run(fx, Fx.DROP_SQUASH + 0.05)
		eq(int(audio.played.get("build_road", 0)), road_before + 1, "Bauton: genau beim Aufprall")
		_fx_run(fx, Fx.MAX_SECONDS)
		eq(int(audio.played.get("build_road", 0)), road_before + 1, "Bauton: nur einmal")
		# Ohne Fallanimation (z. B. keine neue Figur) klingt er spätestens kurz danach.
		g.event.emit("built", {"player": 0, "kind": "city"})
		var city_before := int(audio.played.get("build_city", 0))
		_fx_run(fx, Fx.BUILD_SOUND_WAIT + 0.05)
		eq(int(audio.played.get("build_city", 0)), city_before + 1, "Bauton: ohne Aufprall trotzdem")
		audio._on_game_event("built", {"player": 0, "kind": "road"})
		eq(int(audio.played.get("build_road", 0)), road_before + 1, "Bauton: Ereignis allein spielt nichts")
		audio.defer_build = Callable()
		audio._on_game_event("built", {"player": 0, "kind": "road"})
		eq(int(audio.played.get("build_road", 0)), road_before + 2, "Bauton: ohne Anzeige sofort")
		fx.audio_node = null
		audio.free()

	# Abdeckbild offen: Effekte ruhen und sind ausgeblendet, danach laufen sie weiter.
	var spot2: int = g.valid_settlement_spots(1)[0]
	var cover := [true]
	fx.covered_fn = func(): return cover[0]
	g.buildings[spot2] = {"player": 1, "city": false}
	bv.sync(g)
	_fx_run(fx, Fx.MAX_SECONDS)
	check(fx.active_count() > 0, "Abdeckbild: Effekt ruht")
	check(not fx._root.visible, "Abdeckbild: Effekte ausgeblendet")
	cover[0] = false
	_fx_run(fx, Fx.MAX_SECONDS)
	eq(fx.active_count(), 0, "Abdeckbild zu: Effekt läuft zu Ende")
	check(fx._root.visible, "Abdeckbild zu: Effekte wieder sichtbar")
	fx.covered_fn = Callable()

	# Ertrag: Symbole fliegen von den Feldern zum Spieler, danach ist alles wieder frei.
	var hi := -1
	for i in g.board.hexes.size():
		var h = g.board.hexes[i]
		if h.land and int(h.number) > 0 and h.vertices.has(spots[0]):
			hi = i
			break
	check(hi >= 0, "Ertrag: Feld an der Siedlung gefunden")
	var r: int = Res.TERRAIN_RES[g.board.hexes[hi].terrain]
	var gains: Array = []
	for p in g.players:
		gains.append(Res.empty())
	gains[0][r] = 1
	var num := int(g.board.hexes[hi].number)
	# Ohne Sequenz (Faktor 0, z. B. Tests ohne Bot-Pause): Symbole fliegen sofort.
	fx.yield_seq.scale = 0.0
	g.event.emit("rolled", {"player": 0, "dice": [1, 1], "sum": num})
	g.event.emit("produced", {"gains": gains})
	check(not fx.yield_seq.busy, "Ertrag sofort: keine Sequenz")
	eq(int(fx.started.get("production", 0)), 1, "Ertrag: Flug gestartet")
	check(fx.active_count() >= 1, "Ertrag: Symbol unterwegs")
	# Dazu ruht jedes Symbol kurz an der Münze, bevor die Zahl hochzählt (A-19).
	_fx_run(fx, Fx.MAX_SECONDS + Fx.REST_SECONDS)
	eq(fx.active_count(), 0, "Ertrag: nach 0,8 s und der Ruhe an der Münze angekommen")

	# Würfel-Bühne: keine Summen-Tafel, Plakette sofort, Felder nacheinander, Flug über das Gebäude zum Spieler, Tafel bis zur Bestätigung.
	fx.yield_seq.scale = 1.0
	var done := [0]
	fx.yield_done.connect(func(): done[0] += 1)
	var seq = fx.yield_seq
	var stg = fx.stage
	var d: Dictionary = seq.durations()
	var gains2: Array = []
	for p in g.players:
		gains2.append(Res.empty())
	gains2[0][r] = 1
	seq.confirm_kind = "keyboard"
	seq.auto_confirm = -1.0
	stg.show_who(1, true)
	check(stg.who_text().contains("Computer würfelt"), "Bühne: Banner „Computer würfelt“")
	g.event.emit("rolled", {"player": 1, "dice": [1, 1], "sum": num})
	g.event.emit("produced", {"gains": gains2})
	check(seq.busy, "Sequenz läuft")
	eq(stg.who_text(), "", "Bühne: Banner weicht der Summe")
	eq(stg.pin_text(), "%d" % num, "Bühne: keine Summen-Tafel, Augen sofort klein in der Ecke")
	check(seq._hits.has(hi), "Sequenz: getroffenes Feld erkannt")
	_fx_run(fx, float(d.sum) * 0.5)
	eq(seq._marks.size(), 0, "Sequenz: erst die Summe, noch kein Leuchten")
	_fx_run(fx, float(d.sum) * 0.5 + float(d.to_pin) + 0.1)
	eq(stg.pin_text(), "%d" % num, "Bühne: kleine Würfelanzeige mit Summe")
	check(seq._marks.size() >= 1, "Sequenz: erstes Feld leuchtet")
	eq(int(seq.started.get("fly", 0)), 1, "Sequenz: Symbol fliegt vom Feld los")
	_fx_run(fx, Fx.FLY_SECONDS * 2.0 + 0.3)
	check(seq._signs.has(0) and not seq._signs.has(1), "Sequenz: Schild nur beim Empfänger (über das Gebäude)")
	eq(int(seq._signs[0].counts[r]), 1, "Sequenz: „+1“ des richtigen Rohstoffs")
	_fx_run(fx, float(d.per_hex) * 4.0 + float(d.settle))
	check(seq.table_open() and stg.table_open(), "Tafel „Ertrag dieser Runde“ offen")
	check(stg.table_text().contains("Ertrag dieser Runde"), "Tafel: Überschrift")
	_fx_run(fx, 6.0)
	check(seq.busy and done[0] == 0, "Tafel bleibt beim Menschen stehen, bis bestätigt")
	seq.skip()
	check(not seq.busy and done[0] == 1, "A bestätigt die Tafel")
	check(not stg.table_open(), "Tafel weg")
	eq(stg.pin_text(), "%d" % num, "Plakette bleibt bis Zugende")
	check(seq._marks.is_empty() and seq._signs.is_empty(), "Sequenz: aufgeräumt")
	check(not bv.has_node("YieldGlow%d" % hi) or bv.get_node("YieldGlow%d" % hi).is_queued_for_deletion(), "Sequenz: Leuchten entfernt")

	# A beschleunigt, zweimal A springt zur Tafel (nie darüber hinweg); Computer bestätigt von selbst.
	seq.auto_confirm = 3.0
	g.event.emit("rolled", {"player": 0, "dice": [1, 1], "sum": num})
	g.event.emit("produced", {"gains": gains2})
	seq.skip()
	check(seq.speed > 1.0, "A: schneller")
	seq.skip()
	check(seq.table_open() and done[0] == 1, "A zweimal: direkt zur Tafel")
	eq(int(seq._signs[0].counts[r]), 1, "Übersprungen: Ertrag trotzdem vollständig")
	_fx_run(fx, 2.0)
	check(seq.busy, "Computer: Tafel steht noch")
	_fx_run(fx, 1.3)
	check(not seq.busy and done[0] == 2, "Computer: nach ~3 s von selbst weiter")
	seq.auto_confirm = -1.0

	# Kurze Anzeige: fremder Wurf ohne Tafel; bekommt kein Mensch etwas, deutlich kürzer.
	seq.table_mode = "storm"
	seq.quiet_scale = 0.25
	var tables: int = int(stg.started.get("table", 0))
	var secs := {}
	for who in [0, 3]:
		seq.watchers = [who]
		g.event.emit("rolled", {"player": 1, "dice": [1, 1], "sum": num})
		g.event.emit("produced", {"gains": gains2})
		eq(seq._quiet, who == 3, "Kurz: ruhig nur ohne Ertrag für Menschen (%d)" % who)
		var run := 0.0
		while seq.busy and run < 20.0:
			_fx_run(fx, 0.05)
			run += 0.05
		secs[who] = run
	check(secs[3] < 1.0 and secs[3] < secs[0] * 0.5, "Kurz: fremder Ertrag ohne eigene Karten unter 1 s (%.2f / %.2f)" % [secs[3], secs[0]])
	eq(int(stg.started.get("table", 0)), tables, "Kurz: keine Tafel bei fremden Würfen")
	eq(done[0], 4, "Kurz: meldet trotzdem das Ende")
	# Eine 7: Tafel nur, wenn ein Mensch abwerfen muss.
	seq._sum = 7
	seq._discards = {1: 4}
	check(not seq._wants_table(), "Kurz: fremde 7 ohne abwerfenden Menschen ohne Tafel")
	seq._discards = {3: 4}
	check(seq._wants_table(), "Kurz: Mensch wirft ab, Tafel kommt")
	seq.table_mode = "never"
	check(not seq._wants_table(), "Nie: keine Tafel")
	# Sturm-Tafel: Karten vorher und nachher, die Regel in einem kurzen Satz.
	var texts := func() -> Array:
		return stg._table.find_children("*", "Label", true, false).map(func(l): return l.text)
	g.players[3].res = [9, 0, 0, 0, 0]
	stg.show_storm_table({3: 4}, "", -1.0)
	check(texts.call().has("9 → 5"), "Sturm-Tafel: 9 → 5 (%s)" % str(texts.call()))
	check(texts.call().has("Ab 8 Karten die Hälfte abwerfen"), "Sturm-Tafel: Regel")
	stg.show_storm_table({}, "", -1.0)
	check(texts.call().has("Niemand muss abwerfen."), "Sturm-Tafel: niemand betroffen")
	stg.hide_table()
	seq.table_mode = "storm"
	seq._discards = {}
	seq.watchers = [1]
	check(seq._wants_table(), "Kurz: eigene 7 mit Tafel")
	# Der Sturm sperrt ein Feld mit dem Gebäude eines Menschen: Tafel erklärt, warum nichts kam.
	seq._sum = num
	seq._blocked = hi
	var corner: int = g.board.hexes[hi].vertices[0]
	var had = g.buildings.get(corner)
	g.buildings[corner] = {"player": 1, "city": false}
	seq._jobs = {}
	check(seq._wants_table(), "Kurz: Sturm sperrt eigenes Feld, Tafel kommt")
	seq._jobs = {hi: [[corner, 1, r]]}
	check(not seq._wants_table(), "Kurz: Waldläufer erntet trotzdem, keine Tafel")
	if had == null:
		g.buildings.erase(corner)
	else:
		g.buildings[corner] = had
	seq._jobs = {}
	seq._blocked = -1
	seq.table_mode = "always"
	done[0] = 2
	seq.quiet_scale = 1.0
	seq.watchers = []

	# Sturmfeld: nach den Treffern dunkel mit Hinweis; kein Ertrag steht in der Tafel.
	g.storm_hex = hi
	g.event.emit("rolled", {"player": 0, "dice": [1, 1], "sum": num})
	g.event.emit("produced", {"gains": [Res.empty(), Res.empty(), Res.empty(), Res.empty()]})
	check(seq._blocked == hi and not seq._hits.has(hi), "Sturmfeld ausgenommen")
	_fx_run(fx, float(d.sum) + float(d.to_pin) + float(d.per_hex) * 4.0 + float(d.settle))
	check(int(stg.started.get("note", 0)) >= 1, "Sturmfeld: „kein Ertrag – Sturm“")
	eq(int(seq.started.get("none", 0)), 1, "Kein Ertrag: in der Tafel")
	check(stg.table_text().contains("Kein Ertrag"), "Tafel: „Kein Ertrag“")
	seq.skip()
	check(not seq.busy and done[0] == 3, "Kein Ertrag: nach Bestätigung fertig")
	g.storm_hex = -1

	# 7: Summe, dann Sturm-Tafel mit allen, die abwerfen müssen.
	g.event.emit("rolled", {"player": 0, "dice": [3, 4], "sum": 7})
	g.event.emit("discard_needed", {"players": [2]})
	check(seq.busy, "7: Sequenz läuft")
	_fx_run(fx, float(d.sum) + float(d.to_pin) + 0.1)
	check(seq.table_open() and stg.table_text().contains("Sturm! Eine 7"), "7: Sturm-Tafel")
	check(stg.table_text().contains(fx._name(2)), "7: Betroffene stehen in der Tafel")
	seq.skip()
	check(not seq.busy and done[0] == 4, "7: nach Bestätigung weiter")

	# Startwurf: Summe am Spieler, Gleichstand rot, Tafel mit der Reihenfolge, danach aufgeräumt.
	var st = fx.start_seq
	var storms_before := int(fx.started.get("storm", 0))
	g.event.emit("start_rolled", {"player": 0, "dice": [3, 4], "sum": 7, "round": 1})
	g.event.emit("start_rolled", {"player": 1, "dice": [5, 2], "sum": 7, "round": 1})
	eq(st.sign_text(0), "7", "Startwurf: Summe am Spieler")
	check(not seq.busy and int(fx.started.get("storm", 0)) == storms_before, "Startwurf-7: kein Sturm, kein Ertrag")
	g.event.emit("start_tie", {"groups": [[0, 1]]})
	eq(int(st.started.get("tie", 0)), 1, "Startwurf: Gleichstand angezeigt")
	check(st._signs[0].sb.border_color == st.TIE, "Startwurf: Gleichstehende rot")
	# Der Hinweis steht unter dem Band des nächsten Werfers (Oberkante PIN_Y + 4, Band + Planke), nicht dahinter.
	var ribbon_bottom: float = load("res://scripts/view/roll_stage.gd").PIN_Y + 4.0 + load("res://scripts/ui/event_ribbon.gd").BAND_H + load("res://scripts/ui/event_ribbon.gd").PLANK_H
	check(st._note.position.y >= ribbon_bottom, "Startwurf: Gleichstand-Hinweis unter dem Band (%.0f ≥ %.0f)" % [st._note.position.y, ribbon_bottom])
	g.event.emit("start_rolled", {"player": 0, "dice": [6, 6], "sum": 12, "round": 2})
	eq(st.sign_text(0), "12", "Startwurf: Nachwurf ersetzt die Summe")
	g.event.emit("start_order", {"order": [0, 1, 2, 3]})
	check(st.has_order(), "Startwurf: Reihenfolge-Tafel")
	_fx_run(fx, 0.2)
	st.clear()
	check(not st.has_order() and st.sign_text(0) == "", "Startwurf: aufgeräumt")

	# Ohne Sequenz (Faktor 0) zieht der Sturm bei der 7 sofort auf, mit eigenem Banner.
	seq.scale = 0.0
	var storms0 := int(fx.started.get("storm", 0))
	g.event.emit("rolled", {"player": 0, "dice": [3, 4], "sum": 7})
	check(not seq.busy, "7 ohne Sequenz: keine Tafel")
	_fx_run(fx, Fx.MAX_SECONDS)

	# Handel: nie mehr Karten als der Pool hat.
	g.event.emit("trade_done", {"from": 0, "to": 1, "give": [9, 9, 9, 9, 9], "want": [9, 9, 9, 9, 9]})
	var flying := 0
	for f in fx._flyers:
		flying += 1 if f.active else 0
	eq(flying, Fx.FLYER_POOL, "Handel: Pool begrenzt die Karten")
	_fx_run(fx, Fx.MAX_SECONDS + Fx.REST_SECONDS)
	eq(fx.active_count(), 0, "Handel: nach 0,8 s und der Ruhe an der Münze fertig")

	# Sturm bei der 7 mit Abwurf-Hinweis (Bildfolge über dem Sturmfeld).
	if int(g.storm_hex) < 0:
		g.storm_hex = int(g.board.land_hexes()[0])
	g.event.emit("rolled", {"player": 0, "dice": [3, 4], "sum": 7})
	g.event.emit("discard_needed", {"players": [1]})
	eq(int(fx.started.get("storm", 0)), storms0 + 2, "Sturm: Effekt gestartet")
	check(fx._banner.visible and fx._banner_text.text.contains(g.players[1].display_name()), "Sturm: Abwurf-Hinweis nennt den Spieler")
	if fx.storm_cloud.available():
		# Bildfolge über dem Sturmfeld: läuft STORM_FLIP_SECONDS (wichtiges Ereignis, unter 2,2 s), Blitz in der Mitte.
		check(Fx.STORM_FLIP_SECONDS < Fx.MAX_IMPORTANT_SECONDS, "Sturm-Bildfolge unter 2,2 s")
		check(fx.storm_cloud.active() and fx.storm_cloud.frame() == 0, "Sturm: Bildfolge startet beim ersten Bild")
		var bolt_seen := false
		var last_frame := 0
		var t_run := 0.0
		while t_run < Fx.STORM_FLIP_SECONDS - 0.05:
			fx._process(1.0 / 60.0)
			t_run += 1.0 / 60.0
			bolt_seen = bolt_seen or (fx.storm_cloud.bolt_now() and fx._storm_flash.visible)
			check(fx.storm_cloud.frame() >= last_frame, "Sturm: Bilder laufen vorwärts")
			last_frame = maxi(last_frame, fx.storm_cloud.frame())
		check(bolt_seen, "Sturm: Blitz hellt das Bild kurz auf")
		check(last_frame >= fx.storm_cloud._frames - 2, "Sturm: Bildfolge bis zum Ende")
		_fx_run(fx, 0.1)
	else:
		_fx_run(fx, Fx.MAX_SECONDS)
	eq(fx.active_count(), 0, "Sturm: Effekt vorbei")
	check(not fx._storm_flash.visible, "Sturm: Aufhellen vorbei")
	check(fx._storm_cloud.scale.x < 0.7, "Sturm bei der 7: kleine Wolke")
	check(fx._banner_y < 0.5, "Sturm-Banner oben, nicht mittig unten")

	# Sturm versetzt: altes und neues Feld markiert, Pfeil, Wolke über dem Zielfeld; 1,5 s, dann weg.
	var land: Array = g.board.land_hexes()
	g.event.emit("storm", {"player": 0, "hex": int(land[1]), "from": int(land[0])})
	eq(int(fx.storm_mark.started.get("move", 0)), 1, "Sturm versetzt: Markierung gestartet")
	check(fx.storm_mark._from == int(land[0]) and fx.storm_mark._to == int(land[1]), "Sturm versetzt: alt und neu")
	eq(fx.storm_mark._outline(int(land[1])).size(), 6, "Sturm versetzt: Feldumriss mit 6 Ecken")
	_fx_run(fx, 1.3)
	check(fx.storm_mark.active(), "Sturm versetzt: nach 1,3 s noch markiert")
	_fx_run(fx, 0.3)
	check(not fx.storm_mark.active() and fx.active_count() == 0, "Sturm versetzt: nach 1,5 s vorbei")
	if fx.storm_cloud.available():
		eq(int(fx.storm_cloud.started.get("play", 0)), 2, "Sturm versetzt: Bildfolge über dem neuen Feld")
		check(fx.storm_cloud._hex == int(land[1]), "Sturm versetzt: Bildfolge am Zielfeld")
		# Würfel-Sequenz bei der 7: erst die Bildfolge über dem Sturmfeld, A beschleunigt, zweites A zur Sturm-Tafel.
		seq.scale = 1.0
		g.event.emit("rolled", {"player": 0, "dice": [3, 4], "sum": 7})
		_fx_run(fx, 0.9)
		eq(seq.phase(), "storm", "7 mit Sequenz: Sturm-Bildfolge vor der Tafel")
		check(fx.storm_cloud.active() and fx.storm_cloud._hex == int(g.storm_hex), "7 mit Sequenz: Wolke über dem Sturmfeld")
		seq.skip()
		check(seq.speed > 1.0 and seq.phase() == "storm", "7 mit Sequenz: A beschleunigt die Wolke")
		seq.skip()
		check(seq.table_open() and not fx.storm_cloud.active(), "7 mit Sequenz: zweites A springt zur Sturm-Tafel")
		seq.finish()
		seq.scale = 0.0

	# Diebstahl: verdeckt, außer der Bildschirm gehört Dieb oder Opfer.
	var see := [-1]
	fx.can_see = func(p): return p == see[0]
	hud.open_res = true
	check(fx.stolen_open(1, 2), "Rohstoffe offen: alle sehen die gestohlene Karte")
	hud.open_res = false
	check(not fx.stolen_open(1, 2), "Diebstahl zwischen anderen: verdeckt")
	g.event.emit("stolen", {"player": 1, "victim": 2, "count": 1, "cards": [3]})
	eq(int(fx._last_flyer.r), -1, "Diebstahl verdeckt: Karte ohne Rohstoff")
	_fx_run(fx, Fx.MAX_SECONDS)
	see[0] = 2
	check(fx.stolen_open(1, 2), "Opfer ist der Mensch: offen")
	g.event.emit("stolen", {"player": 1, "victim": 2, "count": 1, "cards": [3]})
	eq(int(fx._last_flyer.r), 3, "Diebstahl offen: Karte zeigt den Rohstoff")
	_fx_run(fx, Fx.MAX_SECONDS)
	fx.can_see = Callable()
	hud.open_res = true

	# Titelwechsel: Banner bleibt 1,8 s lesbar.
	g.event.emit("longest_road", {"player": 1, "length": 5})
	_fx_run(fx, Fx.BANNER_IN + 1.7)
	check(fx._banner.visible and fx._banner.modulate.a > 0.99, "Titelwechsel: nach 1,8 s noch voll sichtbar")
	_fx_run(fx, 0.4)
	check(not fx._banner.visible, "Titelwechsel: danach weg")

	# Siegpunkt: Jubel am Banner.
	fx._check_vp()
	eq(int(fx.started.get("cheer", 0)), 0, "Aufbau: kein Jubel")
	g.phase = Game.Phase.MAIN
	hud.update_players(g)
	g.buildings[spots[0]] = {"player": 0, "city": true}
	fx._check_vp()
	eq(int(fx.started.get("cheer", 0)), 1, "Siegpunkt: Jubel")
	# „+n SP“ steigt rechts neben der eigenen Tafel auf (verdeckt keine Werte), nie über einer anderen Tafel.
	var sp: Label = fx._counters["vp0"].label
	eq(sp.text, "+1 SP", "Siegpunkt: Zähler „+1 SP“")
	var own: Rect2 = hud.player_rect(0)
	check(own.size != Vector2.ZERO, "Siegpunkt: Tafel 0 hat ein Rechteck")
	for step in 8:
		_fx_run(fx, 0.15)
		if not sp.visible:
			break
		var lr := Rect2(sp.position, sp.size)
		check(lr.position.x >= own.end.x and not hud.strip_rect(0).intersects(lr), "Siegpunkt: Zähler rechts neben Tafel und Rohstoffreihe (%s, Tafel %s)" % [lr, own])
		for q in range(1, g.players.size()):
			check(not hud.player_rect(q).intersects(lr), "Siegpunkt: Zähler überdeckt Tafel %d nicht" % q)
	_fx_run(fx, Fx.MAX_SECONDS)

	# Zugwechsel: kein Farbbalken, Schild in Volksfarbe eingefasst (Bericht UX Punkt 12).
	hud.show_overlay("X ist am Zug", "A drücken", "circle", Color.RED)
	eq(int(fx.started.get("turn", 0)), 1, "Zugwechsel: Einblendung")
	check(not hud._overlay.has_node("Volksband"), "Zugwechsel: kein Farbbalken quer übers Bild")
	check(hud._overlay_panel.get_theme_stylebox("panel").border_color.r > 0.9, "Zugwechsel: Schild in Volksfarbe eingefasst")
	_fx_run(fx, Fx.MAX_SECONDS)
	eq(fx.active_count(), 0, "Zugwechsel: nach 0,8 s fertig")

	# Bewegung reduzieren: nichts fällt oder fliegt.
	bv.set_calm(0.0)
	var v2 := -1
	for v in g.valid_settlement_spots(1):
		v2 = v
		break
	g.buildings[v2] = {"player": 1, "city": false}
	bv.sync(g)
	eq(fx._drops.size(), 0, "Ruhig: Figur fällt nicht")
	g.event.emit("rolled", {"player": 0, "dice": [1, 1], "sum": int(g.board.hexes[hi].number)})
	g.event.emit("produced", {"gains": gains})
	g.event.emit("rolled", {"player": 0, "dice": [3, 4], "sum": 7})
	var moving := 0
	for f in fx._flyers:
		moving += 1 if f.active else 0
	eq(moving, 0, "Ruhig: keine fliegenden Karten")
	check(fx._storm_t < 0.0, "Ruhig: kein Blitz")
	fx.free()
	hud.free()
	bv.free()


# --- RL-Codec (Stufe 2) ---------------------------------------------------------

func test_rl_codec() -> void:
	for i in Codec.PAIRS:
		var pr: Array = Codec.pair_of(i)
		check(pr[0] != pr[1], "Paar %d hat zwei Rohstoffe" % i)
		eq(Codec.pair_index(pr[0], pr[1]), i, "Paar %d hin und zurück" % i)
	var cfg := Game.load_config("res://data/balance.json", "standard")
	var per := int(cfg.get("bank_per_resource", 19))
	var all_ok := true
	var empty_mask := false
	var size_ok := true
	var finished := 0
	var kinds_seen := {}
	for gi in 6:
		var g = Game.new()
		g.setup(cfg, Sim.PEOPLES.duplicate(), 900 + gi)
		var c = Codec.new(g)
		var bot = Bot.new(gi)
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + gi
		var steps := 0
		while g.phase != Game.Phase.GAME_OVER and g.turn_number <= 250 and steps < 30000:
			steps += 1
			var p: int = c.actor()
			if p % 2 == 1:
				bot.step(g)
			else:
				var m: PackedByteArray = c.mask(p)
				var legal: Array = []
				for a in m.size():
					if m[a] == 1:
						legal.append(a)
				if legal.is_empty():
					empty_mask = true
					break
				if c.observe(p).size() != c.obs_size:
					size_ok = false
				# Bevorzugt bauen/handeln statt beenden, damit die Partie vorankommt.
				var a: int = legal[rng.randi_range(0, legal.size() - 1)]
				if legal.size() > 1 and a == Codec.A_END and rng.randf() < 0.7:
					a = legal[rng.randi_range(0, legal.size() - 1)]
				var builds: Array = legal.filter(func(x): return x >= c.off_settle and x < c.off_road)
				if not builds.is_empty() and rng.randf() < 0.8:
					a = builds[rng.randi_range(0, builds.size() - 1)]
				kinds_seen[_codec_kind(c, a)] = true
				var r: Dictionary = c.apply(p, a)
				if not r.ok:
					all_ok = false
					print("  Codec-Aktion %d (%s) in Phase %d abgelehnt: %s" % [a, _codec_kind(c, a), g.phase, r.err])
					break
			var err: String = Sim.check_invariants(g, per)
			if err != "":
				all_ok = false
				print("  " + err)
				break
		if g.phase == Game.Phase.GAME_OVER:
			finished += 1
	check(all_ok, "jede erlaubte Codec-Aktion gelingt, Regeln bleiben gültig")
	check(not empty_mask, "wer am Zug ist, hat immer mindestens eine Aktion")
	check(size_ok, "Beobachtung hat immer dieselbe Länge")
	check(finished >= 3, "Partien mit Codec-Sitzen werden fertig (%d/6)" % finished)
	for k in ["settle", "road", "roll", "end", "storm", "bank", "offer"]:
		check(kinds_seen.has(k), "Codec-Aktion %s kam vor" % k)
	# Stadt gezielt (Zufallssitze kommen selten so weit): Rohstoffe geben, Aktion muss erlaubt sein und gelingen.
	var gc = Game.new()
	gc.setup(cfg, Sim.PEOPLES.duplicate(), 950)
	var bc = Bot.new(1)
	while gc.is_setup():
		bc.step(gc)
	gc.phase = Game.Phase.MAIN
	var cc = Codec.new(gc)
	var pc: int = gc.active
	for r in Res.COUNT:
		gc.bank[r] -= 5 - gc.players[pc].res[r]
		gc.players[pc].res[r] = 5
	var cm: PackedByteArray = cc.mask(pc)
	var city_a := -1
	for x in range(cc.off_city, cc.off_road):
		if cm[x] == 1:
			city_a = x
			break
	if check(city_a >= 0, "Codec-Aktion city ist mit Rohstoffen erlaubt"):
		ok(cc.apply(pc, city_a), "Codec-Aktion city gelingt")
	# Nicht am Zug: alles gesperrt, Aktion abgelehnt
	var g2 = Game.new()
	g2.setup(cfg, Sim.PEOPLES.duplicate(), 5, 0)
	var c2 = Codec.new(g2)
	var m2: PackedByteArray = c2.mask(1)
	eq(Array(m2).max(), 0, "Maske leer für Spieler, der nicht dran ist")
	check(not c2.apply(1, c2.off_settle).ok, "Aktion außer der Reihe abgelehnt")


func _codec_kind(c, a: int) -> String:
	if a == Codec.A_ROLL: return "roll"
	if a == Codec.A_END: return "end"
	if a < Codec.FIXED: return "fixed"
	if a < c.off_monopoly: return "discovery"
	if a < c.off_bank: return "monopoly"
	if a < c.off_market: return "bank"
	if a < c.off_target: return "market"
	if a < c.off_discard: return "target"
	if a < c.off_offer: return "discard"
	if a < c.off_settle: return "offer"
	if a < c.off_city: return "settle"
	if a < c.off_road: return "city"
	if a < c.off_storm: return "road"
	return "storm"


## Aufzeichnung für das Vortraining: jede Bot-Entscheidung wird zu einer gültigen Codec-Aktion,
## übersprungen werden nur Abwürfe (dort wirft der Bot mehrere Karten auf einmal ab).
func test_bc_recorder() -> void:
	var cfg := Game.load_config("res://data/balance.json", "standard")
	var r: Dictionary = BcRecorder.new().record(cfg, Bot.load_weights(), 2, 7)
	var n: int = r.act.size()
	check(n > 200, "genug Entscheidungen aufgezeichnet (%d)" % n)
	eq(r.obs.size(), n * int(r.obs_size), "eine Beobachtung je Entscheidung")
	eq(r.mask.size(), n * int(r.n_actions), "eine Maske je Entscheidung")
	eq(r.who.size(), n, "Partie und Sitz je Entscheidung")
	eq(r.results.size(), 2, "Ergebnis je Partie")
	var valid := true
	var builds := 0
	var g := Game.new()
	g.setup(cfg, ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"], 1)
	var c = Codec.new(g)
	for i in n:
		var a: int = r.act[i]
		if r.mask[i * int(r.n_actions) + a] == 0:
			valid = false
		if a >= c.off_settle and a < c.off_storm:
			builds += 1
	check(valid, "jede Aktion ist laut Maske erlaubt")
	check(builds > 20, "Bauen wird aufgezeichnet (%d)" % builds)
	for k in r.skipped:
		eq(k, str(Game.Phase.DISCARD), "übersprungen werden nur Abwürfe")


## Münzen zählen sichtbar und behalten ihre Größe.
func test_coins() -> void:
	var Coin = load("res://scripts/ui/res_coin.gd")
	var c = Coin.make(2, 3, 46.0)
	var csz: Vector2 = c.size
	check(not c.flashing(), "erste Zahl ohne Klimpern")
	c.set_count(12)
	check(c.flashing(), "Änderung: Münze leuchtet auf")
	eq(c.size, csz, "Münze behält ihre Größe (auch zweistellig)")
	c.free()


## „Seit deinem Zug“: Über ganze Partien passen die Gründe exakt zur Änderung der eigenen Hand seit dem eigenen
## Zugende, ohne unerklärten Rest. Offen und verdeckt: Die Merkliste enthält nur, was der Spieler sehen darf.
func test_recap_sums() -> void:
	var Recap = load("res://scripts/game/recap.gd")
	var seen := {}
	var shown := [0]
	var bad: Array = []
	for n in 24:
		var open := n % 2 == 0
		var g = Game.new()
		g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 900 + n)
		g.undo_enabled = true
		var recs: Array = []
		# Gemerkt, damit die Verbindung am Ende gelöst wird: der Lambda hält g, g hält den Lambda (sonst Leck).
		var on_event := func(kind: String, d: Dictionary):
			for r in recs:
				r.note(kind, d, g)
			if kind != "turn":
				return
			var p := int(d.player)
			if recs.is_empty():
				for i in 4:
					recs.append(Recap.new())
					recs[i].begin(g, i, open)
				return
			# Vor dem eigenen Wurf: Summe der Gründe = Unterschied der Hand.
			var rec = recs[p]
			var start: Array = rec.res[p]
			var sum: Array = Res.add(start, rec.booked())
			if sum != g.players[p].res:
				bad.append("Partie %d Zug %d Platz %d: %s statt %s" % [n, d.turn, p, sum, g.players[p].res])
			for e in rec.ledger:
				seen[e.why] = int(seen.get(e.why, 0)) + 1
			var b: Dictionary = rec.board(g)
			if not b.is_empty():
				shown[0] += 1
				var total := Res.empty()
				for e in b.me.reasons:
					for r in 5:
						total[r] += int(e.plus[r]) - int(e.minus[r])
					if e.why == "other" or int(e.hidden) > 0:
						bad.append("unerklärter Rest: %s" % str(e))
				if total != b.me.diff:
					bad.append("zusammengefasste Gründe %s statt %s" % [total, b.me.diff])
				for o in b.others:
					if not open and not o.res.is_empty():
						bad.append("verdeckte Rohstoffe von Platz %d verraten" % o.player)
					if open and Res.total(o.res) != int(o.cards):
						bad.append("Kartenzahl von Platz %d" % o.player)
			if not open:
				for q in 4:
					if q != p and rec.res[q].slice(1) != [0, 0, 0, 0]:
						bad.append("Merkliste kennt fremde Rohstoffe")
			# Speichern und Laden (über JSON, wie im Spielstand) ändert nichts.
			var back = Recap.new()
			if not back.from_dict(JSON.parse_string(JSON.stringify(rec.to_dict())), g, p, open) or back.board(g) != b:
				bad.append("nach dem Laden anders")
			var prev: int = g.prev_in_turn(p)
			recs[prev].begin(g, prev, open)
		g.event.connect(on_event)
		var me := Bot.new(50 + n)
		for i in 6000:
			if g.phase == Game.Phase.GAME_OVER:
				break
			me.step(g)
		g.event.disconnect(on_event)
	eq(bad.slice(0, 3), [], "Gründe passen immer zur Hand (%d Abweichungen)" % bad.size())
	check(shown[0] > 500, "viele Tafeln geprüft (%d)" % shown[0])
	for why in ["yield", "stolen", "raid", "discard", "monopoly", "trade"]:
		check(int(seen.get(why, 0)) > 0, "Grund kam vor: %s (%s)" % [why, seen])


## „Seit deinem Zug“: einzelne Ereignisse, Reihenfolge, Titel, Zurücknehmen, kaputte Daten.
func test_recap_board() -> void:
	var Recap = load("res://scripts/game/recap.gd")
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5, 0)
	for p in g.players:
		p.res = [2, 2, 2, 2, 2]
	var rec = Recap.new()
	rec.begin(g, 0, true)
	eq(rec.board(g), {}, "nichts passiert: keine Tafel")
	g.players[1].res[0] += 3
	eq(rec.board(g), {}, "nur fremde Rohstoffe: keine Tafel")
	rec.note("built", {"player": 1, "kind": "road", "edge": 0}, g)
	rec.note("undo", {"player": 1, "kind": "road"}, g)
	eq(rec.board(g), {}, "zurückgenommene Straße zählt nicht")
	# Zwei Würfe derselben Zahl werden eine Zeile, eine andere Zahl eine eigene.
	for roll in [[3, 5], [4, 4], [1, 4]]:
		g.last_roll = roll
		g.players[0].res[3] += 1
		rec.note("produced", {"gains": [[0, 0, 0, 1, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0]]}, g)
	g.players[0].res[4] -= 1
	rec.note("stolen", {"player": 3, "victim": 0, "count": 1, "cards": [4]}, g)
	rec.note("ability", {"player": 3, "id": "privateer", "gained": Res.empty(), "paid": Res.empty()}, g)
	rec.note("trade_done", {"from": 2, "to": 0, "give": [0, 1, 0, 0, 0], "want": [1, 0, 0, 0, 0]}, g)
	g.players[0].res = Res.add(g.players[0].res, [-1, 1, 0, 0, 0])
	rec.note("dev_played", {"player": 2, "type": "guard"}, g)
	g.largest_army_holder = 3
	var b: Dictionary = rec.board(g)
	eq(b.me.reasons.map(func(e): return [e.why, e.who if e.why != "yield" else e.sum]),
		[["raid", 3], ["trade", 2], ["yield", 8], ["yield", 5]], "Gründe: Verlust zuerst, Würfe nach Zahl")
	eq(b.me.reasons[2].plus, [0, 0, 0, 2, 0], "gleiche Zahl zusammengefasst")
	eq(b.me.diff, [-1, 1, 0, 3, -1], "Bilanz")
	eq(b.others.map(func(r): return int(r.player)), [3, 2], "Siegpunkte und Titel zuerst")
	eq([b.others[0].vp, b.others[0].won], [2, ["army"]], "Titel bei Platz 3")
	# Unerklärtes (verpasste Ereignisse) erscheint als „Sonstiges“, damit die Summe stimmt.
	g.players[0].res[2] += 2
	eq(rec.board(g).me.reasons[-3].why, "other", "Rest als Sonstiges")
	# Verdeckt: fremder Diebstahl ohne Kartenart, fremde Entwicklungskarte nur als Anzahl.
	var hid = Recap.new()
	hid.begin(g, 0, false)
	hid.note("stolen", {"player": 1, "victim": 2, "count": 1, "cards": [3]}, g)
	hid.note("dev_bought", {"player": 1}, g)
	eq(hid.ledger, [], "fremder Diebstahl steht nicht in der eigenen Bilanz")
	eq(hid.board(g).others[0].res, [], "verdeckt: keine Rohstoffarten")
	for d in [null, {}, {"res": 3}, {"res": [[1]], "vp": [1]}, rec.to_dict().merged({"ledger": [{"why": "x"}]}, true),
			rec.to_dict().merged({"acts": [[9, "road", 1]]}, true)]:
		check(not Recap.new().from_dict(d, g, 0, true), "kaputte Merkliste wird verworfen: %s" % str(d).left(40))


## QA2 S3–S4: Computer mit Volksnamen in der Leiste, klare Ziffern in der Titelschrift.
func test_qa2_readability() -> void:
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5)
	for p in g.players:
		p.player_name = "Computer"
	g.players[0].player_name = "Anna"
	var names: Array[String] = []
	for p in g.players:
		names.append(str(Hud.tile_name(p, Hud.TILE.x - 78, 15).text))
	eq(names[0], "Anna", "Mensch: eigener Name")
	for i in range(1, 4):
		check(names[i].contains(g.players[i].people_name()), "Computer zeigt sein Volk: " + names[i])
		check(names[i] != "Computer", "nicht nur „Computer“")
	var font: Font = UiThemeScript.font_title()
	for p in g.players:
		var tn: Dictionary = Hud.tile_name(p, Hud.TILE.x - 78, 15)
		check(font.get_string_size(tn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tn.px).x <= Hud.TILE.x - 78, "Name passt auf die Tafel: " + tn.text)
		check(int(tn.px) >= 13, "Name nicht kleiner als 13 px: " + tn.text)
	# Titelschrift Cinzel (Kartentisch): eigene Ziffern und Umlaute; ẞ und Pfeile kommen aus dem Rückfall.
	var title_file: Font = load(UiThemeScript.FONT_TITLE_PATH)
	for d in "0123456789ÄÖÜäöüß":
		check(title_file.has_char(d.unicode_at(0)), "Titelschrift hat " + d)
	check(UiThemeScript.font_bold().has_char("→".unicode_at(0)), "Rückfall hat den Pfeil")
	check(font.get_string_size("1").x > 0.0, "1 wird gezeichnet")


## Low-Poly-Kartenbilder und Porträts: alle vorhanden, mit Mipmaps (klein ohne Flimmern), Karten nutzen sie.
## K-09: Kartenansicht der Entwicklungskarten: groß, blätterbar, Text unverändert, ausspielen nur wenn erlaubt.
func test_dev_cards_view() -> void:
	var V = load("res://scripts/ui/dev_cards_view.gd")
	var v = V.new()
	var cards := [{"type": "victory_point", "turn": 1}, {"type": "monopoly", "turn": 5}, {"type": "guard", "turn": 2}]
	v.setup(cards, 5, ["guard"])
	eq(v.count(), 3, "alle Karten in der Ansicht")
	eq(v.current().type, "guard", "beginnt bei einer spielbaren Karte")
	eq(v._text.text, Res.DEV_TEXTS["guard"], "Text der Karte unverändert")
	eq(v._name.text, Res.DEV_NAMES["guard"], "Name der Karte")
	var got := []
	v.confirmed.connect(func(t): got.append(t))
	# Deckkraft der Teile, die zu „ausspielen“ gehören (Tastenbild und Text).
	var play_alpha := func() -> Array:
		return v._keys.get_children().filter(func(c): return c.has_meta("cmd") and c.get_meta("cmd") == &"accept").map(
			func(c): return snappedf(c.modulate.a, 0.01))
	eq(play_alpha.call(), [1.0, 1.0], "spielbar: „ausspielen“ voll sichtbar")
	v.handle(&"accept")
	eq(got, ["guard"], "A spielt die gezeigte Karte aus")
	v.handle(&"right")
	eq(v.current().type, "monopoly", "Rechts blättert weiter")
	check(v.current().fresh and not v.can_play(v.index()), "neu gekauft: nicht spielbar")
	check(v._status.text != "", "Grund steht unter der Karte")
	v.handle(&"accept")
	eq(got.size(), 1, "nicht spielbar: A tut nichts")
	v.handle(&"right")
	eq(v.current().type, "victory_point", "Siegpunkt am Ende")
	eq(play_alpha.call(), [snappedf(UiThemeScript.KEY_IDLE_ALPHA, 0.01), snappedf(UiThemeScript.KEY_IDLE_ALPHA, 0.01)], "Siegpunkt: „ausspielen“ bleibt stehen, aber blass")
	v.handle(&"right")
	eq(v.current().type, "victory_point", "am Ende bleibt es stehen")
	var gone := [0]
	v.cancelled.connect(func(): gone[0] += 1)
	v.handle(&"back")
	eq(gone[0], 1, "B schließt")
	v.setup(cards, 5, ["guard"], "diesen Zug schon eine Karte ausgespielt")
	check(not v.can_play(v.index()), "schon gespielt: keine Karte spielbar")
	# Tippen/Klicken neben die Ansicht schließt sie (Apple-Tastatur ohne Esc, Touch): man steckt nie fest.
	root.add_child(v)
	v.position = Vector2(100, 100)
	v.size = v.get_combined_minimum_size()
	var vx: Transform2D = v.get_global_transform_with_canvas()
	var outside: Vector2 = vx * Vector2(-30, -30)
	eq(v.hover(outside), &"back", "Klick neben die Kartenansicht: zurück")
	v.cancellable = false
	eq(v.hover(outside), &"", "nicht abbrechbar: Klick daneben tut nichts")
	v.free()


func test_card_images() -> void:
	var GC = load("res://scripts/ui/game_card.gd")
	for r in Res.COUNT:
		# Rohstoffe haben keine Kartenbilder mehr: überall die gestochene Münze (test_one_coin_source).
		for old in ["res_", "coin_"]:
			check(not ResourceLoader.exists("res://assets/cards/%s%s.webp" % [old, Res.KEYS[r]]), "altes Bild %s%s entfernt" % [old, Res.KEYS[r]])
	for d in ["guard", "road_building", "discovery", "monopoly", "victory_point"]:
		check(GC.texture("dev_" + d) != null, "Entwicklungskarte %s" % d)
		check(Res.DEV_NAMES.has(d), "Kartenart %s gibt es im Spiel" % d)
	check(GC.texture("back") != null, "Rückseite")
	for id in P4:
		var a: Texture2D = load("res://scripts/ui/medallion.gd").avatar(id)
		check(a != null and a.get_image().has_mipmaps(), "Porträt %s mit Mipmaps" % id)
	var c = GC.dev_card("guard", 2, false, Vector2(40, 56))
	check(c.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "Karten zeichnen mit Mipmaps")
	c.free()


## Rohstoffe offen: Leiste je Spieler neben der Tafel, feste Größe, Aufleuchten nur bei Änderung.
func test_open_resources() -> void:
	var RS = load("res://scripts/ui/res_strip.gd")
	var strip = RS.new()
	strip.set_counts([2, 0, 1, 0, 3])
	check(not strip.flashing(0), "erstes Setzen leuchtet nicht")
	var sz: Vector2 = strip.size
	strip.set_counts([2, 1, 1, 0, 3])
	check(strip.flashing(1) and not strip.flashing(0), "nur der geänderte Rohstoff leuchtet")
	strip.set_counts([12, 10, 11, 10, 13])
	eq(strip.size, sz, "Leiste ändert ihre Größe nicht (auch bei zweistelligen Zahlen)")
	strip.free()
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", "standard"), P4, 5)
	var hud = Hud.new()
	root.add_child(hud)
	if hud._players_row == null:
		hud._ready()
	g.players[2].res = [1, 0, 4, 0, 2]
	hud.update_players(g)
	eq(hud._res_strips.size(), 4, "eine Rohstoffleiste je Spieler")
	eq(hud._res_strips[2].counts, [1, 0, 4, 0, 2], "Leiste zeigt die Rohstoffe")
	var t: Rect2 = hud.player_rect(2)
	var a: Vector2 = hud.res_anchor(2, 0)
	check(a.x > t.end.x and a.y > t.position.y and a.y < t.end.y, "Leiste rechts neben der Tafel")
	var pos: Vector2 = hud._res_strips[1].position
	g.active = 1
	hud.update_players(g)
	check(hud._res_strips[1].position.x > pos.x, "Leiste wandert mit der Tafel am Zug")
	hud.you = 2
	hud.update_players(g)
	check(hud._players_row.get_child(2).get_node_or_null("Du") != null, "Du-Schild am eigenen Platz")
	check(hud._players_row.get_child(1).get_node_or_null("Du") == null, "kein Du-Schild bei anderen")
	check(hud.find_child("Wuerfelspalte", true, false) == null, "keine Würfelzahl-Spalte (gestrichen, Mattis 16.12.)")
	hud.show_hand(g, 2)
	eq(hud._hand_owner.get_child_count(), 1, "Hand mit Medaillon")
	eq(hud._hand_name.text, g.players[2].short_name(), "Name der Hand ganz, nicht gekürzt")
	check(hud._hand_plate.visible and hud._hand_plate.position.y < hud._hand_panel.position.y, "Namensschild auf der oberen Kante der Hand")
	hud.free()
	var hidden = Hud.new()
	hidden.open_res = false
	root.add_child(hidden)
	if hidden._players_row == null:
		hidden._ready()
	hidden.update_players(g)
	eq(hidden._res_strips.size(), 0, "Option aus: klassisch verdeckt")
	eq(hidden.res_anchor(0, 0), hidden.player_anchor(0), "Ziel dann der Kartenrücken")
	hidden.free()


func test_hint_text() -> void:
	var t := "Stick/Kreuz: Platz wählen · A: setzen · B: zurück · LB/RB: Zoom · +: Pause"
	eq(ControllerType.hint_text("xbox", t), "Stick/Kreuz: Platz wählen · A: setzen · B: zurück · LB/RB: Zoom · Menü: Pause", "Xbox")
	eq(ControllerType.hint_text("keyboard", t), "Pfeiltasten: Platz wählen · Enter: setzen · Esc: zurück · Q/E: Zoom · Tab: Pause", "Tastatur")
	eq(ControllerType.hint_text("pro", t), "Stick/Kreuz: Platz wählen · A: setzen · B: zurück · L/R: Zoom · +: Pause", "Pro Controller: Bestätigen = A")
	eq(ControllerType.hint_text("playstation", "A: annehmen · B: ablehnen"), "Kreuz: annehmen · Kreis: ablehnen", "PlayStation")
	eq(ControllerType.hint_text("joycon_r", "A drücken (nur der Controller von Waldläufer)"), "Rechts drücken (nur der Controller von Waldläufer)", "Joy-Con quer: Lage")
	eq(ControllerType.hint_text("pro", "z. B. +3 von jedem Rohstoff"), "z. B. +3 von jedem Rohstoff", "Fließtext bleibt")
	eq(ControllerType.hint_text("keyboard", "Die Würfel schweben – drücke A. Dann z. B. bauen."), "Die Würfel schweben – drücke Enter. Dann z. B. bauen.", "Satzende und z. B.")
	eq(ControllerType.hint_text("pro", "+ oder B: weiter · X / F8: Testhilfen"), "+ oder B: weiter · Y / F8: Testhilfen", "Pro: + und X")
	# Englisch: Der Artikel „A“ ist keine Taste, solange der deutsche Text keine nennt.
	var before := TranslationServer.get_locale()
	load("res://scripts/core/i18n.gd").apply("en")
	eq(ControllerType.hint_text("keyboard", "Eine Stadt ersetzt eine eigene Siedlung."),
		"A city replaces one of your settlements.", "englischer Artikel bleibt")
	eq(ControllerType.hint_text("keyboard", "A: Würfeln"), "Enter: Roll", "Taste wird auch auf Englisch ersetzt")
	TranslationServer.set_locale(before)

	# Tastenbilder statt Text: Zerlegung der Grundschreibweise in Tasten und Wörter.
	var pairs: Array = ControllerType.hint_pairs(t)
	eq(pairs.size(), 5, "fünf Hinweise")
	eq(pairs[0].keys, [&"move"], "Stick/Kreuz -> Steuerkreuz-Bild")
	eq(pairs[1].keys, [&"accept"], "A -> Bestätigen")
	eq(pairs[1].text, "Setzen", "Wort ohne Taste, beginnt groß wie auf Knöpfen")
	eq(pairs[3].keys, [&"zoom"], "LB/RB -> Zoom")
	eq(pairs[4].keys, [&"start"], "+ -> Start")
	eq(ControllerType.hint_pairs("+ oder B: weiter · X / F8: Testhilfen")[1].keys, [&"x", &"F8"], "mehrere Tasten")
	# Schnelltasten LT/RT (Tastatur H/N): Tastenbild je Gerät.
	eq(ControllerType.hint_pairs("LT: Handeln · RT: zu „Zug beenden“")[0].keys, [&"lt"], "LT als Taste erkannt")
	eq(ControllerType.hint_pairs("LT: Handeln · RT: zu „Zug beenden“")[1].keys, [&"rt"], "RT als Taste erkannt")
	eq(ControllerType.button_text("keyboard", &"lt"), "H", "Tastatur: H = Handeln")
	eq(ControllerType.button_text("keyboard", &"rt"), "N", "Tastatur: N = Zug beenden")
	eq(ControllerType.button_text("playstation", &"rt"), "R2", "PlayStation: R2")
	eq(ControllerType.button_text("pro", &"lt"), "ZL", "Nintendo: ZL")
	eq(ControllerType.hint_text("xbox", "LT: Handeln"), "LT: Handeln", "Xbox: LT")
	var plain: Array = ControllerType.hint_pairs("Der Computer spielt … · +: Pause")
	check(plain[0].keys.is_empty() and plain[0].text == "Der Computer spielt …", "Text ohne Taste bleibt Text")
	var KH = load("res://scripts/ui/key_hints.gd")
	var row: HBoxContainer = KH.make("keyboard", "Hoch/Runter: wählen · A: bestätigen")
	var glyphs := 0
	for c in row.get_children():
		if c.get_script() == load("res://scripts/ui/button_glyph.gd"):
			glyphs += 1
			check(c.custom_minimum_size.x > 0.0, "Tastenbild hat eine Größe")
	eq(glyphs, 2, "zwei Tastenbilder in der Zeile")
	row.free()


## Hinweistafel der Anleitung (coach.gd): neben der Stelle, ganz im Bild, nie über belegten Flächen.
func test_coach_place() -> void:
	var Coach = load("res://scripts/ui/coach.gd")
	for screen in [Vector2(1280, 720), Vector2(1280, 800), Vector2(1720, 720), Vector2(1024, 576)]:
		for sz in [Vector2(348, 90), Vector2(444, 190)]:
			var hand := Rect2(12, screen.y - 126, 414, 92)
			for at in [Rect2(500, screen.y - 120, 85, 68), Rect2(screen.x - 130, screen.y - 120, 120, 68), hand, Rect2(10, 10, 236, 94), Rect2()]:
				var r := Rect2(Coach.choose_place(sz, at, [hand], [], screen), sz)
				check(Rect2(Vector2.ZERO, screen).encloses(r), "Tafel im Bild (%s, %s)" % [screen, at])
				check(not r.intersects(hand) and not (at.has_area() and r.intersects(at)), "Tafel verdeckt nichts (%s, %s)" % [screen, at])


## Mausbedienung mit echten Autoloads (Lobby-Beitritt, Menüklick, Bauplatzwahl) in eigenem Prozess.
func test_mouse_scene() -> void:
	var out: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/mouse_test.tscn"], out, true)
	var text := "\n".join(out)
	check(text.contains("MOUSE_TEST Ergebnis"), "Maus-Test lief durch")
	for line in text.split("\n"):
		if line.contains("FEHLER") or line.contains("SCRIPT ERROR"):
			check(false, "mouse_test: " + line.strip_edges())
	eq(code, 0, "mouse_test.tscn Exit-Code")


## Touch in eigenem Prozess (tests/touch_test.gd): Fingerereignisse über Input.parse_input_event, Geräteart Touch
## und Brett-Gesten.
func test_touch_scene() -> void:
	var out: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/touch_test.tscn"], out, true)
	var text := "\n".join(out)
	check(text.contains("TOUCH_TEST Ergebnis"), "Touch-Test lief durch")
	for line in text.split("\n"):
		if line.contains("FEHLER") or line.contains("SCRIPT ERROR"):
			check(false, "touch_test: " + line.strip_edges())
	eq(code, 0, "touch_test.tscn Exit-Code")


## Archipel ganz ohne Maus in eigenem Prozess: je eine Partie nur mit Controllern und nur mit der Tastatur,
## vom Hauptmenü bis zur Siegtafel (tests/archipel_input_test.gd, etwa 10 s je Lauf).
func test_archipel_input_scene() -> void:
	var out: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/archipel_input_test.tscn"], out, true)
	var text := "\n".join(out)
	check(text.contains("ARCHIPEL_INPUT_TEST Ergebnis"), "Archipel-Eingabetest lief durch")
	for line in text.split("\n"):
		if line.contains("FEHLER") or line.contains("SCRIPT ERROR"):
			check(false, "archipel_input_test: " + line.strip_edges())
	eq(code, 0, "archipel_input_test.tscn Exit-Code")


## Sofa-Mehrspieler (vier Menschen, Tastatur geteilt, zwei Controller) in eigenem Prozess: ganze Partien klassisch und
## Archipel, fremde Geräte bewirken nichts, Wappen vor den Tasten und Name im Angebot (tests/sofa_test.gd).
func test_sofa_scene() -> void:
	var out: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/sofa_test.tscn"], out, true)
	var text := "\n".join(out)
	check(text.contains("SOFA_TEST Ergebnis"), "Sofa-Test lief durch")
	for line in text.split("\n"):
		if line.contains("FEHLER") or line.contains("SCRIPT ERROR"):
			check(false, "sofa_test: " + line.strip_edges())
	eq(code, 0, "sofa_test.tscn Exit-Code")


## Controller getrennt und wieder verbunden, klassisch, Archipel und als Online-Gast, mitten in Handel, Abwurf und
## Angebot; neue Controller stören nicht (tests/controller_test.gd).
func test_controller_scene() -> void:
	var out: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/controller_test.tscn"], out, true)
	var text := "\n".join(out)
	check(text.contains("CONTROLLER_TEST Ergebnis"), "Controller-Test lief durch")
	for line in text.split("\n"):
		if line.contains("FEHLER") or line.contains("SCRIPT ERROR"):
			check(false, "controller_test: " + line.strip_edges())
	eq(code, 0, "controller_test.tscn Exit-Code")


## Feste Knöpfe (Regel von Mattis): tests/layout_test.tscn prüft alle Bildschirme auf 0 px Verschiebung bei
## Hover, Fokuswechsel und Textänderung.
func test_layout_scene() -> void:
	var out: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/layout_test.tscn"], out, true)
	var text := "\n".join(out)
	check(text.contains("LAYOUT_TEST Ergebnis"), "Layout-Test lief durch")
	for line in text.split("\n"):
		if line.contains("FEHLER") or line.contains("SCRIPT ERROR"):
			check(false, "layout_test: " + line.strip_edges())
	eq(code, 0, "layout_test.tscn Exit-Code")


# --- Spielstände ---------------------------------------------------------------------

## Speichern -> Laden ergibt in jeder Phase denselben Zustand; die geladene Partie spielt identisch weiter.
func test_save_roundtrip() -> void:
	for gi in 3:
		var g = Game.new()
		g.setup(cfg, P4.duplicate(), 700 + gi)
		g.begin_start_roll()
		# Namen gehören zum Spielstand (Menschen, Computer).
		g.players[0].player_name = "Anna"
		g.players[1].player_name = "Ben Ö"
		g.players[2].player_name = "Computer"
		var bot_a = Bot.new(gi)
		var phases := {}
		var mismatches := 0
		var steps := 0
		while g.phase != Game.Phase.GAME_OVER and steps < 6000:
			steps += 1
			phases[g.phase] = true
			if steps % 7 == 0:
				var d: Dictionary = SaveGame.decode(SaveGame.encode(SaveGame.to_dict(g)))
				var r: Dictionary = SaveGame.from_dict(d, cfg)
				if r.game == null:
					check(false, "Laden fehlgeschlagen: " + r.err)
					break
				if SaveGame.state_hash(r.game) != SaveGame.state_hash(g):
					mismatches += 1
				# Ab hier mit der geladenen Partie weiter (gleicher Zufall); die alte läuft zum Vergleich mit.
				var bot_b = Bot.new(0)
				bot_b.rng.state = bot_a.rng.state
				bot_b.rng.seed = bot_a.rng.seed
				bot_b.rng.state = bot_a.rng.state
				bot_b.traded_this_turn = bot_a.traded_this_turn
				bot_b.actions_this_turn = bot_a.actions_this_turn
				bot_b._turn_seen = bot_a._turn_seen
				var ra: Dictionary = _save_drive(bot_a, g)
				var rb: Dictionary = _save_drive(bot_b, r.game)
				if ra.ok != rb.ok or SaveGame.state_hash(g) != SaveGame.state_hash(r.game):
					mismatches += 1
				g = r.game
				bot_a = bot_b
				continue
			_save_drive(bot_a, g)
		eq(mismatches, 0, "Partie %d: Zustand nach Laden identisch" % gi)
		eq([g.players[0].player_name, g.players[1].player_name, g.players[2].player_name, g.players[3].player_name],
			["Anna", "Ben Ö", "Computer", ""], "Partie %d: Namen nach vielen Ladevorgängen erhalten" % gi)
		eq(g.phase, Game.Phase.GAME_OVER, "Partie %d: geladene Partie läuft bis zum Sieg" % gi)
		for ph in [Game.Phase.START_ROLL, Game.Phase.SETUP_SETTLEMENT, Game.Phase.SETUP_ROAD, Game.Phase.ROLL, Game.Phase.MAIN]:
			check(phases.has(ph), "Partie %d: Phase %d gesehen" % [gi, ph])
		check(conserved(g), "Partie %d: Erhaltung" % gi)
	# Gezielt: offene 7 (Abwurf), Sturm, Ziehen, Angebot, Gratis-Straßen, diese Runde gekaufte Karte.
	var g2 = fresh(31)
	give(g2, HL, arr(4, 4, 4, 4, 4))
	give(g2, BV, arr(5, 5, 0, 0, 0))
	g2.phase = Game.Phase.ROLL
	g2.roll(7)
	eq(g2.phase, Game.Phase.DISCARD, "Abwurf offen")
	_roundtrip(g2, "Abwurf")
	var g3 = fresh(32)
	give(g3, HL, arr(1, 0, 1, 1, 1))
	g3.phase = Game.Phase.MAIN
	g3.buy_dev()
	_roundtrip(g3, "gekaufte Karte")
	var r3: Dictionary = SaveGame.from_dict(SaveGame.to_dict(g3), cfg)
	eq(r3.game.players[HL].dev_cards, g3.players[HL].dev_cards, "Entwicklungskarte mit Kaufzug")
	eq(r3.game.playable_dev_types(HL), g3.playable_dev_types(HL), "diese Runde gekauft: nicht spielbar")
	g3.players[BV].res = arr(0, 0, 0, 0, 1)
	g3.bank[4] -= 1
	g3.propose_trade(BV, arr(1), arr(0, 0, 0, 0, 1))
	_roundtrip(g3, "offenes Angebot")
	# Kaputte Daten: kein Absturz, Fehlermeldung.
	var bad: Dictionary = SaveGame.to_dict(g3)
	bad.erase("phase")
	check(SaveGame.from_dict(bad, cfg).game == null, "unvollständiger Stand wird abgelehnt")
	var bad2: Dictionary = SaveGame.to_dict(g3)
	bad2.version = 99
	check(SaveGame.from_dict(bad2, cfg).game == null, "fremde Version wird abgelehnt")
	var bad3: Dictionary = SaveGame.to_dict(g3)
	bad3.board.terrains = ["forest"]
	check(SaveGame.from_dict(bad3, cfg).game == null, "kaputtes Brett wird abgelehnt")
	eq(SaveGame.decode("{ kaputt"), {}, "kaputter Text -> leer")
	# Ältere Spielstände ohne Namen laden (Name leer, der Spielbildschirm setzt dann „Spieler N“).
	var old: Dictionary = SaveGame.to_dict(g3)
	old.version = 1
	for pd in old.players:
		pd.erase("player_name")
	var ro: Dictionary = SaveGame.from_dict(old, cfg)
	if check(ro.game != null, "Spielstand ohne Namen ladbar"):
		eq(ro.game.players[0].player_name, "", "ohne Namen: leer")
		eq(ro.game.players[0].display_name(), ro.game.players[0].people_name(), "ohne Namen: Volksname")
	var badn: Dictionary = SaveGame.to_dict(g3)
	badn.players[0].player_name = 5
	check(SaveGame.from_dict(badn, cfg).game == null, "Name mit falschem Typ wird abgelehnt")


## Bildschirmtastatur: Steuerkreuz + A tippt, Großschreibung am Wortanfang, B löscht, Schnellauswahl, Fertig.
func test_name_entry() -> void:
	var PN = preload("res://scripts/core/player_names.gd")
	var old_path: String = PN.path
	PN.path = ""
	var e = preload("res://scripts/ui/name_entry.gd").new()
	e.setup("Name für Spieler 1", "", "Spieler 1")
	root.add_child(e)
	var got := []
	e.done.connect(func(n): got.append(n))
	var cancelled := [0]
	e.cancelled.connect(func(): cancelled[0] += 1)
	eq(e.text, "", "leer: Vorschlag angezeigt")
	# Zeile 3 (A S D …; davor Schnellauswahl, Ziffern, Q W E …): A, dann rechts zum S.
	e.row = 3
	e.col = 0
	e.handle(&"accept")
	e.handle(&"right")
	e.handle(&"accept")
	eq(e.text, "As", "erster Buchstabe groß, dann klein")
	e.handle(&"y")
	e.press("B")
	eq(e.text, "As B", "Leerzeichen, danach wieder groß")
	e.handle(&"back")
	eq(e.text, "As ", "B löscht ein Zeichen")
	for i in 20:
		e.press("X")
	eq(e.text.length(), PN.MAX_LEN, "höchstens %d Zeichen" % PN.MAX_LEN)
	e.handle(&"start")
	eq(got.size(), 1, "Start übernimmt")
	eq(str(got[0]), PN.clean(e.text), "Name bereinigt übergeben")
	# Schnellauswahl (Zeile 0): Vorschlag übernehmen.
	e.text = ""
	e.row = 0
	e.col = 0
	e.handle(&"accept")
	eq(str(got[-1]), "Spieler 1", "Schnellauswahl: Vorschlag")
	# Reserviert: „Computer“ wird abgelehnt.
	e.text = "Computer"
	e.finish()
	eq(got.size(), 2, "Computer als Name abgelehnt")
	e.text = ""
	e.handle(&"back")
	eq(cancelled[0], 1, "B auf leerem Feld bricht ab")
	e.free()
	PN.path = old_path


## Spielernamen: Bereinigung, Anzeige, Schnellauswahl.
func test_player_names() -> void:
	var PN = preload("res://scripts/core/player_names.gd")
	eq(PN.default_name(2), "Spieler 3", "Vorschlag")
	eq(PN.clean("  Anna   Lena  "), "Anna Lena", "Leerzeichen bereinigt")
	eq(PN.clean("Maximilianusius"), "Maximilianus", "höchstens 12 Zeichen")
	eq(PN.clean("computer"), "", "Computer ist reserviert")
	check(PN.is_default("Spieler 4") and not PN.is_default("Spielerin"), "Standardnamen erkannt")
	var g = fresh(5)
	var pl = g.players[0]
	eq(pl.display_name(), pl.people_name(), "ohne Namen: Volksname")
	pl.player_name = "Anna"
	eq(pl.display_name(), "Anna – %s" % pl.people_name(), "Name – Volk")
	eq(pl.short_name(), "Anna", "kurz: Name")
	pl.player_name = "Computer"
	eq(pl.short_name(), "Computer – %s" % pl.people_name(), "Computer heißen nach Volk")
	check(pl.is_computer(), "Computer erkannt")
	var old_path: String = PN.path
	PN.path = "user://test_spielernamen_%d.json" % OS.get_process_id()
	if FileAccess.file_exists(PN.path):
		SafeFile.delete(PN.path)
	PN.remember("Anna")
	PN.remember("Spieler 2")
	PN.remember("Ben")
	PN.remember("Anna")
	eq(PN.recent(), ["Anna", "Ben"], "Schnellauswahl: neueste zuerst, ohne Standardnamen, ohne Doppelte")
	for i in 10:
		PN.remember("N%d" % i)
	eq(PN.recent().size(), PN.MAX_RECENT, "Schnellauswahl begrenzt")
	var f := FileAccess.open(PN.path, FileAccess.WRITE)
	f.store_string("{ kaputt")
	f.close()
	eq(PN.recent(), ["N8", "N7", "N6", "N5", "N4", "N3"], "kaputte Datei: Sicherung (vorletzter Stand)")
	SafeFile.delete(PN.path)
	f = FileAccess.open(PN.path, FileAccess.WRITE)
	f.store_string("{ kaputt")
	f.close()
	eq(PN.recent(), [], "kaputte Datei ohne Sicherung: leere Schnellauswahl")
	SafeFile.delete(PN.path)
	PN.path = old_path


## Bot-Zug, im Startwurf würfelt der Aktive um die Reihenfolge.
func _save_drive(b, g) -> Dictionary:
	if g.phase == Game.Phase.START_ROLL:
		return g.roll_for_order()
	return b.step(g)


func _roundtrip(g, what: String) -> void:
	var r: Dictionary = SaveGame.from_dict(SaveGame.decode(SaveGame.encode(SaveGame.to_dict(g))), cfg)
	if check(r.game != null, "%s: ladbar" % what):
		eq(SaveGame.state_hash(r.game), SaveGame.state_hash(g), "%s: identisch" % what)
		eq(r.game.phase, g.phase, "%s: Phase" % what)
		eq(r.game.board.harbors.size(), g.board.harbors.size(), "%s: Häfen" % what)
		eq(r.game.valid_settlement_spots(g.active).size(), g.valid_settlement_spots(g.active).size(), "%s: Bauplätze" % what)
		for i in g.board.vertices.size():
			if r.game.board.vertices[i].harbor != g.board.vertices[i].harbor or r.game.board.vertices[i].neighbors != g.board.vertices[i].neighbors:
				check(false, "%s: Ecke %d gleich" % [what, i])
				break


## Plätze: atomar schreiben, Backup, nächster freier Platz, beschädigte Datei, Löschen.
func test_save_slots() -> void:
	var old: String = SaveSlots.dir
	TestSaves.isolate("test_saves_slots")
	eq(SaveSlots.next_free(), 1, "leer: Platz 1 frei")
	check(not SaveSlots.any(), "keine Stände")
	var g = fresh(40)
	var seats: Array = []
	for i in 4:
		seats.append({"device": i, "people": P4[i], "bot": i > 1})
	var data := {"meta": SaveSlots.make_meta(g, seats), "state": SaveGame.to_dict(g), "seats": seats, "options": {"board": "standard"}}
	eq(SaveSlots.write(1, data), "", "Platz 1 geschrieben")
	eq(SaveSlots.write(1, data), "", "Platz 1 überschrieben")
	check(FileAccess.file_exists(SaveSlots.path(1) + ".bak"), "Backup der letzten Version")
	check(not FileAccess.file_exists(SaveSlots.path(1) + ".tmp"), "keine Zwischendatei übrig")
	var info: Dictionary = SaveSlots.read(1)
	eq(info.status, "ok", "lesbar")
	eq(info.meta.players.size(), 4, "Karten-Daten: 4 Völker")
	eq(SaveGame.state_hash(SaveGame.from_dict(info.data.state, cfg).game), SaveGame.state_hash(g), "Platz 1 identisch")
	eq(SaveSlots.next_free(), 2, "nächster freier Platz 2")
	for s in [2, 3, 4]:
		SaveSlots.write(s, data)
	eq(SaveSlots.next_free(), 0, "alle belegt")
	var f := FileAccess.open(SaveSlots.path(3), FileAccess.WRITE)
	f.store_string("{kaputt")
	f.close()
	eq(SaveSlots.read(3).status, "broken", "kaputte Datei ohne Sicherung -> beschädigt")
	f = FileAccess.open(SaveSlots.path(2), FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": SaveSlots.FORMAT, "version": SaveGame.VERSION + 1, "payload": ""}))
	f.close()
	eq(SaveSlots.read(2).status, "newer", "neuere Spielversion -> eigene Meldung")
	check(SaveSlots.latest() in [1, 4], "Fortsetzen nimmt einen lesbaren Stand")
	SaveSlots.delete(3)
	eq(SaveSlots.read(3).status, "empty", "gelöscht")
	eq(SaveSlots.next_free(), 3, "gelöschter Platz wieder frei")
	TestSaves.clear(SaveSlots.dir)
	SaveSlots.dir = old


## Absturz beim Speichern: Kein Stand geht verloren, kein Platz gilt fälschlich als frei.
func test_save_recovery() -> void:
	var old: String = SaveSlots.dir
	TestSaves.isolate("test_saves_recovery")
	var g = fresh(41)
	var seats: Array = []
	for i in 4:
		seats.append({"device": i, "people": P4[i], "bot": false})
	var data := func(turn: int) -> Dictionary:
		g.turn_number = turn
		return {"meta": SaveSlots.make_meta(g, seats), "state": SaveGame.to_dict(g), "seats": seats, "options": {}}
	var turn_of := func(info: Dictionary) -> int: return int(info.data.get("state", {}).get("turn_number", -1))
	var p: String = SaveSlots.path(1)
	SaveSlots.write(1, data.call(10))
	SaveSlots.write(1, data.call(11))
	var good := FileAccess.get_file_as_string(p)
	eq(SaveSlots.read(1).recovered, false, "heile Datei: keine Sicherung nötig")
	# Datei abgeschnitten -> Sicherung.
	_write_text(p, good.left(good.length() / 2))
	var info: Dictionary = SaveSlots.read(1)
	eq([info.status, info.recovered, turn_of.call(info)], ["ok", true, 10], "abgeschnitten: Sicherung geladen")
	eq(SaveSlots.latest(), 1, "Sicherung zählt als ladbarer Stand")
	# Weiterspielen: Die kaputte Datei verdrängt die gute Sicherung nicht.
	eq(SaveSlots.write(1, data.call(12)), "", "nach der Wiederherstellung speicherbar")
	eq(turn_of.call(SaveSlots.read(1)), 12, "neuer Stand lesbar")
	_write_text(p, "")
	eq(turn_of.call(SaveSlots.read(1)), 10, "Sicherung blieb heil")
	# Leere (beschädigte) Datei wird beim nächsten Speichern beiseitegelegt, nicht gelöscht; die Sicherung bleibt.
	_write_text(p, "{ Müll")
	eq(SaveSlots.write(1, data.call(13)), "", "über beschädigter Datei speicherbar")
	eq(FileAccess.get_file_as_string(p + ".broken"), "{ Müll", "beschädigte Datei als .broken aufgehoben")
	eq(turn_of.call(SaveSlots.read(1)), 13, "neuer Stand nach beschädigter Datei")
	DirAccess.remove_absolute(p)
	eq(turn_of.call(SaveSlots.read(1)), 10, "Sicherung überlebt die beschädigte Datei")
	# Aus einer neueren Spielversion: nicht ladbar, beim Speichern ebenfalls beiseitegelegt statt zur Sicherung.
	var newer: Dictionary = JSON.parse_string(good)
	newer.version = SaveGame.VERSION + 1
	_write_text(p, JSON.stringify(newer))
	eq(SaveSlots.read(1).status, "newer", "neuere Version erkannt")
	eq(SaveSlots.write(1, data.call(14)), "", "über neuerer Version speicherbar")
	eq(SaveSlots.read(1).status, "ok", "neuer Stand ok")
	check(FileAccess.file_exists(p + ".broken") and FileAccess.get_file_as_string(p + ".broken").contains("\"version\""), "neuere Datei aufgehoben")
	DirAccess.remove_absolute(p)
	eq(turn_of.call(SaveSlots.read(1)), 10, "neuere Datei verdrängt die Sicherung nicht")
	SaveSlots.write(1, data.call(11))
	_write_text(p, "")
	# Absturz zwischen den Umbenennungen: .json fehlt, .tmp (neu) und .bak (alt) sind da.
	DirAccess.remove_absolute(p)
	_write_text(p + ".tmp", good)
	info = SaveSlots.read(1)
	eq([info.status, info.recovered, turn_of.call(info)], ["ok", false, 11], "Zwischendatei ist der neueste Stand")
	eq(SaveSlots.next_free(), 2, "Platz bleibt belegt")
	check(SaveSlots.any(), "Spiel laden bleibt im Menü")
	_write_text(p + ".tmp", good.left(50))
	info = SaveSlots.read(1)
	eq([info.status, info.recovered, turn_of.call(info)], ["ok", true, 10], "halbe Zwischendatei: Sicherung")
	eq(SaveSlots.next_free(), 2, "Platz bleibt auch mit Sicherung allein belegt")
	# Sicherung auch kaputt -> beschädigt, aber nicht frei.
	_write_text(p + ".bak", "{kaputt")
	eq(SaveSlots.read(1).status, "broken", "alles kaputt: beschädigt")
	SaveSlots.delete(1)
	eq(SaveSlots.read(1).status, "empty", "gelöscht: keine Sicherung taucht auf")
	# Absturz beim allerersten Speichern: Platz ist wirklich frei.
	_write_text(p + ".tmp", good.left(50))
	eq(SaveSlots.next_free(), 1, "nur halbe Zwischendatei: frei")
	DirAccess.remove_absolute(p + ".tmp")
	# Schreibfehler (hier: Zwischendatei nicht anlegbar) wird gemeldet, der alte Stand bleibt.
	SaveSlots.write(1, data.call(20))
	DirAccess.make_dir_absolute(p + ".tmp")
	check(SaveSlots.write(1, data.call(21)) != "", "Schreibfehler wird gemeldet")
	eq(turn_of.call(SaveSlots.read(1)), 20, "alter Stand nach Schreibfehler erhalten")
	DirAccess.remove_absolute(p + ".tmp")
	TestSaves.clear(SaveSlots.dir)
	SaveSlots.dir = old


## Eingefrorene Spielstände aller bisherigen Versionen: laden, Inhalt stimmt, Partie läuft bis zum Sieg.
## v1_ohne_namen = erster Stand mit Speichern (#58), v1 = 0.9 (dc1b8de), v2 = aktuelles Format.
func test_save_versions() -> void:
	var old: String = SaveSlots.dir
	TestSaves.isolate("test_saves_versions")
	DirAccess.make_dir_recursive_absolute(SaveSlots.dir)
	var frozen := {
		"v1_ohne_namen": {"names": ["", "", "", ""], "res": [[1, 0, 1, 0, 0], [1, 2, 2, 3, 0], [0, 3, 3, 2, 1], [1, 0, 1, 2, 0]], "vp": [5, 4, 3, 2]},
		"v1": {"names": ["Anna", "Computer", "Computer", "Computer"], "res": [[1, 2, 0, 0, 0], [1, 3, 0, 0, 0], [0, 3, 1, 1, 1], [1, 0, 0, 1, 2]], "vp": [5, 4, 3, 3]},
		"v2": {"names": ["Anna", "Computer", "Computer", "Computer"], "res": [[1, 2, 0, 0, 0], [1, 3, 0, 0, 0], [0, 3, 1, 1, 1], [1, 0, 0, 1, 2]], "vp": [5, 4, 3, 3]},
		"v3": {"names": ["Anna", "Computer", "Computer", "Computer"], "res": [[1, 2, 0, 0, 0], [1, 3, 0, 0, 0], [0, 3, 1, 1, 1], [1, 0, 0, 1, 2]], "vp": [5, 4, 3, 3]},
		"v4": {"names": ["Anna", "Computer", "Computer", "Computer"], "res": [[1, 2, 0, 0, 0], [1, 3, 0, 0, 0], [0, 3, 1, 1, 1], [1, 0, 0, 1, 2]], "vp": [5, 4, 3, 3]},
		"v5": {"names": ["Anna", "Computer", "Computer", "Computer"], "res": [[1, 2, 0, 0, 0], [1, 3, 0, 0, 0], [0, 3, 1, 1, 1], [1, 0, 0, 1, 2]], "vp": [5, 4, 3, 3]},
		"v6": {"names": ["Anna", "Computer", "Computer", "Computer"], "res": [[1, 2, 0, 0, 0], [1, 3, 0, 0, 0], [0, 3, 1, 1, 1], [1, 0, 0, 1, 2]], "vp": [5, 4, 3, 3]},
	}
	for name in frozen:
		_write_text(SaveSlots.path(1), FileAccess.get_file_as_string("res://tests/spielstaende/%s.json" % name))
		var info: Dictionary = SaveSlots.read(1)
		if not check(info.status == "ok", "%s: Platz lesbar (%s)" % [name, info.err]):
			continue
		eq(int(info.data.state.version), SaveGame.VERSION, "%s: auf aktuelle Version gebracht" % name)
		eq(info.data.seats.size(), 4, "%s: Plätze" % name)
		var r: Dictionary = SaveGame.from_dict(info.data.state, cfg)
		if not check(r.game != null, "%s: Partie ladbar (%s)" % [name, r.err]):
			continue
		var g = r.game
		eq(g.turn_number, 30, "%s: Zug" % name)
		eq(g.players.map(func(p): return p.player_name), frozen[name].names, "%s: Namen" % name)
		eq(g.players.map(func(p): return Array(p.res)), frozen[name].res, "%s: Rohstoffe" % name)
		eq(range(4).map(func(p): return g.total_vp(p)), frozen[name].vp, "%s: Siegpunkte" % name)
		var b = Bot.new(3)
		for i in 6000:
			if g.phase == Game.Phase.GAME_OVER:
				break
			b.step(g)
		eq(g.phase, Game.Phase.GAME_OVER, "%s: bis zum Sieg spielbar" % name)
	# Wächter: Ändern sich die gespeicherten Felder, muss VERSION steigen und ein neuer Stand eingefroren werden.
	var newest = JSON.parse_string(FileAccess.get_file_as_string("res://tests/spielstaende/v%d.json" % SaveGame.VERSION))
	if check(newest is Dictionary, "eingefrorener Stand für Version %d vorhanden" % SaveGame.VERSION):
		var want: Dictionary = SaveGame.decode(newest.payload).state
		# Einmal durch den Text: var_to_str sortiert die Schlüssel.
		var have: Dictionary = SaveGame.decode(SaveGame.encode(SaveGame.to_dict(fresh(1))))
		eq(have.keys(), want.keys(), "Spielfelder wie in Version %d (sonst siehe SaveGame.VERSION)" % SaveGame.VERSION)
		eq(have.players[0].keys(), want.players[0].keys(), "Spielerfelder wie in Version %d (sonst siehe SaveGame.VERSION)" % SaveGame.VERSION)
		eq(have.board.keys(), want.board.keys(), "Brettfelder wie in Version %d (sonst siehe SaveGame.VERSION)" % SaveGame.VERSION)
	TestSaves.clear(SaveSlots.dir)
	SaveSlots.dir = old


## Echte Dateien älterer Spielstände (tools/altstaende_erzeugen.gd im worktree des Commits vor #307 bzw. #339):
## klassisch auf allen Brettern mitten im Zug, beim Abwurf, Räuber, Klau und offenen Angebot, dazu Archipel.
## Alle laden mit Brett, Siegziel und Teilen der heutigen Regeln und lassen sich zu Ende spielen.
func test_save_old_builds() -> void:
	var old: String = SaveSlots.dir
	TestSaves.isolate("test_saves_alt")
	DirAccess.make_dir_recursive_absolute(SaveSlots.dir)
	var radius := {"standard": 2, "gross": 3, "riesig": 4}
	var goal := {"standard": 10, "gross": 15, "riesig": 20}
	var phases := {"laufend": Game.Phase.MAIN, "handel": Game.Phase.TRADE_PENDING, "abwurf": Game.Phase.DISCARD,
		"raeuber": Game.Phase.MOVE_STORM, "klau": Game.Phase.STEAL}
	var count := 0
	for build in ["vor307", "vor339"]:
		var base: String = "res://tests/fixtures/altstaende/" + build
		for f in DirAccess.get_files_at(base):
			if not f.ends_with(".json"):
				continue
			var name: String = "%s/%s" % [build, f.get_basename()]
			if f == "archipel.json":
				var doc = JSON.parse_string(FileAccess.get_file_as_string(base.path_join(f)))
				var ag = AGame.new()
				if not eq(ag.from_dict(AGame.load_config(), doc.state), "", name + ": Archipel ladbar"):
					continue
				var abot = ABot.new(3)
				for i in 20000:
					if ag.phase == AGame.Phase.GAME_OVER:
						break
					abot.step(ag)
				eq(ag.phase, AGame.Phase.GAME_OVER, name + ": Archipel bis zum Sieg spielbar")
				count += 1
				continue
			var board := f.get_basename().get_slice("_", 0)
			_write_text(SaveSlots.path(1), FileAccess.get_file_as_string(base.path_join(f)))
			var info: Dictionary = SaveSlots.read(1)
			if not check(info.status == "ok", "%s: lesbar (%s)" % [name, info.err]):
				continue
			eq(str(info.data.options.get("board", "")), board, name + ": Brettgröße in den Optionen")
			var bcfg: Dictionary = Game.load_config("res://data/balance.json", board)
			var r: Dictionary = SaveGame.from_dict(info.data.state, bcfg)
			if not check(r.game != null, "%s: ladbar (%s)" % [name, r.err]):
				continue
			var g = r.game
			count += 1
			eq(g.board.radius, radius[board], name + ": Brett")
			eq(int(g.cfg.win_points), goal[board], name + ": Siegziel")
			eq(g.phase, phases[f.get_basename().get_slice("_", 1)], name + ": Phase")
			# Teile: übrig + gebaut = Regel von heute (alte „Groß“-Stände hatten 15/5/4).
			var pieces: Dictionary = g.cfg.pieces
			for p in g.players:
				var built := [0, 0, 0]
				for v in g.buildings:
					if int(g.buildings[v].player) == p.index:
						built[1 if g.buildings[v].city else 0] += 1
				for e in g.roads:
					if int(g.roads[e]) == p.index:
						built[2] += 1
				eq([p.settlements_left + built[0], p.cities_left + built[1], p.roads_left + built[2]],
					[int(pieces.settlement), int(pieces.city), int(pieces.road)], "%s: Teile Spieler %d" % [name, p.index + 1])
			# Bank: Bank + Handkarten = Bank des Bretts von heute (bis 23.12.2026 überall 19 je Rohstoff).
			eq(Sim.check_invariants(g, int(g.cfg.bank_per_resource)), "", name + ": Bank")
			var b = Bot.new(3)
			for i in 30000:
				if g.phase == Game.Phase.GAME_OVER:
					break
				b.step(g)
			eq(g.phase, Game.Phase.GAME_OVER, name + ": bis zum Sieg spielbar")
	eq(count, 30, "alle Alt-Dateien geprüft")
	TestSaves.clear(SaveSlots.dir)
	SaveSlots.dir = old
	# Optionsdateien: vor #337 (Lautstärke linear) klingen die Regler nach dem Umrechnen gleich laut,
	# danach geschriebene (noch ohne Versionseintrag) bleiben, wie sie sind.
	eq(range(11).map(func(lv): return Settings.level_from_linear(lv)), [0, 3, 5, 7, 7, 8, 9, 9, 9, 10, 10], "alte Stufe -> gleich laut")
	for lv in range(1, 11):
		check(absf(Settings.volume_db(Settings.level_from_linear(lv)) - linear_to_db(lv / 10.0)) <= 1.6,
			"alte Stufe %d höchstens 1,6 dB anders" % lv)
	for c in [["vor337/settings", Settings.LINEAR_UNTIL - 60, [9, 7, 10]], ["vor337/settings_leise", Settings.LINEAR_UNTIL - 60, [3, 8, 0]],
			["vor339/settings", Settings.LINEAR_UNTIL + 60, [7, 3, 10]], ["vor339/settings_leise", Settings.LINEAR_UNTIL + 60, [1, 5, 0]]]:
		var cf := ConfigFile.new()
		eq(cf.load("res://tests/fixtures/altstaende/%s.cfg" % c[0]), OK, c[0] + ": lesbar")
		var raw := {}
		for key in Settings.DEFAULTS:
			if cf.has_section_key(Settings.SECTION, key):
				raw[key] = cf.get_value(Settings.SECTION, key)
		check(not raw.has("version"), c[0] + ": alte Datei ohne Versionseintrag")
		var s: Dictionary = Settings.sanitize(Settings.upgrade(raw, c[1]))
		eq([s.music, s.sfx, s.ambient], c[2], c[0] + ": Lautstärken")
		eq([s.board, s.ui_scale, s.bot_speed, s.welcomed], ["gross", 110, "fast", true] if not c[0].ends_with("leise") else ["standard", 100, "normal", false],
			c[0] + ": übrige Werte")
		eq(int(s.version), Settings.FILE_VERSION, c[0] + ": jetzt mit Versionseintrag")
	# Ganz über die Datei: einmal umgerechnet, gespeichert und wieder geladen bleibt es dabei.
	var tmp := "user://test_settings_alt_%d.cfg" % OS.get_process_id()
	var up: Dictionary = Settings.sanitize(Settings.upgrade({"music": 7, "sfx": 3, "ambient": 10}, Settings.LINEAR_UNTIL - 1))
	Settings.save_settings(up, tmp)
	eq([Settings.load_settings(tmp).music, Settings.load_settings(tmp).sfx], [9, 7], "umgerechnete Datei bleibt beim Laden gleich")
	DirAccess.remove_absolute(tmp)


## Umzug aus dem alten Speicherort: kopiert einmal, überschreibt und belebt hier nichts wieder.
func test_user_files() -> void:
	var UserFiles = preload("res://scripts/platform/user_files.gd")
	eq(OS.get_user_data_dir().get_file(), "Inselvoelker", "Speicherort ohne Umlaut")
	check(UserFiles.old_dir().ends_with("odot/app_userdata/Inselvölker"), "alter Ordner: " + UserFiles.old_dir())
	var base := "user://test_umzug_%d" % OS.get_process_id()
	var a := base + "/alt"
	var b := base + "/neu"
	eq(UserFiles.take_over(a, b), 0, "kein alter Ordner: nichts zu tun")
	DirAccess.make_dir_recursive_absolute(a + "/saves")
	DirAccess.make_dir_recursive_absolute(b + "/saves")
	_write_text(a + "/settings.cfg", "alt")
	_write_text(a + "/saves/slot_1.json", "alt1")
	_write_text(a + "/saves/slot_1.json.bak", "alt1bak")
	_write_text(a + "/saves/slot_2.json", "alt2")
	_write_text(b + "/saves/slot_2.json", "cloud")
	var text := func(f: String) -> String: return FileAccess.get_file_as_string(f) if FileAccess.file_exists(f) else "-"
	eq(UserFiles.take_over(a, b), 2, "Optionen und Platz 1 übernommen")
	eq([text.call(b + "/settings.cfg"), text.call(b + "/saves/slot_1.json"), text.call(b + "/saves/slot_1.json.bak")],
		["alt", "alt1", "alt1bak"], "Inhalt stimmt")
	eq(text.call(b + "/saves/slot_2.json"), "cloud", "vorhandener Stand bleibt")
	eq(text.call(a + "/saves/slot_1.json"), "alt1", "alte Datei bleibt liegen")
	DirAccess.remove_absolute(b + "/saves/slot_1.json")
	DirAccess.remove_absolute(b + "/saves/slot_1.json.bak")
	eq(UserFiles.take_over(a, b), 0, "zweiter Start kopiert nichts")
	eq(text.call(b + "/saves/slot_1.json"), "-", "hier gelöschter Stand kommt nicht zurück")
	# Alte Fassung danach noch einmal benutzt (Vermerk älter als die alte Datei): neuer Stand kommt nach.
	var marks := ConfigFile.new()
	marks.load(b + "/umzug.cfg")
	marks.set_value("kopiert", "saves/slot_1.json", 1000)
	marks.save(b + "/umzug.cfg")
	eq(UserFiles.take_over(a, b), 1, "später geänderte alte Datei wird nachgeholt")
	eq(text.call(b + "/saves/slot_1.json"), "alt1", "nachgeholter Stand")
	for f in ["/alt/settings.cfg", "/alt/saves/slot_1.json", "/alt/saves/slot_1.json.bak", "/alt/saves/slot_2.json", "/alt/saves", "/alt",
			"/neu/settings.cfg", "/neu/saves/slot_1.json", "/neu/saves/slot_1.json.bak", "/neu/saves/slot_2.json", "/neu/saves", "/neu/umzug.cfg", "/neu", ""]:
		DirAccess.remove_absolute(base + f)
	check(not DirAccess.dir_exists_absolute(base), "Testordner aufgeräumt")


## Optionen, Statistik, Erfolge, Namen: abgeschnitten, Zufallsbytes, leer, schreibgeschützt, Absturz zwischen den
## Umbenennungen, Datei einer älteren Version: Es gilt immer der letzte vollständige Stand, nie die Vorgabe.
func test_safe_file() -> void:
	var PS = load("res://scripts/core/player_stats.gd")
	var PN = load("res://scripts/core/player_names.gd")
	var dir := "user://test_safe_file_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(dir)
	var sp := dir + "/settings.cfg"
	var music := func(v: int) -> void:
		var s := Settings.defaults()
		s.music = v
		Settings.save_settings(s, sp)
	var loaded := func() -> int: return int(Settings.load_settings(sp).music)
	music.call(3)
	music.call(7)
	eq(loaded.call(), 7, "Optionen: neuester Stand")
	var good := FileAccess.get_file_as_string(sp)
	_write_text(sp, good.left(good.length() - 10))
	eq(loaded.call(), 3, "Optionen abgeschnitten: Sicherung")
	var junk := PackedByteArray()
	for i in 300:
		junk.append((i * 73 + 41) % 256)
	var f := FileAccess.open(sp, FileAccess.WRITE)
	f.store_buffer(junk)
	f.close()
	eq(loaded.call(), 3, "Optionen Zufallsbytes: Sicherung")
	_write_text(sp, "")
	eq(loaded.call(), 3, "Optionen leer: Sicherung")
	music.call(8)
	eq(loaded.call(), 8, "über kaputter Datei speicherbar")
	check(FileAccess.file_exists(sp + ".broken"), "kaputte Optionen beiseitegelegt")
	eq(int(SafeFile.text_of(sp + ".bak").contains("music=3")), 1, "Sicherung blieb die gute Fassung")
	# Absturz zwischen den Umbenennungen: Datei fehlt, .tmp ist der neueste Stand.
	music.call(9)
	DirAccess.rename_absolute(sp, sp + ".tmp")
	eq(loaded.call(), 9, "Absturz beim Umbenennen: Zwischendatei")
	music.call(4)
	eq(loaded.call(), 4, "nach Absturz speicherbar")
	# Schreibgeschützt (auch die Sicherung): Speichern klappt trotzdem.
	FileAccess.set_read_only_attribute(sp, true)
	FileAccess.set_read_only_attribute(sp + ".bak", true)
	music.call(5)
	music.call(6)
	eq(loaded.call(), 6, "schreibgeschützte Optionen überschrieben")
	# Ältere Version ohne Endmarke, ohne Sicherung: wird weiter gelesen.
	for suffix in ["", ".tmp", ".bak", ".broken"]:
		SafeFile.remove(sp + suffix)
	var cf := ConfigFile.new()
	var s := Settings.defaults()
	s.music = 2
	for key in s:
		cf.set_value(Settings.SECTION, key, s[key])
	cf.save(sp)
	eq(loaded.call(), 2, "Optionen einer älteren Version")
	music.call(1)
	eq(loaded.call(), 1, "über älterer Version gespeichert")
	# Statistik
	var old_ps: String = PS.path
	PS.path = dir + "/statistik.cfg"
	PS.reset()
	PS.record(["moewen"], "moewen", 30)
	PS.record(["moewen"], "", 30)
	_write_text(PS.path, "[moewen]\ngames=")
	PS.reset()
	eq(PS.of("moewen").games, 1, "Statistik kaputt: Sicherung")
	PS.path = old_ps
	PS.reset()
	# Erfolge
	var old_sl: String = SteamLayer.path
	SteamLayer.path = dir + "/achievements.cfg"
	SteamLayer.reset()
	SteamLayer.unlock("FIRST_CITY")
	SteamLayer.unlock("BIG_HARVEST")
	_write_text(SteamLayer.path, "[erf")
	SteamLayer.reset()
	check(SteamLayer.is_unlocked("FIRST_CITY"), "Erfolge kaputt: Sicherung")
	SteamLayer.unlock("HARBOR_2")
	SteamLayer.reset()
	check(SteamLayer.is_unlocked("FIRST_CITY") and SteamLayer.is_unlocked("HARBOR_2"), "Erfolge nach Wiederherstellung")
	SteamLayer.path = old_sl
	SteamLayer.reset()
	# Namen
	var old_pn: String = PN.path
	PN.path = dir + "/spielernamen.json"
	PN.remember("Anna")
	PN.remember("Bert")
	_write_text(PN.path, "{\"recent\": [\"Be")
	eq(PN.recent(), ["Anna"], "Namen kaputt: Sicherung")
	PN.path = old_pn
	for file in DirAccess.get_files_at(dir):
		SafeFile.remove(dir.path_join(file))
	DirAccess.remove_absolute(dir)


func _write_text(file: String, text: String) -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# --- Werte-Optimierer (Stufe 3) -------------------------------------------------

func test_balance_optimizer() -> void:
	var cfg := Game.load_config("res://data/balance.json", "standard")
	var base: Array = Opt.read_vector(cfg)
	eq(base.size(), Opt.PARAMS.size(), "ein Wert je Parameter")
	# Unveränderter Vektor = unveränderte Konfiguration
	eq(Opt.apply_vector(cfg, base).peoples, cfg.peoples, "Ausgangswerte ändern nichts")
	for i in Opt.PARAMS.size():
		var b: Array = Opt.bounds(base, i)
		check(b[0] <= base[i] and base[i] <= b[1], "Ausgangswert %s in der Spanne" % Opt.PARAMS[i][1])
		check(b[1] - b[0] <= 2, "Spanne höchstens ±1 (%s)" % Opt.PARAMS[i][1])
		check(b[0] >= 1 or Opt.PARAMS[i][1].ends_with("wood"), "keine Fähigkeit oder Stärke wird abgeschafft (%s)" % Opt.PARAMS[i][1])
	# Nachbarn bleiben in den Grenzen und ändern 1–2 Werte
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k in 50:
		var nb: Array = Opt.neighbor(base, base, rng)
		var d: int = Opt.change_size(base, nb)
		check(d >= 1 and d <= 2, "Nachbar ändert 1–2 Einheiten")
		for i in nb.size():
			var b: Array = Opt.bounds(base, i)
			check(nb[i] >= b[0] and nb[i] <= b[1], "Nachbar in den Grenzen")
	# Mit Schwerpunkt auf ein Volk betreffen die meisten Schritte dessen Werte
	var own := 0
	var steps := 0
	for k in 200:
		var nf: Array = Opt.neighbor(base, base, rng, "handelsliga")
		for i in nf.size():
			if nf[i] != base[i]:
				steps += 1
				if Opt.PARAMS[i][0] == "handelsliga":
					own += 1
	check(own > steps / 2, "Schwerpunkt Handelsliga: %d von %d Schritten" % [own, steps])
	# Ein geänderter Wert landet an der richtigen Stelle, balance.json bleibt unberührt
	var v2: Array = base.duplicate()
	var iw := -1
	for i in Opt.PARAMS.size():
		if Opt.PARAMS[i][0] == "waldlaeufer" and Opt.PARAMS[i][1] == "modifiers.bank_rate":
			iw = i
	v2[iw] = 3
	var c2: Dictionary = Opt.apply_vector(cfg, v2)
	eq(int(c2.peoples.waldlaeufer.modifiers.bank_rate), 3, "neue kleine Stärke gesetzt")
	check(not cfg.peoples.waldlaeufer.modifiers.has("bank_rate"), "Original-Konfiguration unverändert")
	var g = Game.new()
	g.setup(c2, Sim.PEOPLES.duplicate(), 1)
	eq(g.trade_rate(2, 0), 3, "Spiel nutzt den geänderten Wert")
	# Kennzahlen der Simulation und Zielfunktion
	var r: Dictionary = Sim.run_games(20, 5, false, "", {}, cfg)
	check(r.has("lead_changes") and r.lead_changes > 0.0, "Führungswechsel gezählt")
	for id in Sim.PEOPLES:
		check(r.ability_uses.has(id), "Fähigkeitseinsätze für %s gezählt" % id)
	var s: Dictionary = Opt.score(r, base, base, r.lead_changes)
	check(is_finite(s.total) and s.total >= 0.0, "Zielwert berechnet")
	eq(s.change, 0, "keine Änderung = 0 Änderungskosten")
	var s2: Dictionary = Opt.score(r, v2, base, r.lead_changes)
	check(s2.total > s.total, "Änderungen kosten im Zielwert")


## Stufen der Computergegner: Schwer gewinnt klar öfter als Leicht (kleine Simulation), Stufen kommen
## aus den Plätzen, unbekannte Stufen werden Mittel.
func test_bot_levels() -> void:
	var LevelSim = load("res://tests/level_sim.gd")
	var r: Dictionary = LevelSim.run(30, 3)
	eq(int(r.finished), 30, "alle Stufen-Partien enden mit Sieger")
	check(int(r.wins.hard) > int(r.wins.easy) * 2, "Schwer gewinnt klar öfter als Leicht (%s)" % str(r.wins))
	var bot = Bot.new(1)
	bot.set_levels_from_seats([{"bot": false}, {"bot": true, "level": "hard"}, {"bot": true, "level": "quatsch"}, {"bot": true}])
	eq(bot.levels, {1: "hard", 2: "medium", 3: "medium"}, "Stufen aus den Plätzen, sonst Mittel")
	eq(Bot.level_name("easy"), "Leicht", "Anzeigename Leicht")


## Nachdenken im Hintergrund (bot_thinker.gd): Dieselben Züge und derselbe Spielzustand wie bot.step direkt,
## über ganze Partien aller Stufen und auf dem sehr großen Brett.
func test_bot_thinker_same_moves() -> void:
	var Thinker = load("res://scripts/ai/bot_thinker.gd")
	for level in ["easy", "hard"]:
		var cfg: Dictionary = Game.load_config("res://data/balance.json", "riesig" if level == "hard" else "")
		var a = Game.new()
		var b = Game.new()
		var peoples := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
		a.setup(cfg, peoples, 4242)
		b.setup(cfg, peoples, 4242)
		var ba = Bot.new(9, Bot.load_weights())
		var bb = Bot.new(9, Bot.load_weights())
		ba.levels = {0: level, 1: level, 2: level, 3: level}
		bb.levels = ba.levels.duplicate()
		var ea: Array = []
		var eb: Array = []
		a.event.connect(func(k, _d): ea.append(k))
		b.event.connect(func(k, _d): eb.append(k))
		var th = Thinker.new()
		var steps := 0
		var same := true
		while a.phase != Game.Phase.GAME_OVER and steps < 3000 and same:
			steps += 1
			var ra: Dictionary = ba.step(a)
			th.start(bb, b)
			var rb: Dictionary = th.finish(b)
			same = ra.ok == rb.ok and a.snapshot() == b.snapshot() and ea == eb
		eq(b.phase, Game.Phase.GAME_OVER, "Partie mit Nachdenken im Hintergrund endet (%s)" % level)
		check(same, "Hintergrund-Bot spielt Schritt für Schritt gleich wie bot.step (%s, Schritt %d)" % [level, steps])
		# Ohne Verweis von außen muss der Denker samt Spielkopie freigegeben sein (kein Ring über ein Lambda).
		var gone: WeakRef = weakref(th)
		th = null
		check(gone.get_ref() == null, "Denker wird nach der Partie freigegeben (%s)" % level)


## Fairer Handel: Computer nehmen gute Angebote an, lehnen schlechte ab und sagen warum.
func test_bot_fair_trade() -> void:
	var g = fresh(16)
	var bot = Bot.new(5, Bot.load_weights())
	bot.levels = {1: "medium", 2: "medium", 3: "medium"}
	var reasons: Array = []
	g.event.connect(func(kind, d):
		if kind in ["trade_done", "trade_declined"]:
			reasons.append(str(d.get("reason", ""))))
	g.players[0].res = arr(1, 1, 1, 0, 1)
	g.players[1].res = arr(0, 0, 0, 1, 0)
	ok(g.propose_trade(1, arr(1, 1, 1, 0, 1), arr(0, 0, 0, 1, 0)), "großzügiges Angebot an den Computer")
	ok(bot.step(g), "Computer antwortet")
	eq(g.players[1].res, arr(1, 1, 1, 0, 1), "großzügiges Angebot angenommen")
	check(reasons.size() == 1 and reasons[0].begins_with("braucht "), "Begründung beim Annehmen: %s" % str(reasons))
	g.players[0].res = arr(1, 0, 0, 0, 0)
	g.players[1].res = arr(0, 4, 0, 0, 0)
	ok(g.propose_trade(1, arr(1), arr(0, 4, 0, 0, 0)), "1 gegen 4")
	ok(bot.step(g), "Computer antwortet auf 1 gegen 4")
	eq(g.players[1].res, arr(0, 4, 0, 0, 0), "1 gegen 4 abgelehnt")
	check(reasons.size() == 2 and reasons[1] != "", "Begründung beim Ablehnen: %s" % str(reasons))
	# Nie mehr Karten her als zurück (Mittel und Schwer), auch wenn alle übrig sind.
	g.players[1].res = arr(0, 9, 0, 0, 0)
	var need: Array = bot._missing(g.players[1].res, bot._target_cost(g, 1))
	var want_r := 0
	while need[want_r] == 0:
		want_r += 1
	var one := arr()
	one[want_r] = 1
	var offer := func(n: int) -> Dictionary:
		return {"from": 0, "to": 1, "give": one, "want": arr(0, n, 0, 0, 0)}
	for lv in ["medium", "hard"]:
		bot.levels[1] = lv
		check(bot.trade_verdict(g, 1, offer.call(1)).yes, "%s: 1:1 mit Gebrauchtem angenommen" % lv)
		check(not bot.trade_verdict(g, 1, offer.call(2)).yes, "%s: 2 für 1 abgelehnt" % lv)
	# Wer allein führt, bekommt 1:1 nichts mehr.
	for v in g.board.vertices.size():
		if g._distance_ok(v) and g.public_vp(0) < 6:
			g.buildings[v] = {"player": 0, "city": true}
	check(not bot.trade_verdict(g, 1, offer.call(1)).yes, "Führender: 1:1 abgelehnt")
	g.buildings.clear()
	# Nach zwei Absagen im Zug ist Schluss, im nächsten Zug wird wieder zugehört.
	for k in 3:
		g.players[0].res = arr(1, 1, 1, 1, 1)
		g.players[1].res = arr(0, 4, 0, 0, 0)
		ok(g.propose_trade(1, one, arr(0, 2 if k < 2 else 1, 0, 0, 0)), "Angebot %d" % k)
		ok(bot.step(g), "Antwort %d" % k)
	eq(reasons[-1], "handelt in diesem Zug nicht mehr", "nach zwei Absagen ist Schluss")
	g.turn_number += 1
	ok(g.propose_trade(1, one, arr(0, 1, 0, 0, 0)), "Angebot im nächsten Zug")
	ok(bot.step(g), "Antwort im nächsten Zug")
	check(reasons[-1].begins_with("braucht "), "im nächsten Zug wieder offen")


## Computer fragen gezielt: nur wer den Wunsch übrig hat und das Angebotene braucht, nie den Führenden,
## nach einer Absage eine Runde lang nicht wieder.
## Schwer zählt die Stärkste Wache als Ziel: fehlende Wächter, auch gegen einen Halter.
## Menschlichere Computer: Sturm nie aufs eigene Feld und dorthin, wo es etwas zu ziehen gibt; ein Bau
## zum Sieg geht auch bei Leicht immer vor; Schwer schätzt andere mit deren eigenen Planwerten.
func test_bot_feinschliff() -> void:
	var g = fresh(31)
	var bot = Bot.new(5)
	var v0 := vertex_where(g, func(x): return g._distance_ok(x))
	g.buildings[v0] = {"player": 0, "city": true}
	var v1 := vertex_where(g, func(x): return g._distance_ok(x) and g.board.vertices[x].hexes.size() == 3)
	g.buildings[v1] = {"player": 1, "city": true}
	give(g, 1, arr(1, 1, 0, 0, 0))
	var v2 := vertex_where(g, func(x): return g._distance_ok(x))
	g.buildings[v2] = {"player": 2, "city": true}  # Spieler 2 hat keine Karten
	g.active = 0
	g.phase = Game.Phase.MOVE_STORM
	for s in 10:
		bot.rng.seed = s
		var hi: int = bot._storm_target(g)
		eq(bot._storm_hits(g, hi, 0), 2, "Sturm: Feld mit Gegner, der Karten hat, ohne eigenes Gebäude (Seed %d)" % s)
	# Sieg geht vor Absicht-Fehlern (Leicht macht oft welche).
	for s in 20:
		var w = fresh(32)
		var vw := vertex_where(w, func(x): return w._distance_ok(x))
		w.buildings[vw] = {"player": 0, "city": false}
		for k in 8:
			w.players[0].dev_cards.append({"type": "victory_point", "turn": 0})
		give(w, 0, arr(0, 0, 0, 3, 4))
		var b = Bot.new(s)
		b.set_levels_from_seats([{"bot": true, "level": "easy"}, {"bot": true}, {"bot": true}, {"bot": true}])
		b.step(w)
		eq(w.phase, Game.Phase.GAME_OVER, "Leicht baut die Stadt zum Sieg (Seed %d)" % s)
	# Schwer schätzt einen Mitspieler mit dessen Planwerten und behält die eigenen.
	var h = fresh(33)
	var hb = Bot.new(1)
	hb.set_levels_from_seats([{"bot": true, "level": "hard"}, {"bot": true, "level": "hard"}, {"bot": true}, {"bot": true}])
	hb.plan.use_people(str(h.players[0].people_id))
	var other: Array = hb._goals(h, 1)
	eq(hb.plan._people.get_slice("@", 0), str(h.players[0].people_id), "eigene Planwerte bleiben eingestellt")
	hb.plan.use_people(str(h.players[1].people_id))
	var direct: Array = hb.plan.goals(h, 1, hb)
	eq(other.map(func(x): return x.score), direct.map(func(x): return x.score), "Ziele des Mitspielers mit seinen Werten")


func test_bot_planner_guard() -> void:
	var Planner = preload("res://scripts/ai/planner.gd")
	var g = fresh(24)
	eq(Planner.guards_missing(g, 0), 3, "anfangs fehlen 3")
	g.players[0].played_guards = 1
	g.players[0].dev_cards.append({"type": "guard", "turn": 0})
	eq(Planner.guards_missing(g, 0), 1, "gespielte und Handkarten zählen")
	g.players[1].played_guards = 3
	g.largest_army_holder = 1
	eq(Planner.guards_missing(g, 0), 2, "Halter muss übertroffen werden")
	eq(Planner.guards_missing(g, 1), 0, "Halter braucht keine")


func test_bot_targeted_offers() -> void:
	var offers := 0
	for gi in 6:
		var g = Game.new()
		g.setup(cfg, ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"], 900 + gi)
		var bot = Bot.new(gi, Bot.load_weights())
		bot.levels = {1: "medium", 2: "hard", 3: "easy"}
		var human = Bot.new(gi + 50, Bot.load_weights())
		var last := {}
		while g.phase != Game.Phase.GAME_OVER and g.turn_number < 300:
			if g.phase == Game.Phase.TRADE_PENDING and g.pending_trade.from != 0:
				var t: Dictionary = g.pending_trade
				offers += 1
				check(not bot._leads(g, t.to), "keine Anfrage an den Führenden")
				check(g.players[t.to].res[t.give.find(1)] < bot._target_cost(g, t.to)[t.give.find(1)], "Angebotenes wird gebraucht")
				if t.to == 0:
					check(g.turn_number - int(last.get(t.from, -100)) > 4, "nach der Absage eine Runde Ruhe")
					last[t.from] = g.turn_number
					g.respond_trade(false)
					continue
			if Bot.actor(g) == 0:
				human.step(g)
			else:
				bot.step(g)
	check(offers > 10, "Computer handeln noch (%d Anfragen)" % offers)


## Gegenvorschlag: Der Computer würde ihn selbst annehmen, der Mensch kann ihn bezahlen, nie unter 1:1.
func test_trade_counter() -> void:
	var TC = load("res://scripts/ai/trade_counter.gd")
	var found := 0
	for s in 40:
		var g = fresh(s)
		var bot = Bot.new(5, Bot.load_weights())
		bot.levels = {1: "easy", 2: "medium", 3: "hard"}
		g.players[0].res = arr(2, 2, 2, 0, 2)
		for q in [1, 2, 3]:
			g.players[q].res = arr(s % 2, 0, s % 3, 2, 0)
			var give := arr(0, 0, 1)
			var want := arr(0, 0, 0, 1)
			var rng_state: int = bot.rng.state
			var c: Dictionary = TC.find(g, bot, q, 0, give, want)
			eq(bot.rng.state, rng_state, "Suche ändert den Zufall der Partie nicht")
			if c.is_empty():
				continue
			found += 1
			check(g.can_afford(0, c.give) and g.can_afford(q, c.want), "Vorschlag bezahlbar: %s" % str(c))
			check(Res.total(c.give) >= Res.total(c.want) and Res.total(c.give) <= Res.total(give) + TC.MAX_EXTRA, "Vorschlag im Rahmen: %s" % str(c))
			check(c.give != give or c.want != want, "Vorschlag ist nicht das abgelehnte Angebot")
	check(found > 0, "Computer machen Gegenvorschläge (%d von 120)" % found)
	var g2 = fresh(3)
	g2.players[1].res = arr(0, 0, 0, 0, 0)
	eq(TC.find(g2, Bot.new(1), 1, 0, arr(1), arr(0, 0, 0, 1)), {}, "ohne die gewünschte Karte kein Vorschlag")


## Hauptmenü: „Testpartie“ nur beim Start aus dem Quellordner, nicht im exportierten Spiel.
func test_menu_release() -> void:
	var MM = load("res://scripts/ui/main_menu.gd")
	var ids := func() -> Array: return MM.items().map(func(it): return it.id)
	# Mattis 18.12.: Testpartie nur mit --dev, auch nicht mehr automatisch beim Start aus dem Quellordner.
	check(not ("test" in ids.call()), "ohne --dev: keine Testpartie (auch im Quellordner)")
	MM.force_dev = true
	check("test" in ids.call(), "mit --dev: Testpartie im Menü")
	MM.force_dev = false
	var rel: Array = ids.call()
	for gone in ["continue", "quick", "duo", "credits", "play"]:
		check(not (gone in rel), "Hauptmenü ohne „%s“" % gone)
	eq(rel.filter(func(i): return i != "load"), ["new", "online", "tutorial", "options", "quit"], "Hauptmenü: Neues Spiel, Online spielen, (Spiel laden,) Anleitung, Optionen | Spiel beenden (Aufbau ist die dritte Modus-Karte)")


## Browser (Web-Export): kein „Spiel beenden“, Optionen ohne Auflösung/VSync, Fenster/Vollbild, Hochformat.
## Unter Windows bleibt alles wie es ist.
func test_web_env() -> void:
	var MM = load("res://scripts/ui/main_menu.gd")
	var Web = load("res://scripts/platform/web_env.gd")
	var ids := func() -> Array: return MM.items().map(func(it): return it.id)
	check(not Web.is_web(), "Tests laufen nicht als Browser")
	# Einladungslink (T5): Code aus ?code=… nur mit gültigen Zeichen, sonst verworfen; am PC nie ein Code.
	var NC = load("res://scripts/net/net_code.gd")
	eq(NC.from_query("?code=K7P2QX"), "K7P2QX", "Einladungslink: Code aus der Adresse")
	eq(NC.from_query("?lang=de&code=k7p-2qx"), "K7P2QX", "Einladungslink: klein, mit Strich, nach anderem Wert")
	eq(NC.from_query("?CODE=K7P%2D2QX"), "K7P2QX", "Einladungslink: kodierter Strich")
	for bad in ["", "?", "?code=", "?code=K7P2Q", "?code=K7P2QXX", "?code=K0P2QX", "?code=K7P2Q<", "?code=K7P 2QX",
			"?codex=K7P2QX", "?code=<script>", "?code=K7P2QX%00"]:
		eq(NC.from_query(bad), "", "Einladungslink verworfen: „%s“" % bad)
	eq(Web.invite_code(), "", "am PC kein Einladungscode")
	# 3D-Auflösung am Handy: PC nie begrenzt, Handy auf höchstens 1600 × 900 Bildpunkte, nie unter die Hälfte.
	eq(Web.cap_3d(Vector2i(3840, 2160), false), 1.0, "PC im Browser: volle 3D-Auflösung")
	eq(Web.cap_3d(Vector2i(1280, 720), true), 1.0, "kleines Handybild: volle 3D-Auflösung")
	var cap: float = Web.cap_3d(Vector2i(2532, 1170), true)
	check(cap < 1.0 and absf(2532.0 * 1170.0 * cap * cap - float(Web.MAX_3D_PIXELS)) < 2000.0, "Handy 2532 × 1170: 3D auf 1600 × 900 Bildpunkte begrenzt (%.2f)" % cap)
	eq(Web.cap_3d(Vector2i(7680, 4320), true), Web.MIN_3D_SCALE, "nie unter die halbe Auflösung")
	var root_scale := root.scaling_3d_scale
	Settings.apply_3d_scale(root)
	eq(root.scaling_3d_scale, root_scale, "Windows: 3D-Auflösung unverändert")
	check("quit" in ids.call(), "Windows: „Spiel beenden“ im Menü")
	eq(Web.storage_note(), "", "Windows: kein Speicherhinweis")
	var o = OptionsList.new()
	o.save_path = ""
	o.setup(Settings.defaults())
	o._set_rows()
	var g0: int = o.rows.find("window_mode")
	eq(o.rows.slice(g0, g0 + OptionsList.GRAPHICS_ROWS.size()), OptionsList.GRAPHICS_ROWS, "Windows: alle Grafikzeilen")
	Web.force = 1
	check(Web.is_web(), "force = 1: Browser")
	check(not ("quit" in ids.call()), "Browser: kein „Spiel beenden“")
	check("options" in ids.call() and "online" in ids.call(), "Browser: Optionen und Online spielen bleiben")
	var m = MM.new()
	m.settings_path = ""
	get_root().add_child(m)
	if m._buttons.is_empty():
		m._ready()
	eq(m._rows.map(func(r): return r.size()).max(), 1, "Browser: keine Paarzeile, Optionen allein")
	eq(m._buttons[-1].id, "options", "Browser: Optionen ist der letzte Knopf")
	eq(m._buttons[-1].custom_minimum_size.x, MM.COLUMN_W, "Browser: Optionen so breit wie die anderen Knöpfe")
	check(not m._can_quit(), "Browser: Zurück im Hauptmenü fragt nicht nach dem Beenden")
	m._show_online()
	eq(m.page, "online", "Browser: Online spielen öffnet die Tafel")
	eq(m._widget.current().id, "back", "Browser: Online zeigt nur „Zurück“ mit der Meldung")
	check("Browser" in str(m._widget.current().hint), "Browser: klare Meldung statt stillem Rückfall")
	m._widget.handle(&"accept")
	eq(m.page, "main", "Browser: Zurück aus der Online-Tafel")
	Web.private_window = true
	check(Web.storage_note() != "", "Browser, privates Fenster: Hinweis")
	m.refresh_storage_note()
	eq(m._storage_note.text, Web.storage_note(), "Hinweis steht im Hauptmenü")
	Web.private_window = false
	m.free()
	var pm = load("res://scripts/ui/pause_menu.gd").new()
	get_root().add_child(pm)
	pm.show_main()
	check(not pm._widget._items.any(func(it): return str(it.id) == "exit"), "Browser: Pause ohne „Spiel beenden“")
	Web.force = -1
	pm.show_main()
	check(pm._widget._items.any(func(it): return str(it.id) == "exit"), "Windows: Pause mit „Spiel beenden“")
	Web.force = 1
	pm.free()
	o._set_rows()
	check(not ("resolution" in o.rows) and not ("vsync" in o.rows), "Browser: ohne Auflösung und VSync")
	check("window_mode" in o.rows and "quality" in o.rows, "Browser: Fenstermodus und Grafikstufe bleiben")
	o.values.window_mode = "window"
	o._index = o.rows.find("window_mode")
	eq(Settings.web_mode_seen(true), "fullscreen", "Browser meldet Vollbild")
	eq(Settings.web_mode_seen(false), "window", "Browser meldet Fenster (Esc)")
	o.free()
	Web.force = -1
	check(Web.portrait(Vector2(390, 844)), "Hochformat erkannt")
	check(not Web.portrait(Vector2(844, 390)) and not Web.portrait(Vector2(720, 720)), "Querformat und Quadrat: keine Tafel")
	var n = load("res://scripts/ui/rotate_notice.gd").new()
	get_root().add_child(n)
	check(not n.visible, "Tafel „Gerät drehen“ ist anfangs aus")
	n.set_shown(true)
	check(n.visible and n.get_node("Tafel").mouse_filter == Control.MOUSE_FILTER_STOP, "Tafel an und schluckt Zeiger")
	n.set_shown(false)
	check(not n.visible, "Tafel wieder aus")
	n.free()


## Die Seite des Web-Exports (Ladebild, Shader-Vorrat) hängt an festen Namen in Vorgabe, Seite und Spiel.
func test_web_shell() -> void:
	var shell := FileAccess.get_file_as_string("res://tools/web/shell.html")
	check(shell != "", "tools/web/shell.html vorhanden")
	for mark in ["$GODOT_CONFIG", "$GODOT_URL", "$GODOT_THREADS_ENABLED", "$GODOT_PROJECT_NAME", "$GODOT_HEAD_INCLUDE"]:
		check(mark in shell, "Seite enthält den Platzhalter %s" % mark)
	var start := FileAccess.get_file_as_string("res://tools/web/iv_start.js")
	var web := FileAccess.get_file_as_string("res://tools/web/iv_web.js")
	check("window.ivBereit" in start and "window.ivBereit" in web, "Seite wartet auf das erste Bild des Spiels")
	check("shader_vorrat.bin" in start and "KHR_parallel_shader_compile" in start, "Seite wärmt die Shader vor")
	var env := FileAccess.get_file_as_string("res://scripts/platform/web_env.gd")
	check("ivBereit" in env and "_web.bereit()" in env, "Spiel meldet das erste Bild")
	# Sicherheit (docs/security.md, Teil 2): Inhaltsrichtlinie ohne eingebettete Skripte/Stile und ohne eval.
	check("Content-Security-Policy" in shell and not ("'unsafe-inline'" in shell) and not ("'unsafe-eval'" in shell) and "'wasm-unsafe-eval'" in shell, "Seite hat eine strenge Inhaltsrichtlinie")
	check(not ("<style" in shell) and not (" style=" in shell), "Seite ohne eingebettete Stile")
	var inline := RegEx.create_from_string("<script(?![^>]*\\b(src=|type=\"application/json\"))[^>]*>")
	check(inline.search(shell) == null, "Seite ohne eingebettete Skripte")
	for f in ["iv_start.js", "iv_web.js", "iv_seite.css", "datenschutz.html", "seite_sichern.mjs"]:
		check(FileAccess.file_exists("res://tools/web/" + f), "Seitendatei %s vorhanden" % f)
	check("seite_sichern.mjs" in FileAccess.get_file_as_string("res://tools/export_web.sh"), "Export setzt Prüfsummen und prüft die Seite")
	check('href="datenschutz.html"' in shell, "Ladebild verweist auf den Datenschutz")
	for path in ["res://scripts/platform/web_env.gd", "res://scripts/platform/web_musik.gd"]:
		check(not ("JavaScriptBridge.eval" in FileAccess.get_file_as_string(path)), "%s führt kein JavaScript-Text aus" % path.get_file())
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	check('html/custom_html_shell="res://tools/web/shell.html"' in presets, "Vorgabe „Web“ nutzt die eigene Seite")
	check("variant/thread_support=false" in presets, "Web-Export bleibt bei einem Faden (läuft ohne besondere Kopfzeilen)")


func test_credits() -> void:
	check(CreditsView.version_text().begins_with("Version "), "Versionsnummer lesbar")
	check(not CreditsView.version_text().ends_with("0.0.0"), "Version in project.godot gesetzt")
	var texts: Array = CreditsView.all_texts()
	for needle in ["Kenney", "Godot", "SIL Open Font License", "Higgsfield"]:
		check(texts.any(func(t): return needle in t), "Abspann nennt %s" % needle)
	var c = CreditsView.new()
	var n := [0]
	c.closed.connect(func(): n[0] += 1)
	c.handle(&"down")
	eq(n[0], 0, "Runter blättert nur")
	c.handle(&"back")
	eq(n[0], 1, "B schließt den Abspann")
	c.free()


## Übersetzung: jeder Spielertext im Code hat einen englischen Eintrag, Vorlagen passen zusammen,
## zusammengesetzte Texte werden übersetzt, die Sprache lässt sich umschalten.
## Volkskarte (Mattis 22.12.2026): alles aus den Daten, Vor-/Nachteil aus dem Vergleich mit den Grundregeln.
func test_volk_card() -> void:
	var bal := VolkCard.balance()
	var arc := VolkCard.archipel_cfg()
	# Jeder Wert der Daten hat ein Bild: kommt ein neuer hinzu, fällt es hier auf (sonst fehlte er still auf der Karte).
	var classic_keys := ["bank_rate", "discard_more_than", "costs", "storm_yield_per_building", "harbor_via_road", "inland_settlement_extra"]
	var arc_keys := ["playstyle", "bank_rate", "post_yield", "upgrade_discount", "storm_proof", "prod_per_hex", "start_harbor", "range", "cargo", "terrain_bonus", "sealane_discount"]
	for id in bal.peoples:
		var p := Game.people_for(bal, id, 4)
		for k in p.get("modifiers", {}):
			check(k in classic_keys, "Volkskarte kennt den Wert %s (%s)" % [k, id])
		var c := VolkCard.classic(p, bal, id)
		eq(str(c.name), str(p.name), "Name aus balance.json")
		eq(c.color, Color(str(p.color)), "Farbe aus balance.json")
		eq(str(c.tile.name), str(p.ability.name), "Fähigkeit aus balance.json")
		eq(int(c.tile.cooldown), int(p.ability.cooldown), "Abklingzeit aus balance.json")
		check(c.rows.size() >= 2, "%s: mindestens zwei Punkte" % id)
		check(c.rows.any(func(r): return not r.good), "%s: klassisch auch ein Nachteil" % id)
		for r in c.rows:
			check(I18n.english(str(r.text)) != "", "übersetzt: %s" % r.text)
		for k in arc.peoples.get(id, {}):
			check(k in arc_keys, "Volkskarte kennt den Archipel-Wert %s (%s)" % [k, id])
		var a := VolkCard.archipel(p, arc.peoples[id], arc.rules, arc.monuments[id], id, 1)
		eq(str(a.style), str(arc.peoples[id].playstyle), "Archipel: eigener Volkssatz")
		eq(str(a.tile.kind), "monument", "Archipel: Kachel ist das Monument")
		eq(int(a.tile.levels), arc.monuments[id].stages.size(), "Monument-Stufen aus archipel.json")
		check(not a.rows.is_empty(), "%s: Archipel-Vorteile" % id)
		for r in a.rows:
			check(I18n.english(str(r.text)) != "", "übersetzt: %s" % r.text)
	# Vorzeichen aus dem Vergleich: billiger tauschen = Vorteil, teurer = Nachteil; alter Wert daneben.
	var liga := VolkCard.classic(Game.people_for(bal, "handelsliga", 4), bal, "handelsliga")
	var bank: Dictionary = liga.rows.filter(func(r): return r.text == "Bankhandel")[0]
	check(bank.good and bank.value == "3:1" and bank.was == "4:1", "Handelsliga: Bank 3:1 statt 4:1 ist ein Vorteil")
	var berg := VolkCard.classic(Game.people_for(bal, "bergvolk", 4), bal, "bergvolk")
	check(not berg.rows.filter(func(r): return r.text == "Bankhandel")[0].good, "Bergvolk: Bank 6:1 ist ein Nachteil")
	check(berg.rows[0].good, "Vorteile stehen vor den Nachteilen")
	# Anpassungen je Spielerzahl: Seefahrer zahlen zu dritt keinen Holzaufschlag (dann fehlt der Nachteil).
	var see3 := VolkCard.classic(Game.people_for(bal, "seefahrerbund", 3), bal, "seefahrerbund")
	check(not see3.rows.any(func(r): return r.text == "Siedlung abseits der Küste"), "Seefahrer zu dritt: kein Holzaufschlag")
	# Stufen der Fähigkeit (K-07): erscheinen, sobald die Daten sie nennen.
	var staged := Game.people_for(bal, "waldlaeufer", 4)
	staged.ability["levels"] = [{}, {}, {}]
	var st := VolkCard.classic(staged, bal, "waldlaeufer", 2, 2)
	check(int(st.tile.levels) == 3 and int(st.tile.level) == 2, "Stufen der Fähigkeit aus den Daten")
	# Zeichnen: Größe wächst mit der Schrift, schmale Karte (Lobby) bricht um statt abzuschneiden.
	var card := VolkCard.new()
	card.content = liga
	root.add_child(card)
	var normal := card.size
	UiThemeScript.text_scale = 1.3
	card.content = liga
	check(card.size.x > normal.x and card.size.y > normal.y, "130 %: Karte wächst mit")
	check(card.size.y <= 720.0 - 70.0, "130 %: passt mit Tastenhinweis in 720 px Höhe")
	UiThemeScript.text_scale = 1.0
	card.card_width = 280.0
	eq(card.size.x, 280.0, "schmale Karte")
	check(card._l.rows.all(func(h): return h >= VolkCard.ROW), "schmal: Zeilen brechen um statt abzuschneiden")
	card.free()
	# Im Spiel: gehört dem Gerät, das sie öffnete; dessen übrige Tasten ruhen, andere Geräte bleiben frei.
	var host := VolkCardHost.new()
	host.open(root, liga, 3, 0, "xbox")
	check(host.is_open() and host.card() != null, "Karte offen")
	check(host.handle(3, &"x"), "eigene Tasten ruhen")
	check(not host.handle(5, &"accept"), "andere Geräte bleiben frei")
	check(host.handle(3, &"volk") and not host.is_open(), "dieselbe Taste schließt")
	host.open(root, liga, InputRouterScript.KEYBOARD, 0, "keyboard", true)
	check(not host.handle(InputRouterScript.KEYBOARD, &"accept") and host.is_open(), "Maus: Tastatur spielt weiter")
	check(host.handle(InputRouterScript.KEYBOARD, &"back") and not host.is_open(), "Maus: Zurück schließt")


func test_i18n() -> void:
	var table: Dictionary = I18n.table()
	var found: Dictionary = I18nScan.scan()
	check(found.size() > 500, "Scanner findet die Spielertexte (%d)" % found.size())
	var missing: Array = []
	for s in found:
		if str(table.get(s, "")) == "":
			missing.append("%s (%s)" % [s, found[s]])
	eq(missing.slice(0, 5), [], "jeder Spielertext hat einen englischen Eintrag (%d fehlen; godot --headless -s res://tools/i18n_update.gd, dann die en-Spalte in locale/translations.csv füllen)" % missing.size())
	# Platzhalter: gleiche Anzahl und Reihenfolge in beiden Sprachen.
	var spec := RegEx.create_from_string("%[-+ 0]*\\d*(?:\\.\\d+)?([sdf])")
	var bad: Array = []
	for de in table:
		var a: Array = spec.search_all(de).map(func(m): return m.get_string(1))
		var b: Array = spec.search_all(table[de]).map(func(m): return m.get_string(1))
		if a != b:
			bad.append(de)
	eq(bad.slice(0, 5), [], "Platzhalter stimmen überein")
	eq(I18n.english("Zurück"), "Back", "einfacher Text")
	eq(I18n.english("Zug 3: Bergvolk"), "Turn 3: Highlanders", "Vorlage mit übersetztem Volk")
	eq(I18n.english("⯇ an ⯈"), "⯇ on ⯈", "Optionswert")
	eq(I18n.english("Ertrag: nichts"), "Yield: nothing", "Bruchstück plus Wort")
	eq(I18n.english("A: Würfeln · +: Pause"), "A: Roll · +: Pause", "Tastenzeile")
	eq(I18n.english("Spieler 2"), "Player 2", "Standardname")
	eq(I18n.english("Y: Name ändern  ·  B: zurück"), "Y: change name  ·  B: back", "Trenner mit doppeltem Leerraum")
	eq(I18n.english("Ertrag: Spieler 1 – Bergvolk: 1 Getreide, 2 Holz; Computer – Waldläufer: 1 Erz"),
		"Yield: Player 1 – Highlanders: 1 Grain, 2 Wood; Computer – Rangers: 1 Ore", "Ertragszeile im Protokoll")
	# Fertige Sätze, nicht nur Einträge: Vorzeichen bleibt, wie es ist, Verben passen zu Volksnamen in der Mehrzahl.
	for pair in [["2 Karten", "2 cards"], ["+2 SP", "+2 VP"], ["-1 Karten", "-1 cards"], ["Bergvolk gewinnt!", "Highlanders win!"],
			["Handelsliga gewinnt!", "Trade League wins!"], ["Anna – Bergvolk gewinnt!", "Anna – Highlanders wins!"],
			["Computer – Waldläufer würfelt 6 + 5 = 11.", "Computer – Rangers rolls 6 + 5 = 11."],
			["Waldläufer überlegt …", "Rangers are thinking …"], ["Seefahrerbund hat jetzt die Stärkste Wache (3).", "Seafarers now have the Strongest Guard (3)."],
			["Handel: Handelsliga gibt 1 Holz, Bergvolk gibt 1 Erz.", "Trade: Trade League gives 1 Wood, Highlanders give 1 Ore."]]:
		eq(I18n.english(pair[0]), pair[1], "fertiger Satz")
	for de in table:
		check(not "{" in str(table[de]) and not "|" in str(table[de]), "kein Platzhalter {…|…} im Text: %s" % de)
	for t in CreditsView.all_texts():
		check(I18n.english(t) != "", "Abspann übersetzt: %s" % t)
	# Umschalten: ein Label zeigt sofort die andere Sprache.

	var l := Label.new()
	l.text = "Optionen"
	get_root().add_child(l)
	I18n.apply("en")
	eq(l.tr(l.text), "Options", "Englisch aktiv")
	I18n.apply("de")
	eq(l.tr(l.text), "Optionen", "Deutsch aktiv")
	eq(I18n.resolve("auto") in ["de", "en"], true, "Systemsprache wird de oder en")
	l.free()
	TranslationServer.set_locale("de")


## Übersetzungstabelle roh gelesen (I18n.table() lässt leere Einträge stillschweigend weg): jede Zeile hat Englisch,
## jeder Schlüssel steht nur einmal, und Platzhalter (%s, %d, %%, {0}), BBCode-Marken, Zeilenumbrüche und Leerraum am
## Rand sind in beiden Sprachen gleich.
func test_i18n_table() -> void:
	var f := FileAccess.open(I18n.CSV_PATH, FileAccess.READ)
	check(f != null, "Tabelle lesbar")
	if f == null:
		return
	var header := f.get_csv_line()
	eq(Array(header), ["keys", "en"], "Spalten keys,en")
	var spec := RegEx.create_from_string("%(%|[-+ 0]*\\d*(?:\\.\\d+)?[sdfxXc])")
	var brace := RegEx.create_from_string("\\{\\d*\\}")
	var bb := RegEx.create_from_string("\\[/?[a-z_]+[^\\]]*\\]")
	var seen := {}
	var empty: Array = []
	var dup: Array = []
	var bad: Array = []
	var rows := 0
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() == 1 and row[0] == "":
			continue
		rows += 1
		var de: String = row[0]
		var en: String = row[1] if row.size() > 1 else ""
		if en.strip_edges() == "":
			empty.append(de)
		if seen.has(de):
			dup.append(de)
		seen[de] = true
		var why := ""
		var marks := func(rx: RegEx, s: String) -> Array: return rx.search_all(s).map(func(m): return m.get_string(0))
		if marks.call(spec, de) != marks.call(spec, en):
			why = "%-Platzhalter"
		elif marks.call(brace, de) != marks.call(brace, en):
			why = "{n}-Platzhalter"
		elif _sorted(marks.call(bb, de)) != _sorted(marks.call(bb, en)):
			why = "BBCode"
		elif de.count("\\n") != en.count("\\n"):
			why = "Zeilenumbrüche"
		elif en != "" and (de.begins_with(" ") != en.begins_with(" ") or de.ends_with(" ") != en.ends_with(" ")):
			why = "Leerraum am Rand"
		if why != "":
			bad.append("%s (%s)" % [de, why])
	check(rows > 500, "Tabelle hat Zeilen (%d)" % rows)
	eq(empty.slice(0, 5), [], "jede Zeile hat Englisch (%d leer)" % empty.size())
	eq(dup.slice(0, 5), [], "jeder Schlüssel einmal (%d doppelt)" % dup.size())
	eq(bad.slice(0, 5), [], "Platzhalter, Marken und Umbrüche gleich (%d Abweichungen)" % bad.size())
	# Einzahl der Archipel-Waren auf Englisch: „1 Plank“, „1 Brick“ (nicht „1 Board“, „1 Bricks“).
	var AG = load("res://scripts/archipel/a_game.gd")
	I18n.apply("en")
	var one: Array = [5, 6].map(func(i): return String(TranslationServer.translate(AG.one_name(i))))
	I18n.apply("de")
	eq(one, ["Plank", "Brick"], "englische Einzahl der Waren")
	eq(AG.one_name(6), "Ziegel", "deutsch bleibt „1 Ziegel“")
	# Verben nach Volksnamen in der Mehrzahl (Archipel nennt Völker ohne Spielernamen).
	for pair in [["Bergvolk erschließt 2 Felder.", "Highlanders claim 2 tiles."], ["Seefahrerbund gewinnt.", "Seafarers win."],
			["Waldläufer beendet den Zug.", "Rangers end the turn."]]:
		eq(I18n.english(pair[0]), pair[1], "fertiger Satz")


static func _sorted(a: Array) -> Array:
	var b := a.duplicate()
	b.sort()
	return b


## Siegmoment vorwärmen, solange das Brett noch nicht im Baum hängt (Laden einer Partie): kein Fehler
## „!is_inside_tree()“ (ein Fehler lässt den Test scheitern), die Funken starten erst im Baum.
func test_victory_stage_warm() -> void:
	var Stage = load("res://scripts/view/victory_stage.gd")
	var errors := _errlog.count
	var holder := Node3D.new()
	Stage.warm(holder, Vector3(0, -5, 0))
	eq(_errlog.count, errors, "Vorwärmen außerhalb des Baums meldet keinen Fehler")
	var parts := holder.get_children().filter(func(c): return c is CPUParticles3D)
	eq(parts.size(), 2, "Funken und Laternen werden vorgewärmt")
	check(parts.all(func(c): return not c.emitting), "außerhalb des Baums noch aus")
	# Hier läuft der Test vor dem ersten Bild, der Baum ist noch nicht aktiv: geprüft wird, dass die Funken sich beim
	# Eintritt in den Baum (ready) selbst einschalten.
	check(parts.all(func(c): return not c.ready.get_connections().is_empty()), "schalten sich beim Eintritt in den Baum ein")
	holder.free()


## Hinter der Siegtafel: ruhige, weite Aufsicht im Blickwinkel der Spielkamera, näher als das ganze Brett und zum
## Gebiet des Siegers gerückt; auf großen Karten nie so weit weg, dass die Insel des Siegers winzig wird.
func test_victory_wide_camera() -> void:
	var VFx = load("res://scripts/view/victory_fx.gd")
	var fit := {"position": Vector3(0, 17.0, 9.0), "target": Vector3.ZERO}
	var near := [Vector3(4, 0.2, 0), Vector3(6, 0.2, 2)]
	var cam: Dictionary = VFx.wide_camera(fit, Vector3(5, 0, 1), near)
	var dir: Vector3 = (cam.position - cam.target).normalized()
	check(dir.angle_to((fit.position - fit.target).normalized()) < 0.001, "Blickwinkel wie die Spielkamera")
	var d: float = cam.position.distance_to(cam.target)
	check(d < fit.position.distance_to(fit.target) and d > 8.0, "näher als das ganze Brett, aber weit (%.1f)" % d)
	check(cam.target.x > 2.0 and cam.target.x < 5.0 and is_equal_approx(cam.target.y, 0.0), "zum Gebiet des Siegers gerückt")
	var big := {"position": Vector3(0, 38.0, 20.0), "target": Vector3.ZERO}
	var far: Dictionary = VFx.wide_camera(big, Vector3(10, 0, 3), [], 1.0)
	check(far.position.distance_to(far.target) <= VFx.BOARD_NEAR + 0.001, "große Karte: höchstens BOARD_NEAR entfernt")
	check(far.target.is_equal_approx(Vector3(10, 0, 3)), "Archipel: genau aufs Monument")
	eq(VFx.wide_camera({}, Vector3.ZERO, []), {}, "ohne Spielkamera keine Fahrt")


## Statistik: Was es noch nicht gibt, bleibt leer; Völker ohne Partie treten zurück.
func test_stats_page_calm() -> void:
	var PS = load("res://scripts/core/player_stats.gd")
	var old_path: String = PS.path
	PS.path = ""
	PS.reset()
	PS.record(["bergvolk"], "bergvolk", 14)
	PS.record(["waldlaeufer"], "", 19)
	var view = load("res://scripts/ui/achievements_view.gd").new()
	var page: Control = view._stats_page()
	var grid: GridContainer = page.find_child("Tabelle", true, false)
	var row_of := func(people: String) -> Array:
		for r in range(1, grid.get_child_count() / 5):
			var who := grid.get_child(r * 5)
			if who.get_child(1).text == people:
				var out: Array = [is_equal_approx(who.modulate.a, 1.0)]
				for c in range(1, 5):
					out.append(grid.get_child(r * 5 + c).text)
				return out
		return []
	eq(row_of.call("Bergvolk"), [true, "1", "1", "100 %", "14 Runden"], "mit Sieg: alles da")
	eq(row_of.call("Waldläufer"), [true, "1", "0", "0 %", ""], "ohne Sieg: kein schnellster Sieg")
	eq(row_of.call("Seefahrerbund"), [false, "0", "", "", ""], "nie gespielt: blass, nur die 0")
	page.free()
	view.free()
	PS.reset()
	PS.path = old_path


## Abwerfen: Unter jeder Karte steht wie im Handel, was man hat und was bleibt; beim Wählen rückt nichts.
func test_discard_numbers() -> void:
	var picker = load("res://scripts/ui/res_picker.gd").new()
	root.add_child(picker)
	if picker._row == null:
		picker._ready()
	picker.from_hand = true
	picker.setup_counts("Wirf Karten ab", [12, 3, 0, 1, 2], 4, false)
	var cells := func() -> Array: return picker._row.get_children().filter(func(c): return not c.is_queued_for_deletion())
	var under := func() -> Array: return cells.call().map(func(c): return c.get_child(0).get_child(1).text)
	var widths := func() -> Array: return cells.call().map(func(c): return c.get_combined_minimum_size().x)
	eq(under.call(), ["12", "3", "0", "1", "2"], "ohne Auswahl: was man hat")
	eq(picker._need.text, "0 / 4", "wie viele noch fehlen, steht nur auf der Plakette")
	var before: Array = widths.call()
	picker.restore([2, 1, 0, 1, 0], 0)
	eq(under.call(), ["12 → 10", "3 → 2", "0", "1 → 0", "2"], "gewählt: vorher → nachher")
	eq(picker._need.text, "4 / 4", "Plakette zählt mit")
	eq(widths.call(), before, "Karten bleiben gleich breit")
	# Aus der Bank (Fund): Unter der Karte steht nur etwas, wenn die Bank weniger hat, als man nehmen darf.
	picker.from_hand = false
	picker.setup_counts("Fund: 2 Rohstoffe aus der Bank", [2, 1, 0, 2, 2], 2)
	eq(under.call(), ["", "0 / 1", "", "", ""], "Fund: nur der knappe Rohstoff nennt seine Grenze")
	before = widths.call()
	picker.restore([1, 1, 0, 0, 0], 0)
	eq(under.call(), ["", "1 / 1", "", "", ""], "Fund: gewählt steht auf der Karte")
	eq(widths.call(), before, "Fund: Karten bleiben gleich breit")
	picker.free()


## Siegtafel: Spalten ohne Punkte fehlen, die Summe bleibt immer.
func test_victory_empty_columns() -> void:
	var VB = load("res://scripts/ui/victory_board.gd")
	var g := Game.new()
	g.setup(Game.load_config("res://data/balance.json", ""), ["bergvolk", "waldlaeufer"], 3)
	var points := [{"settlements": 2, "cities": 0, "road": 0, "army": 2, "cards": 0, "total": 4},
		{"settlements": 0, "cities": 0, "road": 0, "army": 0, "cards": 1, "total": 1}]
	var b = VB.new()
	b.setup(g, 0, func(p): return points[p], {}, {"humans": [0]})
	eq(b.columns, ["Siedlungen", "Wache", "SP-Karten", "Summe"], "nur Spalten mit Punkten")
	eq(b.keys, ["settlements", "army", "cards", "total"], "Schlüssel passen zu den Spalten")
	eq(b._rows.map(func(r): return r.values), [[2, 2, 0, 4], [0, 0, 1, 1]], "Werte je Spieler")
	b.show_points(9.0)
	eq(b._rows.map(func(r): return r.labels.map(func(l): return l.text)), [["2", "2", "", "4"], ["", "", "1", "1"]],
		"ohne Punkte bleibt das Feld leer, auch nach dem Hochzählen")
	b.free()
	var none = VB.new()
	none.setup(g, 0, func(_p): return {"settlements": 0, "cities": 0, "road": 0, "army": 0, "cards": 0, "total": 0}, {}, {})
	eq(none.columns, ["Summe"], "ohne Punkte bleibt die Summe")
	none.free()


## Überschrift der Siegtafel: eigene bei Niederlage, mit fehlenden Punkten.
func test_victory_headline() -> void:
	var VB = load("res://scripts/ui/victory_board.gd")
	var g := Game.new()
	g.setup(Game.load_config("res://data/balance.json", ""), ["bergvolk", "waldlaeufer", "seefahrerbund"], 3)
	# Punkte allein über Siegpunktkarten: 9, 10 und 7.
	for i in 3:
		for k in [9, 10, 7][i]:
			g.players[i].dev_cards.append({"type": "victory_point", "turn": 0})
	var lost: Dictionary = VB.headline(g, 1, [0])
	check(lost.lost and lost.title == "Niederlage" and str(lost.text).ends_with("Dir fehlte 1 Punkt."), "Niederlage, 1 Punkt fehlt: %s" % lost.text)
	check(str(VB.headline(g, 1, [2]).text).ends_with("Dir fehlten 3 Punkte."), "3 Punkte fehlen")
	check("Am nächsten dran: %s" % g.players[0].display_name() in str(VB.headline(g, 1, [0, 2]).text), "mehrere Menschen: der beste wird genannt")
	var won: Dictionary = VB.headline(g, 1, [1])
	check(not won.lost and won.text == "", "Sieg: kein Untertitel, die Tabelle zeigt den Vorsprung")
	eq(VB.headline(g, 1, []).text, "", "nur Computer: kein Untertitel")
	g.players[1].player_name = "Computer"
	eq(VB.headline(g, 1, []).title, "%s gewinnt!" % g.players[1].people_name(), "Computer: nur das Volk")
	g.players[1].player_name = "Anna"
	eq(VB.headline(g, 1, [1]).title, "Anna – %s gewinnt!" % g.players[1].people_name(), "Mensch: Name und Volk")
	for t in [lost.title, lost.text, won.title]:
		check(I18n.english(t) not in ["", t], "übersetzt: %s" % t)


## Steam-Schicht ohne GodotSteam: nichts passiert nach außen; Erfolge werden aus Spielereignissen erkannt.
func test_achievements() -> void:
	SteamLayer.path = ""
	SteamLayer.reset()
	eq(SteamLayer.init(), Engine.has_singleton("Steam"), "ohne GodotSteam läuft das Spiel ohne Steam")
	SteamLayer.tick()
	var ids: Array = Achievements.ids()
	check(ids.size() >= 20, "mindestens 20 Erfolge (%d)" % ids.size())
	var uniq := {}
	for id in ids:
		uniq[id] = true
	eq(uniq.size(), ids.size(), "Kennungen eindeutig")
	var doc := FileAccess.get_file_as_string("res://docs/steam.md")
	for id in ids:
		check(("| %s |" % id) in doc, "docs/steam.md nennt %s" % id)
	for t in Achievements.all_texts():
		check(I18n.english(t) != "", "Erfolg übersetzt: %s" % t)
	var g := Game.new()
	g.setup(Game.load_config("res://data/balance.json", ""), ["bergvolk", "waldlaeufer", "seefahrerbund"], 3)
	var tr = Achievements.Tracker.new(g, func(i): return i == 0, {"board": "riesig"})
	g.event.emit("built", {"player": 1, "kind": "city", "vertex": 0})
	check(not SteamLayer.is_unlocked("FIRST_CITY"), "Computer schaltet nichts frei")
	g.event.emit("built", {"player": 0, "kind": "city", "vertex": 0})
	check(SteamLayer.is_unlocked("FIRST_CITY"), "erste Stadt")
	check(not SteamLayer.is_unlocked("ALL_CITIES"), "noch nicht alle Städte")
	g.event.emit("produced", {"gains": [[2, 2, 1, 0, 0], [5, 0, 0, 0, 0], [0, 0, 0, 0, 0]]})
	check(SteamLayer.is_unlocked("BIG_HARVEST"), "reiche Ernte")
	g.event.emit("bank_trade", {"player": 0, "give": 0, "rate": 3, "get": 1})
	check(not SteamLayer.is_unlocked("HARBOR_2"), "3:1 ist kein Rohstoffhafen")
	g.event.emit("bank_trade", {"player": 0, "give": 0, "rate": 2, "get": 1})
	check(SteamLayer.is_unlocked("HARBOR_2"), "2:1-Hafen")
	g.event.emit("longest_road", {"player": 0, "length": 10})
	check(SteamLayer.is_unlocked("LONGEST_ROAD") and SteamLayer.is_unlocked("ROAD_10"), "lange Straße")
	g.turn_number = 30
	g.event.emit("win", {"player": 0, "vp": 10})
	for id in ["FINISH_GAME", "FIRST_WIN", "WIN_BERGVOLK", "BIG_BOARD", "FAST_WIN"]:
		check(SteamLayer.is_unlocked(id), "Sieg schaltet %s frei" % id)
	check(not SteamLayer.is_unlocked("ALL_PEOPLES"), "noch nicht alle Völker")
	# Statistik je Volk: nur Menschen, schnellster Sieg bleibt der kleinste, übersteht das Neuladen.
	var PS = load("res://scripts/core/player_stats.gd")
	eq(PS.of("bergvolk"), {"games": 1, "wins": 1, "fastest": 10}, "Statistik: Sieg in Runde 10")
	eq(PS.of("waldlaeufer").games, 0, "Statistik: Computer zählen nicht")
	PS.path = "user://statistik_test.cfg"
	PS.reset()
	SafeFile.delete(PS.path)
	PS.record(["bergvolk", "waldlaeufer"], "waldlaeufer", 18)
	PS.record(["waldlaeufer"], "waldlaeufer", 14)
	PS.record(["waldlaeufer"], "bergvolk", 9)
	PS.reset()
	eq(PS.of("waldlaeufer"), {"games": 3, "wins": 2, "fastest": 14}, "Statistik nach Neuladen")
	eq(PS.of("bergvolk"), {"games": 1, "wins": 0, "fastest": 0}, "Statistik: Niederlage ohne schnellsten Sieg")
	SafeFile.delete(PS.path)
	PS.path = ""
	PS.reset()
	for id in ids:
		check(Achievements.icon(id) != null and Achievements.icon(id, true) != null, "Symbol für %s" % id)
	# Nach Testhilfen zählt nichts mehr.
	SteamLayer.reset()
	var g2 := Game.new()
	g2.setup(Game.load_config("res://data/balance.json", ""), ["waldlaeufer", "bergvolk", "seefahrerbund"], 4)
	var tr2 = Achievements.Tracker.new(g2, func(i): return i == 0)
	g2.event.emit("debug_give", {"player": 0, "gained": [3, 3, 3, 3, 3]})
	g2.event.emit("win", {"player": 0, "vp": 10})
	eq(SteamLayer.unlocked(), [], "Testhilfen: keine Erfolge")
	eq(PS.of("waldlaeufer").games, 0, "Testhilfen: keine Statistik")
	check(tr.unlocked_now.size() > 5 and tr2.tainted, "Beobachter merkt sich Freischaltungen und Testhilfen")
	SteamLayer.reset()


# --- Randfälle Rohstoffe und Bauen ------------------------------------------------

const YieldFxScript = preload("res://scripts/view/yield_fx.gd")
const TurnActionsScript = preload("res://scripts/game/turn_actions.gd")


## Jeder Erfolg über echte Spielzüge (gesteuerter Spielstand): löst genau einmal aus, zum richtigen Zeitpunkt,
## nicht für Computer, nicht nach Testhilfen, nicht durch Rückgängig, auch nach dem Laden nicht doppelt.
func test_achievements_play() -> void:
	SteamLayer.path = ""
	SteamLayer.reset()
	var old_hook: Callable = SteamLayer.on_unlock
	var toasts := {}
	SteamLayer.on_unlock = func(id: String): toasts[id] = int(toasts.get(id, 0)) + 1
	var me := func(i): return i == 0
	# Erste Stadt und alle Städte: rücknehmbar, also erst endgültig, wenn der Bau bleibt.
	var g = fresh(41)
	g.undo_enabled = true
	var tr = Achievements.Tracker.new(g, me)
	var v: int = vertex_where(g, func(x): return true)
	g.buildings[v] = {"player": 0, "city": false}
	g.players[0].cities_left = 1
	give(g, 0, arr(0, 0, 0, 2, 3))
	ok(g.build_city(v), "Stadt bauen")
	check(not SteamLayer.is_unlocked("FIRST_CITY"), "Stadtrecht wartet, solange der Bau rücknehmbar ist")
	ok(g.undo(), "Stadt zurücknehmen")
	ok(g.end_turn(), "Zug beenden")
	check(not SteamLayer.is_unlocked("FIRST_CITY") and not SteamLayer.is_unlocked("ALL_CITIES"), "zurückgenommene Stadt zählt nicht")
	g = fresh(41)
	g.undo_enabled = true
	tr = Achievements.Tracker.new(g, me)
	g.buildings[v] = {"player": 0, "city": false}
	g.players[0].cities_left = 1
	give(g, 0, arr(0, 0, 0, 2, 3))
	ok(g.build_city(v), "Stadt bauen")
	ok(g.end_turn(), "Zug beenden")
	check(SteamLayer.is_unlocked("FIRST_CITY") and SteamLayer.is_unlocked("ALL_CITIES"), "Stadtrecht und Städtebund nach dem Zug")
	eq([toasts.get("FIRST_CITY"), toasts.get("ALL_CITIES")], [1, 1], "je genau eine Meldung")
	# Gespeichert und geladen: eine weitere Stadt meldet nichts mehr.
	var loaded: Dictionary = SaveGame.from_dict(SaveGame.to_dict(g), cfg)
	if check(loaded.game != null, "Spielstand lädt"):
		var gl = loaded.game
		var tl = Achievements.Tracker.new(gl, me)
		gl.active = 0
		gl.phase = Game.Phase.MAIN
		var v2: int = vertex_where(gl, func(x): return not gl.buildings.has(x) and gl.board.vertices[x].neighbors.all(func(n): return not gl.buildings.has(n)))
		gl.buildings[v2] = {"player": 0, "city": false}
		gl.players[0].cities_left = 2
		give(gl, 0, arr(0, 0, 0, 2, 3))
		ok(gl.build_city(v2), "Stadt nach dem Laden")
		gl._emit("turn", {})
		eq(toasts.get("FIRST_CITY"), 1, "nach dem Laden keine zweite Meldung")
		eq(tl.unlocked_now, [], "nach dem Laden nichts neu")
	# Rohstoffhafen 2:1 (rücknehmbar wie das Bauen).
	g = fresh(42)
	g.undo_enabled = true
	tr = Achievements.Tracker.new(g, me)
	var h := -1
	for i in g.board.harbors.size():
		if int(g.board.harbors[i].rate) == 2:
			h = i
			break
	if check(h >= 0, "Brett hat einen 2:1-Hafen"):
		var r: int = int(g.board.harbors[h].resource)
		g.buildings[g.board.harbors[h].vertices[0]] = {"player": 0, "city": false}
		var two := Res.empty()
		two[r] = 4
		give(g, 0, two)
		ok(g.bank_trade(r, (r + 1) % Res.COUNT), "2:1 tauschen")
		ok(g.undo(), "Tausch zurücknehmen")
		g._emit("turn", {})
		check(not SteamLayer.is_unlocked("HARBOR_2"), "zurückgenommener Tausch zählt nicht")
		ok(g.bank_trade(r, (r + 1) % Res.COUNT), "2:1 tauschen")
		ok(g.end_turn(), "Zug beenden")
		check(SteamLayer.is_unlocked("HARBOR_2"), "Hafenmeister")
	# Handelsweg: Titel mit 9 Straßen, dann die 10. Straße ohne Titelwechsel.
	g = fresh(43)
	g.undo_enabled = true
	tr = Achievements.Tracker.new(g, me)
	var path := find_path(g, 10)
	if check(not path.is_empty(), "Pfad aus 10 Kanten"):
		g.buildings[path.vertices[0]] = {"player": 0, "city": false}
		for i in 9:
			g.roads[path.edges[i]] = 0
		g._update_longest_road()
		check(SteamLayer.is_unlocked("LONGEST_ROAD") and not SteamLayer.is_unlocked("ROAD_10"), "Längster Handelsweg mit 9 Straßen")
		give(g, 0, arr(1, 1))
		ok(g.build_road(path.edges[9]), "10. Straße")
		ok(g.end_turn(), "Zug beenden")
		check(SteamLayer.is_unlocked("ROAD_10"), "Endlose Wege auch ohne Titelwechsel")
	# Würfeln: Reiche Ernte (3 Städte an einem Feld) und Sturm (7), Computer zählt nicht.
	g = fresh(44)
	tr = Achievements.Tracker.new(g, me)
	var hi: int = producing_hex(g)
	var hv: Array = g.board.hexes[hi].vertices
	for k in [0, 2, 4]:
		g.buildings[hv[k]] = {"player": 0, "city": true}
	g.phase = Game.Phase.ROLL
	ok(g.roll(int(g.board.hexes[hi].number)), "Zahl würfeln")
	check(SteamLayer.is_unlocked("BIG_HARVEST"), "Reiche Ernte")
	g = fresh(45)
	tr = Achievements.Tracker.new(g, me)
	g.active = 1
	g.phase = Game.Phase.ROLL
	ok(g.roll(7), "Computer würfelt 7")
	ok(g.move_storm(g.valid_storm_hexes()[0]), "Computer versetzt den Sturm")
	check(not SteamLayer.is_unlocked("STORM"), "Sturm des Computers zählt nicht")
	g = fresh(45)
	tr = Achievements.Tracker.new(g, me)
	g.phase = Game.Phase.ROLL
	ok(g.roll(7), "7 würfeln")
	ok(g.move_storm(g.valid_storm_hexes()[0]), "Sturm versetzen")
	check(SteamLayer.is_unlocked("STORM"), "Sturmrufer")
	# Wächter, Monopol, Fähigkeit, Handel mit Mitspielern.
	g = fresh(46)
	tr = Achievements.Tracker.new(g, me)
	g.players[0].played_guards = 2
	g.players[0].dev_cards.append({"type": "guard", "turn": -1})
	ok(g.play_dev("guard"), "dritter Wächter")
	check(SteamLayer.is_unlocked("LARGEST_ARMY"), "Starke Wache")
	g = fresh(47)
	tr = Achievements.Tracker.new(g, me)
	give(g, 1, arr(3))
	give(g, 2, arr(1))
	g.players[0].dev_cards.append({"type": "monopoly", "turn": -1})
	ok(g.play_dev("monopoly", {"res": 0}), "Monopol auf 4 Holz")
	check(not SteamLayer.is_unlocked("MONOPOLY_BIG"), "4 Rohstoffe reichen nicht")
	g = fresh(47)
	tr = Achievements.Tracker.new(g, me)
	give(g, 1, arr(3))
	give(g, 3, arr(2))
	g.players[0].dev_cards.append({"type": "monopoly", "turn": -1})
	ok(g.play_dev("monopoly", {"res": 0}), "Monopol auf 5 Holz")
	check(SteamLayer.is_unlocked("MONOPOLY_BIG"), "Marktschreier")
	g = fresh(48)
	tr = Achievements.Tracker.new(g, me)
	g.players[HL].ability_charge = 5
	give(g, 0, arr(0, 1))
	ok(g.use_ability({"give": 1, "get": 3}), "Markttag")
	check(SteamLayer.is_unlocked("ABILITY"), "Volksgeist")
	g = fresh(49)
	tr = Achievements.Tracker.new(g, me)
	g.active = 1
	give(g, 1, arr(1))
	give(g, 0, arr(0, 1))
	ok(g.propose_trade(0, arr(1), arr(0, 1)), "Computer bietet an")
	ok(g.respond_trade(true), "Mensch nimmt an")
	check(SteamLayer.is_unlocked("TRADE_PLAYERS"), "Handschlag auch als Empfänger")
	# Sieg: genau einmal, mit Volk, sehr großem Brett und Blitzsieg; Online-Gast zählt nur den eigenen Platz.
	var win_game := func(peoples: Array, human: Callable, opts: Dictionary, turn: int) -> Array:
		var gw = fresh(50, peoples)
		gw.cfg = gw.cfg.duplicate(true)
		gw.cfg["win_points"] = 2
		# Vorgabe des Bretts (sonst die des geladenen Bretts): Sieg-Erfolge nur ab dieser Vorgabe.
		gw.cfg["win_points_board"] = int(opts.get("goal_board", 2))
		gw.turn_number = turn
		var tw = Achievements.Tracker.new(gw, human, opts)
		var vw: int = vertex_where(gw, func(x): return true)
		gw.buildings[vw] = {"player": 0, "city": false}
		give(gw, 0, arr(0, 0, 0, 2, 5))
		ok(gw.build_city(vw), "Stadt zum Sieg")
		return [gw, tw]
	SteamLayer.reset()
	toasts.clear()
	var bot_only: Array = win_game.call(P4, func(_i): return false, {}, 1)
	eq(bot_only[0].winner, 0, "Partie entschieden")
	eq(SteamLayer.unlocked(), [], "nur Computer: keine Erfolge")
	var guest: Array = win_game.call(P4, func(i): return i == 1, {}, 1)
	eq(SteamLayer.unlocked(), ["FINISH_GAME"], "Gast auf Platz 2: nur die beendete Partie, nicht der Sieg des Hosts")
	SteamLayer.reset()
	toasts.clear()
	var test_game: Array = win_game.call(P4, me, {"test": true}, 1)
	eq(SteamLayer.unlocked(), [], "Testpartie zählt nicht")
	check(test_game[1].tainted, "Testpartie gilt als Testhilfe")
	# Ziel unter der Vorgabe des Bretts (Mattis 23.12.2026): Partie beendet zählt, Sieg-Erfolge nicht.
	var short: Array = win_game.call(["seefahrerbund", "handelsliga", "bergvolk"], me, {"board": "riesig", "goal_board": 3}, 3)
	eq(short[0].winner, 0, "Sieg mit kleinerem Ziel")
	var got_short: Array = SteamLayer.unlocked().duplicate()
	got_short.sort()
	eq(got_short, ["FINISH_GAME", "FIRST_CITY"], "Ziel unter der Vorgabe: keine Sieg-Erfolge")
	check(not Achievements.Wins.full_goal({"win_points": 9, "win_points_board": 10}), "9 von 10: zu wenig")
	check(Achievements.Wins.full_goal({"win_points": 12, "win_points_board": 10}), "höheres Ziel zählt")
	for pair in [["standard", 10], ["gross", 15], ["riesig", 20]]:
		eq(int(Game.load_config("res://data/balance.json", pair[0]).win_points_board), pair[1], "%s: Vorgabe" % pair[0])
	SteamLayer.reset()
	toasts.clear()
	var dg = fresh(51)
	Achievements.Tracker.new(dg, me)
	ok(dg.debug_win(0), "Sofortsieg (Testhilfe)")
	eq(SteamLayer.unlocked(), [], "Sofortsieg zählt nicht")
	var slow: Array = win_game.call(["waldlaeufer", "handelsliga", "bergvolk"], me, {}, 3 * 16 + 1)
	for id in ["FINISH_GAME", "FIRST_WIN", "WIN_WALDLAEUFER", "FIRST_CITY"]:
		check(SteamLayer.is_unlocked(id), "Sieg: %s" % id)
	for id in ["FAST_WIN", "BIG_BOARD", "ALL_PEOPLES"]:
		check(not SteamLayer.is_unlocked(id), "langsamer Sieg ohne %s" % id)
	SteamLayer.unlock("WIN_HANDELSLIGA")
	SteamLayer.unlock("WIN_SEEFAHRERBUND")
	toasts.clear()
	var fast: Array = win_game.call(["bergvolk", "handelsliga", "waldlaeufer"], me, {"board": "riesig"}, 3 * 15)
	for id in ["WIN_BERGVOLK", "ALL_PEOPLES", "BIG_BOARD", "FAST_WIN"]:
		check(SteamLayer.is_unlocked(id), "Sieg: %s" % id)
	eq(toasts.get("FIRST_WIN"), null, "zweiter Sieg: keine zweite Meldung")
	eq(fast[1].unlocked_now, ["WIN_BERGVOLK", "ALL_PEOPLES", "FAST_WIN", "BIG_BOARD"], "Siegtafel nennt nur die neuen")
	# Archipel: allgemeine Erfolge beim Spielende.
	SteamLayer.reset()
	var ag := AGame.new()
	eq(ag.setup(AGame.load_config(), ["seefahrerbund", "bergvolk", "waldlaeufer"], 5), "", "Archipel aufgebaut")
	var at = Achievements.ArchipelTracker.new(ag, me)
	ag.round_no = 14
	ag.event.emit("game_over", {"winner": 0})
	for id in ["FINISH_GAME", "FIRST_WIN", "WIN_SEEFAHRERBUND", "FAST_WIN"]:
		check(SteamLayer.is_unlocked(id), "Archipel: %s" % id)
	for c in [[me, false, 1, ["FINISH_GAME"], "Archipel verloren: nur die beendete Partie"],
			[func(_i): return false, false, 0, [], "Archipel nur Computer: nichts"],
			[me, true, 0, [], "Archipel-Testpartie: nichts"]]:
		SteamLayer.reset()
		var ac := AGame.new()
		ac.setup(AGame.load_config(), ["seefahrerbund", "bergvolk", "waldlaeufer"], 5)
		var _keep = Achievements.ArchipelTracker.new(ac, c[0], c[1])
		ac.round_no = 30
		ac.event.emit("game_over", {"winner": c[2]})
		eq(SteamLayer.unlocked(), c[3], c[4])
	SteamLayer.on_unlock = old_hook
	SteamLayer.reset()


func _item(g, p: int, id: String) -> Dictionary:
	for it in TurnActionsScript.items(g, p):
		if it.id == id:
			return it
	return {}


## Die 6 Kanten eines Felds als Ring: vertices[i] und vertices[i + 1] liegen an edges[i].
func hex_ring(g, hi: int) -> Dictionary:
	var vs: Array = g.board.hexes[hi].vertices
	var order: Array = [vs[0]]
	while order.size() < vs.size():
		var last: int = order[-1]
		for v in vs:
			if not order.has(v) and g.board.edge_between(last, v) >= 0:
				order.append(v)
				break
	var es: Array = []
	for i in order.size():
		es.append(g.board.edge_between(order[i], order[(i + 1) % order.size()]))
	return {"vertices": order, "edges": es}


## Eine Kante an Ecke v, die nicht in skip liegt und frei ist (für Abzweige und fremde Zufahrten).
func free_edge_at(g, v: int, skip: Array) -> int:
	for ei in g.board.vertices[v].edges:
		if not skip.has(ei) and not g.roads.has(ei):
			return ei
	return -1


## Vorrat: 19 je Rohstoff, Groß 24, Sehr groß 29 (Mattis 23.12.2026); reicht er nicht für alle, bekommt bei mehreren keiner etwas,
## ein einzelner bekommt den Rest. Die Ertragstafel erklärt beides.
func test_rand_shortage() -> void:
	for pair in [["standard", 19], ["gross", 24], ["riesig", 29]]:
		var gp = Game.new()
		gp.setup(Game.load_config("res://data/balance.json", pair[0]), P4, 3)
		var n: int = pair[1]
		eq(gp.bank, [n, n, n, n, n], "Vorrat %d je Rohstoff (%s)" % [n, pair[0]])
	var g = fresh(6)
	var hi := producing_hex(g)
	var h = g.board.hexes[hi]
	var r: int = Res.TERRAIN_RES[h.terrain]
	var vs := clean_vertices(g, hi)
	var a: int = vs[0]
	var b := -1
	for y in vs:
		if y != a and not g.board.vertices[a].neighbors.has(y):
			b = y
	g.buildings[a] = {"player": 0, "city": false}
	g.buildings[b] = {"player": 1, "city": true}
	var events: Array = []
	g.event.connect(func(kind, d): events.append([kind, d]))
	# Bank hat 2, verlangt sind 1 + 2 = 3 von zwei Spielern: keiner bekommt etwas, die Bank behält ihre 2.
	var take := Res.empty()
	take[r] = g.bank[r] - 2
	give(g, 2, take)
	g.phase = Game.Phase.ROLL
	g.roll(h.number)
	eq(g.players[0].res[r] + g.players[1].res[r], 0, "zwei Empfänger, zu wenig: keiner bekommt")
	eq(g.bank[r], 2, "Bank behält den Rest")
	var produced: Array = events.filter(func(e): return e[0] == "produced")
	var short: Array = events.filter(func(e): return e[0] == "shortage")
	check(short.size() == 1 and not short[0][1].get("part", false), "Engpass gemeldet (keiner)")
	if check(produced.size() == 1, "Ertrag gemeldet"):
		var d: Dictionary = produced[0][1]
		eq(int(d.lost[0][r]) + int(d.lost[1][r]), 3, "entgangene Karten stehen in lost")
		eq(YieldFxScript.shortage_note(d.gains, d.lost), "Die Bank hat zu wenig %s – niemand bekommt etwas." % Res.NAMES[r], "Tafel: niemand bekommt etwas")
	# Genau so viel wie verlangt: alle bekommen alles.
	g.bank[r] = 3
	g.players[2].res[r] -= 1
	events.clear()
	g.phase = Game.Phase.ROLL
	g.roll(h.number)
	eq([g.players[0].res[r], g.players[1].res[r], g.bank[r]], [1, 2, 0], "Bank reicht genau")
	eq(events.filter(func(e): return e[0] == "shortage").size(), 0, "kein Engpass bei genau genug")
	# Nur ein Empfänger (Stadt will 2), Bank hat 1: er bekommt den Rest, die Tafel sagt es.
	g.buildings.erase(a)
	g.players[1].res[r] -= 1
	g.bank[r] += 1
	events.clear()
	g.phase = Game.Phase.ROLL
	g.roll(h.number)
	eq(g.players[1].res[r], 2, "einziger Empfänger bekommt den Rest (1)")
	eq(g.bank[r], 0, "Bank leer")
	short = events.filter(func(e): return e[0] == "shortage")
	check(short.size() == 1 and short[0][1].get("part", false), "Engpass gemeldet (Rest)")
	produced = events.filter(func(e): return e[0] == "produced")
	if check(produced.size() == 1, "Ertrag gemeldet (Rest)"):
		eq(YieldFxScript.shortage_note(produced[0][1].gains, produced[0][1].lost), "Die Bank hat nicht genug %s – es gibt nur den Rest." % Res.NAMES[r], "Tafel: nur der Rest")
	# Bank leer, ein Empfänger: bekommt nichts, ohne Fehler.
	events.clear()
	g.phase = Game.Phase.ROLL
	g.roll(h.number)
	eq(g.players[1].res[r], 2, "leere Bank: nichts")
	eq(g.bank[r], 0, "Bank bleibt 0, nie negativ")
	eq(YieldFxScript.shortage_note([Res.empty()], [Res.empty()]), "", "kein Engpass: kein Hinweis")
	check(conserved(g), "Erhaltung")
	# Fund, Bankhandel und Tiefer Stollen fragen die Bank vorher.
	var g2 = fresh(6)
	g2.players[0].dev_cards.append({"type": "discovery", "turn": 0})
	var all: Array = g2.bank.duplicate()
	all[Res.ORE] -= 1
	give(g2, 1, all)
	eq(g2.dev_block_reason(0, "discovery"), "die Bank hat zu wenig Rohstoffe", "Fund: Bank fast leer")
	no(g2.play_dev("discovery", {"res": [Res.ORE, Res.ORE]}), "Fund mit 2 Erz bei 1 Erz in der Bank")
	eq(g2.players[0].dev_cards.size(), 1, "Karte bleibt")
	give(g2, 0, arr(4, 0, 0, 0, 0))
	g2.players[1].res[Res.WOOD] -= 4
	g2.bank[Res.WOOD] += 4
	no(g2.bank_trade(Res.WOOD, Res.BRICK), "Bankhandel um Lehm bei leerer Bank")
	check(conserved(g2), "Erhaltung Fund/Bank")


## Keine Figuren mehr: Knopf ausgegraut mit Grund, Bot versucht es nicht, Stadt gibt die Siedlung zurück.
func test_rand_pieces_out() -> void:
	var g = fresh(13)
	g.undo_enabled = true
	var path := find_path(g, 3)
	var v0: int = path.vertices[0]
	g.buildings[v0] = {"player": 0, "city": false}
	g.players[0].settlements_left -= 1
	give(g, 0, arr(5, 5, 5, 5, 6))
	g.players[0].roads_left = 0
	var it := _item(g, 0, "road")
	check(not it.enabled and it.reason == "keine Straßen mehr übrig" and it.block == "alle gebaut", "Straße: ausgegraut mit Grund (%s)" % str(it.reason))
	eq(g.dev_block_reason(0, "road_building"), "keine Straßen mehr übrig", "Wegebau: Grund ohne Straßen")
	g.players[0].roads_left = 5
	ok(g.build_road(path.edges[0]), "Straße")
	ok(g.build_road(path.edges[1]), "Straße 2")
	g.players[0].settlements_left = 0
	it = _item(g, 0, "settlement")
	check(not it.enabled and str(it.reason).begins_with("keine Siedlungen mehr übrig") and it.block == "alle gebaut", "Siedlung: ausgegraut mit Grund")
	no(g.build_settlement(path.vertices[2]), "keine Siedlung übrig")
	# Stadt gibt die Siedlung zurück in den Vorrat: danach geht wieder eine Siedlung.
	var cities: int = g.players[0].cities_left
	ok(g.build_city(v0), "Stadt aus Siedlung")
	eq(g.players[0].settlements_left, 1, "Siedlung zurück im Vorrat")
	eq(g.players[0].cities_left, cities - 1, "eine Stadt weniger übrig")
	check(_item(g, 0, "settlement").enabled, "Siedlung wieder baubar")
	ok(g.undo(), "Stadt zurücknehmen")
	eq([g.players[0].settlements_left, g.players[0].cities_left], [0, cities], "Rücknahme stellt Vorrat wieder her")
	g.players[0].cities_left = 0
	it = _item(g, 0, "city")
	check(not it.enabled and it.reason == "alle 4 Städte sind gebaut", "Stadt: ausgegraut mit Grund (%s)" % str(it.reason))
	no(g.build_city(v0), "keine Stadt übrig")
	var gr = Game.new()
	gr.setup(Game.load_config("res://data/balance.json", "riesig"), P4, 3, 0)
	gr.setup_step = gr.setup_order.size()
	gr.phase = Game.Phase.MAIN
	gr.players[0].cities_left = 0
	eq(_item(gr, 0, "city").reason, "alle 8 Städte sind gebaut", "riesiges Brett: 8 Städte im Grund")
	# Bots mit vollen Händen, aber ohne Figuren: bauen nichts, scheitern nie und beenden den Zug.
	for level in ["", "easy", "medium", "hard"]:
		var gb = fresh(31)
		var pb := find_path(gb, 3)
		gb.buildings[pb.vertices[0]] = {"player": 0, "city": true}
		gb.roads[pb.edges[0]] = 0
		give(gb, 0, arr(3, 3, 3, 3, 3))
		gb.players[0].roads_left = 0
		gb.players[0].settlements_left = 0
		gb.players[0].cities_left = 0
		gb.players[0].dev_cards.append({"type": "road_building", "turn": 0})
		var bot = Bot.new(5, Bot.load_weights())
		if level != "":
			bot.levels = {0: level, 1: level, 2: level, 3: level}
		var built := []
		gb.event.connect(func(kind, d):
			if kind == "built" and int(d.player) == 0:
				built.append(d.kind))
		var fails := 0
		var steps := 0
		while gb.active == 0 and gb.phase != Game.Phase.GAME_OVER and steps < 120:
			steps += 1
			if not bot.step(gb).ok:
				fails += 1
		check(gb.active != 0, "Bot %s ohne Figuren beendet den Zug (%d Schritte)" % [level, steps])
		eq(built, [], "Bot %s baut ohne Figuren nichts" % level)
		eq(fails, 0, "Bot %s ohne Figuren: keine abgelehnte Aktion" % level)
		eq(gb.players[0].dev_cards.filter(func(c): return c.type == "road_building").size(), 1, "Bot %s spielt keinen Wegebau ohne Straßen" % level)


## Eingebaut: kein legaler Platz. Knöpfe ausgegraut mit Grund, Wegebau endet von selbst, Bots kommen weiter.
func test_rand_boxed_in() -> void:
	var g = fresh(17)
	var hi := producing_hex(g)
	var v: int = g.board.hexes[hi].vertices[0]
	g.buildings[v] = {"player": 0, "city": false}
	for ei in g.board.vertices[v].edges:
		g.roads[ei] = 1
	give(g, 0, arr(4, 4, 4, 4, 0))
	eq(g.valid_road_spots(0), [], "keine Straße möglich")
	var it := _item(g, 0, "road")
	check(not it.enabled and it.reason == "kein freier Platz" and it.block == "kein Platz", "Straße: kein Platz (%s)" % str(it.reason))
	it = _item(g, 0, "settlement")
	check(not it.enabled and it.block == "kein Platz", "Siedlung: kein Platz (%s)" % str(it.reason))
	no(g.build_road(g.board.vertices[v].edges[0]), "besetzte Kante")
	eq(g.dev_block_reason(0, "road_building"), "kein freier Platz für eine Straße", "Wegebau: Grund ohne Platz")
	g.players[0].dev_cards.append({"type": "road_building", "turn": 0})
	no(g.play_dev("road_building"), "Wegebau ohne Platz")
	eq(g.players[0].dev_cards.size(), 1, "Karte bleibt")
	# Kartenansicht: Wegebau ausgegraut, mit Grund.
	var view = preload("res://scripts/ui/dev_cards_view.gd").new()
	view.setup(g.players[0].dev_cards, g.turn_number, g.playable_dev_types(0), "", {"road_building": g.dev_block_reason(0, "road_building")})
	check(not view.can_play(0) and view._reason(0) == "kein freier Platz für eine Straße", "Kartenansicht: Wegebau gesperrt mit Grund")
	view.free()
	ok(g.end_turn(), "Zug endet trotzdem")
	# Nur noch genau eine Kante frei, dahinter eine fremde Siedlung: Wegebau baut eine und endet von selbst.
	var g2 = fresh(17)
	var path := find_path(g2, 2)
	var a: int = path.vertices[0]
	var mid: int = path.vertices[1]
	g2.buildings[a] = {"player": 0, "city": false}
	g2.buildings[path.vertices[2]] = {"player": 1, "city": false}
	for ei in g2.board.vertices[a].edges:
		if ei != path.edges[0]:
			g2.roads[ei] = 1
	for ei in g2.board.vertices[mid].edges:
		if ei != path.edges[0] and ei != path.edges[1]:
			g2.roads[ei] = 2
	g2.roads[path.edges[1]] = 1
	g2.players[0].dev_cards.append({"type": "road_building", "turn": 0})
	eq(g2.valid_road_spots(0), [path.edges[0]], "genau eine Kante frei")
	ok(g2.play_dev("road_building"), "Wegebau")
	ok(g2.build_free_road(path.edges[0]), "einzige Gratis-Straße")
	eq(g2.phase, Game.Phase.MAIN, "kein Platz mehr: Wegebau endet ohne Hänger")
	eq(g2.free_roads, 0, "keine Gratis-Straße offen")
	# Bots eingebaut, mit vollen Händen: kein Endlos-Versuch, keine abgelehnte Bauaktion, Zug endet.
	for level in ["", "easy", "medium", "hard"]:
		var gb = fresh(17)
		gb.buildings[v] = {"player": 0, "city": false}
		for ei in gb.board.vertices[v].edges:
			gb.roads[ei] = 1
		give(gb, 0, arr(4, 4, 4, 4, 0))
		var bot = Bot.new(7, Bot.load_weights())
		if level != "":
			bot.levels = {0: level, 1: level, 2: level, 3: level}
		var fails := 0
		var steps := 0
		while gb.active == 0 and gb.phase != Game.Phase.GAME_OVER and steps < 120:
			steps += 1
			var r: Dictionary = bot.step(gb)
			if not r.ok:
				fails += 1
		check(gb.active != 0 and steps <= Bot.MAX_ACTIONS_PER_TURN + 20, "Bot %s eingebaut beendet den Zug (%d Schritte)" % [level, steps])
		eq(fails, 0, "Bot %s eingebaut: keine abgelehnte Aktion" % level)


## Längster Handelsweg: Ringe, Abzweige, Unterbrechung durch fremde Siedlungen, Gleichstände, Rücknahme.
func test_rand_longest_road() -> void:
	var g = fresh(23)
	var land: Array = g.board.land_hexes()
	var hi: int = land[land.size() / 2]
	var ring := hex_ring(g, hi)
	for ei in ring.edges:
		g.roads[ei] = 0
	eq(g.road_length(0), 6, "Ring aus 6 Straßen zählt 6")
	g._update_longest_road()
	eq(g.longest_road_holder, 0, "Ring bringt den Titel")
	# Schwanz aus 2 Straßen an Ecke J: um den Ring und hinaus = 8.
	var j: int = ring.vertices[0]
	var tail_avoid := {}
	for x in ring.vertices:
		if x != j:
			tail_avoid[x] = true
	var tail := _path_dfs(g, [j], [], 2, tail_avoid)
	if not check(not tail.is_empty(), "Schwanz am Ring"):
		return
	for ei in tail.edges:
		g.roads[ei] = 0
	eq(g.road_length(0), 8, "Ring mit Schwanz: 6 + 2")
	# Eigene Siedlung im Weg unterbricht nicht.
	g.buildings[ring.vertices[3]] = {"player": 0, "city": false}
	eq(g.road_length(0), 8, "eigene Siedlung unterbricht nicht")
	g.buildings.erase(ring.vertices[3])
	# Fremde Siedlung an Ringecke k (über eine fremde Zufahrt gebaut): max(6, 2 + längerer Bogen).
	for k in [1, 3]:
		var gk = fresh(23)
		gk.undo_enabled = true
		for ei in ring.edges + tail.edges:
			gk.roads[ei] = 0
		gk._update_longest_road()
		var x: int = ring.vertices[k]
		var spur := free_edge_at(gk, x, ring.edges)
		if not check(spur >= 0, "Zufahrt an Ringecke %d" % k):
			continue
		gk.roads[spur] = 1
		gk.active = 1
		give(gk, 1, arr(1, 1, 1, 1, 0))
		ok(gk.build_settlement(x), "fremde Siedlung in den Ring (Ecke %d)" % k)
		eq(gk.road_length(0), maxi(6, 2 + maxi(k, 6 - k)), "Ring an Ecke %d unterbrochen" % k)
		eq(gk.longest_road_holder, 0, "bleibt über 5: Halter behält")
		ok(gk.undo(), "Siedlung zurücknehmen")
		eq(gk.road_length(0), 8, "Rücknahme: Weg wieder ganz")
	# Abzweig: Weg aus 5 mit Abzweig an der mittleren Ecke; kurzer Abzweig zählt nicht, langer schon.
	var gb = fresh(29)
	var p5 := find_path(gb, 5)
	for ei in p5.edges:
		gb.roads[ei] = 0
	var c: int = p5.vertices[2]
	var spur_avoid := {}
	for x in p5.vertices:
		if x != c:
			spur_avoid[x] = true
	var s1 := _path_dfs(gb, [c], [], 1, spur_avoid)
	var s4 := _path_dfs(gb, [c], [], 4, spur_avoid)
	if check(not s1.is_empty() and not s4.is_empty(), "Abzweige gefunden"):
		gb.roads[s1.edges[0]] = 0
		eq(gb.road_length(0), 5, "kurzer Abzweig: Länge bleibt 5")
		gb.roads.erase(s1.edges[0])
		for ei in s4.edges:
			gb.roads[ei] = 0
		eq(gb.road_length(0), 7, "langer Abzweig: 4 + 3")
	# Gleichstände nach Unterbrechung: Halter 0 (7) wird geteilt, danach hat er case[0]; 1 und 2 haben feste Längen.
	# 0 hat 4: 1 und 2 gleich (5/5) -> keiner; 1 länger (5/4) -> 1. 0 hat 5 = 1 -> 0 behält; 1 hat 6 -> 1.
	for case in [[4, 5, 5, -1], [4, 5, 4, 1], [5, 5, 4, 0], [5, 6, 4, 1]]:
		# Brett suchen, auf dem die Wege passen und die Teilungsecke eine freie dritte Kante hat (Küstenecken haben
		# nur zwei) und 0 danach genau case[0] lässt.
		var gt = null
		var p7 := {}
		var at := -1
		var acc := -1
		for sd in range(41, 90):
			gt = fresh(sd)
			gt.undo_enabled = true
			var avoid := {}
			# Weg aus 7, dessen Teilungsecke nicht an der Küste liegt (je Startecke der erste gefundene Weg).
			p7 = {}
			for start in gt.board.vertices.size():
				var cand := _path_dfs(gt, [start], [], 7, {})
				if cand.is_empty():
					continue
				for i in range(1, 7):
					if maxi(i, 7 - i) == int(case[0]) and gt.board.vertices[cand.vertices[i]].edges.size() == 3:
						p7 = cand
				if not p7.is_empty():
					break
			if p7.is_empty():
				continue
			block_around(gt, avoid, p7.vertices)
			var q1 := find_path(gt, int(case[1]), avoid)
			if q1.is_empty():
				continue
			block_around(gt, avoid, q1.vertices)
			var q2 := find_path(gt, int(case[2]), avoid)
			if q2.is_empty():
				continue
			for i in range(1, 7):
				var e3 := free_edge_at(gt, p7.vertices[i], p7.edges)
				if maxi(i, 7 - i) == int(case[0]) and e3 >= 0:
					at = p7.vertices[i]
					acc = e3
					break
			if at < 0:
				continue
			for ei in p7.edges:
				gt.roads[ei] = 0
			for ei in q1.edges:
				gt.roads[ei] = 1
			for ei in q2.edges:
				gt.roads[ei] = 2
			break
		if not check(at >= 0, "Brett für Gleichstand %s" % str(case)):
			continue
		gt._update_longest_road()
		eq(gt.longest_road_holder, 0, "vorher: 0 hält mit 7 %s" % str(case))
		gt.roads[acc] = 3
		gt.active = 3
		var seen: Array = []
		gt.event.connect(func(kind, d):
			if kind == "longest_road":
				seen.append(int(d.player)))
		give(gt, 3, arr(1, 1, 1, 1, 0))
		ok(gt.build_settlement(at), "fremde Siedlung teilt den Weg %s" % str(case))
		eq(gt.road_length(0), int(case[0]), "geteilte Länge %s" % str(case))
		eq(gt.longest_road_holder, int(case[3]), "Halter nach Teilung %s" % str(case))
		eq(seen, [] if int(case[3]) == 0 else [int(case[3])], "Meldung nur bei Wechsel %s" % str(case))
		eq(gt.public_vp(0), 2 if int(case[3]) == 0 else 0, "Punkte von 0 %s" % str(case))
		if int(case[3]) == 0:
			ok(gt.undo(), "Teilung ohne Titelwechsel zurücknehmen %s" % str(case))
			eq(gt.road_length(0), 7, "Rücknahme: Weg wieder ganz %s" % str(case))
		else:
			# Ein Titelwechsel ist öffentlich und gilt wie Würfeln als aufgedeckt: nicht mehr rücknehmbar.
			check(not gt.can_undo(), "Titelwechsel ist nicht rücknehmbar %s" % str(case))
		check(conserved(gt), "Erhaltung %s" % str(case))


## Kritik 23.12. (F6, F8, F9): Titelschrift ohne kaputte Unterschneidung, ausgewogene Umbrüche.
func test_kritik_reste() -> void:
	var UIT = load("res://scripts/ui/ui_theme.gd")
	var title: Font = UIT.font_title()
	for pair in ["he", "oo", "iE"]:
		var w: float = title.get_string_size(pair, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var apart: float = title.get_string_size(pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + title.get_string_size(pair[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		check(w > apart * 0.85, "Titelschrift: „%s“ läuft nicht ineinander (%.0f von %.0f px)" % [pair, w, apart])
	var fs: int = UIT.FS_HEADING
	eq(UIT.balanced_lines("Computer – Waldläufer ist am Zug", title, fs, Hud.OVERLAY_TEXT_W - 12.0),
		"Computer – Waldläufer\nist am Zug", "Zugwechsel: „ist am Zug“ bleibt beisammen")
	eq(UIT.balanced_lines("Anna ist am Zug", title, fs, Hud.OVERLAY_TEXT_W - 12.0), "Anna ist am Zug", "kurzer Titel bleibt einzeilig")
	var lost: String = UIT.balanced_lines("Controller von Spieler 1 getrennt", title, fs, Hud.OVERLAY_TEXT_W - 12.0)
	check("Spieler 1" in lost, "Abdeckbild: Name „Spieler 1“ wird nicht umbrochen (%s)" % lost.c_escape())
	var tally = load("res://scripts/ui/log_tally.gd").new()
	var icon := PlaceholderTexture2D.new()
	tally.head = "Ertrag"
	tally.groups = [{"crest": icon, "items": [[1, icon]]}, {"crest": icon, "items": [[1, icon], [1, icon]]}, {"crest": icon, "items": [[1, icon]]}]
	var rows: int = tally.arrange(220.0)
	var last := 0
	for c in tally._cells:
		if c.has("crest") and int(c.line) == rows - 1:
			last += 1
	eq(rows, 2, "Ertragszeile: zwei Zeilen")
	check(last >= 2, "Ertragszeile: kein Wappen allein in der letzten Zeile (%d)" % last)
	tally.free()


## Regelprüfung gegen SPEC.md / docs/reihenfolge.md: Grenzfälle, die die anderen Tests nicht genau treffen.
func test_regel_grenzen() -> void:
	# Abwurf bei einer 7: „mehr als“ die Grenze. Normal ab 8, Handelsliga ab 7, Seefahrerbund ab 11.
	for c in [[BV, 7, 0], [BV, 8, 4], [HL, 6, 0], [HL, 7, 3], [SF, 10, 0], [SF, 11, 5]]:
		var g = fresh(7)
		g.active = WL
		give(g, c[0], arr(c[1], 0, 0, 0, 0))
		g.phase = Game.Phase.ROLL
		ok(g.roll(7), "7 würfeln")
		eq(int(g.discard_needed.get(c[0], 0)), c[2], "Volk %d mit %d Karten wirft %d ab" % [c[0], c[1], c[2]])
	# Bester Kurs: Hafen 2:1 schlägt den 3:1 der Handelsliga.
	var gh = fresh(14)
	var specific := -1
	for h in gh.board.harbors.size():
		if gh.board.harbors[h].resource >= 0:
			specific = h
			break
	var sh = gh.board.harbors[specific]
	gh.buildings[sh.vertices[0]] = {"player": HL, "city": false}
	eq(gh.trade_rate(HL, sh.resource), 2, "Handelsliga am 2:1-Hafen: 2:1")
	eq(gh.trade_rate(HL, (sh.resource + 1) % Res.COUNT), 3, "Handelsliga sonst 3:1")
	# Sturmfeld bei knapper Bank: Nur der Waldläufer hat dort einen Anspruch (1 je Gebäude, auch Stadt);
	# der blockierte Nachbar zählt nicht mit, also bekommt der Waldläufer den Rest der Bank.
	var g = fresh(6)
	var hi := producing_hex(g)
	var h = g.board.hexes[hi]
	var r: int = Res.TERRAIN_RES[h.terrain]
	var vs := clean_vertices(g, hi)
	var a: int = vs[0]
	var b := -1
	for y in vs:
		if y != a and not g.board.vertices[a].neighbors.has(y):
			b = y
	g.buildings[a] = {"player": WL, "city": true}
	g.buildings[b] = {"player": HL, "city": true}
	g.storm_hex = hi
	var take := Res.empty()
	take[r] = g.bank[r] - 1
	give(g, BV, take)
	g.phase = Game.Phase.ROLL
	g.roll(h.number)
	eq(g.players[WL].res[r], 1, "Waldläufer im Sturm: 1 Karte für die Stadt aus der knappen Bank")
	eq(g.players[HL].res[r], 0, "Nachbar im Sturm bekommt nichts")
	check(conserved(g), "Erhaltung")
	# Stärkste Wache: Gleichstand behält der Halter, erst mehr übernimmt.
	var ga = fresh(8)
	ga.players[HL].played_guards = 3
	ga.largest_army_holder = HL
	ga.active = BV
	ga.players[BV].played_guards = 3
	ga._update_largest_army()
	eq(ga.largest_army_holder, HL, "Wache gleichauf: Halter behält")
	ga.players[BV].played_guards = 4
	ga._update_largest_army()
	eq(ga.largest_army_holder, BV, "mehr Wächter: Wechsel")


## Genannte Tasten stimmen mit der Eingabebelegung überein (Anleitung, Tastenzeilen, Würfelruf, LIESMICH):
## Jede Taste eines Hinweises im Code ist bekannt und hat auf jedem Gerät eine Beschriftung; auf der Tastatur
## löst die angezeigte Taste genau den genannten Befehl aus, auch nach dem Umbelegen; die Tastentabelle der
## LIESMICH nennt jede belegte Taste mit ihrer echten Wirkung.
func test_hint_keys() -> void:
	# 0. Kurze Zeile ab Runde 3: Es fehlen nur Richtungen und Zoom, auf Deutsch wie auf Englisch.
	const Hints = preload("res://scripts/ui/key_hints.gd")
	var lang_was := TranslationServer.get_locale()
	for lang in ["de", "en"]:
		TranslationServer.set_locale(lang)
		for long in Hints.LEARNED:
			eq(Hints.for_round(long, Hints.LEARN_ROUNDS), long, "Anfangsrunden: volle Tastenzeile")
			var want: Array = ControllerType.hint_pairs(long).filter(func(x): return not Hints.NO_CLICK.has(x.keys[0]))
			eq(ControllerType.hint_pairs(Hints.for_round(long, Hints.LEARN_ROUNDS + 1)), want, "%s: kurze Tastenzeile, sonst gleich" % lang)
			for base in [long, Hints.LEARNED[long]]:
				check(Hints.is_bar(base) and Hints.is_bar(TranslationServer.translate(base) + " · F1: x"), "%s: Zeile der Aktionsleiste erkannt (dazu gehört „Volk“)" % lang)
		check(not Hints.is_bar("A: Würfeln · LB/RB: Zoom · +: Pause") and not Hints.is_bar(""), "%s: andere Zeilen gehören nicht dazu" % lang)
	TranslationServer.set_locale(lang_was)
	# 1. Alle Hinweistexte im Code (Tastenzeilen, Hinweistafeln): jede Taste vor „:“ ist bekannt.
	var call_re := RegEx.create_from_string("(?:_keys|set_hints|set_hint_keys|KeyHints\\.make|hint_text|roll_call)\\(([^\\n]*)")
	var lit_re := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var hints := {}
	var dirs: Array = ["res://scripts"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			dirs.append(dir + "/" + sub)
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			var lines := FileAccess.get_file_as_string(dir + "/" + f).split("\n")
			for i in lines.size():
				var m := call_re.search(lines[i])
				if m == null:
					continue
				for lm in lit_re.search_all(m.get_string(1)):
					if lm.get_string(1).contains(": "):
						hints[lm.get_string(1)] = "%s:%d" % [f, i + 1]
	check(hints.size() >= 25, "Hinweistexte im Code gefunden (%d)" % hints.size())
	var named := {}
	var unknown: Array = []
	for h in hints:
		for part in str(h).split(" · ", false):
			var colon := part.find(": ")
			if colon <= 0 or part.substr(0, colon).contains("%") or part.substr(0, colon).length() > 24:
				continue
			var pairs: Array = ControllerType.hint_pairs(part)
			if pairs.is_empty() or pairs[0].keys.is_empty():
				unknown.append("%s (%s)" % [part, hints[h]])
				continue
			for k in pairs[0].keys:
				named[k] = true
	eq(unknown, [], "jede Taste in einem Hinweis ist bekannt (sonst steht sie als Text da)")
	# 2. Jedes Gerät hat für jede genannte Taste eine Beschriftung.
	var no_label: Array = []
	for kind in ["keyboard", "xbox", "playstation", "pro", "joycon_pair", "joycon_r", "joycon_l", "steamdeck", "generic"]:
		for k in named:
			if k in [&"updown", &"leftright", &"up", &"F1", &"F8"]:
				continue
			var t := ControllerType.button_text(kind, k)
			if t == "" or t == "–":
				no_label.append("%s/%s" % [kind, k])
	eq(no_label, [], "jede genannte Taste hat auf jedem Gerät eine Beschriftung")
	# 3. Tastatur: Die angezeigte Taste löst den genannten Befehl aus – Grundbelegung und umbelegt.
	var router = root.get_node("InputRouter")
	var wrong: Array = []
	for bind in [{}, {"accept": KEY_J, "x": KEY_SPACE}, {"start": KEY_P, "lb": KEY_1, "back": KEY_M}]:
		router.set_key_bindings(bind)
		var km: Dictionary = InputRouterScript.keymap(bind)
		for board in [false, true]:
			ControllerType.on_board = board
			for cmd in [&"accept", &"back", &"x", &"y", &"start", &"lb", &"rb", &"lt", &"rt"]:
				var label := ControllerType.button_text("keyboard", cmd)
				var hits: Array = km.keys().filter(func(code): return ControllerType.keycode_label(code) == label)
				# Esc ist überall Zurück, auch auf dem Brett (Mattis 23.12.); die Pause zeigt Tab.
				var ok := hits.any(func(code): return km[code] == cmd)
				if not ok:
					wrong.append("%s %s: %s %s" % [bind, cmd, label, "auf dem Brett" if board else ""])
		# Würfelruf: jede genannte Taste würfelt (wie A).
		var call := DiceInput.roll_call(-1, false)
		for name in call.substr(0, call.find(": ")).split(" / "):
			var codes: Array = km.keys().filter(func(code): return ControllerType.keycode_label(code) == name)
			if not codes.any(func(code): return km[code] == &"accept"):
				wrong.append("%s Würfelruf „%s“" % [bind, call])
	ControllerType.on_board = false
	router.set_key_bindings({})
	eq(wrong, [], "Tastatur: angezeigte Taste löst den genannten Befehl aus")
	eq(DiceInput.roll_call(-1, false), "Leertaste / Enter: Würfeln", "Würfelruf Grundbelegung")
	# 4. LIESMICH, Tabelle „Tastatur“: jede Zeile stimmt, und jede belegte Taste steht darin.
	var md := FileAccess.get_file_as_string("res://LIESMICH.md")
	var names := {"Enter": [KEY_ENTER], "Leertaste": [KEY_SPACE], "Esc": [KEY_ESCAPE], "Rücktaste": [KEY_BACKSPACE],
		"Tab": [KEY_TAB], "Pfeiltasten": [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT], "W A S D": [KEY_W, KEY_A, KEY_S, KEY_D], "F1": [KEY_F1]}
	var effect := {"Stick": [&"up", &"down", &"left", &"right"], "A": [&"accept"], "B": [&"back"], "X": [&"x"], "Y": [&"y", &"info"],
		"+": [&"start", &"back"], "LT": [&"lt"], "RT": [&"rt"], "Rechter Stickdruck": [&"volk"], "Linker Stickdruck": [&"look"], "Verlauf": [&"history"]}
	var listed := {}
	var bad_rows: Array = []
	var in_table := false
	for line in md.split("\n"):
		if line.begins_with("| Taste |"):
			in_table = true
			continue
		if not in_table or line.begins_with("| ---"):
			continue
		if not line.begins_with("|"):
			if in_table and not listed.is_empty():
				break
			continue
		var cols := line.split("|", false)
		var left := cols[0].strip_edges()
		var right := cols[1].strip_edges()
		var keys: Array = []
		for tok in RegEx.create_from_string("\\s*\\([^)]*\\)").sub(left, "", true).split(" oder "):
			for t in (tok.strip_edges().split(" / ") if tok.contains(" / ") else [tok.strip_edges()]):
				if names.has(t):
					keys.append_array(names[t])
				elif t.length() == 1:
					keys.append(OS.find_keycode_from_string(t))
				else:
					bad_rows.append("unbekannte Taste „%s“" % t)
		var want: Array = []
		if right.begins_with("SL / SR"):
			# Q / E: der Reihe nach SL (lb) und SR (rb).
			for i in keys.size():
				listed[keys[i]] = true
				if InputRouterScript.KEYS.get(keys[i]) != [&"lb", &"rb"][i]:
					bad_rows.append(line)
			continue
		for e in effect:
			if right.begins_with(e) and (want.is_empty() or e.length() > 1):
				want = effect[e]
		for k in keys:
			listed[k] = true
			var cmd = &"history" if k == KEY_V else InputRouterScript.KEYS.get(k, &"")
			if not want.has(cmd):
				bad_rows.append("%s: %s wirkt als %s" % [line, OS.get_keycode_string(k), cmd])
	eq(bad_rows, [], "LIESMICH-Tastentabelle stimmt mit der Belegung")
	var missing: Array = InputRouterScript.KEYS.keys().filter(func(k): return k != KEY_KP_ENTER and not listed.has(k)) \
		.map(func(k): return OS.get_keycode_string(k))
	eq(missing, [], "LIESMICH-Tastentabelle nennt jede belegte Taste")
	check(listed.has(KEY_V), "LIESMICH nennt V (Verlauf)")


## Online fortsetzen: Platzwahl mit den Plätzen früherer Gäste (Anfrage, Platzwechsel, Computer übernimmt) und
## reservierte Gäste am Host (ohne Leitung).
func test_online_resume_seats() -> void:
	var sa = load("res://scripts/ui/seat_assign.gd").new()
	sa.net = true
	root.add_child(sa)
	sa.setup([{"people": "handelsliga", "bot": false, "name": "Host"}, {"people": "bergvolk", "bot": false, "name": "Anna", "online": true},
		{"people": "waldlaeufer", "bot": true, "name": ""}, {"people": "seefahrerbund", "bot": false, "name": "Ben", "online": true}])
	check(sa.humans() == [0] and sa.net_seats() == [1, 3], "Fortsetzen: Plätze der Gäste nimmt kein Gerät")
	var answers: Array = []
	var done: Array = []
	sa.net_answer.connect(func(k, y, seat): answers.append([k, y, seat]))
	sa.done.connect(func(seats): done.append(seats))
	# Im Testlauf ohne Fenster gilt die Tafel als unsichtbar (handle_pressed ruht): die Schritte direkt.
	sa.claims[0] = {"device": -1, "locked": true}
	sa._check_done()
	check(done.is_empty(), "Fortsetzen: ohne die Gäste startet nichts")
	sa.net_ask(7, " ben ")
	check(sa.asked_seat() == 3 and sa.asking() == " ben ", "Fortsetzen: Anfrage landet auf dem Platz mit gleichem Namen")
	sa._handle_ask(&"left")
	check(sa.asked_seat() == 1, "Fortsetzen: Links/Rechts wählt einen anderen freien Platz")
	sa._handle_ask(&"right")
	sa._handle_ask(&"accept")
	check(answers == [[7, true, 3]], "Fortsetzen: Annehmen nennt den Platz (%s)" % str(answers))
	check(done.is_empty(), "Fortsetzen: angenommen ist erst besetzt, wenn der Gast da ist")
	sa.net_guest(3, "Ben")
	sa.net_ask(8, "Fremd")
	check(sa.asked_seat() == 1, "Fortsetzen: nächste Anfrage auf dem letzten freien Platz")
	sa._handle_ask(&"back")
	check(answers.back() == [8, false, 1], "Fortsetzen: Ablehnen")
	check(done.is_empty(), "Fortsetzen: Anna fehlt noch")
	sa._toggle_cpu()
	sa._check_done()
	check(done.size() == 1, "Fortsetzen: X – der Computer übernimmt, die Partie startet")
	if done.size() == 1:
		var seats: Array = done[0]
		check(bool(seats[1].get("online", false)) and bool(seats[3].get("online", false)) and int(seats[1].device) == -10 and int(seats[0].device) == -1,
			"Fortsetzen: Gäste-Plätze ohne Gerät, eigener Platz an der Tastatur")
	sa.free()
	var h = load("res://scripts/net/net_host.gd").new()
	var g1: int = h.reserve("Anna")
	var g2: int = h.reserve("Ben")
	check(h.resume and h.free_reserved() == [g1, g2] and not h.is_online(g1) and str(h.guests[g1].token).length() == 32,
		"Fortsetzen: reservierte Gäste ohne Leitung, mit eigener Kennung")
	h.end_game()
	check(not h.resume and h.guests.is_empty(), "Fortsetzen: nach der Partie zählt nur, wer verbunden ist")
	h.close()


## Abwurf-Vorschlag (QoL): genau need Karten, immer vom größten Stapel, nie mehr als vorhanden.
func test_discard_suggestion() -> void:
	eq(TurnActionsScript.discard_suggestion([5, 1, 1, 1, 0], 4), [4, 0, 0, 0, 0], "erst der große Stapel, bis er so klein ist wie die anderen")
	eq(TurnActionsScript.discard_suggestion([3, 3, 2, 0, 0], 4), [2, 2, 0, 0, 0], "gleich große Stapel abwechselnd")
	eq(TurnActionsScript.discard_suggestion([1, 0, 0, 0, 0], 3), [1, 0, 0, 0, 0], "nie mehr als auf der Hand")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 200:
		var hand: Array = []
		for r in Res.COUNT:
			hand.append(rng.randi_range(0, 6))
		var need := Res.total(hand) / 2
		var plan: Array = TurnActionsScript.discard_suggestion(hand, need)
		check(Res.total(plan) == need and range(Res.COUNT).all(func(r): return plan[r] >= 0 and plan[r] <= hand[r]),
			"Vorschlag gültig für %s (%s)" % [str(hand), str(plan)])


## Straßenwahl (QoL): Der Cursor beginnt am offenen Ende der zuletzt gebauten eigenen Straße.
func test_road_start_spot() -> void:
	var g = fresh()
	var e0: int = 0
	var a: int = g.board.edges[e0].a
	var b: int = g.board.edges[e0].b
	g.roads[e0] = 0
	var at_a: Array = g.board.vertices[a].edges.filter(func(ei): return ei != e0)
	var at_b: Array = g.board.vertices[b].edges.filter(func(ei): return ei != e0)
	var spots: Array = at_a + at_b
	eq(TurnActionsScript.road_start_spot(g, 0, spots, -1), -1, "noch keine Straße gebaut: keine Vorgabe")
	eq(TurnActionsScript.road_start_spot(g, 1, spots, e0), -1, "fremde Straße: keine Vorgabe")
	check(spots.has(TurnActionsScript.road_start_spot(g, 0, spots, e0)), "Vorgabe grenzt an die letzte Straße")
	# An einem Ende geht es schon weiter: Die Vorgabe liegt am anderen, offenen Ende.
	g.roads[at_a[0]] = 0
	var open_end: Array = at_b
	check(open_end.has(TurnActionsScript.road_start_spot(g, 0, at_a.slice(1) + at_b, e0)), "Vorgabe am offenen Ende der Strecke")
	eq(TurnActionsScript.road_start_spot(g, 0, [], e0), -1, "kein Platz an der letzten Straße: keine Vorgabe")
	g.roads.erase(e0)
	eq(TurnActionsScript.road_start_spot(g, 0, spots, e0), -1, "zurückgenommene Straße: keine Vorgabe")
