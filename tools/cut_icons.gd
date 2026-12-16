extends SceneTree
## Zerlegt den Symbolbogen assets/ui/aktionen_bogen.png (heller Hintergrund, 7 Symbole nebeneinander) in
## einzelne freigestellte Symbole assets/ui/symbol_<name>.png (128 px hoch). Keine neuen Bilder: nur
## Ausschnitte des vorhandenen Bogens. Aufruf: godot --headless --path . --script res://tools/cut_icons.gd

const Crest = preload("res://scripts/ui/crest.gd")
const NAMES := ["strasse", "siedlung", "stadt", "karte_kaufen", "karte_spielen", "handel", "stern"]
const OUT_H := 128
const SEGMENTS := [[16, 216], [218, 392], [400, 612], [628, 781], [783, 933], [935, 1152], [1154, 1328]]


func _init() -> void:
	var src: Image = (load("res://assets/ui/aktionen_bogen.png") as Texture2D).get_image()
	src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var img := _cut_out(src)
	var w := img.get_width()
	var h := img.get_height()
	# Spaltenbereiche der 7 Symbole (Hand und Handelskiste berühren sich, darum fest statt gesucht).
	var segs: Array = SEGMENTS
	for i in segs.size():
		var a: int = segs[i][0]
		var b: int = segs[i][1]
		var top := h
		var bottom := 0
		for x in range(a, b):
			for y in h:
				if img.get_pixel(x, y).a > 0.5:
					top = mini(top, y)
					bottom = maxi(bottom, y)
		var r := Rect2i(a - 2, top - 2, b - a + 4, bottom - top + 5).intersection(Rect2i(0, 0, w, h))
		var part := img.get_region(r)
		var side := maxi(r.size.x, r.size.y)
		var sq := Image.create(side, side, false, Image.FORMAT_RGBA8)
		sq.blit_rect(part, Rect2i(Vector2i.ZERO, r.size), Vector2i((side - r.size.x) / 2, (side - r.size.y) / 2))
		sq.resize(OUT_H, OUT_H, Image.INTERPOLATE_LANCZOS)
		var path := "res://assets/ui/symbol_%s.png" % NAMES[i]
		sq.save_png(ProjectSettings.globalize_path(path))
		print(path)
	quit()


## Wie Crest.cut_out, aber ohne Größenänderung (der Bogen ist breit).
func _cut_out(src: Image) -> Image:
	var img: Image = src.duplicate()
	var w := img.get_width()
	var h := img.get_height()
	var bg := img.get_pixel(0, 0)
	var seen := PackedByteArray()
	seen.resize(w * h)
	var stack := PackedInt32Array()
	for x in w:
		stack.append(x)
		stack.append((h - 1) * w + x)
	for y in h:
		stack.append(y * w)
		stack.append(y * w + w - 1)
	while not stack.is_empty():
		var i: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		if seen[i] != 0:
			continue
		seen[i] = 1
		var c := img.get_pixel(i % w, i / w)
		if absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b) > Crest.TOLERANCE:
			continue
		seen[i] = 2
		var x := i % w
		if x > 0:
			stack.append(i - 1)
		if x < w - 1:
			stack.append(i + 1)
		if i >= w:
			stack.append(i - w)
		if i < w * (h - 1):
			stack.append(i + w)
	for i in w * h:
		if seen[i] == 2:
			img.set_pixel(i % w, i / w, Color(0, 0, 0, 0))
	for i in w * h:
		if seen[i] == 2:
			continue
		var x := i % w
		var near := (x > 0 and seen[i - 1] == 2) or (x < w - 1 and seen[i + 1] == 2) or (i >= w and seen[i - w] == 2) or (i < w * (h - 1) and seen[i + w] == 2)
		if near:
			var c := img.get_pixel(x, i / w)
			c.a = 0.55
			img.set_pixel(x, i / w, c)
	return img
