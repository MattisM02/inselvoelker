extends Node
## Spielgefühl: kurze Comic-Effekte als Rückmeldung auf das, was im Spiel passiert.
## Hört nur auf die Ereignisse der Spiellogik und auf zwei schmale Signale von Brett und Anzeige
## (BoardView.piece_added, Hud.overlay_shown). Jeder Effekt dauert unter 0,8 s, nimmt keine Eingaben
## an und hält das Spiel nicht auf. Bei „Bewegung reduzieren“ (BoardView.motion_reduced) bewegt sich
## nichts mehr: keine Flüge, kein Fallen, kein Blitz – nur kurze, ruhige Hinweise.
## Leistung: alle 2D-Teile kommen aus festen Pools, der Staub aus wenigen wiederverwendeten Emittern.

const Tempo = preload("res://scripts/core/tempo.gd")
const Res = preload("res://scripts/core/res.gd")
const YieldFx = preload("res://scripts/view/yield_fx.gd")
const CoinFlight = preload("res://scripts/view/coin_flight.gd")
const PixelXform = preload("res://scripts/ui/pixel_xform.gd")
const ResStrip = preload("res://scripts/ui/res_strip.gd")
const GainShelf = preload("res://scripts/ui/gain_shelf.gd")
const RollStage = preload("res://scripts/view/roll_stage.gd")
const BotStage = preload("res://scripts/view/bot_stage.gd")
const StartRollFx = preload("res://scripts/view/start_roll_fx.gd")
const StormMarkFx = preload("res://scripts/view/storm_mark_fx.gd")
const StormCloudFx = preload("res://scripts/view/storm_cloud_fx.gd")

## Ertrags-Sequenz nach dem Würfeln zu Ende (oder übersprungen); erst danach geht das Spiel weiter.
signal yield_done
## Die Tafel einer Volksfähigkeit erscheint gerade: Jetzt gehört ihr Ton dazu (game_screen -> Audio.play_ability).
signal ability_shown(id: String)
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const EventRibbon = preload("res://scripts/ui/event_ribbon.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const Crest = preload("res://scripts/ui/crest.gd")
## Einblendung ausgespielter Entwicklungskarten und genutzter Volksfähigkeiten: ein-, halten, ausblenden (s).
const SHOW_IN := 0.18
const SHOW_HOLD := 1.6
const SHOW_OUT := 0.25
## Volksfähigkeit: nur Wappen, Spieler und Name, deshalb kürzer als eine Karte.
const SHOW_HOLD_ABILITY := 1.1

## Längste erlaubte Effektdauer (Sekunden); Tests prüfen alle Zeiten dagegen. Ausnahme: wichtige Momente
## (Titelwechsel, Siegpunkte) halten BANNER_HOLD_LONG und bleiben unter MAX_IMPORTANT_SECONDS; die
## Sturm-Markierung (storm_mark_fx.gd) bleibt 1,5 s stehen. Keiner davon hält das Spiel auf.
const MAX_SECONDS := 0.8
const MAX_IMPORTANT_SECONDS := 2.2
## Bauen: Fallhöhe (Welt-Einheiten), Fall-, Stauch- und Nachfederzeit.
const DROP_HEIGHT := 1.1
const DROP_FALL := 0.24
const DROP_SQUASH := 0.09
const DROP_SETTLE := 0.2
## So lange wartet ein Bauton höchstens auf den Aufprall seiner Figur (Sekunden Spielzeit).
const BUILD_SOUND_WAIT := DROP_FALL + 0.12
## Ertrag und Handel: Flugzeit einer Karte und größter Versatz zwischen den Karten.
const FLY_SECONDS := 0.46
const FLY_STAGGER := 0.2
## Ein erhaltener Rohstoff bleibt so lange an seiner Münze stehen, bevor die Zahl hochzählt (Mattis 22.12., A-19).
const REST_SECONDS := 0.45
## So lange dauert ein Flug in echter Zeit mindestens, auch bei „Sehr schnell“ (16 Bilder bei 60 Bildern je Sekunde).
const FLY_MIN_REAL := 0.27
## Davon ruht sie REST_WAIT still; im Rest geht sie in der Anzeige auf, während die Zahl schon hochzählt.
const REST_WAIT := REST_SECONDS - CoinFlight.MERGE_SECONDS
## Ertrag nach dem Würfeln: ein Flug vom Feld über das Gebäude bis zur Münze des Spielers (ein Bogen, kein Halt).
const YIELD_FLY_SECONDS := 0.72
## Bogenhöhe eines Flugs (logische Bildpunkte, bei jeder Auflösung gleich): Anteil der Strecke, mit Grenzen.
const ARC_MIN := 36.0
const ARC_MAX := 110.0
## Sturm bei der 7.
const STORM_SECONDS := 0.76
## Sturm bei der 7 als Bildfolge über dem Sturmfeld (storm_cloud_fx.gd): Wolke, Regen, Blitz, legt sich.
const STORM_FLIP_SECONDS := 1.6
## Banner (Längster Handelsweg, Stärkste Wache, Sturm): rein, halten, raus.
const BANNER_IN := 0.14
const BANNER_HOLD := 0.5
## Wichtige Momente (Längster Handelsweg, Stärkste Wache, „+n SP“): so lange stehen sie still lesbar.
const BANNER_HOLD_LONG := 1.8
## Kleiner Sturm bei der 7: Wolke oben über dem Brett (Anteil der Grundgröße 360x150) und Abdunkeln.
const STORM_CLOUD_SCALE := 0.55
const STORM_DARK := 0.22
const BANNER_OUT := 0.12
## Stofffarbe des Sturm-Bands: gedecktes Schieferblau.
const STORM_CLOTH := Color("#5d7396")
## Jubel am Spielerbanner.
const CHEER_SECONDS := 0.7
## Zugwechsel: Farbband und Aufploppen der Abdeckung.
const TURN_SECONDS := 0.34
## Pools: so viele Karten fliegen höchstens gleichzeitig, so viele Staubwolken gleichzeitig.
const FLYER_POOL := 48
const DUST_POOL := 3
const STAR_COUNT := 8
const CARD_SIZE := Vector2(30, 40)
## Durchmesser einer fliegenden Münze und ihre Größe am Ziel: genau so groß wie das Symbol der Anzeige, neben dem
## sie wartet; ohne Symbol der Anzeige (nur die Tafel) REST_SCALE.
const COIN_D := CARD_SIZE.x + 6.0
const REST_SCALE := 0.66
## Leiser Ton je ankommender Münze: Mindestabstand (ms) und Zeit, nach der die Tonfolge wieder unten beginnt.
const TICK_GAP_MS := 45
const TICK_RUN_MS := 450

var game
var view
var hud
## Ebene über der Anzeige, unter dem Pausemenü (Ebene 10).
var layer: CanvasLayer
var _root: Control
## Ertragsschilder nach dem Wurf: eigene Ebene über Bühne und Tafeln, verdeckt nur unter Abdeckbild und Pause.
var gains: GainShelf
var gains_hidden_fn: Callable

var _flyers: Array = []  # Pool: {node, bg, icon, active, t, delay, dur, from, to_fn, on_done}
var _counters := {}  # Ziel-Schlüssel -> {label, n, t}
var _dust: Array = []  # CPUParticles3D
var _dust_next := 0
var _drops: Array = []  # {node, base_y, base_scale, t}
## Bautöne, die auf den Aufprall ihrer Figur warten: {s: Tonname, t: Sekunden seit dem Bau}. Ohne Aufprall
## (keine Fallanimation) klingt der Ton spätestens nach BUILD_SOUND_WAIT.
var _build_sounds: Array = []
var _cheers: Array = []  # {player, t, center}
var _cheer_canvas: Control
var _banner: Control
## Ereignis-Band (scripts/ui/event_ribbon.gd). _banner_text zeigt auf dasselbe Band (.text = Kurztext).
var _banner_text
var _banner_t := -1.0
var _banner_hold := BANNER_HOLD
## Karten-/Fähigkeits-Einblendung (Tafel in der Bildmitte) und ihre Zeit; -1 = aus. Wartende kommen danach.
var _show: Control
var _show_t := -1.0
var _show_queue: Array = []
var _show_hold := SHOW_HOLD
## Fähigkeit, deren Ton noch aussteht: spielt genau einmal, sobald die Tafel wirklich zu sehen ist.
var _show_sound := ""
## Höhe der Bannermitte (Anteil der Bildhöhe): oben für Erfolge, beim Sturm knapp unter der kleinen Wolke.
var _banner_y := 0.3
var _storm_t := -1.0
var _storm_cloud: Control
var _storm_bolt: Line2D
var _storm_flash: ColorRect
var _storm_dark: ColorRect
var _turn_band: ColorRect = null  # nicht mehr benutzt (kein Farbbalken beim Zugwechsel)
var _turn_panel: Control
var _turn_t := -1.0
var _last_sum := 0
var _vp: Array = []
var _bank_px := Vector2.ZERO
## Für Tests: wie viele Effekte seit dem Start ausgelöst wurden, je Art.
var started := {}
## Ertrags-Sequenz (yield_fx.gd); game_screen setzt vor dem Würfeln yield_seq.scale.
var yield_seq
## Startwurf um die Reihenfolge (start_roll_fx.gd): Summen an den Spielern, Gleichstand, Reihenfolge.
var start_seq
## Sturm versetzt (storm_mark_fx.gd): altes/neues Feld markiert, Pfeil, kleine Wolke über dem Zielfeld.
var storm_mark
## Sturmwolke als Bildfolge über dem Feld (storm_cloud_fx.gd), bei der 7 und beim Versetzen.
var storm_cloud
## Darf der Bildschirm die Karten von Spieler p offen zeigen? (game_screen: einziger Mensch oder aktiver
## Mensch). Ohne Angabe bleibt ein Diebstahl verdeckt („1 Karte gestohlen“).
var can_see: Callable
## Würfel-Bühne (roll_stage.gd): Banner „wer würfelt“, Summe, Plakette „Gewürfelt“, Tafeln.
var stage
## Bühne der Computerzüge und Tafel „Seit deinem Zug“ (bot_stage.gd).
var bot_stage
var _last_flyer
var _tick_ms := 0
var _tick_run := 0
## Zuletzt an die Anzeige gemeldete Mengen „unterwegs“ (held()); ändert sich etwas, zieht die Anzeige nach.
var _held_last: Array = []
## Zeichnet die Zahl-Plaketten der Hand über fliegenden Münzen (_lift_plaques); _lifted: deren Felder (res_coin.gd).
var _plaques: Control
var _lifted: Array = []
## Symbole der Anzeige, von denen gerade Münzen aufbrechen (_cover_symbols): Vector2i(Spieler, Rohstoff) -> Stand.
var _covered := {}
## Klau-Minispiel (game_screen): func(d) -> Sekunden, bis die gezogene Karte bei der Hand ankommt; -1 = kein Minispiel.
var steal_handoff := Callable()
## Liefert true, solange ein Abdeckbild (Zugwechsel, Pause, Dialog) offen ist: Effekte ruhen dann
## und sind ausgeblendet, laufen danach weiter. Nur der Zugwechsel-Wischer selbst läuft durch.
var covered_fn: Callable


func attach(game_ref, view_ref, hud_ref) -> void:
	game = game_ref
	view = view_ref
	hud = hud_ref
	# Nach der Anzeige rechnen: Die fliegende Münze richtet sich nach dem Puls des Symbols in genau diesem Bild.
	process_priority = 10
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_root = Control.new()
	_root.name = "Fx"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.make_theme()
	layer.add_child(_root)
	_plaques = Control.new()
	_plaques.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plaques.z_index = 5
	_plaques.draw.connect(_draw_plaques)
	_root.add_child(_plaques)
	gains = GainShelf.new()
	gains.theme = _root.theme
	layer.add_child(gains)
	_build_storm()
	_build_banner()
	_cheer_canvas = Control.new()
	_cheer_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cheer_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cheer_canvas.draw.connect(_draw_cheers)
	_root.add_child(_cheer_canvas)
	for i in FLYER_POOL:
		_flyers.append(_make_flyer())
	stage = RollStage.new(self)
	bot_stage = BotStage.new(self)
	yield_seq = YieldFx.new(self)
	start_seq = StartRollFx.new(self)
	storm_mark = StormMarkFx.new(self)
	storm_cloud = StormCloudFx.new(self)  # nach storm_mark: ihre Ebene liegt darüber
	if game != null:
		game.event.connect(_on_event)
		for p in game.players:
			_vp.append(game.public_vp(p.index))
	if view != null and view.has_signal("piece_added"):
		view.piece_added.connect(_on_piece_added)
		# Der Bauton gehört zum Aufprall der Figur, nicht zum Ereignis (sonst 0,24 s zu früh).
		var audio := _audio()
		if audio != null and "defer_build" in audio:
			# Methoden-Callable statt Lambda: Das Lambda hielt nach dem Freigeben einen alten Zeiger auf self
			# (Speicher neu vergeben → „Nonexistent function reduced“); ein Methoden-Callable wird dann ungültig.
			audio.defer_build = _defer_build
	if hud != null and hud.has_signal("overlay_shown"):
		hud.overlay_shown.connect(_on_overlay_shown)
	if hud != null and "held_fn" in hud:
		hud.held_fn = held
	_prewarm()


## Beim Partiestart (zählt als Ladezeit) einmal Staub-Shader und Zähler-Schrift vorbereiten,
## damit der erste Effekt in der Partie keinen Ruckler hat.
func _prewarm() -> void:
	if view != null and view.is_inside_tree():
		_puff(Vector3(0, -30, 0), "")
	var warm := Label.new()
	warm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warm.text = "+0123456789 SP Sturm! Eine 7 Abwerfen: Längster Handelsweg Stärkste Wache"
	warm.add_theme_font_override("font", UiTheme.font_title())
	warm.add_theme_font_size_override("font_size", UiTheme.FS_LEAD)
	warm.add_theme_constant_override("outline_size", 6)
	warm.modulate.a = 0.01
	_root.add_child(warm)
	# Jedes Münzbild und die Kartenrückseite einmal zeichnen: Sonst lädt die erste fliegende Münze ihr Bild erst
	# im Flug auf die Grafikkarte (Ruckler genau beim Abheben).
	for i in mini(Res.COUNT * 2 + 1, _flyers.size()):
		var f = _flyers[i]
		# Beide Fassungen jeder Münze (voll für die Hand, einfach für die Leiste) und die Kartenrückseite.
		f.icon.texture = coin_image(i % Res.COUNT, 0.0 if i < Res.COUNT else 1.0) if i < Res.COUNT * 2 else GameCard.texture("back")
		f.node.position = Vector2(-200, -200)
		f.node.visible = true
		f.node.modulate.a = 0.01
	if is_inside_tree():
		get_tree().create_timer(0.3).timeout.connect(func():
			warm.queue_free()
			for f in _flyers:
				if not f.active:
					f.node.visible = false
				f.node.modulate.a = 1.0)
	else:
		warm.queue_free()
		for f in _flyers:
			f.node.visible = false
			f.node.modulate.a = 1.0


func _defer_build() -> bool:
	return is_inside_tree() and not reduced()


## Endet die Partie, gibt Fx den Bauton wieder frei: Sonst riefe Audio danach (etwa in der Anleitung) die
## Prüfung einer gelöschten Fx auf (Skriptfehler „reduced“ auf fremdem Knoten).
func _exit_tree() -> void:
	var audio := _audio()
	if audio != null and "defer_build" in audio and audio.defer_build == Callable(self, &"_defer_build"):
		audio.defer_build = Callable()


func reduced() -> bool:
	return view != null and view.has_method("motion_reduced") and view.motion_reduced()


func _count(kind: String) -> void:
	started[kind] = int(started.get(kind, 0)) + 1


## Gerade laufende Effekte (für Tests und die Leistungsmessung).
func active_count() -> int:
	var n := _drops.size() + _cheers.size()
	for f in _flyers:
		if f.active:
			n += 1
	if _storm_t >= 0.0:
		n += 1
	if _banner_t >= 0.0:
		n += 1
	if _turn_t >= 0.0:
		n += 1
	if storm_mark != null and storm_mark.active():
		n += 1
	if storm_cloud != null and storm_cloud.active():
		n += 1
	return n


# --- Ereignisse -------------------------------------------------------------------

func _on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"start_rolled", "start_tie", "start_order":
			start_seq.on_event(kind, d)
		"rolled":
			_last_sum = int(d.sum)
			yield_seq.start(d)
			# Ohne Sequenz sofort; mit Sequenz zieht der Sturm erst zur Sturm-Tafel auf.
			if _last_sum == 7 and not yield_seq.busy:
				_start_storm()
		"produced":
			if yield_seq.busy:
				yield_seq.set_gains(d.gains, d.get("lost", []))
			else:
				_production(d.gains)
		"discard_needed":
			if yield_seq.busy:
				yield_seq.set_discards(d.players)
				return
			var names: Array = d.players.map(func(i): return _name(i))
			_set_banner_text("Abwerfen: " + ", ".join(names))
		"trade_done":
			_fly_res(_res_list(d.give), _res_source(int(d.from)), int(d.to), 0.0, -1, int(d.from))
			_fly_res(_res_list(d.want), _res_source(int(d.to)), int(d.from), 0.08, -1, int(d.to))
		"bank_trade":
			var give: Array = []
			for i in mini(int(d.rate), 4):
				give.append(int(d.give))
			_fly_cards(give, _res_source(int(d.player)), _bank_pos, -1, 0.0, [], int(d.player))
			_fly_res([int(d.get)], _bank_pos, int(d.player), 0.12)
		"discovered":
			_fly_res(_res_list(d.get("gained", [])), _bank_pos, int(d.player), 0.1)
		"discarded":
			# Abwurf bei der 7: die Karten wandern zur Bank (die Zahl sinkt sofort, wie beim Bezahlen).
			var lost := _res_list(d.get("amounts", []))
			_fly_cards(lost.slice(0, 6), _res_source(int(d.player)), _bank_pos, -1, 0.0, [], int(d.player))
		"built":
			var audio := _audio()
			if audio != null and audio.defer_build.is_valid() and bool(audio.defer_build.call()):
				_build_sounds.append({"s": audio.sound_for("built", d), "t": 0.0})
			var gained: Array = d.get("gained", [])
			if Res.total(gained) > 0 and d.has("vertex"):
				_start_yield(int(d.player), int(d.vertex), gained)
		"stolen":
			# Offen bei „Rohstoffe offen“ (alle sehen es) oder wenn der Bildschirm Dieb oder Opfer gehört;
			# sonst verdeckt, öffentlich nur „1 Karte gestohlen“.
			var thief := int(d.player)
			var victim := int(d.victim)
			var open := stolen_open(thief, victim)
			var got: Array = d.get("cards", [])
			var n := mini(int(d.get("count", got.size())), 4)
			# Klau-Minispiel: Die gezogene Karte dreht sich dort um und fliegt selbst zur Hand (arrive Sekunden).
			var arrive := float(steal_handoff.call(d)) if steal_handoff.is_valid() else -1.0
			if n <= 0:
				return  # nichts zu holen: keine Karte fliegt
			if arrive >= 0.0:
				_steal_arrival(thief, int(got[0]) if not got.is_empty() and open else -1, arrive)
				return
			if open:
				_fly_res(got.slice(0, n), _res_source(victim), thief, 0.0, -1, victim)
			else:
				var cards: Array = []
				for i in n:
					cards.append(-1)
				# Verdeckt fliegt ein Kartenrücken; gehalten wird trotzdem der echte Rohstoff (Hand des Diebs).
				_fly_cards(cards, _banner_of(victim), _banner_of(thief), thief, 0.0, got.slice(0, n))
		"storm":
			storm_mark.show_move(int(d.get("from", -1)), int(d.hex))
		"monopoly":
			var r := int(d.resource)
			var taken: Array = d.get("taken", [])
			var delay := 0.0
			for p in game.players:
				if p.index == int(d.player):
					continue
				var n := int(taken[p.index]) if p.index < taken.size() else 0
				if n <= 0:
					continue
				# Höchstens 3 Münzen je Spieler; die letzte trägt den Rest (die Zahl stimmt trotzdem genau).
				var list: Array = []
				for i in mini(n, 3):
					list.append(r)
				_fly_res(list, _res_source(p.index), int(d.player), delay, n, p.index)
				delay += 0.1
		"longest_road":
			if int(d.player) >= 0:
				_show_banner("Längster Handelsweg!", "%s · %d Straßen" % [_name(int(d.player)), int(d.length)], _color(int(d.player)), 0.3, BANNER_HOLD_LONG, "road", int(d.player))
		"largest_army":
			_show_banner("Stärkste Wache!", "%s · %d Wächter" % [_name(int(d.player)), int(d.count)], _color(int(d.player)), 0.3, BANNER_HOLD_LONG, "guard", int(d.player))
		"dev_played":
			var t := str(d.type)
			showcase(int(d.player), "card", Res.DEV_NAMES.get(t, t), Res.DEV_TEXTS.get(t, ""), t)
		"ability":
			var ab: Dictionary = game.players[int(d.player)].ability()
			# Ohne Erklärtext (Mattis 19.12.); nachlesen kann man ihn in Lobby und Aktionsleiste.
			showcase(int(d.player), "ability", str(ab.get("name", "Volksfähigkeit")), "", str(ab.get("id", "")))
			var paid := _res_list(d.get("paid", []))
			if not paid.is_empty():
				_fly_cards(paid.slice(0, 4), _res_source(int(d.player)), _bank_pos, -1, 0.0, [], int(d.player))
			_fly_res(_res_list(d.get("gained", [])), _bank_pos, int(d.player), 0.12)
		"dev_bought":
			# Verdeckte Karte fliegt von der Bank zum Käufer (was es ist, bleibt geheim).
			_fly_cards([-1], _bank_pos, _banner_of(int(d.player)), int(d.player))
	if kind in ["built", "longest_road", "largest_army", "win", "dev_played"]:
		_check_vp.call_deferred()


func _name(p: int) -> String:
	if game == null or p < 0 or p >= game.players.size():
		return ""
	return str(game.players[p].display_name())


func _color(p: int) -> Color:
	if game == null or p < 0 or p >= game.players.size():
		return UiTheme.GOLD
	return game.players[p].color()


func _res_list(counts: Array) -> Array:
	var out: Array = []
	for r in counts.size():
		for i in int(counts[r]):
			out.append(r)
	return out


# --- Ziele in der Anzeige ---------------------------------------------------------

func _rect_center(r: Rect2) -> Vector2:
	return r.position + r.size * 0.5


func _banner_of(p: int) -> Callable:
	return func() -> Vector2:
		if hud != null and hud.has_method("player_rect"):
			var r: Rect2 = hud.player_rect(p)
			if r.size != Vector2.ZERO:
				return _rect_center(r)
		return Vector2(80 + 260 * p, 56)


func _hand_or_banner(p: int) -> Callable:
	var banner := _banner_of(p)
	return func() -> Vector2:
		if hud != null and hud.has_method("hand_rect") and game != null and p == int(game.active):
			var r: Rect2 = hud.hand_rect()
			if r.size != Vector2.ZERO:
				return _rect_center(r)
		return banner.call()


## Klau-Minispiel: Zielpunkt der gezogenen Karte (Münze von r in Hand oder Leiste, verdeckt die Hand oder Tafel).
func steal_target(p: int, r: int) -> Callable:
	return _res_target(p, r) if r >= 0 else _hand_or_banner(p)


## Die Karte des Klau-Minispiels kommt nach delay Sekunden an: Dort ruht die Münze kurz, dann zählt die Zahl hoch
## (bis dahin hält die Anzeige den Rohstoff zurück wie bei jedem Flug). Ohne Bewegung oder verdeckt: sofort.
func _steal_arrival(p: int, r: int, delay: float) -> void:
	_count("trade")
	if r < 0 or reduced():
		return
	var to := _res_target(p, r)
	if _launch(r, to.call(), to, delay, false, "", p, r):
		_last_flyer.dur = 0.05


## Ziel einer Rohstoffmünze r für Spieler p: die Münze in der eigenen Hand unten (wenn sie p zeigt), sonst die
## Münze in seiner offenen Leiste, sonst seine Tafel. Wird jedes Bild neu gefragt (die Hand kann wechseln).
func _res_target(p: int, r: int) -> Callable:
	var banner := _banner_of(p)
	return func() -> Vector2:
		if hud != null and r >= 0:
			if hud.has_method("hand_coin_anchor"):
				var h: Vector2 = hud.hand_coin_anchor(p, r)
				if h.is_finite():
					return h
			if open_res() and hud.has_method("res_anchor"):
				var a: Vector2 = hud.res_anchor(p, r)
				if a.is_finite():
					return a
		return banner.call()

## Größe, in der die Anzeige ihr Symbol für eine Münze r von Spieler p zeichnet (eigene Einheiten, vor einer
## Verkleinerung der Hand): Danach wählt Res.icon die Fassung des Bilds (coin_image). 0 = kein Symbol, nur die Tafel.
func _res_target_px(p: int, r: int) -> Callable:
	return func() -> float:
		if hud == null or r < 0:
			return 0.0
		if hud.has_method("hand_coin_anchor") and hud.hand_coin_anchor(p, r).is_finite():
			return float(hud.RES_COIN) if "RES_COIN" in hud else 0.0
		if open_res() and hud.has_method("res_anchor"):
			return ResStrip.COIN
		return 0.0


## Durchmesser (Bildpunkte) des Symbols der Anzeige, auf dem eine Münze r für Spieler p landet (0 = kein Symbol, nur
## die Tafel). Die Hand kann verkleinert sein (UI 125 %): gefragt wird die Anzeige selbst, jedes Bild neu.
func _res_target_d(p: int, r: int) -> Callable:
	var px := _res_target_px(p, r)
	return func() -> float:
		if hud == null or r < 0:
			return 0.0
		if hud.has_method("hand_coin_d"):
			var d: float = hud.hand_coin_d(p, r)
			if d > 0.0:
				return d
		if open_res() and hud.has_method("res_coin_d") and not (hud.has_method("hand_coin_anchor") and hud.hand_coin_anchor(p, r).is_finite()):
			var d: float = hud.res_coin_d(p, r)
			if d > 0.0:
				return d
		return px.call()


## Freier Platz (Bildpunkte) links neben der Münze der Anzeige, auf der eine Münze r für Spieler p landet: so weit
## darf ihr Stapel dorthin rücken. INF = keine Münze, nur die Tafel (dort ist Platz).
func _res_target_room(p: int, r: int) -> Callable:
	return func() -> float:
		if hud == null or r < 0 or not hud.has_method("res_room"):
			return INF
		if hud.has_method("hand_coin_anchor") and hud.hand_coin_anchor(p, r).is_finite():
			return hud.res_room(p, r)
		if open_res() and hud.has_method("res_anchor"):
			return hud.res_room(p, r)
		return INF


## So weit (Bildpunkte) darf eine wartende Münze r für Spieler p neben ihrem Symbol nach oben rücken (Hand; in der
## Leiste 0).
func _res_target_lift(p: int, r: int) -> Callable:
	return func() -> float:
		if hud == null or r < 0 or not hud.has_method("res_lift"):
			return 0.0
		return hud.res_lift(p, r)


## Größenfaktor, mit dem die Anzeige das Symbol für Rohstoff r von Spieler p gerade zeichnet (Puls, sonst 1).
func _res_target_pulse(p: int, r: int) -> Callable:
	return func() -> float:
		if hud == null or r < 0 or not hud.has_method("res_pulse"):
			return 1.0
		return hud.res_pulse(p, r)


## Feld der Münze r in der Hand, wenn sie Spieler p zeigt (sonst null): Seine Plakette zeichnen die Effekte.
func _res_target_coin(p: int, r: int) -> Callable:
	return func() -> Control:
		if hud == null or r < 0 or not hud.has_method("hand_coin"):
			return null
		return hud.hand_coin(p, r)


## Start einer Karte, die Spieler p abgibt: seine Hand unten (wenn sie ihn zeigt), sonst seine Tafel.
func _res_source(p: int) -> Callable:
	var banner := _banner_of(p)
	return func() -> Vector2:
		if hud != null and hud.has_method("hand_rect") and hud.get("_hand_player") == p:
			var r: Rect2 = hud.hand_rect()
			if r.size != Vector2.ZERO:
				return _rect_center(r)
		return banner.call()

## Rohstoffe, die gerade zu Spielern unterwegs sind: [Spieler][Rohstoff]. Die Anzeige zieht sie vom Spielstand ab,
## damit jede Zahl erst beim Ankommen ihres Symbols hochzählt. Fliegt nichts (mehr), stimmt die Anzeige genau.
func held() -> Array:
	var n: int = game.players.size() if game != null else 0
	var out: Array = []
	for i in n:
		out.append(Res.empty())
	for f in _flyers:
		if f.active and int(f.get("hold_p", -1)) >= 0 and int(f.hold_p) < n and int(f.hold_r) >= 0:
			out[f.hold_p][f.hold_r] += int(f.hold_n)
	if yield_seq != null:
		var pend: Array = yield_seq.pending()
		for i in mini(n, pend.size()):
			for r in Res.COUNT:
				out[i][r] += int(pend[i][r])
	return out

## Hat sich geändert, was unterwegs ist (angekommen, abgebrochen)? Dann die Anzeige nachziehen.
func _sync_held() -> void:
	var h := held()
	if h == _held_last:
		return
	_held_last = h
	if hud != null and hud.has_method("refresh_held"):
		hud.refresh_held()

## Bricht alle Flüge ab (Laden, Partieende): die Anzeige zeigt sofort den Spielstand.
func cancel_flights() -> void:
	for f in _flyers:
		f.active = false
		f.node.visible = false
		f.node.z_index = 0
	_lift_plaques()
	_cover_symbols()
	if yield_seq != null:
		yield_seq.finish()
		gains.dismiss()
	_sync_held()

func _sees(p: int) -> bool:
	return can_see.is_valid() and bool(can_see.call(p))


## Diebstahl offen zeigen? Bei „Rohstoffe offen“ immer, sonst nur wenn der Bildschirm Dieb oder Opfer gehört.
func open_res() -> bool:
	return hud != null and bool(hud.get("open_res"))


func stolen_open(thief: int, victim: int) -> bool:
	return open_res() or _sees(thief) or _sees(victim)


func _bank_pos() -> Vector2:
	var s := _root.size if _root.size != Vector2.ZERO else Vector2(1280, 720)
	return Vector2(s.x - 70, s.y * 0.42)


# --- Fliegende Karten (Ertrag, Handel) ---------------------------------------------

func _make_flyer() -> Dictionary:
	var node := Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size = CARD_SIZE
	node.pivot_offset = CARD_SIZE * 0.5
	node.visible = false
	# Weicher Schatten unter der Münze: wandert mit der Flughöhe nach unten weg.
	var shadow := Panel.new()
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = UiTheme.INK
	ssb.anti_aliasing_size = 2.5
	shadow.add_theme_stylebox_override("panel", ssb)
	node.add_child(shadow)
	var bg := Panel.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.size = CARD_SIZE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.PARCHMENT
	sb.border_color = UiTheme.INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(UiTheme.R_XS)
	bg.add_theme_stylebox_override("panel", sb)
	node.add_child(bg)
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = Vector2(3, 7)
	icon.size = Vector2(CARD_SIZE.x - 6, CARD_SIZE.x - 6)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.add_child(icon)
	_root.add_child(node)
	return {"node": node, "bg": bg, "sb": sb, "icon": icon, "shadow": shadow, "ssb": ssb, "active": false, "idx": _flyers.size()}


## Bild einer fliegenden Münze von Rohstoff r, die auf einem Symbol landet, das die Anzeige symbol_px groß zeichnet:
## genau die Textur, die die Anzeige dort nimmt (Res.icon – in der Hand die volle, in der Leiste die einfache
## Fassung). So wird die Münze am Ziel zum Symbol, ohne dass ein anderes Bild erscheint. symbol_px <= 0: kein Symbol.
static func coin_image(r: int, symbol_px: float) -> Texture2D:
	var tex: Texture2D = Res.icon(r)
	if tex is Res.ResIcon:
		return tex.pick(Vector2(symbol_px, symbol_px)) if symbol_px > 0.0 else tex.full
	return tex


func _free_flyer():
	for f in _flyers:
		if not f.active:
			return f
	return null


## Startet eine Karte: r = Rohstoff (-1 = verdeckt), card = mit Kartenrahmen (Handel) oder nur Symbol (Ertrag).
## hold_p >= 0: die Karte ist für Spieler hold_p unterwegs (Rohstoff hold_r, sonst r; hold_n Stück) – seine Anzeige
## zählt erst beim Ankommen hoch. Kein freier Platz im Pool: false, dann gilt die Karte als sofort angekommen.
func _launch(r: int, from: Vector2, to_fn: Callable, delay: float, card: bool, counter_key: String, hold_p := -1, hold_r := -1, hold_n := 1) -> bool:
	var f = _free_flyer()
	if f == null:
		return false
	f.active = true
	f.t = 0.0
	f.delay = delay
	f.dur = FLY_SECONDS
	f.arrive = Callable()
	f.seq = false
	f.rest = 0.0
	f.merge = -1.0
	f.stack = -1.0
	f.from_fn = Callable()
	f.px_fn = Callable()
	f.docked = false
	f.out_fn = Callable()
	f.out_p = -1
	f.fresh = false
	f.src_coin_fn = Callable()
	# Offene Rohstoffe für einen Spieler warten neben ihrem Symbol und stapeln sich dort; rest_d_fn: Größe des Symbols
	# am Ziel, room_fn und lift_fn: freier Platz daneben, pulse_fn: Größenfaktor des Symbols (Puls), coin_fn: sein
	# Feld in der Hand (Plakette).
	f.rests = r >= 0 and hold_p >= 0
	f.lift_fn = _res_target_lift(hold_p, hold_r if hold_r >= 0 else r) if f.rests else Callable()
	f.pulse_fn = _res_target_pulse(hold_p, hold_r if hold_r >= 0 else r) if f.rests else Callable()
	f.coin_fn = _res_target_coin(hold_p, hold_r if hold_r >= 0 else r) if f.rests else Callable()
	f.rest_d_fn = _res_target_d(hold_p, hold_r if hold_r >= 0 else r) if f.rests else Callable()
	f.px_fn = _res_target_px(hold_p, hold_r if hold_r >= 0 else r) if f.rests else Callable()
	f.room_fn = _res_target_room(hold_p, hold_r if hold_r >= 0 else r) if f.rests else Callable()
	f.to_now = to_fn.call()
	f.node.z_index = 0
	f.hold_p = hold_p
	f.hold_r = hold_r if hold_r >= 0 else r
	f.hold_n = hold_n
	f.node.modulate.a = 0.0
	_last_flyer = f
	f.r = r
	f.from = from
	f.to_fn = to_fn
	f.key = counter_key
	# Rohstoffe fliegen als Münze in Rohstofffarbe mit Logo (wie in Hand und offener Leiste);
	# verdeckte Karten (r < 0) bleiben ein Kartenrücken. card ist nur noch für Verdecktes von Bedeutung.
	f.bg.visible = true
	var coin := r >= 0
	var d := COIN_D
	var sd := Vector2(d, d) if coin else CARD_SIZE
	f.ssb.set_corner_radius_all(int(d) if coin else 5)
	f.shadow.size = sd
	f.shadow.pivot_offset = sd * 0.5
	f.shadow.position = (CARD_SIZE - sd) * 0.5
	f.shadow.modulate.a = 0.0
	# Die Münze ist genau das Bild, das auch die Anzeige am Ziel zeichnet (coin_image): kein eigener Rahmen, keine
	# eigene Fläche. Verdeckt = Kartenrückseite; nur ohne deren Bild bleibt die schlichte Holzkarte.
	var img: Texture2D = coin_image(r, f.px_fn.call() if f.rests else 0.0) if coin else GameCard.texture("back")
	f.sb.bg_color = UiTheme.WOOD_LIGHT
	f.sb.border_color = UiTheme.INK
	f.sb.set_border_width_all(2)
	f.sb.set_corner_radius_all(UiTheme.R_XS)
	f.bg.size = CARD_SIZE
	f.bg.position = Vector2.ZERO
	f.bg.visible = img == null
	f.icon.visible = img != null
	f.icon.texture = img
	f.icon.position = (CARD_SIZE - Vector2(d, d)) * 0.5 if coin else Vector2.ZERO
	f.icon.size = Vector2(d, d) if coin else CARD_SIZE
	f.node.position = from - CARD_SIZE * 0.5
	f.node.scale = Vector2.ONE * 0.3
	f.node.visible = false
	return true


## Karten von from_fn nach to_fn (Handel, Bank, verdeckter Diebstahl). giver >= 0: Spieler, der sie abgibt – steht
## ihr Symbol in seiner Anzeige, brechen sie von dort auf (_from_symbol). real: die echten Rohstoffe der Karten (für
## verdeckte Karten), damit die Anzeige des Empfängers sie bis zum Ankommen zurückhält.
func _fly_cards(list: Array, from_fn: Callable, to_fn: Callable, receiver: int, extra_delay := 0.0, real: Array = [], giver := -1) -> void:
	if list.is_empty():
		return
	_count("trade")
	var from: Vector2 = from_fn.call()
	var key := "p%d" % receiver
	if reduced():
		_bump_counter(key, to_fn.call(), list.size())
		return
	var step := minf(0.06, FLY_STAGGER / maxf(1.0, list.size() - 1))
	for i in list.size():
		var hr := int(real[i]) if i < real.size() else int(list[i])
		if _launch(int(list[i]), from + Vector2(6 * i, 0), to_fn, extra_delay + step * i, true, key, receiver if hr >= 0 else -1, hr):
			_from_symbol(_last_flyer, giver, int(list[i]))

## Offene Rohstoffmünzen zu Spieler receiver: jede fliegt zu ihrer Münze (Hand oder offene Leiste), die dort beim
## Ankommen hochzählt und kurz aufleuchtet. total > Anzahl: die letzte Münze trägt den Rest (Handelsmonopol).
func _fly_res(list: Array, from_fn: Callable, receiver: int, extra_delay := 0.0, total := -1, giver := -1) -> void:
	if list.is_empty() or receiver < 0:
		return
	_count("trade")
	if reduced():
		return  # ohne Bewegung: die Zahl springt sofort, die Münze leuchtet auf
	var from: Vector2 = from_fn.call()
	var step := minf(0.08, FLY_STAGGER / maxf(1.0, list.size() - 1))
	var rest := total - list.size() if total > list.size() else 0
	for i in list.size():
		var r := int(list[i])
		var n := 1 + (rest if i == list.size() - 1 else 0)
		if _launch(r, from + Vector2(6 * i, 0), _res_target(receiver, r), extra_delay + step * i, false, "", receiver, r, n):
			_from_symbol(_last_flyer, giver, r)

## Startpunkt einer Ertragsmünze: zwischen Feldmitte und Gebäude, jedes Bild neu aus der Brettlage (die Kamera darf
## sich bewegen). Mehrere Münzen für dasselbe Gebäude (Stadt: 2) starten nebeneinander statt aufeinander:
## i = wievielte von n.
func field_source(hi: int, v: int, i: int, n: int) -> Callable:
	var side := (float(i) - float(n - 1) * 0.5) * 16.0
	return func() -> Vector2:
		if view == null or not is_instance_valid(view):
			return Vector2.INF
		return (view.screen_pos("hex", hi) as Vector2).lerp(view.screen_pos("vertex", v), 0.6) + Vector2(side, 0.0)


## Wievielte Münze für dasselbe Gebäude ist jobs[i] (jobs: [Feld, Ecke, …]) und wie viele sind es?
func _twin(jobs: Array, i: int) -> int:
	var n := 0
	for k in i:
		if int(jobs[k][0]) == int(jobs[i][0]) and int(jobs[k][1]) == int(jobs[i][1]):
			n += 1
	return n


func _twins(jobs: Array, i: int) -> int:
	var n := 0
	for j in jobs:
		if int(j[0]) == int(jobs[i][0]) and int(j[1]) == int(jobs[i][1]):
			n += 1
	return n


## Ertrag der zweiten Siedlung: je angrenzendem Feld fliegt sein Rohstoff vom Feld über die Siedlung zum Spieler.
func _start_yield(p: int, v: int, gained: Array) -> void:
	if game == null or view == null or reduced():
		return
	var left: Array = gained.duplicate()
	var i := 0
	for hi in game.board.vertices[v].hexes:
		var h = game.board.hexes[hi]
		if not h.land or not Res.TERRAIN_RES.has(h.terrain):
			continue
		var r: int = Res.TERRAIN_RES[h.terrain]
		if int(left[r]) <= 0:
			continue
		left[r] = int(left[r]) - 1
		var from_fn := field_source(hi, v, 0, 1)
		if _launch(r, from_fn.call(), _res_target(p, r), 0.25 + 0.14 * i, false, "", p, r):
			_last_flyer.dur = YIELD_FLY_SECONDS
			_last_flyer.from_fn = from_fn
		i += 1
	if i > 0:
		_count("production")

## Ertrag eines Wurfs als Liste [Feld, Ecke, Spieler, Rohstoff], je Karte ein Eintrag – genau so viele, wie die
## Spiellogik verteilt hat (gains): Städte 2, Waldläufer am Sturmfeld ihr Passiv, bei knapper Bank nur der Rest.
func production_jobs(sum: int, gains: Array) -> Array:
	var out: Array = []
	if game == null:
		return out
	var left: Array = []
	for g in gains:
		left.append((g as Array).duplicate())
	for hi in game.board.hexes.size():
		var h = game.board.hexes[hi]
		if not h.land or int(h.number) != sum or not Res.TERRAIN_RES.has(h.terrain):
			continue
		var r: int = Res.TERRAIN_RES[h.terrain]
		var storm: bool = hi == int(game.storm_hex)
		for v in h.vertices:
			if v < 0 or not game.buildings.has(v):
				continue
			var b = game.buildings[v]
			var pi := int(b.player)
			if pi < 0 or pi >= left.size():
				continue
			var n := 2 if bool(b.get("city", false)) else 1
			if storm:
				n = int(game.players[pi].mod("storm_yield_per_building", 0))
			n = mini(n, int(left[pi][r]))
			left[pi][r] = int(left[pi][r]) - n
			for k in n:
				out.append([hi, int(v), pi, r])
	return out


## Ertrag ohne Würfel-Sequenz (Faktor 0): alle Symbole fliegen gleich los, kurz gestaffelt.
func _production(gains: Array) -> void:
	if game == null or view == null:
		return
	var jobs := production_jobs(_last_sum, gains)
	if jobs.is_empty():
		return
	_count("production")
	if reduced():
		return
	var step := minf(0.05, FLY_STAGGER / maxf(1.0, jobs.size() - 1))
	for i in jobs.size():
		var job: Array = jobs[i]
		var r := int(job[3])
		var p := int(job[2])
		var from_fn := field_source(int(job[0]), int(job[1]), _twin(jobs, i), _twins(jobs, i))
		if _launch(r, from_fn.call(), _res_target(p, r), step * i, false, "", p, r):
			_last_flyer.from_fn = from_fn


## Zähler „+n“ am Ziel: zählt bei jeder ankommenden Karte hoch.
func _bump_counter(key: String, at: Vector2, n := 1) -> void:
	var c = _counters.get(key)
	if c == null:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", UiTheme.font_title())
		l.add_theme_font_size_override("font_size", UiTheme.FS_LEAD)
		l.add_theme_color_override("font_color", UiTheme.GOLD)
		l.add_theme_color_override("font_outline_color", UiTheme.INK)
		l.add_theme_constant_override("outline_size", 6)
		_root.add_child(l)
		c = {"label": l, "n": 0, "t": -1.0, "dur": 0.55}
		_counters[key] = c
	if c.t < 0.0:
		c.n = 0
	c.n += n
	c.t = 0.0
	c.at = at
	c.label.text = "+%d" % c.n
	c.label.visible = true
	c.label.pivot_offset = c.label.get_combined_minimum_size() * 0.5
	c.label.scale = Vector2.ONE * 1.35


func _update_flyers(delta: float) -> void:
	var seq_speed: float = yield_seq.speed if yield_seq != null and yield_seq.busy else 1.0
	for f in _flyers:
		if not f.active:
			continue
		# Flüge der Würfel-Sequenz laufen in deren Tempo (A beschleunigt), alle anderen mit der Spielgeschwindigkeit.
		# Das Tempo ändert nur, wie schnell die Zeit des Flugs läuft: Die Bahn bleibt in jedem Tempo gleich weich.
		var step: float = delta * (seq_speed if bool(f.seq) else Tempo.rate())
		if not bool(f.seq) and f.t >= f.delay and f.t < f.delay + f.dur:
			# Schnelles Spieltempo kürzt Warten und Ruhen, den Flug selbst nur bis FLY_MIN_REAL: Darunter bleiben zu
			# wenige Bilder für eine weiche Bahn (bei „Sehr schnell“ sonst 9 Bilder für den ganzen Bildschirm).
			step = minf(step, delta * maxf(1.0, f.dur / FLY_MIN_REAL))
		# Eine Münze, die von einem Symbol aufbricht, liegt im ersten Bild noch genau darauf.
		if bool(f.get("fresh", false)):
			f.fresh = false
			step = 0.0
		f.t += step
		var t: float = f.t - f.delay
		# Start und Ziel jedes Bild neu: Schwenkt die Kamera oder wandert die Tafel, zieht der Bogen ohne Sprung mit.
		if f.from_fn.is_valid():
			var fr: Vector2 = f.from_fn.call()
			if fr.is_finite():
				f.from = fr
		# Bricht die Münze von einem Symbol der Anzeige auf (bezahlen, tauschen, abgeben)? Dann sein Durchmesser.
		var out_d: float = f.out_fn.call() if f.out_fn.is_valid() else 0.0
		if t < 0.0:
			# Bis sie losfliegt, liegt sie deckungsgleich auf ihrem Symbol: nichts erscheint, nichts springt.
			if out_d > 0.0:
				_place_on_symbol(f, out_d)
			continue
		var to: Vector2 = f.to_fn.call()
		if not to.is_finite():
			to = f.from
		f.to_now = to
		var k := clampf(t / f.dur, 0.0, 1.0)
		var rest_scale := REST_SCALE
		var off := Vector2.ZERO
		# Durchmesser des Symbols der Anzeige am Ziel (0 = dort ist keins, nur die Tafel).
		var symbol_d := 0.0
		var shade := 1.0
		if bool(f.rests):
			var td: float = f.rest_d_fn.call() if f.rest_d_fn.is_valid() else 0.0
			symbol_d = td
			if td > 0.0:
				# Die Münze landet in genau der Größe des Symbols, neben dem sie wartet.
				rest_scale = td / COIN_D
				# Sie zeigt das Bild des Symbols am Ziel; wechselt das Ziel im Flug (Hand statt Leiste), ab da das neue.
				# Von einem Symbol aufgebrochen behält sie dessen Bild bis zur Mitte des Flugs (dort ist sie am schnellsten).
				if out_d <= 0.0 or k >= 0.5:
					var px_fn: Callable = f.get("px_fn", Callable())
					var img := coin_image(int(f.r), px_fn.call() if px_fn.is_valid() else td)
					if f.icon.texture != img:
						f.icon.texture = img
			# Warten schon Münzen am selben Ziel, legt sich diese obenauf (ein Stück näher am Symbol, nur so weit Platz
			# ist). Ihr Platz steht mit der Landung fest: Wer wartet, rückt nicht mehr.
			if k < 1.0:
				var rank := float(_stack_rank(f))
				f.stack = rank if f.stack < 0.0 else lerpf(f.stack, rank, 1.0 - exp(-step * 14.0))
			elif f.stack < 0.0:
				f.stack = 0.0
			var room: float = f.room_fn.call() if f.room_fn.is_valid() else INF
			var lift: float = f.lift_fn.call() if f.lift_fn.is_valid() else 0.0
			var land_d := td if td > 0.0 else COIN_D * rest_scale
			# Beim Nachfedern nach der Landung ist die wartende Münze kurz etwas größer: Um so viel ist weniger frei.
			room -= land_d * CoinFlight.REST_PULSE * 0.5
			off = CoinFlight.stack_offset(f.stack, land_d, room, lift)
			f.node.z_index = int(round(f.stack))
		var at: Vector2
		var size := rest_scale
		var alpha := 1.0
		var rot := 0.0
		var high := 0.0
		if k < 1.0:
			at = CoinFlight.pos(f.from, to + off, k)
			size = CoinFlight.size(k, rest_scale)
			alpha = CoinFlight.alpha(k)
			rot = CoinFlight.lean(k, f.from, to)
			high = CoinFlight.height(k)
			if out_d > 0.0:
				# Aus dem Symbol heraus: Sie beginnt deckend in seiner Größe und Lage (kein Aufploppen, kein Einblenden) und
				# wächst im Abheben weich auf Fluggröße; ihr Schatten erscheint erst mit der Höhe.
				var o := CoinFlight.sink(k / 0.4)
				size = lerpf(out_d / COIN_D, lerpf(1.0 + 0.14 * high, rest_scale, smoothstep(0.45, 1.0, k)), o)
				alpha = 1.0
				shade = o
		elif bool(f.rests) and f.rest < REST_WAIT:
			# Angekommen: Ein offener Rohstoff wartet kurz neben seinem Symbol, erst danach zählt die Zahl hoch (A-19).
			f.rest += step
			var rr := CoinFlight.rest(f.rest / REST_WAIT)
			# Das Nachfedern hebt kleine Münzen (Leiste) entsprechend weniger: Sie bleiben in ihrer Zeile.
			at = to + off + Vector2(0.0, -rr.x * rest_scale)
			size = rest_scale * rr.y
		elif symbol_d > 0.0:
			# Hineingleiten: Die Münze wird zum Symbol der Anzeige – deckend und mit demselben Bild gleitet sie weich auf
			# seine Mitte und seine Größe (pulsiert es noch von der Münze davor, auf genau diese Größe). Ein Bild lang
			# liegt sie deckungsgleich darauf (docked), im nächsten übernimmt das Symbol (es pulsiert, die Zahl springt)
			# und die Münze ist weg: kein Überblenden, kein Doppelbild, kein Bildpunkt des Münzbilds ändert sich.
			if bool(f.docked):
				_arrived(f, to)
				f.active = false
				f.node.visible = false
				f.node.z_index = 0
				continue
			f.merge = 0.0 if f.merge < 0.0 else f.merge + step
			if f.merge >= CoinFlight.MERGE_SECONDS:
				f.docked = true
			var s := CoinFlight.sink(f.merge / CoinFlight.MERGE_SECONDS)
			var grow: float = f.pulse_fn.call() if f.pulse_fn.is_valid() else 1.0
			at = (to + off).lerp(to, s)
			size = lerpf(rest_scale, symbol_d * grow / COIN_D, s)
			shade = 1.0 - s
		else:
			# Kein Symbol am Ziel (nur die Tafel): Im selben Bild zählt die Zahl hoch, die Münze verblasst in der Tafel.
			if f.merge < 0.0:
				f.merge = 0.0
				_arrived(f, to)
			else:
				f.merge += step
			if f.merge >= CoinFlight.MERGE_SECONDS:
				f.active = false
				f.node.visible = false
				f.node.z_index = 0
				continue
			var m := CoinFlight.merge(f.merge / CoinFlight.MERGE_SECONDS)
			at = (to + off).lerp(to, m.x)
			size = rest_scale * m.y
			alpha = m.z
		f.node.visible = true
		f.node.position = at - CARD_SIZE * 0.5
		f.node.scale = Vector2.ONE * size
		f.node.modulate.a = alpha
		# Nie genau 0: Sonst rückt Godot die Münze beim Zeichnen auf ganze Einheiten (pixel_xform.gd) – sie läge neben
		# dem Symbol, in das sie gleitet.
		f.node.rotation = rot if absf(rot) > PixelXform.FREE else PixelXform.FREE
		var sh := CoinFlight.shadow(high)
		# Beim Hineingleiten zieht sich der Schatten unter die Münze zurück: Das Symbol der Anzeige wirft keinen.
		f.shadow.position = (CARD_SIZE - f.shadow.size) * 0.5 + Vector2(0.0, sh.x * shade / maxf(size, 0.2)).rotated(-rot)
		f.shadow.scale = Vector2.ONE * sh.y
		f.shadow.modulate.a = sh.z * shade
	_lift_plaques()
	_cover_symbols()


## Symbole, von denen Münzen aufbrechen (hud.res_cover). Auf dem Symbol liegt immer genau ein deckendes Bild, damit
## sich in keinem Bild ein Bildpunkt ändert, bevor sich etwas bewegt:
## - Warten Münzen darauf (gestaffelter Start), ist nur die nächste zu sehen; die Anzeige zeichnet ihr Symbol nicht.
## - Hebt eine ab, blendet das Symbol darunter weich wieder ein (COVER_K des Flugs) – in voller Farbe, solange noch
##   weitere warten, sonst so, wie die Anzeige es jetzt zeigt (auch leer und grau). Die wartenden bleiben unsichtbar,
##   bis die nächste dran ist: Dann tauscht sie im selben Bild mit dem (gleich aussehenden) Symbol.
func _cover_symbols() -> void:
	if hud == null or not hud.has_method("res_cover"):
		return
	var now := {}
	for f in _flyers:
		if not f.active or not (f.out_fn as Callable).is_valid() or int(f.get("out_p", -1)) < 0:
			continue
		var k := clampf((f.t - f.delay) / f.dur, 0.0, 1.0)
		var waits: bool = f.t < f.delay
		if not waits and k >= COVER_K:
			continue
		var key := Vector2i(int(f.out_p), int(f.r))
		if not now.has(key):
			now[key] = {"a": 1.0, "lift": false, "wait": []}
		if waits:
			now[key].wait.append(f)
		else:
			now[key].lift = true
			# Nach dem Weg der Münze, nicht nach der Zeit: Sobald sie einen schmalen Rand des Symbols freigibt, ist es
			# darunter wieder ganz da (sonst sähe man dort kurz die leere Tafel).
			var moved: float = (f.node.position + CARD_SIZE * 0.5).distance_to(f.from)
			now[key].a = minf(now[key].a, smoothstep(0.0, COVER_MOVE * maxf(1.0, float(f.out_fn.call())), moved))
	for key in _covered:
		if not now.has(key):
			hud.res_cover(key.x, key.y, 1.0, false)
	for key in now:
		var g: Dictionary = now[key]
		var next = null
		for f in g.wait:
			f.node.visible = false
			if next == null or f.delay - f.t < next.delay - next.t:
				next = f
		if bool(g.lift):
			hud.res_cover(key.x, key.y, g.a, not g.wait.is_empty())
		else:
			next.node.visible = true
			hud.res_cover(key.x, key.y, 0.0, false)
	_covered = now


## Anteil des Flugs, nach dem eine abhebende Münze ihr Symbol sicher nicht mehr verdeckt.
const COVER_K := 0.12
## Weg der abhebenden Münze (Anteil des Symboldurchmessers), über den das Symbol darunter wieder einblendet.
const COVER_MOVE := 0.03


## Legt eine Münze, die gleich von einem Symbol der Anzeige aufbricht, deckungsgleich darauf (d = sein Durchmesser).
func _place_on_symbol(f: Dictionary, d: float) -> void:
	f.node.visible = true
	f.node.position = (f.from as Vector2) - CARD_SIZE * 0.5
	f.node.scale = Vector2.ONE * d / COIN_D
	f.node.modulate.a = 1.0
	f.node.rotation = PixelXform.FREE
	f.shadow.modulate.a = 0.0


## Die Münze f bricht vom Symbol für Rohstoff r in der Anzeige von Spieler p auf (bezahlen, tauschen, abgeben),
## falls dort eins steht: Sie beginnt als dieses Symbol – dasselbe Bild, dieselbe Größe und Lage –, statt irgendwo
## aufzuploppen. Ohne Symbol (verdeckte Rohstoffe) bleibt es beim Start an Hand oder Tafel.
func _from_symbol(f: Dictionary, p: int, r: int) -> void:
	if p < 0 or r < 0:
		return
	var d_fn := _res_target_d(p, r)
	var d: float = d_fn.call()
	if d <= 0.0:
		return
	f.out_fn = d_fn
	f.out_p = p
	f.fresh = true
	f.from_fn = _res_target(p, r)
	f.from = f.from_fn.call()
	f.src_coin_fn = _res_target_coin(p, r)
	f.icon.texture = coin_image(r, _res_target_px(p, r).call())
	_place_on_symbol(f, d)
	_cover_symbols()


## Plaketten der Hand: Kommt eine Münze auf einer Münze der Hand an oder bricht von ihr auf, zeichnen die Effekte
## deren Zahl-Plakette selbst, über der fliegenden Münze (das Feld lässt sie so lange weg). So liegt die Münze
## während des ganzen Flugs unter der Zahl wie das Symbol, zu dem sie wird – bei der Übergabe springt nichts nach vorn.
func _lift_plaques() -> void:
	if _plaques == null:
		return
	var now: Array = []
	for f in _flyers:
		if not f.active:
			continue
		for fn in [f.get("coin_fn", Callable()), f.get("src_coin_fn", Callable())]:
			if not (fn as Callable).is_valid():
				continue
			var c = fn.call()
			if c != null and is_instance_valid(c) and c.is_visible_in_tree() and not now.has(c) and _plain(c):
				now.append(c)
	for c in _lifted:
		if is_instance_valid(c) and not now.has(c):
			c.plaque_lifted = false
	for c in now:
		c.plaque_lifted = true
	if not now.is_empty() or not _lifted.is_empty():
		_plaques.queue_redraw()
	_lifted = now


## Steht c unverändert im Bild (nichts darüber blendet es aus oder färbt es)? Nur dann sieht die Plakette, von den
## Effekten gezeichnet, genauso aus.
func _plain(c: CanvasItem) -> bool:
	var n: Node = c
	while n is CanvasItem:
		if not (n as CanvasItem).modulate.is_equal_approx(Color.WHITE) or not (n as CanvasItem).self_modulate.is_equal_approx(Color.WHITE):
			return false
		n = n.get_parent()
	return true


func _draw_plaques() -> void:
	var inv := PixelXform.drawn(_plaques).affine_inverse()
	for c in _lifted:
		if is_instance_valid(c) and c.is_visible_in_tree():
			_plaques.draw_set_transform_matrix(inv * PixelXform.drawn(c))
			c.draw_plaque(_plaques)


## Platz von f im Stapel an seinem Ziel: so viele Münzen kommen vor ihr dort an und warten noch.
func _stack_rank(f: Dictionary) -> int:
	var eta: float = f.delay + f.dur - f.t
	var n := 0
	for g in _flyers:
		if not g.active or not bool(g.rests) or g.merge >= 0.0 or int(g.idx) == int(f.idx):
			continue
		var geta: float = g.delay + g.dur - g.t
		if (geta < eta or (geta == eta and int(g.idx) < int(f.idx))) and (g.to_now as Vector2).distance_squared_to(f.to_now) < 4.0:
			n += 1
	return n


## Die Münze geht in der Anzeige auf: Ab jetzt zählt sie dort mit (hold), der Zähler springt, ein leiser Ton klingt.
func _arrived(f: Dictionary, to: Vector2) -> void:
	var rested: bool = f.rests
	f.hold_p = -1
	if f.key != "":
		_bump_counter(f.key, to)
	if f.arrive.is_valid():
		f.arrive.call()
	if rested:
		_tick()


## Leiser Ton je ankommender Münze; kommen mehrere kurz nacheinander, steigt die Tonhöhe wie beim Zählen.
func _tick() -> void:
	var audio := _audio()
	if audio == null or not audio.has_method("play"):
		return
	var now := Time.get_ticks_msec()
	if now - _tick_ms < TICK_GAP_MS:
		return
	_tick_run = _tick_run + 1 if now - _tick_ms < TICK_RUN_MS else 0
	_tick_ms = now
	audio.play("card_gain", -13.0, 0.92 + 0.045 * mini(_tick_run, 8))


func _update_counters(delta: float) -> void:
	for key in _counters:
		var c = _counters[key]
		if c.t < 0.0:
			continue
		c.t += delta
		var k: float = c.t / float(c.get("dur", 0.55))
		if k >= 1.0:
			c.t = -1.0
			c.label.visible = false
			continue
		c.label.scale = Vector2.ONE * lerpf(1.35, 1.0, minf(1.0, c.t / 0.14))
		c.label.position = c.at + Vector2(-c.label.size.x * 0.5, 18.0 - 18.0 * k)
		c.label.modulate.a = 1.0 if k < 0.7 else (1.0 - k) / 0.3


# --- Bauen: Fallen mit Stauchen und Strecken, Staubwolke ----------------------------

func _on_piece_added(node: Node3D, kind: String) -> void:
	if kind == "storm":
		_count("storm_piece")
	else:
		_count("drop")
	if reduced() or not is_instance_valid(node):
		return
	node.set_meta("fx_moving", true)
	_drops.append({"node": node, "base_y": node.position.y, "base_scale": node.scale, "t": 0.0, "kind": kind, "dusted": false})
	_apply_drop(_drops[-1])


func _apply_drop(d: Dictionary) -> void:
	var n: Node3D = d.node
	var t: float = d.t
	var s: Vector3 = d.base_scale
	if t < DROP_FALL:
		# Fallen (beschleunigt), dabei in die Länge gezogen.
		var k := t / DROP_FALL
		n.position.y = d.base_y + DROP_HEIGHT * (1.0 - k * k)
		var st := lerpf(1.0, 1.22, k)
		n.scale = Vector3(s.x / sqrt(st), s.y * st, s.z / sqrt(st))
	elif t < DROP_FALL + DROP_SQUASH:
		# Aufprall: breit gedrückt.
		var k := (t - DROP_FALL) / DROP_SQUASH
		n.position.y = d.base_y
		var sq := lerpf(1.22, 0.68, sin(k * PI * 0.5))
		n.scale = Vector3(s.x / sqrt(sq), s.y * sq, s.z / sqrt(sq))
		if not d.dusted:
			d.dusted = true
			if d.kind != "storm":
				_play_build_sound()
			if n.is_inside_tree():
				_puff(n.global_position, d.kind)
	else:
		# Nachfedern zur Ruhe (gedämpfte Schwingung).
		var k := clampf((t - DROP_FALL - DROP_SQUASH) / DROP_SETTLE, 0.0, 1.0)
		var sq := 1.0 - 0.32 * cos(k * PI * 2.5) * (1.0 - k) * (1.0 - k)
		n.position.y = d.base_y
		n.scale = Vector3(s.x / sqrt(sq), s.y * sq, s.z / sqrt(sq))


func _update_drops(delta: float) -> void:
	var done := false
	for i in range(_drops.size() - 1, -1, -1):
		var d: Dictionary = _drops[i]
		if not is_instance_valid(d.node):
			_drops.remove_at(i)
			continue
		d.t += delta
		if d.t >= DROP_FALL + DROP_SQUASH + DROP_SETTLE:
			d.node.position.y = d.base_y
			d.node.scale = d.base_scale
			d.node.remove_meta("fx_moving")
			_drops.remove_at(i)
			done = true
		else:
			_apply_drop(d)
	if done and view != null and view.has_method("rebatch"):
		view.rebatch()


## Ton-Autoload (Tests setzen audio_node selbst).
var audio_node: Node = null


func _audio() -> Node:
	if audio_node != null:
		return audio_node
	return get_node_or_null("/root/Audio") if is_inside_tree() else null


## Nächster wartender Bauton (beim Aufprall oder wenn er zu lange gewartet hat).
func _play_build_sound() -> void:
	if _build_sounds.is_empty():
		return
	var s: String = _build_sounds.pop_front().s
	var audio := _audio()
	if audio != null and s != "":
		audio.play(s)


func _age_build_sounds(delta: float) -> void:
	for b in _build_sounds:
		b.t += delta
	while not _build_sounds.is_empty() and float(_build_sounds[0].t) > BUILD_SOUND_WAIT:
		_play_build_sound()


static func make_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 10
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector3(0, 0.25, 0)
	p.spread = 90.0
	p.flatness = 0.7
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.1
	p.gravity = Vector3(0, -0.6, 0)
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(UiTheme.PARCHMENT, 0.95))
	ramp.set_color(1, Color(UiTheme.PARCHMENT_DIM, 0.0))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _puff_texture()
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Runde, weich auslaufende Wolkenflocke mit dunklem Comic-Rand (einmal erzeugt).
static func _puff_texture() -> Texture2D:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
			var c := Color(1, 1, 1, 0)
			if d < 0.78:
				c = Color(1, 1, 1, 1)
			elif d < 0.95:
				c = Color(0.45, 0.4, 0.35, 1)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _puff(at: Vector3, kind: String) -> void:
	if view == null or not view.is_inside_tree():
		return
	if _dust.is_empty():
		for i in DUST_POOL:
			var p := make_dust()
			view.add_child(p)
			_dust.append(p)
	var p: CPUParticles3D = _dust[_dust_next]
	_dust_next = (_dust_next + 1) % _dust.size()
	p.global_position = at + Vector3(0, 0.04, 0)
	p.amount = 14 if kind == "storm" else 10
	p.restart()
	p.emitting = true


# --- Sturm bei der 7 ----------------------------------------------------------------

func _build_storm() -> void:
	_storm_dark = ColorRect.new()
	_storm_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_storm_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_storm_dark.color = Color(0.03, 0.04, 0.09, 0.0)
	_storm_dark.visible = false
	_root.add_child(_storm_dark)
	_storm_cloud = Control.new()
	_storm_cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_storm_cloud.size = Vector2(360, 150)
	_storm_cloud.scale = Vector2.ONE * STORM_CLOUD_SCALE
	_storm_cloud.visible = false
	_storm_cloud.draw.connect(_draw_cloud)
	_root.add_child(_storm_cloud)
	_storm_bolt = Line2D.new()
	_storm_bolt.width = 6.0
	_storm_bolt.default_color = UiTheme.GOLD
	_storm_bolt.joint_mode = Line2D.LINE_JOINT_SHARP
	_storm_bolt.visible = false
	var edge := Line2D.new()
	edge.name = "Edge"
	edge.width = 11.0
	edge.default_color = UiTheme.INK
	edge.joint_mode = Line2D.LINE_JOINT_SHARP
	edge.show_behind_parent = true
	_storm_bolt.add_child(edge)
	_root.add_child(_storm_bolt)
	_storm_flash = ColorRect.new()
	_storm_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_storm_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_storm_flash.color = Color(1, 0.97, 0.85, 0.0)
	_storm_flash.visible = false
	_root.add_child(_storm_flash)


func _draw_cloud() -> void:
	# Comic-Gewitterwolke: überlappende Kreise, erst dunkler Rand, dann Füllung, oben ein heller Rand.
	var blobs := [[Vector2(70, 95), 52.0], [Vector2(140, 70), 66.0], [Vector2(220, 64), 60.0], [Vector2(290, 92), 50.0], [Vector2(180, 108), 52.0]]
	for b in blobs:
		_storm_cloud.draw_circle(b[0], b[1] + 6.0, UiTheme.INK)
	for b in blobs:
		_storm_cloud.draw_circle(b[0], b[1], Color("#4a4f63"))
	for b in blobs:
		_storm_cloud.draw_circle(b[0] + Vector2(-8, -12), b[1] * 0.55, Color("#6a7088"))


## banner: eigenes Banner „Sturm! Eine 7“ (ohne Würfel-Sequenz); mit Sequenz zeigt die Sturm-Tafel den Text.
## seconds: Dauer der Bildfolge über dem Sturmfeld (Würfel-Sequenz: im Tempo der Sequenz).
func _start_storm(banner := true, seconds := STORM_FLIP_SECONDS) -> void:
	_count("storm")
	var s := _root.size if _root.size != Vector2.ZERO else Vector2(1280, 720)
	if banner:
		_show_banner("Sturm! Eine 7", "Niemand muss abwerfen.", STORM_CLOTH, 0.24, BANNER_HOLD, "sturm")
	if reduced():
		return
	if storm_cloud.available() and game != null and int(game.storm_hex) >= 0:
		# Bildfolge über dem Feld statt der gezeichneten Wolke oben.
		storm_cloud.play(int(game.storm_hex), seconds)
		return
	_storm_t = 0.0
	_storm_dark.visible = true
	_storm_cloud.visible = true
	var cs := _storm_cloud.size * STORM_CLOUD_SCALE
	_storm_cloud.position = Vector2(s.x * 0.5 - cs.x * 0.5, -cs.y)
	# Kurzer Zickzack-Blitz unter der (kleinen) Wolke; das Brett bleibt frei.
	var top := Vector2(s.x * 0.5, s.y * 0.04 + cs.y * 0.8)
	var pts := PackedVector2Array([top, top + Vector2(-19, 38), top + Vector2(4, 41), top + Vector2(-14, 82), top + Vector2(13, 77), top + Vector2(-5, 126)])
	_storm_bolt.points = pts
	(_storm_bolt.get_node("Edge") as Line2D).points = pts


func _update_storm(delta: float) -> void:
	if _storm_t < 0.0:
		return
	_storm_t += delta
	var k := _storm_t / STORM_SECONDS
	var s := _root.size if _root.size != Vector2.ZERO else Vector2(1280, 720)
	if k >= 1.0:
		_storm_t = -1.0
		_storm_dark.visible = false
		_storm_cloud.visible = false
		_storm_bolt.visible = false
		_storm_flash.visible = false
		return
	# Abdunkeln: schnell rein, langsam raus.
	_storm_dark.color.a = STORM_DARK * (minf(1.0, k / 0.2) if k < 0.6 else (1.0 - k) / 0.4)
	# Kleine Wolke zieht oben am Rand herein (deckt das Brett nicht ab) und weiter nach rechts.
	var cs := _storm_cloud.size * STORM_CLOUD_SCALE
	var cy := lerpf(-cs.y, s.y * 0.04, 1.0 - pow(1.0 - minf(1.0, k / 0.4), 3.0))
	var cx := s.x * 0.5 - cs.x * 0.5
	if k > 0.75:
		cx += (k - 0.75) / 0.25 * s.x * 0.2
	_storm_cloud.position = Vector2(cx, cy)
	_storm_cloud.modulate.a = 1.0 if k < 0.8 else (1.0 - k) / 0.2
	# Zwei kurze Blitze, wenn die Wolke angekommen ist.
	var bolt := (k > 0.4 and k < 0.5) or (k > 0.56 and k < 0.62)
	_storm_bolt.visible = bolt
	_storm_flash.visible = bolt
	_storm_flash.color.a = 0.28 if k < 0.5 else 0.16


## Blitz der Bildfolge: das ganze Bild hellt kurz warm auf.
func _update_storm_flash() -> void:
	if _storm_t >= 0.0:
		return
	var on: bool = storm_cloud.active() and storm_cloud.bolt_now()
	_storm_flash.visible = on
	if on:
		_storm_flash.color.a = 0.16


# --- Banner -------------------------------------------------------------------------

func _build_banner() -> void:
	_banner = EventRibbon.new()
	_banner.name = "EventBanner"
	_banner_text = _banner
	_root.add_child(_banner)


## Großes Ereignis-Band (Sturm, Längster Handelsweg, Stärkste Wache); symbol: Zeichen im Medaillon.
func _show_banner(title: String, text: String, color: Color, y := 0.3, hold := BANNER_HOLD, symbol := "", player := -1) -> void:
	_count("banner")
	_banner_y = y
	_banner_hold = hold
	_banner.reduced = reduced()
	_banner.accent = color
	_banner.emblem = Crest.texture(game.players[player].people_id) if game != null and player >= 0 and player < game.players.size() else null
	_banner.emblem_symbol = symbol if _banner.emblem == null else ""
	_banner.small = false
	_banner.title = title
	_set_banner_text(text)
	_banner_t = 0.0
	_banner.play(hold, BANNER_IN, BANNER_OUT)
	_update_banner(0.0)


func _set_banner_text(text: String) -> void:
	_banner.text = text


func _update_banner(delta: float) -> void:
	if _banner_t < 0.0:
		return
	_banner_t += delta
	if delta > 0.0 and not _banner.step(delta):
		_banner_t = -1.0
		return
	var s := _root.size if _root.size != Vector2.ZERO else Vector2(1280, 720)
	_banner.place_center(Vector2(s.x * 0.5, s.y * _banner_y), s)


# --- Siegpunkt-Jubel am Spielerbanner -------------------------------------------------

func _check_vp() -> void:
	if game == null:
		return
	for p in game.players:
		var now: int = game.public_vp(p.index)
		if p.index >= _vp.size():
			_vp.append(now)
			continue
		# Im Aufbau bringt jede Startsiedlung einen Punkt: dort kein Jubel, sonst jubelt es reihum.
		# Nach dem Sieg übernimmt die Siegfeier; ein „+1 SP“ neben der ausgeblendeten Tafel stünde verloren im Meer.
		if now > int(_vp[p.index]) and not game.is_setup() and not _won():
			_cheer(p.index, now - int(_vp[p.index]))
		_vp[p.index] = now


func _won() -> bool:
	var w = game.get("winner")
	return w != null and int(w) >= 0


func _cheer(p: int, gained: int) -> void:
	_count("cheer")
	var center: Vector2 = _banner_of(p).call()
	_bump_counter("vp%d" % p, center, 0)
	var c = _counters["vp%d" % p]
	c.n = gained
	c.label.text = "+%d SP" % gained
	# Dunkles Schild dahinter: über den Plaketten der Tafel sonst schwer zu lesen.
	if not c.label.has_theme_stylebox_override("normal"):
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(UiTheme.INK, 0.88)
		sb.border_color = UiTheme.GOLD
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(UiTheme.R_S)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		c.label.add_theme_stylebox_override("normal", sb)
	c.label.reset_size()
	# Auf der eigenen Tafel verankert: rechts neben der Siegpunkt-Plakette, steigt von unten auf ihre Höhe
	# (vorher unter der Tafelmitte, dort überdeckte es den Namen der nächsten Tafel: „CO+1SPER“).
	var at := cheer_anchor(p, c.label.get_combined_minimum_size())
	if at != Vector2.INF:
		c.at = at
	c.dur = BANNER_IN + BANNER_HOLD_LONG + BANNER_OUT  # wichtiger Moment: lange lesbar
	if reduced():
		return
	_cheers.append({"player": p, "t": 0.0, "center": center})
	_cheer_canvas.queue_redraw()


## Bezugspunkt für den „+n SP“-Zähler von Spieler p (Mitte oben, wie _update_counters ihn setzt; Endlage).
func cheer_anchor(p: int, label_size: Vector2) -> Vector2:
	if hud == null or not hud.has_method("vp_rect"):
		return Vector2.INF
	var r: Rect2 = hud.vp_rect(p)
	if r.size == Vector2.ZERO:
		return Vector2.INF
	# Rechts neben der Tafel samt Rohstoffreihe (Bericht UX Punkt 12: auf der Tafel verdeckte es die Werte).
	var right: float = hud.player_rect(p).end.x
	if hud.has_method("strip_rect"):
		var sr: Rect2 = hud.strip_rect(p)
		if sr.size != Vector2.ZERO:
			right = maxf(right, sr.end.x)
	return Vector2(right + 8.0 + label_size.x * 0.5, r.get_center().y - label_size.y * 0.5)


func _update_cheers(delta: float) -> void:
	if _cheers.is_empty():
		return
	for i in range(_cheers.size() - 1, -1, -1):
		_cheers[i].t += delta
		if _cheers[i].t >= CHEER_SECONDS:
			_cheers.remove_at(i)
	_cheer_canvas.queue_redraw()


func _draw_cheers() -> void:
	for c in _cheers:
		var k: float = c.t / CHEER_SECONDS
		var col := _color(int(c.player)).lerp(UiTheme.GOLD, 0.5)
		col.a = 1.0 if k < 0.6 else (1.0 - k) / 0.4
		# Ring, der sich ausbreitet, und Sterne, die herausspringen.
		_cheer_canvas.draw_arc(c.center, 30.0 + 90.0 * k, 0, TAU, 40, Color(col, col.a * 0.7), 4.0 * (1.0 - k) + 1.0)
		for s in STAR_COUNT:
			var ang := TAU * s / STAR_COUNT + 0.3
			var dist := 20.0 + 110.0 * (1.0 - pow(1.0 - k, 2.0))
			var pos: Vector2 = c.center + Vector2(cos(ang) * 1.6, sin(ang)) * dist * 0.75
			_draw_star(pos, 9.0 * (1.0 - 0.5 * k), k * 4.0 + s, col)


func _draw_star(at: Vector2, r: float, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.45
		var a := rot + TAU * i / 10.0
		pts.append(at + Vector2(cos(a), sin(a)) * rr)
	var outline := pts.duplicate()
	outline.append(pts[0])
	_cheer_canvas.draw_colored_polygon(pts, col)
	_cheer_canvas.draw_polyline(outline, Color(UiTheme.INK, col.a), 1.5)


# --- Zugwechsel: „<Volk> ist am Zug“ ---------------------------------------------------

## Zugwechsel: kein Farbbalken mehr quer übers Bild (Bericht UX Punkt 12); die HUD fasst das Schild in
## Volksfarbe ein, hier ploppt es nur mit kurzem Überschwingen auf.
func _on_overlay_shown(_overlay: Control, panel: Control, _color: Color) -> void:
	_count("turn")
	_turn_panel = panel
	_turn_t = 0.0
	_update_turn(0.0)


func _update_turn(delta: float) -> void:
	if _turn_t < 0.0:
		return
	_turn_t += delta
	if not is_instance_valid(_turn_panel):
		_turn_t = -1.0
		return
	var k := 1.0 if reduced() else minf(1.0, _turn_t / TURN_SECONDS)
	_turn_panel.pivot_offset = _turn_panel.size * 0.5
	var pop := 1.0 if k >= 1.0 else (lerpf(0.6, 1.08, k / 0.7) if k < 0.7 else lerpf(1.08, 1.0, (k - 0.7) / 0.3))
	_turn_panel.scale = Vector2.ONE * pop
	if k >= 1.0:
		_turn_t = -1.0


# --- Takt ---------------------------------------------------------------------------

func covered() -> bool:
	return covered_fn.is_valid() and bool(covered_fn.call())


func _process(delta: float) -> void:
	if _root == null:
		return
	_update_turn(delta)
	_age_build_sounds(delta * Tempo.rate())
	var hide := covered()
	_root.visible = not hide
	gains.visible = not (bool(gains_hidden_fn.call()) if gains_hidden_fn.is_valid() else hide)
	if gains.visible:
		gains.tick(delta, float(yield_seq.config().get("read_fade", 0.3)), reduced())
	storm_mark.set_shown(not hide)
	storm_cloud.set_shown(not hide)
	for p in _dust:
		if is_instance_valid(p):
			p.speed_scale = 0.0 if hide else 1.0
	if hide:
		return
	# Während der Animation läuft die Bühne im Tempo der Sequenz (A beschleunigt), die Tafel in Echtzeit.
	var in_seq: bool = yield_seq.busy and not yield_seq.table_open()
	var k: float = yield_seq.speed if in_seq else 1.0
	# Alles andere läuft mit der Spielgeschwindigkeit; die Sequenz hat sie schon in ihren Dauern (yield_seq.scale).
	var run := delta * Tempo.rate()
	var text_run := delta * Tempo.text_rate()
	var auto: bool = stage.update(delta * k)
	yield_seq.update(delta, auto)
	bot_stage.update(delta)
	start_seq.update(delta)
	_update_flyers(delta)
	_sync_held()
	_update_counters(text_run)
	_update_drops(run)
	_update_storm(run)
	storm_cloud.update(delta * k if in_seq else run)
	_update_storm_flash()
	storm_mark.update(run)
	_update_banner(text_run)
	_update_show(text_run)
	_update_cheers(run)


# --- Karten und Fähigkeiten ------------------------------------------------------------

## Große Einblendung: kind "card" (Entwicklungskarte id, mit kurzer Wirkung) oder "ability" (Wappen des Volks, Ton der
## Fähigkeit id, ohne Text), mit Name und wer sie nutzt. Läuft schon eine, wartet die neue (nichts geht unter).
func showcase(p: int, kind: String, title: String, text: String, id := "") -> void:
	_show_queue.append({"p": p, "kind": kind, "title": title, "text": text, "id": id})
	if _show_t < 0.0:
		_next_show()


## Bricht Einblendungen ab (Spielende).
func clear_showcase() -> void:
	_show_queue.clear()
	_next_show()
	clear_floats()


## Spielende: „+n“-Zähler und Siegpunkt-Jubel weg. Sonst blieb „+1 SP“ des Siegpunkts im Siegmoment über dem
## Meer stehen (die Tafel daneben ist ausgeblendet) und lag danach über der Siegtafel (Kritik Runde 3).
func clear_floats() -> void:
	for key in _counters:
		var c = _counters[key]
		c.t = -1.0
		c.label.visible = false
	_cheers.clear()
	if _cheer_canvas != null:
		_cheer_canvas.queue_redraw()


## Sichtbare „+n“-Zähler (für Tests).
func visible_counters() -> int:
	var n := 0
	for key in _counters:
		if _counters[key].label.visible:
			n += 1
	return n


## Läuft gerade eine Einblendung (für Tests)?
func showcase_title() -> String:
	if _show_t < 0.0 or _show == null:
		return ""
	return str(_show.get_meta("title", ""))


func _next_show() -> void:
	if _show != null and is_instance_valid(_show):
		_show.queue_free()
	_show = null
	_show_t = -1.0
	_show_sound = ""
	if _show_queue.is_empty() or _root == null:
		return
	var e: Dictionary = _show_queue.pop_front()
	_count("showcase")
	var col := _color(int(e.p))
	# Ereignis-Band statt Kasten: Volksfarbe, oben „Name spielt aus“, links die Karte bzw. das Wappen im Medaillon.
	var panel := EventRibbon.new()
	panel.name = "ShowcaseRibbon"
	panel.set_meta("title", e.title)
	panel.reduced = reduced()
	panel.accent = col
	if e.kind == "card":
		var card = GameCard.dev_card(str(e.id), 0, false, Vector2(96, 134))
		card.dim = false
		panel.picture = card
	elif game != null:
		panel.emblem = Crest.texture(game.players[int(e.p)].people_id)
	panel.kicker = ("%s spielt aus" if e.kind == "card" else "%s nutzt die Volksfähigkeit") % _name(int(e.p))
	panel.title = str(e.title)
	panel.text = str(e.text)
	_root.add_child(panel)
	_show = panel
	_show_t = 0.0
	_show_hold = SHOW_HOLD if e.kind == "card" else SHOW_HOLD_ABILITY
	_show_sound = str(e.id) if e.kind == "ability" else ""
	panel.play(_show_hold, SHOW_IN, SHOW_OUT)
	_update_show(0.0)


func _update_show(delta: float) -> void:
	if _show_t < 0.0 or _show == null:
		return
	if delta > 0.0 and _show_sound != "":
		ability_shown.emit(_show_sound)
		_show_sound = ""
	_show_t += delta
	var t := _show_t
	if t >= SHOW_IN + _show_hold + SHOW_OUT:
		_next_show()
		return
	_show.step(delta)
	var s := _root.size if _root.size != Vector2.ZERO else Vector2(1280, 720)
	_show.place_center(Vector2(s.x * 0.5, s.y * 0.55), s)
