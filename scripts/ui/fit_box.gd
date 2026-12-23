extends Container
## Hülle für eine Tafel, die größer sein kann als der freie Platz (z. B. bei UI-Größe 125 % = 1024×576):
## Die Tafel behält ihre Mindestgröße und wird nur dann als Ganzes verkleinert, wenn sie nicht in
## max_size passt. Nach außen meldet die Hülle höchstens max_size, damit Eltern-Container nicht über
## den Bildrand wachsen. Anlegen über UITheme.fit_box(tafel, max_size).

## Größter Platz für die Tafel (Bildpunkte im Canvas); <= 0 in einer Richtung = unbegrenzt.
var max_size := Vector2.ZERO:
	set(v):
		max_size = v
		update_minimum_size()
		queue_sort()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Faktor, mit dem die Tafel gezeichnet wird (1 = volle Größe).
func factor() -> float:
	var c := _child()
	if c == null:
		return 1.0
	var need := c.get_combined_minimum_size()
	var f := 1.0
	if max_size.x > 0.0 and need.x > max_size.x:
		f = minf(f, max_size.x / need.x)
	if max_size.y > 0.0 and need.y > max_size.y:
		f = minf(f, max_size.y / need.y)
	return f


func _get_minimum_size() -> Vector2:
	var c := _child()
	if c == null:
		return Vector2.ZERO
	return c.get_combined_minimum_size() * factor()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		var c := _child()
		if c == null:
			return
		var f := factor()
		var need := c.get_combined_minimum_size()
		# Volle Breite der Hülle nutzen, wenn nicht verkleinert werden muss (z. B. SIZE_FILL-Tafeln).
		var inner := size / f if f < 1.0 else size
		c.pivot_offset = Vector2.ZERO
		c.scale = Vector2(f, f)
		fit_child_in_rect(c, Rect2(Vector2.ZERO, inner.max(need)))
		c.scale = Vector2(f, f)


func _child() -> Control:
	for ch in get_children():
		if ch is Control and not (ch as Control).top_level:
			return ch
	return null
