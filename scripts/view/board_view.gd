extends Node3D
## 3D-Ansicht des Spielbretts: Insel im Meer, Zahlenchips, Häfen, Figuren, Sturm, Würfel und Zielmarker.
## Nur Darstellung, keine Spiellogik. 2D-Brettkoordinaten (x, y) werden zu 3D (x, Höhe, y).
##
## Platzhalter austauschen: Jede Figur und jedes Feld wird über _instance(name, ...) erzeugt.
## Figuren je Volk (road/settlement/city_<volk>.glb) bekommen über _toonify() weiches Licht und die Volksfarbe.
## Liegt eine Datei res://assets/models/<name>.glb vor, wird sie statt des Primitivs instanziert.
## Namen: tile_forest, tile_hills, tile_pasture, tile_fields, tile_mountains, tile_desert,
## tile_coast (Meer neben Land, sonst tile_sea), tile_sea, number_chip, storm, die (Häfen: Holzsteg im Code),
## road / settlement / city, jeweils zuerst als <name>_<volk-id> (z. B. settlement_bergvolk, wird
## unverändert benutzt), sonst <name> (wird in Spielerfarbe eingefärbt), sonst Primitiv.
## Feld-Deko: deco_<landschaft> (z. B. deco_forest) steht je Landfeld dreimal im hinteren Innenbereich,
## sonst Primitiv-Deko. Die Platte selbst kommt aus dem Code (Shader assets/shaders/terrain.gdshader).
## Konventionen für GLBs: 1 Einheit = Kantenlänge eines Felds, Ursprung in der Mitte der Unterseite,
## Straßen liegen entlang +X, Felder sind spitz oben (Ecken bei -30°, 30°, 90° ...), Oberseite auf TILE_H.

## Für Effekte (scripts/view/fx.gd): eine Figur kam neu aufs Brett (kind: road, building, storm).
signal piece_added(node: Node3D, kind: String)
## Die Auswahl auf dem Brett hat sich geändert (Online-Zeiger, NetPointer): Art und Stelle, "" / -1 = keine.
signal selection_changed(kind: String, id: int)

const Tempo = preload("res://scripts/core/tempo.gd")
const Res = preload("res://scripts/core/res.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const LateLoad = preload("res://scripts/core/late_load.gd")

const MODEL_DIR := "res://assets/models/"

const TILE_H := 0.22  # Oberkante Landfeld
const SEA_H := 0.1  # Oberkante Meerfeld
## Höhe und Takt der Wellen (Meer, Schiffe und Boote rechnen damit).
const WAVE_H := 0.07
const WAVE_PERIOD := 5.0
const TILE_SCALE := 0.96  # Fuge 0,04 E zwischen den Feldern
## Geländeprofil je Landschaft (designkonzept_v2, Abschnitt 2): höchste Erhebung über der flachen Randzone.
## Reihenfolge Acker < Wüste < Weide < Wald < Hügel < Gebirge. Jedes Feld wölbt sich sanft wie ein flacher
## Hügel (Mattis: „keine Klippen, sanfte hügelartige Wölbung“): eine runde Grundwölbung (DOME_H), die weich zum
## Rand ausläuft, darauf dezent die landschaftstypische Form. Keine Flanken, Kanten oder Stufen.
const RELIEF_MAX := {
	"fields": 0.18, "desert": 0.22, "pasture": 0.3, "forest": 0.4, "hills": 0.5, "mountains": 0.9,
}
## Abstände im Feld als Sechseckabstand (hex_r: 1 = Kante bzw. Ecke, Höhenlinien parallel zu den Kanten,
## passend zu den Gitterreihen des Hügel-Meshes: TILE_SCALE * k / HILL_SUBDIV).
const RIM_R := 0.875  # ab hier ist jedes Feld flach: Platz für Straßen und Gebäude
const DOME_H := 0.11  # Grundwölbung jedes Felds; läuft von hier bis RIM_R weich aus
const DOME_FADE := 0.5  # Breite des weichen Auslaufs zum Rand
const FLANK_COLORS := {
	"forest": Color("#4f3a28"), "pasture": Color("#5f4c36"), "fields": Color("#6d5536"),
	"hills": Color("#6e3f2a"), "mountains": Color("#5b5d60"), "desert": Color("#6f5a3e"),
}  # Erdfarbe steiler Hänge (im Shader; bei den sanften Feldern kaum sichtbar)
const TERRACE_C := Vector2(0, 0.22)  # Chip-Terrasse: Mitte 0,22 E vor der Feldmitte (zur Kamera)
const TERRACE_R := 0.3
const TERRACE_FLAT := TERRACE_R + 0.15
const TERRACE_BLEND := 0.4  # weicher Anstieg von der Terrasse zur Landschaftsform
const TERRACE_H := DOME_H  # Chip liegt flach auf der Grundwölbung
const HILL_SUBDIV := 11  # Unterteilung je Sechstel des Höhenfelds (6 × 11² = 726 Dreiecke, für Grate und Gipfel)
## Requisiten im hinteren und seitlichen Innenbereich, nie auf Terrasse oder Randzone.
const PROP_SPOTS: Array[Vector2] = [Vector2(-0.42, -0.3), Vector2(0.42, -0.3), Vector2(0.0, -0.55)]
## Brett im Wasser: Sandrand (Brett-Sand) um die Felder, flach abfallend unter die Wasserlinie; Flachwasser,
## Sandgrund und Brandung zeichnet der Meer-Shader.
## Brett-Sand: Fugen zwischen den Feldern und Inselrand in einem warmen Sandbeige (keine weißen
## Zwischenräume); helle Figurensockel und Zahlenchips heben sich davon ab.
const BOARD_SAND := Color("#cdb994")
const BEACH_COLOR := BOARD_SAND  # Strand: Sand gegen das türkise Meer
const FOAM_COLOR := Color("#f1efe4")  # heller, sparsamer Schaum (Brandung im Meer-Shader, foam_amount 0,5)
const BEACH_W := 0.06  # flacher Strand rund um die Felder
const BEACH_SLOPE_W := 0.45  # schräger Strand bis unter Wasser (Wasserlinie vor den Häfen)
const BEACH_FOOT_H := SEA_H - 0.16  # Fuß des Strands unter der Wasserlinie (Wasserlinie bei Eckradius ~1,25)
## Würfel treiben auf dem Wasser vor der Insel; Kantenlänge im Bild (Pixel bei 720 Zeilen, 1080p: 96).
const DICE_Y := SEA_H
## Höhe, in der die Würfel wirklich liegen: über allem auf dem Brett (Berge, Häuser, Monumente). Sie rücken dafür
## genau auf der Blicklinie zur Kamera und schrumpfen mit, das Bild bleibt gleich, aber nichts steht davor.
const DICE_CLEAR_Y := 2.0
## Würfel zeichnen zuletzt: nach Volkssymbolen, Hafenschildern und Ertragszahlen (no_depth_test, Priorität bis 20).
const DICE_PRIORITY := 30
const DICE_PX := 40.0  # gemessen inkl. sichtbarer Oberseite wirkt der Würfel so ~64 px
## Interaktiver Wurf: Würfel schweben groß in der Bildmitte (Kante HOVER_PX bei 720 Zeilen), bis der
## aktive Spieler würfelt; dann fliegen, prallen und rollen sie in THROW_SECONDS auf ihren Platz.
const HOVER_PX := 95.0
const THROW_SECONDS := 1.25
const DIE_SIZE := 0.5
## Kantenradius der Würfel als Anteil der Kante (Mattis 22.12., K-14: leicht abgerundet). Die Augen liegen bis 0,36
## der Kante von der Mitte, die flache Fläche reicht bis 0,5 - DIE_ROUND: darum höchstens 0,14.
const DIE_ROUND := 0.1
## Augenseite -> Flächennormale (Gegenseiten ergeben 7).
const DIE_FACES := {1: Vector3.UP, 6: Vector3.DOWN, 2: Vector3.RIGHT, 5: Vector3.LEFT, 3: Vector3.BACK, 4: Vector3.FORWARD}
## Aufprall-Zeitpunkte (Anteil der Wurfzeit) und Stärke des Klangs.
const DICE_HITS := [[0.26, 1.0], [0.5, 0.55], [0.7, 0.3]]
## Der zweite Würfel startet so viel später (Sekunden): zwei Würfel, kein Block, aber beide schnell aus der Bildmitte.
const DIE_LAG := 0.045

## Ein Würfel prallt auf (Stärke 1 = erster Aufprall); für den Würfelklang.
signal dice_hit(strength: float)
## Beide Würfel liegen still (nach throw_dice).
signal dice_landed
const VolkSymbol = preload("res://scripts/ui/volk_symbol.gd")
const PIECE_SCALE := 1.6  # Siedlung 0,43 E breit
## Wie stark die blauen Flächen der Figuren (Dach, Fahne, Belag) in die Volksfarbe getaucht werden.
const PIECE_TINT := 1.0
## Das warme Licht (Sonne #ffd9ad, Umgebung #f3dcc0) drückt Blau: Purpur kippte ins Magenta, Elfenbein ins Gelbe.
## Figurenfarben werden darum im linearen Raum durch diese Lichtfarbe geteilt (Weißabgleich), damit die
## Volksfarbe aus balance.json im Bild ankommt.
const PIECE_LIGHT := Color(1.0, 0.86, 0.7)
## Bewegung: höchstens so viele hüpfende Schafe (CPU-bewegte Objekte, Budget 40 insgesamt).
const MAX_SMOKE := 8
const SMOKE_PUFFS := 7  # Ballen je Rauchfahne

const TERRAIN_SHADER := preload("res://assets/shaders/terrain.gdshader")
const STRAND_SHADER := preload("res://assets/shaders/strand.gdshader")
const TOON_SHADER := preload("res://assets/shaders/toon.gdshader")
const PROP_TOON_SHADER := preload("res://assets/shaders/prop_toon.gdshader")
const SMOKE_SHADER := preload("res://assets/shaders/smoke.gdshader")
const SEA_COLS := 84  # Wellengitter des Meers
const SEA_ROWS := 96
const SEA_SHADER := preload("res://assets/shaders/sea.gdshader")
const SeaLife = preload("res://scripts/view/sea_life.gd")
const TERRAIN_IDS := {
	"forest": 0, "hills": 1, "pasture": 2, "fields": 3, "mountains": 4, "desert": 5, "sea": 6,
}
const ICON_SIZE := 0.15  # Kantenlänge des Rohstoffsymbols oben auf dem Chip

## Low-Poly-Brett mit warmem, tiefem Licht und Pastell-Palette (docs/stil.md; Mattis, 16.12.): Moosgrün,
## Sandbeige, weiches Steingrau, gedämpftes Ziegelrot; leicht entsättigt, klare Helligkeitsstufen (Wald dunkel,
## Lehm und Gebirge mittel, Weide/Acker/Wüste hell). Die Stufen liegen weit genug auseinander, dass die Felder auch
## bei Farbsehschwäche unterscheidbar bleiben (23.12., tools/farbschwaeche.py: Wald–Lehm und Acker–Weide lagen bei
## Rot-/Grünschwäche bei ΔE 6–8, Acker–Wüste bei Blauschwäche bei 6); Farbton und Buntheit wie zuvor.
const TERRAIN_COLORS := {
	"forest": Color("#4c6538"),  # Moosgrün (dunkelste Stufe; bis 23.12. #5b7446)
	"hills": Color("#ad6d57"),  # gedämpftes Ziegelrot (#b0705a)
	"pasture": Color("#90a967"),  # Wiesengrün (#a8c27e)
	"fields": Color("#edce83"),  # weiches, helles Weizengold (#dbbd72)
	"mountains": Color("#908f8a"),  # weiches Steingrau (#9b9a95)
	"desert": Color("#f8e3bc"),  # helles Sandbeige, hellste Stufe (#dcc7a1)
	"sea": Color("#4f9aa0"),
}
## Wenige facettierte Büsche auf Weide und Wald (Low-Poly, kein dichtes Gras), in derselben Helligkeitsstufe.
const BUSH_COLORS := {"pasture": Color("#86a559"), "forest": Color("#607e3e")}

var _game = null
var _board = null
## Option „Volkssymbole auf Figuren“ (Farbsehschwäche): Symbol des Volks über Gebäuden und auf Straßen.
var piece_symbols := false
static var _symbol_tex := {}
var _camera: Camera3D
var _static: Node3D
var _pieces: Node3D
var _markers: Node3D
var _highlight: Node3D = null
## Online: Zeiger anderer Spieler (set_peer_mark): Platz -> {node, kind, id, goal}.
var _peer_layer: Node3D = null
var _peers := {}
var _dice: Node3D
var _selected_node: Node3D = null
var _storm_node: Node3D = null
var _marker_meshes := {}

var _target_kind := ""
var _target_ids: Array = []
var _target_color := Color.WHITE
var _selected := -1
var _time := 0.0
## Kamera: Gesamtansicht (fit_camera), Zoom 1 = ganze Insel, kleiner = näher; folgt dann dem Fokus.
var _fit := {}
## Hafenschilder (Index des Hafens -> Knoten) und ihre Verschiebung in der Welt (spread_signs), damit sich
## Schilder benachbarter Häfen im Bild nicht überdecken.
var _sign_nodes := {}
var _sign_off := PackedVector3Array()
## Bildgröße der Hafenschilder relativ zu HARBOR_SIGN_PX (sign_scale: große Bretter kleiner).
var _sign_k := 1.0
## Hafenschilder, die gerade unter einer Tafel der Oberfläche lägen (ausgeblendet, siehe _hide_covered_signs).
var _sign_covered := {}
## Zahlenchips: aktuelle Vergrößerung (_scale_chips), damit sie bei weitem Zoom lesbar bleiben.
var _chip_k := 1.0
var _zoom := 1.0
var _focus := Vector3.INF
## Maus-Kamera: Verschiebung auf dem Brett (Welt, xz) und Drehung um die Insel (Bogenmaß).
var _pan := Vector3.ZERO
var _yaw := 0.0
var _cam_pos := Vector3.ZERO
var _cam_target := Vector3.ZERO
var _cam_ready := false
## Regie (Kameraflug, Siegfeier): {position, target} statt der Spielkamera; leer = Spielkamera.
var cam_override := {}
## Würfelplatz im Bild (Pixel) und Bildgröße: die Würfel bleiben dort, auch wenn die Kamera zoomt.
var _dice_px := Vector2.INF
## Würfelplatz auf der Wasserebene: x, z, Radius (dice_spot).
var _dice_ground := Vector3.ZERO
var _view_size := Vector2(1280, 720)
## Lebendiges Brett: wiegende Deko [node, phase], laufende Schafe [node, mitte, radius, tempo, phase],
## Zusammengefasste Figuren (MultiMeshes), nach jeder Änderung aus _pieces neu gebaut.
var _pieces_batch: Node3D = null
## Möwen, springende Fische und Segelboot (sea_life.gd).
var _sea_life: SeaLife = null
## Fischerboote [node, phase]: schaukeln sanft (_animate_life).
var _boats: Array = []
var _sea_mat: ShaderMaterial = null
var _smoke_count := 0
## Wind-/Wellenstärke für alles Lebendige (1 normal, 0,5 während einer Eingabe, 0 = „Bewegung reduzieren“).
var _calm := 1.0
## Würfel: "rest" (liegen auf ihrem Platz), "await" (schweben in der Bildmitte), "throw" (im Flug).
var _dice_mode := "rest"
var _dice_t := 0.0
## Tempo des laufenden Wurfs (1 = normal; Computer werfen schneller).
var _throw_speed := 1.0
## Würfel in der Hand (Taste gehalten): geschüttelt, _hold = Kraft 0..1; _throw_force = Kraft des laufenden Wurfs.
var _holding := false
var _hold := 0.0
var _throw_force := 0.0
var _throw_vals := [1, 1]
var _throw_from: Array[Transform3D] = []
var _throw_hits := [0, 0]
## Bildmitte des freien Bereichs (Schwebeplatz der Würfel), INF bis fit_camera.
var _dice_center_px := Vector2.INF
## Schwebeplatz der Würfel unter der Bildmitte (Bildzeilen bezogen auf 720): Das Archipel zoomt zu Zugbeginn auf
## die Heimatinsel, dort sollen die Würfel unter der Insel schweben statt auf ihr.
var dice_hover_drop := 0.0
## Umgebungsuhr: läuft mit _calm (halb so schnell bei Eingaben, steht bei 0) – ohne Phasensprung.
var _ambient := 0.0
var _flow := 1.0
var _mat_cache := {}
## Würfelplatz (fit_camera setzt ihn ins freie Bild); INF = Standardplatz neben dem Brett.
var _dice_anchor := Vector3.INF
var _dice_scale := 1.0
var _last_dice := [0, 0]
## Figuren auf dem Brett nach Schlüssel (Straße/Gebäude/Sturm samt Besitzer und Stufe); sync() baut nur
## hinzugekommene neu und entfernt verschwundene, statt bei jedem Refresh alles neu aufzubauen.
var _piece_nodes := {}
## Geladene Modelle (Pfad -> PackedScene oder null), geteilt von allen Brettern; siehe preload_models().
static var _scenes := {}
## Reine Geometrie (Feld-Prisma, Hügelrelief, _shared-Meshes), von allen Brettern geteilt: Menü-Hintergrund
## und jede neue Partie bauen sie nicht noch einmal. Materialien bleiben je Brett (_mat_cache), weil sie
## je Brett verändert werden (Ruhe, Rauch-Uhr, Leuchten).
static var _meshes := {}


## Nur Kulisse (Menü-Hintergrund, vor build setzen): ohne Zahlenchips und Hafenschilder.
var scenery := false
## Archipel-Deko (ARCHIPEL_SWAP); vor build() setzen.
var archipel_props := false


# --- Öffentliche Schnittstelle --------------------------------------------------

func camera() -> Camera3D:
	return _camera


## Baut alles Statische neu auf: Himmel, Licht, Meer, Insel mit Strand, Chips, Häfen, Kamera.
func build(game) -> void:
	_game = game
	_board = game.board
	_ext_stage = ""
	_ext_hexes.clear()
	_ext_harbors = false
	_fit_drop()
	_egg_hex = -2  # neues Brett, Bauwagen-Feld neu bestimmen
	_sails.clear()
	_hex_props.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_static = _layer("Static")
	_pieces = _layer("Pieces")
	_pieces_batch = _layer("PiecesBatch")
	_markers = _layer("Markers")
	_peer_layer = _layer("Peers")
	_peers = {}
	_dice = _layer("Dice")
	# Würfel jetzt bauen: Sein Material (durchscheinend, immer vorn) wird beim Zuweisen übersetzt, das kostete
	# sonst beim ersten Wurf der Partie rund 20 ms.
	_shared("die", _die_mesh)
	_selected_node = null
	_target_kind = ""
	_target_ids = []
	_selected = -1
	_dice_anchor = Vector3.INF
	_piece_nodes = {}
	_sign_nodes = {}
	_sign_off = PackedVector3Array()
	_sign_covered = {}
	_sign_k = 1.0 if archipel_props else sign_scale(_board.radius if _board != null else 2)
	_chip_k = 1.0
	_sea_life = null
	_sea_mat = null
	_smoke_count = 0
	_smoke_full = false
	_fit = {}
	_cam_ready = false
	_focus = Vector3.INF
	_pan = Vector3.ZERO
	_yaw = 0.0
	_dice_px = Vector2.INF
	# Große Inseln starten näher dran (Figuren bleiben gut erkennbar); die Kamera folgt der Auswahl,
	# LB/RB zoomt bis zur ganzen Insel heraus.
	_zoom = default_zoom(_board.radius if _board != null else 2)
	_build_environment()
	_build_sea()
	_build_base()
	_build_sea_life()
	_build_coast()
	_warm_numbers()
	if archipel_props:
		_warm_land()
	for i in _board.hexes.size():
		_build_hex(i)
	for i in _board.harbors.size():
		_build_harbor(i)
	_build_flora()
	# Gleiche Meshes mit gleichem Material: ein Draw Call statt vieler (Budget 120).
	_batch(_static, _static)
	_build_sails()
	_build_smoke()
	_build_camera()
	_remember(_hex_sigs(), coast_spots(_board), _land_far())
	sync(game)


# --- Ergänzen (Archipel: entdecktes Land) ----------------------------------------------

## Woraus das Brett zuletzt gebaut wurde: Merkmale je Feld und Hafen, Uferplätze, äußerstes Land.
var _built := {}
## Es gab mehr Rauchquellen als erlaubt: Welche Rauch bekommen, hängt dann von der Reihenfolge ab (nur build()).
var _smoke_full := false


## Alles, was das Aussehen eines Felds bestimmt.
func _hex_sig(i: int) -> Array:
	var h = _board.hexes[i]
	if not h.land:
		return []
	return [str(h.terrain), int(h.number), i == _easter_egg_hex() and h.terrain == "forest"]


func _harbor_sigs() -> Array:
	var out: Array = []
	for hb in _board.harbors:
		out.append([int(hb.edge), int(hb.sea_hex), int(hb.resource), int(hb.rate)])
	return out


func _land_far() -> float:
	var far := 0.0
	for h in _board.hexes:
		if h.land:
			far = maxf(far, h.pos.length())
	return far


func _hex_sigs() -> Array:
	var sigs: Array = []
	for i in _board.hexes.size():
		sigs.append(_hex_sig(i))
	return sigs


func _remember(sigs: Array, coast: Dictionary, far: float) -> void:
	_built = {"hexes": sigs, "harbors": _harbor_sigs(), "coast": coast, "far": far,
		"radius": int(_board.radius), "props": archipel_props, "scenery": scenery}


## Wie build(), baut aber nur neu, was sich am Brett geändert hat (Archipel: neu entdecktes Land): die geänderten
## Felder mit Chip und Requisiten, die Häfen und alles, was aus dem ganzen Land entsteht (Strand, Küste im
## Meer-Shader, Uferdeko, Büsche, zusammengefasste Meshes). Das Ergebnis ist dasselbe Brett wie nach build();
## Figuren bleiben stehen. Passt das alte Brett nicht (andere Größe, erster Aufbau), baut build() alles.
## staged: Sofort werden nur die Figuren abgeglichen; Häfen, Strand, Kamera, Felder, Uferdeko und das Zusammenfassen
## folgen in den nächsten Bildern (_process), damit kein Bild lange steht. Das neue Land liegt so lange noch unter
## dem Nebel, der sich erst auflöst. finish_extend() holt alles sofort nach.
func extend(game, staged := false) -> void:
	var nb = game.board
	if _built.is_empty() or _static == null or not is_instance_valid(_static) or nb == null or _smoke_full \
			or (_built.hexes as Array).size() != nb.hexes.size() or int(_built.radius) != int(nb.radius) \
			or bool(_built.props) != archipel_props or bool(_built.scenery) != scenery:
		build(game)
		return
	# Steht von der letzten Entdeckung noch etwas aus, kommt das Neue dazu: Die Schritte beginnen von vorn.
	extended += 1
	_fit_drop()
	_game = game
	_board = nb
	_egg_hex = -2
	# Zustand der Ansicht wie nach build(): Auswahl und Marken beginnen neu, die Kamera steht wieder gerade.
	_clear(_markers)
	_selected_node = null
	_target_kind = ""
	_target_ids = []
	_selected = -1
	_focus = Vector3.INF
	_pan = Vector3.ZERO
	_yaw = 0.0
	_zoom = default_zoom(_board.radius)
	var old: Array = _built.hexes
	var sigs := _hex_sigs()
	for i in _board.hexes.size():
		if old[i] == sigs[i]:
			continue
		if not _ext_hexes.has(i):
			_ext_hexes.append(i)
		# Der Sturm steht je nach Landschaft anders auf dem Feld: sync() stellt ihn neu hin.
		var storm := "s%d" % i
		if _piece_nodes.has(storm):
			if _piece_nodes[storm] == _storm_node:
				_storm_node = null
			_pieces.remove_child(_piece_nodes[storm])
			_piece_nodes[storm].queue_free()
			_piece_nodes.erase(storm)
	_ext_harbors = _ext_harbors or _built.harbors != _harbor_sigs()
	# Strand, Küste und Uferdeko folgen in den nächsten Bildern; verglichen wird dort mit dem zuletzt Gebauten.
	_remember(sigs, _built.coast, float(_built.far))
	_ext_stage = "camera"
	_ext_frame = Engine.get_process_frames()
	sync(game)
	if not staged:
		finish_extend()


## Was von extend(…, true) noch aussteht: "" nichts, sonst der nächste Schritt und die Felder, die noch fehlen.
var _ext_stage := ""
var _ext_hexes: Array[int] = []
var _ext_frame := -1
## Wie oft das Brett ergänzt statt neu gebaut wurde (für Tests).
var extended := 0
var _ext_harbors := false
## So lange baut ein Bild höchstens an neuen Feldern (Mikrosekunden); ein Feld je Bild entsteht immer.
const EXT_BUDGET := 3000


## Holt alles nach, was ein gestuftes extend() noch nicht gebaut hat.
func finish_extend() -> void:
	while _ext_stage != "":
		_extend_step(-1)


## Steht von extend() noch etwas aus?
func extending() -> bool:
	return _ext_stage != ""


## Ein Schritt des gestuften Ergänzens. budget: Mikrosekunden für Felder (< 0: alle auf einmal).
func _extend_step(budget: int) -> void:
	match _ext_stage:
		"camera":
			# Die Kamera sucht im Nebenfaden, solange das alte Brett noch steht; übernommen wird sie unten.
			if budget >= 0 and is_inside_tree() and not _fit_ready():
				return
			# Häfen: Steg und Schild; die Kamera rückt die Schilder danach zurecht.
			if _ext_harbors:
				for i in _sign_nodes:
					var hn := _static.get_node_or_null("Harbor%d" % i)
					if hn != null:
						_drop(hn)
				_sign_nodes = {}
				_sign_covered = {}
				for i in _board.harbors.size():
					_build_harbor(i)
				_ext_harbors = false
				if budget >= 0:
					return  # die Kamera im nächsten Bild
			_sign_off = PackedVector3Array()
			for i in _sign_nodes:
				(_sign_nodes[i] as Node3D).position = (_sign_nodes[i] as Node3D).get_meta("base")
			# Strand und Küste für das ganze Land.
			_sea_coast(_sea_mat)
			(_static.get_node("Beach") as MeshInstance3D).mesh = _beach_mesh()
			# Kamera und Würfelplatz wie nach build(): neu einpassen, die Kamera sitzt sofort richtig.
			_clear(_dice)
			_dice_anchor = Vector3.INF
			_dice_px = Vector2.INF
			_fit = {}
			_cam_ready = false
			_aim_camera(CAMERA_DIR * _scale(), Vector3(0, 0, 0.7 * _scale()))
			fit_camera()
			_ext_stage = "hexes"
		"hexes":
			var t0 := Time.get_ticks_usec()
			while not _ext_hexes.is_empty():
				var i: int = _ext_hexes.pop_front()
				for nm in ["Hex%d" % i, "Chip%d" % i]:
					var n := _static.get_node_or_null(nm)
					if n != null:
						_smoke_count -= n.find_children("Smoke", "Node3D", true, false).size()
						_drop(n)
				_hex_props.erase(i)
				_build_hex(i)
				if budget >= 0 and Time.get_ticks_usec() - t0 >= budget:
					break
			if _ext_hexes.is_empty():
				_ext_stage = "deco"
		"deco":
			# Was aus dem ganzen Land entsteht: Leben im Meer, Leuchtturm und Boote, Büsche.
			var far := _land_far()
			var coast := coast_spots(_board)
			if not is_equal_approx(float(_built.far), far):
				_static.remove_child(_sea_life)
				_sea_life.queue_free()
				_build_sea_life()
			if _built.coast != coast:
				for c in _static.get_children():
					if c.name == "Leuchtturm" or String(c.name).begins_with("Boat"):
						_drop(c)
				_build_coast()
			for c in _static.get_children():
				if c.has_meta("flora"):
					_static.remove_child(c)
					c.queue_free()
			_build_flora()
			_built.far = far
			_built.coast = coast
			_ext_stage = "batch"
		"batch":
			# Zusammengefasstes auflösen (die Einzelstücke stehen wieder da wie vor _batch) und neu zusammenfassen.
			for c in _static.get_children():
				if c is MultiMeshInstance3D and (c.name == "SailsBatch" or c.name == "SmokeBatch" or c.has_meta("batch")):
					_static.remove_child(c)
					c.queue_free()
			for mi in _static.find_children("*", "MeshInstance3D", true, false):
				if mi.has_meta("batched"):
					mi.visible = true
					mi.remove_meta("batched")
					mi.remove_meta("mm")
			# Requisiten, die einem Gebäude gewichen sind: klein und unsichtbar wie frisch gebaut (nicht ins MultiMesh).
			for hi in _hex_props:
				for e in _hex_props[hi]:
					var p: Node3D = e[0]
					var gone := bool(p.get_meta("gone", false))
					p.scale = (e[2] as Vector3) * (0.001 if gone else 1.0)
					p.visible = not gone
			_sails.assign(_sails.filter(func(hub): return is_instance_valid(hub) and _static.is_ancestor_of(hub)))
			_batch(_static, _static)
			_build_sails()
			_build_smoke()
			_ext_stage = ""


## Nimmt einen Knoten des Bretts sofort weg, auch seine Stücke in den zusammengefassten Meshes (bis _batch neu läuft).
func _drop(n: Node3D) -> void:
	var parts: Array = n.find_children("*", "MeshInstance3D", true, false)
	parts.append(n)
	for mi in parts:
		if mi.has_meta("mm"):
			var d: Array = mi.get_meta("mm")
			(d[0] as MultiMesh).set_instance_transform(int(d[1]), Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	n.get_parent().remove_child(n)
	n.queue_free()


## Farbe einer Landschaft.
func terrain_color(terrain: String) -> Color:
	return TERRAIN_COLORS.get(terrain, Color.MAGENTA)


## Gleicht Straßen, Gebäude und Sturm mit dem Spielstand ab: nur Geändertes wird gebaut bzw. entfernt.
func sync(game) -> void:
	_game = game
	_board = game.board
	var want := {}
	for ei in game.roads:
		want["r%d_%d" % [int(ei), int(game.roads[ei])]] = ["road", int(ei), int(game.roads[ei])]
	for vi in game.buildings:
		var b: Dictionary = game.buildings[vi]
		var city := bool(b.get("city", false))
		want["b%d_%d_%s" % [int(vi), int(b.player), city]] = ["building", int(vi), int(b.player), city]
	if game.storm_hex >= 0:
		want["s%d" % game.storm_hex] = ["storm", int(game.storm_hex)]
	var changed := false
	for key in _piece_nodes.keys():
		if not want.has(key):
			var old: Node3D = _piece_nodes[key]
			if old == _storm_node:
				_storm_node = null
			_pieces.remove_child(old)
			old.queue_free()
			_piece_nodes.erase(key)
			changed = true
	for key in want:
		if _piece_nodes.has(key):
			continue
		var d: Array = want[key]
		var node: Node3D
		match d[0]:
			"road":
				node = _make_road(d[1], d[2])
			"building":
				node = _make_building(d[2], d[3])
				node.position = world_pos("vertex", d[1])
			"storm":
				node = _instance("storm", _make_storm)
				node.position = world_pos("hex", d[1])
				if node.get_node_or_null("Cloud") == null:
					# Erzeugte Sturmfigur steht auf eigenem Fuß: hinten aufs Feld, damit die Zahl lesbar bleibt.
					var hx = _board.hexes[d[1]]
					node.position = _v3(hx.pos + Vector2(0, -0.36), TILE_H + relief(hx.terrain, 0.0, -0.36))
				_storm_node = node
		_pieces.add_child(node)
		_piece_nodes[key] = node
		changed = true
		piece_added.emit(node, d[0])
	if changed:
		_rebatch_pieces()
	# Die Auswahl zeigt je nach Gebäude am Platz Siedlung oder Stadt als Vorschau.
	if changed and _selected >= 0:
		_build_selected()


## Für Effekte: Figuren neu zusammenfassen, sobald eine fertig animiert ist.
func rebatch() -> void:
	_rebatch_pieces()


## Für Effekte: „Bewegung reduzieren“ ist an (set_calm(0)).
func motion_reduced() -> bool:
	return _calm <= 0.0


## Figuren neu zusammenfassen: Straßen gleicher Völker, Siedlungen, Städte je ein MultiMesh.
func _rebatch_pieces() -> void:
	_clear(_pieces_batch)
	# Bereits zusammengefasste Teile wieder sichtbar machen, sonst fielen sie beim Neuaufbau heraus.
	for mi in _pieces.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("batched"):
			mi.visible = true
	_batch(_pieces, _pieces_batch)


# --- Zusammenfassen (Draw Calls sparen) -----------------------------------------------

## Fasst alle sichtbaren, unbewegten MeshInstance3D unter root mit gleichem Mesh, gleichen Materialien und
## gleicher Schatteneinstellung zu je einem MultiMeshInstance3D unter target zusammen und blendet die
## Einzelstücke aus (die Knoten bleiben, z. B. für Tests und Auswahl). Bewegte Teile (Schafe, Möwen, Rauch,
## Sturm) bleiben einzeln. Der Wind im Requisiten-Shader wirkt je Instanz weiter (MODEL_MATRIX).
func _batch(root: Node3D, target: Node3D) -> void:
	var groups := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not _batchable(mi, root):
			continue
		var mats: Array = []
		for si in mi.mesh.get_surface_count():
			var m := mi.get_active_material(si)
			mats.append(m.get_instance_id() if m != null else 0)
		var key := "%d|%s|%d" % [mi.mesh.get_rid().get_id(), str(mats), mi.cast_shadow]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(mi)
	for key in groups:
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var first: MeshInstance3D = list[0]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh_with_materials(first)
		mm.instance_count = list.size()
		for k in list.size():
			mm.set_instance_transform(k, _relative_transform(list[k], root))
			list[k].visible = false
			list[k].set_meta("batched", true)
			# Für clear_props: wo das Stück im MultiMesh liegt.
			list[k].set_meta("mm", [mm, k, mm.get_instance_transform(k)])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Batch"
		mmi.set_meta("batch", true)
		mmi.multimesh = mm
		mmi.cast_shadow = first.cast_shadow
		if first.mesh.get_surface_count() == 1 and first.get_active_material(0) != null:
			mmi.material_override = first.get_active_material(0)
		target.add_child(mmi)


func _batchable(mi: MeshInstance3D, root: Node3D) -> bool:
	if not mi.visible or mi.has_meta("fx_moving"):
		return false
	var n: Node = mi.get_parent()
	while n != null and n != root:
		var nm := String(n.name)
		if not (n as Node3D).visible or nm.begins_with("Boat") or nm == "Smoke" or nm == "Sails" or n == _storm_node or n.has_meta("fx_moving"):
			return false
		n = n.get_parent()
	return true


func _relative_transform(n: Node3D, root: Node3D) -> Transform3D:
	var t := n.transform
	var p: Node = n.get_parent()
	while p != null and p != root:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


## Mesh für das MultiMesh: bei mehreren Flächen eine Kopie, in der die aktiven Materialien eingetragen sind.
func _mesh_with_materials(mi: MeshInstance3D) -> Mesh:
	if mi.mesh.get_surface_count() == 1 or not (mi.mesh is ArrayMesh):
		return mi.mesh
	var key := "mm_%d_%d" % [mi.mesh.get_instance_id(), mi.get_active_material(0).get_instance_id() if mi.get_active_material(0) else 0]
	if not _mat_cache.has(key):
		var copy: ArrayMesh = mi.mesh.duplicate()
		for si in copy.get_surface_count():
			copy.surface_set_material(si, mi.get_active_material(si))
		_mat_cache[key] = copy
	return _mat_cache[key]


## Platz der Würfel auf dem Wasser, wie er im Bild wirkt: x, z, Radius und 1, solange sie dort landen oder liegen.
func dice_spot() -> Vector4:
	var on := _dice != null and _dice.visible and _dice_mode != "await" and not _die_nodes().is_empty()
	return Vector4(_dice_ground.x, _dice_ground.y, _dice_ground.z, 1.0 if on else 0.0)


## Bildschirmbereich beider Würfel (schwebend, fliegend oder liegend); leeres Rect, wenn nicht sichtbar.
func dice_screen_rect() -> Rect2:
	if _dice == null or not _dice.visible or _camera == null or not _camera.is_inside_tree():
		return Rect2()
	var out := Rect2()
	var first := true
	for n in _die_nodes():
		var d := n as Node3D
		if d == null or not d.visible:
			continue
		var c: Vector3 = d.global_position
		var px := _camera.unproject_position(c)
		var edge := _camera.unproject_position(c + _camera.global_basis.x * DIE_SIZE * d.global_basis.get_scale().x * 0.75)
		var r := maxf(8.0, px.distance_to(edge))
		var box := Rect2(px - Vector2(r, r), Vector2(r, r) * 2.0)
		out = box if first else out.merge(box)
		first = false
	return out


## Bildschirmbereiche der sichtbaren Hafenschilder (für Tafeln, die sie nicht verdecken sollen).
func sign_screen_rects() -> Array:
	var out: Array = []
	if _camera == null or not _camera.is_inside_tree():
		return out
	var sz := sign_pixels(_camera.fov, get_viewport().get_visible_rect().size, _sign_k)
	for i in _sign_nodes:
		var s: Node3D = _sign_nodes[i]
		if s.is_visible_in_tree() and not _camera.is_position_behind(s.global_position):
			out.append(Rect2(_camera.unproject_position(s.global_position) - sz * 0.5, sz))
	return out


## Hebt Gebäude (Knoten-IDs) hervor: leuchtender Ring am Boden und schwebende Raute darüber, in color.
## Leere Liste entfernt die Hervorhebung (Spielende: Gebäude des Siegers).
func set_highlight(ids: Array, color: Color) -> void:
	if _highlight != null and is_instance_valid(_highlight):
		_highlight.queue_free()
	_highlight = null
	if ids.is_empty() or _markers == null:
		return
	_highlight = Node3D.new()
	_markers.get_parent().add_child(_highlight)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.2
	ring.outer_radius = 0.27
	var gem := PrismMesh.new()
	gem.size = Vector3(0.14, 0.18, 0.14)
	var mat := _glass(color.lerp(Color.WHITE, 0.2), 0.9, 1.2)
	for id in ids:
		var p := world_pos("vertex", int(id))
		var r := MeshInstance3D.new()
		r.mesh = ring
		r.position = p + Vector3(0, 0.04, 0)
		r.material_override = mat
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_highlight.add_child(r)
		var g := MeshInstance3D.new()
		g.mesh = gem
		g.position = p + Vector3(0, 0.62, 0)
		g.rotation.z = PI
		g.material_override = mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_highlight.add_child(g)


func highlight_count() -> int:
	return _highlight.get_child_count() / 2 if _highlight != null and is_instance_valid(_highlight) else 0


## Zahl der Figuren-Knoten (Straßen, Gebäude, Sturm) – für Tests.
func piece_count() -> int:
	return _piece_nodes.size()


## kind: "vertex", "edge", "hex" oder "" (leeren). Zeigt dezente Marker auf allen möglichen Zielen.
## dim: Plätze, die gültig sind, aber gerade nicht bezahlbar (blass markiert, z. B. Seefahrerbund abseits der
## Küste ohne das Extra-Holz); sie bleiben wählbar, damit der Spieler erfährt, was fehlt.
func set_targets(kind: String, ids: Array, color: Color, dim: Array = []) -> void:
	_clear(_markers)
	_selected_node = null
	_selected = -1
	_target_kind = kind
	_target_ids = ids.duplicate()
	_target_color = color
	selection_changed.emit("", -1)
	if kind == "":
		# Ohne Platzwahl kein Fokus mehr: bei Zoom 1 kehrt die Kamera genau zur Gesamtansicht zurück.
		_focus = Vector3.INF
		return
	var mat := _glass(color, 0.75, 0.0)
	var dim_mat := _glass(Color(0.55, 0.55, 0.55), 0.35, 0.0)
	var mesh := marker_mesh(kind)  # ein gemeinsames Mesh für alle Plätze (sonst bis 30 ms je Platzwahl)
	for id in ids:
		var m := MeshInstance3D.new()
		var p := world_pos(kind, int(id))
		m.mesh = mesh
		match kind:
			"vertex":
				m.position = p + Vector3(0, 0.08, 0)
			"edge":
				m.position = p + Vector3(0, 0.02, 0)
				m.rotation.y = _edge_yaw(int(id))
			"hex":
				m.position = _hex_ring_pos(int(id))
		m.material_override = dim_mat if dim.has(id) else mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_markers.add_child(m)


## Online: Zeiger eines anderen Spielers (Platz seat) auf Ecke, Kante oder Feld: dieselbe Form wie die eigene
## Auswahl, aber durchsichtig in seiner Farbe und mit Namensschild. Wechselt die Stelle, gleitet die Markierung
## hinüber. false = Stelle gibt es auf diesem Brett nicht (dann ist nichts zu sehen).
func set_peer_mark(seat: int, kind: String, id: int, color: Color, label: String) -> bool:
	if _board == null or _peer_layer == null or not is_instance_valid(_peer_layer) or not _peer_ok(kind, id):
		clear_peer_mark(seat)
		return false
	var e: Dictionary = _peers.get(seat, {})
	if not e.is_empty() and not is_instance_valid(e.node):
		e = {}
	if not e.is_empty() and e.kind == kind and e.id == id:
		return true
	var goal := world_pos(kind, id)
	var root: Node3D
	if e.is_empty():
		root = Node3D.new()
		root.name = "Peer%d" % seat
		root.position = goal
		_peer_layer.add_child(root)
		var lbl := Label3D.new()
		lbl.name = "Name"
		lbl.font = UiTheme.font_bold()
		lbl.font_size = 64
		lbl.pixel_size = 0.004
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.outline_size = 14
		lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lbl)
	else:
		root = e.node
		var old := root.get_node_or_null("Body")
		if old != null:
			root.remove_child(old)
			old.queue_free()
	var lbl: Label3D = root.get_node("Name")
	lbl.text = label
	# Keine schwarze Kontur: Schrift hell in der Volksfarbe, Rand dunkler in derselben Farbe.
	lbl.modulate = color.lerp(Color.WHITE, 0.55)
	lbl.outline_modulate = color.darkened(0.55)
	lbl.position.y = 1.5 if kind == "vertex" else 1.25
	var body := _peer_body(kind, id, color)
	body.name = "Body"
	root.add_child(body)
	_peers[seat] = {"node": root, "kind": kind, "id": id, "goal": goal}
	return true


func clear_peer_mark(seat: int) -> void:
	var e: Dictionary = _peers.get(seat, {})
	_peers.erase(seat)
	if not e.is_empty() and is_instance_valid(e.node):
		e.node.get_parent().remove_child(e.node)
		e.node.queue_free()


## Plätze mit Zeiger und deren Stelle (Tests): Platz -> [Art, Stelle].
func peer_marks() -> Dictionary:
	var out := {}
	for seat in _peers:
		out[seat] = [_peers[seat].kind, _peers[seat].id]
	return out


func _peer_ok(kind: String, id: int) -> bool:
	if id < 0:
		return false
	match kind:
		"vertex":
			return id < _board.vertices.size()
		"edge":
			return id < _board.edges.size()
		"hex":
			return id < _board.hexes.size()
	return false


## Form wie _build_selected, aber nur halb deckend und ohne dunklen Rand; Koordinaten relativ zur Stelle.
func _peer_body(kind: String, id: int, col: Color) -> Node3D:
	var node := Node3D.new()
	# Heller als die Volksfarbe, damit der Zeiger auch auf Feldern ähnlicher Farbe leuchtet.
	var glow := _glass(col.lerp(Color.WHITE, 0.35), 0.8, 1.0)
	match kind:
		"vertex":
			_add_mesh(node, _ring_mesh(0.33, 0.1), glow, 0.03)
			var has_building: bool = _game != null and _game.buildings.has(id)
			var ghost := _make_city_mesh(col) if has_building else _make_settlement_mesh(col)
			ghost.position.y = 0.01
			ghost.scale = Vector3.ONE * PIECE_SCALE
			var ghost_mat := _glass(col.lerp(Color.WHITE, 0.2), 0.55, 0.6)
			for m in ghost.find_children("*", "MeshInstance3D", true, false):
				m.material_override = ghost_mat
			node.add_child(ghost)
		"edge":
			node.rotation.y = _edge_yaw(id)
			var bm := BoxMesh.new()
			bm.size = Vector3(0.74, 0.04, 0.22)
			_add_mesh(node, bm, glow, 0.025)
			var ghost := Node3D.new()
			_box(ghost, Vector3(0.62, 0.11, 0.15), Vector3(0, 0.08, 0), _glass(col.lerp(Color.WHITE, 0.2), 0.55, 0.6))
			node.add_child(ghost)
		"hex":
			var off := _hex_ring_pos(id) - world_pos(kind, id)
			_add_mesh(node, _hex_ring_mesh(0.93, 0.16, 0.07), glow, off.y).position += Vector3(off.x, 0, off.z)
	var arrow := _add_mesh(node, _cone(0.17, 0.36, 8), glow, 1.05 if kind == "vertex" else 0.8)
	arrow.rotation_degrees.x = 180
	for m in node.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Zeiger gleiten weich zur neuen Stelle (etwa 150 ms).
func _glide_peers(delta: float) -> void:
	if _peers.is_empty():
		return
	var k := 1.0 - exp(-14.0 * delta)
	for seat in _peers:
		var e: Dictionary = _peers[seat]
		if not is_instance_valid(e.node):
			continue
		e.node.position = e.node.position.lerp(e.goal, k)


## Mesh der Platzmarkierung je Art (vertex, edge, hex), einmal erzeugt und geteilt.
func marker_mesh(kind: String) -> Mesh:
	if not _marker_meshes.has(kind):
		match kind:
			"vertex":
				var s := SphereMesh.new()
				s.radius = 0.1
				s.height = 0.2
				_marker_meshes[kind] = s
			"edge":
				var b := BoxMesh.new()
				b.size = Vector3(0.5, 0.04, 0.12)
				_marker_meshes[kind] = b
			_:
				_marker_meshes[kind] = _hex_ring_mesh(0.82, 0.07, 0.03)
	return _marker_meshes[kind]


## Hebt das gewählte Ziel deutlich hervor (pulsierend, leuchtend); -1 = keine Auswahl.
## follow = false (Maus): die Kamera bleibt stehen, damit das Ziel nicht unter dem Zeiger wegrutscht.
func set_selected(id: int, follow := true) -> void:
	_selected = id
	_build_selected()
	selection_changed.emit(_target_kind if id >= 0 else "", id if _target_kind != "" else -1)
	if follow and id >= 0 and _target_kind != "":
		_focus = world_pos(_target_kind, id)
		# Cursor nie außerhalb des Bilds: eine Maus-Verschiebung gilt nicht mehr, die Kamera folgt der Auswahl.
		_pan = Vector3.ZERO


# --- Kamera: Zoom und Folgen -------------------------------------------------------

const ZOOM_MIN := 0.45
const ZOOM_STEP := 0.15
## Wie schnell die Kamera ihrem Ziel folgt (je Sekunde, exponentiell).
const CAMERA_FOLLOW := 12.0  # ~250 ms bis fast am Ziel, weich auslaufend
## In der Gesamtansicht steht die Kamera still (0): schon 6 % Folgen schoben große Inseln bis 16 px unter
## Protokoll oder Leisten. Herangezoomt folgt sie der Auswahl (siehe camera_goal).
const FOLLOW_OVERVIEW := 0.0
## Ab diesem Zoomanteil (0 = Gesamtansicht, 1 = ganz nah) steht der Ruhepunkt home_focus ganz in der Mitte des
## freien Bereichs (Archipel: Zugbeginn mit Zoom 0.72 ergibt 0.51).
const HOME_FOLLOW_T := 0.5
## Maus: höchste Drehung um die Insel (±30°).
const YAW_MAX := PI / 6.0
## Maus: Drehung je Pixel Rechtsziehen (30° nach etwa 90 px).
const YAW_PER_PX := 0.006


## Näher heran (d < 0) oder weiter weg (d > 0), in Grenzen: ganz weg = die ganze Insel.
func zoom_by(d: float) -> void:
	_zoom = clampf(_zoom + d, ZOOM_MIN, 1.0)
	_clamp_pan()


func zoom() -> float:
	return _zoom


## Anfangszoom je Inselgröße: Standard ganz, größere Inseln näher.
static func default_zoom(radius: int) -> float:
	return 1.0 if radius >= 0 else ZOOM_MIN


## Punkt, dem die Kamera beim Heranzoomen folgt (z. B. ein Bauplatz); INF = Inselmitte.
func set_focus(p: Vector3) -> void:
	_focus = p


## Rechter Stick: Geschwindigkeit der Kamera (Brett-Einheiten je Sekunde bei vollem Ausschlag, ganz nah).
const STICK_PAN_SPEED := 7.0
## Verschiebe-Spielraum auch ganz herausgezoomt (Anteil des vollen Spielraums); die Insel bleibt im Bild.
const PAN_MIN_T := 0.4
## Ausschlag des rechten Sticks (Vector2, null = Ruhe); setzt der Spielbildschirm (leer = nie, z. B. Menü).
var stick_vector := Callable()
## Ruhepunkt der Kamera ohne Auswahl (z. B. die Heimatinsel des Spielers am Zug); INF = Brettmitte.
var home_focus := Vector3.INF
## Restzeit einer langsamen Kamerafahrt (Sekunden) und ihr Tempo.
const GLIDE_FOLLOW := 3.2
var _glide_left := 0.0


## Kamerafahrt zu einem Punkt: heranzoomen (zoom_to), Verschiebung zurück, einige Zeit langsam gleiten.
func glide_to(p: Vector3, zoom_to: float, seconds := 1.6) -> void:
	home_focus = p
	_pan = Vector3.ZERO
	_zoom = clampf(zoom_to, ZOOM_MIN, 1.0)
	_glide_left = seconds


## Kamera ruht auf home_focus: weder verschoben noch einem Fokus (Auswahl) folgend.
func resting() -> bool:
	return _pan == Vector3.ZERO and _focus == Vector3.INF


## Nächste Kamerafahrt (z. B. ein Sprung zu einer anderen Insel) einige Zeit langsam gleiten lassen.
func soften(seconds: float) -> void:
	_glide_left = seconds


## Kamera mit dem Stick verschieben: v in Bildschirmrichtungen (x rechts, y unten), Länge 0–1.
func pan_stick(v: Vector2, delta: float) -> void:
	if v == Vector2.ZERO or _fit.is_empty():
		return
	var dir: Vector3 = (_fit.position - _fit.target).rotated(Vector3.UP, _yaw)
	var fwd := Vector3(-dir.x, 0.0, -dir.z).normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	# Verschiebung ab dem Punkt, an dem die Kamera gerade steht (nicht ab einem weit entfernten Ziel hinter der Grenze).
	var goal := camera_goal()
	var base: Vector3 = goal.target - _pan
	var want: Vector3 = goal.target + (right * v.x - fwd * v.y) * STICK_PAN_SPEED * lerpf(1.0, 0.6, _zoom_t()) * delta
	_pan = Vector3(want.x - base.x, 0.0, want.z - base.z)
	_clamp_pan()
	_glide_left = 0.0


## Gesamtansicht: {position, target} der Kamera, in der die ganze Insel im freien Bereich liegt.
func overview() -> Dictionary:
	return _fit


## Wohin die Kamera gerade strebt: bei Zoom 1 die Gesamtansicht, beim Heranzoomen näher und zum Fokus hin
## verschoben (nie über den Inselrand hinaus).
func camera_goal() -> Dictionary:
	if _fit.is_empty():
		return {}
	var t := _zoom_t()
	var center: Vector3 = _fit.target
	# Die Gesamtansicht schaut auf die Bildmitte, das Brett liegt aber in der Mitte des freien Bereichs (neben den
	# Spielertafeln). Beim Heranzoomen bleibt der Fokus (sonst die Brettmitte) dort, statt zur Bildmitte zu rutschen
	# (Archipel: die Heimatinsel lag halb unter den Tafeln).
	var free_off := _free_off.rotated(Vector3.UP, _yaw)
	var board_c := center + free_off
	var goal := board_c - free_off * _zoom
	var r := _pan_radius()
	var fp := _focus if _focus != Vector3.INF else home_focus
	if fp != Vector3.INF:
		var f := Vector3(fp.x, 0, fp.z)
		var off := f - board_c
		if off.length() > r:
			off = off.normalized() * r
		# Ruhepunkt (Heimatinsel am Zug) schon beim Zugbeginn-Zoom ganz in der Mitte, die Gesamtansicht bleibt.
		var w := t if _focus != Vector3.INF else minf(1.0, t / HOME_FOLLOW_T)
		goal += off * lerpf(FOLLOW_OVERVIEW, 1.0, w)
	if _pan != Vector3.ZERO:
		# Verschiebung: je näher herangezoomt, desto weiter; herausgezoomt ein kleiner Spielraum (Insel bleibt im Bild).
		var lim := maxf(_pan_limit(), (goal - center).length())
		var off2 := goal + _pan - center
		off2.y = 0.0
		if off2.length() > lim:
			off2 = off2.normalized() * lim
		goal = center + off2
	var dir: Vector3 = (_fit.position - _fit.target).rotated(Vector3.UP, _yaw)
	return {"position": goal + dir * _zoom, "target": goal}


## Kamera, die glide_to(f, zoom_to) am Ende erreicht (ohne Verschiebung); ändert nichts.
func goal_for(f: Vector3, zoom_to: float) -> Dictionary:
	var keep := [home_focus, _focus, _pan, _zoom]
	home_focus = f
	_focus = Vector3.INF
	_pan = Vector3.ZERO
	_zoom = clampf(zoom_to, ZOOM_MIN, 1.0)
	var g := camera_goal()
	home_focus = keep[0]
	_focus = keep[1]
	_pan = keep[2]
	_zoom = keep[3]
	return g


## Alles, wovon goal_for (bei gleichem Punkt und Zoom), fit_margins und dice_hover_rect abhängen: Ist es gleich, sind
## auch die Kamera und der freie Bereich gleich. Neue Einflüsse auf camera_goal gehören hierher.
func goal_key() -> Array:
	return [_fit.duplicate(), _free_off, _yaw, _pan_radius(), _view_size, Array(fit_margins).duplicate(), dice_hover_rect()]


## Bildpunkt von p für eine Kamera aus goal_for.
func project_goal(p: Vector3, goal: Dictionary) -> Vector2:
	return project(p, goal.position, goal.target, CAMERA_FOV, _view_size)


## Wie project_goal für mehrere Punkte. Der Blick (lens) wird je goal nur einmal berechnet und darin gemerkt.
func project_goal_all(points: PackedVector3Array, goal: Dictionary) -> PackedVector2Array:
	var lens := _goal_lens(goal)
	var out := PackedVector2Array()
	for p in points:
		out.append(_project(p, goal.position, lens, _view_size))
	return out


## Liegt alles, was höchstens radius von p entfernt ist, für die Kamera goal sicher ganz innerhalb oder ganz außerhalb
## des Bildrechtecks r? false heißt: genau nachsehen.
func clear_of_edge(p: Vector3, radius: float, r: Rect2, goal: Dictionary) -> bool:
	var lens := _goal_lens(goal)
	var local: Vector3 = (lens[0] as Basis) * (p - (goal.position as Vector3))
	var depth := -local.z
	if depth < radius * 2.0:
		return false
	# So weit (Bildpunkte, 1 dazu für die Rundung) kann ein Punkt im Umkreis höchstens vom Bildpunkt der Mitte weg sein.
	var side := maxf(absf(local.x), absf(local.y)) / depth
	var reach := float(lens[1]) * 0.5 * _view_size.y * radius * (1.0 + side) / (depth - radius) + 1.0
	var at := _project(p, goal.position, lens, _view_size)
	if not r.grow(reach).has_point(at):
		return true
	return minf(r.size.x, r.size.y) > 2.0 * reach and r.grow(-reach).has_point(at)


func _goal_lens(goal: Dictionary) -> Array:
	if not goal.has("lens"):
		goal["lens"] = _lens(goal.position, goal.target, CAMERA_FOV)
	return goal.lens


## Rechteck (x, z) am Boden (y = 0), das alles umschließt, was für die Kamera goal unter dem Bildrechteck r liegt.
## Reicht r bis an den Horizont, die ganze Ebene.
func ground_under(r: Rect2, goal: Dictionary) -> Rect2:
	var lens := _goal_lens(goal)
	var turn: Basis = (lens[0] as Basis).inverse()
	var eye: Vector3 = goal.position
	var out := Rect2()
	for k in 4:
		var q := Vector2(r.position.x if k % 2 == 0 else r.end.x, r.position.y if k < 2 else r.end.y) / _view_size
		var ray := turn * Vector3((q.x * 2.0 - 1.0) * _view_size.x / _view_size.y / float(lens[1]), (1.0 - q.y * 2.0) / float(lens[1]), -1.0)
		if ray.y > -0.001:
			return Rect2(-1e5, -1e5, 2e5, 2e5)
		var at := eye - ray * (eye.y / ray.y)
		out = Rect2(at.x, at.z, 0.0, 0.0) if k == 0 else out.expand(Vector2(at.x, at.z))
	return out


## Sichtbare Bildgröße (Grundmaß 1280 × 720 bei canvas_items).
func view_size() -> Vector2:
	return _view_size


## 0 = Gesamtansicht, 1 = ganz nah.
func _zoom_t() -> float:
	return (1.0 - _zoom) / (1.0 - ZOOM_MIN)


## Wie weit sich das Kameraziel von der Inselmitte entfernen darf (ganz herangezoomt).
func _pan_radius() -> float:
	return float(_board.radius) * 1.8 if _board != null else 4.0


func _pan_limit() -> float:
	return _pan_radius() * maxf(_zoom_t(), PAN_MIN_T)


func set_pan(p: Vector3) -> void:
	_pan = p
	_clamp_pan()


func _clamp_pan() -> void:
	var lim := _pan_limit()
	if _pan.length() > lim:
		_pan = _pan.normalized() * lim


## Punkt auf der Brettebene (y = 0) unter dem Bildpunkt px; INF ohne Kamera oder bei Blick über den Horizont.
func ground_at(px: Vector2) -> Vector3:
	if _camera == null or not _camera.is_inside_tree():
		return Vector3.INF
	var from := _camera.project_ray_origin(px)
	var dir := _camera.project_ray_normal(px)
	if dir.y > -0.01:
		return Vector3.INF
	return from + dir * (-from.y / dir.y)


## Maus: Brett mit dem Zeiger ziehen (der Punkt unter from_px wandert nach to_px), in den Zoom-Grenzen.
func pan_screen(from_px: Vector2, to_px: Vector2) -> void:
	var a := ground_at(from_px)
	var b := ground_at(to_px)
	if a == Vector3.INF or b == Vector3.INF:
		return
	_pan += Vector3(a.x - b.x, 0.0, a.z - b.z)
	_clamp_pan()


## Maus: um die Insel drehen (Bogenmaß), höchstens ±YAW_MAX.
func rotate_by(a: float) -> void:
	_yaw = clampf(_yaw + a, -YAW_MAX, YAW_MAX)


## Maus: zoomen (d wie zoom_by) zum Punkt unter px hin; der Punkt bleibt etwa unter dem Zeiger.
func zoom_at(px: Vector2, d: float) -> void:
	var old := _zoom
	var before := camera_goal()
	zoom_by(d)
	if _zoom == old or before.is_empty():
		return
	var p := ground_at(px)
	if p != Vector3.INF:
		var tgt: Vector3 = before.target
		# Ziel so, dass p am Platz bleibt; was camera_goal beim Zoomen selbst verschiebt (Mitte des freien
		# Bereichs), gleicht die Verschiebung aus.
		var want := tgt + Vector3(p.x - tgt.x, 0.0, p.z - tgt.z) * (1.0 - _zoom / old)
		var now: Vector3 = camera_goal().target
		_pan += Vector3(want.x - now.x, 0.0, want.z - now.z)
	_clamp_pan()


## Zwei Finger (InputRouter.touch_gesture): Mitte verschiebt das Brett mit, Spreizen zoomt zur Mitte hin,
## Drehen der Finger dreht die Insel mit (in den Grenzen von Zoom und Drehung).
func touch_gesture(from_center: Vector2, to_center: Vector2, scale: float, angle: float) -> void:
	pan_screen(from_center, to_center)
	if scale > 0.0:
		zoom_at(to_center, _zoom / scale - _zoom)
	rotate_by(TOUCH_YAW_SIGN * angle)


## Fingerdrehung -> Kameradrehung: so, dass die Insel im Bild mit den Fingern mitdreht (Test touch_test).
const TOUCH_YAW_SIGN := 1.0


## Gesamtansicht (Pos1, Doppelklick mittlere Maustaste): Verschiebung, Drehung und Zoom zurück.
func reset_view() -> void:
	_glide_left = 0.0
	_pan = Vector3.ZERO
	_yaw = 0.0
	_zoom = default_zoom(_board.radius if _board != null else 2)


func pan() -> Vector3:
	return _pan


func yaw() -> float:
	return _yaw


func _update_camera(delta: float) -> void:
	var goal := camera_goal()
	if goal.is_empty() or _camera == null:
		return
	if not cam_override.is_empty():
		_cam_pos = cam_override.position
		_cam_target = cam_override.target
		_cam_ready = true
	elif not _cam_ready:
		_cam_pos = goal.position
		_cam_target = goal.target
		_cam_ready = true
	else:
		if _glide_left > 0.0:
			delta *= Tempo.rate()  # nur die selbsttätige Fahrt, nicht Maus und Stick
		_glide_left = maxf(0.0, _glide_left - delta)
		var k := 1.0 - exp(-delta * (GLIDE_FOLLOW if _glide_left > 0.0 else CAMERA_FOLLOW))
		_cam_pos = _cam_pos.lerp(goal.position, k)
		_cam_target = _cam_target.lerp(goal.target, k)
	_aim_camera(_cam_pos, _cam_target)
	# Würfel mitführen: Ebene unter dem Würfelplatz im Bild, Größe nach Kameraabstand.
	if _dice != null and _dice_px != Vector2.INF and _dice_anchor != Vector3.INF:
		var sea := unproject_to_plane(_dice_px, _cam_pos, _cam_target, CAMERA_FOV, _view_size, DICE_Y)
		var k := _cam_pos.distance_to(_cam_target) / maxf(0.001, (_fit.position as Vector3).distance_to(_fit.target))
		var c := sea + Vector3(0.425, 0, -0.175) * _dice_scale * k
		_dice_ground = Vector3(c.x, c.z, 0.95 * _dice_scale * k)
		# Auf der Blicklinie anheben (DICE_CLEAR_Y); sehr nahe Kamera: höchstens halber Weg.
		var f := clampf((_cam_pos.y - DICE_CLEAR_Y) / maxf(0.001, _cam_pos.y - DICE_Y), 0.5, 1.0)
		var a := _cam_pos + (sea - _cam_pos) * f
		k *= f
		_dice.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), a - _dice_anchor * k)


## Mittelpunkt für Feldringe: Feldmitte, so hoch, dass der Ring über dem Relief im Randbereich liegt.
func _hex_ring_pos(id: int) -> Vector3:
	var h = _board.hexes[id]
	if not h.land:
		return _v3(h.pos, SEA_H + 0.02)
	var top := 0.0
	for k in 12:
		var a := TAU * k / 12.0
		top = maxf(top, relief(h.terrain, cos(a) * 0.7, sin(a) * 0.7, int(h.number) > 0))
	return _v3(h.pos, TILE_H + top + 0.02)


func world_pos(kind: String, id: int) -> Vector3:
	if _board == null or id < 0:
		return Vector3.ZERO
	match kind:
		"vertex":
			return _v3(_board.vertices[id].pos, TILE_H)
		"edge":
			return _v3(_board.edge_mid(id), TILE_H)
		"hex":
			var h = _board.hexes[id]
			if not h.land:
				return _v3(h.pos, SEA_H)
			# Mitte der Chip-Terrasse (bei der Wüste ohne Chip die Feldmitte).
			if int(h.number) > 0:
				return _v3(h.pos + TERRACE_C, TILE_H + TERRACE_H + 0.04)
			return _v3(h.pos, TILE_H + relief(h.terrain, 0.0, 0.0, false))
	return Vector3.ZERO


func screen_pos(kind: String, id: int) -> Vector2:
	if _camera == null or not _camera.is_inside_tree():
		return Vector2.ZERO
	return _camera.unproject_position(world_pos(kind, id))


## Art der wählbaren Ziele („vertex“, „edge“, „hex“; leer = keine).
func target_kind() -> String:
	return _target_kind


## Ziel unter dem Bildpunkt px (Mauszeiger): das nächste Ziel in Reichweite auf dem Brett, sonst -1.
## Der Zeigerstrahl wird je Ziel auf dessen Höhe geschnitten (Reichweite in Feldmaß, Ecke = 1).
## min_px > 0 (Finger, InputRouter.touch_radius): Jedes Ziel ist mindestens so weit (Bildpunkte) um seine Lage im
## Bild treffbar; es gewinnt das im Bild nächste.
func target_at(px: Vector2, min_px := 0.0) -> int:
	if _camera == null or not _camera.is_inside_tree() or _target_kind == "":
		return -1
	var from := _camera.project_ray_origin(px)
	var dir := _camera.project_ray_normal(px)
	if dir.y > -0.01:
		return -1
	var reach := 0.85 if _target_kind == "hex" else 0.4
	var best := -1
	var best_d := reach
	var best_px := INF
	for id in _target_ids:
		var w := _hex_ring_pos(int(id)) if _target_kind == "hex" else world_pos(_target_kind, int(id))
		var hit := from + dir * ((w.y - from.y) / dir.y)
		var d := Vector2(hit.x - w.x, hit.z - w.z).length()
		if min_px > 0.0:
			if _camera.is_position_behind(w):
				continue
			var sd := _camera.unproject_position(w).distance_to(px)
			if (d < reach or sd <= min_px) and sd < best_px:
				best_px = sd
				best = int(id)
		elif d < best_d:
			best_d = d
			best = int(id)
	return best


## Lage eines Ziels für die Cursor-Navigation: Brettposition in Blickrichtung der Kamera gedreht (x nach rechts,
## y nach unten wie auf dem Bildschirm), aber unabhängig von Zoom und Verschiebung. So bleiben die
## Richtungssprünge stabil, während die Kamera dem Cursor folgt.
func nav_pos(kind: String, id: int) -> Vector2:
	var w := _hex_ring_pos(id) if kind == "hex" else world_pos(kind, id)
	var fwd := Vector2(0, -1)
	if not _fit.is_empty():
		var d: Vector3 = (_fit.target - _fit.position).rotated(Vector3.UP, _yaw)
		if Vector2(d.x, d.z).length() > 0.001:
			fwd = Vector2(d.x, d.z).normalized()
	var right := Vector2(-fwd.y, fwd.x)
	var p := Vector2(w.x, w.z)
	return Vector2(p.dot(right), -p.dot(fwd))


## Cursor-Sprung: halber Öffnungswinkel des Suchkegels und Gewicht der Winkelabweichung.
const NAV_CONE := deg_to_rad(80.0)
const NAV_ANGLE_WEIGHT := 1.6


## Wählt aus ids das Ziel, das von current aus am besten in Richtung dir liegt (beliebiger Winkel: Stick in
## 360°, Steuerkreuz auch diagonal). Kegel um dir, Abstand mit Winkelabweichung gewichtet. Ohne gültige
## Auswahl: das Ziel nahe der Bildmitte.
func step_selection(kind: String, ids: Array, current: int, dir: Vector2) -> int:
	if ids.is_empty():
		return current
	var has_current := false
	for id in ids:
		if int(id) == current:
			has_current = true
			break
	if current < 0 or not has_current:
		var vp := get_viewport()
		var center := vp.get_visible_rect().size * 0.5 if vp != null else Vector2(640, 360)
		var best := int(ids[0])
		var best_d := INF
		for id in ids:
			var d := screen_pos(kind, int(id)).distance_to(center)
			if d < best_d:
				best_d = d
				best = int(id)
		return best
	if dir.length() < 0.01:
		return current
	var from := nav_pos(kind, current)
	var best_id := current
	var best_score := INF
	for id in ids:
		if int(id) == current:
			continue
		var v := nav_pos(kind, int(id)) - from
		var dist := v.length()
		if dist < 0.001:
			continue
		var ang := absf(v.angle_to(dir))
		if ang > NAV_CONE:
			continue
		var score := dist * (1.0 + NAV_ANGLE_WEIGHT * ang * ang)
		if score < best_score:
			best_score = score
			best_id = int(id)
	return best_id


## Weiterschalten (X) durch alle Ziele in fester Reihenfolge: zeilenweise von oben links nach unten rechts
## (wie gelesen), am Ende wieder von vorn. So ist jedes Ziel garantiert erreichbar.
func cycle_selection(kind: String, ids: Array, current: int, step := 1) -> int:
	if ids.is_empty():
		return current
	var order := nav_order(kind, ids)
	var i := order.find(current)
	if i < 0:
		return order[0] if step > 0 else order[-1]
	return order[posmod(i + step, order.size())]


## Reihenfolge fürs Weiterschalten: nach Zeilen (Höhe auf 0,25 Feld gerundet), darin von links nach rechts.
func nav_order(kind: String, ids: Array) -> Array:
	var keyed: Array = []
	for id in ids:
		var p := nav_pos(kind, int(id))
		keyed.append([roundi(p.y / 0.25), p.x, int(id)])
	keyed.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array = []
	for k in keyed:
		out.append(k[2])
	return out


## Zeigt zwei Würfel, die vor der Insel auf dem Wasser liegen; (0, 0) blendet sie aus.
func set_dice(d1: int, d2: int) -> void:
	_last_dice = [d1, d2]
	_dice_mode = "rest"
	_place_dice(d1, d2)


## Zugbeginn: die Würfel schweben groß in der Bildmitte und wackeln einladend, bis throw_dice kommt.
func await_dice() -> void:
	_dice_mode = "await"
	_dice_t = 0.0
	_holding = false
	_hold = 0.0
	_place_dice(5, 3)
	_update_dice(0.0)


## Wurf: die Würfel fliegen vom Schwebeplatz auf ihren Platz, prallen ab, rollen aus und zeigen d1, d2 oben.
## dice_hit bei jedem Aufprall, dice_landed am Ende (nach THROW_SECONDS).
## force (0..1): wie lange die Taste gehalten wurde; ändert nur die Bahn (mehr Überschläge, höhere Sprünge), nie die Augen.
func throw_dice(d1: int, d2: int, speed := 1.0, force := 0.0) -> void:
	_throw_speed = maxf(speed, 0.1)
	if _dice_mode != "await":
		await_dice()
	_holding = false
	_hold = 0.0
	_throw_force = clampf(force, 0.0, 1.0)
	_throw_from.clear()
	for k in _die_nodes().size():
		_throw_from.append(_dice.transform * _die_nodes()[k].transform)
	_throw_vals = [clampi(d1, 1, 6), clampi(d2, 1, 6)]
	_last_dice = _throw_vals.duplicate()
	_throw_hits = [0, 0]
	_dice_t = 0.0
	_dice_mode = "throw"


func dice_mode() -> String:
	return _dice_mode


## Taste gehalten: die schwebenden Würfel rücken zusammen und werden geschüttelt, mit power (0..1) immer wilder.
func hold_dice(on: bool, power := 0.0) -> void:
	_holding = on and _dice_mode == "await"
	_hold = clampf(power, 0.0, 1.0) if _holding else 0.0


func dice_held() -> bool:
	return _holding


## Bildpunkt unter den schwebenden Würfeln (für den Hinweis „A: Würfeln“).
func dice_call_pos() -> Vector2:
	if _dice_center_px == Vector2.INF:
		return Vector2.INF
	return _hover_px() + Vector2(0, HOVER_PX * _view_size.y / 720.0 * 0.95)


## Fläche der schwebenden Würfel samt Ruf „Würfeln“ darunter (Bildpunkte); leer, solange kein Würfelplatz steht.
func dice_hover_rect() -> Rect2:
	if _dice_center_px == Vector2.INF:
		return Rect2()
	var k := _view_size.y / 720.0
	var c := _hover_px()
	return Rect2(c.x - HOVER_PX * 1.6 * k, c.y - HOVER_PX * 0.85 * k, HOVER_PX * 3.2 * k, HOVER_PX * 2.3 * k)


func _hover_px() -> Vector2:
	return _dice_center_px + Vector2(0, dice_hover_drop * _view_size.y / 720.0)


func _die_nodes() -> Array[Node]:
	if _dice == null:
		return [] as Array[Node]
	return _dice.get_children()


func _place_dice(d1: int, d2: int) -> void:
	if _dice == null:
		return
	if _dice_anchor == Vector3.INF:
		_dice_anchor = Vector3(4.0 * _scale(), DICE_Y, 3.2 * _scale())
	_clear(_dice)
	if d1 <= 0 and d2 <= 0:
		return
	var vals := [d1, d2]
	for k in 2:
		var die := MeshInstance3D.new()
		die.name = "Die%d" % k
		die.mesh = _shared("die", _die_mesh)
		die.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # läge falsch, die Würfel sind angehoben
		die.transform = _rest_xf(k, clampi(vals[k], 1, 6))
		_dice.add_child(die)


## Ruhelage eines Würfels (im Würfel-Layer): Augenzahl value oben, leicht gedreht.
func _rest_xf(k: int, value: int) -> Transform3D:
	var b := Basis(Vector3.UP, deg_to_rad(12.0 - k * 27.0)) * face_up(value)
	var pos := _dice_anchor + (Vector3(k * 0.85, 0, -k * 0.35) + Vector3.UP * DIE_SIZE * 0.5) * _dice_scale
	return Transform3D(b.scaled(Vector3.ONE * _dice_scale), pos)


## Drehung, die die Seite mit value Augen nach oben bringt.
static func face_up(value: int) -> Basis:
	var n: Vector3 = DIE_FACES.get(value, Vector3.UP)
	if n == Vector3.DOWN:
		return Basis(Vector3.RIGHT, PI)
	if n == Vector3.UP:
		return Basis.IDENTITY
	return Basis(Quaternion(n, Vector3.UP))


## Welche Augenzahl zeigt nach oben (für Tests)?
static func face_on_top(b: Basis) -> int:
	var best := 1
	var best_y := -2.0
	for v in DIE_FACES:
		var y: float = (b * DIE_FACES[v]).normalized().y
		if y > best_y:
			best_y = y
			best = v
	return best


## Schwebelage eines Würfels (Welt): vor der Kamera über der Bildmitte, langsam drehend, ab und zu ein Wackler.
func _hover_xf(k: int, t: float) -> Transform3D:
	var ground := unproject_to_plane(_hover_px(), _cam_pos, _cam_target, CAMERA_FOV, _view_size, 0.0)
	var dist := _cam_pos.distance_to(ground) * 0.55
	var c := _cam_pos + (ground - _cam_pos).normalized() * dist
	var s := HOVER_PX / 720.0 * 2.0 * dist * tan(deg_to_rad(CAMERA_FOV) * 0.5) / DIE_SIZE
	var right := (_cam_target - _cam_pos).cross(Vector3.UP).normalized()
	var up := right.cross(_cam_target - _cam_pos).normalized()
	c += right * (k - 0.5) * 1.5 * DIE_SIZE * s
	c += up * sin(t * 2.2 + k * 1.3) * 0.08 * DIE_SIZE * s
	var wiggle := exp(-fposmod(t + k * 0.15, 2.4) * 5.0) * sin(t * 32.0) * 0.3
	var rot := Basis.from_euler(Vector3(0.55 + 0.12 * sin(t * 1.7 + k), t * 0.9 + k * 1.9, 0.35 + 0.1 * sin(t * 2.3 + k * 2.0) + wiggle))
	if _holding:
		# In der Hand: enger beieinander, rütteln hin und her und kullern übereinander; mit der Kraft schneller und weiter.
		var a := 0.45 + 0.55 * _hold
		var ph := t * (20.0 + 16.0 * _hold)
		c -= right * (k - 0.5) * 0.15 * DIE_SIZE * s
		c += (right * sin(ph + k * 2.1) * 0.12 + up * absf(sin(ph * 0.5 + k * 1.7)) * 0.16) * a * DIE_SIZE * s
		rot = rot * Basis.from_euler(Vector3(sin(ph * 0.7 + k) * 1.2 * a, t * 6.0 * a + k, cos(ph * 0.6 + k * 2.0) * 0.9 * a))
	return Transform3D(rot.scaled(Vector3.ONE * s), c)


func _update_dice(delta: float) -> void:
	if _dice_mode == "rest" or _dice == null:
		return
	_dice_t += delta * (_throw_speed if _dice_mode == "throw" else 1.0)
	var can_place := _dice_center_px != Vector2.INF and _cam_ready and _view_size != Vector2.ZERO
	var nodes := _die_nodes()
	if _dice_mode == "await":
		if can_place:
			for k in nodes.size():
				nodes[k].transform = _dice.transform.affine_inverse() * _hover_xf(k, _dice_t)
		return
	# Wurf: je Würfel eine vorberechnete Bahn (Fall, zwei Abpraller, Ausrollen), Augenzahl landet oben.
	for k in nodes.size():
		var tk := clampf((_dice_t - DIE_LAG * k) / (THROW_SECONDS - DIE_LAG), 0.0, 1.0)
		while _throw_hits[k] < DICE_HITS.size() and tk >= DICE_HITS[_throw_hits[k]][0]:
			dice_hit.emit(float(DICE_HITS[_throw_hits[k]][1]))
			_throw_hits[k] += 1
		if can_place and k < _throw_from.size():
			var to := _dice.transform * _rest_xf(k, _throw_vals[k])
			nodes[k].transform = _dice.transform.affine_inverse() * throw_xf(_throw_from[k], to, tk, _throw_force)
	if _dice_t >= THROW_SECONDS:
		set_dice(_throw_vals[0], _throw_vals[1])
		dice_landed.emit()


## Lage eines geworfenen Würfels zum Anteil t (0 = Start, 1 = Ruhelage to); Bahn in Welt-Koordinaten.
## force (0..1): kräftiger geworfen = höhere Sprünge und mehr Überschläge; Start und Endlage bleiben gleich.
static func throw_xf(from: Transform3D, to: Transform3D, t: float, force := 0.0) -> Transform3D:
	var jump := 1.0 + 0.9 * force
	var h1: float = DICE_HITS[0][0]
	var h2: float = DICE_HITS[1][0]
	var h3: float = DICE_HITS[2][0]
	var edge := to.basis.get_scale().x * DIE_SIZE
	var e := 1.0 - pow(1.0 - t, 4.0)
	var p := from.origin.lerp(to.origin, e)
	var ground := to.origin.y
	if t < h1:
		var s := t / h1
		p.y = lerpf(from.origin.y, ground, s * s) + 4.0 * s * (1.0 - s) * 0.4 * edge * jump
	elif t < h2:
		var s := (t - h1) / (h2 - h1)
		p.y = ground + 4.0 * s * (1.0 - s) * 0.55 * edge * jump
	elif t < h3:
		var s := (t - h2) / (h3 - h2)
		p.y = ground + 4.0 * s * (1.0 - s) * 0.18 * edge * jump
	else:
		p.y = ground
	# Drehung: vom Schwebewinkel über zwei Überschläge zur Endlage, zum Ende hin immer langsamer.
	var w := pow(1.0 - t, 1.6)
	var q_to := to.basis.get_rotation_quaternion()
	var q_from := from.basis.get_rotation_quaternion()
	var dir := Vector3(to.origin.x - from.origin.x, 0, to.origin.z - from.origin.z)
	var axis := Vector3.UP.cross(dir).normalized() if dir.length() > 0.001 else Vector3.RIGHT
	var spin := Quaternion((q_to.inverse() * axis).normalized(), TAU * float(2 + roundi(2.0 * force)) * w)  # ganze Umdrehungen: Start bleibt die Schwebelage
	var q := q_to * spin * Quaternion.IDENTITY.slerp(q_to.inverse() * q_from, w)
	# Gekippt steht eine Ecke tiefer als die Seitenmitte: anheben, solange er noch nicht flach liegt.
	p.y += 0.36 * edge * minf(1.0, w * 3.0)
	var sc := lerpf(from.basis.get_scale().x, to.basis.get_scale().x, smoothstep(0.0, h1 * 0.7, t))
	return Transform3D(Basis(q).scaled(Vector3.ONE * sc), p)


# --- Aufbau ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	# Nicht im Bild der Entdeckung selbst: Dort laufen schon Nebel, Gebäude und Schiffe.
	if _ext_stage != "" and Engine.get_process_frames() != _ext_frame:
		_extend_step(EXT_BUDGET)
	# Tempowechsel gleitet, damit Schiffe und Wellen nicht ruckartig langsamer werden; Stillstand gilt sofort.
	_flow = 0.0 if _calm <= 0.0 else move_toward(_flow, _calm, delta)
	_ambient += delta * _flow
	if _mat_cache.has("smoke"):
		_mat_cache["smoke"].set_shader_parameter("clock", _ambient)
	if stick_vector.is_valid():
		pan_stick(stick_vector.call(), delta)
	_update_camera(delta)
	_update_dice(delta)
	_scale_chips()
	_hide_covered_signs()
	if _selected_node != null and is_instance_valid(_selected_node):
		var s := 1.0 + 0.1 * sin(_time * 5.0)
		_selected_node.scale = Vector3(s, s, s)
		var e := 0.15 + 0.6 * (0.5 + 0.5 * sin(_time * 5.0))
		for m in _selected_node.find_children("*", "MeshInstance3D", true, false):
			var mat = m.material_override
			if mat is StandardMaterial3D:
				mat.emission_energy_multiplier = e
	_glide_peers(delta)
	_animate_life()
	_turn_sails()
	if _storm_node != null and is_instance_valid(_storm_node):
		var c := _storm_node.get_node_or_null("Cloud")
		if c != null:
			c.position.y = 1.0 + 0.05 * sin(_time * 1.6)
			c.rotation.y = _time * 0.2


## Zahlenchips bei weitem Zoom (große Bretter, Gesamtansicht): mindestens CHIP_MIN_PX im Bild (bezogen auf 720
## Zeilen), höchstens CHIP_MAX_K-fach. Nah dran bleibt alles in Originalgröße.
const CHIP_MIN_PX := 33.0
const CHIP_MAX_K := 1.45


## Vergrößerung der Chips für die Kamera bei pos mit Blick auf target (Bildhöhe zählt nicht: Maß ist 720 Zeilen).
static func chip_scale(pos: Vector3, target: Vector3, fov_deg: float) -> float:
	var dist := maxf(pos.distance_to(target), 0.01)
	var px := 2.0 * CHIP_R * 720.0 / (2.0 * dist * tan(deg_to_rad(fov_deg) * 0.5))
	return clampf(CHIP_MIN_PX / px, 1.0, CHIP_MAX_K)


## Setzt die Chipgröße nach dem Kameraabstand; zusammengefasste Teile (MultiMesh) bekommen ihre neue Lage.
func _scale_chips() -> void:
	if _static == null or archipel_props or not _cam_ready:
		return
	var k := chip_scale(_cam_pos, _cam_target, CAMERA_FOV)
	if absf(k - _chip_k) < 0.004:
		return
	_chip_k = k
	for i in _board.hexes.size():
		var chip := _static.get_node_or_null("Chip%d" % i) as Node3D
		if chip == null:
			continue
		chip.scale = Vector3.ONE * k
		for mi in chip.find_children("*", "MeshInstance3D", true, false):
			if mi.has_meta("mm"):
				var d: Array = mi.get_meta("mm")
				(d[0] as MultiMesh).set_instance_transform(int(d[1]), _relative_transform(mi, _static))


## Hafenschilder, die (herangezoomt) unter einer Tafel der Oberfläche lägen (fit_margins, fit_blocks), werden
## ausgeblendet statt halb verdeckt; in der Gesamtansicht liegt ohnehin keines darunter (fit_camera).
func _hide_covered_signs() -> void:
	if _camera == null or _sign_nodes.is_empty() or scenery or fit_margins.size() != 4 or not _camera.is_inside_tree():
		return
	var size := get_viewport().get_visible_rect().size
	# Tafeln: links die Spielerspalte, unten Hand und Aktionsleiste, dazu die Sperrflächen (Protokoll, Leiste).
	var blocks := block_rects(fit_blocks, size)
	blocks.append(Rect2(0, 0, fit_margins[0] + UiTheme.hud_inset(size), size.y))
	blocks.append(Rect2(0, size.y - fit_margins[3], size.x, fit_margins[3]))
	var sz := sign_pixels(_camera.fov, size, _sign_k)
	for i in _sign_nodes:
		var s: Node3D = _sign_nodes[i]
		var covered := _camera.is_position_behind(s.global_position)
		# Knapp anstoßen zählt nicht (3 px).
		var r := Rect2(_camera.unproject_position(s.global_position) - sz * 0.5, sz).grow(-3.0)
		if not covered:
			for b in blocks:
				if (b as Rect2).intersects(r):
					covered = true
					break
		if covered != _sign_covered.has(i):
			if covered:
				_sign_covered[i] = true
			else:
				_sign_covered.erase(i)
			s.visible = not covered


## Lebendiges Brett: Tempo über die Umgebungsuhr, Ausschlag mal _calm (bei Eingaben halb so stark).
## Wind, Rauch und Wasser laufen im Shader; hier nur wenige Knoten (Schafe, Möwen,
## Schaumlinie; zusammen höchstens 40 CPU-bewegte Objekte).
func _animate_life() -> void:
	var t := _ambient
	for b in _boats:
		var bn: Node3D = b[0]
		var ph: float = b[1]
		# Vor Anker auf denselben Wellen wie das Wasser, dazu ein kleines eigenes Schaukeln.
		var w := sea_wave(Vector2(bn.position.x, bn.position.z))
		var side := Vector3(w.y, 0, w.z) * bn.basis.orthonormalized()
		bn.rotation.z = side.x + sin(t * 1.6 + ph) * 0.05 * _flow
		bn.rotation.x = -side.z + sin(t * 1.1 + ph * 2.0) * 0.03 * _flow
		bn.position.y = SEA_H - 0.01 + w.x
	if _sea_life != null:
		_sea_life.animate(t, _calm)
	if _sea_mat != null:
		# Wellen und Brandung laufen mit der Umgebungsuhr: ohne Sprung beim Tempowechsel, Stillstand bei „Bewegung reduzieren“.
		_sea_mat.set_shader_parameter("clock", t)


## Welle an der Stelle p: Höhe über dem ruhigen Wasser (SEA_H - 0.01) und Gefälle in x und z; wie sea_waves.gdshaderinc.
func sea_wave(p: Vector2) -> Vector3:
	var t := _ambient * 6.2831 / WAVE_PERIOD
	var a := p.x * 1.22 + p.y * 0.71 + t
	var b := p.x * -0.83 + p.y * 1.49 + t * 0.8
	var c := p.x * 1.93 + p.y * -1.37 + t * 1.3
	var d := p.x * 0.37 + p.y * 0.52 - t * 0.55
	var ca := cos(a)
	var cb := cos(b)
	var cc := cos(c) * 0.7
	var cd := cos(d) * 0.6
	return Vector3(sin(a) + sin(b) + 0.7 * sin(c) + 0.6 * sin(d), 1.22 * ca - 0.83 * cb + 1.93 * cc + 0.37 * cd,
		0.71 * ca + 1.49 * cb - 1.37 * cc + 0.52 * cd) * 0.36 * WAVE_H


## Uhr der Wellen (für das Kielwasser der Schiffe).
func sea_clock() -> float:
	return _ambient


## Stärke aller Umgebungsbewegung: 1 normal, 0,5 während einer Eingabe, 0 = „Bewegung reduzieren“
## (dann steht alles außer dem Wasser still).
func set_calm(v: float) -> void:
	_calm = v
	for key in _mat_cache:
		var m = _mat_cache[key]
		if m is ShaderMaterial and m.shader == PROP_TOON_SHADER:
			m.set_shader_parameter("calm", v)


func _layer(n: String) -> Node3D:
	var l := Node3D.new()
	l.name = n
	add_child(l)
	return l


func _clear(n: Node) -> void:
	if n == null:
		return
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


## Weiches, warmes Licht einer tief stehenden Sonne mit langen, weichen Schatten; pastelliger Himmel,
## helles Umgebungslicht (weiche Kontraste), Filmic-Tonemapping, leicht entsättigt, sanftes Bloom und ein Hauch
## warmer Dunst. SSAO/SDFGI gibt es im Mobile-Renderer nicht: die Umgebungsverdeckung zeichnet der
## Gelände-Shader (Kontaktschatten unter Requisiten, dunklere Fugen), wie eingebacken und ohne Mehrkosten.
## Web-Renderer (Compatibility, Godot 4.8): Mit beschatteter Sonne rechnet er Umgebungslicht, Nebel und
## Flächennormalen falsch, das Bild wird deutlich heller und blass (W2, docs/web.md). Dort darum ohne
## Sonnenschatten; nach einem Engine-Fix hier auf true stellen. Windows (Mobile-Renderer) immer mit Schatten.
const WEB_SUN_SHADOWS := false


static func sun_shadows() -> bool:
	return WEB_SUN_SHADOWS or RenderingServer.get_current_rendering_method() != "gl_compatibility"


func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#8db3cf")
	sky_mat.sky_horizon_color = Color("#f2e0c6")
	sky_mat.ground_horizon_color = Color("#a8cbc3")
	sky_mat.ground_bottom_color = Color("#3d8088")
	sky_mat.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.7
	env.ambient_light_color = Color("#f6e4cc")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Kartentisch (Mattis 23.12.): die Spielwelt leicht gedämpft, damit die Oberfläche ruhig davor steht – nur leicht.
	env.tonemap_exposure = 0.97
	env.tonemap_white = 5.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.82
	env.adjustment_contrast = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color("#efdcc4")
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.1
	# Echte SSAO nur im Forward+-Renderer (Vergleich: --rendering-method forward_plus); Mobile ignoriert es.
	env.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_radius = 0.5
	env.ssao_intensity = 1.2
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	_static.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#ffd3a3")  # warmes Nachmittagslicht
	sun.light_energy = 2.15
	sun.shadow_enabled = sun_shadows()
	sun.shadow_blur = 4.0  # sehr weiche Schattenkanten
	sun.light_angular_distance = 3.0
	sun.shadow_opacity = 0.9  # Schatten nie schwarz, Umgebungslicht hellt auf
	sun.directional_shadow_max_distance = 40.0
	sun.rotation_degrees = Vector3(-30, -55, 0)  # tiefer Sonnenstand, lange Schatten
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_static.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = Color("#bccbdb")  # kühles Himmelslicht von der Gegenseite
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-40, 130, 0)
	_static.add_child(fill)


## Wenige facettierte Büsche auf Weide und Wald (Low-Poly, kein dichtes Gras; ohne Schatten, wiegen im Wind).
## Feste Saat je Feld, frei von Chip-Terrasse, Randzone (Straßen, Gebäude) und Requisiten.
func _build_flora() -> void:
	var bushes: Array = []
	var rng := RandomNumberGenerator.new()
	for i in _board.hexes.size():
		var h = _board.hexes[i]
		if not h.land or not BUSH_COLORS.has(h.terrain):
			continue
		var terrain: String = h.terrain
		var terrace := int(h.number) > 0
		rng.seed = 9173 + i * 31
		var avoid: Array = []
		for e in PROP_LAYOUT.get(terrain, []):
			avoid.append(e[1])
		var base: Color = BUSH_COLORS[terrain]
		for k in (7 if terrain == "pasture" else 4):
			var p := Vector2.ZERO
			var ok := false
			for _t in 10:
				p = Vector2(rng.randf_range(-0.78, 0.78), rng.randf_range(-0.78, 0.78))
				if hex_r(p.x, p.y) > 0.78 or (terrace and p.distance_to(TERRACE_C) < TERRACE_FLAT):
					continue
				ok = avoid.all(func(a): return p.distance_to(a) > 0.11)
				if ok:
					break
			if not ok:
				continue
			var y := TILE_H + relief(terrain, p.x, p.y, terrace)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 1.5))
			var shade := rng.randi() % 3
			bushes.append([Transform3D(b, _v3(h.pos + p, y - 0.005)), base.lightened(0.08 * (shade - 1)) if shade != 1 else base])
	# Je Farbe ein MultiMesh mit eigenem Material (Farbe als albedo; ein Draw Call je Farbe).
	var groups := {}
	for item in bushes:
		var key := "bush_" + (item[1] as Color).to_html()
		if not groups.has(key):
			groups[key] = [[], _flora_mat(item[1])]
		groups[key][0].append(item[0])
	for key in groups:
		var list: Array = groups[key][0]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _shared("bush", _bush_mesh)
		mm.instance_count = list.size()
		for k in list.size():
			mm.set_instance_transform(k, list[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = key.capitalize().replace(" ", "")
		mmi.set_meta("flora", true)
		mmi.multimesh = mm
		mmi.material_override = groups[key][1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_static.add_child(mmi)


## Material für Büsche: Requisiten-Shader mit Wind, Farbe als albedo (im Cache, damit set_calm wirkt).
func _flora_mat(col: Color) -> ShaderMaterial:
	var key := "flora_" + col.to_html()
	if not _mat_cache.has(key):
		var t := ShaderMaterial.new()
		t.shader = PROP_TOON_SHADER
		t.set_shader_parameter("wind", 0.35)
		t.set_shader_parameter("saturation", 0.9)
		t.set_shader_parameter("albedo", col)
		_mat_cache[key] = t
	return _mat_cache[key]


## Low-Poly-Büschel: zwei flache, facettierte Kegel (5 Seiten) nebeneinander, unten dunkler.
static func _bush_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blob in [[Vector3(-0.015, 0, 0.005), 0.042, 0.06], [Vector3(0.025, 0, -0.01), 0.032, 0.045]]:
		var c: Vector3 = blob[0]
		var r: float = blob[1]
		var h: float = blob[2]
		var top := c + Vector3(0, h, 0)
		for k in 5:
			var a0 := k * TAU / 5.0 + 0.3
			var a1 := a0 + TAU / 5.0
			var p0 := c + Vector3(cos(a0) * r, 0.006, sin(a0) * r)
			var p1 := c + Vector3(cos(a1) * r, 0.006, sin(a1) * r)
			for v in [p1, p0, top]:
				st.set_color(Color(0.7, 0.7, 0.68) if v != top else Color(1.08, 1.08, 1.04))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Möwen, Fische und Segelboot rund um die Insel; Abstände ab der äußersten Wasserlinie.
## Fürs Ohr: das fahrende Segelboot vor der Insel (ship_sounds.gd).
func sail_voices() -> Array:
	return [["sail", _sea_life.boat_at(), 0.5 * _flow]] if _sea_life != null and _flow > 0.0 else []


func _build_sea_life() -> void:
	var far := 0.0
	for h in _board.hexes:
		if h.land:
			far = maxf(far, h.pos.length())
	_sea_life = SeaLife.new()
	_static.add_child(_sea_life)
	_sea_life.wave = sea_wave
	_sea_life.setup(far + _shore_radius(), SEA_H, _sea_mat)


## Plätze im Wasser direkt an der Insel (Meerfelder ohne Hafen): Leuchtturm ganz hinten (verdeckt nichts),
## Fischerboote gleichmäßig hinten und an den Seiten verteilt (vorne liegen HUD und Würfel). Hängt nur vom Brett ab.
static func coast_spots(board) -> Dictionary:
	var used := {}
	for hb in board.harbors:
		used[int(hb.sea_hex)] = true
	for hi in board.no_deco:
		used[int(hi)] = true
	var cands: Array = []
	for i in board.hexes.size():
		var h = board.hexes[i]
		if h.land or used.has(i):
			continue
		for n in board.neighbors_of_hex(i):
			if board.hexes[n].land:
				cands.append(i)
				break
	if cands.is_empty():
		return {"lighthouse": -1, "boats": [], "boat_pos": []}
	cands.sort_custom(func(a, b): return board.hexes[a].pos.y < board.hexes[b].pos.y)
	var lh: int = cands.pop_front()
	# Fischerboote nie an oder nahe einem Hafen (sie sähen aus wie ein Schiff, das dort anlegt); im Archipel gar nicht,
	# dort kann an jeder Küste ein Steg entstehen.
	# Liegt das Meerfeld zu nah, rückt das Boot ein Stück weiter hinaus.
	var spot := {}
	for i in cands:
		var h = board.hexes[i]
		for out in [0.0, 0.6, 1.2, 1.8]:
			var p: Vector2 = h.pos + h.pos.normalized() * out
			if far_from_harbors(board, p) and p.distance_to(board.hexes[lh].pos) > 1.2:
				spot[i] = p
				break
	var free: Array = cands.filter(func(i): return board.deco_boats and spot.has(i) and spot[i].y < 0.5)
	free.sort_custom(func(a, b): return board.hexes[a].pos.angle() < board.hexes[b].pos.angle())
	var n_boats := mini(2 if int(board.radius) <= 2 else 3, free.size())
	var boats: Array = []
	var at: Array = []
	for k in n_boats:
		boats.append(free[int((k + 0.5) * free.size() / float(n_boats))])
		at.append(spot[boats[-1]])
	return {"lighthouse": lh, "boats": boats, "boat_pos": at}


## Weit genug weg von jedem Hafen (Meerfeld und Ecken des Anlegers) für ein Deko-Boot?
static func far_from_harbors(board, p: Vector2) -> bool:
	for hb in board.harbors:
		if p.distance_to(board.hexes[int(hb.sea_hex)].pos) < BOAT_HARBOR_GAP:
			return false
		for vi in hb.vertices:
			if p.distance_to(board.vertices[int(vi)].pos) < BOAT_HARBOR_GAP:
				return false
	return true


## Leuchtturm und Fischerboote (Modelle deco_leuchtturm/deco_fischerboot, sonst einfache Ersatzformen).
func _build_coast() -> void:
	_boats = []
	var spots := coast_spots(_board)
	if int(spots.lighthouse) >= 0:
		var lh := _load_model("deco_leuchtturm")
		if lh == null:
			lh = _make_lighthouse()
		else:
			_toonify(lh)
			lh.scale = Vector3.ONE * COAST_SCALE
		lh.name = "Leuchtturm"
		lh.position = _v3(_board.hexes[spots.lighthouse].pos, SEA_H)
		_static.add_child(lh)
	for k in spots.boats.size():
		var p: Vector2 = spots.boat_pos[k]
		var boat := _load_model("deco_fischerboot")
		if boat == null:
			boat = _make_boat()
		else:
			_toonify(boat)
			boat.scale = Vector3.ONE * COAST_SCALE
		var holder := Node3D.new()
		holder.name = "Boat%d" % k
		holder.position = _v3(p, SEA_H)
		# Längs zur Küste ausgerichtet.
		holder.rotation.y = -p.angle() + PI * 0.5
		holder.add_child(boat)
		_static.add_child(holder)
		_boats.append([holder, k * 2.3])


func _make_lighthouse() -> Node3D:
	var root := Node3D.new()
	var rock := MeshInstance3D.new()
	rock.mesh = _shared("lh_rock", _cyl_mesh.bind(0.22, 0.12, 7))
	rock.material_override = _matte(Color("#8d8a84"))
	rock.position.y = 0.04
	root.add_child(rock)
	for k in 3:
		var ring := MeshInstance3D.new()
		ring.mesh = _shared("lh_ring", _cyl_mesh.bind(0.09, 0.16, 10))
		ring.material_override = _matte(Color("#f4f1e8") if k % 2 == 0 else Color("#c8312a"))
		ring.position.y = 0.18 + 0.16 * k
		ring.scale = Vector3.ONE * (1.0 - 0.1 * k)
		root.add_child(ring)
	var lamp := MeshInstance3D.new()
	lamp.mesh = _shared("lh_lamp", _cyl_mesh.bind(0.07, 0.1, 10))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#ffd27a")
	glow.emission_enabled = true
	glow.emission = Color("#ffd27a")
	lamp.material_override = glow
	lamp.position.y = 0.63
	root.add_child(lamp)
	_toon_prop(root, 0.0)
	return root


func _make_boat() -> Node3D:
	var root := Node3D.new()
	root.scale = Vector3.ONE * 1.4
	var hull := MeshInstance3D.new()
	hull.mesh = _shared("boat_hull", _box_mesh.bind(Vector3(0.34, 0.07, 0.13)))
	hull.material_override = _matte(Color("#8b5e34"))
	hull.position.y = 0.03
	root.add_child(hull)
	var mast := MeshInstance3D.new()
	mast.mesh = _shared("boat_mast", _cyl_mesh.bind(0.012, 0.3, 6))
	mast.material_override = _matte(Color("#4a2f18"))
	mast.position.y = 0.2
	root.add_child(mast)
	var sail := MeshInstance3D.new()
	sail.mesh = _shared("boat_sail", _box_mesh.bind(Vector3(0.14, 0.18, 0.01)))
	sail.material_override = _matte(Color("#f4f1e8"))
	sail.position = Vector3(0.07, 0.2, 0)
	root.add_child(sail)
	_toon_prop(root, 0.0)
	return root


## Meer (60 × 60 E je Standardbrett): eigener Shader mit Farbstufen, Wellenkämmen und sanften Vertex-Wellen.
func _build_sea() -> void:
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	var sea_size := 60.0 * maxf(1.0, _scale())
	sea.mesh = _sea_mesh(sea_size)
	sea.position = Vector3(0, SEA_H - 0.01, 0)
	var m := ShaderMaterial.new()
	m.shader = SEA_SHADER
	m.set_shader_parameter("masche", sea_size / SEA_COLS * 1.9)  # längste Kante im verschobenen Gitter
	_sea_coast(m)
	m.set_shader_parameter("shore_apothem", _shore_radius() * 0.866)
	# Sandgrund im Flachwasser: heller, feiner Sand des Strands (unter Wasser türkis gefiltert, nicht braun).
	m.set_shader_parameter("sand", BOARD_SAND.lightened(0.12))
	m.set_shader_parameter("foam_color", FOAM_COLOR)
	# Klares, ruhiges Wasser: hell-türkis, wenig Absorption (Grund lange sichtbar), weiche Wellen, wenig Schaum.
	m.set_shader_parameter("deep", Color("#2e7d88"))
	m.set_shader_parameter("body", Color("#62bab5"))
	m.set_shader_parameter("absorb", Vector3(1.5, 0.55, 0.42))
	m.set_shader_parameter("foam_amount", 0.7)
	m.set_shader_parameter("gloss_rough", 0.4)  # tief stehende Sonne: weicher Glanz statt Glitzerfeld
	# Low-Poly: facettierte, sanfte Wellen (höhere Vertex-Wellen auf dem groben Gitter, eine Normale je Fläche).
	m.set_shader_parameter("amplitude", WAVE_H)
	m.set_shader_parameter("wave_period", WAVE_PERIOD)
	sea.material_override = m
	_sea_mat = m
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_static.add_child(sea)


## Küste für den Meer-Shader: Mitten der Landfelder (Abstandsfeld).
func _sea_coast(m: ShaderMaterial) -> void:
	var centers := PackedVector2Array()
	for h in _board.hexes:
		if h.land and centers.size() < 128:
			centers.append(h.pos)
	m.set_shader_parameter("land", centers)
	m.set_shader_parameter("land_count", centers.size())


## Wellengitter: Dreiecke mit versetzten Reihen und unregelmäßig verschobenen Ecken. Auf einem geraden Gitter aus
## Vierecken spiegeln ganze Vierecke gleich und man sieht große helle Rechtecke im Wasser. Benachbarte Dreiecke
## beginnen und enden an verschiedenen Ecken: Der Farbton je Dreieck (feld in sea.gdshader) hängt an einer davon.
static func _sea_mesh(size: float) -> ArrayMesh:
	var step := Vector2(size / SEA_COLS, size / SEA_ROWS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	for y in SEA_ROWS + 1:
		for x in SEA_COLS + 1:
			var p := Vector2(x + (0.5 if y % 2 == 1 else 0.0) + rng.randf_range(-0.27, 0.27), y + rng.randf_range(-0.27, 0.27)) * step
			verts.append(Vector3(p.x - size * 0.5, 0, p.y - size * 0.5))
			if x == SEA_COLS or y == SEA_ROWS:
				continue
			var i := y * (SEA_COLS + 1) + x
			var d := i + SEA_COLS + 1
			if y % 2 == 1:
				idx.append_array([i, i + 1, d + 1, d + 1, d, i])
			else:
				idx.append_array([i, i + 1, d, d + 1, d, i + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# Die Wellen heben die Ecken erst im Shader.
	m.custom_aabb = AABB(Vector3(-size * 0.5, -0.5, -size * 0.5), Vector3(size, 1.0, size))
	return m


## Unter der Insel ein Strand für das ganze Brett (ein Draw Call): oben flach (auch in den Fugen zwischen den
## Feldern), dann flach abfallend unter die Wasserlinie. Flachwasser, Sandgrund und Brandung zeichnet der
## Meer-Shader (sea.gdshader).
func _build_base() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Beach"
	mi.mesh = _beach_mesh()
	var m := ShaderMaterial.new()
	m.shader = STRAND_SHADER
	m.set_shader_parameter("sand", BEACH_COLOR)
	m.set_shader_parameter("wasser_h", SEA_H)
	mi.material_override = m
	_static.add_child(mi)


func _beach_mesh() -> ArrayMesh:
	return _land_skirt_mesh(1.0 + BEACH_W, 1.0 + BEACH_W + BEACH_SLOPE_W, TILE_H - 0.02, BEACH_FOOT_H)


## Radius (Feldmitte -> Ecke) der Wasserlinie auf dem schrägen Strand.
static func _shore_radius() -> float:
	var y_top := TILE_H - 0.02
	var k := (y_top - (SEA_H - 0.01)) / (y_top - BEACH_FOOT_H)
	return 1.0 + BEACH_W + BEACH_SLOPE_W * k


## Vereinigte Landfläche mit schrägen Seiten (Kegelstumpf je Feld): r_top auf y1, r_bot auf y0.
func _land_skirt_mesh(r_top: float, r_bot: float, y1: float, y0: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slope := Vector2(y1 - y0, r_bot - r_top).normalized()
	for h in _board.hexes:
		if not h.land:
			continue
		var o := Vector3(h.pos.x, 0, h.pos.y)
		for i in 6:
			var a0 := deg_to_rad(60.0 * i - 30.0)
			var a1 := deg_to_rad(60.0 * (i + 1) - 30.0)
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			_tri(st, o + Vector3(0, y1, 0), o + d0 * r_top + Vector3(0, y1, 0), o + d1 * r_top + Vector3(0, y1, 0), Vector3.UP)
			var e := Vector3(cos(deg_to_rad(60.0 * i)), 0, sin(deg_to_rad(60.0 * i)))
			var n := (e * slope.x + Vector3.UP * slope.y).normalized()
			var pt := o + d0 * r_top + Vector3(0, y1, 0)
			var qt := o + d1 * r_top + Vector3(0, y1, 0)
			var pb := o + d0 * r_bot + Vector3(0, y0, 0)
			var qb := o + d1 * r_bot + Vector3(0, y0, 0)
			_tri(st, pb, pt, qt, n)
			_tri(st, pb, qt, qb, n)
	return st.commit()


func _build_hex(i: int) -> void:
	var h = _board.hexes[i]
	# Meerfelder zeichnet das durchgehende Meer (_build_sea); Häfen stehen trotzdem auf ihnen.
	if not h.land:
		return
	var terrain: String = h.terrain
	var node := _make_tile(terrain, int(h.number) > 0)
	node.name = "Hex%d" % i
	node.position = _v3(h.pos, 0.0)
	_static.add_child(node)
	if int(h.number) > 0 and not scenery:
		_build_chip(i)
	if h.land:
		_add_props(node, terrain, i, int(h.number) > 0)


## Requisiten je Landschaft (designkonzept.md, Abschnitt 3): [Modell, Lage im Feld, Drehung in Grad, Größe].
## Leitmerkmal hinten mittig, Nebenrequisiten hinten und seitlich; vorne bleiben Chip und Rohstoffsymbol frei.
## Lage in Feldkoordinaten (Kantenlänge 1, -Y = hinten, weg von der Kamera), alles auf dem Sockel (r ≤ 0,64)
## und mindestens 0,5 von der Chip-Terrasse entfernt.
const PROP_LAYOUT := {
	"forest": [["prop_tanne_gross", Vector2(0.0, -0.58), 0, 1.2], ["prop_tanne_gross", Vector2(-0.36, -0.44), 25, 1.1],
		["prop_tanne_gross", Vector2(0.36, -0.46), -10, 1.05], ["prop_tanne_klein", Vector2(-0.18, -0.32), 40, 1.1],
		["prop_tanne_klein", Vector2(0.2, -0.3), -15, 1.0], ["prop_tanne_gross", Vector2(-0.58, -0.12), 70, 0.95],
		["prop_laubbaum", Vector2(0.58, -0.14), 10, 1.1], ["prop_laubbaum", Vector2(-0.58, 0.2), -30, 1.0],
		["prop_tanne_klein", Vector2(-0.46, 0.4), 5, 0.95], ["prop_holzstapel", Vector2(0.58, 0.22), -25, 1.0]],
	"pasture": [["prop_zaun_trog", Vector2(0.0, -0.6), 0, 1.0], ["prop_schaf", Vector2(-0.3, -0.44), 20, 1.1],
		["prop_schaf", Vector2(0.36, -0.38), -35, 1.1], ["prop_schaf", Vector2(-0.58, 0.1), 60, 1.05],
		["prop_schaf", Vector2(0.58, 0.14), -70, 1.05], ["prop_schaf", Vector2(0.1, -0.32), 160, 0.95]],
	"fields": [["prop_windmuehle", Vector2(0.0, -0.56), 15, 1.1], ["prop_garbe", Vector2(-0.44, -0.34), 0, 1.15],
		["prop_garbe", Vector2(-0.6, 0.1), 30, 1.1], ["prop_garbe", Vector2(0.6, 0.14), -40, 1.1],
		["prop_garbe", Vector2(-0.22, -0.34), 70, 1.0], ["prop_vogelscheuche", Vector2(0.42, -0.36), -20, 1.1]],
	"hills": [["prop_brennofen", Vector2(0.0, -0.56), 10, 1.15], ["prop_ziegelstapel", Vector2(-0.5, -0.22), 25, 1.15],
		["prop_ziegelstapel", Vector2(0.52, -0.2), -30, 1.1], ["prop_ziegelstapel", Vector2(-0.56, 0.22), 60, 1.0]],
	# Gebirge: Felsmassive mit Graten, Felsbändern, Schneerinnen und Schneekappe (im Code gebaut, ROCK_PEAK und
	# ROCK_PEAK_B), Geröll am Fuß, dunkle Nadelbäume an den unteren Hängen, einfache graue Steinbrocken am Rand (Erz = Stein, keine Kristalle).
	"mountains": [[ROCK_BOULDER, Vector2(0.58, 0.16), -40, 0.9], [ROCK_BOULDER, Vector2(-0.56, 0.3), 20, 0.85],
		[ROCK_PEAK, Vector2(-0.2, -0.42), 0, 1.0], [ROCK_PEAK_B, Vector2(0.3, -0.36), 70, 0.85],
		[ROCK_PEAK, Vector2(-0.58, -0.04), 140, 0.55],
		[ROCK_BOULDER, Vector2(-0.4, -0.16), 0, 1.0], [ROCK_BOULDER, Vector2(0.14, -0.18), 50, 0.8],
		[ROCK_BOULDER, Vector2(0.56, -0.08), 110, 0.9], [ROCK_BOULDER, Vector2(-0.64, 0.2), 200, 0.7],
		[ROCK_BOULDER, Vector2(0.3, 0.02), 300, 0.6],
		[ROCK_PINE, Vector2(-0.48, -0.24), 0, 1.5], [ROCK_PINE, Vector2(0.58, -0.22), 40, 1.35],
		[ROCK_PINE, Vector2(0.66, 0.04), 90, 1.25], [ROCK_PINE, Vector2(-0.7, 0.1), 130, 1.3],
		[ROCK_PINE, Vector2(0.06, -0.24), 200, 1.2]],
	"desert": [["prop_felsbogen", Vector2(0.0, -0.58), 0, 1.15], ["prop_kaktusgruppe", Vector2(-0.48, -0.28), 15, 1.2],
		["prop_kaktusgruppe", Vector2(0.58, 0.12), -30, 1.1], ["prop_kaktusgruppe", Vector2(-0.58, 0.16), 50, 1.0],
		["prop_oase", Vector2(0.46, -0.3), -10, 1.1]],
}
## Osterei: genau ein Wald je Partie bekommt statt des Holzstapels den Bauwagen.
## Requisiten-Modelle sind in alten Einheiten normalisiert (Siedlung 0,27); Konzept-Einheiten sind 1,4–1,6-fach,
## dazu größer und zahlreicher, damit man die Landschaft auf einen Blick erkennt.
## Gebirgs-Requisiten und der Bauwagen ohne Modell: im Code gebaute, geteilte Meshes (_code_prop).
const ROCK_PEAK := "rock_peak"  # Felsmassiv, Variante A
const ROCK_PEAK_B := "rock_peak_b"  # Felsmassiv, Variante B (andere Grate)
const ROCK_BOULDER := "rock_boulder"  # Geröllbrocken
const ROCK_PINE := "rock_pine"  # dunkler Nadelbaum
const CODE_PROPS := [ROCK_PEAK, ROCK_PEAK_B, ROCK_BOULDER, ROCK_PINE, "deco_bauwagen"]
const PROP_SCALE := 1.35  # luftig: Felder wirken größer, Bauplätze bleiben frei
const EASTER_EGG := "deco_bauwagen"
const EASTER_EGG_REPLACES := "prop_holzstapel"
## Archipel: Mühle und Brennofen sind dort Gebäude der Spieler. Als Deko stehen stattdessen Garbe und Ziegelstapel,
## damit es nur eine Art Mühle und Ofen gibt.
const ARCHIPEL_SWAP := {"prop_windmuehle": "prop_garbe", "prop_brennofen": "prop_ziegelstapel"}


## Archipel: Requisiten je Feld [Knoten, Lage, Größe, Platzbedarf] und die Gebäude, denen sie weichen.
var _hex_props := {}
var _prop_blockers := {}
## Platzbedarf einer Requisite um ihren Standpunkt (Feld-Einheiten); große Felsmassive brauchen mehr.
const PROP_ROOM := {ROCK_PEAK: 0.26, ROCK_PEAK_B: 0.26, "prop_tanne_gross": 0.12, "prop_laubbaum": 0.13, "prop_zaun_trog": 0.13}


## Archipel: Requisiten des Felds hi, die einem Gebäude im Weg stehen oder es von der Kamera aus verdecken,
## verschwinden; wird der Platz wieder frei, kommen sie zurück. spots = [[Lage im Feld (Vector2), Radius], ...].
func clear_props(hi: int, spots: Array, instant := false) -> void:
	_prop_blockers[hi] = spots
	for e in _hex_props.get(hi, []):
		if not is_instance_valid(e[0]):
			continue
		var p: Node3D = e[0]
		var gone := _prop_blocked(e[1], float(e[3]), spots)
		if gone == bool(p.get_meta("gone", false)):
			continue
		p.set_meta("gone", gone)
		var from := 1.0 if gone else 0.0
		var to := 0.0 if gone else 1.0
		if instant or motion_reduced() or not is_inside_tree():
			_prop_size(e, to)
			continue
		var tw := create_tween()
		tw.tween_method(func(f: float): _prop_size(e, f), from, to, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Größe einer Requisite von 0 (weg) bis 1 (voll): der Knoten selbst und seine Stücke im MultiMesh (_batch).
func _prop_size(e: Array, f: float) -> void:
	if not is_instance_valid(e[0]):
		return
	var p: Node3D = e[0]
	p.scale = (e[2] as Vector3) * maxf(f, 0.001)
	p.visible = f > 0.001
	var smoke: Variant = p.get_meta("smoke") if p.has_meta("smoke") else null
	if smoke != null and is_instance_valid(smoke) and smoke.has_meta("smoke_at"):
		var at: Array = smoke.get_meta("smoke_at")
		var smm := at[0] as MultiMesh
		smoke.set_meta("hidden", 1.0 - clampf(f, 0.0, 1.0))
		for k in SMOKE_PUFFS:
			var c: Color = smm.get_instance_custom_data(int(at[1]) + k)
			c.g = 1.0 - clampf(f, 0.0, 1.0)
			smm.set_instance_custom_data(int(at[1]) + k, c)
	var parts: Array = p.find_children("*", "MeshInstance3D", true, false)
	parts.append(p)
	var pivot: Vector3 = _relative_transform(p, _static).origin
	for mi in parts:
		if not mi.has_meta("mm"):
			continue
		var d: Array = mi.get_meta("mm")
		var t: Transform3D = d[2]
		(d[0] as MultiMesh).set_instance_transform(int(d[1]), Transform3D(t.basis * maxf(f, 0.001), pivot + (t.origin - pivot) * f))


## Steht die Requisite (Lage at, Platzbedarf room) auf einem Gebäude oder dicht davor (zur Kamera hin)?
func _prop_blocked(at: Vector2, room: float, spots: Array) -> bool:
	for sp in spots:
		var c: Vector2 = sp[0]
		var r: float = sp[1]
		if at.distance_to(c) < r + room:
			return true
		# Davor: verdeckt das Gebäude aus der Blickrichtung des Spiels.
		if absf(at.x - c.x) < r + room * 0.5 and at.y > c.y and at.y - c.y < r + room + 0.1:
			return true
	return false


func _has_props(terrain: String) -> bool:
	if not PROP_LAYOUT.has(terrain):
		return false
	var first: String = PROP_LAYOUT[terrain][0][0]
	return CODE_PROPS.has(first) or ResourceLoader.exists(MODEL_DIR + first + ".glb")


## Wind je Requisit (Bäume, Ähren, Kakteen wiegen sich), Schafe hüpfen; alles im Shader.
const PROP_WIND := {"prop_tanne_gross": 0.05, "prop_tanne_klein": 0.06, "prop_laubbaum": 0.05, "prop_garbe": 0.06,
	"prop_vogelscheuche": 0.03, "prop_kaktusgruppe": 0.02, "prop_oase": 0.04}

## Nur hohe Requisiten werfen Schatten (Leitmerkmale und Bäume).
const PROP_SHADOW := {"prop_tanne_gross": true, "prop_laubbaum": true, "prop_windmuehle": true, "prop_brennofen": true,
	ROCK_PEAK: true, ROCK_PEAK_B: true, "prop_felsbogen": true, "deco_bauwagen": true}


func _add_props(tile: Node3D, terrain: String, i: int, terrace := true) -> void:
	if not _has_props(terrain):
		return
	var layout: Array = PROP_LAYOUT[terrain]
	if archipel_props and terrain == "mountains":
		# Ein Gipfel am hinteren Rand bleibt immer stehen (fünfter Eintrag: weicht keinem Gebäude), damit auch ein
		# voll bebautes Gebirge Gebirge bleibt. Er steht hinter allen Bauplätzen und verdeckt nichts.
		layout = layout + [[ROCK_PEAK_B, Vector2(0.02, -0.68), 205, 0.62, true]]
	for entry in layout:
		var model: String = entry[0]
		var yaw: float = entry[2]
		if model == EASTER_EGG_REPLACES and i == _easter_egg_hex():
			model = EASTER_EGG
			yaw += 25.0  # steht schräg auf seiner Lichtung
		if archipel_props and ARCHIPEL_SWAP.has(model):
			model = ARCHIPEL_SWAP[model]
		var p := _code_prop(model) if CODE_PROPS.has(model) else _load_model(model)
		if p == null:
			continue
		if not CODE_PROPS.has(model):
			_toon_prop(p, float(PROP_WIND.get(model, 0.0)), 0.04 if model == "prop_schaf" else 0.0)
		if not PROP_SHADOW.has(model):
			# Kleine Requisiten ohne Schattenwurf: spart einen Draw Call je Sorte im Schattendurchlauf.
			for mi in p.find_children("*", "GeometryInstance3D", true, false):
				(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.name = model.capitalize().replace(" ", "")
		# Auf das Hügelrelief gestellt (Höhe je Landschaft und Lage im Feld).
		var at: Vector2 = entry[1]
		p.position = _v3(at, TILE_H + relief(terrain, at.x, at.y, terrace))
		p.rotation.y = deg_to_rad(yaw)
		p.scale = Vector3.ONE * PROP_SCALE * (float(entry[3]) if entry.size() > 3 else 1.0)
		if model == "prop_windmuehle":
			_add_sails(p)
		tile.add_child(p)
		# Rauchpunkt in voller Größe, bevor eine verdrängte Requisite schrumpft (wie beim späteren Verdrängen).
		var smoke_at: Vector3 = p.transform * BauwagenMesh.smoke_point() if model == EASTER_EGG else p.position + Vector3(0, 0.42, 0)
		if archipel_props and entry.size() < 5:
			if not _hex_props.has(i):
				_hex_props[i] = []
			var room: float = float(PROP_ROOM.get(model, 0.09)) * (float(entry[3]) if entry.size() > 3 else 1.0)
			_hex_props[i].append([p, at, p.scale, room])
			if _prop_blocked(at, room, _prop_blockers.get(i, [])):
				p.set_meta("gone", true)
				p.scale *= 0.001
				p.visible = false  # unsichtbar: kommt nicht ins MultiMesh
		# Rauch aus Brennofen und Bauwagen-Ofenrohr.
		if model == "prop_brennofen" or model == EASTER_EGG:
			var smoke := _add_smoke(tile, smoke_at)
			if smoke != null and archipel_props and entry.size() < 5:
				# Weicht die Requisite einem Gebäude, verschwindet ihr Rauch mit (_prop_size, _build_smoke).
				smoke.set_meta("prop", p)
				p.set_meta("smoke", smoke)


## Flügelkreuz der Windmühle (das Modell hat nur die Nabe): 4 Flügel mit Holm und Segel,
## dreht sich in _process() einmal in SAIL_PERIOD Sekunden (designkonzept.md, Abschnitt 3).
const SAIL_PERIOD := 6.0
## Naben aller Windmühlen; gezeichnet werden ihre Flügel zusammen als ein MultiMesh (_build_sails).
var _sails: Array[Node3D] = []
var _sail_mm: MultiMesh
var _sail_base: Array[Transform3D] = []


func _add_sails(mill: Node3D) -> void:
	var hub := Node3D.new()
	hub.name = "Sails"
	hub.position = Vector3(0.0, 0.27, 0.112)  # Nabe vorne am Turm (Modell normalisiert, Vorderseite +Z)
	mill.add_child(hub)
	_sails.append(hub)


## Flügel aller Windmühlen als ein MultiMesh: 2 Draw Calls (Holz, Segel) statt 9 je Mühle.
func _build_sails() -> void:
	_sail_mm = null
	_sail_base.clear()
	if _sails.is_empty():
		return
	_sail_mm = MultiMesh.new()
	_sail_mm.transform_format = MultiMesh.TRANSFORM_3D
	_sail_mm.mesh = _shared("sails", _sails_mesh)
	_sail_mm.instance_count = _sails.size()
	for hub in _sails:
		_sail_base.append(_relative_transform(hub, _static))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SailsBatch"
	mmi.multimesh = _sail_mm
	_static.add_child(mmi)
	_turn_sails()


func _turn_sails() -> void:
	if _sail_mm == null:
		return
	var turn := Transform3D(Basis(Vector3.BACK, -_ambient * TAU / SAIL_PERIOD), Vector3.ZERO)
	for k in _sail_base.size():
		_sail_mm.set_instance_transform(k, _sail_base[k] * turn)


## Flügelkreuz um die Nabe: Fläche 0 Holz (Nabe, Holme), Fläche 1 Segeltuch.
func _sails_mesh() -> ArrayMesh:
	var wood := SurfaceTool.new()
	var cloth := SurfaceTool.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022
	cm.bottom_radius = 0.022
	cm.height = 0.03
	cm.radial_segments = 10
	wood.append_from(cm, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	for k in 4:
		var arm := Transform3D(Basis(Vector3.BACK, k * PI / 2), Vector3.ZERO)
		wood.append_from(_box_mesh(Vector3(0.014, 0.2, 0.01)), 0, arm * Transform3D(Basis(), Vector3(0, 0.1, 0.012)))
		cloth.append_from(_box_mesh(Vector3(0.055, 0.15, 0.006)), 0, arm * Transform3D(Basis(), Vector3(0.034, 0.115, 0.01)))
	var mesh := cloth.commit(wood.commit())
	for k in 2:
		var mat := ShaderMaterial.new()
		mat.shader = TOON_SHADER
		mat.set_shader_parameter("albedo", Color("#8b5e34") if k == 0 else Color("#f1e4c6"))
		mesh.surface_set_material(k, mat)
	return mesh


## Wald-Feld mit dem Bauwagen: hängt nur vom Brett ab (Landschaften und Zahlen),
## also je Partie gleich und bei jedem neuen Brett woanders. -1 ohne Wald.
var _egg_hex := -2


func _easter_egg_hex() -> int:
	if _egg_hex != -2:
		return _egg_hex
	var forests: Array[int] = []
	var key := ""
	for k in _board.hexes.size():
		var hx = _board.hexes[k]
		key += "%s%d," % [hx.terrain, int(hx.number)]
		if hx.terrain == "forest":
			forests.append(k)
	_egg_hex = forests[absi(key.hash()) % forests.size()] if not forests.is_empty() else -1
	return _egg_hex


func _make_tile(terrain: String, terrace := true) -> Node3D:
	var root := Node3D.new()
	var col: Color = terrain_color(terrain)
	var top := SEA_H if terrain == "sea" else TILE_H
	var m := MeshInstance3D.new()
	if not _meshes.has("prism_%.2f" % top):
		_meshes["prism_%.2f" % top] = _hex_prism_mesh(TILE_SCALE, 0.0, top)
	m.mesh = _meshes["prism_%.2f" % top]
	m.material_override = _terrain_mat(terrain, col)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
	if terrain == "sea":
		return root
	# Gewölbte Oberseite nach Höhenprofil; Randzone flach, vorne die Chip-Terrasse.
	var hill := MeshInstance3D.new()
	hill.name = "Hill"
	hill.mesh = _hill_mesh(terrain, terrace)
	hill.material_override = m.material_override
	# Wirft Schatten (Relief), bekommt ihn aber vor allem von Requisiten und Figuren.
	root.add_child(hill)
	if _has_props(terrain):
		return root  # Requisiten setzt _add_props() nach dem Platzieren des Felds
	var deco := _load_model("deco_" + terrain)
	var spots: Array = PROP_SPOTS.duplicate()
	if terrain == "desert":
		spots.pop_back()
	var wind := 0.0
	match terrain:
		"forest":
			wind = 0.05
		"fields":
			wind = 0.06
		"desert":
			wind = 0.03
	if deco != null:
		for k in spots.size():
			var d: Node3D = deco if k == 0 else _load_model("deco_" + terrain)
			var p: Vector2 = spots[k]
			d.position = _v3(p, TILE_H + relief(terrain, p.x, p.y, terrace))
			d.rotation.y = 0.9 * k + 0.4  # gleiche Requisiten nicht alle gleich ausgerichtet
			# Weide: die Schafgruppe hüpft ab und zu und dreht sich dabei (im Shader).
			_toon_prop(d, wind, 0.04 if terrain == "pasture" else 0.0)
			root.add_child(d)
	else:
		_primitive_props(root, terrain, spots, terrace)
		_add_sheep(root, terrain, terrace)
	if terrain == "hills":
		_add_smoke(root, _v3(spots[0], TILE_H + relief(terrain, spots[0].x, spots[0].y, terrace) + 0.25))
	return root


## Gebirgs-Requisit aus dem Code (Felsmassiv, Geröll, Nadelbaum): ein geteiltes Mesh mit Vertexfarben, ein
## Material für alle, damit gleiche Teile zu einem MultiMesh zusammengefasst werden.
func _code_prop(model: String) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = model.capitalize().replace(" ", "")
	match model:
		ROCK_PEAK:
			mi.mesh = _shared("rock_peak_a", _rock_peak_mesh.bind(0.0))
		ROCK_PEAK_B:
			mi.mesh = _shared("rock_peak_b", _rock_peak_mesh.bind(2.7))
		ROCK_BOULDER:
			mi.mesh = _shared("rock_boulder", _boulder_mesh)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ROCK_PINE:
			mi.mesh = _shared("rock_pine", _pine_mesh)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		EASTER_EGG:
			mi.mesh = _shared(EASTER_EGG, BauwagenMesh.mesh)
	mi.material_override = _toon_mat(null, 0.0)
	root.add_child(mi)
	return root


## Höhe eines Felsmassivs (Modelleinheiten) bei Winkel a und Abstand t (0 Mitte, 1 Fuß); seed wählt die Grate.
## Grate (Sporne) und Rinnen aus überlagerten Sinuswellen, ein Nebengipfel, feine Rauheit. g = Gratstärke 0..1.
static func peak_height(a: float, t: float, seed: float) -> Vector2:
	const H := 0.46
	var g := absf(sin(a * 2.5 + seed * 1.3 + t * 1.1)) * 0.7 + absf(sin(a * 4.0 - seed + t * 2.0)) * 0.3
	var prof := pow(1.0 - t, 1.35)
	var h := H * prof * (0.7 + 0.3 * g)
	# Nebengipfel seitlich, etwas niedriger.
	var side := Vector2(cos(seed + 1.9), sin(seed + 1.9)) * 0.45
	var p := Vector2(cos(a), sin(a)) * t
	h = maxf(h, H * 0.78 * clampf(1.0 - p.distance_to(side) / 0.42, 0.0, 1.0) * prof * 1.6 * (0.8 + 0.2 * g))
	# Rauheit: kleine Stufen und Kanten, am Fuß ausklingend.
	h += H * 0.05 * sin(a * 9.0 + t * 13.0 + seed * 3.0) * t * (1.0 - t) * 4.0
	return Vector2(maxf(h, 0.0) - 0.015, g)


## Felsmassiv: Polargitter mit unregelmäßigem Rand, flach schattierte Facetten. Farben je Dreieck:
## Schutt am Fuß, Felsbänder in drei Tönen, Schneereste in den Rinnen, Schneekappe mit welligem Rand.
static func _rock_peak_mesh(seed: float) -> ArrayMesh:
	const SEG := 22
	const R := 0.32
	const H := 0.46
	var ts: Array[float] = [1.0, 0.88, 0.76, 0.64, 0.53, 0.42, 0.32, 0.23, 0.14, 0.06]
	var pos: Array = []
	var grt: Array = []
	for t in ts:
		var ring: Array[Vector3] = []
		var gr: Array[float] = []
		for k in SEG:
			var a := TAU * k / SEG + 0.13 * sin(k * 1.7 + seed)
			var hg := peak_height(a, t, seed)
			var r := R * t * (1.0 + 0.14 * sin(a * 5.0 + seed * 2.0) + 0.06 * sin(a * 11.0 + seed))
			ring.append(Vector3(cos(a) * r, hg.x, sin(a) * r))
			gr.append(hg.y)
		pos.append(ring)
		grt.append(gr)
	var top := Vector3(0.01, peak_height(0.0, 0.0, seed).x, -0.01)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in ts.size() - 1:
		for k in SEG:
			var k1 := (k + 1) % SEG
			var a: Vector3 = pos[ri][k]
			var b: Vector3 = pos[ri][k1]
			var c: Vector3 = pos[ri + 1][k]
			var d: Vector3 = pos[ri + 1][k1]
			var g1: float = (grt[ri][k] + grt[ri][k1] + grt[ri + 1][k]) / 3.0
			var g2: float = (grt[ri][k1] + grt[ri + 1][k1] + grt[ri + 1][k]) / 3.0
			_peak_tri(st, a, b, c, g1, TAU * k / SEG, seed)
			_peak_tri(st, b, d, c, g2, TAU * k / SEG, seed)
	for k in SEG:
		_peak_tri(st, pos[ts.size() - 1][k], pos[ts.size() - 1][(k + 1) % SEG], top, 1.0, TAU * k / SEG, seed)
	st.generate_normals()
	return st.commit()


static func _peak_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, g: float, ang: float, seed: float) -> void:
	const H := 0.46
	if (b - a).cross(c - a).y > 0.0:
		var t := b
		b = c
		c = t
	var y := (a.y + b.y + c.y) / 3.0 / H
	var snowline := 0.52 + 0.09 * sin(ang * 6.0 + seed) + 0.05 * sin(ang * 13.0 - seed)
	var col: Color
	if y > snowline or (y > 0.3 and g < 0.25):
		col = Color("#e3eaf1") if y > snowline else Color("#d5dde5")  # Kappe bzw. Schneerest in der Rinne
	elif y < 0.1:
		col = Color("#5b5c5d")  # Schutt am Fuß
	else:
		var band := sin(y * 34.0 + seed * 2.0 + 0.6 * sin(ang * 3.0))
		col = Color("#6b6e73") if band > 0.35 else (Color("#45494e") if band < -0.45 else Color("#575b60"))
		col = col.darkened(0.12 * (1.0 - g))  # Rinnen dunkler, Grate heller
	col = col.srgb_to_linear()  # Vertexfarben sind linear
	for v in [a, b, c]:
		st.set_color(col)
		st.add_vertex(v)


## Geröllbrocken: kantige, flache Kugel (7 × 4), zwei Grautöne.
static func _boulder_mesh() -> ArrayMesh:
	const SEG := 7
	const RINGS := 4
	var pts: Array = []
	for ri in RINGS + 1:
		var row: Array[Vector3] = []
		var lat := PI * (float(ri) / RINGS - 0.5)
		for k in SEG:
			var a := TAU * k / SEG
			var j := 1.0 + 0.22 * sin(k * 2.9 + ri * 1.3)
			row.append(Vector3(cos(lat) * cos(a) * 0.07 * j, (sin(lat) * 0.5 + 0.35) * 0.08, cos(lat) * sin(a) * 0.07 * j))
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in RINGS:
		for k in SEG:
			var k1 := (k + 1) % SEG
			var col := (Color("#6a6d71") if (k + ri) % 2 == 0 else Color("#5a5d62")).srgb_to_linear()
			for tri in [[pts[ri][k], pts[ri + 1][k], pts[ri][k1]], [pts[ri][k1], pts[ri + 1][k], pts[ri + 1][k1]]]:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var c: Vector3 = tri[2]
				if (b - a).cross(c - a).dot((a + b + c) / 3.0 - Vector3(0, 0.028, 0)) > 0.0:
					var t := b
					b = c
					c = t
				for v in [a, b, c]:
					st.set_color(col)
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Bergtanne: drei Zweigkränze mit Zacken über einem kurzen Stamm, auf der Spitze liegt etwas Schnee.
## Je Kranz: Höhe der Zacken, Höhe der Spitze, Halbmesser, Farbe.
const PINE_TIERS := [[0.038, 0.142, 0.084, Color("#1f4a33")], [0.102, 0.2, 0.063, Color("#27573b")],
	[0.164, 0.262, 0.043, Color("#306545")]]
const PINE_UNDER := Color("#173526")
const PINE_TRUNK := Color("#6b4a33")
const PINE_SNOW := Color("#dfe8ee")


static func _pine_mesh() -> ArrayMesh:
	const SPIKES := 6
	const NOTCH := 0.68  # Halbmesser der Kerben gegenüber den Zacken
	const SNOW_FROM := 0.55  # ab diesem Anteil der obersten Stufe liegt Schnee
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cone_into(st, 0.0, 0.09, 0.018, PINE_TRUNK)
	for ti in PINE_TIERS.size():
		var tier: Array = PINE_TIERS[ti]
		var tip := Vector3(0, tier[1], 0)
		var mid := Vector3(0, float(tier[0]) + 0.02, 0)
		var last := ti == PINE_TIERS.size() - 1
		for k in SPIKES * 2:
			var rim: Array[Vector3] = []
			for q: int in [k, k + 1]:
				var out := q % 2 == 0
				var r: float = float(tier[2]) * (1.0 if out else NOTCH)
				var a := TAU * (q + ti * 0.7) / (SPIKES * 2)
				rim.append(Vector3(cos(a) * r, float(tier[0]) + (0.0 if out else 0.014), sin(a) * r))
			var col: Color = (tier[3] as Color).lightened(0.06 if k % 2 == 0 else 0.0)
			if last:
				var s0 := rim[0].lerp(tip, SNOW_FROM)
				var s1 := rim[1].lerp(tip, SNOW_FROM)
				_tri_into(st, rim[0], rim[1], s1, col)
				_tri_into(st, rim[0], s1, s0, col)
				_tri_into(st, s0, s1, tip, PINE_SNOW)
			else:
				_tri_into(st, rim[0], rim[1], tip, col)
			_tri_into(st, rim[1], rim[0], mid, PINE_UNDER)
	st.generate_normals()
	return st.commit()


static func _tri_into(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col.srgb_to_linear())
	for v in [a, b, c]:
		st.add_vertex(v)


static func _cone_into(st: SurfaceTool, y0: float, h: float, r: float, col: Color) -> void:
	const SEG := 7
	var c := col.srgb_to_linear()
	var tip := Vector3(0, y0 + h, 0)
	for k in SEG:
		var a := Vector3(cos(TAU * k / SEG) * r, y0, sin(TAU * k / SEG) * r)
		var b := Vector3(cos(TAU * (k + 1) / SEG) * r, y0, sin(TAU * (k + 1) / SEG) * r)
		for v in [a, b, tip]:
			st.set_color(c)
			st.add_vertex(v)


## Requisiten als Primitive, falls deco_<landschaft>.glb fehlt.
func _primitive_props(root: Node3D, terrain: String, spots: Array, terrace: bool) -> void:
	for p in spots:
		var y := TILE_H + relief(terrain, p.x, p.y, terrace)
		match terrain:
			"forest":
				var tree := Node3D.new()
				tree.position = _v3(p, y)
				root.add_child(tree)
				_deco_tree(tree, Vector2.ZERO, 0.0)
			"mountains":
				_deco(root, _cone(0.062, 0.12, 5), Color("#f2f2f2"), p, y + 0.06)
			"hills":
				var s := SphereMesh.new()
				s.radius = 0.12
				s.height = 0.16
				s.is_hemisphere = true
				s.radial_segments = 8
				s.rings = 3
				_deco(root, s, Color("#a44c22"), p, y)
			"fields":
				var b := BoxMesh.new()
				b.size = Vector3(0.24, 0.05, 0.06)
				for k in 3:
					_deco(root, b, Color("#c99a22"), p + Vector2(0, (k - 1) * 0.08), y + 0.025)
			"desert":
				var c := CylinderMesh.new()
				c.top_radius = 0.035
				c.bottom_radius = 0.04
				c.height = 0.2
				c.radial_segments = 6
				_deco(root, c, Color("#5d8a3a"), p, y + 0.1)


## Requisiten mit weichem, natürlichem Licht (ohne Kontur) und Wind im Shader (wind 0 = starr).
func _toon_prop(n: Node3D, wind: float, hop := 0.0) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, _toon_mat(m.get_active_material(i), wind, hop))


## Requisiten-Material mit Wind und Hüpfen (je Ausgangsmaterial und Einstellung einmal gebaut).
func _toon_mat(src: Material, wind: float, hop := 0.0) -> ShaderMaterial:
	var key := "prop_%d_%.3f_%.3f" % [src.get_instance_id() if src != null else 0, wind, hop]
	if not _mat_cache.has(key):
		var t := ShaderMaterial.new()
		t.shader = PROP_TOON_SHADER
		t.set_shader_parameter("wind", wind)
		t.set_shader_parameter("hop", hop)
		if src is BaseMaterial3D:
			t.set_shader_parameter("albedo", (src as BaseMaterial3D).albedo_color)
			t.set_shader_parameter("albedo_tex", (src as BaseMaterial3D).albedo_texture)
		_mat_cache[key] = t
	return _mat_cache[key]


## Geländehöhe über der flachen Randzone an Stelle (x, z) eines Felds (Eckradius 1, +z zur Kamera).
## Randzone (r > RIM_R) immer 0, dann eine runde Grundwölbung (DOME_H), die weich zum Rand ausläuft; die
## Chip-Terrasse vorne liegt flach darauf (TERRACE_H). Die Landschaftsform sitzt dezent hinten und seitlich:
## Gebirge runde Kuppen, Hügel weiche Lehmkuppen, Wald eine Kuppel, Weide sanfte Wellen, Acker fast flach mit
## leichten Furchen, Wüste weiche Dünenwellen.
static func relief(terrain: String, x: float, z: float, terrace := true) -> float:
	var r := hex_r(x, z)
	if r >= RIM_R:
		return 0.0
	var top: float = RELIEF_MAX.get(terrain, 0.0)
	var rise := maxf(top - DOME_H, 0.0)
	var dome := smoothstep(RIM_R, RIM_R - DOME_FADE, r)
	var inner := smoothstep(RIM_R - 0.02, RIM_R - 0.55, r)  # Formen klingen weich zum Rand aus
	var f := 0.0
	match terrain:
		"forest":
			f = _bump(x, z + 0.12, 0.74)
		"pasture":
			var wave := 0.5 + 0.5 * sin(x * 6.2 + 0.8) * sin(z * 5.4 - 0.4)
			f = 0.55 * _bump(x, z + 0.15, 0.78) + 0.45 * wave * _bump(x, z, 0.8)
		"fields":
			# Fast flach, nach hinten leicht ansteigend, mit flachen Furchenwellen.
			f = _bump(x * 0.7, (z + 0.2) * 0.6, 0.8) * (0.85 + 0.15 * sin(z * 18.0))
		"hills":
			var k := maxf(_bump(x + 0.3, z + 0.32, 0.45), _bump(x - 0.3, z + 0.28, 0.45))
			f = maxf(k, 0.85 * _bump(x + 0.02, z + 0.58, 0.38))
		"mountains":
			# Zwei runde Hauptkuppen und eine kleine, keine Zacken.
			var pa := _bump(x + 0.22, z + 0.42, 0.6)
			var pb := 0.8 * _bump(x - 0.28, z + 0.36, 0.55)
			var pc := 0.5 * _bump(x + 0.56, z + 0.02, 0.4)
			f = 1.0 - (1.0 - pa) * (1.0 - pb) * (1.0 - pc)  # weiche Vereinigung: Sattel statt Knick
		"desert":
			var w := 0.5 + 0.5 * sin((x * 0.8 - z * 0.6) * 9.0 + 0.6)
			f = (0.35 + 0.65 * w) * _bump(x, z + 0.1, 0.8)
	var h := dome * DOME_H + rise * clampf(f, 0.0, 1.0) * inner
	if terrace:
		# Flacher Kern reicht eine Rasterweite des Hügel-Meshes über den Chip hinaus, damit kein schräges
		# Dreieck in den Chip ragt; danach steigt das Gelände weich (über TERRACE_BLEND) zur Landschaftsform an.
		var t := 1.0 - smoothstep(TERRACE_FLAT, TERRACE_FLAT + TERRACE_BLEND, Vector2(x, z).distance_to(TERRACE_C))
		# Zur Randzone hin sinkt auch die Terrasse weich auf 0 (der Chip selbst liegt weiter innen).
		h = TERRACE_H if t >= 1.0 else lerpf(h, TERRACE_H * smoothstep(RIM_R, RIM_R - 0.16, r), t)
	return maxf(h, 0.0)


## Sechseckabstand von der Feldmitte (Ecken bei Winkel 60k-30°): 1 auf dem Rand des Sechsecks mit Eckradius 1.
static func hex_r(x: float, z: float) -> float:
	return maxf(absf(x), maxf(absf(0.5 * x + 0.8660254 * z), absf(-0.5 * x + 0.8660254 * z))) / 0.8660254


static func _bump(x: float, z: float, rad: float) -> float:
	var b := clampf(1.0 - (x * x + z * z) / (rad * rad), 0.0, 1.0)
	return b * b * (3.0 - 2.0 * b)


## Höchste Geländehöhe einer Landschaft (für Tests und Reihenfolge).
static func relief_max(terrain: String) -> float:
	return float(RELIEF_MAX.get(terrain, 0.0))


## Gewölbte Feldoberseite als Höhenfeld: jedes Sechstel in HILL_SUBDIV² Dreiecke, weich schattiert
## (Normalen aus dem Gefälle des Reliefs), je Landschaft einmal gebaut und geteilt.
func _hill_mesh(terrain: String, terrace: bool) -> ArrayMesh:
	var key := "hill_%s_%s" % [terrain, terrace]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := HILL_SUBDIV
	for sec in 6:
		var a0 := deg_to_rad(60.0 * sec - 30.0)
		var a1 := deg_to_rad(60.0 * (sec + 1) - 30.0)
		var c0 := Vector2(cos(a0), sin(a0)) * TILE_SCALE
		var c1 := Vector2(cos(a1), sin(a1)) * TILE_SCALE
		# Punkt (i, j) im Dreieck Mitte–c0–c1: i Schritte Richtung c0, j Richtung c1 (i + j <= n); Lage und
		# Normale je Gitterpunkt nur einmal berechnet (Index i * (n + 1) + j).
		var pos: Array[Vector3] = []
		var nrm: Array[Vector3] = []
		pos.resize((n + 1) * (n + 1))
		nrm.resize((n + 1) * (n + 1))
		for i in n + 1:
			for j in n + 1 - i:
				var p: Vector2 = c0 * (float(i) / n) + c1 * (float(j) / n)
				pos[i * (n + 1) + j] = Vector3(p.x, TILE_H + 0.002 + relief(terrain, p.x, p.y, terrace), p.y)
				nrm[i * (n + 1) + j] = relief_normal(terrain, p.x, p.y, terrace)
		var m := n + 1
		for i in n:
			for j in n - i:
				_hill_tri(st, pos, nrm, i * m + j, (i + 1) * m + j, i * m + j + 1)
				if i + j + 2 <= n:
					_hill_tri(st, pos, nrm, (i + 1) * m + j, (i + 1) * m + j + 1, i * m + j + 1)
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


func _hill_tri(st: SurfaceTool, pos: Array[Vector3], nrm: Array[Vector3], a: int, b: int, c: int) -> void:
	# Nach oben zeigend (Godot: Vorderseite im Uhrzeigersinn), jede Ecke mit ihrer eigenen Normalen.
	if (pos[b] - pos[a]).cross(pos[c] - pos[a]).y > 0.0:
		var t := b
		b = c
		c = t
	for k in [a, b, c]:
		st.set_normal(nrm[k])
		st.add_vertex(pos[k])


## Flächennormale des Reliefs an (x, z) aus dem Gefälle (zentrale Differenzen).
static func relief_normal(terrain: String, x: float, z: float, terrace := true) -> Vector3:
	const E := 0.02
	var dx := relief(terrain, x + E, z, terrace) - relief(terrain, x - E, z, terrace)
	var dz := relief(terrain, x, z + E, terrace) - relief(terrain, x, z - E, terrace)
	return Vector3(-dx, 2.0 * E, -dz).normalized()


## Schafe auf der Weide: hüpfen einzeln ab und zu und drehen sich dabei (_process).
func _add_sheep(root: Node3D, terrain: String, terrace: bool) -> void:
	if terrain != "pasture":
		return
	var spots := [Vector2(-0.18, -0.05), Vector2(0.3, -0.48)]
	for k in spots.size():
		var p: Vector2 = spots[k]
		var sheep := MeshInstance3D.new()
		sheep.name = "Sheep%d" % k
		sheep.mesh = _shared("sheep", _sheep_mesh)
		sheep.material_override = _toon_mat(null, 0.0, 0.04)
		sheep.position = _v3(p, TILE_H + relief(terrain, p.x, p.y, terrace))
		sheep.rotation.y = 1.3 * k + 0.5
		root.add_child(sheep)


## Schaf aus Rumpf und Kopf in einem Mesh (Farben als Vertexfarben): ein Draw Call für alle Schafe.
static func _sheep_mesh() -> Mesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for part in [[Vector3(0.12, 0.08, 0.08), Vector3(0, 0.06, 0), Color("#fbf6e8")],
			[Vector3(0.045, 0.05, 0.05), Vector3(0.075, 0.08, 0), Color("#2e2a26")]]:
		var a: Array = _box_mesh(part[0]).get_mesh_arrays()
		var base := verts.size()
		for v in a[Mesh.ARRAY_VERTEX]:
			verts.append(v + part[1])
			cols.append(part[2])
		norms.append_array(a[Mesh.ARRAY_NORMAL])
		for i in a[Mesh.ARRAY_INDEX]:
			idx.append(base + i)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Rauchquelle: eine Fahne aus weichen Ballen als Billboards, ganz im Shader animiert (höchstens MAX_SMOKE Quellen).
func _add_smoke(root: Node3D, pos: Vector3) -> Node3D:
	if _smoke_count >= MAX_SMOKE:
		_smoke_full = true
		return null
	_smoke_count += 1
	var smoke := Node3D.new()
	smoke.name = "Smoke"
	smoke.position = pos
	# Nur eine Markierung; _build_smoke() macht aus allen Quellen ein einziges MultiMesh.
	root.add_child(smoke)
	return smoke


## Alle Rauchquellen des Bretts als ein MultiMesh (SMOKE_PUFFS Ballen je Quelle, Phase in INSTANCE_CUSTOM).
func _build_smoke() -> void:
	var sources: Array = _static.find_children("Smoke", "Node3D", true, false)
	if sources.is_empty():
		return
	if not _mat_cache.has("smoke"):
		var mat := ShaderMaterial.new()
		mat.shader = SMOKE_SHADER
		_mat_cache["smoke"] = mat
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = sources.size() * SMOKE_PUFFS
	for si in sources.size():
		var t := _relative_transform(sources[si], _static)
		t.basis = Basis()
		# INSTANCE_CUSTOM.y: 1 = ausgeblendet (Requisite ist einem Gebäude gewichen).
		var prop: Variant = sources[si].get_meta("prop") if sources[si].has_meta("prop") else null
		var hidden := 1.0 if prop != null and is_instance_valid(prop) and bool(prop.get_meta("gone", false)) else 0.0
		sources[si].set_meta("smoke_at", [mm, si * SMOKE_PUFFS])
		sources[si].set_meta("hidden", hidden)
		for k in SMOKE_PUFFS:
			mm.set_instance_transform(si * SMOKE_PUFFS + k, t)
			mm.set_instance_custom_data(si * SMOKE_PUFFS + k, Color(float(k) / SMOKE_PUFFS + randf() * 0.1, hidden, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SmokeBatch"
	mmi.multimesh = mm
	mmi.material_override = _mat_cache["smoke"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = mm.get_aabb().grow(0.5)
	_static.add_child(mmi)


## Material der Feldplatte: prozedurale Oberfläche je Landschaft (einmal je Landschaft gebaut).
func _terrain_mat(terrain: String, col: Color) -> ShaderMaterial:
	var key := "terrain_" + terrain
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = TERRAIN_SHADER
	m.set_shader_parameter("terrain", TERRAIN_IDS.get(terrain, 0))
	m.set_shader_parameter("base_color", col)
	# Seitenwand und steile Flanken: Erde, Lehmabbruch, Fels oder Sandstein (Hügel ragen sichtbar heraus).
	m.set_shader_parameter("side_color", FLANK_COLORS.get(terrain, col * 0.6))
	if terrain != "sea":
		m.set_shader_parameter("rim_h", TILE_H + 0.01)  # Spielraum für die Kantenglättung
	if terrain == "mountains":
		m.set_shader_parameter("snow_h", TILE_H + 0.78 * relief_max(terrain))
	# Kontaktschatten unter den Requisiten (gleiche Lage in jedem Feld dieser Landschaft).
	var spots := PackedVector3Array()
	if _has_props(terrain):
		for e in PROP_LAYOUT[terrain]:
			var at: Vector2 = e[1]
			var size: float = float(e[3]) if e.size() > 3 else 1.0
			spots.append(Vector3(at.x, at.y, (0.2 if PROP_SHADOW.has(e[0]) else 0.13) * size))
	else:
		for at in PROP_SPOTS:
			spots.append(Vector3(at.x, at.y, 0.18))
	spots.resize(mini(spots.size(), 16))
	m.set_shader_parameter("ao_spots", spots)
	m.set_shader_parameter("ao_count", spots.size())
	_mat_cache[key] = m
	return m


func _deco_tree(root: Node3D, p: Vector2, top: float) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.025
	trunk.bottom_radius = 0.03
	trunk.height = 0.08
	trunk.radial_segments = 5
	_deco(root, trunk, Color("#5a3a1e"), p, top + 0.04)
	_deco(root, _cone(0.12, 0.26, 6), Color("#1f4d25"), p, top + 0.19)


func _deco(root: Node3D, mesh: Mesh, col: Color, p: Vector2, y: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _matte(col)
	m.position = Vector3(p.x, y, p.y)
	root.add_child(m)


func _cone(r: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c  # um die Mitte zentriert


## Zahlenchip (Ø 0,52 E, Dicke 0,04): liegt flach auf der Terrasse vor dem Hügel, wird nie verdeckt.
const CHIP_R := 0.28
## Leuchtturm und Fischerboote (Modelle aus PR #19 sind wie die Requisiten in alten Einheiten normalisiert).
const COAST_SCALE := 1.4
## So weit bleibt ein Fischerboot von jedem Hafen weg (Feld-Einheiten; Nachbarfelder liegen 1,73 auseinander).
const BOAT_HARBOR_GAP := 2.2
## Häfen stehen so weit vor der Feldkante im Wasser (Sockel + Strand liegen dazwischen).
const LIGHTHOUSE_H := 0.75


## Rote Zahl auf 6 und 8: etwas heller als Warnrot, damit sie sich bei Rotschwäche (dort wird Rot dunkel) auch in
## der Helligkeit von der dunklen Schrift abhebt; dazu Ring und größere Ziffern als Form.
const HOT_INK := Color("#cc3e30")


func _build_chip(i: int) -> void:
	var h = _board.hexes[i]
	var num := int(h.number)
	var chip := chip_node(num, h.terrain)
	chip.position = _v3(h.pos + TERRACE_C, TILE_H + TERRACE_H)
	chip.name = "Chip%d" % i
	_static.add_child(chip)


## Zahlenplättchen mit Ziffern, Punkten und Rohstoffsymbol (auch fürs Vorwärmen, a_warmup.gd).
func chip_node(num: int, terrain: String) -> Node3D:
	var hot := num == 6 or num == 8
	var chip := _instance("number_chip", _make_chip)
	var ink := HOT_INK if hot else Color("#2b2118")
	var lbl := Label3D.new()
	lbl.text = str(num)
	lbl.font = UiTheme.font_bold()  # Alegreya fett
	lbl.font_size = 110 if hot else 96
	lbl.pixel_size = 0.0036
	lbl.outline_size = 0
	lbl.modulate = ink
	lbl.rotation_degrees.x = -90
	lbl.position = Vector3(0, 0.045, 0.01)
	lbl.double_sided = false
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Das Label zeigt sich nur im Ertragseffekt (yield_fx); sonst steht dort dieselbe Zahl als Mesh,
	# das sich je Zahl zu einem Draw Call zusammenfassen lässt.
	lbl.visible = false
	chip.add_child(lbl)
	var digits := MeshInstance3D.new()
	digits.name = "ChipNumber"
	digits.mesh = _shared("chip_num_%d" % num, _number_mesh.bind(str(num), lbl.font, lbl.font_size, lbl.pixel_size))
	digits.material_override = _ink_mat(ink)
	digits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	digits.transform = lbl.transform
	chip.add_child(digits)
	# Wahrscheinlichkeitspunkte als kleine Scheiben (lassen sich zusammenfassen, anders als Text).
	var n_pips := 6 - absi(7 - num)
	for k in n_pips:
		var pip := MeshInstance3D.new()
		pip.mesh = _shared("pip", _cyl_mesh.bind(0.017, 0.006, 8))
		pip.material_override = _matte(ink)
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pip.position = Vector3((k - (n_pips - 1) * 0.5) * 0.045, 0.043, 0.19)
		chip.add_child(pip)
	# 6 und 8 tragen zusätzlich einen feinen Ring am Rand: Rot allein verschwindet bei Rot-Grün-Schwäche.
	if hot:
		var ring := MeshInstance3D.new()
		ring.name = "HotRing"
		ring.mesh = _shared("chip_hot_ring", _ring_mesh.bind(CHIP_R - 0.022, 0.02))
		ring.material_override = _matte(ink)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = 0.04
		chip.add_child(ring)
	# Rohstoffsymbol oben am Chip.
	if Res.TERRAIN_RES.has(terrain):
		var ic := MeshInstance3D.new()
		ic.name = "ResIcon"
		ic.mesh = _shared("icon_quad", _icon_quad)
		ic.material_override = _icon_mat(int(Res.TERRAIN_RES[terrain]))
		ic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ic.position = Vector3(0, 0.043, -0.165)
		chip.add_child(ic)
	return chip


## Erzeugt die Ziffern aller Chips einmal vorab (beim ersten Brett). Sonst kostet jede Zahl, die erst mitten im
## Spiel auftaucht (Archipel: entdecktes Land), ihr Mesh in genau dem Bild, in dem das Brett neu entsteht.
func _warm_numbers() -> void:
	for num in range(2, 13):
		if num != 7 and not _meshes.has("chip_num_%d" % num):
			var hot := num == 6 or num == 8
			_shared("chip_num_%d" % num, _number_mesh.bind(str(num), UiTheme.font_bold(), 110 if hot else 96, 0.0036)).get_surface_count()


## Archipel: Landschaften, die erst später entdeckt werden, kosten ihr Gelände-Mesh, ihre Modelle und den Steg sonst
## in dem Bild, in dem das Land auftaucht (extend). Alles liegt in Zwischenspeichern, die sich die Bretter teilen.
func _warm_land() -> void:
	for terrain in PROP_LAYOUT:
		for terrace in [true, false]:
			_hill_mesh(terrain, terrace)
		for entry in PROP_LAYOUT[terrain]:
			var model: String = ARCHIPEL_SWAP.get(entry[0], entry[0])
			if CODE_PROPS.has(model):
				_code_prop(model).free()
			else:
				model_scene(model)
	model_scene(EASTER_EGG)
	_shared("pier", _pier_mesh)
	_vertex_color_mat()
	for roundel in [true, false]:
		_sign_board_tex(roundel)


func _number_mesh(text: String, font: Font, font_size: int, pixel_size: float) -> Mesh:
	var m := TextMesh.new()
	m.text = text
	m.font = font
	m.font_size = font_size
	m.pixel_size = pixel_size
	m.depth = 0.0
	return m


## Ungeschattete Tinte wie beim Label3D.
func _ink_mat(col: Color) -> StandardMaterial3D:
	var key := "ink_%s" % col.to_html()
	if not _mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_cache[key] = m
	return _mat_cache[key]


func _icon_quad() -> Mesh:
	var q := PlaneMesh.new()
	q.size = Vector2(ICON_SIZE, ICON_SIZE)
	return q


## Rohstoffsymbol als flaches, ungeschattetes Bild (je Rohstoff ein Material).
func _icon_mat(r: int) -> StandardMaterial3D:
	var key := "icon_%d" % r
	if not _mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Res.icon_small(r)  # klein auf dem Brett: klare Silhouette
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		# Weiche Schnittkante über MSAA (sonst Treppchen am Symbolrand, MSAA greift bei Alpha-Schnitt nicht).
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE_AND_TO_ONE
		m.alpha_antialiasing_edge = 0.3
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_cache[key] = m
	return _mat_cache[key]


func _make_chip() -> Node3D:
	var root := Node3D.new()
	# Tintenrand: etwas größere dunkle Scheibe darunter.
	var rim := MeshInstance3D.new()
	rim.mesh = _shared("chip_rim", _cyl_mesh.bind(CHIP_R + 0.018, 0.036, 28))
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.position.y = 0.018
	rim.material_override = _matte(Color("#9a7650"))  # Holzrand statt schwarzer Kontur
	root.add_child(rim)
	var m := MeshInstance3D.new()
	m.mesh = _shared("chip", _cyl_mesh.bind(CHIP_R, 0.04, 28))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position.y = 0.02
	m.material_override = _matte(Color("#f1e4c6"))
	root.add_child(m)
	return root


## Hafenschild: Bildhöhe der Schrift bei fixed_size (Anteil der Bildhöhe je Schriftpunkt × 2·tan(FOV/2)).
const HARBOR_SIGN_PX := 0.0005
## Holztafel des Hafenschilds (Pixel der Textur); im Bild SIGN_TEX · HARBOR_SIGN_PX / (2·tan(FOV/2)) · Bildhöhe.
const SIGN_TEX := Vector2(150, 62)
## Holzsteg (im Code gebaut, ein gemeinsames Mesh für alle Häfen): Deckhöhe über dem Meer, Länge bis zum Kopf.
const PIER_DECK := 0.13
const PIER_LEN := 0.74  # Laufsteg vom Ufer bis zum Querkopf
const PIER_HEAD := 0.22  # Tiefe des Querkopfs
const PIER_W := 0.3
const PIER_HEAD_W := 0.56
const PIER_WOOD := [Color("#9a704a"), Color("#8d633f"), Color("#a67b53"), Color("#845b39")]
const PIER_BEAM := Color("#765233")
const PIER_POST := Color("#68482d")
const PIER_CAP := Color("#543822")  # Pfahlköpfe und Fassreifen


func _build_harbor(i: int) -> void:
	var hb = _board.harbors[i]
	var e = _board.edges[hb.edge]
	var a: Vector2 = _board.vertices[e.a].pos
	var b: Vector2 = _board.vertices[e.b].pos
	var mid := (a + b) * 0.5
	var sea_c: Vector2 = _board.hexes[hb.sea_hex].pos if hb.sea_hex >= 0 else mid * 1.2
	var out := (sea_c - mid).normalized()
	# Mittelalterlicher Holzsteg: vom Ufer weit ins Wasser, Querkopf mit Pollern, Fass und Seilrolle; kein Boot.
	var root := Node3D.new()
	root.name = "Harbor%d" % i
	root.position = _v3(mid, SEA_H)
	root.rotation.y = atan2(-out.y, out.x)  # lokales +X zeigt aufs Meer
	_static.add_child(root)
	var pier := MeshInstance3D.new()
	pier.name = "Pier"
	pier.mesh = _shared("pier", _pier_mesh)
	pier.material_override = _vertex_color_mat()
	root.add_child(pier)
	var head_x := PIER_LEN + PIER_HEAD * 0.5
	var res: int = int(hb.resource)
	# Wimpel in Rohstofffarbe am äußeren Poller (weiß = beliebiger Rohstoff).
	var pole := MeshInstance3D.new()
	pole.mesh = _shared("pier_pole", _cyl_mesh.bind(0.012, 0.36, 6))
	pole.position = Vector3(PIER_LEN + PIER_HEAD - 0.03, PIER_DECK + 0.32, -PIER_HEAD_W * 0.5 + 0.03)
	pole.material_override = _matte(PIER_POST)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pole)
	var flag := MeshInstance3D.new()
	flag.mesh = _shared("pier_flag", _box_mesh.bind(Vector3(0.18, 0.11, 0.015)))
	flag.position = pole.position + Vector3(0.0, 0.12, -0.09)
	flag.rotation.y = PI * 0.5
	flag.material_override = _matte(Color("#f4f1e8") if res < 0 else Res.COLORS[res])
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flag)
	# Holzschild über dem Schildpfosten am Kopf: Holztafel, darauf „2:1“ + Rohstoff bzw. „3:1 ?“.
	# Immer zur Kamera, an allen Häfen gleich groß im Bild (fixed_size).
	var sign_pos := Vector3(head_x, PIER_DECK + 0.42, 0.0)
	# Eigener Knoten, damit fit_camera das Schild bei Gedränge (sehr große Insel) verschieben kann (spread_signs).
	var sign := Node3D.new()
	sign.name = "Sign"
	sign.position = sign_pos
	root.add_child(sign)
	sign.set_meta("base", sign_pos)
	_sign_nodes[i] = sign
	sign.visible = not scenery
	fill_sign(sign, int(hb.rate), res)


## Tafel, Tauschkurs und Rohstoffsymbol eines Hafenschilds; res < 0: jeder Rohstoff (auch fürs Vorwärmen).
func fill_sign(sign: Node3D, rate: int, res: int) -> void:
	var board := Sprite3D.new()
	board.texture = _sign_board_tex(res >= 0)
	board.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	board.fixed_size = true
	board.pixel_size = HARBOR_SIGN_PX * _sign_k / SIGN_SS
	board.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	board.no_depth_test = true
	board.render_priority = 1
	# Alles am Schild im transparenten Durchgang, damit render_priority die Reihenfolge Tafel < Schrift < Symbol festlegt.
	board.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.add_child(board)
	var lbl := Label3D.new()
	lbl.text = "%d:1 ?" % rate if res < 0 else "%d:1" % rate
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.fixed_size = true
	lbl.font = UiTheme.font_bold()
	lbl.font_size = 40
	lbl.pixel_size = HARBOR_SIGN_PX * _sign_k
	lbl.no_depth_test = true
	lbl.render_priority = 2
	lbl.outline_size = 10
	lbl.outline_modulate = Color("#24170f")
	lbl.modulate = Color("#f6ead0")
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.add_child(lbl)
	if res >= 0:
		# Rohstoff als Symbol rechts neben „2:1“.
		lbl.offset = Vector2(-26, 0)
		var ic := Sprite3D.new()
		ic.texture = Res.icon_small(res)  # Hafenschild: kleine Fassung
		ic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		ic.fixed_size = true
		ic.pixel_size = HARBOR_SIGN_PX * _sign_k * 44.0 / float(ic.texture.get_width())
		ic.offset = Vector2(float(ic.texture.get_width()) * 0.62, 0)
		ic.no_depth_test = true
		ic.render_priority = 3
		ic.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		ic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sign.add_child(ic)


## Holztafel fürs Hafenschild (einmal je Variante erzeugt): dunkler Rahmen, Maserung, runde Ecken.
## roundel: heller Pergament-Kreis unter dem Rohstoffsymbol, damit auch Holz und Erz auf Holz lesbar sind.
## Gezeichnet in SIGN_SS-facher Auflösung mit weichen Kanten (Abdeckung je Bildpunkt statt drin/draußen) und mit
## Mipmaps: so bleiben runde Ecken und Kreis bei 720p, 1080p und jedem Zoom glatt (vorher Treppchen).
func _sign_board_tex(roundel: bool) -> Texture2D:
	var key := int(roundel)
	if not _sign_tex_cache.has(key):
		_sign_tex_cache[key] = sign_board_image(roundel)
	return _sign_tex_cache[key]


## Auflösungsfaktor der Schildtafel gegenüber SIGN_TEX (pixel_size der Tafel teilt durch ihn).
const SIGN_SS := 3
## Einmal je Prozess: die Tafel hängt nur von roundel ab.
static var _sign_tex_cache := {}


static func sign_board_image(roundel: bool) -> ImageTexture:
	var ss := float(SIGN_SS)
	var w := int(SIGN_TEX.x) * SIGN_SS
	var h := int(SIGN_TEX.y) * SIGN_SS
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var frame := Color("#2e1d10")
	var parch := Color("#f1e4c6")
	var wood := Color("#7a5230")
	# Maße in Bildpunkten der Grundgröße (SIGN_TEX), Abstände unten in diesen Einheiten.
	var half := SIGN_TEX * 0.5
	var r := 10.5
	var rc := Vector2(SIGN_TEX.x * 0.5 + 27.0, SIGN_TEX.y * 0.5)  # Symbol sitzt 27 px rechts der Mitte
	var aa := 0.5 / ss  # halbe Breite eines Bildpunkts der Textur in Grundeinheiten: weiche Kante über ~1 px
	for y in h:
		for x in w:
			var p := Vector2((x + 0.5) / ss, (y + 0.5) / ss)
			# Abstand zur abgerundeten Außenkante (negativ = innen).
			var q := (p - half).abs() - (half - Vector2(r, r))
			var sd := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r
			var cover := clampf(0.5 - sd / (2.0 * aa), 0.0, 1.0)
			if cover <= 0.0:
				img.set_pixel(x, y, Color(frame, 0.0))  # Farbe des Rands, damit die Filterung keinen Saum zieht
				continue
			# Maserung: leicht wellige Längsstreifen (in Grundeinheiten, wie bisher).
			var g := sin(p.y * 0.9 + sin(p.x * 0.05) * 2.0) * 0.5 + 0.5
			var col := wood.darkened(0.12 * g)
			# Rahmen 4 px breit, weich ins Holz übergehend.
			col = col.lerp(frame, clampf(0.5 + (sd + 4.0) / (2.0 * aa), 0.0, 1.0))
			if roundel:
				var rd := p.distance_to(rc)
				col = col.lerp(frame, clampf(0.5 - (rd - 24.0) / (2.0 * aa), 0.0, 1.0))
				col = col.lerp(parch, clampf(0.5 - (rd - 21.5) / (2.0 * aa), 0.0, 1.0))
			col.a = cover
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _vertex_color_mat() -> StandardMaterial3D:
	var key := "vertex_color_wood"
	if not _mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true  # sonst ist das Holz unter Windows ausgewaschen
		m.roughness = 0.9
		m.metallic_specular = 0.2
		_mat_cache[key] = m
	return _mat_cache[key]


## Steg als ein Mesh mit Vertexfarben: grobe Querplanken, zwei Längsbalken, dicke Pfähle bis ins Wasser,
## Querkopf mit hohen Pollern, Fass, Seilrolle und Schildpfosten. Lokales +X zeigt aufs Meer, y = 0 ist die
## Meeresoberfläche.
static func _pier_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var top := PIER_DECK
	var plank_t := 0.035
	var x0 := -0.14  # beginnt am Ufer unter dem Strand
	# Laufsteg: Querplanken mit Fugen, leicht unregelmäßig.
	var step := 0.094
	var x := x0
	var k := 0
	while x + 0.08 <= PIER_LEN:
		var len_j := rng.randf_range(-0.025, 0.025)
		var dy := rng.randf_range(-0.006, 0.004)
		_st_box(st, Vector3(x + 0.041, top - plank_t * 0.5 + dy, rng.randf_range(-0.01, 0.01)),
			Vector3(0.082, plank_t, PIER_W + len_j), PIER_WOOD[k % 4], rng.randf_range(-0.03, 0.03))
		x += step
		k += 1
	# Querkopf: Planken längs zum Ufer (andere Richtung), breiter.
	var hx := PIER_LEN
	var n_head := 3
	for i in n_head:
		var px := hx + (i + 0.5) * PIER_HEAD / n_head
		_st_box(st, Vector3(px, top - plank_t * 0.5 + rng.randf_range(-0.005, 0.004), 0.0),
			Vector3(PIER_HEAD / n_head - 0.01, plank_t, PIER_HEAD_W + rng.randf_range(-0.02, 0.02)), PIER_WOOD[(i + 1) % 4], 0.0)
	# Längsbalken unter den Planken und zwei Querbalken unter dem Kopf.
	var by := top - plank_t - 0.022
	for z in [-0.11, 0.11]:
		_st_box(st, Vector3((x0 + hx + PIER_HEAD) * 0.5, by, z), Vector3(hx + PIER_HEAD - x0, 0.044, 0.044), PIER_BEAM, 0.0)
	for px in [hx + 0.03, hx + PIER_HEAD - 0.03]:
		_st_box(st, Vector3(px, by, 0.0), Vector3(0.044, 0.044, PIER_HEAD_W - 0.04), PIER_BEAM, 0.0)
	# Dicke Pfähle bis tief ins Wasser; am Kopf außen hohe Poller mit dunkler Kappe.
	var bottom := -0.4
	for px in [0.16, 0.46]:
		for z in [-0.165, 0.165]:
			_st_cyl(st, Vector3(px, bottom, z), 0.034, top + 0.03 - bottom, 7, PIER_POST)
	for px in [hx + 0.03, hx + PIER_HEAD - 0.03]:
		for z in [-PIER_HEAD_W * 0.5 + 0.03, PIER_HEAD_W * 0.5 - 0.03]:
			var tall := top + (0.16 if px > hx + 0.1 else 0.1)
			_st_cyl(st, Vector3(px, bottom, z), 0.038, tall - bottom, 7, PIER_POST)
			_st_cyl(st, Vector3(px, tall, z), 0.043, 0.025, 7, PIER_CAP)
	# Schildpfosten in der Mitte des Kopfs (das Schild selbst ist ein Billboard darüber).
	_st_cyl(st, Vector3(hx + PIER_HEAD * 0.5, top, 0.0), 0.022, 0.36, 6, PIER_POST)
	# Fass mit zwei dunklen Reifen.
	var fz := PIER_HEAD_W * 0.5 - 0.12
	var fx := hx + PIER_HEAD * 0.5
	_st_cyl(st, Vector3(fx, top, fz), 0.055, 0.13, 9, Color("#8b5a2b"))
	for fy in [0.025, 0.095]:
		_st_cyl(st, Vector3(fx, top + fy, fz), 0.058, 0.014, 9, PIER_CAP)
	# Seilrolle: flacher Ring aus Tau auf der anderen Seite.
	var rz := -PIER_HEAD_W * 0.5 + 0.13
	_st_cyl(st, Vector3(fx - 0.01, top, rz), 0.05, 0.03, 10, Color("#c9b48a"))
	_st_cyl(st, Vector3(fx - 0.01, top + 0.03, rz), 0.022, 0.004, 8, Color("#6d5a3a"))
	st.generate_normals()
	return st.commit()


## Quader mit Farbe in einen SurfaceTool (flach schattiert), gedreht um y.
static func _st_box(st: SurfaceTool, c: Vector3, size: Vector3, col: Color, rot_y: float) -> void:
	var h := size * 0.5
	var basis := Basis(Vector3.UP, rot_y)
	var p: Array[Vector3] = []
	for i in 8:
		var v := Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1))
		p.append(c + basis * v)
	var faces := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
	st.set_color(Color(col, 1.0))
	st.set_smooth_group(-1)
	for f in faces:
		st.add_vertex(p[f[0]])
		st.add_vertex(p[f[1]])
		st.add_vertex(p[f[2]])
		st.add_vertex(p[f[0]])
		st.add_vertex(p[f[2]])
		st.add_vertex(p[f[3]])


## Zylinder (seg Seiten, mit Deckel) mit Farbe in einen SurfaceTool; base = Mitte der Unterseite.
static func _st_cyl(st: SurfaceTool, base: Vector3, r: float, h: float, seg: int, col: Color) -> void:
	st.set_color(Color(col, 1.0))
	st.set_smooth_group(-1)
	var top := base + Vector3(0, h, 0)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0)) * r
		var d1 := Vector3(cos(a1), 0, sin(a1)) * r
		st.add_vertex(base + d0)
		st.add_vertex(top + d1)
		st.add_vertex(top + d0)
		st.add_vertex(base + d0)
		st.add_vertex(base + d1)
		st.add_vertex(top + d1)
		st.add_vertex(top)
		st.add_vertex(top + d0)
		st.add_vertex(top + d1)


## Größe des Bretts relativ zum Standardbrett (Radius 2 + Meerring = 3 Felder vom Mittelpunkt).
func _scale() -> float:
	if _board == null or _board.radius <= 0:
		return 1.0
	return (_board.radius + 1) / 3.0


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.fov = CAMERA_FOV
	# Der Blickwinkel bleibt gleich, der Abstand wächst mit dem Brett, damit es immer ganz zu sehen ist.
	_aim_camera(CAMERA_DIR * _scale(), Vector3(0, 0, 0.7 * _scale()))
	_static.add_child(_camera)
	_camera.current = true
	fit_camera()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(fit_camera):
		vp.size_changed.connect(fit_camera)


# --- Bildausschnitt -------------------------------------------------------------

## Kamera an pos mit Blick auf target (auch außerhalb des Szenenbaums, anders als look_at).
func _aim_camera(pos: Vector3, target: Vector3) -> void:
	_camera.transform = Transform3D(Basis.looking_at(target - pos, Vector3.UP), pos)


const CAMERA_FOV := 35.0
## Blickrichtung (Kamera relativ zum Zielpunkt); nur die Richtung zählt, der Abstand wird angepasst.
const CAMERA_DIR := Vector3(0, 16.0, 8.5)  # 62° Neigung (designkonzept_v2)

## Ränder (links, oben, rechts, unten) in Pixeln des sichtbaren Bereichs, die die Oberfläche belegt.
## Leer = ganzes Bild. Die Kamera rückt das Brett (alle Felder samt Meer und Häfen) in den Rest.
var fit_margins: Array = []
## Weitere Flächen der Oberfläche im freien Bereich (Rect2 in Pixeln, z. B. das Protokoll oben rechts);
## x < 0 zählt vom rechten Rand. Kein Feld und kein Hafenschild liegt darunter (fit_view_free).
var fit_blocks: Array = []
## Auf der Brettebene: von der Bildmitte der Gesamtansicht (_fit.target) zur Mitte des freien Bereichs.
var _free_off := Vector3.ZERO
## Ruheplatz der Würfel im Bild, außerhalb der Insel (vom HUD vorgegeben, siehe Hud.DICE_REST):
## x >= 0 vom linken Rand, x < 0 vom rechten Rand, y vom unteren Rand. INF = unten rechts im freien Bereich.
var dice_rest := Vector2.INF
## Luft zwischen Brett und freiem Bereich, Anteil der Bildhöhe.
const FIT_PAD := 0.0


func fit_pad() -> float:
	return FIT_PAD


## Nebenfaden der Kamerasuche: fit_spread() dauert auf großem Land über 10 ms. Vorausgerechnet gilt nur, wenn die
## Eingaben in fit_camera() noch dieselben sind; sonst wird dort sofort gerechnet.
var _fit_task := -1
var _fit_ahead := {}  # in: Eingaben von fit_spread(), out: sein Ergebnis


## Startet die Suche oder sagt, dass sie fertig ist. Ohne Fäden (Browser) rechnet fit_camera() selbst.
func _fit_ready() -> bool:
	if _fit_task >= 0:
		return WorkerThreadPool.is_task_completed(_fit_task)
	if not _fit_ahead.is_empty() or not OS.has_feature("threads"):
		return true
	var input := _fit_input()
	if input.is_empty():
		return true
	var ahead := {"in": input}
	_fit_ahead = ahead
	_fit_task = WorkerThreadPool.add_task(func(): ahead["out"] = _fit_search(input))
	return false


static func _fit_search(input: Array) -> Dictionary:
	return fit_spread(input[0], input[1], input[2], input[3], input[4], input[5])


## Ergebnis der Kamerasuche: das vorausgerechnete, wenn es zu diesen Eingaben gehört.
func _fit_take(input: Array) -> Dictionary:
	if _fit_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_fit_task)
		_fit_task = -1
	var ahead := _fit_ahead
	_fit_ahead = {}
	return ahead.out if ahead.get("in", []) == input else _fit_search(input)


func _fit_drop() -> void:
	if _fit_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_fit_task)
		_fit_task = -1
	_fit_ahead = {}


func _exit_tree() -> void:
	_fit_drop()


## Eingaben von fit_spread() für das jetzige Brett und Fenster; leer, wenn es nichts einzupassen gibt.
func _fit_input() -> Array:
	if _camera == null or _board == null or fit_margins.size() != 4:
		return []
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	# Über 16:9 steht die Oberfläche mittig eingerückt (UITheme.hud_inset): die Ränder wandern mit.
	var inset := UiTheme.hud_inset(size)
	var rect := Rect2(fit_margins[0] + inset, fit_margins[1],
		size.x - fit_margins[0] - fit_margins[2] - 2.0 * inset, size.y - fit_margins[1] - fit_margins[3])
	if rect.size.x <= 0 or rect.size.y <= 0:
		return []
	# Etwas Luft zum Rand (FIT_PAD der Bildhöhe).
	rect = rect.grow(-FIT_PAD * size.y)
	return [fit_shape(false), CAMERA_DIR, CAMERA_FOV, size, rect, block_rects(fit_blocks, size)]


## Setzt die Kamera so, dass alle Felder in den freien Bereich passen (siehe fit_margins).
func fit_camera() -> void:
	var input := _fit_input()
	if input.is_empty():
		return
	var size: Vector2 = input[3]
	var rect: Rect2 = input[4]
	var inset := UiTheme.hud_inset(size)
	var res := _fit_take(input)
	var fit: Dictionary = res.fit
	_fit = fit
	var free_c := unproject_to_plane(rect.get_center(), fit.position, fit.target, CAMERA_FOV, size, (fit.target as Vector3).y)
	_free_off = Vector3(free_c.x - fit.target.x, 0.0, free_c.z - fit.target.z)
	_apply_sign_offsets(res.offsets)
	# Die Kamera gleitet in _process hin; vor dem ersten Bild sitzt sie sofort richtig.
	if not _cam_ready:
		_update_camera(0.0)
	# Würfel: unten rechts im freien Bereich auf dem Wasser vor der Insel, gleich groß wirkend auf jeder
	# Brettgröße.
	var dice_px := Vector2(rect.end.x - 100.0, rect.end.y - 30.0)
	if dice_rest != Vector2.INF:
		dice_px = Vector2(dice_rest.x + inset if dice_rest.x >= 0.0 else size.x - inset + dice_rest.x, size.y - dice_rest.y)
	_dice_center_px = rect.get_center()
	_dice_px = dice_px
	_view_size = size
	_dice_anchor = unproject_to_plane(dice_px, fit.position, fit.target, CAMERA_FOV, size, DICE_Y)
	# Würfelkante im Bild DICE_PX hoch (bezogen auf 720 Zeilen): Größe aus Abstand und Sichtfeld.
	var dist: float = (fit.position as Vector3).distance_to(_dice_anchor)
	_dice_scale = DICE_PX / 720.0 * 2.0 * dist * tan(deg_to_rad(CAMERA_FOV) * 0.5) / 0.5
	# Beide Würfel ganz ins Bild: über den rechten Rand ragende Teile nach links verschieben.
	var right := 0.0
	for k in 2:
		var c := _dice_anchor + Vector3(k * 0.85, 0, -k * 0.35) * _dice_scale
		for corner in [Vector3(0.45, 0.5, 0.45), Vector3(0.45, 0.5, -0.45), Vector3(0.45, 0, 0.45)]:
			right = maxf(right, project(c + corner * _dice_scale, fit.position, fit.target, CAMERA_FOV, size).x)
	var right_edge := rect.end.x if dice_rest == Vector2.INF else size.x - inset - 12.0
	if right > right_edge:
		_dice_px.x -= right - right_edge
		_dice_anchor = unproject_to_plane(_dice_px, fit.position, fit.target, CAMERA_FOV, size, DICE_Y)
	if _game != null:
		if _dice_mode == "rest":
			set_dice(_last_dice[0], _last_dice[1])


## Punkt auf der waagrechten Ebene y = plane_y, der im Bild bei px (Pixel) liegt (Umkehrung von project).
static func unproject_to_plane(px: Vector2, pos: Vector3, target: Vector3, fov_deg: float, view: Vector2, plane_y: float) -> Vector3:
	var t := tan(deg_to_rad(fov_deg) * 0.5)
	var nx := px.x / view.x * 2.0 - 1.0
	var ny := 1.0 - px.y / view.y * 2.0
	var dir := Basis.looking_at(target - pos, Vector3.UP) * Vector3(nx * t * view.x / view.y, ny * t, -1.0)
	if absf(dir.y) < 0.0001:
		return Vector3(pos.x, plane_y, pos.z)
	return pos + dir * ((plane_y - pos.y) / dir.y)


## Punkte, die ins Bild müssen: Ecken aller Landfelder und die Anleger der Häfen (samt Schild).
func board_points() -> PackedVector3Array:
	var pts := PackedVector3Array()
	for h in _board.hexes:
		if not h.land:
			continue
		for k in 6:
			var a := deg_to_rad(60.0 * k - 30.0)
			pts.append(_v3(h.pos + Vector2(cos(a), sin(a)), TILE_H))
		# Hohe Gipfel hinten mit ins Bild nehmen.
		pts.append(_v3(h.pos + Vector2(0, -0.35), TILE_H + relief_max(h.terrain)))
	for hb in _board.harbors:
		var e = _board.edges[hb.edge]
		var mid: Vector2 = (_board.vertices[e.a].pos + _board.vertices[e.b].pos) * 0.5
		var sea_c: Vector2 = _board.hexes[hb.sea_hex].pos if hb.sea_hex >= 0 else mid * 1.2
		# Nur der Hafenplatz selbst: Schild und Boot dürfen knapp in den Rand ragen, damit die Felder
		# groß im Bild stehen (Mattis: „Felder größer, nicht gequetscht“).
		var p := mid + (sea_c - mid).normalized() * (PIER_LEN * 0.8)
		pts.append(_v3(p, SEA_H))
	var lh: int = coast_spots(_board).lighthouse
	if lh >= 0:
		pts.append(_v3(_board.hexes[lh].pos, SEA_H))
	return pts


## Bildpunkt (Pixel) eines 3D-Punkts für eine Kamera bei pos mit Blick auf target (wie Camera3D,
## Höhe hält das Sichtfeld fov_deg).
static func project(p: Vector3, pos: Vector3, target: Vector3, fov_deg: float, view: Vector2) -> Vector2:
	var local := Basis.looking_at(target - pos, Vector3.UP).inverse() * (p - pos)
	var f := 1.0 / tan(deg_to_rad(fov_deg) * 0.5)
	var depth := maxf(-local.z, 0.001)
	var nx := local.x / depth * f / (view.x / view.y)
	var ny := local.y / depth * f
	return Vector2((nx + 1.0) * 0.5 * view.x, (1.0 - ny) * 0.5 * view.y)


## Pixel-Rechteck, das die projizierten Punkte einnehmen; signs: Mittelpunkte von Schildern, die im Bild
## sign_px groß sind (fixed_size), zählen mit ihrer ganzen Fläche.
static func projected_bounds(points: PackedVector3Array, pos: Vector3, target: Vector3, fov_deg: float, view: Vector2,
		signs := PackedVector3Array(), sign_px := Vector2.ZERO) -> Rect2:
	var lens := _lens(pos, target, fov_deg)
	var r := _bounds(points, pos, lens, view)
	for s in signs:
		r = r.merge(Rect2(_project(s, pos, lens, view) - sign_px * 0.5, sign_px))
	return r


static func _bounds(points: PackedVector3Array, pos: Vector3, lens: Array, view: Vector2) -> Rect2:
	var r := Rect2(_project(points[0], pos, lens, view), Vector2.ZERO)
	# Dieselbe Rechnung wie _project(), ohne Funktionsaufruf je Punkt (läuft beim Einpassen zehntausendfach).
	var inv: Basis = lens[0]
	var fy: float = lens[1]
	var aspect := view.x / view.y
	for p in points:
		var local := inv * (p - pos)
		var depth := maxf(-local.z, 0.001)
		r = r.expand(Vector2((local.x / depth * fy / aspect + 1.0) * 0.5 * view.x, (1.0 - local.y / depth * fy) * 0.5 * view.y))
	return r


## [projected_bounds ohne Schilder, projected_bounds mit Schildern]: die Punkte nur einmal projiziert.
static func _bounds_pair(points: PackedVector3Array, pos: Vector3, target: Vector3, fov_deg: float, view: Vector2,
		signs: PackedVector3Array, sign_px: Vector2) -> Array:
	var lens := _lens(pos, target, fov_deg)
	var bare := _bounds(points, pos, lens, view)
	var r := bare
	for s in signs:
		r = r.merge(Rect2(_project(s, pos, lens, view) - sign_px * 0.5, sign_px))
	return [bare, r]


## project() für viele Punkte derselben Kamera: Blickbasis und Brennweite nur einmal (_lens), dieselbe Rechnung.
static func _lens(pos: Vector3, target: Vector3, fov_deg: float) -> Array:
	return [Basis.looking_at(target - pos, Vector3.UP).inverse(), 1.0 / tan(deg_to_rad(fov_deg) * 0.5)]


static func _project(p: Vector3, pos: Vector3, lens: Array, view: Vector2) -> Vector2:
	var local: Vector3 = (lens[0] as Basis) * (p - pos)
	var f: float = lens[1]
	var depth := maxf(-local.z, 0.001)
	var nx := local.x / depth * f / (view.x / view.y)
	var ny := local.y / depth * f
	return Vector2((nx + 1.0) * 0.5 * view.x, (1.0 - ny) * 0.5 * view.y)


## Die Punkte, die bei Blickrichtung dir überhaupt den Umriss im Bild bestimmen können, gleich wo die Kamera steht:
## Seitlich zählt je Punkt nur Breite durch Tiefe, senkrecht nur Höhe durch Tiefe; beides ist am größten und kleinsten
## auf der Hülle der Punkte in dieser Ebene. Für fit_view(), das den Umriss hundertfach rechnet.
static func view_rim(points: PackedVector3Array, dir: Vector3) -> PackedVector3Array:
	var inv := Basis.looking_at(-dir, Vector3.UP).inverse()
	var keep := {}
	for axis in 2:
		var at := {}
		var flat := PackedVector2Array()
		for i in points.size():
			var local := inv * points[i]
			var q := Vector2(local[axis], local.z)
			at[q] = i
			flat.append(q)
		for q in Geometry2D.convex_hull(flat):
			keep[at[q]] = true
	var out := PackedVector3Array()
	for i in points.size():
		if keep.has(i):
			out.append(points[i])
	return out


## Kamera (Blickrichtung dir bleibt) so verschieben und annähern, dass die Punkte (und Schilder, siehe
## projected_bounds) das Rechteck rect möglichst ausfüllen, ohne herauszuragen. Liefert {position, target}.
static func fit_view(points: PackedVector3Array, dir: Vector3, fov_deg: float, view: Vector2, rect: Rect2,
		signs := PackedVector3Array(), sign_px := Vector2.ZERO, rim := PackedVector3Array()) -> Dictionary:
	var d := dir.normalized()
	var target := Vector3.ZERO
	for p in points:
		target += Vector3(p.x, 0, p.z)
	target /= maxf(1.0, float(points.size()))
	if not rim.is_empty():
		points = rim
	var dist := dir.length()
	var sin_elev := maxf(d.y, 0.1)
	# Schilder haben eine feste Größe im Bild: das Brett selbst muss in den Rest passen.
	for i in 60:
		# Ohne und mit Schildern in einem Durchgang (dasselbe Ergebnis wie zweimal projected_bounds).
		var both := _bounds_pair(points, target + d * dist, target, fov_deg, view, signs, sign_px)
		var bp: Rect2 = both[0]
		var b: Rect2 = both[1]
		var extra := b.size - bp.size
		var k := maxf(bp.size.x / maxf(1.0, rect.size.x - extra.x), bp.size.y / maxf(1.0, rect.size.y - extra.y))
		dist *= maxf(k, 0.05)
		b = projected_bounds(points, target + d * dist, target, fov_deg, view, signs, sign_px)
		var off := rect.get_center() - b.get_center()
		var world_per_px := 2.0 * dist * tan(deg_to_rad(fov_deg) * 0.5) / view.y
		target.x -= off.x * world_per_px
		target.z -= off.y * world_per_px / sin_elev
		if absf(k - 1.0) < 0.0005 and off.length() < 0.05:
			break
	# Nie über den Rand hinaus: in kleinen Schritten zurückweichen und neu mitteln, bis alles drin ist.
	for i in 80:
		var b := projected_bounds(points, target + d * dist, target, fov_deg, view, signs, sign_px)
		if rect.encloses(b):
			break
		dist *= 1.005
		b = projected_bounds(points, target + d * dist, target, fov_deg, view, signs, sign_px)
		var off := rect.get_center() - b.get_center()
		var world_per_px := 2.0 * dist * tan(deg_to_rad(fov_deg) * 0.5) / view.y
		target.x -= off.x * world_per_px
		target.z -= off.y * world_per_px / sin_elev
	return {"position": target + d * dist, "target": target}


## Sperrflächen in Bildpixeln (x < 0 zählt vom rechten Rand, y < 0 vom unteren, siehe fit_blocks).
static func block_rects(blocks: Array, view: Vector2) -> Array:
	var out := []
	var inset := UiTheme.hud_inset(view)
	for b in blocks:
		var r: Rect2 = b
		if r.position.x < 0.0:
			r.position.x += view.x - inset
		else:
			r.position.x += inset
		if r.position.y < 0.0:
			r.position.y += view.y
		out.append(r)
	return out


## Schildgröße im Bild (Pixel) für Höhe view.y: fixed_size hält sie unabhängig vom Abstand.
static func sign_pixels(fov_deg: float, view: Vector2, k := 1.0) -> Vector2:
	return SIGN_TEX * HARBOR_SIGN_PX * k / (2.0 * tan(deg_to_rad(fov_deg) * 0.5)) * view.y


## Schildgröße je Brett (Faktor auf HARBOR_SIGN_PX): auf großen Brettern liegen die Häfen enger und die Felder
## kleiner im Bild, darum kleinere Schilder; die Schrift bleibt bei 720p über UITheme.FS_SMALL (40 · k · 0,57 px).
static func sign_scale(radius: int) -> float:
	if radius >= 4:
		return 0.74
	if radius >= 3:
		return 0.82
	return 1.0


## Was in den freien Bereich muss: points (Umriss der Landecken, Gipfel, Anleger, Leuchtturm), hexes (je
## Landfeld die sechs Ecken, für die Sperrflächen) und signs (Mittelpunkte der Hafenschilder).
func fit_shape(spread := true) -> Dictionary:
	var corners := PackedVector2Array()
	var hexes: Array = []
	for h in _board.hexes:
		if not h.land:
			continue
		var poly := PackedVector3Array()
		for k in 6:
			var a := deg_to_rad(60.0 * k - 30.0)
			var c: Vector2 = h.pos + Vector2(cos(a), sin(a))
			poly.append(_v3(c, TILE_H))
			corners.append(c)
		hexes.append(poly)
	# Ecken im Innern der (gleich hohen) Landfläche ragen nie über den Umriss hinaus: nur die Hülle zählt.
	var pts := PackedVector3Array()
	for c in Geometry2D.convex_hull(corners):
		pts.append(_v3(c, TILE_H))
	for p in board_points():
		if not is_equal_approx(p.y, TILE_H):
			pts.append(p)
	var signs := PackedVector3Array()
	var outs := PackedVector3Array()
	for hb in _board.harbors:
		var e = _board.edges[hb.edge]
		var mid: Vector2 = (_board.vertices[e.a].pos + _board.vertices[e.b].pos) * 0.5
		var sea_c: Vector2 = _board.hexes[hb.sea_hex].pos if hb.sea_hex >= 0 else mid * 1.2
		var out := (sea_c - mid).normalized()
		var sp := _v3(mid + out * (PIER_LEN + PIER_HEAD * 0.5), SEA_H + PIER_DECK + 0.42)
		if spread and signs.size() < _sign_off.size():
			sp += _sign_off[signs.size()]
		signs.append(sp)
		outs.append(Vector3(out.x, 0.0, out.y))
	# Bauplätze an der Küste: kein Schild soll darüber liegen (push_signs).
	var coast := PackedVector3Array()
	for v in _board.vertices:
		if not v.get("coastal", false):
			continue
		for hi in v.hexes:
			if _board.hexes[hi].land:
				coast.append(_v3(v.pos, TILE_H))
				break
	return {"points": pts, "hexes": hexes, "signs": signs, "outs": outs, "coast": coast,
		"sign_k": 1.0 if archipel_props else sign_scale(int(_board.radius))}


## Liegt etwas vom Brett (Feld, Gipfel, Anleger, Schild) bei Kamera fit unter einer der Flächen blocks?
static func shape_hits(shape: Dictionary, fit: Dictionary, fov_deg: float, view: Vector2, blocks: Array) -> bool:
	if blocks.is_empty():
		return false
	var sign_px := sign_pixels(fov_deg, view, float(shape.get("sign_k", 1.0)))
	var lens := _lens(fit.position, fit.target, fov_deg)
	var cam: Vector3 = fit.position
	# Feldecken nur einmal projizieren (nicht je Fläche) und nur, wenn Punkte und Schilder nichts treffen; dieselbe
	# Rechnung wie _project(). Läuft beim Einpassen über hundertmal: das hielt den Start auf „Sehr groß“ auf.
	var polys: Array = []
	var boxes: Array = []
	for b in blocks:
		var r: Rect2 = b
		for p in shape.points:
			if r.has_point(_project(p, cam, lens, view)):
				return true
		for s in shape.signs:
			if r.intersects(Rect2(_project(s, cam, lens, view) - sign_px * 0.5, sign_px)):
				return true
	if shape.hexes.is_empty():
		return false
	var inv: Basis = lens[0]
	var fy: float = lens[1]
	var aspect := view.x / view.y
	for poly in shape.hexes:
		var p2 := PackedVector2Array()
		p2.resize(poly.size())
		var box := Rect2()
		for i in poly.size():
			var c: Vector3 = poly[i]
			var local := inv * (c - cam)
			var depth := maxf(-local.z, 0.001)
			var px := Vector2((local.x / depth * fy / aspect + 1.0) * 0.5 * view.x, (1.0 - local.y / depth * fy) * 0.5 * view.y)
			p2[i] = px
			box = Rect2(px, Vector2.ZERO) if i == 0 else box.expand(px)
		polys.append(p2)
		boxes.append(box)
	for b in blocks:
		var r: Rect2 = b
		var quad := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		for i in polys.size():
			# Weit auseinander (Umrisse berühren sich nicht einmal): kann nicht überlappen.
			if not r.grow(1.0).intersects(boxes[i], true):
				continue
			if not Geometry2D.intersect_polygons(polys[i], quad).is_empty():
				return true
	return false


## Wie fit_view in rect, aber ohne dass etwas vom Brett unter den Flächen blocks liegt (z. B. das Protokoll
## oben rechts). Das Brett wird so groß wie möglich: erst mittig, sonst von den Flächen weg an den Rand von
## rect gerückt (seine Meer-Ecken dürfen neben eine Fläche ragen); die Größe sucht eine Bisektion.
## Größe des Bretts neben einer Sperrfläche als Anteil der größtmöglichen: dafür bleibt es mittig (gemessen mit
## tools/brett_lage.gd: 0.96 statt 1.0 holt die Insel aus bis zu 168 px Abstand auf höchstens 12 px zur Mitte).
const FREE_SHRINK := 0.96


static func fit_view_free(shape: Dictionary, dir: Vector3, fov_deg: float, view: Vector2, rect: Rect2, blocks: Array) -> Dictionary:
	var sign_px := sign_pixels(fov_deg, view, float(shape.get("sign_k", 1.0)))
	var rim: PackedVector3Array = shape.get("rim", PackedVector3Array())
	var full := fit_view(shape.points, dir, fov_deg, view, rect, shape.signs, sign_px, rim)
	var inside := []
	for b in blocks:
		var c: Rect2 = (b as Rect2).intersection(rect)
		if c.has_area():
			inside.append(c)
	if inside.is_empty() or not shape_hits(shape, full, fov_deg, view, inside):
		return full
	var size0 := projected_bounds(shape.points, full.position, full.target, fov_deg, view, shape.signs, sign_px).size
	# Weg von den Flächen: Richtung von ihrer Mitte zur Mitte des freien Bereichs.
	var away := Vector2.ZERO
	for c in inside:
		away += rect.get_center() - (c as Rect2).get_center()
	var sx := signf(away.x)
	var sy := signf(away.y)
	var best := {}
	var lo := 0.3
	var hi := 1.0
	for step in 8:
		var s := (lo + hi) * 0.5
		var fit := _place_free(shape, dir, fov_deg, view, rect, inside, size0 * s, sx, sy, sign_px)
		if fit.is_empty():
			hi = s
		else:
			best = fit
			lo = s
	if best.is_empty():
		return fit_view(shape.points, dir, fov_deg, view, Rect2(rect.position, rect.size * 0.3), shape.signs, sign_px, rim)
	# Lieber etwas kleiner und mittig als ganz groß am Rand (sonst lag die Insel bei manchen Brettern 150 px
	# links neben der Mitte, rechts nur Wasser): bei FREE_SHRINK der größten Größe nur so weit von der Mitte weg
	# wie nötig.
	var size := size0 * lo * FREE_SHRINK
	var t_lo := 0.0
	var t_hi := 1.0
	for step in 7:
		var t := (t_lo + t_hi) * 0.5
		var fit := _place_free(shape, dir, fov_deg, view, rect, inside, size, sx, sy, sign_px, t)
		if fit.is_empty():
			t_lo = t
		else:
			best = fit
			t_hi = t
	return best


## Kamera für ein Brett der Größe size (Pixel) in rect: mittig, nach unten/oben (sy), zur Seite (sx) oder in die
## Ecke gerückt, um den Anteil t des Wegs bis an den Rand von rect; die erste Lage, in der nichts unter blocks
## liegt, sonst {}.
static func _place_free(shape: Dictionary, dir: Vector3, fov_deg: float, view: Vector2, rect: Rect2, blocks: Array,
		size: Vector2, sx: float, sy: float, sign_px: Vector2, t := 1.0) -> Dictionary:
	var slack := rect.size - size
	var c := rect.position + slack * 0.5
	var moved := rect.position + Vector2(slack.x * (0.5 + 0.5 * sx * t), slack.y * (0.5 + 0.5 * sy * t))
	for pos in [c, Vector2(c.x, moved.y), Vector2(moved.x, c.y), moved]:
		var fit := fit_view(shape.points, dir, fov_deg, view, Rect2(pos, size), shape.signs, sign_px,
			shape.get("rim", PackedVector3Array()))
		if not shape_hits(shape, fit, fov_deg, view, blocks):
			return fit
	return {}


## Lücke zwischen zwei Hafenschildern (Anteil der Schildgröße).
const SIGN_GAP := 0.08


## Verschiebung je Hafenschild (Welt, waagrecht), damit sich keine zwei Schilder im Bild der Kamera bei cam
## (Blickrichtung dir) überdecken: überlappende Paare weichen entlang der kürzeren Achse auseinander (meist an der
## Küste entlang). Schilder haben eine feste Bildgröße (fixed_size): in der Welt SIGN_TEX · HARBOR_SIGN_PX · Tiefe.
static func spread_signs(base: PackedVector3Array, cam: Vector3, dir: Vector3, sign_k := 1.0, gap := SIGN_GAP) -> PackedVector3Array:
	var d := dir.normalized()
	var sin_e := maxf(d.y, 0.1)
	var n := base.size()
	# Bildebene genähert: u = x, v = z · sin(Neigung); Größe je Schild nach seiner Tiefe.
	var u := PackedFloat32Array()
	var v := PackedFloat32Array()
	var depth := PackedFloat32Array()
	for p in base:
		u.append(p.x)
		v.append(p.z * sin_e)
		depth.append(maxf((cam - p).dot(d), 0.1))
	var tex := SIGN_TEX * HARBOR_SIGN_PX * sign_k * (1.0 + gap)
	for it in 60:
		var moved := false
		for i in n:
			for j in range(i + 1, n):
				var s := tex * maxf(depth[i], depth[j])
				var du := u[i] - u[j]
				var dv := v[i] - v[j]
				var ox := s.x - absf(du)
				var oy := s.y - absf(dv)
				if ox <= 0.0 or oy <= 0.0:
					continue
				moved = true
				# Kürzerer Weg auseinander; beide Schilder je zur Hälfte.
				if ox / s.x < oy / s.y:
					var k := (ox * 0.5 + 0.0005) * (1.0 if du >= 0.0 else -1.0)
					u[i] += k
					u[j] -= k
				else:
					var k := (oy * 0.5 + 0.0005) * (1.0 if dv >= 0.0 else -1.0)
					v[i] += k
					v[j] -= k
		if not moved:
			break
	var off := PackedVector3Array()
	for i in n:
		off.append(Vector3(u[i] - base[i].x, 0.0, v[i] / sin_e - base[i].z))
	return off


## Wie weit ein Hafenschild höchstens vom Steg weg aufs Wasser rückt (Feldmaß) und in welchen Schritten.
const SIGN_PUSH_MAX := 0.45
const SIGN_PUSH_STEP := 0.035
## Rand um einen Bauplatz, den kein Schild überdecken soll (Anteil der Schildhöhe; etwa ein Gebäude).
const SIGN_SPOT := 0.3


## Verschiebung je Hafenschild (Welt, waagrecht) entlang outs (vom Ufer aufs Meer), bis es im Bild der Kamera
## bei cam keinen Bauplatz der Küste (coast) mehr überdeckt; höchstens SIGN_PUSH_MAX. Bildebene genähert wie in
## spread_signs, dazu die Höhe: höher liegende Punkte erscheinen weiter oben.
static func push_signs(base: PackedVector3Array, outs: PackedVector3Array, coast: PackedVector3Array,
		cam: Vector3, dir: Vector3, sign_k := 1.0) -> PackedVector3Array:
	var d := dir.normalized()
	var sin_e := maxf(d.y, 0.1)
	var cos_e := sqrt(maxf(0.0, 1.0 - sin_e * sin_e))
	var tex := SIGN_TEX * HARBOR_SIGN_PX * sign_k
	var off := PackedVector3Array()
	for i in base.size():
		var o := outs[i] if i < outs.size() else Vector3.ZERO
		var t := 0.0
		while o != Vector3.ZERO and t < SIGN_PUSH_MAX:
			var p := base[i] + o * t
			var s := tex * maxf((cam - p).dot(d), 0.1)
			var half := s * 0.5 + Vector2.ONE * s.y * SIGN_SPOT
			var u := p.x
			var v := p.z * sin_e - p.y * cos_e
			var hit := false
			for c in coast:
				if absf(c.x - u) < half.x and absf(c.z * sin_e - c.y * cos_e - v) < half.y:
					hit = true
					break
			if not hit:
				break
			t += SIGN_PUSH_STEP
		off.append(o * minf(t, SIGN_PUSH_MAX))
	return off


## fit_view_free samt entzerrten Hafenschildern: Fit, Schilder auseinanderziehen, mit den neuen Schildplätzen neu
## einpassen (die Insel wird dabei etwas kleiner, die Schilder relativ größer, darum mehrere Runden).
## Liefert {fit, offsets} (offsets je Hafen, siehe spread_signs).
static func fit_spread(shape: Dictionary, dir: Vector3, fov_deg: float, view: Vector2, rect: Rect2, blocks: Array) -> Dictionary:
	shape = shape.duplicate()
	shape["rim"] = view_rim(shape.points, dir)
	var base: PackedVector3Array = shape.signs
	var k := float(shape.get("sign_k", 1.0))
	var outs: PackedVector3Array = shape.get("outs", PackedVector3Array())
	var coast: PackedVector3Array = shape.get("coast", PackedVector3Array())
	# Große Bretter: etwas mehr Luft, weil die Schilder dort weiter draußen liegen (die Bildebene ist genähert).
	var gap := SIGN_GAP + (0.06 if k < 1.0 else 0.0)
	var fit := fit_view_free(shape, dir, fov_deg, view, rect, blocks)
	var off := PackedVector3Array()
	off.resize(base.size())
	for r in 3:
		# Große Bretter: erst vom Land weg aufs Wasser, dann auseinander (zweimal, da das Ausweichen entlang der
		# Küste ein Schild wieder über einen Bauplatz schieben kann). Zuletzt immer auseinander: keine Überdeckung.
		var next := PackedVector3Array()
		next.resize(base.size())
		for pass_i in (2 if k < 1.0 else 1):
			var cur := PackedVector3Array()
			for i in base.size():
				cur.append(base[i] + next[i])
			if k < 1.0:
				var push := push_signs(cur, outs, coast, fit.position, dir, k)
				for i in base.size():
					next[i] += push[i]
					cur[i] += push[i]
			var sp := spread_signs(cur, fit.position, dir, k, gap)
			for i in base.size():
				next[i] += sp[i]
		var same := true
		for i in next.size():
			if next[i].distance_to(off[i]) > 0.0005:
				same = false
		if same:
			break
		off = next
		var moved := shape.duplicate()
		var signs := PackedVector3Array()
		for i in base.size():
			signs.append(base[i] + off[i])
		moved.signs = signs
		fit = fit_view_free(moved, dir, fov_deg, view, rect, blocks)
	# Letzter Feinschliff für die endgültige Kamera (die Tiefe und damit die Schildgröße hat sich verschoben).
	var cur := PackedVector3Array()
	for i in base.size():
		cur.append(base[i] + off[i])
	var last := spread_signs(cur, fit.position, dir, k, gap)
	for i in base.size():
		off[i] += last[i]
	return {"fit": fit, "offsets": off}


## Setzt die Schildknoten an ihren Platz über dem Steg plus Verschiebung (Welt -> lokal am gedrehten Steg).
func _apply_sign_offsets(off: PackedVector3Array) -> void:
	_sign_off = off
	for i in _sign_nodes:
		var node: Node3D = _sign_nodes[i]
		var o := off[i] if i < off.size() else Vector3.ZERO
		var root := node.get_parent() as Node3D
		node.position = (node.get_meta("base") as Vector3) + root.basis.inverse() * o


# --- Figuren --------------------------------------------------------------------

func _player(p: int):
	return _game.players[p] if _game != null and p >= 0 and p < _game.players.size() else null


func _player_color(p: int) -> Color:
	var pl = _player(p)
	return piece_color(pl.board_color()) if pl != null else Color.WHITE


## Volksfarbe für Figuren: im linearen Raum gegen das warme Licht ausgeglichen (PIECE_LIGHT), höchstens 1.
static func piece_color(c: Color) -> Color:
	var l := c.srgb_to_linear()
	var v := Vector3(l.r / PIECE_LIGHT.r, l.g / PIECE_LIGHT.g, l.b / PIECE_LIGHT.b)
	var m := maxf(v.x, maxf(v.y, v.z))
	if m > 1.0:
		v /= m
	return Color(v.x, v.y, v.z, c.a).linear_to_srgb()


## Lädt <base>_<volk> (unverändert), sonst <base> (eingefärbt), sonst das Primitiv.
func _piece(base: String, p: int, fallback: Callable) -> Node3D:
	var pl = _player(p)
	if pl != null and pl.people_id != "":
		var own := _load_model(base + "_" + pl.people_id)
		if own != null:
			# Nur Dach, Fahne und Belag (im Modell blau) tragen die Volksfarbe, der Rest bleibt Holz, Stein, Putz.
			var c := _player_color(p)
			_toonify(own, Color(c.r, c.g, c.b, PIECE_TINT))
			return own
	var generic := _load_model(base)
	if generic != null:
		_tint(generic, _player_color(p))
		return generic
	return fallback.call()


## Volkssymbole an allen Figuren ein- oder ausblenden.
## Ohne Option tragen Figuren kein Symbol (nur Modell, Sockel, Schatten); beim Einschalten kommen sie dazu.
func set_piece_symbols(on: bool) -> void:
	piece_symbols = on
	for key in _piece_nodes:
		var node: Node3D = _piece_nodes[key]
		var old := node.get_node_or_null("VolkSymbol")
		if old != null and not on:
			node.remove_child(old)
			old.queue_free()
		elif old == null and on:
			var parts := String(key).substr(1).split("_")
			if String(key).begins_with("r"):
				node.add_child(_road_symbol(int(parts[1])))
			elif String(key).begins_with("b"):
				node.add_child(_building_symbol(int(parts[1]), parts[2] == "true"))


func _road_symbol(p: int) -> Sprite3D:
	return _symbol_sprite(p, 0.22, 0.22)


func _building_symbol(p: int, city: bool) -> Sprite3D:
	return _symbol_sprite(p, 0.62 if city else 0.5, 0.3 if city else 0.26)


## Kantenlänge der Volkssymbol-Textur (Bildpunkte).
const SYMBOL_TEX := 128


## Symbol des Volks von Spieler p als Bild über einer Figur (Höhe in Figur-Einheiten).
func _symbol_sprite(p: int, height: float, px: float) -> Sprite3D:
	var pl = _player(p)
	var shape := str(pl.people.get("symbol", "circle")) if pl != null else "circle"
	var col: Color = pl.color() if pl != null else Color.WHITE
	var key := shape + col.to_html()
	if not _symbol_tex.has(key):
		# Doppelte Auflösung mit Mipmaps: die harten Kanten von make_image werden beim Verkleinern gemittelt (glatt).
		var img: Image = VolkSymbol.make_image(shape, col, SYMBOL_TEX)
		img.generate_mipmaps()
		_symbol_tex[key] = ImageTexture.create_from_image(img)
	var sp := Sprite3D.new()
	sp.name = "VolkSymbol"
	sp.texture = _symbol_tex[key]
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.no_depth_test = true
	sp.render_priority = 2
	sp.pixel_size = px / float(SYMBOL_TEX)
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.position.y = height
	return sp


func _make_road(ei: int, p: int) -> Node3D:
	var node := _piece("road", p, func():
		var r := Node3D.new()
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.62, 0.11, 0.15)
		m.mesh = b
		m.position.y = 0.055
		m.material_override = _matte(_player_color(p))
		r.add_child(m)
		return r)
	if piece_symbols:
		node.add_child(_road_symbol(p))
	node.position = world_pos("edge", ei)
	node.rotation.y = _edge_yaw(ei)
	return node


func _make_building(p: int, city: bool) -> Node3D:
	var col := _player_color(p)
	var node := _piece("city" if city else "settlement", p, func():
		return _make_city_mesh(col) if city else _make_settlement_mesh(col))
	# Kein Volkssymbol mehr auf dem Brett: jedes Volk hat eine eigene Farbe; Formen und Wappen als Hilfe ohne
	# Farbsehen stehen in Lobby und HUD.
	# Heller Sockel mit weichem Schatten darunter: die Figur hebt sich auf jeder Landschaft vom Brett ab.
	node.add_child(_piece_base(0.21 if city else 0.15))
	if piece_symbols:
		node.add_child(_building_symbol(p, city))
	node.add_child(_ground_shadow(0.25 if city else 0.18))
	node.scale = Vector3.ONE * PIECE_SCALE
	return node


## Gepflasterter heller Platz unter Gebäuden (Kontrast zum Brett, statt Kontur): Randsteine mit schräger Kante,
## innen Platten, dazwischen Fugen. Maße in Figur-Einheiten, Ringe als Anteil des Halbmessers.
const BASE_H := 0.035
const BASE_STONE := Color("#f2ead6")
const BASE_JOINT := Color("#cbb78f")
const BASE_STONE_LEN := 0.062  # ungefähre Länge eines Randsteins
const BASE_JOINT_W := 0.006
const BASE_RINGS := [[0.74, 1.0], [0.4, 0.71], [0.0, 0.37]]  # innen, außen


func _piece_base(r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "PieceBase"
	mi.mesh = _shared("base_%.2f" % r, _paved_mesh.bind(r))
	mi.material_override = _toon_mat(null, 0.0)
	return mi


static func _paved_mesh(r: float) -> ArrayMesh:
	const EDGE := 0.045  # Schräge am Rand, Anteil des Halbmessers
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(a: float, d: float, y: float) -> Vector3: return Vector3(cos(a) * d * r, y, -sin(a) * d * r)
	var rim := maxi(8, roundi(TAU * r / BASE_STONE_LEN))
	# Fugengrund: eine Fläche knapp unter den Steinen, außen bis zum Boden.
	for k in rim:
		var a0 := TAU * k / rim
		var a1 := TAU * (k + 1) / rim
		var y := BASE_H * 0.94
		_tri_into(st, at.call(a1, 0.97, y), at.call(a0, 0.97, y), Vector3(0, y, 0), BASE_JOINT)
		_tri_into(st, at.call(a0, 0.97, 0.0), at.call(a0, 0.97, y), at.call(a1, 0.97, y), BASE_JOINT)
		_tri_into(st, at.call(a0, 0.97, 0.0), at.call(a1, 0.97, y), at.call(a1, 0.97, 0.0), BASE_JOINT)
	for ring in BASE_RINGS.size():
		var d0: float = BASE_RINGS[ring][0]
		var d1: float = BASE_RINGS[ring][1]
		var n := rim if ring == 0 else (maxi(5, roundi(rim * 0.55)) if ring == 1 else 6)
		for k in n:
			# Kleine, feste Unterschiede in Ton und Breite, damit es gelegt aussieht und nicht gestanzt.
			var tone := 0.5 + 0.5 * sin(k * 2.4 + ring * 1.7)
			var col := BASE_STONE.darkened(0.04 + 0.09 * tone)
			var a0 := TAU * (k + 0.12 * sin(k * 1.9)) / n + ring * 0.3
			var a1 := TAU * (k + 1 + 0.12 * sin(((k + 1) % n) * 1.9)) / n + ring * 0.3
			var g0 := BASE_JOINT_W * 0.5 / (r * maxf(d0, 0.05)) if d0 > 0.0 else 0.0
			var g1 := BASE_JOINT_W * 0.5 / (r * d1) if d0 > 0.0 else 0.0
			var top := d1 - (EDGE if ring == 0 else 0.0)
			var p00: Vector3 = at.call(a0 + g0, d0, BASE_H)
			var p01: Vector3 = at.call(a1 - g0, d0, BASE_H)
			var p10: Vector3 = at.call(a0 + g1, top, BASE_H)
			var p11: Vector3 = at.call(a1 - g1, top, BASE_H)
			_tri_into(st, p11, p10, p00, col)
			if d0 > 0.0:
				_tri_into(st, p11, p00, p01, col)
			if ring == 0:
				var m0: Vector3 = at.call(a0 + g1, d1, BASE_H * 0.7)
				var m1: Vector3 = at.call(a1 - g1, d1, BASE_H * 0.7)
				var b0: Vector3 = at.call(a0 + g1, d1, 0.0)
				var b1: Vector3 = at.call(a1 - g1, d1, 0.0)
				_tri_into(st, m1, m0, p10, col)
				_tri_into(st, m1, p10, p11, col)
				_tri_into(st, b1, b0, m0, col)
				_tri_into(st, b1, m0, m1, col)
	st.generate_normals()
	return st.commit()


## Weicher dunkler Fleck unter einer Figur: innen satt, läuft nach außen aus (Radius in Figur-Einheiten).
const SHADOW_SOFT := 1.3  # so weit reicht der Auslauf, Vielfaches des Halbmessers
func _ground_shadow(r: float) -> MeshInstance3D:
	if not _mat_cache.has("ground_shadow"):
		var m := StandardMaterial3D.new()
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.7, 0.85, 1.0])
		ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = ramp
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		m.albedo_texture = tex
		m.albedo_color = Color(0.08, 0.05, 0.03, 0.5)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_cache["ground_shadow"] = m
	var mi := MeshInstance3D.new()
	mi.name = "GroundShadow"
	mi.mesh = _shared("shadow_%.2f" % r, _shadow_mesh.bind(r * SHADOW_SOFT))
	mi.position.y = 0.004
	mi.material_override = _mat_cache["ground_shadow"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _shadow_mesh(r: float) -> PlaneMesh:
	var m := PlaneMesh.new()
	m.size = Vector2(r, r) * 2.0
	return m


func _make_settlement_mesh(col: Color) -> Node3D:
	var root := Node3D.new()
	var mat := _matte(col)
	_box(root, Vector3(0.22, 0.15, 0.2), Vector3(0, 0.075, 0), mat)
	_roof(root, Vector3(0.27, 0.13, 0.22), Vector3(0, 0.15 + 0.065, 0), mat)
	return root


func _make_city_mesh(col: Color) -> Node3D:
	var root := Node3D.new()
	var mat := _matte(col)
	_box(root, Vector3(0.42, 0.16, 0.24), Vector3(0.04, 0.08, 0), mat)
	_roof(root, Vector3(0.2, 0.1, 0.25), Vector3(0.14, 0.16 + 0.05, 0), mat)
	_box(root, Vector3(0.18, 0.36, 0.22), Vector3(-0.08, 0.18, 0), mat)
	_roof(root, Vector3(0.22, 0.14, 0.24), Vector3(-0.08, 0.36 + 0.07, 0), mat)
	return root


func _box(root: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = mat
	root.add_child(m)
	return m


func _roof(root: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = size
	m.mesh = pm
	m.position = pos
	m.material_override = mat
	root.add_child(m)


func _make_storm() -> Node3D:
	var root := Node3D.new()
	var cloud := Node3D.new()
	cloud.name = "Cloud"
	cloud.position.y = 1.0
	cloud.scale = Vector3.ONE * 1.35
	root.add_child(cloud)
	var mat := _matte(Color("#3b3f4a"))
	var parts := [[Vector3(0, 0, 0), 0.28], [Vector3(0.25, -0.05, 0.05), 0.2], [Vector3(-0.25, -0.04, -0.03), 0.22],
		[Vector3(0.08, 0.1, -0.15), 0.2], [Vector3(-0.1, -0.06, 0.18), 0.18]]
	for part in parts:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = part[1]
		s.height = part[1] * 1.6
		s.radial_segments = 10
		s.rings = 5
		m.mesh = s
		m.position = part[0]
		m.material_override = mat
		cloud.add_child(m)
	# Blitz
	var bolt := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.12, 0.4, 0.04)
	bolt.mesh = pm
	bolt.rotation_degrees = Vector3(0, 0, 180 + 15)
	bolt.position = Vector3(0.05, -0.38, 0.1)
	var bm := _matte(Color("#ffd84a"))
	bm.emission_enabled = true
	bm.emission = Color("#ffd84a")
	bm.emission_energy_multiplier = 0.6
	bolt.material_override = bm
	cloud.add_child(bolt)
	return root


## Würfelkörper mit leicht abgerundeten Kanten und Ecken (Mitte im Ursprung, Kante size, Radius corner * size):
## je Seite ein Raster, dessen Randzeilen auf einen Viertelkreis gelegt werden; weich schattiert, flache Mitte.
static func rounded_die_arrays(size: float, corner: float, seg := 3) -> Array:
	var h := size * 0.5
	var r := size * clampf(corner, 0.0, 0.5)
	var inner := h - r
	var ts: Array[float] = []
	for k in seg + 1:
		ts.append(-inner - r * cos(PI * 0.5 * k / seg))
	for k in seg + 1:
		ts.append(inner + r * sin(PI * 0.5 * k / seg))
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for n in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var u: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var w: Vector3 = n.cross(u)
		var base := verts.size()
		for a in ts:
			for b in ts:
				var q: Vector3 = n * h + u * a + w * b
				var c := q.clamp(Vector3.ONE * -inner, Vector3.ONE * inner)
				var d: Vector3 = (q - c).normalized() if (q - c).length() > 0.0 else n
				verts.append(c + d * r)
				norms.append(d)
		var m := ts.size()
		for i in m - 1:
			for j in m - 1:
				var p0 := base + i * m + j
				var p1 := p0 + 1
				var p2 := p0 + m
				var p3 := p2 + 1
				# Umlaufsinn so, dass die Vorderseite nach außen zeigt (wie bei _tri).
				var face := (verts[p2] - verts[p0]).cross(verts[p1] - verts[p0])
				if face.dot(n) > 0.0:
					idx.append_array([p0, p1, p2, p1, p3, p2])
				else:
					idx.append_array([p0, p2, p1, p1, p2, p3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## Würfel mit Augen auf allen sechs Seiten (Gegenseiten 7), Mitte im Ursprung, Kante DIE_SIZE.
## Ein Mesh mit drei Flächen (Körper, schwarze Augen, rote Eins), von beiden Würfeln geteilt.
func _die_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rounded_die_arrays(DIE_SIZE, DIE_ROUND))
	mesh.surface_set_material(0, _dice_mat(Color("#f7f3ea"), 0.5))
	var layouts := {
		1: [Vector2(0, 0)],
		2: [Vector2(-1, -1), Vector2(1, 1)],
		3: [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
		4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
		5: [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
	}
	for red in [false, true]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in DIE_FACES:
			if (v == 1) != red:
				continue
			var n: Vector3 = DIE_FACES[v]
			var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
			var w := n.cross(u)
			var rad := DIE_SIZE * (0.14 if v == 1 else 0.09)
			for p in layouts[v]:
				var c: Vector3 = n * (DIE_SIZE * 0.5 + 0.003) + (u * p.x + w * p.y) * DIE_SIZE * 0.27
				for i in 12:
					var a0 := TAU * i / 12.0
					var a1 := TAU * (i + 1) / 12.0
					_tri(st, c, c + (u * cos(a0) + w * sin(a0)) * rad, c + (u * cos(a1) + w * sin(a1)) * rad, n)
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _dice_mat(Color("#b3261e") if red else Color("#1e1a17"), 0.85))
	return mesh


## Würfelmaterial: deckend, aber im transparenten Durchgang ganz am Ende gezeichnet (DICE_PRIORITY). Mit
## Tiefenprüfung; weil die Würfel über allem liegen, verdeckt sie nichts.
func _dice_mat(col: Color, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = _matte(col, rough).duplicate()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	m.render_priority = DICE_PRIORITY
	return m


func _build_selected() -> void:
	if _selected_node != null and is_instance_valid(_selected_node):
		_selected_node.get_parent().remove_child(_selected_node)
		_selected_node.queue_free()
	_selected_node = null
	if _selected < 0 or _target_kind == "" or _board == null:
		return
	var col := _target_color
	var glow := _bright(col)
	var dark := _outline_mat()
	var node := Node3D.new()
	node.name = "Selected"
	node.position = world_pos(_target_kind, _selected)
	match _target_kind:
		"vertex":
			_add_mesh(node, _ring_mesh(0.36, 0.16), dark, 0.015)
			_add_mesh(node, _ring_mesh(0.33, 0.1), glow, 0.03)
			var has_building: bool = _game != null and _game.buildings.has(_selected)
			var ghost := _make_city_mesh(col) if has_building else _make_settlement_mesh(col)
			ghost.position.y = 0.01
			ghost.scale = Vector3.ONE * PIECE_SCALE
			_ghostify(ghost, col)
			node.add_child(ghost)
		"edge":
			node.rotation.y = _edge_yaw(_selected)
			var bd := BoxMesh.new()
			bd.size = Vector3(0.8, 0.03, 0.3)
			_add_mesh(node, bd, dark, 0.015)
			var bm := BoxMesh.new()
			bm.size = Vector3(0.74, 0.04, 0.22)
			_add_mesh(node, bm, glow, 0.025)
			var ghost := Node3D.new()
			_box(ghost, Vector3(0.62, 0.11, 0.15), Vector3(0, 0.08, 0), null)
			_ghostify(ghost, col)
			node.add_child(ghost)
		"hex":
			# Ringe um die Feldmitte (der Pfeil steht über dem Chip), über dem Relief am Rand.
			var off := _hex_ring_pos(_selected) - node.position
			_add_mesh(node, _hex_ring_mesh(0.97, 0.24, 0.05), dark, off.y).position += Vector3(off.x, 0, off.z)
			_add_mesh(node, _hex_ring_mesh(0.93, 0.16, 0.07), glow, off.y).position += Vector3(off.x, 0, off.z)
	# Schwebender Pfeil über jeder Auswahl.
	var arrow := _add_mesh(node, _cone(0.17, 0.36, 8), glow, 1.05 if _target_kind == "vertex" else 0.8)
	arrow.rotation_degrees.x = 180
	for m in node.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_markers.add_child(node)
	_selected_node = node


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, y: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position.y = y
	parent.add_child(m)
	return m


## Deckende, leicht leuchtende Auswahlfarbe (Leuchtstärke wird in _process animiert).
func _bright(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.3
	return m


## Dunkler Rand; hull = invertierte Hülle (nur Rückseiten) als Umriss.
## Weicher, halbdurchsichtiger Schatten unter Auswahlringen (statt schwarzer Kontur).
func _outline_mat() -> StandardMaterial3D:
	if not _mat_cache.has("marker_shadow"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.1, 0.07, 0.05, 0.3)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_cache["marker_shadow"] = m
	return _mat_cache["marker_shadow"]


func _ghostify(n: Node3D, col: Color) -> void:
	var mat := _glass(col, 0.6, 0.3)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat


# --- Hilfen ---------------------------------------------------------------------

func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Drehung um Y, die lokales +X entlang der Kante legt.
func _edge_yaw(ei: int) -> float:
	var e = _board.edges[ei]
	var d: Vector2 = _board.vertices[e.b].pos - _board.vertices[e.a].pos
	return atan2(-d.y, d.x)


func _load_model(n: String) -> Node3D:
	var scene: PackedScene = model_scene(n)
	return scene.instantiate() if scene != null else null


## Modell <n> aus assets/models, einmal geladen und von allen Brettern geteilt (null, wenn es fehlt).
## Vorgeladen über die Warteschlange in late_load.gd (preload_models); fetch wartet bei Bedarf darauf.
static func model_scene(n: String) -> PackedScene:
	var path := MODEL_DIR + n + ".glb"
	if not _scenes.has(path):
		_scenes[path] = LateLoad.fetch(path) as PackedScene
	return _scenes[path]


## Meldet alle Modelle zum Laden im Hintergrund an (beim Programmstart, eins nach dem anderen; siehe late_load.gd),
## damit Menü-Hintergrund und Brett zu Spielbeginn nicht auf die Dateien warten. Zuerst die des Menü-Hintergrunds in
## der Reihenfolge, in der er sie abfragt (gemessen mit tools/ladereihe.gd -- --vorab): So ist meist schon fertig, was
## er gerade braucht. Stimmt die Liste nicht mehr, wird nur der Start etwas langsamer. Gibt die Zahl zurück.
const MENU_MODELS := ["deco_leuchtturm", "deco_fischerboot", "prop_windmuehle", "prop_garbe", "prop_vogelscheuche",
	"prop_brennofen", "prop_ziegelstapel", "prop_zaun_trog", "prop_schaf", "prop_tanne_gross", "prop_tanne_klein",
	"prop_laubbaum", "prop_holzstapel", "prop_felsbogen", "prop_kaktusgruppe", "prop_oase", "road_handelsliga",
	"road_bergvolk", "road_waldlaeufer", "road_seefahrerbund", "city_handelsliga", "city_bergvolk",
	"settlement_waldlaeufer", "settlement_seefahrerbund", "settlement_bergvolk", "settlement_handelsliga"]


static func preload_models() -> int:
	var paths: Array = []
	for n in MENU_MODELS:
		paths.append(MODEL_DIR + n + ".glb")
	for f in ResourceLoader.list_directory(MODEL_DIR):
		if f.ends_with(".glb") and not paths.has(MODEL_DIR + f):
			paths.append(MODEL_DIR + f)
	paths = paths.filter(func(p: String): return not _scenes.has(p))
	LateLoad.want(paths)
	return paths.size()


func _instance(n: String, fallback: Callable) -> Node3D:
	var node := _load_model(n)
	if node != null:
		_toonify(node)  # erzeugte Modelle (Sturm, Hafen, …) im selben Licht wie die Figuren
	elif fallback.is_valid():
		node = fallback.call()
	return node


## Einheitliches Material für Modelle: weiches, natürliches Licht ohne Kontur (docs/stil.md).
## tint (Alpha = Stärke) färbt die blauen Flächen des Modells um – bei Figuren in die Volksfarbe.
func _toonify(n: Node3D, tint := Color(1, 1, 1, 0)) -> void:
	n.set_meta("toon", true)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.get_active_material(i)
			var key := "toon_%d_%s" % [src.get_instance_id() if src != null else 0, tint.to_html()]
			if not _mat_cache.has(key):
				var t := ShaderMaterial.new()
				t.shader = TOON_SHADER
				if src is BaseMaterial3D:
					t.set_shader_parameter("albedo", (src as BaseMaterial3D).albedo_color)
					t.set_shader_parameter("albedo_tex", (src as BaseMaterial3D).albedo_texture)
				t.set_shader_parameter("tint", tint)
				_mat_cache[key] = t
			m.set_surface_override_material(i, _mat_cache[key])


func _tint(n: Node, col: Color) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _matte(col)


## Geteiltes Mesh je Schlüssel (gleiche Meshes lassen sich zusammenfassen, siehe _batch).
func _shared(key: String, make: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = make.call()
	return _meshes[key]


static func _box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cyl_mesh(r: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _matte(col: Color, rough := 0.85) -> StandardMaterial3D:
	var key := "m%s_%.2f" % [col.to_html(), rough]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic_specular = 0.25
	_mat_cache[key] = m
	return m


## Eigenes Material (nicht gecacht), weil die Auswahl die Leuchtstärke animiert.
func _glass(col: Color, alpha: float, emission: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = emission
	return m


## Sechseckiges Prisma, spitz oben wie hex_board.corner(): Ecke i bei 60°·i − 30°.
func _hex_prism_mesh(radius: float, y0: float, y1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Array[Vector2] = []
	for i in 6:
		var a := deg_to_rad(60.0 * i - 30.0)
		c.append(Vector2(cos(a), sin(a)) * radius)
	for i in 6:
		var p := c[i]
		var q := c[(i + 1) % 6]
		_tri(st, Vector3(0, y1, 0), Vector3(p.x, y1, p.y), Vector3(q.x, y1, q.y), Vector3.UP)
		_tri(st, Vector3(0, y0, 0), Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3.DOWN)
		var mid := (p + q) * 0.5
		var n := Vector3(mid.x, 0, mid.y).normalized()
		var a0 := Vector3(p.x, y0, p.y)
		var a1 := Vector3(p.x, y1, p.y)
		var b0 := Vector3(q.x, y0, q.y)
		var b1 := Vector3(q.x, y1, q.y)
		_tri(st, a0, a1, b1, n)
		_tri(st, a0, b1, b0, n)
	return st.commit()


## Flacher Sechseck-Rahmen (spitz oben) mit Außenradius r, Breite w, Höhe h.
func _hex_ring_mesh(r: float, w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a0 := deg_to_rad(60.0 * i - 30.0)
		var a1 := deg_to_rad(60.0 * (i + 1) - 30.0)
		var o0 := Vector3(cos(a0) * r, h, sin(a0) * r)
		var o1 := Vector3(cos(a1) * r, h, sin(a1) * r)
		var i0 := Vector3(cos(a0) * (r - w), h, sin(a0) * (r - w))
		var i1 := Vector3(cos(a1) * (r - w), h, sin(a1) * (r - w))
		_tri(st, o0, o1, i1, Vector3.UP)
		_tri(st, o0, i1, i0, Vector3.UP)
	return st.commit()


func _ring_mesh(r: float, w: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r - w
	t.outer_radius = r
	t.rings = 24
	t.ring_segments = 6
	return t


## Dreieck mit Godots Wicklung (im Uhrzeigersinn von vorn gesehen) zur Normalen n.
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)
