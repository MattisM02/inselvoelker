extends Control
## Baukosten eines Rohstoffs als kleines Bild: Rohstoffsymbol, rechts unten die Menge.
## Fehlt etwas, wird das Symbol blass, bekommt einen roten Ring und die Fehlmenge („−1“) steht rot daneben.
## Gilt für Controller und Maus gleich (reine Anzeige im Aktionsknopf).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")

const MISSING := Color("#d8432f")

var res := 0
var need := 1
var have := -1  ## -1 = unbekannt (dann nichts markieren)


## Fehlmenge (0, wenn genug da oder unbekannt).
func missing() -> int:
	return 0 if have < 0 else maxi(0, need - have)


static func make(r: int, need_n: int, have_n: int, px := 20.0) -> Control:
	var c = load("res://scripts/ui/cost_chip.gd").new()
	c.res = r
	c.need = need_n
	c.have = have_n
	c.custom_minimum_size = Vector2(px + (8.0 if need_n > 1 or c.missing() > 0 else 0.0), px)
	c.tooltip_text = ""
	return c


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var px := size.y
	var r := Rect2(Vector2.ZERO, Vector2(px, px))
	var short := missing() > 0
	if short:
		draw_circle(r.get_center(), px * 0.5, Color(MISSING, 0.22))
	SymbolIcon.draw_symbol(self, "res:%d" % res, r.grow(-1.0), Color(1, 1, 1, 0.45) if short else Color.WHITE)
	if short:
		draw_arc(r.get_center(), px * 0.5 - 1.0, 0.0, TAU, 20, MISSING, 2.0, true)
	var font := UITheme.font_bold()
	var fs := int(px * 0.62)
	var text := ""
	var col := UITheme.PARCHMENT
	if short:
		text = "−%d" % missing()
		col = MISSING
	elif need > 1:
		text = str(need)
	if text != "":
		var pos := Vector2(px * 0.62, px + 1.0)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, UITheme.INK)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
