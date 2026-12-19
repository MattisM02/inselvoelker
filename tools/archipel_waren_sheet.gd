extends Control
## Prüfbogen der Güter-Symbole (Rohstoff neben Ware, groß, 32 und 20 px, dazu 20 px ohne Farbe):
##   godot --path . --resolution 1280x720 --audio-driver Dummy res://tools/archipel_waren_sheet.tscn -- --out=<bild.png>

const AHud = preload("res://scripts/archipel/a_hud.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

var _keep: Array = []


func _ready() -> void:
	for good in AGame.GOODS:
		_keep.append(AHud.good_icon(good))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var out := "symbole.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	# Untere Zeile farblos: so bleiben die Symbole auch ohne Farbsehen prüfbar.
	var gray := img.get_region(Rect2i(0, 610, 1280, 110))
	gray.adjust_bcs(1.0, 1.0, 0.0)
	img.blit_rect(gray, Rect2i(0, 0, 1280, 110), Vector2i(0, 610))
	img.save_png(out)
	print("Bild: ", out)
	get_tree().quit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.WOOD)
	for raw in AGame.RAW:
		var cx := 128.0 + raw * 256.0
		for k in 2:
			var good: int = raw + k * AGame.RAW
			var y := 20.0 + k * 245.0
			AHud.draw_good(self, Rect2(cx - 95, y, 190, 190), good)
			draw_string(UITheme.font_bold(), Vector2(cx - 120, y + 222), tr(AGame.NAMES[good]), HORIZONTAL_ALIGNMENT_CENTER, 240, 24, UITheme.PARCHMENT)
			AHud.draw_good(self, Rect2(cx - 70 + k * 80, 525, 48, 48), good)
			AHud.draw_good(self, Rect2(cx - 56 + k * 80, 582, 20, 20), good)
			AHud.draw_good(self, Rect2(cx - 70 + k * 80, 620, 48, 48), good)
			AHud.draw_good(self, Rect2(cx - 56 + k * 80, 682, 20, 20), good)
