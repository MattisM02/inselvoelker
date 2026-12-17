extends Node
## Spielgefühl: kurze Comic-Effekte als Rückmeldung auf das, was im Spiel passiert.
## Hört nur auf die Ereignisse der Spiellogik und auf zwei schmale Signale von Brett und Anzeige
## (BoardView.piece_added, Hud.overlay_shown). Jeder Effekt dauert unter 0,8 s, nimmt keine Eingaben
## an und hält das Spiel nicht auf. Bei „Bewegung reduzieren“ (BoardView.motion_reduced) bewegt sich
## nichts mehr: keine Flüge, kein Fallen, kein Blitz – nur kurze, ruhige Hinweise.
## Leistung: alle 2D-Teile kommen aus festen Pools, der Staub aus wenigen wiederverwendeten Emittern.

const Res = preload("res://scripts/core/res.gd")
const YieldFx = preload("res://scripts/view/yield_fx.gd")
const RollStage = preload("res://scripts/view/roll_stage.gd")
const BotStage = preload("res://scripts/view/bot_stage.gd")
const StartRollFx = preload("res://scripts/view/start_roll_fx.gd")
const StormMarkFx = preload("res://scripts/view/storm_mark_fx.gd")
const StormCloudFx = preload("res://scripts/view/storm_cloud_fx.gd")

## Ertrags-Sequenz nach dem Würfeln zu Ende (oder übersprungen); erst danach geht das Spiel weiter.
signal yield_done
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const Crest = preload("res://scripts/ui/crest.gd")
## Einblendung ausgespielter Entwicklungskarten und genutzter Volksfähigkeiten: ein-, halten, ausblenden (s).
const SHOW_IN := 0.18
const SHOW_HOLD := 1.6
const SHOW_OUT := 0.25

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
## Ertrag und Handel: Flugzeit einer Karte und größter Versatz zwischen den Karten.
const FLY_SECONDS := 0.46
const FLY_STAGGER := 0.2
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
## Jubel am Spielerbanner.
const CHEER_SECONDS := 0.7
## Zugwechsel: Farbband und Aufploppen der Abdeckung.
const TURN_SECONDS := 0.34
## Pools: so viele Karten fliegen höchstens gleichzeitig, so viele Staubwolken gleichzeitig.
const FLYER_POOL := 32
const DUST_POOL := 3
const STAR_COUNT := 8
const CARD_SIZE := Vector2(30, 40)

var game
var view
var hud
## Ebene über der Anzeige, unter dem Pausemenü (Ebene 10).
var layer: CanvasLayer
var _root: Control

var _flyers: Array = []  # Pool: {node, bg, icon, active, t, delay, dur, from, to_fn, on_done}
var _counters := {}  # Ziel-Schlüssel -> {label, n, t}
var _dust: Array = []  # CPUParticles3D
var _dust_next := 0
var _drops: Array = []  # {node, base_y, base_scale, t}
var _cheers: Array = []  # {player, t, center}
var _cheer_canvas: Control
var _banner: PanelContainer
var _banner_title: Label
var _banner_text: Label
var _banner_t := -1.0
var _banner_hold := BANNER_HOLD
## Karten-/Fähigkeits-Einblendung (Tafel in der Bildmitte) und ihre Zeit; -1 = aus. Wartende kommen danach.
var _show: PanelContainer
var _show_t := -1.0
var _show_queue: Array = []
## Höhe der Bannermitte (Anteil der Bildhöhe): oben für Erfolge, beim Sturm knapp unter der kleinen Wolke.
var _banner_y := 0.3
var _storm_t := -1.0
var _storm_cloud: Control
var _storm_bolt: Line2D
var _storm_flash: ColorRect
var _storm_dark: ColorRect
var _turn_band: ColorRect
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
## Zuletzt an die Anzeige gemeldete Mengen „unterwegs“ (held()); ändert sich etwas, zieht die Anzeige nach.
var _held_last: Array = []
## Liefert true, solange ein Abdeckbild (Zugwechsel, Pause, Dialog) offen ist: Effekte ruhen dann
## und sind ausgeblendet, laufen danach weiter. Nur der Zugwechsel-Wischer selbst läuft durch.
var covered_fn: Callable


func attach(game_ref, view_ref, hud_ref) -> void:
	game = game_ref
	view = view_ref
	hud = hud_ref
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_root = Control.new()
	_root.name = "Fx"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.make_theme()
	layer.add_child(_root)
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
	warm.add_theme_font_size_override("font_size", 26)
	warm.add_theme_constant_override("outline_size", 6)
	warm.modulate.a = 0.01
	_root.add_child(warm)
	for f in _flyers.slice(0, 1):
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
		_flyers[0].node.visible = false
		_flyers[0].node.modulate.a = 1.0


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
				yield_seq.set_gains(d.gains)
			else:
				_production(d.gains)
		"discard_needed":
			if yield_seq.busy:
				yield_seq.set_discards(d.players)
				return
			var names: Array = d.players.map(func(i): return _name(i))
			_set_banner_text("Abwerfen: " + ", ".join(names))
		"trade_done":
			_fly_res(_res_list(d.give), _res_source(int(d.from)), int(d.to))
			_fly_res(_res_list(d.want), _res_source(int(d.to)), int(d.from), 0.08)
		"bank_trade":
			var give: Array = []
			for i in mini(int(d.rate), 4):
				give.append(int(d.give))
			_fly_cards(give, _res_source(int(d.player)), _bank_pos, -1)
			_fly_res([int(d.get)], _bank_pos, int(d.player), 0.12)
		"discovered":
			_fly_res(_res_list(d.get("gained", [])), _bank_pos, int(d.player), 0.1)
		"discarded":
			# Abwurf bei der 7: die Karten wandern zur Bank (die Zahl sinkt sofort, wie beim Bezahlen).
			var lost := _res_list(d.get("amounts", []))
			_fly_cards(lost.slice(0, 6), _res_source(int(d.player)), _bank_pos, -1)
		"built":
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
			if n <= 0:
				return  # nichts zu holen: keine Karte fliegt
			if open:
				_fly_res(got.slice(0, n), _res_source(victim), thief)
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
				_fly_res(list, _res_source(p.index), int(d.player), delay, n)
				delay += 0.1
		"longest_road":
			if int(d.player) >= 0:
				_show_banner("Längster Handelsweg!", "%s · %d Straßen" % [_name(int(d.player)), int(d.length)], _color(int(d.player)), 0.3, BANNER_HOLD_LONG)
		"largest_army":
			_show_banner("Stärkste Wache!", "%s · %d Wächter" % [_name(int(d.player)), int(d.count)], _color(int(d.player)), 0.3, BANNER_HOLD_LONG)
		"dev_played":
			var t := str(d.type)
			showcase(int(d.player), "card", Res.DEV_NAMES.get(t, t), Res.DEV_TEXTS.get(t, ""), t)
		"ability":
			var ab: Dictionary = game.players[int(d.player)].ability()
			showcase(int(d.player), "ability", str(ab.get("name", "Volksfähigkeit")), str(ab.get("text", "")))
			var paid := _res_list(d.get("paid", []))
			if not paid.is_empty():
				_fly_cards(paid.slice(0, 4), _res_source(int(d.player)), _bank_pos, -1)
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
	if yield_seq != null:
		yield_seq.finish()
	_sync_held()

func _sees(p: int) -> bool:
	return can_see.is_valid() and bool(can_see.call(p))


## Diebstahl offen zeigen? Bei „Rohstoffe offen“ immer, sonst nur wenn der Bildschirm Dieb oder Opfer gehört.
func open_res() -> bool:
	return hud != null and bool(hud.get("open_res"))


func stolen_open(thief: int, victim: int) -> bool:
	return open_res() or _sees(thief) or _sees(victim)


## Mitte der Hand unten (wenn sie gerade zu sehen ist), sonst das Spielerbanner.
func _hand_of(p: int) -> Callable:
	var banner := _banner_of(p)
	return func() -> Vector2:
		if hud != null and hud.has_method("hand_rect"):
			var r: Rect2 = hud.hand_rect()
			if r.size != Vector2.ZERO:
				return _rect_center(r)
		return banner.call()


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
	var bg := Panel.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.size = CARD_SIZE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.PARCHMENT
	sb.border_color = UiTheme.INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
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
	return {"node": node, "bg": bg, "sb": sb, "icon": icon, "active": false}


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
	var d := CARD_SIZE.x + 6.0
	f.sb.bg_color = Res.COLORS[r] if coin else UiTheme.WOOD_LIGHT
	f.sb.border_color = Res.COLORS[r].darkened(0.45) if coin else UiTheme.INK
	f.sb.set_border_width_all(3 if coin else 2)
	f.sb.set_corner_radius_all(int(d) if coin else 5)
	f.bg.size = Vector2(d, d) if coin else CARD_SIZE
	f.bg.position = (CARD_SIZE - Vector2(d, d)) * 0.5 if coin else Vector2.ZERO
	f.icon.position = (CARD_SIZE - Vector2(d, d) * 0.7) * 0.5 if coin else Vector2(3, 7)
	f.icon.size = Vector2(d, d) * 0.7 if coin else Vector2(CARD_SIZE.x - 6, CARD_SIZE.x - 6)
	f.icon.visible = r >= 0
	if r >= 0:
		f.icon.texture = Res.icon(r)
	# Mit Kartenbildern: Münze = Symbol im Ring der Rohstoffkarte, verdeckt = Kartenrückseite.
	var img: Texture2D = GameCard.coin_texture(r) if coin else GameCard.texture("back")
	if img != null:
		f.bg.visible = false
		f.icon.visible = true
		f.icon.texture = img
		f.icon.position = (CARD_SIZE - Vector2(d, d)) * 0.5 if coin else Vector2.ZERO
		f.icon.size = Vector2(d, d) if coin else CARD_SIZE
	f.node.position = from - CARD_SIZE * 0.5
	f.node.scale = Vector2.ONE * 0.3
	f.node.visible = false
	return true


## Karten von from_fn nach to_fn (Handel, Bank, verdeckter Diebstahl). real: die echten Rohstoffe der Karten (für
## verdeckte Karten), damit die Anzeige des Empfängers sie bis zum Ankommen zurückhält.
func _fly_cards(list: Array, from_fn: Callable, to_fn: Callable, receiver: int, extra_delay := 0.0, real: Array = []) -> void:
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
		_launch(int(list[i]), from + Vector2(6 * i, 0), to_fn, extra_delay + step * i, true, key, receiver if hr >= 0 else -1, hr)

## Offene Rohstoffmünzen zu Spieler receiver: jede fliegt zu ihrer Münze (Hand oder offene Leiste), die dort beim
## Ankommen hochzählt und kurz aufleuchtet. total > Anzahl: die letzte Münze trägt den Rest (Handelsmonopol).
func _fly_res(list: Array, from_fn: Callable, receiver: int, extra_delay := 0.0, total := -1) -> void:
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
		_launch(r, from + Vector2(6 * i, 0), _res_target(receiver, r), extra_delay + step * i, false, "", receiver, r, n)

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
		var from: Vector2 = view.screen_pos("hex", hi).lerp(view.screen_pos("vertex", v), 0.6)
		if _launch(r, from, _res_target(p, r), 0.25 + 0.14 * i, false, "", p, r):
			_last_flyer.dur = YIELD_FLY_SECONDS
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
		var from: Vector2 = view.screen_pos("hex", int(job[0])).lerp(view.screen_pos("vertex", int(job[1])), 0.5)
		_launch(r, from, _res_target(p, r), step * i, false, "", p, r)


## Zähler „+n“ am Ziel: zählt bei jeder ankommenden Karte hoch.
func _bump_counter(key: String, at: Vector2, n := 1) -> void:
	var c = _counters.get(key)
	if c == null:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", UiTheme.font_title())
		l.add_theme_font_size_override("font_size", 26)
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
		# Flüge der Würfel-Sequenz laufen in deren Tempo (A beschleunigt), alle anderen in Echtzeit.
		f.t += delta * (seq_speed if bool(f.get("seq", false)) else 1.0)
		var t: float = f.t - f.delay
		if t < 0.0:
			continue
		f.node.visible = true
		var to: Vector2 = f.to_fn.call()
		if not to.is_finite():
			to = f.from
		var k := clampf(t / f.dur, 0.0, 1.0)
		# Im Bogen zum Ziel: weich an- und auslaufen (smoothstep), Bogenhöhe nach Strecke.
		var e := k * k * (3.0 - 2.0 * k)
		var lift := clampf(f.from.distance_to(to) * 0.22, ARC_MIN, ARC_MAX)
		var ctrl: Vector2 = f.from + Vector2((to.x - f.from.x) * 0.2, -lift)
		var a: Vector2 = f.from.lerp(ctrl, e)
		var b: Vector2 = ctrl.lerp(to, e)
		f.node.position = a.lerp(b, e) - CARD_SIZE * 0.5
		# Aufploppen mit weichem Auslauf, zum Ziel hin sanft kleiner (passt dann in die Münze).
		var pop := 1.0 - pow(1.0 - minf(1.0, k / 0.22), 3.0)
		var shrink := smoothstep(0.62, 1.0, k)
		f.node.scale = Vector2.ONE * lerpf(0.35, 1.2, pop) * lerpf(1.0, 0.66, shrink)
		f.node.modulate.a = minf(1.0, k / 0.08)
		f.node.rotation = sin(k * PI) * 0.2 * (1.0 if int(f.from.x) % 2 == 0 else -1.0)
		if k >= 1.0:
			f.active = false
			f.node.visible = false
			if f.key != "":
				_bump_counter(f.key, to)
			if f.arrive.is_valid():
				f.arrive.call()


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


func _make_dust() -> CPUParticles3D:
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
			var p := _make_dust()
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
		_show_banner("Sturm! Eine 7", "Niemand muss abwerfen.", Color("#8fa3c9"), 0.24)
	if reduced():
		return
	if storm_cloud.available() and game != null and int(game.storm_hex) >= 0:
		# Bildfolge über dem Feld statt der gezeichneten Wolke oben.
		storm_cloud.play(int(game.storm_hex), seconds)
		# Windstoß, Regen und Donner zur Bildfolge (beim Versetzen spielt Audio den Ton über das Ereignis „storm“).
		var audio := get_node_or_null("/root/Audio") if is_inside_tree() else null
		if audio != null:
			audio.play("storm")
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
	_banner = PanelContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# UI-Kit-Rahmen (StyleBoxFlat): kein Holzbild erzeugen, das kostete beim Partiestart 25-50 ms je Farbe.
	_banner.add_theme_stylebox_override("panel", UiTheme.frame_box(UiTheme.GOLD, UiTheme.WOOD, 3, 12, Vector2(16, 12)))
	UiTheme.studs(_banner)
	_banner.visible = false
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.custom_minimum_size = Vector2(420, 0)
	_banner.add_child(box)
	_banner_title = Label.new()
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_font_override("font", UiTheme.font_title())
	_banner_title.add_theme_font_size_override("font_size", 34)
	_banner_title.add_theme_color_override("font_outline_color", UiTheme.INK)
	_banner_title.add_theme_constant_override("outline_size", 7)
	box.add_child(_banner_title)
	_banner_text = Label.new()
	_banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_text.add_theme_font_size_override("font_size", 20)
	_banner_text.add_theme_color_override("font_color", UiTheme.PARCHMENT)
	box.add_child(_banner_text)
	_root.add_child(_banner)


func _show_banner(title: String, text: String, color: Color, y := 0.3, hold := BANNER_HOLD) -> void:
	_count("banner")
	_banner_y = y
	_banner_hold = hold
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.25))
	_banner.add_theme_stylebox_override("panel", UiTheme.frame_box(color, UiTheme.WOOD, 4, 12, Vector2(16, 12)))
	_set_banner_text(text)
	_banner_t = 0.0
	_banner.visible = true
	_update_banner(0.0)


func _set_banner_text(text: String) -> void:
	_banner_text.text = text
	_banner_text.visible = text != ""


func _update_banner(delta: float) -> void:
	if _banner_t < 0.0:
		return
	_banner_t += delta
	var s := _root.size if _root.size != Vector2.ZERO else Vector2(1280, 720)
	_banner.reset_size()
	var sz := _banner.size
	_banner.pivot_offset = sz * 0.5
	_banner.position = Vector2((s.x - sz.x) * 0.5, s.y * _banner_y - sz.y * 0.5)
	var t := _banner_t
	if t >= BANNER_IN + _banner_hold + BANNER_OUT:
		_banner_t = -1.0
		_banner.visible = false
		return
	if reduced():
		_banner.scale = Vector2.ONE
		_banner.modulate.a = 1.0 if t < BANNER_IN + _banner_hold else 1.0 - (t - BANNER_IN - _banner_hold) / BANNER_OUT
		return
	if t < BANNER_IN:
		var k := t / BANNER_IN
		_banner.scale = Vector2.ONE * ((0.4 + 0.875 * k) if k < 0.8 else lerpf(1.0, 1.1, (1.0 - k) / 0.2))
		_banner.rotation = (1.0 - k) * -0.12
		_banner.modulate.a = minf(1.0, k * 2.0)
	elif t < BANNER_IN + _banner_hold:
		_banner.scale = Vector2.ONE
		_banner.rotation = 0.0
		_banner.modulate.a = 1.0
	else:
		var k := (t - BANNER_IN - _banner_hold) / BANNER_OUT
		_banner.scale = Vector2(1.0 + 0.1 * k, 1.0 - 0.6 * k)
		_banner.modulate.a = 1.0 - k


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
		if now > int(_vp[p.index]) and not game.is_setup():
			_cheer(p.index, now - int(_vp[p.index]))
		_vp[p.index] = now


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
		sb.set_corner_radius_all(8)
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
	return Vector2(r.end.x + 6.0 + label_size.x * 0.5, r.get_center().y - label_size.y * 0.5)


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

func _on_overlay_shown(overlay: Control, panel: Control, color: Color) -> void:
	_count("turn")
	if color == Color.WHITE:
		color = UiTheme.GOLD
	if _turn_band == null or not is_instance_valid(_turn_band):
		_turn_band = ColorRect.new()
		_turn_band.name = "Volksband"  # hud blendet es bei Angebot und Sieg aus
		_turn_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(_turn_band)
		overlay.move_child(_turn_band, 0)
	_turn_band.color = Color(color, 0.42)
	_turn_band.visible = true
	_turn_panel = panel
	_turn_t = 0.0
	_update_turn(0.0)


func _update_turn(delta: float) -> void:
	if _turn_t < 0.0 or _turn_band == null:
		return
	_turn_t += delta
	var parent := _turn_band.get_parent() as Control
	if parent == null:
		_turn_t = -1.0
		return
	var s := parent.size
	var k := 1.0 if reduced() else minf(1.0, _turn_t / TURN_SECONDS)
	var e := 1.0 - pow(1.0 - k, 3.0)
	# Farbband in Volksfarbe fährt von links quer durchs Bild, hinter das Schild.
	var h := 190.0
	_turn_band.size = Vector2(s.x * e, h)
	_turn_band.position = Vector2(0, s.y * 0.5 - h * 0.5)
	if is_instance_valid(_turn_panel):
		_turn_panel.pivot_offset = _turn_panel.size * 0.5
		# Schild ploppt mit kurzem Überschwingen auf.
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
	var hide := covered()
	_root.visible = not hide
	storm_mark.set_shown(not hide)
	storm_cloud.set_shown(not hide)
	for p in _dust:
		if is_instance_valid(p):
			p.speed_scale = 0.0 if hide else 1.0
	if hide:
		return
	# Während der Animation läuft die Bühne im Tempo der Sequenz (A beschleunigt), die Tafel in Echtzeit.
	var k: float = yield_seq.speed if yield_seq.busy and not yield_seq.table_open() else 1.0
	var auto: bool = stage.update(delta * k)
	yield_seq.update(delta, auto)
	bot_stage.update(delta)
	start_seq.update(delta)
	_update_flyers(delta)
	_sync_held()
	_update_counters(delta)
	_update_drops(delta)
	_update_storm(delta)
	storm_cloud.update(delta * k)
	_update_storm_flash()
	storm_mark.update(delta)
	_update_banner(delta)
	_update_show(delta)
	_update_cheers(delta)


# --- Karten und Fähigkeiten ------------------------------------------------------------

## Große Einblendung: kind "card" (Entwicklungskarte dev_type) oder "ability" (Wappen des Volks), mit Name, kurzer
## Wirkung und wer sie nutzt. Läuft schon eine, wartet die neue (nichts geht unter).
func showcase(p: int, kind: String, title: String, text: String, dev_type := "") -> void:
	_show_queue.append({"p": p, "kind": kind, "title": title, "text": text, "dev": dev_type})
	if _show_t < 0.0:
		_next_show()


## Bricht Einblendungen ab (Spielende).
func clear_showcase() -> void:
	_show_queue.clear()
	_next_show()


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
	if _show_queue.is_empty() or _root == null:
		return
	var e: Dictionary = _show_queue.pop_front()
	_count("showcase")
	var col := _color(int(e.p))
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiTheme.frame_box(col, UiTheme.WOOD, 4, 14, Vector2(22, 16)))
	panel.set_meta("title", e.title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	if e.kind == "card":
		var card = GameCard.dev_card(str(e.dev), 0, false, Vector2(110, 154))
		card.dim = false
		row.add_child(card)
	else:
		var tr := TextureRect.new()
		tr.texture = Crest.texture(game.players[int(e.p)].people_id) if game != null else null
		tr.custom_minimum_size = Vector2(140, 140)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tr)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size.x = 360
	row.add_child(box)
	var who := Label.new()
	who.text = "%s %s" % [_name(int(e.p)), "spielt aus" if e.kind == "card" else "nutzt die Volksfähigkeit"]
	who.add_theme_font_size_override("font_size", 18)
	who.add_theme_color_override("font_color", UiTheme.PARCHMENT_DIM)
	box.add_child(who)
	var title := Label.new()
	title.text = str(e.title)
	title.add_theme_font_override("font", UiTheme.font_title())
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.35))
	box.add_child(title)
	var text := Label.new()
	text.text = str(e.text)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 360
	text.add_theme_font_size_override("font_size", 20)
	text.add_theme_color_override("font_color", UiTheme.PARCHMENT)
	box.add_child(text)
	_root.add_child(panel)
	_show = panel
	_show_t = 0.0
	_update_show(0.0)


func _update_show(delta: float) -> void:
	if _show_t < 0.0 or _show == null:
		return
	_show_t += delta
	var t := _show_t
	if t >= SHOW_IN + SHOW_HOLD + SHOW_OUT:
		_next_show()
		return
	var s := _root.size if _root.size != Vector2.ZERO else Vector2(1280, 720)
	_show.reset_size()
	var sz := _show.size
	_show.pivot_offset = sz * 0.5
	_show.position = Vector2((s.x - sz.x) * 0.5, s.y * 0.55 - sz.y * 0.5)
	if t < SHOW_IN:
		var k := t / SHOW_IN
		_show.modulate.a = k
		_show.scale = Vector2.ONE * (1.0 if reduced() else lerpf(0.7, 1.0, k))
	elif t < SHOW_IN + SHOW_HOLD:
		_show.modulate.a = 1.0
		_show.scale = Vector2.ONE
	else:
		_show.modulate.a = 1.0 - (t - SHOW_IN - SHOW_HOLD) / SHOW_OUT
