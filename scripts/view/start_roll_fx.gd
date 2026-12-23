extends RefCounted
## Startwurf um die Reihenfolge (Teil von fx.gd, läuft in dessen Takt und ruht unter Abdeckbildern):
##   - nach jedem Wurf steht neben dem Spieler links ein Schild mit Würfel und Summe
##   - bei Gleichstand werden die Schilder der Gleichstehenden rot und ein Hinweis nennt sie
##   - steht die Reihenfolge fest, zeigt eine Tafel 1., 2., 3. (4.) mit Volkszeichen, Farbe und Namen
## game_screen ruft clear(), wenn die Startaufstellung beginnt.

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

const TIE := Color("#c0392b")
const BOARD_LEFT := 350.0
## Oberkante des Gleichstand-Hinweises: unter dem Band „… würfelt um die Reihenfolge“ (RollStage.PIN_Y,
## unterste Zeile bei ca. 152 px), sonst verdeckt das Band des nächsten Werfers den Hinweis.
const NOTE_Y := 160.0

var fx  # fx.gd
var started := {}  # Zähler für Tests: art -> Anzahl
var _signs := {}  # Spieler -> {panel, label, sb}
var _note: Control
var _order: Control
var _pop := 0.0


func _init(fx_ref) -> void:
	fx = fx_ref


func _count(kind: String) -> void:
	started[kind] = int(started.get(kind, 0)) + 1


func on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"start_rolled":
			if int(d.get("round", 1)) > 1 and is_instance_valid(_note):
				_note.queue_free()
			_set_sign(int(d.player), int(d.sum), false)
		"start_tie":
			var names: Array[String] = []
			for g in d.groups:
				for p in g:
					_set_sign(int(p), -1, true)
					names.append(fx._name(int(p)))
			_show_note("Gleichstand – noch einmal!")  # wer, steht oben und an den roten Schildern
			_count("tie")
		"start_order":
			if is_instance_valid(_note):
				_note.queue_free()
			_show_order(d.order)


func has_order() -> bool:
	return is_instance_valid(_order)


func clear() -> void:
	for p in _signs:
		if is_instance_valid(_signs[p].panel):
			_signs[p].panel.queue_free()
	_signs.clear()
	for c in [_note, _order]:
		if is_instance_valid(c):
			c.queue_free()
	_note = null
	_order = null


func sign_text(p: int) -> String:
	return _signs[p].label.text if _signs.has(p) else ""


# --- Schild mit Würfelsumme neben dem Spieler --------------------------------------------

func _set_sign(p: int, sum: int, tie: bool) -> void:
	if not _signs.has(p):
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(UiTheme.PARCHMENT, 0.96)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(UiTheme.R_M)
		sb.content_margin_left = 8
		sb.content_margin_right = 10
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		panel.add_theme_stylebox_override("panel", sb)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		panel.add_child(row)
		var die := DieIcon.new()
		die.custom_minimum_size = Vector2(26, 26)
		die.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(die)
		var l := Label.new()
		l.add_theme_font_override("font", UiTheme.font_title())
		l.add_theme_font_size_override("font_size", UiTheme.FS_LEAD)
		l.add_theme_color_override("font_color", UiTheme.INK)
		row.add_child(l)
		fx._root.add_child(panel)
		_signs[p] = {"panel": panel, "label": l, "sb": sb}
		_count("sign")
	var s: Dictionary = _signs[p]
	if sum >= 0:
		s.label.text = str(sum)
		s.panel.scale = Vector2.ONE * 1.3
	s.sb.border_color = TIE if tie else fx._color(p)
	s.sb.set_border_width_all(4 if tie else 3)
	s.panel.reset_size()


func update(_delta: float) -> void:
	for p in _signs:
		var panel: PanelContainer = _signs[p].panel
		if not is_instance_valid(panel):
			continue
		var at: Vector2 = fx.yield_seq.anchor_fn(p).call()
		var sz := panel.get_combined_minimum_size()
		panel.pivot_offset = Vector2(0, sz.y * 0.5)
		panel.position = at + Vector2(30, -sz.y * 0.5)
		panel.scale = panel.scale.lerp(Vector2.ONE, 0.2)
	if is_instance_valid(_order):
		_order.scale = _order.scale.lerp(Vector2.ONE, 0.2)
		_center(_order, 0.5, BOARD_LEFT)


# --- Hinweis bei Gleichstand -------------------------------------------------------------

func _show_note(text: String) -> void:
	if is_instance_valid(_note):
		_note.queue_free()
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiTheme.wood_panel(TIE, 0.94, 3))
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme.font_title())
	l.add_theme_font_size_override("font_size", UiTheme.FS_SUBHEAD)
	panel.add_child(l)
	fx._root.add_child(panel)
	_note = panel
	_center(panel, 0.0, BOARD_LEFT)
	panel.position.y = NOTE_Y


## Mittig über dem Spielbrett (rechts der Spielerleiste und des Protokolls).
func _center(c: Control, y_frac: float, left := 0.0) -> void:
	var vp: Vector2 = fx._root.get_viewport_rect().size if fx._root.is_inside_tree() else Vector2(1280, 720)
	var sz := c.get_combined_minimum_size()
	c.size = sz
	c.pivot_offset = sz * 0.5
	c.position = Vector2(maxf(left, left + (vp.x - left - sz.x) * 0.5), vp.y * y_frac - (sz.y * 0.5 if y_frac > 0.3 else 0.0))


# --- Tafel mit der Reihenfolge -----------------------------------------------------------

func _show_order(order: Array) -> void:
	_count("order")
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiTheme.wood_panel(UiTheme.GOLD, 0.96, 4))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var title := Label.new()
	title.text = "Reihenfolge"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiTheme.font_title())
	title.add_theme_font_size_override("font_size", UiTheme.FS_DISPLAY)
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	col.add_child(title)
	for k in order.size():
		var p := int(order[k])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var rank := Label.new()
		rank.text = "%d." % (k + 1)
		rank.custom_minimum_size = Vector2(40, 0)
		rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rank.add_theme_font_override("font", UiTheme.font_title())
		rank.add_theme_font_size_override("font_size", UiTheme.FS_HEADING)
		row.add_child(rank)
		var pl = fx.game.players[p]
		# Porträt im Medaillon statt nur des Volkssymbols.
		var sym = load("res://scripts/ui/medallion.gd").make(str(pl.people_id), fx._color(p), 34.0)
		sym.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sym)
		var name_l := Label.new()
		name_l.text = fx._name(p) + ("  – beginnt" if k == 0 else "")
		name_l.add_theme_font_override("font", UiTheme.font_title())
		name_l.add_theme_font_size_override("font_size", UiTheme.FS_LEAD)
		row.add_child(name_l)
		col.add_child(row)
	var sub := Label.new()
	sub.text = "Startaufstellung: %s" % _snake_text(order.size())
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", UiTheme.FS_BODY)
	col.add_child(sub)
	fx._root.add_child(panel)
	_order = panel
	_center(panel, 0.5, BOARD_LEFT)
	panel.scale = Vector2.ONE * 0.85


static func _snake_text(n: int) -> String:
	var parts: Array[String] = []
	for k in n:
		parts.append(str(k + 1))
	for k in range(n - 1, -1, -1):
		parts.append(str(k + 1))
	return ", ".join(parts)


## Kleiner Würfel (fünf Augen) fürs Schild.
class DieIcon extends Control:
	func _draw() -> void:
		var s := size
		var r := Rect2(Vector2(2, 2), s - Vector2(4, 4))
		draw_rect(r, Color.WHITE)
		draw_rect(r, UiTheme.INK, false, 2.0)
		var pip := s.x * 0.09
		for f in [Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.5, 0.5), Vector2(0.3, 0.7), Vector2(0.7, 0.7)]:
			draw_circle(s * f, pip, UiTheme.INK)
