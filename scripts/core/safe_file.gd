extends RefCounted
## Absturzsicheres Schreiben (Spielstände, Optionen, Statistik, Erfolge, Namen).
## Schreiben: erst <datei>.tmp schreiben und zurücklesen (eine volle Platte fällt auf, bevor die alte Datei
## angefasst wird), die alte Datei wird zu <datei>.bak (eine unlesbare zu <datei>.broken), dann .tmp umbenennen.
## Lesen: die Datei; fehlt sie (Absturz zwischen den Umbenennungen) die Zwischendatei; ist sie kaputt die Sicherung.
## Optionsdateien enden mit END: So ist eine abgeschnittene Datei auch dann erkennbar, wenn sie sich noch lesen ließe.

const END := "; ende\n"  # i18n: aus


## Schreibt bytes nach tmp und prüft durch Zurücklesen derselben geöffneten Datei. OK oder Fehlercode.
static func write_tmp(tmp: String, bytes: PackedByteArray) -> int:
	_writable(tmp)
	var f := FileAccess.open(tmp, FileAccess.WRITE_READ)
	if f == null:
		return ERR_CANT_OPEN
	f.store_buffer(bytes)
	f.flush()
	f.seek(0)
	var complete := f.get_buffer(bytes.size()) == bytes
	f.close()
	if not complete:
		remove(tmp)
		return ERR_FILE_CANT_WRITE
	return OK


## Ersetzt file durch tmp. Die bisherige Datei wird zur Sicherung .bak (old_ok) bzw. zu .broken: Eine unlesbare
## Datei verdrängt nie die gute Sicherung. Bei einem Fehler bleibt der bisherige Stand erhalten.
static func commit(tmp: String, file: String, old_ok: bool) -> int:
	if FileAccess.file_exists(file):
		var aside := file + (".bak" if old_ok else ".broken")
		remove(aside)
		if DirAccess.rename_absolute(file, aside) != OK:
			return ERR_FILE_CANT_WRITE
	return OK if DirAccess.rename_absolute(tmp, file) == OK else ERR_FILE_CANT_WRITE


## Löscht eine Datei, auch eine schreibgeschützte.
static func remove(file: String) -> void:
	if FileAccess.file_exists(file):
		_writable(file)
		DirAccess.remove_absolute(file)


## Löscht die Datei samt Zwischendatei und Sicherung (beiseitegelegte unlesbare Dateien bleiben).
static func delete(file: String) -> void:
	for suffix in [".tmp", ".bak", ""]:
		remove(file + suffix)


## Text atomar schreiben. valid(text) sagt, ob die bisherige Datei lesbar ist (dann wird sie zur Sicherung).
static func write_text(file: String, text: String, valid: Callable) -> int:
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	var tmp := file + ".tmp"
	var err := write_tmp(tmp, text.to_utf8_buffer())
	if err != OK:
		return err
	var old := text_of(file)
	return commit(tmp, file, old != "" and valid.call(old))


## Erster gültige Text: die Datei, fehlt sie die Zwischendatei, sonst die Sicherung. "" wenn keiner gültig ist.
static func read_text(file: String, valid: Callable) -> String:
	for f in [file if FileAccess.file_exists(file) else file + ".tmp", file + ".bak"]:
		var t := text_of(f)
		if t != "" and valid.call(t):
			return t
	return ""


## Inhalt einer Datei, "" wenn sie fehlt.
static func text_of(file: String) -> String:
	if not FileAccess.file_exists(file):
		return ""
	return FileAccess.get_file_as_bytes(file).get_string_from_utf8()


## ConfigFile atomar speichern.
static func save_config(cf: ConfigFile, file: String) -> int:
	return write_text(file, cf.encode_to_text() + END, _config_complete)


## ConfigFile laden: vollständige Datei, sonst Zwischendatei bzw. Sicherung, zuletzt eine Datei aus einer älteren
## Version ohne Endmarke. OK oder Fehlercode (dann bleibt cf leer).
static func load_config(cf: ConfigFile, file: String) -> int:
	var t := read_text(file, _config_complete)
	if t == "":
		t = text_of(file)
		if t == "" or t.ends_with(END):  # fehlt, oder trotz Endmarke unlesbar
			return ERR_FILE_NOT_FOUND if t == "" else ERR_PARSE_ERROR
	return cf.parse(t)


static func _config_complete(t: String) -> bool:
	return t.ends_with(END) and ConfigFile.new().parse(t) == OK


static func _writable(file: String) -> void:
	if FileAccess.file_exists(file) and FileAccess.get_read_only_attribute(file):
		FileAccess.set_read_only_attribute(file, false)
