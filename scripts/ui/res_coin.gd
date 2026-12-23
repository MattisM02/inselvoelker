extends Control
## Rohstoff als Münze: runde Münze in Rohstofffarbe mit Logo, Anzahl auf einer kleinen Plakette unten rechts.
## 0 = ausgegraut und abgedunkelt. Ändert sich die Anzahl, klimpert die Münze optisch (kurzer Lichtring,
## die Zahl zählt hoch/runter) – Größe und Lage bleiben fest. draw_coin() nutzt auch die offene Leiste.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Res = preload("res://scripts/core/res.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const Baked = preload("res://scripts/ui/baked.gd")
## Ab diesem Radius zeigt die Münze das Kartenbild (Symbol im Ring), darunter das gezeichnete Symbol.
const COIN_IMAGE_MIN_RADIUS := 11.0

const FLASH_TIME := UITheme.T_FLASH
const COUNT_TIME := UITheme.T_SLOW
const POP_TIME := 0.3

var res := 0
var count := 0
var px := 48.0
## Angezeigte Zahl (zählt beim Ändern sichtbar zur echten Anzahl).
var _shown := 0.0
var _from := 0
var _t := 0.0
var _flash := 0.0
var _known := false


static func make(r: int, n: int, size_px := 48.0) -> Control:
	var c = load("res://scripts/ui/res_coin.gd").new()
	c.res = r
	c.px = size_px
	c.custom_minimum_size = Vector2(size_px + size_px * 0.25, size_px + size_px * 0.12)
	c.size = c.custom_minimum_size
	c.tooltip_text = Res.NAMES[r]
	c.set_count(n)
	return c


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_process(false)


func set_count(n: int) -> void:
	if _known and n != count:
		_from = int(round(_shown))
		_t = 0.0
		_flash = FLASH_TIME
		set_process(true)
	else:
		_shown = n
	count = n
	_known = true
	queue_redraw()


func flashing() -> bool:
	return _flash > 0.0


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	var k := clampf(_t / COUNT_TIME, 0.0, 1.0)
	_shown = lerpf(_from, count, k)
	queue_redraw()
	if _flash <= 0.0 and k >= 1.0:
		_shown = count
		set_process(false)


func _draw() -> void:
	var c := Vector2(px * 0.5, px * 0.5)
	# Auch beim Aufleuchten das fertige Münzbild: nur der Lichtring kommt dazu (sonst zeichnet jede Münze aller
	# Spielertafeln nach einem Wurf ein halbe Sekunde lang Bild für Bild Kreise, Bögen und Symbol neu).
	var tex: Texture2D = Baked.texture(self, "münze|%d|%.1f|%s" % [res, px, count <= 0], c * 2.0, _paint.bind(px, res, count <= 0))
	if tex != null:
		draw_flash_under(self, c, px * 0.5, _flash / FLASH_TIME)
		Baked.blit(self, tex, Rect2(Vector2.ZERO, c * 2.0))
		draw_flash_over(self, c, px * 0.5, _flash / FLASH_TIME)
	else:
		draw_coin(self, c, px * 0.5, res, count <= 0, _flash / FLASH_TIME)
	# Anzahl auf Plakette unten rechts (bleibt immer sichtbar, auch bei 0).
	# Steigt die Zahl, springt sie im selben Bild um den ersten Schritt (ceil): genau dann, wenn die Münze ankommt.
	var text := str(int(ceil(_shown - 0.001)) if count >= _from else int(floor(_shown + 0.001)))
	var font := UITheme.font_bold()
	var fs := maxi(UITheme.MIN_FONT, int(px * 0.42))
	if _known and count > _from and _t < POP_TIME:
		# Kleiner Hüpfer der Zahl beim Hochzählen (A-19); die Münze selbst bleibt, wo sie ist.
		fs += int(round(fs * 0.3 * sin(_t / POP_TIME * PI) * (1.0 - _t / POP_TIME)))
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ph := fs + 4.0
	var pw := maxf(ph, tw + 10.0)
	var rect := Rect2(Vector2(size.x - pw, size.y - ph), Vector2(pw, ph))
	draw_style_box(UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.BRASS if count > 0 else UITheme.BRASS_DARK, int(ph * 0.5)), rect)
	var col: Color = UITheme.PARCHMENT_DIM.darkened(0.3) if count <= 0 else UITheme.PARCHMENT.lerp(UITheme.LANTERN, _flash / FLASH_TIME)
	draw_string(font, Vector2(rect.position.x + (pw - tw) * 0.5, rect.end.y - ph * 0.24), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


static func _paint(ci: CanvasItem, side: float, r: int, empty: bool) -> void:
	draw_coin(ci, Vector2(side, side) * 0.5, side * 0.5, r, empty)


## Lichtschein hinter einer aufleuchtenden Münze (flash 0..1); wie in draw_coin.
static func draw_flash_under(ci: CanvasItem, center: Vector2, radius: float, flash: float) -> void:
	if flash > 0.0:
		ci.draw_circle(center, radius + radius * 0.25 * flash, Color(UITheme.LANTERN, 0.35 * flash))


## Lichtring über einer aufleuchtenden Münze (flash 0..1); wie in draw_coin.
static func draw_flash_over(ci: CanvasItem, center: Vector2, radius: float, flash: float) -> void:
	if flash > 0.0:
		ci.draw_arc(center, radius + 1.0, 0.0, TAU, 32, Color(UITheme.LANTERN, flash), 2.0, true)


## Münze mit Rohstoff-Logo um center. empty: ausgegraut; flash 0..1: Lichtring beim Ändern.
static func draw_coin(ci: CanvasItem, center: Vector2, radius: float, r: int, empty: bool, flash := 0.0) -> void:
	# Große Münzen (Hand, Flüge): Symbol im Ring der Low-Poly-Rohstoffkarte. Kleine (offene Leiste, 15 px) bleiben
	# beim klaren Symbol, dort wäre das Bild nur Matsch.
	# Kartentisch: das Rohstoffsymbol ist selbst die gestochene Münze (klein die einfache Fassung, res_icon.gd).
	var tex: Texture2D = Res.icon(r)
	if tex != null:
		if flash > 0.0:
			ci.draw_circle(center, radius + radius * 0.25 * flash, Color(UITheme.LANTERN, 0.35 * flash))
		if ci.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ci.draw_texture_rect(tex, Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false,
			Color(UITheme.OFF_TINT, UITheme.COIN_EMPTY_ALPHA) if empty else Color.WHITE)
		if flash > 0.0:
			ci.draw_arc(center, radius + 1.0, 0.0, TAU, 32, Color(UITheme.LANTERN, flash), 2.0, true)
		return
	var col: Color = Res.COLORS[r]
	if empty:
		col = UITheme.COIN_EMPTY
	if flash > 0.0:
		ci.draw_circle(center, radius + radius * 0.25 * flash, Color(UITheme.LANTERN, 0.35 * flash))
	# Rand wie geprägt: dunkler Außenring, Fläche, heller Innenring oben links.
	ci.draw_circle(center, radius, col.darkened(0.35))
	ci.draw_circle(center, radius * 0.86, col)
	ci.draw_arc(center, radius * 0.86, PI * 0.9, PI * 1.6, 16, col.lightened(0.35), maxf(1.0, radius * 0.08), true)
	ci.draw_arc(center, radius - 0.75, 0.0, TAU, 32, UITheme.INK, 1.5, true)
	if flash > 0.0:
		ci.draw_arc(center, radius + 1.0, 0.0, TAU, 32, Color(UITheme.LANTERN, flash), 2.0, true)
	var icon := Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0).grow(-radius * 0.3)
	SymbolIcon.draw_symbol(ci, "res:%d" % r, icon, Color(1, 1, 1, 0.6) if empty else Color.WHITE)
