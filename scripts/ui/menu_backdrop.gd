extends Control
## Hintergrund für Hauptmenü und Lobby: die echte Insel (BoardView) mit Siedlungen im Wasser, langsam
## umkreist (die Kamera atmet dabei kaum merklich), davor ein Kartenrahmen aus zwei Goldlinien. Beim Start blendet
## das Bild aus der Tinte auf. Bleibt zwischen Menü und Lobby bestehen (kein Neuaufbau).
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
const SHARP_SIDE_SHADE := 1.0
## Wechsel zwischen scharf und weich (Sekunden).
const FOCUS_TIME := UITheme.T_SLOW
## So breit ist die Menüspalte samt Luft (Pixel bei 720 Zeilen): rechts davon steht die Insel, mittig im freien Teil.
## Bei 16:9 liegt sie damit 0,4 der halben Bildbreite rechts der Mitte; auf schmalen Bildern (4:3, iPad) rückt sie
## weniger weit und die Kamera geht zurück, bis die ganze Insel neben das Menü passt.
const MENU_SPAN := 512.0
## Anteil des freien Teils, den die Insel in der Breite höchstens füllt.
const SHARP_FILL := 1.3
## Scharf etwas weiter weg, damit die ganze Insel neben das Menü passt.
const SHARP_DIST := 1.1
## Eine Umrundung in so vielen Sekunden.
const ORBIT_SECONDS := 120.0
## Die Kamera atmet: Sie rückt in dieser Zeit (Sekunden) um diesen Anteil näher und wieder weg. So ruhig, dass
## man es nicht als Fahrt liest – das Bild steht nur nie ganz still.
const BREATH_SECONDS := 46.0
const BREATH_DEPTH := 0.02
## Beim Start blendet die Insel aus der Tinte auf (Sekunden); mit „Bewegung reduzieren“ steht sie sofort da.
const OPEN_TIME := UITheme.T_SLOW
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
## Abstand der beiden Rahmenlinien vom Bildrand bei 720p (Pixel), wächst mit der Auflösung.
const FRAME_OUTER := 10.0
const FRAME_INNER := 15.3
## So weit reicht der Verlauf in Tinte hinter dem Menü (Pixel der Oberfläche, wie die Menüspalte).
const SIDE_SHADE_W := 717.0

## Bildgröße, solange der Hintergrund geparkt ist: So hält er keine Zeichenpuffer in voller Auflösung (mit
## Kantenglättung rund 50 MB bei 1280 × 720, mehr bei größeren Bildern).
const PARKED_SIZE := Vector2i(2, 2)

var _viewport: SubViewport
var _parked := false
var _view: Node3D
var _camera: Camera3D
var _image: TextureRect
var _frame: Control
## Schleier in Tinte über dem Bild, der beim Start aufzieht (unter dem Kartenrahmen).
var _veil: ColorRect
var _open := 0.0
var _breath := 0.0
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
	mat.set_shader_parameter("side_color", UITheme.HOLLOW)
	_image.material = mat
	add_child(_image)
	_veil = ColorRect.new()
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = UITheme.INK_BAND
	add_child(_veil)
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
	if _parked:
		_viewport.size = PARKED_SIZE
		return
	var s := size if size.x > 0 and size.y > 0 else Vector2(1280, 720)
	# Gestreckte Oberfläche (canvas_items): scharf in echten Bildpunkten rendern, nicht in 1280 × 720.
	var px := s * (get_viewport_transform().get_scale() if is_inside_tree() else Vector2.ONE)
	_viewport.size = Vector2i(maxi(int(px.x / _downscale), 320), maxi(int(px.y / _downscale), 180))
	if _image != null:
		(_image.material as ShaderMaterial).set_shader_parameter("side_width", minf(1.0, SIDE_SHADE_W / s.x))
	if _frame != null:
		_frame.queue_redraw()


## Ansicht wechseln: soft = unscharf und mittig (hinter großen Tafeln, Lobby), sonst scharf neben dem Menü.
func set_soft(soft: bool, instant := false) -> void:
	_soft_goal = 1.0 if soft else 0.0
	if instant or still:
		_soft = _soft_goal
	_apply_soft()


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


## Während einer Partie geparkt: kein Rendern im SubViewport, keine großen Zeichenpuffer, kein Kreisen. Zurück im Menü sofort wieder da,
## ohne das Brett neu zu bauen (das kostete beim Wechsel Sieg -> Auswahl rund 50 ms).
func set_active(on: bool) -> void:
	visible = on
	_parked = not on
	_resize()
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
	if _open < 1.0:
		_open = 1.0 if still else minf(1.0, _open + delta / OPEN_TIME)
		_veil.color.a = 1.0 - smoothstep(0.0, 1.0, _open)
		_veil.visible = _open < 1.0
	if _camera == null or still:
		return
	_angle = fmod(_angle + TAU * delta / ORBIT_SECONDS, TAU)
	_breath = fmod(_breath + TAU * delta / BREATH_SECONDS, TAU)
	_place_camera()


func _place_camera() -> void:
	var k := smoothstep(0.0, 1.0, _soft)
	var aspect := size.x / size.y if size.x > 0 and size.y > 0 else 16.0 / 9.0
	var half := tan(deg_to_rad(FOV) * 0.5)
	# Freier Teil rechts der Menüspalte (Anteil der Bildbreite) und der Abstand, bei dem die Insel hineinpasst.
	var free := clampf(1.0 - MENU_SPAN / (720.0 * aspect), 0.3, 1.0)
	var sharp := maxf(_radius / half * 0.78 * SHARP_DIST, _radius / (half * aspect * free * SHARP_FILL))
	var dist := lerpf(sharp, _radius / half * 0.78, k) * (1.0 + BREATH_DEPTH * sin(_breath))
	var tilt := deg_to_rad(TILT_DEG)
	var off := Vector3(sin(_angle) * cos(tilt), sin(tilt), cos(_angle) * cos(tilt)) * dist
	_camera.position = _center + off
	_camera.look_at(_center + Vector3(0, -_radius * 0.12, 0), Vector3.UP)
	# Scharf: Insel nach rechts neben das Menü rücken.
	_camera.h_offset = -(1.0 - free) * (1.0 - k) * dist * half * aspect


## Kartenrahmen ums Bild (Kartentisch): zwei feine Goldlinien, außen Goldschatten, innen Altgold, an den
## Ecken der Innenlinie je eine kleine Raute in Tinte mit Goldlicht. Die Insel steht frei, keine Beschläge.
func _draw_frame() -> void:
	var s := _frame.size
	var k := s.y / 720.0
	var o := FRAME_OUTER * k
	var i := FRAME_INNER * k
	_frame.draw_rect(Rect2(o, o, s.x - 2 * o, s.y - 2 * o), UITheme.GOLD_SHADE, false, maxf(1.0, 1.0 * k))
	_frame.draw_rect(Rect2(i, i, s.x - 2 * i, s.y - 2 * i), UITheme.OLD_GOLD, false, maxf(1.0, 1.7 * k))
	var d := 7.3 * k
	for c in [Vector2(i, i), Vector2(s.x - i, i), Vector2(i, s.y - i), Vector2(s.x - i, s.y - i)]:
		var p := PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])
		_frame.draw_colored_polygon(p, UITheme.INK_BAND)
		p.append(p[0])
		_frame.draw_polyline(p, UITheme.GOLD_LIGHT, maxf(1.0, 1.3 * k), true)
