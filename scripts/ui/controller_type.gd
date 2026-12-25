extends RefCounted
## Erkennt die Art eines Eingabegeräts aus Name und GUID (SDL) und liefert die Anzeige dazu.
## Reine Funktionen, damit Tests sie ohne angeschlossene Controller prüfen können.
##
## Typen: joycon_l, joycon_r, joycon_pair, pro, xbox, playstation, steamdeck, generic, keyboard, touch.
## „touch“ ist keine eigene Geräteart im Router: Tippt ein Finger, zeigt das Tastatur-Gerät (Maus und Finger
## gehören dazu) Hinweise als antippbare Knöpfe ohne Tastenbilder (eff), bis wieder Taste, Maus oder Controller
## benutzt werden (InputRouter.touch_mode).
## Tasten werden im ganzen Spiel nach Lage gezeigt (Designkonzept v2, Abschnitt 6): Bestätigen ist
## die untere Taste der Raute, Zurück die rechte. Nintendo-Controller folgen der Switch-Konvention:
## Bestätigen = A (rechts), Zurück = B (unten); beim quer gehaltenen Joy-Con ebenso rechts/unten.

const KEYBOARD := -1  # entspricht InputRouter.KEYBOARD

## USB-Herstellerkennungen (in der SDL-GUID an Stelle 8–11, Byte-Reihenfolge vertauscht).
const VENDOR_NINTENDO := 0x057e
const VENDOR_SONY := 0x054c
const VENDOR_MICROSOFT := 0x045e
const VENDOR_VALVE := 0x28de
## Steam Deck (eingebauter Controller).
const PRODUCT_STEAM_DECK := 0x1205
## Nintendo-Produktkennungen.
const PRODUCT_JOYCON_L := 0x2006
const PRODUCT_JOYCON_R := 0x2007
const PRODUCT_JOYCON_PAIR := 0x2008
const PRODUCT_PRO := 0x2009

const NAMES := {
	"joycon_l": "Joy-Con (L)",
	"joycon_r": "Joy-Con (R)",
	"joycon_pair": "Joy-Con-Paar",
	"pro": "Pro Controller",
	"xbox": "Xbox-Controller",
	"playstation": "PlayStation-Controller",
	"steamdeck": "Steam Deck",
	"generic": "Controller",
	"keyboard": "Tastatur",
	"touch": "Touch",
}

## Lage der Taste je Befehl in der Raute: 0 oben, 1 rechts, 2 unten, 3 links (Grundbelegung).
const POSITION := {&"accept": 2, &"back": 1, &"x": 3, &"y": 0}
## Nintendo: Bestätigen rechts (A), Zurück unten (B).
const POSITION_NINTENDO := {&"accept": 1, &"back": 2, &"x": 3, &"y": 0}

## Tastatur: Beschriftung der Taste je Befehl (siehe InputRouter.KEYS).
const KEY_LABELS := {
	&"accept": "Enter", &"back": "Esc", &"x": "X", &"y": "Y", &"start": "Tab",
	&"lb": "Q", &"rb": "E", &"lt": "H", &"rt": "N", &"left": "⯇", &"right": "⯈", &"up": "⯅", &"down": "⯆",
}

## Apple-Tastatur (Mac/iPad, Safari): Symbole statt Wörter (⏎ ⎋ ⌘ ⌥ ⌃). null = noch nicht erkannt; Tests setzen es fest.
static var apple_override = null
static var _apple_cached := -1
## Tastenbild für Zurück auf Apple-Tastaturen.
const APPLE_BACK := "⌘."


## Läuft das Spiel auf macOS/iOS/iPadOS? Web: ivWeb.apple() (Safari meldet auf dem iPad „Macintosh“, darum
## prüft die Seite auch die Touch-Punkte); sonst OS.get_name().
static func is_apple() -> bool:
	if apple_override != null:
		return bool(apple_override)
	if _apple_cached < 0:
		var a := OS.get_name() in ["macOS", "iOS"]
		if not a and OS.has_feature("web"):
			var w = JavaScriptBridge.get_interface("ivWeb")
			a = w != null and bool(w.apple())
		_apple_cached = 1 if a else 0
	return _apple_cached == 1


## Befehlstaste für Kurzbefehle: „⌘“ auf Apple, sonst „Strg“.
static func mod_label() -> String:
	return "⌘" if is_apple() else "Strg"


## „Strg+V“ / „⌘V“.
static func combo(letter: String) -> String:
	return mod_label() + letter if is_apple() else "Strg+" + letter


## Tastatur: Haupttaste je Befehl, wenn die Belegung geändert wurde (InputRouter.set_key_bindings); leer = Grundbelegung.
static var key_overrides := {}


## Zuletzt hat ein Finger getippt (InputRouter.touch_mode): Das Tastatur-Gerät zeigt Hinweise für Touch.
static var touch := false


## Geräteart für die Anzeige: Tastatur wird zu „touch“, solange zuletzt ein Finger getippt hat.
static func eff(kind: String) -> String:
	return "touch" if touch and kind == "keyboard" else kind


## Auf dem Brett (Spiel/Anleitung, ohne Pause)? Setzen GameScreen und Tutorial. Die Tastenbilder hängen nicht
## mehr davon ab: Esc ist überall Zurück (Mattis 23.12.2026), auf dem Brett öffnet es die Pause nur, wenn es
## nichts abzubrechen gibt; die Pause zeigt Tab.
static var on_board := false


## Hat „Zurück“ in diesem Fenster eine Wirkung (abbrechen/schließen)? Sonst öffnet Esc auf dem Brett die Pause.
static func widget_backs(w: Object) -> bool:
	if w == null:
		return false
	if w.has_method("backs"):
		return w.backs()
	if "back_allowed" in w:
		return bool(w.back_allowed)
	if "cancellable" in w:
		return bool(w.cancellable)
	return false

## Archipel: Start (Options/Menü) erklärt Gebäude, die Pause liegt auf der zweiten Mitteltaste (Create/Ansicht). Dann
## zeigen die Tastenbilder für Pause diese Taste. Das klassische Spiel lässt es aus: dort pausieren beide.
static var split_start := false


## Beschriftung der Tastaturtaste für einen Befehl (geänderte Belegung berücksichtigt).
static func key_label(cmd: StringName) -> String:
	# Apple: Zurück zeigt ⌘. (Befehl-Punkt, Abbrechen wie in macOS/iPadOS); die iPad-Tastaturen haben kein Esc.
	# Esc und ⌘⌫ gehen dort weiter (InputRouter.is_apple_back).
	if is_apple() and cmd == &"back" and int(key_overrides.get(cmd, KEY_ESCAPE)) == KEY_ESCAPE:
		return APPLE_BACK
	if key_overrides.has(cmd):
		return keycode_label(int(key_overrides[cmd]))
	if is_apple() and cmd == &"accept":
		return "⏎"
	return KEY_LABELS.get(cmd, str(cmd))


## Kurzer Name einer Taste (physischer Keycode) in der Tastaturbelegung des Systems.
static func keycode_label(code: int) -> String:
	match code:
		KEY_ENTER, KEY_KP_ENTER:
			return "⏎" if is_apple() else "Enter"
		KEY_ESCAPE:
			return "⎋" if is_apple() else "Esc"
		KEY_META:
			return "⌘" if is_apple() else OS.get_keycode_string(KEY_META)
		KEY_ALT:
			return "⌥" if is_apple() else OS.get_keycode_string(KEY_ALT)
		KEY_CTRL:
			return "⌃" if is_apple() else mod_label()
		KEY_UP:
			return "⯅"
		KEY_DOWN:
			return "⯆"
		KEY_LEFT:
			return "⯇"
		KEY_RIGHT:
			return "⯈"
		KEY_SPACE:
			return "Leertaste"
		KEY_BACKSPACE:
			return "⌫"
	var shown := code
	if DisplayServer.get_name() != "headless":
		var local := DisplayServer.keyboard_get_label_from_physical(code)
		if local != KEY_NONE:
			shown = local
	return OS.get_keycode_string(shown)


## Typ aus Gerätename und GUID; device = KEYBOARD ergibt immer "keyboard".
static func detect(device: int, joy_name: String, guid := "") -> String:
	if device == KEYBOARD:
		return "keyboard"
	var n := joy_name.to_lower()
	var ids := ids_from_guid(guid)
	var vendor: int = ids.vendor
	var product: int = ids.product
	# Joy-Cons zuerst: „Joy-Con (L/R)“ enthält sowohl „(l“ als auch „r)“.
	if n.contains("joy-con") or n.contains("joycon") or (vendor == VENDOR_NINTENDO and product in [PRODUCT_JOYCON_L, PRODUCT_JOYCON_R, PRODUCT_JOYCON_PAIR]):
		if n.contains("l/r") or n.contains("combined") or n.contains("pair") or product == PRODUCT_JOYCON_PAIR:
			return "joycon_pair"
		if n.contains("(l)") or n.ends_with(" l") or n.contains("left") or product == PRODUCT_JOYCON_L:
			return "joycon_l"
		if n.contains("(r)") or n.ends_with(" r") or n.contains("right") or product == PRODUCT_JOYCON_R:
			return "joycon_r"
		return "joycon_pair"
	if n.contains("pro controller") or (vendor == VENDOR_NINTENDO and product == PRODUCT_PRO):
		return "pro"
	if n.contains("nintendo") or n.contains("switch") or vendor == VENDOR_NINTENDO:
		return "pro"
	# Steam Deck: eigener Name/Produkt, oder Steams virtueller Controller auf dem Deck (SteamOS setzt SteamDeck=1).
	if n.contains("steam deck") or (vendor == VENDOR_VALVE and product == PRODUCT_STEAM_DECK):  # i18n: aus
		return "steamdeck"
	if (n.contains("steam") or vendor == VENDOR_VALVE) and on_steam_deck():
		return "steamdeck"
	if n.contains("xbox") or n.contains("xinput") or n.contains("x-box") or vendor == VENDOR_MICROSOFT:
		return "xbox"
	for key in ["playstation", "dualsense", "dualshock", "ps3", "ps4", "ps5", "sony", "wireless controller"]:
		if n.contains(key):
			return "playstation"
	if vendor == VENDOR_SONY:
		return "playstation"
	return "generic"


## Läuft das Spiel auf einem Steam Deck? (SteamOS setzt die Umgebungsvariable SteamDeck=1.)
## force_steam_deck: Tests und Aufnahmen tun so, als ob.
static var force_steam_deck := false


static func on_steam_deck() -> bool:
	return force_steam_deck or OS.get_environment("SteamDeck") == "1"


## Hersteller- und Produktkennung aus einer SDL-GUID (32 Hex-Zeichen); 0, wenn nicht lesbar.
static func ids_from_guid(guid: String) -> Dictionary:
	var g := guid.strip_edges().to_lower()
	if g.length() < 20 or not g.is_valid_hex_number():
		return {"vendor": 0, "product": 0}
	return {"vendor": _le16(g.substr(8, 4)), "product": _le16(g.substr(16, 4))}


static func _le16(hex4: String) -> int:
	return (hex4.substr(2, 2) + hex4.substr(0, 2)).hex_to_int()


## Anzeigename des Typs („Joy-Con (L)“, „Tastatur“ …).
static func display_name(kind: String) -> String:
	return NAMES.get(kind, NAMES.generic)


## Nintendo-Controller (Joy-Con, Pro Controller): Bestätigen und Zurück nach Switch-Konvention getauscht.
static func is_nintendo(kind: String) -> bool:
	return kind in ["joycon_l", "joycon_r", "joycon_pair", "pro"]


## Lage der Taste für einen Befehl je Controller-Typ (0 oben, 1 rechts, 2 unten, 3 links; -1 = keine Raute).
static func position(kind: String, cmd: StringName) -> int:
	var table: Dictionary = POSITION_NINTENDO if is_nintendo(kind) else POSITION
	return table.get(cmd, -1)


## Wird das Gerät quer gehalten (einzelner Joy-Con)?
static func is_sideways(kind: String) -> bool:
	return kind == "joycon_l" or kind == "joycon_r"


## Beschriftung der Start-Taste.
static func start_label(kind: String) -> String:
	if split_start and not is_sideways(kind):
		match kind:
			"joycon_pair", "pro":
				return "−"
			"playstation":
				return "Create"
			"xbox", "steamdeck":
				return "Ansicht"
			"generic":
				return "Select"
	return _start_button(kind)


## Taste für die Erklärung im Archipel. Ein einzelner Joy-Con hat nur eine Mitteltaste (Pause): dort der Stickdruck.
static func explain_label(kind: String) -> String:
	if kind == "keyboard":
		return "I"
	return "Stickdruck" if is_sideways(kind) else _start_button(kind)


## Taste der Volkskarte: Tastatur K (V ist der Verlauf), Gamepads rechter Stickdruck, ein einzelner Joy-Con sein Stickdruck.
static func volk_label(kind: String) -> String:
	if kind == "keyboard":
		return "K"
	if is_sideways(kind):
		return "Stickdruck"
	match kind:
		"playstation", "steamdeck":
			return "R3"
		"pro", "joycon_pair":
			return "R-Stick"
	return "RS"


static func _start_button(kind: String) -> String:
	match kind:
		"keyboard":
			return "Tab"
		"joycon_l":
			return "−"
		"joycon_r", "joycon_pair", "pro":
			return "+"
		"playstation":
			return "Options"
		"xbox", "steamdeck":
			return "Menü"
	return "Start"


## Kurzer Text für einen Befehl, z. B. in Fließtext („Enter“, „+“); Gamepads: Lage-Wort.
static func short_label(kind: String, cmd: StringName) -> String:
	kind = eff(kind)
	if kind == "touch":
		return button_text(kind, cmd)
	if kind == "keyboard":
		return key_label(cmd)
	if cmd == &"start":
		return start_label(kind)
	match position(kind, cmd):
		0:
			return "oben"
		1:
			return "rechts"
		2:
			return "unten"
		3:
			return "links"
	return str(cmd)


static var _hint_re: RegEx


## Beschriftung einer Taste in Hinweistexten je Controller-Typ (Befehl wie in InputRouter;
## &"zoom" = beide Schultertasten). Nintendo-Controller: Bestätigen ist A (rechts), Zurück B (unten).
static func button_text(kind: String, cmd: StringName) -> String:
	kind = eff(kind)
	if kind == "touch":
		# Keine Tasten: was der Finger tut bzw. wie der Knopf in der Hinweiszeile heißt.
		var words := {&"accept": "Tippen", &"back": "Zurück", &"start": "Pause", &"move": "Ziehen", &"zoom": "Zwei Finger"}
		return String(TranslationServer.translate(words.get(cmd, str(cmd).to_upper())))
	if cmd == &"start":
		return key_label(&"start") if kind == "keyboard" else start_label(kind)
	var table: Dictionary
	match kind:
		"keyboard":
			table = {&"zoom": key_label(&"lb") + "/" + key_label(&"rb"), &"move": "Pfeiltasten"}
			for c in [&"accept", &"back", &"x", &"y", &"lt", &"rt", &"lb", &"rb"]:
				table[c] = key_label(c)
		"pro", "joycon_pair":
			table = {&"accept": "A", &"back": "B", &"x": "Y", &"y": "X", &"zoom": "L/R", &"move": "Stick/Kreuz",
				&"lt": "ZL", &"rt": "ZR", &"lb": "L", &"rb": "R"}
		"joycon_l", "joycon_r":
			table = {&"accept": "Rechts", &"back": "Unten", &"x": "Links", &"y": "Oben", &"zoom": "SL/SR", &"move": "Stick",
				&"lt": "–", &"rt": "–", &"lb": "SL", &"rb": "SR"}
		"playstation":
			table = {&"accept": "Kreuz", &"back": "Kreis", &"x": "Quadrat", &"y": "Dreieck", &"zoom": "L1/R1", &"move": "Stick/Steuerkreuz",
				&"lt": "L2", &"rt": "R2", &"lb": "L1", &"rb": "R1"}
		"steamdeck":
			table = {&"accept": "A", &"back": "B", &"x": "X", &"y": "Y", &"zoom": "L1/R1", &"move": "Stick/Kreuz",
				&"lt": "L2", &"rt": "R2", &"lb": "L1", &"rb": "R1"}
		_:
			table = {&"accept": "A", &"back": "B", &"x": "X", &"y": "Y", &"zoom": "LB/RB", &"move": "Stick/Kreuz",
				&"lt": "LT", &"rt": "RT", &"lb": "LB", &"rb": "RB"}
	# Tastennamen wie „Rechts“ (Joy-Con) oder „Kreuz“ (PlayStation) in der eingestellten Sprache.
	return String(TranslationServer.translate(table.get(cmd, str(cmd))))


## Übersetzt einen Hinweistext in der Grundschreibweise (A = bestätigen, B = zurück, X, Y, + = Start,
## LB/RB = Zoom, Stick/Kreuz = bewegen) in die Beschriftung des Controllers, z. B. für die Tastatur
## „A: setzen · +: Pause“ -> „Enter: setzen · Tab: Pause“.
static func hint_text(kind: String, text: String) -> String:
	# Erst übersetzen (die Tastennamen A/B/X/Y/+/LB/RB bleiben gleich), dann Tasten des Geräts einsetzen.
	var src := text
	text = String(TranslationServer.translate(text))
	if _hint_re == null:
		_hint_re = RegEx.create_from_string("(?<![\\wÄÖÜäöüß+])(?<!z\\. )(Stick/Kreuz|Stick/D-pad|LB/RB|LT|RT|A|B|X|Y|\\+)(?=[\\s:,·)]|\\.(?:\\s|$)|$)")
	var re := _hint_re
	var map := {"A": &"accept", "B": &"back", "X": &"x", "Y": &"y", "+": &"start", "LB/RB": &"zoom", "Stick/Kreuz": &"move", "Stick/D-pad": &"move",
		"LT": &"lt", "RT": &"rt"}
	# Nur Tasten, die schon der deutsche Text nennt: sonst würde der englische Artikel „A“ zur Taste.
	var named := {}
	for m in re.search_all(src):
		named[map[m.get_string(1)]] = true
	var out := ""
	var at := 0
	for m in re.search_all(text):
		if not named.has(map[m.get_string(1)]):
			continue
		out += text.substr(at, m.get_start() - at) + button_text(kind, map[m.get_string(1)])
		at = m.get_end()
	return out + text.substr(at)


## Tasten der Grundschreibweise (Hinweistexte) -> Befehl für ButtonGlyph.
const HINT_KEYS := {"A": &"accept", "B": &"back", "X": &"x", "Y": &"y", "+": &"start", "LB/RB": &"zoom",
	"Stick/Kreuz": &"move", "Hoch": &"up", "Up": &"up", "Hoch/Runter": &"updown", "Links/Rechts": &"leftright", "F8": &"F8", "F1": &"F1", "LT": &"lt", "RT": &"rt",
	# Englische Hinweise (übersetzte Grundschreibweise).
	"Stick/D-pad": &"move", "Up/Down": &"updown", "Left/Right": &"leftright"}


## Zerlegt einen Hinweis in der Grundschreibweise („A: setzen · LB/RB: Zoom · +: Pause“) in
## [{keys = [Befehl, …], text = "setzen"}, …] für eine Zeile aus Tastenbildern. Teile ohne
## erkannte Tasten (z. B. „Der Computer spielt …“) kommen mit leerem keys als reiner Text.
static func hint_pairs(text: String) -> Array:
	var out: Array = []
	text = String(TranslationServer.translate(text))
	for part in text.split(" · ", false):
		var colon := part.find(": ")
		var keys: Array = []
		if colon > 0:
			var ok := true
			for tok in part.substr(0, colon).replace(" oder ", " / ").replace(" or ", " / ").split(" / ", false):
				var t := tok.strip_edges()
				if HINT_KEYS.has(t):
					keys.append(HINT_KEYS[t])
				else:
					ok = false
			if not ok:
				keys = []
		if keys.is_empty():
			out.append({"keys": [], "text": part})
		else:
			out.append({"keys": keys, "text": _cap(part.substr(colon + 2))})
	return out


## Beschriftung einer Taste beginnt groß, wie auf Knöpfen und in den Menüs („Auswählen“, „Zurück“): Die
## Grundschreibweise nennt sie klein („A: bestätigen“), weil sie auch als Satz vorgelesen wird.
static func _cap(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1)
