extends RefCounted
## Druck-Rückmeldung für Listenzeilen und Leistenknöpfe: im selben Bild kurz dunkler, dann wieder hell
## (nur modulate, Lage und Größe bleiben: feste Knöpfe, docs/stil.md). Für Tastatur, Controller und Maus gleich.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

const SHADE := UITheme.PRESS_SHADE
const BACK_TIME := UITheme.T_FAST


## Lässt c kurz gedrückt aussehen. Mehrere Drücke hintereinander gehen immer von der Grundfarbe aus.
static func flash(c: CanvasItem) -> void:
	if c == null or not is_instance_valid(c) or not c.is_inside_tree() or c.is_queued_for_deletion():
		return
	var base: Color = c.get_meta("press_base", c.modulate)
	c.set_meta("press_base", base)
	# get_meta mit Vorgabe null meldet bei fehlendem Schlüssel trotzdem einen Fehler, darum erst fragen.
	var old: Tween = c.get_meta("press_tween") if c.has_meta("press_tween") else null
	if old != null and old.is_valid():
		old.kill()
	c.modulate = base * SHADE
	var tw := c.create_tween()
	tw.tween_property(c, "modulate", base, BACK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if is_instance_valid(c):
			c.remove_meta("press_base")
			c.remove_meta("press_tween"))
	c.set_meta("press_tween", tw)


## Zeile index eines Containers, dessen Zeilen neu aufgebaut werden können: gilt der aktuellen (nicht zum
## Löschen vorgemerkten) Generation. Nach einem Neuaufbau im selben Bild aufrufen.
static func row(container: Control, index: int) -> void:
	if container == null or not is_instance_valid(container) or index < 0:
		return
	var live: Array = []
	for ch in container.get_children():
		if ch is CanvasItem and not ch.is_queued_for_deletion():
			live.append(ch)
	if index < live.size():
		flash(live[index])
