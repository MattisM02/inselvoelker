extends Control
## Aktionsleiste im Archipel-Modus: alles, was man im eigenen Zug tun kann, dauerhaft in einer Reihe am unteren
## Bildrand, mit Bildkacheln (a_picture_tile.gd), darunter die Tastenhinweise. Das klassische Spiel hat bewusst eine
## eigene Leiste mit Symbolen (scripts/ui/action_bar.gd, Mattis 20.12.2026): nicht angleichen.
## Jede Kachel hat ihren festen Platz; nur Inhalt und Hervorhebung ändern sich, nie Lage oder Größe.
## Eingaben kommen vom Bildschirm (handle, hover); gezeichnet wird im Entwurfsmaß 1280 × 720, unten mittig.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const PictureTile = preload("res://scripts/archipel/a_picture_tile.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const Hud = preload("res://scripts/ui/hud.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const BAR := Rect2(8, 574, 1264, 112)
const TILE_Y := 582.0
const TILE_H := PictureTile.H
## Breite der Kachel und Abstand dahinter: Land, Ferne, Monument, Werkbank und Handel, Zug beenden.
const TILES: Dictionary = {
	"prod": [90, 4], "work": [90, 4], "upgrade": [90, 4], "road": [90, 4], "village": [90, 4], "harbor": [90, 12],
	"ships": [90, 4], "sealane": [90, 4], "post": [90, 12], "monument": [124, 12], "craft": [90, 4], "trade": [90, 12], "end": [98, 0],
}
## Schild über der Leiste: links die Bauaktionen, daneben Name und Grund der gewählten Kachel.
const PLATE := Rect2(390, 540, 500, 30)
## Knopf links neben dem Schild: 1 Quader gibt eine Bauaktion mehr. Immer am selben Platz.
const EXTRA := Rect2(278, 540, 104, 30)
const MISSING := PictureTile.MISSING

## Einträge wie in a_picture_tile.gd: [{id, text, picture, cost (10 Zahlen), have, reason, enabled, badge, badge_kind}];
## beim Monument dazu stage (fertige Stufen) und stages (Anzahl), „Zug beenden“ mit primary.
var items: Array = []
var index := 0
## Bauaktionen als Marken: [frei, insgesamt]; leer = keine.
var pips: Array = []

## Zustand des Quader-Knopfs: {have: Quader im Lager, why: AGame.extra_build_block}; leer = kein Knopf.
var extra := {}

## Ursprung des Entwurfsmaßes im Bild und Verkleinerung (1 bei mindestens 1280 Breite, sonst Breite / 1280).
var _o := Vector2.ZERO
var _k := 1.0
var _deny := 0.0
var _press := 0.0
var _glyph: Control
var _extra_glyph: Control
var _kind := ""
## Was sich jeder Spieler zuletzt leisten konnte: {Spieler: {Kachel: bool}}; wird etwas neu bezahlbar, leuchtet es auf.
var _could := {}
var _flash := {}
const FLASH_TIME := UITheme.T_FLASH


## Finger kommt oder geht: einmal neu zeichnen (Anhebung in _place).
func _enter_tree() -> void:
	var r := get_node_or_null("/root/InputRouter")
	if r != null and r.has_signal("touch_mode_changed") and not r.touch_mode_changed.is_connected(_on_touch_mode):
		r.touch_mode_changed.connect(_on_touch_mode)


func _exit_tree() -> void:
	var r := get_node_or_null("/root/InputRouter")
	if r != null and r.has_signal("touch_mode_changed") and r.touch_mode_changed.is_connected(_on_touch_mode):
		r.touch_mode_changed.disconnect(_on_touch_mode)


func _on_touch_mode(_on: bool) -> void:
	queue_redraw()


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	set_process(false)
	resized.connect(queue_redraw)


## Namen aller Bilder eines Volks (für das Fotostudio und die Tests).
static func picture_keys() -> Array:
	var out: Array = []
	for kind in ["prod", "work"]:
		for res in AGame.RAW:
			for level in [1, 2, 3]:
				out.append("%s_%d_%d" % [kind, res, level])
	out.append_array(["road", "village", "harbor", "assign", "post", "craft", "trade", "monument_1", "monument_2", "monument_3"])
	return out


static func picture(people: String, key: String) -> Texture2D:
	return PictureTile.picture(people, key)


## Lädt alle Bilder eines Volks vorab, damit die Leiste ohne Ruckler erscheint.
static func warm_up(people: String) -> void:
	for key in picture_keys():
		picture(people, key)


## Zeigt die Leiste; gewählt ist der Eintrag start (sonst der erste mögliche). kind: Gerät für das Tastenbild.
## who: Spieler am Zug (Kacheln, die er seit dem letzten Mal neu bezahlen kann, leuchten einmal auf), -1 = keiner.
func open(list: Array, start: String, marks: Array, kind: String, more := {}, who := -1) -> void:
	items = list
	if who >= 0:
		_note_affordable(who)
	extra = {} if str(more.get("why", "off")) == "off" else more
	pips = marks
	index = -1
	for i in items.size():
		if str(items[i].id) == start:
			index = i
	# Zugbeginn: die erste Kachel, die jetzt wirklich geht (frei und bezahlbar), sonst die erste freie.
	for i in items.size():
		if index < 0 and bool(items[i].get("enabled", true)) and str(items[i].get("reason", "")) == "" \
				and (not PictureTile.has_cost(items[i]) or PictureTile.cost_marks(items[i]).all(func(m): return int(m.missing) == 0)):
			index = i
	for i in items.size():
		if index < 0 and bool(items[i].get("enabled", true)):
			index = i
	index = maxi(index, 0)
	if kind != _kind:
		_kind = kind
		if _glyph != null:
			_glyph.queue_free()
			_extra_glyph.queue_free()
		_glyph = ButtonGlyph.make(kind, &"accept", 22.0)
		add_child(_glyph)
		_extra_glyph = ButtonGlyph.make(kind, &"x", 20.0)
		add_child(_extra_glyph)
	visible = true
	_place()
	queue_redraw()


func _note_affordable(who: int) -> void:
	var now := {}
	for it in items:
		if PictureTile.has_cost(it):
			now[it.id] = PictureTile.cost_marks(it).all(func(m): return int(m.missing) == 0)
			if now[it.id] and str(it.get("reason", "")) == "" and bool(it.get("enabled", true)) and not bool(_could.get(who, now).get(it.id, true)):
				_flash[it.id] = 1.0
	_could[who] = now
	if not _flash.is_empty():
		set_process(true)


func flashing(id: String) -> bool:
	return _flash.has(id)


func close() -> void:
	visible = false


func item() -> Dictionary:
	return items[index] if index < items.size() else {}


func current() -> String:
	return str(item().get("id", "")) if visible else ""


func select(id: String) -> void:
	for i in items.size():
		if str(items[i].id) == id and i != index:
			index = i
			queue_redraw()


## Links/Rechts (wie klassisch auch Hoch/Runter) geht durch alle Kacheln und läuft um.
func handle(cmd: StringName) -> void:
	if items.is_empty():
		return
	index = wrapi(index + (1 if cmd == &"right" or cmd == &"down" else -1), 0, items.size())
	_sound("ui_move")
	queue_redraw()


## Ton über das Autoload Audio, zur Laufzeit gesucht: Testskripte (-s) laden diese Datei, bevor Autoloads
## als Bezeichner bekannt sind; ein direkter Aufruf ließe sie dort nicht kompilieren.
func _sound(sound: String, volume_db := 0.0) -> void:
	var audio := get_node_or_null(^"/root/Audio")
	if audio != null:
		audio.play(sound, volume_db)


## Auswahl geht nicht: Rand leuchtet kurz rot, nichts bewegt sich.
func deny() -> void:
	_sound("not_allowed", -8.0)
	_deny = 1.0
	set_process(true)
	queue_redraw()


func press() -> void:
	_press = 1.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_deny = maxf(0.0, _deny - delta * 2.5)
	_press = maxf(0.0, _press - delta / UITheme.T_FAST)
	for id in _flash.keys():
		_flash[id] -= delta / FLASH_TIME
		if _flash[id] <= 0.0:
			_flash.erase(id)
	if _deny <= 0.0 and _press <= 0.0 and _flash.is_empty():
		set_process(false)
	queue_redraw()


## Wählt die Kachel unter dem Zeiger; true, wenn eine getroffen ist.
func hover(pos: Vector2) -> bool:
	if not visible:
		return false
	_place()
	for i in items.size():
		if tile_rect(i).has_point(_design(pos)):
			if i != index:
				index = i
				queue_redraw()
			return true
	return false


## Liegt der Zeiger auf dem Quader-Knopf?
func on_extra(pos: Vector2) -> bool:
	_place()
	return visible and not extra.is_empty() and EXTRA.has_point(_design(pos))


## Liegt der Zeiger auf der Leiste? Dann soll ein Klick nichts auf der Karte dahinter treffen.
func covers(pos: Vector2) -> bool:
	_place()
	return visible and BAR.has_point(_design(pos))


## Ist die Oberfläche schmaler als der Entwurf (UI-Größe 110/125 %), wird die ganze Leiste wie die klassische
## gemeinsam verkleinert; Mitte und Unterkante bleiben. Fest je Bildgröße; Hover und Fokus ändern daran nichts.
func _place() -> void:
	_k = minf(1.0, size.x / UITheme.HUD_MIN_W)
	# Der Rand unter der Leiste (Tastenzeile) bleibt unverkleinert, nur die Leiste selbst wird kleiner.
	# Mit Finger auf kleinem Bild steht die Leiste so viel höher, wie die Hinweiszeile darunter wächst (Hud.lift_px).
	_o = Vector2((size.x - 1280.0 * _k) * 0.5, size.y - (720.0 - BAR.end.y) - BAR.end.y * _k - Hud.lift_px())


## Bildpunkt (global) im Entwurfsmaß der Leiste.
func _design(pos: Vector2) -> Vector2:
	return (pos - global_position - _o) / _k


## Rechteck im Entwurfsmaß als globales Bildrechteck (für Erklärungen an einer Kachel).
func screen_rect(r: Rect2) -> Rect2:
	_place()
	return Rect2(global_position + _o + r.position * _k, r.size * _k)


## Fester Platz einer Kachel im Entwurfsmaß; die ganze Reihe steht mittig in der Leiste.
func tile_rect(i: int) -> Rect2:
	var total := 0.0
	var x := 0.0
	var w := 0.0
	for k in items.size():
		var t: Array = TILES.get(str(items[k].id), [112, 8])
		if k < i:
			x += t[0] + t[1]
		elif k == i:
			w = t[0]
		total += t[0] + (t[1] if k < items.size() - 1 else 0)
	return Rect2(BAR.position.x + (BAR.size.x - total) * 0.5 + x, TILE_Y, w, TILE_H)


# ---------------------------------------------------------------- Zeichnen

func _fit(font: Font, text: String, font_size: int, width: float) -> int:
	return PictureTile.fit(font, text, font_size, width)


func _draw() -> void:
	if not visible:
		return
	_place()
	# Gezeichnet wird im Entwurfsmaß; die Verkleinerung übernimmt die Zeichen-Transformation.
	draw_set_transform(_o, 0.0, Vector2(_k, _k))
	draw_style_box(UITheme.kt("tafel"), Rect2(BAR.position, BAR.size))
	for i in items.size():
		if i != index:
			_draw_tile(i)
	if index < items.size():
		_draw_tile(index)
	_draw_plate()
	_draw_extra()
	draw_set_transform(Vector2.ZERO)


## Quader-Knopf: Taste, 1 Quader, Pfeil, Marke einer Bauaktion. Fehlt der Quader, ist die Zahl rot; sonst blass.
func _draw_extra() -> void:
	_extra_glyph.visible = not extra.is_empty()
	if extra.is_empty():
		return
	var can: bool = str(extra.why) == ""
	var rect := Rect2(EXTRA.position, EXTRA.size)
	var faint := 1.0 if can else 0.45
	draw_style_box(UITheme.button_box("normal" if can else "disabled", UITheme.R_M), rect)
	_extra_glyph.scale = Vector2(_k, _k)
	_extra_glyph.position = _o + (rect.position + Vector2(5, 15 - _extra_glyph.get_combined_minimum_size().y * 0.5)) * _k
	_extra_glyph.modulate = Color(1, 1, 1, faint)
	var mid := rect.get_center().y
	var text := UITheme.button_text("normal" if can else "disabled")
	draw_string(UITheme.font_bold(), Vector2(rect.position.x + 33, mid + 6), "1", HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL,
		UITheme.WARN if int(extra.have) < 1 and str(extra.why) != "used" else text)
	draw_texture_rect(AHud.good_icon(AGame.ASHLAR), Rect2(rect.position.x + 43, mid - 10, 20, 20), false, Color(1, 1, 1, faint))
	draw_string(UITheme.font_bold(), Vector2(rect.position.x + 68, mid + 6), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL, text)
	draw_circle(Vector2(rect.position.x + 88, mid), 7.0, Color(UITheme.GOLD_LIGHT, faint))


func _draw_tile(i: int) -> void:
	var it: Dictionary = items[i]
	var r := tile_rect(i)
	var sel := i == index
	var rect := r
	var glow := sin(PI * float(_flash.get(it.id, 0.0)))
	if glow > 0.0:
		# Neu bezahlbar: weicher Schein in Goldlicht um die Kachel, Lage und Größe bleiben.
		draw_style_box(UITheme.panel_style(Color(UITheme.GOLD_LIGHT, 0.55 * glow), Color.TRANSPARENT, 0, UITheme.R_M), rect.grow(5))
	PictureTile.draw(self, rect, it, sel, AHud.good_icon, _deny, _press)
	if glow > 0.0:
		var ring := UITheme.panel_style(Color(UITheme.LANTERN, 0.14 * glow), UITheme.GOLD_LIGHT, UITheme.BORDER_FOCUS, UITheme.R_M)
		ring.shadow_size = 0
		draw_style_box(ring, rect)
	if sel and _glyph != null:
		# Tastenbild wie klassisch oben links auf der gewählten Kachel.
		_glyph.visible = bool(it.get("enabled", true))
		_glyph.scale = Vector2(_k, _k)
		_glyph.position = _o + (rect.position + Vector2(-8, -10)) * _k


## Schild an festem Platz: Bauaktionen als Marken, dann Name und kurzer Grund der gewählten Kachel.
func _draw_plate() -> void:
	var it := item()
	if it.is_empty():
		return
	var box := UITheme.kt("plakette")
	if _deny > 0.0:
		box = box.duplicate()
		box.border_color = box.border_color.lerp(UITheme.LACQUER_LINE, _deny)
	draw_style_box(box, Rect2(PLATE.position, PLATE.size))
	var x := PLATE.position.x + 12.0
	if pips.size() == 2:
		for i in int(pips[1]):
			var c := Vector2(x + 8 + i * 21.0, PLATE.get_center().y)
			if i < int(pips[0]):
				draw_circle(c, 7.0, UITheme.GOLD_LIGHT)
			else:
				draw_arc(c, 6.0, 0, TAU, 24, UITheme.GOLD_SHADE, 1.3, true)
	# Der Text steht mittig im ganzen Schild; links und rechts bleibt gleich viel Platz für die Marken.
	# Name als Marke in Cinzel-Versalien, der Grund dahinter in Alegreya.
	var title := UITheme.font_title()
	var font := UITheme.font_bold()
	var text := UITheme.caps(tr(str(it.text)))
	var reason := tr(str(it.get("reason", "")))
	var rest := "" if reason == "" else "  ·  %s" % reason  # i18n: aus
	var room := PLATE.size.x - 164.0
	var fs := UITheme.fs(UITheme.FS_SMALL + 1)
	while fs > UITheme.MIN_FONT and title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + font.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	var tw := title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# Passt es auch in der kleinsten Schrift nicht, wird der Grund gekürzt (nie unter die Mindestschrift).
	while rest.length() > 4 and tw + font.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		rest = rest.left(-2) + "…"  # i18n: aus
	var w := tw + font.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(PLATE.get_center().x - w * 0.5, PLATE.get_center().y + fs * 0.36)
	draw_string(title, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.GOLD_LIGHT if bool(it.get("enabled", true)) else UITheme.LINEN)
	if rest != "":
		draw_string(font, at + Vector2(tw, 0), rest, HORIZONTAL_ALIGNMENT_LEFT, room - tw, fs, UITheme.PARCHMENT)
