extends RefCounted
## Eigener, leerer Speicherordner je Testlauf (Name + Prozess), damit echte Spielstände des Nutzers und
## parallel laufende Tests sich nicht gegenseitig beeinflussen (z. B. „Fortsetzen“ im Hauptmenü).

const SaveSlots = preload("res://scripts/core/save_slots.gd")


## Setzt SaveSlots.dir auf einen leeren Ordner für diesen Lauf und liefert ihn.
static func isolate(name: String) -> String:
	var d := "user://%s_%d" % [name, OS.get_process_id()]
	SaveSlots.dir = d
	# Gemerkte Online-Kennungen nicht teilen: Mehrere Gäste in einem Prozess oder auf diesem Rechner sind sonst einer.
	load("res://scripts/net/online_session.gd").rejoin_path = ""
	clear(d)
	return d


## Leert den Ordner (alle Plätze samt .bak/.tmp) und entfernt ihn.
static func clear(d: String) -> void:
	if d == "":
		return
	var old: String = SaveSlots.dir
	SaveSlots.dir = d
	for s in range(1, SaveSlots.SLOTS + 1):
		SaveSlots.delete(s)
	SaveSlots.dir = old
	DirAccess.remove_absolute(ProjectSettings.globalize_path(d))
