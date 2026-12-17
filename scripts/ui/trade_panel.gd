extends PanelContainer
## Handelsfenster mit Mitspielern: Geben, Nehmen und Partner in einem Bild, bedient über handle(cmd).
## Links/Rechts wählt einen Rohstoff oder (ganz rechts) die Partner. Hoch = „davon möchte ich mehr“, Runter =
## „davon gebe ich mehr“; bei den Partnern wechseln Hoch/Runter zwischen „An alle“ und den Mitspielern.
## A bietet an, X nimmt den angezeigten Gegenvorschlag an, B schließt. Maus: Klick auf eine Karte +1, Rechtsklick −1.
## Alle Flächen entstehen einmal in setup() und ändern danach nur ihren Inhalt (feste Knöpfe, docs/stil.md).

const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")

## Angebot an die Spieler to (Reihenfolge = wer zuerst gefragt wird).
signal offered(to: Array, give: Array, want: Array)
signal counter_taken(to: int, give: Array, want: Array)
signal cancelled
## A ohne gültiges Angebot (für den Ton); der Grund steht im Fenster.
signal refused(reason: String)

const ALL := -1
const CARD := Vector2(50, 68)
const COL_W := 62.0
const LABEL_W := 116.0
const PARTNER_W := 286.0
const ROW_H := 42.0
const STRIP_H := 44.0
const HINT := "Links/Rechts: wählen · Hoch: möchte ich · Runter: gebe ich"
const HINT_PARTNER := "Links/Rechts: wählen · Hoch/Runter: wem anbieten"

var kind := "generic"
## Je Rohstoff: > 0 möchte ich, < 0 gebe ich.
var net: Array = [0, 0, 0, 0, 0]
var target := ALL
## 0–4 Rohstoff, 5 Partner.
var index := 0
var _hand: Array = []
var _cap: Array = []
## [{id, name, people, color, can_pay: Callable(want) -> bool}]
var _partners: Array = []
## Antworten dieses Zugs je Spieler: {"give", "want" (abgelehntes Angebot), "reason", "counter": {give, want}}.
var _answers := {}
## Wer das Angebot gerade prüft (Fenster nur Anzeige), -1 = niemand.
var _waiting := -1
var _msg := ""

var _want_cards: Array = []
var _give_cards: Array = []
var _have: Array = []
var _rows: Array = []  # [{id, box, status}]
var _strip: HBoxContainer
var _offer_btn: PanelContainer
var _offer_label: Label
var _back_btn: PanelContainer
var _counter_btn: PanelContainer
var _keys: HBoxContainer
var _keys_sig := ""
var _hovered: Control
## Partnerzeile unter der Maus (Klick = &"pick").
var _hover_target := ALL


## hand: eigene Karten. cap: Höchstmenge je Rohstoff, die man sich wünschen kann. state: {net, target, index, answers}
## vom letzten Mal (leer = neu). waiting: Spieler, der gerade prüft.
func setup(hand: Array, cap: Array, partners: Array, state: Dictionary, waiting := -1) -> void:
	_hand = hand
	_cap = cap
	_partners = partners
	_waiting = waiting
	_answers = state.get("answers", {})
	index = int(state.get("index", 0))
	target = int(state.get("target", ALL))
	if partners.size() == 1:
		target = int(partners[0].id)
	var old: Array = state.get("net", Res.empty())
	for r in Res.COUNT:
		net[r] = clampi(int(old[r]), -int(hand[r]), int(cap[r]))
	_build()
	_update()


func give() -> Array:
	return net.map(func(n): return maxi(0, -n))


func want() -> Array:
	return net.map(func(n): return maxi(0, n))


## Was das Fenster beim nächsten Öffnen wieder zeigen soll.
func state() -> Dictionary:
	return {"net": net.duplicate(), "target": target, "index": index, "answers": _answers}


# --- Aufbau ---------------------------------------------------------------------

func _build() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 18)
	box.add_child(main)

	var grid := VBoxContainer.new()
	grid.add_theme_constant_override("separation", 6)
	main.add_child(grid)
	grid.add_child(_lane("Du möchtest", "pfeil_links", _want_cards))
	grid.add_child(_lane("Du gibst", "pfeil", _give_cards))
	var have_row := HBoxContainer.new()
	have_row.add_theme_constant_override("separation", 0)
	have_row.add_child(_fixed_label("Du hast", LABEL_W, HORIZONTAL_ALIGNMENT_LEFT, UITheme.PARCHMENT_DIM))
	for r in Res.COUNT:
		var l := _fixed_label("", COL_W, HORIZONTAL_ALIGNMENT_CENTER, UITheme.PARCHMENT_DIM)
		have_row.add_child(l)
		_have.append(l)
	grid.add_child(have_row)

	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 5)
	main.add_child(side)
	if _partners.size() > 1:
		side.add_child(_partner_row({"id": ALL, "name": "An alle"}))
	for p in _partners:
		side.add_child(_partner_row(p))

	_strip = HBoxContainer.new()
	_strip.name = "Antwort"
	_strip.add_theme_constant_override("separation", 6)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	box.add_child(line)
	var slot := UITheme.fixed_slot(_strip, STRIP_H)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(slot)
	_counter_btn = _button("Annehmen", &"x", 150.0)[0]
	line.add_child(_counter_btn)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	box.add_child(foot)
	_keys = HBoxContainer.new()
	_keys.add_theme_constant_override("separation", 5)
	var keys_slot := UITheme.fixed_slot(_keys, ROW_H)
	keys_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(keys_slot)
	_back_btn = _button("Zurück", &"back", 120.0)[0]
	foot.add_child(_back_btn)
	var b := _button("Anbieten", &"accept", 150.0)
	_offer_btn = b[0]
	_offer_label = b[1]
	foot.add_child(_offer_btn)


## Beschriftung links, daneben fünf Rohstoffkarten in festen Spalten.
func _lane(text: String, symbol: String, cards: Array) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	var head := HBoxContainer.new()
	head.custom_minimum_size = Vector2(LABEL_W, 0)
	head.add_theme_constant_override("separation", 4)
	head.add_child(SymbolIcon.make(symbol, 22))
	head.add_child(_fixed_label(text, LABEL_W - 30, HORIZONTAL_ALIGNMENT_LEFT, UITheme.PARCHMENT))
	h.add_child(head)
	for r in Res.COUNT:
		var cell := CenterContainer.new()
		cell.custom_minimum_size = Vector2(COL_W, CARD.y + 8)
		cell.tooltip_text = Res.NAMES[r]
		var card = GameCard.res_card(r, 0, CARD)
		cell.add_child(card)
		h.add_child(cell)
		cards.append(card)
	return h


func _partner_row(p: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(PARTNER_W, ROW_H)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	pc.add_child(h)
	if int(p.id) == ALL:
		h.add_child(SymbolIcon.make("handel", 28))
	else:
		h.add_child(Medallion.make(str(p.people), p.color, 28.0))
	h.add_child(_fixed_label(str(p.name), 104.0, HORIZONTAL_ALIGNMENT_LEFT, UITheme.PARCHMENT))
	var status := _fixed_label("", 100.0, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.PARCHMENT_DIM)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(status)
	_rows.append({"id": int(p.id), "box": pc, "status": status})
	return pc


func _fixed_label(text: String, width: float, align: HorizontalAlignment, color: Color) -> Label:
	var l := UITheme.label(text, "small", color)
	l.custom_minimum_size.x = width
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.fit_text(l, UITheme.fs(UITheme.FS_SMALL), 11)
	return l


## [Knopf, Beschriftung]; feste Breite, der Text passt sich ein.
func _button(text: String, cmd: StringName, width: float) -> Array:
	var pc := PanelContainer.new()
	pc.name = "Knopf_" + str(cmd)
	pc.custom_minimum_size = Vector2(width, ROW_H)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	pc.add_child(h)
	h.add_child(ButtonGlyph.make(kind, cmd, 24.0))
	var l := _fixed_label(text, 60.0, HORIZONTAL_ALIGNMENT_CENTER, UITheme.PARCHMENT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return [pc, l]


# --- Anzeige --------------------------------------------------------------------

func _update() -> void:
	var gv := give()
	var wt := want()
	for r in Res.COUNT:
		_card(_want_cards[r], wt[r], int(_cap[r]) <= 0, index == r and gv[r] == 0)
		_card(_give_cards[r], gv[r], int(_hand[r]) <= 0, index == r and wt[r] == 0)
		var after: int = int(_hand[r]) + net[r]
		UITheme.set_fit_text(_have[r], str(_hand[r]) if net[r] == 0 else "%d → %d" % [_hand[r], after])
		_have[r].add_theme_color_override("font_color", UITheme.PARCHMENT if net[r] != 0 else UITheme.PARCHMENT_DIM)
	for row in _rows:
		var on: bool = row.id == target
		var box := UITheme.row_box(on)
		if on and index != Res.COUNT:
			# Gewählt, aber der Cursor steht auf den Rohstoffen: Goldrand ohne Schein.
			box = box.duplicate()
			box.shadow_size = 0
		row.box.add_theme_stylebox_override("panel", box)
		UITheme.set_fit_text(row.status, _status(int(row.id)))
	_show_strip()
	UITheme.set_fit_text(_offer_label, "Allen anbieten" if target == ALL else "Anbieten")
	_style_buttons()
	var keys := HINT_PARTNER if index == Res.COUNT else HINT
	if _keys_sig != kind + keys:
		_keys_sig = kind + keys
		KeyHints.fill(_keys, kind, keys, 20.0, 15)


func _card(card, n: int, locked: bool, sel: bool) -> void:
	card.count = n
	card.caption = "" if n > 0 else "-"
	card.dim = n == 0
	card.modulate.a = 0.45 if locked and n == 0 else 1.0
	card.selected = sel
	card.refresh()


func _style_buttons() -> void:
	var ok := _waiting < 0 and block_reason() == ""
	_offer_btn.add_theme_stylebox_override("panel", UITheme.primary_box("disabled" if not ok else "hover" if _hovered == _offer_btn else "normal"))
	_offer_label.add_theme_color_override("font_color", UITheme.INK if ok else UITheme.PARCHMENT_DIM)
	_back_btn.add_theme_stylebox_override("panel", UITheme.button_box("hover" if _hovered == _back_btn else "normal"))
	_counter_btn.add_theme_stylebox_override("panel", UITheme.button_box("hover" if _hovered == _counter_btn else "normal"))
	_counter_btn.modulate.a = 0.0 if counter().is_empty() else 1.0


## Kurzer Stand neben dem Namen: prüft, kann nicht zahlen, abgelehnt, Gegenvorschlag.
func _status(id: int) -> String:
	if id == ALL:
		return ""
	if id == _waiting:
		return "prüft\u00a0…"
	if Res.total(want()) > 0 and not _can_pay(id):
		return "✗ kann nicht zahlen"
	if _declined(id):
		return "Gegenvorschlag" if not _answers[id].get("counter", {}).is_empty() else "✗ lehnt ab"
	return ""


## Streifen unter den Karten: Meldung, Gegenvorschlag oder Grund der Absage.
func _show_strip() -> void:
	for c in _strip.get_children():
		_strip.remove_child(c)
		c.queue_free()
	var c := counter()
	if _msg != "":
		_strip.add_child(_strip_text(_msg, true))
	elif not c.is_empty():
		var p := _partner(int(c.to))
		_strip.add_child(Medallion.make(str(p.people), p.color, 30.0))
		_strip.add_child(_strip_text("%s schlägt vor: Du gibst" % p.name))
		_add_amounts(c.give)
		_strip.add_child(_strip_text("und bekommst"))
		_add_amounts(c.want)
	else:
		for id in _asked():
			if _declined(id) and str(_answers[id].reason) != "":
				_strip.add_child(_strip_text("%s %s." % [_partner(id).name, _answers[id].reason]))
				break


func _strip_text(text: String, warn := false) -> Label:
	var l := UITheme.label(text, "small", UITheme.WARN if warn else UITheme.PARCHMENT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _add_amounts(a: Array) -> void:
	for r in Res.COUNT:
		if a[r] > 0:
			var l := UITheme.label(str(a[r]), "number")
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_strip.add_child(l)
			_strip.add_child(SymbolIcon.make("res:%d" % r, 28))


# --- Regeln ---------------------------------------------------------------------

func _partner(id: int) -> Dictionary:
	for p in _partners:
		if int(p.id) == id:
			return p
	return {}


func _can_pay(id: int) -> bool:
	return bool(_partner(id).can_pay.call(want()))


## Hat id genau dieses Angebot schon abgelehnt?
func _declined(id: int) -> bool:
	var a: Dictionary = _answers.get(id, {})
	return not a.is_empty() and a.give == give() and a.want == want()


## An wen sich das Angebot richtet.
func _asked() -> Array:
	return _partners.map(func(p): return int(p.id)) if target == ALL else [target]


## Wer wirklich gefragt wird: kann zahlen und hat dieses Angebot noch nicht abgelehnt.
func recipients() -> Array:
	return _asked().filter(func(id): return _can_pay(id) and not _declined(id))


## Warum A gerade nichts anbietet ("" = es geht).
func block_reason() -> String:
	var g := Res.total(give())
	var w := Res.total(want())
	if g == 0 and w == 0:
		return "Wähle, was du möchtest und was du dafür gibst."
	if w == 0:
		return "Was möchtest du dafür?"
	if g == 0:
		return "Du musst auch etwas geben."
	if not _asked().any(_can_pay):
		return "✗ Niemand kann das bezahlen." if target == ALL else "✗ %s kann das nicht bezahlen." % _partner(target).name
	if recipients().is_empty():
		return "Schon abgelehnt – ändere dein Angebot."
	return ""


## Angezeigter Gegenvorschlag {to, give, want}: bei „An alle“ der billigste. {} = keiner.
func counter() -> Dictionary:
	var best := {}
	if _waiting >= 0:
		return best
	for id in _asked():
		var c: Dictionary = _answers.get(id, {}).get("counter", {})
		if not c.is_empty() and (best.is_empty() or Res.total(c.give) - Res.total(c.want) < Res.total(best.give) - Res.total(best.want)):
			best = {"to": id, "give": c.give, "want": c.want}
	return best


# --- Eingaben -------------------------------------------------------------------

func handle(cmd: StringName) -> void:
	if _waiting >= 0:
		return
	_msg = ""
	match cmd:
		&"left", &"right":
			index = wrapi(index + (1 if cmd == &"right" else -1), 0, Res.COUNT + 1)
		&"up", &"down":
			var d := 1 if cmd == &"up" else -1
			if index == Res.COUNT:
				var ids: Array = _rows.map(func(row): return row.id)
				target = ids[wrapi(ids.find(target) - d, 0, ids.size())]
			else:
				_change(net[index] + d)
		# Maus: Klick auf eine Karte der jeweiligen Reihe.
		&"want_more":
			_change(maxi(net[index], 0) + 1)
		&"want_less", &"give_less":
			if (net[index] > 0) == (cmd == &"want_less"):
				_change(net[index] - signi(net[index]))
		&"give_more":
			_change(mini(net[index], 0) - 1)
		&"pick":
			target = _hover_target
			index = Res.COUNT
		&"x":
			var c := counter()
			if not c.is_empty():
				counter_taken.emit(c.to, c.give, c.want)
				return
		&"accept":
			_msg = block_reason()
			if _msg == "":
				offered.emit(recipients(), give(), want())
				return
			refused.emit(_msg)
		&"back":
			cancelled.emit()
			return
	_update()


func _change(n: int) -> void:
	if n > _cap[index]:
		_msg = "Mehr %s hat niemand." % Res.NAMES[index] if _cap[index] > 0 else "Niemand hat %s." % Res.NAMES[index]
	elif -n > _hand[index]:
		_msg = "Mehr %s hast du nicht." % Res.NAMES[index] if _hand[index] > 0 else "Du hast kein %s." % Res.NAMES[index]
	else:
		net[index] = n


## Maus: markiert die Karte unter dem Zeiger und liefert den Befehl für den Linksklick (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	var cmd := &""
	var hit: Control = null
	for b in [[_offer_btn, &"accept"], [_back_btn, &"back"], [_counter_btn, &"x"]]:
		if Pointer.over(b[0], pos) and (b[0] != _counter_btn or not counter().is_empty()):
			hit = b[0]
			cmd = b[1]
	if hit != _hovered:
		_hovered = hit
		_style_buttons()
	if cmd != &"":
		return cmd
	for row in _rows:
		if Pointer.over(row.box, pos):
			_hover_target = int(row.id)
			return &"pick"
	var at := _card_at(pos)
	if at.is_empty():
		return &""
	if index != at.res:
		index = at.res
		_update()
	return &"want_more" if at.want else &"give_more"


## Rechtsklick: auf einer Karte eine weniger, sonst „Zurück“.
func hover_alt(pos: Vector2) -> StringName:
	var at := _card_at(pos)
	if at.is_empty():
		return &""
	return &"want_less" if at.want else &"give_less"


## {res, want} der Karte unter pos oder {}.
func _card_at(pos: Vector2) -> Dictionary:
	for r in Res.COUNT:
		for cards in [_want_cards, _give_cards]:
			if Pointer.over(cards[r].get_parent(), pos):
				return {"res": r, "want": cards == _want_cards}
	return {}
