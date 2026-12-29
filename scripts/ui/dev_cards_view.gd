extends PanelContainer
## Eigene Entwicklungskarten groß ansehen und durchblättern (K-09): in der Mitte eine Karte in voller Größe,
## daneben angeschnitten die Nachbarn, darunter Name und Text der Karte (Res.DEV_NAMES/DEV_TEXTS, unverändert).
## Links/Rechts blättert (die Karte gleitet herein), A spielt die gezeigte Karte aus, wenn sie spielbar ist,
## B schließt. Bedienung nur über handle(cmd) und hover(pos) wie MenuList; Pfeile und Tasten stehen fest.

signal confirmed(id)
signal cancelled

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Res = preload("res://scripts/core/res.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")

const STAGE := Vector2(600, 330)
const BIG := Vector2(226, 312)
const SIDE := Vector2(146, 202)
const ARROW := 46.0
## Reihenfolge der Kartenarten in der Ansicht.
const ORDER := ["guard", "road_building", "discovery", "monopoly", "victory_point"]

var kind := "generic"
var cancellable := true
## Je Karte {type, fresh}; fresh = erst ab dem nächsten Zug spielbar.
var _cards: Array = []
var _playable: Array = []
var _blocked: Dictionary = {}
## Grund, warum gerade keine Karte ausgespielt werden kann (leer = je Karte entscheiden).
var _block := ""
var _index := 0
var _slide := 0.0
var _tween: Tween
var _stage: Control
var _name: Label
var _text: Label
var _status: Label
var _page: Label
var _keys: HBoxContainer
var _hints := "-"


func _init() -> void:
	custom_minimum_size = Vector2(STAGE.x + 40, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_stage = Control.new()
	_stage.name = "Karten"
	_stage.custom_minimum_size = STAGE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage.draw.connect(_draw_stage)
	box.add_child(_stage)
	_name = Label.new()
	_name.add_theme_font_override("font", UITheme.font_title())
	_name.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_HEADING))
	_name.add_theme_color_override("font_color", UITheme.GOLD)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(UITheme.fixed_slot(_name, 40))
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(UITheme.fixed_slot(_text, 54))
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	_status.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(UITheme.fixed_slot(_status, 26))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_page = UITheme.label("", "number", UITheme.PARCHMENT_DIM)
	_page.custom_minimum_size.x = 64
	_page.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(_page)
	_keys = HBoxContainer.new()
	_keys.name = "Tasten"
	_keys.add_theme_constant_override("separation", 6)
	foot.add_child(_keys)
	box.add_child(UITheme.fixed_slot(foot, 30))


## cards: PlayerState.dev_cards ({type, turn}); turn: aktuelle Zugnummer (in diesem Zug gekauft = neu);
## playable: spielbare Arten; block: Grund, warum gerade gar keine Karte geht (leer = je Karte);
## blocked: Art -> Grund, warum genau diese Karte gerade nichts bewirken könnte (z. B. Wegebau ohne Platz).
func setup(cards: Array, turn: int, playable: Array, block := "", blocked := {}) -> void:
	_cards = []
	for c in cards:
		_cards.append({"type": str(c.get("type", "")), "fresh": int(c.get("turn", -1)) == turn})
	_cards.sort_custom(func(a, b):
		var ia := ORDER.find(a.type)
		var ib := ORDER.find(b.type)
		return ia < ib or (ia == ib and not a.fresh and b.fresh))
	_playable = playable
	_block = block
	_blocked = blocked
	_hints = "-"
	_index = 0
	for i in _cards.size():
		if can_play(i):
			_index = i
			break
	_render()


func current() -> Dictionary:
	return _cards[_index] if _index >= 0 and _index < _cards.size() else {}


func count() -> int:
	return _cards.size()


func index() -> int:
	return _index


## Lässt sich Karte i jetzt ausspielen?
func can_play(i: int) -> bool:
	if i < 0 or i >= _cards.size() or _block != "":
		return false
	return _playable.has(_cards[i].type) and not _blocked.has(_cards[i].type)


func _reason(i: int) -> String:
	if _block != "":
		return _block
	var c: Dictionary = _cards[i]
	if c.type == "victory_point":
		return ""
	if _blocked.has(c.type):
		return str(_blocked[c.type])
	if c.fresh:
		return "neue Karten erst ab dem nächsten Zug"
	return ""


func _render() -> void:
	var cur := current()
	_name.text = tr(Res.DEV_NAMES.get(cur.get("type", ""), ""))
	_text.text = tr(Res.DEV_TEXTS.get(cur.get("type", ""), ""))
	_status.text = "" if cur.is_empty() or can_play(_index) else tr(_reason(_index))
	_page.text = "%d / %d" % [_index + 1, _cards.size()] if _cards.size() > 1 else ""
	# Tastenzeile bleibt beim Blättern gleich (nichts verschiebt sich): A steht da, sobald irgendeine Karte spielbar ist.
	var many := _cards.size() > 1
	var any_play := range(_cards.size()).any(func(i): return can_play(i))
	var hints := "B: zurück"
	if any_play:
		hints = "Links/Rechts: blättern · A: ausspielen · B: zurück" if many else "A: ausspielen · B: zurück"
	elif many:
		hints = "Links/Rechts: blättern · B: zurück"
	if hints != _hints:
		_hints = hints
		KeyHints.fill(_keys, kind, hints)
	KeyHints.set_usable(_keys, &"accept", can_play(_index))
	_stage.queue_redraw()


func handle(cmd: StringName) -> void:
	match cmd:
		&"left", &"up":
			_move(-1)
		&"right", &"down":
			_move(1)
		&"accept":
			if can_play(_index):
				confirmed.emit(_cards[_index].type)
			elif not _cards.is_empty():
				_sound("not_allowed", -8.0)
		&"back":
			if cancellable:
				cancelled.emit()


## Maus: Pfeile blättern, ein Klick auf die große Karte spielt sie aus (wenn spielbar), auf eine Nachbarkarte blättert dorthin.
func hover(pos: Vector2) -> StringName:
	# Tastenzeile anklickbar (am Touch der Knopf „zurück“); Tippen neben die Ansicht schließt sie,
	# damit man auf jedem Gerät auch ohne Esc wieder herauskommt.
	var key: StringName = KeyHints.hover(_keys, pos)
	if key != &"":
		return key
	if cancellable and not Pointer.over(self, pos):
		return &"back"
	var local := pos - _stage.global_position
	if _left_rect().has_point(local) or (_side_rect(-1).has_point(local) and _index > 0):
		return &"left" if _index > 0 else &""
	if _right_rect().has_point(local) or (_side_rect(1).has_point(local) and _index < _cards.size() - 1):
		return &"right" if _index < _cards.size() - 1 else &""
	if _big_rect().has_point(local) and can_play(_index):
		return &"accept"
	return &""


func _move(d: int) -> void:
	var to := clampi(_index + d, 0, _cards.size() - 1)
	if to == _index:
		return
	_index = to
	_sound("card_draw", -10.0)
	# Die neue Karte gleitet aus der Blätterrichtung in die Mitte.
	_slide = float(d)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(v: float):
		_slide = v
		_stage.queue_redraw(), _slide, 0.0, UITheme.T_STD).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_render()


func _big_rect() -> Rect2:
	return Rect2((STAGE - BIG) * 0.5, BIG)


func _side_rect(d: int) -> Rect2:
	var c := STAGE * 0.5 + Vector2(d * (BIG.x * 0.5 + SIDE.x * 0.32), 0)
	return Rect2(c - SIDE * 0.5, SIDE)


func _left_rect() -> Rect2:
	return Rect2(Vector2(0, (STAGE.y - ARROW) * 0.5), Vector2(ARROW, ARROW))


func _right_rect() -> Rect2:
	return Rect2(Vector2(STAGE.x - ARROW, (STAGE.y - ARROW) * 0.5), Vector2(ARROW, ARROW))


func _draw_stage() -> void:
	if _cards.is_empty():
		return
	var shift := Vector2(_slide * (BIG.x * 0.5 + SIDE.x * 0.32), 0)
	for d in [-2, 2, -1, 1]:
		var i: int = _index + d
		if i < 0 or i >= _cards.size():
			continue
		var r := _side_rect(clampi(d, -1, 1))
		if absi(d) == 2:
			r.position.x += signf(d) * SIDE.x * 0.3
		_card(_cards[i], Rect2(r.position + shift, r.size), Color(0.62, 0.6, 0.58, 0.85 if absi(d) == 1 else 0.45))
	var big := _big_rect()
	var t := absf(_slide)
	big = Rect2(big.position + shift, big.size).grow(-t * 30.0)
	_card(_cards[_index], big, Color.WHITE if can_play(_index) or _cards[_index].type == "victory_point" else Color(0.85, 0.85, 0.85))
	if can_play(_index):
		var sel := StyleBoxFlat.new()
		sel.draw_center = false
		sel.border_color = UITheme.GOLD
		sel.set_border_width_all(3)
		sel.set_corner_radius_all(UITheme.R_L)
		sel.expand_margin_left = 3
		sel.expand_margin_right = 3
		sel.expand_margin_top = 3
		sel.expand_margin_bottom = 3
		sel.anti_aliasing = true
		_stage.draw_style_box(sel, big)
	_arrow(_left_rect(), -1, _index > 0)
	_arrow(_right_rect(), 1, _index < _cards.size() - 1)


func _card(c: Dictionary, r: Rect2, tint: Color) -> void:
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0, 0, 0, 0.35 * tint.a)
	shadow.set_corner_radius_all(UITheme.R_L)
	_stage.draw_style_box(shadow, Rect2(r.position + Vector2(3, 5), r.size))
	var tex := GameCard.texture("dev_" + str(c.type))
	if tex != null:
		_stage.draw_texture_rect(tex, r, false, tint)
	else:
		var b := StyleBoxFlat.new()
		b.bg_color = UITheme.PARCHMENT * tint
		b.border_color = UITheme.BRASS
		b.set_border_width_all(3)
		b.set_corner_radius_all(UITheme.R_L)
		_stage.draw_style_box(b, r)
		var s := r.size.x * 0.7
		SymbolIcon.draw_symbol(_stage, SymbolIcon.DEV.get(c.type, ""), Rect2(r.get_center() - Vector2(s, s) * 0.5, Vector2(s, s)), tint)
	if c.fresh:
		_stage.draw_circle(r.position + Vector2(14, 14), 7, UITheme.WARN * Color(1, 1, 1, tint.a))


## Pfeil im Holzknopf; ohne Nachbarn blass (bleibt aber stehen, damit nichts springt).
func _arrow(r: Rect2, d: int, on: bool) -> void:
	var b: StyleBox = UITheme.button_box("normal", int(ARROW * 0.5)).duplicate()
	if not on:
		b.bg_color = Color(b.bg_color, 0.35)
		b.border_color = Color(b.border_color, 0.35)
	_stage.draw_style_box(b, r)
	var c := r.get_center()
	var w := ARROW * 0.2
	var col := UITheme.PARCHMENT if on else Color(UITheme.PARCHMENT, 0.3)
	_stage.draw_colored_polygon(PackedVector2Array([c + Vector2(d * w, 0), c + Vector2(-d * w * 0.7, -w), c + Vector2(-d * w * 0.7, w)]), col)


## Ton über den Audio-Autoload (zur Laufzeit gesucht: Tests laden dieses Skript ohne Autoloads).
static func _sound(id: String, db: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: Node = tree.root.get_node_or_null(^"Audio") if tree != null else null
	if audio != null:
		audio.play(id, db)
