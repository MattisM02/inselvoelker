extends Control
## Rohstoff als Münze: runde Münze in Rohstofffarbe mit Logo, Anzahl auf einer kleinen Plakette unten rechts.
## 0 = ausgegraut und abgedunkelt. Ändert sich die Anzahl, klimpert die Münze optisch (weicher Lichtring,
## die Zahl zählt hoch/runter). Steigt sie, pulsiert das Münzbild kurz um seine Mitte (CoinFlight.pulse): Eine
## fliegende Münze, die deckungsgleich darin aufgeht, und das Symbol sind dann ein Objekt. Das Feld selbst behält
## Größe und Lage. draw_coin() nutzt auch die offene Leiste.
## Nahtlose Übergabe (Mattis 24.12.): Das Münzbild wird direkt gezeichnet, genau wie die fliegende Münze (dieselbe
## Textur, derselbe Filter, kein vorgerechnetes Zwischenbild). Steigt die Anzahl, liegt das Bild der angekommenen
## Münze noch kurz über dem Symbol und blendet aus (CoinFlight.landed), ein zuvor leeres Symbol nimmt darunter weich
## Farbe an: Im Bild der Übergabe ändert sich kein Bildpunkt des Münzbilds, nur die Zahl springt.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Res = preload("res://scripts/core/res.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const CoinFlight = preload("res://scripts/view/coin_flight.gd")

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
## Zuwachs des Münzbilds in dem Bild, in dem der laufende Puls begann (ein früherer Puls lief noch).
var _grow0 := 0.0
## War das Symbol leer (ausgegraut), als die Anzahl zuletzt stieg?
var _was_empty := false
## Die Effekte (fx.gd) zeichnen die Plakette gerade selbst, über einer Münze, die hier ankommt oder von hier
## aufbricht: Die Münze fliegt so unter der Zahl hindurch, wie das Symbol unter ihr liegt.
## Deckkraft des Münzbilds selbst (fx.gd über hud.res_cover): 0, solange eine Münze deckungsgleich darauf liegt, die
## gleich aufbricht.
var face_a := 1.0:
	set(v):
		if v != face_a:
			face_a = v
			queue_redraw()
## Dabei in voller Farbe zeichnen, auch wenn die Anzahl schon 0 ist: Es warten noch Münzen auf diesem Symbol.
var face_full := false:
	set(v):
		if v != face_full:
			face_full = v
			queue_redraw()
## Glanz in dem Bild, in dem die Anzahl zuletzt wechselte (ein früherer Glanz lief noch): Er klingt weiter ab, statt
## zu verschwinden und neu anzuschwellen.
var _glow0 := 0.0
## Bild (Engine.get_process_frames), in dem die Anzahl zuletzt wechselte.
var _set_frame := -1
var plaque_lifted := false:
	set(v):
		if v != plaque_lifted:
			plaque_lifted = v
			queue_redraw()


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
		_grow0 = pulse_scale() - 1.0 if n > count else 0.0
		_glow0 = glow_now()
		_set_frame = Engine.get_process_frames()
		_was_empty = count <= 0
		# Steigt die Anzahl, während sie noch hochzählt (Münzen kurz nacheinander), zählt sie ab dem letzten Stand
		# weiter: So springt die Zahl bei jeder Münze im Bild ihrer Übergabe.
		_from = count if n > count else int(round(_shown))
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


## Größenfaktor des Münzbilds: 1, außer kurz nachdem die Anzahl gestiegen ist (Puls, beginnt bei genau 1 – oder,
## wenn noch ein Puls lief, bei dessen Größe: kein Sprung).
func pulse_scale() -> float:
	if not _known or count <= _from or _t >= CoinFlight.PULSE_SECONDS:
		return 1.0
	var x := _t / CoinFlight.PULSE_SECONDS
	return 1.0 + CoinFlight.pulse(x) + _grow0 * CoinFlight.pulse_rest(x)


## Deckkraft des Bilds der eben angekommenen Münze über dem Symbol (0 = keins).
func landed() -> float:
	if not _known or count <= _from or _t >= CoinFlight.LAND_SECONDS:
		return 0.0
	return CoinFlight.landed(_t / CoinFlight.LAND_SECONDS)


func _process(delta: float) -> void:
	# Im Bild der Änderung selbst läuft noch keine Zeit: Glanz, Puls und Hüpfer beginnen bei genau 0.
	if Engine.get_process_frames() == _set_frame:
		delta = 0.0
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	var k := clampf(_t / COUNT_TIME, 0.0, 1.0)
	_shown = lerpf(_from, count, k)
	queue_redraw()
	if _flash <= 0.0 and k >= 1.0:
		_shown = count
		set_process(false)


## Glanz 0..1 nach einer Änderung: steigt weich an und klingt aus; lief noch einer, schließt er ohne Sprung an.
func glow_now() -> float:
	if _flash <= 0.0:
		return 0.0
	var x := 1.0 - _flash / FLASH_TIME
	return maxf(CoinFlight.glow(x), _glow0 * (1.0 - x))


func _draw() -> void:
	var c := Vector2(px * 0.5, px * 0.5)
	var glow := glow_now()
	var grow := pulse_scale()
	if grow != 1.0:
		draw_set_transform(c * (1.0 - grow), 0.0, Vector2(grow, grow))
	var land := landed()
	draw_flash_under(self, c, px * 0.5, glow)
	if face_a > 0.0:
		draw_face(self, c, px * 0.5, res, 1.0 if face_full else (0.0 if count <= 0 else (1.0 - land if _was_empty else 1.0)), face_a)
	if land > 0.0:
		draw_face(self, c, px * 0.5, res, 1.0, land)
	draw_flash_over(self, c, px * 0.5, glow)
	if grow != 1.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not plaque_lifted:
		draw_plaque(self)


## Zeichnet die Plakette mit der Anzahl auf ci, in den Einheiten dieses Felds (ci muss dieselbe Lage haben: das
## Feld selbst, oder die Effekte mit seiner Lage als Zeichenmatrix).
func draw_plaque(ci: CanvasItem) -> void:
	# Anzahl auf Plakette unten rechts (bleibt immer sichtbar, auch bei 0).
	# Steigt die Zahl, springt sie im selben Bild um den ersten Schritt (ceil): genau dann, wenn die Münze ankommt.
	var glow := glow_now()
	var text := str(maxi(mini(_from + 1, count), int(ceil(_shown - 0.001))) if count >= _from else int(floor(_shown + 0.001)))
	var font := UITheme.font_bold()
	var fs := maxi(UITheme.MIN_FONT, int(px * 0.42))
	if _known and count > _from and _t < POP_TIME:
		# Kleiner Hüpfer der Zahl beim Hochzählen (A-19); die Münze selbst bleibt, wo sie ist.
		fs += int(round(fs * 0.3 * sin(_t / POP_TIME * PI) * (1.0 - _t / POP_TIME)))
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ph := fs + 4.0
	var pw := maxf(ph, tw + 10.0)
	var rect := Rect2(Vector2(size.x - pw, size.y - ph), Vector2(pw, ph))
	ci.draw_style_box(UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.BRASS if count > 0 else UITheme.BRASS_DARK, int(ph * 0.5)), rect)
	var col: Color = UITheme.PARCHMENT_DIM.darkened(0.3) if count <= 0 else UITheme.PARCHMENT.lerp(UITheme.LANTERN, glow)
	ci.draw_string(font, Vector2(rect.position.x + (pw - tw) * 0.5, rect.end.y - ph * 0.24), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Lichtschein hinter einer aufleuchtenden Münze (flash 0..1); wie in draw_coin.
static func draw_flash_under(ci: CanvasItem, center: Vector2, radius: float, flash: float) -> void:
	if flash > 0.0:
		ci.draw_circle(center, radius + radius * 0.25 * flash, Color(UITheme.LANTERN, 0.35 * flash))


## Lichtring über einer aufleuchtenden Münze (flash 0..1); wie in draw_coin.
static func draw_flash_over(ci: CanvasItem, center: Vector2, radius: float, flash: float) -> void:
	if flash > 0.0:
		# Ganz außerhalb des Münzbilds (innen ab radius + 0,75): Eine Münze, die deckungsgleich auf dem Symbol liegt
		# oder davon abhebt, verdeckt so keinen Bildpunkt des Rings.
		ci.draw_arc(center, radius + 1.75, 0.0, TAU, 32, Color(UITheme.LANTERN, flash), 2.0, true)


## Münze mit Rohstoff-Logo um center. empty: ausgegraut; flash 0..1: Lichtring beim Ändern.
static func draw_coin(ci: CanvasItem, center: Vector2, radius: float, r: int, empty: bool, flash := 0.0) -> void:
	draw_flash_under(ci, center, radius, flash)
	draw_face(ci, center, radius, r, 0.0 if empty else 1.0)
	draw_flash_over(ci, center, radius, flash)


## Nur das Münzbild um center. fill: 0 = ausgegraut (leer) … 1 = volle Farbe, dazwischen nimmt es Farbe an;
## alpha: Deckkraft dazu (Bild der angekommenen Münze, das ausblendet).
static func draw_face(ci: CanvasItem, center: Vector2, radius: float, r: int, fill := 1.0, alpha := 1.0) -> void:
	# Kartentisch: Das Rohstoffsymbol ist selbst die gestochene Münze (Res.icon: klein die einfache Fassung,
	# res_icon.gd) – die eine Quelle für Hand, Leiste, Karten, Kosten und die fliegenden Münzen (fx.gd, coin_image).
	var tex: Texture2D = Res.icon(r)
	if ci.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var col := Color(UITheme.OFF_TINT, UITheme.COIN_EMPTY_ALPHA).lerp(Color.WHITE, clampf(fill, 0.0, 1.0))
	col.a *= alpha
	ci.draw_texture_rect(tex, Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, col)
