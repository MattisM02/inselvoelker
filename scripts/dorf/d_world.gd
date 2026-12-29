extends Node3D
## Aufbau NEU („Dorf“): die Welt in Bodenperspektive. Eine Lichtung im Wald ohne Wasser: facettiertes Gelände,
## Bäume, Fels, Lehmgruben, Wildkorn, frei gesetzte Gebäude und Insulaner – alles Low Poly aus dem Code
## (d_mesh.gd), im warmen, leicht gedämpften Licht des Spiels (docs/stil.md). Zeigt nur, was d_game.gd führt.

const DGame = preload("res://scripts/dorf/d_game.gd")
const DMesh = preload("res://scripts/dorf/d_mesh.gd")
## Gebäude kommen aus der Inhalts-Bibliothek (scripts/aufbau/inhalt/gebaeude, eigene Bauart je Volk).
const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")
## Quellen, Bewuchs, Bodenfarben und Wind kommen aus der Biom-Bibliothek (scripts/aufbau/inhalt/biome).
const BiProps = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")
const BiMesh = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const BiFarben = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")
const BiSaum = preload("res://scripts/aufbau/inhalt/biome/bi_saum.gd")
## Baumarten je Landschaft (Variante der Bibliothek, LIESMICH der Biome): Im Wald viel Tanne mit Laubbaum, Kiefer,
## Eiche, Fichte, Ahorn, Zwiesel-Buche; auf Wiese und Korn lichte Laubbäume und Pappeln; auf Heide und Fels krumme
## Windflüchter und Kiefern; am Teich die Weide. Die Wahl hängt nur am Ort und an der Variante der Quelle, ist also
## auf allen Geräten gleich.
const TREE_MIX: Array = [0, 0, 0, 1, 0, 2, 1, 3]
const TREES_BY_BIOME := {
	"wald": [0, 0, 1, 0, 4, 5, 1, 6, 0, 2, 7, 11, 3, 0],
	"wiese": [1, 5, 8, 7, 11, 2],
	"korn": [8, 5, 1, 8],
	"lehm": [1, 8, 5],
	"heide": [10, 4, 3, 10, 2],
	"fels": [10, 4, 10, 3],
}
## Weide: Baum höchstens so weit (m) vom Wasser eines Teichs.
const WILLOW_POND := 6.0
## Punkte am Rand einer Lehmgrube, aus denen Neigung und Höhe ihres Platzes folgen.
const HANG_PROBEN := 8
## Stufe „low“ (Web, iPad mit wenig Kraft): weniger verschiedene Baum-Meshes (je Variante drei MultiMeshes für voll,
## halb und leer). Andere Arten fallen auf die nächste dieser Formen.
const TREES_LOW := {4: 0, 6: 0, 7: 1, 8: 1, 9: 1, 11: 5}
const KtArt = preload("res://scripts/ui/kt_art.gd")
const Res = preload("res://scripts/core/res.gd")

const MEADOW := Color("#9db772")
const MEADOW_DRY := Color("#b7b97c")
const FOREST_FLOOR := Color("#5d7a48")
const HILL := Color("#4c6538")
## Strand an der Küste und Grund unter Wasser (Karten mit Küste).
const SAND := Color("#d9c79a")
const SEA_FLOOR := Color("#b9b08a")
const CLAY_TINT := Color("#ad6d57")
const ROCK_TINT := Color("#9a988f")
const PATH := Color("#cdb994")
const MAX_PEOPLE := 80
## Höhere Kamera (Mattis 24.12.2026): erhöhter, leicht schräger Blick über ein größeres Stück Land.
## Rechenmodell der Kamera (weiche Fahrten, Grenzen, nie im Boden): d_kamera.gd; Eingaben: d_steuerung.gd.
const DKamera = preload("res://scripts/dorf/d_kamera.gd")
const PITCH_MIN := DKamera.PITCH_MIN
const PITCH_MAX := DKamera.PITCH_MAX
const DIST_MIN := DKamera.DIST_MIN
const DIST_MAX := DKamera.DIST_MAX

var game: DGame
var reduced := false
## Insulaner und Wächter kommen aus der Figuren-Bibliothek (scripts/aufbau/inhalt/figuren): ein Mesh je Volk, die
## Bewegung im Shader, das Werkzeug steckt im Mesh und erscheint mit der Tätigkeit.
const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const Held = preload("res://scripts/aufbau/inhalt/helden/held.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const FigTruppen = preload("res://scripts/aufbau/inhalt/figuren/fig_truppen.gd")
const FigPosen = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
const CHIPS := {"tree": Color("#c9a877"), "rock": Color("#b9b6ae"), "clay": Color("#c58a70"), "grain": Color("#e3c87a"), "schaf": Color("#f1ead6")}
## Vögel über dem Dorf je Art: hoch kreisende Milane, ein Krähentrupp in Achten, flinke Schwalben über den Wiesen.
const BIRD_FLOCKS := {"milan": 1, "kraehe": 1, "schwalbe": 1}
const BIRD_SCALE := {"milan": 1.7, "kraehe": 0.95, "schwalbe": 0.7}
const Wetter = preload("res://scripts/aufbau/inhalt/wetter/wetter.gd")
const Look = preload("res://scripts/dorf/look.gd")
var look: Node
## Unter Stufe „high“ (iPad, Web) sparsamer: weniger Baumformen, halber Saum, nur die alten Hoftiere.
var _tree_low: bool = Look._selbst() != "high"
## Vorräte am Dorfplatz und Trampelpfade kommen aus der Dekor-Bibliothek (scripts/aufbau/inhalt/dekor).
const Dekor = preload("res://scripts/aufbau/inhalt/dekor/dekor.gd")
## Sonnenhöhe (Grad), bei der in allen Häusern Licht brennt und bei der noch keines brennt.
const FENSTER_AN := Vector2(-4.0, 16.0)
## Reihenfolge wie Res (Holz, Lehm, Wolle, Getreide, Erz).
const STOCK_WARES: Array = ["holz", "lehm", "wolle", "getreide", "erz"]
## Ab so viel von einer Ware ist ihr Stapel am Dorfplatz voll.
const STOCK_FULL := 60.0
const STOCK_SPOTS: Array = [Vector3(-3.3, 0, -3.6), Vector3(-1.65, 0, -4.1), Vector3(0, 0, -4.3), Vector3(1.65, 0, -4.1), Vector3(3.3, 0, -3.6)]
const PATH_CELL := 4.0
## Wild in Wald und Fels, Kleintiere auf Wiese, Korn und Heide, Hoftiere am Acker: Tier-Bibliothek
## (scripts/aufbau/inhalt/tiere). Die Tiere leben von selbst und weichen den Insulanern.
const TierLeben = preload("res://scripts/aufbau/inhalt/tiere/tier_leben.gd")
const TierArt = preload("res://scripts/aufbau/inhalt/tiere/tier_art.gd")
const WILD_SPOTS := 9
## Die scherbaren Schafe der Heide (Quellen für Wolle) in den Arten der Tier-Bibliothek, gewählt nach der Variante
## der Quelle: meist Schaf, dazu Heidschnucke, Widder und Lamm. Alle zahm; geschoren zeigt die Biom-Bibliothek.
const SHEEP_KEYS: Array = ["schaf", "heidschnucke", "schaf", "widder", "schaf", "lamm", "heidschnucke"]
## Je Hofgebäude seine Tiere: [Art, Anzahl, als Rudel, Abstand vom Rand].
## Hoftiere je Gebäude (Tier-Bibliothek, Lebensraum „hof“; zahm, fliehen nicht): [Art, Anzahl, Rudel, Abstand vom
## Haus]. Am Acker Hühner und Küken, im Pferch Schafe, Ziegen und der Esel, am Dorfplatz Schweine mit Ferkeln und Spatzen,
## am Lager der Ochse vor dem Karren, an der Taverne Pferd und Pony, am Brunnen Marienkäfer.
const FARM_ANIMALS := {
	"acker": [["huhn", 4, true, 3.0], ["hahn", 1, false, 1.5], ["kueken", 3, true, 2.5]],
	"pferch": [["schaf", 2, true, 1.5], ["lamm", 1, false, 1.5], ["esel", 1, false, 2.0], ["hund", 1, false, 1.0],
		["hausziege", 2, true, 2.0], ["zicklein", 1, false, 1.5], ["ziegenbock", 1, false, 2.5]],
	"dorfplatz": [["schwein", 2, true, 3.0], ["ferkel", 2, true, 3.0], ["katze", 1, false, 1.5], ["spatz", 3, true, 2.0]],
	"kornspeicher": [["taube", 4, true, 2.0], ["katze", 1, false, 1.0], ["elster", 1, false, 1.5]],
	"taverne": [["pferd", 1, false, 2.0], ["gans", 2, true, 2.5], ["pony", 1, false, 2.0]],
	"jaegerhuette": [["hund", 1, false, 1.2]],
	"lager": [["ochse", 1, false, 2.0]],
	"brunnen": [["marienkaefer", 3, true, 0.8]],
	# Kern 6: an den neuen Gebäuden, sparsam (je ein bis drei Tiere).
	"bauernkate": [["huhn", 2, true, 2.0], ["kueken", 2, true, 1.5]],
	"reiterstall": [["pferd", 2, false, 2.0], ["pony", 1, false, 2.0]],
	"goepel": [["ochse", 1, false, 1.5]],
	"backhaus": [["spatz", 3, true, 1.5]],
	"kraeutergarten": [["marienkaefer", 3, true, 0.8]],
	"herrenhaus": [["hund", 1, false, 1.5], ["katze", 1, false, 1.0]],
	"brauerei": [["katze", 1, false, 1.0]],
	"zunfthaus": [["taube", 3, true, 2.0]],
	"weberei": [["lamm", 1, false, 1.5]],
}
## Die neuen Hoftiere nur auf Stufe „high“: Jede seltene Art kostet auf dem iPad bis zu 19 Zeichenaufrufe mehr
## (Hinweis der Tier-Bibliothek). Darunter bleibt es bei Huhn, Schaf, Schwein, Pferd und Co.
const FARM_RICH := ["kueken", "hausziege", "zicklein", "ziegenbock", "ferkel", "spatz", "elster", "pony", "ochse", "marienkaefer"]
var leben
var _farm := {}
## Quelle (Schaf) -> Tier im Leben; solange sie geschoren ist, steht dort das Schaf der Biom-Bibliothek.
var _sheep_life := {}
var _sheep_held := {}
## Halbe Körperlänge eines Schafs zum Anklicken (Meter).
const SHEEP_BODY := 0.8
var _stock := {}
var _paths: Node3D
var _decor := {}
var _decor_rev := -1
const DECOR_LIGHTS := 10
var _path_key := ""
## Tag von 6 bis 21 Uhr in zehn Minuten, die Nacht in anderthalb.
const DAWN := 6.0
const DUSK := 21.0
const DAY_SECONDS := 600.0
const NIGHT_SECONDS := 90.0
## Wetterfolge: Art, Stärke, Dauer in Sekunden.
const WEATHER: Array = [["klar", 1.0, 200.0], ["wolkig", 0.6, 90.0], ["klar", 1.0, 140.0], ["regen", 0.6, 70.0], ["wolkig", 0.4, 60.0],
	["klar", 1.0, 220.0], ["nebel", 0.35, 60.0]]
## Höchstens so viele Fackeln mit eigenem Schein (der mobile Renderer zeigt acht Lichter je Mesh).
const TORCHES := 6
var wetter
## Uhrzeit kommt aus dem Regelkern (d_game.gd hour); Stellen stellt die Uhr der Partie.
var hour: float:
	get:
		return game.hour() if game != null else 9.0
	set(v):
		if game != null:
			game.set_hour(v)
var day_speed := 1.0
var _weather_at := -1
var _weather_left := 0.0
var _torches := 0
## Wächter je Volk (Speer und Schild im Mesh).
var _gear: Array = []
## Weitere Truppen je Spieler: Art → MultiMesh (Bogenschütze, Speerträger, Späher).
var _troops: Array = []
## Takt, Tätigkeit und Überblendung je Figur.
var _fig := {}
## Antippen fühlt sich an (Mattis 26.12.2026): Ein angetipptes Gebäude oder eine Figur federt kurz (1 → 1+POKE_SCALE → 1
## in POKE_TIME Sekunden), die Figur nickt und wendet sich halb zur Kamera, ein heller Ring läuft am Boden aus. Nur
## Ansicht, ohne Einfluss auf das Spiel. Richtwerte zum Nachjustieren.
const POKE_TIME := 0.14
const POKE_SCALE := 0.08
const POKE_NOD := 0.22
const PING_TIME := 0.35
const PING_COLOR := Color(1.0, 0.93, 0.74, 0.85)
var _poke_b := {}
var _poke_f := {}
## Treffer: Zucken, Splitter, Leisten (d_treffer.gd); Figuren mit einer Leiste: Nummer -> true.
const Treffer = preload("res://scripts/dorf/d_treffer.gd")
var treffer: Treffer
var _hit_figs := {}
var _hit_walls := {}
var _pings: Array = []
var _banners: Array = []
## Gezeigte Abbau-Stufe je Quelle (BiProps.VOLL / HALB / LEER).
var _stage := {}
var _shaken := {}
var _sheep: Array = []
## Art → MultiMesh; je Vogel eine Bahn {kind, k, …}.
var _birds := {}
var _bird_paths: Array = []
var _puff_mat: StandardMaterial3D
var _puff_mesh: SphereMesh
## Kaminrauch aller Häuser in einem Zeichenaufruf (d_rauch.gd); neu gesammelt nur nach einer Änderung.
const Rauch = preload("res://scripts/dorf/d_rauch.gd")
var _smoke: Rauch
var _smoke_dirty := false
## Tätigkeit je Insulaner im letzten Bild (für Tests und Bilder): id -> Zahl aus DMesh.MODE_*.
var modes := {}
var camera: Camera3D
var sun: DirectionalLight3D
## Kamera: Blickpunkt am Boden, Drehung, Neigung (Grad über dem Boden), Abstand.
## Das Ziel liegt im Kameramodell (kam); das Bild folgt ihm weich.
var kam := DKamera.new()
## Blicke auf die Welt: je Blick {"kam": Kameramodell, "camera": Camera3D}. Blick 0 ist kam/camera; am geteilten
## Bildschirm kommt je weiterer Mensch einer dazu (add_view).
var views: Array = []
## Zeiger je Blick: goldener Ring am Ziel und Grundriss beim Bauen ({"marker", "ghost", "mesh", "ring", "mat"}).
var _cursors: Array = []
## Augenblick einer Arbeitsbewegung (Name aus FigPosen.ereignisse: Schlag, Schnitt, Ablegen, Tritt …), dazu was
## abgebaut wird ("holz", "stein", "lehm", "getreide", "wolle"; am Bau "bau") und wo. Für den Ton-Bus (melde_figur).
signal figur(augenblick: String, art: String, daten: Dictionary)
const ART_DER_QUELLE := {"tree": "holz", "rock": "stein", "clay": "lehm", "grain": "getreide", "schaf": "wolle"}
var cam_at: Vector2:
	get:
		return kam.at
	set(v):
		kam.at = v
var cam_yaw: float:
	get:
		return kam.yaw
	set(v):
		kam.yaw = v
var cam_pitch: float:
	get:
		return kam.pitch
	set(v):
		kam.pitch = v
var cam_dist: float:
	get:
		return kam.dist
	set(v):
		kam.dist = v

var _colors: Array = []
var _bodies: Array = []
var _loads: Array = []
## Je Art der Quelle: {"mm": MultiMesh, "ids": [Knoten-Nummer je Instanz]}; Bäume in zwei Formen.
var _node_mm := {}
## MultiMesh einer Quellen-Stufe oder Kulissen-Art -> {Nummer des Teils: sein Platz darin}. Belegt sind immer die vordersten Plätze, nur sie werden
## gezeichnet: Abgebautes und Unentdecktes kostet keine Dreiecke. Ist keiner belegt (etwa der Stumpf einer
## Art, von der noch kein Baum gefällt ist), ruht die ganze Gruppe: kein Zeichenaufruf, keine Dreiecke.
var _node_used := {}
## MultiMesh -> [Nummer, Lage] je belegtem Platz (Gegenrichtung zu _node_used). Die Lage steht hier,
## weil Zurücklesen aus dem MultiMesh auf die Grafikkarte warten kann.
var _node_row := {}
## Quelle -> ihre Gruppe in _node_mm.
var _node_slot := {}
var _built := {}
var _prev := {}
## Räuberlager in der Ansicht: je Lager Zelte, Ruine, Flamme; die Räuber als eine Figurengruppe.
var _camp_vis := {}
## Anführer je Volk (Helden-Bibliothek), je Volk eine Figurengruppe mit höchstens einem Platz.
var _heroes: Array = []
## Nebel als Wolkendecke über unerkundetem Land. fog_for: die Menschen an diesem Bildschirm (zu zweit: was einer
## gesehen hat, ist für beide offen).
var fog_for: Array = [0]
var _fog_img: Image
var _fog_tex: ImageTexture
var _fog_mat: ShaderMaterial
var _fog_seen := []
var _bandits: MultiMesh
var _party_prev := {}
var _bandit_yaw := {}
var _bandit_fig := {}
var _face := {}
var _clock := 0.0
var _marker: MeshInstance3D
var _ghost: Node3D
var _ghost_mesh: MeshInstance3D
var _ghost_ring: MeshInstance3D
var _ghost_mat: StandardMaterial3D
## Zeichenreihenfolge des Bau-Geists unter den durchscheinenden Dingen: nach dem Nebel (0), damit er nie verdeckt wird.
const GHOST_PRIORITY := 10
var _plain: StandardMaterial3D
var _falling: Array = []


func build(g: DGame) -> void:
	game = g
	_plain = StandardMaterial3D.new()
	_plain.vertex_color_use_as_albedo = true
	_plain.vertex_color_is_srgb = true
	_plain.roughness = 1.0
	_plain.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for pl in game.players:
		_colors.append(Color(str(KtArt.PEOPLE.get(str(pl.people), {}).get("color", "#c9a45c"))))
	_build_environment()
	_build_ground()
	_build_nodes()
	_veil_new = []
	_build_far_forest()
	_build_deco()
	_veil_collect()
	_build_ponds()
	_build_animals()
	_build_birds()
	_build_people()
	_build_camps()
	treffer = Treffer.new()
	treffer.name = "Treffer"  # i18n: aus
	add_child(treffer)
	_build_fog()
	_build_marker()
	_prewarm_shaders()
	camera = _new_camera()
	views = [{"kam": kam, "camera": camera}]
	wetter.kamera = camera
	cam_at = game.players[0].start
	_place_camera(true)
	sync()
	# Weicher Boden, Kontaktschatten, Vignette (look.gd).
	look = Look.setup(self)


func _new_camera() -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = DKamera.FOV
	cam.near = 0.3
	cam.far = 600.0
	add_child(cam)
	return cam


## Neuer Blick (geteilter Bildschirm) mit eigenem Kameramodell, Blick auf at. Gibt seine Nummer.
func add_view(at: Vector2) -> int:
	var k := DKamera.new()
	k.at = at
	k.yaw = kam.yaw
	views.append({"kam": k, "camera": _new_camera()})
	_place_camera(true)
	return views.size() - 1


func view_kam(v := 0) -> DKamera:
	return views[clampi(v, 0, views.size() - 1)].kam if not views.is_empty() else kam


func view_camera(v := 0) -> Camera3D:
	return views[clampi(v, 0, views.size() - 1)].camera if not views.is_empty() else camera


# --- Licht und Himmel -------------------------------------------------------------

## Himmel, Licht, Wolken, Regen und Wind kommen aus der Wetter-Bibliothek (scripts/aufbau/inhalt/wetter): Sie ist die
## eine Lichtstimmung der Szene und führt den Wind der Bäume und des Korns.
func _build_environment() -> void:
	wetter = Wetter.new()
	wetter.name = "Wetter"  # i18n: aus
	add_child(wetter)
	wetter.tageslaenge = 0.0
	wetter.setze_zeit(hour)
	wetter.melde_windmaterial(BiMesh.material())
	wetter.melde_windmaterial(water_material())
	wetter.melde_windmaterial(sea_material())
	wetter.sofort()


## Die Uhr läuft nur in der Ansicht: der Tag gemächlich, die Nacht zügig (sie wird nie schwarz). Dazu wechselt das
## Wetter in fester Folge.
func _weather(_delta: float) -> void:
	wetter.setze_zeit(hour)
	wetter.blitz_hell = 0.0 if reduced else 1.0
	wetter.setze_wind(0.0 if reduced else 1.0)
	var w: Array = game.weather_now()
	if int(w[3]) != _weather_at:
		_weather_at = int(w[3])
		wetter.setze(str(w[0]), float(w[1]), 14.0)


## Für den Spielstand (Blick): Uhrzeit und Wetter gehen dort weiter.
func weather_state() -> Dictionary:
	var w: Array = game.weather_now()
	return {"hour": hour, "at": int(w[3]), "left": float(w[2]), "wetter": wetter.stand()}


func weather_load(d: Dictionary) -> void:
	hour = clampf(float(d.get("hour", hour)), 0.0, 23.99)
	if d.has("at"):
		game.set_weather(maxi(0, int(d.get("at", 0))), maxf(0.0, float(d.get("left", 0.0))))
	_weather_at = int(game.weather_now()[3])
	if d.get("wetter") is Dictionary:
		wetter.lade(d.wetter)
	wetter.setze_zeit(hour)
	wetter.sofort()


# --- Gelände ----------------------------------------------------------------------

func _jitter(i: int, j: int, k: int) -> float:
	var v := (i * 73856093 + j * 19349663 + k * 83492791) & 0xFFFF
	return float(v) / 65535.0


func _ground_color(x: float, z: float, i: int, j: int, k: int) -> Color:
	var at := Vector2(x, z)
	# Leicht versetzt abtasten: Die Grenzen der Landschaften fransen aus, statt einer Linie zu folgen.
	var jx := (_jitter(i, j, k + 7) - 0.5) * game.cell * 1.3
	var jz := (_jitter(j, i, k + 3) - 0.5) * game.cell * 1.3
	var biome := game.biome_at(x + jx, z + jz)
	# Grundton und Fleck (Zweitmerkmal) je Landschaft aus der Biom-Bibliothek.
	var pal: Array = BiFarben.palette(biome)
	var tones: Array = [pal[0], pal[3]]
	var fleck := game._noise(x * 0.16 + 11.0, z * 0.16 + 5.0)
	var col: Color = (tones[0] as Color).lerp(tones[1], smoothstep(0.5, 0.72, fleck) if biome != "heide" else smoothstep(0.5, 0.6, game._noise(x * 0.3 + 3.0, z * 0.3 + 9.0)) * 0.8)
	if game._coast > 0.0:
		# Küste: heller Strand, darunter sandiger Grund (kein Waldhang am Rand).
		var shore := game.shore(x, z)
		col = col.lerp(SAND, 1.0 - smoothstep(3.0, 8.0 + 2.5 * _jitter(i, j, k + 19), shore))
		col = col.lerp(SEA_FLOOR, 1.0 - smoothstep(-6.0, 0.0, shore))
	else:
		col = col.lerp(HILL, smoothstep(game.play_r * 0.92, game.play_r + 14.0, at.length()))
	var near := 1e9
	for pl in game.players:
		near = minf(near, at.distance_to(pl.start))
	col = col.lerp(PATH, (1.0 - smoothstep(2.0, 6.5, near)) * 0.75)
	var f := 0.94 + 0.12 * _jitter(i, j, k)
	return Color(col.r * f, col.g * f, col.b * f)


func _build_ground() -> void:
	var n := game.grid_n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for j in n - 1:
		for i in n - 1:
			var x0 := -game.half + i * game.cell
			var z0 := -game.half + j * game.cell
			var x1 := x0 + game.cell
			var z1 := z0 + game.cell
			var p00 := Vector3(x0, game.grid_height(i, j), z0)
			var p10 := Vector3(x1, game.grid_height(i + 1, j), z0)
			var p01 := Vector3(x0, game.grid_height(i, j + 1), z1)
			var p11 := Vector3(x1, game.grid_height(i + 1, j + 1), z1)
			st.set_color(_ground_color(x0 + game.cell * 0.33, z0 + game.cell * 0.33, i, j, 0))
			for v in [p00, p10, p01]:
				st.add_vertex(v)
			st.set_color(_ground_color(x0 + game.cell * 0.67, z0 + game.cell * 0.67, i, j, 1))
			for v in [p10, p11, p01]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"  # i18n: aus
	mi.mesh = st.commit()
	mi.material_override = _plain
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Nässe, Schnee und Jahreszeit legt das Wetter als Decke über das Land.
	wetter.belege(mi)


func ground(x: float, z: float) -> float:
	return game.height(x, z)


func _mm(mesh: Mesh, count: int, colors := false, custom := false, mat: Material = null) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = maxi(count, 1)
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat if mat != null else _plain
	node.custom_aabb = AABB(Vector3(-game.half, -4, -game.half), Vector3(game.half * 2.0, 40, game.half * 2.0))
	add_child(node)
	mm.set_meta("node", node)
	if _veil_new != null:
		_veil_new.append(mm)
	if mat == BiMesh.material():
		wetter.belege(node, true)
	return mm


func _node_xf(nd: Dictionary, scale := 1.0) -> Transform3D:
	var v := int(nd["var"])
	var s := scale
	if str(nd.kind) == "tree":
		s = (0.9 + 0.35 * float(v % 97) / 96.0) * scale
	var basis := Basis.from_euler(Vector3(0, float(v % 628) * 0.01, 0)).scaled(Vector3(s, s * (0.92 + 0.2 * float(v % 13) / 12.0), s))
	if str(nd.kind) == "clay":
		return _am_hang(Vector2(nd.x, nd.z), basis)
	# Felsen sitzen auf dem tiefsten Punkt ihres Platzes, damit am Hang nichts schwebt.
	var y := ground(nd.x, nd.z)
	if str(nd.kind) == "rock":
		var r := float(game.cfg.nodes[nd.kind].radius) * 0.7 * s
		for o in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
			y = minf(y, ground(nd.x + o.x, nd.z + o.y))
	return Transform3D(basis, Vector3(nd.x, y - 0.05, nd.z))


## Flache, breite Quellen (Lehmgrube) liegen schräg im Hang: Stünden sie waagerecht, stieße bergauf das Gelände
## durch den Grubenboden. Die Neigung kommt aus HANG_PROBEN Punkten am Rand der Grube; angehoben wird nur so weit,
## dass der Boden auch auf einer Kuppe über dem Gelände bleibt.
func _am_hang(at: Vector2, basis: Basis) -> Transform3D:
	var rand := BiProps.GRUBE_RADIUS * basis.x.length()
	var steigung := Vector2.ZERO
	for k in HANG_PROBEN:
		var o := Vector2.from_angle(k * TAU / HANG_PROBEN) * rand
		steigung += o * ground(at.x + o.x, at.y + o.y)
	steigung *= 2.0 / (HANG_PROBEN * rand * rand)
	var y := ground(at.x, at.y)
	for k in HANG_PROBEN * 2:
		var o := Vector2.from_angle(k * TAU / HANG_PROBEN) * rand * (0.5 if k < HANG_PROBEN else 1.0)
		y = maxf(y, ground(at.x + o.x, at.y + o.y) - steigung.dot(o))
	var hoch := Vector3(-steigung.x, 1.0, -steigung.y).normalized()
	return Transform3D(Basis(Quaternion(Vector3.UP, hoch)) * basis, Vector3(at.x, y, at.y))


## Variante der Quelle in der Biom-Bibliothek.
func node_variant(nd: Dictionary) -> int:
	var v := int(nd["var"])
	if str(nd.kind) == "tree":
		var x := float(nd.x)
		var z := float(nd.z)
		var t: int
		if game.in_pond(x, z, WILLOW_POND) and v % 2 == 0:
			t = 9
		else:
			var mix: Array = TREES_BY_BIOME.get(game.biome_at(x, z), TREE_MIX)
			t = int(mix[v % mix.size()])
		if _tree_low:
			t = int(TREES_LOW.get(t, t))
		return t
	return v % BiProps.varianten(str(nd.kind))


## Abbau-Stufe einer Quelle: voll, halb (ab der Hälfte: Baum liegt, Fels angebrochen, Korn halb gemäht), leer.
func node_stage(nd: Dictionary) -> int:
	var left := int(nd.left)
	if left <= 0:
		return BiProps.LEER
	return BiProps.HALB if left * 2 <= int(game.cfg.nodes[nd.kind].amount) else BiProps.VOLL


const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -50, 0))


## Je Art, Variante und Stufe ein MultiMesh mit Platz für alle Quellen der Gruppe; jede Quelle steht in höchstens
## einer Stufe.
func _build_nodes() -> void:
	var lists := {}
	for nd in game.nodes:
		var key := "%s|%d" % [nd.kind, node_variant(nd)]
		if not lists.has(key):
			lists[key] = []
		_node_slot[int(nd.id)] = key
		lists[key].append(int(nd.id))
		if str(nd.kind) == "schaf":
			_sheep.append(int(nd.id))
	for key in lists:
		var parts: PackedStringArray = str(key).split("|")
		var count: int = (lists[key] as Array).size()
		var stages: Array = []
		for stage in BiProps.STUFEN:
			var mm := _mm(BiProps.mesh(parts[0], stage, int(parts[1])), count, false, false, BiMesh.material())
			_dense_init(mm)
			stages.append(mm)
		_node_mm[key] = stages
	_refresh_nodes()


func _node_set(id: int, stage: int, xf: Transform3D) -> void:
	_dense_set(_node_mm[_node_slot[id]][stage], id, xf)


## Richtet ein MultiMesh für _dense_set ein: noch leer, also ruhend.
func _dense_init(mm: MultiMesh) -> void:
	mm.visible_instance_count = 0
	_node_used[mm] = {}
	_node_row[mm] = []
	_node_rest(mm, true)


## Stellt ein Teil (Quelle oder Kulisse, id ist seine Nummer) an seine Lage oder nimmt es mit HIDDEN heraus. Die
## belegten Plätze bleiben dabei lückenlos vorn.
func _dense_set(mm: MultiMesh, id: int, xf: Transform3D) -> void:
	var used: Dictionary = _node_used[mm]
	var row: Array = _node_row[mm]
	if xf != HIDDEN:
		if not used.has(id):
			used[id] = row.size()
			row.append([id, xf])
			mm.visible_instance_count = row.size()
			if row.size() == 1:
				_node_rest(mm, false)
		row[used[id]][1] = xf
		mm.set_instance_transform(used[id], xf)
	elif used.has(id):
		# Die Lücke füllt das Teil vom letzten Platz.
		var k: int = used[id]
		var last: Array = row.pop_back()
		if k < row.size():
			mm.set_instance_transform(k, last[1])
			row[k] = last
			used[last[0]] = k
		used.erase(id)
		mm.visible_instance_count = row.size()
		if row.is_empty():
			_node_rest(mm, true)


## Eine leere Gruppe ruht. Das Zeichen „ruht“ sagt dem Look-Modul, dass sich am Bestand der Welt nichts geändert hat
## (sonst zeichnete es alle Kontaktschatten neu, sobald der erste Baum einer Art fällt).
func _node_rest(mm: MultiMesh, rest: bool) -> void:
	var node: MultiMeshInstance3D = mm.get_meta("node")
	node.visible = not rest
	if rest:
		node.set_meta(&"ruht", true)
	else:
		node.remove_meta(&"ruht")


## Zeigt die Quelle in ihrer Stufe (und nur dort).
func _show_stage(nd: Dictionary, stage: int) -> void:
	var id := int(nd.id)
	_stage[id] = stage
	# Ein Schaf mit Wolle lebt in der Tier-Bibliothek; nur geschoren zeigt es die Biom-Bibliothek.
	var alive := str(nd.kind) == "schaf" and stage != BiProps.LEER
	var veiled := _node_veiled.has(id)
	for k in BiProps.STUFEN:
		_node_set(id, k, _node_xf(nd) if k == stage and not alive and not veiled else HIDDEN)
	if str(nd.kind) == "schaf":
		_sheep_look(nd)


func sheep_key(nd: Dictionary) -> String:
	return str(SHEEP_KEYS[int(nd["var"]) % SHEEP_KEYS.size()])


## Bringt das lebende Schaf einer Quelle auf ihren Stand: mit Wolle da, geschoren fort.
func _sheep_look(nd: Dictionary) -> void:
	if leben == null:
		return
	var id := int(nd.id)
	var want := int(_stage.get(id, BiProps.VOLL)) != BiProps.LEER
	if want and not _sheep_life.has(id):
		var xf := _node_xf(nd)
		var lid: int = leben.tier(sheep_key(nd), xf.origin, 1.2)
		leben.setze(lid, xf.origin, (int(nd["var"]) % 628) * 0.01)
		_sheep_life[id] = lid
	elif not want and _sheep_life.has(id):
		leben.entferne(int(_sheep_life[id]))
		_sheep_life.erase(id)
		_sheep_held.erase(id)


## Alle Quellen auf den Stand des Regelkerns bringen (Start, Laden, nach Ereignissen).
func _refresh_nodes() -> void:
	for nd in game.nodes:
		var stage := node_stage(nd)
		if int(_stage.get(int(nd.id), -1)) != stage and not _is_falling(int(nd.id)):
			_show_stage(nd, stage)


## Die Quelle hat eine Stufe gewechselt, während an ihr gearbeitet wird: Der Baum fällt, sonst staubt es kurz.
func _restage(nd: Dictionary) -> void:
	var id := int(nd.id)
	var stage := node_stage(nd)
	if int(_stage.get(id, -1)) == stage or _is_falling(id):
		return
	var at := Vector3(nd.x, ground(nd.x, nd.z) + 0.4, nd.z)
	if str(nd.kind) == "tree" and int(_stage.get(id, -1)) == BiProps.VOLL and not reduced:
		_falling.append({"id": id, "t": 0.0})
		return
	_show_stage(nd, stage)
	match str(nd.kind):
		"rock":
			puff(at, Color("#b5b2aa"), 7)
		"clay":
			puff(at, Color("#c58a70"), 6)
		"tree":
			puff(at, Color("#c9b48a"), 6)


func _is_falling(id: int) -> bool:
	for f in _falling:
		if int(f.id) == id:
			return true
	return false


## Für den Bildschirm (Ereignis „gone“): Die Stufe folgt dem Regelkern.
func fell(id: int) -> void:
	if _node_slot.has(id):
		_restage(game.nodes[id])
		# Ein fallender Baum scheucht das Wild auf.
		leben.scheuche(Vector3(game.nodes[id].x, 0.0, game.nodes[id].z), 10.0)


## Ein gefällter Baum kippt um; danach liegt der Stamm am Stumpf (oder nur noch der Stumpf).
func _fall_tick(delta: float) -> void:
	for k in range(_falling.size() - 1, -1, -1):
		var f: Dictionary = _falling[k]
		f.t = float(f.t) + delta
		var nd: Dictionary = game.nodes[int(f.id)]
		var t := float(f.t)
		if t >= 1.15:
			_falling.remove_at(k)
			_show_stage(nd, node_stage(nd))
			puff(Vector3(nd.x, ground(nd.x, nd.z) + 0.4, nd.z), Color("#c9b48a"), 10)
			continue
		var xf := _node_xf(nd)
		var tip := minf(1.0, t / 1.0)
		# Der Stamm der Bibliothek liegt längs +X: dorthin fällt der Baum.
		var lean := Basis(xf.basis.z.normalized(), -tip * tip * 1.5)
		xf.basis = lean * xf.basis
		_node_set(int(f.id), BiProps.VOLL, xf)


## Wald jenseits der Lichtung (nur Kulisse): dichte Tannen auf den Höhen bis zum Horizont.
func _build_far_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = game.seed_value + 77
	var spots: Array = []
	var tries := 0
	while spots.size() < 2200 and tries < 12000:
		tries += 1
		var r := lerpf(game.play_r + 2.5, game.half - 1.0, sqrt(rng.randf()))
		var at := Vector2.from_angle(rng.randf() * TAU) * r
		if absf(at.x) < game.half - 1.0 and absf(at.y) < game.half - 1.0 and not game.at_sea(at.x, at.y, -1.0):
			spots.append(at)
	# Schlichte Fernform (gleicher Umriss, etwa ein Drittel der Flächen): 2200 Tannen mit 167.200 statt 457.600 Dreiecken.
	var mm := _mm(BiProps.fern("tree", 0), spots.size(), false, false, BiMesh.material())
	mm.visible_instance_count = spots.size()
	for k in spots.size():
		var at: Vector2 = spots[k]
		var far :=smoothstep(game.play_r, game.half, at.length())
		var s := 1.0 + far * 0.9 + rng.randf() * 0.45
		_put(mm, k, Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s, s * 1.1, s)),
			Vector3(at.x, ground(at.x, at.y) - 0.1, at.y)))


## Bewuchs je Landschaft (nur Ansicht) aus der Biom-Bibliothek: Steine im Felsland, Büsche am Lehm, Gras in der
## Kornaue, Heidekraut auf der Heide, Blumen auf der Wiese, Farn im Wald.
func _build_deco() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = game.seed_value + 311
	var kinds := {"fels": "stein", "lehm": "busch", "korn": "gras", "heide": "heidekraut", "wiese": "blume", "wald": "farn"}
	var chance := {"fels": 0.3, "lehm": 0.02, "korn": 0.9, "heide": 0.11, "wiese": 0.12, "wald": 0.07}
	var lists := {}
	for k in int(9000.0 * pow(game.play_r / 75.0, 2.0)):
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * game.play_r
		var biome := game.biome_at(at.x, at.y)
		if rng.randf() > float(chance[biome]):
			continue
		if game.in_pond(at.x, at.y, 0.2) or game.in_camp(at.x, at.y, 0.3):
			continue
		var blocked := false
		for pl in game.players:
			if at.distance_to(pl.start) < 5.5:
				blocked = true
		if blocked:
			continue
		var kind := str(kinds[biome])
		var key := "%s|%d" % [kind, rng.randi() % BiProps.varianten(kind)]
		if not lists.has(key):
			lists[key] = []
		lists[key].append(Vector3(at.x, at.y, 0.0))
	_seam_spots(lists)
	_rare_spots(lists)
	_pond_reeds(lists)
	# Ein MultiMesh je Art und Variante, für Bodendecker, Saum und seltenes Beiwerk zusammen. Bodendecker werfen keinen
	# Schatten; Höheres (Jungbaum, Totholz, Stumpf, Findling) schon.
	for key in lists:
		var parts: PackedStringArray = str(key).split("|")
		var spots: Array = lists[key]
		var tall := parts[0] in DECO_TALL
		var mm := _mm(BiProps.mesh(parts[0], BiProps.VOLL, int(parts[1])), spots.size(), false, false, BiMesh.material())
		mm.visible_instance_count = spots.size()
		if not tall:
			(mm.get_meta("node") as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in spots.size():
			var e: Vector3 = spots[k]
			var at := Vector2(e.x, e.y)
			var sc := e.z if e.z > 0.0 else 0.8 + rng.randf() * 0.5
			_put(mm, k, Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(sc, sc, sc)),
				Vector3(at.x, ground(at.x, at.y) - (0.05 if tall else 0.03), at.y)))
	_biome_cells = PackedByteArray()
	_build_biome_props()


## Saum zwischen zwei Landschaften (BiSaum, Mattis 26.12.2026: harte Kanten auflösen): Nahe der Grenze greifen die
## Bodendecker beider Seiten ineinander, Farn läuft aus dem Wald in die Wiese, Geröll vom Fels ins Gras, am Korn steht
## der Feldrain. Die Teile kommen in dieselben MultiMeshes wie der übrige Bewuchs (keine zusätzlichen Zeichenaufrufe
## je Grenze). SEAM_W: halbe Breite des Saums (m), SEAM_TRIES: Versuche je m² Spielfeld (Stufe low: die Hälfte).
const SEAM_W := 3.0
const SEAM_TRIES := 0.3


func _seam_spots(lists: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = game.seed_value + 331
	var tries := int(PI * game.play_r * game.play_r * SEAM_TRIES * (0.5 if _tree_low else 1.0))
	for k in tries:
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * game.play_r
		if game.in_pond(at.x, at.y, 0.3) or game.in_camp(at.x, at.y, 0.5) or _near_any_start(at, 5.5):
			continue
		var a := _biome_fast(at)
		var b := ""
		var dir := Vector2.ZERO
		for j in 8:
			var o := Vector2.from_angle(TAU * j / 8.0)
			var other := _biome_fast(at + o * SEAM_W)
			if other != a:
				b = other
				dir = o
				break
		if b == "":
			continue
		# Abstand zur Grenze entlang dieser Richtung, in Vierteln der Saumbreite.
		var d := SEAM_W
		for step in range(1, 4):
			var q := at + dir * SEAM_W * step / 4.0
			if _biome_fast(q) != a:
				d = SEAM_W * step / 4.0
				break
		var w := BiSaum.wahl(a, b, -d / SEAM_W, rng)
		if w.is_empty() or BiProps.varianten(str(w[0])) <= 0:
			continue
		var key := "%s|%d" % [str(w[0]), posmod(int(w[1]), BiProps.varianten(str(w[0])))]
		if not lists.has(key):
			lists[key] = []
		lists[key].append(Vector3(at.x, at.y, maxf(float(w[2]), 0.05)))


## Landschaft aus einem Raster (BIOME_CELL m), einmal beim Aufbau gefüllt: Saum und Beiwerk fragen zehntausendfach,
## game.biome_at rechnet jedes Mal alle Flächen mit Rauschen durch. Nur für die Ansicht beim Aufbau.
const BIOME_CELL := 2.0
const BIOME_NAMES := ["wald", "wiese", "fels", "lehm", "korn", "heide"]
var _biome_cells := PackedByteArray()
var _biome_n := 0


func _biome_fast(at: Vector2) -> String:
	if _biome_cells.is_empty():
		_biome_n = int(ceil(game.play_r * 2.0 / BIOME_CELL)) + 1
		_biome_cells.resize(_biome_n * _biome_n)
		for i in _biome_n:
			for j in _biome_n:
				var q := Vector2(-game.play_r + (i + 0.5) * BIOME_CELL, -game.play_r + (j + 0.5) * BIOME_CELL)
				_biome_cells[i * _biome_n + j] = maxi(0, BIOME_NAMES.find(game.biome_at(q.x, q.y)))
	var i := clampi(int((at.x + game.play_r) / BIOME_CELL), 0, _biome_n - 1)
	var j := clampi(int((at.y + game.play_r) / BIOME_CELL), 0, _biome_n - 1)
	return str(BIOME_NAMES[_biome_cells[i * _biome_n + j]])


func _near_any_start(at: Vector2, r: float) -> bool:
	for pl in game.players:
		if at.distance_to(pl.start) < r:
			return true
	return false


## Beiwerk je Landschaft aus der Dekor-Bibliothek (Dekor.fuer_biom; nur Ansicht, fester Zufall aus dem Startwert):
## Bienenstand, Schubkarre und Bank auf der Wiese, Hackklotz und Laubhaufen im Wald, Steinmann und Lesesteine in Fels
## und Lehm, Kürbisbeet und Vogelscheuche in der Kornaue, Futterraufe und Bienenstand auf der Heide. Abseits der
## Dorfplätze und Quellen; was ein Gebäude überdeckt, verschwindet.
var props: Array = []
var _props_key := -1


func _build_biome_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = game.seed_value + 517
	var spots: Array = []
	for pt in game.patches:
		if Dekor.fuer_biom(str(pt.kind)).is_empty():
			continue
		for k in 2 + int(float(pt.r) / 8.0):
			spots.append(Vector2(pt.x, pt.z) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(pt.r) * 0.75)
	# Im Wald rund um die Lichtung.
	for k in 120:
		spots.append(Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(game.play_r * 0.3, game.play_r * 0.95))
	for at in spots:
		var list := Dekor.fuer_biom(game.biome_at(at.x, at.y))
		var typ := str(list[rng.randi() % list.size()]) if not list.is_empty() else ""
		var yaw := rng.randf() * TAU
		if typ == "" or not _prop_free(at, Dekor.radius(typ)):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = Dekor.dekor_mesh(typ)
		mi.material_override = Dekor.material()
		mi.transform = Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), Vector3(at.x, ground(at.x, at.y) - 0.02, at.y))
		add_child(mi)
		props.append({"node": mi, "at": at, "r": Dekor.radius(typ), "typ": typ})


func _prop_free(at: Vector2, r: float) -> bool:
	if game.in_pond(at.x, at.y, r + 0.5) or game.in_camp(at.x, at.y, r + 1.5) or at.length() > game.play_r - 2.0:
		return false
	for pl in game.players:
		if at.distance_to(pl.start) < 14.0:
			return false
	# Im Wald nur in einer kleinen Lücke, sonst verdecken die Kronen das Teil.
	var clear := 2.6 if game.biome_at(at.x, at.y) == "wald" else r + 1.4
	for nd in game.nodes:
		if at.distance_to(Vector2(nd.x, nd.z)) < maxf(clear, r + 1.4):
			return false
	for p in props:
		if at.distance_to(p.at) < r + float(p.r) + 2.0:
			return false
	return true


## Beiwerk unter einem Gebäude (oder seiner Baustelle) blendet aus.
func _sync_props() -> void:
	var key := game.buildings.size() + game.cleared.size() * 104729
	for b in game.buildings:
		key += int(b.id) * 7919
	if key == _props_key:
		return
	_props_key = key
	for p in props:
		# Geräumt (Auswahl-Karte „Räumen“): bleibt weg.
		var free := not game.is_cleared((p.at as Vector2).x, (p.at as Vector2).y)
		for b in game.buildings:
			if (p.at as Vector2).distance_to(Vector2(b.x, b.z)) < float(game.btype(b).radius) + float(p.r) + 0.3:
				free = false
				break
		p.free = free
		(p.node as MeshInstance3D).visible = free and not bool(p.get("veiled", false))


## Seltene Fundstücke je Landschaft (nur Ansicht), mit eigenem Zufall, damit der übrige Bewuchs bleibt, wie er ist:
## Pilze, Totholz und junge Bäume im Wald, Findlinge im Felsland und auf der Heide, mal ein Pilz auf der Wiese.
const RARE := {
	"wald": [["pilz", 0.05], ["totholz", 0.025], ["jungbaum", 0.04], ["moos", 0.03], ["stumpf", 0.012], ["wurzel", 0.006]],
	# Im Felsland sind die großen Brocken immer abbaubare Steine (Quellen); Zier-Findlinge nur auf der Heide. Flaches
	# Geröll (Kern 6) verwechselt man nicht mit einer Quelle.
	"fels": [["geroell", 0.03]],
	"heide": [["findling", 0.008], ["busch", 0.01]],
	"wiese": [["pilz", 0.012], ["blumeninsel", 0.004]],
	"lehm": [["totholz", 0.002], ["scholle", 0.012]],
	"korn": [["rain", 0.002]],
}


## Beiwerk, das Schatten wirft und etwas tiefer sitzt (sonst sind es flache Bodendecker).
const DECO_TALL := ["jungbaum", "totholz", "stumpf", "findling", "wurzel"]


## Schilf am Teichrand (Biom-Bibliothek, Kern 6): Büschel rund um das Wasser in denselben MultiMeshes wie der übrige
## Bewuchs. Ersetzt die zehn Einzelhalme je Teich (je ein Zeichenaufruf).
const POND_REEDS := 14


func _pond_reeds(lists: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = game.seed_value + 317
	var n := BiProps.varianten("schilf")
	if n <= 0:
		return
	for pt in game.patches:
		if str(pt.kind) != "teich":
			continue
		var c := Vector2(pt.x, pt.z)
		var wr := float(pt.r) * DGame.POND_WATER
		for k in POND_REEDS:
			# Nicht rundum gleichmäßig: Büschel mit etwas Streuung im Winkel und im Abstand zum Wasser.
			var a := TAU * (k * 0.618 + 0.13) + rng.randf_range(-0.2, 0.2)
			var at := c + Vector2.from_angle(a) * wr * rng.randf_range(0.92, 1.08)
			if game.in_camp(at.x, at.y, 0.5) or _near_any_start(at, 5.5):
				continue
			var key := "schilf|%d" % (rng.randi() % n)
			if not lists.has(key):
				lists[key] = []
			lists[key].append(Vector3(at.x, at.y, 0.8 + rng.randf() * 0.4))


func _rare_spots(lists: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = game.seed_value + 313
	for k in int(9000.0 * pow(game.play_r / 75.0, 2.0)):
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * game.play_r
		var roll := rng.randf()
		var pick := ""
		for e in RARE.get(_biome_fast(at), []):
			roll -= float(e[1])
			if roll < 0.0:
				pick = str(e[0])
				break
		if pick == "" or game.in_pond(at.x, at.y, 0.8) or game.in_camp(at.x, at.y, 1.0):
			continue
		var blocked := _near_any_start(at, 9.0)
		if not blocked:
			for nd in game.nodes:
				if at.distance_to(Vector2(nd.x, nd.z)) < 1.6:
					blocked = true
					break
		if blocked:
			continue
		var key := "%s|%d" % [pick, rng.randi() % BiProps.varianten(pick)]
		if not lists.has(key):
			lists[key] = []
		lists[key].append(Vector3(at.x, at.y, 0.85 + rng.randf() * 0.35))


# --- Insulaner --------------------------------------------------------------------

const FOG_SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled;
#include "res://scripts/aufbau/inhalt/biome/bi_schleier.gdshaderinc"
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += schleier_woge(wpos.xz);
}
void fragment() {
	vec4 s = schleier(wpos.xz);
	if (s.a < 0.03) {
		discard;
	}
	ALBEDO = s.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = s.a;
}
"""
## Höhe des Nebelnetzes über dem höchsten Boden ringsum (m). Was höher ragt (Baumspitzen), tönt sich im Baum-Shader
## selbst (bi_wind.gdshader); sonst stäche es grell aus dem Schleier.
const FOG_HEIGHT := 7.5


## Wolkendecke: ein Netz über dem ganzen Land, je Ecke ein Stück über dem höchsten Boden ringsum. Wie dicht sie ist,
## sagt ein kleines Bild (ein Bildpunkt je Nebelfeld), weich gefiltert.
func _build_fog() -> void:
	var n := game.fog_n
	BiMesh.schleier_aus()
	if n <= 0:
		return
	_fog_img = Image.create(n, n, false, Image.FORMAT_RG8)
	_fog_img.fill(Color.BLACK)
	_fog_tex = ImageTexture.create_from_image(_fog_img)
	_fog_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = FOG_SHADER
	_fog_mat.shader = sh
	# Zuletzt gezeichnet: Der Nebel schreibt Tiefe; käme er vor dem Wasser dran, verschwänden Teiche und Seen unter
	# einem bloßen Schleier (erkundet, nicht in Sicht) ganz.
	_fog_mat.render_priority = FOG_PRIORITY
	_fog_mat.set_shader_parameter("fog", _fog_tex)
	_fog_mat.set_shader_parameter("origin", -game.half)
	_fog_mat.set_shader_parameter("span", game.fog_n * DGame.FOG_CELL)
	_fog_mat.set_shader_parameter("texel", Vector2.ONE / float(n))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := DGame.FOG_CELL
	var h0 := -game.half
	var top := PackedFloat32Array()
	top.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			var x := h0 + i * c
			var z := h0 + j * c
			var hi := ground(x, z)
			for o in [Vector2(c, 0), Vector2(-c, 0), Vector2(0, c), Vector2(0, -c)]:
				hi = maxf(hi, ground(x + o.x, z + o.y))
			top[j * (n + 1) + i] = hi + FOG_HEIGHT
	var top_img := Image.create_from_data(n + 1, n + 1, false, Image.FORMAT_RF, top.to_byte_array())
	BiMesh.schleier_an(_fog_mat, ImageTexture.create_from_image(top_img), c)
	for j in n:
		for i in n:
			var x0 := h0 + i * c
			var z0 := h0 + j * c
			var a := Vector3(x0, top[j * (n + 1) + i], z0)
			var b := Vector3(x0 + c, top[j * (n + 1) + i + 1], z0)
			var d := Vector3(x0, top[(j + 1) * (n + 1) + i], z0 + c)
			var e := Vector3(x0 + c, top[(j + 1) * (n + 1) + i + 1], z0 + c)
			for v in [a, b, d, b, e, d]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Nebel"  # i18n: aus
	mi.mesh = st.commit()
	mi.material_override = _fog_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_fog_seen = []
	_update_fog()


func _exit_tree() -> void:
	if _fog_tex != null:
		BiMesh.schleier_aus(_fog_tex)


## Nach Wasser und anderem Durchscheinenden (0), vor dem Bau-Geist (GHOST_PRIORITY).
const FOG_PRIORITY := 5
## Nebelfelder im offenen Meer (einmal berechnet).
var _fog_sea := PackedInt32Array()


func _update_fog() -> void:
	if _fog_img == null:
		return
	_fog_mat.set_shader_parameter("zeit", 0.0 if reduced else _clock)
	BiMesh.material().set_shader_parameter("zeit", 0.0 if reduced else _clock)
	_veil_update()
	var revs: Array = []
	for p in fog_for:
		revs.append(int(game.seen_rev[p]) if p >= 0 and p < game.seen_rev.size() else -1)
	# Was in Sicht ist, ändert sich mit jedem Schritt: etwa dreimal je Sekunde neu (nur Anzeige).
	revs.append(game.tick / 3)
	if revs == _fog_seen:
		return
	_fog_seen = revs
	var n := game.fog_n
	var data := PackedByteArray()
	data.resize(n * n * 2)
	for p in fog_for:
		if p < 0 or p >= game.seen.size():
			continue
		var a: PackedByteArray = game.seen[p]
		for k in a.size():
			if a[k] != 0:
				data[k * 2] = 255
		for spot in game.sight_spots(p):
			_mark_sight(data, n, spot[0], float(spot[1]))
	# Offenes Meer (Karten mit Küste) liegt immer klar da: Dort gibt es nichts zu entdecken, nur die Küste selbst bleibt
	# unter den Wolken, bis jemand hinkommt.
	if game._coast > 0.0:
		if _fog_sea.is_empty():
			for j in n:
				for i in n:
					var cx := -game.half + (i + 0.5) * DGame.FOG_CELL
					var cz := -game.half + (j + 0.5) * DGame.FOG_CELL
					if game.at_sea(cx, cz, -DGame.FOG_CELL * 1.5):
						_fog_sea.append(j * n + i)
		for k in _fog_sea:
			data[k * 2] = 255
			data[k * 2 + 1] = 255
	_fog_img.set_data(n, n, false, Image.FORMAT_RG8, data)
	_fog_tex.update(_fog_img)


# --- Kulisse unter dem Nebel -----------------------------------------------------
# Bäume und hoher Bewuchs ragen sonst mit den Spitzen aus dem Nebelnetz (7,5 über dem Boden). Was in nie gesehenem
# Land steht, bleibt deshalb ausgeblendet, bis es erkundet ist (nur Ansicht, für die Menschen an diesem Bildschirm).

## Je Multimesh der Kulisse: {mm, xf (Lagen), cell (Nebelzelle je Stück), wait (noch verborgene Stücke)}.
var _veil: Array = []
## Quellen (Bäume, Felsen …), die gerade im unerkundeten Land verborgen sind.
var _node_veiled := {}
var _veil_seen: Array = []


## Multimeshes, die gerade als Kulisse entstehen (null: keine Sammlung).
var _veil_new = null


## Lagen der Kulisse beim Bau (die Grafik gibt sie ohne Bildschirm nicht zurück).
var _veil_xf := {}


func _put(mm: MultiMesh, k: int, xf: Transform3D) -> void:
	mm.set_instance_transform(k, xf)
	if not _veil_xf.has(mm):
		_veil_xf[mm] = {}
	_veil_xf[mm][k] = xf


## Nimmt die gesammelten Multimeshes der Kulisse auf.
func _veil_collect() -> void:
	var made: Array = _veil_new
	_veil_new = null
	for mm: MultiMesh in made:
		var xfs: Array = []
		var cells := PackedInt32Array()
		var wait := PackedInt32Array()
		var put: Dictionary = _veil_xf.get(mm, {})
		for k in mm.visible_instance_count:
			if not put.has(k):
				xfs.append(Transform3D.IDENTITY)
				cells.append(-1)
				continue
			var xf: Transform3D = put[k]
			var fc := game.fog_cell(xf.origin.x, xf.origin.z)
			xfs.append(xf)
			cells.append(fc.y * game.fog_n + fc.x)
			wait.append(k)
		var cov := PackedByteArray()
		cov.resize(xfs.size())
		if not wait.is_empty():
			_dense_init(mm)
		_veil.append({"mm": mm, "xf": xfs, "cell": cells, "wait": wait, "cov": cov})
	_veil_xf = {}
	_veil_seen = [-2]  # die Kulisse ist noch leer: beim nächsten _veil_update in jedem Fall aufdecken


## Bewuchs und Steine unter Wegen und Häusern verschwinden und kommen zurück, wenn Weg oder Haus weichen. Geprüft wird
## nur rund um das, was sich seit dem letzten Mal geändert hat (neu, weg, verschoben), über einen Zellen-Index je
## Kulissen-Art (vorher jedes Teil gegen jedes Gebäude, ~220 ms je Setzen).
var _cover_prev := {}
const COVER_BIN := 6.0


func _cover_update() -> void:
	var now := {}
	for b in game.buildings:
		now["b%d" % int(b.id)] = [Vector2(b.x, b.z), float(game.btype(b).radius) + 0.3]
	for c in game.paths:
		now["w%d,%d" % [c.x, c.y]] = [game.path_mid(c), PATH_CELL * 0.75]
	var touched: Array = []
	for k in now:
		if not _cover_prev.has(k) or _cover_prev[k] != now[k]:
			touched.append(now[k])
	for k in _cover_prev:
		if not now.has(k):
			touched.append(_cover_prev[k])
	_cover_prev = now
	var fresh := _veil.any(func(e): return not e.has("bins"))
	if touched.is_empty() and not fresh:
		return
	# Gebäude in Zellen, damit jedes Teil nur seine Nachbarn fragt.
	var near := {}
	for b in game.buildings:
		var c := Vector2i(floori(float(b.x) / COVER_BIN), floori(float(b.z) / COVER_BIN))
		if not near.has(c):
			near[c] = []
		(near[c] as Array).append(b)
	for e in _veil:
		# Neue Einträge prüfen alles, was gerade deckt; die übrigen nur, was sich geändert hat.
		var check: Array = touched
		if not e.has("bins"):
			_cover_bins(e)
			check = now.values()
		var mm: MultiMesh = e.mm
		var cov: PackedByteArray = e.cov
		var waiting: Dictionary = e.waiting
		var xfs: Array = e.xf
		var bins: Dictionary = e.bins
		var seen := {}
		for t in check:
			var mid: Vector2 = t[0]
			var r: float = t[1]
			var lo := Vector2i(floori((mid.x - r) / COVER_BIN), floori((mid.y - r) / COVER_BIN))
			var hi := Vector2i(floori((mid.x + r) / COVER_BIN), floori((mid.y + r) / COVER_BIN))
			for j in range(lo.y, hi.y + 1):
				for i in range(lo.x, hi.x + 1):
					for k in bins.get(Vector2i(i, j), PackedInt32Array()):
						if seen.has(k):
							continue
						seen[k] = true
						var o: Vector3 = (xfs[k] as Transform3D).origin
						var cv := 1 if _covered_near(Vector2(o.x, o.z), near) else 0
						if cv != cov[k]:
							cov[k] = cv
							if not waiting.has(k):
								_dense_set(mm, k, HIDDEN if cv != 0 else xfs[k])
		e.cov = cov


## Zellen-Index eines Kulissen-Eintrags (Teile mit Ort; Zelle → Nummern) und die noch verborgenen als Menge.
func _cover_bins(e: Dictionary) -> void:
	var bins := {}
	var xfs: Array = e.xf
	for k in xfs.size():
		if int(e.cell[k]) < 0:
			continue
		var o: Vector3 = (xfs[k] as Transform3D).origin
		var c := Vector2i(floori(o.x / COVER_BIN), floori(o.z / COVER_BIN))
		if not bins.has(c):
			bins[c] = PackedInt32Array()
		var list: PackedInt32Array = bins[c]
		list.append(k)
		bins[c] = list
	e.bins = bins
	var waiting := {}
	for k in (e.wait as PackedInt32Array):
		waiting[k] = true
	e.waiting = waiting


func _covered(at: Vector2) -> bool:
	if game.paths.has(game.path_cell(at.x, at.y)):
		return true
	for b in game.buildings:
		if at.distance_to(Vector2(b.x, b.z)) < float(game.btype(b).radius) + 0.3:
			return true
	return false


## Wie _covered, aber nur mit den Gebäuden der Nachbarzellen (near: Zelle → Gebäude; der größte Halbmesser + 0,3 m
## bleibt unter einer Zelle).
func _covered_near(at: Vector2, near: Dictionary) -> bool:
	if game.paths.has(game.path_cell(at.x, at.y)):
		return true
	var c := Vector2i(floori(at.x / COVER_BIN), floori(at.y / COVER_BIN))
	for j in range(c.y - 1, c.y + 2):
		for i in range(c.x - 1, c.x + 2):
			for b in near.get(Vector2i(i, j), []):
				if at.distance_to(Vector2(b.x, b.z)) < float(game.btype(b).radius) + 0.3:
					return true
	return false


## Ist die Nebelzelle für die Menschen an diesem Bildschirm erkundet?
func _cell_open(cell: int) -> bool:
	if fog_for.is_empty() or game.fog_n <= 0:
		return true
	for p in fog_for:
		if p < 0 or p >= game.seen.size() or (game.seen[p] as PackedByteArray)[cell] != 0:
			return true
	return false


## Blendet Kulisse und Quellen im nie gesehenen Land aus und zeigt sie, sobald es erkundet ist. Erkundetes wird nie
## wieder unerkundet, daher prüft jede Runde nur noch, was noch verborgen ist.
func _veil_update() -> void:
	var revs: Array = []
	for p in fog_for:
		revs.append(int(game.seen_rev[p]) if p >= 0 and p < game.seen_rev.size() else -1)
	if revs == _veil_seen:
		return
	_veil_seen = revs
	if look != null:
		look.bestand += 1
	for e in _veil:
		var mm: MultiMesh = e.mm
		var cells: PackedInt32Array = e.cell
		var still := PackedInt32Array()
		var cov: PackedByteArray = e.cov
		for k in (e.wait as PackedInt32Array):
			if _cell_open(cells[k]):
				_dense_set(mm, k, HIDDEN if cov[k] != 0 else e.xf[k])
			else:
				still.append(k)
		e.wait = still
		if e.has("waiting"):
			var waiting := {}
			for k in still:
				waiting[k] = true
			e.waiting = waiting
	_veil_buildings()
	for pr in props:
		var pc := game.fog_cell((pr.at as Vector2).x, (pr.at as Vector2).y)
		var p_open := _cell_open(pc.y * game.fog_n + pc.x)
		if p_open == bool(pr.get("veiled", false)):
			pr.veiled = not p_open
			(pr.node as MeshInstance3D).visible = p_open and bool(pr.get("free", true))
	for nd in game.nodes:
		var id := int(nd.id)
		if not _stage.has(id):
			continue
		var fc := game.fog_cell(float(nd.x), float(nd.z))
		var open := _cell_open(fc.y * game.fog_n + fc.x)
		if open == _node_veiled.has(id):
			if open:
				_node_veiled.erase(id)
			else:
				_node_veiled[id] = true
			_show_stage(nd, int(_stage[id]))


## Fremde Gebäude im nie gesehenen Land: ganz ausgeblendet, nicht nur vom Nebel bedeckt (Mattis 26.12.2026: Spitzen
## hoher Gebäude ragten über den Nebel). Erkundetes bleibt sichtbar wie Quellen und Kulisse; eigene immer.
func building_open(b: Dictionary) -> bool:
	if fog_for.is_empty() or fog_for.has(int(b.p)):
		return true
	var fc := game.fog_cell(float(b.x), float(b.z))
	return _cell_open(fc.y * game.fog_n + fc.x)


func _veil_buildings() -> void:
	for id in _built:
		var b := game.building(int(id))
		var root = _built[id].get("root")
		if not b.is_empty() and root is Node3D and is_instance_valid(root):
			var open := building_open(b)
			if (root as Node3D).visible != open:
				(root as Node3D).visible = open
				_base_show(id)
				_smoke_dirty = true


func _mark_sight(data: PackedByteArray, n: int, at: Vector2, r: float) -> void:
	var lo := game.fog_cell(at.x - r, at.y - r)
	var hi := game.fog_cell(at.x + r, at.y + r)
	var c := DGame.FOG_CELL
	for j in range(lo.y, hi.y + 1):
		for i in range(lo.x, hi.x + 1):
			var mid := Vector2(-game.half + (i + 0.5) * c, -game.half + (j + 0.5) * c)
			if mid.distance_to(at) <= r + c * 0.5:
				data[(j * n + i) * 2 + 1] = 255


## Sieht das Volk p die Stelle gerade (nicht nur erkundet)? Nur Anzeige.
func in_sight(p: int, x: float, z: float) -> bool:
	for spot in game.sight_spots(p):
		if (spot[0] as Vector2).distance_to(Vector2(x, z)) <= float(spot[1]):
			return true
	return false


## Ist die Stelle für die Menschen an diesem Bildschirm schon erkundet?
func fog_open(x: float, z: float) -> bool:
	for p in fog_for:
		if game.explored(p, x, z):
			return true
	return fog_for.is_empty()


## Räuberlager: Zelte und Feuer je Lager, die Räuber (graue Kapuzen) als eigene Figurengruppe.
func _build_camps() -> void:
	_camp_vis = {}
	if game.camps.is_empty():
		return
	var camp_mesh := DMesh.camp()
	var ruin_mesh := DMesh.camp_ruin()
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color("#f2a04a")
	var flame_mesh := DMesh.cyl(0.0, 0.28, 0.7, 5)
	for c in game.camps:
		var at := Vector3(float(c.x), ground(float(c.x), float(c.z)), float(c.z))
		var tents := MeshInstance3D.new()
		tents.name = "Lager%d" % int(c.id)  # i18n: aus
		tents.mesh = camp_mesh
		tents.material_override = _plain
		tents.position = at
		tents.rotation.y = float(int(c.id)) * 1.3
		add_child(tents)
		var ruin := MeshInstance3D.new()
		ruin.mesh = ruin_mesh
		ruin.material_override = _plain
		ruin.position = at
		ruin.rotation.y = tents.rotation.y
		add_child(ruin)
		var flame := MeshInstance3D.new()
		flame.mesh = flame_mesh
		flame.material_override = flame_mat
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.position = at + Vector3(0, 0.45, 0)
		add_child(flame)
		_camp_vis[int(c.id)] = {"tents": tents, "ruin": ruin, "flame": flame, "smoke": float(int(c.id)) * 0.7}
	var mat := FigRig.material(FigPosen.rig())
	_bandits = _mm(DMesh.bandit(), game.camps.size() * 8, false, true, mat)


func _update_camps(alpha: float, delta: float) -> void:
	if _camp_vis.is_empty():
		return
	var n := 0
	for c in game.camps:
		var id := int(c.id)
		var vis: Dictionary = _camp_vis[id]
		var gone := bool(c.gone)
		(vis.tents as Node3D).visible = not gone
		(vis.ruin as Node3D).visible = gone
		var flame: MeshInstance3D = vis.flame
		flame.visible = not gone
		(vis.tents as Node3D).rotation.z = HIT_WALL_LEAN * treffer.value("l%d" % id)
		if gone:
			continue
		if not reduced:
			var f := 1.0 + 0.18 * sin(_clock * 11.0 + id) + 0.1 * sin(_clock * 17.0 + id * 2.0)
			flame.scale = Vector3(1.0, f, 1.0)
			vis.smoke = float(vis.smoke) - delta
			if float(vis.smoke) <= 0.0:
				vis.smoke = 1.6
				puff(flame.position + Vector3(0, 0.6, 0), Color("#cfc8c0"), 2)
		var centre := Vector3(float(c.x), 0.0, float(c.z))
		var out := int(c.pt) >= 0 or int(c.get("ro", 0)) > 0
		var away := game.party_men(c) if out else 0
		# Wer daheim ist, sitzt im Kreis ums Feuer und schaut hinein.
		for k in int(c.men) - away:
			var a := TAU * k / maxf(1.0, float(int(c.men) - away)) + id
			var pos := centre + Vector3(cos(a), 0.0, sin(a)) * 1.6
			pos.y = ground(pos.x, pos.z)
			n = _put_bandit(n, "%d:%d" % [id, k], pos, atan2(centre.x - pos.x, centre.z - pos.z), int(DMesh.MODE_GUARD), delta)
		if out:
			var now := Vector2(c.px, c.pz)
			var before: Vector2 = _party_prev.get(id, now)
			var at := before.lerp(now, clampf(alpha, 0.0, 1.0))
			var dir := now - before
			var yaw: float = _bandit_yaw.get(id, 0.0)
			if dir.length() > 0.001:
				yaw = atan2(dir.x, dir.y)
			_bandit_yaw[id] = yaw
			var side := Vector2(cos(yaw), -sin(yaw))
			var back := Vector2(-sin(yaw), -cos(yaw))
			var key := "c%d" % id
			var moving := dir.length() > 0.001
			var nr := int(DMesh.MODE_MARCH) if moving else int(DMesh.MODE_GUARD)
			if not moving:
				# Steht der Trupp, schlägt er zu: auf die Mauer vor ihm oder auf den, der ihn stellt.
				var foe: Variant = _party_foe(c, now)
				if foe != null:
					nr = FigPosen.ANGRIFF
					yaw = atan2((foe as Vector2).x - now.x, (foe as Vector2).y - now.y)
					_bandit_yaw[id] = yaw
					side = Vector2(cos(yaw), -sin(yaw))
					back = Vector2(-sin(yaw), -cos(yaw))
			var lean := HIT_LEAN * absf(treffer.value(key))
			if treffer.has_bar(key):
				treffer.place(key, Vector3(at.x, ground(at.x, at.y) + 2.3, at.y))
			for k in away:
				var o := at + side * (0.55 * (k % 2) - 0.28) + back * (0.8 * (k / 2))
				var pos2 := Vector3(o.x, ground(o.x, o.y), o.y)
				n = _put_bandit(n, "%d:t%d" % [id, k], pos2, yaw, nr, delta, lean)
	_bandits.visible_instance_count = n


## Wen der stehende Trupp gerade bekämpft (Ort): die Mauer, die er einschlägt, sonst der nächste Wächter, der ihn stellt.
func _party_foe(c: Dictionary, at: Vector2) -> Variant:
	if c.has("wl"):
		var w := game.building(int(c.wl))
		if not w.is_empty():
			var e := game.wall_ends(str(w.type), float(w.x), float(w.z), int(w.rot))
			return Geometry2D.get_closest_point_to_segment(at, e[0], e[1])
	if not treffer.fresh("c%d" % int(c.id)):
		return null
	var best: Variant = null
	for isl in game._interceptors(c):
		var q := Vector2(isl.x, isl.z)
		if best == null or at.distance_to(q) < at.distance_to(best):
			best = q
	return best


## Neigung beim Zucken einer getroffenen Figur und einer getroffenen Mauer (Bogenmaß).
const HIT_LEAN := 0.34
const HIT_WALL_LEAN := 0.045
const WOOD_CHIP := Color("#a9814f")
const STONE_CHIP := Color("#b9b3a6")


## Räuber schlagen auf eine Mauer (DGame „wall_hit“).
func wall_hit(b: Dictionary, camp_id: int, dmg: int) -> void:
	var id := int(b.id)
	var e: Dictionary = _built.get(id, {})
	if e.is_empty() or not (e.root as Node3D).visible:
		return
	var from := Vector2(float(b.x), float(b.z))
	var c := game.camp(camp_id)
	if not c.is_empty():
		from = Vector2(float(c.px), float(c.pz))
	var ends := game.wall_ends(str(b.type), float(b.x), float(b.z), int(b.rot))
	var q := Geometry2D.get_closest_point_to_segment(from, ends[0], ends[1])
	var out := (from - q).normalized()
	var spot := q + out * game.wall_thick(str(b.type)) * 0.5
	treffer.shake("b%d" % id)
	_hit_walls[id] = true
	treffer.flash(e.body)
	treffer.chips(Vector3(spot.x, ground(spot.x, spot.y) + 1.0, spot.y), Vector3(out.x, 0, out.y), _chip_color(str(b.type)), 9)
	var full := maxf(1.0, float(game.btype(b).get("hp", 1)))
	treffer.bar("b%d" % id, (e.root as Node3D).position + Vector3(0, level_height(b) + 0.45, 0), float(b.hp) / full, float(int(b.hp) + dmg) / full)


func _chip_color(type: String) -> Color:
	return WOOD_CHIP if type.begins_with("palisade") else STONE_CHIP


## Eine Mauer fällt („wall_broken“; der Abschnitt ist im Regelkern schon weg).
func wall_broken(data: Dictionary) -> void:
	var at := Vector2(float(data.x), float(data.z))
	treffer.drop("b%d" % int(data.b))
	if not fog_open(at.x, at.y):
		return
	for e in game.wall_ends(str(data.type), at.x, at.y, int(data.rot)) + [at]:
		var q := at.lerp(e, 0.6)
		treffer.chips(Vector3(q.x, ground(q.x, q.y) + 0.9, q.y), Vector3.UP, _chip_color(str(data.type)), 10)
	puff(Vector3(at.x, ground(at.x, at.y) + 0.5, at.y), Color("#d8c9a6"), 12)


## Räuber stecken einen Treffer ein: der Trupp unterwegs (party) oder das belagerte Lager.
func camp_hit(camp_id: int, party: bool) -> void:
	var c := game.camp(camp_id)
	if c.is_empty() or bool(c.gone):
		return
	var at := Vector2(float(c.px), float(c.pz)) if party else Vector2(float(c.x), float(c.z))
	if not fog_open(at.x, at.y):
		return
	var per := maxf(1.0, float(game.cfg.bandits.hp_per_man))
	var key := ("c%d" if party else "l%d") % camp_id
	var y := ground(at.x, at.y)
	treffer.shake(key)
	treffer.chips(Vector3(at.x, y + 1.0, at.y), Vector3.UP, Color("#e9d3a0"), 6)
	if party:
		treffer.bar(key, Vector3(at.x, y + 2.3, at.y), float(c.php) / (per * maxi(1, game.party_men(c))), 1.0, 1.4)
	else:
		treffer.bar(key, Vector3(at.x, y + 3.1, at.y), float(c.hp) / (per * maxi(1, int(c.men))), 1.0, 2.0)


## Ein Wächter wird getroffen („guard_hit“).
func guard_hit(id: int) -> void:
	var isl := game.islander(id)
	if isl.is_empty() or not fog_open(float(isl.x), float(isl.z)):
		return
	var at := Vector3(float(isl.x), ground(float(isl.x), float(isl.z)), float(isl.z))
	_hit_figs[id] = true
	treffer.shake("f%d" % id)
	treffer.chips(at + Vector3(0, 1.0, 0), Vector3.UP, Color("#e9d3a0"), 4)
	treffer.bar("f%d" % id, at + Vector3(0, 2.1, 0), float(isl.hp) / maxf(1.0, float(game.max_hp(isl))), 1.0, 1.0)


func _treffer_tick(delta: float) -> void:
	treffer.reduced = reduced
	treffer.tick(delta)
	for id in _hit_walls.keys():
		var e: Dictionary = _built.get(id, {})
		var v := treffer.value("b%d" % int(id))
		if not e.is_empty():
			(e.body as MeshInstance3D).rotation.x = HIT_WALL_LEAN * v
		if e.is_empty() or v == 0.0:
			_hit_walls.erase(id)


func _put_bandit(n: int, key: String, pos: Vector3, yaw: float, nr: int, delta: float, lean := 0.0) -> int:
	if n >= _bandits.instance_count:
		return n
	# Ohne Vorgabe-Wörterbuch im Aufruf: get(key, {…}) baute es jedes Bild für jede Figur neu.
	if not _bandit_fig.has(key):
		_bandit_fig[key] = {"takt": fposmod(n * 1.3, TAU), "at": pos}
	var fig: Dictionary = _bandit_fig[key]
	if FigPosen.SCHRITT.has(nr):
		var step := Vector2(pos.x, pos.z).distance_to(Vector2(fig.at.x, fig.at.z))
		fig.takt = fposmod(float(fig.takt) + step / float(FigPosen.SCHRITT[nr]) * TAU, TAU)
	elif not reduced:
		fig.takt = fposmod(float(fig.takt) + float(FigPosen.TEMPO[nr]) * delta, TAU)
	fig.at = pos
	_bandit_fig[key] = fig
	_bandits.set_instance_transform(n, Transform3D(Basis.from_euler(Vector3(-lean, yaw, 0)), pos))
	_bandits.set_instance_custom_data(n, Color(float(fig.takt), nr, fmod(n * 0.37, 1.0), 0.0))
	return n + 1


func _build_people() -> void:
	var mat := FigRig.material(FigPosen.rig())
	for p in game.players.size():
		var shape := str(KtArt.PEOPLE.get(str(game.players[p].people), {}).get("shape", "circle"))
		_bodies.append(_mm(FigNetz.insulaner(_colors[p], shape), MAX_PEOPLE, false, true, mat))
		_gear.append(_mm(FigNetz.waechter(_colors[p], shape), MAX_PEOPLE, false, true, mat))
		var kinds := {}
		for kind in game.troop_kinds():
			if kind != "wache":
				kinds[kind] = _mm(troop_mesh(str(kind), _colors[p], shape), MAX_PEOPLE, false, true, mat)
		_troops.append(kinds)
		var flag := MeshInstance3D.new()
		flag.mesh = DMesh.building("banner", _colors[p])
		flag.material_override = _plain
		flag.visible = false
		add_child(flag)
		_banners.append(flag)
		_heroes.append(_mm(Held.mesh(str(game.players[p].people), _colors[p]), 1, false, true, Held.material()))
	# Die Last sitzt in der Kiepe und folgt der Figur (gleiche Lage, gleiche Werte).
	for r in Res.COUNT:
		_loads.append(_mm(FigNetz.last(r), MAX_PEOPLE, false, true, mat))
	_arrow_mm = _mm(FigTruppen.pfeil(), ARROWS_MAX, false, true, mat)
	_arrow_mm.visible_instance_count = 0


## Figur einer Truppe aus der Figuren-Bibliothek (FigNetz.truppe); eine Art, die es dort nicht gibt, trägt das Wächter-Mesh.
static func troop_mesh(kind: String, col: Color, shape: String) -> Mesh:
	var mesh: Mesh = FigNetz.truppe(kind, col, shape)
	return mesh if mesh != null else FigNetz.waechter(col, shape)


## Tätigkeit einer Truppe (FigTruppen.TAETIGKEIT): Bogenschütze steht locker und schießt, Speerträger hält Wache und
## sticht zu, der Späher sieht sich um und bläst im Kampf das Horn (er greift nicht an). takt wählt die Ruhepose.
static func troop_pose(kind: String, mode: float, fight: bool, takt := 0) -> int:
	var t: Dictionary = FigTruppen.TAETIGKEIT[kind]
	match mode:
		DMesh.MODE_MARCH:
			return int(t.gehen)
		DMesh.MODE_DRILL:
			return int(t.get("ueben", t.sonder))
	if fight:
		return int(t.angriff)
	var ruhe: Array = t.ruhe
	return int(ruhe[posmod(takt, ruhe.size())])


## Wer gerade ein Räuberlager bedrängt: Nummer des Insulaners -> Lagermitte (Ziel für Blick und Pfeil).
func _fighting() -> Dictionary:
	return game.siege_fighters()


## Fliegende Pfeile: {"a": Start, "b": Ziel, "t": Zeit, "d": Flugdauer}.
var _arrows: Array = []
var _arrow_mm: MultiMesh
const ARROWS_MAX := 48


func _shoot(fig_xf: Transform3D, aim: Variant) -> void:
	if _arrow_mm == null or _arrows.size() >= ARROWS_MAX:
		return
	var start := fig_xf * FigTruppen.abflug()
	var ahead := fig_xf.basis.z
	var to := Vector3(start.origin.x + ahead.x * 10.0, 0.0, start.origin.z + ahead.z * 10.0)
	to.y = ground(to.x, to.z) + 0.3
	if aim != null:
		var at := aim as Vector2
		to = Vector3(at.x, ground(at.x, at.y) + 0.6, at.y)
	var dist := start.origin.distance_to(to)
	_arrows.append({"a": start.origin, "b": to, "t": 0.0, "d": clampf(dist / 24.0, 0.15, 1.2)})


## Ein Turm schießt (DGame „tower_shot“): Pfeil von der Turmspitze zum Trupp.
func tower_arrow(b: Dictionary, at: Vector2, camp_id := -1) -> void:
	if _arrow_mm == null or _arrows.size() >= ARROWS_MAX:
		return
	var top := level_height(b)
	var from := Vector3(float(b.x), ground(float(b.x), float(b.z)) + top * 0.85, float(b.z))
	var to := Vector3(at.x, ground(at.x, at.y) + 0.6, at.y)
	_arrows.append({"a": from, "b": to, "t": 0.0, "d": clampf(from.distance_to(to) / 24.0, 0.15, 1.2), "camp": camp_id})


func _update_arrows(delta: float) -> void:
	if _arrow_mm == null:
		return
	var n := 0
	for k in range(_arrows.size() - 1, -1, -1):
		var ar: Dictionary = _arrows[k]
		ar.t = float(ar.t) + delta
		if float(ar.t) >= float(ar.d):
			_arrows.remove_at(k)
			# Der Pfeil eines Turms kommt an: Erst jetzt zuckt der Trupp.
			if int(ar.get("camp", -1)) >= 0:
				camp_hit(int(ar.camp), true)
	for ar in _arrows:
		var s := float(ar.t) / float(ar.d)
		var a: Vector3 = ar.a
		var b: Vector3 = ar.b
		var arc := a.distance_to(b) * 0.12
		var at := a.lerp(b, s) + Vector3(0, arc * 4.0 * s * (1.0 - s), 0)
		var vel := (b - a) + Vector3(0, arc * 4.0 * (1.0 - 2.0 * s), 0)
		_arrow_mm.set_instance_transform(n, Transform3D(Basis.looking_at(-vel.normalized()), at))
		_arrow_mm.set_instance_custom_data(n, Color(0.0, FigPosen.WARTEN, 0.0, 0.0))
		n += 1
	_arrow_mm.visible_instance_count = n


## Tätigkeit eines Insulaners für die Ansicht: jede Arbeit hat ihre eigene Bewegung und ihr Werkzeug.
func mode_of(isl: Dictionary, moving: bool) -> float:
	match str(isl.task):
		"guard":
			return DMesh.MODE_MARCH if moving else DMesh.MODE_GUARD
		"drill":
			return DMesh.MODE_DRILL if str(isl.st) == "work" else DMesh.MODE_WALK
		"craft":
			if str(isl.st) == "work":
				return DMesh.MODE_HAMMER
			return DMesh.MODE_WALK if moving else DMesh.MODE_IDLE
	if str(isl.st) == "work":
		if str(isl.task) == "build":
			return DMesh.MODE_HAMMER
		var res := ""
		if str(isl.tk) == "n":
			match str(game.nodes[int(isl.t)].kind):
				"tree":
					return DMesh.MODE_CHOP
				"rock":
					return DMesh.MODE_MINE
				"clay":
					return DMesh.MODE_DIG
				"grain":
					return DMesh.MODE_REAP
				_:
					return DMesh.MODE_SHEAR
		else:
			var b := game.building(int(isl.t))
			if not b.is_empty() and not bool(b.done):
				return DMesh.MODE_HAMMER
			res = str(game.btype(b).get("res", "")) if not b.is_empty() else ""
		return DMesh.MODE_SHEAR if res == "wool" else DMesh.MODE_REAP
	if int(isl.n) > 0:
		return DMesh.MODE_CARRY
	return DMesh.MODE_WALK if moving else DMesh.MODE_IDLE


## Stand der Insulaner merken (vor jedem Schritt des Regelkerns), damit die Ansicht dazwischen gleiten kann.
func remember() -> void:
	for isl in game.islanders:
		_prev[int(isl.id)] = Vector2(isl.x, isl.z)
	for c in game.camps:
		_party_prev[int(c.id)] = Vector2(c.px, c.pz)


# --- Gewählte Einheiten ------------------------------------------------------------

## Je Blick die Nummern der gewählten Einheiten; jede trägt einen kleinen Ring in Volksfarbe am Boden.
var _picked := {}
var _pick_rings := {}
var _alpha := 1.0


func show_units(ids: Array, v := 0) -> void:
	_picked[v] = ids.duplicate()


## Eigene Einheit (Insulaner, Wächter, Anführer) am Bodenpunkt (-1 = keine), nach dem gezeigten Ort der Figur.
func unit_at(at: Vector2, p: int, reach := 1.1) -> int:
	var best := -1
	var best_d := reach
	for isl in game.islanders:
		if int(isl.p) != p:
			continue
		var w := isl_pos(isl, _alpha)
		var d := at.distance_to(Vector2(w.x, w.z))
		if d < best_d:
			best_d = d
			best = int(isl.id)
	return best


## Eigene Einheiten, deren Figur im Bildrechteck steht (Auswahlrahmen).
func units_in(rect: Rect2, p: int, v := 0) -> Array:
	var out: Array = []
	var cam := view_camera(v)
	for isl in game.islanders:
		if int(isl.p) != p:
			continue
		var w := isl_pos(isl, _alpha) + Vector3(0, 0.9, 0)
		if cam.is_position_behind(w):
			continue
		if rect.has_point(cam.unproject_position(w)):
			out.append(int(isl.id))
	return out


func _update_picks() -> void:
	for v in _picked:
		var mm: MultiMeshInstance3D = _pick_rings.get(v)
		if mm == null:
			mm = MultiMeshInstance3D.new()
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.mesh = DMesh.ring(0.7, 0.09)
			mm.multimesh = m
			mm.material_override = _cursor(0).marker.material_override
			mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mm)
			_pick_rings[v] = mm
		var ids: Array = _picked[v]
		var m: MultiMesh = mm.multimesh
		if m.instance_count < ids.size():
			m.instance_count = ids.size() + 8
		var n := 0
		for id in ids:
			var isl := game.islander(int(id))
			if isl.is_empty():
				continue
			var w := isl_pos(isl, _alpha)
			m.set_instance_transform(n, Transform3D(Basis(), w + Vector3(0, 0.12, 0)))
			n += 1
		m.visible_instance_count = n


func isl_pos(isl: Dictionary, alpha: float) -> Vector3:
	var now := Vector2(isl.x, isl.z)
	var before: Vector2 = _prev.get(int(isl.id), now)
	var at := before.lerp(now, clampf(alpha, 0.0, 1.0))
	return Vector3(at.x, ground(at.x, at.y), at.y)


## Zähler für _update_people, einmal angelegt und je Bild nur geleert (keine neuen Listen je Bild).
var _near: Array = []
var _pp_hero: Array = []
var _pp_counts: Array = []
var _pp_gear: Array = []
var _pp_troops: Array = []
var _pp_loads: Array = []
var _pp_shake := {}
var _pp_alive := {}


func _update_people(alpha: float, delta: float) -> void:
	var n := game.players.size()
	if _pp_counts.size() != n:
		_pp_hero.resize(n)
		_pp_counts.resize(n)
		_pp_gear.resize(n)
		_pp_troops.resize(n)
		for p in n:
			_pp_troops[p] = {}
		_pp_loads.resize(Res.COUNT)
	_pp_hero.fill(0)
	_pp_counts.fill(0)
	_pp_gear.fill(0)
	_pp_loads.fill(0)
	for p in n:
		(_pp_troops[p] as Dictionary).clear()
	_pp_shake.clear()
	_pp_alive.clear()
	var hero_seen: Array = _pp_hero
	var counts: Array = _pp_counts
	var gear: Array = _pp_gear
	var troop_n: Array = _pp_troops
	var loads: Array = _pp_loads
	var shake: Dictionary = _pp_shake
	var alive: Dictionary = _pp_alive
	var fighting := _fighting()
	modes.clear()
	for isl in game.islanders:
		var id := int(isl.id)
		var p := int(isl.p)
		if counts[p] + gear[p] >= MAX_PEOPLE:
			continue
		alive[id] = true
		var pos := isl_pos(isl, alpha)
		var now := Vector2(isl.x, isl.z)
		var before: Vector2 = _prev.get(id, now)
		var moving := before.distance_to(now) > 0.01
		var want: float = _face.get(id, 0.0)
		var st := str(isl.st)
		if st == "work" and int(isl.t) >= 0:
			var to := game.target_pos(str(isl.tk), int(isl.t)) - now
			if to.length() > 0.05:
				want = atan2(to.x, to.y)
		elif moving:
			want = atan2(now.x - before.x, now.y - before.y)
		var yaw: float = lerp_angle(_face.get(id, want), want, minf(1.0, delta * 10.0))
		_face[id] = yaw
		var mode := mode_of(isl, moving)
		modes[id] = mode
		var nr := int(mode)
		# Wer wartet, wechselt zwischen den Ruheposen (umsehen, strecken, Stirn wischen).
		if nr == FigPosen.WARTEN and not reduced:
			nr = int(FigPosen.RUHE[(int(_clock / 6.0) + id) % FigPosen.RUHE.size()])
		var kind := str(isl.get("kind", ""))
		var aim: Variant = fighting.get(id) if not moving else null
		if FigTruppen.TAETIGKEIT.has(kind):
			nr = troop_pose(kind, mode, aim != null, 0 if reduced else int(_clock / 6.0) + id)
			if aim != null:
				var to: Vector2 = (aim as Vector2) - now
				if to.length() > 0.05:
					yaw = atan2(to.x, to.y)
					_face[id] = yaw
		if not _fig.has(id):
			_fig[id] = {"nr": nr, "old": nr, "mix": 0.0, "takt": fposmod(id * 1.7, TAU), "at": pos}
		var fig: Dictionary = _fig[id]
		if int(fig.nr) != nr:
			fig.old = int(fig.nr)
			fig.mix = 0.99
			fig.nr = nr
		fig.mix = maxf(0.0, float(fig.mix) - delta * 4.0)
		var last := float(fig.takt)
		if FigPosen.SCHRITT.has(nr):
			# Schritte passend zum Weg: Die Füße rutschen nicht.
			var step := Vector2(pos.x, pos.z).distance_to(Vector2(fig.at.x, fig.at.z))
			fig.takt = fposmod(last + step / float(FigPosen.SCHRITT[nr]) * TAU, TAU)
		else:
			fig.takt = fposmod(last + float(FigPosen.TEMPO[nr]) * delta, TAU)
		fig.at = pos
		_fig[id] = fig
		var moments: Array = [] if FigPosen.SCHRITT.has(nr) else FigPosen.ereignisse(nr, last, last + float(FigPosen.TEMPO[nr]) * delta)
		# Bogenschuss: Im Augenblick „schuss“ verlässt der Pfeil die Sehne und fliegt zum Lager (sonst ins Übungsfeld).
		if nr == FigPosen.BOGEN and "schuss" in FigPosen.augenblicke(nr, last, last + float(FigPosen.TEMPO[nr]) * delta):
			_shoot(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), pos), aim)
		if st == "work" and str(isl.tk) == "n" and int(isl.t) >= 0:
			var nd: Dictionary = game.nodes[int(isl.t)]
			_restage(nd)
			if mode == DMesh.MODE_CHOP:
				shake[int(isl.t)] = float(fig.takt)
			# Späne, Splitter, Staub genau im Aufprall: Die Figuren-Bibliothek sagt, wann und wo das Werkzeug aufkommt.
			if not moments.is_empty():
				var hit: Vector3 = FigPosen.TREFFER.get(nr, Vector3(0.0, 0.7, 0.6))
				puff(pos + Basis.from_euler(Vector3(0, yaw, 0)) * hit, CHIPS.get(str(nd.kind), Color.WHITE), 3)
				for e in moments:
					figur.emit(str(e), str(ART_DER_QUELLE.get(str(nd.kind), "")), {"p": p, "x": pos.x, "z": pos.z})
		elif st == "work" and str(isl.tk) == "b" and not moments.is_empty():
			# Hammer am Bau (und an der Schmiede).
			for e in moments:
				figur.emit(str(e), "bau", {"p": p, "x": pos.x, "z": pos.z})
		var still := reduced and not (st == "work")
		var custom := Color(0.0 if still else float(fig.takt), nr, fmod(id * 0.37, 1.0),
			float(fig.old) + float(fig.mix) if float(fig.mix) > 0.0 and not reduced else 0.0)
		var xf := Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), pos)
		if _hit_figs.has(id):
			# Getroffen: zuckt zurück, die Leiste geht mit.
			var hk := "f%d" % id
			xf = Transform3D(Basis.from_euler(Vector3(-HIT_LEAN * absf(treffer.value(hk)), yaw, 0)), pos)
			treffer.place(hk, pos + Vector3(0, 2.1, 0))
			if not treffer.has_bar(hk):
				_hit_figs.erase(id)
		var pk := poke_of_figure(id)
		if pk > 0.0:
			# Angetippt: federt, nickt und wendet sich halb zur Kamera.
			var to_cam := camera.global_position - pos if camera != null else Vector3.ZERO
			var face := lerp_angle(yaw, atan2(to_cam.x, to_cam.z), 0.5 * pk)
			xf = Transform3D(Basis.from_euler(Vector3(-POKE_NOD * pk, face, 0)).scaled(Vector3.ONE * (1.0 + POKE_SCALE * pk)), pos)
		if bool(isl.get("hero", false)):
			var hm: MultiMesh = _heroes[p]
			hm.set_instance_transform(0, Held.transform(pos, yaw))
			hm.set_instance_custom_data(0, custom)
			hero_seen[p] = 1
			continue
		if mode in [DMesh.MODE_GUARD, DMesh.MODE_MARCH, DMesh.MODE_DRILL] and (_troops[p] as Dictionary).has(kind):
			var tm: MultiMesh = _troops[p][kind]
			var tn := int(troop_n[p].get(kind, 0))
			tm.set_instance_transform(tn, xf)
			tm.set_instance_custom_data(tn, custom)
			troop_n[p][kind] = tn + 1
		elif mode in [DMesh.MODE_GUARD, DMesh.MODE_MARCH, DMesh.MODE_DRILL]:
			var gm: MultiMesh = _gear[p]
			gm.set_instance_transform(gear[p], xf)
			gm.set_instance_custom_data(gear[p], custom)
			gear[p] += 1
		else:
			var mm: MultiMesh = _bodies[p]
			mm.set_instance_transform(counts[p], xf)
			mm.set_instance_custom_data(counts[p], custom)
			counts[p] += 1
		if int(isl.n) > 0 and int(isl.res) >= 0:
			var r := int(isl.res)
			var lm: MultiMesh = _loads[r]
			lm.set_instance_transform(loads[r], xf)
			lm.set_instance_custom_data(loads[r], custom)
			loads[r] += 1
	_update_arrows(delta)
	for id in _fig.keys():
		if not alive.has(id):
			_fig.erase(id)
	for r in Res.COUNT:
		(_loads[r] as MultiMesh).visible_instance_count = loads[r]
	for p in game.players.size():
		(_heroes[p] as MultiMesh).visible_instance_count = int(hero_seen[p])
		(_bodies[p] as MultiMesh).visible_instance_count = counts[p]
		(_gear[p] as MultiMesh).visible_instance_count = gear[p]
		for kind in (_troops[p] as Dictionary):
			(_troops[p][kind] as MultiMesh).visible_instance_count = int(troop_n[p].get(kind, 0))
		var pl: Dictionary = game.players[p]
		var flag: MeshInstance3D = _banners[p]
		flag.visible = bool(pl.rally)
		if flag.visible:
			flag.position = Vector3(pl.rx, ground(pl.rx, pl.rz), pl.rz)
	_shake_trees(shake)


## Ein Baum unter der Axt zittert bei jedem Schlag.
func _shake_trees(shake: Dictionary) -> void:
	if reduced:
		shake = {}
	for id in _shaken.keys():
		if not shake.has(id):
			_shaken.erase(id)
			var nd: Dictionary = game.nodes[int(id)]
			if not _is_falling(int(id)):
				_show_stage(nd, int(_stage[int(id)]))
	if reduced:
		return
	for id in shake:
		var nd: Dictionary = game.nodes[int(id)]
		if int(_stage[int(id)]) != BiProps.VOLL or _is_falling(int(id)):
			continue
		_shaken[id] = true
		var xf := _node_xf(nd)
		# Der Ruck folgt dem Axthieb: stark im Aufprall, dann klingt er ab.
		var since := fposmod(float(shake[id]) / TAU - float(FigPosen.AUFPRALL[FigPosen.AXT]), 1.0)
		var hit := exp(-since * 8.0)
		xf.basis = Basis(Vector3(1, 0, 0.3).normalized(), sin(_clock * 31.0) * 0.03 * hit) * xf.basis
		_node_set(int(id), BiProps.VOLL, xf)


## Wilde Schafe grasen: Die lebenden äsen in ihrem kleinen Revier (Tier-Bibliothek); wer geschoren wird, steht still an
## seinem Platz. Geschorene drehen sich langsam und rücken ein Stück vor und zurück.
func _graze() -> void:
	# Quellen, an denen gerade jemand arbeitet (wie game.workers_at > 0): einmal je Bild gesammelt statt je Schaf gezählt.
	var worked := {}
	for isl in game.islanders:
		if str(isl.tk) == "n" and str(isl.task) != "idle" and not bool(isl.quit):
			worked[int(isl.t)] = true
	for sid in _sheep_life:
		var nd: Dictionary = game.nodes[int(sid)]
		var lid := int(_sheep_life[sid])
		var busy: bool = worked.has(int(sid))
		if busy and not _sheep_held.has(sid):
			leben.setze(lid, _node_xf(nd).origin)
			leben.spiele(lid, "stehen")
			_sheep_held[sid] = true
		elif not busy and _sheep_held.has(sid):
			leben.frei(lid)
			_sheep_held.erase(sid)
	if reduced:
		return
	for k in _sheep.size():
		var nd: Dictionary = game.nodes[int(_sheep[k])]
		if worked.has(int(nd.id)) or _sheep_life.has(int(nd.id)):
			continue
		var xf := _node_xf(nd)
		var t := _clock * 0.22 + int(nd["var"]) * 0.01
		var turn := sin(t) * 0.9
		xf.basis = Basis(Vector3.UP, turn) * xf.basis
		# Kopf zum Gras: kurzes Nicken.
		xf.basis = xf.basis * Basis(Vector3.RIGHT, maxf(0.0, sin(t * 5.0)) * 0.22)
		xf.origin += Vector3(sin(t * 0.7), 0, cos(t * 0.9)) * 0.28
		xf.origin.y = ground(xf.origin.x, xf.origin.z) - 0.05
		_node_set(int(nd.id), int(_stage[int(nd.id)]), xf)


## Vögel über dem Land (nur Ansicht, fester Zufall aus dem Startwert): Milane kreisen hoch und gleiten, Krähen fliegen
## als Trupp Achten, Schwalben jagen tief und flink in Schleifen über den Wiesen. Je Art Größe, Flügelschlag und Bahn.
func _build_birds() -> void:
	var sh := Shader.new()
	sh.code = DMesh.BIRD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var rng := RandomNumberGenerator.new()
	rng.seed = game.seed_value + 911
	for kind in BIRD_FLOCKS:
		var n := int(BIRD_FLOCKS[kind])
		# Mit Instanzfarbe (weiß): Im GLES3-Pfad (Web, iPad) wird die Vertexfarbe damit malgenommen, ohne sie wäre sie 0.
		var mm := _mm(DMesh.bird(str(kind)), n, true, true, mat)
		for k in n:
			mm.set_instance_color(k, Color.WHITE)
		(mm.get_meta("node") as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_birds[kind] = mm
		for k in n:
			var path := {"kind": kind, "k": k}
			match str(kind):
				"milan":
					# Zwei Milane, jeder auf seinem großen, langsam atmenden Kreis.
					path.c = Vector2.from_angle(k * 2.7 + 0.5) * game.play_r * 0.35
					path.r = 26.0 + rng.randf() * 10.0
					path.h = 22.0 + rng.randf() * 5.0
					path.w = (0.05 + rng.randf() * 0.02) * (1.0 if k == 0 else -1.0)
					path.o = rng.randf() * TAU
					mm.set_instance_custom_data(k, Color(rng.randf() * TAU, 0.35, 5.0, 0.85))
				"kraehe":
					# Ein Trupp: gemeinsame Acht, jeder Vogel leicht versetzt hinter dem vorigen.
					path.c = Vector2.from_angle(1.9) * game.play_r * 0.3
					path.r = 24.0
					path.h = 13.0 + rng.randf() * 2.5
					path.w = 0.1
					path.o = -k * 0.07 + rng.randf() * 0.03
					path.side = (rng.randf() - 0.5) * 3.0
					mm.set_instance_custom_data(k, Color(rng.randf() * TAU, 0.8, 7.0 + rng.randf(), 0.15))
				_:
					# Schwalben: kleine Gruppen über den Dörfern (dort schaut man hin), tief und flink in Schleifen.
					var home: Vector2 = game.players[(k / 4) % game.players.size()].start
					path.c = home + Vector2.from_angle(k * 1.3) * 6.0
					path.r = 9.0 + rng.randf() * 5.0
					path.h = 5.0 + rng.randf() * 3.0
					path.w = (0.45 + rng.randf() * 0.25) * (1.0 if k % 2 == 0 else -1.0)
					path.o = rng.randf() * TAU
					mm.set_instance_custom_data(k, Color(rng.randf() * TAU, 0.9, 13.0 + rng.randf() * 3.0, 0.4))
			_bird_paths.append(path)


## Ort eines Vogels zur Zeit t (Sekunden) auf seiner Bahn.
func bird_at(path: Dictionary, t: float) -> Vector3:
	var a := t * float(path.w) + float(path.o)
	var c: Vector2 = path.c
	match str(path.kind):
		"milan":
			var r := float(path.r) * (1.0 + 0.15 * sin(a * 0.5))
			var p := c + Vector2(cos(a), sin(a)) * r
			return Vector3(p.x, float(path.h) + sin(a * 0.7) * 1.5, p.y)
		"kraehe":
			var p := c + Vector2(sin(a), sin(a * 2.0) * 0.5) * float(path.r)
			var d := Vector2(cos(a), cos(a * 2.0)).normalized()
			p += Vector2(-d.y, d.x) * float(path.side)
			return Vector3(p.x, float(path.h) + sin(a * 3.0) * 0.8, p.y)
	var r2 := float(path.r)
	var q := c + Vector2(cos(a) + 0.35 * cos(a * 3.0), sin(a) + 0.35 * sin(a * 2.0)) * r2
	return Vector3(q.x, float(path.h) + sin(a * 1.7) * 1.4, q.y)


## Alle sichtbaren Vögel (für Prüfungen).
func bird_count() -> int:
	var n := 0
	for kind in _birds:
		n += (_birds[kind] as MultiMesh).visible_instance_count
	return n


func _fly() -> void:
	for kind in _birds:
		(_birds[kind] as MultiMesh).visible_instance_count = 0 if reduced else int(BIRD_FLOCKS[kind])
	if reduced:
		return
	for path in _bird_paths:
		var at := bird_at(path, _clock)
		var ahead := bird_at(path, _clock + 0.25)
		var behind := bird_at(path, _clock - 0.25)
		var dir := Vector2(ahead.x - at.x, ahead.z - at.z)
		var back := Vector2(at.x - behind.x, at.z - behind.z)
		# In die Kurve legen: je enger die Kurve, desto schräger (Schwalben stark, Milane sanft).
		var turn := 0.0
		if dir.length() > 0.001 and back.length() > 0.001:
			turn = back.normalized().angle_to(dir.normalized())
		var yaw := atan2(dir.x, dir.y)
		var pitch := clampf((ahead.y - at.y) * 0.6, -0.3, 0.3)
		var basis := Basis.from_euler(Vector3(0, yaw, 0)) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.FORWARD, clampf(turn * 3.0, -0.7, 0.7))
		basis = basis.scaled(Vector3.ONE * float(BIRD_SCALE[path.kind]))
		(_birds[path.kind] as MultiMesh).set_instance_transform(int(path.k), Transform3D(basis, at))


## Staubwolke (Bau fertig, Baum fällt, Lagerfeuer): wenige weiche Low-Poly-Ballen im Licht der Welt (nachts dunkel).
func _particles(col: Color, amount: int, life: float) -> CPUParticles3D:
	if _puff_mat == null:
		_puff_mat = StandardMaterial3D.new()
		_puff_mat.vertex_color_use_as_albedo = true
		_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_puff_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_puff_mat.roughness = 1.0
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radius = 0.3
		_puff_mesh.height = 0.6
		_puff_mesh.radial_segments = 5
		_puff_mesh.rings = 2
		_puff_mesh.material = _puff_mat
	var ps := CPUParticles3D.new()
	ps.mesh = _puff_mesh
	ps.amount = amount
	ps.lifetime = life
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ramp := Gradient.new()
	ramp.set_color(0, Color(col.r, col.g, col.b, 0.0))
	ramp.add_point(0.15, Color(col.r, col.g, col.b, 0.7))
	ramp.set_color(ramp.get_point_count() - 1, Color(col.r, col.g, col.b, 0.0))
	ps.color_ramp = ramp
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 1.5))
	ps.scale_amount_curve = grow
	return ps


func puff(at: Vector3, col: Color, amount := 8) -> void:
	if reduced:
		return
	var ps := _particles(col, amount, 1.1)
	ps.one_shot = true
	ps.explosiveness = 0.9
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ps.emission_sphere_radius = 1.0
	ps.direction = Vector3.UP
	ps.spread = 70.0
	ps.initial_velocity_min = 0.8
	ps.initial_velocity_max = 2.0
	ps.gravity = Vector3(0, -0.6, 0)
	ps.position = at
	add_child(ps)
	ps.emitting = true
	ps.finished.connect(ps.queue_free)


## Rauch genau aus dem Kaminkopf des Modells (Gebaeude.rauch, im Gebäudebezug), so verkleinert wie das Modell; ohne
## Kamin keiner. Beim Ausbau rückt er an den Kamin des neuen Hauses. e.smoke merkt nur die Stelle; gezeichnet wird
## aller Rauch zusammen (_sync_smoke).
func _place_smoke(e: Dictionary, look: String, lvl := 1) -> void:
	# Ausbau-Stufen der Bibliothek haben ihren eigenen Kamin (Stufe 1 = rauch(look)).
	var at: Vector3 = Gebaeude.rauch_ausbau(look, lvl) * float(e.get("k", 1.0)) if Gebaeude.ARTEN.has(look) else Vector3.ZERO
	_smoke_dirty = true
	var spot: Node3D = e.get("smoke")
	if at == Vector3.ZERO:
		if spot != null:
			spot.queue_free()
		e.erase("smoke")
		return
	if spot == null:
		spot = Node3D.new()
		spot.name = "Kamin"  # i18n: aus
		(e.root as Node3D).add_child(spot)
		e.smoke = spot
	spot.position = at


## Rauch aller sichtbaren Häuser neu zusammenstellen, nur wenn sich ein Kamin geändert hat.
func _sync_smoke() -> void:
	if not _smoke_dirty:
		return
	_smoke_dirty = false
	if _smoke == null:
		_smoke = Rauch.new()
		add_child(_smoke)
		wetter.melde_windmaterial(_smoke.material)
	var spots := PackedVector3Array()
	for id in _built:
		var e: Dictionary = _built[id]
		var root := e.root as Node3D
		if e.has("smoke") and root.visible:
			spots.append(root.transform * (e.smoke as Node3D).position)
	_smoke.setze(spots)


# --- Gebäude ----------------------------------------------------------------------

## Modell eines Gebäudes: aus der Bibliothek; was sie nicht kennt (Banner), aus dem eigenen Baukasten.
static func building_mesh(type: String, col: Color) -> Mesh:
	return Gebaeude.mesh(type, col) if Gebaeude.ARTEN.has(type) else DMesh.building(type, col)


## Hat die Gebäude-Bibliothek für diese Art eigene Ausbau-Modelle (Stufe 2 … max sichtbar mächtiger)?
static func has_ausbau(type: String) -> bool:
	return Gebaeude.ARTEN.has(type) and Gebaeude.max_ausbau(type) > 1


## Modell eines Gebäudes in seiner Stufe: das Ausbau-Modell der Bibliothek (Stufe 1 = das heutige), sonst wie früher
## das Modell aus dorf.json up.look.
func level_mesh(b: Dictionary, lvl := -1) -> Mesh:
	var n := game.level(b) if lvl < 0 else lvl
	var type := str(b.type)
	if has_ausbau(type):
		return Gebaeude.mesh_ausbau(type, _colors[int(b.p)], n)
	return building_mesh(level_look(b) if lvl < 0 else type, _colors[int(b.p)])


## Höhe des Gebäudes in seiner Stufe (Turmspitze, Zeiger; Modell-Bezug, ohne Fundament).
func level_height(b: Dictionary) -> float:
	var type := str(b.type)
	if has_ausbau(type):
		return Gebaeude.hoehe_ausbau(type, _colors[int(b.p)], game.level(b))
	var e: Dictionary = _built.get(int(b.id), {})
	if not e.is_empty():
		return (e.body as MeshInstance3D).mesh.get_aabb().end.y * float(e.get("k", 1.0))
	return building_mesh(type, Color.WHITE).get_aabb().end.y


## Modell der Stufe eines Gebäudes (dorf.json: up.look je Stufe ab 2; sonst das eigene).
func level_look(b: Dictionary) -> String:
	var looks: Array = (game.btype(b).get("up", {}) as Dictionary).get("look", [])
	var k := game.level(b) - 2
	return str(looks[mini(k, looks.size() - 1)]) if k >= 0 and not looks.is_empty() else str(b.type)


## Grundfläche eines Bauplatzes (X, Z) samt Rand für das Fundament.
func footprint(type: String) -> Vector2:
	if Gebaeude.ARTEN.has(type):
		return Gebaeude.flaeche(type) + Vector2(0.5, 0.5)
	var r := float(game.cfg.buildings[type].radius) if game.cfg.buildings.has(type) else 1.0
	return Vector2(r * 1.5, r * 1.5)


## Tiefster (x) und höchster (y) Boden unter einem Bauplatz, über die gedrehte Grundfläche abgetastet.
func site_span(type: String, x: float, z: float, rot: int) -> Vector2:
	var fp := footprint(type)
	var turn := Basis(Vector3.UP, rot * PI * 0.25)
	var lo := 1e9
	var hi := -1e9
	for j in 5:
		for i in 5:
			var o := turn * Vector3((i / 4.0 - 0.5) * fp.x, 0.0, (j / 4.0 - 0.5) * fp.y)
			var h := ground(x + o.x, z + o.z)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return Vector2(lo, hi)


var _stone_mat: StandardMaterial3D


func _stone() -> StandardMaterial3D:
	if _stone_mat == null:
		_stone_mat = StandardMaterial3D.new()
		_stone_mat.albedo_color = Color("#a89e8b")
		_stone_mat.roughness = 1.0
		_stone_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return _stone_mat


## Fundamente aller Gebäude (Einheitswürfel, je Haus auf sein Maß gestreckt) in einem MultiMesh: zwei Zeichenaufrufe
## für das ganze Dorf statt zwei je Haus.
var _bases: MultiMesh
const BASES_START := 64


## Zeigt das Fundament eines Gebäudes, solange das Gebäude zu sehen ist.
func _base_show(id: int) -> void:
	if _bases == null:
		_bases = _mm(BoxMesh.new(), BASES_START, false, false, _stone())
		_dense_init(_bases)
	var row: Array = _node_row[_bases]
	if row.size() == _bases.instance_count:
		# Voll: Mehr Platz leert das MultiMesh, also alle neu setzen.
		_bases.instance_count *= 2
		for k in row.size():
			_bases.set_instance_transform(k, row[k][1])
	var e: Dictionary = _built[id]
	_dense_set(_bases, id, e.base if (e.root as Node3D).visible else HIDDEN)


## Der Vorrat liegt sichtbar hinter dem Dorfplatz: je Ware ein Stapel, der mit dem Bestand wächst.
func _sync_stock() -> void:
	for p in game.players.size():
		var hall: Dictionary = {}
		for b in game.buildings:
			if int(b.p) == p and str(b.type) == "dorfplatz":
				hall = b
				break
		if hall.is_empty() or not _built.has(int(hall.id)):
			continue
		var root: Node3D = _built[int(hall.id)].root
		for r in Res.COUNT:
			var key := "%d|%d" % [p, r]
			var type := Dekor.lager_typ(str(STOCK_WARES[r]), clampf(float(game.players[p].res[r]) / STOCK_FULL, 0.0, 1.0))
			var e: Dictionary = _stock.get(key, {})
			if e.is_empty():
				var mi := MeshInstance3D.new()
				mi.material_override = Dekor.material()
				mi.position = STOCK_SPOTS[r]
				mi.scale = Vector3.ONE * 0.62
				root.add_child(mi)
				e = {"node": mi, "type": "-"}
				_stock[key] = e
			if str(e.type) != type:
				e.type = type
				(e.node as MeshInstance3D).mesh = null if type == "" else Dekor.dekor_mesh(type, _colors[p])


## Sichtbarer Füllstand einer Ware am Dorfplatz ("" = nichts da).
func stock_type(p: int, r: int) -> String:
	return str(_stock.get("%d|%d" % [p, r], {}).get("type", ""))


func _path_cell(at: Vector2) -> Vector2i:
	return Vector2i(int(floor(at.x / PATH_CELL)), int(floor(at.y / PATH_CELL)))


## Wege: Was der Spieler legt, sind Kacheln von 4 × 4 aus der Bibliothek (Stücke nach den Anschlüssen der Nachbarn).
## Dazu kommen die Trampelpfade (Zierde: Die Insulaner laufen weiter frei): je Dorf ein Wegenetz, in dem jedes
## Gebäude auf kürzestem Weg an das nächste schon verbundene anschließt (vom Dorfplatz aus). Jeder Pfad schwingt
## leicht, weicht Häusern, Bäumen, Felsen und Teichen aus und liegt als flaches Low-Poly-Band im Gelände.
func _sync_paths(budget := 0) -> void:
	var key := "%d|" % game.decor_rev
	for b in game.buildings:
		key += "%d," % int(b.id)
	if key == _path_key and not _trail_pending:
		return
	if key == _path_key and not _trail_todo.is_empty():
		# Folgebild: nur die vorgemerkten Pfade in den Speicher; erst wenn alle da sind, baut sich das Netz neu.
		_trail_t0 = Time.get_ticks_usec()
		var spare := {"v": [], "n": [], "c": []}
		var lines := trail_lines
		trail_lines = []
		var n1 := _trail_n
		var first := true
		# Mindestens einer je Bild, dann bis zum Budget.
		while not _trail_todo.is_empty() and (first or budget <= 0 or Time.get_ticks_usec() - _trail_t0 < budget):
			first = false
			var ab: Array = _trail_todo.pop_back()
			_trail(spare, ab[0], ab[1])
		trail_lines = lines
		_trail_n = n1
		if not _trail_todo.is_empty():
			return
		# Hat schon der letzte Pfad das Budget verbraucht, baut sich das Netz erst im nächsten Bild.
		if budget > 0 and Time.get_ticks_usec() - _trail_t0 >= budget:
			return
	_trail_todo = []
	_path_key = key
	_trail_budget = budget
	var n0 := _trail_n
	_trail_n = 0
	var tn := _build_trails()
	_trail_budget = 0
	if _trail_pending:
		_trail_n = n0
		return
	_cover_update()
	_hof_update()
	if _paths != null:
		_paths.queue_free()
	_paths = Node3D.new()
	_paths.name = "Pfade"  # i18n: aus
	add_child(_paths)
	_trail_node = tn
	if _trail_node != null:
		_paths.add_child(_trail_node)
	for c in game.paths:
		var mid := (Vector2(c) + Vector2(0.5, 0.5)) * PATH_CELL
		var art := str(game.paths[c].art)
		var typ := art
		var dreh := 0.0
		if Dekor.WEG_ARTEN.has(art):
			var k: Dictionary = Dekor.weg_kachel(art, game.paths.has(c + Vector2i(-1, 0)), game.paths.has(c + Vector2i(0, 1)),
				game.paths.has(c + Vector2i(1, 0)), game.paths.has(c + Vector2i(0, -1)))
			typ = str(k.typ)
			dreh = float(k.dreh)
		var mi := MeshInstance3D.new()
		mi.mesh = Dekor.dekor_mesh(typ)
		mi.material_override = trail_material() if art == "pfad" else way_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = tile_xf(mid, dreh)
		mi.set_meta(&"zelle", c)
		_paths.add_child(mi)


## Festgetretene Erde um die Gebäude (look.gd zeichnet sie in den Boden). Mauern und Tore stehen im Gras.
func _hof_update() -> void:
	if look == null or not is_instance_valid(look):
		return
	var fort: Array = (game.cfg.get("build_menu", {}) as Dictionary).get("befestigung", [])
	var haeuser: Array = []
	for b in game.buildings:
		if not str(b.type) in fort:
			haeuser.append([Vector2(b.x, b.z), footprint(str(b.type)) * 0.5, int(b.rot) * PI * 0.25])
	look.hof_setze(haeuser)


## Trampelpfad: Abstand der Stützpunkte (m), halbe Breite in der Mitte bzw. an den Enden, Saum ins Gras.
## Wege bei Nacht (Mattis 26.12.2026: „Wege verdunkeln nicht bei Nacht“): Helligkeit fällt mit dem Licht wie beim
## Boden, aber ihr warmes Braun blieb nachts rötlich hell stehen, während der Boden ins kühle Blau ging. Ganz in der
## Nacht färbt sich das Wege-Material mit diesem Ton (Weiß = unverändert); kleinere Werte dunkler, mehr Blau kühler.
const WAY_NIGHT := Color(0.88, 0.92, 1.0)
var _way_mat: StandardMaterial3D


## Ein Material für gelegtes Pflaster, nachts mit WAY_NIGHT getönt.
func way_material() -> StandardMaterial3D:
	if _way_mat == null:
		_way_mat = (Dekor.material() as StandardMaterial3D).duplicate()
	return _way_mat


## Trampelpfade und Erdwege liegen im Boden (Mattis 26.12.2026: „Pfade sind plastisch draufgeklebt. Sie sollen wirklich
## aussehen wie ein Pfad auf dem Boden“): Sie tragen das Material des Bodens (look.gd) mit derselben Krume, denselben
## Rissen, Kontaktschatten und demselben Licht bei Tag und Nacht; nur die Farbe kommt aus den Ecken des Pfads statt aus
## der Farbkarte des Geländes. Ohne Boden-Material (Stufe ohne Look) das Wege-Material.
var _trail_mat: Material
var _trail_src: Material
const TRAIL_SHARED := ["kontakt", "hof", "ursprung", "spanne", "korn", "zellen", "zelle"]


func trail_material() -> Material:
	var src: Material = null
	if look != null and is_instance_valid(look):
		src = look.get("boden_material") as Material
	if not (src is ShaderMaterial):
		return way_material()
	if _trail_src != src or _trail_mat == null:
		_trail_src = src
		_trail_mat = (src as ShaderMaterial).duplicate()
	# Was der Boden nachträglich bekommt (Kontaktschatten neuer Stufe, Rauschen), übernimmt der Pfad.
	for k in TRAIL_SHARED:
		(_trail_mat as ShaderMaterial).set_shader_parameter(k, (src as ShaderMaterial).get_shader_parameter(k))
	(_trail_mat as ShaderMaterial).set_shader_parameter("karte_ecken", Vector2.ZERO)
	return _trail_mat


const TRAIL_STEP := 1.2
const TRAIL_HALF := 0.6
const TRAIL_HALF_END := 0.38
const TRAIL_SEAM := 0.34
const TRAIL_TONE := Color("#ab8b62")
## Band im Boden: Abstand der Reihen (m; dichter als das Raster des Geländes, damit es zwischen zwei Reihen nicht in
## eine Mulde schneidet oder über eine Kuppe ragt), Höhe der Mitte und des Saums über dem Boden.
const TRAIL_ROW := 0.45
const TRAIL_LIFT := 0.022
const TRAIL_LIFT_SEAM := 0.008
## Wege docken an der Tür an (Mattis 26.12.2026: „Wege würden an der Seite von Gebäuden entstehen“): Gebäude mit Tür
## (dorf.json "door", Standard ja; Eingang nach +Z, mit der Drehung) bekommen einen kurzen Stich gerade aus der Tür
## (TRAIL_STUB Meter); der Pfad läuft um die Grundfläche herum, nie durch sie. Ohne Tür (Platz, Acker, Pferch …): am Rand.
const TRAIL_STUB := 1.6
## Freier Rand (m) zwischen Pfadkante und Schmuck.
const TRAIL_DECOR_GAP := 0.35


## Wie weit die Pfadmitte von der Mitte eines Schmuckteils bleibt: sein Radius, die halbe Pfadbreite, der Rand.
func trail_decor_r(type: String) -> float:
	if game.decor_len(type) > 0.0:
		return 0.3 + TRAIL_HALF + TRAIL_DECOR_GAP
	return float(game.decor_spec(type).get("r", 1.0)) + TRAIL_HALF + TRAIL_DECOR_GAP
var _trail_node: MeshInstance3D
var _trail_n := 0
## Stützpunkte jedes Pfads (für Tests und Ansicht): Array von PackedVector2Array.
var trail_lines: Array = []


func _build_trails() -> MeshInstance3D:
	var old_lines := trail_lines
	trail_lines = []
	var fort: Array = (game.cfg.get("build_menu", {}) as Dictionary).get("befestigung", [])
	# Je Pfad ein Stück (Felder aus Feldern kopieren sich beim Anhängen; eine Liste der Stücke nicht).
	var acc := {"v": [], "n": [], "c": []}
	_trail_index()
	_trail_used = {}
	_trail_pending = false
	_trail_t0 = Time.get_ticks_usec()
	for p in game.players.size():
		var hall: Dictionary = game._hall(p)
		if hall.is_empty():
			continue
		var todo: Array = game.buildings.filter(func(b): return int(b.p) == p and str(b.type) != "dorfplatz" and not (str(b.type) in fort))
		var net: Array = [hall]
		# Prim: immer die kürzeste Verbindung vom Netz zu einem noch freien Gebäude (bei Gleichstand die kleinere Nummer).
		while not todo.is_empty():
			var bi := 0
			var bj := 0
			var bd := 1e18
			for i in todo.size():
				var a := Vector2(todo[i].x, todo[i].z)
				for j in net.size():
					var d := a.distance_squared_to(Vector2(net[j].x, net[j].z))
					if d < bd - 0.0001:
						bd = d
						bi = i
						bj = j
			_trail(acc, net[bj], todo[bi])
			net.append(todo[bi])
			todo.remove_at(bi)
	# Pfade, die es nicht mehr gibt, fallen aus dem Speicher.
	if _trail_pending:
		trail_lines = old_lines
		return null
	for key in _trail_cache.keys():
		if not _trail_used.has(key):
			_trail_cache.erase(key)
	if _trail_n == 0:
		return null
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	for k in (acc.v as Array).size():
		vs.append_array(acc.v[k])
		ns.append_array(acc.n[k])
		cs.append_array(acc.c[k])
	if vs.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = ns
	arrays[Mesh.ARRAY_COLOR] = cs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Trampelpfade"  # i18n: aus
	mi.mesh = mesh
	mi.material_override = trail_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Richtung der Tür eines Gebäudes (Eingang nach +Z, mit der Drehung) oder Vector2.ZERO ohne Tür.
func door_dir(b: Dictionary) -> Vector2:
	# Neue Typen lesen ohne Absturz: ohne Eintrag gilt die Tür nach +Z.
	if not bool((game.cfg.buildings.get(str(b.type), {}) as Dictionary).get("door", true)) or game.is_wall(str(b.type)):
		return Vector2.ZERO
	var yaw := int(b.rot) * PI * 0.25
	return Vector2(sin(yaw), cos(yaw))


## Ein Trampelpfad von Gebäude a zu Gebäude b (Tür zu Tür oder Rand): leicht geschwungen, Hindernissen ausweichend, geglättet.
## Fertig gerechnete Pfade (Punkte und Dreiecke) je Schlüssel aus Enden und Hindernissen ringsum: Setzen eines Hauses
## rechnet nur die Pfade neu, an deren Enden oder Hindernissen sich etwas ändert (vorher alle: ~135 ms je Setzen).
var _trail_cache := {}
var _trail_used := {}
## Pfade über mehrere Bilder (Kern 6, Perf): Ein neues Haus ändert 5–10 Pfade zu je ~2 ms. Im Spiel (update, Setzen)
## rechnet ein Bild neue Pfade nur bis TRAIL_BUDGET_USEC in den Speicher; die übrigen folgen in den nächsten Bildern.
## Bis alle da sind, bleibt das alte Netz stehen; dann baut es sich einmal neu. sync() ohne Budget rechnet alles sofort.
const TRAIL_BUDGET_USEC := 3000
var _trail_budget := 0
var _trail_t0 := 0
var _trail_pending := false
## Noch zu rechnende Pfade [a, b]: Die Folgebilder rechnen nur diese (ohne Netz und Hindernisse aller Pfade).
var _trail_todo: Array = []
## Hindernisse für die Pfade, einmal je Neubau sortiert: Gebäude, Quellen und Schmuck in Zellen (TRAIL_BIN m), Teiche.
var _tb := {}
const TRAIL_BIN := 8.0
const TRAIL_NEAR := 6.0
## Quellen in Zellen (alle, auch leere: ob noch etwas dran ist, fragt _trail_obst); neu nur, wenn die Liste wechselt
## (Laden, neue Quelle). Die Orte der Quellen ändern sich nie.
var _tb_nodes := {}
var _tb_nodes_of: Array = []
var _tb_nodes_n := -1
var _tb_node_r := 0.0


## Hält _tb_nodes (Zelle → [Nummer, Ort]) und _tb_node_r (größter Halbmesser einer Quelle) zur Liste der Quellen.
func _node_bins() -> void:
	if is_same(_tb_nodes_of, game.nodes) and _tb_nodes_n == game.nodes.size():
		return
	_tb_nodes_of = game.nodes
	_tb_nodes_n = game.nodes.size()
	_tb_nodes = {}
	_tb_node_r = 0.0
	for k in game.cfg.nodes:
		_tb_node_r = maxf(_tb_node_r, float((game.cfg.nodes[k] as Dictionary).get("radius", 0.0)))
	for i in game.nodes.size():
		var nd: Dictionary = game.nodes[i]
		var q := Vector2(nd.x, nd.z)
		var c := Vector2i(floori(q.x / TRAIL_BIN), floori(q.y / TRAIL_BIN))
		if not _tb_nodes.has(c):
			_tb_nodes[c] = []
		(_tb_nodes[c] as Array).append([i, q])


func _trail_index() -> void:
	_tb = {"build": [], "ponds": [], "decor": {}}
	for o in game.buildings:
		if not game.is_wall(str(o.type)):
			(_tb.build as Array).append([Vector2(o.x, o.z), float(game.btype(o).radius) + 0.9])
	_node_bins()
	for pt in game.patches:
		if str(pt.kind) == "teich":
			(_tb.ponds as Array).append([Vector2(pt.x, pt.z), float(pt.r) * DGame.POND_WATER + 0.8])
	var di := 0
	for d in game.decor:
		if bool(game.decor_spec(str(d.type)).get("way", false)) or game.is_floor(str(d.type)):
			continue
		var body := trail_decor_r(str(d.type))
		for q in game.decor_points(d):
			var c := Vector2i(floori(q.x / TRAIL_BIN), floori(q.y / TRAIL_BIN))
			if not (_tb.decor as Dictionary).has(c):
				_tb.decor[c] = []
			(_tb.decor[c] as Array).append([di, q, body])
			di += 1


## Hindernisse eines Pfads im Kasten box, in derselben Reihenfolge wie früher (Gebäude, Quellen, Teiche, Schmuck).
func _trail_obst(box: Rect2) -> Array:
	# Gebäude, die den Pfad erreichen können: im Kasten samt ihrem Halbmesser und TRAIL_NEAR Rand (ein weggeschobener
	# Punkt verlässt den Kasten kaum). Fernere zählen nicht, so rechnet ein neues Haus nur die Pfade in seiner Nähe neu.
	var obst: Array = []
	for o in _tb.build:
		if box.grow(float(o[1]) + TRAIL_NEAR).has_point(o[0]):
			obst.append(o)
	var lo := Vector2i(floori(box.position.x / TRAIL_BIN), floori(box.position.y / TRAIL_BIN))
	var hi := Vector2i(floori(box.end.x / TRAIL_BIN), floori(box.end.y / TRAIL_BIN))
	var nds: Array = []
	var dec: Array = []
	for j in range(lo.y, hi.y + 1):
		for i in range(lo.x, hi.x + 1):
			for e in _tb_nodes.get(Vector2i(i, j), []):
				if box.has_point(e[1]) and int(game.nodes[int(e[0])].left) > 0:
					nds.append(e)
			for e in (_tb.decor as Dictionary).get(Vector2i(i, j), []):
				if box.has_point(e[1]):
					dec.append(e)
	nds.sort_custom(func(x, y): return int(x[0]) < int(y[0]))
	dec.sort_custom(func(x, y): return int(x[0]) < int(y[0]))
	for e in nds:
		obst.append([e[1], 1.5])
	obst.append_array(_tb.ponds)
	for e in dec:
		obst.append([e[1], e[2]])
	return obst


func _trail(acc: Dictionary, a: Dictionary, b: Dictionary) -> void:
	var pa := Vector2(a.x, a.z)
	var pb := Vector2(b.x, b.z)
	var dist := pa.distance_to(pb)
	var ra := float(game.btype(a).radius) + 0.2
	var rb := float(game.btype(b).radius) + 0.2
	if dist < ra + rb + 1.0:
		return
	var dir := (pb - pa) / dist
	# Enden: Tür mit Stich davor, sonst der Rand zum anderen hin.
	var da := door_dir(a)
	var db := door_dir(b)
	var s0 := pa + da * ra
	var e0 := pb + db * rb
	var s := s0 + da * TRAIL_STUB
	var e := e0 + db * TRAIL_STUB
	if da == Vector2.ZERO:
		s = pa + ((e if db != Vector2.ZERO else pb) - pa).normalized() * ra
	if db == Vector2.ZERO:
		e = pb + (s - pb).normalized() * rb
	if s.distance_to(e) > 0.01:
		dir = (e - s).normalized()
	var length := s.distance_to(e)
	var n := maxi(3, int(ceil(length / TRAIL_STEP)))
	var side := Vector2(-dir.y, dir.x)
	var seed_v := absi(int(a.id) * 7919 + int(b.id) * 104729)
	# Ein sanfter Bogen (Seite je Pfad fest) und darüber ein leichtes Schlängeln; an beiden Enden null.
	var bend := minf(1.2, 0.3 + length * 0.04) * (1.0 if seed_v % 2 == 0 else -1.0)
	var amp := minf(0.8, length * 0.05)
	var ph := float(seed_v % 628) * 0.01
	var fq := 0.55 + float(seed_v % 5) * 0.12
	var pts := PackedVector2Array()
	for k in n + 1:
		var t := float(k) / n
		pts.append(s.lerp(e, t) + side * sin(PI * t) * (bend + amp * sin(ph + t * TAU * fq)))
	# Hindernisse: alle Gebäude (auch die beiden Enden: Der Pfad geht um sie herum, nie durch sie), Bäume und Felsen, Teiche,
	# Schmuck und die Dinge vor dem Dorfplatz (Fässer, Kisten …; Mattis 25.12.2026). Abschnitte (Zaun, Mauer) mit ihren
	# Punkten; ein Tor lässt den Pfad durch.
	var box := Rect2(s, Vector2.ZERO).expand(e).grow(4.0)
	var obst := _trail_obst(box)
	var key := "%d|%d|%s|%s|%s|%s|%s|%s|%d" % [int(a.id), int(b.id), str(a.type), str(b.type), str(pa), str(pb), str(da), str(db), hash(obst)]
	_trail_used[key] = true
	var hit = _trail_cache.get(key)
	if hit == null and _trail_budget > 0 and Time.get_ticks_usec() - _trail_t0 > _trail_budget:
		# Über dem Budget dieses Bilds: Der Pfad kommt in einem der nächsten Bilder (bis dahin bleibt das alte Netz).
		_trail_pending = true
		_trail_todo.append([a, b])
		return
	if hit != null:
		(acc.v as Array).append(hit.v)
		(acc.n as Array).append(hit.n)
		(acc.c as Array).append(hit.c)
		trail_lines.append(hit.pts)
		_trail_n += 1
		return
	for it in 5:
		for k in range(1, n):
			for o in obst:
				var c: Vector2 = o[0]
				var off: Vector2 = pts[k] - c
				var r: float = o[1]
				if off.length() < r:
					pts[k] = c + (off.normalized() if off.length() > 0.01 else side) * r
		var sm := pts.duplicate()
		for k in range(1, n):
			sm[k] = pts[k] * 0.5 + (pts[k - 1] + pts[k + 1]) * 0.25
		pts = sm
	# Zum Schluss noch einmal hinausschieben, damit das Glätten den Pfad nicht wieder in ein Hindernis zieht.
	for k in range(1, n):
		for o in obst:
			var c: Vector2 = o[0]
			var off: Vector2 = pts[k] - c
			if off.length() < float(o[1]):
				pts[k] = c + (off.normalized() if off.length() > 0.01 else side) * float(o[1])
	# Der Stich aus der Tür: gerade hinaus bis vor den Bogen.
	if da != Vector2.ZERO:
		pts.insert(0, s0)
		n += 1
	if db != Vector2.ZERO:
		pts.append(e0)
		n += 1
	trail_lines.append(pts)
	_trail_n += 1
	var own := {"v": [], "n": [], "c": [], "pts": pts}
	# Band im Boden: Mitte festgetretene Erde, zum Rand hin unregelmäßig ausfransend in die Farbe des Bodens; weiche
	# Normalen des Geländes (das Licht läuft ohne Kante über den Pfad), dicht genug, um jeder Kuppe zu folgen.
	var dense := PackedVector2Array()
	for k in n:
		var q0: Vector2 = pts[k]
		var q1: Vector2 = pts[k + 1]
		var m := maxi(1, int(ceil(q0.distance_to(q1) / TRAIL_ROW)))
		for j in m:
			dense.append(q0.lerp(q1, float(j) / m))
	dense.append(pts[n])
	var dn := dense.size() - 1
	var rows: Array = []
	for k in dn + 1:
		var t := float(k) / dn
		var tan: Vector2 = (dense[mini(k + 1, dn)] - dense[maxi(k - 1, 0)]).normalized()
		var nrm := Vector2(-tan.y, tan.x)
		# Breite schwankt weich (zwei langsame Wellen statt Zufall je Reihe), der Saum je Seite für sich.
		var wob := 0.88 + 0.12 * sin(t * 9.0 + float(seed_v % 17)) + 0.08 * sin(t * 23.0 + float(seed_v % 7))
		var hw: float = lerpf(TRAIL_HALF_END, TRAIL_HALF, sin(PI * t)) * wob
		var sl := hw + TRAIL_SEAM * (0.6 + 0.5 * _jitter(seed_v, k, 2))
		var sr := hw + TRAIL_SEAM * (0.6 + 0.5 * _jitter(seed_v, k, 4))
		var row: Array = []
		var i := 0
		for o in [-sl, -hw, hw * (0.92 + 0.16 * _jitter(seed_v, k, 3)), sr]:
			var q: Vector2 = dense[k] + nrm * float(o)
			var seam := i == 0 or i == 3
			var ground_c := _ground_color(q.x, q.y, k, i, 0)
			var col := TRAIL_TONE.darkened(0.06 * _jitter(seed_v, k, i + 10)).lerp(ground_c, 0.12 + 0.1 * _jitter(seed_v, k, i + 30))
			if seam:
				col = ground_c.lerp(TRAIL_TONE, 0.12)
			row.append([Vector3(q.x, ground(q.x, q.y) + (TRAIL_LIFT_SEAM if seam else TRAIL_LIFT), q.y), col, _ground_normal(q)])
			i += 1
		rows.append(row)
	for k in dn:
		var r0: Array = rows[k]
		var r1: Array = rows[k + 1]
		for band in 3:
			_tri_soft(own, r0[band], r1[band], r0[band + 1])
			_tri_soft(own, r1[band], r1[band + 1], r0[band + 1])
	own.v = PackedVector3Array(own.v)
	own.n = PackedVector3Array(own.n)
	own.c = PackedColorArray(own.c)
	_trail_cache[key] = own
	(acc.v as Array).append(own.v)
	(acc.n as Array).append(own.n)
	(acc.c as Array).append(own.c)


## Pfade, die vor dem Boden-Material entstanden sind, bekommen es nach (zweimal je Sekunde geprüft).
var _trail_wait := 0.0


func _trail_look(delta: float) -> void:
	_trail_wait -= delta
	if _trail_wait > 0.0 or _paths == null:
		return
	_trail_wait = 0.5
	var mat := trail_material()
	if _trail_node != null and is_instance_valid(_trail_node) and _trail_node.material_override != mat:
		_trail_node.material_override = mat
	for mi in _paths.get_children():
		if mi is MeshInstance3D and mi != _trail_node and mi.has_meta(&"zelle"):
			var c: Vector2i = mi.get_meta(&"zelle")
			if game.paths.has(c) and str(game.paths[c].art) == "pfad" and mi.material_override != mat:
				mi.material_override = mat


## Normale des Geländes an einer Stelle (aus den Höhen ringsum), für weiches Licht auf Pfaden.
func _ground_normal(q: Vector2) -> Vector3:
	var e := 0.5
	var dx := ground(q.x + e, q.y) - ground(q.x - e, q.y)
	var dz := ground(q.x, q.y + e) - ground(q.x, q.y - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


## Dreieck mit Farbe und Normale je Ecke ([Lage, Farbe, Normale]), Vorderseite nach oben.
func _tri_soft(out: Dictionary, a: Array, b: Array, c: Array) -> void:
	if ((b[0] as Vector3) - (a[0] as Vector3)).cross((c[0] as Vector3) - (a[0] as Vector3)).y > 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		(out.c as Array).append(v[1])
		(out.n as Array).append(v[2])
		(out.v as Array).append(v[0])


## Dreieck mit einem Ton, Vorderseite nach oben (wie der Boden).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	if (b - a).cross(c - a).y > 0.0:
		var t := b
		b = c
		c = t
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## Lage einer Wegkachel: der Neigung des Bodens angeschmiegt, damit sie am Hang weder schwebt noch versinkt.
func tile_xf(mid: Vector2, yaw: float) -> Transform3D:
	var e := PATH_CELL * 0.5
	var xa := ground(mid.x - e, mid.y)
	var xb := ground(mid.x + e, mid.y)
	var za := ground(mid.x, mid.y - e)
	var zb := ground(mid.x, mid.y + e)
	var ax := Vector3(1.0, (xb - xa) / PATH_CELL, 0.0).normalized()
	var az := Vector3(0.0, (zb - za) / PATH_CELL, 1.0).normalized()
	var ay := az.cross(ax).normalized()
	az = ax.cross(ay)
	var h := maxf((xa + xb + za + zb) * 0.25, ground(mid.x, mid.y))
	return Transform3D(Basis(ax, ay, az) * Basis(Vector3.UP, yaw), Vector3(mid.x, h + 0.03, mid.y))


## Lage eines Schmuckteils. Abschnitte (Zaun, Mauer) folgen dem Boden von Ende zu Ende, die Pfosten bleiben
## senkrecht; Einzelteile stehen auf dem tiefsten Punkt ihres Platzes (nichts schwebt).
func decor_xf(type: String, x: float, z: float, rot: int) -> Transform3D:
	if game.decor_len(type) > 0.0:
		var ends: Array = game.line_ends(type, x, z, rot)
		var a := Vector3(ends[0].x, ground(ends[0].x, ends[0].y), ends[0].y)
		var b := Vector3(ends[1].x, ground(ends[1].x, ends[1].y), ends[1].y)
		var ax := (b - a) / game.decor_len(type)
		var az := Vector3(ax.x, 0.0, ax.z).cross(Vector3.UP).normalized()
		return Transform3D(Basis(ax, Vector3.UP, az), (a + b) * 0.5)
	var r := float(game.decor_spec(type).get("r", 1.0)) * 0.6
	var h := ground(x, z)
	if r > 0.5:
		for o in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
			h = minf(h, ground(x + o.x, z + o.y))
	return Transform3D(Basis(Vector3.UP, rot * PI * 0.25), Vector3(x, h, z))


## Zäune, Mauern und Schmuck des Spielers. Fackel, Laterne und Feuer leuchten bei Nacht.
func _sync_decor() -> void:
	if _decor_rev == game.decor_rev:
		return
	_decor_rev = game.decor_rev
	var seen := {}
	for d in game.decor:
		var id := int(d.id)
		seen[id] = true
		if _decor.has(id):
			continue
		var type := str(d.type)
		var mi := MeshInstance3D.new()
		mi.mesh = Dekor.dekor_mesh(type, _colors[int(d.p)])
		var glow: Dictionary = Dekor.licht(type)
		mi.material_override = Dekor.material() if glow.is_empty() else Dekor.material_abend()
		mi.transform = decor_xf(type, float(d.x), float(d.z), int(d.rot))
		if not glow.is_empty() and decor_lights() < DECOR_LIGHTS:
			var lamp: OmniLight3D = wetter.lichter.schein(float(glow.energie), float(glow.weite))
			lamp.position = glow.pos
			lamp.light_color = glow.farbe
			mi.add_child(lamp)
		add_child(mi)
		_decor[id] = mi
	for id in _decor.keys():
		if not seen.has(id):
			(_decor[id] as Node3D).queue_free()
			_decor.erase(id)


## Anzahl echter Lichter am Schmuck (begrenzt, der Rest glüht nur).
func decor_lights() -> int:
	var n := 0
	for id in _decor:
		if (_decor[id] as Node).get_child_count() > 0:
			n += 1
	return n


func decor_node(id: int) -> MeshInstance3D:
	return _decor.get(id)


## Was der Abriss am Bodenpunkt träfe: {"k": "d", "id"} (Schmuck), {"k": "w", "c": Zelle} (Weg) oder {}.
func raze_at(at: Vector2, p: int) -> Dictionary:
	var best := {}
	var best_d := 1.4
	for d in game.decor:
		if int(d.p) != p:
			continue
		for pt in game.decor_points(d):
			var dist := at.distance_to(pt) - (0.0 if game.decor_len(str(d.type)) > 0.0 else float(game.decor_spec(str(d.type)).get("r", 1.0)) * 0.5)
			if dist < best_d:
				best_d = dist
				best = {"k": "d", "id": int(d.id), "x": float(d.x), "z": float(d.z)}
	if best.is_empty():
		var c: Vector2i = game.path_cell(at.x, at.y)
		if game.paths.has(c) and int(game.paths[c].p) == p:
			var mid: Vector2 = game.path_mid(c)
			best = {"k": "w", "c": c, "x": mid.x, "z": mid.y}
	return best


const PICK_CAMP_R := 3.5
const PICK_ANIMAL_R := 0.9


## Tier am Boden nahe at ({"k": "t", id, art, hof}; leer: keins). Nur, was der Spieler p sieht.
func animal_at(at: Vector2, p: int) -> Dictionary:
	if leben == null:
		return {}
	var best := -1
	var best_d := 1e9
	# Schafe, die Quellen sind (Wolle), wählt man als Quelle an, nicht als Tier.
	var node_sheep := {}
	for sid in _sheep_life:
		node_sheep[int(_sheep_life[sid])] = int(sid)
	for id in leben.ids():
		if node_sheep.has(id):
			continue
		var o: Vector3 = leben.ort(id)
		var art := str(leben.art_von(id))
		if o.y > ground(o.x, o.z) + 1.2 or str(TierArt.modul(art).resource_path).ends_with("tier_insekt.gd"):
			continue
		var d := at.distance_to(Vector2(o.x, o.z)) - TierArt.laenge(art) * 0.4
		if d < PICK_ANIMAL_R and d < best_d and game.explored(p, o.x, o.z):
			best_d = d
			best = id
	if best < 0:
		return {}
	var hof := false
	for k in _farm:
		if (_farm[k] as Array).has(best):
			hof = true
	return {"k": "t", "id": best, "art": str(leben.art_von(best)), "hof": hof}


## Was an einer Stelle zum Anwählen liegt, das kein Ziel für Arbeiter ist (Auswahl-System): eigenes Schmuckteil
## oder eigene Wegkachel (wie beim Abreißen), sonst sichtbares Beiwerk der Landschaft ({"k": "p", x, z, typ}).
func pick_at(at: Vector2, p: int) -> Dictionary:
	# Mauerecke: vor allem anderen, sie steht über den Enden ihrer Abschnitte.
	for c in _corners_of(p):
		if at.distance_to(Vector2(float(c.x), float(c.z))) < CORNER_PICK:
			return corner_pick(c)
	var own := raze_at(at, p)
	if not own.is_empty():
		return own
	# Haus eines Nachbarn (erkundet): nur ansehen.
	for b in game.buildings:
		if int(b.p) != p and at.distance_to(Vector2(b.x, b.z)) < float(game.btype(b).radius) and game.explored(p, float(b.x), float(b.z)):
			return {"k": "f", "id": int(b.id)}
	# Räuberlager (erkundet).
	for c in game.camps:
		if not bool(c.gone) and at.distance_to(Vector2(c.x, c.z)) < PICK_CAMP_R and game.explored(p, float(c.x), float(c.z)):
			return {"k": "c", "id": int(c.id)}
	# Tiere am Boden (erkundet; Vögel in der Luft und Insekten nicht).
	var animal := animal_at(at, p)
	if not animal.is_empty():
		return animal
	var best := {}
	var best_d := 1e9
	for pr in props:
		if not bool(pr.get("free", true)) or bool(pr.get("veiled", false)):
			continue
		var d := at.distance_to(pr.at) - float(pr.r) * 0.6
		if d < 0.8 and d < best_d:
			best_d = d
			best = {"k": "p", "x": (pr.at as Vector2).x, "z": (pr.at as Vector2).y, "typ": str(pr.typ)}
	return best


## So nah (m) am Fuß des Eckpfeilers gilt eine Bodenstelle als die Ecke.
const CORNER_PICK := 0.8
## Um den Pfeiler herum trifft der Zeiger im Bild so weit (Bildpunkte), höchstens aber so weit wie CORNER_MAX am Boden:
## Weit herausgezoomt bleiben die Abschnitte daneben wählbar.
const CORNER_PX := 14.0
const CORNER_PX_TOUCH := 22.0
const CORNER_MAX := 1.4
var _corners := {}
var _corners_rev := -1


## Mauerecken von p (DGame.wall_corners), einmal je Änderung des Spiels gerechnet.
func _corners_of(p: int) -> Array:
	var rev := game.rev * 4096 + game.buildings.size()
	if _corners_rev != rev:
		_corners_rev = rev
		_corners = {}
	if not _corners.has(p):
		_corners[p] = game.wall_corners(p)
	return _corners[p]


func corner_pick(c: Dictionary) -> Dictionary:
	return {"k": "e", "x": float(c.x), "z": float(c.z), "typ": str(c.type)}


## Mauerecke von p, auf deren Pfeiler der Bildpunkt px zeigt ({} = keine). Steht ein Haus oder Turm davor, gilt das.
func corner_at_screen(px: Vector2, p: int, v := 0, touch := false) -> Dictionary:
	var cam := view_camera(v)
	if cam == null:
		return {}
	var best := {}
	var best_d := INF
	for c in _corners_of(p):
		var at := Vector2(float(c.x), float(c.z))
		var foot := Vector3(at.x, ground(at.x, at.y), at.y)
		if cam.is_position_behind(foot):
			continue
		var top := _post_mesh(str(c.type)).get_aabb().end.y
		var a := screen_of(at, 0.0, v)
		var b := screen_of(at, top, v)
		var metre := cam.unproject_position(foot + cam.global_transform.basis.x).distance_to(a)
		var reach := clampf(CORNER_PX_TOUCH if touch else CORNER_PX, metre * 0.6, maxf(metre * CORNER_MAX, metre * 0.6))
		var d := px.distance_to(Geometry2D.get_closest_point_to_segment(px, a, b))
		if d < reach and d < best_d:
			best_d = d
			best = c
	if best.is_empty():
		return {}
	var up := building_at_screen(px, p, v)
	if not up.is_empty() and not game.is_wall(str(game.building(int(up.id)).type)):
		var there := Vector3(float(best.x), ground(float(best.x), float(best.z)), float(best.z))
		if float(up.depth) < cam.project_ray_origin(px).distance_to(there) - 1.0:
			return {}
	return corner_pick(best)


## Anzahl der gelegten Wegkacheln (Test; ohne die Trampelpfade).
func path_tiles() -> int:
	return 0 if _paths == null else _paths.get_child_count() - (1 if _trail_node != null and is_instance_valid(_trail_node) and _trail_node.get_parent() == _paths else 0)


## Anzahl der Trampelpfade (Test).
func trail_count() -> int:
	return _trail_n


## Kantenlänge der Dreiecke im Wasser: Anteil am Halbmesser, dazu kleinster und größter Wert (m).
const WATER_STEP_SHARE := 0.2
const WATER_STEP := Vector2(1.1, 2.4)
static var _water_mat: ShaderMaterial = null


static func water_material() -> ShaderMaterial:
	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = preload("res://scripts/dorf/look_wasser.gdshader")
	return _water_mat


## Wie das Teichwasser, dazu eine Brandung: heller Schaum mit fester Kante, der am Strand auf und ab läuft.
const SURF := {"saum": Color("#f3f3e4"), "saum_staerke": 0.8, "saum_tiefe": 0.13, "saum_hub": 0.06, "saum_kante": 0.75,
	"saum_versatz": 0.35, "satt_ab": 0.8}
static var _sea_mat: ShaderMaterial = null


static func sea_material() -> ShaderMaterial:
	if _sea_mat == null:
		_sea_mat = ShaderMaterial.new()
		_sea_mat.shader = water_material().shader
		for k: String in SURF:
			_sea_mat.set_shader_parameter(k, SURF[k])
	return _sea_mat


## Meer: so viele Strahlen rings um die Insel, erste Ringbreite (m) und um wie viel jeder Ring nach außen breiter wird.
const SEA_RAYS := 180
const SEA_RING := 2.5
const SEA_RING_GROW := 1.25
## Schrittweite (m) bei der Suche nach dem Ufer, danach meterweise genau.
const SEA_SEEK := 5.0
## Ab diesem Unterschied (m) zwischen zwei Strahlen gilt das Ufer als Sprung.
const SEA_JUMP := 5.0
## So weit (m) reicht das Wasser unter den Strand, und so viel Tiefe zeigt es je Meter Abstand zum Ufer.
const SEA_UNDER := 4.0
const SEA_DEPTH := 0.12


## Meer als Ringe, die der Küste folgen: am Ufer kleine Dreiecke, zum Horizont große. Unter der Insel liegt kein Wasser.
func _sea_mesh() -> ArrayMesh:
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 1
	var ufer := PackedFloat32Array()
	for k in SEA_RAYS:
		var strahl := Vector2.from_angle(TAU * k / SEA_RAYS)
		var ab := 0.0
		while ab < game.half and not game.at_sea(strahl.x * ab, strahl.y * ab):
			ab += SEA_SEEK
		while ab > 0.0 and game.at_sea(strahl.x * (ab - 1.0), strahl.y * (ab - 1.0)):
			ab -= 1.0
		ufer.append(ab)
	# Seitlich verschoben wird nur, wo die Küste ruhig verläuft: An Sprüngen würden sich die Dreiecke sonst überschlagen.
	var seitlich := PackedFloat32Array()
	for k in SEA_RAYS:
		var sprung := maxf(absf(ufer[k] - ufer[k - 1]), absf(ufer[k] - ufer[(k + 1) % SEA_RAYS]))
		seitlich.append(0.3 * clampf(1.0 - sprung / SEA_JUMP, 0.0, 1.0))
	var ringe: Array[PackedVector2Array] = []
	var tiefen: Array[PackedFloat32Array] = []
	var draussen := -SEA_UNDER
	var breite := SEA_RING
	while true:
		var ring := PackedVector2Array()
		var tief := PackedFloat32Array()
		var letzter := draussen > game.half * 3.0
		for k in SEA_RAYS:
			var winkel := k + (0.0 if letzter or ringe.is_empty() else zufall.randf_range(-1.0, 1.0) * seitlich[k])
			var ab := ufer[k] + draussen + (0.0 if ringe.is_empty() else zufall.randf_range(-0.3, 0.3) * breite)
			var p := Vector2.from_angle(TAU * winkel / SEA_RAYS) * maxf(ab, 0.0)
			ring.append(p)
			tief.append(-game.shore(p.x, p.y) * SEA_DEPTH)
		ringe.append(ring)
		tiefen.append(tief)
		if letzter:
			break
		draussen += breite
		breite *= SEA_RING_GROW
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in ringe.size() - 1:
		for k in SEA_RAYS:
			var n := (k + 1) % SEA_RAYS
			# Ecken als [Ring, Strahl]; die Schräge wechselt, damit kein Streifenmuster entsteht. Wo die Küste stark
			# springt, klappt mit einer der beiden Schrägen ein Dreieck um: dann gilt die andere.
			var a := ringe[r][k]
			var b := ringe[r + 1][k]
			var c := ringe[r + 1][n]
			var d := ringe[r][n]
			var erste_geht := (b - a).cross(c - a) > 0.0 and (c - a).cross(d - a) > 0.0
			var zweite_geht := (b - a).cross(d - a) > 0.0 and (b - d).cross(c - d) > 0.0
			var viereck := [[r, k], [r + 1, k], [r + 1, n], [r, k], [r + 1, n], [r, n]]
			if zweite_geht and ((r + k) % 2 == 1 or not erste_geht):
				viereck = [[r, k], [r + 1, k], [r, n], [r, n], [r + 1, k], [r + 1, n]]
			var ton := 0.0
			for e in 6:
				if e % 3 == 0:
					ton = zufall.randf()
				var p: Vector2 = ringe[viereck[e][0]][viereck[e][1]]
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(tiefen[viereck[e][0]][viereck[e][1]], ton))
				st.add_vertex(Vector3(p.x, 0.0, p.y))
	return st.commit()


## Runde Wasserfläche um c mit `ecken` Kanten, innen ein unregelmäßiges Dreiecksnetz. Jede Ecke trägt ihre Wassertiefe
## (UV.x), jedes Dreieck eine Zufallszahl (UV.y), siehe look_wasser.gdshader.
func _water_mesh(c: Vector2, radius: float, level: float, ecken: int) -> ArrayMesh:
	var zufall := RandomNumberGenerator.new()
	zufall.seed = hash(c)
	var schritt := clampf(radius * WATER_STEP_SHARE, WATER_STEP.x, WATER_STEP.y)
	var punkte := PackedVector2Array()
	for k in ecken:
		punkte.append(Vector2.from_angle(TAU * k / ecken) * radius)
	var n := ceili(radius / schritt) + 1
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var p := Vector2(i + 0.5 * absi(j % 2), j * 0.866) * schritt
			p += Vector2.from_angle(zufall.randf() * TAU) * schritt * 0.28
			if p.length() < radius - schritt * 0.6:
				punkte.append(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var netz := Geometry2D.triangulate_delaunay(punkte)
	for k in range(0, netz.size(), 3):
		var drei: Array[Vector2] = [punkte[netz[k]], punkte[netz[k + 1]], punkte[netz[k + 2]]]
		if (drei[1] - drei[0]).cross(drei[2] - drei[0]) < 0.0:
			drei.reverse()
		var ton := zufall.randf()
		for p in drei:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(level - game.height(c.x + p.x, c.y + p.y), ton))
			st.add_vertex(Vector3(p.x, 0.0, p.y))
	return st.commit()


## Teiche: eine flache Wasserfläche (Farben in look_wasser.gdshader) knapp unter dem niedrigsten Ufer, dazu
## ein paar Schilfhalme am Rand. Das Gelände darunter ist zur Mulde abgesenkt (d_game.gd _gen_height).
func _build_ponds() -> void:
	if game._coast > 0.0:
		# Meer rings um die Insel: eine Fläche auf Meereshöhe bis weit über den Rand der Welt (Horizont).
		var sea := MeshInstance3D.new()
		sea.name = "Meer"  # i18n: aus
		sea.mesh = _sea_mesh()
		sea.material_override = sea_material()
		sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sea.position = Vector3(0.0, DGame.SEA_LEVEL, 0.0)
		add_child(sea)
	for pt in game.patches:
		if str(pt.kind) != "teich":
			continue
		var c := Vector2(pt.x, pt.z)
		var wr := float(pt.r) * DGame.POND_WATER
		var level := 1e9
		for k in 16:
			var o := c + Vector2.from_angle(TAU * k / 16.0) * wr * 1.02
			level = minf(level, game.height(o.x, o.y))
		# See: Der Spiegel steht fest (knapp unter dem niedrigsten Ufer), die Fläche reicht bis ans Ufer.
		var lake := game.lake_level(pt)
		if not is_nan(lake):
			level = lake + 0.08
			wr = float(pt.r) * 1.02
		var water := MeshInstance3D.new()
		water.name = "Teich"  # i18n: aus
		water.mesh = _water_mesh(c, wr * 1.04, level - 0.06, 14 if is_nan(lake) else 48)
		water.material_override = water_material()
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.position = Vector3(c.x, level - 0.06, c.y)
		add_child(water)


func _walkable(x: float, z: float) -> bool:
	if absf(x) > game.half - 3.0 or absf(z) > game.half - 3.0:
		return false
	if game.in_pond(x, z, 0.3) or game.in_camp(x, z, 0.5):
		return false
	for b in game.buildings:
		if Vector2(x, z).distance_to(Vector2(b.x, b.z)) < float(game.btype(b).radius) + 0.8:
			return false
	return true


func _build_animals() -> void:
	leben = TierLeben.new()
	leben.name = "Tiere"  # i18n: aus
	leben.keim = absi(int(game.seed_value)) % 9973 + 1
	leben.boden = func(x, z): return ground(x, z)
	leben.begehbar = func(x, z): return _walkable(x, z)
	# Auf dem Teich schwimmen Ente, Erpel und Gans.
	leben.wasser = func(x, z): return game.in_pond(x, z, -0.6)
	add_child(leben)
	var lehm := 0
	for pt in game.patches:
		var kind := str(pt.kind)
		var mid := Vector3(pt.x, 0.0, pt.z)
		if kind in ["fels", "korn", "heide", "wiese"]:
			for lid in leben.besiedle(kind, mid, float(pt.r) * 0.8, 0.7):
				# Schafe auf der Heide sind die scherbaren Quellen (unten); keine zweite Herde, die man nicht scheren kann.
				if str(leben.art_von(lid)) in SHEEP_KEYS:
					leben.entferne(lid)
		elif kind == "teich":
			leben.besiedle("teich", mid, float(pt.r) + 2.5, 0.8)
		elif kind == "lehm":
			# Lehmgrube: je Grube zwei Arten der Bibliothek im Wechsel (Kaninchen, Wiesel, Krähe, Igel).
			var arten: Array = TierArt.BIOM.get("lehm", [])
			for j in mini(2, arten.size()):
				leben.tier(str(arten[(lehm + j) % arten.size()]), mid + Vector3(j * 2.0 - 1.0, 0.0, 1.0), float(pt.r) * 0.8)
			lehm += 2
	# Wild im Wald: feste Stellen rund um die Lichtung, dort wo wirklich Wald steht.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var placed := 0
	for k in 200:
		if placed >= WILD_SPOTS:
			break
		var at := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, game.half - 20.0)
		if game.biome_at(at.x, at.y) == "wald":
			leben.besiedle("wald", Vector3(at.x, 0.0, at.y), 12.0, 0.6)
			placed += 1
	# Die scherbaren Schafe der Heide.
	for sid in _sheep:
		_sheep_look(game.nodes[int(sid)])


## Hoftiere ziehen ein, sobald Acker oder Pferch stehen.
func _sync_farm() -> void:
	for b in game.buildings:
		var id := int(b.id)
		if _farm.has(id) or not bool(b.done):
			continue
		if not FARM_ANIMALS.has(str(b.type)):
			continue
		var at := Vector3(b.x, 0.0, b.z)
		var r := float(game.btype(b).radius)
		var ids: Array = []
		var k := 0
		# Jede Art auf ihrer Seite des Hauses (fester Winkel, gleiche Lage bei allen).
		for e in FARM_ANIMALS[str(b.type)]:
			if _tree_low and str(e[0]) in FARM_RICH:
				k += 1
				continue
			var side := Vector3.FORWARD.rotated(Vector3.UP, k * 2.4 + id * 0.7) * (r + float(e[3]))
			if e[2]:
				ids.append_array(leben.rudel(str(e[0]), at + side, 3.0, int(e[1])))
			else:
				for n in int(e[1]):
					ids.append(leben.tier(str(e[0]), at + side + Vector3(n * 0.8, 0, 0), r + 3.0))
			k += 1
		_farm[id] = ids


func _sync_buildings() -> void:
	_sync_props()
	var seen := {}
	for b in game.buildings:
		var id := int(b.id)
		seen[id] = true
		var e: Dictionary = _built.get(id, {})
		var fresh := e.is_empty()
		if e.is_empty():
			var root := Node3D.new()
			# Das Haus steht auf dem höchsten Punkt seines Platzes; ein Fundament füllt bis zum tiefsten (nichts schwebt,
			# keine Ecke steckt im Hang).
			var span := site_span(str(b.type), float(b.x), float(b.z), int(b.rot))
			root.position = Vector3(b.x, span.y, b.z)
			root.rotation.y = int(b.rot) * PI * 0.25
			root.visible = building_open(b)
			add_child(root)
			var fp := footprint(str(b.type))
			var slab := Vector3(fp.x, span.y - span.x + 0.7, fp.y)
			var base := root.transform * Transform3D(Basis.from_scale(slab), Vector3(0, -slab.y * 0.5 + 0.06, 0))
			var body := MeshInstance3D.new()
			body.mesh = building_mesh(str(b.type), _colors[int(b.p)])
			body.material_override = Dekor.material_abend()
			if not bool(b.done):
				# Im Bau wächst das Haus von unten nach oben: Alles über der Bauhöhe bleibt unsichtbar.
				var rising := ShaderMaterial.new()
				rising.shader = _site_shader()
				body.material_override = rising
			root.add_child(body)
			var scaf := MeshInstance3D.new()
			scaf.mesh = DMesh.scaffold(float(game.btype(b).radius))
			scaf.material_override = _plain
			root.add_child(scaf)
			e = {"root": root, "body": body, "scaf": scaf, "base": base, "done": false, "pop": 1.0}
			_built[id] = e
			_base_show(id)
		var done := bool(b.done)
		if done and int(e.get("lvl", 1)) != game.level(b):
			# Ausgebaut: das Modell der Stufe (Hütte → Wohnhaus), so verkleinert, dass es auf demselben Platz bleibt.
			e.lvl = game.level(b)
			var look := level_look(b)
			(e.body as MeshInstance3D).mesh = level_mesh(b)
			if has_ausbau(str(b.type)):
				# Die Bibliothek baut jede Stufe auf dem Platz der Art: kein Verkleinern, kein Wachsen (up.scale, up.look
				# gelten nur noch für Arten ohne eigene Ausbau-Modelle).
				look = str(b.type)
				e.k = 1.0
			else:
				e.k = minf(1.0, Gebaeude.radius(str(b.type)) / Gebaeude.radius(look)) if look != str(b.type) and Gebaeude.ARTEN.has(look) else 1.0
				var sc = (game.btype(b).get("up", {}) as Dictionary).get("scale")
				if sc is Array and game.level(b) - 1 < (sc as Array).size():
					e.k = float(sc[game.level(b) - 1])
			_place_smoke(e, look, game.level(b))
			_umbau_end(e)
			if not fresh:
				e.pop = 0.0
				puff((e.root as Node3D).position + Vector3(0, 0.6, 0), Color("#d8c9a6"), 14)
		var full := maxf(1.0, float(game.btype(b).work))
		var grown := 1.0 if done else clampf(1.0 - float(b.work) / full, 0.0, 1.0)
		(e.scaf as MeshInstance3D).visible = not done
		var body_mi := e.body as MeshInstance3D
		if done and not bool(e.done):
			e.done = true
			e.pop = 0.0 if body_mi.material_override != Dekor.material_abend() else 1.0
			if float(e.pop) == 0.0:
				puff((e.root as Node3D).position + Vector3(0, 0.6, 0), Color("#d8c9a6"), 14)
			body_mi.material_override = Dekor.material_abend()
			wetter.belege(body_mi)
			_place_smoke(e, str(b.type) if has_ausbau(str(b.type)) else level_look(b), game.level(b))
			# Fackeln am Dorfplatz und an den großen Häusern: Sie brennen von selbst, wenn es dunkel wird.
			if _torches < TORCHES and str(b.type) in ["dorfplatz", "kaserne", "lager", "schmiede"]:
				_torches += 1
				var torch: Node3D = wetter.lichter.fackel()
				var fp2 := footprint(str(b.type))
				torch.position = Vector3(fp2.x * 0.5 + 0.3, 0.0, fp2.y * 0.5 + 0.3)
				(e.root as Node3D).add_child(torch)
		elif not done:
			var top := body_mi.mesh.get_aabb().end.y
			(body_mi.material_override as ShaderMaterial).set_shader_parameter("cut", 0.25 + (top - 0.2) * grown)
		if done:
			_umbau_tick(b, e)
		# Fertig federt das Haus einmal kurz nach.
		var bounce := 1.0
		if float(e.pop) < 1.0:
			bounce = 1.0 + 0.12 * sin(float(e.pop) * PI) * (1.0 - float(e.pop))
		body_mi.scale = Vector3.ONE * bounce * float(e.get("k", 1.0)) * (1.0 + POKE_SCALE * poke_of_building(id))
	for id in _built.keys():
		if not seen.has(id):
			(_built[id].root as Node3D).queue_free()
			_dense_set(_bases, id, HIDDEN)
			_built.erase(id)
			_smoke_dirty = true
	_sync_smoke()


## Ausbau mit Bauzeit (das Rathaus): Die nächste Stufe wächst als eigenes Modell von unten durch die alte (Schnitt bis
## hoehe_ausbau), mit Gerüst; ist die Zeit um, tauscht _sync_buildings das Modell (upgraded).
const UMBAU_GROW := 1.015


func _umbau_tick(b: Dictionary, e: Dictionary) -> void:
	var until := game.upgrading(b)
	var type := str(b.type)
	if until <= 0 or not has_ausbau(type) or game.level(b) >= Gebaeude.max_ausbau(type):
		_umbau_end(e)
		return
	var next := game.level(b) + 1
	var mi: MeshInstance3D = e.get("umbau")
	if mi == null or int(e.get("umbau_lvl", 0)) != next:
		_umbau_end(e)
		mi = MeshInstance3D.new()
		mi.name = "Umbau"  # i18n: aus
		mi.mesh = level_mesh(b, next)
		var mat := ShaderMaterial.new()
		mat.shader = _site_shader()
		mi.material_override = mat
		mi.scale = Vector3.ONE * UMBAU_GROW
		(e.root as Node3D).add_child(mi)
		e.umbau = mi
		e.umbau_lvl = next
	var full := maxf(1.0, float(game.upgrade_ticks(b)))
	var grown := clampf(1.0 - float(until - game.tick) / full, 0.0, 1.0)
	var top := Gebaeude.hoehe_ausbau(type, _colors[int(b.p)], next)
	(mi.material_override as ShaderMaterial).set_shader_parameter("cut", 0.25 + (top - 0.2) * grown)
	(e.scaf as MeshInstance3D).visible = true


func _umbau_end(e: Dictionary) -> void:
	var mi: MeshInstance3D = e.get("umbau")
	if mi != null:
		mi.queue_free()
		e.erase("umbau")
		e.erase("umbau_lvl")


static var _site: Shader = null


## Licht beim Vorwärmen: so schwach, dass man es nicht sieht, und so weit, dass es alles im ersten Bild erreicht.
const WARM_GLOW := 0.001
const WARM_REACH := 80.0


## Die erste Baustelle, der erste Kaminrauch und die erste Staubwolke sollen nicht ruckeln: Ihre Shader werden schon beim
## Aufbau der Welt einmal (winzig, unter dem Boden am Dorfplatz) gezeichnet und nach ein paar Bildern wieder entfernt.
## Im Browser hielt der erste Rauch das Bild sonst fast zwei Sekunden an, der erste Regen über sechs: Dann kommen die
## nasse Decke und die Tropfen dazu, und mit den ersten Lichtern im Dunkeln braucht jedes Material eine zweite Fassung.
func _prewarm_shaders() -> void:
	var warm := Node3D.new()
	warm.name = "Vorwaermen"  # i18n: aus
	var site := MeshInstance3D.new()
	site.mesh = BoxMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = _site_shader()
	site.material_override = mat
	site.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warm.add_child(site)
	var smoke := Rauch.new()
	smoke.setze(PackedVector3Array([Vector3.ZERO]))
	warm.add_child(smoke)
	var dust := _particles(Color.WHITE, 2, 1.0)
	dust.local_coords = true
	dust.gravity = Vector3.ZERO
	warm.add_child(dust)
	var rain := MeshInstance3D.new()
	rain.mesh = BoxMesh.new()
	rain.material_override = wetter.regen.material
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warm.add_child(rain)
	var pond := MeshInstance3D.new()
	pond.mesh = BoxMesh.new()
	pond.material_override = water_material()
	pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warm.add_child(pond)
	var wet := MeshInstance3D.new()
	wet.mesh = BoxMesh.new()
	var wet_many := MultiMeshInstance3D.new()
	wet_many.multimesh = MultiMesh.new()
	wet_many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	wet_many.multimesh.mesh = BoxMesh.new()
	wet_many.multimesh.instance_count = 1
	wet_many.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	for node: GeometryInstance3D in [wet, wet_many]:
		node.material_override = _plain
		node.material_overlay = wetter.decke.materialien[0]
		warm.add_child(node)
	var at: Vector2 = game.players[0].start if not game.players.is_empty() else Vector2.ZERO
	# Ein Licht ohne sichtbaren Schein über allem, was am Anfang im Bild ist.
	var glow := OmniLight3D.new()
	glow.light_energy = WARM_GLOW
	glow.omni_range = WARM_REACH
	glow.top_level = true
	glow.position = Vector3(at.x, 5.0, at.y)
	warm.add_child(glow)
	warm.position = Vector3(at.x, -0.3, at.y)
	warm.scale = Vector3.ONE * 0.05
	add_child(warm)
	if is_inside_tree():
		get_tree().create_timer(1.0).timeout.connect(warm.queue_free)
	else:
		warm.tree_entered.connect(func(): warm.get_tree().create_timer(1.0).timeout.connect(warm.queue_free), CONNECT_ONE_SHOT)


static func _site_shader() -> Shader:
	if _site == null:
		_site = Shader.new()
		_site.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform float cut = 100.0;
varying float model_y;
varying vec3 tint;
void vertex() {
	model_y = VERTEX.y;
	vec3 c3 = COLOR.rgb;
	tint = mix(pow((c3 + vec3(0.055)) / 1.055, vec3(2.4)), c3 / 12.92, lessThan(c3, vec3(0.04045)));
}
void fragment() {
	if (model_y > cut) {
		discard;
	}
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
"""
	return _site


# --- Zeiger, Grundriss ------------------------------------------------------------

func _build_marker() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#ecd08f")
	glow.emission_enabled = true
	glow.emission = Color("#ecd08f")
	glow.emission_energy_multiplier = 0.8
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.no_depth_test = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var marker := MeshInstance3D.new()
	marker.mesh = DMesh.ring(1.0, 0.12)
	marker.material_override = glow
	marker.visible = false
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)
	var g := Node3D.new()
	g.visible = false
	add_child(g)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	# Der Geist steht immer über dem Nebel (das Nebelnetz liegt 7,5 über dem Boden und schreibt Tiefe): nach ihm
	# gezeichnet, ohne Tiefentest, mit Rückseiten weg, damit er sich nicht selbst durchscheint.
	mat.render_priority = GHOST_PRIORITY
	mat.no_depth_test = true
	var mesh := MeshInstance3D.new()
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mesh)
	var ring := MeshInstance3D.new()
	ring.material_override = glow.duplicate()
	(ring.material_override as StandardMaterial3D).render_priority = GHOST_PRIORITY
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(ring)
	_cursors.append({"marker": marker, "ghost": g, "mesh": mesh, "ring": ring, "mat": mat})
	if _cursors.size() == 1:
		_marker = marker
		_ghost = g
		_ghost_mesh = mesh
		_ghost_ring = ring
		_ghost_mat = mat


## Zeiger des Blicks v (legt ihn beim ersten Mal an).
func _cursor(v: int) -> Dictionary:
	while _cursors.size() <= v:
		_build_marker()
	return _cursors[v]


## Goldener Ring um das Ziel unter dem Zeiger ("" blendet ihn aus). v = Blick (geteilter Bildschirm).
func mark(tk: String, t: int, v := 0) -> void:
	var marker: MeshInstance3D = _cursor(v).marker
	if tk == "" or t < 0:
		marker.visible = false
		return
	var at := game.target_pos(tk, t)
	var r := game.target_radius(tk, t) + 0.35
	marker.visible = true
	marker.position = Vector3(at.x, ground(at.x, at.y) + 0.25, at.y)
	marker.scale = Vector3(r, 1, r)


## Derselbe Ring um eine freie Stelle (Mauerecke).
func mark_spot(at: Vector2, r: float, v := 0) -> void:
	var marker: MeshInstance3D = _cursor(v).marker
	marker.visible = true
	marker.position = Vector3(at.x, ground(at.x, at.y) + 0.25, at.y)
	marker.scale = Vector3(r, 1, r)


# --- Mauern verbinden ------------------------------------------------------------------

var _posts_root: Node3D
var _posts_key := ""
var _post_meshes := {}
var _line_root: Node3D
var _line_mats: Array = []
var _line_meshes := {}


## Pfeiler an Enden, Ecken, T und Kreuzungen der Mauern (DGame.wall_joints): Die Linie schließt sich sichtbar.
func _sync_posts() -> void:
	var joints := game.wall_joints()
	var key := str(joints)
	if key == _posts_key:
		return
	_posts_key = key
	if _posts_root == null:
		_posts_root = Node3D.new()
		_posts_root.name = "Pfeiler"  # i18n: aus
		add_child(_posts_root)
	for ch in _posts_root.get_children():
		ch.queue_free()
	for j in joints:
		var mi := MeshInstance3D.new()
		mi.mesh = _post_mesh(str(j.type))
		mi.material_override = _plain
		mi.position = Vector3(float(j.x), ground(float(j.x), float(j.z)), float(j.z))
		_posts_root.add_child(mi)


## Pfeiler je Mauerart: an der Palisade ein dicker Stamm mit Spitze, an der Steinmauer ein Steinpfeiler mit Deckplatte,
## je etwas höher und breiter als die Mauer.
func _post_mesh(type: String) -> Mesh:
	if _post_meshes.has(type):
		return _post_meshes[type]
	var wall_h := building_mesh(type, Color.WHITE).get_aabb().end.y
	var thick := game.wall_thick(type)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if type.begins_with("palisade"):
		var h := wall_h + 0.25
		DMesh.add(st, DMesh.cyl(thick * 0.42, thick * 0.48, h, 7), DMesh.at(0, h * 0.5, 0), DMesh.WOOD_LIGHT.darkened(0.12))
		DMesh.add(st, DMesh.cyl(0.0, thick * 0.42, 0.4, 7), DMesh.at(0, h + 0.22, 0), DMesh.WOOD_LIGHT)
	else:
		var h2 := wall_h + 0.3
		var w := thick * 1.25
		DMesh.add(st, DMesh.box(Vector3(w, h2, w)), DMesh.at(0, h2 * 0.5, 0), Color("#b9b3a6"))
		DMesh.add(st, DMesh.box(Vector3(w + 0.22, 0.16, w + 0.22)), DMesh.at(0, h2 + 0.08, 0), Color("#9e978a"))
	st.generate_normals()
	var mesh := st.commit()
	_post_meshes[type] = mesh
	return mesh


## Vorschau einer gezogenen Mauerlinie: je Abschnitt ein Geist, grün, wo er geht, rot, wo nicht (leer blendet aus).
func ghost_line(type: String, segs: Array, oks: Array, p := 0) -> void:
	if _line_root == null:
		_line_root = Node3D.new()
		_line_root.name = "Mauerlinie"  # i18n: aus
		add_child(_line_root)
		for ok in [true, false]:
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			mat.roughness = 1.0
			mat.render_priority = GHOST_PRIORITY
			mat.no_depth_test = true
			mat.albedo_color = Color(0.85, 1.0, 0.8, 0.72) if ok else Color(1.0, 0.55, 0.45, 0.6)
			_line_mats.append(mat)
	var kids := _line_root.get_children()
	while kids.size() < segs.size():
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_line_root.add_child(mi)
		kids.append(mi)
	var mkey := "%s:%d" % [type, p]
	if type != "" and not _line_meshes.has(mkey):
		_line_meshes[mkey] = building_mesh(type, _colors[p])
	for i in kids.size():
		var mi: MeshInstance3D = kids[i]
		mi.visible = i < segs.size()
		if not mi.visible:
			continue
		var sg: Dictionary = segs[i]
		mi.mesh = _line_meshes[mkey]
		mi.material_override = _line_mats[0 if bool(oks[i]) else 1]
		mi.position = Vector3(float(sg.x), site_span(type, float(sg.x), float(sg.z), int(sg.rot)).y + 0.03, float(sg.z))
		mi.rotation = Vector3(0, int(sg.rot) * PI * 0.25, 0)


## Grundriss und Vorschau beim Bauen: grünlich, wenn es geht, rötlich, wenn nicht ("" blendet aus).
func ghost(type: String, at := Vector2.ZERO, rot := 0, ok := true, p := 0, v := 0, house := false) -> void:
	var cur := _cursor(v)
	var g_node: Node3D = cur.ghost
	var g_mesh: MeshInstance3D = cur.mesh
	var g_ring: MeshInstance3D = cur.ring
	var g_mat: StandardMaterial3D = cur.mat
	if type == "":
		g_node.visible = false
		return
	g_node.visible = true
	g_node.transform = Transform3D.IDENTITY
	g_mesh.transform = Transform3D.IDENTITY
	g_mat.albedo_color = Color(0.85, 1.0, 0.8, 0.72) if ok else Color(1.0, 0.55, 0.45, 0.6)
	var r := 1.0
	if type == "abriss":
		# Abriss: nur der Ring, rot über dem Teil, das weicht.
		g_mesh.mesh = null
		g_node.position = Vector3(at.x, ground(at.x, at.y) + 0.05, at.y)
		r = 1.6
	elif not house and not game.decor_spec(type).is_empty():
		var spec: Dictionary = game.decor_spec(type)
		if bool(spec.get("path", false)):
			g_mesh.mesh = Dekor.dekor_mesh(type + "_gerade" if Dekor.WEG_ARTEN.has(type) else type)
			var txf := tile_xf(at, rot * PI * 0.5 if Dekor.WEG_ARTEN.has(type) else 0.0)
			g_node.position = txf.origin + Vector3(0, 0.04, 0)
			g_mesh.basis = txf.basis
			r = PATH_CELL * 0.62
		else:
			g_mesh.mesh = Dekor.dekor_mesh(type, _colors[p])
			var dxf := decor_xf(type, at.x, at.y, rot)
			g_node.position = dxf.origin + Vector3(0, 0.03, 0)
			g_mesh.basis = dxf.basis
			r = maxf(0.7, float(spec.get("r", 1.0)))
	else:
		var top := ground(at.x, at.y) if type == "banner" else site_span(type, at.x, at.y, rot).y
		g_node.position = Vector3(at.x, top + 0.03, at.y)
		g_mesh.mesh = building_mesh(type, _colors[p])
		g_mesh.rotation.y = rot * PI * 0.25
		r = float(game.cfg.guard.ring) + 0.8 if type == "banner" else float(game.cfg.buildings[type].radius)
	if g_ring.mesh == null:
		g_ring.mesh = DMesh.ring(1.0, 0.1)
	g_ring.scale = Vector3(r, 1, r)
	g_ring.position.y = 0.2
	(g_ring.material_override as StandardMaterial3D).albedo_color = Color("#cfe6a6") if ok else Color("#e5927c")
	(g_ring.material_override as StandardMaterial3D).emission = Color("#cfe6a6") if ok else Color("#e5927c")


# --- Kamera -----------------------------------------------------------------------

func clamp_camera() -> void:
	kam.limit = game.play_r - 3.0
	kam.bound()


func _place_camera(snap := false, delta := 0.0) -> void:
	if views.is_empty():
		views = [{"kam": kam, "camera": camera}]
	for view in views:
		var k: DKamera = view.kam
		var cam: Camera3D = view.camera
		k.limit = game.play_r - 3.0
		k.ground = ground
		k.step(delta, snap)
		cam.position = k.eye
		cam.look_at(k.focus, Vector3.UP)


## Verschiebt den Blickpunkt in Blickrichtung (v: x rechts, y nach vorn, in Welteinheiten).
func pan(v: Vector2) -> void:
	kam.limit = game.play_r - 3.0
	kam.pan(v)


## Bodenpunkt unter einem Bildpunkt (Schnitt des Sehstrahls mit dem Gelände); null, wenn der Strahl in den Himmel geht.
func ground_at(screen: Vector2, v := 0) -> Variant:
	var cam := view_camera(v)
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var t := 0.0
	var step := 0.6
	var top: float = game.height_top
	while t < 260.0:
		var p := from + dir * t
		if absf(p.x) > game.half or absf(p.z) > game.half:
			return null
		# Über dem höchsten Punkt trifft der Strahl nie: dieselben Schritte, nur ohne nach dem Boden zu fragen.
		if p.y > top + 0.001:
			t += step
			step = minf(1.5, step * 1.04)
			continue
		if p.y <= ground(p.x, p.z):
			# Feiner nachfassen zwischen den letzten beiden Punkten.
			var lo := maxf(0.0, t - step)
			var hi := t
			for k in 8:
				var mid := (lo + hi) * 0.5
				var q := from + dir * mid
				if q.y <= ground(q.x, q.z):
					hi = mid
				else:
					lo = mid
			var hit := from + dir * hi
			return Vector2(hit.x, hit.z)
		t += step
		step = minf(1.5, step * 1.04)
	return null


## Was am Bodenpunkt liegt: {"tk": "n"/"b", "t": Nummer} oder {} – das nächste Ziel in Griffweite.
func target_at(at: Vector2, reach := 1.2) -> Dictionary:
	var best := {}
	var best_d := 1e9
	for b in game.buildings:
		var d := at.distance_to(Vector2(b.x, b.z)) - float(game.btype(b).radius)
		if d < reach * 0.3 and d < best_d:
			best_d = d
			best = {"tk": "b", "t": int(b.id)}
	if not best.is_empty() and game.is_wall(str(game.building(int(best.t)).type)):
		# Ein Turm auf der Mauer oder an ihrem Ende geht dem Abschnitt vor, wo er steht.
		for b in game.buildings:
			if bool(game.btype(b).get("joins", false)) and at.distance_to(Vector2(b.x, b.z)) < float(game.btype(b).radius):
				best = {"tk": "b", "t": int(b.id)}
				break
	# Nur Quellen in Reichweite (Zellen) und die lebenden Schafe (sie grasen umher), in der Reihenfolge der Liste wie
	# früher: Bei gleichem Abstand gewinnt weiter die kleinere Nummer.
	_node_bins()
	var near: Array = []
	var span := reach + _tb_node_r
	var lo := Vector2i(floori((at.x - span) / TRAIL_BIN), floori((at.y - span) / TRAIL_BIN))
	var hi := Vector2i(floori((at.x + span) / TRAIL_BIN), floori((at.y + span) / TRAIL_BIN))
	for j in range(lo.y, hi.y + 1):
		for i in range(lo.x, hi.x + 1):
			for e in _tb_nodes.get(Vector2i(i, j), []):
				near.append(int(e[0]))
	for id in _sheep_life:
		var k := int(id)
		if k < 0 or k >= game.nodes.size() or int(game.nodes[k].id) != k:
			continue
		# Steht das Schaf selbst nicht in Reichweite, zählt nur seine Stelle, und die liegt in den Zellen oben.
		var lid := int(_sheep_life[id])
		if leben == null or not leben.gibt(lid):
			continue
		var wo: Vector3 = leben.ort(lid)
		if absf(wo.x - at.x) < reach + SHEEP_BODY and absf(wo.z - at.y) < reach + SHEEP_BODY and not near.has(k):
			near.append(k)
	near.sort()
	for k in near:
		var nd: Dictionary = game.nodes[k]
		if int(nd.left) <= 0:
			continue
		var d2 := at.distance_to(Vector2(nd.x, nd.z)) - float(game.cfg.nodes[nd.kind].radius)
		# Ein lebendes Schaf grast um seine Stelle: Es zählt auch dort, wo es gerade steht, mit dem ganzen Körper.
		var lid := int(_sheep_life.get(int(nd.id), -1))
		if lid >= 0 and leben != null and leben.gibt(lid):
			var o: Vector3 = leben.ort(lid)
			d2 = minf(d2, at.distance_to(Vector2(o.x, o.z)) - SHEEP_BODY)
		if d2 < reach and d2 < best_d:
			best_d = d2
			best = {"tk": "n", "t": int(nd.id)}
	return best


## Ab dieser Höhe über dem Fuß (m) trifft der Sichtstrahl ein Gebäude im Bild (building_at_screen).
const TALL_FROM := 1.5


## Gebäude des Volks p, das im Bild unter dem Punkt px steht ({"id", "depth"}; {} = keins): Der Sichtstrahl trifft
## seinen Körper, einen stehenden Zylinder (Grundfläche wie im Spiel, Höhe vom Modell samt Dach). Die Bodenstelle unter
## dem Zeiger liegt bei hohen Gebäuden hinter ihnen (Rathaus, Türme). Bei mehreren das vorderste; depth = Strahlweg.
func building_at_screen(px: Vector2, p: int, v := 0) -> Dictionary:
	var cam := view_camera(v)
	if cam == null:
		return {}
	var o := cam.project_ray_origin(px)
	var d := cam.project_ray_normal(px)
	var d2 := Vector2(d.x, d.z)
	var dd := d2.length_squared()
	if dd < 1e-6:
		return {}
	var best := {}
	for id in _built:
		var e: Dictionary = _built[id]
		var b := game.building(int(id))
		if b.is_empty() or int(b.p) != p or not is_instance_valid(e.get("body")) or not (e.root as Node3D).is_visible_in_tree():
			continue
		var body := e.body as MeshInstance3D
		if body.mesh == null:
			continue
		var box: AABB = body.global_transform * body.get_aabb()
		if game.is_wall(str(b.type)):
			# Mauer: flache Wand statt Zylinder, sonst verdeckt der Abschnitt den Turm, der auf ihm steht.
			var e2 := game.wall_ends(str(b.type), float(b.x), float(b.z), int(b.rot))
			var along: Vector2 = (e2[1] as Vector2) - (e2[0] as Vector2)
			var den := d2.cross(along)
			if absf(den) < 1e-6:
				continue
			var from := (e2[0] as Vector2) - Vector2(o.x, o.z)
			var tw := from.cross(along) / den
			var part := from.cross(d2) / den
			var yw := o.y + d.y * tw
			if tw > 0.0 and part >= 0.0 and part <= 1.0 and yw >= box.position.y + TALL_FROM and yw <= box.end.y \
					and (best.is_empty() or tw < float(best.depth)):
				best = {"id": int(id), "depth": tw}
			continue
		var r := float(game.btype(b).radius) * 0.85
		var rel := Vector2(o.x - float(b.x), o.z - float(b.z))
		var half_b := rel.dot(d2) / dd
		var disc := half_b * half_b - (rel.length_squared() - r * r) / dd
		if disc < 0.0:
			continue
		var t0 := -half_b - sqrt(disc)
		var t1 := -half_b + sqrt(disc)
		if t1 <= 0.0:
			continue
		t0 = maxf(t0, 0.0)
		# Höhe des Strahls beim Eintritt und Austritt; trifft er den Körper zwischen Fuß und Dach?
		# Nur der hohe Teil zählt (ab TALL_FROM über dem Fuß): Unten trifft schon der Boden unter dem Zeiger, und flache
		# Bauten (Acker, Weide) sollen ein Tippen gleich daneben nicht abfangen.
		var y0 := o.y + d.y * t0
		var y1 := o.y + d.y * t1
		if minf(y0, y1) > box.end.y or maxf(y0, y1) < box.position.y + TALL_FROM:
			continue
		if best.is_empty() or t0 < float(best.depth):
			best = {"id": int(id), "depth": t0}
	return best


func screen_of(at: Vector2, up := 0.0, v := 0) -> Vector2:
	return view_camera(v).unproject_position(Vector3(at.x, ground(at.x, at.y) + up, at.y))


# --- Takt -------------------------------------------------------------------------

## budget > 0: neue Trampelpfade nur so lange (µs), der Rest in den nächsten Bildern (Setzen im Spiel); 0 = alles jetzt.
func sync(budget := 0) -> void:
	_sync_buildings()
	_sync_posts()
	_sync_stock()
	_sync_paths(budget)
	_sync_decor()
	_sync_farm()
	_refresh_nodes()


## Gebäude kurz federn lassen, mit Ring am Boden.
func poke_building(id: int) -> void:
	var b: Dictionary = game.building(id)
	if b.is_empty():
		return
	_poke_b[id] = 0.0
	_ping(Vector2(float(b.x), float(b.z)), float(game.btype(b).radius) + 0.3)


## Figur kurz federn und nicken lassen, mit kleinem Ring.
func poke_figure(id: int) -> void:
	var isl: Dictionary = game.islander(id)
	if isl.is_empty():
		return
	_poke_f[id] = 0.0
	_ping(Vector2(float(isl.x), float(isl.z)), 0.75)


## Verlauf des Federns: 0 → 1 → 0 über die Zeit t (0..1).
static func poke_curve(t: float) -> float:
	return sin(PI * clampf(t, 0.0, 1.0))


func poke_of_building(id: int) -> float:
	return poke_curve(float(_poke_b[id])) if _poke_b.has(id) else 0.0


func poke_of_figure(id: int) -> float:
	return poke_curve(float(_poke_f[id])) if _poke_f.has(id) else 0.0


func _ping(at: Vector2, r: float) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r * 0.86
	tm.outer_radius = r
	tm.rings = 24
	tm.ring_segments = 4
	ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = PING_COLOR
	mat.no_depth_test = false
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(1.0, 0.08, 1.0)
	ring.position = Vector3(at.x, ground(at.x, at.y) + 0.08, at.y)
	add_child(ring)
	_pings.append({"node": ring, "t": 0.0})


func _poke_tick(delta: float) -> void:
	for d in [_poke_b, _poke_f]:
		for id in d.keys():
			d[id] = float(d[id]) + delta / POKE_TIME
			if float(d[id]) >= 1.0:
				d.erase(id)
	for k in range(_pings.size() - 1, -1, -1):
		var pg: Dictionary = _pings[k]
		pg.t = float(pg.t) + delta / PING_TIME
		var node: MeshInstance3D = pg.node
		if float(pg.t) >= 1.0:
			node.queue_free()
			_pings.remove_at(k)
			continue
		var grow := 1.0 + 0.45 * float(pg.t)
		node.scale = Vector3(grow, 0.08, grow)
		(node.material_override as StandardMaterial3D).albedo_color.a = PING_COLOR.a * (1.0 - float(pg.t))


func update(alpha: float, delta: float, running: bool) -> void:
	if running:
		_clock += delta
	_poke_tick(delta)
	_treffer_tick(delta)
	for id in _built:
		var e: Dictionary = _built[id]
		if float(e.pop) < 1.0:
			e.pop = minf(1.0, float(e.pop) + delta * 2.2)
	_fall_tick(delta)
	_sync_buildings()
	_sync_paths(TRAIL_BUDGET_USEC)
	_sync_decor()
	Dekor.material_abend().set_shader_parameter("abend", wetter.nacht())
	Dekor.material_abend().set_shader_parameter("fensterlicht",
		1.0 - smoothstep(FENSTER_AN.x, FENSTER_AN.y, wetter.himmel.sonnenhoehe()))
	way_material().albedo_color = Color.WHITE.lerp(WAY_NIGHT, wetter.nacht())
	_trail_look(delta)
	_alpha = alpha
	_update_people(alpha, delta)
	_update_camps(alpha, delta)
	_update_picks()
	_update_fog()
	_graze()
	_fly()
	BiMesh.setze_wind(0.0 if reduced else 1.0)
	if running:
		_weather(delta)
	leben.set_process(running)
	leben.ruhig = reduced
	# Ein Feld für alle Bilder (keine neue Liste je Bild).
	_near.resize(game.islanders.size())
	for i in game.islanders.size():
		var isl: Dictionary = game.islanders[i]
		_near[i] = Vector3(isl.x, 0.0, isl.z)
	leben.stoerer = _near
	# Für die Tier-Bibliothek, sobald sie es nutzt: ferne Tiere seltener rechnen (Blickpunkt am Boden, Sichtweite in m).
	if "kamera" in leben:
		leben.kamera = Vector3(cam_at.x, 0.0, cam_at.y)
	if "sicht" in leben:
		leben.sicht = cam_dist * 1.6 + 20.0
	_place_camera(false, delta)
	for cur in _cursors:
		var marker: MeshInstance3D = cur.marker
		if marker.visible:
			var m := marker.material_override as StandardMaterial3D
			m.albedo_color.a = 0.75 + 0.25 * sin(_clock * 4.0)
