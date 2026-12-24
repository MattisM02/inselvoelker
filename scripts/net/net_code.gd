extends RefCounted
## Einladungscode für das Online-Spiel: 6 Zeichen ("K7P-2QX"), siehe docs/online.md, „Der Einladungscode“.
## Die ersten drei Zeichen nennen den Treffpunkt (net_meet.gd), alle sechs sind das Passwort für den
## Schlüsselaustausch (net_pake.gd). Die Länge trägt die Sicherheit nicht mehr: Raten geht nur im Gespräch
## mit dem Host, je Versuch ein Tipp, mit Sperre – und jeden Neuen bestätigt der Gastgeber selbst.
## Der lange Code hängt an die 6 Zeichen noch Adresse und Port des Hosts (Ersatz, wenn der Treffpunkt ausfällt).
## Zeichen: Ziffern 2–9 und Großbuchstaben ohne I, L, O, U – nichts, das man verwechselt (0/O, 1/I/L, U/V).

const ALPHABET := "23456789ABCDEFGHJKMNPQRSTVWXYZ"
const SHORT_LENGTH := 6
## Zeichen, die den Treffpunkt nennen (die übrigen bleiben allein im Schlüsselaustausch).
const ROOM_CHARS := 3
## Langer Code: 6 Zeichen + 9 Zeichen Adresse (IPv4 32 Bit, Port 8 Bit als Abstand zu DEFAULT_PORT, Prüfung 4 Bit).
const ADDR_CHARS := 9
const LONG_LENGTH := SHORT_LENGTH + ADDR_CHARS
const GROUP := 3
const DEFAULT_PORT := 24680


## Neuer Code aus dem Zufall des Betriebssystems (gleich verteilt über alle 30^6 Möglichkeiten).
static func new_code() -> String:
	var c := Crypto.new()
	var out := ""
	while out.length() < SHORT_LENGTH:
		for b in c.generate_random_bytes(16):
			if b < 240 and out.length() < SHORT_LENGTH:
				out += ALPHABET[b % ALPHABET.length()]
	return out


## Treffpunkt eines Codes (die ersten drei Zeichen).
static func room(code: String) -> String:
	return normalize(code).left(ROOM_CHARS)


## Langer Code aus Code, Adresse und Port; "" bei ungültiger Eingabe.
static func encode(ip: String, port: int, code: String) -> String:
	var parts := ip.split(".")
	var c := normalize(code)
	if parts.size() != 4 or port < DEFAULT_PORT or port > DEFAULT_PORT + 255 or c.length() != SHORT_LENGTH:
		return ""
	var v := 0
	for s in parts:
		if not s.is_valid_int() or int(s) < 0 or int(s) > 255:
			return ""
		v = (v << 8) | int(s)
	v = (v << 8) | (port - DEFAULT_PORT)
	v = (v << 4) | _check(c, v)
	var tail := ""
	for i in ADDR_CHARS:
		tail = ALPHABET[v % 30] + tail
		v /= 30
	return pretty(c + tail)


## Code lesen: {ok, err, short, code, ip, port}. Bindestriche, Leerzeichen und Kleinbuchstaben sind erlaubt.
static func decode(text: String) -> Dictionary:
	var clean := normalize(text)
	if clean.length() == SHORT_LENGTH:
		return {"ok": true, "err": "", "short": true, "code": clean}
	if clean.length() != LONG_LENGTH:
		return {"ok": false, "err": "Der Code hat %d Zeichen." % SHORT_LENGTH}
	var c := clean.left(SHORT_LENGTH)
	var v := 0
	for ch in clean.substr(SHORT_LENGTH):
		v = v * 30 + ALPHABET.find(ch)
	var addr := v >> 4
	if v >= (1 << 44) or _check(c, addr) != (v & 15):
		return {"ok": false, "err": "Der Code stimmt nicht – bitte Tippfehler prüfen."}
	return {"ok": true, "err": "", "short": false, "code": c,
		"ip": "%d.%d.%d.%d" % [(addr >> 32) & 255, (addr >> 24) & 255, (addr >> 16) & 255, (addr >> 8) & 255],
		"port": DEFAULT_PORT + (addr & 255)}


## Code in einem eingefügten Text finden (z. B. „Code: k7p-2qx, bis gleich!“): Wörter aus Code-Zeichen,
## als Ganzes ("K7P2QX") oder in Dreiergruppen ("K7P-2QX", "K7P 2QX", "K7P–2QX"); der lange Code geht vor.
## Sonst der ganze Text, wenn er nur aus Code-Zeichen und Trennern besteht.
static func find_in(text: String) -> String:
	var t := text
	for ch in SEPARATORS:
		t = t.replace(ch, "-")
	var words: Array = []  # [Wort in Großbuchstaben, Text davor bis zum vorigen Wort]
	var re := RegEx.create_from_string("(?i)[0-9a-z]+")
	var last_end := -1
	for m in re.search_all(t):
		words.append([m.get_string().to_upper(), t.substr(last_end, m.get_start() - last_end) if last_end >= 0 else ""])
		last_end = m.get_end()
	# Erst nur Striche zwischen den Gruppen, dann auch Leerzeichen („K7P 2QX“).
	for gaps in [["-"], ["-", " ", " - "]]:
		var found := _find_groups(words, gaps)
		if found != "":
			return found
	var all := normalize(text)
	var rest := t.to_upper()
	for ch in " -\t\n\r":
		rest = rest.replace(ch, "")
	return all if all.length() == rest.length() and all != "" else ""


static func _find_groups(words: Array, gaps: Array) -> String:
	var best := ""
	for i in words.size():
		var w: String = words[i][0]
		if not _all_code(w):
			continue
		if w.length() == LONG_LENGTH:
			return w
		if w.length() == SHORT_LENGTH and best == "":
			best = w
		if w.length() != GROUP:
			continue
		var joined := w
		var j := i + 1
		while j < words.size() and joined.length() < LONG_LENGTH and gaps.has(words[j][1]) \
				and str(words[j][0]).length() == GROUP and _all_code(words[j][0]):
			joined += words[j][0]
			j += 1
		if joined.length() == LONG_LENGTH:
			return joined
		if joined.length() >= SHORT_LENGTH and best == "":
			best = joined.left(SHORT_LENGTH)
	return best


## Striche und Leerzeichen, die beim Kopieren aus Nachrichten statt „-“ oder „ “ ankommen können.
const SEPARATORS := ["‐", "‑", "‒", "–", "—", "―", "−", "\u00a0", "\u202f"]


static func _all_code(w: String) -> bool:
	for ch in w:
		if not ALPHABET.contains(ch):
			return false
	return true


## Einladungslink: Code aus dem Suchteil einer Adresse („?code=K7P2QX“, auch „k7p-2qx“). Nur ein kurzer Code aus
## gültigen Zeichen zählt (Groß-/Kleinschreibung und Bindestriche egal); alles andere wird verworfen ("").
static func from_query(search: String) -> String:
	var q := search.strip_edges().trim_prefix("?")
	for part in q.split("&", false):
		if part.get_slice("=", 0).to_lower() != "code" or not part.contains("="):
			continue
		# Nicht allgemein dekodieren (ein „%00“ würde den Rest abschneiden): nur der kodierte Strich ist erlaubt.
		var v := part.substr(part.find("=") + 1).replace("%2D", "-").replace("%2d", "-").to_upper().replace("-", "")
		if v.length() == SHORT_LENGTH and _all_code(v):
			return v
		return ""
	return ""


## Nur gültige Zeichen, groß, ohne Trenner (höchstens LONG_LENGTH Zeichen).
static func normalize(text: String) -> String:
	var out := ""
	for ch in text.to_upper():
		if ALPHABET.contains(ch) and out.length() < LONG_LENGTH:
			out += ch
	return out


## Dreiergruppen mit Bindestrich (auch für unfertige Eingaben): "K7P-2QX".
static func pretty(text: String) -> String:
	var clean := normalize(text)
	var groups: PackedStringArray = []
	for i in range(0, clean.length(), GROUP):
		groups.append(clean.substr(i, GROUP))
	return "-".join(groups)


## Prüfung der Adresse im langen Code (4 Bit, an den Code gebunden).
static func _check(code: String, addr: int) -> int:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(("lang" + code + str(addr)).to_utf8_buffer())
	return hc.finish()[0] & 15
