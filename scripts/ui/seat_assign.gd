extends Control
## Geladene Partie: „Wer spielt welches Volk?“. Die Völker stehen fest; Geräte werden neu zugeordnet.
## Ein Gerät drückt A: es bekommt das erste freie Menschen-Volk (noch nicht bestätigt), ⯇ ⯈ wechselt zu einem
## anderen freien Volk, A bestätigt. Ein bestätigtes Gerät nimmt mit ⯅ ein weiteres Volk (zu zweit an einem
## Controller), B gibt das zuletzt genommene Volk wieder frei. Computer-Plätze bleiben Computer.
## Sind alle Menschen-Völker bestätigt, startet die Partie (done). B ohne eigenes Volk: zurück (cancelled).
## Y ändert den Namen des eigenen (zuletzt genommenen) Volks über die Bildschirmtastatur auf seiner Karte; alle
## anderen ordnen sich derweil weiter zu. Die Partie startet erst, wenn niemand mehr tippt.
## Online fortsetzen (net = true): Plätze früherer Gäste ("online") nimmt kein Gerät; sie warten auf ihren Gast.
## Fragt jemand an (net_ask), zeigt die Karte des passenden Platzes (gleicher Name, sonst der erste freie) die
## Anfrage: A nimmt an, B lehnt ab, ⯇ ⯈ wählt einen anderen freien Platz. X lässt für alle, die noch fehlen, den
## Computer übernehmen (noch einmal X: wieder warten).

signal done(seats: Array)
signal cancelled
## Online fortsetzen: Antwort auf die Anfrage key; seat = Platz, den der Gast bekommt.
signal net_answer(key: int, yes: bool, seat: int)

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const NameEntry = preload("res://scripts/ui/name_entry.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const TestSetup = preload("res://scripts/ui/test_setup.gd")
const BOT_DEVICE := -10

## Gespeicherte Plätze: [{people, bot, name}] in Sitzreihenfolge (name = Spielername, bei Computern leer).
var seats: Array = []
## Platz -> {device, locked}
var claims := {}
var _row: HBoxContainer
## Tastenzeile unter den Karten (Tastenbilder statt Satz); _kind = Gerät, das zuletzt gedrückt hat.
var _hint: HBoxContainer
var _kind := ""
var _finished := false
var _people_names := {}
## Offene Namenseingaben: Gerät -> {entry (NameEntry), seat (Platznummer)}.
var _editors := {}
## Online fortsetzen (siehe oben): Platz -> Name des Gastes, der dort sitzt; Platz -> true (Computer übernimmt);
## wartende Anfragen [[key, Name, Platz]] (die erste ist offen).
var net := false
var _guests := {}
var _cpu := {}
var _asks: Array = []
## Tafel mit dem Einladungscode (online_banner.gd): LT / H kopiert ihn wie in der Lobby.
var copy_banner = null
var _title: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.make_theme()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	UITheme.menu_panel(panel)
	# Vier Karten passen auch bei UI-Größe 125 % (1024×576): die Tafel wird dann als Ganzes verkleinert.
	var fit := UITheme.fit_box(panel, Vector2(1280, 720) - Vector2(32, 32))
	center.add_child(fit)
	resized.connect(func(): fit.max_size = size - Vector2(32, 32))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UITheme.GAP_L)
	panel.add_child(box)
	_title = UITheme.title_label("Wer spielt welches Volk?", UITheme.FS_HEADING)
	_title.draw.connect(UITheme.draw_head_divider.bind(_title))
	box.add_child(_title)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", UITheme.GAP_L)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_row)
	# Feste Höhe und Breite: Ordnet sich jemand zu, stehen alle Karten still.
	var hint_box := CenterContainer.new()
	hint_box.custom_minimum_size = Vector2(900, UITheme.fs(UITheme.FS_BODY) * 2.4)
	hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(hint_box)
	_hint = HBoxContainer.new()
	_hint.add_theme_constant_override("separation", 6)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_box.add_child(_hint)


func _ready() -> void:
	InputRouter.pressed.connect(handle_pressed)
	InputRouter.pointer_moved.connect(_on_pointer)
	InputRouter.device_connection.connect(_on_device_connection)
	var peoples := TestSetup.load_peoples()
	for id in peoples:
		_people_names[id] = str(peoples[id].get("name", id))


func _exit_tree() -> void:
	if InputRouter.pressed.is_connected(handle_pressed):
		InputRouter.pressed.disconnect(handle_pressed)
		InputRouter.pointer_moved.disconnect(_on_pointer)
		InputRouter.device_connection.disconnect(_on_device_connection)


func _on_pointer(pos: Vector2) -> void:
	if _editors.has(InputRouter.KEYBOARD):
		var cmd: StringName = _editors[InputRouter.KEYBOARD].entry.hover(pos)
		if cmd != &"":
			InputRouter.claim_pointer(cmd)


## Spielername von Platz i (Computer: „Computer“).
func seat_name(i: int) -> String:
	var n := str(seats[i].get("name", ""))
	if bool(seats[i].get("bot", false)):
		# Aufgegebener Platz: „Anna (Computer)“.
		return "%s (Computer)" % n if bool(seats[i].get("resigned", false)) and n != "" else "Computer"
	return n if n != "" else PlayerNames.default_name(i)


func is_naming() -> bool:
	return not _editors.is_empty()


## Offene Eingabe dieses Geräts (null = keine).
func name_entry(device: int) -> NameEntry:
	return _editors[device].entry if _editors.has(device) else null


func _open_name(seat: int, device: int) -> void:
	var e := NameEntry.new()
	e.compact = true
	e.typing = device == InputRouter.KEYBOARD
	e.kind = InputRouter.device_kind(device)
	e.setup("", seat_name(seat), PlayerNames.default_name(seat))
	e.done.connect(func(n: String):
		seats[seat].name = n
		_close_name(device))
	e.cancelled.connect(_close_name.bind(device))
	_editors[device] = {"entry": e, "seat": seat}
	_render()


func _close_name(device: int) -> void:
	if not _editors.has(device):
		return
	_editors[device].entry.queue_free()
	_editors.erase(device)
	_render()
	_check_done()


## Gerät getrennt: seine Eingabe schließt, seine Völker werden wieder frei.
func _on_device_connection(device: int, connected: bool) -> void:
	if connected or _finished:
		return
	for i in _mine(device):
		claims.erase(i)
	_close_name(device)
	_render()


func setup(saved_seats: Array) -> void:
	for device in _editors.keys():
		_editors[device].entry.queue_free()
	_editors.clear()
	seats = saved_seats
	claims.clear()
	_finished = false
	# Online liegt die Tafel mit dem Code an Stelle der Überschrift (unsichtbar, Platz bleibt): wie in der Lobby.
	_title.modulate.a = 0.0 if net else 1.0
	_render()


## Menschen-Plätze an diesem Tisch (online fortsetzen: ohne die Plätze der Gäste).
func humans() -> Array:
	var out: Array = []
	for i in seats.size():
		if not bool(seats[i].get("bot", false)) and not is_net_seat(i):
			out.append(i)
	return out


## Platz eines früheren Gastes (nur online fortsetzen).
func is_net_seat(i: int) -> bool:
	return net and i >= 0 and i < seats.size() and bool(seats[i].get("online", false)) and not bool(seats[i].get("bot", false))


func net_seats() -> Array:
	return range(seats.size()).filter(is_net_seat)


## Plätze der Gäste, auf denen noch niemand sitzt (auch wenn der Computer übernehmen soll).
func _open_net_seats() -> Array:
	return net_seats().filter(func(i): return not _guests.has(i))


## Jemand möchte online mitspielen: Anfrage auf der Karte des passenden freien Platzes zeigen.
func net_ask(key: int, guest_name: String) -> void:
	for a in _asks:
		if int(a[0]) == key:
			return
	var open := _open_net_seats()
	if open.is_empty():
		net_answer.emit(key, false, -1)
		return
	var seat: int = open[0]
	for i in open:
		if seat_name(i).to_lower() == guest_name.strip_edges().to_lower():
			seat = i
			break
	_asks.append([key, guest_name, seat])
	Audio.play("join", -4.0)
	_render()


func net_ask_gone(key: int) -> void:
	_asks = _asks.filter(func(a): return int(a[0]) != key)
	_render()
	_check_done()


## Gast sitzt auf Platz seat (angenommen) bzw. ist wieder weg (guest_name = "").
func net_guest(seat: int, guest_name: String) -> void:
	if guest_name == "":
		_guests.erase(seat)
	else:
		_guests[seat] = guest_name
		_cpu.erase(seat)
	_render()
	_check_done()


## Name der offenen Anfrage ("" = keine).
func asking() -> String:
	return str(_asks[0][1]) if not _asks.is_empty() else ""


## Platz, den die offene Anfrage bekäme (-1 = keine).
func asked_seat() -> int:
	return int(_asks[0][2]) if not _asks.is_empty() else -1


func _handle_ask(cmd: StringName) -> void:
	var a: Array = _asks[0]
	match cmd:
		&"accept", &"start", &"back":
			var yes: bool = cmd != &"back"
			_asks.pop_front()
			Audio.play("ui_confirm" if yes else "ui_back", -6.0)
			# Der Platz gilt erst als besetzt, wenn der Gast wirklich drin ist (net_guest).
			net_answer.emit(int(a[0]), yes, int(a[2]))
		&"left", &"right":
			var open := _open_net_seats()
			var k := open.find(int(a[2]))
			if open.size() > 1:
				a[2] = open[posmod(k + (1 if cmd == &"right" else -1), open.size())]
				Audio.play("ui_move", -6.0)
		_:
			return
	_render()
	_check_done()


## X: Computer übernimmt alle fehlenden Gäste (sind schon alle übergeben: wieder warten).
func _toggle_cpu() -> void:
	var waiting := _open_net_seats().filter(func(i): return not _cpu.has(i))
	if waiting.is_empty():
		_cpu.clear()
	else:
		for i in waiting:
			_cpu[i] = true
	Audio.play("ui_confirm", -6.0)


func _free_humans() -> Array:
	return humans().filter(func(i): return not claims.has(i))


func _mine(device: int) -> Array:
	var out: Array = []
	for i in humans():
		if claims.has(i) and int(claims[i].device) == device:
			out.append(i)
	return out


func handle_pressed(device: int, cmd: StringName) -> void:
	if not is_visible_in_tree() or _finished:
		return
	_kind = InputRouter.device_kind(device)
	if _editors.has(device):
		_editors[device].entry.handle(cmd)
		return
	if net:
		if not _asks.is_empty():
			_handle_ask(cmd)
			return
		if cmd in [&"lt", &"copy"]:
			if copy_banner != null and is_instance_valid(copy_banner):
				copy_banner.copy_code()
			return
		if cmd == &"x" and not net_seats().is_empty():
			_toggle_cpu()
			_render()
			_check_done()
			return
	var mine := _mine(device)
	var pending := -1
	for i in mine:
		if not claims[i].locked:
			pending = i
	match cmd:
		&"accept", &"start":
			if pending >= 0:
				claims[pending].locked = true
				Audio.play("ready", -3.0)
			elif mine.is_empty():
				_take(device)
		&"up":
			if pending < 0 and not mine.is_empty():
				_take(device)
		&"y":
			if not mine.is_empty():
				_open_name(pending if pending >= 0 else int(mine[-1]), device)
				return
		&"left", &"right":
			if pending >= 0:
				var free := _free_humans()
				free.append(pending)
				free.sort()
				var k := free.find(pending)
				var nxt: int = free[posmod(k + (1 if cmd == &"right" else -1), free.size())]
				if nxt != pending:
					claims[nxt] = claims[pending]
					claims.erase(pending)
					Audio.play("ui_move", -6.0)
		&"back":
			if mine.is_empty():
				if claims.is_empty():
					_finished = true
					cancelled.emit()
					return
			else:
				var last: int = pending if pending >= 0 else int(mine[-1])
				if claims[last].locked:
					claims[last].locked = false
				else:
					claims.erase(last)
				Audio.play("ui_back", -6.0)
		_:
			return
	_render()
	_check_done()


## Alle bestätigt und niemand tippt mehr: Partie starten.
func _check_done() -> void:
	if not _finished and not is_naming() and _asks.is_empty() and all_assigned():
		_finished = true
		done.emit(result())


func _take(device: int) -> void:
	var free := _free_humans()
	if free.is_empty():
		Audio.play("trade_no", -10.0)
		return
	claims[int(free[0])] = {"device": device, "locked": false}
	Audio.play("join", -2.0)


## Genau ein Mensch am Tisch (und kein Gast, auf den gewartet wird): Der Platz gehört dem Gerät, das geladen hat.
func take_single(device: int) -> bool:
	var h := humans()
	if h.size() != 1 or not net_seats().is_empty() or not claims.is_empty():
		return false
	claims[int(h[0])] = {"device": device, "locked": true}
	_render()
	return true


func all_assigned() -> bool:
	for i in humans():
		if not claims.has(i) or not claims[i].locked:
			return false
	for i in net_seats():
		if not _guests.has(i) and not _cpu.has(i):
			return false
	return not humans().is_empty() or not net_seats().is_empty()


## Plätze im Format von GameScreen.start: Geräte der Menschen, Computer mit BOT_DEVICE.
func result() -> Array:
	var out: Array = []
	for i in seats.size():
		var s: Dictionary = seats[i].duplicate()
		s.device = int(claims[i].device) if claims.has(i) else BOT_DEVICE
		s.name = str(s.get("name", "")) if bool(s.get("resigned", false)) else ("" if bool(s.get("bot", false)) else seat_name(i))
		if is_net_seat(i):
			s["online"] = true
		out.append(s)
	return out


func _render() -> void:
	# Die Karten entstehen neu, offene Eingaben ziehen auf die neue Karte ihres Platzes um.
	var old := _row.get_children()
	var cards: Array = []
	for i in seats.size():
		var card := _card(i)
		_row.add_child(card)
		cards.append(card)
	for device in _editors:
		var e: NameEntry = _editors[device].entry
		if e.get_parent() == null:
			cards[_editors[device].seat].add_child(e)
		else:
			e.reparent(cards[_editors[device].seat], false)
	for c in old:
		c.queue_free()
	KeyHints.fill(_hint, _hint_kind(), hint_text(), UITheme.KEY_GLYPH_LARGE, UITheme.fs(UITheme.FS_BODY))


## Tastenzeile in der Grundschreibweise (KeyHints macht daraus Tastenbilder).
func hint_text() -> String:
	if not _asks.is_empty():
		var ask: Array[String] = [tr("A: Annehmen"), tr("B: Ablehnen")]
		if _open_net_seats().size() > 1:
			ask.append(tr("Links/Rechts: Volk wählen"))
		return " · ".join(ask)
	if humans().is_empty() and net_seats().is_empty():
		return tr("Nur Computer – geht gleich los.")
	var parts: Array[String] = []
	if not _open_net_seats().is_empty():
		var all_cpu := _open_net_seats().all(func(i): return _cpu.has(i))
		parts.append(tr("X: auf Gäste warten") if all_cpu else tr("X: Computer übernimmt"))
	if _free_humans().size() > 0:
		parts.append(tr("A: mitspielen, bestätigen"))
		parts.append(tr("Links/Rechts: Volk wählen"))
		parts.append(tr("Hoch: weiteres Volk"))
	if not claims.is_empty():
		parts.append(tr("Y: Name ändern"))
	parts.append(tr("B: zurück"))
	return " · ".join(parts)


## Tastenbilder des Geräts, das zuletzt gedrückt hat; davor der erste Controller, sonst die Tastatur.
func _hint_kind() -> String:
	if _kind != "":
		return _kind
	var pads: Array = InputRouter.connected_joypads()
	return InputRouter.device_kind(int(pads[0]) if not pads.is_empty() else InputRouter.KEYBOARD)


func _card(i: int) -> Control:
	var s: Dictionary = seats[i]
	var bot := bool(s.get("bot", false))
	var claim: Dictionary = claims.get(i, {})
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(270, 440)  # Platz für die Namenseingabe
	var accent: Color = UITheme.GOLD if not claim.is_empty() and claim.locked else (UITheme.BRASS_LIGHT if not claim.is_empty() else UITheme.BRASS_DARK)
	card.add_theme_stylebox_override("panel", UITheme.frame_box(accent, UITheme.WOOD_LIGHT if not claim.is_empty() else UITheme.WOOD, 4 if not claim.is_empty() else 2))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var tr := TextureRect.new()
	tr.texture = Crest.texture(str(s.get("people", "")))
	tr.custom_minimum_size = Vector2(150, 150)
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(tr)
	var name_l := Label.new()
	name_l.text = seat_name(i)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_override("font", UITheme.font_bold())
	name_l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	name_l.add_theme_color_override("font_color", UITheme.PARCHMENT)
	box.add_child(name_l)
	var volk := Label.new()
	volk.text = str(_people_names.get(str(s.get("people", "")), s.get("people", "")))
	volk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	volk.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	volk.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	box.add_child(volk)
	var who := Label.new()
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	if bot:
		# Computer-Plätze treten zurück (Wappen matt, Name matt, keine dritte Zeile, die „Computer“ wiederholt):
		# Was noch jemand nehmen muss, ist das Hellste.
		tr.modulate = UITheme.OFF_TINT
		name_l.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	elif is_net_seat(i):
		if asked_seat() == i:
			who.text = TranslationServer.translate("%s fragt an") % asking()
			who.add_theme_color_override("font_color", UITheme.GOLD)
		elif _guests.has(i):
			who.text = "Online ✓"
			who.add_theme_color_override("font_color", UITheme.OK)
		else:
			who.text = "Computer übernimmt" if _cpu.has(i) else "Online – wartet"
			who.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	elif claim.is_empty():
		who.text = "frei"
		who.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	else:
		var dev := ControllerType.display_name(InputRouter.device_kind(int(claim.device)))
		who.text = ("%s ✓" if claim.locked else "%s – noch bestätigen") % dev
		who.add_theme_color_override("font_color", UITheme.OK if claim.locked else UITheme.GOLD)
	box.add_child(who)
	return card
