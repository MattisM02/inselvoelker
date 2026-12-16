extends Control
## Hintergrund für Hauptmenü und Lobby: die echte Insel (BoardView) unscharf im Wasser, langsam
## umkreist, davor ein Holzrahmen. Bleibt zwischen Menü und Lobby bestehen (kein Neuaufbau).
##
## Das Brett kommt ausschließlich über BoardView.build(game) zustande: Baut der Oberflächen-Worker die
## Insel um, zeigt der Hintergrund automatisch die neue Fassung. Eigene Kamera, damit BoardViews
## Spielkamera unberührt bleibt.
##
## Leistung: Das Brett wird in einem SubViewport mit 1/4 der Bildschirmauflösung gerendert und erst
## beim Hochskalieren weichgezeichnet (assets/shaders/menu_blur.gdshader).

const Game = preload("res://scripts/core/game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const BLUR_SHADER = preload("res://assets/shaders/menu_blur.gdshader")

## Verkleinerung des Brett-Renderings gegenüber dem Bildschirm.
const DOWNSCALE := 4
## Eine Umrundung in so vielen Sekunden.
const ORBIT_SECONDS := 120.0
## Neigung der Menükamera über dem Horizont (Grad).
const TILT_DEG := 38.0
const FOV := 40.0
## Fester Seed: immer dieselbe schöne Insel als Kulisse.
const BOARD_SEED := 20261216
## Rahmenstärke bei 720p (Pixel), wächst mit der Auflösung.
const FRAME := 16.0
const BRASS := Color("#b08d4a")

var _viewport: SubViewport
var _view: Node3D
var _camera: Camera3D
var _image: TextureRect
var _frame: Control
var _angle := 0.6
var _center := Vector3.ZERO
var _radius := 6.0
var _game


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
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
	_resize()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_resize()


func _resize() -> void:
	if _viewport == null:
		return
	var s := size if size.x > 0 and size.y > 0 else Vector2(1280, 720)
	_viewport.size = Vector2i(maxi(int(s.x / DOWNSCALE), 320), maxi(int(s.y / DOWNSCALE), 180))
	if _frame != null:
		_frame.queue_redraw()


## Stärke der Unschärfe (0 = scharf), z. B. für einen Übergang.
func set_blur(amount: float) -> void:
	if _image != null:
		(_image.material as ShaderMaterial).set_shader_parameter("blur", amount)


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
	_view = BoardView.new()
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
	if _camera == null:
		return
	_angle = fmod(_angle + TAU * delta / ORBIT_SECONDS, TAU)
	_place_camera()


func _place_camera() -> void:
	var dist := _radius / tan(deg_to_rad(FOV) * 0.5) * 0.78
	var tilt := deg_to_rad(TILT_DEG)
	var off := Vector3(sin(_angle) * cos(tilt), sin(tilt), cos(_angle) * cos(tilt)) * dist
	_camera.position = _center + off
	_camera.look_at(_center + Vector3(0, -_radius * 0.12, 0), Vector3.UP)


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
