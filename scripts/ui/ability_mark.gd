extends Control
## Zeichen der Volksfähigkeit, auf der Kachel der klassischen Leiste (mit Wappen) und als Ring um das Porträt der
## Spielertafel. Drei Lagen, auch ohne Farbe unterscheidbar (Form, Helligkeit, Marke):
##   bereit    geschlossener goldener Ring mit Schein und Stern, Wappen in Farbe; auf der Kachel wandert ein Glanz
##   gesperrt  geschlossener matter Ring mit Schloss (aufgeladen, aber die Bedingung fehlt gerade)
##   lädt      ein Ringstück je Zug, gefüllt = geschafft; Wappen grau, dazu die restlichen Züge als Zahl
## Stufe der Fähigkeit: oben auf dem Ring eine Perle je Stufe, erreichte golden, offene als dunkle Mulde.
## Nichts ändert Lage oder Größe. „Bewegung reduzieren“ (still): kein Glanz, kein Atmen, Aufleuchten nur als Licht.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Crest = preload("res://scripts/ui/crest.gd")

const BRIGHT := UITheme.GOLD_BRIGHT
const FLASH_SECS := UITheme.T_FLASH
## Ring ums Porträt: unten offen (halber Winkel), dort liegt der Kartenrücken.
const PORTRAIT_GAP := 0.78

## Option „Bewegung reduzieren“ (setzt game_screen.apply_settings).
static var still := false

var people := ""
var color := Color.WHITE
var charge := 0
var cooldown := 1
## Bedingungen der Fähigkeit erfüllt (nur auf der eigenen Kachel bekannt).
var usable := true
## Stufe (1 …) und höchste Stufe; ohne Stufen (max_level 1) keine Perlen.
var level := 1
var max_level := 1
## Nur der Ring, um das Porträt der Spielertafel.
var portrait := false
var _flash := 0.0


static func make(people_id: String, col: Color, charged: int, turns: int, px: float, ok := true, around_portrait := false) -> Control:
	var m = load("res://scripts/ui/ability_mark.gd").new()
	m.people = people_id
	m.color = col
	m.charge = charged
	m.cooldown = maxi(1, turns)
	m.usable = ok
	m.portrait = around_portrait
	m.size = Vector2(px, px)
	m.set_process(m.state() == "ready" and not around_portrait)
	return m


func _init() -> void:
	name = "AbilityMark"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## "ready", "blocked" oder "loading".
func state() -> String:
	if charge < cooldown:
		return "loading"
	return "ready" if usable else "blocked"


## Einmaliges kurzes Aufleuchten im Moment des Bereitwerdens.
func flash() -> void:
	_flash = 1.0
	set_process(true)


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta / FLASH_SECS)
	elif portrait:
		set_process(false)
	elif still:
		return
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	var w := maxf(4.0, r * 0.16)
	var mid := r - w * 0.5
	var gap := PORTRAIT_GAP if portrait else 0.0
	var from := PI * 0.5 + gap
	var span := TAU - 2.0 * gap
	var st := state()
	var moving := not still and not portrait
	var t := Time.get_ticks_msec() / 1000.0
	if st == "ready":
		# Ruhiger Schein hinter dem Ring, auf der Kachel atmet er langsam.
		var breath := 0.5 + 0.5 * sin(t * TAU / 3.6) if moving else 0.6
		for k in 3:
			draw_arc(c, mid, from, from + span, 48, Color(BRIGHT, 0.10 + 0.07 * breath), w + 3.0 + k * 3.0, true)
	if not portrait:
		draw_circle(c, r - w, color.darkened(0.45) if st == "ready" else UITheme.WOOD_DARK, true, -1.0, true)
		_draw_crest(c, r - w, st)
	draw_arc(c, mid, from, from + span, 48, UITheme.INK, w + 2.0, true)
	if st == "loading":
		var step := span / cooldown
		var pad := minf(0.07, step * 0.15)
		for i in cooldown:
			var col := UITheme.PARCHMENT_DIM if i < charge else UITheme.BRASS_DARK.darkened(0.45)
			draw_arc(c, mid, from + i * step + pad, from + (i + 1) * step - pad, 12, col, w, true)
	else:
		draw_arc(c, mid, from, from + span, 48, BRIGHT if st == "ready" else UITheme.BRASS, w, true)
	if st == "ready" and moving:
		# Glanz wandert in 5 Sekunden einmal um den Ring.
		var a := fmod(t / 5.0, 1.0) * TAU
		for k in 3:
			var half := 0.42 - 0.13 * k
			draw_arc(c, mid, a - half, a + half, 12, Color(1, 1, 0.94, 0.35), w * 0.7, true)
	var at := c + Vector2(r, -r) * 0.72
	match st:
		"ready":
			_draw_star(at, r * 0.34)
		"blocked":
			_draw_lock(at, r * 0.42)
		"loading":
			_draw_number(at if portrait else c, 15 if portrait else int(r * 0.95))
	if _flash > 0.0:
		var out := 0.0 if still else (1.0 - _flash) * r * 0.45
		draw_arc(c, mid + out, 0.0, TAU, 48, Color(1, 0.95, 0.75, _flash), w * (0.6 + _flash), true)
	if max_level > 1:
		_draw_level(c, mid, w)


## Perlen der Stufe oben auf dem Ring, mittig um 12 Uhr.
func _draw_level(c: Vector2, mid: float, w: float) -> void:
	var pr := maxf(3.5, w * 0.62)
	var step := (pr * 2.6) / mid
	for i in max_level:
		var a := -PI * 0.5 + (i - (max_level - 1) * 0.5) * step
		var at := c + Vector2.from_angle(a) * mid
		draw_circle(at, pr + 1.5, UITheme.INK, true, -1.0, true)
		if i < level:
			draw_circle(at, pr, BRIGHT, true, -1.0, true)
			draw_circle(at - Vector2(pr, pr) * 0.3, pr * 0.35, UITheme.GOLD_GLINT, true, -1.0, true)
		else:
			draw_circle(at, pr * 0.55, UITheme.WOOD_DARK, true, -1.0, true)


func _draw_crest(c: Vector2, inner: float, st: String) -> void:
	var tex: Texture2D = Crest.gray(people) if st == "loading" else Crest.texture(people)
	if tex == null:
		return
	var px := inner * 1.72
	var light := {"ready": 1.0, "blocked": 0.72, "loading": 0.5}[st] as float
	draw_texture_rect(tex, Rect2(c - Vector2(px, px) * 0.5, Vector2(px, px)), false, Color(light, light, light))


## Vierzackiger Stern auf dunklem Grund: bereit.
func _draw_star(c: Vector2, r: float) -> void:
	draw_circle(c, r, UITheme.INK, true, -1.0, true)
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(c + Vector2.from_angle(i * TAU / 8.0 - PI * 0.5) * (r * 0.92 if i % 2 == 0 else r * 0.36))
	draw_colored_polygon(pts, UITheme.GOLD_GLINT)


func _draw_lock(c: Vector2, r: float) -> void:
	draw_circle(c, r, UITheme.INK, true, -1.0, true)
	draw_arc(c - Vector2(0, r * 0.12), r * 0.34, PI, TAU, 10, UITheme.PARCHMENT, maxf(1.5, r * 0.2), true)
	draw_rect(Rect2(c + Vector2(-r * 0.5, -r * 0.1), Vector2(r, r * 0.66)), UITheme.PARCHMENT)


## Restliche Züge; am Porträt auf einer kleinen dunklen Scheibe, auf der Kachel groß über dem grauen Wappen.
func _draw_number(c: Vector2, px: int) -> void:
	var font := UITheme.font_bold()
	var text := str(cooldown - charge)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var pos := c + Vector2(-w * 0.5, px * 0.34)
	if portrait:
		draw_circle(c, 10.0, UITheme.PARCHMENT_DIM, true, -1.0, true)
		draw_circle(c, 8.5, UITheme.INK, true, -1.0, true)
	else:
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, UITheme.INK)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UITheme.PARCHMENT)
