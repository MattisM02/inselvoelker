extends RefCounted
## Sturmwolke als Bildfolge (Flipbook) über einem Feld: die Wolke zieht auf, es regnet, ein Blitz schlägt ein,
## dann legt sie sich aufs Feld und geht in die Sturmfigur über. Teil von fx.gd, läuft in dessen Takt.
## Die Bilder stammen aus einem kurzen Higgsfield-Video (freigestellt, assets/fx/sturm_wolke.png als Raster
## mit cols x rows Bildern, Angaben in sturm_wolke.json; tools/make_storm_flipbook.py). Fehlt die Datei,
## bleibt der alte gezeichnete Sturm.
## Gezeichnet in 2D auf einer eigenen Ebene direkt über der Sturm-Markierung (storm_mark_fx.gd), unter der
## Anzeige; Lage und Größe folgen dem Feld auf dem Bildschirm (Kamera, Zoom).

const ATLAS := "res://assets/fx/sturm_wolke.png"
const META := "res://assets/fx/sturm_wolke.json"
## Breite der Wolke in Feldradien (auf dem Bildschirm gemessen).
const WIDTH := 2.0
## Anteil der Laufzeit, in dem eingeblendet bzw. zur Sturmfigur ausgeblendet wird.
const FADE_IN := 0.08
const FADE_OUT := 0.18

var fx  # fx.gd
var started := {}  # Zähler für Tests: art -> Anzahl
var _tex: Texture2D
var _meta := {}
var _frames := 0
var _fw := 1.0
var _fh := 1.0
var _t := -1.0
var _len := 1.0
var _hex := -1
var _layer: CanvasLayer
var _canvas: Control


func _init(fx_ref) -> void:
	fx = fx_ref
	if not ResourceLoader.exists(ATLAS):
		return
	_tex = load(ATLAS)
	if _tex == null:
		return
	_meta = {"cols": 8, "rows": 5, "frames": 40, "bolt": [18, 20], "foot": 0.36}
	if FileAccess.file_exists(META):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(META))
		if parsed is Dictionary:
			_meta.merge(parsed, true)
	_frames = int(_meta.frames)
	_fw = float(_tex.get_width()) / float(_meta.cols)
	_fh = float(_tex.get_height()) / float(_meta.rows)
	_canvas = Control.new()
	_canvas.name = "StormCloud"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_canvas.draw.connect(_draw)
	# Gleiche Ebene wie die Sturm-Markierung (0, unter der Anzeige), aber später im Baum: liegt darüber.
	_layer = CanvasLayer.new()
	_layer.name = "StormCloudLayer"
	_layer.layer = 0
	_layer.add_child(_canvas)
	fx.add_child(_layer)


## Gibt es die Bildfolge? Sonst zeichnet fx.gd den alten Sturm.
func available() -> bool:
	return _tex != null


func active() -> bool:
	return _t >= 0.0


## Spielt die ganze Folge in seconds über dem Feld hex ab.
func play(hex: int, seconds: float) -> void:
	if not available() or fx.view == null or fx.game == null or hex < 0 or seconds <= 0.0:
		return
	started["play"] = int(started.get("play", 0)) + 1
	_restore_piece()
	_hex = hex
	_len = seconds
	_t = 0.0
	_apply()


## Sofort beenden (A übersprungen, Partie vorbei): Sturmfigur wieder zeigen.
func stop() -> void:
	if _t < 0.0:
		return
	_t = -1.0
	_apply()
	_restore_piece()


## Unter Abdeckbildern ausblenden wie alle Effekte.
func set_shown(on: bool) -> void:
	if _layer != null:
		_layer.visible = on


## Blitz gerade zu sehen? (fx.gd hellt dann kurz das Bild auf.)
func bolt_now() -> bool:
	if _t < 0.0:
		return false
	var f := frame()
	return f >= int(_meta.bolt[0]) and f <= int(_meta.bolt[1])


func frame() -> int:
	if _t < 0.0 or _frames <= 0:
		return -1
	return clampi(int(_t / _len * _frames), 0, _frames - 1)


func update(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if _t >= _len:
		stop()
		return
	_apply()


func _apply() -> void:
	if _canvas == null:
		return
	_canvas.queue_redraw()
	if _t < 0.0:
		return
	# Die Sturmfigur auf diesem Feld erscheint erst, wenn sich die Wolke legt.
	var piece := _piece()
	if piece != null:
		piece.visible = _t / _len > 1.0 - FADE_OUT


func _draw() -> void:
	if _t < 0.0 or fx.view == null or fx.game == null or not fx.view.has_method("screen_pos"):
		return
	var c: Vector2 = fx.view.screen_pos("hex", _hex)
	var r := 40.0
	for v in fx.game.board.hexes[_hex].vertices:
		if v >= 0:
			r = maxf(12.0, (fx.view.screen_pos("vertex", v) - c).length())
			break
	var k := _t / _len
	var a := 1.0
	if k < FADE_IN:
		a = k / FADE_IN
	elif k > 1.0 - FADE_OUT:
		a = (1.0 - k) / FADE_OUT
	var w := WIDTH * r
	var h := w * _fh / _fw
	var dst := Rect2(c - Vector2(w * 0.5, h * (1.0 - float(_meta.foot))), Vector2(w, h))
	var f := frame()
	var cols := int(_meta.cols)
	var src := Rect2(Vector2(f % cols, f / cols) * Vector2(_fw, _fh), Vector2(_fw, _fh))
	_canvas.draw_texture_rect_region(_tex, dst, src, Color(1, 1, 1, a))


func _piece() -> Node3D:
	if fx.view == null or not "_storm_node" in fx.view:
		return null
	var n = fx.view._storm_node
	if n == null or not is_instance_valid(n):
		return null
	if fx.game == null or int(fx.game.storm_hex) != _hex:
		return null
	return n


func _restore_piece() -> void:
	if fx.view == null or not "_storm_node" in fx.view:
		return
	var n = fx.view._storm_node
	if n != null and is_instance_valid(n):
		n.visible = true
