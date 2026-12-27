extends RefCounted
## Layout-Prüfung eines Bildschirms (ergänzt tools/text_fit.gd, das abgeschnittene Texte findet):
## - Überdeckung: sichtbare Knöpfe, Texte, Wappen, Münzen und Zahlen, die sich gegenseitig überdecken.
## - Mindestgröße: jede Bedienfläche (Button) ist im Bild mindestens MIN_PX hoch und breit.
## - Fokus: Zahl der gewählten Flächen (KtBox mit focus) – der Aufrufer entscheidet, wie viele es sein dürfen.
## - Rahmen: Text, der über die Tafel oder den Knopf ragt, in dem er steht (Meta "frame_ok" = gewollt).
## Nutzung: LayoutAudit.check(get_tree().root) -> Array[String] (eine Zeile je Befund), focus_count(root) -> int.
## Gewollte Überlagerung (z. B. Zahl auf einer Münze, die nicht ihr Kind ist) trägt die Meta "overlap_ok"
## an sich oder einem Vorfahren.

const KtBox = preload("res://scripts/ui/kt_box.gd")
const TextFit = preload("res://tools/text_fit.gd")

## Mindestgröße einer Bedienfläche in Bildpunkten des Fensters (nach Skalierung von UI und Fenster).
const MIN_PX := 22.0
## Ab so viel gemeinsamer Fläche (in Bildpunkten je Richtung) zählt eine Überdeckung.
const OVERLAP_PX := 3.0
## Selbst gezeichnete Flächen (Wappen, Münzen, Zahlenchips) gelten bis zu dieser Größe als Inhalt, größere als
## Hintergrund.
const ICON_MAX := 200.0
## So weit (in Bildpunkten der Oberfläche) darf die Zeilenhöhe eines Textes seinen Rahmen berühren.
const FRAME_SLACK := 1.0

static var _draws := {}


## Alle Befunde: Überdeckungen und zu kleine Bedienflächen.
static func check(root: Node) -> Array[String]:
	var out: Array[String] = []
	var items: Array = []
	_collect(root, root.get_viewport().get_visible_rect(), 1.0, items)
	_overlaps(items, out, root.get_viewport().get_visible_rect())
	_frames(items, out)
	for it in items:
		if it.kind == "button" and not it.tiny_ok:
			var px: Vector2 = it.rect.size * it.scale
			if minf(px.x, px.y) < MIN_PX - 0.01:
				out.append("%s: Knopf zu klein (%d×%d px, mindestens %d) – „%s“" % [it.path, px.x, px.y, MIN_PX, it.text])
	return out


## Zahl der sichtbaren gewählten Flächen (Fokus des Spielers).
static func focus_count(root: Node) -> int:
	return focus_names(root).size()


## Gewählte Flächen, die man sieht: Liegt eine davon in einer späteren bildschirmfüllenden Überblendung (Pause,
## Siegtafel), zählen die darunter nicht.
static func focus_names(root: Node) -> Array[String]:
	var nodes: Array = []
	_focus(root, [0], [], nodes)
	var view := root.get_viewport().get_visible_rect()
	var out: Array[String] = []
	for i in nodes.size():
		var hidden := false
		for j in range(i + 1, nodes.size()):
			if _layer(nodes[j]) / 100000 >= _layer(nodes[i]) / 100000 and _in_overlay(nodes[j], nodes[i], view):
				hidden = true
				break
		if not hidden:
			out.append(TextFit._path(nodes[i]))
	return out


static func _focus(n: Node, count: Array, names: Array = [], nodes: Array = []) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is Control and _alpha(n as Control) > 0.05 and (n as Control).size.x >= 1.0:
		var c := n as Control
		for key in [&"normal", &"panel"]:
			if c.has_theme_stylebox_override(key):
				var sb := c.get_theme_stylebox(key)
				if sb is KtBox and (sb as KtBox).focus:
					count[0] += 1
					names.append(TextFit._path(c))
					nodes.append(c)
					break
	for ch in n.get_children():
		_focus(ch, count, names, nodes)


static func _alpha(c: CanvasItem) -> float:
	var a := 1.0
	var n: Node = c
	while n is CanvasItem:
		a *= (n as CanvasItem).modulate.a * (n as CanvasItem).self_modulate.a if n == c else (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a


static func _collect(n: Node, view: Rect2, alpha: float, out: Array) -> void:
	if n is CanvasItem:
		var ci := n as CanvasItem
		if not ci.visible:
			return
		alpha *= ci.modulate.a
		if alpha < 0.05:
			return
	if n is Window and n != n.get_tree().root:
		return
	if n is Control:
		var it := _item(n as Control, view, alpha)
		if not it.is_empty():
			out.append(it)
	for ch in n.get_children():
		_collect(ch, view, alpha, out)


## Beschreibung eines prüfbaren Elements oder {}.
static func _item(c: Control, view: Rect2, alpha: float) -> Dictionary:
	if c.size.x < 1.0 or c.size.y < 1.0 or alpha * c.self_modulate.a < 0.05:
		return {}
	var kind := ""
	var text := ""
	if c is BaseButton:
		kind = "button"
		if c is Button:
			text = (c as Button).text
	elif c is Label:
		text = (c as Label).text
		kind = "text" if text.strip_edges() != "" else ""
	elif c is RichTextLabel:
		text = (c as RichTextLabel).get_parsed_text()
		kind = "text" if text.strip_edges() != "" else ""
	elif c is TextureRect:
		if (c as TextureRect).texture != null and c.size.x <= ICON_MAX and c.size.y <= ICON_MAX:
			kind = "icon"
	elif c.get_script() != null and c.size.x <= ICON_MAX and c.size.y <= ICON_MAX and _draws_self(c.get_script()):
		kind = "icon"
	if kind == "":
		return {}
	var xf := c.get_global_transform_with_canvas()
	var rect := Rect2(xf.origin, c.size * xf.get_scale())
	if kind == "text":
		rect = _text_rect(c, rect, xf.get_scale())
	# In einer Bildlaufliste zählt nur der sichtbare Teil.
	var a := c.get_parent()
	while a is Control:
		if (a as Control).clip_contents:
			var axf := (a as Control).get_global_transform_with_canvas()
			var ar := Rect2(axf.origin, (a as Control).size * axf.get_scale())
			if not rect.intersects(ar):
				return {}
			rect = rect.intersection(ar)
		a = a.get_parent()
	if not rect.intersects(view):
		return {}
	var root_scale: float = c.get_viewport().get_final_transform().get_scale().x if c.get_viewport() else 1.0
	return {"node": c, "kind": kind, "rect": rect, "scale": root_scale, "text": TextFit._short(text),
		"layer": _layer(c), "path": TextFit._path(c), "ok": _flag(c, "overlap_ok"), "tiny_ok": _flag(c, "tiny_ok")}


## Fläche, die der Text wirklich bedeckt (Labels sind oft breiter als ihr Text).
static func _text_rect(c: Control, box: Rect2, sc: Vector2) -> Rect2:
	if not c is Label:
		return box
	var l := c as Label
	var font: Font = l.get_theme_font(&"font")
	var fs: int = l.get_theme_font_size(&"font_size")
	if font == null:
		return box
	var w := 0.0
	var lines := 1
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var parts := l.text.split("\n")
		lines = parts.size()
		for line in parts:
			var shown := String(TranslationServer.translate(line)) if l.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else line
			w = maxf(w, font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		w = minf(w, l.size.x)
	else:
		w = l.size.x
		lines = maxi(1, l.get_visible_line_count())
	var h := minf(l.size.y, lines * l.get_line_height())
	# Eigenes Schild: Der Text beginnt erst nach dessen Rand.
	var sb := l.get_theme_stylebox(&"normal")
	var x := sb.get_margin(SIDE_LEFT)
	match l.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x = (l.size.x - w + x - sb.get_margin(SIDE_RIGHT)) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x = l.size.x - w - sb.get_margin(SIDE_RIGHT)
	var y := 0.0
	match l.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			y = (l.size.y - h) * 0.5
		VERTICAL_ALIGNMENT_BOTTOM:
			y = l.size.y - h
	return Rect2(box.position + Vector2(x, y) * sc, Vector2(w, h) * sc)


static func _overlaps(items: Array, out: Array[String], view: Rect2) -> void:
	var seen := {}
	for i in items.size():
		var a: Dictionary = items[i]
		if a.ok:
			continue
		for j in range(i + 1, items.size()):
			var b: Dictionary = items[j]
			if b.ok or a.layer != b.layer:
				continue
			var ra: Rect2 = a.rect
			var rb: Rect2 = b.rect
			if not ra.intersects(rb):
				continue
			var r := ra.intersection(rb)
			if r.size.x < OVERLAP_PX or r.size.y < OVERLAP_PX:
				continue
			var na: Node = a.node
			var nb: Node = b.node
			# Inhalt eines Knopfs oder Bilds (Kind) ist gewollt; zwei Symbole übereinander ebenfalls nicht prüfen.
			if na.is_ancestor_of(nb) or nb.is_ancestor_of(na):
				continue
			if a.kind == "icon" and b.kind == "icon":
				continue
			# Text auf einem Bild/Knopf, der in dessen Rahmen liegt und mit ihm in einem gemeinsamen Eltern-Knopf
			# steckt, ist Beschriftung.
			if _same_widget(na, nb):
				continue
			# Zahl oder Text auf einem Bild im selben kleinen Behälter (Plakette, Münze mit Zahl) ist ein Bauteil.
			if (a.kind == "icon") != (b.kind == "icon") and na.get_parent() == nb.get_parent() \
					and _small(na.get_parent()):
				continue
			# Das spätere liegt in einer bildschirmfüllenden Überblendung (Siegtafel, Zugwechsel, Pause):
			# das frühere ist verdeckt, nicht überdeckt.
			if _in_overlay(nb, na, view):
				continue
			# Ein späterer Text mit eigenem Schild (Hintergrund) liegt bewusst über dem früheren, z. B. „kein Platz“
			# über der Kostenreihe: verdeckt, nicht überdeckt.
			if nb is Label and (nb as Label).has_theme_stylebox_override(&"normal"):
				continue
			var key := "%s|%s" % [a.path, b.path]
			if seen.has(key):
				continue
			seen[key] = true
			out.append("Überdeckung %s „%s“ und %s „%s“ (%d×%d px)" % [a.path, a.text, b.path, b.text, r.size.x, r.size.y])


## Text ragt über den Rahmen, in dem er steht: Die Fläche des Textes muss ganz in der nächsten Tafel (PanelContainer,
## Panel, Knopf mit eigener Fläche) über ihm liegen, auch wenn diese nicht abschneidet.
static func _frames(items: Array, out: Array[String]) -> void:
	for it in items:
		if it.kind != "text" or _flag(it.node, "frame_ok"):
			continue
		var f := _frame_of(it.node)
		if f == null:
			continue
		var xf := f.get_global_transform_with_canvas()
		var fr := Rect2(xf.origin, f.size * xf.get_scale())
		# Kartentisch-Tafeln haben eine zweite Linie innen: Auch sie bleibt frei.
		var sb := f.get_theme_stylebox(&"panel" if f is PanelContainer or f is Panel else &"normal")
		var inner := 0.0
		if sb is KtBox and minf(f.size.x, f.size.y) > (sb.inner_gap + sb.corner) * 2.0 + 2.0:
			inner = float(sb.inner_gap) * xf.get_scale().y
		# Oben und unten zählt die Schrift, nicht die Luft der Zeile (rund ein Sechstel ihrer Höhe).
		var air := minf(it.rect.size.y / 6.0, 8.0 * xf.get_scale().y)
		if not fr.grow(FRAME_SLACK - inner).encloses(it.rect.grow_individual(0.0, -air, 0.0, -air)):
			out.append("%s: Text ragt über den Rahmen %s (%s in %s) – „%s“" % [it.path, f.name, it.rect, fr, it.text])


## Nächste Tafel über einem Text (sich selbst eingeschlossen, wenn das Label ein eigenes Schild hat) oder null.
static func _frame_of(n: Control) -> Control:
	var p: Node = n
	while p is Control:
		var c := p as Control
		for key in [&"panel", &"normal"]:
			if (key == &"panel" and (c is PanelContainer or c is Panel)) or (key == &"normal" and (c is Button or (c is Label and c.has_theme_stylebox_override(key)))):
				var sb := c.get_theme_stylebox(key)
				if sb != null and not sb is StyleBoxEmpty and not (c is Button and (c as Button).flat):
					return c
		if c is ScrollContainer:
			return null
		p = p.get_parent()
	return null


static func _small(n: Node) -> bool:
	return n is Control and (n as Control).size.x <= ICON_MAX and (n as Control).size.y <= ICON_MAX


## Liegt later unterhalb des gemeinsamen Vorfahren mit earlier in einer Fläche, die fast das ganze Bild bedeckt?
static func _in_overlay(later: Node, earlier: Node, view: Rect2) -> bool:
	var p := later.get_parent()
	while p != null and not p.is_ancestor_of(earlier):
		if p is Control:
			var c := p as Control
			var xf := c.get_global_transform_with_canvas()
			var r := Rect2(xf.origin, c.size * xf.get_scale()).intersection(view)
			if r.get_area() >= 0.85 * view.get_area():
				return true
		p = p.get_parent()
	return false


## Gehören beide zu demselben Knopf (gemeinsamer Vorfahr ist ein Button)?
static func _same_widget(a: Node, b: Node) -> bool:
	var p := a.get_parent()
	while p != null and p is Control:
		if p is BaseButton:
			return p.is_ancestor_of(b)
		p = p.get_parent()
	return false


static func _flag(c: Node, meta: StringName) -> bool:
	var n := c
	while n != null:
		if n.has_meta(meta):
			return true
		n = n.get_parent()
	return false


static func _layer(c: Node) -> int:
	var n := c.get_parent()
	while n != null:
		if n is CanvasLayer:
			return (n as CanvasLayer).layer * 100000 + n.get_instance_id() % 100000
		n = n.get_parent()
	return 0


static func _draws_self(s: Script) -> bool:
	if _draws.has(s):
		return _draws[s]
	var yes := false
	var cur := s
	while cur != null and not yes:
		for m in cur.get_script_method_list():
			if m.name == "_draw":
				yes = true
				break
		cur = cur.get_base_script()
	_draws[s] = yes
	return yes
