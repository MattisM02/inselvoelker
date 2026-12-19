extends Control
## Werkbank im Archipel-Modus: ein Fenster für alle eigenen Werkstätten. Der Spieler wählt eine Ware
## und stellt sie von Hand her; die passende Werkstatt sucht das Spiel selbst (oder er legt sie fest).
## Alles hat einen festen Platz: Knöpfe und Kacheln bewegen sich nie, nur ihr Inhalt ändert sich.
## Eingaben kommen vom Bildschirm (handle, release, hover); gezeichnet wird im Entwurfsmaß 1280 × 720.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")

signal changed
signal closed

const RAW := 5
const PANEL := Rect2(110, 52, 1060, 538)
const TILE_X := 400.0
const TILE_Y := 114.0
const TILE_W := 142.0
const TILE_H := 226.0
const TILE_STEP := 153.0
const BENCH := Rect2(400, 346, 754, 94)
const STOCK := Rect2(400, 446, 754, 62)
const SHOPS := Rect2(126, 140, 260, 260)
const MONUMENT := Rect2(126, 408, 260, 100)
const BUTTON_Y := 520.0
const BUTTON_H := 54.0
## Knöpfe: [Befehl, linke Kante, Breite].
const BUTTONS: Array = [[&"accept", 169.0, 190.0], [&"x", 373.0, 330.0], [&"y", 717.0, 210.0], [&"back", 941.0, 170.0]]
const CRAFT_SECONDS := 0.5
const HOLD_SECONDS := 0.3
const LANDS: Array[String] = ["Wald", "Hügel", "Weideland", "Ackerland", "Gebirge"]
const BLOCK_TEXT := {
	"done": "Kraft verbraucht",
	"full": "Lager voll",
	"turn": "Nur im eigenen Zug",
	"none": "Keine Werkstatt",
}

var game: AGame
var player := 0
var color := Color.WHITE
var reduce_motion := false
## Gewählte Ware (0 Bretter … 4 Quader).
var focus := 0
## Fest gewählte Werkstatt (Index in _shops) oder -1: das Spiel nimmt die beste.
var pin := -1
## Belege der Herstellungen seit dem Öffnen, für „Rückgängig“.
var undo: Array = []

var _shops: Array = []
var _anims: Array = []
var _pending: Array = [0, 0, 0, 0, 0]
var _queue: Array = []
var _queue_wait := 0.0
var _hold := false
var _hold_wait := 0.0
var _bump: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _deny := 0.0
var _hover_button := -1
var _hover_shop := -2
var _press: Array = [0.0, 0.0, 0.0, 0.0]
var _o := Vector2.ZERO
var _glyphs: Array = []


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)


func is_open() -> bool:
	return visible


## Öffnet die Werkbank für Spieler p. shop = {hex, slot}: diese Werkstatt ist gleich fest gewählt.
## kind: Art des Geräts (für die Tastenbilder in den Knöpfen).
func open(g: AGame, p: int, player_color: Color, shop := {}, kind := "keyboard") -> void:
	game = g
	for old in _glyphs:
		old.queue_free()
	_glyphs.clear()
	for b in BUTTONS:
		var glyph := ButtonGlyph.make(kind, b[0], 26.0)
		add_child(glyph)
		_glyphs.append(glyph)
	player = p
	color = player_color
	undo.clear()
	_anims.clear()
	_queue.clear()
	_pending = [0, 0, 0, 0, 0]
	_hold = false
	_hover_button = -1
	_hover_shop = -2
	pin = -1
	_shops = game.workshops_of(p)
	for i in _shops.size():
		if not shop.is_empty() and int(_shops[i].hex) == int(shop.hex) and int(_shops[i].slot) == int(shop.slot) and _can_pin(i):
			pin = i
	focus = _suggest()
	visible = true
	set_process(true)
	queue_redraw()
	changed.emit()


func close() -> void:
	_finish_all()
	_queue.clear()
	_hold = false
	visible = false
	set_process(false)
	closed.emit()


## Ware, mit der man am besten anfängt: was dem Monument am meisten hilft, sonst die erste mögliche.
func _suggest() -> int:
	var plan := game.monument_craft_plan(player)
	if pin < 0 and not plan.is_empty():
		return int(plan[0].ware)
	if pin < 0:
		for r in RAW:
			if block(r) == "":
				return r
	return int(_shops[maxi(0, pin)].ware) if not _shops.is_empty() else 0


# ---------------------------------------------------------------- Lage

## Die Werkstatt, die Ware r herstellen würde: die fest gewählte oder die beste freie; sonst {}.
func shop_for(r: int) -> Dictionary:
	if pin >= 0 and pin < _shops.size():
		return _shops[pin]
	return game.pick_workshop(player, r)


## Warum Ware r jetzt nicht geht ("" = geht), siehe AGame.craft_block.
func block(r: int) -> String:
	var w := shop_for(r)
	if w.is_empty():
		return "done" if _shops.any(func(s): return int(s.ware) == r) else "none"
	return game.craft_block(player, int(w.hex), int(w.slot), r)


func bonus_for(r: int) -> int:
	var w := shop_for(r)
	return 0 if w.is_empty() else game.craft_bonus(player, int(w.hex), int(w.slot), r)


func block_text(r: int) -> String:
	var why := block(r)
	if why == "raw":
		return tr("%s fehlt (%d von %d)") % [tr(AGame.NAMES[r]), int(game.players[player].stock[r]), int(game.rules.get("workshop_in", 2))]
	if why == "ware":
		return tr("Hier nur %s") % tr(AGame.NAMES[RAW + int(shop_for(r).ware)])
	return tr(BLOCK_TEXT.get(why, "")) if why != "" else ""


## Vorrat, wie er gezeigt wird: Waren, die noch zur Werkbank unterwegs sind, zählen erst bei Ankunft.
func shown(good: int) -> int:
	var n: int = game.players[player].stock[good]
	return n - int(_pending[good - RAW]) if good >= RAW else n


## Was der nächsten Monument-Stufe an Ware r noch fehlt (-1: die Stufe braucht sie nicht).
func missing(r: int) -> int:
	var pl: Dictionary = game.players[player]
	if int(pl.monument) >= game.monument_stages(player):
		return -1
	var need: int = game.monument_cost(player)[RAW + r]
	return -1 if need <= 0 else maxi(0, need - int(pl.stock[RAW + r]))


## Brauchen spätere Stufen des Monuments Ware r?
func needed_later(r: int) -> bool:
	for st in range(int(game.players[player].monument) + 1, game.monument_stages(player)):
		if game.monument_cost(player, st)[RAW + r] > 0:
			return true
	return false


func shop_name(w: Dictionary) -> String:
	var h: Dictionary = game.board.hexes[int(w.hex)]
	var res := game.board.hex_res(int(w.hex))
	return "%s %d" % [tr(LANDS[res]) if res >= 0 else "", int(h.number)]


## Zeile unter dem Fenster: Grund, Zugabe oder Bedienhilfe zur gewählten Ware.
func info_text() -> String:
	if not visible or game == null:
		return ""
	var why := block_text(focus)
	if why != "":
		if free_now() <= 0:
			return tr("Alle Werkstätten haben für diesen Zug gearbeitet.")
		return why + "."
	var w := shop_for(focus)
	var where := tr("Werkstatt %s") % shop_name(w)
	if bonus_for(focus) > 0:
		return tr("%s: Zugabe +1, weil die Ware zum Feld passt und dort dein Ertragsgebäude steht.") % where
	return tr("%s: 2 %s werden 1 %s.") % [where, tr(AGame.NAMES[focus]), tr(AGame.NAMES[RAW + focus])]


func free_now() -> int:
	return game.crafts_free(player)


# ---------------------------------------------------------------- Eingabe

func handle(cmd: StringName) -> void:
	match cmd:
		&"left":
			_move(-1)
		&"right":
			_move(1)
		&"up":
			_pin_step(-1)
		&"down":
			_pin_step(1)
		&"accept":
			_press[0] = 1.0
			_hold = true
			_hold_wait = CRAFT_SECONDS
			_craft(focus)
		&"x":
			_press[1] = 1.0
			_monument()
		&"y":
			_press[2] = 1.0
			_undo()
		&"back":
			Audio.play("ui_back")
			close()
			return
		&"wb_shop":
			if _hover_shop >= -1 and _can_pin(_hover_shop):
				pin = _hover_shop
				Audio.play("ui_move")
			else:
				_deny = 1.0
				Audio.play("not_allowed")
	queue_redraw()
	changed.emit()


func release(cmd: StringName) -> void:
	if cmd == &"accept":
		_hold = false


func _move(step: int) -> void:
	focus = wrapi(focus + step, 0, RAW)
	Audio.play("ui_move")


func _pin_step(step: int) -> void:
	if _shops.is_empty():
		return
	for i in _shops.size() + 1:
		pin = wrapi(pin + 1 + step, 0, _shops.size() + 1) - 1
		if _can_pin(pin):
			break
	Audio.play("ui_move")


## Fest wählbar ist nur eine Werkstatt, die in diesem Zug noch Kraft hat (-1 = „die beste“ geht immer).
## Sonst lehnte die Werkbank jede Ware ab, obwohl andere Werkstätten noch frei sind.
func _can_pin(i: int) -> bool:
	return i < 0 or game.crafts_left(player, int(_shops[i].hex), int(_shops[i].slot)) > 0


## Zeiger über dem Fenster: markiert, was darunter liegt, und liefert den Befehl für einen Klick ("" = nichts).
func hover(pos: Vector2) -> StringName:
	var at := pos - global_position - _o
	var hit: StringName = &""
	var button := -1
	for i in BUTTONS.size():
		if Rect2(BUTTONS[i][1], BUTTON_Y, BUTTONS[i][2], BUTTON_H).has_point(at):
			button = i
			hit = BUTTONS[i][0]
	var shop := -2
	for i in range(-1, _shops.size()):
		if _shop_rect(i).has_point(at):
			shop = i
			hit = &"wb_shop"
	for r in RAW:
		if Rect2(TILE_X + r * TILE_STEP, TILE_Y, TILE_W, TILE_H).has_point(at):
			hit = &"accept"
			if focus != r:
				focus = r
				changed.emit()
	if button != _hover_button or shop != _hover_shop:
		_hover_button = button
		_hover_shop = shop
	queue_redraw()
	# Ein Klick ins Fenster soll nie das Brett dahinter ziehen.
	return hit if hit != &"" else (&"wb_none" if PANEL.has_point(at) else &"")


# ---------------------------------------------------------------- Herstellen

func _craft(r: int, shop := {}) -> bool:
	var w := shop if not shop.is_empty() else shop_for(r)
	var rec := {} if w.is_empty() else game.craft(player, int(w.hex), int(w.slot), r)
	if rec.is_empty():
		_hold = false
		_deny = 1.0
		Audio.play("not_allowed")
		return false
	# Abkürzen: Was noch läuft, landet sofort.
	_finish_all()
	undo.append(rec)
	_pending[r] += int(rec.made)
	_anims.append({"t": 0.0, "ware": r, "made": int(rec.made), "landed": false, "struck": false,
		"secs": 0.12 if reduce_motion else CRAFT_SECONDS})
	_shops = game.workshops_of(player)
	# Ist die fest gewählte Werkstatt fertig, sucht das Spiel wieder selbst die beste.
	if pin >= 0 and int(_shops[pin].left) <= 0 and game.crafts_free(player) > 0:
		pin = -1
	_bump[r] = 1.0
	Audio.play(["res_wood", "res_brick", "res_wool", "res_grain", "res_ore"][r], -3.0, 1.0 + 0.04 * (undo.size() % 4))
	return true


func _land(a: Dictionary) -> void:
	if bool(a.landed):
		return
	a.landed = true
	_pending[int(a.ware)] = maxi(0, int(_pending[int(a.ware)]) - int(a.made))
	_bump[RAW + int(a.ware)] = 1.0
	Audio.play("card_gain", -5.0, 1.15)


func _finish_all() -> void:
	for a in _anims:
		_land(a)
	_anims.clear()


func _undo() -> void:
	_queue.clear()
	_finish_all()
	if undo.is_empty() or not game.uncraft(undo[-1]):
		_deny = 1.0
		Audio.play("not_allowed")
		return
	var rec: Dictionary = undo.pop_back()
	_shops = game.workshops_of(player)
	_bump[int(rec.ware)] = 1.0
	_bump[RAW + int(rec.ware)] = 1.0
	Audio.play("ui_back")


## Ein Druck: alles herstellen, was der nächsten Monument-Stufe hilft und heute geht.
func _monument() -> void:
	var plan := game.monument_craft_plan(player)
	if plan.is_empty():
		_deny = 1.0
		Audio.play("not_allowed")
		return
	_queue = plan
	_queue_wait = 0.0
	_run_queue()


func _run_queue() -> void:
	while not _queue.is_empty() and _queue_wait <= 0.0:
		var step: Dictionary = _queue.pop_front()
		focus = int(step.ware)
		if not _craft(focus, step):
			_queue.clear()
			return
		_queue_wait = 0.0 if reduce_motion else 0.24
	changed.emit()


func monument_count() -> int:
	return game.monument_craft_plan(player).size()


func _process(delta: float) -> void:
	if not visible:
		return
	var busy := false
	for a in _anims:
		a.t += delta / float(a.secs)
		if float(a.t) >= 0.4 and not bool(a.struck):
			a.struck = true
		if float(a.t) >= 1.0:
			_land(a)
		busy = true
	_anims = _anims.filter(func(a): return float(a.t) < 1.0)
	if not _queue.is_empty():
		_queue_wait -= delta
		_run_queue()
		busy = true
	elif _hold:
		# Halten wiederholt, solange es geht.
		_hold_wait -= delta
		if _hold_wait <= 0.0:
			_hold_wait = HOLD_SECONDS
			if block(focus) == "":
				_craft(focus)
				changed.emit()
			else:
				_hold = false
		busy = true
	for i in _bump.size():
		if _bump[i] > 0.0:
			_bump[i] = maxf(0.0, _bump[i] - delta * 3.5)
			busy = true
	for i in _press.size():
		if _press[i] > 0.0:
			_press[i] = maxf(0.0, _press[i] - delta * 5.0)
			busy = true
	if _deny > 0.0:
		_deny = maxf(0.0, _deny - delta * 3.0)
		busy = true
	if busy:
		queue_redraw()


# ---------------------------------------------------------------- Zeichnen

func _txt(pos: Vector2, text: String, width: float, font_size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, bold := false) -> void:
	var font := UITheme.font_bold() if bold else UITheme.font_body()
	var fs := UITheme.fs(font_size)
	while fs > 11 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	draw_string(font, _o + pos, text, align, width, fs, col)


func _box(rect: Rect2, fill: Color, border: Color, width := 2, radius := 10) -> void:
	draw_style_box(UITheme.panel_style(fill, border, width, radius), Rect2(_o + rect.position, rect.size))


func _tri(at: Vector2, dir: Vector2, r := 5.0) -> void:
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([_o + at + dir * r, _o + at - dir * r + side * r, _o + at - dir * r - side * r]), Color(UITheme.GOLD, 0.8))


func _good(center: Vector2, px: float, good: int, dim := false) -> void:
	AHud.draw_good(self, Rect2(_o + center - Vector2(px, px) * 0.5, Vector2(px, px)), good, dim)


func _shop_rect(i: int) -> Rect2:
	if i < 0:
		return Rect2(SHOPS.position, Vector2(SHOPS.size.x, 36))
	var n := maxi(1, _shops.size())
	var h := minf(58.0, (SHOPS.size.y - 42.0) / n - 6.0)
	return Rect2(SHOPS.position + Vector2(0, 42.0 + i * (h + 6.0)), Vector2(SHOPS.size.x, h))


func _stock_center(good: int) -> Vector2:
	return STOCK.position + Vector2(36.5 + good * 73.0 + (24.0 if good >= RAW else 0.0), 30.0)


func _draw() -> void:
	if game == null or not visible:
		return
	_o = (size - Vector2(1280, 720)) * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.02, 0.72))
	var shake := sin(_deny * 22.0) * 5.0 * _deny
	draw_style_box(UITheme.wood_panel(UITheme.GOLD), Rect2(_o + PANEL.position, PANEL.size))
	UITheme.draw_corner_studs(self, Rect2(_o + PANEL.position, PANEL.size))
	# Kopf: Titel links, freie Herstellungen rechts.
	var title_size := UITheme.fs(30)
	while title_size > 18 and UITheme.font_title().get_string_size(tr("Werkbank"), HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > 300.0:
		title_size -= 1
	draw_string(UITheme.font_title(), _o + Vector2(130, 98), tr("Werkbank"), HORIZONTAL_ALIGNMENT_LEFT, 300, title_size, UITheme.GOLD)
	var free := free_now()
	var cap := 0
	for w in _shops:
		cap += int(w.cap)
	_txt(Vector2(640, 95), tr("Freie Herstellungen"), 300, 18, UITheme.PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	var pips := mini(cap, 9)
	for i in pips:
		var c := _o + Vector2(962 + i * 20, 88)
		if i < free:
			draw_circle(c, 7.5, UITheme.GOLD)
		else:
			draw_arc(c, 6.5, 0, TAU, 20, Color(UITheme.PARCHMENT_DIM, 0.6), 2.0, true)
	_txt(Vector2(962 + pips * 20, 96), "%d/%d" % [free, cap], 60, 22, UITheme.PARCHMENT if free > 0 else UITheme.PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true)
	_draw_shops()
	_draw_monument()
	for r in RAW:
		_draw_tile(r, shake if r == focus else 0.0)
	# Kleine Pfeile: Links/Rechts wechselt die Ware, Hoch/Runter die Werkstatt.
	var ty := TILE_Y + TILE_H * 0.5
	_tri(Vector2(TILE_X - 9, ty), Vector2(-1, 0))
	_tri(Vector2(TILE_X + 4 * TILE_STEP + TILE_W + 9, ty), Vector2(1, 0))
	_tri(Vector2(SHOPS.end.x - 26, SHOPS.position.y - 13), Vector2(0, -1))
	_tri(Vector2(SHOPS.end.x - 10, SHOPS.position.y - 13), Vector2(0, 1))
	_draw_bench()
	_draw_stock()
	_draw_buttons()
	for a in _anims:
		_draw_flight(a)


func _draw_shops() -> void:
	_txt(Vector2(SHOPS.position.x + 2, SHOPS.position.y - 8), tr("Deine Werkstätten"), SHOPS.size.x, 16, UITheme.PARCHMENT_DIM)
	var active := shop_for(focus)
	for i in range(-1, _shops.size()):
		var rect := _shop_rect(i)
		var chosen := pin == i
		var hot := _hover_shop == i
		_box(rect, UITheme.WOOD_LIGHT if chosen else (UITheme.WOOD.lightened(0.06) if hot else UITheme.WOOD), UITheme.GOLD if chosen else UITheme.PANEL_BORDER, 3 if chosen else 1, 8)
		if i < 0:
			_txt(rect.position + Vector2(12, 25), tr("Beste Werkstatt nehmen"), rect.size.x - 24, 16, UITheme.GOLD if chosen else UITheme.PARCHMENT, HORIZONTAL_ALIGNMENT_LEFT, chosen)
			continue
		var w: Dictionary = _shops[i]
		var works := not active.is_empty() and int(active.hex) == int(w.hex) and int(active.slot) == int(w.slot)
		var two := rect.size.y >= 44.0
		var base := rect.position + Vector2(12, 23 if two else rect.size.y * 0.5 + 6)
		# Kleiner Zeiger: diese Werkstatt stellt die gewählte Ware her.
		if works:
			draw_colored_polygon(PackedVector2Array([_o + rect.position + Vector2(-9, rect.size.y * 0.5 - 7), _o + rect.position + Vector2(1, rect.size.y * 0.5),
				_o + rect.position + Vector2(-9, rect.size.y * 0.5 + 7)]), UITheme.GOLD)
		_txt(base, shop_name(w), 104, 17, UITheme.PARCHMENT if int(w.left) > 0 else UITheme.PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true)
		for k in int(w.cap):
			var c := _o + rect.position + Vector2(rect.size.x - 16 - (int(w.cap) - 1 - k) * 17, 17 if two else rect.size.y * 0.5)
			if k < int(w.left):
				draw_circle(c, 6.0, UITheme.GOLD)
			else:
				draw_arc(c, 5.0, 0, TAU, 16, Color(UITheme.PARCHMENT_DIM, 0.6), 2.0, true)
		var res := game.board.hex_res(int(w.hex))
		var has_bonus: bool = res >= 0 and game.workshop_bonus(player, int(w.hex), res)
		var used := bool(game.slots[int(w.hex)][int(w.slot)].get("bonus_used", false))
		if two:
			_txt(rect.position + Vector2(12, rect.size.y - 9), tr("Stufe %d") % int(w.level), 70, 14, UITheme.PARCHMENT_DIM)
		if has_bonus:
			var by: float = rect.position.y + (rect.size.y - 14 if two else rect.size.y * 0.5)
			var bcol := Color(UITheme.GOLD, 0.4 if used else 1.0)
			if two:
				_txt(Vector2(rect.position.x + 84, by + 5), tr("Zugabe +1"), 136, 14, bcol, HORIZONTAL_ALIGNMENT_RIGHT, true)
			else:
				_txt(Vector2(rect.position.x + 118, by + 5), "+1", 24, 14, bcol, HORIZONTAL_ALIGNMENT_LEFT, true)
			_good(Vector2(rect.position.x + rect.size.x - 22 if two else rect.position.x + 156, by), 22, RAW + res, used)


func _draw_monument() -> void:
	_box(MONUMENT, UITheme.WOOD_DARK, UITheme.PANEL_BORDER, 1, 8)
	var pl: Dictionary = game.players[player]
	var stage := int(pl.monument)
	var at := MONUMENT.position
	if stage >= game.monument_stages(player):
		_txt(at + Vector2(12, 26), tr("Monument vollendet"), MONUMENT.size.x - 24, 16, UITheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
		return
	_txt(at + Vector2(12, 24), tr("%s · Stufe %d braucht") % [tr(game.monument_name(player)), stage + 1], MONUMENT.size.x - 24, 15, UITheme.PARCHMENT_DIM)
	var cost := game.monument_cost(player)
	var x := 12.0
	var y := 46.0
	for r in RAW:
		if cost[RAW + r] <= 0:
			continue
		var have := mini(shown(RAW + r), cost[RAW + r])
		var done: bool = have >= cost[RAW + r]
		_good(at + Vector2(x + 13, y + 2), 26, RAW + r)
		_txt(at + Vector2(x + 30, y + 9), "%d/%d" % [have, cost[RAW + r]], 52, 17, UITheme.OK if done else UITheme.PARCHMENT, HORIZONTAL_ALIGNMENT_LEFT, true)
		x += 82.0
		if x > MONUMENT.size.x - 70.0:
			x = 12.0
			y += 30.0


func _draw_tile(r: int, shake: float) -> void:
	var rect := Rect2(TILE_X + r * TILE_STEP + shake, TILE_Y, TILE_W, TILE_H)
	var why := block(r)
	var ok := why == ""
	var sel := r == focus
	if sel:
		draw_style_box(UITheme.button_box("focus"), Rect2(_o + rect.position, rect.size))
	else:
		_box(rect, UITheme.WOOD, UITheme.PANEL_BORDER, 1)
	var cx := rect.position.x + TILE_W * 0.5
	var top := rect.position.y
	var pulse: float = 1.0 + 0.16 * float(_bump[r])
	_good(Vector2(cx, top + 46), 76.0 * pulse, RAW + r, not ok)
	var ink := UITheme.PARCHMENT if ok else Color(UITheme.PARCHMENT_DIM, 0.6)
	_txt(Vector2(rect.position.x + 6, top + 108), tr(AGame.NAMES[RAW + r]), TILE_W - 12, 19, UITheme.GOLD if sel and ok else ink, HORIZONTAL_ALIGNMENT_CENTER, true)
	# Rezept: 2 Rohstoff werden 1 Ware, mit Zugabe +1.
	var bonus := bonus_for(r)
	var need := int(game.rules.get("workshop_in", 2))
	var rx := cx - (60.0 if bonus > 0 else 46.0)
	_txt(Vector2(rx, top + 139), str(need), 14, 17, ink, HORIZONTAL_ALIGNMENT_LEFT, true)
	_good(Vector2(rx + 26, top + 133), 24, r, not ok)
	AHud.draw_arrow(self, _o + Vector2(rx + 42, top + 133), 16.0, UITheme.GOLD if ok else Color(UITheme.PARCHMENT_DIM, 0.5))
	_good(Vector2(rx + 76, top + 133), 24, RAW + r, not ok)
	if bonus > 0:
		_txt(Vector2(rx + 92, top + 139), "+%d" % bonus, 28, 17, UITheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	# Vorrat vorher und nachher.
	var have := shown(RAW + r)
	var made := int(game.rules.get("workshop_out", 1)) + bonus
	var stock_text := tr("Vorrat %d") % have
	if ok:
		stock_text = tr("Vorrat %d → %d") % [have, mini(int(game.rules.get("stock_limit", 12)), have + made)]
	_txt(Vector2(rect.position.x + 6, top + 168), stock_text, TILE_W - 12, 16, ink, HORIZONTAL_ALIGNMENT_CENTER)
	var miss := missing(r)
	var m_text := tr("Monument: erst später") if needed_later(r) else tr("Monument: nicht nötig")
	var m_col := Color(UITheme.PARCHMENT_DIM, 0.7)
	if miss > 0:
		m_text = tr("Monument: fehlt %d") % miss
		m_col = UITheme.GOLD
	elif miss == 0:
		m_text = tr("Monument: reicht")
		m_col = UITheme.OK
	_txt(Vector2(rect.position.x + 6, top + 190), m_text, TILE_W - 12, 14, m_col, HORIZONTAL_ALIGNMENT_CENTER)
	if not ok:
		_txt(Vector2(rect.position.x + 6, top + 213), block_text(r), TILE_W - 12, 14, UITheme.WARN, HORIZONTAL_ALIGNMENT_CENTER, true)


func _bench_top() -> Vector2:
	return BENCH.position + Vector2(BENCH.size.x * 0.5, 66)


func _draw_bench() -> void:
	# Tischplatte mit zwei Beinen.
	var mid := _bench_top()
	var top := Rect2(Vector2(BENCH.position.x + 40, mid.y), Vector2(BENCH.size.x - 80, 14))
	draw_rect(Rect2(_o + top.position, top.size), Color("#8a5a33"))
	draw_rect(Rect2(_o + top.position + Vector2(0, 10), Vector2(top.size.x, 4)), Color("#6e4526"))
	for x in [top.position.x + 26, top.end.x - 40]:
		draw_rect(Rect2(_o + Vector2(x, top.end.y), Vector2(14, 12)), Color("#6e4526"))
	var u := -1.0
	var ware := focus
	for a in _anims:
		ware = int(a.ware)
		u = clampf((float(a.t) - 0.3) / 0.45, 0.0, 1.0) if float(a.t) >= 0.3 and float(a.t) < 0.75 else -1.0
	# Links: welche Werkstatt gerade arbeitet.
	var w := shop_for(ware)
	if not w.is_empty():
		_txt(Vector2(top.position.x + 8, mid.y - 30), tr("Es arbeitet"), 200, 14, UITheme.PARCHMENT_DIM)
		_txt(Vector2(top.position.x + 8, mid.y - 10), tr("Werkstatt %s") % shop_name(w), 200, 17, UITheme.PARCHMENT, HORIZONTAL_ALIGNMENT_LEFT, true)
	_draw_tool(ware, mid, u)


## Werkzeug der Ware auf der Werkbank; u = Fortschritt des Schlags (0–1), -1 = ruht.
func _draw_tool(ware: int, at: Vector2, u: float) -> void:
	var k := 1.45
	var base := _o + at
	draw_set_transform(base, 0.0, Vector2(k, k))
	var p := Vector2.ZERO
	var work := 0.0 if u < 0.0 else sin(u * TAU * 2.0)
	var steel := Color("#c9cdd2")
	var wood := Color("#a8743f")
	match ware:
		0:
			# Säge über einem Balken.
			draw_rect(Rect2(p + Vector2(-58, -12), Vector2(116, 12)), wood)
			draw_rect(Rect2(p + Vector2(-58, -12), Vector2(116, 3)), Color("#c08f55"))
			var sx := work * 16.0
			draw_colored_polygon(PackedVector2Array([p + Vector2(-34 + sx, -30), p + Vector2(34 + sx, -24), p + Vector2(34 + sx, -12), p + Vector2(-34 + sx, -12)]), steel)
			draw_rect(Rect2(p + Vector2(-48 + sx, -34), Vector2(16, 24)), Color("#6e4526"))
			if u >= 0.0:
				for i in 4:
					draw_circle(p + Vector2(-20 + i * 14 + sx * 0.4, -4 + 10.0 * u * (1 + i % 2)), 2.0, Color("#e6c98f", 1.0 - u))
		1, 3:
			# Ofen: Ziegel rot, Brot hell; die Öffnung glüht beim Arbeiten.
			var dome := Color("#b5694a") if ware == 1 else Color("#cdb38a")
			draw_circle(p + Vector2(0, -8), 28, dome)
			draw_rect(Rect2(p + Vector2(-28, -8), Vector2(56, 8)), dome)
			draw_rect(Rect2(p + Vector2(14, -44), Vector2(9, 14)), dome.darkened(0.15))
			var glow := 0.3 if u < 0.0 else 0.5 + 0.5 * absf(work)
			draw_circle(p + Vector2(0, -10), 13, Color("#3a2416"))
			draw_rect(Rect2(p + Vector2(-13, -10), Vector2(26, 10)), Color("#3a2416"))
			draw_circle(p + Vector2(0, -8), 9, Color(1.0, 0.62, 0.22, glow))
			if u >= 0.0:
				for i in 3:
					draw_circle(p + Vector2(18.5, -50 - 10.0 * u - i * 7), 3.0 + i, Color(0.92, 0.9, 0.85, 0.5 * (1.0 - u)))
		2:
			# Webrahmen mit Schiffchen.
			draw_rect(Rect2(p + Vector2(-44, -42), Vector2(88, 5)), wood)
			draw_rect(Rect2(p + Vector2(-44, -42), Vector2(5, 42)), wood)
			draw_rect(Rect2(p + Vector2(39, -42), Vector2(5, 42)), wood)
			for i in 9:
				draw_line(p + Vector2(-34 + i * 8.5, -37), p + Vector2(-34 + i * 8.5, -2), Color("#e9dcc0"), 2.0)
			draw_rect(Rect2(p + Vector2(-34, -14), Vector2(68, 12)), Color("#5f7fa8"))
			draw_rect(Rect2(p + Vector2(-9 + work * 26.0, -24), Vector2(18, 6)), Color("#c98c5a"))
		_:
			# Hammer auf einem Quader.
			draw_rect(Rect2(p + Vector2(-26, -24), Vector2(52, 24)), Color("#a9aaa4"))
			draw_rect(Rect2(p + Vector2(-26, -24), Vector2(52, 5)), Color("#c4c5bf"))
			var ang := -1.0 + (0.0 if u < 0.0 else absf(work))
			draw_set_transform(base + Vector2(40, -26) * k, ang, Vector2(k, k))
			draw_rect(Rect2(Vector2(-4, -34), Vector2(7, 36)), wood)
			draw_rect(Rect2(Vector2(-14, -44), Vector2(27, 14)), steel)
			draw_set_transform(base, 0.0, Vector2(k, k))
			if u >= 0.0 and absf(work) > 0.85:
				for i in 3:
					draw_circle(p + Vector2(4 + i * 7, -30 - i * 4), 2.2, Color("#ffe2a0"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_stock() -> void:
	_box(STOCK, UITheme.WOOD_DARK, UITheme.PANEL_BORDER, 1, 8)
	var ok := block(focus) == ""
	var need := int(game.rules.get("workshop_in", 2))
	var limit := int(game.rules.get("stock_limit", 12))
	for g in AGame.GOODS:
		var c := _stock_center(g)
		var n := shown(g)
		var pulse: float = 1.0 + 0.3 * float(_bump[g])
		_good(c + Vector2(-20, 0), 30.0 * pulse, g, n <= 0)
		var after := n
		if ok and g == focus:
			after = n - need
		elif ok and g == RAW + focus:
			after = mini(limit, n + int(game.rules.get("workshop_out", 1)) + bonus_for(focus))
		if after != n:
			_txt(c + Vector2(-1, 7), "%d → %d" % [n, after], 38, 17, UITheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
		else:
			_txt(c + Vector2(1, 8), str(n), 30, 20, UITheme.PARCHMENT if n > 0 else Color(UITheme.PARCHMENT_DIM, 0.6), HORIZONTAL_ALIGNMENT_LEFT, true)
	var sep := _o + STOCK.position + Vector2(5 * 73.0 + 12.0, 10)
	draw_line(sep, sep + Vector2(0, STOCK.size.y - 20), Color(UITheme.PANEL_BORDER, 0.7), 2.0)


func _draw_buttons() -> void:
	var count := monument_count()
	var texts: Array = [tr("Herstellen"), tr("Fürs Monument herstellen (%d)") % count if count > 0 else tr("Fürs Monument herstellen"), tr("Rückgängig"), tr("Fertig")]
	var enabled: Array = [block(focus) == "", count > 0, not undo.is_empty(), true]
	# Geht gar nichts mehr, ist „Fertig“ der naheliegende Knopf.
	var nothing := true
	for r in RAW:
		if block(r) == "":
			nothing = false
	var primary := 3 if nothing else 0
	for i in BUTTONS.size():
		var rect := Rect2(BUTTONS[i][1], BUTTON_Y, BUTTONS[i][2], BUTTON_H)
		var state := "focus" if (_hover_button == i or _press[i] > 0.0) and enabled[i] else "normal"
		var box: StyleBox = UITheme.primary_box(state) if i == primary and enabled[i] else UITheme.button_box(state)
		draw_style_box(box, Rect2(_o + rect.position, rect.size))
		var col: Color = UITheme.PARCHMENT if enabled[i] else Color(UITheme.PARCHMENT_DIM, 0.45)
		if i == primary and enabled[i]:
			col = UITheme.INK
		# Tastenbild links im Knopf (fester Platz), der Text daneben.
		if i < _glyphs.size():
			var glyph: Control = _glyphs[i]
			glyph.position = _o + rect.position + Vector2(14, (BUTTON_H - glyph.size.y) * 0.5)
			glyph.modulate.a = 1.0 if enabled[i] else 0.45
		_txt(rect.position + Vector2(52, BUTTON_H * 0.5 + 7), texts[i], rect.size.x - 64, 18, col, HORIZONTAL_ALIGNMENT_CENTER, true)


## Rohstoffe wandern auf die Werkbank, die Ware springt in den Vorrat.
func _draw_flight(a: Dictionary) -> void:
	if reduce_motion:
		return
	var t := float(a.t)
	var ware := int(a.ware)
	var bench := _bench_top() + Vector2(0, -24)
	if t < 0.34:
		var k := ease(t / 0.34, 0.5)
		for i in 2:
			var from := _stock_center(ware) + Vector2(-20 + i * 12, 0)
			_good(from.lerp(bench + Vector2(-12 + i * 24, 0), k) + Vector2(0, -sin(k * PI) * 26.0), 28, ware)
	elif t >= 0.7:
		var k := ease((t - 0.7) / 0.3, 0.6)
		for i in int(a.made):
			var to := _stock_center(RAW + ware) + Vector2(-20, 0)
			_good((bench + Vector2(i * 18 - 9 * (int(a.made) - 1), -8)).lerp(to, k) + Vector2(0, -sin(k * PI) * 30.0), 34, RAW + ware)
