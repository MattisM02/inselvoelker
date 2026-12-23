extends Control
## Bauteil-Szene des Stils „Kartentisch“ (DESIGN.md): alle Grundbausteine aus ui_theme.gd, kt_box.gd und kt_art.gd
## auf einem Bild, als Beleg neben entwuerfe/designkonzept2/bauteile.png.
## Aufruf (mit Fenster): godot --path . --resolution 1920x1080 --screen 1 --audio-driver Dummy
##   res://tools/kt_bauteile.tscn -- --out=<ordner> [--size=1280x720] [--name=bauteile]
## Ohne --out bleibt das Fenster offen (zum Ansehen).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const WoodButton = preload("res://scripts/ui/wood_button.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")

const ROLES := [["haupt", "Hauptaktion", "Zug beenden"], ["ja", "Bestätigen", "Annehmen"], ["neutral", "Neutral", "Zurück"], ["nein", "Abbrechen", "Ablehnen"]]
const STATES := [["normal", "Normal"], ["hover", "Maus darüber"], ["focus", "Gewählt"], ["pressed", "Gedrückt"], ["disabled", "Gesperrt"]]
const RES := ["wood", "brick", "wool", "grain", "ore"]

var _out := ""
var _name := "bauteile"
var _size := Vector2i.ZERO


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--name="):
			_name = v
		elif a.begins_with("--size="):
			_size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
	if _size != Vector2i.ZERO:
		get_window().size = _size
	theme = UITheme.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	if _out != "":
		_shoot.call_deferred()


func _draw() -> void:
	UITheme.draw_table(self, size)


func _head(text: String, pos: Vector2) -> void:
	var l := UITheme.label(text, "mark", UITheme.GOLD)
	l.position = pos
	add_child(l)


func _note(text: String, pos: Vector2, width := 0.0) -> Label:
	var l := UITheme.label(text, "note", UITheme.LINEN)
	l.position = pos
	if width > 0.0:
		l.size.x = width
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)
	return l


func _text(text: String, pos: Vector2, kind := "small", color: Color = UITheme.PARCHMENT) -> Label:
	var l := UITheme.label(text, kind, color)
	l.position = pos
	add_child(l)
	return l


## Text auf Pergament: Tusche ohne Schatten.
func _ink(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))


func _panel(box: StyleBox, rect: Rect2) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", box)
	p.position = rect.position
	p.size = rect.size
	add_child(p)
	return p


func _art(tex: Texture2D, pos: Vector2, sz: Vector2, parent: Node = null, mod := Color.WHITE) -> TextureRect:
	var t := KtArt.rect(tex, sz)
	t.position = pos
	t.size = sz
	t.modulate = mod
	(parent if parent != null else self).add_child(t)
	return t


func _build() -> void:
	# --- Knöpfe: vier Rollen, fünf Zustände ---
	_head("Knöpfe · Rollen und Zustände (Lage und Größe immer gleich)", Vector2(29, 17))
	for j in STATES.size():
		_note(STATES[j][1], Vector2(122 + j * 141, 44), 131)
	for i in ROLES.size():
		_text(ROLES[i][1], Vector2(29, 82 + i * 49), "small", UITheme.LINEN)
		for j in STATES.size():
			var b := WoodButton.new()
			b.custom_minimum_size = Vector2(131, 40)
			b.position = Vector2(122 + j * 141, 72 + i * 49)
			b.size = Vector2(131, 40)
			add_child(b)
			b.role = ROLES[i][0]
			b.font_size = UITheme.FS_BODY
			b.setup("k", ROLES[i][2])
			match STATES[j][0]:
				"hover":
					b.hovered = true
				"focus":
					b.focused = true
				"pressed":
					b._down = true
					b._apply_focus(false)
				"disabled":
					b.disabled = true

	# --- Tafeln ---
	_head("Tafeln · bedient dunkel, gelesen hell", Vector2(29, 280))
	var names := [["tafel", "Tafel"], ["still", "Wartend"], ["aktiv", "Am Zug"], ["feld", "Feld"], ["mulde", "Mulde"], ["feldmoos", "Du bekommst"]]
	for i in names.size():
		var r := Rect2(29 + i * 128, 306, 118, 70)
		_panel(UITheme.kt(names[i][0]), r)
		var l := _text(names[i][1], r.position + Vector2(0, 24), "small")
		l.size.x = r.size.x
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel(UITheme.kt("perg"), Rect2(29, 388, 246, 78))
	_ink(_text("Pergament: Protokoll, Diagramme", Vector2(45, 400), "small", UITheme.INK))
	_ink(_text("Nebentext in Sepia", Vector2(45, 424), "small", UITheme.SEPIA))
	_panel(UITheme.kt("pergfeld"), Rect2(285, 388, 118, 78))
	_ink(_text("Feld", Vector2(326, 416), "small", UITheme.INK))
	_panel(UITheme.kt("karte"), Rect2(413, 388, 118, 78))
	_text("Karte", Vector2(451, 416), "small")
	_panel(UITheme.kt("kartewahl"), Rect2(545, 388, 118, 78))
	_text("gewählt", Vector2(575, 416), "small", UITheme.GOLD_LIGHT)
	_panel(UITheme.kt("karteperg"), Rect2(677, 388, 118, 78))
	_ink(_text("Handelskarte", Vector2(692, 416), "small", UITheme.INK))

	# --- Reiter ---
	_head("Reiter mit Schultertasten", Vector2(29, 480))
	var x := 29.0
	var lb := ButtonGlyph.make("xbox", &"lb", 27.0)
	lb.position = Vector2(x, 510)
	add_child(lb)
	x += lb.custom_minimum_size.x + 8
	var tabs := [["Bank", 0], ["An alle", 0], ["Seefahrerbund", 1], ["Handelsliga", 0], ["Bergvolk", 2]]
	var font := UITheme.font_title()
	var widths: Array[float] = []
	var total := 6.0
	for t in tabs:
		var w := font.get_string_size(str(t[0]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24 + (16 if t[1] == 2 else 0)
		widths.append(w)
		total += w
	_panel(UITheme.kt("mulde"), Rect2(x, 505, total, 40))
	var tx := x + 3
	for i in tabs.size():
		if tabs[i][1] == 1:
			_panel(UITheme.kt("reiteran"), Rect2(tx, 508, widths[i], 34))
		var col: Color = [UITheme.LINEN, UITheme.INK_ON_GOLD, Color("#94876c")][tabs[i][1]]
		var off := 12.0
		if tabs[i][1] == 2:
			_art(KtArt.icon("kreuzx", 13, col), Vector2(tx + 10, 518), Vector2(13, 13))
			off = 28.0
		var l := _text(tabs[i][0], Vector2(tx + off, 514), "mark", col)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		tx += widths[i]
	var rb := ButtonGlyph.make("xbox", &"rb", 27.0)
	rb.position = Vector2(x + total + 8, 510)
	add_child(rb)

	# --- Tastenhinweise ---
	_head("Tastenhinweise · Tastatur, Xbox, PlayStation", Vector2(29, 560))
	var rows := [["keyboard", [[&"move", "Aktion wählen"], [&"accept", "Ausführen"], [&"x", "Handeln"], [&"y", "Zugende"], [&"zoom", "Zoom"], [&"start", "Pause"]]],
		["xbox", [[&"leftright", "Aktion wählen"], [&"accept", "Ausführen"], [&"x", "Handeln"], [&"y", "Zugende"], [&"zoom", "Zoom"], [&"back", "Zurück"]]],
		["playstation", [[&"updown", "Mehr, weniger"], [&"accept", "Ausführen"], [&"x", "Handeln"], [&"y", "Zugende"], [&"zoom", "Zoom"], [&"back", "Zurück"]]]]
	for i in rows.size():
		var hb := HBoxContainer.new()
		hb.position = Vector2(29, 586 + i * 37)
		hb.add_theme_constant_override("separation", 8)
		add_child(hb)
		for h in rows[i][1]:
			hb.add_child(ButtonGlyph.make(rows[i][0], h[0], UITheme.KEY_GLYPH))
			var l := UITheme.label(h[1], "small")
			l.add_theme_font_override("font", UITheme.font_bold())
			hb.add_child(l)
			var gap := Control.new()
			gap.custom_minimum_size.x = 14
			hb.add_child(gap)

	# --- rechte Spalte: Rohstoff-Anzeige ---
	_head("Rohstoff-Anzeige", Vector2(821, 17))
	var counts := [2, 2, 0, 4, 1]
	for i in 5:
		var zero: bool = counts[i] == 0
		_art(KtArt.coin(RES[i], 27), Vector2(823 + i * 62, 47), Vector2(27, 27), null, Color(1, 1, 1, 0.45) if zero else Color.WHITE)
		_text(str(counts[i]), Vector2(857 + i * 62, 48), "number", Color("#a09479") if zero else UITheme.GOLD_LIGHT)
	_note("0 ist ausgegraut", Vector2(1128, 52))
	var goods := ["planks", "tiles", "cloth", "bread", "block"]
	for i in 5:
		_art(KtArt.coin(goods[i], 27), Vector2(823 + i * 62, 84), Vector2(27, 27))
		_text(str(i + 1), Vector2(857 + i * 62, 85), "number", UITheme.GOLD_LIGHT)
	_note("Waren sind eckig", Vector2(1128, 89))
	for i in 5:
		_art(KtArt.coin(RES[i], 43), Vector2(823 + i * 52, 122), Vector2(43, 43))
	for i in 5:
		_art(KtArt.coin(goods[i], 43), Vector2(1087 + i * 37, 127), Vector2(32, 32))

	# --- Siegpunkte ---
	_head("Siegpunkte", Vector2(821, 176))
	for s in [[43.0, 823.0, "7"], [29.0, 893.0, "7"], [21.0, 990.0, "2"]]:
		var px: float = s[0]
		_art(KtArt.seal(px), Vector2(s[1], 202 + (43 - px) * 0.5), Vector2(px, px))
		var n := UITheme.label(s[2], "number", UITheme.GOLD_LIGHT)
		n.add_theme_font_size_override("font_size", maxi(12, int(px * 0.52)))
		n.position = Vector2(s[1], 202 + (43 - px) * 0.5 + px * 0.07)
		n.size = Vector2(px, px)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(n)
	_text("/ 10", Vector2(930, 211), "number", UITheme.LINEN)

	# --- Schrift ---
	_head("Schrift", Vector2(821, 262))
	var t := UITheme.title_label("Inselvölker", 46)
	t.position = Vector2(819, 280)
	add_child(t)
	_text("Überschrift Größe", Vector2(821, 338), "heading", UITheme.GOLD_LIGHT)
	_text("Spieler 1 · Seefahrerbund (PC)", Vector2(821, 378), "subhead")
	_text("Fließtext in Alegreya: 1 Holz, 1 Lehm → Straße. Größe 0123", Vector2(821, 408), "body")
	_note("Kartennotiz in Alegreya kursiv, z. B. „Ertrag“", Vector2(821, 434))

	# --- Plakette, Schilde, Ornamente ---
	_head("Plakette, Schilde, Trenner, Kopfornament", Vector2(821, 470))
	_panel(UITheme.kt("plakette"), Rect2(821, 496, 318, 44))
	_art(KtArt.shield("waldlaeufer", 24), Vector2(835, 503), Vector2(24, 29))
	_text("Spieler 1 ist am Zug", Vector2(870, 506), "subhead", UITheme.GOLD_LIGHT)
	_panel(UITheme.kt("plakette"), Rect2(1150, 496, 104, 44))
	_art(KtArt.icon("wuerfel", 19, UITheme.GOLD_LIGHT), Vector2(1160, 508), Vector2(19, 19))
	_text("Zug 12", Vector2(1184, 508), "mark", UITheme.GOLD_LIGHT)
	var ids := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
	for i in 4:
		_art(KtArt.shield(ids[i], 38), Vector2(823 + i * 56, 556), Vector2(38, 46))
		_art(KtArt.shield(ids[i], 19), Vector2(1055 + i * 34, 567), Vector2(19, 23))
	_art(KtArt.head_ornament(173), Vector2(823, 616), Vector2(173, 29))
	_art(KtArt.divider(400), Vector2(823, 656), Vector2(400, 13.33))
	var icons := ["strasse", "siedlung", "stadt", "kaufen", "handel", "spielen", "zurueck", "sanduhr", "karten", "waechter", "info"]
	for i in icons.size():
		_art(KtArt.icon(icons[i], 24, UITheme.GOLD), Vector2(823 + i * 34, 682), Vector2(24, 24))
	_art(KtArt.compass(84, Color(UITheme.GOLD, 0.5)), Vector2(1166, 600), Vector2(84, 84))


func _shoot() -> void:
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_out)
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%dx%d.png" % [_name, img.get_width(), img.get_height()])
	img.save_png(path)
	print("kt_bauteile: ", path)
	preload("res://scripts/ui/static_caches.gd").clear()
	get_tree().quit()
