extends RefCounted
## Wert einer Listenzeile mit Pfeilen („⯇ Normal ⯈“) in einem Feld fester Breite: Die Pfeile stehen in jeder
## Zeile an derselben Stelle und bleiben dort, wenn der Wert wechselt (Knöpfe bewegen sich nie; ein Klick auf
## die linke Hälfte verringert, siehe Pointer.value_row_cmd). Der Wert steht mittig dazwischen und wird kleiner,
## wenn er nicht passt. Texte ohne Pfeile (Taste einer Belegung) stehen wie bisher rechtsbündig.
## Für Optionen, „Neues Spiel“, „Online hosten“ und die Testpartie.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

## Feldbreite bei 720 Zeilen: reicht für „nur bei Sturm“ und „Sehr groß“.
const WIDTH := 176.0
## Seiten mit langen Werten („Randloses Fenster“, „Seefahrerbund“).
const WIDTH_WIDE := 224.0

const _PRE := UITheme.ARROW_L + " "
const _POST := " " + UITheme.ARROW_R


## text: Wert in der Schreibweise der Listen („⯇ an ⯈“ oder ohne Pfeile). selected: Zeile gewählt.
static func make(text: String, font_size: int, color: Color, selected: bool, width := WIDTH) -> Control:
	# Erst als Ganzes übersetzen (die Wörterliste kennt „⯇ an ⯈“), dann zerlegen.
	var shown := String(TranslationServer.translate(text))
	if not (shown.begins_with(_PRE) and shown.ends_with(_POST)):
		var plain := Label.new()
		plain.text = text
		plain.add_theme_font_size_override("font_size", font_size)
		plain.add_theme_color_override("font_color", color)
		plain.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return plain
	var cell := HBoxContainer.new()
	cell.set_meta("value_arrows", true)
	# Nicht mit der Schriftgröße breiter: Die Tafel bleibt gleich breit, der Name links braucht den Platz
	# (bei 130 % wurde „Entwicklungskarten nur beim Halten zeigen“ sonst abgeschnitten). Der Wert passt sich ein.
	cell.custom_minimum_size.x = width
	cell.add_theme_constant_override("separation", 0)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Pfeile ungewählter Zeilen treten zurück: Im Bild leuchtet nur das Pfeilpaar der gewählten Zeile.
	var arrow_col := color if selected else UITheme.PARCHMENT_DIM
	var mid := _part(shown.substr(_PRE.length(), shown.length() - _PRE.length() - _POST.length()), font_size, color)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(Arrow.new(-1.0, font_size, arrow_col))
	cell.add_child(mid)
	cell.add_child(Arrow.new(1.0, font_size, arrow_col))
	UITheme.fit_text(mid, font_size)
	return cell


## Angezeigter Wert ohne Pfeile (Tests, Vorlesen).
static func text_of(cell: Control) -> String:
	if cell is Label:
		return (cell as Label).text
	return (cell.get_child(1) as Label).text if cell.get_child_count() == 3 else ""


static func _part(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	# Schon übersetzt: nicht noch einmal nachschlagen.
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Pfeil als gezeichnetes Dreieck: Das Schriftzeichen ⯇ kommt aus der Symbolschrift und säße allein in einem
## Label höher als der Wert daneben.
class Arrow extends Control:
	var dir := 1.0
	var px := 22.0
	var color := Color.WHITE

	func _init(d := 1.0, font_size := 22, col := Color.WHITE) -> void:
		dir = d
		px = float(font_size)
		color = col
		custom_minimum_size = Vector2(roundf(px * 0.8), 0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := (size * 0.5).round()
		var w := px * 0.26
		var h := px * 0.29
		var pts := PackedVector2Array([c + Vector2(dir * w, 0), c + Vector2(-dir * w, -h), c + Vector2(-dir * w, h)])
		# Schatten wie bei Schrift auf Holz (1 Pixel, Schwarz 35 %).
		draw_colored_polygon(PackedVector2Array([pts[0] + Vector2.ONE, pts[1] + Vector2.ONE, pts[2] + Vector2.ONE]), Color(0, 0, 0, 0.35))
		draw_colored_polygon(pts, color)
