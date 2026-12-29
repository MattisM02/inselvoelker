extends Node
## Aufbau NEU („Dorf“): das Look-Modul. Ein Aufruf legt die Bildpolitur über die fertige Welt:
##
##     const Look = preload("res://scripts/dorf/look.gd")
##     look = Look.setup(world)              # nach world.build(); stufe: "low", "medium", "high" oder "" (selbst wählen)
##     look.setze_stufe(settings.quality)    # optional, wenn die Grafikstufe im Spiel wechselt
##     look.kontakt_neu()                    # optional: Kontaktschatten sofort neu (sonst von selbst nach Änderungen)
##
## Was es tut (nur Aussehen, keine Spiellogik, keine Eingaben):
## - Farbstimmung: das filmische Tonemapping der Wetter-Bibliothek bleibt (ACES wusch die Pastelltöne aus, AgX graute
##   sie ein); die Sättigung steigt von 0,82 auf 1,05 (SAETTIGUNG), damit die Welt nicht ausgewaschen wirkt.
## - Sonnenschatten: eine einzige Schattenkarte, die genau bis zum fernsten Boden im Bild reicht (aus Neigung,
##   Öffnungswinkel und Höhe der Kamera gerechnet). So liegt die ganze Auflösung auf dem, was man sieht: Figuren und
##   Tiere werfen einen erkennbaren Schatten mit Hut, Armen und Beinen statt eines Kleckses.
## - Boden: ein natürlicher, matter Untergrund unter der stilisierten Welt (Mattis 26.12.2026: „Boden realistischer“).
##   Das Gelände wird einmal umgebaut: eine Ecke je Rasterpunkt mit weicher Normale (keine Facetten mehr im Licht)
##   und eine kleine Farbkarte (eine Farbe je Rasterpunkt, aus den Dreiecken ringsum gemittelt). Der Shader tastet
##   die Karte leicht verzogen ab – die Landschaften laufen in unregelmäßigen Säumen ineinander – und gibt Gras,
##   Erde und Fels je ihr eigenes Korn, dazu ein sanftes Relief im Licht (look_boden.gdshader).
## - Kontaktschatten unter Gebäuden, Bäumen, Felsen und Zäunen (alles steht sichtbar auf dem Boden). Läuft auf jedem
##   Renderer (auch Web), weil die Schatten als kleine Textur auf dem Boden liegen statt aus einem Bildschirmeffekt.
## - Figuren und Tiere bekommen einen eigenen kleinen Kontaktschatten, der mit ihnen läuft (ein flacher, weicher
##   Fleck je Figur, look_fleck.gdshader). Auch im Web, wo es keine Sonnenschatten gibt, steht so niemand in der Luft.
##   Kostet kein Skript je Figur: Die Flecken übernehmen den Lage-Puffer der Figuren, den Rest rechnet der Shader.
## - Mit Forward+ zusätzlich SSAO; im Mobile- und Web-Renderer übernimmt das die Bodentextur.
## - Eine leichte, warme Vignette unter der Oberfläche.
## - Farbstimmung: Schatten eine Spur kühler und tiefer, Lichter eine Spur wärmer und heller (Farbkurve je Kanal,
##   leichte S-Form gegen den milchigen Schleier); Schwarz und Weiß bleiben, wo sie sind.
## - Nah an der Kamera zeigt der Boden feines Korn (Halme, Krümel); in der Ferne mittelt es sich heraus.
## - Der Boden folgt Tag, Nacht und Regen: matte Struktur in der Farbe (nachts kräftiger), Relief nur bei hohem
##   Taglicht, nachts erdiger, nass dunkler – nie wie stehendes Wasser (Richtwerte: STRUKTUR_TAG und folgende).
## - Schattenkanten sind weicher. Mit Forward+ auf Stufe „high“ dazu eine leichte Tiefenunschärfe in der Ferne,
##   die mit dem Zoom mitgeht (nah heran: Diorama, weit weg: alles scharf).
##
## Die Wetter-Bibliothek (scripts/aufbau/inhalt/wetter) bleibt die Lichtstimmung: Das Look-Modul fasst nur Werte an,
## die sie nicht jedes Bild neu setzt. Eigenständig: hängt an keiner Spieldatei.

const BODEN := preload("res://scripts/dorf/look_boden.gdshader")
const VIGNETTE := preload("res://scripts/dorf/look_vignette.gdshader")
const FLECK := preload("res://scripts/dorf/look_fleck.gdshader")

## Werte je Stufe: Auflösung der Kontakttextur, Kantenlänge der Schattenkarte, Vignette, Unschärfe der Schatten.
## Schatten (Mattis 26.12.2026: „Die Schatten von Tieren und bewegenden Menschen sind immer noch sehr verpixelt“):
## Vorher teilten sich vier Kaskaden die Karte, gestaffelt nach dem Abstand von der Kamera. Die Kamera schaut aber
## von oben: Vor ihr liegt erst Luft, der ganze Boden fiel in die zwei gröbsten Kaskaden (gerechnet am Startblick:
## 23 Texel je Meter unten im Bild, 10 oben; eine Figur ist 0,5 m breit). Dazu kam eine Unschärfe von 2,4 – übrig
## blieb ein Klecks. Jetzt: eine Karte für das ganze Bild (27 Texel je Meter bei 4096, 55 bei 8192) und nur noch
## wenig Unschärfe („weich“). „bias“/„normal_bias“ halten den Schatten am Fuß (kein Versatz, keine Streifen).
const STUFEN := {
	"low": {"kontakt": 256, "atlas": 4096, "vignette": 0.1, "weich": 1.0, "fein": 0.06, "relief": 0.0, "tiefe": 0.0,
			"bias": 0.04, "normal_bias": 1.1},
	"medium": {"kontakt": 384, "atlas": 4096, "vignette": 0.12, "weich": 1.0, "fein": 0.09, "relief": 0.3, "tiefe": 0.0,
			"bias": 0.03, "normal_bias": 0.9},
	"high": {"kontakt": 512, "atlas": 8192, "vignette": 0.12, "weich": 1.2, "fein": 0.09, "relief": 0.3, "tiefe": 0.035,
			"bias": 0.03, "normal_bias": 0.8},
}
## Mondschatten sind weicher als die der Sonne (diffuses Nachtlicht).
const MOND_WEICH := 1.6
## Die Schatten reichen etwas weiter als der fernste Boden im Bild (Baumkronen am oberen Rand, welliges Gelände)
## und blenden erst dahinter aus.
const SCHATTEN_RAND := 1.15
const SCHATTEN_ZUGABE := 8.0
const SCHATTEN_AUSBLENDEN := 0.92
const SCHATTEN_MIN := 40.0
const SCHATTEN_MAX := 420.0
## Kontaktschatten unter Figuren und Tieren: Stärke in der Mitte, Größe im Verhältnis zur Grundfläche der Figur,
## Abstand über dem Boden (gegen Flimmern) und die Flughöhe, ab der ein Tier keinen Fleck mehr wirft (Vögel).
const FLECK_STAERKE := 0.26
## Ohne Sonnenschatten (Web, iPad) trägt der Fleck allein: dort etwas kräftiger.
const FLECK_STAERKE_ALLEIN := 0.36
const FLECK_GROESSE := 1.5
const FLECK_MIN := 0.45
const FLECK_MAX := 3.2
const FLECK_HOCH := 0.05
const FLECK_FLUG := 0.7
## Rahmen für Flecken von Figuren, die selbst keinen angeben: nie als Ganzes wegschneiden.
const UEBERALL := AABB(Vector3(-4096, -64, -4096), Vector3(8192, 512, 8192))
const PROJEKT_ATLAS := "rendering/lights_and_shadows/directional_shadow/size"
## Wie oft (Sekunden) nachgesehen wird, ob neue Gebäude oder Bäume Kontaktschatten brauchen.
const PRUEF_TAKT := 1.0
## Rechenzeit je Bild (µs) für neue Kontaktschatten der vielen Bäume und Felsen. Alles auf einmal dauert bei ganz
## erkundeter Karte über 100 ms und wäre als Ruckler zu sehen.
const KONTAKT_HAPPEN := 1000
## Was größer ist (Grundfläche, Halbmesser), wirft keinen Kontaktschatten (Kulisse, Boden, Nebel).
const MAX_FLAECHE := 9.0
## Kantenlänge der beiden kachelbaren Rauschtexturen des Bodens (Korn und Zellen).
const RAUSCH_PX := 256
## Farbkorrektur über dem Bild der Wetter-Bibliothek (die selbst 0,82 und 1,06 setzt). Mit 0,82 wirkte die Welt
## ausgewaschen (Mattis 25.12.2026: „Die Farben müssen knalliger sein“); 1,05 bringt die Pastellfarben kräftig und
## klar ins Bild. Bei 1,12 mit Kontrast 1,2 kippt das Gras ins Giftgrüne und helle Flächen brennen aus (gemessen
## mit tools/dorf_farben_shots.tscn und tools/dorf_farben_bogen.py). Die Tiefe kommt aus der Farbkurve, nicht aus
## noch mehr Kontrast.
const SAETTIGUNG := 1.05
const KONTRAST := 1.1
## Boden bei Nacht (Mattis 26.12.2026: „Der Boden sieht besonders bei Nacht nicht gut aus, fast schon wie
## stillstehendes Wasser“). Gemessen mit tools/dorf_boden_shots.tscn: Glanz war es nicht (der Boden ist längst matt,
## ohne Spiegelung). Es waren drei Dinge, die erst im Nachtlicht kippen:
## - das Relief (gekippte Normale): im Mondlicht werden die weichen Buckel zu Kräuselwellen wie auf einem Teich;
## - die großen weichen Flecken: hell auf dunklem Grund wirken sie wie gespiegelte Wolken (im Web, ohne Relief, blieb
##   genau das übrig: eine glatte, milchige Fläche);
## - Gras unter blauem Mondlicht wird türkis (Blau zu Grün 0,71 statt 0,61 am Tag).
## Dagegen bekommt der Boden eine matte Struktur in der Farbe selbst (Büschel, Krumen, Steinchen mit festen Kanten,
## unabhängig vom Licht, auch im Web); nachts kräftiger, weil das flache Licht sonst nichts zeigt. Richtwerte zum
## Nachjustieren – 0 schaltet die jeweilige Wirkung ab:
## Stärke der Struktur bei Tag und bei Nacht (0 keine, 1 kräftig).
const STRUKTUR_TAG := 0.45
const STRUKTUR_NACHT := 0.8
## Anteil der großen weichen Flecken, der nachts bleibt (1 = wie am Tag).
const FLECKEN_NACHT := 0.4
## Anteil des Reliefs im Licht, der nachts bleibt (1 = wie am Tag).
const RELIEF_NACHT := 0.0
## Wie stark der Boden nachts ins Erdige wandert (weniger Blau; 0 gar nicht, 1 ganz).
const ERDIG_NACHT := 0.5
## Nasser Boden (Regen): Die Wetter-Decke zeichnete den Boden zu 92 % mit seiner glatten Grundfarbe neu, dunkler und mit
## einem Schimmer des Himmels im flachen Blick – Struktur und Kontaktschatten waren darunter weg, nachts blieb eine
## glatte dunkle Fläche mit Schimmer. Jetzt dunkelt der Boden selbst ab (Helligkeit des ganz nassen Bodens, 1 = wie
## trocken; die Decke kam auf 0,63) und behält Struktur und Schatten; einen Schimmer hat er nicht mehr.
const NASS_HELL := 0.68
## Aufschlag des Regens am Boden (look_boden.gdshader): Feld (m) mit höchstens einem Ring, Dauer (s), größter Radius (m)
## und wie viel heller der Ring ist als der Boden. ANTEIL: so viele Felder haben beim dichtesten Regen einen Ring.
const TROPFEN := {"feld": 0.9, "dauer": 0.45, "radius": 0.15, "hell": 0.36}
const TROPFEN_ANTEIL := 0.6
## Flaches Licht (Abend, Morgen): Steht die Sonne tief, macht jede kleine Neigung viel aus – die Buckel des Reliefs
## werden auch dann zu Kräuselwellen. Unter LICHT_TIEF Grad Höhe ist das Relief aus, ab LICHT_HOCH Grad voll da.
## Die Sommersonne steht mittags bei 58 Grad, die Wintersonne bei 28.
const LICHT_TIEF := 8.0
const LICHT_HOCH := 26.0
## Sonnenstärke, ab der für den Boden voll Tag gilt (darunter gleitet er zur Nacht; die Sonne steht mittags bei 1,75).
const TAG_AB_SONNE := 0.9

## Hof: festgetretene Erde um die Gebäude, damit sie nicht wie aufgeklebt im frischen Gras stehen. weit: Auslauf (m)
## neben der Grundfläche, vorn: so viel weiter reicht er vor der Tür, ton: Farbe (wie die Trampelpfade), staerke: wie
## weit die Erde das Gras ersetzt (0 aus). HOF_PX: Kantenlänge der Karte.
const HOF := {"weit": 1.7, "vorn": 0.9, "ton": Color("#ab8b62"), "staerke": 0.85}
const HOF_PX := 512

var welt: Node3D
var stufe := "high"
var umgebung: Environment
var sonne: DirectionalLight3D
var mond: DirectionalLight3D
var boden: MeshInstance3D
var boden_material: ShaderMaterial
var kontakt_bild: Image
var kontakt_tex: ImageTexture
## Karte der Höfe (0 Wiese … 255 festgetretene Erde).
var hof_bild: Image
var hof_tex: ImageTexture
## Die Höfe, die gerade in hof_bild stehen, und die Lage des Bodens dazu (hof_setze).
var _hof_da := {}
var _hof_lage := Rect2()
var vignette: ColorRect
var farbkurve: GradientTexture1D
var tiefe: CameraAttributesPractical
## Kantenlänge der Schattenkarte, die dieses Modul gesetzt hat (0 = keine, es gilt die Projekteinstellung).
var atlas := 0

var _ursprung := Vector2.ZERO
var _spanne := Vector2.ONE
var _pruef := 0.0
var _signatur := -1
## Letzte Lage jedes einzelnen Meshes: Was sich seitdem bewegt hat, wirft diese Runde keinen Kontaktschatten.
var _lage := {}
var _sig_viele := -1
## Zählt die Welt hoch, wenn sie Kulisse aufdeckt oder verdeckt (deren Anzahl im MultiMesh bleibt dabei gleich).
var bestand := 0
## Neue Schicht der Bäume und Felsen, die gerade entsteht: ihre Bytes, die MultiMeshes und die nächste Instanz.
var _neu := PackedByteArray()
var _neu_viele: Array = []
var _neu_k := 0
var _geglaettet := 0
## Dauer des Boden-Umbaus beim Einrichten (Messwert für Tests und Bilder).
var glaetten_ms := 0.0
## Kontaktschatten unter Figuren und Tieren: je MultiMesh der Figuren eines aus flachen Flecken mit denselben Lagen.
var flecken: Node3D
var fleck_material: ShaderMaterial
## Höhe des Bodens je Rasterecke (für die Flecken: am Boden anliegen, Fliegende auslassen).
var hoehenkarte: ImageTexture
## Die MultiMeshes der Figuren und Tiere (alles, was der Figuren-Shader bewegt), alle PRUEF_TAKT neu gesucht.
var _laeufer: Array = []
## Kennung des Figuren-MultiMeshs -> Breite seiner Flecken.
var _fleck_breiten: Dictionary = {}
## Alle Flecken in einem MultiMesh.
var _fleck_alle: MultiMeshInstance3D
## Farbkarte des Bodens: eine Farbe je Rasterecke (leer, solange das Gelände kein Raster ist).
var farbkarte: ImageTexture
var _karte_ecken := Vector2.ZERO
## Nachtwert und Nässe, mit denen der Boden zuletzt eingestellt wurde (-1 = noch nie).
var _boden_nacht := -1.0
var _boden_nass := -1.0
var _boden_tropfen := 0.0
var _boden_hoehe := -1.0
var _zelle := 1.5

## Rauschen für den Boden, einmal je Programmlauf: Korn (weiches Rauschen in fünf Oktaven) und Zellen (Abstand zur
## Zellgrenze: null an Rissen und Plattenfugen).
static var _korn: ImageTexture
static var _zellen: ImageTexture
var _grund := PackedByteArray()


## Hängt das Look-Modul an die Welt und wendet alles an. Gibt den Knoten zurück.
static func setup(welt_: Node3D, stufe_ := "") -> Node:
	# Schon eingerichtet (zweiter Aufruf): denselben Knoten nehmen, nie zwei, die sich den Boden streitig machen.
	var da = welt_.get_node_or_null(^"Look")
	if da != null and da.has_method(&"setze_stufe"):
		da.setze_stufe(stufe_)
		return da
	var l = load("res://scripts/dorf/look.gd").new()
	l.name = &"Look"
	l.welt = welt_
	l.stufe = stufe_ if STUFEN.has(stufe_) else _selbst()
	welt_.add_child(l)
	l._anwenden()
	return l


static func _selbst() -> String:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" or OS.has_feature("web"):
		return "low"
	# Tablets und Telefone (auch die eigene App aufs iPad): sparsamer, flüssig geht vor scharf.
	if OS.has_feature("mobile"):
		return "medium"
	return "high"


func setze_stufe(stufe_: String) -> void:
	stufe = stufe_ if STUFEN.has(stufe_) else _selbst()
	_anwenden()


## Zeichnet die Höfe neu. haeuser: je Gebäude [Mitte (Vector2), halbe Grundfläche (Vector2), Drehung um die Hochachse].
func hof_setze(haeuser: Array) -> void:
	if hof_bild == null:
		return
	# Kam nur etwas dazu, werden nur die neuen Höfe in das alte Bild gemalt (je Bildpunkt zählt der größte Wert, die
	# Reihenfolge ist also gleich). Fehlt ein Haus oder liegt der Boden anders, entsteht das Bild von vorn.
	var lage := Rect2(_ursprung, _spanne)
	var jetzt := {}
	for h in haeuser:
		jetzt[h] = true
	var neu := haeuser
	var daten := PackedByteArray()
	if lage == _hof_lage and _hof_da.keys().all(func(h): return jetzt.has(h)):
		neu = jetzt.keys().filter(func(h): return not _hof_da.has(h))
		if neu.is_empty():
			return
		daten = hof_bild.get_data()
	else:
		daten.resize(HOF_PX * HOF_PX)
	_hof_da = jetzt
	_hof_lage = lage
	var px := Vector2(HOF_PX, HOF_PX) / _spanne
	var weit: float = HOF.weit
	for h in neu:
		var dreh: float = h[2]
		var vorn := Vector2(sin(dreh), cos(dreh))
		var quer := Vector2(vorn.y, -vorn.x)
		var halb: Vector2 = h[1] + Vector2(0.0, HOF.vorn * 0.5)
		var mitte: Vector2 = h[0] + vorn * float(HOF.vorn) * 0.5
		var c := (mitte - _ursprung) * px
		var ra := (halb.length() + weit) * px
		for y in range(maxi(int(c.y - ra.y), 0), mini(int(c.y + ra.y) + 1, HOF_PX - 1) + 1):
			for x in range(maxi(int(c.x - ra.x), 0), mini(int(c.x + ra.x) + 1, HOF_PX - 1) + 1):
				var o := (Vector2(x + 0.5, y + 0.5) - c) / px
				var ab := (Vector2(absf(o.dot(quer)), absf(o.dot(vorn))) - halb).max(Vector2.ZERO).length()
				if ab < weit:
					var i := y * HOF_PX + x
					daten[i] = maxi(daten[i], int(255.0 * (1.0 - ab / weit)))
	hof_bild.set_data(HOF_PX, HOF_PX, false, Image.FORMAT_L8, daten)
	hof_tex.update(hof_bild)


## Kontaktschatten jetzt neu zeichnen (z. B. gleich nach einem Bau).
func kontakt_neu() -> void:
	_signatur = -1
	_pruefe()


func _anwenden() -> void:
	var s: Dictionary = STUFEN[stufe]
	_finde()
	if umgebung != null:
		umgebung.adjustment_contrast = KONTRAST
		umgebung.adjustment_saturation = SAETTIGUNG
		umgebung.adjustment_color_correction = _farbkurve()
		var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
		umgebung.ssao_enabled = forward_plus and stufe != "low"
		if umgebung.ssao_enabled:
			umgebung.ssao_radius = 1.4
			umgebung.ssao_intensity = 1.6
			umgebung.ssao_power = 1.4
			umgebung.ssao_detail = 0.5
			umgebung.ssao_light_affect = 0.15
	for l in [sonne, mond]:
		if l == null:
			continue
		l.directional_shadow_blend_splits = false
		l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		l.directional_shadow_fade_start = SCHATTEN_AUSBLENDEN
		l.shadow_normal_bias = float(s["normal_bias"])
		l.shadow_bias = float(s["bias"])
		l.shadow_blur = float(s["weich"]) * (MOND_WEICH if l == mond else 1.0)
	_atlas_anlegen(atlas_fuer(stufe))
	_boden_anlegen(int(s["kontakt"]))
	_vignette_anlegen(float(s["vignette"]))
	_flecken_anlegen()
	if boden_material != null:
		boden_material.set_shader_parameter("fein", float(s["fein"]))
		boden_material.set_shader_parameter("relief", float(s["relief"]))
		_boden_nacht = -1.0
		_boden_folgen()
	_tiefe_anlegen(float(s["tiefe"]))
	_signatur = -1
	_pruefe()
	_schatten_folgen()


func _finde() -> void:
	umgebung = null
	sonne = null
	mond = null
	for n in welt.find_children("*", "WorldEnvironment", true, false):
		umgebung = (n as WorldEnvironment).environment
		break
	for n in welt.find_children("*", "DirectionalLight3D", true, false):
		if n.name == &"Sonne":
			sonne = n
		elif n.name == &"Mond":
			mond = n
	boden = welt.get_node_or_null(^"Ground") as MeshInstance3D


func _process(delta: float) -> void:
	if welt == null:
		return
	_schatten_folgen()
	_flecken_folgen()
	_boden_folgen()
	_kontakt_weiter(KONTAKT_HAPPEN)
	_pruef -= delta
	if _pruef <= 0.0:
		_pruef = PRUEF_TAKT
		if boden == null or not is_instance_valid(boden) or boden.material_override != boden_material:
			_finde()
			_boden_anlegen(int(STUFEN[stufe]["kontakt"]))
			_signatur = -1
		_pruefe()


# --- Schatten folgen dem Zoom ---------------------------------------------------------------

func _schatten_folgen() -> void:
	if not welt.is_inside_tree():
		return
	# Am geteilten Bildschirm zählt der Blick, der am weitesten schaut (die Reichweite gehört dem Licht, nicht dem Blick).
	var tief := 0.0
	var weg := 0.0
	var blicke: Variant = welt.get(&"views")
	if blicke is Array and not (blicke as Array).is_empty():
		for b in blicke:
			var c: Camera3D = b.get("camera")
			if c != null and is_instance_valid(c):
				tief = maxf(tief, bodentiefe(c))
				weg = maxf(weg, _blickweg(c))
	else:
		var cam := welt.get_viewport().get_camera_3d()
		if cam == null:
			return
		tief = bodentiefe(cam)
		weg = _blickweg(cam)
	var reichweite := clampf(tief * SCHATTEN_RAND + SCHATTEN_ZUGABE, SCHATTEN_MIN, SCHATTEN_MAX)
	# Jedes Bild: ohne Array-Literal, beide Lichter einzeln.
	_reichweite(sonne, reichweite)
	_reichweite(mond, reichweite)
	if tiefe != null and tiefe.dof_blur_far_enabled:
		# Die Unschärfe beginnt hinter dem, was die Kamera ansieht, und rückt beim Herauszoomen so weit weg, dass
		# aus der Höhe alles scharf bleibt.
		var ab := weg * 1.7 + 14.0
		if absf(tiefe.dof_blur_far_distance - ab) > 1.0:
			tiefe.dof_blur_far_distance = ab
			tiefe.dof_blur_far_transition = weg * 1.6 + 20.0


## Abstand von der Kamera bis zum Boden in der Bildmitte.
func _blickweg(cam: Camera3D) -> float:
	var vor := -cam.global_basis.z
	if vor.y < -0.05:
		return clampf(cam.global_position.y / -vor.y, 10.0, 400.0)
	return 80.0


## Tiefe (entlang der Blickrichtung), in der der fernste sichtbare Boden liegt: der Strahl durch den oberen Bildrand.
## Über die ganze Breite des Rands ist diese Tiefe gleich. Schaut die Kamera fast waagerecht (oder nach oben),
## gilt die größte Reichweite.
static func bodentiefe(cam: Camera3D) -> float:
	var vor := -cam.global_basis.z
	var neigung := asin(clampf(-vor.y, -1.0, 1.0))
	var halb := deg_to_rad(cam.fov) * 0.5
	var oben := neigung - halb
	if oben < deg_to_rad(6.0):
		return SCHATTEN_MAX
	return maxf(cam.global_position.y, 1.0) / sin(oben) * cos(halb)


## RenderingDevice.DEVICE_TYPE_DISCRETE_GPU als Zahl: Im Web-Export gibt es RenderingDevice nicht, mit dem Namen ließe
## sich dieses Skript (und damit die ganze Welt des Aufbaus) im Browser nicht laden.
const EIGENE_GRAFIKKARTE := 2


## Kantenlänge der Schattenkarte für eine Stufe: Telefone und Tablets bleiben bei der sparsamen Größe aus den
## Projekteinstellungen, die große Karte (8192) bekommt nur eine eigene Grafikkarte.
static func atlas_fuer(stufe_: String) -> int:
	var n := int(STUFEN[stufe_ if STUFEN.has(stufe_) else "low"]["atlas"])
	if OS.has_feature("mobile"):
		n = mini(n, int(ProjectSettings.get_setting_with_override(PROJEKT_ATLAS)))
	if n > 4096 and int(RenderingServer.get_video_adapter_type()) != EIGENE_GRAFIKKARTE:
		n = 4096
	return n


func _atlas_anlegen(n: int) -> void:
	if n == atlas:
		return
	atlas = n
	RenderingServer.directional_shadow_atlas_set_size(n, true)


## Die Schattenkarte gehört dem ganzen Spiel: beim Verlassen der Welt zurück auf die Projekteinstellung.
func _exit_tree() -> void:
	if atlas > 0:
		atlas = 0
		RenderingServer.directional_shadow_atlas_set_size(int(ProjectSettings.get_setting_with_override(PROJEKT_ATLAS)), true)


func _enter_tree() -> void:
	if welt != null and atlas == 0 and boden_material != null:
		_atlas_anlegen(atlas_fuer(stufe))


# --- Boden ----------------------------------------------------------------------------------

func _boden_anlegen(n: int) -> void:
	if boden == null:
		return
	if boden.mesh != null and boden.mesh.get_instance_id() != _geglaettet:
		var t0 := Time.get_ticks_usec()
		_boden_weich()
		glaetten_ms = (Time.get_ticks_usec() - t0) / 1000.0
	var box := boden.get_aabb()
	var t := boden.global_transform if boden.is_inside_tree() else boden.transform
	_ursprung = Vector2(box.position.x, box.position.z) + Vector2(t.origin.x, t.origin.z)
	_spanne = Vector2(maxf(box.size.x, 1.0), maxf(box.size.z, 1.0))
	if kontakt_bild == null or kontakt_bild.get_width() != n:
		kontakt_bild = Image.create(n, n, false, Image.FORMAT_L8)
		kontakt_bild.fill(Color.WHITE)
		kontakt_tex = ImageTexture.create_from_image(kontakt_bild)
	if hof_bild == null:
		hof_bild = Image.create(HOF_PX, HOF_PX, false, Image.FORMAT_L8)
		hof_tex = ImageTexture.create_from_image(hof_bild)
	if boden_material == null:
		boden_material = ShaderMaterial.new()
		boden_material.shader = BODEN
	boden_material.set_shader_parameter("hof", hof_tex)
	boden_material.set_shader_parameter("hof_ton", Vector3(HOF.ton.r, HOF.ton.g, HOF.ton.b))
	boden_material.set_shader_parameter("hof_staerke", HOF.staerke)
	boden_material.set_shader_parameter("kontakt", kontakt_tex)
	boden_material.set_shader_parameter("ursprung", _ursprung)
	boden_material.set_shader_parameter("spanne", _spanne)
	_rauschen_anlegen()
	boden_material.set_shader_parameter("korn", _korn)
	boden_material.set_shader_parameter("zellen", _zellen)
	boden_material.set_shader_parameter("farbkarte", farbkarte)
	boden_material.set_shader_parameter("karte_ecken", _karte_ecken)
	boden_material.set_shader_parameter("zelle", _zelle)
	boden.material_override = boden_material
	# Die Wetter-Decke lässt auf diesem Mesh die Nässe weg (der Boden zeigt sie selbst, siehe NASS_HELL).
	boden.set_instance_shader_parameter(&"boden_eigen", 1.0)
	if fleck_material != null:
		_fleck_werte()


## 0 Tag … 1 Nacht, gelesen an der Sonne der Wetter-Bibliothek (ohne Sonne im Bild gilt Nacht).
func nachtwert() -> float:
	var s := 0.0
	if sonne != null and is_instance_valid(sonne) and sonne.visible:
		s = sonne.light_energy
	return 1.0 - smoothstep(0.0, TAG_AB_SONNE, s)


## 0 trocken … 1 nass, gelesen an der Wetter-Decke, die auf dem Boden liegt (ohne Decke: trocken).
func naesse() -> float:
	if boden == null or not is_instance_valid(boden):
		return 0.0
	var decke := boden.material_overlay as ShaderMaterial
	if decke == null:
		return 0.0
	var v = decke.get_shader_parameter("nass")
	return 0.0 if v == null else clampf(float(v), 0.0, 1.0)


## Höhe der Sonne in Grad über dem Horizont (ohne Sonne im Bild 90: Dann entscheidet allein der Nachtwert).
func sonnenhoehe() -> float:
	if sonne == null or not is_instance_valid(sonne) or not sonne.visible:
		return 90.0
	return rad_to_deg(asin(clampf(sonne.global_basis.z.y, -1.0, 1.0)))


## Werte des Bodens für Nachtwert und Nässe (je 0..1) und die Höhe der Sonne (Grad):
## {struktur, flecken, relief_licht, erdig, nass_ton}.
static func boden_werte(nacht: float, nass := 0.0, hoehe := 90.0) -> Dictionary:
	var hoch := smoothstep(LICHT_TIEF, LICHT_HOCH, hoehe)
	return {
		"nass_ton": lerpf(1.0, NASS_HELL, nass),
		"struktur": lerpf(STRUKTUR_TAG, STRUKTUR_NACHT, nacht),
		"flecken": lerpf(1.0, FLECKEN_NACHT, nacht),
		"relief_licht": lerpf(1.0, RELIEF_NACHT, nacht) * hoch,
		"erdig": ERDIG_NACHT * nacht,
	}


## Anteil der Felder mit einem Regenring (0 trocken); bei „Bewegung reduzieren“ keine.
func aufschlag() -> float:
	if welt == null or welt.wetter == null or welt.wetter.regen == null or welt.reduced:
		return 0.0
	return float(welt.wetter.regen.menge) * TROPFEN_ANTEIL


## Der Boden folgt Tag, Nacht und Regen (nur wenn sich einer der Werte merklich geändert hat).
func _boden_folgen() -> void:
	if boden_material == null:
		return
	var regen := aufschlag()
	if regen != _boden_tropfen and (absf(regen - _boden_tropfen) > 0.01 or regen == 0.0):
		if _boden_tropfen == 0.0:
			for k in TROPFEN:
				boden_material.set_shader_parameter("tropfen_" + k, TROPFEN[k])
		_boden_tropfen = regen
		boden_material.set_shader_parameter("tropfen", regen)
	var n := nachtwert()
	var f := naesse()
	var h := sonnenhoehe()
	if absf(n - _boden_nacht) < 0.004 and absf(f - _boden_nass) < 0.004 and absf(h - _boden_hoehe) < 0.2:
		return
	_boden_nacht = n
	_boden_nass = f
	_boden_hoehe = h
	var w := boden_werte(n, f, h)
	for k in w:
		boden_material.set_shader_parameter(k, w[k])


## Baut das Gelände einmal um (das Raster der Welt mit fester Weite, zwei Dreiecke je Zelle, jede Ecke sechsfach):
## - eine Ecke je Rasterpunkt mit weicher Normale aus den Höhen der Nachbarn – das Licht läuft glatt über die
##   Hügel, das Dreiecksraster ist nicht mehr zu sehen (und die Grafikkarte rechnet ein Sechstel der Ecken);
## - eine Farbe je Rasterpunkt, gemittelt aus allen Dreiecken, die ihn berühren: als Vertexfarbe und als kleine
##   Farbkarte für den Shader.
## Die Höhen bleiben, wie die Welt sie gebaut hat. Ist das Gelände kein solches Raster, bleibt es unverändert.
func _boden_weich() -> void:
	var mesh := boden.mesh
	_geglaettet = mesh.get_instance_id()
	if mesh.get_surface_count() != 1:
		return
	var arr := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var col: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	if pos.size() < 3 or col.size() != pos.size() or arr[Mesh.ARRAY_INDEX] != null:
		return
	var box := mesh.get_aabb()
	var zelle := absf(pos[1].x - pos[0].x)
	if zelle < 0.01:
		return
	var nx := int(round(box.size.x / zelle)) + 1
	var nz := int(round(box.size.z / zelle)) + 1
	if pos.size() != (nx - 1) * (nz - 1) * 6:
		return
	var summe := PackedFloat32Array()
	summe.resize(nx * nz * 4)
	var hoch := PackedFloat32Array()
	hoch.resize(nx * nz)
	# Jede alte Ecke zeigt auf ihren Rasterpunkt: Das ist zugleich die Indexliste des neuen Netzes.
	var idx := PackedInt32Array()
	idx.resize(pos.size())
	for i in pos.size():
		var p := pos[i]
		var e := clampi(int(round((p.z - box.position.z) / zelle)), 0, nz - 1) * nx \
				+ clampi(int(round((p.x - box.position.x) / zelle)), 0, nx - 1)
		idx[i] = e
		hoch[e] = p.y
		var c := col[i]
		var k := e * 4
		summe[k] += c.r
		summe[k + 1] += c.g
		summe[k + 2] += c.b
		summe[k + 3] += 1.0
	var ecken := PackedVector3Array()
	ecken.resize(nx * nz)
	var normalen := PackedVector3Array()
	normalen.resize(nx * nz)
	var farben := PackedColorArray()
	farben.resize(nx * nz)
	var bytes := PackedByteArray()
	bytes.resize(nx * nz * 3)
	for j in nz:
		for i in nx:
			var e := j * nx + i
			var k := e * 4
			var z := maxf(summe[k + 3], 1.0)
			var c := Color(summe[k] / z, summe[k + 1] / z, summe[k + 2] / z)
			farben[e] = c
			bytes[e * 3] = clampi(int(c.r * 255.0 + 0.5), 0, 255)
			bytes[e * 3 + 1] = clampi(int(c.g * 255.0 + 0.5), 0, 255)
			bytes[e * 3 + 2] = clampi(int(c.b * 255.0 + 0.5), 0, 255)
			ecken[e] = Vector3(box.position.x + i * zelle, hoch[e], box.position.z + j * zelle)
			var i0 := maxi(i - 1, 0)
			var i1 := mini(i + 1, nx - 1)
			var j0 := maxi(j - 1, 0)
			var j1 := mini(j + 1, nz - 1)
			normalen[e] = Vector3((hoch[j * nx + i0] - hoch[j * nx + i1]) / (zelle * (i1 - i0)), 1.0,
					(hoch[j0 * nx + i] - hoch[j1 * nx + i]) / (zelle * (j1 - j0))).normalized()
	var neu := []
	neu.resize(Mesh.ARRAY_MAX)
	neu[Mesh.ARRAY_VERTEX] = ecken
	neu[Mesh.ARRAY_NORMAL] = normalen
	neu[Mesh.ARRAY_COLOR] = farben
	neu[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, neu)
	boden.mesh = am
	_geglaettet = am.get_instance_id()
	farbkarte = ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RGB8, bytes))
	# Halbe Genauigkeit reicht (Millimeter) und lässt sich auf jedem Gerät weich abtasten.
	var hb := Image.create_from_data(nx, nz, false, Image.FORMAT_RF, hoch.to_byte_array())
	hb.convert(Image.FORMAT_RH)
	hoehenkarte = ImageTexture.create_from_image(hb)
	_karte_ecken = Vector2(nx, nz)
	_zelle = zelle


## Die zwei Rauschtexturen des Bodens (kachelbar, mit Mipmaps). Das Korn wird auf den Mittelwert 0,5 geschoben:
## In der Ferne, wo nur noch die kleinen Mipmaps zählen, ändert das Rauschen die Farbe des Bodens dann gar nicht.
static func _rauschen_anlegen() -> void:
	if _korn != null:
		return
	var n := FastNoiseLite.new()
	n.seed = 7
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.022
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 5
	n.fractal_gain = 0.55
	var bild := n.get_seamless_image(RAUSCH_PX, RAUSCH_PX, false, false, 0.25)
	var daten := bild.get_data()
	var summe := 0
	for i in daten.size():
		summe += daten[i]
	var schub := 128 - int(round(float(summe) / daten.size()))
	if schub != 0:
		for i in daten.size():
			daten[i] = clampi(daten[i] + schub, 0, 255)
		bild = Image.create_from_data(RAUSCH_PX, RAUSCH_PX, false, bild.get_format(), daten)
	bild.generate_mipmaps()
	_korn = ImageTexture.create_from_image(bild)
	var z := FastNoiseLite.new()
	z.seed = 11
	z.noise_type = FastNoiseLite.TYPE_CELLULAR
	z.frequency = 0.035
	z.fractal_type = FastNoiseLite.FRACTAL_NONE
	z.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	z.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	z.cellular_jitter = 1.0
	var zb := z.get_seamless_image(RAUSCH_PX, RAUSCH_PX, false, false, 0.2)
	zb.generate_mipmaps()
	_zellen = ImageTexture.create_from_image(zb)


## Sieht nach, ob sich die Welt verändert hat (neue Gebäude, Bäume gefällt), und zeichnet dann die Kontaktschatten neu.
## Die vielen Bäume und Felsen (MultiMesh) werden nur neu gerechnet, wenn sich ihre Zahl oder der Bestand ändert, und
## außer beim ersten Mal in Häppchen über viele Bilder (_kontakt_weiter); Gebäude und Zäune
## (wenige einzelne Meshes) kommen jedes Mal frisch darauf. Was sich seit der letzten Prüfung bewegt hat (Figuren,
## Tiere, ein Bau, der gerade aus dem Boden wächst), lässt diese Runde aus.
func _pruefe() -> void:
	if boden == null or kontakt_bild == null:
		return
	var viele: Array = []
	var einzelne: Array = []
	_laeufer.clear()
	_sammle(welt, viele, einzelne)
	_flecken_aufraeumen()
	var sig_viele := viele.size() * 31 + bestand
	for w in viele:
		var mm := (w as MultiMeshInstance3D).multimesh
		sig_viele = sig_viele * 31 + mm.visible_instance_count + mm.instance_count * 7
	var sig := sig_viele
	for w in einzelne:
		var p: Vector3 = (w as Node3D).global_position
		sig = sig * 31 + int(p.x * 4.0) * 7 + int(p.z * 4.0)
	if sig == _signatur:
		return
	_signatur = sig
	var n := kontakt_bild.get_width()
	if (sig_viele != _sig_viele and _neu.is_empty()) or _grund.size() != n * n:
		_sig_viele = sig_viele
		_neu = PackedByteArray()
		_neu.resize(n * n)
		_neu.fill(255)
		_neu_viele = viele
		_neu_k = 0
		if _grund.size() != n * n:
			_kontakt_weiter(0)
			return
	var daten := _grund.duplicate()
	var px := Vector2(n / _spanne.x, n / _spanne.y)
	for w in einzelne:
		_blob(daten, n, px, (w as Node3D).global_transform, (w as MeshInstance3D).get_aabb(), 1.45)
	kontakt_bild.set_data(n, n, false, Image.FORMAT_L8, daten)
	kontakt_tex.update(kontakt_bild)


## Rechnet an der neuen Schicht der Bäume und Felsen weiter, höchstens so viele µs (0 = bis zum Ende). Ist sie fertig,
## löst sie die alte ab. Ändert sich währenddessen etwas, folgt danach die nächste Runde.
func _kontakt_weiter(happen: int) -> void:
	if _neu.is_empty():
		return
	var ende := Time.get_ticks_usec() + happen
	var n := kontakt_bild.get_width()
	var px := Vector2(n / _spanne.x, n / _spanne.y)
	while not _neu_viele.is_empty():
		var w = _neu_viele.back()
		var mm: MultiMesh = (w as MultiMeshInstance3D).multimesh if is_instance_valid(w) else null
		if mm != null and mm.mesh != null:
			var box := mm.mesh.get_aabb()
			var lage := (w as Node3D).global_transform
			var zahl := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			while _neu_k < zahl:
				_blob(_neu, n, px, lage * mm.get_instance_transform(_neu_k), box, 1.1)
				_neu_k += 1
				if happen > 0 and Time.get_ticks_usec() >= ende:
					return
		_neu_viele.pop_back()
		_neu_k = 0
	_grund = _neu
	_neu = PackedByteArray()
	_signatur = -1
	_pruefe()


func _sammle(n: Node, viele: Array, einzelne: Array) -> void:
	for k in n.get_children():
		if k == boden or k == flecken or k is CanvasLayer or k.name == &"Wetter":
			continue
		# „ruht“: leere Gruppe einer Quellen-Stufe (d_world.gd) – zählt mit, wirft aber nichts.
		if k is GeometryInstance3D and (k.visible or k.has_meta(&"ruht")):
			var g := k as GeometryInstance3D
			if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				if k is MultiMeshInstance3D:
					if ist_laeufer(k):
						# Figuren und Tiere laufen: Ihr Kontaktschatten ist der Fleck, der mitläuft, nicht die Textur.
						_laeufer.append(k)
					elif (k as MultiMeshInstance3D).multimesh != null and (k as MultiMeshInstance3D).multimesh.mesh != null:
						viele.append(k)
				elif k is MeshInstance3D and (k as MeshInstance3D).mesh != null:
					var id := k.get_instance_id()
					var p: Vector3 = g.global_position
					var still := not _lage.has(id) or (_lage[id] as Vector3).distance_squared_to(p) < 0.0004
					_lage[id] = p
					if still:
						einzelne.append(k)
		if k is Node3D and (k as Node3D).visible:
			_sammle(k, viele, einzelne)


## Ein weicher, dunkler Fleck unter einem Gegenstand: so groß wie seine Grundfläche, außen auslaufend.
func _blob(daten: PackedByteArray, n: int, px: Vector2, t: Transform3D, box: AABB, rand: float) -> void:
	if box.size == Vector3.ZERO:
		return
	var g := t * box
	var r := maxf(g.size.x, g.size.z) * 0.5
	if g.size.y < 0.35 or r < 0.12 or r > MAX_FLAECHE:
		return
	# Flache Dinge (Wege, Felder) dunkeln kaum, hohe Dinge (Häuser, Bäume, Felsen) deutlich.
	var tiefe := clampf(g.size.y / maxf(r, 0.3), 0.25, 1.0) * 0.62
	var mitte := Vector2(g.position.x + g.size.x * 0.5, g.position.z + g.size.z * 0.5)
	var innen := r * 0.55
	var aussen := r * rand + 0.35
	var c := (mitte - _ursprung) * px
	var ra := Vector2(aussen * px.x, aussen * px.y)
	var x0 := maxi(int(c.x - ra.x), 0)
	var x1 := mini(int(c.x + ra.x) + 1, n - 1)
	var y0 := maxi(int(c.y - ra.y), 0)
	var y1 := mini(int(c.y + ra.y) + 1, n - 1)
	for y in range(y0, y1 + 1):
		var wz := (y + 0.5) / px.y + _ursprung.y - mitte.y
		var zeile := y * n
		for x in range(x0, x1 + 1):
			var wx := (x + 0.5) / px.x + _ursprung.x - mitte.x
			var d := sqrt(wx * wx + wz * wz)
			if d >= aussen:
				continue
			var f := 1.0 - smoothstep(innen, aussen, d)
			var v := int(255.0 * (1.0 - tiefe * f))
			if v < daten[zeile + x]:
				daten[zeile + x] = v


# --- Kontaktschatten unter Figuren und Tieren -------------------------------------------------

## Figuren und Tiere erkennt das Modul am Figuren-Shader (Posen-Textur): ein MultiMesh, eine Instanz je Figur.
static func ist_laeufer(k: MultiMeshInstance3D) -> bool:
	var m := k.material_override as ShaderMaterial
	return m != null and k.multimesh != null and k.multimesh.mesh != null \
			and k.multimesh.transform_format == MultiMesh.TRANSFORM_3D and m.get_shader_parameter("posen") != null


## Breite des Flecks zu einer Figur: ihre Grundfläche mit etwas Rand, in Grenzen (ein Huhn bekommt noch einen
## sichtbaren Fleck, ein Ochse keinen Teppich).
static func fleck_breite(box: AABB) -> float:
	return clampf(maxf(box.size.x, box.size.z) * FLECK_GROESSE, FLECK_MIN, FLECK_MAX)


func _flecken_anlegen() -> void:
	if flecken != null:
		return
	flecken = Node3D.new()
	flecken.name = &"LookFlecken"
	add_child(flecken)
	fleck_material = ShaderMaterial.new()
	fleck_material.shader = FLECK
	fleck_material.set_shader_parameter("staerke", FLECK_STAERKE_ALLEIN if RenderingServer.get_current_rendering_method() == "gl_compatibility" \
			else FLECK_STAERKE)
	fleck_material.set_shader_parameter("hoch", FLECK_HOCH)
	fleck_material.set_shader_parameter("flug", FLECK_FLUG)
	# Vor dem Nebel des Unerkundeten und allem anderen Durchsichtigen zeichnen.
	fleck_material.render_priority = -8
	_fleck_alle = _fleck_mesh_neu()
	flecken.add_child(_fleck_alle)
	_fleck_werte()


func _fleck_werte() -> void:
	fleck_material.set_shader_parameter("hoehen", hoehenkarte)
	fleck_material.set_shader_parameter("ursprung", _ursprung)
	fleck_material.set_shader_parameter("karte_ecken", _karte_ecken)
	fleck_material.set_shader_parameter("zelle", _zelle)
	# Ohne Höhenkarte (das Gelände ist kein Raster) lägen die Flecken falsch: dann lieber keine.
	flecken.visible = hoehenkarte != null


## Zahlen je Fleck im Puffer: Lage (12) und vier freie Werte; der erste davon ist die Breite des Flecks.
const FLECK_ZAHLEN := 16
const FLECK_BREITE_AN := 12
## Kleinste Zahl von Plätzen; wächst in Verdopplungen, damit das MultiMesh selten neu angelegt wird.
const FLECK_PLAETZE := 64


## Jedes Bild: Die Flecken übernehmen die Lagen ihrer Figuren. Alle liegen in einem einzigen MultiMesh: einmal
## hochladen und einmal zeichnen statt je Figurengruppe (im Browser ist beides teuer).
func _flecken_folgen() -> void:
	if flecken == null or not flecken.visible:
		return
	var puffer := PackedFloat32Array()
	for k in _laeufer:
		if not is_instance_valid(k):
			continue
		var von := k as MultiMeshInstance3D
		var quelle := von.multimesh
		if quelle == null or quelle.mesh == null or not von.is_visible_in_tree():
			continue
		var zahl := quelle.visible_instance_count if quelle.visible_instance_count >= 0 else quelle.instance_count
		if zahl <= 0:
			continue
		var id := von.get_instance_id()
		if not _fleck_breiten.has(id):
			_fleck_breiten[id] = fleck_breite(quelle.mesh.get_aabb())
		var ab := puffer.size()
		var lagen := quelle.buffer
		if von.global_transform == Transform3D.IDENTITY and quelle.use_custom_data and not quelle.use_colors \
				and lagen.size() == quelle.instance_count * FLECK_ZAHLEN:
			# Gleicher Aufbau wie die Flecken: am Stück übernehmen.
			puffer.append_array(lagen.slice(0, zahl * FLECK_ZAHLEN))
		elif lagen.is_empty():
			# Ohne Grafikkarte (Tests ohne Fenster) gibt es keinen Puffer: Dann zählt nur die Zahl der Flecken.
			puffer.resize(ab + zahl * FLECK_ZAHLEN)
		else:
			puffer.resize(ab + zahl * FLECK_ZAHLEN)
			for i in zahl:
				_fleck_lage(puffer, ab + i * FLECK_ZAHLEN, von.global_transform * quelle.get_instance_transform(i))
		var breite: float = _fleck_breiten[id]
		for i in range(ab + FLECK_BREITE_AN, puffer.size(), FLECK_ZAHLEN):
			puffer[i] = breite
	var alle := puffer.size() / FLECK_ZAHLEN
	var fm := _fleck_alle.multimesh
	_fleck_alle.visible = alle > 0
	if alle == 0:
		fm.visible_instance_count = 0
		return
	if fm.instance_count < alle:
		fm.instance_count = maxi(FLECK_PLAETZE, nearest_po2(alle))
	puffer.resize(fm.instance_count * FLECK_ZAHLEN)
	fm.buffer = puffer
	fm.visible_instance_count = alle


## Schreibt eine Lage so in den Puffer, wie ein MultiMesh sie ablegt (zeilenweise).
static func _fleck_lage(puffer: PackedFloat32Array, an: int, lage: Transform3D) -> void:
	for zeile in 3:
		puffer[an + zeile * 4] = lage.basis.x[zeile]
		puffer[an + zeile * 4 + 1] = lage.basis.y[zeile]
		puffer[an + zeile * 4 + 2] = lage.basis.z[zeile]
		puffer[an + zeile * 4 + 3] = lage.origin[zeile]


func _fleck_mesh_neu() -> MultiMeshInstance3D:
	# Einheitsfläche: Die Breite je Figur steht im Puffer, der Shader vergrößert.
	var flach := PlaneMesh.new()
	flach.size = Vector2.ONE
	# Eine Unterteilung: Der Fleck knickt mit dem Hang, statt in ihn hineinzuschneiden.
	flach.subdivide_width = 1
	flach.subdivide_depth = 1
	var fm := MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.use_custom_data = true
	fm.mesh = flach
	fm.visible_instance_count = 0
	var f := MultiMeshInstance3D.new()
	f.multimesh = fm
	f.material_override = fleck_material
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.custom_aabb = UEBERALL
	return f


## Breiten von Figurengruppen, die es nicht mehr gibt, räumt die Prüfrunde weg.
func _flecken_aufraeumen() -> void:
	if _fleck_breiten.is_empty():
		return
	var da := {}
	for k in _laeufer:
		da[(k as Object).get_instance_id()] = true
	for id in _fleck_breiten.keys():
		if not da.has(id):
			_fleck_breiten.erase(id)


# --- Farbstimmung und Tiefe -------------------------------------------------------------------

## Farbkurve je Kanal (Eingang dunkel bis hell): in den Schatten etwas mehr Blau und weniger Rot, in den Lichtern
## etwas mehr Rot und weniger Blau. Dazu eine leichte S-Form: Schatten sinken (0,2 → etwa 0,13), Lichter steigen
## leicht (0,8 → etwa 0,82); Schwarz und Weiß bleiben, nichts brennt aus oder säuft ab.
func _farbkurve() -> GradientTexture1D:
	if farbkurve == null:
		var g := Gradient.new()
		g.interpolation_color_space = Gradient.GRADIENT_COLOR_SPACE_SRGB
		g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
		g.colors = PackedColorArray([Color(0.0, 0.0, 0.01), Color(0.118, 0.128, 0.152), Color(0.366, 0.372, 0.38),
			Color(0.616, 0.614, 0.606), Color(0.835, 0.823, 0.8), Color(1.0, 0.995, 0.97)])
		farbkurve = GradientTexture1D.new()
		farbkurve.width = 256
		farbkurve.gradient = g
	return farbkurve


## Leichte Tiefenunschärfe in der Ferne (nur Forward+ und nur, wenn die Stufe sie vorsieht). Hängt an der Umgebung
## der Welt; eigene Kamera-Einstellungen des Spiels (falls es je welche setzt) bleiben unberührt.
func _tiefe_anlegen(staerke: float) -> void:
	var we: WorldEnvironment = null
	for n in welt.find_children("*", "WorldEnvironment", true, false):
		we = n
		break
	if we == null:
		return
	var an := staerke > 0.0 and RenderingServer.get_current_rendering_method() == "forward_plus"
	if tiefe == null:
		if not an or we.camera_attributes != null:
			return
		tiefe = CameraAttributesPractical.new()
		we.camera_attributes = tiefe
	tiefe.dof_blur_far_enabled = an
	tiefe.dof_blur_amount = staerke


# --- Vignette -------------------------------------------------------------------------------

func _vignette_anlegen(staerke: float) -> void:
	if vignette == null:
		var schicht := CanvasLayer.new()
		schicht.name = &"LookVignette"
		# Über dem Bild (auch über den Ansichten zu zweit, Ebene -1), unter der Oberfläche (Ebene 1 und höher).
		schicht.layer = 0
		add_child(schicht)
		vignette = ColorRect.new()
		vignette.name = &"Vignette"
		vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vignette.focus_mode = Control.FOCUS_NONE
		vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
		var m := ShaderMaterial.new()
		m.shader = VIGNETTE
		vignette.material = m
		schicht.add_child(vignette)
	(vignette.material as ShaderMaterial).set_shader_parameter("staerke", staerke)
	vignette.visible = staerke > 0.0


func _reichweite(l: DirectionalLight3D, weite: float) -> void:
	if l != null and absf(l.directional_shadow_max_distance - weite) > 2.0:
		l.directional_shadow_max_distance = weite
