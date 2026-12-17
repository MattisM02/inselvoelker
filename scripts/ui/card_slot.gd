extends Control
## Leerer Kartenplatz in der Hand: dezente gestrichelte Umrandung in Kartenform (abgerundete Ecken),
## damit die Hand nicht leer wirkt, wo sonst Entwicklungskarten liegen. Feste Größe, keine Maus.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

const DASH := 4.0
const GAP := 3.0
const RADIUS := 5.0

var color := Color(UITheme.PARCHMENT_DIM, 0.38)


static func make(px: Vector2) -> Control:
	var s = load("res://scripts/ui/card_slot.gd").new()
	s.name = "CardSlot"
	s.custom_minimum_size = px
	s.size = px
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _draw() -> void:
	var r := Rect2(Vector2(1.5, 1.5), size - Vector2(3, 3))
	# Leicht dunklere Fläche als Mulde, darauf die Strichellinie.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UITheme.WOOD_DARK, 0.28)
	sb.set_corner_radius_all(int(RADIUS))
	draw_style_box(sb, r)
	var pts := _outline(r)
	for i in pts.size():
		_dashed(pts[i], pts[(i + 1) % pts.size()])


## Umriss als Punktfolge: gerade Kanten, Ecken als kurze Fasen (Low-Poly statt Kreisbogen).
func _outline(r: Rect2) -> PackedVector2Array:
	var c := RADIUS
	var a := r.position
	var b := r.end
	return PackedVector2Array([
		Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])


func _dashed(from: Vector2, to: Vector2) -> void:
	var len := from.distance_to(to)
	if len <= 0.01:
		return
	var dir := (to - from) / len
	var s := 0.0
	while s < len:
		var e := minf(s + DASH, len)
		draw_line(from + dir * s, from + dir * e, color, 1.5, true)
		s = e + GAP
