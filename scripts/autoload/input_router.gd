extends Node
## Autoload "InputRouter": übersetzt Controller- und Tastatur-Eingaben in
## geräte-bezogene Befehle. Godots eingebauter GUI-Fokus ist zwischen allen
## Geräten geteilt, deshalb wird die gesamte UI über diese Signale gesteuert.
##
## Befehle: up, down, left, right, accept, back, x, y, lb, rb, lt, rt, start, info, volk
## lt/rt = Trigger (Tastatur H/N): Schnelltasten „Handeln“ und „Zug beenden“.
## Ein einzelner quer gehaltener Joy-Con reicht: Stick/Steuerkreuz,
## A/B/X/Y, SL/SR (lb/rb) und +/- (start).

signal pressed(device: int, cmd: StringName)
signal released(device: int, cmd: StringName)
signal device_connection(device: int, connected: bool)
## Ein Knopfdruck, der zum Beitreten genügt: Tasten ohne Befehl (Stickdruck, Paddles, Home …) und das
## Steuerkreuz (nicht der Stick, damit leichtes Wackeln niemanden beitreten lässt).
signal any_button(device: int)
## Maus (gehört zum Tastatur-Gerät KEYBOARD): Zeiger bewegt oder geklickt, Position im Viewport.
## Wer unter dem Zeiger etwas Wählbares hat, markiert es und ruft claim_pointer() auf. Nur dann wird ein
## Linksklick zum Befehl (Standard „accept“). Rechtsklick ist „back“, außer das Ziel nennt einen eigenen Befehl.
signal pointer_moved(pos: Vector2)
## Mausrad (Tastatur-Gerät): +1 = heranzoomen, -1 = wegzoomen.
signal wheel(step: int, pos: Vector2)
## Maus gezogen (Kamera): Linksziehen auf freier Fläche und Rechtsziehen erst ab DRAG_PX, mittlere Taste
## sofort. rel = Bewegung seit dem letzten Ereignis, pos = Zeiger jetzt.
signal pointer_drag(button: int, rel: Vector2, pos: Vector2)
## Einfacher Klick oder Tipp auf freie Fläche (nichts Wählbares darunter, nicht gezogen): zum Ansehen, nie zum Bauen.
signal pointer_click(pos: Vector2)
## Gesamtansicht gewünscht: Doppelklick mit der mittleren Maustaste, Pos1 oder LB (Tastatur Q) halten,
## in beiden Spielen gleich. device = wer sie wünscht (Maus und Pos1: KEYBOARD).
signal camera_home(device: int)
## F11 oder Alt+Enter hat den Fenstermodus gewechselt (Optionen zeigen ihn sofort an).
signal window_mode_changed(mode: String)
## Ein Finger hat getippt (on) bzw. Taste, Maus oder Controller wurden wieder benutzt: Die Hinweise des
## Tastatur-Geräts wechseln zwischen Tastenbildern und antippbaren Knöpfen (ControllerType.eff).
signal touch_mode_changed(on: bool)
## Zwei Finger auf dem Brett: Mitte von from_center nach to_center verschoben, Abstand mal scale (> 1 = gespreizt,
## heranzoomen), Verbindungslinie um angle gedreht (Bogenmaß, im Bild im Uhrzeigersinn positiv).
signal touch_gesture(from_center: Vector2, to_center: Vector2, scale: float, angle: float)

const ControllerType = preload("res://scripts/ui/controller_type.gd")

const KEYBOARD := -1
## Taste des zuletzt gemeldeten Tastatur-Befehls (Esc meldet „back“; das Spiel unterscheidet Esc von Maus/B).
var last_key := KEY_NONE
## Zuletzt gedrückter Gamepad-Knopf: Start und Zurück/Ansicht melden beide „start“, der Archipel unterscheidet sie.
var last_button := JOY_BUTTON_INVALID

## Halten einer Richtung (Steuerkreuz, Stick, Pfeiltasten/WASD): erster Schritt sofort, nach REPEAT_DELAY
## wiederholt sie alle REPEAT_INTERVAL (~12 je Sekunde). Die Tastatur nutzt dieselbe Wiederholung statt der
## des Betriebssystems (die je nach Rechner zu langsam oder zu schnell ist).
const REPEAT_DELAY := 0.3
const REPEAT_INTERVAL := 0.083
const AXIS_PRESS := 0.5
const AXIS_RELEASE := 0.35

const DIRECTIONS: Array[StringName] = [&"up", &"down", &"left", &"right"]

const JOY_BUTTONS := {
	JOY_BUTTON_A: &"accept",
	JOY_BUTTON_B: &"back",
	JOY_BUTTON_X: &"x",
	JOY_BUTTON_Y: &"y",
	JOY_BUTTON_LEFT_SHOULDER: &"lb",
	JOY_BUTTON_RIGHT_SHOULDER: &"rb",
	JOY_BUTTON_START: &"start",
	# Ein linker Joy-Con hat nur "-": ebenfalls als Start werten.
	JOY_BUTTON_BACK: &"start",
	# Volkskarte (Vor- und Nachteile des eigenen Volks); Tastatur K.
	JOY_BUTTON_RIGHT_STICK: &"volk",
}

const JOY_DPAD := {
	JOY_BUTTON_DPAD_UP: &"up",
	JOY_BUTTON_DPAD_DOWN: &"down",
	JOY_BUTTON_DPAD_LEFT: &"left",
	JOY_BUTTON_DPAD_RIGHT: &"right",
}

# Physische Tastencodes (US-Layout-Positionen). Y und Z sind beide "y",
# damit QWERTZ und QWERTY gleichermaßen funktionieren.
const KEYS := {
	KEY_UP: &"up", KEY_W: &"up",
	KEY_DOWN: &"down", KEY_S: &"down",
	KEY_LEFT: &"left", KEY_A: &"left",
	KEY_RIGHT: &"right", KEY_D: &"right",
	KEY_ENTER: &"accept", KEY_KP_ENTER: &"accept", KEY_SPACE: &"accept",
	KEY_ESCAPE: &"back",
	KEY_X: &"x",
	KEY_Y: &"y", KEY_Z: &"y",
	KEY_Q: &"lb",
	KEY_E: &"rb",
	KEY_TAB: &"start",
	KEY_H: &"lt",
	KEY_N: &"rt",
	# Völker-Infos in der Lobby (am Controller: Y).
	KEY_I: &"info", KEY_F1: &"info",
	# Volkskarte: Vor- und Nachteile des eigenen Volks (am Controller: rechter Stickdruck).
	KEY_K: &"volk",
	# Archipel: Felder mit dem Cursor ansehen (am Controller: linker Stickdruck, siehe a_screen.gd).
	KEY_F: &"look",
}

## Tastenbelegung (Optionen „Tastenbelegung“): je Befehl eine Haupttaste, die der Spieler ändern kann.
## Die Nebentasten (WASD, Leertaste, Z, Ziffernblock-Enter) bleiben, solange keine Haupttaste sie übernimmt.
## Esc bleibt immer „Zurück“ (Abbrechen, Schließen; auf dem Brett ohne Ziel die Pause), damit man sich nicht
## aussperren kann. Die Rücktaste ist kein Zurück mehr (Mattis 23.12.2026), sie löscht nur in Namen und Code.
const PRIMARY := {
	&"up": KEY_UP, &"down": KEY_DOWN, &"left": KEY_LEFT, &"right": KEY_RIGHT,
	&"accept": KEY_ENTER, &"back": KEY_ESCAPE, &"x": KEY_X, &"y": KEY_Y, &"start": KEY_TAB,
	&"lb": KEY_Q, &"rb": KEY_E, &"lt": KEY_H, &"rt": KEY_N,
}
## Reine Umschalttasten: zählen nicht als „beliebige Taste“.
const MODIFIER_KEYS: Array = [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK]
## Tasten, die nie neu belegt werden können.
const FIXED_KEYS: Array = [KEY_ESCAPE]
## Tasten, die kein Befehl werden: Die Rücktaste löscht nur in Namen und Code (alte Belegungen damit fallen weg).
const UNBINDABLE_KEYS: Array = [KEY_BACKSPACE]
## Gültige Belegung: Taste -> Befehl (Grundbelegung KEYS plus geänderte Haupttasten).
var keys: Dictionary = KEYS.duplicate()
## Nächster Tastendruck geht an diesen Aufruf (Keycode) statt als Befehl ins Spiel; Esc bricht ab (KEY_NONE).
var _capture := Callable()


## Geänderte Haupttasten {Befehl (String): Keycode} anwenden (aus den Optionen; leer = Grundbelegung).
## Kam dieses „Zurück“ von der Esc-Taste? Auf dem Brett öffnet Esc die Pause, wenn Zurück dort nichts
## abbricht oder schließt; sonst ist Esc überall „Zurück“.
func is_escape(device: int, cmd: StringName) -> bool:
	return device == KEYBOARD and cmd == &"back" and last_key == KEY_ESCAPE


## Apple-Zurück: ⌘. (Befehl-Punkt, Abbrechen in macOS/iPadOS) oder ⌘⌫. Die Tastaturen fürs iPad haben kein Esc,
## und Safari reicht Esc nicht immer durch. Nur auf Apple-Geräten (ControllerType.is_apple), Windows unverändert;
## die Rücktaste allein bleibt Löschen in Namen und Code (Mattis 23.12.2026).
static func is_apple_back(event: InputEventKey) -> bool:
	if not event.meta_pressed or event.ctrl_pressed or event.alt_pressed or not ControllerType.is_apple():
		return false
	var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	return code in [KEY_PERIOD, KEY_BACKSPACE] or event.keycode == KEY_PERIOD


func set_key_bindings(bind: Dictionary) -> void:
	keys = keymap(bind)
	var shown := {}
	for cmd in PRIMARY:
		shown[cmd] = primary_key(bind, cmd)
	ControllerType.key_overrides = shown if not bind.is_empty() else {}


## Belegung Taste -> Befehl für geänderte Haupttasten bind {Befehl (String): Keycode}.
static func keymap(bind: Dictionary) -> Dictionary:
	var out: Dictionary = KEYS.duplicate()
	for cmd in PRIMARY:
		var code := primary_key(bind, cmd)
		if code != PRIMARY[cmd] and not PRIMARY[cmd] in FIXED_KEYS:
			out.erase(PRIMARY[cmd])
	for cmd in PRIMARY:
		out[primary_key(bind, cmd)] = cmd
	for k in FIXED_KEYS:
		out[k] = KEYS[k]
	return out


## Haupttaste eines Befehls in der Belegung bind (sonst Grundbelegung).
static func primary_key(bind: Dictionary, cmd: StringName) -> int:
	return int(bind.get(String(cmd), PRIMARY[cmd]))


## Belegt cmd neu mit code. Ist code schon Haupttaste eines anderen Befehls, tauschen beide.
## Liefert die neue Belegung (nur Abweichungen von der Grundbelegung).
static func rebind(bind: Dictionary, cmd: StringName, code: int) -> Dictionary:
	var out := {}
	for c in PRIMARY:
		out[String(c)] = primary_key(bind, c)
	var old: int = out[String(cmd)]
	for c in PRIMARY:
		if c != cmd and out[String(c)] == code:
			out[String(c)] = old
	out[String(cmd)] = code
	for c in PRIMARY:
		if out[String(c)] == PRIMARY[c]:
			out.erase(String(c))
	return out


## Nächsten Tastendruck abfangen (Optionen: neue Taste wählen). on_key bekommt den Keycode, bei Esc KEY_NONE.
func capture_next_key(on_key: Callable) -> void:
	_capture = on_key


func cancel_capture() -> void:
	_capture = Callable()


func is_capturing() -> bool:
	return _capture.is_valid()


## Trigger (Achsen) als Knöpfe: ab TRIGGER_PRESS gedrückt, unter TRIGGER_RELEASE losgelassen.
const JOY_TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: &"lt", JOY_AXIS_TRIGGER_RIGHT: &"rt"}
const TRIGGER_PRESS := 0.6
const TRIGGER_RELEASE := 0.3
## Schlüssel in _held für Trigger (getrennt von Knopfnummern).
const TRIGGER_KEY_BASE := 1000

# device -> {"dpad": {dir: true}, "sx": StringName, "sy": StringName, "active": {dir: Restzeit}}
var _joy := {}
# device -> {Taste/Knopf: Befehl}: gehaltene Befehlstasten (Tastatur auch Richtungen),
# damit bei Geräte- oder Fokusverlust die Freigaben nachgereicht werden.
var _held := {}
# device -> erkannte Geräteart (device_kind)
var _kinds := {}
## Befehl, den der laufende Linksklick auslöst (claim_pointer); leer = Klick ins Leere.
var _pointer_cmd: StringName = &""
## Befehl für einen Rechtsklick an dieser Stelle (claim_pointer); leer = „back“.
var _pointer_alt: StringName = &""
## Mausknopf -> ausgelöster Befehl, damit das Loslassen den passenden Befehl freigibt.
var _mouse_held := {}
## Ab so vielen Pixeln wird aus einem Klick ein Ziehen (Klicks zum Auswählen bleiben Klicks).
const DRAG_PX := 8.0
## Mausknopf -> {start, last, active, cmd}: laufendes (mögliches) Ziehen; cmd = Rechtsklick-Befehl beim Loslassen.
var _drag := {}
## Gehaltene Richtungstasten der Tastatur (physischer Code -> Restzeit bis zur nächsten Wiederholung).
var _key_repeat := {}
## LB (wegzoomen) so lange gehalten (s) wird zur Gesamtansicht: kurz drücken zoomt einen Schritt weg wie bisher.
const HOME_HOLD := 0.5
## device -> Sekunden, die LB schon gehalten wird (-1 = Gesamtansicht für diesen Druck schon gemeldet).
var _home_hold := {}
## Zuletzt hat ein Finger getippt (InputEventScreenTouch/-Drag); Taste, echte Maus oder Controller beenden es.
var touch_mode := false
## Maus zuletzt benutzt (Bewegung oder Klick, Zeiger im Fenster). Eine Taste oder ein Controller beendet das.
var mouse_active := false
## Letzte Zeigerposition (Viewport).
var mouse_pos := Vector2.ZERO
## Markierung unter dem ruhenden Zeiger nachführen (refresh_pointer alle POINTER_REFRESH Sekunden), solange die
## Maus aktiv ist: Wechselt der Bildschirm, beginnt ein Zug oder zoomt das Brett, leuchtet ohne Mausbewegung
## auf, was jetzt unter dem Zeiger liegt. Headless (Tests) aus, dort schalten Tests es gezielt ein.
var pointer_refresh := DisplayServer.get_name() != "headless"
const POINTER_REFRESH := 0.1
var _refresh_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	# Handy gedreht oder Browserfenster geändert: UI-Größe für Finger neu bestimmen.
	get_tree().root.size_changed.connect(func(): load("res://scripts/ui/touch_scale.gd").refresh(get_tree().root))


## Geräteart Touch an oder aus: Hinweiszeilen im Baum neu aufbauen, Bildschirme passen ihre Texte an.
func set_touch_mode(on: bool) -> void:
	if on == touch_mode:
		return
	touch_mode = on
	ControllerType.touch = on
	if not on:
		touch_mark = ""
	if is_inside_tree():
		load("res://scripts/ui/touch_scale.gd").refresh(get_tree().root)
		load("res://scripts/ui/key_hints.gd").refresh_all(get_tree())
	touch_mode_changed.emit(on)


## Kommt das Mausereignis von einem Finger (Godots Maus-Emulation für Touch)?
static func is_emulated(event: InputEvent) -> bool:
	return event.device == InputEvent.DEVICE_ID_EMULATION


func device_name(device: int) -> String:
	if device == KEYBOARD:
		return "Tastatur"
	var n := Input.get_joy_name(device)
	if n.strip_edges().is_empty():
		return "Controller %d" % (device + 1)
	return n


## Art des Geräts: joycon_l, joycon_r, joycon_pair, pro, xbox, playstation, generic, keyboard.
## Wird beim Verbinden ermittelt (Name und GUID), nicht erst beim ersten Tastendruck.
## Befehl eines Gamepad-Knopfs je Geräteart. Godot zählt die Knöpfe nach Lage (A = unten, B = rechts);
## Nintendo-Controller tauschen nach Switch-Konvention: rechts (A) bestätigt, unten (B) geht zurück.
static func button_command(kind: String, button: int) -> StringName:
	if ControllerType.is_nintendo(kind):
		if button == JOY_BUTTON_A:
			return &"back"
		if button == JOY_BUTTON_B:
			return &"accept"
	return JOY_BUTTONS.get(button, &"")


func device_kind(device: int) -> String:
	if device == KEYBOARD:
		return "keyboard"
	if not _kinds.has(device):
		_kinds[device] = ControllerType.detect(device, Input.get_joy_name(device), Input.get_joy_guid(device))
	return _kinds[device]


func connected_joypads() -> Array:
	return Array(Input.get_connected_joypads())


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	_kinds.erase(device)
	if connected:
		device_kind(device)
		device_connection.emit(device, connected)
		return
	# Erst melden, dann loslassen: Die Partie hält vorher an, ein gehaltenes A wirft dann keine Würfel mehr.
	device_connection.emit(device, connected)
	_release_all(device)


func _state(device: int) -> Dictionary:
	if not _joy.has(device):
		_joy[device] = {"dpad": {}, "sx": &"", "sy": &"", "active": {}, "stick": Vector2.ZERO, "rstick": Vector2.ZERO}
	return _joy[device]


## Rechter Stick eines Controllers für die Kamera (x rechts, y unten), Länge 0–1; unter der Totzone null.
const CAMERA_DEADZONE := 0.25


func camera_vector(device: int) -> Vector2:
	if not _joy.has(device):
		return Vector2.ZERO
	var v: Vector2 = _joy[device].get("rstick", Vector2.ZERO)
	var n := v.length()
	if n < CAMERA_DEADZONE:
		return Vector2.ZERO
	return v / n * minf(1.0, (n - CAMERA_DEADZONE) / (1.0 - CAMERA_DEADZONE))


## Summe der rechten Sticks aller Controller (jeder am Tisch darf die Kamera verschieben).
func camera_vector_all() -> Vector2:
	var v := Vector2.ZERO
	for d in _joy:
		v += camera_vector(d)
	return v.limit_length(1.0)


## Richtung für die Cursor-Navigation (Bildschirm: x rechts, y unten). Stick ausgelenkt: seine Richtung frei
## in 360°. Sonst die Summe der gehaltenen Richtungen (Steuerkreuz, Tastatur) plus cmd – zwei Tasten
## zusammen ergeben eine Diagonale.
func nav_vector(device: int, cmd: StringName = &"") -> Vector2:
	var v := Vector2.ZERO
	var dirs := {}
	if cmd in DIRECTIONS:
		dirs[cmd] = true
	if device == KEYBOARD:
		for c in _held.get(KEYBOARD, {}).values():
			if c in DIRECTIONS:
				dirs[c] = true
	elif _joy.has(device):
		var st: Dictionary = _joy[device]
		if (st.stick as Vector2).length() >= AXIS_PRESS:
			return (st.stick as Vector2).normalized()
		for c in st.active:
			dirs[c] = true
	for c in dirs:
		v += {&"up": Vector2.UP, &"down": Vector2.DOWN, &"left": Vector2.LEFT, &"right": Vector2.RIGHT}[c]
	return v.normalized() if v.length() > 0.01 else Vector2.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag:
		_touch_drag(event)
		get_viewport().set_input_as_handled()
		return
	if (event is InputEventMouseMotion or event is InputEventMouseButton) and is_emulated(event):
		# Godots Maus aus Finger 0: Finger wertet _touch selbst aus (Tippen, Ziehen, zwei Finger), nicht doppelt.
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton:
		var d: int = event.device
		var b: int = event.button_index
		if event.pressed:
			last_button = b as JoyButton
			mouse_active = false
			set_touch_mode(false)
		if JOY_DPAD.has(b):
			var st := _state(d)
			if event.pressed:
				st.dpad[JOY_DPAD[b]] = true
			else:
				st.dpad.erase(JOY_DPAD[b])
			_update_dirs(d)
			# Steuerkreuz ist ein echter Knopf (anders als der Stick): zählt auch als „beliebige Taste“.
			if event.pressed:
				any_button.emit(d)
		elif JOY_BUTTONS.has(b):
			# Rechter Stickdruck ist die Volkskarte (so steht er in allen Tastenzeilen); die Gesamtansicht
			# liegt auf LB halten (_process), Maus (Doppelklick Mitte) und Pos1.
			var cmd := button_command(device_kind(d), b)
			if event.pressed:
				_held.get_or_add(d, {})[b] = cmd
				pressed.emit(d, cmd)
			else:
				_unhold(d, b)
				released.emit(d, cmd)
		else:
			if event.pressed:
				any_button.emit(d)
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		var d: int = event.device
		var st := _state(d)
		if event.axis == JOY_AXIS_LEFT_X:
			st.stick.x = event.axis_value
			st.sx = _axis_dir(st.sx, event.axis_value, &"left", &"right")
		elif event.axis == JOY_AXIS_LEFT_Y:
			st.stick.y = event.axis_value
			st.sy = _axis_dir(st.sy, event.axis_value, &"up", &"down")
		elif JOY_TRIGGERS.has(event.axis):
			_trigger(d, event.axis, event.axis_value)
			get_viewport().set_input_as_handled()
			return
		elif event.axis == JOY_AXIS_RIGHT_X or event.axis == JOY_AXIS_RIGHT_Y:
			# Rechter Stick: Kamera (die Ansicht fragt camera_vector jedes Bild ab).
			var rs: Vector2 = st.get("rstick", Vector2.ZERO)
			if event.axis == JOY_AXIS_RIGHT_X:
				rs.x = event.axis_value
			else:
				rs.y = event.axis_value
			st["rstick"] = rs
			return
		else:
			return
		_update_dirs(d)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var code: int = event.physical_keycode
		if code == KEY_NONE:
			code = event.keycode
		if _capture.is_valid() and event.pressed and not event.echo:
			if is_apple_back(event):
				var cancel := _capture
				_capture = Callable()
				if is_inside_tree():
					get_viewport().set_input_as_handled()
				cancel.call(KEY_NONE)
				return
			if code in UNBINDABLE_KEYS:
				if is_inside_tree():
					get_viewport().set_input_as_handled()
				return
			var cb := _capture
			_capture = Callable()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			cb.call(KEY_NONE if code in FIXED_KEYS else code)
			return
		if code == KEY_F11 and OS.has_feature("web"):
			return  # F11 gehört im Browser dem Browser (eigenes Vollbild des Fensters)
		if code == KEY_F11 or (event.alt_pressed and code in [KEY_ENTER, KEY_KP_ENTER]):
			# Vollbild umschalten (F11 oder Alt+Enter): keine Aktion, kein Lobby-Beitritt, Wiederholung ignorieren.
			if event.pressed and not event.echo:
				window_mode_changed.emit(load("res://scripts/core/settings.gd").toggle_fullscreen())
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			return
		if is_apple_back(event):
			# Apple ⌘. / ⌘⌫ wirkt wie Esc (auch für die Pause auf dem Brett). Druck und Freigabe gleich hier:
			# Browser auf dem Mac melden das Loslassen einer Taste bei gehaltenem ⌘ oft nicht.
			if event.pressed and not event.echo:
				mouse_active = false
				set_touch_mode(false)
				last_key = KEY_ESCAPE
				pressed.emit(KEYBOARD, &"back")
				released.emit(KEYBOARD, &"back")
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			return
		if not keys.has(code):
			# Pos1: Gesamtansicht (in beiden Spielen; zählt weiter auch als „beliebige Taste“).
			if code == KEY_HOME and event.pressed and not event.echo:
				camera_home.emit(KEYBOARD)
			# Taste ohne Befehl (Buchstabe, F-Taste …): zählt wie beim Controller als „beliebige Taste“
			# (Lobby-Beitritt). Reine Umschalt-/Strg-/Alt-Tasten und Kombinationen (Alt+Tab) nicht.
			if event.pressed and not event.echo and not (event.alt_pressed or event.ctrl_pressed or event.meta_pressed) \
					and code not in MODIFIER_KEYS:
				any_button.emit(KEYBOARD)
			return
		var cmd: StringName = keys[code]
		if event.pressed:
			# Tastenkombinationen mit Strg/Alt/Meta nicht als Befehl werten,
			# Freigaben aber immer weiterleiten.
			if event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
				return
			# Wiederholung beim Halten macht _process selbst (gleichmäßig, wie am Controller).
			if not event.echo:
				mouse_active = false
				set_touch_mode(false)
				_held.get_or_add(KEYBOARD, {})[code] = cmd
				last_key = code
				if cmd in DIRECTIONS:
					_key_repeat[code] = REPEAT_DELAY
				pressed.emit(KEYBOARD, cmd)
		else:
			_unhold(KEYBOARD, code)
			_key_repeat.erase(code)
			released.emit(KEYBOARD, cmd)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if not is_emulated(event):
			set_touch_mode(false)
		mouse_active = true
		mouse_pos = event.position
		_refresh_left = POINTER_REFRESH
		touch_mark = ""
		_pointer_cmd = &""
		_pointer_alt = &""
		pointer_moved.emit(event.position)
		_drag_motion(event.position)
	elif event is InputEventMouseButton:
		_mouse_button(event)


## Maus gehört zum Tastatur-Gerät: Linksklick bestätigt, was unter dem Zeiger liegt (claim_pointer),
## Rechtsklick ist „Zurück“ (beim Loslassen, wenn nicht gezogen), das Mausrad zoomt. Ziehen bewegt die Kamera:
## links auf freier Fläche, mit der mittleren Taste, rechts (drehen).
func _mouse_button(event: InputEventMouseButton) -> void:
	var b := event.button_index
	if b == MOUSE_BUTTON_WHEEL_UP or b == MOUSE_BUTTON_WHEEL_DOWN:
		if event.pressed:
			wheel.emit(1 if b == MOUSE_BUTTON_WHEEL_UP else -1, event.position)
		get_viewport().set_input_as_handled()
		return
	if b == MOUSE_BUTTON_MIDDLE:
		if event.pressed and event.double_click:
			_drag.erase(b)
			camera_home.emit(KEYBOARD)
		elif event.pressed:
			_drag[b] = {"start": event.position, "last": event.position, "active": true, "cmd": &""}
		else:
			_drag.erase(b)
		get_viewport().set_input_as_handled()
		return
	if b != MOUSE_BUTTON_LEFT and b != MOUSE_BUTTON_RIGHT:
		return
	if event.pressed and not is_emulated(event):
		set_touch_mode(false)
	mouse_active = true
	mouse_pos = event.position
	# Ein Mausklick ist keine Taste: Sonst gälte „Zurück“ per Maus nach einem Esc weiter als Esc und öffnete die Pause.
	last_key = KEY_NONE
	if event.pressed:
		# Erst die Markierung unter den Zeiger holen, dann gilt der Klick dem markierten Eintrag.
		_pointer_cmd = &""
		_pointer_alt = &""
		pointer_moved.emit(event.position)
		var cmd: StringName = _pointer_cmd
		var alt: StringName = _pointer_alt if _pointer_alt != &"" else &"back"
		_pointer_cmd = &""
		_pointer_alt = &""
		if b == MOUSE_BUTTON_RIGHT:
			# Erst beim Loslassen: Rechtsziehen dreht die Kamera, ohne „Zurück“ auszulösen.
			_drag[b] = {"start": event.position, "last": event.position, "active": false, "cmd": alt}
		elif cmd != &"":
			_pulse(event.position)
			_mouse_held[b] = cmd
			_held.get_or_add(KEYBOARD, {})[-1 - b] = cmd
			pressed.emit(KEYBOARD, cmd)
		else:
			# Linksklick ins Leere: vielleicht ein Ziehen des Bretts.
			_drag[b] = {"start": event.position, "last": event.position, "active": false, "cmd": &""}
	else:
		var d: Dictionary = _drag.get(b, {})
		_drag.erase(b)
		if b == MOUSE_BUTTON_RIGHT and not d.is_empty() and not d.active:
			pressed.emit(KEYBOARD, d.cmd)
			released.emit(KEYBOARD, d.cmd)
		elif b == MOUSE_BUTTON_LEFT and not d.is_empty() and not d.active:
			pointer_click.emit(event.position)
		elif _mouse_held.has(b):
			var cmd: StringName = _mouse_held[b]
			_mouse_held.erase(b)
			_unhold(KEYBOARD, -1 - b)
			released.emit(KEYBOARD, cmd)
	get_viewport().set_input_as_handled()


## Zeiger bewegt: laufendes Ziehen weitermelden; ein mögliches Ziehen beginnt ab DRAG_PX Abstand.
func _drag_motion(pos: Vector2) -> void:
	for b in _drag.keys():
		var d: Dictionary = _drag[b]
		if not d.active:
			if pos.distance_to(d.start) < DRAG_PX:
				continue
			d.active = true
		var rel: Vector2 = pos - d.last
		d.last = pos
		if rel != Vector2.ZERO:
			pointer_drag.emit(b, rel, pos)


# ---------------------------------------------------------------- Finger (Touch)
# Godots Maus-Emulation wird nicht benutzt: Ein Finger auf einem Knopf drückt ihn sofort (wie ein Mausklick,
# auch zum Halten); auf dem Brett zählt erst das Loslassen ohne Ziehen als Tippen. Brettziele (claim_board)
# markiert das erste Tippen, erst ein zweites Tippen auf dasselbe Ziel löst aus. Ein Finger ziehen verschiebt
# das Brett (pointer_drag links), zwei Finger zoomen, drehen und verschieben (touch_gesture), Doppeltippen
# zeigt die Gesamtansicht (camera_home) und baut nie.

## Ab so vielen Bildpunkten Bewegung ist ein Finger kein Tippen mehr, sondern ein Ziehen (Finger zittern mehr als Mäuse).
const TAP_MOVE_PX := 14.0
## Zwei Tipps in dieser Zeit und Nähe (freie Fläche oder Brett): Gesamtansicht.
const DOUBLE_TAP_MS := 350
const DOUBLE_TAP_PX := 48.0
## Wirksame Mindestgröße eines Brettziels für den Finger (CSS-/Geräte-Pixel, Richtwert 44 pt).
const TOUCH_TARGET_PX := 44.0
## Schlüssel in _held für den Finger-Befehl.
const TOUCH_HELD_KEY := -100

## Finger-Index -> Lage (Viewport) der aufliegenden Finger.
var _touches := {}
## Einzelner Finger: {start, last, moved, cmd}; cmd = sofort gedrückter Befehl (Knopf), leer = Tippen/Ziehen.
var _finger := {}
## In diesem Kontakt lagen schon zwei Finger auf: bis alle gehoben sind, kein Tippen und kein Ziehen.
var _gesture := false
## Die laufende pointer_moved-Meldung kommt von einem Finger (Bildschirme rufen dann claim_board statt zu markieren).
var touch_pointer := false
## Finger setzt gerade auf: nur prüfen, was darunter liegt; Markierungen auf dem Brett erst beim Tippen.
var touch_probe := false
## Brettziel unter dem Finger (claim_board) und zuletzt per Tippen markiertes Ziel.
var _board_claim := ""
var touch_mark := ""
## Letztes Tippen aufs Brett bzw. freie Fläche {t, pos} (Doppeltippen).
var _last_tap := {}


## Brettziel unter dem Zeiger (Ecke, Kante, Feld, Bauplatz) anmelden, key eindeutig je Ziel (z. B. „vertex:12“).
## Maus: wie claim_pointer(cmd). Finger: erst das zweite Tippen auf dasselbe Ziel löst cmd aus, das erste markiert.
## Liefert, ob der Bildschirm Markierung und Vorschau jetzt auf das Ziel setzen soll (beim Aufsetzen nicht).
func claim_board(key: String, cmd: StringName = &"accept") -> bool:
	_pointer_cmd = cmd
	_pointer_alt = &""
	if touch_pointer:
		_board_claim = key
		return not touch_probe
	return true


## Trefferradius für Brettziele in Bildpunkten des Spiels: bei einem Finger die halbe Mindestgröße, sonst 0.
func touch_radius() -> float:
	if not touch_pointer or not is_inside_tree():
		return 0.0
	# Headless (Tests) ist das Fenster 64×64 groß: dort gilt der Maßstab 1.
	var k := 1.0 if DisplayServer.get_name() == "headless" else get_viewport().get_final_transform().get_scale().x
	return TOUCH_TARGET_PX * 0.5 * DisplayServer.screen_get_scale() / maxf(k, 0.01)


## Liegt gerade ein Finger auf?
func finger_down() -> bool:
	return not _touches.is_empty()


func _touch(event: InputEventScreenTouch) -> void:
	set_touch_mode(true)
	var i := event.index
	if event.pressed:
		_touches[i] = event.position
		if _touches.size() == 1:
			_gesture = false
			_finger_down(event.position)
		else:
			_begin_gesture()
		return
	_touches.erase(i)
	if not _gesture and not _finger.is_empty():
		_finger_up(event.position, event.canceled)
	if _touches.is_empty():
		_gesture = false
		_finger = {}
		mouse_active = false


func _touch_drag(event: InputEventScreenDrag) -> void:
	set_touch_mode(true)
	var i := event.index
	var old: Vector2 = _touches.get(i, event.position - event.relative)
	_touches[i] = event.position
	if not _gesture:
		if _touches.size() == 1:
			_finger_move(event.position)
		return
	var ids: Array = _touches.keys()
	ids.sort()
	if ids.size() < 2 or not i in [ids[0], ids[1]]:
		return
	var other: Vector2 = _touches[ids[1] if i == ids[0] else ids[0]]
	var d0 := old.distance_to(other)
	var d1 := event.position.distance_to(other)
	if d0 < 1.0 or d1 < 1.0:
		return
	# Gedreht wird die Linie vom anderen Finger zu diesem (Richtung egal, die Änderung zählt).
	var angle := wrapf((event.position - other).angle() - (old - other).angle(), -PI, PI)
	touch_gesture.emit((old + other) * 0.5, (event.position + other) * 0.5, d1 / d0, angle)


func _finger_down(pos: Vector2) -> void:
	mouse_active = true
	mouse_pos = pos
	last_key = KEY_NONE
	_finger = {"start": pos, "last": pos, "moved": false, "cmd": &""}
	var hit := _probe(pos, true)
	if hit.cmd != &"":
		mouse_pos = hit.pos
	if hit.cmd != &"" and hit.board == "":
		# Knopf (Menü, Leiste, Würfel …): sofort drücken wie ein Mausklick, beim Heben loslassen.
		touch_mark = ""
		_last_tap = {}
		_finger.cmd = hit.cmd
		_pulse(pos)
		_held.get_or_add(KEYBOARD, {})[TOUCH_HELD_KEY] = hit.cmd
		pressed.emit(KEYBOARD, hit.cmd)


func _finger_move(pos: Vector2) -> void:
	if _finger.is_empty():
		return
	mouse_pos = pos
	if not _finger.moved:
		if pos.distance_to(_finger.start) < TAP_MOVE_PX:
			return
		_finger.moved = true
	if _finger.cmd != &"":
		# Gehaltener Knopf: Zeiger folgt (wie die Maus beim Halten), kein Ziehen des Bretts.
		touch_pointer = true
		pointer_moved.emit(pos)
		touch_pointer = false
		_pointer_cmd = &""
		_pointer_alt = &""
		return
	var rel: Vector2 = pos - _finger.last
	_finger.last = pos
	if rel != Vector2.ZERO:
		pointer_drag.emit(MOUSE_BUTTON_LEFT, rel, pos)


func _finger_up(pos: Vector2, canceled := false) -> void:
	var f := _finger
	_finger = {}
	if f.cmd != &"":
		_unhold(KEYBOARD, TOUCH_HELD_KEY)
		released.emit(KEYBOARD, f.cmd)
		return
	if f.moved or canceled:
		return
	# Doppeltippen (auch auf dem Brett): Gesamtansicht. Das baut nie – gebaut wird erst mit einem zweiten,
	# bewussten Tippen auf den markierten Platz.
	var now := Time.get_ticks_msec()
	if not _last_tap.is_empty() and now - int(_last_tap.t) <= DOUBLE_TAP_MS and pos.distance_to(_last_tap.pos) <= DOUBLE_TAP_PX:
		_last_tap = {}
		camera_home.emit(KEYBOARD)
		return
	_last_tap = {"t": now, "pos": pos}
	# Tippen: jetzt markieren (Vorschau wie beim Überfahren mit der Maus) bzw. auslösen.
	var hit := _probe(pos, false)
	if hit.cmd != &"":
		mouse_pos = hit.pos
	if hit.board != "":
		if hit.board == touch_mark:
			touch_mark = ""
			_fire(hit.cmd, pos)
		else:
			touch_mark = hit.board
		return
	touch_mark = ""
	if hit.cmd != &"":
		_last_tap = {}
		_fire(hit.cmd, pos)
	else:
		pointer_click.emit(pos)


## Was liegt unter dem Finger? {cmd, board, pos}; probe = nur nachsehen (Finger setzt auf), nichts markieren.
## Trifft der Mittelpunkt nichts, zählt die Fingerkuppe: Punkte auf zwei Ringen bis touch_radius() (22 CSS-Punkte),
## der nächste Treffer gewinnt. So ist jeder Knopf für den Finger mindestens 44 Punkte groß, ohne dass er sichtbar
## wächst; liegen zwei Knöpfe nah beieinander, gewinnt der näher am Finger. Der letzte gemeldete Punkt ist der Treffer,
## damit Auswahl und Hover der Oberfläche zu ihm passen.
func _probe(pos: Vector2, probe: bool) -> Dictionary:
	touch_pointer = true
	touch_probe = probe
	var out := _probe_at(pos)
	if out.cmd == &"" and out.board == "":
		var r := touch_radius()
		for p in _ring_points(pos, r):
			var hit := _probe_at(p)
			if hit.cmd != &"" or hit.board != "":
				out = hit
				break
		if out.cmd == &"" and out.board == "" and r > 0.0:
			_probe_at(pos)
	touch_pointer = false
	touch_probe = false
	_pointer_cmd = &""
	_pointer_alt = &""
	_board_claim = ""
	return out


func _probe_at(p: Vector2) -> Dictionary:
	_pointer_cmd = &""
	_pointer_alt = &""
	_board_claim = ""
	pointer_moved.emit(p)
	return {"cmd": _pointer_cmd, "board": _board_claim, "pos": p}


## Probepunkte um den Finger, nach Abstand geordnet (erst waagrecht/senkrecht, dann schräg).
static func _ring_points(pos: Vector2, r: float) -> Array:
	var out := []
	if r <= 0.0:
		return out
	for k in [1.0 / 3.0, 2.0 / 3.0, 1.0]:
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			out.append(pos + d * r * k)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			out.append(pos + d.normalized() * r * k)
	return out


## Zweiter Finger: Tippen und Ziehen des ersten enden, ein gehaltener Knopf wird losgelassen.
func _begin_gesture() -> void:
	if _gesture:
		return
	_gesture = true
	_last_tap = {}
	var f := _finger
	_finger = {}
	if not f.is_empty() and f.cmd != &"":
		_unhold(KEYBOARD, TOUCH_HELD_KEY)
		released.emit(KEYBOARD, f.cmd)


func _fire(cmd: StringName, pos: Vector2) -> void:
	_pulse(pos)
	pressed.emit(KEYBOARD, cmd)
	released.emit(KEYBOARD, cmd)


## Klick-Impuls (Ring am Zeiger) für jeden Linksklick, der etwas trifft; headless ohne Zeichnung.
var click_pulse: Control


func _pulse(pos: Vector2) -> void:
	if not is_inside_tree():
		return
	if click_pulse == null or not is_instance_valid(click_pulse):
		var layer := CanvasLayer.new()
		layer.layer = 127
		add_child(layer)
		click_pulse = load("res://scripts/ui/click_pulse.gd").new()
		layer.add_child(click_pulse)
	click_pulse.pulse(pos)


## Markierung unter dem (ruhenden) Zeiger neu bestimmen, als hätte sich die Maus bewegt.
func refresh_pointer() -> void:
	_pointer_cmd = &""
	_pointer_alt = &""
	pointer_moved.emit(mouse_pos)


## Unter dem Mauszeiger liegt etwas Wählbares (während pointer_moved aufrufen): ein Linksklick löst
## dann cmd aus. Ohne Aufruf bleibt ein Linksklick ohne Wirkung. alt ersetzt dort „back“ beim Rechtsklick
## (z. B. Menge verringern); leer = Rechtsklick bleibt „Zurück“.
func claim_pointer(cmd: StringName = &"accept", alt: StringName = &"") -> void:
	_pointer_cmd = cmd
	_pointer_alt = alt


func _axis_dir(cur: StringName, v: float, neg: StringName, pos: StringName) -> StringName:
	if cur == pos and v < AXIS_RELEASE:
		cur = &""
	elif cur == neg and v > -AXIS_RELEASE:
		cur = &""
	if cur == &"":
		if v >= AXIS_PRESS:
			cur = pos
		elif v <= -AXIS_PRESS:
			cur = neg
	return cur


func _update_dirs(device: int) -> void:
	var st := _state(device)
	var want := {}
	for dir in st.dpad:
		want[dir] = true
	if st.sx != &"":
		want[st.sx] = true
	if st.sy != &"":
		want[st.sy] = true
	var active: Dictionary = st.active
	for dir in active.keys():
		if not want.has(dir):
			active.erase(dir)
			released.emit(device, dir)
	for dir in want:
		if not active.has(dir):
			active[dir] = REPEAT_DELAY
			mouse_active = false
			set_touch_mode(false)
			pressed.emit(device, dir)


func _process(delta: float) -> void:
	_watch_sleep()
	for code in _key_repeat.keys():
		if not _key_repeat.has(code):
			continue
		_key_repeat[code] -= delta
		if _key_repeat[code] <= 0.0:
			# Nach einem Ruckler nicht mehrere Schritte auf einmal nachholen.
			_key_repeat[code] = maxf(_key_repeat[code] + REPEAT_INTERVAL, 0.0)
			var cmd: StringName = keys.get(code, &"")
			if cmd != &"":
				pressed.emit(KEYBOARD, cmd)
	if pointer_refresh and mouse_active and _mouse_held.is_empty() and _drag.is_empty() and _touches.is_empty():
		_refresh_left -= delta
		if _refresh_left <= 0.0:
			_refresh_left = POINTER_REFRESH
			refresh_pointer()
	_watch_home_hold(delta)
	for d in _joy.keys():
		if not _joy.has(d):
			continue
		var active: Dictionary = _joy[d].active
		for dir in active.keys():
			if not active.has(dir):
				continue
			active[dir] -= delta
			if active[dir] <= 0.0:
				active[dir] = maxf(active[dir] + REPEAT_INTERVAL, 0.0)
				pressed.emit(d, dir)


## LB (bzw. seine Taste) HOME_HOLD lang gehalten: einmal je Druck die Gesamtansicht melden.
func _watch_home_hold(delta: float) -> void:
	for d in _home_hold.keys():
		if not _held.has(d) or not (_held[d] as Dictionary).values().has(&"lb"):
			_home_hold.erase(d)
	for d in _held:
		if not (_held[d] as Dictionary).values().has(&"lb"):
			continue
		var t: float = _home_hold.get(d, 0.0)
		if t < 0.0:
			continue
		t += delta
		if t >= HOME_HOLD:
			t = -1.0
			camera_home.emit(d)
		_home_hold[d] = t


## Trigger mit Hysterese: ein Druck je Durchziehen, Loslassen erst deutlich unterhalb.
func _trigger(device: int, axis: int, value: float) -> void:
	var key := TRIGGER_KEY_BASE + axis
	var held: bool = _held.get(device, {}).has(key)
	var cmd: StringName = JOY_TRIGGERS[axis]
	if not held and value >= TRIGGER_PRESS:
		_held.get_or_add(device, {})[key] = cmd
		pressed.emit(device, cmd)
	elif held and value <= TRIGGER_RELEASE:
		_unhold(device, key)
		released.emit(device, cmd)


func _unhold(device: int, key: int) -> void:
	if _held.has(device):
		_held[device].erase(key)


## Gibt alles frei, was das Gerät gerade hält: Richtungen und Befehlstasten.
func _release_all(device: int) -> void:
	var cmds: Array = []
	if _joy.has(device):
		cmds.append_array(_joy[device].active.keys())
		_joy.erase(device)
	if device == KEYBOARD:
		_mouse_held.clear()
		_drag.clear()
		_touches.clear()
		_finger = {}
		_gesture = false
		_key_repeat.clear()
		mouse_active = false
	if _held.has(device):
		for c in _held[device].values():
			if not cmds.has(c):
				cmds.append(c)
		_held.erase(device)
	for c in cmds:
		released.emit(device, c)


## Fenster verliert/bekommt den Fokus (auch Minimieren); die Partie pausiert dann (game_screen, a_screen).
signal focus_changed(focused: bool)
## Nach einer langen Lücke zwischen zwei Bildern (Standby, Ruhezustand): die Partie pausiert.
signal woke
## Ab dieser Lücke zwischen zwei Bildern gilt der PC als aufgewacht (Laden dauert nie so lange).
const WAKE_GAP_MS := 10000
var _last_frame_ms := 0
var focused := true


## Tests: Fokus-Pause trotz headless prüfen.
static var force_blur_pause := false


## Pausiert eine Partie bei Fokusverlust und Standby? Nicht in Tests und Werkzeugen (die laufen oft im Hintergrund).
static func pause_on_blur() -> bool:
	if force_blur_pause:
		return true
	if DisplayServer.get_name() == "headless":
		return false
	for a in OS.get_cmdline_args():
		if str(a).begins_with("res://tests") or str(a).begins_with("res://tools"):
			return false
	return true


## Merkt eine lange Lücke zwischen zwei Bildern (Standby) und meldet sie einmal.
func _watch_sleep() -> void:
	var now := Time.get_ticks_msec()
	if _last_frame_ms > 0 and now - _last_frame_ms > WAKE_GAP_MS:
		woke.emit()  # erst pausieren, dann loslassen (siehe focus_changed)
		release_everything()
	_last_frame_ms = now


## Löst alle gehaltenen Tasten aller Geräte (Fokusverlust, Standby, Controllerwechsel).
func release_everything() -> void:
	var devices: Array = _joy.keys()
	for d in _held.keys():
		if not devices.has(d):
			devices.append(d)
	if not devices.has(KEYBOARD):
		devices.append(KEYBOARD)
	for d in devices:
		_release_all(d)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = true
		_last_frame_ms = 0  # die Zeit ohne Fokus ist kein Standby
		focus_changed.emit(true)
	# Zeiger hat das Fenster verlassen: nichts mehr unter ihm nachführen.
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		mouse_active = false
	# Bei Fokusverlust kommen keine Loslass-Ereignisse mehr: gehaltene Richtungen und Tasten lösen.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused = false
		# Erst melden (die Partie pausiert, die Würfelhand legt ab), dann alles loslassen.
		focus_changed.emit(false)
		release_everything()
