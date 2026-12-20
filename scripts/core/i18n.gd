extends RefCounted
## Übersetzung: Deutsch ist die Quellsprache, die deutschen Texte sind die Schlüssel.
## locale/translations.csv (Spalten keys,en) enthält jede Spielerzeichenkette einmal; Vorlagen mit
## Platzhaltern wie "Zug %d: %s" gelten auch für fertig zusammengesetzte Texte („Zug 3: Bergvolk“ ->
## „Turn 3: Mountain Folk“); eingesetzte Wörter werden dabei selbst übersetzt.
## Godot übersetzt Label-, Button- und RichTextLabel-Texte selbst (auto_translate); für selbst
## gezeichnete Texte gilt tr().
## Englische Verben nach einem Namen stehen als {Einzahl|Mehrzahl}: "%s {wins|win}!" ergibt „Anna – Highlanders
## wins!“, aber „Highlanders win!“ (Volksnamen aus PLURAL_NAMES).
## Nutzung: const I18n = preload("res://scripts/core/i18n.gd")
##          I18n.setup()              # einmal beim Start
##          I18n.apply("auto")        # "auto" (Systemsprache), "de" oder "en"

const CSV_PATH := "res://locale/translations.csv"
const SUPPORTED := ["de", "en"]
## Englische Volksnamen in der Mehrzahl (die Trade League ist Einzahl).
const PLURAL_NAMES: Array[String] = ["Highlanders", "Rangers", "Seafarers"]  # i18n: aus

static var _translation: PatternTranslation = null


## Lädt die Tabelle und meldet die englische Übersetzung an (mehrfacher Aufruf ist harmlos).
static func setup() -> void:
	if _translation != null:
		return
	_translation = PatternTranslation.new()
	_translation.set_locale("en")
	_translation.load_csv(CSV_PATH)
	TranslationServer.add_translation(_translation)


## Sprache setzen: "auto" nimmt die Systemsprache (Deutsch, sonst Englisch).
static func apply(lang: String) -> void:
	setup()
	TranslationServer.set_locale(resolve(lang))


static func resolve(lang: String) -> String:
	if lang in SUPPORTED:
		return lang
	return "de" if OS.get_locale_language() == "de" else "en"


static func current() -> String:
	return TranslationServer.get_locale().substr(0, 2)


## Fertiger Satz aus Vorlage und schon übersetzten Werten; englische Verben richten sich nach dem Namen davor
## („Highlanders build a path.“, „Player 1 builds a path.“).
static func fill(de: String, args: Array) -> String:
	setup()
	if current() == "en" and _translation.agreeing.has(de):
		return PatternTranslation._agree(_translation.agreeing[de], args) % args
	return String(TranslationServer.translate(de)) % args


## Englischer Text für einen deutschen (exakt oder über Vorlagen); "" = unbekannt.
static func english(src: String) -> String:
	setup()
	return _translation.lookup(src)


## Alle Schlüssel der Tabelle mit englischem Text (für Tests).
static func table() -> Dictionary:
	setup()
	return _translation.exact


class PatternTranslation:
	extends Translation

	## Deutscher Text -> englischer Text.
	var exact: Dictionary = {}
	## Vorlagen mit {Einzahl|Mehrzahl} im Original (siehe fill).
	var agreeing: Dictionary = {}
	## [RegEx, englische Vorlage, Platzhalter-Liste] für Vorlagen mit %s/%d/…, längste zuerst.
	var patterns: Array = []
	## Bruchstücke aus zusammengesetzten Texten („Ertrag: “, „ und “), längste zuerst.
	var fragments: Array = []
	var _cache: Dictionary = {}
	var _depth := 0

	func load_csv(path: String) -> void:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			push_warning("Übersetzung fehlt: %s" % path)
			return
		var header := f.get_csv_line()
		var col := header.find("en")
		if col < 0:
			col = 1
		while not f.eof_reached():
			var row := f.get_csv_line()
			if row.size() <= col or row[0] == "":
				continue
			var de := row[0].c_unescape() if "\\n" in row[0] else row[0]
			var en := row[col].c_unescape() if "\\n" in row[col] else row[col]
			if en == "":
				continue
			exact[de] = _agree(en, [])
			if "{" in en:
				agreeing[de] = en
			if "%" in de:
				_add_pattern(de, en)
			elif de != de.strip_edges() and de.strip_edges().length() >= 3:
				fragments.append(de)
		patterns.sort_custom(func(a, b): return a[3] > b[3])
		fragments.sort_custom(func(a, b): return a.length() > b.length())

	## {Einzahl|Mehrzahl} auflösen: Es gilt das letzte eingesetzte Wort davor (ohne eins: Einzahl).
	static func _agree(en: String, args: Array) -> String:
		if not "{" in en:
			return en
		var marker := RegEx.create_from_string("\\{([^|{}]*)\\|([^|{}]*)\\}")
		var spec := RegEx.create_from_string("%[-+ 0]*\\d*(?:\\.\\d+)?[sdfxXc]")
		var out := ""
		var last := 0
		for m in marker.search_all(en):
			var n := spec.search_all(en.substr(0, m.get_start()).replace("%%", "")).size()
			var plural: bool = n > 0 and n <= args.size() and str(args[n - 1]) in PLURAL_NAMES
			out += en.substr(last, m.get_start() - last) + m.get_string(2 if plural else 1)
			last = m.get_end()
		return out + en.substr(last)

	## Vorlage -> regulärer Ausdruck. Unterstützt %s, %d, %5.1f, %02d, %%.
	func _add_pattern(de: String, en: String) -> void:
		var spec := RegEx.create_from_string("%(%|[-+ 0]*\\d*(?:\\.\\d+)?[sdfxXc])")
		var rx := "^"
		var last := 0
		var specs: Array = []
		var literal_len := 0
		for m in spec.search_all(de):
			var lit := de.substr(last, m.get_start() - last)
			rx += _escape(lit)
			literal_len += lit.length()
			var s := m.get_string(1)
			if s == "%":
				rx += "%"
			elif s.ends_with("d"):
				# „%+d“ schreibt immer ein Vorzeichen: ohne Vorzeichen passt die Vorlage nicht („2 SP“ ist nicht „+2 SP“).
				rx += "([+-]\\d+)" if "+" in s else "(-?\\d+)"
				specs.append("d")
			elif s.ends_with("f"):
				rx += "(-?[\\d.]+)"
				specs.append("f")
			else:
				rx += "(.+?)"
				specs.append("s")
			last = m.get_end()
		var tail := de.substr(last)
		rx += _escape(tail) + "$"
		literal_len += tail.length()
		if specs.is_empty() or literal_len == 0:
			return
		var re := RegEx.create_from_string(rx)
		if re == null or not re.is_valid():
			return
		patterns.append([re, en, specs, literal_len])

	static func _escape(s: String) -> String:
		var out := ""
		for ch in s:
			if ch in "\\^$.|?*+()[]{}":
				out += "\\" + ch
			else:
				out += ch
		return out

	func _get_message(src_message: StringName, _context: StringName) -> StringName:
		var r := lookup(String(src_message))
		return StringName(r)

	## Übersetzt exakt, dann über Vorlagen, dann zeilenweise und an „ · “. "" = nichts gefunden.
	## Übersetzung für die Anzeige: exakt, über Vorlagen oder zerlegt; "" = nichts gefunden.
	func lookup(src: String) -> String:
		return _resolve(src)[0]

	## [Text, vollständig übersetzt?]; ["", false] = nichts gefunden.
	func _resolve(src: String) -> Array:
		if src == "":
			return ["", false]
		if exact.has(src):
			return [exact[src], true]
		if _is_neutral(src):
			return [src, true]
		if _cache.has(src):
			return _cache[src]
		if _depth > 10:
			return ["", false]
		_depth += 1
		var best := _from_patterns(src)
		if not best[1]:
			var c := _compose(src)
			if c[1] or best[0] == "":
				best = c
		_depth -= 1
		if _cache.size() > 4000:
			_cache.clear()
		_cache[src] = best
		return best

	## Vorlagen: zuerst eine, bei der alle eingesetzten Wörter übersetzt sind; sonst die erste passende
	## mit langem festem Text (kurze Hüllen wie „%d %s“ zählen nur vollständig).
	func _from_patterns(src: String) -> Array:
		var partial := ["", false]
		for p in patterns:
			var m: RegExMatch = p[0].search(src)
			if m == null:
				continue
			var args: Array = []
			var all := true
			for i in p[2].size():
				var v := m.get_string(i + 1)
				match p[2][i]:
					"d":
						args.append(int(v))
					"f":
						args.append(float(v))
					_:
						var r := _resolve(v)
						if not r[1]:
							all = false
						args.append(r[0] if r[0] != "" else v)
			# Die englische Vorlage nutzt dieselben Platzhalter in derselben Reihenfolge.
			var en: String = p[1]
			if all:
				return [_agree(en, args) % args, true]
			if partial[0] == "" and int(p[3]) >= 4:
				partial = [_agree(en, args) % args, false]
		return partial

	## Zusammengesetzte Texte: an Zeilen, bekannten Bruchstücken („Ertrag: “) oder üblichen Trennern
	## zerlegen und die Teile einzeln übersetzen. Bevorzugt wird eine vollständige Zerlegung.
	func _compose(src: String) -> Array:
		var partial := ["", false]
		var tries: Array = [["sep", "\n"]]
		for frag in fragments:
			tries.append(["frag", frag])
		for sep in [" · ", "; ", " – ", ": ", ", "]:
			tries.append(["sep", sep])
		for t in tries:
			var r: Array = _split_by(src, t[1], t[0] == "frag")
			if r[0] == "":
				continue
			if r[1]:
				return r
			if partial[0] == "":
				partial = r
		return partial

	## Liefert [Text, alle Teile übersetzt?]; ["", false] = Trenner passt nicht.
	func _split_by(src: String, sep: String, is_fragment: bool) -> Array:
		if not sep in src or sep == src:
			return ["", false]
		if is_fragment:
			# „Ertrag: “ nur am Anfang, „ ist am Zug“ nur am Ende, „ und “ überall.
			var lead := sep.begins_with(" ")
			var trail := sep.ends_with(" ")
			if trail and not lead and not src.begins_with(sep):
				return ["", false]
			if lead and not trail and not src.ends_with(sep):
				return ["", false]
		var joiner: String = exact[sep] if is_fragment else sep
		var out: PackedStringArray = []
		var any := is_fragment
		var all := true
		for part in src.split(sep):
			if part.strip_edges() == "" or _is_neutral(part):
				out.append(part)
				continue
			# Leerraum am Rand (z. B. bei „  ·  “) bleibt erhalten, übersetzt wird der Kern.
			var core := part.strip_edges()
			var r := _resolve(core)
			if r[0] != "":
				any = true
				out.append(part.replace(core, r[0]))
			else:
				out.append(part)
			if not r[1]:
				all = false
		if not any:
			return ["", false]
		return [joiner.join(out), all]

	## Zahlen, Zeichen und Namen ohne Buchstabenfolge brauchen keine Übersetzung.
	static func _is_neutral(part: String) -> bool:
		for ch in part:
			if (ch >= "A" and ch <= "Z") or (ch >= "a" and ch <= "z") or ch in "ÄÖÜäöüß":  # i18n: aus
				return false
		return true
