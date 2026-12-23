extends RefCounted
## Sucht sichtbare Texte, die abgeschnitten werden oder aus dem Bild bzw. ihrer Tafel ragen.
## Nutzung: TextFit.check(get_tree().root) -> Array[String] mit einer Zeile je Befund.
## Prüft Label, Button und RichTextLabel; selbst gezeichnete Texte (draw_string) sieht es nicht.
## Gewollt gekürzte Labels (feste Breite mit „…“) tragen die Meta "trim_ok" und gelten nicht als abgeschnitten.

const SLACK := 1.5
const I18n = preload("res://scripts/core/i18n.gd")
static var _UMLAUT := RegEx.create_from_string("[äöüßÄÖÜ]")
## Auch deutschen Text bei englischer Sprache melden (Bildwerkzeuge mit --lang=en schalten das ein).
static var german_check := false


static func check(root: Node) -> Array[String]:
	var out: Array[String] = []
	var view: Rect2 = root.get_viewport().get_visible_rect()
	_walk(root, view, out)
	return out


static func _walk(n: Node, view: Rect2, out: Array[String]) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is Control:
		var c := n as Control
		var msg := _problem(c, view)
		if msg != "":
			out.append("%s: %s" % [_path(c), msg])
	for ch in n.get_children():
		_walk(ch, view, out)


static func _problem(c: Control, view: Rect2) -> String:
	var text := ""
	if c is Label:
		text = (c as Label).text
	elif c is Button:
		text = (c as Button).text
	elif c is RichTextLabel:
		text = (c as RichTextLabel).get_parsed_text()
	if text.strip_edges() == "" or c.modulate.a < 0.05 or c.size.x < 1.0:
		return ""
	var german := _german(c, text)
	if german != "":
		return german
	var r := c.get_global_rect()
	# In einer Bildlaufliste zählt nur der sichtbare Teil (der Rest ist weggescrollt, nicht abgeschnitten).
	var vis := r
	var a := c.get_parent()
	while a is Control:
		if (a as Control).clip_contents and a is ScrollContainer:
			var ar := (a as Control).get_global_rect()
			if not vis.intersects(ar):
				return ""
			vis = vis.intersection(ar)
		a = a.get_parent()
	# Teilweise außerhalb des Bilds (ganz außerhalb = gewollt ausgeblendet, z. B. eingeschobene Tafel).
	if vis.intersects(view) and not view.grow(SLACK).encloses(vis):
		return "ragt aus dem Bild %s, Bild %s – „%s“" % [r, view.size, _short(text)]
	# Abgeschnitten innerhalb des eigenen Felds.
	var font: Font = c.get_theme_font(&"font") if not c is RichTextLabel else c.get_theme_font(&"normal_font")
	var fs: int = c.get_theme_font_size(&"font_size") if not c is RichTextLabel else c.get_theme_font_size(&"normal_font_size")
	if c is Label:
		var l := c as Label
		if l.has_meta("trim_ok"):
			pass
		elif l.autowrap_mode == TextServer.AUTOWRAP_OFF and (l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
			var w := 0.0
			for line in l.text.split("\n"):
				w = maxf(w, font.get_string_size(String(TranslationServer.translate(line)) if l.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			if w > l.size.x + SLACK:
				return "abgeschnitten (%d > %d px) – „%s“" % [w, l.size.x, _short(text)]
		elif l.autowrap_mode != TextServer.AUTOWRAP_OFF and l.get_line_count() > l.get_visible_line_count() and l.max_lines_visible < 0:
			return "Zeilen abgeschnitten (%d von %d sichtbar) – „%s“" % [l.get_visible_line_count(), l.get_line_count(), _short(text)]
	elif c is Button:
		var b := c as Button
		if b.clip_text or b.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
			var w := font.get_string_size(String(TranslationServer.translate(b.text)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var room := b.size.x - b.get_theme_stylebox(&"normal").get_minimum_size().x
			if b.icon != null and not b.expand_icon:
				room -= b.icon.get_width() + b.get_theme_constant(&"h_separation")
			if w > room + SLACK:
				return "Knopftext abgeschnitten (%d > %d px) – „%s“" % [w, room, _short(text)]
	elif c is RichTextLabel:
		var t := c as RichTextLabel
		if not t.fit_content and not t.scroll_active and t.get_content_height() > t.size.y + SLACK:
			return "Text unten abgeschnitten (%d > %d px) – „%s“" % [t.get_content_height(), t.size.y, _short(text)]
	# Ragt aus einer Tafel, die abschneidet.
	var p := c.get_parent()
	while p != null and p is Control:
		var pc := p as Control
		if pc.clip_contents:
			var pr := pc.get_global_rect()
			if r.intersects(pr) and not pr.grow(SLACK).encloses(r) and not pc is ScrollContainer:
				return "ragt aus %s (%s in %s) – „%s“" % [pc.name, r, pr, _short(text)]
			break
		p = p.get_parent()
	return ""


## Englisch eingestellt, aber deutscher Text zu sehen (Umlaut oder ein deutscher Tabellenschlüssel).
static func _german(c: Control, text: String) -> String:
	if not german_check or TranslationServer.get_locale().substr(0, 2) != "en":
		return ""
	var shown := text
	if c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED and not c is RichTextLabel:
		shown = String(TranslationServer.translate(text))
		if shown == text and "\n" in text:
			shown = "\n".join(Array(text.split("\n")).map(func(line): return String(TranslationServer.translate(line))))
	for line in shown.split("\n"):
		var s := line.strip_edges()
		if s == "":
			continue
		var en := I18n.english(s)
		if _UMLAUT.search(s) != null or (en != "" and en != s):
			return "deutsch – „%s“" % _short(s)
	return ""


static func _short(t: String) -> String:
	t = t.replace("\n", " ⏎ ")
	return t if t.length() <= 60 else t.substr(0, 57) + "…"


static func _path(c: Control) -> String:
	var parts: Array[String] = []
	var n: Node = c
	while n != null and parts.size() < 4:
		parts.push_front(str(n.name))
		n = n.get_parent()
	return "/".join(parts)
