extends RefCounted
## Maus-Hilfen für die Listen und Leisten (Zeilen werden bei jeder Änderung neu aufgebaut).


## Liegt pos (Viewport-Koordinaten) auf dem sichtbaren Control?
static func over(c: Control, pos: Vector2) -> bool:
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
		return false
	return (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).has_point(pos)


## Index des Kind-Controls unter pos, -1 = keins. Gerade neu aufgebaute Zeilen sind erst im nächsten Frame
## angeordnet: bis dahin gelten die alten (zum Löschen vorgemerkten) Zeilen an derselben Stelle.
static func index_at(container: Control, pos: Vector2) -> int:
	if container == null or not container.is_visible_in_tree():
		return -1
	var live: Array = []
	var old: Array = []
	for c in container.get_children():
		if c is Control:
			(old if c.is_queued_for_deletion() else live).append(c)
	var rows := old if not old.is_empty() and old.size() == live.size() else live
	for i in rows.size():
		if over(rows[i], pos):
			return i
	return -1


## Zeile „Name … ⯇ Wert ⯈“ (Optionen, Testpartie): Klick auf die linke Hälfte des Werts heißt „links“
## (verringern), sonst „accept“ (wie A: erhöhen, umschalten, auslösen).
static func value_row_cmd(row: Control, pos: Vector2) -> StringName:
	if row == null or row.get_child_count() == 0 or row.get_child(0).get_child_count() < 2:
		return &"accept"
	var val: Control = row.get_child(0).get_child(1)
	if not (val is Label) or val.text == "" or not over(val, pos):
		return &"accept"
	var mid := val.get_global_transform_with_canvas() * Vector2(val.size.x * 0.5, 0)
	return &"left" if pos.x < mid.x else &"accept"
