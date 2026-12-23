extends SceneTree
## Bildtafel: Varianten für die Münzen Holz und Erz (Stein) groß und in echter Größe neben allen anderen Münzen,
## auf Tafel und Pergament, dazu Rot-/Grünschwäche und ohne Farbe.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 -s res://tools/symbol_varianten.gd -- --out=<png>

const KtArt = preload("res://scripts/ui/kt_art.gd")

const T := "#2a1f14"  # i18n: aus
## Varianten je Symbol (viewBox 48 × 48, Tusche); Index 0 ist der aktuelle Stand.
const WOOD := [
	["Vorher: Stammenden", '<circle cx="15.5" cy="31" r="8.5"/><circle cx="32.5" cy="31" r="8.5"/><circle cx="24" cy="16.5" r="8.5"/><circle cx="15.5" cy="31" r="3.6" stroke-width="1.5"/><circle cx="32.5" cy="31" r="3.6" stroke-width="1.5"/><circle cx="24" cy="16.5" r="3.6" stroke-width="1.5"/>'],  # i18n: aus
	["H1 Stamm liegend · gewählt", '<path d="M33 12H12a5 12 0 0 0 0 24H33"/><ellipse cx="33" cy="24" rx="8" ry="12"/><ellipse cx="33" cy="24" rx="3.6" ry="5.6" stroke-width="1.5"/><path d="M14 19h10M12 29h12" stroke-width="1.5"/><path d="M21 12l-3-6"/>'],  # i18n: aus
	["H2 Stumpf mit Axt", '<path d="M10 22v13c0 4 28 4 28 0V22"/><ellipse cx="24" cy="22" rx="14" ry="5"/><ellipse cx="24" cy="22" rx="6" ry="2" stroke-width="1.5"/><path d="M10 35l-4 4M38 35l4 4M17 28v7M31 28v6" stroke-width="1.5"/><path d="M22 20l5-12l8 4l-7 9Z" fill="' + T + '"/><path d="M31 10l10-7"/>'],  # i18n: aus
	["H3 Laubbaum", '<path d="M24 5c-6 0-9 4-9 7c-5 1-8 5-7 9c1 5 6 7 10 6h12c4 1 9-1 10-6c1-4-2-8-7-9c0-3-3-7-9-7Z"/><path d="M21 27v15M27 27v15M15 42h18"/><path d="M24 30l-4-5M24 29l4-4" stroke-width="1.5"/>'],  # i18n: aus
]
const ORE := [
	["Vorher: Brocken", '<path d="M7 36l7-18l12-9l12 7l4 18l-12 7H14Z"/><path d="M14 18l10 7l2-16M24 25l14-9M24 25l6 16M24 25L7 36" stroke-width="1.5"/>'],  # i18n: aus
	["S1 Fels mit Erzadern · gewählt", '<path d="M6 37l4-15l9-10l12-2l9 8l3 15l-7 7H12Z"/><path d="M19 12l3 10H10M22 22l18-4M22 22l3 21" stroke-width="1.5"/><path d="M13 30l3.5-3.5l3.5 3.5l-3.5 3.5ZM28 27l3.5-4.5l3.5 4.5l-3.5 4.5ZM24 13.5l2.2-2.2l2.2 2.2l-2.2 2.2Z" fill="' + T + '"/>'],  # i18n: aus
	["S2 Spitzhacke und Fels", '<path d="M7 41l4-10l10-5l11 2l7 13Z"/><path d="M21 26l2 15M11 31l10 2" stroke-width="1.5"/><path d="M8 16C15 6 28 4 37 10"/><path d="M22 8l13 18"/>'],  # i18n: aus
	["S3 Kristalle auf Fels", '<path d="M6 41l3-9l8-4h15l8 4l2 9Z"/><path d="M19 28V15l5-7l5 7v13M11 31v-8l3.5-5l3.5 5v6M30 29v-9l4-5l4 5v11" /><path d="M24 8v20" stroke-width="1.5"/>'],  # i18n: aus
]
const ORDER := ["wood", "brick", "wool", "grain", "ore", "planks", "tiles", "cloth", "bread", "block"]  # i18n: aus

var _out := "res://entwuerfe/symbol_stein_holz/varianten.png"  # i18n: aus
var _font: Font
var _bold: Font


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):  # i18n: aus
			_out = a.get_slice("=", 1)
	_font = load("res://assets/fonts/Alegreya-Variable.ttf")  # i18n: aus
	_bold = load("res://assets/fonts/Cinzel-Variable.ttf")  # i18n: aus
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920, 1080)
	var bg := ColorRect.new()
	bg.color = Color("#2b2117")
	bg.size = Vector2(1920, 1080)
	root.add_child(bg)
	_build(bg)
	for i in 6:
		await process_frame
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out.get_base_dir()))
	img.save_png(_out)
	print("symbol_varianten: ", _out)  # i18n: aus
	quit()


func _svg(key: String, variant: int, px: float, small: bool) -> String:
	var svg := KtArt.coin_svg(key, px, small)
	var set: Array = WOOD if key == "wood" else (ORE if key == "ore" else [])  # i18n: aus
	if set.is_empty():
		return svg
	var old := str(KtArt.COINS[key].z).replace("currentColor", T)  # i18n: aus
	return svg.replace(old, str(set[variant][1]))


func _tex(key: String, variant: int, px: float, mode := "") -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string(_svg(key, variant, px, px <= 56.0), 1.0)
	if mode != "":
		_simulate(img, mode)
	return ImageTexture.create_from_image(img)


## Farbschwäche simulieren (Viénot 1999, lineare Näherung im sRGB) oder Graustufen.
func _simulate(img: Image, mode: String) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var r := c.r
			var g := c.g
			var b := c.b
			match mode:
				"protan":  # i18n: aus
					c = Color(0.567 * r + 0.433 * g, 0.558 * r + 0.442 * g, 0.242 * g + 0.758 * b, c.a)
				"deutan":  # i18n: aus
					c = Color(0.625 * r + 0.375 * g, 0.7 * r + 0.3 * g, 0.3 * g + 0.7 * b, c.a)
				_:
					var l := 0.299 * r + 0.587 * g + 0.114 * b
					c = Color(l, l, l, c.a)
			img.set_pixel(x, y, c)


func _label(parent: Node, text: String, pos: Vector2, size: int, color: Color, bold := false) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", _bold if bold else _font)  # i18n: aus
	l.add_theme_font_size_override("font_size", size)  # i18n: aus
	l.add_theme_color_override("font_color", color)  # i18n: aus
	parent.add_child(l)


func _pic(parent: Node, tex: Texture2D, pos: Vector2) -> void:
	var r := TextureRect.new()
	r.texture = tex
	r.position = pos
	r.size = tex.get_size()
	parent.add_child(r)


func _strip(parent: Node, pos: Vector2, w: float, h: float, color: Color) -> void:
	var s := ColorRect.new()
	s.color = color
	s.position = pos
	s.size = Vector2(w, h)
	parent.add_child(s)


func _build(p: Node) -> void:
	var gold := Color("#e2b85a")
	var paper := Color("#efe3c4")
	_label(p, "HOLZ UND STEIN (ERZ) · VARIANTEN (128 PX)", Vector2(40, 18), 28, gold, true)  # i18n: aus
	for v in 4:
		var x := 40.0 + v * 270.0
		_pic(p, _tex("wood", v, 128), Vector2(x + 30, 66))
		_label(p, str(WOOD[v][0]), Vector2(x, 198), 22, paper)
		_pic(p, _tex("ore", v, 128), Vector2(x + 30, 240))
		_label(p, str(ORE[v][0]), Vector2(x, 372), 22, paper)
	_label(p, "IN ECHTER GRÖSSE (BEI 1080 ZEILEN) NEBEN ALLEN MÜNZEN", Vector2(40, 420), 24, gold, true)  # i18n: aus
	_label(p, "Oben 20 px (Leiste, Ertrag, Hafenschild) auf der Tafel  ·  unten 32 px auf Pergament", Vector2(40, 452), 20, paper)  # i18n: aus
	var names := ["Vorher", "Variante 1", "Variante 2", "Variante 3"]  # i18n: aus
	for v in 4:
		var y := 492.0 + v * 140.0
		_label(p, str(names[v]), Vector2(40, y + 40), 24, gold, true)
		_strip(p, Vector2(220, y), 560, 46, Color("#30261a"))
		_strip(p, Vector2(220, y + 54), 560, 66, Color("#e6d6ae"))
		var x := 232.0
		for k in ORDER:
			_pic(p, _tex(k, v, 30), Vector2(x, y + 8))
			_label(p, "2", Vector2(x + 31, y + 6), 22, gold, true)
			_pic(p, _tex(k, v, 48), Vector2(x - 4, y + 63))
			x += 54.0
	_label(p, "FARBSCHWÄCHE (SIMULIERT), 30 UND 48 PX", Vector2(820, 420), 24, gold, true)  # i18n: aus
	var modes := [["protan", "Rotschwäche"], ["deutan", "Grünschwäche"], ["grau", "Ohne Farbe"]]  # i18n: aus
	for m in 3:
		_label(p, str(modes[m][1]), Vector2(830 + m * 360, 452), 20, paper)
	for v in 4:
		var y := 492.0 + v * 140.0
		for m in 3:
			var x0 := 830.0 + m * 360.0
			var x := x0
			for k in ["wood", "brick", "wool", "grain", "ore"]:  # i18n: aus
				_pic(p, _tex(k, v, 30, str(modes[m][0])), Vector2(x, y + 8))
				_pic(p, _tex(k, v, 48, str(modes[m][0])), Vector2(x, y + 60))
				x += 62.0
	_label(p, "Nur die Zeichnung ändert sich; Münzrand, Farben, Strichstärke und Schraffur bleiben.", Vector2(1140, 120), 22, paper)  # i18n: aus
	_label(p, "Quader (Archipel-Ware) bleibt der Würfel; er ist eckig und hell.", Vector2(1140, 156), 22, paper)  # i18n: aus
