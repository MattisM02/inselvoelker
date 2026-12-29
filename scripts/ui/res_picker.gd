extends PanelContainer
## Rohstoffauswahl, nur über handle(cmd) bedient.
## Modus "single": einen Rohstoff wählen (links/rechts, A).
## Modus "counts": Mengen je Rohstoff (links/rechts wählen, hoch/runter ändern, A bestätigen).

const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const TouchScale = preload("res://scripts/ui/touch_scale.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")

## Rohstoffkarte im Dialog (Pixel bei 720 Zeilen).
const CARD := Vector2(52, 70)

signal confirmed(value)
signal cancelled

var mode := "single"
var cancellable := true
## Controller-Typ des Bedienenden: Tasten in der Statuszeile in seiner Beschriftung.
var kind := "generic"
var _enabled: Array = [true, true, true, true, true]
var _info: Array = ["", "", "", "", ""]
var _max: Array = [0, 0, 0, 0, 0]
var _counts: Array = [0, 0, 0, 0, 0]
var _required := -1  # genaue Summe; -1 = mindestens 1
var _index := 0
var _title: Label
var _row: HBoxContainer
var _status: Label
var _status_keys: HBoxContainer
var _status_sig := ""
var _need: Label
var _icon
var _medal
var _who: Label
## Mit Finger im Mengenmodus: je Rohstoff ein „−“-Feld unter der Karte (Karte antippen = +1, Feld = −1).
var _minus: Array = []
## Symbol vor der Überschrift (z. B. "sturm" beim Abwerfen, "pfeil" beim Geben); leer = keins.
var title_icon := "":
	set(v):
		title_icon = v
		if _icon != null:
			_icon.symbol = v
			_icon.visible = v != ""


func _init() -> void:
	custom_minimum_size = Vector2(380, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	_icon = SymbolIcon.make("", 30)
	_icon.visible = false
	head.add_child(_icon)
	# Wer diese Auswahl trifft (z. B. wer bei einer 7 abwirft): Porträt des Volks und Name (K-08).
	_medal = Medallion.new()
	_medal.custom_minimum_size = Vector2(52, 52)
	_medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_medal.visible = false
	head.add_child(_medal)
	var title_col := VBoxContainer.new()
	title_col.add_theme_constant_override("separation", 0)
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(title_col)
	_who = Label.new()
	_who.add_theme_font_override("font", UITheme.font_bold())
	_who.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	_who.add_theme_color_override("font_outline_color", UITheme.INK)
	_who.add_theme_constant_override("outline_size", 4)
	_who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_who.visible = false
	title_col.add_child(_who)
	_title = Label.new()
	_title.add_theme_font_override("font", UITheme.font_title())
	_title.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	_title.add_theme_color_override("font_color", UITheme.GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_child(_title)
	# Gewählte Menge (z. B. „3 / 7“) als Plakette rechts neben der Überschrift.
	var need_box := PanelContainer.new()
	need_box.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.GOLD, UITheme.R_L))
	_need = Label.new()
	_need.add_theme_font_override("font", UITheme.font_bold())
	_need.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	# Feste Breite: die Plakette wächst nicht mit der Zahl (Knöpfe/Überschrift bleiben stehen).
	need_box.custom_minimum_size = Vector2(88, 0)
	_need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.fit_text(_need, UITheme.FS_BODY)
	need_box.add_child(_need)
	head.add_child(need_box)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_row)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	_status.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	box.add_child(_status)
	_status.visible = false  # Text bleibt für Tests/Vorlesen; sichtbar sind die Tastenbilder
	_status_keys = HBoxContainer.new()
	_status_keys.name = "Tasten"
	_status_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_status_keys.add_theme_constant_override("separation", 6)
	box.add_child(_status_keys)


## Wer wählt: Porträt-Medaillon des Volks und Name in Volksfarbe über der Überschrift (statt des Symbols).
func set_chooser(people_id: String, color: Color, name_text: String) -> void:
	_medal.people_id = people_id
	_medal.color = color
	_medal.visible = true
	_icon.visible = false
	_who.text = name_text
	_who.add_theme_color_override("font_color", UITheme.people_text(color, UITheme.WOOD, 0.25))
	_who.visible = true


func chooser_text() -> String:
	return _who.text if _who.visible else ""


## enabled/info: je 5 Einträge. info ist ein kurzer Text unter dem Rohstoff (z. B. "4:1").
func setup_single(title: String, enabled: Array, info: Array, cancel := true) -> void:
	mode = "single"
	_title.text = title
	_enabled = enabled
	_info = info
	cancellable = cancel
	_index = 0
	for i in Res.COUNT:
		if _enabled[i]:
			_index = i
			break
	_render()


## Mengen kommen aus der eigenen Hand (Abwerfen): Unter jeder Karte steht wie im Handel, was man hat („3“) und was bleibt
## („3 → 2“). Sonst steht dort nur etwas, wenn der Vorrat knapp ist: „gewählt / höchstens“. Vor setup_counts setzen.
var from_hand := false


## max_each: Höchstmenge je Rohstoff. required: genaue Gesamtzahl oder -1 (mindestens 1).
func setup_counts(title: String, max_each: Array, required := -1, cancel := true) -> void:
	mode = "counts"
	_title.text = title
	_max = max_each
	_counts = Res.empty()
	_required = required
	cancellable = cancel
	_index = 0
	_render()


## Gewählte Mengen und Auswahl wieder einsetzen (Controller getrennt und übernommen: weiter, wo es war).
func restore(counts: Array, index: int) -> void:
	for i in mini(counts.size(), Res.COUNT):
		_counts[i] = clampi(int(counts[i]), 0, int(_max[i]))
	if _required >= 0:
		for i in range(Res.COUNT - 1, -1, -1):
			while Res.total(_counts) > _required and _counts[i] > 0:
				_counts[i] -= 1
	_index = clampi(index, 0, Res.COUNT - 1)
	_render()


func _valid() -> bool:
	if mode == "single":
		return _enabled[_index]
	var t := Res.total(_counts)
	return t == _required if _required >= 0 else t >= 1


static func _hand_text(before: int, after: int) -> String:
	return str(before) if before == after else "%d → %d" % [before, after]


func _render() -> void:
	for c in _row.get_children():
		c.queue_free()
	_minus = []
	var finger := mode == "counts" and TouchScale.finger()
	for i in Res.COUNT:
		# Rohstoff als Karte (UI-Kit): Symbol und Zahl, gewählt mit Goldrand und angehoben.
		var muted: bool = (mode != "counts" and not _enabled[i]) or (mode == "counts" and int(_max[i]) <= 0 and _counts[i] == 0)
		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		cell.tooltip_text = Res.NAMES[i]
		# Mit Finger auf kleinem Bild ist jede Karte mindestens 44 Punkte breit (die Lücke daneben bestätigt; am PC
		# unverändert).
		cell.custom_minimum_size.x = TouchScale.pitch_px((Engine.get_main_loop() as SceneTree).root)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		var card = GameCard.res_card(i, int(_counts[i]) if mode == "counts" else 0, CARD)
		card.dim = muted
		card.selected = i == _index
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if mode != "counts":
			card.caption = "-"
		v.add_child(card)
		var val := Label.new()
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
		# Hell ist nur, wovon schon etwas gewählt ist.
		var chosen: bool = mode == "counts" and int(_counts[i]) > 0
		val.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM if muted or (mode == "counts" and not chosen) else UITheme.PARCHMENT)
		if mode != "counts":
			val.text = str(_info[i])
		elif not from_hand:
			# Wie viel gewählt ist, steht schon auf der Karte und oben; leerer Vorrat ist blass.
			var scarce: bool = int(_max[i]) > 0 and (_required < 0 or int(_max[i]) < _required)
			val.text = "%d / %d" % [int(_counts[i]), int(_max[i])] if scarce else ""
		else:
			val.text = _hand_text(int(_max[i]), int(_max[i]) - int(_counts[i]))
			# Platz für den längsten Text: Die Karten rücken beim Wählen nicht.
			val.custom_minimum_size.x = ceilf(val.get_theme_font("font").get_string_size("%d → %d" % [int(_max[i]), int(_max[i])],
				HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(UITheme.FS_SMALL)).x) + 2.0
		v.add_child(val)
		if finger:
			v.add_child(_minus_chip(i))
		cell.add_child(v)
		_row.add_child(cell)
	var keys := ""
	if mode == "counts":
		var t := Res.total(_counts)
		_need.text = ("%d / %d" % [t, _required]) if _required >= 0 else str(t)
		_need.get_parent().visible = true
		_need.add_theme_color_override("font_color", UITheme.GOLD if _valid() else UITheme.PARCHMENT)  # neutral, ohne Grün
		keys = "Hoch/Runter: ändern · A: bestätigen"
	else:
		_need.get_parent().visible = false
		keys = "A: bestätigen"
	if cancellable:
		keys += " · B: zurück"
	_status.text = ControllerType.hint_text(kind, keys)
	if _status_sig != kind + keys:
		_status_sig = kind + keys
		KeyHints.fill(_status_keys, kind, keys, UITheme.KEY_GLYPH_SMALL, UITheme.FS_SMALL)


## „−“-Feld (Finger): immer da, bei Menge 0 gedämpft, damit nichts springt.
func _minus_chip(i: int) -> Control:
	var chip := PanelContainer.new()
	chip.name = "Minus%d" % i
	chip.custom_minimum_size = Vector2(maxf(CARD.x - 4.0, 40.0), 30)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.BRASS, UITheme.R_M))
	var l := Label.new()
	l.text = "−"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UITheme.font_bold())
	l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	l.add_theme_color_override("font_color", UITheme.GOLD if int(_counts[i]) > 0 else UITheme.PARCHMENT_DIM)
	chip.add_child(l)
	chip.modulate.a = 1.0 if int(_counts[i]) > 0 else 0.55
	_minus.append(chip)
	return chip


## Maus: markiert den Rohstoff unter dem Zeiger. Einzelwahl: Klick wählt ihn. Mengen: Linksklick auf den
## Rohstoff erhöht um 1, Rechtsklick verringert um 1 (hover_alt), ein Klick auf die Tafel daneben bestätigt.
## Liefert den Befehl, den ein Linksklick dort auslöst (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	for k in _minus.size():
		if is_instance_valid(_minus[k]) and not _minus[k].is_queued_for_deletion() and Pointer.over_target(_minus[k], pos):
			if k != _index:
				_index = k
				_render()
			return &"down"
	var i := Pointer.index_at(_row, pos)
	if i < 0:
		i = _gap_card(pos)
	if i < 0 or i >= Res.COUNT:
		# Klick auf einen Tastenhinweis wirkt wie dieser: „zurück“ bricht ab, „ändern“ tut nichts
		# (vorher bestätigte jeder Klick neben den Rohstoffen, auch der auf „zurück“).
		var hint := _hint_at(pos)
		if hint == &"back":
			return &"back" if cancellable else &""
		if hint == &"updown":
			return &""
		if mode == "counts" and Pointer.over(self, pos) and _valid():
			return &"accept"
		return &""
	if i != _index:
		_index = i
		_render()
	if mode == "counts":
		return &"up"
	if not _enabled[i]:
		return &""
	return &"accept"


## Finger: In der Lücke zwischen zwei Karten (und knapp darüber/darunter) gilt die nähere Karte, nicht „bestätigen“
## (sonst bestätigte ein Fingertipp daneben den Abwurf). Mit Maus -1 wie bisher.
func _gap_card(pos: Vector2) -> int:
	var router := get_node_or_null("/root/InputRouter")
	if router == null or not bool(router.touch_pointer):
		return -1
	return Pointer.nearest_in_row(_row, pos)


## Befehl des Tastenhinweises unter pos (&"back", &"updown", &"accept" …), &"" = keiner. Nach dem Befehl der
## Taste, nicht nach ihrem Text: Der wechselt mit Sprache und Schreibweise.
func _hint_at(pos: Vector2) -> StringName:
	for k in _status_keys.get_children():
		if k is Control and Pointer.over(k, pos):
			return k.get_meta("cmd", &"")
	return &""


## Rechtsklick an pos: über einem Rohstoff im Mengenmodus „verringern“ statt „Zurück“ (&"" = Zurück).
func hover_alt(pos: Vector2) -> StringName:
	if mode == "counts" and Pointer.index_at(_row, pos) >= 0:
		return &"down"
	return &""


func handle(cmd: StringName) -> void:
	match cmd:
		&"left":
			_index = wrapi(_index - 1, 0, Res.COUNT)
			_render()
		&"right":
			_index = wrapi(_index + 1, 0, Res.COUNT)
			_render()
		&"up":
			if mode == "counts" and _counts[_index] < _max[_index]:
				if _required < 0 or Res.total(_counts) < _required:
					_counts[_index] += 1
					_render()
		&"down":
			if mode == "counts" and _counts[_index] > 0:
				_counts[_index] -= 1
				_render()
		&"accept":
			if _valid():
				confirmed.emit(_index if mode == "single" else _counts.duplicate())
		&"back":
			if cancellable:
				cancelled.emit()
