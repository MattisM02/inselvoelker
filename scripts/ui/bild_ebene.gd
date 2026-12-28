extends Control
## Ebene, die ihren Inhalt nur bei Bedarf zeichnet und sonst als ein einziges Bild zeigt. Gedacht für Teile der
## Oberfläche aus vielen Linien und Flächen, die sich selten ändern: Im Browser kostet jeder einzelne Zeichenaufruf in
## jedem Bild Rechenzeit, auch wenn sich nichts ändert.
##
## Nutzung: maler.draw verbinden und dort auf maler zeichnen (Koordinaten wie auf dieser Ebene), dann erneuern(fläche)
## aufrufen, sobald sich etwas ändert. fläche muss alles Gezeichnete umfassen, auch Schatten und Schein.
##
## Das Bild liegt genau auf den Bildschirmpixeln und bleibt auf der Grafikkarte. Anders als baked.gd wird nichts
## zurückgelesen; dafür teilen sich gleiche Teile kein Bild.

## Hierauf wird gezeichnet.
var maler := Node2D.new()
var _vp := SubViewport.new()
var _ziel := Rect2()
var _lage := Transform2D()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Das Bild hat die Farben schon mit der Deckkraft verrechnet.
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.add_child(maler)
	add_child(_vp)


## Weg von dieser Ebene zu den Bildschirmpixeln. Ändert er sich, muss neu gezeichnet werden.
func lage() -> Transform2D:
	return get_viewport().get_final_transform() * get_global_transform_with_canvas()


## Zeichnet den Inhalt neu. flaeche: der belegte Teil dieser Ebene.
func erneuern(flaeche: Rect2) -> void:
	_lage = lage()
	var px := _lage * flaeche
	var von := px.position.floor()
	var bis := px.end.ceil()
	_vp.size = Vector2i((bis - von).max(Vector2.ONE))
	# Nicht über _vp.canvas_transform: Damit blieb das Bild leer.
	maler.transform = Transform2D(0.0, -von) * _lage
	# Bilder wie am Elternteil filtern: Ein eigenes Bild erbt das nicht.
	maler.texture_filter = _filter()
	# Schrift so scharf wie direkt auf dem Bildschirm.
	_vp.oversampling_override = get_viewport().get_oversampling()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_ziel = _lage.affine_inverse() * Rect2(von, bis - von)
	maler.queue_redraw()
	queue_redraw()


## Bildfilter, den ein Kind des Elternteils hätte.
func _filter() -> CanvasItem.TextureFilter:
	var n := get_parent()
	while n is CanvasItem:
		if n.texture_filter != CanvasItem.TEXTURE_FILTER_PARENT_NODE:
			return n.texture_filter
		n = n.get_parent()
	# Default-Filter des Fensters: dieselbe Reihenfolge wie CanvasItem.TextureFilter, nur ohne „vom Elternteil“.
	return (int(get_viewport().canvas_item_default_texture_filter) + 1) as CanvasItem.TextureFilter


func _draw() -> void:
	if _ziel.has_area():
		draw_texture_rect(_vp.get_texture(), _ziel, false)
