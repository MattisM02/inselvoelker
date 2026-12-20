extends Control
## Baukosten eines Rohstoffs als kleines Bild: Rohstoffsymbol, rechts unten die Menge.
## Fehlt etwas, ist die Münze nur ausgegraut und abgedunkelt (kein Rot, kein Minus); die Menge bleibt neutral.
## Gilt für Controller und Maus gleich (reine Anzeige im Aktionsknopf).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Res = preload("res://scripts/core/res.gd")

var res := 0
var need := 1
var have := -1  ## -1 = unbekannt (dann nichts markieren)


## Fehlmenge (0, wenn genug da oder unbekannt).
func missing() -> int:
	return 0 if have < 0 else maxi(0, need - have)


## Grund für einen gesperrten Bauknopf: was fehlt, z. B. „fehlt: 1 Getreide, 2 Erz“.
static func missing_text(have: Array, cost: Array) -> String:
	var parts := PackedStringArray()
	for r in Res.COUNT:
		var n := int(cost[r]) - int(have[r])
		if n > 0:
			parts.append("%d %s" % [n, Res.NAMES[r]])
	return "fehlt: " + ", ".join(parts) if not parts.is_empty() else "zu wenig Rohstoffe"


static func make(r: int, need_n: int, have_n: int, px := 20.0) -> Control:
	var c = load("res://scripts/ui/cost_chip.gd").new()
	c.res = r
	c.need = need_n
	c.have = have_n
	c.custom_minimum_size = Vector2(px + (5.0 if need_n > 1 else 0.0), px)
	c.tooltip_text = ""
	return c


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var px := size.y
	var r := Rect2(Vector2.ZERO, Vector2(px, px))
	var short := missing() > 0
	# Münze in Rohstofffarbe (wie die Handkarten), damit das Symbol auf dunklem Holz lesbar bleibt.
	var coin: Color = Res.COLORS[res]
	if short:
		# Entsättigt und abgedunkelt: fehlt, ohne Rot-Grün-Gegensatz. Nur so dunkel, dass man auf dem gesperrten
		# (dunklen) Knopf noch erkennt, WELCHER Rohstoff fehlt.
		var grey := coin.get_luminance()
		coin = Color(grey, grey, grey).darkened(0.25)
	draw_circle(r.get_center(), px * 0.5, coin)
	draw_arc(r.get_center(), px * 0.5 - 0.75, 0.0, TAU, 24, UITheme.INK, 1.5, true)
	SymbolIcon.draw_symbol(self, "res:%d" % res, r.grow(-px * 0.14), Color(1, 1, 1, 0.7) if short else Color.WHITE)
	var font := UITheme.font_bold()
	var fs := maxi(UITheme.MIN_FONT, int(px * 0.72))  # Ziffern nie unter der Mindestgröße
	var text := str(need) if need > 1 else ""
	var col := UITheme.PARCHMENT.darkened(0.15) if short else UITheme.PARCHMENT
	if text != "":
		var pos := Vector2(px * 0.55, px + 2.0)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, UITheme.INK)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
