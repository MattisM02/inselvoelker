extends Control
## Offene Rohstoffe eines Spielers: fünf Münzen in Rohstofffarbe mit Anzahl, als schmale senkrechte Spalte
## rechts neben der Spielertafel (so hoch wie die Tafel). 0 = nur die ausgegraute Münze, ohne Ziffer: so fallen die
## Zahlen auf, die zählen. Die Ziffern sind groß (DIGIT), damit man sie vom Sofa aus liest. Ändert sich eine Zahl, leuchtet die Münze kurz auf
## (weicher Ring, die Zahl wächst nur optisch – die Leiste selbst ändert nie Größe oder Lage). Steigt eine Zahl,
## pulsiert ihr Münzbild kurz um seine Mitte (CoinFlight.pulse): Eine fliegende Münze, die deckungsgleich darin
## aufgeht (fx.gd, Archipel a_hud.gd), und das Symbol sind dann ein Objekt.
## Nahtlose Übergabe (Mattis 24.12.): Die Münzbilder werden direkt gezeichnet, genau wie die fliegende Münze
## (dieselbe Textur, derselbe Filter, kein vorgerechnetes Zwischenbild). Steigt eine Zahl, liegt das Bild der
## angekommenen Münze noch kurz über dem Symbol und blendet aus (CoinFlight.landed), ein zuvor leeres Symbol nimmt
## darunter weich Farbe an: Im Bild der Übergabe ändert sich kein Bildpunkt des Münzbilds, nur die Zahl springt.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Res = preload("res://scripts/core/res.gd")
const ResCoin = preload("res://scripts/ui/res_coin.gd")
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
## Zuwachs des Münzbilds in dem Bild, in dem der laufende Puls begann (ein früherer Puls lief noch).
var _grow0: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
## Restzeit, in der das Bild der eben angekommenen Münze noch über dem Symbol liegt (s).
var _land: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
## War das Symbol leer (ausgegraut), als seine Zahl zuletzt stieg?
var _was_empty: Array = [false, false, false, false, false]
## Deckkraft des Münzbilds je Rohstoff (fx.gd über hud.res_cover): 0, solange eine Münze deckungsgleich darauf
## liegt, die gleich aufbricht.
var _face: Array = [1.0, 1.0, 1.0, 1.0, 1.0]
var _face_full: Array = [false, false, false, false, false]
## Glanz in dem Bild, in dem die Zahl zuletzt wechselte (ein früherer Glanz lief noch): Er klingt weiter ab, statt zu
## verschwinden und neu anzuschwellen.
var _glow0: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
## Bild (Engine.get_process_frames), in dem sich zuletzt eine Zahl änderte.
var _set_frame := -1
var _known := false


## full: dabei in voller Farbe, auch wenn die Zahl schon 0 ist (es warten noch Münzen auf diesem Symbol).
func set_face(r: int, a: float, full := false) -> void:
	if r >= 0 and r < _face.size() and (float(_face[r]) != a or bool(_face_full[r]) != full):
		_face[r] = a
		_face_full[r] = full
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Derselbe Filter wie die fliegende Münze (fx.gd) und die Ertragsmarke (a_hud.gd), auch für eigene Bilder.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
				_glow0[r] = _glow(r)
				_flash[r] = FLASH_TIME
				if n > int(counts[r]):
					_pop[r] = POP_TIME
					_grow0[r] = _growth(r)
					_pulse[r] = CoinFlight.PULSE_SECONDS
					_land[r] = CoinFlight.LAND_SECONDS
					_was_empty[r] = int(counts[r]) <= 0
				changed = true
			counts[r] = n
	_known = true
	if changed:
		_set_frame = Engine.get_process_frames()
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
## genau 1 – oder, wenn noch ein Puls lief, bei dessen Größe: kein Sprung). Der Puls bleibt in der Zeile: höchstens
## so groß wie der Zeilenabstand.
func pulse_scale(r: int) -> float:
	return 1.0 + minf(_growth(r), SLOT / coin_px() - 1.0)


func _growth(r: int) -> float:
	if float(_pulse[r]) <= 0.0:
		return 0.0
	var x := 1.0 - float(_pulse[r]) / CoinFlight.PULSE_SECONDS
	return CoinFlight.pulse(x) + float(_grow0[r]) * CoinFlight.pulse_rest(x)


## Deckkraft des Bilds der eben angekommenen Münze über dem Symbol von Rohstoff r (0 = keins).
func landed(r: int) -> float:
	if float(_land[r]) <= 0.0:
		return 0.0
	return CoinFlight.landed(1.0 - float(_land[r]) / CoinFlight.LAND_SECONDS)


func _process(delta: float) -> void:
	# Im Bild der Änderung selbst läuft noch keine Zeit: Glanz, Puls und Hüpfer beginnen bei genau 0.
	if Engine.get_process_frames() == _set_frame:
		delta = 0.0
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
		if _land[r] > 0.0:
			_land[r] = maxf(0.0, _land[r] - delta)
			any = any or _land[r] > 0.0
	queue_redraw()
	if not any:
		set_process(false)


func _draw() -> void:
	draw_style_box(UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.BRASS_DARK, UITheme.R_M), Rect2(Vector2.ZERO, size))
	for r in Res.COUNT:
		var empty := int(counts[r]) <= 0
		var grow := pulse_scale(r)
		var land := landed(r)
		# 0 = ausgegraut … 1 = volle Farbe: Ein eben noch leeres Symbol nimmt unter der angekommenen Münze Farbe an.
		var fill := 1.0 if bool(_face_full[r]) else (0.0 if empty else (1.0 - land if bool(_was_empty[r]) else 1.0))
		if grow != 1.0:
			draw_set_transform(coin_center(r) * (1.0 - grow), 0.0, Vector2(grow, grow))
		if not icons.is_empty():
			if flashing(r):
				draw_circle(coin_center(r), COIN * 0.5 + COIN * 0.25 * _glow(r), Color(UITheme.LANTERN, 0.35 * _glow(r)))
			var rect := Rect2(coin_center(r) - Vector2(COIN, COIN) * ICON_OVER * 0.5, Vector2(COIN, COIN) * ICON_OVER)
			draw_texture_rect(icons[r], rect, false, Color(EMPTY_ICON_TINT.lerp(Color.WHITE, fill), float(_face[r])))
			if land > 0.0:
				draw_texture_rect(icons[r], rect, false, Color(1, 1, 1, land))
		else:
			ResCoin.draw_flash_under(self, coin_center(r), COIN * 0.5, _glow(r))
			if float(_face[r]) > 0.0:
				ResCoin.draw_face(self, coin_center(r), COIN * 0.5, r, fill, float(_face[r]))
			if land > 0.0:
				ResCoin.draw_face(self, coin_center(r), COIN * 0.5, r, 1.0, land)
			ResCoin.draw_flash_over(self, coin_center(r), COIN * 0.5, _glow(r))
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
	if float(_flash[r]) <= 0.0:
		return 0.0
	var x := 1.0 - float(_flash[r]) / FLASH_TIME
	return maxf(CoinFlight.glow(x), float(_glow0[r]) * (1.0 - x))


## Hüpfer einer steigenden Zahl: (zusätzliche Größe, Versatz nach oben in px). Groß, dann federnd zurück.
func _jump(r: int) -> Vector2:
	if float(_pop[r]) <= 0.0:
		return Vector2.ZERO
	var k := 1.0 - float(_pop[r]) / POP_TIME
	var fade := (1.0 - k) * (1.0 - k)
	return Vector2(0.4 * cos(k * PI * 3.0) * fade, -5.0 * sin(k * PI) * (1.0 - k))
