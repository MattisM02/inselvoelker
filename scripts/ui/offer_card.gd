extends VBoxContainer
## Inhalt der Tafel „Handelsangebot“ für den Empfänger, in beiden Spielmodi gleich (klassisch in hud.gd, Archipel
## in a_trade.gd). Links der Anbieter, rechts du; Karten und Pfeile zeigen, was wohin geht.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Res = preload("res://scripts/core/res.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")

const CARD := Vector2(52, 72)
const LANE_W := 340.0
const SLIDE := 28.0

## {&"accept": Knopf, &"back": Knopf}
var buttons := {}
var _hovered := &""


## from_pl/to_pl: PlayerState. have: Hand des Empfängers; er bekommt give und gibt want.
## you: Beschriftung des Empfängers („Du“; auf dem Sofa sein Name, damit klar ist, wer gefragt ist).
func setup(from_pl, to_pl, have: Array, give: Array, want: Array, can_pay: bool, kind: String, you := "Du") -> void:
	add_theme_constant_override("separation", 8)
	alignment = BoxContainer.ALIGNMENT_CENTER
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", UITheme.GAP_L)
	top.add_child(_who(from_pl, from_pl.display_name()))
	var lanes := VBoxContainer.new()
	lanes.add_theme_constant_override("separation", UITheme.GAP_L)
	lanes.custom_minimum_size = Vector2(LANE_W, 0)
	lanes.add_child(_lane(give, true))
	lanes.add_child(_lane(want, false))
	top.add_child(lanes)
	top.add_child(_who(to_pl, you))
	add_child(top)
	add_child(_hand(have, give, want))
	if not can_pay:
		var warn := HBoxContainer.new()
		warn.name = "NichtBezahlbar"
		warn.alignment = BoxContainer.ALIGNMENT_CENTER
		warn.add_theme_constant_override("separation", 6)
		warn.add_child(SymbolIcon.make("achtung", 24))
		warn.add_child(UITheme.label("Nicht genug Rohstoffe", "small", UITheme.PARCHMENT))
		add_child(warn)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", UITheme.GAP_XXL)
	buttons = {
		&"accept": _button("haken_hell", "Annehmen", &"accept", can_pay, kind),
		&"back": _button("kreuz_hell", "Ablehnen", &"back", true, kind),
	}
	row.add_child(buttons[&"accept"])
	row.add_child(buttons[&"back"])
	add_child(row)


## Eine Reihe des Angebots in neutralem Rahmen. incoming (du bekommst): Karten links beim Anbieter, Pfeil
## nach rechts zu dir. Sonst (du gibst): Karten rechts bei dir, Pfeil nach links zum Anbieter.
## Die Reihe gleitet beim Öffnen einmal ein Stück in Pfeilrichtung und zurück.
func _lane(amounts: Array, incoming: bool) -> Control:
	var pc := PanelContainer.new()
	pc.name = "Bekommen" if incoming else "Geben"
	pc.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.BRASS, UITheme.R_L))
	var clip := Control.new()
	clip.custom_minimum_size = Vector2(LANE_W - 24, CARD.y + 4)
	pc.add_child(clip)
	var h := HBoxContainer.new()
	h.name = "Reihe"
	h.add_theme_constant_override("separation", 6)
	clip.add_child(h)
	var cards: Array = []
	for r in amounts.size():
		if int(amounts[r]) > 0:
			cards.append(GameCard.res_card(r, int(amounts[r]), CARD))
	if cards.is_empty():
		cards.append(SymbolIcon.make("kreuz_hell", 30))
	var arrow := SymbolIcon.make("pfeil" if incoming else "pfeil_links", 40)
	arrow.name = "Pfeil"
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if incoming:
		for c in cards:
			h.add_child(c)
		h.add_child(arrow)
	else:
		h.add_child(arrow)
		for c in cards:
			h.add_child(c)
	h.size = h.get_combined_minimum_size()
	var rest := clip.custom_minimum_size.x - h.size.x
	var home := Vector2(0.0 if incoming else maxf(rest, 0.0), 2)
	h.position = home
	pc.set_meta("home", home)
	pc.tooltip_text = "Du bekommst" if incoming else "Du gibst"
	# Einmal kurz in Pfeilrichtung gleiten (zum Empfänger) und zurück.
	var dir := 1.0 if incoming else -1.0
	var shift := clampf(rest, 0.0, SLIDE) * dir
	if shift != 0.0:
		h.ready.connect(func():
			var t := h.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_interval(0.25)
			t.tween_property(h, "position:x", home.x + shift, UITheme.T_SLOW)
			t.tween_property(h, "position:x", home.x, UITheme.T_SLOW), CONNECT_ONE_SHOT)
	return pc


## Deine Karten „jetzt → danach“ je Rohstoff, neutral; fehlt etwas: Karte ausgegraut mit Warnzeichen.
func _hand(have: Array, give: Array, want: Array) -> Control:
	var row := HBoxContainer.new()
	row.name = "Hand"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	for r in have.size():
		# Waren (Archipel) nur, wenn es um sie geht.
		if r >= Res.COUNT and int(give[r]) + int(want[r]) == 0:
			continue
		var before := int(have[r])
		var after := before + int(give[r]) - int(want[r])
		var v := VBoxContainer.new()
		v.name = "Res%d" % r
		v.add_theme_constant_override("separation", 2)
		var stack := Control.new()
		stack.custom_minimum_size = Vector2(40, 54)
		stack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var card = GameCard.res_card(r, before, Vector2(40, 54))
		card.caption = "-"  # die Zahl steht darunter, wie im Handel
		card.dim = after < 0 or (before == 0 and after == 0)
		stack.add_child(card)
		if after < 0:
			var w := SymbolIcon.make("achtung", 20)
			w.name = "Fehlt"
			w.position = Vector2(26, -8)
			w.size = Vector2(20, 20)
			stack.add_child(w)
		v.add_child(stack)
		var t := str(before)
		if after != before:
			t = "%d → %s" % [before, str(after) if after >= 0 else "–"]
		var l := UITheme.label(t, "small", UITheme.PARCHMENT if after != before else UITheme.PARCHMENT_DIM)
		l.name = "Nachher"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(56, 0)
		v.add_child(l)
		row.add_child(v)
	return row


## Großer Symbolknopf mit Tastenbild; gesperrt (nicht bezahlbar) matt mit rotem Kreuz.
func _button(sym: String, text: String, cmd: StringName, enabled: bool, kind: String) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.name = str(cmd)
	# 216 breit: Tastenbild, Symbol und Wort haben links und rechts gleich viel Luft (bei 170 stieß das Wort an den Rand).
	pc.custom_minimum_size = Vector2(216, 64)
	pc.set_meta("enabled", enabled)
	# Kartentisch: Annehmen in Moos, Ablehnen in Siegellack.
	pc.set_meta("role", "ja" if cmd == &"accept" else "nein")
	pc.add_theme_stylebox_override("panel", UITheme.button_box("normal" if enabled else "disabled", UITheme.R_L, str(pc.get_meta("role"))))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	pc.add_child(h)
	h.add_child(ButtonGlyph.make(kind, cmd, UITheme.KEY_GLYPH_LARGE))
	var icon := SymbolIcon.make(sym, 34, not enabled)
	h.add_child(icon)
	var l := UITheme.label(text, "body", UITheme.PARCHMENT if enabled else UITheme.PARCHMENT_DIM)
	h.add_child(l)
	if not enabled:
		pc.tooltip_text = "Nicht genug Rohstoffe"
		pc.modulate = Color(1, 1, 1, 0.75)
	return pc


## Maus über dem Angebot: &"accept"/&"back" über dem jeweiligen Knopf (Annehmen nur, wenn bezahlbar),
## sonst &"". Hebt den Knopf unter der Maus hervor.
func hover(pos: Vector2) -> StringName:
	var hit := &""
	for cmd in buttons:
		var b: Control = buttons[cmd]
		if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(pos) and b.get_meta("enabled", true):
			hit = cmd
	if hit != _hovered:
		_hovered = hit
		for cmd in buttons:
			var b: Control = buttons[cmd]
			if is_instance_valid(b):
				var on: bool = b.get_meta("enabled", true)
				b.add_theme_stylebox_override("panel", UITheme.button_box("focus" if cmd == hit else ("normal" if on else "disabled"), UITheme.R_L, str(b.get_meta("role", "neutral"))))
	return hit


## Medaillon mit Namen darunter (Angebot); name: Beschriftung (z. B. „Du“).
func _who(p, name := "") -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var m = Medallion.make(p.people_id, p.color(), 72)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(m)
	var l := UITheme.label(name if name != "" else p.display_name(), "small")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v
