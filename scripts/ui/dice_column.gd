extends Control
## Dezente Würfelzahl-Übersicht rechts neben den Spielertafeln: die Zahlen 12 … 2 (ohne 7) von oben nach unten,
## unter jeder Zahl ihre Häufigkeit als Punkte, daneben kleine Münzen mit dem, was der Spieler bei dieser Zahl
## bekommt (Siedlung 1, Stadt 2; Feld mit Sturm zählt nicht). Die zuletzt gewürfelte Zahl leuchtet kurz auf.
## Feste Größe; nur die Zeichnung ändert sich.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Res = preload("res://scripts/core/res.gd")
const ResCoin = preload("res://scripts/ui/res_coin.gd")

const NUMBERS: Array = [12, 11, 10, 9, 8, 6, 5, 4, 3, 2]
const ROW := 21.0
const NUM_W := 26.0
const COIN := 13.0
const PAD := Vector2(5, 5)
const MAX_COINS := 3
const SIZE := Vector2(PAD.x * 2 + NUM_W + MAX_COINS * (COIN + 12.0), PAD.y * 2 + ROW * 10 + 18.0)
const HIGHLIGHT_TIME := 2.5

## Spieler, dessen Erträge gezeigt werden, und seine Farbe (Kopfzeile).
var player := -1
var color := UITheme.PARCHMENT
## number -> Array[5] Mengen.
var yields := {}
var _hl_number := -1
var _hl := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	set_process(false)


## Was Spieler p bei jeder Zahl bekommt (ohne Bankknappheit): {Zahl: [Holz, Lehm, Wolle, Getreide, Erz]}.
static func compute(game, p: int) -> Dictionary:
	var out := {}
	for n in NUMBERS:
		out[n] = Res.empty()
	if game == null or p < 0:
		return out
	for hi in game.board.hexes.size():
		var h = game.board.hexes[hi]
		if not h.land or not out.has(int(h.number)) or not Res.TERRAIN_RES.has(h.terrain):
			continue
		var r: int = Res.TERRAIN_RES[h.terrain]
		for v in h.vertices:
			if v < 0 or not game.buildings.has(v):
				continue
			var b = game.buildings[v]
			if int(b.player) != p:
				continue
			var amount := 2 if b.city else 1
			if hi == game.storm_hex:
				amount = int(game.players[p].mod("storm_yield_per_building", 0))
			out[int(h.number)][r] += amount
	return out


func set_player(game, p: int) -> void:
	player = p
	color = game.players[p].color() if game != null and p >= 0 else UITheme.PARCHMENT
	yields = compute(game, p)
	queue_redraw()


## Zahl kurz hervorheben (z. B. nach dem Wurf); 7 wird nicht gezeigt.
func highlight(n: int) -> void:
	_hl_number = n
	_hl = HIGHLIGHT_TIME
	set_process(true)
	queue_redraw()


func highlighted() -> int:
	return _hl_number if _hl > 0.0 else -1


func _process(delta: float) -> void:
	_hl = maxf(0.0, _hl - delta)
	queue_redraw()
	if _hl <= 0.0:
		set_process(false)


static func pips(n: int) -> int:
	return 6 - absi(7 - n)


func _draw() -> void:
	draw_style_box(UITheme.plaque_box(Color(UITheme.WOOD_DARK, 0.72), Color(UITheme.BRASS_DARK, 0.7), 10), Rect2(Vector2.ZERO, SIZE))
	var font := UITheme.font_bold()
	# Kopf: kleiner Punkt in Volksfarbe – wessen Erträge das sind.
	draw_circle(Vector2(PAD.x + 7, PAD.y + 7), 5.0, color)
	draw_string(font, Vector2(PAD.x + 16, PAD.y + 12), "Ertrag", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.PARCHMENT_DIM)
	for i in NUMBERS.size():
		var n: int = NUMBERS[i]
		var y := PAD.y + 18.0 + i * ROW
		var gains: Array = yields.get(n, Res.empty())
		var any := false
		for r in Res.COUNT:
			any = any or int(gains[r]) > 0
		var hl := n == _hl_number and _hl > 0.0
		var k := clampf(_hl / 0.6, 0.0, 1.0) if hl else 0.0
		if hl:
			draw_rect(Rect2(Vector2(2, y), Vector2(SIZE.x - 4, ROW - 2)), Color(UITheme.LANTERN, 0.18 * k + 0.08))
		var hot := n == 6 or n == 8
		var ncol: Color = UITheme.PARCHMENT if any else UITheme.PARCHMENT_DIM.darkened(0.35)
		if hot and any:
			ncol = UITheme.GOLD
		var text := str(n)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(font, Vector2(PAD.x + (NUM_W - tw) * 0.5, y + 13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ncol)
		# Häufigkeit: Punkte unter der Zahl (wie auf den Zahlenchips).
		var dots := pips(n)
		for d in dots:
			var dx := PAD.x + NUM_W * 0.5 + (d - (dots - 1) * 0.5) * 4.0
			draw_circle(Vector2(dx, y + 18), 1.2, Color(ncol, 0.8))
		var x := PAD.x + NUM_W + 2.0
		var shown := 0
		for r in Res.COUNT:
			var a := int(gains[r])
			if a <= 0 or shown >= MAX_COINS:
				continue
			var c := Vector2(x + COIN * 0.5, y + ROW * 0.5 - 1)
			ResCoin.draw_coin(self, c, COIN * 0.5, r, false, k)
			draw_string(font, Vector2(x + COIN + 1, y + 14), str(a), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.PARCHMENT)
			x += COIN + 12.0
			shown += 1
