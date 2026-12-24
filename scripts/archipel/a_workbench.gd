extends Control
## Werkbank im Archipel-Modus: fünf Karten, eine je Ware. Oben, was herauskommt, unten, was es kostet; ein Druck
## stellt her, Halten wiederholt. Die passende Werkstatt sucht das Spiel selbst (AGame.craft_best).
## Alles hat einen festen Platz: Karten und Knöpfe bewegen sich nie, nur ihr Inhalt ändert sich.
## Eingaben kommen vom Bildschirm (handle, release, hover); gezeichnet wird im Entwurfsmaß 1280 × 720.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const Purpose = preload("res://scripts/archipel/a_purpose.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")

signal changed
signal closed

const RAW := 5
const PANEL := Rect2(90, 62, 1100, 546)
const CARD := Vector2(196, 394)
const CARD_POS := Vector2(122, 126)
const CARD_STEP := 210.0
## Streifen ganz oben auf der Karte: eine Marke je Herstellung.
const STRIP := 38.0
## Unterkante des hellen Teils (die Ware); darunter liegt das dunkle Fach mit den Rohstoffen.
const TOP_H := STRIP + 222.0
## Reihe „wofür“: kleine Bilder aller Verwendungen der Ware, darunter hab ich / brauche ich.
const USE := Vector2(50, 38)
const USE_Y := STRIP + 136.0
const BUTTON_Y := 536.0
const BUTTON_H := 56.0
## Knöpfe: [Befehl, linke Kante, Breite].
const BUTTONS: Array = [[&"y", 400.0, 230.0], [&"back", 650.0, 230.0]]
const CRAFT_SECONDS := 0.5
const HOLD_SECONDS := 0.3
## Ab hier (Anteil der Zeit) springt die Ware heraus.
const POP_AT := 0.45
const KtBox = preload("res://scripts/ui/kt_box.gd")
## Rand um die Tafel, wenn sie verkleinert werden muss (wie UITheme.fit_box im klassischen Spiel).
const FIT_MARGIN := 12.0
const MISSING := UITheme.RED

var game: AGame
var player := 0
var reduce_motion := false
## Gewählte Ware (0 Bretter … 4 Quader).
var focus := 0
## Belege der Herstellungen seit dem Öffnen, für „Rückgängig“.
var undo: Array = []

var _anims: Array = []
var _pending: Array = [0, 0, 0, 0, 0]
var _hold := false
var _hold_wait := 0.0
## Kurzes Aufleuchten je Gut, wenn sich sein Bestand ändert.
var _bump: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _pip := 0.0
var _deny := 0.0
var _hover_button := -1
var _press: Array = [0.0, 0.0]
var _o := Vector2.ZERO
var _glyphs: Array = []
var _key: Control


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	set_process(false)


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_fit_later)
	_fit_later()


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_fit_later)


func _fit_later() -> void:
	_fit.call_deferred()


## Verkleinerung der Tafel auf den freien Platz (1 = volle Größe): Die Tafel ist für 1280×720 gezeichnet; bei UI-Größe
## 125 % (1024×576) ragte sie links und rechts hinaus. Wie UITheme.fit_box: als Ganzes verkleinert, nie vergrößert.
func fit_factor() -> float:
	var room := get_parent_area_size() - Vector2.ONE * FIT_MARGIN * 2.0
	if room.x <= 0.0 or room.y <= 0.0:
		return 1.0
	return minf(1.0, minf(room.x / PANEL.size.x, room.y / PANEL.size.y))


## Die ganze Fläche (Schleier, Tafel, Tastenbilder) wird um fit_factor() verkleinert; damit der Schleier trotzdem das
## ganze Bild deckt, ist die Fläche selbst um denselben Faktor größer.
func _fit() -> void:
	if not is_inside_tree():
		return
	var f := fit_factor()
	var p := get_parent_area_size()
	scale = Vector2(f, f)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = p.x / f - p.x
	offset_bottom = p.y / f - p.y
	queue_redraw()


## Punkt der Tafel (Koordinaten wie PANEL, _card_rect, _button_rect) im Bild (Canvas), für Zeiger und Prüfungen.
func to_canvas(local: Vector2) -> Vector2:
	return global_position + (_origin() + local) * scale.x


func is_open() -> bool:
	return visible


## Öffnet die Werkbank für Spieler p. kind: Art des Geräts (für die Tastenbilder).
func open(g: AGame, p: int, kind := "keyboard") -> void:
	game = g
	player = p
	for old in _glyphs:
		old.queue_free()
	_glyphs.clear()
	for b in BUTTONS:
		_glyphs.append(ButtonGlyph.make(kind, b[0], UITheme.KEY_GLYPH))
	_key = ButtonGlyph.make(kind, &"accept", UITheme.KEY_GLYPH)
	_glyphs.append(_key)
	for glyph in _glyphs:
		add_child(glyph)
	undo.clear()
	_anims.clear()
	_pending = [0, 0, 0, 0, 0]
	_hold = false
	_hover_button = -1
	focus = _suggest()
	_fit()
	visible = true
	set_process(true)
	queue_redraw()
	changed.emit()


func close() -> void:
	_finish_all()
	_hold = false
	visible = false
	set_process(false)
	closed.emit()


## Ware, mit der man am besten anfängt: was dem Monument am meisten fehlt, sonst die erste mögliche.
func _suggest() -> int:
	var best := 0
	var most := -1
	for r in RAW:
		if block(r) == "":
			var open_wares := maxi(0, monument_need(r) - int(game.players[player].stock[RAW + r]))
			if open_wares > most:
				most = open_wares
				best = r
	return best


# ---------------------------------------------------------------- Lage

## Warum Ware r jetzt nicht geht ("" = geht), siehe AGame.craft_block; "none": keine passende Werkstatt.
func block(r: int) -> String:
	var w := game.pick_workshop(player, r)
	if w.is_empty():
		return "done" if game.crafts_for(player, r).y > 0 else "none"
	return game.craft_block(player, w.hex, w.slot, r)


## Wie viele Waren der nächste Druck bringt, Zugabe und Lagergrenze eingerechnet.
func output(r: int) -> int:
	var w := game.pick_workshop(player, r)
	var n := int(game.rules.get("workshop_out", 1))
	if not w.is_empty():
		n += game.craft_bonus(player, w.hex, w.slot, r)
	var room: int = int(game.rules.get("stock_limit", 12)) - int(game.players[player].stock[RAW + r])
	return mini(n, room) if room > 0 else n


## Bestand, wie er gezeigt wird: Waren, die noch unterwegs sind, zählen erst bei Ankunft.
func shown(good: int) -> int:
	var n: int = game.players[player].stock[good]
	return n - int(_pending[good - RAW]) if good >= RAW else n


## Wie viele Waren r die nächste Monument-Stufe kostet (0: keine).
func monument_need(r: int) -> int:
	if int(game.players[player].monument) >= game.monument_stages(player):
		return 0
	return game.monument_cost(player)[RAW + r]


# ---------------------------------------------------------------- Eingabe

## Zurück schließt die Werkbank immer.
func backs() -> bool:
	return true


func handle(cmd: StringName) -> void:
	match cmd:
		&"left", &"right":
			focus = wrapi(focus + (1 if cmd == &"right" else -1), 0, RAW)
			_hold = false
			Audio.play("ui_move")
		&"accept":
			_hold = true
			_hold_wait = CRAFT_SECONDS
			_craft()
		&"y":
			_press[0] = 1.0
			_undo()
		&"back":
			Audio.play("ui_back")
			close()
			return
	queue_redraw()
	changed.emit()


func release(cmd: StringName) -> void:
	if cmd == &"accept":
		_hold = false


## Höhe von „Rückgängig“ und „Fertig“: mit Finger auf kleinem Bild mindestens 44 Punkte (die Tafel hat darunter Platz
## bis PANEL.end.y - 6), am PC BUTTON_H.
func button_h() -> float:
	var px: float = load("res://scripts/ui/touch_scale.gd").pitch_px(get_tree().root) / maxf(scale.x, 0.01) if is_inside_tree() else 0.0
	return clampf(px, BUTTON_H, PANEL.end.y - 6.0 - BUTTON_Y)


func _card_rect(r: int) -> Rect2:
	return Rect2(CARD_POS + Vector2(r * CARD_STEP, 0), CARD)


func _button_rect(i: int) -> Rect2:
	return Rect2(BUTTONS[i][1], BUTTON_Y, BUTTONS[i][2], button_h())


## Zeiger über dem Fenster: markiert, was darunter liegt, und liefert den Befehl für einen Klick ("" = nichts).
func hover(pos: Vector2) -> StringName:
	var at := (pos - global_position) / maxf(scale.x, 0.01) - _origin()
	# Ein Klick ins Fenster soll nie das Brett dahinter ziehen.
	var hit: StringName = &"wb_none" if PANEL.has_point(at) else &""
	_hover_button = -1
	for i in BUTTONS.size():
		if _button_rect(i).has_point(at):
			_hover_button = i
			hit = BUTTONS[i][0]
	for r in RAW:
		if _card_rect(r).has_point(at):
			hit = &"accept"
			if focus != r:
				focus = r
				_hold = false
	queue_redraw()
	return hit


# ---------------------------------------------------------------- Herstellen

func _craft() -> void:
	var rec := game.craft_best(player, focus, undo)
	if rec.is_empty():
		_hold = false
		_deny = 1.0
		Audio.play("not_allowed")
		return
	# Abkürzen: Was noch läuft, landet sofort.
	_finish_all()
	_pending[focus] += int(rec.made)
	_anims.append({"t": 0.0, "ware": focus, "made": int(rec.made), "secs": 0.12 if reduce_motion else CRAFT_SECONDS})
	_bump[focus] = 1.0
	_pip = 1.0
	Audio.play(["res_wood", "res_brick", "res_wool", "res_grain", "res_ore"][focus], -3.0, 1.0 + 0.04 * (undo.size() % 4))


func _land(a: Dictionary) -> void:
	_pending[int(a.ware)] -= int(a.made)
	_bump[RAW + int(a.ware)] = 1.0
	Audio.play("card_gain", -5.0, 1.15)


func _finish_all() -> void:
	for a in _anims:
		_land(a)
	_anims.clear()


func _undo() -> void:
	_hold = false
	_finish_all()
	if undo.is_empty() or not game.uncraft(undo[-1]):
		Audio.play("not_allowed")
		return
	var rec: Dictionary = undo.pop_back()
	focus = int(rec.ware)
	_bump[focus] = 1.0
	_bump[RAW + focus] = 1.0
	Audio.play("ui_back")


func _process(delta: float) -> void:
	var busy := not _anims.is_empty()
	for a in _anims:
		a.t += delta / float(a.secs)
		if float(a.t) >= 1.0:
			_land(a)
	_anims = _anims.filter(func(a): return float(a.t) < 1.0)
	if _hold:
		# Halten wiederholt, solange es geht.
		_hold_wait -= delta
		if _hold_wait <= 0.0:
			_hold_wait = HOLD_SECONDS
			if block(focus) == "":
				_craft()
				changed.emit()
			else:
				_hold = false
	for list in [_bump, _press]:
		for i in list.size():
			busy = busy or list[i] > 0.0
			list[i] = maxf(0.0, list[i] - delta * 3.5)
	busy = busy or _deny > 0.0 or _pip > 0.0
	_deny = maxf(0.0, _deny - delta * 2.5)
	_pip = maxf(0.0, _pip - delta * 3.0)
	if busy:
		queue_redraw()


# ---------------------------------------------------------------- Zeichnen

func _origin() -> Vector2:
	var o := (size - Vector2(1280, 720)) * 0.5
	# Niedriges Bild (UI-Größe 125 %, Handy mit Finger: 576 Zeilen): die Tafel selbst mittig, sonst ragt sie oben hinaus.
	if o.y + PANEL.position.y < 4.0:
		o.y = roundf((size.y - PANEL.size.y) * 0.5 - PANEL.position.y)
	return o


## Text mittig um center, verkleinert auf width.
func _txt(center: Vector2, text: String, width: float, font_size: int, col: Color) -> void:
	var font := UITheme.font_bold()
	var fs := UITheme.fs(font_size)
	while fs > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	draw_string(font, _o + center + Vector2(-width * 0.5, fs * 0.34), text, HORIZONTAL_ALIGNMENT_CENTER, width, fs, col)


func _good(center: Vector2, px: float, good: int) -> void:
	AHud.draw_good(self, Rect2(_o + center - Vector2(px, px) * 0.5, Vector2(px, px)), good)


func _fill(rect: Rect2, col: Color, radius := UITheme.R_M, line := Color.TRANSPARENT) -> void:
	var box := UITheme.panel_style(col, line, UITheme.BORDER if line.a > 0.0 else 0, radius)
	box.shadow_size = 0
	draw_style_box(box, Rect2(_o + rect.position, rect.size))


## Pergament-Zettel oben auf der Karte (die Ware), innerhalb der Doppellinie.
func _paper_rect(r: int) -> Rect2:
	return Rect2(_card_rect(r).position + Vector2(8, STRIP), Vector2(CARD.x - 16, TOP_H - STRIP))


func _ware_at(r: int) -> Vector2:
	return _card_rect(r).position + Vector2(CARD.x * 0.5, STRIP + 50)


func _raw_at(r: int, i: int, need: int) -> Vector2:
	return _card_rect(r).position + Vector2(CARD.x * 0.5 + (i - (need - 1) * 0.5) * 76.0, TOP_H + 58)


func _plate_at(good: int) -> Vector2:
	return _card_rect(good % RAW).position + Vector2(CARD.x * 0.5, STRIP + 116 if good >= RAW else CARD.y - 24)


func _draw() -> void:
	if game == null or not visible:
		return
	_o = _origin()
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.SCRIM)
	var panel := Rect2(_o + PANEL.position, PANEL.size)
	draw_style_box(UITheme.kt("tafel"), panel)
	# Kopf der Tafel in Cinzel-Versalien, Goldlicht.
	var title := UITheme.caps(tr("Werkbank"))
	var title_size := UITheme.fs(UITheme.FS_HEADING)
	while title_size > 18 and UITheme.font_title().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > 260.0:
		title_size -= 1
	draw_string(UITheme.font_title(), _o + Vector2(CARD_POS.x, 107), title, HORIZONTAL_ALIGNMENT_LEFT, 270, title_size, UITheme.GOLD_LIGHT)
	for r in RAW:
		_draw_card(r)
	_draw_buttons()
	for a in _anims:
		_draw_flight(a)


## Marke der Werkstatt dieser Ware. Mit rules.craft_limit eine Marke je Herstellung in diesem Zug (verbrauchte sind
## leer). Ohne passende Werkstatt: ihr Symbol.
func _draw_pips(r: int) -> void:
	var n := game.crafts_for(player, r)
	var mid := _o + _card_rect(r).position + Vector2(CARD.x * 0.5, STRIP * 0.5 + 1)
	if n.y <= 0:
		_draw_workshop(mid, UITheme.LINEN)
		return
	if n.y >= game.UNLIMITED:
		# Herstellen ist nicht begrenzt: ein goldener Hammer zeigt, dass die Werkstatt steht.
		draw_circle(mid, 12.8, UITheme.GOLD_LIGHT, true, -1.0, true)
		draw_arc(mid, 12.8, 0, TAU, 28, UITheme.GOLD_SHADE, 1.3, true)
		_draw_hammer(mid, 12.8, UITheme.INK_ON_GOLD)
		return
	var step := minf(32.0, (CARD.x - 20.0) / n.y)
	var px := step * 0.4
	for i in n.y:
		var c := mid + Vector2((i - (n.y - 1) * 0.5) * step, 0)
		draw_arc(c, px, 0, TAU, 28, UITheme.GOLD_SHADE, 1.3, true)
		if i < n.x:
			draw_circle(c, px, UITheme.GOLD_LIGHT, true, -1.0, true)
		elif i == n.x and _pip > 0.0 and r == focus:
			draw_circle(c, px * _pip, UITheme.GOLD_LIGHT, true, -1.0, true)
		_draw_hammer(c, px, UITheme.INK_ON_GOLD if i < n.x else Color(UITheme.GOLD_SHADE, 0.8))


## Kleines Haus mit Hammer: hier fehlt die Werkstatt.
func _draw_workshop(c: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(-18, -2), c + Vector2(0, -15), c + Vector2(18, -2), c + Vector2(13, -2),
		c + Vector2(13, 14), c + Vector2(-13, 14), c + Vector2(-13, -2)]), col)
	_draw_hammer(c + Vector2(0, 4), 10.0, UITheme.NIGHT)


func _draw_hammer(c: Vector2, r: float, col: Color) -> void:
	draw_set_transform(c, PI * 0.25, Vector2(r, r) / 16.0)
	draw_rect(Rect2(-1.8, -4, 3.6, 15), col)
	draw_rect(Rect2(-7.5, -10, 15, 7), col)
	draw_set_transform(Vector2.ZERO)


func _draw_card(r: int) -> void:
	var rect := _card_rect(r)
	var why := block(r)
	var ok := why == ""
	var sel := r == focus
	var need := int(game.rules.get("workshop_in", 2))
	# Karte wie im Kit: dunkel mit Doppellinie, gewählt mit Goldlinie außen, Rauten und Schein.
	var box: KtBox = UITheme.kt("karte", "focus" if sel else "")
	if sel and _deny > 0.0:
		box = box.duplicate()
		box.focus_color = UITheme.GOLD_LIGHT.lerp(UITheme.LACQUER_LINE, _deny)
		box.border_color = box.border_color.lerp(UITheme.LACQUER_LINE, _deny)
	draw_style_box(box, Rect2(_o + rect.position, rect.size))
	# Oben der Zettel aus Pergament: die Ware mit der Menge, die herauskommt.
	draw_style_box(UITheme.kt("pergfeld"), Rect2(_o + _paper_rect(r).position, _paper_rect(r).size))
	_good(_ware_at(r), 94.0 * (1.0 + 0.1 * float(_bump[RAW + r])), RAW + r)
	var badge := rect.position + Vector2(CARD.x - 34, STRIP + 76)
	# Bis die Ware gelandet ist, bleibt ihre Menge stehen; erst dann gilt die nächste.
	_txt(badge, "×%d" % (int(_pending[r]) if int(_pending[r]) > 0 else output(r)), 44, UITheme.FS_LEAD, UITheme.TUSCHE)
	# Unten die Rohstoffe, die es kostet; der Pfeil zeigt: daraus wird das oben.
	var mid := _o + rect.position + Vector2(CARD.x * 0.5, TOP_H)
	draw_circle(mid, 16.0, UITheme.HOLLOW, true, -1.0, true)
	draw_arc(mid, 16.0, 0, TAU, 32, UITheme.GOLD_SHADE, 1.1, true)
	draw_set_transform(mid, -PI * 0.5)
	KtArt.draw(self, KtArt.icon("pfeil", 22.0, UITheme.GOLD_LIGHT, UITheme.HOLLOW), Rect2(-11, -11, 22, 22))
	draw_set_transform(Vector2.ZERO)
	for i in need:
		_good(_raw_at(r, i, need), 66.0, r)
	if not ok:
		var dim := UITheme.panel_style(Color(UITheme.HOLLOW, 0.62), Color.TRANSPARENT, 0, UITheme.R_L)
		dim.shadow_size = 0
		dim.grain = 0.0
		draw_style_box(dim, Rect2(_o + rect.position, rect.size).grow(-1))
	_draw_pips(r)
	# Fehlendes steht auf Siegellack auf der abgedunkelten Karte.
	if why == "raw":
		for i in range(shown(r), need):
			var c := _raw_at(r, i, need)
			_fill(Rect2(c - Vector2(34, 34), Vector2(68, 68)), UITheme.LACQUER, UITheme.R_M, UITheme.LACQUER_LINE)
			_good(c, 60.0, r)
	_draw_plate(r, str(shown(r)), why == "raw", ok)
	_draw_plate(RAW + r, str(shown(RAW + r)), why == "full", ok)
	_draw_uses(r)
	if sel:
		_key.position = _o + rect.position + Vector2(12, STRIP + 10)
		_key.modulate.a = 1.0 if ok else 0.0


## Wofür die Ware gut ist, auch auf gesperrten Karten hell: Was die nächste Monument-Stufe braucht, hat einen Goldrand.
func _draw_uses(r: int) -> void:
	var uses := Purpose.of(game, player, RAW + r)
	var step := minf(USE.x + 8.0, (CARD.x - 12.0) / uses.size())
	var wide := minf(USE.x, step - 4.0)
	var have := shown(RAW + r)
	for i in uses.size():
		var mid := _card_rect(r).position + Vector2(CARD.x * 0.5 + (i - (uses.size() - 1) * 0.5) * step, USE_Y)
		draw_style_box(UITheme.kt("feld"), Rect2(_o + mid + Vector2(-wide * 0.5, 2), Vector2(wide, USE.y + 20)))
		Purpose.draw_picture(self, Rect2(_o + mid - Vector2(wide * 0.5, 0), Vector2(wide, USE.y)), uses[i], str(game.players[player].people))
		var enough := have >= int(uses[i].need)
		if enough:
			var at := _o + mid + Vector2(-wide * 0.5 + 8.0, 7)
			draw_circle(at, 10.0, UITheme.HOLLOW, true, -1.0, true)
			KtArt.draw(self, KtArt.icon("haken", 14.0, UITheme.MOSS_LINE, UITheme.HOLLOW), Rect2(at - Vector2(7, 7), Vector2(14, 14)))
		_txt(mid + Vector2(0, USE.y + 10), "%d/%d" % [have, int(uses[i].need)], wide - 4.0, 17,
			UITheme.OK if enough else (UITheme.GOLD if bool(uses[i].get("now", false)) else UITheme.PARCHMENT))


## Eigener Bestand als Zahl unter dem Symbol.
func _draw_plate(good: int, text: String, lack: bool, ok: bool) -> void:
	var c := _plate_at(good)
	var w := 50.0
	# Auf dem Zettel ein Pergamentfeld mit Tusche, im dunklen Fach ein Lederfeld; was fehlt, auf Siegellack.
	var fill := UITheme.LACQUER if lack else (UITheme.PARCH_EDGE if good >= RAW else UITheme.LEATHER)
	var line := UITheme.LACQUER_LINE if lack else (UITheme.SEPIA if good >= RAW else UITheme.GOLD_SHADE)
	var ink := UITheme.TUSCHE if good >= RAW and not lack else UITheme.PARCHMENT
	if not ok and not lack:
		fill = fill.darkened(0.45)
		ink = UITheme.ASH_TEXT if good < RAW else UITheme.PARCHMENT
	fill = fill.lerp(UITheme.PARCHMENT, 0.5 * float(_bump[good]))
	_fill(Rect2(c - Vector2(w * 0.5, 15), Vector2(w, 30)), fill, UITheme.R_S, line)
	_txt(c, text, w - 6, UITheme.FS_SUBHEAD, ink)


func _draw_buttons() -> void:
	var enabled: Array = [not undo.is_empty(), true]
	# Geht nichts mehr, ist „Fertig“ der naheliegende Knopf.
	var nothing := range(RAW).all(func(r): return block(r) != "")
	var texts: Array = [tr("Rückgängig"), tr("Fertig")]
	for i in BUTTONS.size():
		var rect := _button_rect(i)
		var state := "normal"
		if not enabled[i]:
			state = "disabled"
		elif _press[i] > 0.5:
			state = "pressed"
		elif _hover_button == i or _press[i] > 0.0:
			state = "hover"
		var role := "haupt" if i == 1 and nothing else "neutral"
		draw_style_box(UITheme.button_box(state, UITheme.R_M, role), Rect2(_o + rect.position, rect.size))
		var glyph: Control = _glyphs[i]
		glyph.position = _o + rect.position + Vector2(16, (rect.size.y - glyph.size.y) * 0.5)
		glyph.modulate.a = 1.0 if enabled[i] else 0.45
		_txt(Vector2(rect.get_center().x + 22, rect.get_center().y), texts[i], rect.size.x - 76, UITheme.FS_SUBHEAD, UITheme.button_text(state, role))


## Rohstoffe fliegen in die Ware, die Ware springt heraus und landet im Bestand.
func _draw_flight(a: Dictionary) -> void:
	if reduce_motion:
		return
	var t := float(a.t)
	var r := int(a.ware)
	var need := int(game.rules.get("workshop_in", 2))
	if t < POP_AT:
		var k := ease(t / POP_AT, 1.6)
		for i in need:
			_good(_raw_at(r, i, need).lerp(_ware_at(r), k), lerpf(66.0, 40.0, k), r)
	else:
		var k := ease((t - POP_AT) / (1.0 - POP_AT), 1.4)
		for i in int(a.made):
			var from := _ware_at(r) + Vector2((i - (int(a.made) - 1) * 0.5) * 60.0, -20)
			_good(from.lerp(_plate_at(RAW + r), k) + Vector2(0, -sin(k * PI) * 30.0), lerpf(84.0, 40.0, k), RAW + r)
