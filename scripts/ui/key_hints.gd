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

## So viele Runden steht die Zeile zur Aktionsleiste vollständig da; danach fehlen Richtungen und Zoom.
const LEARN_ROUNDS := 2
## Zeile zur Aktionsleiste → dieselbe ohne Richtungen und Zoom. Es fallen nur Tasten aus NO_CLICK weg: Alles, was man
## anklicken oder antippen kann, bleibt.
const LEARNED := {
	"Links/Rechts: Aktion wählen · A: ausführen · LT: Handeln · RT: Zugende · LB/RB: Zoom · +: Pause": "A: ausführen · LT: Handeln · RT: Zugende · +: Pause",
	"Links/Rechts: wählen · A: ausführen · B: zurück · LT: Handeln · RT: Zugende · LB/RB: Zoom · +: Pause": "A: ausführen · B: zurück · LT: Handeln · RT: Zugende · +: Pause",
	"Links/Rechts: Aktion wählen · A: ausführen · LB/RB: Zoom · +: Pause": "A: ausführen · +: Pause",
	"Links/Rechts: Aktion wählen · A: ausführen · B: zurück · LB/RB: Zoom · +: Pause": "A: ausführen · B: zurück · +: Pause",
}

## Untermenü der Aktionsleiste im Archipel.
const SUB_BAR := "Links/Rechts: wählen · A: ausführen · B: zurück"


## Zeile zur Aktionsleiste in Runde round_no (ab 1).
static func for_round(base: String, round_no: int) -> String:
	return str(LEARNED.get(base, base)) if round_no > LEARN_ROUNDS else base


## Gehört base zur Aktionsleiste (lang oder kurz, auch schon übersetzt oder mit angehängten Einträgen)?
static func is_bar(base: String) -> bool:
	for s in LEARNED.keys() + LEARNED.values() + [SUB_BAR]:
		for t in [s, String(TranslationServer.translate(s))]:
			if base == t or base.begins_with(t + " · "):
				return true
	return false


## Füllt row (vorher geleert) mit Tastenbildern und Texten zu base.
static func fill(row: HBoxContainer, kind: String, base: String, glyph := UITheme.KEY_GLYPH, font := UITheme.FS_BODY, outline := false) -> void:
	# Sofort freigeben: Zeilen außerhalb des Baums (z. B. in Tests) bekämen sonst kein queue_free mehr.
	for c in row.get_children():
		row.remove_child(c)
		c.free()
	var pairs: Array = ControllerType.hint_pairs(base)
	var touch := ControllerType.eff(kind) == "touch"
	var shown := 0
	for i in pairs.size():
		var pair: Dictionary = pairs[i]
		if touch:
			# Touch: keine Tastenbilder; jeder Hinweis mit genau einer Taste wird ein antippbarer Knopf mit seinem
			# Text, Hinweise nur für Tasten (Richtungen, Zoom, zwei Tasten) entfallen.
			if not pair.keys.is_empty() and (pair.keys.size() != 1 or NO_CLICK.has(pair.keys[0])):
				continue
			if shown > 0:
				var tgap := Control.new()
				tgap.custom_minimum_size = Vector2(UITheme.GAP_XL, 0)
				row.add_child(tgap)
			shown += 1
			if pair.keys.is_empty():
				row.add_child(_label(pair.text, font, true, outline))
			elif pairs.size() == 1 and pair.keys[0] == &"accept":
				# Einziger Hinweis „A: weiter“ (Zugwechsel, Überblendungen): Tippen irgendwo genügt, daher Text.
				var t := _label(ControllerType.button_text("touch", &"accept") + ": " + pair.text, font, false, outline)
				t.set_meta("cmd", &"accept")
				row.add_child(t)
			else:
				var b := touch_button(pair.text, font, outline)
				b.set_meta("cmd", pair.keys[0])
				row.add_child(b)
			continue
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


## Taste cmd (Bild und Text) blass zeigen, solange sie gerade nichts bewirkt. Sie behält ihren Platz: nichts verschiebt sich.
static func set_usable(row: Control, cmd: StringName, usable: bool) -> void:
	for part in row.get_children():
		if part.has_meta("cmd") and part.get_meta("cmd") == cmd:
			part.modulate.a = 1.0 if usable else UITheme.KEY_IDLE_ALPHA


## Sprache gewechselt (Optionen): alle Tastenzeilen im Baum in der neuen Sprache neu aufbauen. Eine Zeile mit
## Meta "refill" (Callable) baut ihr Besitzer selbst (HUD: Zeile mit Zusatz „Volk“).
static func refresh_all(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	for row in tree.root.find_children("*", "HBoxContainer", true, false):
		# Eine neu gebaute Zeile gibt ihre alten Teile frei (z. B. die Erklärungszeile im Archipel).
		if not is_instance_valid(row):
			continue
		if not row.has_meta("key_hints"):
			if row.has_meta("pairs"):
				fill_pairs(row, row.get_meta("pairs_kind", "keyboard"), row.get_meta("pairs"))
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
	row.set_meta("pairs_kind", kind)
	var touch := ControllerType.eff(kind) == "touch"
	for p in pairs:
		var pair: Array = p
		if pair.size() > 2 and kind == "keyboard":
			if pair[2] == null:
				continue
			pair = pair[2]
		if touch:
			var b := touch_button(pair[1], UITheme.fs(UITheme.FS_SUBHEAD), false)
			b.set_meta("cmd", pair[0])
			row.add_child(b)
			var tgap := Control.new()
			tgap.custom_minimum_size = Vector2(UITheme.GAP_XL, 0)
			row.add_child(tgap)
			continue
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


## Touch: Hinweis als antippbarer Knopf (Holz mit Messingrand), Text wie auf den Menüknöpfen.
static func touch_button(text: String, font: int, outline: bool) -> Label:
	var l := _label(text, font, false, outline)
	l.add_theme_stylebox_override("normal", UITheme.frame_box(UITheme.BRASS, UITheme.WOOD, 2, UITheme.R_M, Vector2(12, 4)))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# In einer höheren Zeile (mit Finger 44 Punkte) steht der Text mittig im Knopf.
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Text hinter einem Tastenbild (z. B. „Volk“): bei Touch ein Knopf, sonst ein Label.
static func key_text(kind: String, text: String, font: int, outline: bool) -> Label:
	if ControllerType.eff(kind) == "touch":
		return touch_button(text, font, outline)
	return _label(text, font, false, outline)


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
