extends Control
## Feldwahl im Testmodus Archipel: kleine Marke je eigenem Feld mit seinen Bauplätzen (gefüllt = belegt,
## Ring = frei). Felder, auf denen der gewählte Bau gerade nicht geht, sind blass.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

const DOT := 4.0
const STEP := 12.0

## Liefert zur Weltposition den Bildpunkt (a_screen.gd).
var to_px := Callable()
## [{pos: Vector3, used: int, total: int, blocked: bool}]
var items: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_items(list: Array) -> void:
	items = list
	visible = not list.is_empty()
	queue_redraw()


func _process(_delta: float) -> void:
	# Die Kamera folgt der Auswahl: die Marken wandern mit.
	if visible and not items.is_empty():
		queue_redraw()


func _draw() -> void:
	if not to_px.is_valid():
		return
	for it in items:
		var at: Vector2 = to_px.call(it.pos)
		var total := int(it.total)
		var w := total * STEP + 8.0
		var a := 0.5 if bool(it.blocked) else 1.0
		# Kleine Plakette wie im Kit: Mulde mit feiner Linie, belegte Plätze als Goldlicht-Punkte.
		var box := UITheme.panel_style(Color(UITheme.HOLLOW, 0.85 * a), Color(UITheme.BRASS, a), UITheme.BORDER, UITheme.R_XS)
		box.shadow_size = 0
		draw_style_box(box, Rect2(at - Vector2(w * 0.5, 8), Vector2(w, 16)))
		for i in total:
			var c := at + Vector2((i - (total - 1) * 0.5) * STEP, 0)
			if i < int(it.used):
				draw_circle(c, DOT, Color(UITheme.GOLD_LIGHT, a), true, -1.0, true)
			else:
				draw_arc(c, DOT - 0.5, 0, TAU, 16, Color(UITheme.PARCHMENT, a), 1.4, true)
