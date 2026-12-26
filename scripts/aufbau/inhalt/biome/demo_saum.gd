extends Node3D
## Aufbau-Inhalt, Biome: Vorschau des Saums zwischen zwei Biomen (BiSaum).
## Zeigt je Paar zwei Bodenhälften mit geschwungener Kante; Leertaste schaltet den Saum an und aus,
## Tasten 1–6 wählen das Paar, Esc beendet.
## Bilder: godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_saum.tscn -- --shots=<ordner>
## (je Paar ein Bild: oben die harte Kante, unten dieselbe Stelle mit Saum; Beschriftung als Streifen darunter).

const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const F = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")
const Saum = preload("res://scripts/aufbau/inhalt/biome/bi_saum.gd")
const Stimmung = preload("res://scripts/aufbau/inhalt/biome/bi_stimmung.gd")
const SCHRIFT := "res://assets/fonts/Alegreya-Variable.ttf"

const PAARE: Array = [["wald", "wiese"], ["fels", "wiese"], ["korn", "wiese"], ["heide", "fels"], ["lehm", "wiese"], ["wald", "fels"]]
const NAMEN := {"wiese": "Wiese", "wald": "Wald", "fels": "Felsland", "lehm": "Lehmhügel", "korn": "Kornaue", "heide": "Heide"}  # i18n: aus
const LAENGE := 26.0
const TIEFE := 9.0

var paar := 0
var saum_an := true
var boden: MeshInstance3D
var saum: Node3D
var kamera: Camera3D


func _ready() -> void:
	add_child(Stimmung.new())
	kamera = Camera3D.new()
	kamera.name = &"Kamera"
	kamera.fov = 34.0
	add_child(kamera)
	kamera.look_at_from_position(Vector3(0, 13.5, 17.5), Vector3(0, 0, 0.6))
	zeige(0)
	var ordner := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			ordner = a.trim_prefix("--shots=")
	if ordner != "":
		_bilder(ordner)


## Die Kante zwischen den Hälften: eine sanft geschwungene Linie längs X (a hinten, b vorn).
static func kante() -> PackedVector3Array:
	var linie := PackedVector3Array()
	for k in 14:
		var x := lerpf(-LAENGE / 2.0, LAENGE / 2.0, k / 13.0)
		linie.append(Vector3(x, 0, sin(x * 0.42) * 1.1 + sin(x * 0.17 + 1.0) * 0.8))
	return linie


func zeige(nr: int) -> void:
	paar = posmod(nr, PAARE.size())
	if boden != null:
		boden.queue_free()
	if saum != null:
		saum.queue_free()
	var a: String = PAARE[paar][0]
	var b: String = PAARE[paar][1]
	var linie := kante()
	var st := M.begin()
	for k in linie.size() - 1:
		var p: Vector3 = linie[k]
		var q: Vector3 = linie[k + 1]
		_feld(st, Vector3(p.x, 0, -TIEFE), Vector3(q.x, 0, -TIEFE), p, q, F.palette(a), k)
		_feld(st, p, q, Vector3(p.x, 0, TIEFE), Vector3(q.x, 0, TIEFE), F.palette(b), k + 40)
	boden = MeshInstance3D.new()
	boden.name = &"Boden"
	boden.mesh = M.end(st)
	add_child(boden)
	# Die Linie läuft nach +X: links davon (hinten, -Z) liegt a, rechts (vorn) b.
	saum = Saum.neu(a, b, linie, 3.0, 5 + paar)
	saum.visible = saum_an
	add_child(saum)


## Ein Bodenstreifen zwischen zwei Kanten, in Facetten mit den Tönen der Palette.
func _feld(st: SurfaceTool, a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3, pal: Array, salz: int) -> void:
	var n := 4
	for j in n:
		var t0 := float(j) / n
		var t1 := float(j + 1) / n
		var p0 := a0.lerp(b0, t0)
		var p1 := a1.lerp(b1, t0)
		var q0 := a0.lerp(b0, t1)
		var q1 := a1.lerp(b1, t1)
		var c0: Color = pal[int(M.rausch(Vector3(salz, j, 0), 3) * 2.99)]
		var c1: Color = pal[int(M.rausch(Vector3(salz, j, 1), 4) * 2.99)]
		M.tri_oben(st, p0, p1, q0, c0)
		M.tri_oben(st, p1, q1, q0, c1)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			zeige(event.keycode - KEY_1)
		KEY_SPACE:
			saum_an = not saum_an
			saum.visible = saum_an
		KEY_ESCAPE:
			get_tree().quit()


# --- Bilder für entwuerfe/ ----------------------------------------------------------------------

func _foto() -> Image:
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _bilder(ordner: String) -> void:
	DirAccess.make_dir_recursive_absolute(ordner)
	for nr in PAARE.size():
		zeige(nr)
		saum.visible = false
		var ohne := await _foto()
		saum.visible = true
		var mit := await _foto()
		var text := "%s trifft %s: oben harte Kante, unten mit Saum" % [NAMEN[PAARE[nr][0]], NAMEN[PAARE[nr][1]]]  # i18n: aus
		await _speichere(ohne, mit, text, ordner.path_join("saum_%s_%s.png" % PAARE[nr]))
	get_tree().quit()


## Zwei Bilder übereinander (je halbe Höhe, mittlerer Ausschnitt), die Beschriftung als Streifen UNTER dem Bild.
func _speichere(oben: Image, unten: Image, text: String, pfad: String) -> void:
	var breite := oben.get_width()
	var hoehe := oben.get_height()
	var halb := hoehe / 2
	var streifen := 64
	var vp := SubViewport.new()
	vp.size = Vector2i(breite, streifen)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var papier := ColorRect.new()
	papier.color = Color("#2b2520")
	papier.size = Vector2(breite, streifen)
	vp.add_child(papier)
	var l := Label.new()
	l.text = text
	l.size = Vector2(breite, streifen)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color("#f1e6cc"))
	if ResourceLoader.exists(SCHRIFT):
		l.add_theme_font_override("font", load(SCHRIFT))
	vp.add_child(l)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var band: Image = vp.get_texture().get_image()
	band.convert(Image.FORMAT_RGBA8)
	vp.queue_free()
	var aus := Image.create(breite, halb * 2 + 6 + streifen, false, Image.FORMAT_RGBA8)
	aus.fill(Color("#2b2520"))
	var ausschnitt := Rect2i(0, hoehe / 4, breite, halb)
	aus.blit_rect(oben, ausschnitt, Vector2i.ZERO)
	aus.blit_rect(unten, ausschnitt, Vector2i(0, halb + 6))
	aus.blit_rect(band, Rect2i(0, 0, breite, streifen), Vector2i(0, halb * 2 + 6))
	aus.save_png(pfad)
	print("Bild: ", pfad)
