extends RefCounted
## Bühne für Computerzüge und die Tafel „Seit deinem Zug“ (Teil von fx.gd, im Effekt-Layer; ruht unter
## Abdeckbildern):
##   show_action: pulsierender Ring (Text steht im Protokoll oben rechts) in Volksfarbe am betroffenen Platz (Bauplatz, Feld oder Spieler in der Leiste).
##   show_summary: Tafel mit der eigenen Bilanz (Rohstoffkarten mit +/−, Gründe) und einer Bildzeile je Mitspieler
##     (scripts/ui/recap_board.gd), schließt mit A.
## Takt und Mindestdauer bestimmt game_screen (balance.json, bot_pace).

const Res = preload("res://scripts/core/res.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const RollStage = preload("res://scripts/view/roll_stage.gd")
const EventRibbon = preload("res://scripts/ui/event_ribbon.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const RecapBoard = preload("res://scripts/ui/recap_board.gd")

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
var _summary_dim: ColorRect
var _summary_head: EventRibbon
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


func _board_center_x() -> float:
	var left := RollStage.BOARD_LEFT
	if fx.hud != null and fx.hud.has_method("player_rect") and fx.game != null and fx.game.players.size() > 0:
		var r: Rect2 = fx.hud.player_rect(0)
		if r.size != Vector2.ZERO:
			left = r.end.x + 8.0
	return left + (_vp().x - left) * 0.5


# --- Computerzug ------------------------------------------------------------------------

## target {kind: vertex/edge/hex/player, id} bekommt einen Ring in Volksfarbe (mindestens RING_SECONDS).
## Kein Banner mehr (Mattis 16.12.: zu groß, das Protokoll oben rechts reicht).
func show_action(p: int, _items: Array, target: Dictionary, secs: float) -> void:
	hide_action()
	if fx.game == null or p < 0:
		return
	_count("action")
	var col: Color = fx._color(p)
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
		# Schneller als sonst: Die ganze Tafel steht nach unter 0,8 s.
		_summary_head.step(delta * 1.6)
		var v := _vp()
		var sz := _summary.get_combined_minimum_size()
		# Große Schrift oder kleines Fenster: als Ganzes verkleinern, bis sie ins Bild passt.
		# Breite: rechts neben den Spielertafeln und ihrer Rohstoffspalte bleiben.
		var k := minf(1.0, minf((2.0 * (v.x - _board_center_x()) - 120.0) / sz.x, (v.y - 24.0) / sz.y))
		_summary.size = sz
		_summary.scale = Vector2.ONE * k
		var at := Vector2(_board_center_x(), v.y * 0.48) - sz * k * 0.5
		_summary.position = at.clamp(Vector2(12, 12), (v - sz * k - Vector2(12, 12)).max(Vector2(12, 12))).round()


# --- Zugwechsel zu einem Computer ------------------------------------------------------

## Kurzes Farbband in Volksfarbe quer über das Bild mit Medaillon und „Name ist am Zug“.
func show_turn(p: int, secs: float) -> void:
	hide_turn()
	if fx.game == null or p < 0:
		return
	_count("turn")
	var band := turn_band(fx.game, p, _name(p))
	fx._root.add_child(band)
	_band = band
	_band_left = maxf(secs, 0.3)
	band.modulate.a = 0.0
	_place_band()


## Farbband „… ist am Zug“ quer übers Bild: Wappen und Name in der Farbe des Volks. Gemeinsamer Baustein, auch
## für den Archipel-Modus (a_base_hud.gd). game braucht players[p] mit color(), people_id und people.
static func turn_band(game, p: int, who: String) -> PanelContainer:
	var col: Color = game.players[p].color()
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
	row.add_theme_constant_override("separation", UiTheme.GAP_L)
	band.add_child(row)
	row.add_child(RollStage._crest(game, p, 48.0))
	row.add_child(_text(who + " ist am Zug", UiTheme.FS_HEADING, UiTheme.PARCHMENT, true))
	return band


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

## data: Recap.board() (scripts/game/recap.gd); kind = Gerätetyp für das Tastenbild.
func show_summary(data: Dictionary, kind: String) -> void:
	hide_summary()
	hide_action()
	hide_turn()
	_count("summary")
	var made := summary_panel(fx.game, data, short_name, kind, fx.reduced())
	_summary_dim = made.dim
	_summary_head = made.head
	_summary = made.panel
	fx._root.add_child(_summary_dim)
	fx._root.add_child(_summary)
	made.fill.call()
	update(0.0)


## Tafel „Seit deinem Zug“ als gemeinsamer Baustein beider Spiele: Ereignis-Band als Kopf über einer randlosen
## Holzfläche; das Spiel dahinter tritt zurück. Liefert {dim, panel, head, fill}: dim und panel hängt der Aufrufer
## in den Baum, danach fill.call() (füllt die Tafel, erst im Baum stimmen die Schriftgrößen).
## icons: (Gut) -> Texture2D für den Archipel-Modus (recap_board.gd).
static func summary_panel(game, data: Dictionary, names: Callable, kind: String, reduced: bool, icons := Callable()) -> Dictionary:
	var dim := ColorRect.new()
	dim.color = Color(UiTheme.WOOD_DARK, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := VBoxContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_constant_override("separation", -15)
	var head := EventRibbon.new()
	head.reduced = reduced
	head.centered = true
	head.title = "Seit deinem Zug"
	head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	head.z_index = 1
	head.play(1000000.0, 0.15, 0.2)
	panel.add_child(head)
	var body := PanelContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_stylebox_override("panel", RollStage._soft_box())
	panel.add_child(body)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", UiTheme.GAP_L)
	body.add_child(col)
	var fill := func() -> void:
		var board := RecapBoard.new()
		board.icons = icons
		col.add_child(board)
		board.setup(game, data, names, not reduced)
		var foot := HBoxContainer.new()
		foot.alignment = BoxContainer.ALIGNMENT_CENTER
		foot.add_child(KeyHints.make(kind, "A: weiter"))
		col.add_child(foot)
	return {"dim": dim, "panel": panel, "head": head, "fill": fill}


## Kurzer Name: bei Computern nur das Volk („Waldläufer“), sonst der Spielername.
func short_name(p: int) -> String:
	return _name(p).trim_prefix("Computer – ")


## Tafel fürs Abdeckbild zu zweit an einem Gerät: Überschrift und Inhalt, verkleinert, bis sie in max_size passt.
## host hängt die Tafel in den Baum (vor dem Füllen, damit die Schriftgrößen stimmen).
func cover_summary(data: Dictionary, host: Callable, max_size: Vector2) -> void:
	var slot := Control.new()
	slot.name = "SeitDeinemZug"
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	host.call(slot)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	slot.add_child(col)
	var title := _text("Seit deinem Zug", UiTheme.FS_LEAD, UiTheme.GOLD.lightened(0.25), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var board := RecapBoard.new()
	col.add_child(board)
	board.setup(fx.game, data, short_name, not fx.reduced())
	var sz := col.get_combined_minimum_size()
	var k := minf(1.0, minf(max_size.x / sz.x, max_size.y / sz.y))
	col.size = sz
	col.scale = Vector2.ONE * k
	slot.custom_minimum_size = sz * k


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
	for c in [_summary, _summary_dim]:
		if is_instance_valid(c):
			c.queue_free()
	_summary = null
	_summary_dim = null
	_summary_head = null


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
