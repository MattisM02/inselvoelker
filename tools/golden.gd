extends RefCounted
## Golden-Bilder: Referenzbilder in tests/golden/<name>.webp (verlustfrei, 1280×720). Der Ordner trägt eine
## .gdignore, damit Godot die Bilder nicht importiert; gelesen wird über den Dateipfad.
## compare(): Ein Bildpunkt weicht ab, wenn ein Farbkanal um mehr als PIXEL_TOL von der Referenz abweicht; das Bild
## gilt als gleich, solange höchstens MAX_SHARE der Bildpunkte abweichen. Bei Abweichung landen das neue Bild und
## ein Differenzbild (Referenz blass, Abweichungen rot) im Ausgabeordner.

const SIZE := Vector2i(1280, 720)
const PIXEL_TOL := 24
const MAX_SHARE := 0.0005
const DIR := "res://tests/golden"


static func dir() -> String:
	return ProjectSettings.globalize_path(DIR)


static func path_of(shot_name: String) -> String:
	return dir().path_join(shot_name + ".webp")


static func save(shot_name: String, img: Image) -> String:
	DirAccess.make_dir_recursive_absolute(dir())
	var p := path_of(shot_name)
	var copy := _rgb(img)
	copy.save_webp(p, false)
	return p


## {"ok": bool, "msg": String, "share": float}
static func compare(shot_name: String, img: Image, out_dir: String) -> Dictionary:
	var p := path_of(shot_name)
	var now := _rgb(img)
	if not FileAccess.file_exists(p):
		_keep(shot_name, now, null, out_dir)
		return {"ok": false, "msg": "keine Referenz (tools/golden_update.tscn erzeugt sie)", "share": 1.0}
	var ref := Image.load_from_file(p)
	if ref == null:
		return {"ok": false, "msg": "Referenz unlesbar: " + p, "share": 1.0}
	ref = _rgb(ref)
	if ref.get_size() != now.get_size():
		_keep(shot_name, now, null, out_dir)
		return {"ok": false, "msg": "Größe %s statt %s" % [now.get_size(), ref.get_size()], "share": 1.0}
	var a := ref.get_data()
	var b := now.get_data()
	if a == b:
		return {"ok": true, "msg": "gleich", "share": 0.0}
	var diff := Image.create(ref.get_width(), ref.get_height(), false, Image.FORMAT_RGB8)
	var d := PackedByteArray()
	d.resize(a.size())
	var bad := 0
	var worst := 0
	for i in range(0, a.size(), 3):
		var m := maxi(absi(a[i] - b[i]), maxi(absi(a[i + 1] - b[i + 1]), absi(a[i + 2] - b[i + 2])))
		worst = maxi(worst, m)
		if m > PIXEL_TOL:
			bad += 1
			d[i] = 255
			d[i + 1] = 0
			d[i + 2] = 0
		else:
			var g := (a[i] + a[i + 1] + a[i + 2]) / 9 + 150
			d[i] = g
			d[i + 1] = g
			d[i + 2] = g
	var share := float(bad) / float(a.size() / 3)
	var ok := share <= MAX_SHARE
	var msg := "%.3f %% der Bildpunkte abweichend (erlaubt %.3f %%), stärkste Abweichung %d" % [share * 100.0, MAX_SHARE * 100.0, worst]
	if bad > 0:
		# Auch knapp bestandene Bilder ablegen: so sieht man, wo es wackelt.
		diff.set_data(ref.get_width(), ref.get_height(), false, Image.FORMAT_RGB8, d)
		_keep(shot_name, now, diff, out_dir)
	return {"ok": ok, "msg": msg, "share": share}


## Referenzen, zu denen der Rundgang kein Bild gemacht hat (umbenannt oder weggefallen).
static func missing(shots: Array) -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(dir()):
		return out
	for f in DirAccess.get_files_at(dir()):
		if f.ends_with(".webp") and not f.get_basename() in shots:
			out.append(f.get_basename())
	return out


static func _keep(shot_name: String, now: Image, diff: Image, out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	now.save_png(out_dir.path_join("golden_%s_neu.png" % shot_name))
	if diff != null:
		diff.save_png(out_dir.path_join("golden_%s_diff.png" % shot_name))


static func _rgb(img: Image) -> Image:
	var c := img.duplicate() as Image
	if c.is_compressed():
		c.decompress()
	c.convert(Image.FORMAT_RGB8)
	return c
