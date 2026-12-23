extends Control
## Kopfbereich des Fahrenden Händlers im Handelsfenster: ein Angebot auf Pergament (Lesefläche, Tusche) mit
## gestreifter Markise, großem Gesicht, seinem Kurs neben dem durchgestrichenen normalen und einer Marke je übrigem
## Tausch. Alles gezeichnet (keine Bilddateien).
## Eigene Farben, die kein Volk hat: Orange und Creme.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

const ORANGE := Color("#e08a3c")
const CREAM := Color("#f7e6c4")
const CLOTH := Color("#8a4a1e")
const CLOTH_DARK := Color("#54301a")
const HEIGHT := 84.0
const STRIPE := 28.0

var _left := 0
var _total := 0
var _rate := 2
var _normal: Array = []
var _active := true
var _good := -1


class Face extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_face(self, Rect2(Vector2.ZERO, size))

	## Gesicht im Low-Poly-Stil: Turban mit Feder, Schnurrbart, im orange-cremen Ring.
	static func draw_face(ci: CanvasItem, rect: Rect2) -> void:
		var side := minf(rect.size.x, rect.size.y)
		var c := rect.get_center()
		var u := side / 100.0
		var at := func(pts: Array) -> PackedVector2Array:
			var out := PackedVector2Array()
			for i in range(0, pts.size(), 2):
				out.append(c + Vector2(pts[i], pts[i + 1]) * u)
			return out
		ci.draw_circle(c + Vector2(0, 2) * u, 49 * u, Color(0, 0, 0, 0.35), true, -1.0, true)
		ci.draw_circle(c, 48 * u, CREAM, true, -1.0, true)
		ci.draw_circle(c, 45 * u, ORANGE, true, -1.0, true)
		ci.draw_circle(c, 39 * u, Color("#f3cf8e"), true, -1.0, true)
		# Mantel
		ci.draw_colored_polygon(at.call([-27, 27, -14, 18, 0, 22, 14, 18, 27, 27, 15, 35, 0, 38, -15, 35]), Color("#2f7f78"))
		ci.draw_colored_polygon(at.call([-9, 19, 0, 32, 9, 19, 0, 22]), CREAM)
		# Gesicht: links hell, rechts Schattenfläche
		ci.draw_colored_polygon(at.call([-17, -8, 17, -8, 17, 8, 9, 21, -9, 21, -17, 8]), Color("#d99a6a"))
		ci.draw_colored_polygon(at.call([3, -8, 17, -8, 17, 8, 9, 21, 2, 21]), Color("#c4835a"))
		# Bart und Schnurrbart
		ci.draw_colored_polygon(at.call([-16, 8, -7, 13, 7, 13, 16, 8, 10, 24, 0, 31, -10, 24]), Color("#5b3a26"))
		ci.draw_colored_polygon(at.call([0, 8, 8, 8, 18, 4, 13, 13, 0, 13]), Color("#6d4830"))
		ci.draw_colored_polygon(at.call([0, 8, -8, 8, -18, 4, -13, 13, 0, 13]), Color("#7b5338"))
		# Nase und Augen
		ci.draw_colored_polygon(at.call([-1, -3, 4, 7, -4, 7]), Color("#e8ad7d"))
		for x in [-8.0, 8.0]:
			ci.draw_circle(c + Vector2(x, -1) * u, 2.4 * u, UITheme.INK, true, -1.0, true)
			ci.draw_line(c + Vector2(x - 4, -6) * u, c + Vector2(x + 4, -6) * u, Color("#5b3a26"), 2.2 * u, true)
		# Turban in drei Bahnen, Schmuckstein, Feder
		ci.draw_colored_polygon(at.call([8, -24, 14, -40, 24, -34, 20, -24]), Color("#2f9c90"))
		ci.draw_colored_polygon(at.call([-21, -8, -23, -19, -12, -31, 4, -33, 18, -27, 23, -17, 21, -8]), CREAM)
		ci.draw_colored_polygon(at.call([-23, -19, -12, -31, -2, -32.5, 21, -8, 6, -8]), Color("#e7cf9f"))
		ci.draw_colored_polygon(at.call([-21, -8, -22, -14, 22, -14, 21, -8]), ORANGE.darkened(0.12))
		ci.draw_colored_polygon(at.call([0, -22, 5, -15, 0, -9, -5, -15]), Color("#c8463a"))


static func face(px: float) -> Control:
	var f := Face.new()
	f.custom_minimum_size = Vector2(px, px)
	return f


## Rahmen des Fensters, solange der Händler gewählt ist.
static func frame() -> StyleBox:
	return UITheme.frame_box(ORANGE, UITheme.NIGHT, 3, UITheme.R_L, Vector2(16, 12))


func _init() -> void:
	custom_minimum_size.y = HEIGHT
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## t: {rates, normal, left, total} (siehe trade_panel.gd).
func setup(t: Dictionary) -> void:
	_left = int(t.left)
	_total = int(t.total)
	_rate = int(t.rates[0])
	_normal = t.normal


## Gewählt (volle Farben) oder zurückgenommen; good = Gut, dessen normaler Kurs durchgestrichen steht.
func set_active(on: bool, good: int) -> void:
	_active = on
	_good = good
	queue_redraw()


func _draw() -> void:
	modulate = Color.WHITE if _active else Color(0.72, 0.68, 0.64)
	# Das Angebot ist eine Lesefläche: Pergament mit Tuschelinie, oben die Markise des Händlers.
	draw_style_box(UITheme.kt("perg"), Rect2(Vector2.ZERO, size))
	var inset := 7.0
	var room := size.x - inset * 2.0
	var n := maxi(1, int(room / STRIPE))
	var w := room / n
	for i in n:
		var col := ORANGE if i % 2 == 0 else CREAM
		draw_circle(Vector2(inset + (i + 0.5) * w, 15), w * 0.5, col.darkened(0.14), true, -1.0, true)
		draw_rect(Rect2(inset + i * w, 5, w + 0.5, 10), col)
	draw_line(Vector2(inset, 5), Vector2(size.x - inset, 5), UITheme.SEPIA, 1.0, true)
	Face.draw_face(self, Rect2(10, 1, 82, 82))
	var title := UITheme.font_title()
	var word := UITheme.caps(tr("Fahrender Händler"))
	var fs := UITheme.fs(UITheme.FS_SUBHEAD)
	while fs > UITheme.MIN_FONT and title.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x * 0.5 - 108:
		fs -= 1
	draw_string(title, Vector2(104, 58), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.TUSCHE)
	draw_string(UITheme.font_italic(), Vector2(104, 77), tr("nur in diesem Zug"), HORIZONTAL_ALIGNMENT_LEFT, 250, UITheme.fs(UITheme.FS_SMALL), UITheme.SEPIA)
	# Kurs: der normale klein und durchgestrichen, seiner groß.
	var bold := UITheme.font_bold()
	var normal := int(_normal[_good]) if _good >= 0 and _good < _normal.size() and int(_normal[_good]) > 0 else int(_normal.slice(0, 5).max())
	if normal > _rate:
		draw_string(bold, Vector2(size.x * 0.5 + 14, 66), "%d:1" % normal, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_LEAD, UITheme.SEPIA)
		draw_line(Vector2(size.x * 0.5 + 9, 63), Vector2(size.x * 0.5 + 55, 53), UITheme.LACQUER, 2.4, true)
	draw_string(bold, Vector2(size.x * 0.5 + 72, 72), "%d:1" % _rate, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FONT_SIZE_TITLE, UITheme.TUSCHE)
	# Eine Marke je Tausch: übrige in Orange mit Tuscherand, verbrauchte nur noch als leerer Umriss.
	for i in _total:
		var c := Vector2(size.x - 40 - (_total - 1 - i) * 56, 55)
		if i < _left:
			draw_circle(c, 22, ORANGE, true, -1.0, true)
			draw_arc(c, 22, 0, TAU, 40, UITheme.TUSCHE, 1.6, true)
			draw_arc(c, 18.5, 0, TAU, 40, Color(UITheme.TUSCHE, 0.45), 0.8, true)
			draw_string(bold, c + Vector2(-20, 7), "%d:1" % _rate, HORIZONTAL_ALIGNMENT_CENTER, 40, UITheme.FS_BODY, UITheme.TUSCHE)
		else:
			draw_arc(c, 21, 0, TAU, 32, Color(UITheme.SEPIA, 0.45), 1.3, true)
