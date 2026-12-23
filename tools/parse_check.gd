extends SceneTree
## Kompiliert alle Skripte in tools/ und tests/ (und optional weiteren Ordnern)
## und meldet, welche nicht laden. Findet Aufrufe entfernter Funktionen,
## soweit der Compiler sie sieht (eigene Klasse, class_name, Autoloads).
## Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tools/parse_check.gd
## Exit-Code 0 = alles lädt, 1 = mindestens ein Skript mit Fehler.

const DIRS := ["res://tools", "res://tests", "res://scripts"]


func _initialize() -> void:
	var bad: Array[String] = []
	var total := 0
	for dir in DIRS:
		for path in _scripts(dir):
			total += 1
			var src := FileAccess.get_file_as_string(path)
			var s := GDScript.new()
			s.source_code = src
			s.resource_path = path
			var err := s.reload()
			if err != OK:
				bad.append(path)
	for p in bad:
		print("FEHLER: ", p)
	print("geprueft: %d, fehlerhaft: %d" % [total, bad.size()])
	quit(1 if bad.size() > 0 else 0)


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in d.get_directories():
		out.append_array(_scripts(dir + "/" + sub))
	return out
