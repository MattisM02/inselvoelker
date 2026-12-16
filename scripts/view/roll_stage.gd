extends RefCounted
## Bühne für den Würfelwurf (Teil von fx.gd, im Effekt-Layer; ruht und verschwindet unter Abdeckbildern):
##   WER:    Banner „Name würfelt“ mit Wappen in Volksfarbe, Rahmen in Volksfarbe um die Würfel
##   ZAHL:   „X + Y = Z“ groß über dem Brett, dann als Plakette „Gewürfelt: Z“ unter die Aufforderung (bis Zugende)
##   FOLGEN: Hinweis am blockierten Sturmfeld, Tafel „Ertrag dieser Runde“ bzw. Sturm-Tafel, bis bestätigt
## Die Abfolge steuert yield_fx.gd; game_screen ruft show_who/hide_who.

const Res = preload("res://scripts/core/res.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const VolkSymbol = preload("res://scripts/ui/volk_symbol.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")

const STORM_RED := Color("#b3261e")
## Linker Rand des Brettbereichs (rechts der Spielerleiste), falls die HUD nichts Genaueres liefert.
const BOARD_LEFT := 350.0
## Oberkante der Plakette „Gewürfelt“: unter der Aufforderungszeile der HUD (endet bei ca. 44 px).
const PIN_Y := 52.0
## Würfelanzeige nach dem Wurf: Würfelgröße, Abstand zum rechten Rand und Oberkante (Ecke über dem Meer).
const PIN_DIE := 30.0
const PIN_MARGIN := 14.0
const PIN_TOP := 10.0

var fx  # fx.gd
var started := {}  # Zähler für Tests

var _who: Control
var _who_player := -1
var _frame: DiceFrame
var _sum_panel: Control
var _sum_t := -1.0  # Zeit seit show_sum; < 0 = keine Summe unterwegs
var _sum_hold := 1.5
var _sum_fly := 0.5
var _pin: Control
var _pin_label: Label
var _pin_value := 0
var _pin_dice: Array = [0, 0]
var _notes: Array = []  # [{panel, hex}]
var _table: Control
var _table_hint: Label
var _table_auto := -1.0  # Sekunden bis zur automatischen Bestätigung (< 0 = aus)


func _init(fx_ref) -> void:
	fx = fx_ref


func _count(kind: String) -> void:
	started[kind] = int(started.get(kind, 0)) + 1


func _root() -> Control:
	return fx._root


func _vp() -> Vector2:
	var r: Control = _root()
	if r != null and r.is_inside_tree():
		return r.get_viewport_rect().size
	return Vector2(1280, 720)


## Mitte des Brettbereichs rechts der Spielerleiste.
func _board_center_x() -> float:
	var left := BOARD_LEFT
	if fx.hud != null and fx.hud.has_method("player_rect") and fx.game != null and fx.game.players.size() > 0:
		var r: Rect2 = fx.hud.player_rect(0)
		if r.size != Vector2.ZERO:
			left = r.end.x + 8.0
	return left + (_vp().x - left) * 0.5


static func _title_label(text: String, px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme.font_title())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l


static func _crest(game, p: int, px: float) -> Control:
	var pl = game.players[p]
	var tex: Texture2D = Crest.texture(str(pl.people_id))
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(px, px)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return tr
	var sym = VolkSymbol.new()
	sym.shape = str(pl.people.get("symbol", "circle"))
	sym.color = pl.color()
	sym.custom_minimum_size = Vector2(px, px) * 0.7
	sym.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return sym


func _panel(border: Color, width := 4) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiTheme.wood_panel(border, 0.96, width))
	return panel


# --- WER --------------------------------------------------------------------------------

## Banner „Name würfelt“ (Computer: „Name – Computer würfelt“) und Rahmen um die Würfel in Volksfarbe.
func show_who(p: int, ai: bool, order_roll := false) -> void:
	hide_who()
	if fx.game == null or p < 0:
		return
	_count("who")
	_who_player = p
	var col: Color = fx._color(p)
	var panel := _panel(col, 5)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	row.add_child(_crest(fx.game, p, 64.0))
	var col_box := VBoxContainer.new()
	col_box.add_theme_constant_override("separation", -4)
	col_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col_box)
	col_box.add_child(_title_label(fx._name(p), 34, col.lightened(0.35)))
	var what := "würfelt um die Reihenfolge" if order_roll else "würfelt"
	col_box.add_child(_title_label(("Computer " + what) if ai else what, 22, UiTheme.PARCHMENT))
	_root().add_child(panel)
	_who = panel
	panel.scale = Vector2.ONE * 0.8
	_place_top(panel, PIN_Y + 4.0)
	if _frame == null or not is_instance_valid(_frame):
		_frame = DiceFrame.new()
		_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root().add_child(_frame)
	_frame.color = col
	_frame.visible = true


func hide_who() -> void:
	if is_instance_valid(_who):
		_who.queue_free()
	_who = null


func hide_frame() -> void:
	if is_instance_valid(_frame):
		_frame.visible = false
	_who_player = -1


func who_text() -> String:
	if not is_instance_valid(_who):
		return ""
	var parts: Array[String] = []
	for l in _who.find_children("*", "Label", true, false):
		parts.append((l as Label).text)
	return " ".join(parts)


func _place_top(c: Control, y: float) -> void:
	var sz := c.get_combined_minimum_size()
	c.size = sz
	c.pivot_offset = sz * 0.5
	var pos := Vector2(_board_center_x() - sz.x * 0.5, y)
	# Nicht über das Protokoll oben rechts legen (kleine Fenster, große Bretter): dann nach links rücken,
	# reicht das nicht (Spielerleiste), knapp darunter.
	if fx.hud != null and fx.hud.has_method("log_rect"):
		var lr: Rect2 = fx.hud.log_rect()
		var fit := 1.0
		if lr.size.x > 0.0 and Rect2(pos, sz).intersects(lr):
			# Zwischen Spielerleiste und Protokoll mittig, notfalls etwas kleiner (Mitte bleibt, pivot_offset).
			var avail := lr.position.x - 8.0 - BOARD_LEFT
			fit = clampf(avail / sz.x, 0.6, 1.0)
			pos.x = BOARD_LEFT + avail * 0.5 - sz.x * 0.5
		c.set_meta("fit", fit)
	c.position = pos


# --- ZAHL -------------------------------------------------------------------------------

## „X + Y = Z“ groß über dem Brett; nach hold Sekunden fliegt die Zahl in fly Sekunden zur Plakette.
func show_sum(d1: int, d2: int, sum: int, p: int, hold: float, fly: float) -> void:
	hide_who()
	clear_pin()
	if is_instance_valid(_sum_panel):
		_sum_panel.queue_free()
	_count("sum")
	var border: Color = STORM_RED if sum == 7 else fx._color(p)
	var panel := _panel(border, 6)
	var l := _title_label("%d + %d = %d" % [d1, d2, sum], 72, STORM_RED.lightened(0.5) if sum == 7 else UiTheme.PARCHMENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(l)
	_root().add_child(panel)
	_sum_panel = panel
	_sum_t = 0.0
	_sum_hold = hold
	_sum_fly = fly
	_pin_value = sum
	_pin_dice = [d1, d2]
	panel.scale = Vector2.ONE * 0.6
	_center(panel)
	if hold + fly <= 0.0:
		_finish_sum()


func sum_text() -> String:
	return (_sum_panel.get_child(0) as Label).text if is_instance_valid(_sum_panel) else ""


func _center(c: Control) -> void:
	var sz := c.get_combined_minimum_size()
	c.size = sz
	c.pivot_offset = sz * 0.5
	c.position = Vector2(_board_center_x() - sz.x * 0.5, _vp().y * 0.42 - sz.y * 0.5)


func _finish_sum() -> void:
	if is_instance_valid(_sum_panel):
		_sum_panel.queue_free()
	_sum_panel = null
	_sum_t = -1.0
	show_pin(_pin_value)


## Kleine Würfelanzeige oben rechts in der Ecke (über dem Meer, nie über dem Brett): zwei Würfel mit den Augen
## und die Summe klein daneben; bleibt bis clear_pin (Zugende). Ohne Augenzahlen (0) nur die Summe.
func show_pin(sum: int, d1 := -1, d2 := -1) -> void:
	clear_pin()
	_count("pin")
	if d1 < 0:
		d1 = int(_pin_dice[0])
		d2 = int(_pin_dice[1])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for v in [d1, d2]:
		if int(v) < 1:
			continue
		var die := DieIcon.new()
		die.value = int(v)
		die.custom_minimum_size = Vector2(PIN_DIE, PIN_DIE)
		die.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(die)
	_pin_label = _title_label("%d" % sum, 22, STORM_RED.lightened(0.45) if sum == 7 else UiTheme.PARCHMENT)
	_pin_label.add_theme_color_override("font_outline_color", UiTheme.INK)
	_pin_label.add_theme_constant_override("outline_size", 6)
	_pin_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_pin_label)
	_root().add_child(row)
	_pin = row
	_place_pin()


func _pin_pos(sz: Vector2) -> Vector2:
	return Vector2(_vp().x - PIN_MARGIN - sz.x, PIN_TOP)


func _place_pin() -> void:
	var sz := _pin.get_combined_minimum_size()
	_pin.size = sz
	_pin.position = _pin_pos(sz)


func pin_text() -> String:
	return _pin_label.text if is_instance_valid(_pin) and is_instance_valid(_pin_label) else ""


func clear_pin() -> void:
	if is_instance_valid(_pin):
		_pin.queue_free()
	_pin = null
	_pin_label = null


# --- FOLGEN -----------------------------------------------------------------------------

## Kurzer Hinweis direkt am Feld (z. B. „kein Ertrag – Sturm“).
func hex_note(hi: int, text: String) -> void:
	var panel := _panel(Color("#3a3f4c"), 3)
	panel.add_child(_title_label(text, 20, UiTheme.PARCHMENT))
	_root().add_child(panel)
	_notes.append({"panel": panel, "hex": hi})
	_count("note")


func clear_notes() -> void:
	for n in _notes:
		if is_instance_valid(n.panel):
			n.panel.queue_free()
	_notes.clear()


## Tafel „Ertrag dieser Runde“: je Spieler eine Zeile (Wappen, Name, Rohstoffe oder „nichts“).
## note: Zusatzzeile (z. B. warum es nichts gab). hint: Bestätigung („A: weiter“ als Tastenbild).
func show_yield_table(gains: Array, note: String, confirm_kind: String, auto_secs: float) -> void:
	var rows: Array = []
	for p in fx.game.players.size():
		var items: Array = []
		for r in Res.COUNT:
			var n := int(gains[p][r]) if p < gains.size() else 0
			if n > 0:
				items.append([r, n])
		rows.append({"player": p, "items": items})
	_show_table("Ertrag dieser Runde", UiTheme.GOLD, rows, note, confirm_kind, auto_secs)
	_count("table")


## Sturm-Tafel: wer mehr als 7 Karten hat und wie viele er abwerfen muss.
func show_storm_table(discards: Dictionary, confirm_kind: String, auto_secs: float) -> void:
	var rows: Array = []
	for p in discards:
		rows.append({"player": int(p), "text": "wirft %d Karten ab (hat %d)" % [int(discards[p]), fx.game.players[int(p)].card_count()]})
	var note := "Wer mehr als 7 Karten hat, wirft die Hälfte ab. Danach wird der Sturm versetzt."
	if rows.is_empty():
		note = "Niemand hat mehr als 7 Karten – keiner wirft ab. Danach wird der Sturm versetzt."
	_show_table("Sturm! Eine 7", STORM_RED, rows, note, confirm_kind, auto_secs)
	_count("storm_table")


func _show_table(title: String, border: Color, rows: Array, note: String, confirm_kind: String, auto_secs: float) -> void:
	hide_table()
	var panel := _panel(border, 5)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var t := _title_label(title, 34, border.lightened(0.25))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	for row in rows:
		var p := int(row.player)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.add_child(_crest(fx.game, p, 40.0))
		var name_l := _title_label(fx._name(p), 24, fx._color(p).lightened(0.35))
		name_l.custom_minimum_size = Vector2(190, 0)
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(name_l)
		if row.has("text"):
			var tl := _title_label(str(row.text), 22, UiTheme.PARCHMENT)
			tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(tl)
		elif row.items.is_empty():
			var dash := _title_label("nichts", 22, UiTheme.PARCHMENT_DIM)
			dash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(dash)
		else:
			for it in row.items:
				var nl := _title_label("+%d" % int(it[1]), 26, UiTheme.PARCHMENT)
				nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				line.add_child(nl)
				var icon := TextureRect.new()
				icon.texture = Res.icon(int(it[0]))
				icon.custom_minimum_size = Vector2(30, 30)
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				line.add_child(icon)
		col.add_child(line)
	if note != "":
		var nl := Label.new()
		nl.text = note
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.custom_minimum_size = Vector2(420, 0)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 18)
		nl.add_theme_color_override("font_color", UiTheme.PARCHMENT_DIM)
		col.add_child(nl)
	# Bestätigung: Tastenbild des aktiven Spielers (Kit KeyHints, sonst ButtonGlyph), Computer: von selbst.
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 8)
	col.add_child(foot)
	_table_hint = Label.new()
	_table_hint.add_theme_font_override("font", UiTheme.font_bold())
	_table_hint.add_theme_font_size_override("font_size", 20)
	_table_hint.add_theme_color_override("font_color", UiTheme.PARCHMENT)
	if confirm_kind != "":
		var kit_path := "res://scripts/ui/key_hints.gd"
		if ResourceLoader.exists(kit_path):
			foot.add_child(load(kit_path).make(confirm_kind, "A: weiter"))
			# Hinweis-Label wird hier nicht gebraucht: freigeben (sonst Leck: Label ohne Baum).
			_table_hint.free()
			_table_hint = null
		else:
			foot.add_child(ButtonGlyph.make(confirm_kind, &"accept", 28.0))
			_table_hint.text = "weiter"
			foot.add_child(_table_hint)
	else:
		foot.add_child(_table_hint)
	_table_auto = auto_secs
	_update_auto_text()
	_root().add_child(panel)
	_table = panel
	panel.scale = Vector2.ONE * 0.85
	_center(panel)


func _update_auto_text() -> void:
	if _table_auto >= 0.0 and is_instance_valid(_table_hint):
		_table_hint.text = "Weiter in %d s" % ceili(_table_auto)


func table_open() -> bool:
	return is_instance_valid(_table)


func table_text() -> String:
	if not is_instance_valid(_table):
		return ""
	var parts: Array[String] = []
	for l in _table.find_children("*", "Label", true, false):
		parts.append((l as Label).text)
	return " | ".join(parts)


func hide_table() -> void:
	if is_instance_valid(_table):
		_table.queue_free()
	_table = null
	_table_hint = null
	_table_auto = -1.0


## Läuft im Takt von fx; gibt true zurück, wenn die Tafel gerade von selbst bestätigt werden soll.
func update(delta: float) -> bool:
	if is_instance_valid(_who):
		_who.scale = _who.scale.lerp(Vector2.ONE * float(_who.get_meta("fit", 1.0)), 0.2)
		_place_top(_who, PIN_Y + 4.0)
	if is_instance_valid(_frame) and _frame.visible:
		var r: Rect2 = fx.view.dice_screen_rect() if fx.view != null and fx.view.has_method("dice_screen_rect") else Rect2()
		if r.size == Vector2.ZERO and fx.view != null:
			# Liegende Würfel: Bereich um den Ruheplatz.
			var c: Vector2 = fx.view.dice_screen_pos()
			if c != Vector2.INF:
				var k := _vp().y / 720.0
				r = Rect2(c - Vector2(90, 55) * k, Vector2(180, 110) * k)
		_frame.target = r
		_frame.queue_redraw()
	if _sum_t >= 0.0 and is_instance_valid(_sum_panel):
		_sum_t += delta
		if _sum_t < _sum_hold:
			_sum_panel.scale = _sum_panel.scale.lerp(Vector2.ONE, 0.25)
			_center(_sum_panel)
		else:
			# Zur Plakette hinauf: kleiner werden und nach oben gleiten.
			var k := clampf((_sum_t - _sum_hold) / maxf(0.05, _sum_fly), 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k)
			var sz := _sum_panel.size
			var from := Vector2(_board_center_x() - sz.x * 0.5, _vp().y * 0.42 - sz.y * 0.5)
			# Ziel: die kleine Würfelanzeige oben rechts.
			var to := _pin_pos(Vector2(PIN_DIE * 3.0, PIN_DIE)) - sz * 0.5 * (1.0 - 0.2) + Vector2(PIN_DIE * 1.5, PIN_DIE * 0.5)
			_sum_panel.position = from.lerp(to, e)
			_sum_panel.scale = Vector2.ONE * lerpf(1.0, 0.2, e)
			if k >= 1.0:
				_finish_sum()
	if is_instance_valid(_pin):
		_place_pin()
	for n in _notes:
		if is_instance_valid(n.panel):
			var at: Vector2 = fx.view.screen_pos("hex", int(n.hex))
			var sz: Vector2 = n.panel.get_combined_minimum_size()
			n.panel.size = sz
			n.panel.position = at - Vector2(sz.x * 0.5, sz.y + 18.0)
	if is_instance_valid(_table):
		_table.scale = _table.scale.lerp(Vector2.ONE, 0.2)
		_center(_table)
		if _table_auto >= 0.0:
			_table_auto -= delta
			_update_auto_text()
			if _table_auto <= 0.0:
				_table_auto = -1.0
				return true
	return false


## Alles der Bühne außer der Plakette entfernen (Plakette bleibt bis Zugende).
func clear_sequence() -> void:
	hide_who()
	hide_frame()
	hide_table()
	clear_notes()
	if _sum_t >= 0.0:
		_finish_sum()


## Rahmen in Volksfarbe um die Würfel.
class DiceFrame extends Control:
	var color := Color.WHITE
	var target := Rect2()

	func _draw() -> void:
		if target.size == Vector2.ZERO:
			return
		var r := target.grow(10.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(color, 0.12)
		sb.border_color = color
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(14)
		draw_style_box(sb, r)


## Kleiner Würfel (fünf Augen) für die Plakette.
class DieIcon extends Control:
	const PIPS := {1: [Vector2(0.5, 0.5)], 2: [Vector2(0.28, 0.28), Vector2(0.72, 0.72)],
		3: [Vector2(0.27, 0.27), Vector2(0.5, 0.5), Vector2(0.73, 0.73)],
		4: [Vector2(0.28, 0.28), Vector2(0.72, 0.28), Vector2(0.28, 0.72), Vector2(0.72, 0.72)],
		5: [Vector2(0.27, 0.27), Vector2(0.73, 0.27), Vector2(0.5, 0.5), Vector2(0.27, 0.73), Vector2(0.73, 0.73)],
		6: [Vector2(0.28, 0.24), Vector2(0.72, 0.24), Vector2(0.28, 0.5), Vector2(0.72, 0.5), Vector2(0.28, 0.76), Vector2(0.72, 0.76)]}
	var value := 5

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#f6f1e4")
		sb.border_color = UiTheme.INK
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(int(s.x * 0.18))
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 3
		draw_style_box(sb, Rect2(Vector2(1, 1), s - Vector2(2, 2)))
		var pip := s.x * 0.085
		for f in PIPS.get(clampi(value, 1, 6), []):
			draw_circle(s * f, pip, UiTheme.INK)
