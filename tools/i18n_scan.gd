extends RefCounted
## Findet alle Spielertexte (deutsche Zeichenketten) in scripts/ und data/*.json.
## Grundlage für locale/translations.csv und den Test „jeder Text hat einen englischen Eintrag“.
## Nicht erfasst: Kommentare, Entwicklermeldungen (push_warning/push_error/print), Kennungen
## (klein_mit_unterstrich, GROSS_MIT_UNTERSTRICH), Pfade, reine Platzhalter und StringNames (&"…").
## Einzelne Zeichenketten, die kein Spielertext sind, schließt `# i18n: aus` am Zeilenende aus.

const ROOTS := ["res://scripts"]
const JSON_FILES := ["res://data/balance.json", "res://data/archipel.json"]
## Dateien nur mit Entwicklerausgaben (keine Spielertexte), z. B. die Release-Prüfung --qa-autoplay.
const SKIP_FILES := ["res://scripts/platform/qa_autoplay.gd"]
## JSON-Felder mit Spielertext (Namen und Beschreibungen).
const JSON_TEXT_KEYS := ["name", "title", "text", "text_more", "desc", "description", "short", "strength", "weakness", "ability_name", "ability_desc", "label", "hint", "symbol_name", "style", "color_name", "playstyle", "passive"]
## Kleingeschriebene Wörter und Hüllen, die als Spielertext angezeigt werden (sonst wie Kennungen übergangen).
const EXTRA := ["an", "aus", "unbegrenzt", "nichts", "niemand", "erste", "zweite", "spielt", "nutzt", "gegen",
	"bietet", "tauscht", "handelt", "bereit", "frei", "weiter", "⯇ %s ⯈", "%d %s", "Stick/Kreuz",
	"Stick/Steuerkreuz"]
const DEV_CALLS := ["push_warning(", "push_error(", "print(", "printerr(", "prints(", "print_rich(", "assert(", "print_debug("]


## Liefert {text: "datei:zeile"} aller gefundenen Spielertexte.
static func scan() -> Dictionary:
	var out := {}
	for root in ROOTS:
		for path in _files(root, ".gd"):
			if path not in SKIP_FILES:
				_scan_gd(path, out)
	for path in JSON_FILES:
		_scan_json(path, out)
	for s in EXTRA:
		if not out.has(s):
			out[s] = "tools/i18n_scan.gd:EXTRA"
	return out


static func _files(dir: String, ext: String) -> Array:
	var res: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return res
	for f in d.get_files():
		if f.ends_with(ext):
			res.append(dir.path_join(f))
	for sub in d.get_directories():
		res.append_array(_files(dir.path_join(sub), ext))
	return res


static var _str_re: RegEx


static func _scan_gd(path: String, out: Dictionary) -> void:
	if _str_re == null:
		_str_re = RegEx.create_from_string("([&^]?)\"((?:[^\"\\\\]|\\\\.)*)\"")
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var n := 0
	while not f.eof_reached():
		var line := f.get_line()
		n += 1
		var t := line.strip_edges()
		if t.begins_with("#") or t.begins_with("##") or "# i18n: aus" in line:
			continue
		var dev := false
		for c in DEV_CALLS:
			if c in t:
				dev = true
		if dev:
			continue
		for m in _str_re.search_all(line):
			if m.get_string(1) != "":
				continue
			# Zeichenkette hinter einem Kommentar überspringen.
			var before := line.substr(0, m.get_start())
			if _in_comment(before):
				break
			var s := unescape(m.get_string(2))
			if is_player_text(s) and not out.has(s):
				out[s] = "%s:%d" % [path.trim_prefix("res://"), n]


## Wie im GDScript-Quelltext: \n, \t, \", \\ und \uXXXX.
static func unescape(raw: String) -> String:
	if _uni_re == null:
		_uni_re = RegEx.create_from_string("\\\\u([0-9a-fA-F]{4})")
	var out := raw
	for m in _uni_re.search_all(raw):
		out = out.replace(m.get_string(0), String.chr(m.get_string(1).hex_to_int()))
	return out.c_unescape()


## Liegt ein # außerhalb von Zeichenketten vor dieser Stelle?
static func _in_comment(before: String) -> bool:
	var in_str := false
	var esc := false
	for ch in before:
		if esc:
			esc = false
			continue
		if ch == "\\":
			esc = true
		elif ch == "\"":
			in_str = not in_str
		elif ch == "#" and not in_str:
			return true
	return false


static func _scan_json(path: String, out: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	_walk_json(data, path.trim_prefix("res://"), out)


static func _walk_json(v, where: String, out: Dictionary) -> void:
	if v is Dictionary:
		for k in v:
			var x = v[k]
			if x is String and str(k) in JSON_TEXT_KEYS and is_player_text(x) and not out.has(x):
				out[x] = "%s:%s" % [where, k]
			else:
				_walk_json(x, where, out)
	elif v is Array:
		for x in v:
			_walk_json(x, where, out)


static var _ident_re: RegEx
static var _letters_re: RegEx
static var _numbered_re: RegEx
static var _word_re: RegEx
static var _uni_re: RegEx


## Sieht die Zeichenkette wie Text für Spieler aus?
static func is_player_text(s: String) -> bool:
	if _ident_re == null:
		_ident_re = RegEx.create_from_string("^[A-Za-z0-9_./:#-]*$")
		_letters_re = RegEx.create_from_string("[A-Za-zÄÖÜäöüß]{2,}")
		_word_re = RegEx.create_from_string("[A-ZÄÖÜ][a-zäöüß]{3,}")
		_numbered_re = RegEx.create_from_string("^[A-Za-z]+%[0-9.]*[dfs]$")
	if s.strip_edges() == "":
		return false
	if "://" in s or s.begins_with("res:") or s.begins_with("user:"):
		return false
	if _letters_re.search(s) == null:
		return false
	# Kennungen und Pfade: nur Buchstaben/Ziffern/_./- ohne Leerzeichen, und nicht wie ein Wort geschrieben.
	if _ident_re.search(s) != null:
		var has_umlaut := false
		for ch in "ÄÖÜäöüß":
			if ch in s:
				has_umlaut = true
		# Ein großgeschriebenes deutsches Wort („Zurück“, „Optionen“) zählt, eine Kennung nicht.
		var word := s.length() >= 2 and s[0] == s[0].to_upper() and s[0] != s[0].to_lower() and s.substr(1) == s.substr(1).to_lower() and not "_" in s and not "/" in s and not "." in s
		# Zusammengesetzte Wörter wie „3D-Modelle“.
		var compound := "-" in s and _word_re.search(s) != null and not "_" in s and not "/" in s and not "." in s
		if not (word or has_umlaut or compound):
			return false
	# Format- und Ressourcen-Muster wie "%s_%d" oder "res_%s.webp".
	if s.ends_with(".png") or s.ends_with(".webp") or s.ends_with(".tscn") or s.ends_with(".gd") or s.ends_with(".ogg") or s.ends_with(".glb"):
		return false
	# Interne Schlüssel und Knotennamen mit Nummer („Hex%d“, „row|%s“, „icon_%d“).
	if "|" in s or "_%" in s or _numbered_re.search(s) != null:
		return false
	# Reguläre Ausdrücke, Kommandozeilen-Schalter und Dateimuster.
	if "(?:" in s or "\\d" in s or s.begins_with("--") or s.ends_with(".json") or s.ends_with(".cfg"):
		return false
	# BBCode ohne Text.
	if s.begins_with("[") and s.ends_with("]") and not " " in s:
		return false
	return true
