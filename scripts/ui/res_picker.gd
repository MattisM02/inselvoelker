extends PanelContainer
## Rohstoffauswahl, nur über handle(cmd) bedient.
## Modus "single": einen Rohstoff wählen (links/rechts, A).
## Modus "counts": Mengen je Rohstoff (links/rechts wählen, hoch/runter ändern, A bestätigen).

const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")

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


func _init() -> void:
	custom_minimum_size = Vector2(340, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 22)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 4)
	box.add_child(_row)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 18)
	box.add_child(_status)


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


func _valid() -> bool:
	if mode == "single":
		return _enabled[_index]
	var t := Res.total(_counts)
	return t == _required if _required >= 0 else t >= 1


func _render() -> void:
	for c in _row.get_children():
		c.queue_free()
	for i in Res.COUNT:
		# Nicht wählbar: Kachel deckend zurücknehmen statt durchsichtig, damit der Text lesbar bleibt.
		var muted: bool = mode != "counts" and not _enabled[i]
		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", UITheme.res_tile(Res.COLORS[i], i == _index, 3, muted))
		cell.custom_minimum_size = Vector2(64, 0)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var ic := TextureRect.new()
		ic.texture = Res.icon(i)
		ic.custom_minimum_size = Vector2(32, 32)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if muted:
			ic.modulate = Color(1, 1, 1, 0.45)
		v.add_child(ic)
		var lbl := Label.new()
		lbl.text = Res.NAMES[i]
		UITheme.res_text(lbl, 16 if Res.NAMES[i].length() > 5 else 18, Res.COLORS[i], muted)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(lbl)
		var val := Label.new()
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if mode == "counts":
			val.text = str(_counts[i])
			UITheme.res_text(val, 26, Res.COLORS[i])
		else:
			val.text = str(_info[i])
			UITheme.res_text(val, 18, Res.COLORS[i], muted)
		v.add_child(val)
		cell.add_child(v)
		_row.add_child(cell)
	if mode == "counts":
		var t := Res.total(_counts)
		var need := ("%d von %d" % [t, _required]) if _required >= 0 else ("%d gewählt" % t)
		_status.text = "%s · Hoch/Runter ändern · A bestätigen · Klick auf Rohstoff +1, Rechtsklick −1, daneben bestätigen" % need
	else:
		_status.text = "Links/Rechts wählen · A bestätigen"
	if cancellable:
		_status.text += " · B zurück"
	_status.text = ControllerType.hint_text(kind, _status.text)


## Maus: markiert den Rohstoff unter dem Zeiger. Einzelwahl: Klick wählt ihn. Mengen: Linksklick auf den
## Rohstoff erhöht um 1, Rechtsklick verringert um 1 (hover_alt), ein Klick auf die Tafel daneben bestätigt.
## Liefert den Befehl, den ein Linksklick dort auslöst (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	var i := Pointer.index_at(_row, pos)
	if i < 0 or i >= Res.COUNT:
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
