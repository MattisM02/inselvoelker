extends RefCounted
## Bühne für den Würfelwurf (Teil von fx.gd, im Effekt-Layer; ruht und verschwindet unter Abdeckbildern):
##   WER:    Banner „Name würfelt“ mit Wappen in Volksfarbe
##   ZAHL:   kleine Würfelanzeige mit Summe oben rechts (bis Zugende), keine große Summen-Tafel
##   FOLGEN: Hinweis am blockierten Sturmfeld, Tafel „Ertrag dieser Runde“ bzw. Sturm-Tafel, bis bestätigt
## Die Abfolge steuert yield_fx.gd; game_screen ruft show_who/hide_who.

const Res = preload("res://scripts/core/res.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const VolkSymbol = preload("res://scripts/ui/volk_symbol.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const EventRibbon = preload("res://scripts/ui/event_ribbon.gd")

const STORM_RED := Color("#b3261e")
## Linker Rand des Brettbereichs (rechts der Spielerleiste), falls die HUD nichts Genaueres liefert.
const BOARD_LEFT := 350.0
## Oberkante der Plakette „Gewürfelt“: unter der Aufforderungszeile der HUD (endet bei ca. 44 px).
const PIN_Y := 52.0
## Würfelanzeige nach dem Wurf: Würfelgröße, Abstand zum rechten Rand und Oberkante (Ecke über dem Meer).
const PIN_DIE := 30.0
const PIN_MARGIN := 14.0
const PIN_TOP := 10.0
## Abstand der Anzeige zum Ziel im Kopfband.
const PIN_GAP := 22.0

var fx  # fx.gd
var started := {}  # Zähler für Tests

var _who: Control
var _who_player := -1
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


## Ereignis-Band (scripts/ui/event_ribbon.gd) in Farbe col; läuft über update() (step).
func _ribbon(col: Color, title: String, text: String) -> Control:
	var r := EventRibbon.new()
	r.reduced = fx.reduced()
	r.accent = col
	r.title = title
	r.text = text
	return r


## Fläche unter Tafeln: dunkles Holz mit der Messingkante und Rundung aller Plaketten (DESIGN.md), dazu ein
## weicher brauner Schatten, weil sie frei über dem Brett liegt.
static func _soft_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	# Deckend wie jede Tafel (wood_panel): Bei 0,9 schienen Hafenschilder und Zahlenchips durch den Text.
	sb.bg_color = Color(UiTheme.WOOD_DARK, 0.96)
	sb.border_color = UiTheme.BRASS_DARK
	sb.set_border_width_all(UiTheme.BORDER)
	sb.set_corner_radius_all(UiTheme.R_L)
	sb.anti_aliasing = true
	sb.shadow_color = Color(UiTheme.WOOD_DARK, 0.35)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0, 6)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 34
	sb.content_margin_bottom = 16
	return sb


func _panel(border: Color, width := 4) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiTheme.wood_panel(border, 0.96, width))
	return panel


# --- WER --------------------------------------------------------------------------------

## Banner „Name würfelt“ (Computer: „Name – Computer würfelt“).
func show_who(p: int, ai: bool, order_roll := false) -> void:
	hide_who()
	if fx.game == null or p < 0:
		return
	_count("who")
	_who_player = p
	# Ereignis-Band in Volksfarbe mit Wappen statt Kasten (Mattis 18.12.).
	var panel := _ribbon(fx._color(p), fx._name(p), ("Computer " if ai else "") + ("würfelt um die Reihenfolge" if order_roll else "würfelt"))
	if fx.game != null:
		panel.emblem = Crest.texture(fx.game.players[p].people_id)
	panel.play(1000000.0, 0.15, 0.2)
	_root().add_child(panel)
	_who = panel
	panel.scale = Vector2.ONE * 0.8
	_place_top(panel, PIN_Y + 4.0)


func hide_who() -> void:
	if is_instance_valid(_who):
		_who.queue_free()
	_who = null


func hide_frame() -> void:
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

## Keine große Summen-Tafel mehr (Mattis 18.12.2026): die Augen stehen sofort klein in der Plakette.
func show_sum(d1: int, d2: int, sum: int, _p: int, _hold: float, _fly: float) -> void:
	hide_who()
	_count("sum")
	_pin_value = sum
	_pin_dice = [d1, d2]
	show_pin(sum)


func _center(c: Control) -> void:
	var sz := c.get_combined_minimum_size()
	c.size = sz
	c.pivot_offset = sz * 0.5
	c.position = Vector2(_board_center_x() - sz.x * 0.5, _vp().y * 0.42 - sz.y * 0.5)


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
	_pin_label = _title_label("%d" % sum, UiTheme.FS_SUBHEAD, STORM_RED.lightened(0.45) if sum == 7 else UiTheme.PARCHMENT)
	_pin_label.add_theme_color_override("font_outline_color", UiTheme.INK)
	_pin_label.add_theme_constant_override("outline_size", 6)
	_pin_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_pin_label)
	_root().add_child(row)
	_pin = row
	_place_pin()


func _pin_pos(sz: Vector2) -> Vector2:
	# Kartentisch: Mit Kopfband steht die Anzeige im Band, links neben dem Ziel.
	var r: Control = _root()
	var goal := r.get_tree().root.find_child("KopfZiel", true, false) as Label if r != null and r.is_inside_tree() else null  # i18n: aus
	if goal != null and goal.is_visible_in_tree():
		var band: Control = goal.get_parent()
		return Vector2(_vp().x - PIN_MARGIN - goal.get_minimum_size().x - PIN_GAP - sz.x, (band.size.y - sz.y) * 0.5)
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
	panel.add_child(_title_label(text, UiTheme.FS_SUBHEAD, UiTheme.PARCHMENT))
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


## Sturm-Tafel: wer abwerfen muss, als „vorher → nachher“ (wie beim Abwerfen und Handeln).
func show_storm_table(discards: Dictionary, confirm_kind: String, auto_secs: float) -> void:
	var rows: Array = []
	for p in discards:
		var before: int = fx.game.players[int(p)].card_count()
		rows.append({"player": int(p), "text": "%d → %d" % [before, before - int(discards[p])]})
	var note := "Ab %d Karten die Hälfte abwerfen" % (int(fx.game.cfg.get("discard_more_than", 7)) + 1)
	if rows.is_empty():
		note = "Niemand muss abwerfen."
	_show_table("Sturm! Eine 7", STORM_RED, rows, note, confirm_kind, auto_secs)
	_count("storm_table")


func _show_table(title: String, border: Color, rows: Array, note: String, confirm_kind: String, auto_secs: float) -> void:
	hide_table()
	# Kein Kasten mehr: oben ein Ereignis-Band mit Titel, darunter eine randlose, weich auslaufende Holzfläche
	# mit den Zeilen; das Band liegt über ihrer Oberkante.
	var panel := VBoxContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_constant_override("separation", -22)
	var head := _ribbon(border, title, "")
	head.emblem_symbol = "sturm" if border == STORM_RED else "karten"
	head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	head.z_index = 1
	head.play(1000000.0, 0.15, 0.2)
	panel.add_child(head)
	var body := PanelContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_stylebox_override("panel", _soft_box())
	panel.add_child(body)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	body.add_child(col)
	for row in rows:
		var p := int(row.player)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", UiTheme.GAP_L)
		line.add_child(_crest(fx.game, p, 40.0))
		var name_l := _title_label(fx.game.players[p].table_name(), 24, UiTheme.people_text(fx._color(p), UiTheme.WOOD, 0.35))
		name_l.custom_minimum_size = Vector2(190, 0)
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(name_l)
		if row.has("text"):
			var tl := _title_label(str(row.text), UiTheme.FS_SUBHEAD, UiTheme.PARCHMENT)
			tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			# Zahlen untereinander am rechten Rand.
			name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(tl)
		elif row.items.is_empty():
			var dash := _title_label("nichts", UiTheme.FS_SUBHEAD, UiTheme.PARCHMENT_DIM)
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
		nl.add_theme_font_size_override("font_size", UiTheme.FS_BODY)
		nl.add_theme_color_override("font_color", UiTheme.PARCHMENT_DIM)
		col.add_child(nl)
	# Bestätigung: Tastenbild des aktiven Spielers (Kit KeyHints, sonst ButtonGlyph), auch wenn die Tafel
	# nach auto_secs von selbst schließt. Computer: nur die Restzeit.
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 8)
	col.add_child(foot)
	_table_hint = Label.new()
	_table_hint.add_theme_font_override("font", UiTheme.font_bold())
	_table_hint.add_theme_font_size_override("font_size", UiTheme.FS_BODY)
	_table_hint.add_theme_color_override("font_color", UiTheme.PARCHMENT)
	if confirm_kind != "":
		var kit_path := "res://scripts/ui/key_hints.gd"
		if ResourceLoader.exists(kit_path):
			foot.add_child(load(kit_path).make(confirm_kind, "A: weiter"))
			# Hinweis-Label wird hier nicht gebraucht: freigeben (sonst Leck: Label ohne Baum).
			_table_hint.free()
			_table_hint = null
		else:
			foot.add_child(ButtonGlyph.make(confirm_kind, &"accept", UiTheme.KEY_GLYPH))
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
		_who.step(delta)
		_who.scale = _who.scale.lerp(Vector2.ONE * float(_who.get_meta("fit", 1.0)), 0.2)
		_place_top(_who, PIN_Y + 4.0)
	if is_instance_valid(_pin):
		_place_pin()
	for n in _notes:
		if is_instance_valid(n.panel):
			var at: Vector2 = fx.view.screen_pos("hex", int(n.hex))
			var sz: Vector2 = n.panel.get_combined_minimum_size()
			n.panel.size = sz
			n.panel.position = at - Vector2(sz.x * 0.5, sz.y + 18.0)
	if is_instance_valid(_table):
		_table.get_child(0).step(delta)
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
