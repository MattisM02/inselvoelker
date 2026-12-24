extends Control
## Aufbau NEU („Dorf“): Oberfläche im Kartentisch-Stil, selbst gezeichnet. Oben links Vorrat und Insulaner,
## unten mittig die Bauleiste mit festen Plätzen, unten rechts die Tasten. Keine Erklärtexte: Bild und Münzen.
## Alle Flächen sind fest (nichts verschiebt sich durch Text, Zeiger oder Zustand).

const DGame = preload("res://scripts/dorf/d_game.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const ResCoin = preload("res://scripts/ui/res_coin.gd")
const Res = preload("res://scripts/core/res.gd")

const SLOT := Vector2(78, 84)
const SLOT_GAP := 8.0
const STOCK := Rect2(14, 12, 372, 46)
const FOLK := Rect2(394, 12, 168, 46)
## Wehr: Waffen im Vorrat und Wächter.
const WEHR := Rect2(570, 12, 150, 46)
## Seitenwähler links neben der Leiste (fest): Bauen, Wege und Zäune, Zierde.
const TAB_W := 40.0
## Plätze der Bauleiste: Gebäude aus dorf.json, dann Insulaner, Wächter und Sammelbanner.
var slots: Array = []
## Alle Seiten der Leiste, jede mit gleich vielen Plätzen (die Plätze bleiben, wo sie sind).
var pages: Array = []
var page := 0
var tab_hover := false

var game: DGame
var me := 0
var device_kind := "keyboard"
## Bauleiste mit Tasten bedient: gewählter Platz (-1 = Leiste ruht).
var bar_sel := -1
## Platz unter dem Mauszeiger.
var bar_hover := -1
## Gerade gesetztes Gebäude ("" = keins) und ob es am Zeiger stehen kann.
var ghost := ""
var ghost_ok := true
## Ziel unter dem Zeiger und sein Ort im Bild.
var hover := {}
var hover_px := Vector2.ZERO
## Fadenkreuz in der Bildmitte (Controller, Tastatur) statt Mauszeiger.
var reticle := false
var paused := false
var _flash: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _deny := 0.0
var _deny_slot := -1
var _shown: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots = (game.cfg.get("build_order", []) as Array).duplicate()
	slots.append("insulaner")
	slots.append("waechter")
	slots.append("banner")
	pages = [slots]
	for pg in game.cfg.get("decor_pages", []):
		if (pg as Array).size() == slots.size():
			pages.append((pg as Array).duplicate())
	_shown = (game.players[me].res as Array).duplicate()


func _process(delta: float) -> void:
	var res: Array = game.players[me].res
	for r in Res.COUNT:
		if int(res[r]) != int(_shown[r]):
			_shown[r] = int(res[r])
			_flash[r] = 1.0
		_flash[r] = maxf(0.0, float(_flash[r]) - delta * 2.5)
	_deny = maxf(0.0, _deny - delta * 2.0)
	queue_redraw()


func bar_rect(i: int) -> Rect2:
	var width := slots.size() * SLOT.x + (slots.size() - 1) * SLOT_GAP
	return Rect2(Vector2((size.x - width) * 0.5 + i * (SLOT.x + SLOT_GAP), size.y - SLOT.y - 14.0), SLOT)


func tab_rect() -> Rect2:
	var first := bar_rect(0)
	return Rect2(first.position.x - TAB_W - SLOT_GAP, first.position.y, TAB_W, SLOT.y)


## Wechselt die Seite der Leiste (reihum).
func set_page(n: int) -> void:
	page = posmod(n, pages.size())
	slots = pages[page]


func is_deco(kind: String) -> bool:
	return kind == "abreissen" or game.deco_kind(kind) != ""


## Platz der Bauleiste unter einem Bildpunkt (-1 = keiner).
func hit(pos: Vector2) -> int:
	for i in slots.size():
		if bar_rect(i).has_point(pos):
			return i
	return -1


## Liegt der Punkt auf einer Tafel der Oberfläche? (Dann gilt ein Klick nicht der Welt.)
func covers(pos: Vector2) -> bool:
	return hit(pos) >= 0 or tab_rect().has_point(pos) or STOCK.has_point(pos) or FOLK.has_point(pos) or WEHR.has_point(pos)


func slot_cost(i: int) -> Array:
	match str(slots[i]):
		"insulaner":
			return game.islander_cost()
		"waechter", "banner", "abreissen":
			return Res.empty()
	if is_deco(str(slots[i])):
		return game.deco_cost(str(slots[i]))
	return game.cost_of(str(slots[i]))


## Waffen, die ein Platz kostet (nur der Wächter).
func slot_arms(i: int) -> int:
	return int(game.cfg.guard.arms) if str(slots[i]) == "waechter" else 0


func slot_locked(i: int) -> bool:
	match str(slots[i]):
		"waechter":
			return game.why_not(me, "enlist", []) != ""
		"banner":
			return game.guards(me).is_empty()
		"abreissen":
			return not game.props.any(func(pr): return int(pr.p) == me)
	if not Res.covers(game.players[me].res, slot_cost(i)):
		return true
	return str(slots[i]) == "insulaner" and game.pop(me) >= game.beds(me)


## Kurzes rotes Aufleuchten der Kosten (Bau abgelehnt). Der Platz selbst bleibt, wo er ist.
func deny(i: int) -> void:
	_deny = 1.0
	_deny_slot = i


func _txt(font: Font, pos: Vector2, s: String, fsize: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos + Vector2(0, 1), s, align, width, fsize, Color(0.04, 0.03, 0.01, 0.7))
	draw_string(font, pos, s, align, width, fsize, col)


func _box(preset: String, rect: Rect2, state := "") -> void:
	UITheme.kt(preset, state).draw(get_canvas_item(), rect)


func _person(c: Vector2, s: float, col: Color, hollow := false) -> void:
	var body := PackedVector2Array([c + Vector2(-s * 0.16, -s * 0.12), c + Vector2(s * 0.16, -s * 0.12),
		c + Vector2(s * 0.3, s * 0.5), c + Vector2(-s * 0.3, s * 0.5)])
	if hollow:
		draw_circle(c + Vector2(0, -s * 0.36), s * 0.2, col, false, 1.6, true)
		body.append(body[0])
		draw_polyline(body, col, 1.6, true)
	else:
		draw_circle(c + Vector2(0, -s * 0.36), s * 0.2, col, true, -1.0, true)
		draw_colored_polygon(body, col)


func _line(pts: Array, col: Color, width := 2.0) -> void:
	draw_polyline(PackedVector2Array(pts), col, width, true)


## Bildzeichen eines Platzes der Bauleiste, in Goldlinie gestochen wie die Münzen.
func _glyph(kind: String, c: Vector2, col: Color) -> void:
	match kind:
		"huette":
			_line([c + Vector2(-13, 12), c + Vector2(-13, -2), c + Vector2(13, -2), c + Vector2(13, 12), c + Vector2(-13, 12)], col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-17, -2), c + Vector2(0, -15), c + Vector2(17, -2)]), col)
			draw_rect(Rect2(c + Vector2(-4, 2), Vector2(8, 10)), col)
		"lager":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-17, -8), c + Vector2(17, -13), c + Vector2(17, -8), c + Vector2(-17, -3)]), col)
			_line([c + Vector2(-14, -4), c + Vector2(-14, 12)], col)
			_line([c + Vector2(14, -9), c + Vector2(14, 12)], col)
			for k in 3:
				draw_circle(c + Vector2(-6 + k * 6, 8), 3.4, col, false, 1.6, true)
			draw_circle(c + Vector2(-3, 2.5), 3.4, col, false, 1.6, true)
			draw_circle(c + Vector2(3, 2.5), 3.4, col, false, 1.6, true)
		"acker":
			for k in 4:
				var y := -9.0 + k * 7.0
				_line([c + Vector2(-16, y + 3), c + Vector2(-8, y - 2), c + Vector2(0, y + 3), c + Vector2(8, y - 2), c + Vector2(16, y + 3)], col, 1.8)
		"pferch":
			for k in 4:
				_line([c + Vector2(-15 + k * 10, -8), c + Vector2(-15 + k * 10, 12)], col, 2.2)
			_line([c + Vector2(-18, -2), c + Vector2(18, -2)], col, 1.8)
			_line([c + Vector2(-18, 6), c + Vector2(18, 6)], col, 1.8)
		"schmiede":
			# Amboss mit Hammer.
			draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -3), c + Vector2(12, -3), c + Vector2(17, 1), c + Vector2(4, 3),
				c + Vector2(4, 8), c + Vector2(10, 12), c + Vector2(-10, 12), c + Vector2(-4, 8), c + Vector2(-4, 3), c + Vector2(-12, 3)]), col)
			_line([c + Vector2(-2, -7), c + Vector2(9, -16)], col, 2.2)
			draw_rect(Rect2(c + Vector2(-9, -13), Vector2(9, 6)), col)
		"kaserne":
			# Schild vor gekreuzten Speeren.
			_line([c + Vector2(-16, 12), c + Vector2(14, -15)], col, 2.0)
			_line([c + Vector2(16, 12), c + Vector2(-14, -15)], col, 2.0)
			_shield(c + Vector2(0, 1), 11.0, col)
		"waechter":
			_person(c + Vector2(-4, 2), 30.0, col)
			_line([c + Vector2(11, 13), c + Vector2(11, -15)], col, 2.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(8, -13), c + Vector2(11, -20), c + Vector2(14, -13)]), col)
		"banner":
			_line([c + Vector2(-9, 13), c + Vector2(-9, -16)], col, 2.2)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -15), c + Vector2(14, -15), c + Vector2(8, -7), c + Vector2(14, 1), c + Vector2(-7, 1)]), col)
		"pfad":
			# Geschwungener Trampelpfad.
			_line([c + Vector2(-12, 13), c + Vector2(-6, 3), c + Vector2(-9, -5), c + Vector2(-2, -15)], col, 2.0)
			_line([c + Vector2(4, 13), c + Vector2(9, 3), c + Vector2(6, -5), c + Vector2(11, -15)], col, 2.0)
		"pflaster":
			for row in 3:
				for k in 3:
					draw_rect(Rect2(c + Vector2(-15 + k * 10 + (4 if row == 1 else 0), -12 + row * 8), Vector2(8, 6)), col, false, 1.6)
		"holzzaun", "zauntor", "flechtzaun":
			for k in 3:
				_line([c + Vector2(-14 + k * 14, -10), c + Vector2(-14 + k * 14, 12)], col, 2.4)
			if kind == "zauntor":
				_line([c + Vector2(-14, -4), c + Vector2(0, 8), c + Vector2(14, -4)], col, 1.8)
				_line([c + Vector2(-14, 8), c + Vector2(14, 8)], col, 1.8)
			elif kind == "flechtzaun":
				for y in [-5.0, 1.0, 7.0]:
					_line([c + Vector2(-17, y + 2), c + Vector2(-7, y - 2), c + Vector2(0, y + 2), c + Vector2(7, y - 2), c + Vector2(17, y + 2)], col, 1.5)
			else:
				_line([c + Vector2(-17, -4), c + Vector2(17, -4)], col, 1.8)
				_line([c + Vector2(-17, 5), c + Vector2(17, 5)], col, 1.8)
		"steinmauer", "mauertor", "mauerpfeiler":
			if kind == "mauerpfeiler":
				draw_rect(Rect2(c + Vector2(-7, -8), Vector2(14, 20)), col, false, 1.8)
				draw_rect(Rect2(c + Vector2(-10, -13), Vector2(20, 5)), col)
			else:
				draw_rect(Rect2(c + Vector2(-17, -8), Vector2(34, 20)), col, false, 1.8)
				_line([c + Vector2(-17, 2), c + Vector2(17, 2)], col, 1.4)
				_line([c + Vector2(-6, -8), c + Vector2(-6, 2)], col, 1.4)
				_line([c + Vector2(7, -8), c + Vector2(7, 2)], col, 1.4)
				if kind == "mauertor":
					draw_rect(Rect2(c + Vector2(-6, 0), Vector2(12, 12)), col)
					draw_circle(c + Vector2(0, 0), 6.0, col, true, -1.0, true)
				else:
					_line([c + Vector2(0, 2), c + Vector2(0, 12)], col, 1.4)
		"fackel":
			_line([c + Vector2(0, 13), c + Vector2(0, -3)], col, 2.4)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -4), c + Vector2(0, -17), c + Vector2(5, -4), c + Vector2(0, 0)]), col)
		"brunnen":
			draw_rect(Rect2(c + Vector2(-12, 2), Vector2(24, 10)), col, false, 1.8)
			_line([c + Vector2(-10, 2), c + Vector2(-10, -10)], col, 1.8)
			_line([c + Vector2(10, 2), c + Vector2(10, -10)], col, 1.8)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -9), c + Vector2(0, -17), c + Vector2(15, -9)]), col)
		"bank":
			_line([c + Vector2(-15, 2), c + Vector2(15, 2)], col, 2.6)
			_line([c + Vector2(-15, -7), c + Vector2(15, -7)], col, 2.0)
			_line([c + Vector2(-11, -7), c + Vector2(-11, 11)], col, 1.8)
			_line([c + Vector2(11, -7), c + Vector2(11, 11)], col, 1.8)
		"blumenbeet", "pflanzkuebel":
			for k in 3:
				var fc := c + Vector2(-10 + k * 10, -6 - (4 if k == 1 else 0))
				draw_circle(fc, 4.0, col, false, 1.6, true)
				_line([fc + Vector2(0, 4), Vector2(fc.x, c.y + 5)], col, 1.5)
			if kind == "pflanzkuebel":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 5), c + Vector2(12, 5), c + Vector2(8, 13), c + Vector2(-8, 13)]), col)
			else:
				_line([c + Vector2(-16, 6), c + Vector2(16, 6), c + Vector2(16, 12), c + Vector2(-16, 12), c + Vector2(-16, 6)], col, 1.6)
		"fahne":
			_line([c + Vector2(-8, 13), c + Vector2(-8, -16)], col, 2.2)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -15), c + Vector2(13, -9), c + Vector2(-6, -3)]), col)
		"marktstand":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-17, -4), c + Vector2(-11, -14), c + Vector2(11, -14), c + Vector2(17, -4)]), col)
			_line([c + Vector2(-13, -4), c + Vector2(-13, 12)], col, 1.8)
			_line([c + Vector2(13, -4), c + Vector2(13, 12)], col, 1.8)
			_line([c + Vector2(-13, 5), c + Vector2(13, 5)], col, 2.2)
		"vogelscheuche":
			_line([c + Vector2(0, 13), c + Vector2(0, -8)], col, 2.2)
			_line([c + Vector2(-14, -3), c + Vector2(14, -3)], col, 2.2)
			draw_circle(c + Vector2(0, -12), 4.5, col, true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -16), c + Vector2(9, -16), c + Vector2(0, -21)]), col)
		"abreissen":
			# Durchgestrichener Ring: Gesetztes wieder wegnehmen.
			draw_circle(c, 12.0, col, false, 2.0, true)
			_line([c + Vector2(-8, -8), c + Vector2(8, 8)], col, 2.4)
		_:
			_person(c + Vector2(0, 2), 30.0, col)


func _shield(c: Vector2, s: float, col: Color, hollow := false) -> void:
	var pts := PackedVector2Array([c + Vector2(-s * 0.8, -s), c + Vector2(s * 0.8, -s), c + Vector2(s * 0.8, s * 0.1),
		c + Vector2(0, s), c + Vector2(-s * 0.8, s * 0.1)])
	if hollow:
		pts.append(pts[0])
		draw_polyline(pts, col, 1.6, true)
	else:
		draw_colored_polygon(pts, col)


## Waffe als Zeichen (Speerspitze am Schaft).
func _arm(c: Vector2, s: float, col: Color) -> void:
	_line([c + Vector2(-s * 0.5, s * 0.6), c + Vector2(s * 0.25, -s * 0.3)], col, 2.0)
	draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.05, -s * 0.38), c + Vector2(s * 0.6, -s * 0.75), c + Vector2(s * 0.36, -s * 0.12)]), col)


func _wehr() -> void:
	_box("tafel", WEHR)
	var fb := UITheme.font_bold()
	var have := game.arms(me)
	var c := Vector2(WEHR.position.x + 24, WEHR.get_center().y + 1)
	_arm(c, 20.0, UITheme.GOLD_LIGHT if have > 0 else UITheme.ASH_TEXT)
	_txt(fb, c + Vector2(14, 6), str(have), 19, UITheme.GOLD_LIGHT if have > 0 else UITheme.ASH_TEXT)
	var n := game.guards(me).size()
	var col := Color(str(KtArt.PEOPLE_LIGHT.get(str(game.players[me].people), "#ecd08f")))
	var c2 := Vector2(WEHR.position.x + 92, c.y)
	_shield(c2, 10.0, col if n > 0 else UITheme.ASH_TEXT, n == 0)
	_txt(fb, c2 + Vector2(14, 6), str(n), 19, UITheme.GOLD_LIGHT if n > 0 else UITheme.ASH_TEXT)


func _costs(c: Vector2, cost: Array, alarm: float) -> void:
	var fb := UITheme.font_bold()
	var shown := 0
	for r in cost.size():
		if int(cost[r]) > 0:
			shown += 1
	# Drei Kosten rücken enger zusammen, damit sie im festen Platz bleiben.
	var pitch := 32.0 if shown <= 2 else 24.0
	var x := c.x - shown * pitch * 0.5
	for r in cost.size():
		var n := int(cost[r])
		if n <= 0:
			continue
		var lack: bool = int(game.players[me].res[r]) < n
		draw_texture_rect(Res.icon(r), Rect2(x, c.y - 9, 18, 18), false, Color(1, 1, 1, 0.55) if lack else Color.WHITE)
		var col := UITheme.LACQUER_LINE if lack else UITheme.GOLD_LIGHT
		if lack and alarm > 0.0:
			col = col.lerp(Color("#ffd9cc"), alarm)
		_txt(fb, Vector2(x + 18, c.y + 5), str(n), 14, col)
		x += pitch


func _stock() -> void:
	_box("tafel", STOCK)
	var fb := UITheme.font_bold()
	var res: Array = game.players[me].res
	for r in Res.COUNT:
		var c := Vector2(STOCK.position.x + 30 + r * 70, STOCK.get_center().y)
		ResCoin.draw_coin(self, c, 14.0, r, int(res[r]) <= 0, float(_flash[r]))
		_txt(fb, c + Vector2(19, 7), str(int(res[r])), 19, UITheme.GOLD_LIGHT if int(res[r]) > 0 else UITheme.ASH_TEXT)


func _folk() -> void:
	_box("tafel", FOLK)
	var fb := UITheme.font_bold()
	var col := Color(str(KtArt.PEOPLE_LIGHT.get(str(game.players[me].people), "#ecd08f")))
	var c := Vector2(FOLK.position.x + 24, FOLK.get_center().y + 2)
	_person(c, 26.0, col)
	_txt(fb, c + Vector2(14, 5), "%d/%d" % [game.pop(me), game.beds(me)], 19, UITheme.GOLD_LIGHT)
	# Freie Insulaner (ohne Arbeit): hohle Figur.
	var idle := game.idle_count(me)
	var c2 := Vector2(FOLK.position.x + 112, c.y)
	_person(c2, 26.0, UITheme.PARCHMENT if idle > 0 else UITheme.ASH_TEXT, true)
	_txt(fb, c2 + Vector2(14, 5), str(idle), 19, UITheme.GOLD_LIGHT if idle > 0 else UITheme.ASH_TEXT)


## Seitenwähler: drei Marken übereinander, die gewählte Seite leuchtet.
func _tab() -> void:
	var rect := tab_rect()
	_box("neutral", rect, "focus" if tab_hover else "")
	for n in pages.size():
		var c := rect.position + Vector2(TAB_W * 0.5, 18.0 + n * 24.0)
		var col := UITheme.GOLD_LIGHT if n == page else UITheme.GOLD_SHADE
		match n:
			0:
				draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 0), c + Vector2(0, -7), c + Vector2(8, 0)]), col)
				draw_rect(Rect2(c + Vector2(-6, 0), Vector2(12, 7)), col, n == page, -1.0 if n == page else 1.4)
			1:
				for k in 3:
					_line([c + Vector2(-7 + k * 7, -6), c + Vector2(-7 + k * 7, 7)], col, 1.8)
				_line([c + Vector2(-10, 0), c + Vector2(10, 0)], col, 1.4)
			_:
				draw_circle(c + Vector2(0, -2), 4.0, col, n == page, -1.0 if n == page else 1.4, true)
				_line([c + Vector2(0, 2), c + Vector2(0, 8)], col, 1.5)


func _bar() -> void:
	if pages.size() > 1:
		_tab()
	for i in slots.size():
		var rect := bar_rect(i)
		var kind := str(slots[i])
		var locked := slot_locked(i)
		var state := ""
		if ghost == kind:
			state = "selected"
		elif locked:
			state = "disabled"
		elif i == bar_sel or i == bar_hover:
			state = "focus"
		_box("neutral", rect, state)
		_glyph(kind, rect.position + Vector2(SLOT.x * 0.5, 31), UITheme.ASH_TEXT if locked else UITheme.GOLD_LIGHT)
		var cost_c := rect.position + Vector2(SLOT.x * 0.5, SLOT.y - 17)
		if slot_arms(i) > 0:
			var lack := game.arms(me) < slot_arms(i)
			var acol := UITheme.LACQUER_LINE if lack else UITheme.GOLD_LIGHT
			if lack and i == _deny_slot and _deny > 0.0:
				acol = acol.lerp(Color("#ffd9cc"), _deny)
			_arm(cost_c + Vector2(-9, 0), 15.0, acol)
			_txt(UITheme.font_bold(), cost_c + Vector2(3, 5), str(slot_arms(i)), 14, acol)
		else:
			_costs(cost_c, slot_cost(i), _deny if i == _deny_slot else 0.0)


## Schild am Ziel unter dem Zeiger: Münze und Rest der Quelle, darunter die Arbeitsplätze (besetzt / frei).
func _hover() -> void:
	if hover.is_empty() or ghost != "":
		return
	var tk := str(hover.tk)
	var t := int(hover.t)
	var total := game.slots_at(tk, t)
	if total <= 0:
		return
	var busy := game.workers_at(tk, t)
	var r := -1
	var left := -1
	if tk == "n":
		r = Res.KEYS.find(str(game.cfg.nodes[game.nodes[t].kind].res))
		left = int(game.nodes[t].left)
	elif game.source_alive(tk, t):
		r = Res.KEYS.find(str(game.btype(game.building(t)).res))
	var width := maxf(total * 22.0 + 16.0, 78.0 if r >= 0 else 0.0)
	var rect := Rect2(hover_px.x - width * 0.5, hover_px.y - 66, width, 54 if r >= 0 else 30)
	rect.position.x = clampf(rect.position.x, 8.0, size.x - width - 8.0)
	rect.position.y = maxf(rect.position.y, 64.0)
	_box("plakette", rect)
	var y := rect.position.y + 15
	if r >= 0:
		draw_texture_rect(Res.icon(r), Rect2(rect.get_center().x - (22 if left >= 0 else 10), y - 10, 20, 20), false)
		if left >= 0:
			_txt(UITheme.font_bold(), Vector2(rect.get_center().x + 2, y + 6), str(left), 16, UITheme.GOLD_LIGHT)
		y += 24
	var col := Color(str(KtArt.PEOPLE_LIGHT.get(str(game.players[me].people), "#ecd08f")))
	for k in total:
		var c := Vector2(rect.get_center().x - (total - 1) * 11.0 + k * 22.0, y + 1)
		_person(c, 20.0, col if k < busy else UITheme.GOLD_SHADE, k >= busy)


func _keys(pairs: Array) -> void:
	var x := size.x - 20.0
	# Fest über der Leiste, rechts: So liegt kein Hinweis auf einem Platz, egal wie lang er ist.
	var y := size.y - SLOT.y - 26.0
	var f := UITheme.font_body()
	var fb := UITheme.font_bold()
	var fsz := UITheme.fs(15)
	for i in range(pairs.size() - 1, -1, -1):
		var tw := f.get_string_size(pairs[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		x -= tw
		_txt(f, Vector2(x, y), pairs[i][1], fsz, UITheme.PARCHMENT)
		var kw := maxf(22.0, fb.get_string_size(pairs[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 10.0)
		x -= kw + 6
		draw_style_box(UITheme.kt("pergfeld"), Rect2(x, y - 16, kw, 21))
		draw_string(fb, Vector2(x, y - 1), pairs[i][0], HORIZONTAL_ALIGNMENT_CENTER, kw, 13, UITheme.TUSCHE)
		x -= 16


func _hints() -> void:
	var pad := device_kind != "keyboard"
	var ok := "A" if pad else "Enter"
	var back := "B" if pad else "Esc"
	if ghost == "abreissen":
		_keys([[ok, tr("Abräumen")], [back, tr("Zurück")]])
	elif ghost != "":
		_keys([[ok, tr("Setzen")], [back, tr("Zurück")]])
	elif bar_sel >= 0:
		_keys([["▲▼", tr("Seite")], [ok, tr("Wählen")], [back, tr("Zurück")]])
	elif not hover.is_empty():
		_keys([[ok, tr("Schicken")], ["X", tr("Abrufen")], ["Y", tr("Bauen")]])
	else:
		_keys([["Y", tr("Bauen")]])


func _draw() -> void:
	if game == null:
		return
	if reticle and not paused:
		var c := size * 0.5
		var col := UITheme.GOLD_LIGHT if ghost == "" or ghost_ok else UITheme.LACQUER_LINE
		draw_circle(c + Vector2(0, 1), 9.0, Color(0.04, 0.03, 0.01, 0.4), false, 3.0, true)
		draw_circle(c, 9.0, col, false, 1.8, true)
		draw_circle(c, 1.6, col, true, -1.0, true)
	_hover()
	_stock()
	_folk()
	_wehr()
	_bar()
	if not paused:
		_hints()


## Prüft die festen Flächen (Tests, Layout-Matrix): nichts ragt aus dem Bild, nichts überlappt.
func layout_findings() -> Array[String]:
	var out: Array[String] = []
	var rects: Array = [STOCK, FOLK, WEHR]
	if pages.size() > 1:
		rects.append(tab_rect())
	for i in slots.size():
		rects.append(bar_rect(i))
	var screen := Rect2(Vector2.ZERO, size)
	for a in rects.size():
		if not screen.encloses(rects[a]):
			out.append("Fläche %d ragt aus dem Bild" % a)  # i18n: aus
		for b in range(a + 1, rects.size()):
			if (rects[a] as Rect2).intersects(rects[b]):
				out.append("Flächen %d und %d überlappen" % [a, b])  # i18n: aus
	return out
