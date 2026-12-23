extends Control
## Baukosten eines Rohstoffs als kleines Bild: Rohstoffsymbol, rechts unten die Menge.
## Fehlt etwas, ist die Münze nur ausgegraut und abgedunkelt (kein Rot, kein Minus); die Menge bleibt neutral.
## Gilt für Controller und Maus gleich (reine Anzeige im Aktionsknopf).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Res = preload("res://scripts/core/res.gd")
const Baked = preload("res://scripts/ui/baked.gd")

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
	# Einmal als Bild gerechnet (baked.gd): Die Leiste zeichnet ihre Münzen bei jedem Einhängen neu, sonst je
	# Münze Kreis, Ring, Symbol und Zahl.
	var short := missing() > 0
	var key := "chip|%d|%d|%d|%.1f|%.1f" % [res, int(short), need, size.x, size.y]
	# Die Menge steht unten rechts etwas über den Rand hinaus (mit Kontur): Bildfläche dafür größer.
	var area := size + Vector2(4, 6)
	# bind statt Lambda: Ein Lambda hielt nach dem Freigeben einen alten Zeiger auf self (SCRIPT ERROR).
	var tex := Baked.texture(self, key, area, _paint.bind(size, res, need, short))
	if tex != null:
		Baked.blit(self, tex, Rect2(Vector2.ZERO, area))
	else:
		_paint(self, size, res, need, short)


static func _paint(ci: CanvasItem, sz: Vector2, r_id: int, need_n: int, short: bool) -> void:
	var px := sz.y
	var r := Rect2(Vector2.ZERO, Vector2(px, px))
	# Münze in Rohstofffarbe (wie die Handkarten), damit das Symbol auf dunklem Holz lesbar bleibt.
	var coin: Color = Res.COLORS[r_id]
	if short:
		# Entsättigt und abgedunkelt: fehlt, ohne Rot-Grün-Gegensatz. Nur so dunkel, dass man auf dem gesperrten
		# (dunklen) Knopf noch erkennt, WELCHER Rohstoff fehlt.
		var grey := coin.get_luminance()
		coin = Color(grey, grey, grey).darkened(0.25)
	ci.draw_circle(r.get_center(), px * 0.5, coin)
	ci.draw_arc(r.get_center(), px * 0.5 - 0.75, 0.0, TAU, 24, UITheme.INK, 1.5, true)
	SymbolIcon.draw_symbol(ci, "res:%d" % r_id, r.grow(-px * 0.14), Color(1, 1, 1, 0.7) if short else Color.WHITE)
	var font := UITheme.font_bold()
	var fs := maxi(UITheme.MIN_FONT, int(px * 0.72))  # Ziffern nie unter der Mindestgröße
	var text := str(need_n) if need_n > 1 else ""
	var col := UITheme.PARCHMENT.darkened(0.15) if short else UITheme.PARCHMENT
	if text != "":
		var pos := Vector2(px * 0.55, px + 2.0)
		ci.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, UITheme.INK)
		ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
