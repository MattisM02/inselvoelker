extends Control
## Rundes Porträt-Medaillon eines Volks (Spielerleiste, Zugwechsel, Sieg): Messingring, Ring in Volksfarbe,
## darin das Porträt: res://assets/portraits/<volk-id>.webp (Low-Poly-Porträts, tools/make_portraits.py; quadratisch,
## wird rund beschnitten). Fehlt es, steht das Volkswappen (assets/ui/wappen_<volk-id>.png) als Platzhalter
## im Medaillon, ohne Wappen der Anfangsbuchstabe.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Crest = preload("res://scripts/ui/crest.gd")

const AVATAR_DIR := "res://assets/portraits/"
const SEGMENTS := 40
const KtArt = preload("res://scripts/ui/kt_art.gd")
## Wappenschild am Porträt: ab dieser Seitenlänge, mit diesem Anteil der Seite als Breite.
const SHIELD_MIN := 40.0
const SHIELD_PART := 0.4
const Baked = preload("res://scripts/ui/baked.gd")

static var _avatars := {}

var people_id := "":
	set(v):
		people_id = v
		queue_redraw()
var color := Color.WHITE:
	set(v):
		color = v
		queue_redraw()
## Fallback-Buchstabe, wenn weder Avatar noch Wappen vorhanden sind.
var letter := "":
	set(v):
		letter = v
		queue_redraw()
## Am Zug: goldener Schein um das Medaillon.
var glow := false:
	set(v):
		glow = v
		queue_redraw()
## Ausgegraut (z. B. Controller getrennt).
var dim := false:
	set(v):
		dim = v
		queue_redraw()
## Kleines Wappenschild unten rechts am Porträt (aus z. B. in der Lobby, wo das Schild vor dem Namen steht).
var shield := true:
	set(v):
		shield = v
		queue_redraw()


static func make(id: String, col: Color, px := 56.0) -> Control:
	var m = load("res://scripts/ui/medallion.gd").new()
	m.people_id = id
	m.color = col
	m.custom_minimum_size = Vector2(px, px)
	return m


static func avatar_path(id: String) -> String:
	return AVATAR_DIR + "%s.webp" % id


## Porträt des Volks oder null (dann Wappen als Platzhalter).
static func avatar(id: String) -> Texture2D:
	if _avatars.has(id):
		return _avatars[id]
	var t: Texture2D = null
	if id != "" and ResourceLoader.exists(avatar_path(id)):
		t = load(avatar_path(id))
	_avatars[id] = t
	return t


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Porträts sind 256 px mit Mipmaps: auch klein (40 px) ohne Flimmern.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var tex: Texture2D = Baked.texture(self, "medaillon|%s|%s|%s|%s|%s|%s|%s" % [people_id, color.to_html(), letter, glow, dim, size, shield],
		size, _paint.bind(size, people_id, color, letter, glow, dim, shield))
	if tex != null:
		Baked.blit(self, tex, Rect2(Vector2.ZERO, size))
	else:
		_paint(self, size, people_id, color, letter, glow, dim, shield)


## Alle Werte als Parameter: das Medaillon kann schon fort oder geändert sein, wenn das Bild gerechnet wird.
static func _paint(ci: CanvasItem, size: Vector2, people_id: String, color: Color, letter: String, glow: bool, dim: bool, with_shield := true) -> void:
	var side := minf(size.x, size.y)
	var c := size * 0.5
	var r := side * 0.5
	# Kartentisch: Porträt im Goldring (am Zug Goldlicht mit Schein); die Volksfarbe steht nur im Wappenschild
	# unten rechts.
	if glow:
		ci.draw_circle(c, r + 1.0, Color(UITheme.GOLD_LIGHT, 0.3))
	ci.draw_circle(c + Vector2(0, 2), r - 0.5, Color(UITheme.HOLLOW, 0.5))  # Schatten
	ci.draw_circle(c, r - 1.5, UITheme.GOLD_LIGHT if glow else UITheme.BRASS)  # Goldring außen
	ci.draw_circle(c, r - 3.0, UITheme.HOLLOW)
	ci.draw_circle(c, r - 4.5, UITheme.GOLD_SHADE)
	var inner := r - 5.5
	var bg := UITheme.WOOD.lerp(color, 0.22)
	ci.draw_circle(c, inner, bg)
	# Leichter Lichtschein oben links im Medaillon.
	ci.draw_circle(c - Vector2(inner, inner) * 0.25, inner * 0.7, Color(1, 0.9, 0.7, 0.07))
	var mod := UITheme.OFF_TINT if dim else Color.WHITE
	var av := avatar(people_id)
	if av != null:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in SEGMENTS:
			var a := TAU * i / SEGMENTS
			var d := Vector2(cos(a), sin(a))
			pts.append(c + d * inner)
			uvs.append(Vector2(0.5, 0.5) + d * 0.5)
		ci.draw_colored_polygon(pts, mod, uvs, av)
		# Dunkle Fuge zwischen Porträt und Volksring: helle Porträtgründe (Handelsliga, Elfenbein) heben sich sonst
		# kaum vom hellen Ring ab.
		ci.draw_arc(c, inner, 0.0, TAU, SEGMENTS, UITheme.INK, maxf(1.5, side / 36.0), true)
		if with_shield:
			_shield(ci, size, people_id, color, mod)
		return
	var crest := Crest.texture(people_id) if people_id != "" else null
	if crest != null:
		var s := inner * 1.5
		ci.draw_texture_rect(crest, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, mod)
		return
	if letter != "":
		var f := UITheme.font_title()
		var fs := int(inner * 1.1)
		var tw := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(f, c + Vector2(-tw * 0.5, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.PARCHMENT * mod)


## Kleines Wappenschild am Porträt unten rechts (ab 40 Pixel; darunter wäre es nur ein Fleck).
static func _shield(ci: CanvasItem, size: Vector2, people_id: String, color: Color, mod: Color) -> void:
	var side := minf(size.x, size.y)
	if side < SHIELD_MIN or people_id == "":
		return
	var at := shield_rect(size)
	var tex: Texture2D = KtArt.shield(people_id, at.size.x, color)
	ci.draw_texture_rect(tex, at, false, mod)


## Lage des Wappenschilds im Medaillon dieser Größe (unten rechts, am Goldring).
static func shield_rect(size: Vector2) -> Rect2:
	var side := minf(size.x, size.y)
	var w := roundf(side * SHIELD_PART)
	return Rect2(size * 0.5 + Vector2(side * 0.5 - w, side * 0.5 - w * 1.2 + 1.0), Vector2(w, w * 1.2))
