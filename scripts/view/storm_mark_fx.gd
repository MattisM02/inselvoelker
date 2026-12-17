extends RefCounted
## Sturm versetzt (Teil von fx.gd, läuft in dessen Takt und ruht unter Abdeckbildern):
##   - das alte Feld gestrichelt, das neue Feld kräftig umrandet, beide SECONDS lang
##   - ein Pfeil von alt nach neu
##   - eine kleine Gewitterwolke direkt über dem Zielfeld (statt einer großen Wolke über dem Brett)
## Bei „Bewegung reduzieren“ steht alles still (kein Herabsinken, kein Pulsieren).

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

## Wie lange altes und neues Feld markiert bleiben (s).
const SECONDS := 1.5
const STORM_COL := Color("#8fa3c9")
## Wolkenkreise (Mitte relativ zur Wolkenmitte, Radius) in Grundgröße; gezeichnet mit dem Faktor CLOUD_SCALE·Feldradius.
const CLOUD_BLOBS := [[Vector2(-110, 5), 52.0], [Vector2(-40, -20), 66.0], [Vector2(40, -26), 60.0], [Vector2(110, 2), 50.0], [Vector2(0, 18), 52.0]]
const CLOUD_SCALE := 0.0065

var fx  # fx.gd
var started := {}  # Zähler für Tests: art -> Anzahl
var _canvas: Control
## Eigene Ebene unter der Anzeige (HUD = Ebene 1, Effekte = 5): Umrandung, Pfeil und Wolke gehören zum Brett
## und dürfen Meldungen, Protokoll und Tafeln nicht überdecken.
var _layer: CanvasLayer
var _t := -1.0
var _from := -1
var _to := -1


func _init(fx_ref) -> void:
	fx = fx_ref
	_canvas = Control.new()
	_canvas.name = "StormMark"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw)
	_layer = CanvasLayer.new()
	_layer.name = "StormMarkLayer"
	_layer.layer = 0
	_layer.add_child(_canvas)
	fx.add_child(_layer)


func active() -> bool:
	return _t >= 0.0


## Altes Feld (from_hex, -1 = keins) und neues Feld markieren, Pfeil dazwischen, Wolke über dem neuen.
func show_move(from_hex: int, to_hex: int) -> void:
	if fx.view == null or not fx.view.has_method("screen_pos") or to_hex < 0:
		return
	started["move"] = int(started.get("move", 0)) + 1
	_from = from_hex if from_hex != to_hex else -1
	_to = to_hex
	_t = 0.0
	# Bildfolge (Wolke zieht auf, Regen, Blitz, legt sich) über dem neuen Feld; dann ohne gezeichnete Wolke.
	if not fx.reduced():
		fx.storm_cloud.play(to_hex, SECONDS)
	_canvas.queue_redraw()


## Unter Abdeckbildern ausblenden wie alle Effekte (fx ruft das jedes Bild, auch wenn es sonst ruht).
func set_shown(on: bool) -> void:
	_layer.visible = on


func update(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if _t >= SECONDS:
		_t = -1.0
	_canvas.queue_redraw()


func _center(hi: int) -> Vector2:
	return fx.view.screen_pos("hex", hi)


## Umriss des Felds in Bildschirmkoordinaten (Ecken um die Mitte sortiert).
func _outline(hi: int) -> PackedVector2Array:
	var c := _center(hi)
	var pts: Array = []
	for v in fx.game.board.hexes[hi].vertices:
		if v >= 0:
			pts.append(fx.view.screen_pos("vertex", v))
	pts.sort_custom(func(a, b): return (a - c).angle() < (b - c).angle())
	return PackedVector2Array(pts)


func _draw() -> void:
	if _t < 0.0 or fx.game == null or fx.view == null:
		return
	var k := _t / SECONDS
	var a := 1.0 if k < 0.8 else (1.0 - k) / 0.2
	var calm: bool = fx.reduced()
	var to_c := _center(_to)
	var to_pts := _outline(_to)
	var radius := 40.0
	if to_pts.size() > 0:
		radius = maxf(12.0, (to_pts[0] - to_c).length())
	# Altes Feld: gestrichelt in Pergament.
	if _from >= 0:
		var fp := _outline(_from)
		for i in fp.size():
			_canvas.draw_dashed_line(fp[i], fp[(i + 1) % fp.size()], Color(UiTheme.INK, 0.8 * a), 6.0, 10.0)
			_canvas.draw_dashed_line(fp[i], fp[(i + 1) % fp.size()], Color(UiTheme.PARCHMENT, 0.9 * a), 3.0, 10.0)
		# Pfeil von alt nach neu, an beiden Enden etwas kürzer.
		var from_c := _center(_from)
		var dir := (to_c - from_c)
		if dir.length() > radius:
			var n := dir.normalized()
			var p0 := from_c + n * radius * 0.45
			var p1 := to_c - n * radius * 0.55
			var side := Vector2(-n.y, n.x)
			var head := PackedVector2Array([p1 + n * 4.0, p1 - n * 22.0 + side * 13.0, p1 - n * 22.0 - side * 13.0])
			_canvas.draw_line(p0, p1 - n * 16.0, Color(UiTheme.INK, a), 10.0)
			_canvas.draw_colored_polygon(PackedVector2Array([head[0] + n * 3.0, head[1] + (side - n) * 3.0, head[2] - (side + n) * 3.0]), Color(UiTheme.INK, a))
			_canvas.draw_line(p0, p1 - n * 16.0, Color(UiTheme.GOLD, a), 5.0)
			_canvas.draw_colored_polygon(head, Color(UiTheme.GOLD, a))
	# Neues Feld: dunkel getönt, kräftiger Rand (pulsiert leicht).
	if to_pts.size() >= 3:
		_canvas.draw_colored_polygon(to_pts, Color(0.06, 0.07, 0.14, 0.32 * a))
		var w := 4.0 if calm else 4.0 + 1.5 * sin(_t * TAU * 2.0)
		var closed := to_pts.duplicate()
		closed.append(to_pts[0])
		_canvas.draw_polyline(closed, Color(UiTheme.INK, a), w + 4.0)
		_canvas.draw_polyline(closed, Color(STORM_COL, a), w)
	# Kleine Wolke über dem Zielfeld (sinkt kurz herab), nur ohne Bildfolge.
	if fx.storm_cloud.active():
		return
	var drop := 0.0 if calm else (1.0 - minf(1.0, _t / 0.25)) * -30.0
	var cc := to_c + Vector2(0, -radius * 0.95 + drop)
	var s := radius * CLOUD_SCALE
	for b in CLOUD_BLOBS:
		_canvas.draw_circle(cc + b[0] * s, (b[1] + 6.0) * s, Color(UiTheme.INK, a))
	for b in CLOUD_BLOBS:
		_canvas.draw_circle(cc + b[0] * s, b[1] * s, Color(Color("#4a4f63"), a))
	for b in CLOUD_BLOBS:
		_canvas.draw_circle(cc + (b[0] + Vector2(-8, -12)) * s, b[1] * 0.55 * s, Color(Color("#6a7088"), a))
