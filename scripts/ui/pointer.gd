extends RefCounted
## Maus-Hilfen für die Listen und Leisten (Zeilen werden bei jeder Änderung neu aufgebaut).


## Liegt pos (Viewport-Koordinaten) auf dem sichtbaren Control?
static func over(c: Control, pos: Vector2) -> bool:
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
		return false
	return (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).has_point(pos)


## Wie over, mit Finger aber mindestens so groß wie die Fingerfläche (44 Punkte um die Mitte, unsichtbar): für kleine
## Ziele auf einer Fläche, die selbst einen Klick annimmt (dort greift die Fingerkuppe des InputRouters nicht).
static func over_target(c: Control, pos: Vector2) -> bool:
	if over(c, pos):
		return true
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree() or not c.is_inside_tree():
		return false
	var router := c.get_tree().root.get_node_or_null("InputRouter")
	if router == null or not bool(router.touch_pointer):
		return false
	var px: float = load("res://scripts/ui/touch_scale.gd").pitch_px(c.get_tree().root)
	var r := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	var grow := (Vector2(px, px) - r.size).max(Vector2.ZERO) * 0.5
	return r.grow_individual(grow.x, grow.y, grow.x, grow.y).has_point(pos)


## Index des Kind-Controls unter pos, -1 = keins. Neu aufgebaute Zeilen sind erst im nächsten Frame
## angeordnet: bis dahin gilt die älteste noch vorhandene (angezeigte) Generation, auch nach mehreren
## Neuaufbauten im selben Frame. Alle Generationen haben gleich viele Zeilen.
static func index_at(container: Control, pos: Vector2) -> int:
	if container == null or not container.is_visible_in_tree():
		return -1
	var all: Array = []
	var live := 0
	for c in container.get_children():
		if c is Control:
			all.append(c)
			if not c.is_queued_for_deletion():
				live += 1
	var rows := all.slice(0, live) if live > 0 and all.size() % live == 0 else all.slice(all.size() - live)
	for i in rows.size():
		if over(rows[i], pos):
			return i
	return -1


## Wie index_at, aber für eine Reihe nebeneinander: die waagrecht nächste Zelle (Lücken zählen zur näheren).
## -1, wenn pos nicht auf der Höhe der Reihe liegt.
static func nearest_in_row(container: Control, pos: Vector2) -> int:
	if container == null or not container.is_visible_in_tree():
		return -1
	if not container.get_global_rect().has_point(pos):
		return -1
	var all: Array = []
	var live := 0
	for c in container.get_children():
		if c is Control:
			all.append(c)
			if not c.is_queued_for_deletion():
				live += 1
	var rows := all.slice(0, live) if live > 0 and all.size() % live == 0 else all.slice(all.size() - live)
	var best := -1
	var dist := INF
	for i in rows.size():
		var r: Rect2 = (rows[i] as Control).get_global_rect()
		var d := absf(pos.x - clampf(pos.x, r.position.x, r.end.x))
		if d < dist:
			dist = d
			best = i
	return best


## Zeile „Name … ⯇ Wert ⯈“ (Optionen, Testpartie): Klick auf die linke Hälfte des Werts heißt „links“
## (verringern), sonst „accept“ (wie A: erhöhen, umschalten, auslösen).
## Finger: Der Wert (mit Pfeilen) trifft über die ganze Zeilenhöhe, nicht nur über seinen Text (Zeilen sind mit
## Finger 44 Punkte hoch, der Wert darin kleiner). Mit Maus nie.
static func _over_column(val: Control, row: Control, pos: Vector2) -> bool:
	if not row.is_inside_tree():
		return false
	var router := row.get_tree().root.get_node_or_null("InputRouter")
	if router == null or not bool(router.touch_pointer):
		return false
	var v := val.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, val.size)
	var r := row.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, row.size)
	return pos.x >= v.position.x and pos.x <= v.end.x and pos.y >= r.position.y and pos.y <= r.end.y


static func value_row_cmd(row: Control, pos: Vector2) -> StringName:
	if row == null or row.get_child_count() == 0:
		return &"accept"
	# Zeile > Inhalt (HBox), ggf. in einem festen Platzhalter (UITheme.fixed_slot) > [Name, Wert].
	var line: Node = row.get_child(0)
	if not (line is HBoxContainer) and line.get_child_count() > 0:
		line = line.get_child(0)
	if line.get_child_count() < 2:
		return &"accept"
	var val: Control = line.get_child(1)
	# Wert mit Pfeilen in festem Feld (ValueCell) oder schlichter Text.
	var has_value: bool = val.get_meta("value_arrows", false) or (val is Label and val.text != "")
	if not has_value or not (over(val, pos) or _over_column(val, row, pos)):
		return &"accept"
	var mid := val.get_global_transform_with_canvas() * Vector2(val.size.x * 0.5, 0)
	return &"left" if pos.x < mid.x else &"accept"
