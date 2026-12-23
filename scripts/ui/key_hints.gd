extends RefCounted
## Tastenhinweise als Bildzeile: aus einem Hinweis in der Grundschreibweise („A: setzen · LB/RB: Zoom ·
## +: Pause“) werden Tastenbilder (ButtonGlyph, je Controller-Typ) mit kurzem Text. Für HUD, Dialoge,
## Menülisten und Überblendungen – überall dieselbe Darstellung.

const ControllerType = preload("res://scripts/ui/controller_type.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")

## Tasten ohne eigenen Klick: Richtungen und Zoom macht die Maus selbst.
const NO_CLICK: Array[StringName] = [&"move", &"updown", &"leftright", &"zoom", &"F8"]


## Füllt row (vorher geleert) mit Tastenbildern und Texten zu base.
static func fill(row: HBoxContainer, kind: String, base: String, glyph := UITheme.KEY_GLYPH, font := UITheme.FS_BODY, outline := false) -> void:
	# Sofort freigeben: Zeilen außerhalb des Baums (z. B. in Tests) bekämen sonst kein queue_free mehr.
	for c in row.get_children():
		row.remove_child(c)
		c.free()
	var pairs: Array = ControllerType.hint_pairs(base)
	for i in pairs.size():
		var pair: Dictionary = pairs[i]
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(16, 0)
			row.add_child(gap)
		for k in pair.keys.size():
			if k > 0:
				row.add_child(_label("/", font, true, outline))
			var key := ButtonGlyph.make(kind, pair.keys[k], glyph)
			key.set_meta("cmd", pair.keys[k])
			row.add_child(key)
		var text := _label(pair.text, font, pair.keys.is_empty(), outline)
		if pair.keys.size() == 1:
			text.set_meta("cmd", pair.keys[0])
		row.add_child(text)
	# Der Text wird hier schon übersetzt: beim Sprachwechsel baut refresh_all die Zeile aus base neu.
	row.set_meta("key_hints", [kind, base, glyph, font, outline])


## Sprache gewechselt (Optionen): alle Tastenzeilen im Baum in der neuen Sprache neu aufbauen. Eine Zeile mit
## Meta "refill" (Callable) baut ihr Besitzer selbst (HUD: Zeile mit Zusatz „Volk“).
static func refresh_all(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	for row in tree.root.find_children("*", "HBoxContainer", true, false):
		if not row.has_meta("key_hints"):
			continue
		if row.has_meta("refill"):
			(row.get_meta("refill") as Callable).call()
			continue
		var a: Array = row.get_meta("key_hints", [])
		if a.size() == 5:
			fill(row, a[0], a[1], a[2], a[3], a[4])


## Maus: Befehl der Taste unter pos (wie ein Druck auf sie), leer = keine.
static func hover(row: Control, pos: Vector2) -> StringName:
	if row == null or not row.is_visible_in_tree():
		return &""
	for part in row.get_children():
		var cmd: StringName = part.get_meta("cmd", &"")
		if cmd != &"" and not NO_CLICK.has(cmd) and Pointer.over(part, pos):
			return &"info" if cmd == &"F1" else cmd
	return &""


## Neue, zentrierte Zeile.
static func make(kind: String, base: String, glyph := UITheme.KEY_GLYPH, font := UITheme.FS_BODY) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill(row, kind, base, glyph, font)
	return row


static func _label(text: String, font: int, dim: bool, outline: bool) -> Label:
	var l := Label.new()
	l.text = text
	# Schrift des Spiels ausdrücklich: Auf Ebenen ohne Thema (Klau-Minispiel) käme sonst die Systemschrift.
	l.add_theme_font_override("font", UITheme.font_body())
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM if dim else UITheme.PARCHMENT)
	if outline:
		l.add_theme_color_override("font_outline_color", UITheme.WOOD_DARK)
		l.add_theme_constant_override("outline_size", 6)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l
