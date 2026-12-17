extends SceneTree
## Ergänzt locale/translations.csv um neue Spielertexte (englische Spalte leer) und meldet,
## wie viele Einträge noch ohne Englisch sind. Veraltete Einträge werden mit --prune entfernt.
## Aufruf: godot --headless -s res://tools/i18n_update.gd [-- --prune]

const Scan = preload("res://tools/i18n_scan.gd")
const CSV := "res://locale/translations.csv"


func _initialize() -> void:
	var prune := "--prune" in OS.get_cmdline_user_args()
	var found: Dictionary = Scan.scan()
	var rows: Array = []
	var known := {}
	var f := FileAccess.open(CSV, FileAccess.READ)
	if f != null:
		f.get_csv_line()
		while not f.eof_reached():
			var r := f.get_csv_line()
			if r.size() >= 2 and r[0] != "":
				rows.append([r[0], r[1]])
				known[r[0]] = true
		f.close()
	if prune:
		rows = rows.filter(func(r): return found.has(r[0].c_unescape()) or found.has(r[0]))
	var added := 0
	for s in found:
		var key: String = s.c_escape() if "\n" in s else s
		if not known.has(key):
			rows.append([key, ""])
			added += 1
	DirAccess.make_dir_recursive_absolute("res://locale")
	var w := FileAccess.open(CSV, FileAccess.WRITE)
	w.store_csv_line(PackedStringArray(["keys", "en"]))
	var missing := 0
	for r in rows:
		w.store_csv_line(PackedStringArray(r))
		if r[1] == "":
			missing += 1
	w.close()
	print("i18n: %d Texte gefunden, %d neu, %d ohne Englisch, %d Zeilen" % [found.size(), added, missing, rows.size()])
	quit()
