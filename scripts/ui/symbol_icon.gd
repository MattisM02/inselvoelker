extends Control
## Symbol der Oberfläche (Bilder statt Erklärtext). Bildsymbole kommen aus assets/ui/symbol_<name>.png
## (freigestellte Ausschnitte des Symbolbogens aus PR #19, tools/cut_icons.gd), einfache Zeichen werden im
## Code gezeichnet (Schild, Sanduhr, Pfeil, Haken, Kreuz, Sturm, Würfel, Karten). Rohstoffe: "res:<0-4>".
## Nutzung: SymbolIcon.make("stadt", 40)  oder  SymbolIcon.draw_symbol(ci, "schild", rect)

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Res = preload("res://scripts/core/res.gd")
const Baked = preload("res://scripts/ui/baked.gd")

## Aktionen und Werte -> Bildsymbol (assets/ui/symbol_<wert>.png).
const ACTION := {
	"road": "strasse", "settlement": "siedlung", "city": "stadt", "dev": "karte_kaufen",
	"play": "karte_spielen", "trade_menu": "handel", "trade": "handel", "bank": "handel", "end": "sanduhr",
}
## Entwicklungskarten -> Symbol auf der Karte.
const DEV := {
	"guard": "schild", "road_building": "strasse", "discovery": "fund", "monopoly": "handel", "victory_point": "stern",
}

## Kartentisch: Linien-Symbole aus kt_art.gd statt der bunten Bildsymbole (Name hier -> Name in KtArt.ICONS).
const KtArt = preload("res://scripts/ui/kt_art.gd")
const LINE := {
	"strasse": "strasse", "siedlung": "siedlung", "stadt": "stadt", "karte_kaufen": "kaufen", "karte_spielen": "spielen",
	"handel": "handel", "sanduhr": "sanduhr", "schild": "waechter", "stern": "stern", "karten": "karten",
	"zurueck": "zurueck", "haken": "haken", "kreuz": "kreuzx", "wuerfel": "wuerfel", "schloss": "schloss",
}
## Rastergröße der Linien-Symbole (bei 720 Zeilen; KtArt rastert doppelt so fein).
const LINE_PX := 48.0

static var _tex := {}

var symbol := "":
	set(v):
		symbol = v
		queue_redraw()
## Gesperrt/blass: Bild halb durchsichtig und entsättigt wirkend.
var dim := false:
	set(v):
		dim = v
		queue_redraw()


static func make(name: String, px := 32.0, dimmed := false) -> Control:
	var s = load("res://scripts/ui/symbol_icon.gd").new()
	s.symbol = name
	s.dim = dimmed
	s.custom_minimum_size = Vector2(px, px)
	return s


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var mod := Color(1, 1, 1, 0.42) if dim else Color.WHITE
	var rect := Rect2(Vector2.ZERO, size)
	if symbol != "" and size.x >= 1.0 and size.y >= 1.0 and texture(symbol) == null:
		var tex: Texture2D = Baked.texture(self, "symbol|%s|%s|%s" % [symbol, size, dim], size, _paint.bind(symbol, rect, mod))
		if tex != null:
			Baked.blit(self, tex, rect)
			return
	draw_symbol(self, symbol, rect, mod)


static func _paint(ci: CanvasItem, name: String, rect: Rect2, mod: Color) -> void:
	draw_symbol(ci, name, rect, mod)


## Bildsymbol als Textur (zwischengespeichert) oder null, wenn es keins gibt (dann wird gezeichnet).
static func texture(name: String) -> Texture2D:
	if _tex.has(name):
		return _tex[name]
	var t: Texture2D = null
	if name.begins_with("res:"):
		t = Res.icon(int(name.substr(4)))
	elif LINE.has(name):
		t = KtArt.icon(LINE[name], LINE_PX, UITheme.OLD_GOLD, UITheme.NIGHT)
	elif name.begins_with("tinte:") and LINE.has(name.substr(6)):
		# Dasselbe Symbol in Tinte, für Blattgold und Pergament.
		t = KtArt.icon(LINE[name.substr(6)], LINE_PX, UITheme.INK_ON_GOLD, UITheme.LEAF_GOLD)
	else:
		var path := "res://assets/ui/symbol_%s.png" % name
		if ResourceLoader.exists(path):
			t = load(path)
	_tex[name] = t
	return t


## Zeichnet ein Symbol in rect (quadratisch zentriert). mod färbt/blendet (Alpha = Deckkraft).
static func draw_symbol(ci: CanvasItem, name: String, rect: Rect2, mod := Color.WHITE) -> void:
	if name == "":
		return
	var side := minf(rect.size.x, rect.size.y)
	var r := Rect2(rect.position + (rect.size - Vector2(side, side)) * 0.5, Vector2(side, side))
	var tex := texture(name)
	if tex != null:
		ci.draw_texture_rect(tex, r, false, mod)
		return
	var c := r.get_center()
	var u := side / 32.0  # Zeichnung im 32er-Raster
	var ink := Color(UITheme.INK, mod.a)
	match name:
		"schild":
			var pts := PackedVector2Array([c + Vector2(-11, -12) * u, c + Vector2(11, -12) * u, c + Vector2(11, -1) * u,
				c + Vector2(0, 13) * u, c + Vector2(-11, -1) * u])
			ci.draw_colored_polygon(_grow(pts, c, 1.15), ink)
			ci.draw_colored_polygon(pts, Color("#8d97a3") * mod)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -12) * u, c + Vector2(0, -12) * u, c + Vector2(0, 13) * u, c + Vector2(-11, -1) * u]), Color("#b7c0ca") * mod)
			ci.draw_rect(Rect2(c + Vector2(-1.5, -9) * u, Vector2(3, 17) * u), Color(UITheme.BRASS, mod.a))
			ci.draw_rect(Rect2(c + Vector2(-7, -4) * u, Vector2(14, 3) * u), Color(UITheme.BRASS, mod.a))
		"sanduhr":
			var top := PackedVector2Array([c + Vector2(-8, -10) * u, c + Vector2(8, -10) * u, c + Vector2(1.2, 0) * u, c + Vector2(-1.2, 0) * u])
			var bot := PackedVector2Array([c + Vector2(-1.2, 0) * u, c + Vector2(1.2, 0) * u, c + Vector2(8, 10) * u, c + Vector2(-8, 10) * u])
			ci.draw_colored_polygon(top, Color(UITheme.PARCHMENT, 0.9 * mod.a))
			ci.draw_colored_polygon(bot, Color(UITheme.PARCHMENT, 0.9 * mod.a))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, -3) * u, c + Vector2(3, -3) * u, c + Vector2(0.8, 0) * u, c + Vector2(-0.8, 0) * u]), Color("#d8b96c") * mod)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, 4) * u, c + Vector2(7, 10) * u, c + Vector2(-7, 10) * u]), Color("#d8b96c") * mod)
			for y in [-12.0, 10.0]:
				ci.draw_rect(Rect2(c + Vector2(-11, y) * u, Vector2(22, 3) * u), Color("#6e4a2a") * mod)
			ci.draw_line(c + Vector2(-10, -10) * u, c + Vector2(-10, 10) * u, Color("#6e4a2a") * mod, 2.0 * u)
			ci.draw_line(c + Vector2(10, -10) * u, c + Vector2(10, 10) * u, Color("#6e4a2a") * mod, 2.0 * u)
		"pfeil", "pfeil_links":
			var d := 1.0 if name == "pfeil" else -1.0
			var pts := PackedVector2Array([c + Vector2(-11 * d, -4) * u, c + Vector2(2 * d, -4) * u, c + Vector2(2 * d, -10) * u,
				c + Vector2(13 * d, 0) * u, c + Vector2(2 * d, 10) * u, c + Vector2(2 * d, 4) * u, c + Vector2(-11 * d, 4) * u])
			ci.draw_colored_polygon(_grow(pts, c, 1.12), ink)
			ci.draw_colored_polygon(pts, Color(UITheme.GOLD, mod.a))
		"zurueck":
			# Rückgängig: Bogen nach links mit Pfeilspitze.
			var arc := PackedVector2Array()
			for i in 13:
				var ang := lerpf(-PI * 0.95, PI * 0.35, i / 12.0)
				arc.append(c + Vector2(2, 2) * u + Vector2(cos(ang), sin(ang)) * 9.0 * u)
			ci.draw_polyline(arc, ink, 7.0 * u, true)
			ci.draw_polyline(arc, Color(UITheme.GOLD, mod.a), 4.0 * u, true)
			var tip := arc[0]
			var head := PackedVector2Array([tip + Vector2(-6, -1) * u, tip + Vector2(6, -1) * u, tip + Vector2(0, 8) * u])
			ci.draw_colored_polygon(_grow(head, tip + Vector2(0, 2) * u, 1.3), ink)
			ci.draw_colored_polygon(head, Color(UITheme.GOLD, mod.a))
		"haken", "haken_hell":
			# _hell: neutral in Pergament (ohne Rot-Grün-Gegensatz, z. B. im Handelsangebot).
			var hc: Color = UITheme.PARCHMENT if name == "haken_hell" else UITheme.OK
			ci.draw_polyline(PackedVector2Array([c + Vector2(-10, 0) * u, c + Vector2(-3, 8) * u, c + Vector2(11, -9) * u]), ink, 7.0 * u, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-10, 0) * u, c + Vector2(-3, 8) * u, c + Vector2(11, -9) * u]), Color(hc, mod.a), 4.0 * u, true)
		"kreuz", "kreuz_hell":
			var kc: Color = UITheme.PARCHMENT if name == "kreuz_hell" else UITheme.WARN
			for a in [[Vector2(-9, -9), Vector2(9, 9)], [Vector2(9, -9), Vector2(-9, 9)]]:
				ci.draw_line(c + a[0] * u, c + a[1] * u, ink, 7.0 * u, true)
				ci.draw_line(c + a[0] * u, c + a[1] * u, Color(kc, mod.a), 4.0 * u, true)
		"achtung":
			# Neutrales Warnzeichen: Messing-Dreieck mit Ausrufezeichen.
			var tri := PackedVector2Array([c + Vector2(0, -12) * u, c + Vector2(12, 10) * u, c + Vector2(-12, 10) * u])
			ci.draw_colored_polygon(_grow(tri, c, 1.18), ink)
			ci.draw_colored_polygon(tri, Color(UITheme.GOLD, mod.a))
			ci.draw_line(c + Vector2(0, -5) * u, c + Vector2(0, 3) * u, ink, 3.0 * u, true)
			ci.draw_circle(c + Vector2(0, 6.5) * u, 1.8 * u, ink)
		"sturm":
			for b in [[Vector2(-6, 0), 7.0], [Vector2(2, -4), 8.5], [Vector2(9, 1), 6.0], [Vector2(0, 3), 7.0]]:
				ci.draw_circle(c + b[0] * u, (b[1] + 1.2) * u, ink)
			for b in [[Vector2(-6, 0), 7.0], [Vector2(2, -4), 8.5], [Vector2(9, 1), 6.0], [Vector2(0, 3), 7.0]]:
				ci.draw_circle(c + b[0] * u, b[1] * u, Color("#8f96a6") * mod)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(1, 6) * u, c + Vector2(5, 6) * u, c + Vector2(2, 11) * u,
				c + Vector2(6, 11) * u, c + Vector2(-1, 17) * u, c + Vector2(0, 12) * u, c + Vector2(-3, 12) * u]), Color(UITheme.GOLD, mod.a))
		"wuerfel":
			var box := StyleBoxFlat.new()
			box.bg_color = Color(UITheme.PARCHMENT, mod.a)
			box.border_color = ink
			box.set_border_width_all(maxi(1, int(1.5 * u)))
			box.set_corner_radius_all(int(5 * u))
			box.anti_aliasing = true
			ci.draw_style_box(box, Rect2(c - Vector2(11, 11) * u, Vector2(22, 22) * u))
			for p in [Vector2(-5, -5), Vector2(0, 0), Vector2(5, 5)]:
				ci.draw_circle(c + p * u, 2.2 * u, ink)
		"fund":
			ci.draw_texture_rect(Res.icon(Res.GRAIN), Rect2(c + Vector2(-14, -12) * u, Vector2(18, 18) * u), false, mod)
			ci.draw_texture_rect(Res.icon(Res.ORE), Rect2(c + Vector2(-3, -3) * u, Vector2(18, 18) * u), false, mod)
		"schiff":
			# Archipel: Schiffe eines Spielers (Rumpf, Mast, Segel).
			var hull := PackedVector2Array([c + Vector2(-12, 4) * u, c + Vector2(12, 4) * u, c + Vector2(8, 11) * u, c + Vector2(-8, 11) * u])
			var sail := PackedVector2Array([c + Vector2(-1, -12) * u, c + Vector2(9, 1) * u, c + Vector2(-1, 1) * u])
			ci.draw_colored_polygon(_grow(hull, c + Vector2(0, 7) * u, 1.15), ink)
			ci.draw_colored_polygon(_grow(sail, c + Vector2(2, -3) * u, 1.25), ink)
			ci.draw_colored_polygon(hull, Color("#8a5d36") * mod)
			ci.draw_colored_polygon(sail, Color(UITheme.PARCHMENT, mod.a))
			ci.draw_line(c + Vector2(-2.5, -12) * u, c + Vector2(-2.5, 4) * u, Color("#6e4a2a") * mod, 2.0 * u)
		"seeweg":
			# Archipel: Seewege (zwei Ufer, gestrichelte Linie dazwischen).
			for k in 4:
				ci.draw_line(c + Vector2(-8 + k * 5.0, 5 - k * 3.4) * u, c + Vector2(-5.5 + k * 5.0, 3.3 - k * 3.4) * u, Color(UITheme.PARCHMENT, mod.a), 2.4 * u, true)
			for e in [Vector2(-10, 8), Vector2(10, -8)]:
				ci.draw_circle(c + e * u, 4.6 * u, ink)
				ci.draw_circle(c + e * u, 3.4 * u, Color(UITheme.GOLD, mod.a))
		"hammer":
			# Archipel: Bauaktionen, die in diesem Zug noch frei sind.
			ci.draw_line(c + Vector2(-9, 11) * u, c + Vector2(4, -4) * u, ink, 6.0 * u, true)
			ci.draw_line(c + Vector2(-9, 11) * u, c + Vector2(4, -4) * u, Color("#8a5d36") * mod, 3.4 * u, true)
			var head := PackedVector2Array([c + Vector2(-3, -9) * u, c + Vector2(4, -13) * u, c + Vector2(12, -3) * u, c + Vector2(6, 1) * u])
			ci.draw_colored_polygon(_grow(head, c + Vector2(5, -6) * u, 1.25), ink)
			ci.draw_colored_polygon(head, Color("#b7c0ca") * mod)
		"controller":
			# Gamepad: Körper mit zwei Griffen, Steuerkreuz und zwei Tasten.
			var gold := Color(UITheme.OLD_GOLD, mod.a)
			for side_x in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(8.5 * side_x, 3.5) * u, 6.0 * u, gold, true, -1.0, true)
			ci.draw_rect(Rect2(c + Vector2(-10, -7) * u, Vector2(20, 11) * u), gold)
			for side_x in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(9.0 * side_x, -2.0) * u, 5.0 * u, gold, true, -1.0, true)
			ci.draw_rect(Rect2(c + Vector2(-10.5, -2.0) * u, Vector2(6, 2) * u), ink)
			ci.draw_rect(Rect2(c + Vector2(-8.5, -4.0) * u, Vector2(2, 6) * u), ink)
			ci.draw_circle(c + Vector2(6.0, 0.5) * u, 1.4 * u, ink)
			ci.draw_circle(c + Vector2(9.5, -2.5) * u, 1.4 * u, ink)
		"figur":
			# Insulaner als Spielfigur, wie in der Bauleiste des Aufbaus.
			var gold := Color(UITheme.OLD_GOLD, mod.a)
			ci.draw_circle(c + Vector2(0, -7) * u, 5.5 * u, gold, true, -1.0, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, -3) * u, c + Vector2(3, -3) * u, c + Vector2(7, 9) * u,
				c + Vector2(9, 13) * u, c + Vector2(-9, 13) * u, c + Vector2(-7, 9) * u]), gold)
		"karten":
			for i in 2:
				var o := Vector2(-4 + i * 6, -2 + i * 2) * u
				var box := StyleBoxFlat.new()
				box.bg_color = Color("#7a5534") * mod if i == 0 else Color("#5a3d26") * mod
				box.border_color = Color(UITheme.BRASS, mod.a)
				box.set_border_width_all(maxi(1, int(1.3 * u)))
				box.set_corner_radius_all(int(3 * u))
				box.anti_aliasing = true
				ci.draw_style_box(box, Rect2(c + o - Vector2(7, 10) * u, Vector2(14, 20) * u))
		_:
			# Unbekannt: kleiner Messingpunkt, damit fehlende Symbole auffallen, aber nichts abstürzt.
			ci.draw_circle(c, 6 * u, Color(UITheme.BRASS, mod.a))


static func _grow(pts: PackedVector2Array, c: Vector2, f: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + (p - c) * f)
	return out
