extends PanelContainer
## Klau-Minispiel bei einer 7 (K-05): Die Karten des Gegners liegen verdeckt aufgefächert vor dem Dieb.
## Links/Rechts (oder Maus) hebt eine Karte an, A zieht sie: Sie gleitet aus dem Fächer nach oben und
## verschwindet, dann kommt picked(index). Welche Karte es ist, entscheidet danach der Zufall der Spiellogik
## (verdeckt ist jede Karte gleich wahrscheinlich), deshalb verrät der Fächer nichts, auch nicht online.
## B (wenn back_allowed): zurück zur Wahl des Gegners. Bedienung über handle(cmd) und hover(pos).

signal picked(index: int)
signal cancelled

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")

const STAGE := Vector2(600, 250)
const CARD := Vector2(96, 134)
const PULL_SECONDS := 0.55

var kind := "generic"
var back_allowed := false
var _n := 0
var _color := UITheme.BRASS
var _index := 0
## 0 = Fächer offen; > 0 = gezogene Karte gleitet heraus (Anteil 0..1).
var _pull := 0.0
var _pulling := false
var _stage: Control
var _keys: HBoxContainer
var _head: HBoxContainer


func _init() -> void:
	custom_minimum_size = Vector2(STAGE.x + 40, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_head = HBoxContainer.new()
	_head.alignment = BoxContainer.ALIGNMENT_CENTER
	_head.add_theme_constant_override("separation", 10)
	box.add_child(UITheme.fixed_slot(_head, 48))
	_stage = Control.new()
	_stage.name = &"Faecher"
	_stage.custom_minimum_size = STAGE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage.draw.connect(_draw_stage)
	box.add_child(_stage)
	_keys = HBoxContainer.new()
	_keys.name = "Tasten"
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_keys.add_theme_constant_override("separation", 6)
	box.add_child(UITheme.fixed_slot(_keys, 30))


## Gegner (Volk, Farbe, Name) und Zahl seiner Karten; die Mitte ist zuerst angehoben.
func setup(people: String, col: Color, who: String, cards: int) -> void:
	_n = maxi(cards, 1)
	_color = col
	_index = _n / 2
	for c in _head.get_children():
		c.queue_free()
	_head.add_child(Medallion.make(people, col, 40))
	var l := UITheme.label(who, "subhead", UITheme.GOLD)
	l.add_theme_font_override("font", UITheme.font_title())
	_head.add_child(l)
	KeyHints.fill(_keys, kind, "Links/Rechts: Karte wählen · A: ziehen · B: zurück" if back_allowed else "Links/Rechts: Karte wählen · A: ziehen", 24.0, UITheme.FS_SMALL + 1)
	_stage.queue_redraw()


func index() -> int:
	return _index


func count() -> int:
	return _n


func busy() -> bool:
	return _pulling


func handle(cmd: StringName) -> void:
	if _pulling:
		return
	match cmd:
		&"left", &"up":
			_select(_index - 1)
		&"right", &"down":
			_select(_index + 1)
		&"accept":
			_take()
		&"back":
			if back_allowed:
				cancelled.emit()


## Maus: die Karte unter dem Zeiger hebt sich, ein Klick zieht sie.
func hover(pos: Vector2) -> StringName:
	if _pulling:
		return &""
	var local := pos - _stage.global_position
	# Von oben nach unten gezeichnet liegt die rechte Karte oben: von rechts nach links prüfen.
	for i in range(_n - 1, -1, -1):
		if _card_rect(i).grow(4).has_point(local):
			if i != _index:
				_select(i)
			return &"accept"
	return &""


func _select(i: int) -> void:
	i = clampi(i, 0, _n - 1)
	if i == _index:
		return
	_index = i
	_sound("ui_move", -6.0)
	_stage.queue_redraw()


## Zieht die angehobene Karte: sie gleitet nach oben aus dem Fächer, danach picked.
func _take() -> void:
	_pulling = true
	_sound("card_draw", -4.0)
	var tw := create_tween()
	tw.tween_method(func(v: float):
		_pull = v
		_stage.queue_redraw(), 0.0, 1.0, PULL_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): picked.emit(_index))


## Abstand der Karten: breit bei wenigen, enger bei vielen (der Fächer bleibt in der Tafel).
func _step() -> float:
	return minf(CARD.x * 0.62, (STAGE.x - CARD.x - 40.0) / maxf(_n - 1, 1))


## Lage der Karte i: Position (Mitte unten), Drehung. Fächer als flacher Bogen.
func _pose(i: int) -> Array:
	var mid := (_n - 1) * 0.5
	var off := i - mid
	var spread := clampf(0.5 / maxf(mid, 1.0), 0.04, 0.12)
	var ang := off * spread
	var x := STAGE.x * 0.5 + off * _step()
	var y := STAGE.y - 18.0 + absf(off) * absf(off) * 2.2 * minf(1.0, 6.0 / maxf(_n, 1))
	if i == _index:
		y -= 26.0
	return [Vector2(x, y), ang]


func _card_rect(i: int) -> Rect2:
	var p: Vector2 = _pose(i)[0]
	return Rect2(p - Vector2(CARD.x * 0.5, CARD.y), CARD)


func _draw_stage() -> void:
	for i in _n:
		if i == _index and _pulling:
			continue
		_draw_card(i, 0.0)
	if _pulling:
		_draw_card(_index, _pull)
	elif _n > 0:
		# Angehobene Karte: goldener Rand.
		var pose: Array = _pose(_index)
		_stage.draw_set_transform(pose[0], pose[1], Vector2.ONE)
		var sel := StyleBoxFlat.new()
		sel.draw_center = false
		sel.border_color = UITheme.GOLD
		sel.set_border_width_all(3)
		sel.set_corner_radius_all(10)
		sel.expand_margin_left = 3
		sel.expand_margin_right = 3
		sel.expand_margin_top = 3
		sel.expand_margin_bottom = 3
		sel.anti_aliasing = true
		_stage.draw_style_box(sel, Rect2(Vector2(-CARD.x * 0.5, -CARD.y), CARD))
		_stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Karte i; pull (0..1): aus dem Fächer nach oben gezogen, aufgerichtet, zuletzt ausgeblendet.
func _draw_card(i: int, pull: float) -> void:
	var pose: Array = _pose(i)
	var pos: Vector2 = pose[0] + Vector2(0, -pull * STAGE.y * 0.7)
	var ang: float = lerpf(pose[1], 0.0, pull)
	var sc := 1.0 + 0.15 * sin(pull * PI)
	var alpha := 1.0 - smoothstep(0.7, 1.0, pull)
	_stage.draw_set_transform(pos, ang, Vector2(sc, sc))
	var r := Rect2(Vector2(-CARD.x * 0.5, -CARD.y), CARD)
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0, 0, 0, 0.35 * alpha)
	shadow.set_corner_radius_all(10)
	_stage.draw_style_box(shadow, Rect2(r.position + Vector2(2, 4), r.size))
	var tex := GameCard.texture("back")
	if tex != null:
		_stage.draw_texture_rect(tex, r, false, Color(1, 1, 1, alpha))
		var frame := StyleBoxFlat.new()
		frame.draw_center = false
		frame.border_color = Color(_color, 0.95 * alpha)
		frame.set_border_width_all(4)
		frame.set_corner_radius_all(9)
		frame.anti_aliasing = true
		_stage.draw_style_box(frame, r)
	else:
		var b := StyleBoxFlat.new()
		b.bg_color = Color(UITheme.WOOD.lerp(_color, 0.28), alpha)
		b.border_color = Color(UITheme.BRASS, alpha)
		b.set_border_width_all(3)
		b.set_corner_radius_all(9)
		_stage.draw_style_box(b, r)
	_stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Ton über den Audio-Autoload (zur Laufzeit gesucht: Tests laden dieses Skript ohne Autoloads).
static func _sound(id: String, db: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: Node = tree.root.get_node_or_null(^"Audio") if tree != null else null
	if audio != null:
		audio.play(id, db)
