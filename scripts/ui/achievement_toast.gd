extends CanvasLayer
## Kurze Meldung „Erfolg freigeschaltet“ (Symbol, Name) oben in der Mitte unter dem Hinweisband, mehrere
## nacheinander. Liegt über Spiel und Anleitung (main.gd) und nimmt keine Eingaben an. Bewegt sich nicht,
## blendet nur ein und aus.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Achievements = preload("res://scripts/platform/achievements.gd")

const SIZE := Vector2(380, 76)
const TOP := 52.0
const FADE := 0.25
const SHOW_SECONDS := 3.2

## Liefert true, solange nichts erscheinen soll (die offene Siegtafel nennt die neuen Erfolge selbst).
var muted := Callable()
var queue: Array = []
## Gerade gezeigter Erfolg ("" = keiner).
var current := ""
var _panel: PanelContainer
var _icon: TextureRect
var _name: Label
var _tween: Tween


func _ready() -> void:
	layer = 90
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.theme = UITheme.make_theme()
	_panel.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.GOLD, UITheme.WOOD, 3, 12, Vector2(14, 8)))
	_panel.draw.connect(func(): UITheme.draw_corner_studs(_panel, Rect2(Vector2.ZERO, _panel.size)))
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_left = -SIZE.x * 0.5
	_panel.offset_right = SIZE.x * 0.5
	_panel.offset_top = TOP
	_panel.offset_bottom = TOP + SIZE.y
	_panel.visible = false
	add_child(_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_panel.add_child(h)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.custom_minimum_size = Vector2(54, 54)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_icon)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", -2)
	h.add_child(v)
	v.add_child(UITheme.label("Erfolg freigeschaltet", "small", UITheme.PARCHMENT_DIM))
	_name = UITheme.label("", "bold", UITheme.GOLD)
	v.add_child(_name)
	UITheme.fit_text(_name, UITheme.FS_SUBHEAD, 16)


func push(id: String) -> void:
	if not Achievements.info(id).is_empty():
		queue.append(id)


func _process(_delta: float) -> void:
	if muted.is_valid() and muted.call():
		queue.clear()
		if current != "":
			_tween.kill()
			_done()
		return
	if current == "" and not queue.is_empty():
		_show(queue.pop_front())


func _show(id: String) -> void:
	current = id
	_icon.texture = Achievements.icon(id)
	UITheme.set_fit_text(_name, Achievements.info(id)[1])
	_panel.modulate.a = 0.0
	_panel.visible = true
	Audio.play("bonus", -8.0)
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, FADE)
	_tween.tween_interval(SHOW_SECONDS)
	_tween.tween_property(_panel, "modulate:a", 0.0, FADE)
	_tween.tween_callback(_done)


func _done() -> void:
	current = ""
	_panel.visible = false
