extends SceneTree
## Baut das Musikpaket für den Web-Export (W3): alle Stücke aus assets/music/ (eingelesene Fassung samt
## .import-Verweis) in ein eigenes .pck neben index.pck, dazu musik.json mit Name und Größe des Pakets.
## Der Name trägt die Prüfsumme, damit Browser eine neue Fassung neu laden (scripts/platform/web_musik.gd).
## Aufruf (nach dem Web-Export, siehe tools/export_web.sh):
##   godot --headless --audio-driver Dummy -s res://tools/musik_pack.gd -- --out=builds/web

const MUSIC_DIR := "res://assets/music/"


func _init() -> void:
	var out := "builds/web"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	quit(0 if _build(ProjectSettings.globalize_path("res://").path_join(out)) else 1)


func _build(out: String) -> bool:
	var tmp := out.path_join("musik_neu.pck")
	var pck := PCKPacker.new()
	if pck.pck_start(tmp) != OK:
		push_error("musik_pack: kann %s nicht anlegen" % tmp)
		return false
	var count := 0
	var files := Array(DirAccess.get_files_at(MUSIC_DIR))
	files.sort()
	for f: String in files:
		if not f.ends_with(".ogg.import"):
			continue
		var cfg := ConfigFile.new()
		if cfg.load(MUSIC_DIR + f) != OK:
			push_error("musik_pack: %s unlesbar" % f)
			return false
		var imported: String = cfg.get_value("remap", "path", "")
		if imported == "" or not FileAccess.file_exists(imported):
			push_error("musik_pack: %s nicht eingelesen (erst godot --import)" % f)
			return false
		pck.add_file(MUSIC_DIR + f, MUSIC_DIR + f)
		pck.add_file(imported, imported)
		count += 1
	if pck.flush() != OK or count == 0:
		push_error("musik_pack: Paket leer oder nicht geschrieben")
		return false
	# Alte Pakete weg, neues unter seiner Prüfsumme ablegen.
	for f in DirAccess.get_files_at(out):
		if f.begins_with("musik_") and f.ends_with(".pck") and f != "musik_neu.pck":
			DirAccess.remove_absolute(out.path_join(f))
	var name := "musik_%s.pck" % FileAccess.get_md5(tmp).left(10)
	DirAccess.rename_absolute(tmp, out.path_join(name))
	var size := FileAccess.get_size(out.path_join(name))
	var j := FileAccess.open(out.path_join("musik.json"), FileAccess.WRITE)
	j.store_string(JSON.stringify({"datei": name, "groesse": size, "stuecke": count}) + "\n")
	j.close()
	print("musik_pack: %s, %d Stücke, %d Bytes" % [name, count, size])
	return true
