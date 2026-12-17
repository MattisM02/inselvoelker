extends Node
## Storyboard (ohne Credits) für den Sturm-Effekt bei der 7: echte Brett-Aufnahme, darüber gezeichnete
## Low-Poly-Skizzen (Wolke zieht auf, Regen, Blitz, Wolke legt sich aufs Feld), als Bildtafel gespeichert.
## Aufruf (mit Fenster): godot --path . --resolution 1920x1080 --audio-driver Dummy res://tools/sturmfx_storyboard.tscn -- --out=<datei.png>

const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")

## Bühnen: Titel, Wolkengröße (Anteil Feldradius), Höhe über dem Feld (Feldradien), Versatz x, Regen, Blitz, Abdunkeln.
const STAGES := [
	{"title": "1  Eine 7 – das Feld wird gewählt", "cloud": 0.0, "dx": 0.0, "h": 0.0, "rain": 0.0, "bolt": false, "dark": 0.08},
	{"title": "2  Die Wolke zieht auf", "cloud": 0.9, "dx": -1.3, "h": 1.9, "rain": 0.0, "bolt": false, "dark": 0.16},
	{"title": "3  Regen über dem Feld", "cloud": 1.25, "dx": 0.0, "h": 1.55, "rain": 1.0, "bolt": false, "dark": 0.26},
	{"title": "4  Blitz schlägt ein", "cloud": 1.3, "dx": 0.0, "h": 1.5, "rain": 0.7, "bolt": true, "dark": 0.2},
	{"title": "5  Die Wolke legt sich aufs Feld", "cloud": 0.85, "dx": 0.0, "h": 0.75, "rain": 0.25, "bolt": false, "dark": 0.18},
]

var _out := ""
var _gs
var _stage := {}
var _center := Vector2.ZERO
var _radius := 40.0
var _overlay: Control


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("sturmfx_storyboard: --out=<datei> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out.get_base_dir())
	_gs = GameScreen.new()
	add_child(_gs)
	var seats: Array = []
	for i in 4:
		seats.append({"device": 100 + i, "people": ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"][i]})
	_gs.start(seats, {"board": "standard", "start_roll": false}, 7)
	_run.call_deferred()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _run() -> void:
	var g = _gs.game
	await _wait(0.6)
	while g.phase == Game.Phase.SETUP_SETTLEMENT or g.phase == Game.Phase.SETUP_ROAD:
		if g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	# Zielfeld: ein Wald- oder Weidefeld mit Zahl nahe der Mitte, daran zwei Gebäude.
	var target := -1
	for i in g.board.hexes.size():
		var h = g.board.hexes[i]
		if h.land and int(h.number) > 0 and int(h.number) != 7 and Res.TERRAIN_RES.has(h.terrain) and i != int(g.storm_hex):
			if target < 0 or g.board.hexes[i].vertices.size() > 0 and _gs.view.world_pos("hex", i).length() < _gs.view.world_pos("hex", target).length():
				target = i
	var hx = g.board.hexes[target]
	g.buildings[hx.vertices[1]] = {"player": 1, "city": true}
	g.buildings[hx.vertices[4]] = {"player": 3, "city": false}
	_gs.revealed_for = g.active
	_gs._advance()
	_gs._refresh()
	_gs.hud.visible = false
	for n in _gs.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	if _gs.view._dice != null:
		_gs.view._dice.visible = false
	_gs.view.set_focus(_gs.view.world_pos("hex", target))
	_gs.view.zoom_by(-1.0)
	await _wait(2.5)
	_center = _gs.view.screen_pos("hex", target) as Vector2
	var vp: Vector2 = _gs.view.screen_pos("vertex", hx.vertices[0])
	_radius = maxf(30.0, (vp - _center).length())
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_stage)
	layer.add_child(_overlay)
	var crop := Rect2i(Vector2i(_center - Vector2(_radius * 3.4, _radius * 3.2)), Vector2i(int(_radius * 6.8), int(_radius * 4.9)))
	var panels: Array = []
	for st in STAGES:
		_stage = st
		_overlay.queue_redraw()
		await get_tree().process_frame
		var img := await _grab()
		var f := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
		var cr := Rect2i(Vector2i(Vector2(crop.position) * f), Vector2i(Vector2(crop.size) * f))
		var r := cr.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		panels.append(ImageTexture.create_from_image(img.get_region(r)))
	_stage = {}
	_overlay.queue_redraw()
	await _compose(panels)
	get_tree().quit()


# --- Skizzen ------------------------------------------------------------------------------

## Low-Poly-Wolke: Blobs als Vielecke, jede Facette nach ihrer Richtung zum Licht (oben links) schattiert.
func _draw_cloud(c: Vector2, s: float, a: float) -> void:
	var blobs := [[Vector2(-0.62, 0.08), 0.42], [Vector2(-0.22, -0.18), 0.55], [Vector2(0.28, -0.22), 0.5],
		[Vector2(0.66, 0.06), 0.4], [Vector2(0.05, 0.14), 0.48]]
	var light := Vector2(-0.6, -0.8).normalized()
	var dark := Color("#3d4150")
	var lit := Color("#8a90a3")
	# weicher Schatten unter der Wolke
	_overlay.draw_colored_polygon(_ellipse(c + Vector2(0, s * 0.42), Vector2(s * 1.05, s * 0.2), 14), Color(0.1, 0.08, 0.12, 0.25 * a))
	for b in blobs:
		var bc: Vector2 = c + b[0] * s
		var br: float = b[1] * s
		var n := 7
		for i in n:
			var a0 := TAU * i / n + 0.3
			var a1 := TAU * (i + 1) / n + 0.3
			var p0 := bc + Vector2(cos(a0), sin(a0)) * br
			var p1 := bc + Vector2(cos(a1), sin(a1)) * br
			var mid := ((p0 + p1) * 0.5 - bc).normalized()
			var k := clampf(0.5 + 0.5 * mid.dot(light), 0.0, 1.0)
			var col := dark.lerp(lit, k)
			col.a = a
			_overlay.draw_colored_polygon(PackedVector2Array([bc + Vector2(0, -br * 0.15), p0, p1]), col)
	# helle Kante oben
	for b in blobs:
		var bc2: Vector2 = c + b[0] * s
		_overlay.draw_colored_polygon(_ngon(bc2 + Vector2(-0.12, -0.2) * b[1] * s, b[1] * s * 0.38, 5), Color(Color("#a3a8b8"), 0.85 * a))


func _ngon(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(c + Vector2(cos(TAU * i / n + 0.4), sin(TAU * i / n + 0.4)) * r)
	return pts


func _ellipse(c: Vector2, r: Vector2, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(c + Vector2(cos(TAU * i / n) * r.x, sin(TAU * i / n) * r.y))
	return pts


func _draw_stage() -> void:
	if _stage.is_empty():
		return
	var full := Rect2(Vector2.ZERO, _overlay.size)
	_overlay.draw_rect(full, Color(0.05, 0.05, 0.1, _stage.dark))
	# Zielfeld: goldener Ring (Feld gewählt) bzw. dunkler Schatten der Wolke
	var hex := _ngon(_center, _radius, 6)
	var pts := PackedVector2Array()
	for i in 6:
		var ang := deg_to_rad(-90 + 60 * i)
		pts.append(_center + Vector2(cos(ang), sin(ang) * 0.62) * _radius)
	if _stage.cloud == 0.0:
		var closed := pts.duplicate()
		closed.append(pts[0])
		_overlay.draw_polyline(closed, UiTheme.GOLD, 5.0)
	else:
		_overlay.draw_colored_polygon(pts, Color(0.06, 0.06, 0.12, 0.22 + 0.15 * _stage.rain))
	var s: float = _stage.cloud * _radius
	if s <= 0.0:
		return
	var c := _center + Vector2(_stage.dx * _radius, -_stage.h * _radius)
	# Regen: schräge Striche von der Wolke bis aufs Feld
	if _stage.rain > 0.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var cnt := int(46 * _stage.rain)
		for i in cnt:
			var x := c.x + rng.randf_range(-s * 0.85, s * 0.85)
			var y0 := c.y + s * 0.25 + rng.randf_range(0, s * 0.2)
			var y1 := _center.y + rng.randf_range(-_radius * 0.35, _radius * 0.35)
			var ln := rng.randf_range(10.0, 22.0)
			var y := rng.randf_range(y0, y1)
			_overlay.draw_line(Vector2(x, y), Vector2(x - ln * 0.28, y + ln), Color(0.78, 0.84, 0.92, 0.65), 2.0)
	if _stage.bolt:
		_overlay.draw_rect(full, Color(1.0, 0.95, 0.82, 0.16))
		var top := c + Vector2(s * 0.1, s * 0.25)
		var bot := _center + Vector2(_radius * 0.15, -_radius * 0.05)
		var bolt := PackedVector2Array([top, top.lerp(bot, 0.3) + Vector2(-14, 0), top.lerp(bot, 0.42) + Vector2(6, 0),
			top.lerp(bot, 0.72) + Vector2(-12, 0), top.lerp(bot, 0.8) + Vector2(4, 0), bot])
		_overlay.draw_polyline(bolt, Color(1.0, 0.9, 0.55, 0.35), 16.0)
		_overlay.draw_polyline(bolt, Color("#fff1b8"), 5.0)
		_overlay.draw_colored_polygon(_ellipse(bot, Vector2(_radius * 0.35, _radius * 0.14), 10), Color(1.0, 0.92, 0.6, 0.45))
	_draw_cloud(c, s, 1.0)


# --- Tafel --------------------------------------------------------------------------------

func _compose(panels: Array) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = UiTheme.WOOD_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var vs := get_viewport().get_visible_rect().size
	var title := Label.new()
	title.text = "Sturm bei der 7 – geplante Animation über dem Feld"
	title.add_theme_font_override("font", UiTheme.font_title())
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UiTheme.PARCHMENT)
	title.position = Vector2(40, 22)
	layer.add_child(title)
	var cols := 3
	var pw := (vs.x - 40 * 2 - 20 * (cols - 1)) / cols
	var ph := pw * 0.72
	for i in panels.size():
		var col := i % cols
		var row := i / cols
		var pos := Vector2(40 + col * (pw + 20), 82 + row * (ph + 50))
		var frame := Panel.new()
		frame.add_theme_stylebox_override("panel", UiTheme.frame_box(UiTheme.GOLD, UiTheme.WOOD, 3, 10, Vector2(6, 6)))
		frame.position = pos - Vector2(6, 6)
		frame.size = Vector2(pw, ph) + Vector2(12, 12)
		layer.add_child(frame)
		var tr := TextureRect.new()
		tr.texture = panels[i]
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.clip_contents = true
		tr.position = pos
		tr.size = Vector2(pw, ph)
		layer.add_child(tr)
		var lb := Label.new()
		lb.text = STAGES[i].title
		lb.add_theme_font_size_override("font_size", 18)
		lb.add_theme_color_override("font_color", UiTheme.PARCHMENT)
		lb.position = pos + Vector2(0, ph + 8)
		layer.add_child(lb)
	# Feld 6: Ablauf in Zahlen
	var info := Label.new()
	info.text = "Ablauf ca. 1,6 s, mit A überspringbar\n\n• Bildfolge aus einem kurzen Higgsfield-Video\n  (Wolke, Regen, Blitz), freigestellt\n  und als Flipbook über dem Feld abgespielt\n• passender Ton: Windstoß, Regen, Donner\n• Tempo-Stufen und „Bewegung reduzieren“\n  wie bisher"
	info.add_theme_font_size_override("font_size", 16)
	info.add_theme_color_override("font_color", UiTheme.PARCHMENT)
	info.position = Vector2(40 + 2 * (pw + 20) + 6, 82 + ph + 50 + 4)
	layer.add_child(info)
	await get_tree().process_frame
	await get_tree().process_frame
	var img := await _grab()
	img.save_png(_out)
	print("sturmfx_storyboard: ", _out)
