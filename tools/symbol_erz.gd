extends SceneTree
## Bildtafel Runde 2: Holz als Baum (H3) und drei neue Erz-Varianten (nur ein Stein), groß, in echter Größe
## (32 und 20 px) neben allen anderen Münzen und bei Rot-/Grünschwäche und ohne Farbe.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 -s res://tools/symbol_erz.gd -- --out=<png>

const KtArt = preload("res://scripts/ui/kt_art.gd")

const T := "#2a1f14"  # i18n: aus
const WOOD_H1 := '<path d="M33 12H12a5 12 0 0 0 0 24H33"/><ellipse cx="33" cy="24" rx="8" ry="12"/><ellipse cx="33" cy="24" rx="3.6" ry="5.6" stroke-width="1.5"/><path d="M14 19h10M12 29h12" stroke-width="1.5"/><path d="M21 12l-3-6"/>'  # i18n: aus
const WOOD_H3 := '<path d="M24 5c-6 0-9 4-9 7c-5 1-8 5-7 9c1 5 6 7 10 6h12c4 1 9-1 10-6c1-4-2-8-7-9c0-3-3-7-9-7Z"/><path d="M21 27v15M27 27v15M15 42h18"/><path d="M24 30l-4-5M24 29l4-4" stroke-width="1.5"/>'  # i18n: aus
## Erz-Varianten (viewBox 48 × 48, Tusche); Index 0 ist der Stand vor dieser Runde.
const ORE := [
	["Vorher: S1 Fels mit Erzadern", '<path d="M6 37l4-15l9-10l12-2l9 8l3 15l-7 7H12Z"/><path d="M19 12l3 10H10M22 22l18-4M22 22l3 21" stroke-width="1.5"/><path d="M13 30l3.5-3.5l3.5 3.5l-3.5 3.5ZM28 27l3.5-4.5l3.5 4.5l-3.5 4.5ZM24 13.5l2.2-2.2l2.2 2.2l-2.2 2.2Z" fill="' + T + '"/>'],  # i18n: aus
	["E1 Runder Brocken", '<path d="M8 32c-3-7 1-16 9-20c5-3 11-3 16-1c6 2 10 8 10 14c0 7-5 12-13 13c-9 1-19-1-22-6Z"/><path d="M27 11l-3 7l4 4l-2 6" stroke-width="1.5"/><path d="M14 24c1-3 3-5 6-6" stroke-width="1.5"/>'],  # i18n: aus
	["E2 Kantiger Fels", '<path d="M5 38l4-13l8-10l12-3l10 6l5 11v9Z"/><path d="M17 15l6 10l21 2M23 25l-5 13" stroke-width="1.5"/>'],  # i18n: aus
	["E3 Kantiger Fels mit Schattenseite", '<path d="M23 25l21 2v11H18Z" fill="' + T + '" fill-opacity=".35" stroke="none"/><path d="M5 38l4-13l8-10l12-3l10 6l5 11v9Z"/><path d="M17 15l6 10l21 2M23 25l-5 13" stroke-width="1.5"/>'],  # i18n: aus
]
const ORDER := ["wood", "brick", "wool", "grain", "ore", "planks", "tiles", "cloth", "bread", "block"]  # i18n: aus

var _out := "res://entwuerfe/symbol_runde2/varianten_erz.png"  # i18n: aus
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
	print("symbol_erz: ", _out)  # i18n: aus
	quit()


## Münze key mit Holz H3 (ab Zeile 1, Zeile 0 = Stand vorher mit H1) und Erz-Variante v.
func _svg(key: String, v: int, px: float) -> String:
	var svg := KtArt.coin_svg(key, px, px <= 56.0)
	var old := str(KtArt.COINS[key].z).replace("currentColor", T)  # i18n: aus
	if key == "wood":  # i18n: aus
		return svg.replace(old, WOOD_H1 if v == 0 else WOOD_H3)
	if key == "ore":  # i18n: aus
		return svg.replace(old, str(ORE[v][1]))
	return svg


func _tex(key: String, v: int, px: float, mode := "") -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string(_svg(key, v, px), 1.0)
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
	_label(p, "RUNDE 2 · HOLZ ALS BAUM, ERZ NUR EIN STEIN (128 PX)", Vector2(40, 18), 28, gold, true)  # i18n: aus
	_pic(p, _tex("wood", 1, 128), Vector2(70, 66))
	_label(p, "Holz: H3 Laubbaum", Vector2(40, 198), 22, paper)  # i18n: aus
	for v in 4:
		var x := 330.0 + v * 290.0
		_pic(p, _tex("ore", v, 128), Vector2(x + 30, 66))
		_label(p, str(ORE[v][0]), Vector2(x, 198), 22, paper)
	_label(p, "IN ECHTER GRÖSSE NEBEN ALLEN MÜNZEN", Vector2(40, 258), 24, gold, true)  # i18n: aus
	_label(p, "Oben 20 px auf der Tafel (Leiste, Ertrag, Hafenschild)  ·  unten 32 px auf Pergament", Vector2(40, 290), 20, paper)  # i18n: aus
	var names := ["Vorher", "E1", "E2", "E3"]  # i18n: aus
	for v in 4:
		var y := 330.0 + v * 180.0
		_label(p, str(names[v]), Vector2(40, y + 30), 26, gold, true)
		_strip(p, Vector2(150, y), 520, 36, Color("#30261a"))
		_strip(p, Vector2(150, y + 44), 520, 50, Color("#e6d6ae"))
		var x := 162.0
		for k in ORDER:
			_pic(p, _tex(k, v, 20), Vector2(x, y + 8))
			_label(p, "2", Vector2(x + 22, y + 4), 16, gold, true)
			_pic(p, _tex(k, v, 32), Vector2(x, y + 53))
			x += 50.0
		# Dieselben Münzen auf Tafel in 32 px, wie im Handelsfenster.
		_strip(p, Vector2(150, y + 100), 520, 50, Color("#30261a"))
		x = 162.0
		for k in ORDER:
			_pic(p, _tex(k, v, 32), Vector2(x, y + 109))
			x += 50.0
	_label(p, "FARBSCHWÄCHE (SIMULIERT), 20 UND 32 PX", Vector2(740, 258), 24, gold, true)  # i18n: aus
	var modes := [["protan", "Rotschwäche"], ["deutan", "Grünschwäche"], ["grau", "Ohne Farbe"]]  # i18n: aus
	for m in 3:
		_label(p, str(modes[m][1]), Vector2(750 + m * 390, 290), 20, paper)
	for v in 4:
		var y := 330.0 + v * 180.0
		for m in 3:
			var x := 750.0 + m * 390.0
			for k in ["wood", "brick", "ore", "block", "wool", "grain"]:  # i18n: aus
				_pic(p, _tex(k, v, 20, str(modes[m][0])), Vector2(x + 6, y + 8))
				_pic(p, _tex(k, v, 32, str(modes[m][0])), Vector2(x, y + 53))
				x += 58.0
