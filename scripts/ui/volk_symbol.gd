extends Control
## Symbol eines Volkes (Form + Farbe), damit es auch ohne Farbsehen erkennbar ist.
## shape: "circle", "triangle", "diamond", "square"

var shape: String = "circle":
	set(value):
		shape = value
		queue_redraw()

var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()

var outline: Color = Color("#1b120b"):
	set(value):
		outline = value
		queue_redraw()

## Gezeichnete Größe relativ zur Fläche (1 = ganz): so kann ein Symbol kleiner wirken, ohne dass sich seine
## Fläche und damit die Lage der Nachbarn ändert (feste Knöpfe/Leisten).
var fill := 1.0:
	set(value):
		fill = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(28, 28)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y) * fill
	if s <= 2.0:
		return
	var w := maxf(2.0, s * 0.09)
	var r := s * 0.5 - w
	var c := size * 0.5
	if shape == "circle":
		draw_circle(c, r + w, outline, true, -1.0, true)
		draw_circle(c, r, color, true, -1.0, true)
		return
	var pts := _points(c, r)
	var outer := Geometry2D.offset_polygon(pts, w, Geometry2D.JOIN_MITER)
	if not outer.is_empty():
		draw_colored_polygon(outer[0], outline)
	draw_colored_polygon(pts, color)


func _points(c: Vector2, r: float) -> PackedVector2Array:
	match shape:
		"triangle":
			var rt := r * 1.08
			var off := Vector2(0, r * 0.14)
			return PackedVector2Array([
				c + off + Vector2(0, -rt),
				c + off + Vector2(rt * 0.866, rt * 0.5),
				c + off + Vector2(-rt * 0.866, rt * 0.5),
			])
		"diamond":
			return PackedVector2Array([
				c + Vector2(0, -r), c + Vector2(r * 0.8, 0),
				c + Vector2(0, r), c + Vector2(-r * 0.8, 0),
			])
		_:
			var h := r * 0.82
			return PackedVector2Array([
				c + Vector2(-h, -h), c + Vector2(h, -h),
				c + Vector2(h, h), c + Vector2(-h, h),
			])
