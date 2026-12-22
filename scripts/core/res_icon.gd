extends Texture2D
## Rohstoffsymbol für die Oberfläche (Mattis 22.12., K-11 bis K-13): gezeichnet kleiner als SMALL_PX nimmt es
## von selbst die vereinfachte Fassung (res_<key>_klein.svg: wenige Flächen, klare Silhouette), sonst die volle.
## Nur für 2D (Controls, draw_texture_rect); 3D-Stellen nehmen Res.icon_full / Res.icon_small direkt.

const SMALL_PX := 32.0

var full: Texture2D
var small: Texture2D


func _init(full_tex: Texture2D = null, small_tex: Texture2D = null) -> void:
	full = full_tex
	small = small_tex


## Welche Fassung bei dieser Zeichengröße (lokale Einheiten) gilt.
func pick(size: Vector2) -> Texture2D:
	return small if small != null and minf(absf(size.x), absf(size.y)) < SMALL_PX else full


func _get_width() -> int:
	return full.get_width()


func _get_height() -> int:
	return full.get_height()


func _has_alpha() -> bool:
	return true


func _is_pixel_opaque(_x: int, _y: int) -> bool:
	return true


func _draw(to_canvas_item: RID, pos: Vector2, modulate: Color, transpose: bool) -> void:
	full.draw(to_canvas_item, pos, modulate, transpose)


func _draw_rect(to_canvas_item: RID, rect: Rect2, tile: bool, modulate: Color, transpose: bool) -> void:
	pick(rect.size).draw_rect(to_canvas_item, rect, tile, modulate, transpose)


func _draw_rect_region(to_canvas_item: RID, rect: Rect2, src_rect: Rect2, modulate: Color, transpose: bool, clip_uv: bool) -> void:
	pick(rect.size).draw_rect_region(to_canvas_item, rect, src_rect, modulate, transpose, clip_uv)
