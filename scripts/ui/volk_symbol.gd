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
	return shape_points(shape, c, r)


static func shape_points(shape_name: String, c: Vector2, r: float) -> PackedVector2Array:
	match shape_name:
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


## Symbol als Bild (px × px, transparent), z. B. für das Brett (Option „Volkssymbole auf Figuren“).
## Gleiche Form und dunkle Kante wie die Anzeige in der Oberfläche, dazu ein heller Rand für Kontrast.
static func make_image(shape_name: String, col: Color, px := 64) -> Image:
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(px, px) * 0.5
	var r := px * 0.5 - px * 0.2
	var inner := shape_points(shape_name, c, r)
	var rings: Array = []  # [Polygon, Farbe] von außen nach innen
	if shape_name != "circle":
		var mid := Geometry2D.offset_polygon(inner, px * 0.07, Geometry2D.JOIN_MITER)
		var out := Geometry2D.offset_polygon(inner, px * 0.13, Geometry2D.JOIN_MITER)
		if not out.is_empty():
			rings.append([out[0], Color("#f2ead6")])
		if not mid.is_empty():
			rings.append([mid[0], Color("#1b120b")])
		rings.append([inner, col])
	for y in px:
		for x in px:
			var pt := Vector2(x + 0.5, y + 0.5)
			var pix := Color(0, 0, 0, 0)
			if shape_name == "circle":
				var d := pt.distance_to(c)
				if d <= r:
					pix = col
				elif d <= r + px * 0.07:
					pix = Color("#1b120b")
				elif d <= r + px * 0.13:
					pix = Color("#f2ead6")
			else:
				for ring in rings:
					if Geometry2D.is_point_in_polygon(pt, ring[0]):
						pix = ring[1]
			if pix.a > 0.0:
				img.set_pixel(x, y, pix)
	img.generate_mipmaps()
	return img
