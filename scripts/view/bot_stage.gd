extends RefCounted
## Bühne für Computerzüge und die Tafel „Seit deinem Zug“ (Teil von fx.gd, im Effekt-Layer; ruht unter
## Abdeckbildern):
##   show_action: kleines Banner „Name: baut eine Siedlung“ mit Wappen und Symbol oben über dem Brett und ein
##     pulsierender Ring in Volksfarbe am betroffenen Platz (Bauplatz, Feld oder Spieler in der Leiste).
##   show_summary: Tafel mit einer Bildzeile je Spieler (Bauteile, Handel, Karten, Diebstahl, Siegpunkte,
##     Titel), schließt mit A.
## Takt und Mindestdauer bestimmt game_screen (balance.json, bot_pace).

const Res = preload("res://scripts/core/res.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const RollStage = preload("res://scripts/view/roll_stage.gd")

## Oberkante des Banners: unter Aufforderung (bis ca. 44 px) und Würfel-Plakette (bis ca. 96 px).
const BANNER_Y := 100.0
## Ring am Platz: Mindestdauer und Radius bei 720 Zeilen.
const RING_SECONDS := 2.0
const RING_PX := 30.0
const ICONS := {
	"settlement": "res://assets/ui/symbol_siedlung.png", "city": "res://assets/ui/symbol_stadt.png",
	"road": "res://assets/ui/symbol_strasse.png", "trade": "res://assets/ui/symbol_handel.png",
	"dev_bought": "res://assets/ui/symbol_karte_kaufen.png", "dev_played": "res://assets/ui/symbol_karte_spielen.png",
	"vp": "res://assets/ui/symbol_stern.png",
}

var fx  # fx.gd
var started := {}  # Zähler für Tests

var _banner: Control
var _banner_left := 0.0
var _ring: Ring
var _summary: Control
var _band: Control
var _band_left := 0.0


func _init(fx_ref) -> void:
	fx = fx_ref


func _count(kind: String) -> void:
	started[kind] = int(started.get(kind, 0)) + 1


func _vp() -> Vector2:
	var r: Control = fx._root
	if r != null and r.is_inside_tree():
		return r.get_viewport_rect().size
	return Vector2(1280, 720)


func _name(p: int) -> String:
	if fx.hud != null and fx.hud.has_method("player_name"):
		var n: String = fx.hud.player_name(p)
		if n != "":
			return n
	return fx._name(p)


static func icon_tex(key: String) -> Texture2D:
	if ICONS.has(key) and ResourceLoader.exists(ICONS[key]):
		return load(ICONS[key])
	return null


static func _icon_rect(tex: Texture2D, px: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = Vector2(px, px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func _text(t: String, px: int, col: Color, title := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", UiTheme.font_title() if title else UiTheme.font_bold())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _panel(border: Color, width := 4) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiTheme.wood_panel(border, 0.96, width))
	return panel


## Inhalt eines Banners/einer Zeile: Texte (String), Symbole (Texture2D) und [Texture2D, n] für „Symbol ×n“.
func _fill_row(row: HBoxContainer, items: Array, px: int) -> void:
	for it in items:
		if it is String:
			row.add_child(_text(it, px, UiTheme.PARCHMENT))
		elif it is Texture2D:
			row.add_child(_icon_rect(it, px * 1.35))
		elif it is Array and it.size() == 2 and it[0] is Texture2D:
			row.add_child(_icon_rect(it[0], px * 1.35))
			if int(it[1]) != 1:
				row.add_child(_text("×%d" % int(it[1]), px, UiTheme.PARCHMENT))
		elif it is Control:
			row.add_child(it)


func _board_center_x() -> float:
	var left := RollStage.BOARD_LEFT
	if fx.hud != null and fx.hud.has_method("player_rect") and fx.game != null and fx.game.players.size() > 0:
		var r: Rect2 = fx.hud.player_rect(0)
		if r.size != Vector2.ZERO:
			left = r.end.x + 8.0
	return left + (_vp().x - left) * 0.5


# --- Computerzug ------------------------------------------------------------------------

## Banner „Name: Text“ mit Symbolen für secs Sekunden; target {kind: vertex/edge/hex/player, id} bekommt einen
## Ring in Volksfarbe (mindestens RING_SECONDS).
func show_action(p: int, items: Array, target: Dictionary, secs: float) -> void:
	hide_action()
	if fx.game == null or p < 0:
		return
	_count("action")
	var col: Color = fx._color(p)
	var panel := _panel(col, 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	row.add_child(RollStage._crest(fx.game, p, 40.0))
	row.add_child(_text(_name(p) + ":", 22, col.lightened(0.35), true))
	_fill_row(row, items, 22)
	fx._root.add_child(panel)
	_banner = panel
	_banner_left = maxf(secs, 0.3)
	panel.modulate.a = 0.0
	_place_banner()
	if not target.is_empty():
		if _ring == null or not is_instance_valid(_ring):
			_ring = Ring.new()
			_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fx._root.add_child(_ring)
		_ring.color = col
		_ring.target = target
		_ring.t = 0.0
		_ring.life = maxf(RING_SECONDS, secs)
		_ring.visible = true


func banner_text() -> String:
	if not is_instance_valid(_banner):
		return ""
	var parts: Array[String] = []
	for l in _banner.find_children("*", "Label", true, false):
		parts.append((l as Label).text)
	return " ".join(parts)


func hide_action() -> void:
	if is_instance_valid(_banner):
		_banner.queue_free()
	_banner = null


func ring_visible() -> bool:
	return _ring != null and is_instance_valid(_ring) and _ring.visible


func _place_banner() -> void:
	var sz := _banner.get_combined_minimum_size()
	_banner.size = sz
	var pos := Vector2(_board_center_x() - sz.x * 0.5, BANNER_Y)
	# Nicht über das Protokoll oben rechts legen: dann knapp darunter (sonst verdeckt es die neuesten Zeilen).
	if fx.hud != null and fx.hud.has_method("log_rect"):
		var lr: Rect2 = fx.hud.log_rect()
		if lr.size.x > 0.0 and Rect2(pos, sz).intersects(lr):
			pos.y = lr.end.y + 8.0
	# Großes Titel-Banner (Längster Handelsweg, Stärkste Wache …) nicht verdecken: dann darunter.
	if fx._banner_t >= 0.0 and is_instance_valid(fx._banner) and fx._banner.visible:
		var br := Rect2(fx._banner.position, fx._banner.size * fx._banner.scale)
		if Rect2(pos, sz).intersects(br):
			pos.y = br.end.y + 8.0
	_banner.position = pos


func _ring_pos(target: Dictionary) -> Vector2:
	var kind := str(target.get("kind", ""))
	var id := int(target.get("id", -1))
	if kind == "player":
		if fx.hud != null and fx.hud.has_method("player_anchor"):
			return fx.hud.player_anchor(id)
		return Vector2.INF
	if fx.view == null or id < 0:
		return Vector2.INF
	return fx.view.screen_pos(kind, id)


func update(delta: float) -> void:
	if is_instance_valid(_banner):
		_banner_left -= delta
		# Einblenden nur während der Haltezeit, sonst hebt es das Ausblenden auf (Banner bliebe stehen).
		if _banner_left <= 0.0:
			_banner.modulate.a -= delta * 6.0
			if _banner.modulate.a <= 0.0:
				hide_action()
		else:
			_banner.modulate.a = minf(1.0, _banner.modulate.a + delta * 6.0)
			_place_banner()
	if _ring != null and is_instance_valid(_ring) and _ring.visible:
		_ring.t += delta
		if _ring.t >= _ring.life:
			_ring.visible = false
		else:
			_ring.at = _ring_pos(_ring.target)
			_ring.scale_k = _vp().y / 720.0
			_ring.queue_redraw()
	if is_instance_valid(_band):
		_band_left -= delta
		if _band_left > 0.0:
			_band.modulate.a = minf(1.0, _band.modulate.a + delta * 8.0)
			_place_band()
		else:
			_band.modulate.a -= delta * 6.0
			if _band.modulate.a <= 0.0:
				hide_turn()
	if is_instance_valid(_summary):
		var sz := _summary.get_combined_minimum_size()
		_summary.size = sz
		_summary.position = Vector2(_board_center_x() - sz.x * 0.5, _vp().y * 0.45 - sz.y * 0.5)


# --- Zugwechsel zu einem Computer ------------------------------------------------------

## Kurzes Farbband in Volksfarbe quer über das Bild mit Medaillon und „Name ist am Zug“.
func show_turn(p: int, secs: float) -> void:
	hide_turn()
	if fx.game == null or p < 0:
		return
	_count("turn")
	var col: Color = fx._color(p)
	var band := PanelContainer.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.darkened(0.35), 0.88)
	sb.border_color = col.lightened(0.3)
	sb.border_width_top = 3
	sb.border_width_bottom = 3
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	band.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	band.add_child(row)
	row.add_child(RollStage._crest(fx.game, p, 48.0))
	row.add_child(_text(_name(p) + " ist am Zug", 30, UiTheme.PARCHMENT, true))
	fx._root.add_child(band)
	_band = band
	_band_left = maxf(secs, 0.3)
	band.modulate.a = 0.0
	_place_band()


func band_text() -> String:
	if not is_instance_valid(_band):
		return ""
	var parts: Array[String] = []
	for l in _band.find_children("*", "Label", true, false):
		parts.append((l as Label).text)
	return " ".join(parts)


func hide_turn() -> void:
	if is_instance_valid(_band):
		_band.queue_free()
	_band = null


func _place_band() -> void:
	var v := _vp()
	var h := _band.get_combined_minimum_size().y
	_band.size = Vector2(v.x, h)
	_band.position = Vector2(0, v.y * 0.3 - h * 0.5)


# --- Seit deinem Zug ----------------------------------------------------------------------

## rows: [{player, items: Array (wie show_action)}]; kind = Gerätetyp für das Tastenbild.
func show_summary(viewer: int, rows: Array, kind: String) -> void:
	hide_summary()
	hide_action()
	hide_turn()
	_count("summary")
	var panel := _panel(UiTheme.GOLD, 5)
	var col := summary_body(viewer, rows)
	panel.add_child(col)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(foot)
	var kit := "res://scripts/ui/key_hints.gd"
	if ResourceLoader.exists(kit):
		foot.add_child(load(kit).make(kind, "A: weiter"))
	else:
		foot.add_child(_text("A: weiter", 18, UiTheme.PARCHMENT))
	fx._root.add_child(panel)
	_summary = panel
	update(0.0)


## Inhalt der Tafel (Überschrift + eine Bildzeile je Spieler), auch für das Abdeckbild zu zweit an einem Gerät.
func summary_body(viewer: int, rows: Array, title_px := 30) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.name = "SeitDeinemZug"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	var title := _text("Seit deinem Zug", title_px, UiTheme.GOLD.lightened(0.25), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	for r in rows:
		var p := int(r.player)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.add_child(RollStage._crest(fx.game, p, 36.0))
		# Kurzer Name: bei Computern nur das Volk („Waldläufer“), sonst der Spielername.
		var nm := _name(p)
		if nm.begins_with("Computer – "):
			nm = nm.substr(11)
		var nl := _text(nm if p != viewer else "Du", 22, fx._color(p).lightened(0.35), true)
		nl.custom_minimum_size = Vector2(150, 0)
		line.add_child(nl)
		# Symbole oben, darunter eine kurze Textzeile („baut Stadt · +1 SP“) für alle, die die Symbole noch nicht lesen.
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		var icons := HBoxContainer.new()
		icons.add_theme_constant_override("separation", 10)
		_fill_row(icons, r.items, 20)
		cell.add_child(icons)
		var txt := str(r.get("text", ""))
		if txt != "":
			cell.add_child(_text(txt, 17, UiTheme.PARCHMENT.darkened(0.08)))
		line.add_child(cell)
		col.add_child(line)
	return col


func summary_open() -> bool:
	return is_instance_valid(_summary)


func summary_text() -> String:
	if not is_instance_valid(_summary):
		return ""
	var parts: Array[String] = []
	for l in _summary.find_children("*", "Label", true, false):
		parts.append((l as Label).text)
	return " | ".join(parts)


func hide_summary() -> void:
	if is_instance_valid(_summary):
		_summary.queue_free()
	_summary = null


## Verdeckte Karte (für „hat dir Karten gestohlen“).
class CardBack extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(20, 28)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var tex: Texture2D = load("res://scripts/ui/game_card.gd").texture("back")
		if tex != null:
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
			return
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.WOOD_LIGHT
		sb.border_color = UiTheme.PARCHMENT
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(3)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))


## Pulsierender Ring in Volksfarbe am Platz.
class Ring extends Control:
	var color := Color.WHITE
	var target := {}
	var at := Vector2.INF
	var t := 0.0
	var life := 2.0
	var scale_k := 1.0

	func _draw() -> void:
		if at == Vector2.INF:
			return
		var fade := clampf((life - t) / 0.4, 0.0, 1.0) * clampf(t / 0.15, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(t * TAU * 1.6)
		var r := RING_PX * scale_k * (1.0 + 0.15 * pulse)
		draw_arc(at, r + 3.0, 0.0, TAU, 40, Color(0, 0, 0, 0.45 * fade), 7.0 * scale_k)
		draw_arc(at, r, 0.0, TAU, 40, Color(color.lightened(0.2), fade), 5.0 * scale_k)
