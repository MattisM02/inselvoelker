extends RefCounted
## Übernahme der Dateien aus dem früheren Speicherort. Bis 0.9 lag user:// im Godot-Standardordner
## (%APPDATA%\Godot\app_userdata\Inselvölker), jetzt in %APPDATA%\Inselvoelker (project.godot,
## custom_user_dir_name). Es wird nur kopiert; die alten Dateien bleiben liegen.
## Je Gruppe merkt sich umzug.cfg, wann kopiert wurde. Kopiert wird, wenn die alte Datei seitdem neu ist und die
## hiesige nicht: So geht nichts verloren, wenn jemand zwischendurch noch die alte Fassung startet, und ein hier
## gelöschter oder weitergespielter Stand bleibt, wie er ist.

const OLD_NAME := "Inselvölker"
const MARKER := "umzug.cfg"
const SECTION := "kopiert"
## Dateien, die zusammengehören; die wichtigste zuerst.
const GROUPS: Array = [
	["settings.cfg"], ["achievements.cfg"], ["spielernamen.json"],
	["saves/slot_1.json", "saves/slot_1.json.bak"], ["saves/slot_2.json", "saves/slot_2.json.bak"],
	["saves/slot_3.json", "saves/slot_3.json.bak"], ["saves/slot_4.json", "saves/slot_4.json.bak"],
]


## Früherer Ordner auf diesem System.
static func old_dir() -> String:
	var godot := "godot" if OS.get_name() in ["Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"] else "Godot"  # i18n: aus
	return OS.get_data_dir().path_join(godot).path_join("app_userdata").path_join(OLD_NAME)


## Kopiert Neues aus dem alten Ordner. Liefert die Anzahl kopierter Gruppen. Fehler: nächster Start versucht es neu.
static func take_over(from := old_dir(), to := "user://") -> int:
	if not DirAccess.dir_exists_absolute(from):
		return 0
	var marks := ConfigFile.new()
	marks.load(to.path_join(MARKER))
	var count := 0
	for group in GROUPS:
		var last := int(marks.get_value(SECTION, group[0], 0))
		if _changed(from, group) <= last or _changed(to, group) > last:
			continue
		var ok := true
		for file in group:
			if FileAccess.file_exists(from.path_join(file)):
				ok = _copy(from.path_join(file), to.path_join(file)) and ok
		if not ok:
			push_warning("Datei aus dem alten Ordner nicht übernommen: %s" % group[0])
			continue
		marks.set_value(SECTION, group[0], int(Time.get_unix_time_from_system()))
		count += 1
	if count > 0:
		marks.save(to.path_join(MARKER))
	return count


## Jüngste Änderung in der Gruppe (Unix-Zeit), 0 = keine Datei da.
static func _changed(dir: String, group: Array) -> int:
	var t := 0
	for file in group:
		if FileAccess.file_exists(dir.path_join(file)):
			t = maxi(t, FileAccess.get_modified_time(dir.path_join(file)))
	return t


## Erst neben das Ziel kopieren, dann umbenennen: Ein Abbruch hinterlässt keine halbe Datei.
static func _copy(a: String, b: String) -> bool:
	DirAccess.make_dir_recursive_absolute(b.get_base_dir())
	var part := b + ".neu"
	if DirAccess.copy_absolute(a, part) != OK:
		return false
	if FileAccess.file_exists(b):
		DirAccess.remove_absolute(b)
	return DirAccess.rename_absolute(part, b) == OK
