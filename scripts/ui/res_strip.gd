extends Control
## Offene Rohstoffe eines Spielers: fünf Münzen in Rohstofffarbe mit Anzahl, als schmale senkrechte Spalte
## rechts neben der Spielertafel (so hoch wie die Tafel). 0 = ausgegraut und abgedunkelt. Ändert sich eine Zahl, leuchtet die Münze kurz auf
## (heller Ring, die Zahl wächst nur optisch – die Leiste selbst ändert nie Größe oder Lage).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Res = preload("res://scripts/core/res.gd")
const ResCoin = preload("res://scripts/ui/res_coin.gd")

const COIN := 15.0
const SLOT := 17.6
const PAD := Vector2(4, 3)
const SIZE := Vector2(PAD.x * 2 + COIN + 24.0, PAD.y * 2 + SLOT * 5 - (SLOT - COIN))
const FLASH_TIME := 0.9

var counts: Array = [0, 0, 0, 0, 0]
## Restzeit des Aufleuchtens je Rohstoff (s); > 0 = leuchtet.
var _flash: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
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


func _process(delta: float) -> void:
	var any := false
	for r in Res.COUNT:
		if _flash[r] > 0.0:
			_flash[r] = maxf(0.0, _flash[r] - delta)
			any = any or _flash[r] > 0.0
	queue_redraw()
	if not any:
		set_process(false)


func _draw() -> void:
	draw_style_box(UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.BRASS_DARK, 10), Rect2(Vector2.ZERO, SIZE))
	var font := UITheme.font_bold()
	for r in Res.COUNT:
		var n := int(counts[r])
		var c := coin_center(r)
		var empty := n <= 0
		var f: float = clampf(float(_flash[r]) / FLASH_TIME, 0.0, 1.0)
		ResCoin.draw_coin(self, c, COIN * 0.5, r, empty, f)
		var fs := 14 + int(round(2.0 * f))
		var text := str(n)
		var pos := c + Vector2(COIN * 0.5 + 4.0, 5.0)
		var tcol: Color = UITheme.PARCHMENT_DIM.darkened(0.35) if empty else UITheme.PARCHMENT.lerp(UITheme.LANTERN, f)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, UITheme.INK)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tcol)
