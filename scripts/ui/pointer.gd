extends RefCounted
## Maus-Hilfen für die Listen und Leisten (Zeilen werden bei jeder Änderung neu aufgebaut).


## Liegt pos (Viewport-Koordinaten) auf dem sichtbaren Control?
static func over(c: Control, pos: Vector2) -> bool:
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
		return false
	return (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).has_point(pos)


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


## Zeile „Name … ⯇ Wert ⯈“ (Optionen, Testpartie): Klick auf die linke Hälfte des Werts heißt „links“
## (verringern), sonst „accept“ (wie A: erhöhen, umschalten, auslösen).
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
	if not has_value or not over(val, pos):
		return &"accept"
	var mid := val.get_global_transform_with_canvas() * Vector2(val.size.x * 0.5, 0)
	return &"left" if pos.x < mid.x else &"accept"
