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
			gap.custom_minimum_size = Vector2(UITheme.GAP_XL, 0)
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


## Fußzeile der Menüs (Hauptmenü und Pause gleich): [[Befehl, Text], …] als große Tastenbilder mit Text in
## Zwischenüberschrift. Optionaler dritter Eintrag: Hinweis nur für die echte Tastatur ([Befehl, Text];
## null = dort keiner). Jede Taste ist anklickbar (hover), so hat jede Tafel ein sichtbares „Zurück“.
static func fill_pairs(row: HBoxContainer, kind: String, pairs: Array) -> void:
	row.set_meta("pairs", pairs)
	for c in row.get_children():
		c.queue_free()
	for p in pairs:
		var pair: Array = p
		if pair.size() > 2 and kind == "keyboard":
			if pair[2] == null:
				continue
			pair = pair[2]
		var key := ButtonGlyph.make(kind, pair[0], UITheme.KEY_GLYPH_LARGE)
		key.set_meta("cmd", pair[0])
		row.add_child(key)
		var l := Label.new()
		l.text = pair[1]
		l.set_meta("cmd", pair[0])
		l.add_theme_font_override("font", UITheme.font_body())
		l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
		l.add_theme_color_override("font_color", UITheme.PARCHMENT)
		row.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(UITheme.GAP_XL, 0)
		row.add_child(gap)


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
