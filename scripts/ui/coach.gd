extends Control
## Hinweistafel der Anleitung: kurzer Text direkt neben der Stelle, um die es geht, mit Pfeil dorthin und
## leuchtendem Ring um die Stelle (Knopf, Handkarten, Spielertafel …).
## Die Tafel sucht sich einmal je Hinweis einen freien Platz (choose_place) und bleibt dann stehen; nur Ring
## und Pfeil folgen der Stelle. Mit next_text trägt sie selbst den Knopf „Weiter“ (handle/hover wie die Menüs).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")

signal confirmed(id)

const WIDTH := 320.0
## Abstand zwischen Tafel und Stelle (Platz für den Pfeil) und zum Bildrand.
const GAP := 18.0
const EDGE := 10.0
## Gewünschter Abstand zu belegten Flächen (choose_place).
const MARGIN := 8.0
const ARROW := Vector2(13, 14)

var panel: PanelContainer
var reduced_motion := false
var _progress: Label
var _text: Label
var _next: PanelContainer
var _next_label: Label
var _glyph: Control
var _kind := "generic"
## Stelle (-> Rect2, leer = keine) und Flächen, die frei bleiben sollen (-> Array[Rect2]).
var _anchor := Callable()
var _blocks := Callable()
## Leuchtrahmen um das Ziel (drei Linien, nach außen schwächer), einmal angelegt.
var _ring_boxes: Array = []
## Flächen, die nur möglichst frei bleiben (Insel).
var _soft := Callable()
var _ring := false
var _time := 0.0
var _place_in := 0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.frame(UITheme.GOLD, Vector2(14, 10)))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	_progress = Label.new()
	_progress.add_theme_font_override("font", UITheme.font_title())
	_progress.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	_progress.add_theme_color_override("font_color", UITheme.GOLD)
	box.add_child(_progress)
	_text = Label.new()
	_text.add_theme_font_override("font", UITheme.font_body())
	_text.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	_text.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Größere Schrift: Tafel wächst mit, damit es nicht mehr Zeilen werden.
	_text.custom_minimum_size.x = WIDTH * UITheme.text_scale
	box.add_child(_text)
	_next = PanelContainer.new()
	_next.add_theme_stylebox_override("panel", UITheme.primary_box("focus"))
	_next.size_flags_horizontal = Control.SIZE_SHRINK_END
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_next.add_child(row)
	_next_label = Label.new()
	_next_label.add_theme_font_override("font", UITheme.font_bold())
	_next_label.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	_next_label.add_theme_color_override("font_color", UITheme.INK)
	row.add_child(_next_label)
	box.add_child(_next)
	visible = false


## Neuer Hinweis. next_text: Beschriftung des eigenen Knopfs ("" = keiner).
func show_tip(progress: String, text: String, anchor: Callable, blocks: Callable, soft: Callable, ring: bool, next_text := "") -> void:
	_anchor = anchor
	_blocks = blocks
	_soft = soft
	_ring = ring
	_progress.text = progress
	_next.visible = next_text != ""
	_next_label.text = next_text
	set_text(text)


## Nur der Text ändert sich (Gerätewechsel): Platz neu bestimmen, weil die Höhe sich ändern kann.
func set_text(text: String) -> void:
	_text.text = text
	visible = true
	panel.modulate.a = 0.0
	_place_in = 2  # zwei Bilder, bis Leiste und Texte ihre Größe haben
	queue_redraw()


func set_kind(kind: String) -> void:
	_kind = kind
	if _glyph != null:
		_glyph.get_parent().remove_child(_glyph)
		_glyph.queue_free()
	_glyph = ButtonGlyph.make(kind, &"accept", UITheme.KEY_GLYPH_SMALL)
	_next_label.get_parent().add_child(_glyph)
	_next_label.get_parent().move_child(_glyph, 0)


func text() -> String:
	return _text.text


func place_now() -> void:
	_place_in = 0
	panel.reset_size()
	panel.position = choose_place(panel.size, _anchor_rect(), _blocks.call() if _blocks.is_valid() else [],
		_soft.call() if _soft.is_valid() else [], get_viewport_rect().size)
	panel.modulate.a = 1.0
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and visible and _place_in == 0:
		_place_in = 2


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if _place_in > 0:
		_place_in -= 1
		if _place_in == 0:
			place_now()
	queue_redraw()


func _anchor_rect() -> Rect2:
	return _anchor.call() if _anchor.is_valid() else Rect2()


## Bester Platz für eine Tafel der Größe sz: neben der Stelle (über, rechts, links, unter), ganz im Bild und
## möglichst ohne Überschneidung mit den belegten Flächen. Ohne Stelle: oben in der Mitte.
static func choose_place(sz: Vector2, at: Rect2, blocks: Array, soft: Array, screen: Vector2) -> Vector2:
	var lo := Vector2(EDGE, EDGE)
	var hi := (screen - sz - lo).max(lo)
	var c := at.get_center()
	var options: Array[Vector2] = []
	if at.has_area():
		options.append(Vector2(c.x - sz.x * 0.5, at.position.y - GAP - sz.y))
		options.append(Vector2(at.end.x + GAP, c.y - sz.y * 0.5))
		options.append(Vector2(at.position.x - GAP - sz.x, c.y - sz.y * 0.5))
		options.append(Vector2(c.x - sz.x * 0.5, at.end.y + GAP))
		# Seitlich versetzt über bzw. unter der Stelle: Der Pfeil zeigt noch auf sie, ein Schild daneben bleibt frei.
		for f in [-0.35, 0.35, -0.2, 0.2]:
			options.append(Vector2(c.x - sz.x * (0.5 + f), at.position.y - GAP - sz.y))
			options.append(Vector2(c.x - sz.x * (0.5 + f), at.end.y + GAP))
	else:
		c = Vector2(screen.x * 0.5, 0)
	# Ausweichplätze im Raster, falls neben der Stelle nichts frei ist.
	for y in 7:
		for x in 9:
			options.append(Vector2(lerpf(lo.x, hi.x, x / 8.0), lerpf(lo.y, hi.y, y / 6.0)))
	var best := lo
	var best_cost := INF
	for i in options.size():
		var p := options[i].clamp(lo, hi)
		var r := Rect2(p, sz)
		var cost := r.get_center().distance_to(c) + i * 0.01
		if at.has_area() and r.intersects(at.grow(GAP * 0.5)):
			cost += 100000.0
		# Echte Überdeckung wiegt schwer, der Sicherheitsrand nur leicht: Ein knapp anliegendes Hafenschild darf
		# die Tafel nicht 600 px von ihrem Knopf wegschieben.
		for b in blocks:
			var hard: float = r.intersection(b).get_area()
			cost += hard * 10.0
			# Der Rand zur Fläche, die die Stelle selbst trägt (etwa die Aktionsleiste um den Knopf), ist gewollt:
			# Die Tafel steht direkt darüber.
			if not (at.has_area() and b.intersects(at)):
				cost += (r.grow(MARGIN).intersection(b).get_area() - hard) * 0.5
		# Weiche Flächen (Insel) überlappen sich; jede Stelle der Tafel zählt höchstens einmal.
		var soft_area := 0.0
		for b in soft:
			soft_area += r.intersection(b).get_area()
		cost += minf(soft_area, r.get_area()) * 0.05
		if cost < best_cost:
			best_cost = cost
			best = p
	return best


func _draw() -> void:
	var at := _anchor_rect()
	if not at.has_area() or _place_in > 0:
		return
	var glow := 0.75 if reduced_motion else 0.6 + 0.4 * sin(_time * 4.0)
	if _ring:
		for k in 3:
			# Rahmen im Kartentisch (eingezogene Ecken, feine Linie), nach außen schwächer.
			if _ring_boxes.size() <= k:
				var nb = UITheme.frame_box(UITheme.GOLD_LIGHT, UITheme.WOOD, 2, UITheme.R_M + k * 3, Vector2.ZERO).duplicate()
				nb.draw_center = false
				nb.shadow_size = 0.0
				_ring_boxes.append(nb)
			var sb: StyleBox = _ring_boxes[k]
			sb.border_color = Color(UITheme.GOLD_LIGHT, glow * [1.0, 0.45, 0.2][k])
			draw_style_box(sb, at.grow(3.0 + k * 3.0))
	var r := panel.get_rect()
	var tip := at.get_center().clamp(r.position, r.end)
	var dir := Vector2.ZERO
	if at.position.y >= r.end.y:
		dir = Vector2.DOWN
	elif at.end.y <= r.position.y:
		dir = Vector2.UP
	elif at.position.x >= r.end.x:
		dir = Vector2.RIGHT
	elif at.end.x <= r.position.x:
		dir = Vector2.LEFT
	if dir == Vector2.ZERO:
		return
	# Fuß des Pfeils auf dem Tafelrand, Abstand zu den runden Ecken.
	var side := dir.orthogonal()
	var base := tip.clamp(r.position + Vector2(24, 24).min(r.size * 0.5), r.end - Vector2(24, 24).min(r.size * 0.5))
	if dir.y != 0.0:
		base.y = r.end.y if dir.y > 0 else r.position.y
	else:
		base.x = r.end.x if dir.x > 0 else r.position.x
	base -= dir * 2.0
	draw_colored_polygon(PackedVector2Array([base + side * ARROW.x, base - side * ARROW.x, base + dir * ARROW.y]), UITheme.GOLD)


# --- Bedienung des eigenen Knopfs (wie MenuList) ------------------------------------

func handle(cmd: StringName) -> void:
	if cmd == &"accept" and _next.visible:
		confirmed.emit("next")


func hover(pos: Vector2) -> StringName:
	return &"accept" if _next.visible and panel.get_global_rect().has_point(pos) else &""
