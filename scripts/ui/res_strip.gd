extends Control
## Offene Rohstoffe eines Spielers: fünf Münzen in Rohstofffarbe mit Anzahl, als schmale senkrechte Spalte
## rechts neben der Spielertafel (so hoch wie die Tafel). 0 = nur die ausgegraute Münze, ohne Ziffer: so fallen die
## Zahlen auf, die zählen. Die Ziffern sind groß (DIGIT), damit man sie vom Sofa aus liest. Ändert sich eine Zahl, leuchtet die Münze kurz auf
## (weicher Ring, die Zahl wächst nur optisch – die Leiste selbst ändert nie Größe oder Lage). Steigt eine Zahl,
## pulsiert ihr Münzbild kurz um seine Mitte (CoinFlight.pulse): Eine fliegende Münze, die deckungsgleich darin
## aufgeht (fx.gd, Archipel a_hud.gd), und das Symbol sind dann ein Objekt.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Res = preload("res://scripts/core/res.gd")
const ResCoin = preload("res://scripts/ui/res_coin.gd")
const Baked = preload("res://scripts/ui/baked.gd")
const CoinFlight = preload("res://scripts/view/coin_flight.gd")

const COIN := 15.0
const SLOT := 17.6
const PAD := Vector2(4, 3)
const SIZE := Vector2(PAD.x * 2 + COIN + 24.0, PAD.y * 2 + SLOT * 5 - (SLOT - COIN))
const FLASH_TIME := UITheme.T_FLASH
## Steigt eine Zahl, hüpft sie kurz und federt zurück (lebendiges Hochzählen, A-19).
const POP_TIME := UITheme.T_SLOW
## Ziffernhöhe: so groß, wie der Zeilenabstand SLOT es zulässt (Versalziffern, keine Unterlängen).
const DIGIT := 20
## Zeichen der Archipel-Waren (marks) und der Platz, um den ihre Spalte dafür breiter ist.
const STAR := 17.0
const MARK_W := 17.0
## Eigene Bilder (Archipel-Waren) stehen etwas größer als die Rohstoffmünzen.
const ICON_OVER := 1.1
## Tönung eines Warenbilds mit 0 (Archipel): ausgegraut, aber noch erkennbar. Mit OFF_TINT bei Deckkraft 0,6 lagen
## die Bilder nur bei Kontrast 2:1 auf dem dunklen Holz (Kritik 23.12.), jetzt bei etwa 3:1.
const EMPTY_ICON_TINT := Color(0.56, 0.53, 0.51)

var counts: Array = [0, 0, 0, 0, 0]
## Eigene Bilder statt der Rohstoffmünzen (Archipel: die fünf Waren in derselben Reihenfolge); leer = Rohstoffe.
var icons: Array = []
## Archipel: Zeichen je Zeile, 1 = das eigene Monument braucht noch mehr davon, 2 = reicht schon; leer = keine.
var marks: Array = []:
	set(v):
		if v != marks:
			marks = v
			queue_redraw()
## Restzeit des Aufleuchtens je Rohstoff (s); > 0 = leuchtet.
var _flash: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
## Restzeit des Hüpfers je Rohstoff (s).
var _pop: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
## Restzeit des Pulses des Münzbilds je Rohstoff (s), nur wenn die Zahl gestiegen ist.
var _pulse: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _known := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	set_process(false)


## Neue Bestände setzen; beim ersten Mal ohne Aufleuchten.
func set_counts(res: Array) -> void:
	var changed := false
	for r in Res.COUNT:
		var n := int(res[r]) if r < res.size() else 0
		if n != int(counts[r]):
			if _known:
				_flash[r] = FLASH_TIME
				if n > int(counts[r]):
					_pop[r] = POP_TIME
					_pulse[r] = CoinFlight.PULSE_SECONDS
				changed = true
			counts[r] = n
	_known = true
	if changed:
		set_process(true)
	queue_redraw()


func flashing(r: int) -> bool:
	return float(_flash[r]) > 0.0


## Bildpunkt (lokal) der Münze von Rohstoff r, z. B. als Flugziel für Ertrags-Symbole.
func coin_center(r: int) -> Vector2:
	return PAD + Vector2(COIN * 0.5, r * SLOT + COIN * 0.5)


## Durchmesser des Münzbilds einer Zeile: die Größe, in der eine fliegende Münze deckungsgleich darin aufgeht.
func coin_px() -> float:
	return COIN if icons.is_empty() else COIN * ICON_OVER


## Größenfaktor des Münzbilds von Rohstoff r: 1, außer kurz nachdem seine Zahl gestiegen ist (Puls, beginnt bei
## genau 1). Der Puls bleibt in der Zeile: höchstens so groß wie der Zeilenabstand.
func pulse_scale(r: int) -> float:
	if float(_pulse[r]) <= 0.0:
		return 1.0
	var room := SLOT / coin_px() - 1.0
	return 1.0 + minf(CoinFlight.pulse(1.0 - float(_pulse[r]) / CoinFlight.PULSE_SECONDS), room)


func _process(delta: float) -> void:
	var any := false
	for r in Res.COUNT:
		if _flash[r] > 0.0:
			_flash[r] = maxf(0.0, _flash[r] - delta)
			any = any or _flash[r] > 0.0
		if _pop[r] > 0.0:
			_pop[r] = maxf(0.0, _pop[r] - delta)
			any = any or _pop[r] > 0.0
		if _pulse[r] > 0.0:
			_pulse[r] = maxf(0.0, _pulse[r] - delta)
			any = any or _pulse[r] > 0.0
	queue_redraw()
	if not any:
		set_process(false)


func _draw() -> void:
	draw_style_box(UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.BRASS_DARK, UITheme.R_M), Rect2(Vector2.ZERO, size))
	# Erst alle Münzen, dann alle Umrisse, dann alle Zahlen: Gleiches hintereinander ist je ein Draw Call.
	var sheet: Texture2D = Baked.texture(self, "leiste", Vector2(COIN_CELL * 2, COIN_CELL * Res.COUNT), _paint_sheet)
	for r in Res.COUNT:
		var empty := int(counts[r]) <= 0
		var grow := pulse_scale(r)
		if grow != 1.0:
			draw_set_transform(coin_center(r) * (1.0 - grow), 0.0, Vector2(grow, grow))
		if not icons.is_empty():
			if flashing(r):
				draw_circle(coin_center(r), COIN * 0.5 + COIN * 0.25 * _glow(r), Color(UITheme.LANTERN, 0.35 * _glow(r)))
			draw_texture_rect(icons[r], Rect2(coin_center(r) - Vector2(COIN, COIN) * ICON_OVER * 0.5, Vector2(COIN, COIN) * ICON_OVER), false,
				EMPTY_ICON_TINT if empty else Color.WHITE)
		elif sheet != null:
			# Aufleuchten: fertiges Münzbild aus dem Blatt, nur der Lichtring wird gezeichnet.
			ResCoin.draw_flash_under(self, coin_center(r), COIN * 0.5, _glow(r))
			_draw_from_sheet(sheet, r, empty)
			ResCoin.draw_flash_over(self, coin_center(r), COIN * 0.5, _glow(r))
		else:
			ResCoin.draw_coin(self, coin_center(r), COIN * 0.5, r, empty, _glow(r))
		if grow != 1.0:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := UITheme.font_bold()
	for outline in [true, false]:
		for r in Res.COUNT:
			var f := _glow(r)
			if int(counts[r]) <= 0:
				continue
			# Zweistellige Zahlen etwas kleiner, damit sie nicht an den rechten Rand stoßen.
			var base := DIGIT if int(counts[r]) < 10 else DIGIT - 3
			var jump := _jump(r)
			var fs := base + int(round(2.0 * f + base * jump.x))
			var pos := coin_center(r) + Vector2(COIN * 0.5 + 3.0, 6.5 + base * jump.x * 0.35 + jump.y)
			if outline:
				draw_string_outline(font, pos, str(int(counts[r])), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, UITheme.INK)
			else:
				var tcol: Color = UITheme.PARCHMENT.lerp(UITheme.LANTERN, f)
				draw_string(font, pos, str(int(counts[r])), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tcol)
	for r in marks.size():
		if int(marks[r]) > 0:
			# Stern wie auf der Spielertafel: Das eigene Monument braucht diese Ware; mit Haken: reicht schon.
			var c := Vector2(size.x - PAD.x - STAR * 0.5, coin_center(r).y)
			var enough := int(marks[r]) == 2
			SymbolIcon.draw_symbol(self, "stern", Rect2(c - Vector2(STAR, STAR) * 0.5, Vector2(STAR, STAR)), Color(1, 1, 1, 0.45) if enough else Color.WHITE)
			if enough:
				SymbolIcon.draw_symbol(self, "haken", Rect2(c - Vector2(STAR, STAR) * 0.5, Vector2(STAR, STAR)))


## Glanz 0..1 einer geänderten Zeile: steigt weich an statt aufzublitzen und klingt aus.
func _glow(r: int) -> float:
	return CoinFlight.glow(1.0 - float(_flash[r]) / FLASH_TIME) if float(_flash[r]) > 0.0 else 0.0


## Hüpfer einer steigenden Zahl: (zusätzliche Größe, Versatz nach oben in px). Groß, dann federnd zurück.
func _jump(r: int) -> Vector2:
	if float(_pop[r]) <= 0.0:
		return Vector2.ZERO
	var k := 1.0 - float(_pop[r]) / POP_TIME
	var fade := (1.0 - k) * (1.0 - k)
	return Vector2(0.4 * cos(k * PI * 3.0) * fade, -5.0 * sin(k * PI) * (1.0 - k))


## Alle Münzen der Leiste in einem Bild: Spalte 0 voll, Spalte 1 leer (ausgegraut), je Rohstoff eine Zeile.
const COIN_CELL := COIN + 4.0


static func _paint_sheet(ci: CanvasItem) -> void:
	for r in Res.COUNT:
		for k in 2:
			ResCoin.draw_coin(ci, Vector2(k + 0.5, r + 0.5) * COIN_CELL, COIN * 0.5, r, k == 1)


func _draw_from_sheet(sheet: Texture2D, r: int, empty: bool) -> void:
	var cell := Vector2(COIN_CELL, COIN_CELL)
	# Maßstab des Bilds: Pixel je UI-Einheit (das Bild hat ringsum Baked.PAD Rand).
	var k := sheet.get_size() / (Vector2(COIN_CELL * 2, COIN_CELL * Res.COUNT) + Vector2(Baked.PAD, Baked.PAD) * 2.0)
	var src := Rect2((Vector2(1 if empty else 0, r) * cell + Vector2(Baked.PAD, Baked.PAD)) * k, cell * k)
	draw_texture_rect_region(sheet, Rect2(coin_center(r) - cell * 0.5, cell), src)
