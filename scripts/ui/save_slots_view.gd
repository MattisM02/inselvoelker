extends PanelContainer
## Spielstände als vier Karten (Hauptmenü „Spiel laden“ bzw. Auswahl „Welcher Platz wird überschrieben?“).
## Je Karte: Wappen der Völker mit offenen Siegpunkten, Zugnummer, Datum/Uhrzeit, Brett-Miniatur.
## Bedienung nur über handle(cmd): ⯇ ⯈ wählt, A lädt bzw. fragt nach dem Überschreiben (overwrite_requested),
## X fragt nach dem Löschen (delete_requested), B schließt. Beide Sicherheitsfragen zeigt das Menü als eigene Tafel
## mit vorausgewähltem „Nein“ (main_menu.gd).

signal chosen(slot: int)
signal closed
## X auf einem belegten Platz: Löschen erst nach der Sicherheitsfrage im Menü (main_menu.gd).
signal delete_requested(slot: int)
## A auf einem Platz in der Auswahl „welcher wird überschrieben?“: Überschreiben erst nach der Sicherheitsfrage im Menü.
signal overwrite_requested(slot: int)
## Passende Tastenhinweise für die Fußzeile des Menüs: [[Befehl, Text], ...].
signal hints_changed(pairs: Array)

const SaveSlots = preload("res://scripts/core/save_slots.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")

## Deckkraft eines freien Platzes beim Laden (nicht wählbar).
const FREE_ALPHA := 0.55
## Größe des Siegpunkt-Siegels unter jedem Wappen (wie auf der Spielertafel).
const SEAL_PX := 30.0

## "load" oder "overwrite"
var mode := "load"
## „Online fortsetzen“: nur Spielstände, in denen jemand online mitgespielt hat (die übrigen wie frei, ohne Löschen).
var only_online := false
var infos: Array = []
var index := 0
var _row: HBoxContainer
var _title: Label
var _cards: Array = []


func _init() -> void:
	UITheme.menu_panel(self)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	_title = UITheme.title_label("Spiel laden", UITheme.FS_HEADING)
	_title.draw.connect(UITheme.draw_head_divider.bind(_title))
	box.add_child(_title)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", UITheme.GAP_L)
	box.add_child(_row)


## Karten neu einlesen. select = Platz, der markiert sein soll (0 = erster sinnvoller).
func setup(view_mode := "load", select := 0) -> void:
	mode = view_mode
	infos = SaveSlots.read_all()
	index = 0
	if select > 0:
		index = select - 1
	else:
		for i in infos.size():
			if infos[i].status == "ok":
				index = i
				break
	# Laden: nie auf einem freien Platz stehen (z. B. nach dem Löschen), solange es einen belegten gibt.
	if mode == "load" and not infos.is_empty() and _skip(index):
		_step(1)
	_title.text = ("Online fortsetzen" if only_online else "Spiel laden") if mode == "load" else "Alle Plätze belegt – welcher wird überschrieben?"
	_render()


func current_slot() -> int:
	return index + 1


func handle(cmd: StringName) -> void:
	if infos.is_empty():
		return
	var info: Dictionary = infos[index]
	match cmd:
		&"left", &"up":
			_step(-1)
			Audio.play("ui_move", -6.0)
		&"right", &"down":
			_step(1)
			Audio.play("ui_move", -6.0)
		&"accept", &"start":
			if mode == "load":
				if info.status == "ok" and not _skip(index):
					chosen.emit(current_slot())
					return
				Audio.play("trade_no", -10.0)
			else:
				overwrite_requested.emit(current_slot())
				return
		&"x":
			if info.status != "empty" and not only_online:
				delete_requested.emit(current_slot())
				return
		&"back":
			closed.emit()
			return
		_:
			return
	_render()


## Nächste Karte in Richtung dir. Beim Laden werden freie Plätze übersprungen (dort gibt es nichts zu tun);
## beim Überschreiben ist jeder Platz ein Ziel.
func _step(dir: int) -> void:
	for n in range(1, infos.size() + 1):
		var i := wrapi(index + dir * n, 0, infos.size())
		if mode != "load" or not _skip(i):
			index = i
			return


## Beim Laden nicht wählbar: frei bzw. (online fortsetzen) ohne Online-Mitspieler.
func _skip(i: int) -> bool:
	return infos[i].status == "empty" or (only_online and not (infos[i].status == "ok" and bool(infos[i].meta.get("online", false))))


## Maus: Karte unter dem Zeiger markieren; ein Klick wirkt wie A. Freie Plätze beim Laden reagieren nicht.
func hover(pos: Vector2) -> StringName:
	for i in _cards.size():
		if mode == "load" and _skip(i):
			continue
		if Pointer.over(_cards[i], pos):
			if i != index:
				index = i
				_render()
			return &"accept"
	return &""


func _render() -> void:
	for c in _row.get_children():
		c.queue_free()
	_cards.clear()
	for i in infos.size():
		var card := _card(infos[i], i == index)
		_row.add_child(card)
		_cards.append(card)
	hints_changed.emit(key_hints())


## Tastenhinweise zum aktuellen Zustand: nur Tasten, die gerade etwas bewirken.
func key_hints() -> Array:
	var status: String = infos[index].status if not infos.is_empty() else "empty"
	var out: Array = []
	if mode != "load":
		out.append([&"accept", "Überschreiben"])
	elif status == "ok" and not _skip(index):
		out.append([&"accept", "Laden"])
	if status != "empty" and not only_online:
		out.append([&"x", "Löschen"])
	out.append([&"back", "Zurück" if mode == "load" else "Abbrechen"])
	return out


## Breite eines Namens unter dem Wappen (vier Zellen nebeneinander auf der Karte).
const NAME_W := 57.0


## Namen unter den Wappen: eine Zeile, bei großer Schrift kleiner bis zur Mindestschrift. Passt ein Name auch
## dann nicht („Spieler 1“ in 57 Pixel), bricht er zwischen den Wörtern auf zwei Zeilen um (nie im Wort; das
## längste Wort bestimmt die Schrift); alle Namen der Karte stehen dann unten bündig über ihren Punkten, damit
## die SP-Zeile gerade bleibt. Erst was auch so nicht passt, wird mit „…“ gekürzt.
static func _fit_names(names: Array[Label]) -> void:
	var font := UITheme.font_body()
	var hi := UITheme.fs(UITheme.FS_SMALL)
	var lines := 1
	var sizes: Array[int] = []
	for who in names:
		var shown := who.atr(who.text)
		var fs := hi
		while fs > UITheme.MIN_FONT and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > NAME_W:
			fs -= 1
		if font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > NAME_W and " " in shown:
			fs = hi
			while fs > UITheme.MIN_FONT and _widest_word(font, shown, fs) > NAME_W:
				fs -= 1
			lines = 2
		sizes.append(fs)
	for i in names.size():
		var who := names[i]
		who.add_theme_font_size_override("font_size", sizes[i])
		who.clip_text = true
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# Höhe der vollen Schriftgröße reservieren (wie fit_text), bei Umbruch für zwei Zeilen.
		# (Gemessen wie dort mit der Schrift, die das Label vor dem Einhängen meldet.)
		who.custom_minimum_size.y = ceilf(who.get_theme_font("font").get_height(hi))
		if lines == 2:
			who.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			who.autowrap_mode = TextServer.AUTOWRAP_WORD
			who.max_lines_visible = 2
			who.custom_minimum_size.y *= 2.0


static func _widest_word(font: Font, text: String, size: int) -> float:
	var widest := 0.0
	for word in text.split(" "):
		widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return widest


func _card(info: Dictionary, selected: bool) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(250, 330)
	card.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.GOLD if selected else UITheme.BRASS_DARK,
		UITheme.WOOD_LIGHT if selected else UITheme.WOOD, 4 if selected else 2))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var head := Label.new()
	head.text = "Platz %d" % int(info.slot)
	head.add_theme_font_override("font", UITheme.font_bold())
	head.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	head.add_theme_color_override("font_color", UITheme.FOCUS_TEXT if selected else UITheme.PARCHMENT)
	box.add_child(head)
	match str(info.status):
		"empty":
			# Beim Laden sagt die leere Karte es selbst; beim Überschreiben ist der freie Platz ein Ziel.
			if mode != "load":
				box.add_child(_center_label("Frei", UITheme.PARCHMENT_DIM))
			# Beim Laden treten freie Plätze zurück: Die Spielstände sind das Hellste auf der Tafel.
			if mode == "load" and not selected:
				card.modulate.a = FREE_ALPHA
			return card
		"broken", "newer":
			box.add_child(_center_label("⚠ Beschädigt" if info.status == "broken" else "Neuere Version", UITheme.WARN))
			var why := UITheme.label(str(info.get("err", "")), "small", UITheme.PARCHMENT_DIM)
			why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(why)
			return card
	var meta: Dictionary = info.meta
	# Online fortsetzen: Spielstände ohne Online-Mitspieler treten zurück wie freie Plätze.
	if only_online and not bool(meta.get("online", false)) and not selected:
		card.modulate.a = FREE_ALPHA
	var crests := GridContainer.new()
	crests.columns = 4
	crests.add_theme_constant_override("h_separation", 1)
	var pls: Array = meta.get("players", [])
	var names: Array[Label] = []
	for k in pls.size():
		var p: Dictionary = pls[k]
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		cell.custom_minimum_size.x = 57
		var tr := TextureRect.new()
		tr.texture = Crest.texture(str(p.get("people", "")))
		tr.custom_minimum_size = Vector2(48, 48)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(tr)
		# Spielername (ältere Spielstände ohne Namen: „Spieler N“), Computer „PC“; feste Breite, gekürzt.
		var who := Label.new()
		var bot := bool(p.get("bot", false))
		who.text = "PC" if bot else str(p.get("player", "Spieler %d" % (k + 1)))
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		who.custom_minimum_size.x = NAME_W
		who.add_theme_color_override("font_color", UITheme.GOLD if not bot else UITheme.PARCHMENT_DIM)
		cell.add_child(who)
		names.append(who)
		var vp := UITheme.seal_badge(str(int(p.get("vp", 0))), SEAL_PX)
		vp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(vp)
		crests.add_child(cell)
	_fit_names(names)
	box.add_child(crests)
	var preview := BoardPreview.new()
	preview.tiles = meta.get("tiles", [])
	preview.custom_minimum_size = Vector2(0, 130)
	box.add_child(preview)
	var turn := Label.new()
	turn.text = "Zug %d" % int(meta.get("turn", 0))
	turn.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	turn.add_theme_color_override("font_color", UITheme.PARCHMENT)
	box.add_child(turn)
	var when := Label.new()
	when.text = date_text(int(info.saved_at))
	when.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	when.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	box.add_child(when)
	if info.get("recovered", false):
		box.add_child(UITheme.label("Aus der Sicherung", "small", UITheme.WARN))
	return card


func _center_label(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	l.add_theme_color_override("font_color", col)
	return l


## "16.12.2026, 14:05" in Ortszeit.
static func date_text(unix: int) -> String:
	if unix <= 0:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%02d.%02d.%d, %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]


## Kleine Brett-Vorschau: Landfelder in Feldfarben.
class BoardPreview extends Control:
	var tiles: Array = []

	func _draw() -> void:
		if tiles.is_empty():
			return
		var pts: Array = []
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for t in tiles:
			var c: Vector2 = HexBoard.hex_center(Vector2i(int(t[0]), int(t[1])))
			pts.append(c)
			lo = lo.min(c)
			hi = hi.max(c)
		var span := (hi - lo) + Vector2(2.0, 2.0)
		var s := minf(size.x / span.x, size.y / span.y)
		var off := size * 0.5 - (lo + hi) * 0.5 * s
		for k in tiles.size():
			var col: Color = BoardView.TERRAIN_COLORS.get(str(tiles[k][2]), Color.GRAY)
			var poly := PackedVector2Array()
			for i in 6:
				poly.append(off + HexBoard.corner(pts[k], i) * s * 0.96)
			draw_colored_polygon(poly, col)
