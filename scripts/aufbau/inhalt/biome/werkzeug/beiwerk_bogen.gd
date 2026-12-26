extends Node
## Vorschaubögen für neues Beiwerk der Biom-Bibliothek: je Satz eine Reihe Props aus der Nähe auf dem Boden
## ihres Bioms, die Namen als Streifen UNTER dem Bild (von links nach rechts). Mit Fenster:
##   godot --audio-driver Dummy --screen 1 --path . res://scripts/aufbau/inhalt/biome/werkzeug/beiwerk_bogen.tscn -- --out=<ordner> [--satz=wald_baeume,wald_boden]
## Ohne --satz kommen alle Sätze.

const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const F = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")
const P = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")
const Stimmung = preload("res://scripts/aufbau/inhalt/biome/bi_stimmung.gd")
const SCHRIFT := "res://assets/fonts/Alegreya-Variable.ttf"

## Satz: Titel, Biom des Bodens, Abstand der Props, Einträge [Art, Variante, Name].
const SAETZE := {
	"wald_baeume": {"titel": "Wald, neue Baumformen", "biom": "wald", "abstand": 4.6, "teile": [  # i18n: aus
		["tree", 8, "Pappel"], ["tree", 9, "Weide"], ["tree", 10, "Windflüchter"], ["tree", 11, "Zwiesel-Buche"]]},  # i18n: aus
	"wald_boden": {"titel": "Waldboden", "biom": "wald", "abstand": 1.7, "teile": [  # i18n: aus
		["wurzel", 1, "Wurzelteller"], ["wurzel", 0, "Wurzelbögen"], ["moos", 0, "Moospolster"], ["moos", 1, "Moosteppich"],  # i18n: aus
		["stumpf", 1, "alter Stumpf"]]},  # i18n: aus
	"wald_unterholz": {"titel": "Unterholz", "biom": "wald", "abstand": 1.7, "teile": [  # i18n: aus
		["stumpf", 2, "Stockausschlag"], ["farn", 3, "Farnnest"], ["pilz", 3, "Hexenring"],  # i18n: aus
		["totholz", 2, "Reisighaufen"], ["busch", 6, "Hasel"]]},  # i18n: aus
	"fels_quellen": {"titel": "Felsland, neue Erzfelsen", "biom": "fels", "abstand": 4.8, "teile": [  # i18n: aus
		["rock", 2, "Felsnadeln"], ["rock", 3, "Tafelfels"], ["tree", 10, "Windflüchter am Rand"]]},  # i18n: aus
	"fels_boden": {"titel": "Felsland, Beiwerk", "biom": "fels", "abstand": 2.2, "teile": [  # i18n: aus
		["geroell", 0, "Schuttfächer"], ["geroell", 1, "Blockhalde"], ["findling", 3, "Steinmann"],  # i18n: aus
		["stein", 6, "Kieselstreu"], ["stein", 7, "Spitzstein"]]},  # i18n: aus
	"lehm_boden": {"titel": "Lehmhügel, brach", "biom": "lehm", "abstand": 1.8, "teile": [  # i18n: aus
		["scholle", 0, "Erdschollen"], ["scholle", 1, "Trockenplatten"]]},  # i18n: aus
	"wiese_blumen": {"titel": "Wiese", "biom": "wiese", "abstand": 1.35, "teile": [  # i18n: aus
		["blumeninsel", 0, "Blumeninsel bunt"], ["blumeninsel", 1, "Blumeninsel gelb-weiß"], ["blume", 6, "Kornblumen und Kamille"],  # i18n: aus
		["blume", 7, "Schafgarbe"], ["gras", 5, "Windgras"], ["gras", 6, "Samenhalme"]]},  # i18n: aus
	"feucht": {"titel": "Feuchte Stellen", "biom": "wiese", "abstand": 2.0, "teile": [  # i18n: aus
		["schilf", 0, "Schilf mit Kolben"], ["schilf", 1, "Binsen"], ["schilf", 2, "Schilfsaum"]]},  # i18n: aus
	"korn_rain": {"titel": "Kornaue, Feldrain", "biom": "korn", "abstand": 2.0, "teile": [  # i18n: aus
		["rain", 0, "Mohn und Kornblumen"], ["rain", 1, "Lesesteinhaufen"], ["rain", 2, "Disteln"]]},  # i18n: aus
	"heide_tupfer": {"titel": "Heide", "biom": "heide", "abstand": 1.9, "teile": [  # i18n: aus
		["busch", 7, "Ginster"], ["heidekraut", 4, "hoher Heidebusch"]]},  # i18n: aus
}

var _out := "user://"
var _schrift: Font


func _ready() -> void:
	var wahl: Array = SAETZE.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--satz="):
			wahl = Array(a.trim_prefix("--satz=").split(","))
	DirAccess.make_dir_recursive_absolute(_out)
	_schrift = load(SCHRIFT) if ResourceLoader.exists(SCHRIFT) else null
	_run.call_deferred(wahl)


func _run(wahl: Array) -> void:
	get_window().size = Vector2i(1600, 900)
	for name_ in wahl:
		if SAETZE.has(name_):
			await _bogen(name_, SAETZE[name_])
	get_tree().quit()


## Baut die Bühne eines Satzes (auch für den Test ohne Fenster): Boden, Licht, Kamera, die Props in einer Reihe.
static func buehne(satz: Dictionary) -> Node3D:
	var b := Node3D.new()
	b.add_child(Stimmung.new())
	var teile: Array = satz.teile
	var abstand: float = satz.abstand
	var breite := abstand * teile.size()
	var hoch := 0.0
	var st := M.begin()
	M.add(st, M.cyl(breite * 2.5, breite * 2.5, 0.2, 24), M.at(0, -0.1, 0), F.boden(satz.biom), 0.0, 0.0, 0.03)
	var grund := MeshInstance3D.new()
	grund.mesh = M.end(st)
	b.add_child(grund)
	for k in teile.size():
		var t: Array = teile[k]
		var mi := MeshInstance3D.new()
		mi.name = StringName("%s_%d" % [t[0], t[1]])
		mi.mesh = P.mesh(t[0], P.VOLL, t[1])
		mi.position = Vector3((k - (teile.size() - 1) * 0.5) * abstand, 0, 0)
		mi.rotation.y = -0.35
		b.add_child(mi)
		hoch = maxf(hoch, mi.mesh.get_aabb().end.y)
	var cam := Camera3D.new()
	cam.name = &"Kamera"
	cam.fov = 30.0
	b.add_child(cam)
	var weit := maxf(breite * 1.12, hoch * 2.3)
	cam.position = Vector3(0, weit * 0.42 + hoch * 0.3, weit)
	cam.look_at_from_position(cam.position, Vector3(0, hoch * 0.42, 0))
	cam.current = true
	return b


func _bogen(name_: String, satz: Dictionary) -> void:
	var b := buehne(satz)
	add_child(b)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var bild: Image = get_viewport().get_texture().get_image()
	bild.convert(Image.FORMAT_RGBA8)
	var namen: Array = []
	for t in satz.teile:
		namen.append(t[2])
	await _speichere(bild, "%s (von links): %s" % [satz.titel, " · ".join(namen)], _out.path_join("beiwerk_%s.png" % name_))  # i18n: aus
	b.queue_free()
	await get_tree().process_frame


## Speichert das Bild mit dem Beschriftungsstreifen UNTER dem Bild.
func _speichere(bild: Image, text: String, pfad: String) -> void:
	var breite := bild.get_width()
	var hoehe := bild.get_height()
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
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", Color("#f1e6cc"))
	if _schrift != null:
		l.add_theme_font_override("font", _schrift)
	vp.add_child(l)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var band: Image = vp.get_texture().get_image()
	band.convert(Image.FORMAT_RGBA8)
	vp.queue_free()
	var aus := Image.create(breite, hoehe + streifen, false, Image.FORMAT_RGBA8)
	aus.blit_rect(bild, Rect2i(0, 0, breite, hoehe), Vector2i.ZERO)
	aus.blit_rect(band, Rect2i(0, 0, breite, streifen), Vector2i(0, hoehe))
	aus.save_png(pfad)
	print("Bild: ", pfad)
