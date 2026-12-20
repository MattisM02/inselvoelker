extends Control
## Marken der Seekarte (a_seamap.gd): runde Hafenmarken nur mit Symbolen und Zahlen, dazu unten die freien
## Schiffe und die Knöpfe „Schiff bauen“, „Proviant“ und „Segel“. Fehlendes ist rot.

const AGame = preload("res://scripts/archipel/a_game.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")

const BIG := 30.0
const SMALL := 27.0
const TINY := 15.0  # neues, nicht gewähltes Ziel: nur ein Schiff
const BUTTON_SIZE := Vector2(264, 50)
const SHIPS_SIZE := Vector2(150, 50)
const RED := Color("#e0604a")

var map  # a_seamap.gd
## Knopf unter dem Mauszeiger ("" = keiner), als Befehl.
var hovered: StringName = &""
var _build: MapButton
var _provision: MapButton
var _sail: MapButton
var _refused := 0.0


## Holzknopf mit Tastenbild, Namen und Kosten; feste Lage und Größe.
class MapButton extends Control:
	var marks
	var cmd: StringName
	var text := ""

	func _draw() -> void:
		var state: Dictionary = marks.map.button_state(cmd)
		draw_style_box(UITheme.button_box("focus" if marks.hovered == cmd else "normal", 12), Rect2(Vector2.ZERO, size))
		var g: AGame = marks.map.s.game
		var x := size.x - 12.0
		for i in range(state.cost.size() - 1, -1, -1):
			if int(state.cost[i]) > 0:
				x -= 44.0
				marks.draw_amount(self, Vector2(x, size.y * 0.5), i, int(state.cost[i]), not state.used and int(g.players[g.current].stock[i]) < int(state.cost[i]))
		if state.builds and g.builds_left <= 0:
			x -= 30.0
			marks.draw_hammer(self, Vector2(x + 13, size.y * 0.5), 11.0, RED)
		marks.draw_fit(self, tr(text), Rect2(52, 0, x - 60.0, size.y), 20, Color(UITheme.PARCHMENT, 1.0 if state.can else 0.55))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	# Freie Schiffe und die drei Knöpfe zusammen mittig über den Tastenhinweisen.
	_build = _button(&"x", "Schiff bauen", -325.0)
	_provision = _button(&"y", "Proviant", -53.0)
	_sail = _button(&"lt", "Segel", 219.0)


func _button(cmd: StringName, text: String, left: float) -> MapButton:
	var b := MapButton.new()
	b.marks = self
	b.cmd = cmd
	b.text = text
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	AHud._place(b, 0.5, 1.0, Rect2(left, -96, BUTTON_SIZE.x, BUTTON_SIZE.y))
	return b


## Tastenbild links im Knopf, passend zum Gerät des Spielers.
func set_kind(kind: String) -> void:
	for b: MapButton in [_build, _provision, _sail]:
		for c in b.get_children():
			b.remove_child(c)
			c.queue_free()
		var glyph := ButtonGlyph.make(kind, b.cmd, 26.0)
		b.add_child(glyph)
		var want := glyph.get_combined_minimum_size()
		glyph.size = want
		glyph.position = Vector2(30, 25) - want * 0.5


func refresh() -> void:
	queue_redraw()
	_build.queue_redraw()
	for b: MapButton in [_provision, _sail]:
		b.queue_redraw()
		b.self_modulate = Color(0.55, 0.55, 0.55) if map.button_state(b.cmd).used else Color.WHITE


func _of(cmd: StringName) -> MapButton:
	return {&"y": _provision, &"lt": _sail}.get(cmd, _build)


func refuse() -> void:
	_refused = 1.0


func press(cmd: StringName) -> void:
	var b := _of(cmd)
	b.modulate = Color(0.8, 0.8, 0.8)
	b.create_tween().tween_property(b, "modulate", Color.WHITE, 0.15)


func button_rect(cmd: StringName) -> Rect2:
	return _of(cmd).get_global_rect()


## Knopf an dieser Bildstelle als Befehl ("" = keiner).
func button_at(pos: Vector2) -> StringName:
	for cmd: StringName in [&"x", &"y", &"lt"]:
		if button_rect(cmd).has_point(pos):
			return cmd
	return &""


func radius(t: Dictionary) -> float:
	var r := BIG if int(t.v) == map.sel else (SMALL if t.kind == "route" else TINY)
	return r * lerpf(1.0, UITheme.text_scale, 0.6)


func _process(delta: float) -> void:
	if visible:
		_refused = maxf(0.0, _refused - delta * 2.5)
		refresh()


func _draw() -> void:
	# Freie Ecken der gewählten Insel, darüber die eigenen Häfen und die Marken, zuletzt die gewählte.
	var here := int(map.target(map.sel).get("island", -1))
	for t in map.targets:
		if t.kind == "cross" and int(t.island) == here:
			_dot(map.px(map.s.extras.vertex_pos(int(t.v))), int(t.v) == map.sel)
	for v in map.s.game.harbors_of(map.s.game.current):
		_dot(map.px(map.berth(v)), true)
	var last := {}
	for t in map.targets:
		if int(t.v) == map.sel:
			last = t
		elif int(map.shown[t.island]) == int(t.v):
			_mark(t)
	if not last.is_empty():
		_mark(last)
	_free_ships()


func _dot(at: Vector2, big: bool) -> void:
	draw_circle(at, 8.0 if big else 5.0, Color(UITheme.WOOD_DARK, 0.8), true, -1.0, true)
	draw_circle(at, 6.0 if big else 3.4, map.color() if big else UITheme.PARCHMENT, true, -1.0, true)


func _mark(t: Dictionary) -> void:
	var chosen: bool = int(t.v) == map.sel
	var r := radius(t)
	var at: Vector2 = map.px(map.berth(int(t.v)))
	draw_circle(at + Vector2(0, 2), r + 2.0, Color(0.1, 0.06, 0.03, 0.35), true, -1.0, true)
	draw_circle(at, r, UITheme.WOOD_DARK.lerp(RED, 0.6 * _refused if chosen else 0.0), true, -1.0, true)
	draw_arc(at, r - 1.0, 0, TAU, 40, UITheme.GOLD if chosen else UITheme.BRASS_DARK, 3.0 if chosen else 2.0, true)
	var k := r / BIG
	if t.kind == "route":
		_row(at + Vector2(0, -10.0 * k), k, "crate", map.waiting(int(t.island)), UITheme.PARCHMENT, map.extra(int(t.island)))
		_row(at + Vector2(0, 11.0 * k), k, "ship", map.ships_on(int(t.island)), UITheme.PARCHMENT)
		return
	# Neues Ziel: gewählt mit den Kosten der Überfahrt; fehlt Schiff oder Bauaktion, steht nur das da.
	var g: AGame = map.s.game
	if not chosen:
		draw_ship(self, at, 9.0 * r / TINY, RED if map.blocked(t) else UITheme.PARCHMENT)
		return
	if g.builds_left <= 0:
		draw_hammer(self, at, 14.0 * k, RED)
		return
	if map.free_ships() <= 0:
		draw_ship(self, at, 17.0 * k, RED)
		return
	var cost: Array = g.cost_of("village")
	var ids: Array = range(cost.size()).filter(func(i): return int(cost[i]) > 0)
	var rows := ceili(ids.size() / 2.0)
	for n in ids.size():
		var row := floori(n / 2.0)
		var in_row := mini(2, ids.size() - row * 2)
		var c := at + Vector2((n % 2 - (in_row - 1) * 0.5) * 25.0, (row - (rows - 1) * 0.5) * 20.0) * k
		var i: int = ids[n]
		AHud.draw_good(self, Rect2(c + Vector2(-12, -9) * k, Vector2(18, 18) * k), i)
		var missing: bool = int(g.players[g.current].stock[i]) < int(cost[i])
		draw_string(UITheme.font_bold(), c + Vector2(5, 7) * k, str(int(cost[i])), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(16 * k), RED if missing else UITheme.PARCHMENT)


func _row(at: Vector2, k: float, what: String, n: int, c: Color, extra := 0) -> void:
	if what == "ship":
		draw_ship(self, at + Vector2(-9, 0) * k, 10.0 * k, c)
	else:
		draw_crate(self, at + Vector2(-9 if extra <= 0 else -14, 0) * k, 7.5 * k, c)
	var font := UITheme.font_bold()
	if extra <= 0:
		draw_string(font, at + Vector2(4, 7) * k, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(19 * k), c)
		return
	# Was die Schiffe durch Segel und Proviant zusätzlich heimbringen, in Gold.
	var fs := roundi(17 * k)
	draw_string(font, at + Vector2(-4, 6) * k, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
	var x := -4.0 * k + font.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, at + Vector2(x, 6 * k), "+%d" % extra, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.GOLD)


## Freie Schiffe links neben dem Knopf: eines je Schiff, ab fünf mit Zahl; keines = rotes Schiff.
func _free_ships() -> void:
	var rect := Rect2(_build.position - Vector2(SHIPS_SIZE.x + 8, 0), SHIPS_SIZE)
	draw_style_box(UITheme.plaque_box(), rect)
	var n: int = map.free_ships()
	var mid := rect.get_center()
	if n == 0 or n > 4:
		draw_ship(self, mid - Vector2(16, 0), 14.0, RED if n == 0 else UITheme.PARCHMENT)
		draw_string(UITheme.font_bold(), mid + Vector2(6, 8), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, RED if n == 0 else UITheme.PARCHMENT)
		return
	for i in n:
		draw_ship(self, mid + Vector2((i - (n - 1) * 0.5) * 33.0, 0), 14.0, UITheme.PARCHMENT)


# ---------------------------------------------------------------- Zeichen

static func draw_amount(ci: CanvasItem, at: Vector2, good: int, n: int, missing: bool) -> void:
	AHud.draw_good(ci, Rect2(at + Vector2(0, -12), Vector2(24, 24)), good)
	ci.draw_string(UITheme.font_bold(), at + Vector2(26, 7), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, RED if missing else UITheme.PARCHMENT)


static func draw_fit(ci: CanvasItem, text: String, rect: Rect2, font_size: int, c: Color) -> void:
	var font := UITheme.font_bold()
	var fs := UITheme.fs(font_size)
	while fs > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > rect.size.x:
		fs -= 1
	ci.draw_string(font, Vector2(rect.position.x, rect.get_center().y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, fs, c)


static func _poly(ci: CanvasItem, at: Vector2, r: float, c: Color, pts: Array) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(at + p * r)
	ci.draw_colored_polygon(out, c)


## Schiff von der Seite: Rumpf und zwei Segel.
static func draw_ship(ci: CanvasItem, at: Vector2, r: float, c: Color) -> void:
	_poly(ci, at, r, c, [Vector2(-1.0, 0.35), Vector2(1.0, 0.35), Vector2(0.6, 0.9), Vector2(-0.65, 0.9)])
	_poly(ci, at, r, c, [Vector2(0.05, -0.95), Vector2(0.85, 0.18), Vector2(0.05, 0.18)])
	_poly(ci, at, r, c, [Vector2(-0.12, -0.7), Vector2(-0.12, 0.18), Vector2(-0.75, 0.18)])


## Kiste: volles Feld mit zwei Brettfugen.
static func draw_crate(ci: CanvasItem, at: Vector2, r: float, c: Color) -> void:
	ci.draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), c)
	for y in [-0.33, 0.33]:
		ci.draw_line(at + Vector2(-r, r * y), at + Vector2(r, r * y), UITheme.WOOD_DARK, maxf(1.2, r * 0.18))


static func draw_hammer(ci: CanvasItem, at: Vector2, r: float, c: Color) -> void:
	ci.draw_line(at + Vector2(-0.7, 0.9) * r, at + Vector2(0.25, -0.25) * r, c, r * 0.3, true)
	_poly(ci, at, r, c, [Vector2(-0.35, -0.65), Vector2(0.0, -1.0), Vector2(0.95, -0.05), Vector2(0.6, 0.3)])
