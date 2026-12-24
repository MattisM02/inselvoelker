extends Control
## Aufbau: gezeichnete Oberfläche im Kartentisch-Stil (Maße bei 720 Bildzeilen).
## Kopfband mit Tag und Sonnenbogen, Spielertafeln links (Vorrat, Leute, Wächter, Punkte), Cursor, Bauring,
## Baustellen-Balken, Arbeitsplätze am Feld, Sturm-Vorhersage, Fähigkeit und Handel unten rechts, Pause, Ende.
## Zeigt nur an: Den Zustand setzt der Bildschirm (b_screen.gd), Treffer der Maus liefert hit().

const BGame = preload("res://scripts/aufbau/b_game.gd")
const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")

const HEAD_H := 38.0
const TILE := Rect2(12, 50, 236, 94)
const TILE_STEP := 102.0
const RING_R := 112.0
const RING_BOX := Vector2(96, 86)
## Bauring: feste Plätze, im Uhrzeigersinn ab oben.
const RING: Array = [
	{"id": "settlement", "icon": "siedlung"}, {"id": "city", "icon": "stadt"}, {"id": "grow", "icon": "person"},
	{"id": "guard", "icon": "waechter"}, {"id": "landmark", "icon": "stern"},
]
## Knöpfe unter der Siegtafel (der Bildschirm setzt sie: nach der Lobby „Lobby“, beim Gast nur „Hauptmenü“).
var over_rows: Array = ["Revanche", "Hauptmenü"]
## Online: Das Menü hält die Partie nicht an, darum heißt es dort nicht „Pause“.
var menu_only := false
## Online am Host: Plätze, deren Gast getrennt ist (Sanduhr an der Tafel).
var away := {}
## Online am Gast: Vom Host kommt gerade nichts.
var net_wait := false

var game: BGame
var view
## Platz, für den gerade gezeichnet wird (bei mehreren Menschen am Gerät: der Reihe nach jeder, siehe _draw).
var me := 0
## Menschen an diesem Gerät (b_screen.hands): je Hand Cursor, Bauring, Handel. Leer = Zuschauen.
var hands: Array = []
## Plätze dieser Menschen (hervorgehobene Tafeln).
var locals: Array = []
## Rastplätze des Cursors zeigen (nur in der laufenden Partie).
var show_spots := true
## Hand, deren Tastenhinweise unten stehen (die zuletzt etwas gedrückt hat).
var hint := 0
## Führt die Maus eine Hand? (Sonst trifft sie nur Menü und Siegtafel.)
var mouse_hand := true
const HAND_FIELDS: Array[String] = ["cursor_kind", "cursor_id", "spots", "ring_open", "ring_at", "ring_sel", "ring_items",
	"trade_open", "trade_row", "trade_give", "trade_get", "trade_slot", "device_kind"]
var names: Array = []
## Tastenbilder: "keyboard" oder "pad".
var device_kind := "keyboard"
var cursor_kind := ""
var cursor_id := -1
## Plätze, an denen der Cursor rasten kann ([[kind, id], …]): Wege als Punkt, Bauplätze als Ring.
var spots: Array = []
var ring_open := false
var ring_at := -1
var ring_sel := 0
## Je Platz des Baurings: {state: "ok" / "cost" / "lock", cost: Array}
var ring_items: Array = []
var trade_open := false
var trade_row := 0
var trade_give := 0
var trade_get := 1
## Dritte Zeile der Handelstafel (Mitspieler): 0 = selbst anbieten, 1… = Angebot des k-ten Mitspielers.
var trade_slot := 0
## Das Pausemenü liegt darüber (b_screen.gd): Cursor, Hinweise und Tafeln schweigen.
var paused := false
var over := false
var over_sel := 0
var reduced := false
var _flights: Array = []
## Kurzes Aufleuchten, wenn etwas nicht geht: {pos, cost, t}
var _deny := {}
var _pulse := {}  # "ability" / "trade" -> Restzeit
var _vig: Texture2D
var _shade: Texture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vr := UITheme.vignette()
	_vig = vr.texture
	vr.free()
	var br := UITheme.bottom_shade(64, 0.66)
	_shade = br.texture
	br.free()


func _process(delta: float) -> void:
	for f in _flights:
		f.t += delta / 0.7
	_flights = _flights.filter(func(f): return f.t < 1.0)
	if not _deny.is_empty():
		_deny.t -= delta
		if _deny.t <= 0.0:
			_deny = {}
	for k in _pulse.keys():
		_pulse[k] -= delta
		if _pulse[k] <= 0.0:
			_pulse.erase(k)
	queue_redraw()


# --- Lage der Teile ----------------------------------------------------------------

func is_local(i: int) -> bool:
	return locals.has(i) if not locals.is_empty() else i == me


func tile_rect(i: int) -> Rect2:
	return Rect2(TILE.position + Vector2(10.0 if is_local(i) else 0.0, i * TILE_STEP), TILE.size)


## Stelle der Hand des Platzes me unter den Menschen am Gerät.
func _hand_index() -> int:
	for i in hands.size():
		if int(hands[i].seat) == me:
			return i
	return 0


func coin_pos(i: int, r: int) -> Vector2:
	return tile_rect(i).position + Vector2(262 + r * 46, 26)


## Knopf der Fähigkeit. Ein Mensch: neben dem Handel. Mehrere am Gerät: je Platz einer, übereinander am rechten
## Rand über dem Handel (feste Plätze in Sitzfolge).
func ability_rect() -> Rect2:
	if hands.size() <= 1:
		return Rect2(size.x - 216, size.y - 150, 90, 96)
	return Rect2(size.x - 114, size.y - 150 - (hands.size() - _hand_index()) * 102.0, 90, 96)


func trade_rect() -> Rect2:
	return Rect2(size.x - 114, size.y - 150, 90, 96)


func ring_center() -> Vector2:
	if view == null or ring_at < 0:
		return size * 0.5
	var c: Vector2 = view.screen_pos("vertex", ring_at)
	return Vector2(clampf(c.x, 170.0, size.x - 170.0), clampf(c.y, HEAD_H + 165.0, size.y - 170.0))


func ring_rect(i: int) -> Rect2:
	var a := -PI * 0.5 + TAU * i / float(RING.size())
	return Rect2(ring_center() + Vector2.from_angle(a) * RING_R - RING_BOX * 0.5, RING_BOX)


## Handelstafel. Mehrere am Gerät: jeder Platz hat seine feste Stelle (zwei nebeneinander, darüber die nächsten).
func trade_panel() -> Rect2:
	if hands.size() <= 1:
		return Rect2(size.x * 0.5 - 220, size.y - 336, 440, 252)
	var i := _hand_index()
	return Rect2(270.0 + (i % 2) * 450.0, size.y - 336 - (i / 2) * 260.0, 440, 252)


## Die Mitspieler des Platzes me in Sitzfolge (ihre Angebote stehen in der dritten Zeile der Handelstafel).
func others() -> Array:
	var out: Array = []
	for i in game.players.size():
		if i != me:
			out.append(i)
	return out


## Dritte Zeile der Handelstafel: Platz 0 = selbst anbieten, danach je Mitspieler einer (feste Plätze).
func trade_slot_rect(k: int) -> Rect2:
	var p := trade_panel()
	var n := others().size()
	var w := minf(96.0, (p.size.x - 36.0 - 104.0) / maxf(1.0, n) - 8.0)
	if k == 0:
		return Rect2(p.position.x + 18, p.position.y + 176, 96, 60)
	return Rect2(p.position.x + 18 + 104 + (k - 1) * (w + 8.0), p.position.y + 176, w, 60)


## Schild mit dem Angebot eines Spielers unter seinen Rohstoffen (für alle sichtbar, mit der Maus annehmbar).
func offer_rect(i: int) -> Rect2:
	return Rect2(coin_pos(i, 0) + Vector2(-14, 22), Vector2(112, 38))


func trade_coin(row: int, r: int) -> Vector2:
	var p := trade_panel()
	return Vector2(p.position.x + 60 + r * 80, p.position.y + (50 if row == 0 else 128))


func over_panel() -> Rect2:
	var h := 150.0 + names.size() * 46.0
	return Rect2(size.x * 0.5 - 260, size.y * 0.5 - h * 0.5, 520, h)


func over_row(i: int) -> Rect2:
	var p := over_panel()
	var x0 := p.get_center().x - (over_rows.size() * 240.0 - 20.0) * 0.5
	return Rect2(x0 + i * 240, p.end.y - 62, 220, 44)


## Was unter dem Mauszeiger liegt: {what, i}; leer = nichts von der Oberfläche.
func hit(pos: Vector2) -> Dictionary:
	if over:
		for i in over_rows.size():
			if over_row(i).has_point(pos):
				return {"what": "over", "i": i}
		return {"what": "block"}
	if paused:
		return {"what": "block"}
	if not mouse_hand:
		return {}
	if trade_open:
		for row in 2:
			for r in Res.COUNT:
				if trade_coin(row, r).distance_to(pos) < 30.0:
					return {"what": "trade_give" if row == 0 else "trade_get", "i": r}
		for k in others().size() + 1:
			if trade_slot_rect(k).has_point(pos):
				return {"what": "trade_slot", "i": k}
		if trade_panel().has_point(pos):
			return {"what": "block"}
	if ring_open:
		for i in RING.size():
			if ring_rect(i).has_point(pos):
				return {"what": "ring", "i": i}
	if ability_rect().has_point(pos):
		return {"what": "ability"}
	if trade_rect().has_point(pos):
		return {"what": "trade"}
	if game.phase == "run":
		for i in game.players.size():
			if i != me and game.has_offer(i) and offer_rect(i).has_point(pos):
				return {"what": "offer", "i": i}
	return {}


# --- Ereignisse ----------------------------------------------------------------

## Münze fliegt vom Brett zur Tafel des Spielers.
func fly(from: Vector2, player: int, r: int) -> void:
	if reduced or _flights.size() > 24:
		return
	_flights.append({"from": from, "to": coin_pos(player, r), "t": 0.0, "res": r})


func fly_between(from_player: int, to_player: int, r: int) -> void:
	if not reduced:
		_flights.append({"from": coin_pos(from_player, r), "to": coin_pos(to_player, r), "t": 0.0, "res": r})


## Geht nicht: Kosten erscheinen kurz am Cursor, Fehlendes rot.
func deny(pos: Vector2, cost: Array, player := -1) -> void:
	_deny = {"pos": pos, "cost": cost, "t": 1.1, "player": me if player < 0 else player}


func pulse(what: String) -> void:
	_pulse[what] = 0.6


func flights() -> int:
	return _flights.size()


# --- Zeichnen ------------------------------------------------------------------

func _txt(font: Font, pos: Vector2, s: String, fsize: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos + Vector2(0, 1), s, align, width, fsize, Color(0.04, 0.03, 0.01, 0.7))
	draw_string(font, pos, s, align, width, fsize, col)


func _box(preset: String, rect: Rect2, state := "") -> void:
	UITheme.kt(preset, state).draw(get_canvas_item(), rect)


func _tex(tex: Texture2D, center: Vector2, px: float, mod := Color.WHITE) -> void:
	draw_texture_rect(tex, Rect2(center - Vector2(px, px) * 0.5, Vector2(px, px)), false, mod)


func _person(c: Vector2, s: float, col: Color) -> void:
	draw_circle(c + Vector2(0, -s * 0.36), s * 0.2, col, true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.16, -s * 0.12), c + Vector2(s * 0.16, -s * 0.12),
		c + Vector2(s * 0.3, s * 0.5), c + Vector2(-s * 0.3, s * 0.5)]), col)


func _shape(c: Vector2, r: float, form: String, col: Color) -> void:
	var pts := PackedVector2Array()
	match form:
		"circle":
			for i in 20:
				pts.append(c + Vector2.from_angle(TAU * i / 20.0) * r)
		"triangle":
			pts = PackedVector2Array([c + Vector2(0, -r * 1.1), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)])
		"diamond":
			pts = PackedVector2Array([c + Vector2(0, -r * 1.2), c + Vector2(r * 0.9, 0), c + Vector2(0, r * 1.2), c + Vector2(-r * 0.9, 0)])
		_:
			pts = PackedVector2Array([c + Vector2(-r, -r) * 0.85, c + Vector2(r, -r) * 0.85, c + Vector2(r, r) * 0.85, c + Vector2(-r, r) * 0.85])
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, UITheme.PARCHMENT, 1.6, true)


func _people_id(i: int) -> String:
	return str(game.players[i].people_id)


func _cursor(c: Vector2, player: int) -> void:
	var pid := _people_id(player)
	var info: Dictionary = KtArt.PEOPLE.get(pid, {"color": "#c9a45c", "shape": "circle"})
	draw_circle(c + Vector2(0, 2), 19.0, Color(0.04, 0.03, 0.01, 0.35), false, 4.0, true)
	draw_circle(c, 19.0, UITheme.GOLD_LIGHT, false, 2.6, true)
	draw_circle(c, 23.5, Color(UITheme.GOLD_LIGHT, 0.35), false, 1.2, true)
	_shape(c + Vector2(0, -36), 9.0, str(info.shape), Color(str(info.color)))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -24), c + Vector2(5, -24), c + Vector2(0, -17)]), UITheme.PARCHMENT)


## Kosten als Münzen; was dem Spieler fehlt, blass mit roter Zahl.
func _costs(c: Vector2, cost: Array, player: int) -> void:
	var fb := UITheme.font_bold()
	var width := 0.0
	for r in cost.size():
		if int(cost[r]) > 0:
			width += 22.0 + (10.0 if int(cost[r]) > 1 else 0.0)
	var x := c.x - width * 0.5
	for r in cost.size():
		var n := int(cost[r])
		if n <= 0:
			continue
		var lack: bool = int(game.players[player].res[r]) < n
		_tex(Res.icon(r), Vector2(x + 10, c.y), 20.0, Color(1, 1, 1, 0.55) if lack else Color.WHITE)
		x += 22.0
		if n > 1 or lack:
			_txt(fb, Vector2(x - 2, c.y + 6), str(n), 16, UITheme.LACQUER_LINE if lack else UITheme.GOLD_LIGHT)
			x += 10.0


func _ring() -> void:
	var c := ring_center()
	draw_circle(c, RING_R, Color(0.09, 0.07, 0.04, 0.5), true, -1.0, true)
	draw_circle(c, RING_R, Color(UITheme.GOLD_SHADE, 0.8), false, 1.2, true)
	for i in RING.size():
		var it: Dictionary = RING[i]
		var st: Dictionary = ring_items[i] if i < ring_items.size() else {"state": "lock", "cost": Res.empty()}
		var rect := ring_rect(i)
		var tc := rect.get_center()
		var locked: bool = st.state == "lock"
		_box("neutral", rect, "disabled" if locked else ("focus" if i == ring_sel else ""))
		if i == ring_sel:
			draw_rect(rect.grow(2.0), UITheme.GOLD_LIGHT, false, 2.0)
		var ic := tc + Vector2(0, -14)
		var tint: Color = UITheme.ASH_TEXT if locked else UITheme.OLD_GOLD
		if it.icon == "person":
			_person(ic, 36.0, tint)
		else:
			_tex(KtArt.icon(str(it.icon), 38.0, tint), ic, 38.0)
		if locked:
			_tex(KtArt.icon("schloss", 16.0, UITheme.ASH_TEXT), rect.position + Vector2(13, 13), 16.0)
		_costs(tc + Vector2(0, 25), st.cost, me)
	_cursor(c, me)


## Cursor einer ruhenden Hand (ihr Gerät führt gerade ein anderer Platz): nur das Zeichen des Volks.
func _cursor_idle(c: Vector2, player: int) -> void:
	var info: Dictionary = KtArt.PEOPLE.get(_people_id(player), {"color": "#c9a45c", "shape": "circle"})
	draw_circle(c, 19.0, Color(UITheme.GOLD_LIGHT, 0.35), false, 1.6, true)
	_shape(c + Vector2(0, -32), 7.0, str(info.shape), Color(str(info.color)))


func _head() -> void:
	var w := size.x
	draw_rect(Rect2(0, 0, w, HEAD_H), Color(UITheme.INK_BAND, 0.9))
	draw_line(Vector2(0, HEAD_H), Vector2(w, HEAD_H), Color(UITheme.OLD_GOLD, 0.8), 1.0)
	_txt(UITheme.font_title(), Vector2(18, 26), tr("TAG %d") % game.day(), 16, UITheme.GOLD_LIGHT)
	_txt(UITheme.font_body(), Vector2(112, 26), tr("Aufbau · Vorschau"), 15, UITheme.ASH_TEXT)
	# Sonnenbogen: Morgen links, Abend rechts.
	var ac := Vector2(w * 0.5, 62.0)
	draw_arc(ac, 52.0, PI * 1.16, PI * 1.84, 32, Color(UITheme.GOLD_SHADE, 0.95), 1.3, true)
	for k in 5:
		var ta := lerpf(PI * 1.16, PI * 1.84, k / 4.0)
		draw_circle(ac + Vector2.from_angle(ta) * 52.0, 1.7, UITheme.OLD_GOLD, true, -1.0, true)
	var frac := game.day_fraction() if game.phase != "setup" else 0.0
	var sun := ac + Vector2.from_angle(lerpf(PI * 1.16, PI * 1.84, frac)) * 52.0
	draw_circle(sun, 9.0, Color(UITheme.GOLD_LIGHT, 0.25), true, -1.0, true)
	draw_circle(sun, 5.6, UITheme.GOLD_LIGHT, true, -1.0, true)
	_tex(KtArt.seal(32.0), Vector2(w - 34, 19), 32.0)
	_txt(UITheme.font_bold(), Vector2(w - 54, 27), str(game.win_points()), 16, UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, 40)


func _tile(i: int) -> void:
	var pid := _people_id(i)
	# Bei den Startplätzen leuchtet die Tafel dessen, der gerade setzt.
	var you := is_local(i) if game.phase != "setup" else i == game.setup_player()
	var rect := tile_rect(i)
	_box("aktiv" if you else "still", rect)
	_tex(KtArt.shield(pid, 50.0), rect.position + Vector2(34, 44), 50.0)
	var light := Color(str(KtArt.PEOPLE_LIGHT.get(pid, "#f1e6c8")))
	var gone: bool = away.has(i)
	_txt(UITheme.font_title(), rect.position + Vector2(66, 28), UITheme.caps(str(names[i])), 15,
		UITheme.ASH_TEXT if gone else (UITheme.GOLD_LIGHT if you else light), HORIZONTAL_ALIGNMENT_LEFT, 138 if gone else 160)
	if gone:
		_tex(KtArt.icon("sanduhr", 18.0, UITheme.GOLD_LIGHT), rect.position + Vector2(218, 21), 18.0)
	_tex(KtArt.seal(34.0), rect.position + Vector2(206, 60), 34.0)
	_txt(UITheme.font_bold(), rect.position + Vector2(190, 68), str(game.vp(i)), 19, UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, 32)
	_person(rect.position + Vector2(76, 60), 26.0, UITheme.OLD_GOLD)
	_txt(UITheme.font_bold(), rect.position + Vector2(90, 70), str(game.islanders_of(i).size()), 22, UITheme.GOLD_LIGHT)
	var guards := game.guards_of(i)
	_tex(KtArt.icon("waechter", 22.0), rect.position + Vector2(136, 61), 22.0)
	_txt(UITheme.font_bold(), rect.position + Vector2(151, 70), str(guards), 22, UITheme.GOLD_LIGHT if guards > 0 else UITheme.ASH_TEXT)
	for r in Res.COUNT:
		var c := coin_pos(i, r)
		var n := int(game.players[i].res[r])
		_tex(Res.icon(r), c, 26.0, Color(1, 1, 1, 1.0 if n > 0 else 0.45))
		if n > 0:
			_txt(UITheme.font_bold(), c + Vector2(14, 8), str(n), 20, UITheme.GOLD_LIGHT)
	if game.phase == "run":
		_offer_tag(i)


## Knöpfe unten rechts für den Platz me: Fähigkeit (mit Ladung) und, wo die Maus diese Hand führt, Handel.
func _buttons(with_trade: bool) -> void:
	var r1 := ability_rect()
	var r2 := trade_rect()
	var ready := game.ability_block(me) == ""
	_box("neutral", r1, "selected" if ready else "")
	if with_trade:
		_box("neutral", r2, "selected" if trade_open else "")
		_tex(KtArt.icon("handel", 44.0), r2.get_center() + Vector2(0, -6), 44.0)
	var c1 := r1.get_center() + Vector2(0, -6)
	var charge := clampf(float(game.px[me].charge) / float(maxi(1, game.cooldown(me))), 0.0, 1.0)
	var pk := "ability%d" % me
	if _pulse.has(pk):
		draw_circle(c1, 34.0, Color(UITheme.GOLD_LIGHT, 0.5 * float(_pulse[pk])), true, -1.0, true)
	draw_arc(c1, 28.0, 0, TAU, 48, Color(UITheme.GOLD_SHADE, 0.7), 2.0, true)
	if charge > 0.0:
		draw_arc(c1, 28.0, -PI * 0.5, -PI * 0.5 + TAU * charge, 48, UITheme.GOLD_LIGHT if ready else UITheme.OLD_GOLD, 2.8, true)
	_tex(KtArt.shield(_people_id(me), 38.0), c1 + Vector2(0, 2), 38.0, Color.WHITE if ready else Color(1, 1, 1, 0.6))
	if game.market_open(me) or game.tick < int(game.px[me].shaft_until) or bool(game.px[me].free_road):
		_tex(KtArt.icon("stern", 13.0, UITheme.GOLD_LIGHT), c1 + Vector2(0, -30), 13.0)


## Tastenhinweise unten rechts für die Hand, die zuletzt etwas gedrückt hat.
func _hints() -> void:
	if game.phase == "setup":
		_keys([["A" if device_kind != "keyboard" else "Enter", tr("Setzen")]])
		return
	var pad := device_kind != "keyboard"
	var pairs: Array = []
	if ring_open or trade_open:
		pairs = [["A" if pad else "Enter", tr("Wählen")], ["B" if pad else "Esc", tr("Zurück")]]
	elif cursor_kind == "hex":
		pairs = [["A" if pad else "Enter", tr("Schicken")], ["X", tr("Abrufen")]]
	else:
		pairs = [["A" if pad else "Enter", tr("Bauen")]]
	if not ring_open and not trade_open:
		pairs.append(["Y", tr("Fähigkeit")])
		pairs.append(["LT" if pad else "H", tr("Handeln")])
	_keys(pairs)


func _keys(pairs: Array) -> void:
	var x := size.x - 24.0
	var y := size.y - 14.0
	var f := UITheme.font_body()
	var fb := UITheme.font_bold()
	for i in range(pairs.size() - 1, -1, -1):
		var tw := f.get_string_size(pairs[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		x -= tw
		_txt(f, Vector2(x, y), pairs[i][1], 19, UITheme.PARCHMENT)
		var kw := maxf(26.0, fb.get_string_size(pairs[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12.0)
		x -= kw + 7
		draw_style_box(UITheme.kt("pergfeld"), Rect2(x, y - 20, kw, 26))
		draw_string(fb, Vector2(x, y - 1), pairs[i][0], HORIZONTAL_ALIGNMENT_CENTER, kw, 16, UITheme.TUSCHE)
		x -= 22


## Arbeitsplätze am Feld unter dem Cursor: besetzte als Figur, freie als Ring.
func _slots(c: Vector2, total: int, mine: int) -> void:
	var wd := total * 24.0 + 16.0
	var rect := Rect2(c.x - wd * 0.5, c.y + 26, wd, 34)
	_box("plakette", rect)
	for k in total:
		var pc := Vector2(rect.position.x + 20 + k * 24.0, rect.position.y + 18)
		if k < mine:
			_person(pc, 24.0, UITheme.PARCHMENT)
		else:
			draw_circle(pc, 6.0, Color(UITheme.GOLD_SHADE, 0.9), false, 1.4, true)


func _arrow(a: Vector2, b: Vector2, alpha: float) -> void:
	if a.distance_to(b) < 90.0:
		return
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var s := a + d * 44.0
	var e := b - d * 30.0
	var length := s.distance_to(e)
	var k := 0.0
	while k < length - 26.0:
		var p0 := s + d * k
		var p1 := s + d * minf(k + 16.0, length - 26.0)
		draw_line(p0, p1, Color(UITheme.TUSCHE, 0.9 * alpha), 9.0, true)
		draw_line(p0, p1, Color(UITheme.PARCHMENT, alpha), 5.0, true)
		k += 26.0
	var tip := PackedVector2Array([e + d * 6.0, e - d * 24.0 + n * 16.0, e - d * 24.0 - n * 16.0])
	draw_colored_polygon(tip, Color(UITheme.PARCHMENT, alpha))
	tip.append(tip[0])
	draw_polyline(tip, Color(UITheme.TUSCHE, alpha), 2.0, true)


func _storm() -> void:
	if game.storm_hex < 0 or game.storm_plan.is_empty():
		return
	var s0: Vector2 = view.screen_pos("hex", game.storm_hex)
	var first := game.storm_first()
	var to := game.storm_target()
	if first >= 0 and first != to:
		var s1: Vector2 = view.screen_pos("hex", first)
		_arrow(s0, s1, 0.45)
		var mid := s0.lerp(s1, 0.62)
		draw_circle(mid, 15.0, UITheme.NIGHT, true, -1.0, true)
		draw_circle(mid, 15.0, UITheme.GOLD_LIGHT, false, 1.6, true)
		_tex(KtArt.icon("waechter", 20.0, UITheme.GOLD_LIGHT), mid, 20.0)
	if to >= 0:
		_arrow(s0, view.screen_pos("hex", to), 1.0)


func _sites() -> void:
	for s in game.sites:
		var wp: Vector2 = game.site_pos(s)
		var sp: Vector2 = view.camera().unproject_position(Vector3(wp.x, 0.62 if s.kind != "road" else 0.36, wp.y))
		var k := clampf(float(s.progress) / float(maxi(1, int(s.need))), 0.0, 1.0)
		_box("plakette", Rect2(sp.x - 30, sp.y - 8, 60, 16))
		if k > 0.0:
			draw_rect(Rect2(sp.x - 26, sp.y - 4, 52.0 * k, 8), UITheme.GOLD_LIGHT)


func _trade() -> void:
	var p := trade_panel()
	_box("tafel", p)
	if hands.size() > 1:
		_tex(KtArt.shield(_people_id(me), 26.0), p.position + Vector2(24, 24), 26.0)
	var fb := UITheme.font_bold()
	for row in 2:
		for r in Res.COUNT:
			var c := trade_coin(row, r)
			var have := int(game.players[me].res[r])
			var rate := game.trade_rate(me, r)
			var sel: bool = (row == 0 and r == trade_give) or (row == 1 and r == trade_get)
			var off: bool = (row == 0 and have < rate) or (row == 1 and r == trade_give)
			if sel:
				draw_circle(c, 27.0, Color(UITheme.GOLD_LIGHT, 0.22 if row != trade_row else 0.4), true, -1.0, true)
				draw_circle(c, 27.0, UITheme.GOLD_LIGHT, false, 2.2 if row == trade_row else 1.2, true)
			_tex(Res.icon(r), c, 40.0, Color(1, 1, 1, 0.4) if off else Color.WHITE)
			if row == 0:
				_txt(fb, Vector2(c.x - 30, c.y + 42), "%d:1" % rate, 15, UITheme.ASH_TEXT if off else UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, 60)
				_txt(fb, Vector2(c.x + 12, c.y - 12), str(have), 16, UITheme.LACQUER_LINE if off else UITheme.PARCHMENT)
	var mid := Vector2(p.get_center().x, p.position.y + 100)
	_tex(KtArt.icon("handel", 26.0, UITheme.OLD_GOLD), mid, 26.0)
	# Dritte Zeile: mit den Mitspielern, 1 gegen 1. Links das eigene Angebot, daneben die der anderen.
	draw_line(Vector2(p.position.x + 18, p.position.y + 166), Vector2(p.end.x - 18, p.position.y + 166), Color(UITheme.GOLD_SHADE, 0.6), 1.0)
	var mine := game.offer_of(me)
	var r0 := trade_slot_rect(0)
	var on0 := trade_row == 2 and trade_slot == 0
	_box("neutral", r0, "selected" if not mine.is_empty() else ("focus" if on0 else ""))
	if on0:
		draw_rect(r0.grow(2.0), UITheme.GOLD_LIGHT, false, 2.0)
	var can := int(game.players[me].res[trade_give]) >= 1 and trade_give != trade_get
	_swap(r0.get_center() + Vector2(0, -3), int(mine.get("give", trade_give)), int(mine.get("get", trade_get)), 26.0, 1.0 if (can or not mine.is_empty()) else 0.4)
	if not mine.is_empty():
		_offer_time(r0, int(mine.until))
	var list := others()
	for k in list.size():
		var o: int = list[k]
		var rect := trade_slot_rect(k + 1)
		var on := trade_row == 2 and trade_slot == k + 1
		var offer := game.offer_of(o)
		_box("neutral", rect, "disabled" if offer.is_empty() else ("focus" if on else ""))
		if on:
			draw_rect(rect.grow(2.0), UITheme.GOLD_LIGHT, false, 2.0)
		_tex(KtArt.shield(_people_id(o), 20.0), rect.position + Vector2(13, 14), 20.0, Color(1, 1, 1, 0.45 if offer.is_empty() else 1.0))
		if not offer.is_empty():
			# Aus meiner Sicht: Ich gebe, was er will, und bekomme, was er gibt.
			var ok := game.can_accept(me, o) == ""
			_swap(rect.get_center() + Vector2(6, 2), int(offer.get), int(offer.give), minf(24.0, rect.size.x * 0.3), 1.0 if ok else 0.4)
			_offer_time(rect, int(offer.until))


## Layout-Prüfung (tools/bilder_tour.gd --audit): Flächen liegen im Bild und überdecken einander nicht.
## Leer = in Ordnung.
func layout_findings() -> Array[String]:
	var out: Array[String] = []
	if game == null:
		return out
	var screen := Rect2(Vector2.ZERO, size)
	var fixed := {}
	for i in game.players.size():
		fixed["Tafel %d" % (i + 1)] = tile_rect(i)  # i18n: aus
		fixed["Rohstoffe %d" % (i + 1)] = Rect2(coin_pos(i, 0) - Vector2(14, 14), Vector2((Res.COUNT - 1) * 46.0 + 40.0, 28))  # i18n: aus
		fixed["Angebot %d" % (i + 1)] = offer_rect(i)  # i18n: aus
	fixed["Fähigkeit"] = ability_rect()  # i18n: aus
	fixed["Handel"] = trade_rect()  # i18n: aus
	var keys: Array = fixed.keys()
	for a in keys.size():
		if not screen.encloses(fixed[keys[a]]):
			out.append("Aufbau: %s ragt aus dem Bild" % keys[a])  # i18n: aus
		for b in range(a + 1, keys.size()):
			if (fixed[keys[a]] as Rect2).intersects(fixed[keys[b]]):
				out.append("Aufbau: %s überdeckt %s" % [keys[a], keys[b]])  # i18n: aus
	if trade_open:
		var panel := trade_panel()
		if not screen.encloses(panel):
			out.append("Aufbau: Handelstafel ragt aus dem Bild")  # i18n: aus
		for k in ["Fähigkeit", "Handel"]:  # i18n: aus
			if panel.intersects(fixed[k]):
				out.append("Aufbau: Handelstafel überdeckt %s" % k)  # i18n: aus
		for i in game.players.size():
			if panel.intersects(tile_rect(i)):
				out.append("Aufbau: Handelstafel überdeckt Tafel %d" % (i + 1))  # i18n: aus
		for k in others().size() + 1:
			if not panel.encloses(trade_slot_rect(k)):
				out.append("Aufbau: Platz %d ragt aus der Handelstafel" % k)  # i18n: aus
	if ring_open:
		for i in RING.size():
			if not screen.encloses(ring_rect(i)):
				out.append("Aufbau: Bauring-Feld %d ragt aus dem Bild" % i)  # i18n: aus
			for j in range(i + 1, RING.size()):
				if ring_rect(i).intersects(ring_rect(j)):
					out.append("Aufbau: Bauring-Felder %d und %d überdecken sich" % [i, j])  # i18n: aus
	if over:
		for i in over_rows.size():
			if not screen.encloses(over_row(i)):
				out.append("Aufbau: Knopf %d der Siegtafel ragt aus dem Bild" % i)  # i18n: aus
	return out


## Zwei Rohstoffe mit Pfeil: links der gegebene, rechts der bekommene.
func _swap(c: Vector2, give: int, want: int, px: float, alpha: float) -> void:
	var col := Color(1, 1, 1, alpha)
	var dx := px * 0.95
	_tex(Res.icon(give), c + Vector2(-dx, 0), px, col)
	_tex(Res.icon(want), c + Vector2(dx, 0), px, col)
	var gold := Color(UITheme.GOLD_LIGHT, alpha)
	draw_line(c + Vector2(-px * 0.26, 0), c + Vector2(px * 0.26, 0), gold, 2.0, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(px * 0.34, 0), c + Vector2(px * 0.1, -px * 0.2), c + Vector2(px * 0.1, px * 0.2)]), gold)


## Restzeit eines Angebots als Leiste am unteren Rand.
func _offer_time(rect: Rect2, until: int) -> void:
	var total := float(game.ticks(float(game.acfg.get("offer_seconds", 20))))
	var k := clampf(float(until - game.tick) / maxf(1.0, total), 0.0, 1.0)
	draw_rect(Rect2(rect.position.x + 6, rect.end.y - 7, (rect.size.x - 12) * k, 3), UITheme.GOLD_LIGHT)


## Angebot eines Spielers neben seinen Rohstoffen: was er gibt, Pfeil, was er dafür will.
func _offer_tag(i: int) -> void:
	var o := game.offer_of(i)
	if o.is_empty():
		return
	var rect := offer_rect(i)
	var pk := "offer%d" % i
	_box("plakette", rect)
	if _pulse.has(pk):
		draw_rect(rect.grow(2.0), Color(UITheme.GOLD_LIGHT, clampf(float(_pulse[pk]) / 0.6, 0.0, 1.0)), false, 2.0)
	_swap(rect.get_center() + Vector2(0, -2), int(o.give), int(o.get), 24.0, 1.0)
	_offer_time(rect, int(o.until))


func _scrim() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.SCRIM)


func _rows(rows: Array, rect_of: Callable, sel: int) -> void:
	for i in rows.size():
		var r: Rect2 = rect_of.call(i)
		_box("haupt" if i == sel else "neutral", r)
		draw_string(UITheme.font_bold(), Vector2(r.position.x, r.get_center().y + 7), tr(str(rows[i])), HORIZONTAL_ALIGNMENT_CENTER,
			r.size.x, 20, UITheme.INK_ON_GOLD if i == sel else UITheme.PARCHMENT)


## Gast: Die Leitung hakt oder wird neu aufgebaut – Plakette unten in der Mitte (über dem Wasser), das Brett und
## die Vorräte bleiben frei.
func _net_wait() -> void:
	var r := Rect2(size.x * 0.5 - 230, size.y - 58, 460, 44)
	_box("plakette", r)
	_tex(KtArt.icon("sanduhr", 24.0, UITheme.GOLD_LIGHT), r.position + Vector2(28, 22), 24.0)
	_txt(UITheme.font_body(), Vector2(r.position.x + 50, r.position.y + 29), tr("Verbindung unterbrochen – verbinde neu …"), 19,
		UITheme.PARCHMENT, HORIZONTAL_ALIGNMENT_LEFT, 400)


func _over() -> void:
	_scrim()
	var p := over_panel()
	_box("tafel", p)
	var won := is_local(game.winner)
	var title := tr("Sieg") if won else tr("Niederlage")
	if locals.size() > 1 and game.winner >= 0:
		# Mehrere Menschen am Gerät: Für die einen ist es ein Sieg, für die anderen nicht – der Name sagt es allen.
		title = tr("%s gewinnt!" % str(names[game.winner]))
	_txt(UITheme.font_title(), Vector2(p.position.x + 20, p.position.y + 52), title, 32,
		UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, p.size.x - 40)
	var order: Array = range(names.size())
	order.sort_custom(func(a, b): return game.vp(a) > game.vp(b) or (game.vp(a) == game.vp(b) and a == game.winner))
	for k in order.size():
		var i: int = order[k]
		var y := p.position.y + 84 + k * 46.0
		if i == game.winner:
			draw_rect(Rect2(p.position.x + 24, y - 2, p.size.x - 48, 42), Color(UITheme.GOLD_LIGHT, 0.12))
		_tex(KtArt.shield(_people_id(i), 36.0), Vector2(p.position.x + 56, y + 19), 36.0)
		_txt(UITheme.font_bold(), Vector2(p.position.x + 88, y + 27), str(names[i]), 21, UITheme.GOLD_LIGHT if is_local(i) else UITheme.PARCHMENT)
		_tex(KtArt.seal(34.0), Vector2(p.end.x - 58, y + 19), 34.0)
		_txt(UITheme.font_bold(), Vector2(p.end.x - 78, y + 27), str(game.vp(i)), 19, UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, 40)
	_rows(over_rows, over_row, over_sel)


func _draw() -> void:
	if game == null or view == null or view.camera() == null:
		return
	draw_texture_rect(_vig, Rect2(Vector2.ZERO, size), false)
	if game.phase != "setup":
		_storm()
		_sites()
	for f in _flights:
		var t: float = f.t
		var p: Vector2 = f.from.lerp(f.to, t * t * (3.0 - 2.0 * t)) + Vector2(0, -sin(t * PI) * 60.0)
		draw_circle(p + Vector2(3, 9), 11.0, Color(0.04, 0.03, 0.01, 0.25), true, -1.0, true)
		_tex(Res.icon(int(f.res)), p, 26.0)
	_head()
	for i in names.size():
		_tile(i)
	draw_texture_rect(_shade, Rect2(0, size.y - 64, size.x, 64), false)
	# Je Mensch am Gerät: Knöpfe, Cursor, Bauring, Handel. Die Felder dieser Oberfläche (me, cursor_*, ring_*,
	# trade_*) gelten dabei der Reihe nach jeder Hand; danach wieder der, die der Bildschirm geladen hat.
	var list: Array = hands if not hands.is_empty() else [null]
	var keep := _held()
	var hint_k := clampi(hint, 0, list.size() - 1)
	for k in list.size():
		var idle := false
		if list[k] != null:
			_load(list[k])
			idle = bool(list[k].get("idle", false))
		if game.phase != "setup":
			_buttons(list.size() == 1 or device_kind == "keyboard")
		# Unter dem Pausemenü schweigen die Hinweise: Es bringt seine eigene Fußzeile mit.
		if k == hint_k and not paused:
			_hints()
		if not over and not paused:
			_hand_layer(idle)
	if not hands.is_empty():
		_load(keep)
	if not over and not paused and not _deny.is_empty():
		var dp: Vector2 = _deny.pos
		var a := clampf(float(_deny.t) / 0.3, 0.0, 1.0)
		_box("plakette", Rect2(dp.x - 64, dp.y + 24, 128, 34))
		_costs(dp + Vector2(0, 41), _deny.cost, int(_deny.get("player", me)))
		if a < 1.0:
			draw_rect(Rect2(dp.x - 64, dp.y + 24, 128, 34), Color(UITheme.NIGHT, 1.0 - a))
	if net_wait and not over:
		_net_wait()
	if over:
		_over()


# --- Hände ------------------------------------------------------------------------

func _held() -> Dictionary:
	var h := {"seat": me}
	for k in HAND_FIELDS:
		h[k] = get(k)
	return h


func _load(h: Dictionary) -> void:
	me = int(h.seat)
	for k in HAND_FIELDS:
		set(k, h[k])


## Was zu einer Hand gehört: Rastplätze, Cursor mit Anzeige am Feld oder Weg, Bauring, Handelstafel.
func _hand_layer(idle: bool) -> void:
	if show_spots and not ring_open and not idle:
		# Mehrere am Gerät: Die Punkte tragen die Farbe ihres Volks.
		var dot: Color = UITheme.PARCHMENT if hands.size() <= 1 else Color(str(KtArt.PEOPLE_LIGHT.get(_people_id(me), "#f1e6c8")))
		for s in spots:
			var sp: Vector2 = view.screen_pos(str(s[0]), int(s[1]))
			if s[0] == "edge":
				draw_circle(sp, 4.5, Color(UITheme.TUSCHE, 0.45), true, -1.0, true)
				draw_circle(sp, 3.2, Color(dot, 0.8), true, -1.0, true)
			elif s[0] == "vertex" and not game.buildings.has(int(s[1])):
				draw_circle(sp, 9.0, Color(UITheme.TUSCHE, 0.4), false, 4.0, true)
				draw_circle(sp, 9.0, Color(UITheme.GOLD_LIGHT if hands.size() <= 1 else dot, 0.9), false, 2.0, true)
	if ring_open:
		_ring()
	elif cursor_id >= 0 and cursor_kind != "":
		var c: Vector2 = view.screen_pos(cursor_kind, cursor_id)
		if idle:
			_cursor_idle(c, me)
		else:
			_cursor(c, me)
			if cursor_kind == "hex" and game.phase == "run":
				_slots(c, game.slots(me, cursor_id), game.workers(me, cursor_id))
			elif cursor_kind == "edge" and game.phase == "run":
				_costs(c + Vector2(0, 40), game.cost_of(me, "road", cursor_id), me)
	if trade_open:
		_trade()
