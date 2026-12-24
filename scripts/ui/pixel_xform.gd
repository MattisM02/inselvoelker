extends RefCounted
## Lage eines Elements, so wie es wirklich gezeichnet wird. Godot rückt jedes Control beim Zeichnen auf ganze
## Einheiten (Projekteinstellung „Snap Controls to Pixels“), get_global_transform_with_canvas() meldet aber die
## ungerundete Lage – bei krummen Positionen (z. B. die Rohstoffleiste, 1,3 Einheiten unter der Tafelkante) bis zu
## eine halbe Einheit daneben. Wer etwas deckungsgleich auf ein gezeichnetes Symbol legen will (fliegende Münze,
## fx.gd), braucht die gezeichnete Lage: Messung 24.12., sonst lag die Münze im Bild der Übergabe sichtbar versetzt.


## Lage von ci auf der Zeichenfläche (wie get_global_transform_with_canvas), mit derselben Rundung je Control, die
## Godot beim Zeichnen anwendet.
static func drawn(ci: CanvasItem) -> Transform2D:
	var x := Transform2D.IDENTITY
	var n: CanvasItem = ci
	while true:
		x = local(n) * x
		var parent := n.get_parent() as CanvasItem
		if parent == null or n.top_level:
			break
		n = parent
	# Alles oberhalb des obersten Elements (Zeichenebene, Fenster-Skalierung) wie von Godot gemeldet.
	return n.get_global_transform_with_canvas() * n.get_transform().affine_inverse() * x


## Lage von ci gegenüber seinem Elternteil, wie gezeichnet.
static func local(ci: CanvasItem) -> Transform2D:
	var t := ci.get_transform()
	if ci is Control and ci.is_inside_tree() and absf(sin((ci as Control).rotation * 4.0)) < 0.00001 and ci.get_viewport().is_snap_controls_to_pixels_enabled():
		t.origin = (t.origin + Vector2(0.5, 0.5)).floor()
	return t


## Kleinste Drehung (Bogenmaß), mit der Godot ein Control nicht mehr auf ganze Einheiten rückt: Eine fliegende Münze,
## die gerade steht, läge sonst bis zu eine halbe Einheit neben ihrem Ziel und spränge beim Gleiten von Einheit zu
## Einheit. Unsichtbar klein (bei 40 Einheiten Durchmesser ein Tausendstel Bildpunkt am Rand).
const FREE := 0.00003
