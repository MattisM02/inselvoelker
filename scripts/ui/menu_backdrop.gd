extends Control
## Hintergrund für Hauptmenü und Lobby: die echte Insel (BoardView) mit Siedlungen im Wasser, langsam
## umkreist, davor ein Holzrahmen. Bleibt zwischen Menü und Lobby bestehen (kein Neuaufbau).
## Zwei Ansichten (set_soft): im Hauptmenü scharf und rechts neben dem Menü, hinter großen Tafeln und der
## Lobby unscharf, abgedunkelt und mittig.
##
## Das Brett kommt ausschließlich über BoardView.build(game) zustande: Baut der Oberflächen-Worker die
## Insel um, zeigt der Hintergrund automatisch die neue Fassung. Eigene Kamera, damit BoardViews
## Spielkamera unberührt bleibt.
##
## Leistung: Unscharf wird das Brett in einem SubViewport mit 1/4 der Bildschirmauflösung gerendert und erst
## beim Hochskalieren weichgezeichnet (assets/shaders/menu_blur.gdshader). Scharf kostet so viel wie das Spiel.

const Game = preload("res://scripts/core/game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const BLUR_SHADER = preload("res://assets/shaders/menu_blur.gdshader")

## Verkleinerung des Brett-Renderings gegenüber dem Bildschirm, solange es unscharf ist.
const DOWNSCALE := 4
## Unschärfe der weichen Ansicht (Bildpunkte der kleinen Vorlage).
const SOFT_BLUR := 1.7
const SOFT_SHADE := 0.35
const SHARP_SIDE_SHADE := 0.6
## Wechsel zwischen scharf und weich (Sekunden).
const FOCUS_TIME := UITheme.T_SLOW
## So weit rechts der Bildmitte steht die Insel neben dem Menü (Anteil der halben Bildbreite).
const SHARP_SHIFT := 0.4
## Scharf etwas weiter weg, damit die ganze Insel neben das Menü passt.
const SHARP_DIST := 1.1
## Eine Umrundung in so vielen Sekunden.
const ORBIT_SECONDS := 120.0
## Neigung der Menükamera über dem Horizont (Grad).
const TILT_DEG := 38.0
const FOV := 40.0
## Fester Seed: immer dieselbe schöne Insel als Kulisse.
const BOARD_SEED := 20261216
## Bewohnte Insel: Stand einer Computerpartie auf diesem Brett, {Ecke: [Spieler, Stadt]} und {Kante: Spieler}.
const BUILDINGS := {14: [0, 1], 0: [1, 1], 43: [2, 0], 18: [3, 0], 6: [3, 0], 20: [2, 0], 25: [1, 1],
	29: [0, 1], 41: [0, 1], 31: [2, 0], 2: [3, 0], 52: [2, 0], 33: [2, 0], 27: [1, 0], 38: [0, 0]}
const ROADS := {20: 0, 5: 1, 67: 2, 23: 3, 10: 3, 40: 2, 35: 1, 50: 0, 39: 2, 1: 3, 55: 0, 71: 2, 34: 1,
	9: 3, 8: 3, 33: 0, 44: 2, 49: 0}
## Rahmenstärke bei 720p (Pixel), wächst mit der Auflösung.
const FRAME := 16.0
const BRASS := UITheme.BRASS

var _viewport: SubViewport
var _view: Node3D
var _camera: Camera3D
var _image: TextureRect
var _frame: Control
var _angle := 0.6
var _center := Vector3.ZERO
var _radius := 6.0
var _game
## 0 = scharf neben dem Menü, 1 = weich und mittig; _soft_goal ist das Ziel des Übergangs.
var _soft := 0.0
var _soft_goal := 0.0
var _downscale := 1
## „Bewegung reduzieren“: Insel steht still, Ansicht wechselt ohne Übergang.
var still := false:
	set(v):
		still = v
		if _view != null:
			_view.set_calm(0.0 if v else 1.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_build_board()
	_image = TextureRect.new()
	_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.texture = _viewport.get_texture()
	var mat := ShaderMaterial.new()
	mat.shader = BLUR_SHADER
	_image.material = mat
	add_child(_image)
	_frame = Control.new()
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	_apply_soft()
	_resize()
	set_active(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_resize()


func _resize() -> void:
	if _viewport == null:
		return
	var s := size if size.x > 0 and size.y > 0 else Vector2(1280, 720)
	# Gestreckte Oberfläche (canvas_items): scharf in echten Bildpunkten rendern, nicht in 1280 × 720.
	var px := s * (get_viewport_transform().get_scale() if is_inside_tree() else Vector2.ONE)
	_viewport.size = Vector2i(maxi(int(px.x / _downscale), 320), maxi(int(px.y / _downscale), 180))
	if _frame != null:
		_frame.queue_redraw()


## Ansicht wechseln: soft = unscharf und mittig (hinter großen Tafeln, Lobby), sonst scharf neben dem Menü.
func set_soft(soft: bool, instant := false) -> void:
	_soft_goal = 1.0 if soft else 0.0
	if instant or still:
		_soft = _soft_goal
	_apply_soft()


func is_soft() -> bool:
	return _soft_goal > 0.5


## Schärfe, Abdunklung und Auflösung zum Stand des Übergangs. Klein gerendert wird erst, wenn die Unschärfe
## voll da ist (gleicher Radius im Bild): der Wechsel der Auflösung ist dann nicht zu sehen.
func _apply_soft() -> void:
	if _image == null:
		return
	var want := DOWNSCALE if _soft >= 1.0 else 1
	if want != _downscale:
		_downscale = want
		_resize()
	var k := smoothstep(0.0, 1.0, _soft)
	var mat := _image.material as ShaderMaterial
	mat.set_shader_parameter("blur", SOFT_BLUR * k * DOWNSCALE / _downscale)
	mat.set_shader_parameter("shade_amount", SOFT_SHADE * k)
	mat.set_shader_parameter("vignette", lerpf(0.2, 0.45, k))
	mat.set_shader_parameter("side_shade", SHARP_SIDE_SHADE * (1.0 - k))
	if _camera != null:
		_place_camera()


## Während einer Partie geparkt: kein Rendern im SubViewport, kein Kreisen. Zurück im Menü sofort wieder da,
## ohne das Brett neu zu bauen (das kostete beim Wechsel Sieg -> Auswahl rund 50 ms).
func set_active(on: bool) -> void:
	visible = on
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


func board_view() -> Node3D:
	return _view


func _build_board() -> void:
	var cfg: Dictionary = Game.load_config("res://data/balance.json")
	if cfg.is_empty():
		return  # Ohne Konfiguration bleibt nur der Holzrahmen vor dunklem Grund.
	_game = Game.new()
	var ids: Array = []
	var peoples = cfg.get("peoples", {})
	if typeof(peoples) == TYPE_DICTIONARY:
		ids = peoples.keys().slice(0, 4)
	if ids.size() < 3:
		return
	_game.setup(cfg, ids, BOARD_SEED)
	for v in BUILDINGS:
		_game.buildings[v] = {"player": BUILDINGS[v][0] % ids.size(), "city": BUILDINGS[v][1] == 1}
	for e in ROADS:
		_game.roads[e] = ROADS[e] % ids.size()
	_game.storm_hex = -1  # Titelbild ohne Sturmfigur
	_view = BoardView.new()
	_view.scenery = true
	_viewport.add_child(_view)
	_view.build(_game)
	var pts: PackedVector3Array = _view.board_points()
	if not pts.is_empty():
		var lo := pts[0]
		var hi := pts[0]
		for p in pts:
			lo = lo.min(p)
			hi = hi.max(p)
		_center = (lo + hi) * 0.5
		_radius = maxf((hi - lo).length() * 0.5, 2.0)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_viewport.add_child(_camera)
	_camera.current = true
	_place_camera()


func _process(delta: float) -> void:
	# Kantenglättung und 3D-Auflösung wie im Spiel, auch gleich nach einer Änderung in den Optionen.
	if _viewport != null:
		_viewport.msaa_3d = get_viewport().msaa_3d
		_viewport.scaling_3d_scale = get_viewport().scaling_3d_scale
	if _soft != _soft_goal:
		_soft = move_toward(_soft, _soft_goal, delta / FOCUS_TIME)
		_apply_soft()
	if _camera == null or still:
		return
	_angle = fmod(_angle + TAU * delta / ORBIT_SECONDS, TAU)
	_place_camera()


func _place_camera() -> void:
	var k := smoothstep(0.0, 1.0, _soft)
	var dist := _radius / tan(deg_to_rad(FOV) * 0.5) * 0.78 * lerpf(SHARP_DIST, 1.0, k)
	var tilt := deg_to_rad(TILT_DEG)
	var off := Vector3(sin(_angle) * cos(tilt), sin(tilt), cos(_angle) * cos(tilt)) * dist
	_camera.position = _center + off
	_camera.look_at(_center + Vector3(0, -_radius * 0.12, 0), Vector3.UP)
	# Scharf: Insel nach rechts neben das Menü rücken.
	var aspect := size.x / size.y if size.x > 0 and size.y > 0 else 16.0 / 9.0
	_camera.h_offset = -SHARP_SHIFT * (1.0 - k) * dist * tan(deg_to_rad(FOV) * 0.5) * aspect


## Holzrahmen ums Bild: Leiste in Holz hell, innen Rand und Tintenkontur, Messingbeschläge in den Ecken.
func _draw_frame() -> void:
	var s := _frame.size
	var k := s.y / 720.0
	var t := FRAME * k
	var ink := UITheme.INK
	# Schatten der Leiste nach innen
	for i in 4:
		var a := 0.22 - 0.05 * i
		var o := t + i * 2.0 * k
		_frame.draw_rect(Rect2(o, o, s.x - 2 * o, s.y - 2 * o), Color(0, 0, 0, a), false, 2.0 * k)
	# Leiste
	var wood := UITheme.WOOD_LIGHT
	_frame.draw_rect(Rect2(0, 0, s.x, t), wood)
	_frame.draw_rect(Rect2(0, s.y - t, s.x, t), wood)
	_frame.draw_rect(Rect2(0, 0, t, s.y), wood)
	_frame.draw_rect(Rect2(s.x - t, 0, t, s.y), wood)
	# Maserung: feine dunklere Linien längs der Leiste
	var grain := Color(UITheme.WOOD, 0.55)
	for f in [0.3, 0.62]:
		var y: float = t * f
		_frame.draw_line(Vector2(0, y), Vector2(s.x, y), grain, maxf(1.0, k))
		_frame.draw_line(Vector2(0, s.y - y), Vector2(s.x, s.y - y), grain, maxf(1.0, k))
		_frame.draw_line(Vector2(y, 0), Vector2(y, s.y), grain, maxf(1.0, k))
		_frame.draw_line(Vector2(s.x - y, 0), Vector2(s.x - y, s.y), grain, maxf(1.0, k))
	# Innenrand und Kontur
	var rim := 3.0 * k
	_frame.draw_rect(Rect2(t - rim, t - rim, s.x - 2 * (t - rim), s.y - 2 * (t - rim)), UITheme.PANEL_BORDER, false, rim)
	_frame.draw_rect(Rect2(t, t, s.x - 2 * t, s.y - 2 * t), ink, false, maxf(2.0, 2.0 * k))
	_frame.draw_rect(Rect2(1, 1, s.x - 2, s.y - 2), ink, false, maxf(2.0, 2.0 * k))
	# Messingbeschläge
	var b := t * 2.2
	for c in [Vector2(0, 0), Vector2(s.x - b, 0), Vector2(0, s.y - b), Vector2(s.x - b, s.y - b)]:
		var r := Rect2(c, Vector2(b, b))
		_frame.draw_rect(r, BRASS)
		_frame.draw_rect(r.grow(-3.0 * k), BRASS.lightened(0.18), false, 2.0 * k)
		_frame.draw_rect(r, ink, false, maxf(2.0, 2.0 * k))
		_frame.draw_circle(r.get_center(), 3.2 * k, BRASS.darkened(0.45))
		_frame.draw_circle(r.get_center() - Vector2(0.8, 0.8) * k, 1.4 * k, BRASS.lightened(0.35))
