extends Control
## Aufbau NEU („Dorf“): Oberfläche im Kartentisch-Stil, selbst gezeichnet. Oben links Vorrat und Insulaner,
## unten mittig die Bauleiste mit festen Plätzen, unten rechts die Tasten. Keine Erklärtexte: Bild und Münzen.
## Alle Flächen sind fest (nichts verschiebt sich durch Text, Zeiger oder Zustand).

const DGame = preload("res://scripts/dorf/d_game.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const ResCoin = preload("res://scripts/ui/res_coin.gd")
const Res = preload("res://scripts/core/res.gd")
const Dekor = preload("res://scripts/aufbau/inhalt/dekor/dekor.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const DWorld = preload("res://scripts/dorf/d_world.gd")
const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")

const SLOT := Vector2(78, 84)
const SLOT_GAP := 8.0
const STOCK := Rect2(14, 12, 372, 46)
## Alarm „Räuber greifen an!“: fest unter dem Vorrat; Antippen fährt die Kamera hin.
const ALARM := Rect2(14, 66, 250, 46)
## So lange (s) steht der Alarm nach dem letzten Anlass.
const ALARM_SHOW := 8.0
const FOLK := Rect2(394, 12, 168, 46)
## Wehr: Waffen im Vorrat und Wächter.
const WEHR := Rect2(570, 12, 150, 46)
## Wappen des eigenen Volks; rechts oben je Nachbar ein fester Platz mit Wappen und Bewohnern.
const WAPPEN := Rect2(728, 12, 54, 46)
## Pause (Mattis 26.12.2026: auf dem iPad gibt es kein Esc): fester Knopf rechts neben dem Wappen, öffnet das Pausemenü.
const PAUSE := Rect2(790, 12, 50, 46)
var pause_hover := false
const NACHBAR := Vector2(92, 46)
## Plätze der Bauleiste: Bauen (öffnet das Bau-Panel), Insulaner, Wächter, Sammelbanner, Handel und Schmuck.
var slots: Array = []
## Bau-Panel über der Leiste: links je Art ein Reiter mit ihrem Zeichen (zivil; Arbeit; Militär; Befestigung mit Mauern,
## Toren und Türmen; Wahrzeichen und Zier), rechts das Raster der gewählten Art, je Platz Bild und Preis der Gebäude aus
## dorf.json (build_menu). Festes Raster (BM_COLS × BM_ROWS je Art), öffnet und schließt, verschiebt nichts.
const BM_KINDS: Array = ["zivil", "arbeit", "militaer", "befestigung", "wahrzeichen"]
## 6 Spalten (Kern 6, Steuerung: Mattis „eigene Welt beim Bauen rechts sichtbar“): Die größte Art hat 18 Gebäude.
const BM_COLS := 6
const BM_ROWS := 3
## Plätze je Art: Ein Platz im Bau-Panel ist Art * BM_PAGE + Platz im Raster.
const BM_PAGE := BM_COLS * BM_ROWS
## Höhe 88 (vorher 74): Platz für zwei Preiszeilen unter dem Bild. Breite 68: zwei zweistellige Preise innerhalb der
## inneren Rahmenlinie.
const BM_SLOT := Vector2(68, 88)
const BM_HEAD := 52.0
const BM_TAB_GAP := 3.0
const BM_INFO := 46.0
var menu: Array = []
var bm_open := false
## Reiter (Art), dessen Gebäude das Raster gerade zeigt. Folgt der Wahl und dem Zeiger.
var bm_tab := 0
## Mit Tasten gewählter Platz (Art * BM_PAGE + Platz; -1 = keiner) und der unter dem Mauszeiger.
var bm_sel := -1:
	set(v):
		bm_sel = v
		_follow_tab(v)
## Maus über den freien Insulanern der Kopfleiste.
var idle_hover := false
var bm_hover := -1:
	set(v):
		bm_hover = v
		_follow_tab(v)
## Reiter unter dem Mauszeiger (-1 = keiner).
var bm_tab_hover := -1
var _deny_bm := -1
## Erklärung im Bau-Panel: Maus beim Überfahren, Controller auf der Wahl, Finger bei langem Drücken – jeweils erst
## nach kurzer Ruhe. Gezeigt wird sie nur in der Infozeile oben im Panel (Name, Zweck, Wirkung); einen schwebenden
## Tooltip gibt es nicht mehr (Mattis 26.12.2026: er verdeckte die Beschreibung). bm_tip ist der Platz, der gerade
## erklärt wird (-1 = keiner);
## bm_press der Platz, auf dem ein Finger liegt (Bauen erst beim Heben, nach langem Drücken gar nicht).
const BM_TIP_DELAY := 0.45
const BM_TIP_LONG := 0.5
var bm_tip := -1
var bm_press := -1
var _tip_at := -1
var _tip_t := 0.0
## Profil des gewählten eigenen Gebäudes (links über der Leiste): Wappen, Name, Stufe, Zustand; darunter feste
## Knöpfe Ausbauen, Einsatz (Kaserne: Wächter ausbilden; mit Arbeitsplätzen: Insulaner schicken), Abreißen, und
## oben rechts Schließen. Ein Knopf, der hier nichts tut, bleibt grau an seinem Platz.
const PROF_SIZE := Vector2(340, 250)
## Breiteste Auswahlkarte (unten links fest verankert, bis kurz vor die Bauleiste).
const PROF_W_MAX := 420.0
## Bildnis des gewählten Gebäudes (oder der Figuren) oben links in der Karte.
const PROF_PORTRAIT := Vector2(92, 92)
## Höhe 70: Bild und bis zu zwei Preiszeilen, beides innerhalb der Rahmenlinie.
const PROF_BTN := Vector2(84, 70)
const PROF_CLOSE := 3
## Nummer des gewählten Gebäudes (-1 = keins), mit Tasten gewählter Knopf und der unter der Maus.
var sel := -1
var prof_sel := -1
var prof_hover := -1
## Abreißen braucht zwei Drücke: Der erste macht den Knopf scharf (rot).
var prof_armed := false
## Truppenart, die die Kaserne gerade ausbildet (Knopf 0 im Profil der Kaserne wechselt sie).
var troop := "wache"
var _deny_prof := -1
## Gewählte Einheiten (Nummern der Insulaner, Wächter, Anführer); das Profil zeigt dann ihre Zahl.
var units: Array = []
## Auswahlrahmen, der gerade gezogen wird (leer: keiner), und ob der Fingerknopf „Rahmen“ scharf ist.
var box := Rect2()
var lasso := false
## Schmucktafel über der Leiste: links je Gruppe ein Reiter (dorf.json „decor_tabs“: Wege und Platten, Zäune und
## Mauern, Garten und Hof, Markt und Licht, Fest und Prunk), rechts ein festes Raster 9 × 4 der Gruppe ("" = leer),
## zuletzt in jeder Gruppe der Abriss. palette hält alle Seiten hintereinander (Seite k ab k * PAL_PAGE). Sie passt
## auch in 1152 × 648 zwischen Vorrat und Fingerknöpfe.
## 7 Spalten (Kern 6): Die größte Gruppe hat 24 Teile, dazu der Abriss.
const PAL_COLS := 7
const PAL_ROWS := 4
const PAL_PAGE := PAL_COLS * PAL_ROWS
const PAL_SLOT := Vector2(62, 62)
const PAL_GAP := 6.0
const PAL_PAD := 10.0
const PAL_HEAD := 52.0
## Bild des Reiters: ein typisches Teil der Gruppe.
const PAL_TAB_ICON := {"wege": "platte_kopfstein", "zaun": "holzzaun", "garten": "blumenbeet", "markt": "marktstand",
	"fest": "wimpelkette"}
var palette: Array = []
## Gruppen der Reiter in ihrer Reihenfolge und die gerade offene.
var pal_tabs: Array = []
var pal_tab := 0
var pal_tab_hover := -1
var pal_open := false
## Mit Tasten gewählter Platz der Schmucktafel (-1 = keiner) und der unter dem Mauszeiger; der Reiter folgt ihnen.
var pal_sel := -1:
	set(v):
		pal_sel = v
		_follow_pal(v)
var pal_hover := -1:
	set(v):
		pal_hover = v
		_follow_pal(v)
## Siegertafel: Platz des Siegers (-1: keine Tafel), Wahl (0 Weiterbauen, 1 Hauptmenü), Zeiger darüber.
var won := -1
var won_sel := -1
var won_hover := -1
## Namen der Plätze (leer: Computer), für die Siegertafel.
var names: Array = []
const WON_SIZE := Vector2(560, 330)
const WON_BTN := Vector2(220, 60)
const WON_TEXT: Array = ["Weiterbauen", "Hauptmenü"]
var _deny_pal := -1
## Bilder der Schmuckteile (aus ihren Modellen gerendert; ohne Fenster bleiben sie leer).
var _thumbs := {}
## Handelstafel (Platz „Handel“): oben die Angebote der Nachbarn (rechts das eigene), darunter „ich gebe“ und
## „ich will“ je eine Reihe der fünf Münzen. Fest über der Leiste wie die Schmucktafel, ohne Worte.
const TR_COLS := 5
const TR_ROWS := 3
var tr_open := false
## Gewählter Platz (Zeile * TR_COLS + Spalte; -1 = keiner), Platz unter der Maus und die gewählte Gabe (-1 = noch keine).
var tr_sel := -1
var tr_hover := -1
var tr_give := -1
var _deny_tr := -1

var game: DGame
var me := 0
var device_kind := "keyboard"
## Art des Controllers (Xbox, PlayStation, Switch …): Die Tasten heißen wie auf dem Gerät in der Hand.
var pad_kind := "keyboard"
## Bauleiste mit Tasten bedient: gewählter Platz (-1 = Leiste ruht).
var bar_sel := -1
## Platz unter dem Mauszeiger.
var bar_hover := -1
## Gerade gesetztes Gebäude ("" = keins) und ob es am Zeiger stehen kann.
var ghost := ""
var ghost_ok := true
## Feld-Bonus des Bauteils an seiner Stelle in Prozent (0 = keiner; DGame.field_bonus_pct): grün über dem Bauteil und in
## der Plakette.
var ghost_bonus := 0
## Wo der Grundriss des Bauteils im Bild liegt (DScreen._anchor_ghost); Häkchen und ✕ schweben darunter.
var ghost_box := Rect2()
## Ziel unter dem Zeiger und sein Ort im Bild.
var hover := {}
var hover_px := Vector2.ZERO
## Fadenkreuz in der Bildmitte (Controller, Tastatur) statt Mauszeiger.
var reticle := false
## Finger bedient das Spiel (InputRouter.touch_mode): statt der Tastenhinweise feste Knöpfe rechts über der Leiste.
var finger := false
## Zuletzt mit der Maus gezeigt (Hinweise nennen dann die Maustasten).
var mouse := false
## Fingerknöpfe von rechts: Zurück, Grundriss drehen, Insulaner abrufen. Jeder hat seinen festen Platz und
## erscheint nur, wenn er gerade etwas tut.
const FINGER_CMDS: Array[StringName] = [&"back", &"rb", &"x", &"accept", &"lasso"]
const FINGER_BTN := Vector2(64, 56)
## Geteilter Bildschirm: Diese Hälfte wartet auf ihr Gerät (eine Taste eines weiteren Controllers tritt bei).
var waiting := false
var paused := false
var _flash: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _deny := 0.0
var _deny_slot := -1
var _shown: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layers()
	slots = ["bauen"]
	var rows: Dictionary = game.cfg.get("build_menu", {})
	for kind in BM_KINDS:
		var row: Array = []
		for type in rows.get(kind, game.cfg.get("build_order", []) if kind == "zivil" else []):
			if game.cfg.buildings.has(str(type)) and str(type) != "dorfplatz" and row.size() < BM_PAGE:
				row.append(str(type))
		menu.append(row)
	slots.append("insulaner")
	slots.append("waechter")
	slots.append("banner")
	slots.append("handel")
	slots.append("schmuck")
	var groups: Dictionary = game.cfg.get("decor_tabs", {})
	if groups.is_empty():
		groups = {"alle": game.cfg.get("decor_order", [])}
	for k in groups:
		var page: Array = []
		for t in groups[k]:
			if game.cfg.get("decor", {}).has(str(t)) and page.size() < PAL_PAGE - 1:
				page.append(str(t))
		while page.size() < PAL_PAGE - 1:
			page.append("")
		page.append("abriss")
		pal_tabs.append(str(k))
		palette.append_array(page)
	_shown = (game.players[me].res as Array).duplicate()
	if DisplayServer.get_name() != "headless":
		_build_thumbs()


## Namen für Schmuck, den es auch als Gebäude gibt (Mattis 26.12.2026: Mauer und Zier-Mäuerchen sahen gleich aus):
## In der Schmucktafel heißt er anders als im Bau-Panel.
const DECOR_LABEL := {"steinmauer": "Mäuerchen", "brunnen": "Zierbrunnen"}


## Name eines Teils: aus der Schmucktafel (pal) als Schmuck, sonst als Gebäude.
func shown_name(type: String, pal: bool) -> String:
	if pal:
		return tr(str(DECOR_LABEL.get(type, Dekor.name_von(type))))
	return tr(Gebaeude.name_von(type)) if Gebaeude.ARTEN.has(type) else type


## Schlüssel des Bilds: Schmuck und Gebäude gleichen Namens haben je ihr eigenes Bild.
static func thumb_key(type: String, pal: bool) -> String:
	return ("d:" if pal else "b:") + type


## Fertiges Bild eines Gebäudes aus der Bauleiste (null, solange es noch nicht gerendert ist).
func thumb(type: String) -> Texture2D:
	return _thumbs.get(thumb_key(type, false))


## Welche Bilder es gibt: je Schmuckteil der Tafel (als Schmuck gezeichnet) und je Gebäude des Bau-Panels.
func thumb_list() -> Array:
	var out: Array = []
	for t in palette:
		if not str(t) in ["", "abriss"]:
			out.append({"type": str(t), "key": thumb_key(str(t), true), "house": false})
	for row in menu:
		for t in row:
			if not str(t) in ["", "abriss"]:
				out.append({"type": str(t), "key": thumb_key(str(t), false), "house": game.cfg.buildings.has(str(t))})
	return out


## Bilder je Frame: Alle (über hundert) auf einmal sprengten den Sampler-Speicher des Grafiktreibers (D3D12:
## „not enough room in the SAMPLERS descriptors heap“, Kern 6). Gerendert wird THUMB_BATCH je Frame; danach wird jedes
## Bild eine feste Textur und seine kleine Welt verschwindet (spart Speicher, auch auf dem iPad).
const THUMB_BATCH := 12
var _thumb_todo: Array = []
var _thumb_vps: Array = []


## Alle Bilder fertig (ohne Fenster: nie, dort gibt es keine).
func thumbs_ready() -> bool:
	return _thumb_todo.is_empty() and _thumb_vps.is_empty()


## Rendert je Schmuckteil und Gebäude einmal ein kleines Bild seines Modells (eigene kleine Welt je Bild), in Paketen.
func _build_thumbs() -> void:
	_thumb_todo = thumb_list()
	_thumb_batch()


func _thumb_batch() -> void:
	if _thumb_todo.is_empty():
		return
	var batch: Array = _thumb_todo.slice(0, THUMB_BATCH)
	_thumb_todo = _thumb_todo.slice(THUMB_BATCH)
	_render_thumbs(batch)
	RenderingServer.frame_post_draw.connect(_bake_thumbs, CONNECT_ONE_SHOT)


## Nach dem Zeichnen: Bilder der fertigen Welten übernehmen, die Welten freigeben, das nächste Paket.
func _bake_thumbs() -> void:
	if not is_inside_tree():
		return
	for e in _thumb_vps:
		var vp: SubViewport = e[1]
		var img := vp.get_texture().get_image()
		if img != null and not img.is_empty():
			_thumbs[e[0]] = ImageTexture.create_from_image(img)
		vp.queue_free()
	_thumb_vps.clear()
	_thumb_batch()


func _render_thumbs(entries: Array) -> void:
	var col := Color(str((KtArt.PEOPLE.get(str(game.players[me].people), {}) as Dictionary).get("color", "#b9a27c")))
	for entry in entries:
		var type: String = entry.type
		var house: bool = entry.house
		var key: String = entry.key
		if _thumbs.has(key):
			continue
		var typ := str(type) + "_gerade" if Dekor.WEG_ARTEN.has(str(type)) else str(type)
		var mesh: Mesh = DWorld.building_mesh(typ, col) if house else Dekor.dekor_mesh(typ, col)
		if mesh == null:
			continue
		var box := mesh.get_aabb()
		var vp := SubViewport.new()
		vp.size = Vector2i(112, 112)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(vp)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Gebaeude.material() if house else Dekor.material()
		vp.add_child(mi)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-48, -35, 0)
		sun.light_energy = 1.15
		sun.light_color = Color("#fff1d6")
		vp.add_child(sun)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0, 0, 0, 0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#d9cdb8")
		env.ambient_light_energy = 0.75
		cam.environment = env
		var mid := box.get_center()
		var flat := box.size.y < 0.4
		var from := Vector3(0.9, 1.5, 1.2) if flat else Vector3(1.0, 0.7, 1.25)
		if house:
			# Häuser von schräg oben, wie im Spiel: Dach und Vorderseite.
			from = Vector3(1.0, 0.85, 1.2)
		if not house and game.decor_len(str(type)) > 0.0:
			# Abschnitte von vorn, leicht schräg: So füllen Zaun und Mauer das Bild.
			from = Vector3(0.45, 0.5, 1.0)
		cam.size = maxf(maxf(box.size.x, box.size.z) * (1.05 if flat else 1.0), box.size.y * 1.15) + 0.3
		vp.add_child(cam)
		cam.look_at_from_position(mid + from.normalized() * 30.0, mid, Vector3.UP)
		_thumb_vps.append([key, vp])


func _process(delta: float) -> void:
	var res: Array = game.players[me].res
	for r in Res.COUNT:
		if int(res[r]) != int(_shown[r]):
			_shown[r] = int(res[r])
			_flash[r] = 1.0
		_flash[r] = maxf(0.0, float(_flash[r]) - delta * 2.5)
	_deny = maxf(0.0, _deny - delta * 2.0)
	var want := -1
	if bm_open and ghost == "":
		if bm_press >= 0:
			want = bm_press
		elif not finger:
			want = bm_hover if bm_hover >= 0 else bm_sel
	if want != _tip_at:
		_tip_at = want
		_tip_t = 0.0
	else:
		_tip_t += delta
	bm_tip = _tip_at if _tip_at >= 0 and bm_kind(_tip_at) != "" and _tip_t >= (BM_TIP_LONG if bm_press >= 0 else BM_TIP_DELAY) else -1
	_maybe_redraw()


func bar_rect(i: int) -> Rect2:
	var width := slots.size() * SLOT.x + (slots.size() - 1) * SLOT_GAP
	return Rect2(Vector2((size.x - width) * 0.5 + i * (SLOT.x + SLOT_GAP), size.y - SLOT.y - 14.0), SLOT)


## Platz der Bauleiste unter einem Bildpunkt (-1 = keiner).
func hit(pos: Vector2) -> int:
	for i in slots.size():
		if bar_rect(i).has_point(pos):
			return i
	return -1


## --- Minikarte ---------------------------------------------------------------
## Oben rechts unter den Nachbarn: die Lichtung von oben (nur Erkundetes in Farbe), eigene und gesehene Häuser,
## Räuberlager, ein Ring für den Blick. Antippen oder Klicken fährt die Kamera dorthin.
const MAP := 150.0
const MAP_N := 72
## Blickpunkt der Kamera (setzt der Bildschirm jedes Bild).
var map_view := Vector2.ZERO
var _map_tex: ImageTexture
var _map_base: PackedColorArray
var _map_rev := -1
## Nie Gesehenes: der beige Nebel wie in der Welt.
const MAP_FOG := Color("#cbbd9c")
## Namen der Landschaften (Feld-Bonus).
const BIOME_NAMES := {"korn": "Kornaue", "heide": "Heide", "fels": "Felsland", "lehm": "Lehmhügel", "wald": "Wald", "wiese": "Wiese"}
const MAP_COLORS := {"wald": Color("#6f8f4e"), "fels": Color("#b9b6ae"), "lehm": Color("#c58a70"), "korn": Color("#e3c87a"),
	"heide": Color("#a9b878"), "wiese": Color("#a9c46a")}


func map_rect() -> Rect2:
	return Rect2(Vector2(size.x - 14.0 - MAP, 12.0), Vector2(MAP, MAP))


## Halbe Seitenlänge der gezeigten Fläche (Meter): die Lichtung mit etwas Rand.
func map_span() -> float:
	return game.play_r * 1.08


## Bildpunkt auf der Minikarte -> Welt; Punkte neben der Karte zählen als ihr Rand.
func map_to_world(pos: Vector2) -> Vector2:
	var r := map_rect()
	if r.size.x <= 0.0 or r.size.y <= 0.0 or not pos.is_finite():
		return Vector2.ZERO
	var t := ((pos - r.position) / r.size).clamp(Vector2.ZERO, Vector2.ONE)
	return Vector2(lerpf(-map_span(), map_span(), t.x), lerpf(-map_span(), map_span(), t.y))


func world_to_map(at: Vector2) -> Vector2:
	var r := map_rect()
	return r.position + (at / map_span() * 0.5 + Vector2(0.5, 0.5)) * r.size


func _map_refresh() -> void:
	var s := map_span()
	if _map_base.is_empty():
		_map_base.resize(MAP_N * MAP_N)
		for j in MAP_N:
			for i in MAP_N:
				var x := lerpf(-s, s, (i + 0.5) / MAP_N)
				var z := lerpf(-s, s, (j + 0.5) / MAP_N)
				var col: Color = MAP_COLORS.get(game.biome_at(x, z), MAP_COLORS.wald)
				if game.in_pond(x, z, 0.0):
					col = Color("#8fb6c9")
				elif Vector2(x, z).length() > game.play_r:
					col = Color("#4f6b3c")
				_map_base[j * MAP_N + i] = col
	var rev := int(game.seen_rev[me]) if me >= 0 and me < game.seen_rev.size() else 0
	if rev == _map_rev and _map_tex != null:
		return
	_map_rev = rev
	var img := Image.create(MAP_N, MAP_N, false, Image.FORMAT_RGBA8)
	for j in MAP_N:
		for i in MAP_N:
			var x := lerpf(-s, s, (i + 0.5) / MAP_N)
			var z := lerpf(-s, s, (j + 0.5) / MAP_N)
			var col: Color = _map_base[j * MAP_N + i]
			img.set_pixel(i, j, col if game.explored(me, x, z) else MAP_FOG.lerp(col, 0.15))
	if _map_tex == null:
		_map_tex = ImageTexture.create_from_image(img)
	else:
		_map_tex.update(img)


## Wo zuletzt gekämpft wurde (Welt) und wie lange der Alarm noch steht; leer = kein Alarm.
var alarm := {}


func alarm_on() -> bool:
	return not alarm.is_empty() and float(alarm.t) > 0.0


func alarm_ping(at: Vector2) -> void:
	alarm = {"at": at, "t": ALARM_SHOW}


func _alarm() -> void:
	if not alarm_on():
		return
	var r := ALARM
	_box("tafel", r, "focus" if alarm_hover else "")
	# Siegel mit Ausrufezeichen, wie am scharfen Abriss: pocht, solange der Alarm frisch ist.
	var c := r.position + Vector2(29, r.size.y * 0.5)
	var beat := 1.0 + 0.08 * sin(float(alarm.t) * 9.0)
	_cv.draw_circle(c, 13.0 * beat, UITheme.GOLD, true, -1.0, true)
	_cv.draw_circle(c, 11.0 * beat, UITheme.LACQUER, true, -1.0, true)
	_txt(UITheme.font_bold(), c + Vector2(-4, 7), "!", 20, UITheme.PARCHMENT)
	_txt(UITheme.font_bold(), r.position + Vector2(52, 29), tr("Räuber greifen an!"), 17, UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 72.0)


var alarm_hover := false


func _minimap() -> void:
	var r := map_rect()
	_map_refresh()
	_box("tafel", r.grow(5.0))
	_cv.draw_texture_rect(_map_tex, r, false)
	for b in game.buildings:
		var at := Vector2(float(b.x), float(b.z))
		if int(b.p) != me and not game.explored(me, at.x, at.y):
			continue
		var col: Color = UITheme.GOLD_LIGHT if int(b.p) == me else UITheme.LACQUER_LINE
		var d := 5.0 if str(b.type) == "dorfplatz" else 3.0
		_cv.draw_rect(Rect2(world_to_map(at) - Vector2(d, d) * 0.5, Vector2(d, d)), col)
	for cp in game.camps:
		if bool(cp.get("gone", false)) or not game.explored(me, float(cp.x), float(cp.z)):
			continue
		_cv.draw_circle(world_to_map(Vector2(cp.x, cp.z)), 3.5, Color("#7a2a22"))
	# Der Blickring und der pochende Alarm liegen auf der Ebene _top (sie ändern sich jedes Bild).


## Wo gekämpft wird: ein pochender roter Ring auf der Karte (Ebene _top).
func _alarm_ring() -> void:
	var r := map_rect()
	if alarm_on():
		var a := world_to_map(alarm.at)
		if r.grow(-2.0).has_point(a):
			var pulse := 6.0 + 3.0 * absf(sin(float(alarm.t) * 4.0))
			_cv.draw_circle(a, pulse, UITheme.LACQUER, false, 2.4, true)
			_cv.draw_circle(a, 2.6, UITheme.LACQUER, true, -1.0, true)


## Liegt der Punkt auf einer Tafel der Oberfläche? (Dann gilt ein Klick nicht der Welt.)
func covers(pos: Vector2) -> bool:
	return map_rect().grow(5.0).has_point(pos) or hit(pos) >= 0 or finger_hit(pos) >= 0 or STOCK.has_point(pos) or FOLK.has_point(pos) or WEHR.has_point(pos) or WAPPEN.has_point(pos) or PAUSE.has_point(pos) or (pal_open and pal_panel().has_point(pos)) \
		or (bm_open and bm_panel().has_point(pos)) or ((not selected().is_empty() or not units.is_empty() or not picked().is_empty()) and prof_panel().has_point(pos)) \
		or (tr_open and tr_panel().has_point(pos)) or (won >= 0 and won_panel().has_point(pos)) or (alarm_on() and ALARM.has_point(pos))


func won_panel() -> Rect2:
	return Rect2((size - WON_SIZE) * 0.5, WON_SIZE)


func won_rect(i: int) -> Rect2:
	var p := won_panel()
	var gap := 24.0
	var x0 := p.position.x + (p.size.x - WON_BTN.x * 2.0 - gap) * 0.5
	return Rect2(Vector2(x0 + i * (WON_BTN.x + gap), p.end.y - 28.0 - WON_BTN.y), WON_BTN)


func won_hit(pos: Vector2) -> int:
	if won < 0:
		return -1
	for i in 2:
		if won_rect(i).has_point(pos):
			return i
	return -1


## Siegertafel: großes Wappen des Siegers, darunter sein Name (Computer ohne Namen), zwei feste Knöpfe.
func _won_panel() -> void:
	_cv.draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.02, 0.35))
	var p := won_panel()
	_box("tafel", p)
	var id := str(game.players[won].people)
	var c := Vector2(p.get_center().x, p.position.y + 100.0)
	KtArt.draw(_cv, KtArt.shield(id, 110.0), Rect2(c - Vector2(55, 55), Vector2(110, 110)))
	# Lorbeer: zwei Bögen aus Blättern um das Wappen.
	for side in [-1.0, 1.0]:
		for k in 6:
			var a: float = PI * 0.5 + side * (0.55 + k * 0.32)
			var at := c + Vector2(cos(a), sin(a)) * 74.0
			_cv.draw_circle(at, 7.0 - k * 0.5, UITheme.GOLD_LIGHT, true, -1.0, true)
	var fb := UITheme.font_bold()
	var name := str(names[won]) if won < names.size() else ""
	if name != "":
		_txt(fb, Vector2(p.position.x, p.position.y + 208.0), tr("%s gewinnt") % name, 30,
			Color(str(KtArt.PEOPLE_LIGHT.get(id, "#ecd08f"))), HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	for i in 2:
		var r := won_rect(i)
		_box("neutral", r, "focus" if i == won_sel or i == won_hover else "")
		_txt(fb, r.position + Vector2(0, r.size.y * 0.5 + 8.0), tr(WON_TEXT[i]), 20, UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func finger_rect(i: int) -> Rect2:
	if ghost != "" and FINGER_CMDS[i] in GHOST_ROW:
		return _ghost_row(GHOST_ROW.find(FINGER_CMDS[i]))
	if FINGER_CMDS[i] == &"accept":
		# Häkchen: fest über dem Zurück-Knopf am rechten Rand (eine Reihe höher, damit die Bildhälfte reicht).
		return Rect2(finger_rect(0).position - Vector2(0, FINGER_BTN.y + 10.0), FINGER_BTN)
	if FINGER_CMDS[i] == &"lasso":
		# Rahmen: über dem Drehknopf (beide nie zugleich: Drehen nur mit Bauteil, Rahmen nur ohne).
		return Rect2(finger_rect(1).position - Vector2(0, FINGER_BTN.y + 10.0), FINGER_BTN)
	return Rect2(Vector2(size.x - 20.0 - (i + 1) * FINGER_BTN.x - i * 10.0, size.y - SLOT.y - 14.0 - 12.0 - FINGER_BTN.y), FINGER_BTN)


## Mit Bauteil in der Hand: ✕, Drehen und Häkchen in einer Reihe unter dem Bauteil (über ihm, wenn unten kein Platz ist),
## immer ganz im Bild und über der Leiste. Sie folgen dem Bauteil, auch wenn die Kamera fährt.
const GHOST_ROW: Array[StringName] = [&"back", &"rb", &"accept"]
const GHOST_GAP := 14.0


func _ghost_row(k: int) -> Rect2:
	var w := GHOST_ROW.size() * FINGER_BTN.x + (GHOST_ROW.size() - 1) * 10.0
	var low := size.y - SLOT.y - 26.0 - FINGER_BTN.y
	var y := ghost_box.end.y + GHOST_GAP
	if y > low:
		y = ghost_box.position.y - GHOST_GAP - FINGER_BTN.y
	y = clampf(y, 66.0, low)
	var x := clampf(ghost_box.get_center().x - w * 0.5, 14.0, size.x - 14.0 - w)
	return Rect2(Vector2(x + k * (FINGER_BTN.x + 10.0), y), FINGER_BTN)


func finger_shown(i: int) -> bool:
	if not finger or paused:
		return false
	match FINGER_CMDS[i]:
		&"back":
			return ghost != "" or bar_sel >= 0 or pal_open or tr_open or bm_open or not selected().is_empty() or not picked().is_empty() or not units.is_empty() or lasso
		&"rb":
			return ghost != "" and ghost != "abriss"
		&"x":
			return ghost == "" and not hover.is_empty() and not pal_open and not tr_open and not bm_open \
				and game.slots_at(str(hover.tk), int(hover.t)) > 0
		&"accept":
			# Bestätigen: nur mit Bauteil in der Hand; das Loslassen des Fingers platziert nie.
			return ghost != ""
		&"lasso":
			return ghost == "" and not pal_open and not tr_open and not bm_open and won < 0
	return false


func finger_hit(pos: Vector2) -> int:
	for i in FINGER_CMDS.size():
		if finger_shown(i) and finger_rect(i).has_point(pos):
			return i
	return -1


func _finger_buttons() -> void:
	for i in FINGER_CMDS.size():
		if not finger_shown(i):
			continue
		var r := finger_rect(i)
		_box("slot", r)
		var c := r.get_center()
		var col := UITheme.GOLD_LIGHT
		match FINGER_CMDS[i]:
			&"back":
				if ghost != "":
					# Abbrechen (X): verwirft das Bauteil in der Hand.
					var no := Color(0.86, 0.45, 0.4)
					_line([c + Vector2(-10, -10), c + Vector2(10, 10)], no, 4.0)
					_line([c + Vector2(10, -10), c + Vector2(-10, 10)], no, 4.0)
				else:
					_line([c + Vector2(12, 0), c + Vector2(-12, 0)], col, 3.5)
					_line([c + Vector2(-3, -9), c + Vector2(-12, 0), c + Vector2(-3, 9)], col, 3.5)
			&"accept":
				# Häkchen: grün bei gültigem Platz, sonst gedämpft (gesperrt).
				var ok := Color(0.5, 0.82, 0.5) if ghost_ok else Color(0.5, 0.5, 0.46, 0.55)
				_line([c + Vector2(-11, 1), c + Vector2(-3, 9), c + Vector2(12, -9)], ok, 4.5)
			&"rb":
				var pts: Array = []
				for k in 10:
					pts.append(c + Vector2.from_angle(-PI * 0.9 + k * PI * 1.4 / 9.0) * 12.0)
				_line(pts, col, 3.0)
				var tip: Vector2 = pts[-1]
				_line([tip + Vector2(-8, -2), tip, tip + Vector2(-1, -9)], col, 3.0)
			&"x":
				_person(c + Vector2(-6, 6), 28.0, col)
				_line([c + Vector2(12, 12), c + Vector2(12, -12)], col, 3.0)
				_line([c + Vector2(6, -6), c + Vector2(12, -12), c + Vector2(18, -6)], col, 3.0)
			&"lasso":
				# Gestrichelter Rahmen um zwei Figuren; scharf: hell hinterlegt.
				if lasso:
					_box("slot", r, "selected")
				for k in 4:
					var a := c + Vector2(-16, -14) + Vector2(k * 9, 0)
					_line([a, a + Vector2(5, 0)], col, 2.0)
					_line([a + Vector2(0, 28), a + Vector2(5, 28)], col, 2.0)
				for k in 3:
					var a2 := c + Vector2(-16, -14) + Vector2(0, k * 10)
					_line([a2, a2 + Vector2(0, 5)], col, 2.0)
					_line([a2 + Vector2(32, 0), a2 + Vector2(32, 5)], col, 2.0)
				_person(c + Vector2(-5, 3), 16.0, col)
				_person(c + Vector2(6, 3), 16.0, col)


## Linker Rand von Bau-Panel und Schmucktafel (Kern 6: links verankert, rechts bleibt die eigene Welt frei, dort
## setzt man das Teil).
const PANEL_LEFT := 14.0


## Fläche der ganzen Schmucktafel (fest über der Bauleiste, links).
func pal_panel() -> Rect2:
	var inner := Vector2(PAL_HEAD + PAL_COLS * PAL_SLOT.x + (PAL_COLS - 1) * PAL_GAP, PAL_ROWS * PAL_SLOT.y + (PAL_ROWS - 1) * PAL_GAP)
	var full := inner + Vector2(PAL_PAD, PAL_PAD) * 2.0
	return Rect2(Vector2(PANEL_LEFT, size.y - SLOT.y - 14.0 - 10.0 - full.y), full)


## Fläche eines Platzes; die Seite (i / PAL_PAGE) zählt nicht: Jeder Reiter nutzt dieselben Plätze.
func pal_rect(i: int) -> Rect2:
	var at := pal_panel().position + Vector2(PAL_PAD + PAL_HEAD, PAL_PAD)
	var k := posmod(i, PAL_PAGE)
	return Rect2(at + Vector2((k % PAL_COLS) * (PAL_SLOT.x + PAL_GAP), (k / PAL_COLS) * (PAL_SLOT.y + PAL_GAP)), PAL_SLOT)


## Reiter einer Gruppe links neben dem Raster (untereinander, zusammen so hoch wie das Raster).
func pal_head(row: int) -> Rect2:
	var top := pal_rect(0).position.y
	var n := maxi(1, pal_tabs.size())
	var h := (PAL_ROWS * PAL_SLOT.y + (PAL_ROWS - 1) * PAL_GAP - (n - 1) * BM_TAB_GAP) / n
	return Rect2(Vector2(pal_panel().position.x + PAL_PAD, top + row * (h + BM_TAB_GAP)), Vector2(PAL_HEAD - 6.0, h))


## Reiter unter einem Bildpunkt (-1 = keiner).
func pal_tab_hit(pos: Vector2) -> int:
	if not pal_open:
		return -1
	for row in pal_tabs.size():
		if pal_head(row).has_point(pos):
			return row
	return -1


## Reiter wechseln (Maus, Finger); eine Wahl mit Tasten springt auf den ersten Platz der Gruppe.
func pal_show_tab(row: int) -> void:
	if row < 0 or row >= pal_tabs.size():
		return
	pal_tab = row
	if pal_sel >= 0 and pal_sel / PAL_PAGE != row:
		pal_sel = row * PAL_PAGE


func _follow_pal(i: int) -> void:
	if i >= 0 and i / PAL_PAGE < pal_tabs.size():
		pal_tab = i / PAL_PAGE


## Platz der Schmucktafel unter einem Bildpunkt (-1 = keiner, auch wenn sie zu ist oder der Platz leer).
func pal_hit(pos: Vector2) -> int:
	if not pal_open:
		return -1
	for k in PAL_PAGE:
		var i := pal_tab * PAL_PAGE + k
		if i < palette.size() and str(palette[i]) != "" and pal_rect(i).has_point(pos):
			return i
	return -1


## Fläche des Bau-Panels (fest über der Bauleiste, mittig; Größe hängt nie vom Inhalt ab).
func bm_panel() -> Rect2:
	var inner := Vector2(BM_HEAD + BM_COLS * BM_SLOT.x + (BM_COLS - 1) * PAL_GAP, BM_ROWS * BM_SLOT.y + (BM_ROWS - 1) * PAL_GAP)
	var full := inner + Vector2(PAL_PAD, PAL_PAD) * 2.0 + Vector2(0, BM_INFO)
	return Rect2(Vector2(PANEL_LEFT, size.y - SLOT.y - 14.0 - 10.0 - full.y), full)


## Knopf des Chats (nur online, d_chat.gd): fest neben der Pause; ist das Bild dafür zu schmal, links unter der Minikarte.
func chat_button() -> Rect2:
	var r := Rect2(PAUSE.end.x + 8.0, PAUSE.position.y, 50.0, 46.0)
	if r.end.x > map_rect().position.x - 9.0:
		r.position = Vector2(map_rect().position.x, neighbour_rect(0).position.y)
	return r


## Freie Fläche für die Chatzeilen: links unter dem Alarm bis über eine offene Tafel; ist dort zu wenig Platz (kleines Bild),
## rechts neben ihr.
const CHAT_POS := Vector2(14, 122)
const CHAT_W := 380.0
const CHAT_MIN_H := 82.0


func chat_area() -> Rect2:
	var bottom := size.y - SLOT.y - 24.0
	var panel := Rect2()
	if bm_open:
		panel = bm_panel()
	elif pal_open:
		panel = pal_panel()
	elif tr_open:
		panel = tr_panel()
	if not selected().is_empty() or not units.is_empty() or not picked().is_empty():
		panel = prof_panel() if panel.size == Vector2.ZERO else panel.merge(prof_panel())
	if panel.size == Vector2.ZERO:
		return Rect2(CHAT_POS, Vector2(CHAT_W, bottom - CHAT_POS.y))
	if panel.position.y - 8.0 - CHAT_POS.y >= CHAT_MIN_H:
		return Rect2(CHAT_POS, Vector2(CHAT_W, panel.position.y - 8.0 - CHAT_POS.y))
	var x := panel.end.x + 10.0
	# Unten rechts stehen die Tastenhinweise.
	return Rect2(x, CHAT_POS.y, clampf(map_rect().position.x - 15.0 - x, 200.0, CHAT_W), bottom - 40.0 - CHAT_POS.y)


## Feste Infozeile oben im Bau-Panel: Name und Zweck des Gebäudes, auf dem Zeiger, Wahl oder Finger liegen. Sie wächst
## nach oben an, die Plätze bleiben, wo sie waren.
func bm_info_rect() -> Rect2:
	var p := bm_panel()
	return Rect2(p.position + Vector2(PAL_PAD, PAL_PAD * 0.6), Vector2(p.size.x - PAL_PAD * 2.0, BM_INFO - 4.0))


## Gebäude, das die Infozeile gerade erklärt ("" = keins).
func bm_info_type() -> String:
	if bm_press >= 0:
		return bm_kind(bm_press)
	if bm_hover >= 0:
		return bm_kind(bm_hover)
	return bm_kind(bm_sel)


## Zweck eines Gebäudes in einem Satz (data/dorf.json, „info“), übersetzt.
func info_of(type: String) -> String:
	var s := str((game.cfg.buildings.get(type, {}) as Dictionary).get("info", ""))
	return tr(s) if s != "" else ""


## Fläche eines Platzes im Raster; die Art (i / BM_PAGE) zählt nicht: Jeder Reiter nutzt dieselben Plätze.
func bm_rect(i: int) -> Rect2:
	var at := bm_panel().position + Vector2(PAL_PAD + BM_HEAD, PAL_PAD + BM_INFO)
	var k := posmod(i, BM_PAGE)
	return Rect2(at + Vector2((k % BM_COLS) * (BM_SLOT.x + PAL_GAP), (k / BM_COLS) * (BM_SLOT.y + PAL_GAP)), BM_SLOT)


## Reiter einer Art links neben dem Raster (untereinander, zusammen so hoch wie das Raster).
func bm_head(row: int) -> Rect2:
	var top := bm_rect(0).position.y
	var h := (BM_ROWS * BM_SLOT.y + (BM_ROWS - 1) * PAL_GAP - (BM_KINDS.size() - 1) * BM_TAB_GAP) / BM_KINDS.size()
	return Rect2(Vector2(bm_panel().position.x + PAL_PAD, top + row * (h + BM_TAB_GAP)), Vector2(BM_HEAD - 6.0, h))


## Art eines Platzes (Reiter); -1 für keinen.
static func bm_row(i: int) -> int:
	return -1 if i < 0 else i / BM_PAGE


## Gebäude auf diesem Platz des Bau-Panels ("" = leer).
func bm_kind(i: int) -> String:
	if i < 0:
		return ""
	var row := i / BM_PAGE
	var col := i % BM_PAGE
	if row >= menu.size() or col >= (menu[row] as Array).size():
		return ""
	return str(menu[row][col])


## Platz eines Gebäudes im Bau-Panel (-1 = steht nicht darin).
func bm_index(type: String) -> int:
	for row in menu.size():
		var col := (menu[row] as Array).find(type)
		if col >= 0:
			return row * BM_PAGE + col
	return -1


## Platz unter einem Bildpunkt – nur im Raster des offenen Reiters.
func bm_hit(pos: Vector2) -> int:
	if not bm_open or bm_tab < 0 or bm_tab >= menu.size():
		return -1
	for col in (menu[bm_tab] as Array).size():
		var i: int = bm_tab * BM_PAGE + col
		if bm_rect(i).has_point(pos):
			return i
	return -1


## Reiter unter einem Bildpunkt (-1 = keiner; leere Arten haben keinen Reiter).
func bm_tab_hit(pos: Vector2) -> int:
	if not bm_open:
		return -1
	for row in menu.size():
		if not (menu[row] as Array).is_empty() and bm_head(row).has_point(pos):
			return row
	return -1


## Reiter wechseln (Maus, Finger): Das Raster zeigt die Gebäude dieser Art; eine Wahl mit Tasten springt mit.
func bm_show_tab(row: int) -> void:
	if row < 0 or row >= menu.size() or (menu[row] as Array).is_empty():
		return
	bm_tab = row
	if bm_sel >= 0 and bm_row(bm_sel) != row:
		bm_sel = row * BM_PAGE


## Der Reiter folgt der Wahl und dem Zeiger: Ein Platz einer anderen Art schlägt deren Reiter auf.
func _follow_tab(i: int) -> void:
	if i >= 0 and i / BM_PAGE < menu.size():
		bm_tab = i / BM_PAGE


## Gesperrt: zu teuer oder (Wahrzeichen) schon gebaut. Die Wahl darf trotzdem darauf stehen.
func bm_locked(i: int) -> bool:
	var type := bm_kind(i)
	if type == "":
		return true
	return game.has_unique(me, type) or game.locked(me, type) or not Res.covers(game.players[me].res, game.cost_of(type))


## Schritt im Bau-Panel mit den Richtungstasten: waagrecht innerhalb der Reihe des Rasters, senkrecht in die nächste
## Reihe; über die letzte (erste) Reihe hinaus in den nächsten (vorigen) belegten Reiter, auf die nächstgelegene Spalte.
func bm_move(dx: int, dy: int) -> void:
	var i := bm_sel if bm_kind(bm_sel) != "" else bm_first()
	if i < 0:
		return
	var row := i / BM_PAGE
	var n := (menu[row] as Array).size()
	var line := (i % BM_PAGE) / BM_COLS
	var col := (i % BM_PAGE) % BM_COLS
	if dx != 0:
		col = posmod(col + dx, mini(BM_COLS, n - line * BM_COLS))
	elif dy != 0:
		line += dy
		if line < 0 or line * BM_COLS >= n:
			for k in menu.size():
				row = posmod(row + dy, menu.size())
				if not (menu[row] as Array).is_empty():
					break
			n = (menu[row] as Array).size()
			line = 0 if dy > 0 else (n - 1) / BM_COLS
	bm_sel = row * BM_PAGE + mini(line * BM_COLS + col, n - 1)


## Erster belegter Platz (für die Wahl mit Tasten).
func bm_first() -> int:
	for row in menu.size():
		if not (menu[row] as Array).is_empty():
			return row * BM_PAGE
	return -1


func deny_bm(i: int) -> void:
	_deny = 1.0
	_deny_prof = -1
	_deny_slot = -1
	_deny_pal = -1
	_deny_tr = -1
	_deny_bm = i


## Das gewählte Gebäude (leer: keins oder nicht mehr da).
func selected() -> Dictionary:
	if sel < 0:
		return {}
	var b := game.building(sel)
	return b if not b.is_empty() and int(b.p) == me else {}


## Die Auswahlkarte (Mattis 25.12.2026: präsenter, wie eine feste Auswahl-Leiste): unten links verankert, so breit, wie
## links der Bauleiste Platz ist. Reicht der Platz nicht (schmales Fenster), steht sie wie früher über der Leiste.
## Hängt nur an der Fenstergröße: Sie bewegt sich nie, auch nicht bei Hover oder längerem Text.
func prof_panel() -> Rect2:
	var room := bar_rect(0).position.x - 14.0 - 14.0
	if room >= PROF_SIZE.x:
		var w := minf(room, PROF_W_MAX)
		return Rect2(Vector2(14.0, size.y - 14.0 - PROF_SIZE.y), Vector2(w, PROF_SIZE.y))
	return Rect2(Vector2(14.0, size.y - SLOT.y - 14.0 - 10.0 - PROF_SIZE.y), PROF_SIZE)


func prof_portrait() -> Rect2:
	return Rect2(prof_panel().position + Vector2(12, 12), PROF_PORTRAIT)


## Rahmen des Bildnisses: Pergament-Feld mit Goldkante.
func _portrait_frame() -> Rect2:
	var r := prof_portrait()
	_cv.draw_style_box(UITheme.kt("pergfeld"), r)
	_cv.draw_rect(r.grow(-1.0), UITheme.GOLD_SHADE, false, 1.5)
	return r


## Knopf k des Profils: 0 Ausbauen, 1 Einsatz, 2 Abreißen (unten nebeneinander), 3 Schließen (oben rechts).
func prof_rect(k: int) -> Rect2:
	var p := prof_panel()
	if k == PROF_CLOSE:
		return Rect2(Vector2(p.end.x - 8.0 - 44.0, p.position.y + 8.0), Vector2(44, 44))
	return Rect2(p.position + Vector2(10.0 + k * (PROF_BTN.x + 8.0), p.size.y - 10.0 - PROF_BTN.y), PROF_BTN)


func prof_hit(pos: Vector2) -> int:
	if not units.is_empty():
		return PROF_CLOSE if prof_rect(PROF_CLOSE).has_point(pos) else -1
	if selected().is_empty() and picked().is_empty():
		return -1
	for k in 4:
		if prof_rect(k).has_point(pos):
			return k
	return -1


## Befehl hinter einem Knopf des Profils ("" = tut bei diesem Gebäude nichts).
## Welcher Turm aus diesem Mauerabschnitt wird: aus Stein ein Steinturm, sonst ein Wachturm.
func tower_of(b: Dictionary) -> String:
	return "steinturm" if str(b.type).begins_with("stein") else "wachturm"


## Welcher Turm aus einer Mauerecke wird: aus Stein der Eckturm, sonst ein Wachturm.
func corner_tower_of(wall_type: String) -> String:
	return "eckturm" if wall_type.begins_with("stein") else "wachturm"


## Welches Tor in diesen Mauerabschnitt kommt: in Stein ein Steintor, sonst ein Palisadentor.
func gate_of(b: Dictionary) -> String:
	return "steinmauertor" if str(b.type).begins_with("stein") else "palisadentor"


func prof_act(k: int) -> String:
	if not units.is_empty():
		return "close" if k == PROF_CLOSE else ""
	var b := selected()
	if b.is_empty():
		return _pick_act(k)
	match k:
		0:
			if str(b.type) == "kaserne" and bool(b.done):
				return "troop"
			if bool(b.done) and game.is_wall(str(b.type)) and not game.is_gate(b):
				return "tower"
			return "upgrade" if game.max_level(str(b.type)) > 1 else ""
		1:
			if str(b.type) == "kaserne" and bool(b.done):
				return "enlist"
			if bool(b.done) and game.is_wall(str(b.type)) and not game.is_gate(b):
				return "gate"
			return "send" if game.slots_at("b", int(b.id)) > 0 else ""
		2:
			return "raze" if bool(b.done) and str(b.type) != "dorfplatz" else ""
		PROF_CLOSE:
			return "close"
	return ""


## Ausgegraut: Der Befehl geht gerade nicht (oder es gibt keinen). Schließen geht immer.
func prof_locked(k: int) -> bool:
	var b := selected()
	match prof_act(k):
		"upgrade":
			return game.why_not(me, "upgrade", [int(b.id)]) != ""
		"gate":
			return game.why_not(me, "gate", [int(b.id), gate_of(b)]) != ""
		"tower":
			return game.why_not(me, "tower", [int(b.id), tower_of(b)]) != ""
		"enlist":
			return game.why_not(me, "enlist", enlist_args()) != ""
		"troop":
			return false
		"send":
			return game.why_not(me, "send", ["b", int(b.id)]) != ""
		"raze":
			return game.why_not(me, "raze", ["b", int(b.id)]) != ""
		"close":
			return false
		"remove", "clear", "send_n", "recall_n", "corner":
			return game.why_not(me, pick_cmd(prof_act(k))[0], pick_cmd(prof_act(k))[1]) != ""
	return true


# --- Auswahl-System (Kern 6): alles anwählbar, mit eigener Karte ---------------------------------------------
## Angewählt, was kein eigenes Gebäude ist: {"k": "d"} Schmuck (id), {"k": "w"} Wegkachel (c), {"k": "p"} Beiwerk der
## Landschaft (x, z, typ), {"k": "n"} Quelle (id = Nummer), {"k": "f"} Gebäude eines Nachbarn (id), {"k": "e"} Mauerecke
## (x, z, typ). Leer = nichts.
var pick := {}
## Namen der Tiere (Arten der Tier-Bibliothek, TierArt.arten()).
const ANIMAL_NAMES := {
	"reh": "Reh", "rehbock": "Rehbock", "hirsch": "Hirsch", "wildschwein": "Wildschwein", "fuchs": "Fuchs", "ziege": "Ziege", "kuh": "Kuh", "schwein": "Schwein",
	"esel": "Esel", "kitz": "Kitz", "frischling": "Frischling", "dachs": "Dachs", "steinbock": "Steinbock", "schaf": "Schaf", "widder": "Widder", "lamm": "Lamm",
	"heidschnucke": "Heidschnucke", "rind": "Rind", "kalb": "Kalb", "fohlen": "Fohlen", "hund": "Hund", "katze": "Katze", "pferd": "Pferd", "hausziege": "Hausziege",
	"ziegenbock": "Ziegenbock", "zicklein": "Zicklein", "ferkel": "Ferkel", "ochse": "Ochse", "pony": "Pony", "hirschkuh": "Hirschkuh", "wolf": "Wolf", "hase": "Hase",
	"feldhase": "Feldhase", "kaninchen": "Kaninchen", "eichhoernchen": "Eichhörnchen", "murmeltier": "Murmeltier", "igel": "Igel", "wiesel": "Wiesel", "frosch": "Frosch", "maus": "Maus",
	"marder": "Marder", "biber": "Biber", "otter": "Otter", "kroete": "Kröte", "kraehe": "Krähe", "steinadler": "Steinadler", "rebhuhn": "Rebhuhn", "bussard": "Bussard",
	"taube": "Taube", "fasan": "Fasan", "storch": "Storch", "ente": "Ente", "erpel": "Erpel", "gans": "Gans", "huhn": "Huhn", "hahn": "Hahn",
	"reiher": "Reiher", "kranich": "Kranich", "schwan": "Schwan", "kueken": "Küken", "eule": "Eule", "elster": "Elster", "spatz": "Spatz", "amsel": "Amsel",
	"auerhahn": "Auerhahn", "falke": "Falke", "schmetterling": "Schmetterling", "weissling": "Weißling", "zitronenfalter": "Zitronenfalter", "blaeuling": "Bläuling", "hummel": "Hummel", "biene": "Biene",
	"libelle": "Libelle", "marienkaefer": "Marienkäfer", "pfauenauge": "Pfauenauge", "admiral": "Admiral",
}
## Namen der Quellen (Arten aus data/dorf.json „nodes“).
const NODE_NAMES := {"tree": "Baum", "rock": "Fels", "clay": "Lehmgrube", "grain": "Kornfeld", "schaf": "Schaf"}


## Die Auswahl, solange es sie noch gibt (sonst leer: abgerissen, geräumt, gefällt).
func picked() -> Dictionary:
	if pick.is_empty() or game == null:
		return {}
	match str(pick.get("k", "")):
		"d":
			return pick if not game.decor_by_id(int(pick.id)).is_empty() else {}
		"w":
			return pick if game.paths.has(pick.c) else {}
		"p":
			return pick if not game.is_cleared(float(pick.x), float(pick.z)) else {}
		"n":
			var t := int(pick.id)
			return pick if t >= 0 and t < game.nodes.size() and int(game.nodes[t].left) > 0 else {}
		"f":
			var b := game.building(int(pick.id))
			return pick if not b.is_empty() and int(b.p) != me else {}
		"c":
			var c := game.camp(int(pick.id))
			return pick if not c.is_empty() and not bool(c.gone) else {}
		"e":
			return pick if not game.wall_corner(me, float(pick.x), float(pick.z)).is_empty() else {}
		"t":
			# Ob das Tier noch lebt, prüft der Bildschirm (die Tafel kennt die Welt nicht).
			return pick
	return {}


## Was die Knöpfe der Auswahl-Karte tun: Schmuck und Wege entfernen (Knopf 2), Beiwerk räumen (2), an Quellen
## Bewohner schicken (1) oder abrufen (0), eine Mauerecke zum Turm aufwerten (0). Nachbarn: nur ansehen.
func _pick_act(k: int) -> String:
	var pk := picked()
	if pk.is_empty():
		return ""
	if k == PROF_CLOSE:
		return "close"
	match str(pk.k):
		"d", "w":
			return "remove" if k == 2 else ""
		"p":
			return "clear" if k == 2 else ""
		"n":
			return "send_n" if k == 1 else ("recall_n" if k == 0 else "")
		"e":
			return "corner" if k == 0 else ""
	return ""


## Spielbefehl hinter einer Aktion der Auswahl-Karte: [Name, Angaben].
func pick_cmd(act: String) -> Array:
	var pk := picked()
	if pk.is_empty():
		return ["", []]
	match act:
		"remove":
			if str(pk.k) == "d":
				return ["raze", ["d", int(pk.id)]]
			return ["raze", ["w", (pk.c as Vector2i).x, (pk.c as Vector2i).y]]
		"clear":
			return ["raze", ["p", float(pk.x), float(pk.z)]]
		"send_n":
			return ["send", ["n", int(pk.id)]]
		"recall_n":
			return ["recall", ["n", int(pk.id)]]
		"corner":
			return ["corner", [float(pk.x), float(pk.z), corner_tower_of(str(pk.typ))]]
	return ["", []]


## Art des Teils der Auswahl (Schmuck, Weg, Beiwerk; sonst "").
func pick_type(pk: Dictionary) -> String:
	match str(pk.get("k", "")):
		"d":
			return str(game.decor_by_id(int(pk.id)).get("type", ""))
		"w":
			return str((game.paths.get(pk.c, {}) as Dictionary).get("art", ""))
		"p":
			return str(pk.typ)
	return ""


## Name auf der Auswahl-Karte.
func pick_name(pk: Dictionary) -> String:
	match str(pk.get("k", "")):
		"d", "w", "p":
			return tr(Dekor.name_von(pick_type(pk)))
		"n":
			return tr(str(NODE_NAMES.get(str(game.nodes[int(pk.id)].kind), "Quelle")))
		"f":
			var b := game.building(int(pk.id))
			return tr(Gebaeude.name_von(str(b.type))) if Gebaeude.ARTEN.has(str(b.type)) else str(b.type)
		"c":
			return tr("Räuberlager")
		"e":
			return tr("Ecke der Steinmauer") if str(pk.typ).begins_with("stein") else tr("Ecke der Palisade")
		"t":
			return tr(str(ANIMAL_NAMES.get(str(pk.art), str(pk.art).capitalize())))
	return ""


## Ein Satz zur Auswahl.
func pick_info(pk: Dictionary) -> String:
	match str(pk.get("k", "")):
		"d":
			if bool(game.decor_by_id(int(pk.id)).get("gift", false)):
				return tr("Ein Geschenk zum Start. Entfernen gibt nichts zurück.")
			return tr("Schmuck im Dorf. Entfernen gibt die Kosten zurück.")
		"w":
			return tr("Ein gelegter Weg. Entfernen gibt die Kosten zurück.")
		"p":
			return tr("Gehört zur Landschaft. Räumen nimmt es weg.")
		"n":
			return tr("Eine Quelle: Schicke Bewohner zum Abbauen.")
		"f":
			return tr("Gehört einem Nachbarn.")
		"c":
			return tr("Räuber hausen hier. Wächter können das Lager ausheben.")
		"e":
			return tr("Hier laufen Mauern zusammen. Die Ecke lässt sich zum Turm aufwerten.")
		"t":
			return tr("Lebt auf deinem Hof.") if bool(pk.get("hof", false)) else tr("Ein wildes Tier. Es lebt hier frei.")
	return ""


## Name in der Kopfzeile einer Karte: Passt er mit Zusatz („Bohlengang (an der Mauer)“) auch kleiner nicht, ohne ihn.
func _card_name(nm: String, width: float) -> String:
	return nm if UITheme.fit_draw(UITheme.font_bold(), nm, width, 20)[0] == nm else nm.get_slice(" (", 0)


## Mauerecke von oben (Bildnis auf ihrer Karte): zwei Abschnitte, die in einem Pfeiler zusammenlaufen, Größe k.
func _corner_sign(c: Vector2, k: float, col: Color) -> void:
	var post := c + Vector2(-12, 12) * k
	_cv.draw_line(post, post + Vector2(34, 0) * k, col, 9.0 * k, true)
	_cv.draw_line(post, post + Vector2(0, -34) * k, col, 9.0 * k, true)
	_cv.draw_circle(post, 11.0 * k, UITheme.TUSCHE, true, -1.0, true)
	_cv.draw_circle(post, 7.0 * k, UITheme.GOLD_LIGHT, true, -1.0, true)


## Turm mit Ausbaupfeil (Knopf „zum Turm aufwerten“).
func _tower_sign(c: Vector2, col: Color) -> void:
	# Schmaler Schaft mit Zinnen, darüber der Ausbaupfeil.
	_line([c + Vector2(-8, 12), c + Vector2(-8, -6), c + Vector2(8, -6), c + Vector2(8, 12)], col)
	_line([c + Vector2(-11, -6), c + Vector2(-11, -12), c + Vector2(-5, -12), c + Vector2(-5, -9), c + Vector2(5, -9), c + Vector2(5, -12), c + Vector2(11, -12), c + Vector2(11, -6)], col)


## Pfotenabdruck (Bildnis eines Tiers auf der Auswahl-Karte), Größe k.
func _paw(c: Vector2, k: float, col: Color) -> void:
	_cv.draw_circle(c + Vector2(0, 8) * k, 9.0 * k, col, true, -1.0, true)
	for o in [Vector2(-11, -4), Vector2(-4, -11), Vector2(4, -11), Vector2(11, -4)]:
		_cv.draw_circle(c + o * k, 4.2 * k, col, true, -1.0, true)


## Fordert das Bild eines Teils für die Auswahl-Karte an (einmal, im Hintergrund; ohne Fenster nie).
func want_thumb(type: String) -> void:
	var key := thumb_key(type, true)
	if type == "" or _thumbs.has(key) or DisplayServer.get_name() == "headless":
		return
	for e in _thumb_todo:
		if str(e.key) == key:
			return
	var idle := _thumb_todo.is_empty() and _thumb_vps.is_empty()
	_thumb_todo.append({"type": type, "key": key, "house": false})
	if idle:
		_thumb_batch()


## Auswahl-Karte für alles, was kein eigenes Gebäude ist: Bild, Name, ein Satz, Kernwerte, Knöpfe (wie die
## Gebäudekarte an derselben festen Stelle).
func _pick_panel() -> void:
	var pk := picked()
	if pk.is_empty():
		return
	var p := prof_panel()
	_box("tafel", p)
	var fb := UITheme.font_bold()
	var id := str(game.players[me].people)
	var light := Color(str(KtArt.PEOPLE_LIGHT.get(id, "#ecd08f")))
	var pr := _portrait_frame()
	var type := pick_type(pk)
	var key := thumb_key(type, true)
	var k := str(pk.k)
	if type != "" and _thumbs.has(key):
		_cv.draw_texture_rect(_thumbs[key], pr.grow(-6.0), false)
	elif k == "n":
		var r := Res.KEYS.find(str(game.cfg.nodes[game.nodes[int(pk.id)].kind].res))
		if r >= 0:
			_coin(pr.get_center(), 30.0, r, false, 0.0)
	elif k == "f":
		var owner := str(game.players[int(game.building(int(pk.id)).p)].people)
		KtArt.draw(_cv, KtArt.shield(owner, 64.0), Rect2(pr.get_center() - Vector2(32, 32), Vector2(64, 64)))
	elif k == "c":
		_shield(pr.get_center(), 26.0, UITheme.LACQUER_LINE)
	elif k == "e":
		_corner_sign(pr.get_center(), 1.45, UITheme.GOLD_SHADE)
	elif k == "t":
		_paw(pr.get_center(), 1.6, UITheme.GOLD_SHADE)
	else:
		KtArt.draw(_cv, KtArt.shield(id, 64.0), Rect2(pr.get_center() - Vector2(32, 32), Vector2(64, 64)))
	var tx := PROF_PORTRAIT.x + 26.0
	_txt(fb, p.position + Vector2(tx, 36), _card_name(pick_name(pk), p.size.x - tx - 60.0), 20, UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, p.size.x - tx - 60.0)
	_lines(Rect2(p.position.x + tx, p.position.y + 56, p.size.x - tx - 12, 50), pick_info(pk), 13, UITheme.PARCHMENT)
	var y := p.position.y + 128.0
	var x := p.position.x + 16.0
	match k:
		"n":
			var nd: Dictionary = game.nodes[int(pk.id)]
			var r := Res.KEYS.find(str(game.cfg.nodes[nd.kind].res))
			if r >= 0:
				_icon(r, Rect2(x, y - 11, 22, 22))
				_txt(fb, Vector2(x + 28, y + 7), str(int(nd.left)), 17, UITheme.GOLD_LIGHT)
				x += 70.0
			var total := game.slots_at("n", int(pk.id))
			var busy := game.workers_at("n", int(pk.id), me)
			for j in total:
				_person(Vector2(x + 8 + j * 20, y + 1), 20.0, light if j < busy else UITheme.GOLD_SHADE, j >= busy)
		"f":
			var owner := str(game.players[int(game.building(int(pk.id)).p)].people)
			KtArt.draw(_cv, KtArt.shield(owner, 30.0), Rect2(Vector2(x, y - 15), Vector2(30, 30)))
		"c":
			# Wie viele Räuber im Lager sind.
			var men := int(game.camp(int(pk.id)).men)
			for j in mini(men, 12):
				_person(Vector2(x + 8 + j * 20, y + 1), 20.0, UITheme.LACQUER_LINE)
	# Knöpfe (feste Plätze wie in der Gebäudekarte; ohne Aufgabe bleibt ein Platz leer).
	for kb in 4:
		var act := prof_act(kb)
		if act == "":
			continue
		var rect := prof_rect(kb)
		var locked := prof_locked(kb)
		var state := ""
		if kb == prof_sel or kb == prof_hover:
			state = "focus"
		elif locked:
			state = "disabled"
		_box("neutral", rect, state)
		var col := UITheme.ASH_TEXT if locked else UITheme.GOLD_LIGHT
		var c := rect.get_center() + Vector2(0, -12 if kb != PROF_CLOSE else 0)
		var alarm := _deny if kb == _deny_prof else 0.0
		match act:
			"remove":
				_glyph("abriss", c, col)
				var back: Array = [] if (k == "d" and bool(game.decor_by_id(int(pk.id)).get("gift", false))) else game.decor_cost(type)
				_small_costs(rect, back, alarm)
			"clear":
				_glyph("abriss", c, col)
			"send_n":
				_person(c + Vector2(-6, 2), 26.0, col)
				_line([c + Vector2(8, -4), c + Vector2(18, -4)], col, 2.4)
				_line([c + Vector2(13, -9), c + Vector2(13, 1)], col, 2.4)
			"recall_n":
				_person(c + Vector2(-6, 2), 26.0, col)
				_line([c + Vector2(8, -4), c + Vector2(18, -4)], col, 2.4)
			"corner":
				_tower_sign(c, col)
				_small_costs(rect, game.cost_of(corner_tower_of(str(pk.typ))), alarm)
			"close":
				_line([c + Vector2(-8, -8), c + Vector2(8, 8)], col, 2.6)
				_line([c + Vector2(8, -8), c + Vector2(-8, 8)], col, 2.6)


## Befehlsangaben für die Ausbildung der gewählten Truppe ([] = Wächter).
func enlist_args() -> Array:
	return [] if troop == "wache" or not game.troop_kinds().has(troop) else [troop]


## Nächste Truppenart (Knopf 0 der Kaserne).
func next_troop() -> void:
	var kinds := game.troop_kinds()
	troop = str(kinds[(kinds.find(troop) + 1) % kinds.size()])


func deny_prof(k: int) -> void:
	_deny = 1.0
	_deny_slot = -1
	_deny_pal = -1
	_deny_tr = -1
	_deny_bm = -1
	_deny_prof = k


func tr_panel() -> Rect2:
	var inner := Vector2(TR_COLS * PAL_SLOT.x + (TR_COLS - 1) * PAL_GAP, TR_ROWS * PAL_SLOT.y + (TR_ROWS - 1) * PAL_GAP)
	var full := inner + Vector2(PAL_PAD, PAL_PAD) * 2.0
	# Am selben Ort wie die Schmucktafel: links verankert.
	return Rect2(Vector2(PANEL_LEFT, size.y - SLOT.y - 14.0 - 10.0 - full.y), full)


func tr_rect(i: int) -> Rect2:
	var at := tr_panel().position + Vector2(PAL_PAD, PAL_PAD)
	return Rect2(at + Vector2((i % TR_COLS) * (PAL_SLOT.x + PAL_GAP), (i / TR_COLS) * (PAL_SLOT.y + PAL_GAP)), PAL_SLOT)


## Die Nachbarn mit offenem Angebot, in Sitzfolge (je einer in den ersten Plätzen der oberen Reihe).
func tr_offers() -> Array:
	var out: Array = []
	for p in neighbours():
		if game.has_offer(int(p)) and out.size() < TR_COLS - 1:
			out.append(int(p))
	return out


## Ist dieser Platz der Handelstafel belegt? (Obere Reihe: Angebote und das eigene, darunter alle Münzen.)
func tr_used(i: int) -> bool:
	if i < 0 or i >= TR_COLS * TR_ROWS:
		return false
	if i >= TR_COLS:
		return true
	if i == TR_COLS - 1:
		return game.has_offer(me)
	return i < tr_offers().size()


func tr_hit(pos: Vector2) -> int:
	if not tr_open:
		return -1
	for i in TR_COLS * TR_ROWS:
		if tr_used(i) and tr_rect(i).has_point(pos):
			return i
	return -1


## Gesperrt: Angebot, das man nicht bezahlen kann; Gabe, von der zu wenig da ist; Wunsch gleich der Gabe.
func tr_locked(i: int) -> bool:
	if i < TR_COLS - 1:
		var offers := tr_offers()
		return i >= offers.size() or game.why_not(me, "accept", [offers[i]]) != ""
	if i == TR_COLS - 1:
		return not game.has_offer(me)
	if i < TR_COLS * 2:
		return int(game.players[me].res[i - TR_COLS]) < game.trade_lot()
	return tr_give < 0 or tr_give == i - TR_COLS * 2


## Schritt in der Handelstafel; leere Plätze werden übersprungen.
func tr_move(dx: int, dy: int) -> void:
	var i := maxi(tr_sel, TR_COLS)
	for k in TR_COLS * TR_ROWS:
		var col := posmod(i % TR_COLS + dx, TR_COLS)
		var row := posmod(i / TR_COLS + dy, TR_ROWS)
		i = row * TR_COLS + col
		if tr_used(i):
			break
		if dx == 0:
			# Senkrecht auf eine leere Stelle der oberen Reihe: zur Seite weiter.
			dx = 1
			dy = 0
	tr_sel = i


func deny_tr(i: int) -> void:
	_deny = 1.0
	_deny_prof = -1
	_deny_bm = -1
	_deny_slot = -1
	_deny_pal = -1
	_deny_tr = i


func pal_cost(i: int) -> Array:
	return Res.empty() if str(palette[i]) in ["", "abriss"] else game.decor_cost(str(palette[i]))


## Noch nicht freigeschaltet: die nötige Rathaus-Stufe als römische Ziffer oben rechts im Platz.
func _stage_mark(rect: Rect2, need: int) -> void:
	var fb := UITheme.font_bold()
	var rn: String = ["", "I", "II", "III", "IV", "V"][clampi(need, 0, 5)]
	var rw := fb.get_string_size(rn, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_txt(fb, Vector2(rect.end.x - rw - 9.0, rect.position.y + 18.0), rn, 12, UITheme.ASH_TEXT)


func pal_locked(i: int) -> bool:
	return pal_stage(i) > 0 or not Res.covers(game.players[me].res, pal_cost(i))


## Rathaus-Stufe, die ein Platz der Schmucktafel noch braucht (Bodenplatten); 0 = frei.
func pal_stage(i: int) -> int:
	if i < 0 or i >= palette.size() or str(palette[i]) in ["", "abriss"]:
		return 0
	var need := int(game.decor_spec(str(palette[i])).get("stufe", 1))
	return need if game.hall_level(me) < need else 0


## Schritt in der Schmucktafel mit den Richtungstasten; leere Plätze werden übersprungen. Waagrecht bleibt die Wahl in
## ihrer Reihe, senkrecht läuft sie über die letzte (erste) Reihe hinaus in den nächsten (vorigen) Reiter.
func pal_move(dx: int, dy: int) -> void:
	var pages := maxi(1, palette.size() / PAL_PAGE)
	var i := maxi(pal_sel, 0)
	for k in palette.size():
		var page := i / PAL_PAGE
		var col := posmod((i % PAL_PAGE) % PAL_COLS + dx, PAL_COLS)
		var row := (i % PAL_PAGE) / PAL_COLS + dy
		if row < 0 or row >= PAL_ROWS:
			page = posmod(page + dy, pages)
			row = 0 if dy > 0 else PAL_ROWS - 1
		i = page * PAL_PAGE + row * PAL_COLS + col
		if str(palette[i]) != "":
			break
	pal_sel = i


func deny_pal(i: int) -> void:
	_deny = 1.0
	_deny_prof = -1
	_deny_bm = -1
	_deny_slot = -1
	_deny_tr = -1
	_deny_pal = i


func slot_cost(i: int) -> Array:
	match str(slots[i]):
		"insulaner":
			return game.islander_cost()
		"waechter":
			return Res.from_dict(game.unit_spec(troop).cost)
		"bauen", "banner", "handel", "schmuck":
			return Res.empty()
	return game.cost_of(str(slots[i]))


## Waffen, die ein Platz kostet (nur der Wächter).
func slot_arms(i: int) -> int:
	return int(game.unit_spec(troop).arms) if str(slots[i]) == "waechter" else 0


## Die anderen Dörfer in Sitzfolge.
func neighbours() -> Array:
	var out: Array = []
	for p in game.players.size():
		if p != me:
			out.append(p)
	return out


## Fester Platz des k-ten Nachbarn: rechts unter der Minikarte, die die Ecke oben rechts hat, untereinander.
func neighbour_rect(k: int) -> Rect2:
	return Rect2(Vector2(size.x - 14.0 - NACHBAR.x, 12.0 + MAP + 10.0 + k * (NACHBAR.y + 8.0)), NACHBAR)


func slot_locked(i: int) -> bool:
	if str(slots[i]) == "bauen":
		return false
	if game.has_unique(me, str(slots[i])):
		return true
	match str(slots[i]):
		"waechter":
			return game.why_not(me, "enlist", enlist_args()) != ""
		"banner":
			return game.guards(me).is_empty()
	if not Res.covers(game.players[me].res, slot_cost(i)):
		return true
	return str(slots[i]) == "insulaner" and game.pop(me) >= game.beds(me)


## Ist das gerade gesetzte Teil Schmuck oder der Abriss (also keins aus der Bauleiste)?
## Woher das Teil am Zeiger kommt: aus der Schmucktafel (true) oder dem Bau-Panel. Manche Namen gibt es in beiden
## (Steinmauer, Brunnen: als Schmuck und als Gebäude mit Wirkung).
var ghost_pal := false


func ghost_decor() -> bool:
	return ghost == "abriss" or (ghost != "" and ghost_pal and not game.decor_spec(ghost).is_empty())


## Ist das gerade gesetzte Teil ein Gebäude aus dem Bau-Panel?
func ghost_house() -> bool:
	return ghost != "" and not ghost_pal and bm_index(ghost) >= 0


## Kurzes rotes Aufleuchten der Kosten (Bau abgelehnt). Der Platz selbst bleibt, wo er ist.
func deny(i: int) -> void:
	_deny = 1.0
	_deny_prof = -1
	_deny_bm = -1
	_deny_slot = i
	_deny_tr = -1
	_deny_pal = -1


## Textprüfung (Tests, tools/dorf_text_shots.gd): Ist sie an, merkt sich die Tafel je Ebene, was sie zeichnet –
## {"k": "box" | "text" | "icon", "r": Fläche, "s": Text, "cut": gekürzt}, bei Tafeln dazu der Abstand der inneren Linie
## („inset“) und der Radius der eingezogenen Ecken („corner“). text_findings() wertet es aus.
static var log_text := false
var _drawn := {}


func _log(k: String, r: Rect2, s := "", cut := false, inset := 0.0, corner := 0.0) -> void:
	if log_text:
		var key := str(_cv.get_path())
		if not _drawn.has(key):
			_drawn[key] = []
		_drawn[key].append({"k": k, "r": r, "s": s, "cut": cut, "inset": inset, "corner": corner})


## Fläche, die eine Textzeile wirklich bedeckt: Ziffern und Versalien stehen auf der Grundlinie, nur Text mit
## Unterlängen reicht darunter.
static func ink(pos: Vector2, w: float, fsize: int, s: String) -> Rect2:
	var low := 0.02
	for ch in s:
		if ch in "gjpqyQJ,;/()ß":  # i18n: aus
			low = 0.2
			break
	return Rect2(pos.x, pos.y - fsize * 0.68, w, fsize * (0.68 + low))


## Text auf der Grundlinie pos. Mit width passt er immer hinein: erst kleinere Schrift, dann „…“.
func _txt(font: Font, pos: Vector2, s: String, fsize: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var whole := s
	if width >= 0.0:
		var fit := UITheme.fit_draw(font, s, width, fsize)
		s = fit[0]
		fsize = fit[1]
	if log_text:
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var x := 0.0 if align == HORIZONTAL_ALIGNMENT_LEFT else (width - w) * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
		_log("text", ink(pos + Vector2(x, 0), w, fsize, s), s, s != whole)
	_cv.draw_string(font, pos + Vector2(0, 1), s, align, width, fsize, Color(0.04, 0.03, 0.01, 0.7))
	_cv.draw_string(font, pos, s, align, width, fsize, col)


## Umbrochener Text, senkrecht mittig im Feld (mit leichtem Schatten wie _txt). Er passt immer ganz hinein: erst kleinere
## Schrift, dann „…“.
func _lines(r: Rect2, s: String, fsize: int, col: Color) -> void:
	if s == "":
		return
	var font := UITheme.font_body()
	var fit := UITheme.fit_draw_lines(font, s, r.size, fsize)
	var px: int = fit[1]
	var h: float = fit[2]
	var pos := Vector2(r.position.x, r.get_center().y - h * 0.5 + font.get_ascent(px))
	_log("text", Rect2(r.position.x, r.get_center().y - h * 0.5, r.size.x, h), str(fit[0]), str(fit[0]) != s)
	_cv.draw_multiline_string(font, pos + Vector2(0, 1), fit[0], HORIZONTAL_ALIGNMENT_LEFT, r.size.x, px, -1, Color(0.04, 0.03, 0.01, 0.7))
	_cv.draw_multiline_string(font, pos, fit[0], HORIZONTAL_ALIGNMENT_LEFT, r.size.x, px, -1, col)


## Ware als Zeichen.
func _coin(c: Vector2, rad: float, r: int, gray: bool, flash: float) -> void:
	_log("icon", Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0), str(Res.KEYS[r]))
	ResCoin.draw_coin(_cv, c, rad, r, gray, flash)


func _icon(r: int, rect: Rect2, tint := Color.WHITE) -> void:
	_log("icon", rect, str(Res.KEYS[r]))
	_cv.draw_texture_rect(Res.icon(r), rect, false, tint)


func _box(preset: String, rect: Rect2, state := "") -> void:
	var kt: Dictionary = UITheme.KT.get(preset, UITheme.KT.tafel)
	_log("box", rect, preset, false, float(kt.get("inner", kt.lw)), float(kt.r))
	UITheme.kt(preset, state).draw(_cv.get_canvas_item(), rect)


func _person(c: Vector2, s: float, col: Color, hollow := false) -> void:
	var body := PackedVector2Array([c + Vector2(-s * 0.16, -s * 0.12), c + Vector2(s * 0.16, -s * 0.12),
		c + Vector2(s * 0.3, s * 0.5), c + Vector2(-s * 0.3, s * 0.5)])
	if hollow:
		_cv.draw_circle(c + Vector2(0, -s * 0.36), s * 0.2, col, false, 1.6, true)
		body.append(body[0])
		_cv.draw_polyline(body, col, 1.6, true)
	else:
		_cv.draw_circle(c + Vector2(0, -s * 0.36), s * 0.2, col, true, -1.0, true)
		_cv.draw_colored_polygon(body, col)


func _line(pts: Array, col: Color, width := 2.0) -> void:
	_cv.draw_polyline(PackedVector2Array(pts), col, width, true)


## Bildzeichen eines Platzes der Bauleiste, in Goldlinie gestochen wie die Münzen. Kern 6 (Symbole): Jedes Zeichen
## wirft einen weichen Schatten nach rechts unten – es liegt erhaben auf dem Knopf wie eine Prägung.
const GLYPH_SHADOW := Color(0.02, 0.015, 0.005, 0.55)
var _glyph_shadow := false


func _glyph(kind: String, c: Vector2, col: Color) -> void:
	if not _glyph_shadow and col.a > 0.3:
		_glyph_shadow = true
		_glyph_raw(kind, c + Vector2(1.2, 1.8), GLYPH_SHADOW)
		_glyph_shadow = false
	_glyph_raw(kind, c, col)


func _glyph_raw(kind: String, c: Vector2, col: Color) -> void:
	match kind:
		"huette":
			_line([c + Vector2(-13, 12), c + Vector2(-13, -2), c + Vector2(13, -2), c + Vector2(13, 12), c + Vector2(-13, 12)], col)
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-17, -2), c + Vector2(0, -15), c + Vector2(17, -2)]), col)
			_cv.draw_rect(Rect2(c + Vector2(-4, 2), Vector2(8, 10)), col)
		"lager":
			# Offener Schuppen mit Pultdach, darunter eine Kiste und ein Fass.
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-18, -6), c + Vector2(18, -14), c + Vector2(18, -9), c + Vector2(-18, -1)]), col)
			_line([c + Vector2(-15, -2), c + Vector2(-15, 13)], col, 2.2)
			_line([c + Vector2(15, -10), c + Vector2(15, 13)], col, 2.2)
			_line([c + Vector2(-19, 13), c + Vector2(19, 13)], col, 1.8)
			_line([c + Vector2(-11, 12), c + Vector2(-11, 2), c + Vector2(0, 2), c + Vector2(0, 12)], col, 1.8)
			_line([c + Vector2(-11, 2), c + Vector2(0, 12)], col, 1.4)
			_line([c + Vector2(4, 12), c + Vector2(3, 6), c + Vector2(4, 0), c + Vector2(10, 0), c + Vector2(11, 6), c + Vector2(10, 12), c + Vector2(4, 12)], col, 1.8)
			_line([c + Vector2(3.3, 4), c + Vector2(10.7, 4)], col, 1.2)
			_line([c + Vector2(3.3, 8), c + Vector2(10.7, 8)], col, 1.2)
		"acker":
			# Feld mit Furchen (zur Ferne enger), darüber eine Ähre.
			_line([c + Vector2(-18, 13), c + Vector2(-10, -1), c + Vector2(10, -1), c + Vector2(18, 13), c + Vector2(-18, 13)], col, 1.8)
			for k in 3:
				var t := (k + 1) / 4.0
				_line([c + Vector2(-18.0 + t * 36.0, 13), c + Vector2(-10.0 + t * 20.0, -1)], col, 1.4)
			_line([c + Vector2(0, -2), c + Vector2(0, -19)], col, 1.8)
			for k in 3:
				var y := -16.0 + k * 4.5
				_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(0, y + 2), c + Vector2(-5, y - 1), c + Vector2(-3, y + 3.5)]), col)
				_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(0, y + 2), c + Vector2(5, y - 1), c + Vector2(3, y + 3.5)]), col)
		"pferch":
			# Schaf (Wollwolke mit Kopf) vor einem Zaun.
			for k in 4:
				_line([c + Vector2(-16 + k * 10.7, 13), c + Vector2(-16 + k * 10.7, -3)], col, 1.8)
			_line([c + Vector2(-19, 1), c + Vector2(19, 1)], col, 1.4)
			_line([c + Vector2(-19, 8), c + Vector2(19, 8)], col, 1.4)
			for d in [Vector2(-8, -9), Vector2(-3, -12), Vector2(3, -12), Vector2(8, -9), Vector2(5, -5), Vector2(-1, -5), Vector2(-7, -5)]:
				_cv.draw_circle(c + d, 4.2, col, true, -1.0, true)
			_cv.draw_circle(c + Vector2(13, -10), 3.4, col, true, -1.0, true)
			_line([c + Vector2(-5, -2), c + Vector2(-5, 3)], col, 1.8)
			_line([c + Vector2(5, -2), c + Vector2(5, 3)], col, 1.8)
		"schmiede":
			# Amboss mit Hammer.
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -3), c + Vector2(12, -3), c + Vector2(17, 1), c + Vector2(4, 3),
				c + Vector2(4, 8), c + Vector2(10, 12), c + Vector2(-10, 12), c + Vector2(-4, 8), c + Vector2(-4, 3), c + Vector2(-12, 3)]), col)
			_line([c + Vector2(-2, -7), c + Vector2(9, -16)], col, 2.2)
			_cv.draw_rect(Rect2(c + Vector2(-9, -13), Vector2(9, 6)), col)
		"kaserne":
			# Schild vor gekreuzten Speeren.
			_line([c + Vector2(-16, 12), c + Vector2(14, -15)], col, 2.0)
			_line([c + Vector2(16, 12), c + Vector2(-14, -15)], col, 2.0)
			_shield(c + Vector2(0, 1), 11.0, col)
		"bogenschuetze":
			# Mensch mit gespanntem Bogen.
			_person(c + Vector2(-6, 2), 30.0, col)
			var bow: Array = []
			for k in 9:
				var a := -1.1 + k * 0.275
				bow.append(c + Vector2(6, 0) + Vector2(cos(a), sin(a)) * 13.0)
			_line(bow, col, 2.0)
			_line([bow[0], c + Vector2(9, 0), bow[8]], col, 1.2)
		"speertraeger":
			# Mensch mit langem Speer und rundem Schild.
			_person(c + Vector2(-5, 2), 30.0, col)
			_line([c + Vector2(13, 15), c + Vector2(13, -19)], col, 2.2)
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(10, -17), c + Vector2(13, -25), c + Vector2(16, -17)]), col)
			_cv.draw_circle(c + Vector2(5, 5), 6.5, col, false, 2.0, true)
		"spaeher":
			# Mensch mit Feder am Hut und Fernblick (Auge).
			_person(c + Vector2(-6, 2), 30.0, col)
			_line([c + Vector2(-4, -12), c + Vector2(4, -20), c + Vector2(6, -16)], col, 1.8)
			_line([c + Vector2(6, -2), c + Vector2(12, -6), c + Vector2(18, -2), c + Vector2(12, 2), c + Vector2(6, -2)], col, 1.6)
			_cv.draw_circle(c + Vector2(12, -2), 2.0, col)
		"waechter":
			_person(c + Vector2(-4, 2), 30.0, col)
			_line([c + Vector2(11, 13), c + Vector2(11, -15)], col, 2.0)
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(8, -13), c + Vector2(11, -20), c + Vector2(14, -13)]), col)
		"schmuck":
			# Zaun mit Blume: alles, was das Dorf schmückt.
			for k in 3:
				_line([c + Vector2(-15 + k * 9, 12), c + Vector2(-15 + k * 9, -4), c + Vector2(-12 + k * 9, -8), c + Vector2(-9 + k * 9, -4), c + Vector2(-9 + k * 9, 12)], col, 1.8)
			_line([c + Vector2(-18, 5), c + Vector2(6, 5)], col, 1.8)
			_line([c + Vector2(13, 12), c + Vector2(13, -6)], col, 1.8)
			for k in 5:
				_cv.draw_circle(c + Vector2(13, -10) + Vector2.from_angle(TAU * k / 5.0 - PI * 0.5) * 4.6, 2.6, col, true, -1.0, true)
		"abriss":
			# Spitzhacke.
			_line([c + Vector2(-11, 12), c + Vector2(8, -9)], col, 2.4)
			_cv.draw_polyline(PackedVector2Array([c + Vector2(-6, -12), c + Vector2(4, -13), c + Vector2(12, -6), c + Vector2(14, 4)]), col, 3.0, true)
		"wahrzeichen", "wahrzeichen_art":
			# Turm mit Stern: das Wahrzeichen des Volks.
			_line([c + Vector2(-9, 13), c + Vector2(-7, -5), c + Vector2(7, -5), c + Vector2(9, 13), c + Vector2(-9, 13)], col)
			_line([c + Vector2(-10, -5), c + Vector2(10, -5)], col, 2.4)
			_cv.draw_rect(Rect2(c + Vector2(-3, 4), Vector2(6, 9)), col)
			var star := PackedVector2Array()
			for k in 10:
				star.append(c + Vector2(0, -13) + Vector2.from_angle(TAU * k / 10.0 - PI * 0.5) * (6.5 if k % 2 == 0 else 2.8))
			_cv.draw_colored_polygon(star, col)
		"bauen":
			# Hammer über einem Giebel: das Bau-Panel.
			_line([c + Vector2(-16, 13), c + Vector2(-16, 1), c + Vector2(-4, -9), c + Vector2(8, 1), c + Vector2(8, 13), c + Vector2(-16, 13)], col)
			_cv.draw_rect(Rect2(c + Vector2(-8, 4), Vector2(7, 9)), col)
			_line([c + Vector2(3, -2), c + Vector2(16, -15)], col, 2.6)
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(9, -19), c + Vector2(17, -11), c + Vector2(20, -14), c + Vector2(12, -22)]), col)
		"zivil":
			# Wohnhaus mit rauchendem Schornstein: Wohnen und Lager.
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -1), c + Vector2(0, -13), c + Vector2(15, -1)]), col)
			_line([c + Vector2(-11, -1), c + Vector2(-11, 13), c + Vector2(11, 13), c + Vector2(11, -1)], col, 2.0)
			_cv.draw_rect(Rect2(c + Vector2(-3, 5), Vector2(6, 8)), col)
			_cv.draw_rect(Rect2(c + Vector2(6, -13), Vector2(4, 7)), col)
			_line([c + Vector2(8, -15), c + Vector2(6, -18), c + Vector2(9, -21), c + Vector2(7, -24)], col, 1.4)
		"arbeit":
			# Hammer und Spitzhacke gekreuzt: Werkstätten und Rohstoffe.
			_line([c + Vector2(-13, 13), c + Vector2(11, -11)], col, 2.4)
			_cv.draw_polyline(PackedVector2Array([c + Vector2(1, -15), c + Vector2(10, -12), c + Vector2(15, -2)]), col, 2.8, true)
			_line([c + Vector2(13, 13), c + Vector2(-9, -9)], col, 2.4)
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -9), c + Vector2(-9, -16), c + Vector2(-4, -11), c + Vector2(-11, -4)]), col)
		"militaer":
			# Schild vor gekreuzten Schwertern.
			for sx in [-1.0, 1.0]:
				_line([c + Vector2(-14 * sx, 14), c + Vector2(13 * sx, -15)], col, 2.0)
				_line([c + Vector2(-15 * sx, 9), c + Vector2(-9 * sx, 15)], col, 2.0)
			_shield(c + Vector2(0, 1), 10.0, col)
			if col != GLYPH_SHADOW:
				_shield(c + Vector2(0, 1), 6.0, UITheme.TUSCHE.lerp(col, 0.35))
		"befestigung":
			# Mauer mit Zinnen.
			_line([c + Vector2(-12, 11), c + Vector2(-12, -9), c + Vector2(-7, -9), c + Vector2(-7, -4), c + Vector2(-2, -4), c + Vector2(-2, -9),
				c + Vector2(3, -9), c + Vector2(3, -4), c + Vector2(8, -4), c + Vector2(8, -9), c + Vector2(12, -9), c + Vector2(12, 11), c + Vector2(-12, 11)], col)
			_line([c + Vector2(-12, 1), c + Vector2(12, 1)], col, 1.4)
		"handel":
			# Zwei Pfeile gegeneinander: geben und nehmen.
			_line([c + Vector2(-15, -6), c + Vector2(13, -6)], col, 2.2)
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(11, -12), c + Vector2(18, -6), c + Vector2(11, 0)]), col)
			_line([c + Vector2(15, 7), c + Vector2(-13, 7)], col, 2.2)
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 1), c + Vector2(-18, 7), c + Vector2(-11, 13)]), col)
		"ausbauen":
			# Giebel, darüber ein kräftiger Pfeil nach oben (Ausbaustufe).
			_line([c + Vector2(-15, 13), c + Vector2(-15, 3), c + Vector2(-6, -4)], col, 2.0)
			_line([c + Vector2(6, -4), c + Vector2(15, 3), c + Vector2(15, 13), c + Vector2(-15, 13)], col, 2.0)
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 10), c + Vector2(-3, -6), c + Vector2(-9, -6), c + Vector2(0, -18),
				c + Vector2(9, -6), c + Vector2(3, -6), c + Vector2(3, 10)]), col)
		"banner":
			_line([c + Vector2(-9, 13), c + Vector2(-9, -16)], col, 2.2)
			_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -15), c + Vector2(14, -15), c + Vector2(8, -7), c + Vector2(14, 1), c + Vector2(-7, 1)]), col)
		_:
			_person(c + Vector2(0, 2), 30.0, col)


func _shield(c: Vector2, s: float, col: Color, hollow := false) -> void:
	var pts := PackedVector2Array([c + Vector2(-s * 0.8, -s), c + Vector2(s * 0.8, -s), c + Vector2(s * 0.8, s * 0.1),
		c + Vector2(0, s), c + Vector2(-s * 0.8, s * 0.1)])
	if hollow:
		pts.append(pts[0])
		_cv.draw_polyline(pts, col, 1.6, true)
	else:
		_cv.draw_colored_polygon(pts, col)


## Waffe als Zeichen (Speerspitze am Schaft).
func _arm(c: Vector2, s: float, col: Color) -> void:
	_line([c + Vector2(-s * 0.5, s * 0.6), c + Vector2(s * 0.25, -s * 0.3)], col, 2.0)
	_cv.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.05, -s * 0.38), c + Vector2(s * 0.6, -s * 0.75), c + Vector2(s * 0.36, -s * 0.12)]), col)


func _wehr() -> void:
	_box("tafel", WEHR)
	var fb := UITheme.font_bold()
	var have := game.arms(me)
	var c := Vector2(WEHR.position.x + 24, WEHR.get_center().y + 1)
	_arm(c, 20.0, UITheme.GOLD_LIGHT if have > 0 else UITheme.ASH_TEXT)
	_txt(fb, c + Vector2(14, 6), str(have), 19, UITheme.GOLD_LIGHT if have > 0 else UITheme.ASH_TEXT)
	var n := game.guards(me).size()
	var col := Color(str(KtArt.PEOPLE_LIGHT.get(str(game.players[me].people), "#ecd08f")))
	var c2 := Vector2(WEHR.position.x + 92, c.y)
	_shield(c2, 10.0, col if n > 0 else UITheme.ASH_TEXT, n == 0)
	_txt(fb, c2 + Vector2(14, 6), str(n), 19, UITheme.GOLD_LIGHT if n > 0 else UITheme.ASH_TEXT)


func _costs(c: Vector2, cost: Array, alarm: float) -> void:
	var fb := UITheme.font_bold()
	var shown := 0
	for r in cost.size():
		if int(cost[r]) > 0:
			shown += 1
	# Drei Kosten rücken enger zusammen, damit sie im festen Platz bleiben.
	var pitch := 32.0 if shown <= 2 else 24.0
	# Zweistellige Preise (Wahrzeichen) brauchen etwas mehr Platz; zwei davon passen in den festen Platz.
	for r in cost.size():
		if int(cost[r]) >= 10 and shown <= 2:
			pitch = 37.0
	var x := c.x - shown * pitch * 0.5
	for r in cost.size():
		var n := int(cost[r])
		if n <= 0:
			continue
		var lack: bool = int(game.players[me].res[r]) < n
		_icon(r, Rect2(x, c.y - 9, 18, 18), Color(1, 1, 1, 0.55) if lack else Color.WHITE)
		var col := UITheme.LACQUER_LINE if lack else UITheme.GOLD_LIGHT
		if lack and alarm > 0.0:
			col = col.lerp(Color("#ffd9cc"), alarm)
		_txt(fb, Vector2(x + 18, c.y + 5), str(n), 14, col)
		x += pitch


## Breite einer Zahl neben ihrer Münze (vierstellig in voller Größe, längere kleiner): bis kurz vor die nächste Münze.
const STOCK_NUM_W := 33.0


## Mitte der Münze r im Vorrat.
func _stock_at(r: int) -> Vector2:
	return Vector2(STOCK.position.x + 28.0 + r * 69.0, STOCK.get_center().y)


func _stock() -> void:
	_box("tafel", STOCK)
	var fb := UITheme.font_bold()
	var res: Array = game.players[me].res
	for r in Res.COUNT:
		var c := _stock_at(r)
		# Das Aufleuchten einer geänderten Münze zeichnet die Ebene _top darüber (_stock_flash).
		_coin(c, 14.0, r, int(res[r]) <= 0, 0.0)
		# Stand und Lagerplatz (Kern 6): die Zahl, darunter klein „/120“. Volles Lager und Hunger (Getreide) in Rot.
		var cap := game.stock_cap(me, r)
		var full := int(res[r]) >= cap
		var col := UITheme.GOLD_LIGHT if int(res[r]) > 0 else UITheme.ASH_TEXT
		if full or (r == Res.GRAIN and game.hungry(me)):
			col = UITheme.LACQUER_LINE
		if cap >= (1 << 30):
			_txt(fb, c + Vector2(19, 7), str(int(res[r])), 19, col, HORIZONTAL_ALIGNMENT_LEFT, STOCK_NUM_W)
			continue
		_txt(fb, c + Vector2(19, 2), str(int(res[r])), 17, col, HORIZONTAL_ALIGNMENT_LEFT, STOCK_NUM_W)
		_txt(UITheme.font_body(), c + Vector2(20, 14), "/%d" % cap, 11, UITheme.LACQUER_LINE if full else UITheme.ASH_TEXT, HORIZONTAL_ALIGNMENT_LEFT, STOCK_NUM_W)


## Aufleuchtende Münzen (Ebene _top): Die ganze Tafel zeichnet dafür nicht jedes Bild neu.
func _stock_flash() -> void:
	var res: Array = game.players[me].res
	for r in Res.COUNT:
		if float(_flash[r]) > 0.0:
			var c := _stock_at(r)
			ResCoin.draw_coin(_cv, c, 14.0, r, int(res[r]) <= 0, float(_flash[r]))


## Pause-Knopf: zwei goldene Balken auf der Tafel.
func _pause_button() -> void:
	_box("tafel", PAUSE, "focus" if pause_hover else "")
	var c := PAUSE.get_center()
	for dx in [-6.0, 6.0]:
		_cv.draw_rect(Rect2(c + Vector2(dx - 3.0, -10.0), Vector2(6, 20)), UITheme.GOLD_LIGHT if pause_hover else UITheme.OLD_GOLD)


## Wappen des eigenen Volks und die Nachbarn (Wappen, Bewohner): Wer wohnt auf dieser Karte?
func _wappen() -> void:
	_pause_button()
	_box("tafel", WAPPEN)
	var own := str(game.players[me].people)
	KtArt.draw(_cv, KtArt.shield(own, 34.0), Rect2(WAPPEN.get_center() - Vector2(17, 17), Vector2(34, 34)))


func _nachbarn() -> void:
	var fb := UITheme.font_bold()
	var others := neighbours()
	for k in others.size():
		var p := int(others[k])
		var rect := neighbour_rect(k)
		_box("tafel", rect)
		var id := str(game.players[p].people)
		KtArt.draw(_cv, KtArt.shield(id, 30.0), Rect2(rect.position + Vector2(8, 8), Vector2(30, 30)))
		_txt(fb, rect.position + Vector2(46, 30), str(game.pop(p)), 19, Color(str(KtArt.PEOPLE_LIGHT.get(id, "#ecd08f"))))


func _folk() -> void:
	_box("tafel", FOLK)
	var fb := UITheme.font_bold()
	var col := Color(str(KtArt.PEOPLE_LIGHT.get(str(game.players[me].people), "#ecd08f")))
	var c := Vector2(FOLK.position.x + 24, FOLK.get_center().y + 2)
	_person(c, 26.0, col)
	_txt(fb, c + Vector2(14, 5), "%d/%d" % [game.pop(me), game.beds(me)], 19, UITheme.GOLD_LIGHT)
	# Freie Insulaner (ohne Arbeit): hohle Figur. Antippen wählt reihum einen davon.
	var idle := game.idle_count(me)
	if idle_hover and idle > 0:
		_box("neutral", idle_rect(), "focus")
	var c2 := Vector2(FOLK.position.x + 112, c.y)
	_person(c2, 26.0, UITheme.PARCHMENT if idle > 0 else UITheme.ASH_TEXT, true)
	_txt(fb, c2 + Vector2(14, 5), str(idle), 19, UITheme.GOLD_LIGHT if idle > 0 else UITheme.ASH_TEXT)


## Die freien Insulaner in der Kopfleiste (rechter Teil der Volk-Tafel): ein Knopf, fest an seinem Platz.
func idle_rect() -> Rect2:
	return Rect2(FOLK.position.x + 88.0, FOLK.position.y, FOLK.size.x - 88.0, FOLK.size.y)


## Was die Leiste gerade zeigt, je Platz: [Zustand, Zeichen, gesperrt, Angebote (-1 = kein Handel), Waffen, Waffen fehlen,
## Preis, je Ware ob sie fehlt, Aufleuchten nach einer Absage]. _draw_bar zeichnet nur daraus: Was hier nicht steht,
## kann sich in der Leiste auch nicht ändern.
func _bar_look() -> Array:
	var out: Array = []
	for i in slots.size():
		var kind := str(slots[i])
		var locked := slot_locked(i)
		var state := ""
		if ghost == kind or (kind == "handel" and tr_open) or (kind == "bauen" and (bm_open or ghost_house())):
			state = "selected"
		elif locked:
			state = "disabled"
		elif i == bar_sel or i == bar_hover:
			state = "focus"
		var art := troop if kind == "waechter" and troop != "wache" else kind
		var cost := slot_cost(i)
		var lacks: Array = []
		for r in cost.size():
			lacks.append(int(game.players[me].res[r]) < int(cost[r]))
		out.append([state, art, locked, tr_offers().size() if kind == "handel" else -1, slot_arms(i),
			game.arms(me) < slot_arms(i), cost, lacks, _deny if i == _deny_slot else 0.0])
	return out


## Teile der Kopfzeile, jeder auf eigener Ebene (bild_ebene.gd): Sie zeichnen nur neu, wenn sich ihre Zahlen ändern.
## Name -> {ebene, malen, sig, n, hoechstens}; angelegt in _layers, in der Reihenfolge, in der sie übereinander liegen.
var _felder := {}
## Das vorsorgliche Neuzeichnen (siehe BAR_MAX) kommt je Teil etwas später, damit nie alle in dasselbe Bild fallen.
const FELD_VERSATZ := 3
## Wie oft welcher Teil neu gezeichnet hat (Tests, Messung).
var feld_redraws := {}


func _feld_anlegen(nm: String, malen: Callable) -> Control:
	var e := BildEbene.new()
	e.name = nm.capitalize()
	e.show_behind_parent = true
	_felder[nm] = {"ebene": e, "malen": malen, "sig": 0, "n": 0,
		"hoechstens": BAR_MAX + FELD_VERSATZ * (_felder.size() + 1)}
	feld_redraws[nm] = 0
	e.maler.draw.connect(_feld_malen.bind(nm))
	return e


## Zeichnet den Teil nm neu, wenn sich look geändert hat. look muss alles enthalten, was seine Zeichenfunktion liest.
func _feld(nm: String, look: Array, flaeche: Rect2) -> void:
	var f: Dictionary = _felder[nm]
	f.n += 1
	var sg := hash([look, size, f.ebene.lage(), TranslationServer.get_locale(), log_text])
	if sg == int(f.sig) and int(f.n) < int(f.hoechstens):
		return
	f.sig = sg
	f.n = 0
	f.ebene.erneuern(flaeche.grow(BAR_RAND))


func _feld_malen(nm: String) -> void:
	var f: Dictionary = _felder[nm]
	_cv = f.ebene.maler
	feld_redraws[nm] += 1
	_drawn.erase(str(_cv.get_path()))
	f.malen.call()
	_cv = self


func _kopf() -> void:
	var pl: Dictionary = game.players[me]
	var caps: Array = []
	for r in Res.COUNT:
		caps.append(game.stock_cap(me, r))
	_feld("vorrat", [pl.res, caps, game.hungry(me)], STOCK)
	_feld("volk", [str(pl.people), game.pop(me), game.beds(me), game.idle_count(me), idle_hover, game.arms(me),
		game.guards(me).size(), pause_hover], FOLK.merge(WEHR).merge(WAPPEN).merge(PAUSE))
	var others := neighbours()
	if others.is_empty():
		return
	var look: Array = []
	for p in others:
		look.append([p, str(game.players[p].people), game.pop(p)])
	_feld("nachbarn", look, neighbour_rect(0).merge(neighbour_rect(others.size() - 1)))


## Die Leiste hat eine eigene Ebene (_leiste) und zeichnet nur neu, wenn sie anders aussieht: Sie kostet mehr als die
## halbe Tafel, ändert sich aber selten. Zur Sicherheit kommt sie nach BAR_MAX Neuzeichnungen der Tafel trotzdem dran.
const BAR_MAX := 20
## Die Ebene zeigt die Leiste als ein Bild (bild_ebene.gd): sonst wären es in jedem Bild über 180 Zeichenaufrufe.
const BildEbene = preload("res://scripts/ui/bild_ebene.gd")
## So weit ragen Schatten, Schein und Rauten eines gewählten Platzes über die Leiste hinaus.
const BAR_RAND := 16.0
var _leiste: BildEbene
var _bar_now: Array = []
var _bar_sig := 0
var _bar_n := 0
## Wie oft die Leiste neu gezeichnet hat (Tests, Messung).
var bar_redraws := 0


func _bar() -> void:
	_bar_now = _bar_look()
	_bar_n += 1
	var sg := hash([_bar_now, size, _leiste.lage(), TranslationServer.get_locale(), log_text])
	if sg == _bar_sig and _bar_n < BAR_MAX:
		return
	_bar_sig = sg
	_bar_n = 0
	if not slots.is_empty():
		_leiste.erneuern(bar_rect(0).merge(bar_rect(slots.size() - 1)).grow(BAR_RAND))


func _draw_bar() -> void:
	_cv = _leiste.maler
	bar_redraws += 1
	_drawn.erase(str(_leiste.maler.get_path()))
	for i in _bar_now.size():
		var look: Array = _bar_now[i]
		var rect := bar_rect(i)
		_box("neutral", rect, look[0])
		_glyph(look[1], rect.position + Vector2(SLOT.x * 0.5, 31), UITheme.ASH_TEXT if look[2] else UITheme.GOLD_LIGHT)
		if int(look[3]) >= 0:
			# Wie viele Nachbarn gerade etwas anbieten: kleine Marke in der Ecke (der Platz selbst bleibt, wo er ist).
			if int(look[3]) > 0:
				var bc := rect.position + Vector2(SLOT.x - 13, 13)
				_cv.draw_circle(bc, 9.0, UITheme.LACQUER_LINE, true, -1.0, true)
				_txt(UITheme.font_bold(), bc + Vector2(-9, 5), str(look[3]), 13, UITheme.PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER, 18.0)
			continue
		var cost_c := rect.position + Vector2(SLOT.x * 0.5, SLOT.y - 17)
		var cost: Array = look[6]
		var deny := float(look[8])
		if int(look[4]) > 0:
			var acol := UITheme.LACQUER_LINE if look[5] else UITheme.GOLD_LIGHT
			if look[5] and deny > 0.0:
				acol = acol.lerp(Color("#ffd9cc"), deny)
			# Truppe mit Waffe und Rohstoff (Bogenschütze, Speerträger): Waffe links, Rohstoff rechts daneben.
			var extra := cost.any(func(v): return int(v) > 0)
			var ax := -22.0 if extra else -9.0
			_arm(cost_c + Vector2(ax, 0), 15.0, acol)
			_txt(UITheme.font_bold(), cost_c + Vector2(ax + 12, 5), str(look[4]), 14, acol)
			if extra:
				_costs(cost_c + Vector2(14, 0), cost, deny)
		else:
			_costs(cost_c, cost, deny)
	_cv = self


## Was über der Leiste aufgeht: Schmuck, Bauen, Plakette am Zeiger, Handel.
func _bar_panels() -> void:
	if pal_open:
		_palette()
	if bm_open:
		_menu()
	if ghost_house():
		_ghost_info()
	if tr_open:
		_trade()


## Plakette oben in der Mitte, solange ein Gebäude am Zeiger hängt: Name und Zweck (auch am Finger, wo das Panel
## beim Antippen gleich schließt). Sie steht fest und nimmt keine Eingaben.
func ghost_info_rect() -> Rect2:
	# Mittig, aber nie über dem Alarm links oder der Minikarte rechts.
	var left := ALARM.end.x + 10.0
	var right := map_rect().position.x - 15.0
	var w := clampf(right - left, 300.0, 560.0)
	return Rect2(clampf((size.x - w) * 0.5, left, maxf(left, right - w)), 70.0, w, 46.0)


## Gezogene Mauerlinie: wie viele Abschnitte und was alle zusammen kosten (0 = keine Linie).
var line_n := 0
var line_cost: Array = []


func _ghost_info() -> void:
	var r := ghost_info_rect()
	_box("plakette", r)
	if line_n > 1:
		# Statt des Zwecks: Zahl der Abschnitte und Gesamtkosten, rechts in der Plakette.
		var cr := Rect2(r.end.x - 170.0, r.position.y + 4.0, 160.0, r.size.y - 8.0)
		_small_costs(cr, line_cost, 0.0)
		_txt(UITheme.font_bold(), Vector2(cr.position.x - 52.0, r.get_center().y + 7), "× %d" % line_n, 20, UITheme.GOLD_LIGHT)
		var nm0 := shown_name(ghost, ghost_pal)
		_txt(UITheme.font_bold(), Vector2(r.position.x + 14, r.get_center().y + 5), nm0, 15, UITheme.GOLD_LIGHT)
		return
	var fb := UITheme.font_bold()
	var nm := shown_name(ghost, ghost_pal)
	var nw := fb.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	_txt(fb, Vector2(r.position.x + 14, r.get_center().y + 5), nm, 15, UITheme.GOLD_LIGHT)
	# Feld-Bonus rechts in der Plakette: grün mit der Landschaft („+25 % Kornaue“).
	var bw := 0.0
	if ghost_bonus > 0:
		var bt := "+%d %% %s" % [ghost_bonus, tr(BIOME_NAMES.get(game.field_biome(ghost), ""))]
		bw = fb.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16.0
		_txt(fb, Vector2(r.end.x - bw, r.get_center().y + 5), bt, 14, UITheme.OK)
	_lines(Rect2(r.position.x + 26 + nw, r.position.y + 6, r.size.x - 40 - nw - bw, r.size.y - 12), info_of(ghost) if not ghost_pal else "", 12, UITheme.PARCHMENT)


## Grünes „+25 %“ mit der Ware über dem Bauteil am Zeiger, wenn es auf seiner Landschaft steht (Feld-Bonus).
func bonus_tag_rect() -> Rect2:
	if ghost == "" or ghost_bonus <= 0 or ghost_box.size == Vector2.ZERO:
		return Rect2()
	var w := 86.0
	return Rect2(ghost_box.get_center().x - w * 0.5, ghost_box.position.y - 34.0, w, 26.0)


func _bonus_tag() -> void:
	var r := bonus_tag_rect()
	if r.size == Vector2.ZERO:
		return
	_box("plakette", r)
	var res := Res.KEYS.find(str(game.cfg.buildings.get(ghost, {}).get("res", "")))
	if res >= 0:
		_icon(res, Rect2(r.position + Vector2(9, 5.5), Vector2(15, 15)))
	_txt(UITheme.font_bold(), Vector2(r.position.x + 28, r.position.y + 19), "+%d %%" % ghost_bonus, 16, UITheme.OK)


## Ein Tausch auf einem Platz der Handelstafel: Wappen des Anbieters, darunter Gabe und Wunsch (je trade_lot Stück).
func _deal(rect: Rect2, p: int, give: int, want: int, dim: bool) -> void:
	var tint := Color(1, 1, 1, 0.5) if dim else Color.WHITE
	KtArt.draw(_cv, KtArt.shield(str(game.players[p].people), 20.0), Rect2(rect.position + Vector2(rect.size.x * 0.5 - 10, 4), Vector2(20, 20)))
	_icon(give, Rect2(rect.position + Vector2(4, 27), Vector2(20, 20)), tint)
	var col := UITheme.ASH_TEXT if dim else UITheme.GOLD_LIGHT
	_line([rect.position + Vector2(25, 37), rect.position + Vector2(34, 37)], col, 1.8)
	_cv.draw_colored_polygon(PackedVector2Array([rect.position + Vector2(33, 33), rect.position + Vector2(38, 37), rect.position + Vector2(33, 41)]), col)
	_icon(want, Rect2(rect.position + Vector2(38, 27), Vector2(20, 20)), tint)
	_txt(UITheme.font_bold(), Vector2(rect.position.x, rect.end.y - 3), str(game.trade_lot()), 14, col, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)


func _trade() -> void:
	_box("tafel", tr_panel())
	var offers := tr_offers()
	var fb := UITheme.font_bold()
	for i in TR_COLS * TR_ROWS:
		if not tr_used(i):
			continue
		var rect := tr_rect(i)
		var locked := tr_locked(i)
		# Die Wahl bleibt auch auf einem gesperrten Platz sichtbar (mit Tasten muss man sehen, wo man steht).
		var state := ""
		if i >= TR_COLS and i < TR_COLS * 2 and i - TR_COLS == tr_give:
			state = "selected"
		elif i == tr_sel or i == tr_hover:
			state = "focus"
		elif locked:
			state = "disabled"
		_box("neutral", rect, state)
		if i < TR_COLS - 1:
			var o := game.offer_of(int(offers[i]))
			# Aus Sicht des Nachbarn: Er gibt o.give und will o.want.
			_deal(rect, int(offers[i]), int(o.give), int(o.want), locked)
			continue
		if i == TR_COLS - 1:
			var mine := game.offer_of(me)
			_deal(rect, me, int(mine.give), int(mine.want), false)
			# Zurückziehen: kleines Kreuz oben rechts.
			var x := rect.position + Vector2(rect.size.x - 10, 10)
			_line([x + Vector2(-4, -4), x + Vector2(4, 4)], UITheme.LACQUER_LINE, 2.0)
			_line([x + Vector2(4, -4), x + Vector2(-4, 4)], UITheme.LACQUER_LINE, 2.0)
			continue
		var r := (i - TR_COLS) % TR_COLS
		var alarm := _deny if i == _deny_tr else 0.0
		_coin(rect.get_center() + Vector2(0, -6), 15.0, r, locked, 0.0)
		# Reihe „ich gebe“: Pfeil hinaus (nach oben), Reihe „ich will“: Pfeil hinein (nach unten).
		var col := UITheme.ASH_TEXT if locked else UITheme.GOLD_LIGHT
		if locked and alarm > 0.0:
			col = UITheme.LACQUER_LINE.lerp(Color("#ffd9cc"), alarm)
		var ac := rect.get_center() + Vector2(-6, 20)
		if i < TR_COLS * 2:
			_cv.draw_colored_polygon(PackedVector2Array([ac + Vector2(-5, 3), ac + Vector2(0, -3), ac + Vector2(5, 3)]), col)
		else:
			_cv.draw_colored_polygon(PackedVector2Array([ac + Vector2(-5, -3), ac + Vector2(0, 3), ac + Vector2(5, -3)]), col)
		_txt(fb, ac + Vector2(8, 5), str(game.trade_lot()), 14, col)


## Die Schmucktafel: festes Raster, je Platz Bild und Preis. Sie öffnet und schließt, verschiebt aber nichts.
func _palette() -> void:
	_box("tafel", pal_panel())
	var fb := UITheme.font_bold()
	# Reiter links: der offene hell hinterlegt; sein Bild ist ein typisches Teil der Gruppe.
	for row in pal_tabs.size():
		var head := pal_head(row)
		var open := row == pal_tab
		_box("slot", head, "selected" if open else ("focus" if row == pal_tab_hover else ""))
		var icon := str(PAL_TAB_ICON.get(str(pal_tabs[row]), ""))
		var ir := Rect2(head.get_center() - Vector2(18, 18), Vector2(36, 36))
		if _thumbs.has(thumb_key(icon, true)):
			_cv.draw_texture_rect(_thumbs[thumb_key(icon, true)], ir, false, Color.WHITE if open else Color(1, 1, 1, 0.6))
		else:
			_glyph("schmuck", ir.get_center(), UITheme.GOLD_LIGHT if open else UITheme.GOLD_SHADE)
	for k in PAL_PAGE:
		var i := pal_tab * PAL_PAGE + k
		if i >= palette.size():
			break
		var kind := str(palette[i])
		if kind == "":
			continue
		var rect := pal_rect(i)
		var locked := pal_locked(i)
		var state := ""
		if ghost == kind:
			state = "selected"
		elif locked:
			state = "disabled"
		elif i == pal_sel or i == pal_hover:
			state = "focus"
		_box("neutral", rect, state)
		var cost := pal_cost(i)
		var paid := false
		for r in cost.size():
			paid = paid or int(cost[r]) > 0
		var art := Rect2(rect.position + (Vector2(11, 3) if paid else Vector2(9, 9)), Vector2(40, 40) if paid else Vector2(44, 44))
		if _thumbs.has(thumb_key(kind, true)):
			_cv.draw_texture_rect(_thumbs[thumb_key(kind, true)], art, false, Color(1, 1, 1, 0.5) if locked else Color.WHITE)
		else:
			_glyph(kind if kind == "abriss" else "schmuck", art.get_center() + Vector2(0, 2), UITheme.ASH_TEXT if locked else UITheme.GOLD_LIGHT)
		if pal_stage(i) > 0:
			_stage_mark(rect, pal_stage(i))
		# Preis klein unter dem Bild.
		_small_costs(rect, cost, _deny if i == _deny_pal else 0.0)


## Das Bau-Panel: links je Reihe das Zeichen ihrer Art, rechts die Gebäude mit Bild und Preis.
func _menu() -> void:
	_box("tafel", bm_panel())
	# Infozeile: Name und Zweck des Gebäudes unter Zeiger, Wahl oder Finger (leer: nichts gewählt).
	var it := bm_info_type()
	var ir := bm_info_rect()
	_box("neutral", ir)
	if it != "":
		var fb0 := UITheme.font_bold()
		var nm := tr(Gebaeude.name_von(it)) if Gebaeude.ARTEN.has(it) else it
		var nw := fb0.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_txt(fb0, Vector2(ir.position.x + 12, ir.get_center().y + 5), nm, 15, UITheme.GOLD_LIGHT)
		# Rechts die Wirkung als Zeichen (früher im Tooltip über dem Platz, der diese Zeile verdeckte; Mattis
		# 26.12.2026: Tooltip weg, die Beschreibung im Panel zählt). Gesperrt: ab welcher Rathaus-Stufe.
		var mw := 0.0 if game.locked(me, it) else _effect_marks(it, ir.end.x - 8.0, ir.get_center().y)
		var say := info_of(it)
		if game.locked(me, it):
			say = (tr("ab Rathaus Stufe %d") % game.stage_of(it)) + " – " + say
		_lines(Rect2(ir.position.x + 24 + nw, ir.position.y + 5, ir.size.x - 36 - nw - mw, ir.size.y - 10), say, 12, UITheme.PARCHMENT)
	# Reiter links: der offene hell hinterlegt, unter dem Zeiger hervorgehoben; Leeres bekommt keinen.
	for row in menu.size():
		if (menu[row] as Array).is_empty():
			continue
		var head := bm_head(row)
		var kind := str(BM_KINDS[row])
		var open := row == bm_tab
		_box("slot", head, "selected" if open else ("focus" if row == bm_tab_hover else ""))
		_glyph("wahrzeichen_art" if kind == "wahrzeichen" else kind, head.get_center(), UITheme.GOLD_LIGHT if open else UITheme.GOLD_SHADE)
	if bm_tab >= 0 and bm_tab < menu.size():
		var row := bm_tab
		for col in (menu[row] as Array).size():
			var i: int = row * BM_PAGE + col
			var type := str(menu[row][col])
			var rect := bm_rect(i)
			var locked := bm_locked(i)
			var state := ""
			if ghost == type:
				state = "selected"
			elif i == bm_sel or i == bm_hover:
				state = "focus"
			elif locked:
				state = "disabled"
			_box("neutral", rect, state)
			var art := Rect2(rect.position + Vector2((rect.size.x - 46.0) * 0.5, 3), Vector2(46, 46))
			if _thumbs.has(thumb_key(type, false)):
				_cv.draw_texture_rect(_thumbs[thumb_key(type, false)], art, false, Color(1, 1, 1, 0.5) if locked else Color.WHITE)
			else:
				_glyph(type, art.get_center() + Vector2(0, 2), UITheme.ASH_TEXT if locked else UITheme.GOLD_LIGHT)
			_small_costs(rect, game.cost_of(type), _deny if i == _deny_bm else 0.0, true)
			if game.locked(me, type):
				_stage_mark(rect, game.stage_of(type))


## Was ein Gebäude bringt (Ware, Schlafplätze, Waffen, Abwehr, Lagern) als Zeichen: [art, wert], höchstens fünf.
func effect_marks(type: String) -> Array:
	var bt: Dictionary = game.cfg.buildings.get(type, {})
	var marks: Array = []
	var res := Res.KEYS.find(str(bt.get("res", "")))
	if res >= 0:
		marks.append(["res", res])
	if int(bt.get("beds", 0)) > 0:
		marks.append(["beds", int(bt.beds)])
	if bt.has("craft"):
		marks.append(["arm", 0])
	if int(bt.get("defend", 0)) > 0:
		marks.append(["shield", int(bt.defend) / 10])
	if type == "kaserne":
		marks.append(["shield", 0])
	if bool(bt.get("store", false)):
		for k in (bt.get("store_only", Res.KEYS) as Array):
			var rk := Res.KEYS.find(str(k))
			if rk >= 0 and marks.size() < 5:
				marks.append(["res", rk])
	for k in (bt.get("boost", {}) as Dictionary):
		var rk := Res.KEYS.find(str(k))
		if rk >= 0 and marks.size() < 5:
			marks.append(["res", rk])
	return marks


## Breite der Wirkungs-Zeichen in der Infozeile (Bildpunkte).
const MARK_W := 34.0


## Zeichnet die Wirkung rechtsbündig bis right, mittig auf Höhe y; gibt die belegte Breite zurück.
func _effect_marks(type: String, right: float, y: float) -> float:
	var marks := effect_marks(type)
	var fb := UITheme.font_bold()
	var light := Color(str(KtArt.PEOPLE_LIGHT.get(str(game.players[me].people), "#ecd08f")))
	var x := right - marks.size() * MARK_W
	for m in marks:
		match str(m[0]):
			"res":
				_icon(int(m[1]), Rect2(x + 7, y - 9, 18, 18))
			"beds":
				_person(Vector2(x + 10, y + 1), 18.0, light)
				_txt(fb, Vector2(x + 19, y + 6), str(m[1]), 13, UITheme.GOLD_LIGHT)
			"arm":
				_arm(Vector2(x + 16, y), 14.0, UITheme.GOLD_LIGHT)
			"shield":
				_shield(Vector2(x + 12, y), 7.0, light)
				if int(m[1]) > 0:
					_txt(fb, Vector2(x + 21, y + 6), str(m[1]), 13, UITheme.GOLD_LIGHT)
		x += MARK_W
	return marks.size() * MARK_W


## Preis klein unten in einem Platz oder Knopf; fehlt etwas, steht die Zahl rot. stacked (Bau-Panel): Ab drei Waren zwei
## Zeilen (oben zwei, unten der Rest). Sonst zwei Zeilen nur, wenn eine auch in der kleinsten Schrift nicht reicht. Zahlen
## und Zeichen bleiben immer innerhalb der inneren Rahmenlinie und berühren einander nicht.
func _small_costs(rect: Rect2, cost: Array, alarm: float, stacked := false) -> void:
	var parts: Array = []
	for r in cost.size():
		if int(cost[r]) > 0:
			parts.append(r)
	if (stacked and parts.size() >= 3) or (parts.size() >= 3 and _cost_size(rect, cost, parts) < COST_FS[-1]):
		var top := 2 if stacked else ceili(parts.size() / 2.0)
		_cost_line(Rect2(rect.position, rect.size - Vector2(0, 16)), cost, parts.slice(0, top), alarm)
		_cost_line(rect, cost, parts.slice(top), alarm)
		return
	_cost_line(rect, cost, parts, alarm)


## Schriftgrößen der Preise (14 auch am Finger lesbar), Rand links (Zeichen) und rechts (Zahl) bis hinter die
## eingezogene Ecke, kleinster Abstand zwischen zwei Preisen.
const COST_FS: Array = [14, 13, 12]
const COST_LEFT := 4.5
const COST_RIGHT := 7.5
const COST_GAP := 2.5


func _cost_width(cost: Array, parts: Array, fsize: int) -> float:
	var w := 0.0
	for r in parts:
		w += 13.0 + UITheme.font_bold().get_string_size(str(int(cost[r])), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	return w


## Größte Schrift, in der die Preise in eine Zeile von rect passen (0: keine).
func _cost_size(rect: Rect2, cost: Array, parts: Array) -> int:
	for fsize in COST_FS:
		if _cost_width(cost, parts, fsize) + (parts.size() - 1) * COST_GAP <= rect.size.x - COST_LEFT - COST_RIGHT:
			return fsize
	return 0


func _cost_line(rect: Rect2, cost: Array, parts: Array, alarm: float) -> void:
	if parts.is_empty():
		return
	var fb := UITheme.font_bold()
	var fsize := _cost_size(rect, cost, parts)
	if fsize == 0:
		fsize = COST_FS[-1]
	var w := _cost_width(cost, parts, fsize)
	var gap := clampf((rect.size.x - COST_LEFT - COST_RIGHT - w) / maxf(1.0, parts.size() - 1), COST_GAP, 8.0)
	var full := w + (parts.size() - 1) * gap
	var x := clampf(rect.get_center().x - full * 0.5, rect.position.x + COST_LEFT, maxf(rect.position.x + COST_LEFT, rect.end.x - COST_RIGHT - full))
	for r in parts:
		var n := str(int(cost[r]))
		var lack: bool = int(game.players[me].res[r]) < int(cost[r])
		_icon(r, Rect2(x, rect.end.y - 21, 13, 13), Color(1, 1, 1, 0.55) if lack else Color.WHITE)
		var col := UITheme.LACQUER_LINE if lack else UITheme.GOLD_LIGHT
		if lack and alarm > 0.0:
			col = col.lerp(Color("#ffd9cc"), alarm)
		_txt(fb, Vector2(x + 13, rect.end.y - 9), n, fsize, col)
		x += 13.0 + fb.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + gap


## Tafel der gewählten Einheiten (am Platz des Profils): wie viele Arbeiter, Wächter und ob der Anführer dabei ist.
func _unit_panel() -> void:
	var p := prof_panel()
	_box("tafel", p)
	var fb := UITheme.font_bold()
	var id := str(game.players[me].people)
	var light := Color(str(KtArt.PEOPLE_LIGHT.get(id, "#ecd08f")))
	var workers := 0
	var guards := 0
	var hero := false
	for u in units:
		var isl := game.islander(int(u))
		if isl.is_empty():
			continue
		if bool(isl.get("hero", false)):
			hero = true
		elif str(isl.task) == "guard":
			guards += 1
		else:
			workers += 1
	# Bildnis: der Anführer als Wappen, sonst eine große Figur; daneben, was gewählt ist.
	var pr := _portrait_frame()
	if hero:
		KtArt.draw(_cv, KtArt.shield(id, 64.0), Rect2(pr.get_center() - Vector2(32, 32), Vector2(64, 64)))
	elif guards > 0 and workers == 0:
		_shield(pr.get_center(), 26.0, light)
	else:
		_person(pr.get_center() + Vector2(0, 6), 64.0, light)
	# Neben dem Bildnis: wie viele Arbeiter, Wächter und ob der Anführer dabei ist.
	var y := p.position.y + 40.0
	var x := p.position.x + PROF_PORTRAIT.x + 34.0
	_person(Vector2(x, y), 34.0, light if workers > 0 else UITheme.ASH_TEXT)
	_txt(fb, Vector2(x + 18, y + 9), str(workers), 24, UITheme.GOLD_LIGHT if workers > 0 else UITheme.ASH_TEXT)
	x += 70.0
	_shield(Vector2(x, y), 13.0, light if guards > 0 else UITheme.ASH_TEXT, guards == 0)
	_txt(fb, Vector2(x + 18, y + 9), str(guards), 24, UITheme.GOLD_LIGHT if guards > 0 else UITheme.ASH_TEXT)
	x += 70.0
	if hero:
		KtArt.draw(_cv, KtArt.shield(id, 34.0), Rect2(Vector2(x - 17, y - 19), Vector2(34, 34)))
	# Darunter Stärke (Angriff zusammen) und Leben (zusammen, als Balken).
	var atk := 0
	var hp := 0
	var hp_max := 0
	for u in units:
		var isl := game.islander(int(u))
		if isl.is_empty():
			continue
		# Stärke zählt nur, wer kämpft (Wächter, Truppen, Anführer).
		if str(isl.task) == "guard" or bool(isl.get("hero", false)):
			atk += int(game.unit_of(isl).get("atk", 0))
		hp += int(isl.get("hp", 0))
		hp_max += game.max_hp(isl)
	var y2 := p.position.y + 86.0
	var x2 := p.position.x + PROF_PORTRAIT.x + 26.0
	_arm(Vector2(x2 + 8, y2), 18.0, UITheme.GOLD_LIGHT)
	_txt(fb, Vector2(x2 + 22, y2 + 7), str(atk), 18, UITheme.GOLD_LIGHT)
	var bar := Rect2(x2 + 64, y2 - 5, p.end.x - 16.0 - (x2 + 64), 10)
	_cv.draw_rect(bar, Color(0.05, 0.04, 0.02, 0.55))
	_cv.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(hp) / maxf(1.0, float(hp_max)), 0.0, 1.0), bar.size.y)), UITheme.GOLD_LIGHT)
	_cv.draw_rect(bar, UITheme.GOLD_SHADE, false, 1.0)
	# Unten je gewählte Figur eine kleine, mit ihrem Leben darunter.
	var k := 0
	var fits := int((p.size.x - 40.0) / 32.0)
	for u in units:
		if k >= fits:
			break
		var isl := game.islander(int(u))
		if isl.is_empty():
			continue
		var fx := p.position.x + 32.0 + k * 32.0
		var fy := p.position.y + 160.0
		if bool(isl.get("hero", false)):
			KtArt.draw(_cv, KtArt.shield(id, 30.0), Rect2(Vector2(fx - 15, fy - 17), Vector2(30, 30)))
		elif str(isl.task) == "guard":
			_shield(Vector2(fx, fy), 12.0, light)
		else:
			_person(Vector2(fx, fy), 32.0, light)
		var f := clampf(float(isl.get("hp", 0)) / float(game.max_hp(isl)), 0.0, 1.0)
		_cv.draw_rect(Rect2(fx - 12, fy + 22, 24, 4), Color(0.05, 0.04, 0.02, 0.55))
		_cv.draw_rect(Rect2(fx - 12, fy + 22, 24 * f, 4), UITheme.GOLD_LIGHT if f > 0.4 else UITheme.LACQUER_LINE)
		k += 1
	var rect := prof_rect(PROF_CLOSE)
	_box("neutral", rect, "focus" if prof_hover == PROF_CLOSE else "")
	var c := rect.get_center()
	_line([c + Vector2(-8, -8), c + Vector2(8, 8)], UITheme.GOLD_LIGHT, 2.6)
	_line([c + Vector2(8, -8), c + Vector2(-8, 8)], UITheme.GOLD_LIGHT, 2.6)


## Das Profil des gewählten Gebäudes.
func _profile() -> void:
	if not units.is_empty():
		_unit_panel()
		return
	var b := selected()
	if b.is_empty():
		_pick_panel()
		return
	var p := prof_panel()
	_box("tafel", p)
	var fb := UITheme.font_bold()
	var id := str(game.players[me].people)
	var light := Color(str(KtArt.PEOPLE_LIGHT.get(id, "#ecd08f")))
	# Bildnis: das Haus selbst (wie im Bau-Panel), das Wappen des Volks klein in der Ecke.
	var pr := _portrait_frame()
	if _thumbs.has(thumb_key(str(b.type), false)):
		_cv.draw_texture_rect(_thumbs[thumb_key(str(b.type), false)], pr.grow(-6.0), false)
		KtArt.draw(_cv, KtArt.shield(id, 26.0), Rect2(pr.end - Vector2(24, 24), Vector2(26, 26)))
	else:
		# Ohne Bild (Dorfplatz): das Wappen groß.
		KtArt.draw(_cv, KtArt.shield(id, 64.0), Rect2(pr.get_center() - Vector2(32, 32), Vector2(64, 64)))
	var tx := PROF_PORTRAIT.x + 26.0
	# Der Name folgt der Stufe (ausgebaute Hütte: Wohnhaus mittel, groß).
	var looks: Array = (game.btype(b).get("up", {}) as Dictionary).get("look", [])
	var look := str(looks[mini(game.level(b) - 2, looks.size() - 1)]) if game.level(b) >= 2 and not looks.is_empty() else str(b.type)
	var name := tr(Gebaeude.name_von(look)) if Gebaeude.ARTEN.has(look) else str(b.type)
	_txt(fb, p.position + Vector2(tx, 36), _card_name(name, p.size.x - tx - 60.0), 20, UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, p.size.x - tx - 60.0)
	# Stufe: volle und leere Punkte unter dem Namen.
	var top := game.max_level(str(b.type))
	for k in top:
		var c := p.position + Vector2(tx + 6 + k * 15, 54)
		if k < game.level(b):
			_cv.draw_circle(c, 4.5, UITheme.GOLD_LIGHT, true, -1.0, true)
		else:
			_cv.draw_circle(c, 4.5, UITheme.GOLD_SHADE, false, 1.4, true)
	# Zweck in einem Satz (data/dorf.json), bei jedem Gebäude an derselben Stelle.
	_lines(Rect2(p.position.x + tx, p.position.y + 66, p.size.x - tx - 12, 40), info_of(str(b.type)), 13, UITheme.PARCHMENT)
	# Zustand: Baufortschritt, Ertrag mit Arbeitern, Schlafplätze, Wächter, Waffen.
	# Kernwerte in einer Zeile unter dem Bildnis, über die ganze Breite.
	var y := p.position.y + 128.0
	var x := p.position.x + 16.0
	if not bool(b.done):
		var full := maxf(1.0, float(game.btype(b).work))
		var grown := clampf(1.0 - float(b.work) / full, 0.0, 1.0)
		_glyph("bauen", Vector2(x + 12, y), UITheme.GOLD_LIGHT)
		var bar := Rect2(x + 34, y - 5, 150, 10)
		_cv.draw_rect(bar, Color(0.05, 0.04, 0.02, 0.55))
		_cv.draw_rect(Rect2(bar.position, Vector2(bar.size.x * grown, bar.size.y)), UITheme.GOLD_LIGHT)
		x += 200.0
	else:
		var r := Res.KEYS.find(str(game.btype(b).get("res", "")))
		if r >= 0:
			_icon(r, Rect2(x, y - 11, 22, 22))
			x += 32.0
			# Feld-Bonus: Das Gebäude steht auf seiner Landschaft.
			var bonus := game.field_bonus_pct(str(b.type), Vector2(b.x, b.z))
			if bonus > 0:
				_txt(fb, Vector2(x - 4, y + 7), "+%d %%" % bonus, 17, UITheme.OK)
				x += 58.0
		if game.btype(b).has("craft"):
			_arm(Vector2(x + 8, y), 18.0, UITheme.GOLD_LIGHT)
			_txt(fb, Vector2(x + 20, y + 6), str(game.arms(me)), 17, UITheme.GOLD_LIGHT)
			x += 50.0
		var beds := int(game.btype(b).get("beds", 0)) + game.level_bonus(b, "beds")
		if beds > 0:
			_person(Vector2(x + 8, y + 1), 22.0, light)
			_txt(fb, Vector2(x + 20, y + 7), str(beds), 17, UITheme.GOLD_LIGHT)
			x += 50.0
		if str(b.type) == "kaserne":
			_shield(Vector2(x + 8, y), 9.0, light)
			_txt(fb, Vector2(x + 20, y + 7), str(game.guards(me).size()), 17, UITheme.GOLD_LIGHT)
			x += 50.0
		var defend := int(game.btype(b).get("defend", 0))
		if defend > 0:
			# Turm: Abwehr wie Wächter (ein Schild je zehn).
			_shield(Vector2(x + 8, y), 9.0, light)
			_txt(fb, Vector2(x + 20, y + 7), str(defend / 10), 17, UITheme.GOLD_LIGHT)
			x += 50.0
		var hp_max := int(game.btype(b).get("hp", 0))
		if hp_max > 0:
			# Mauer: wie viel sie noch aushält.
			_shield(Vector2(x + 8, y), 9.0, light)
			var hbar := Rect2(x + 22, y - 5, 140, 10)
			_cv.draw_rect(hbar, Color(0.05, 0.04, 0.02, 0.55))
			_cv.draw_rect(Rect2(hbar.position, Vector2(hbar.size.x * clampf(float(b.get("hp", hp_max)) / float(hp_max), 0.0, 1.0), hbar.size.y)), UITheme.GOLD_LIGHT)
			x += 176.0
		if bool(game.btype(b).get("store", false)) and str(b.type) != "dorfplatz":
			# Lager und Speicher: die Waren, die sie annehmen.
			for k in (game.btype(b).get("store_only", Res.KEYS) as Array):
				var rk := Res.KEYS.find(str(k))
				if rk >= 0:
					_icon(rk, Rect2(x, y - 10, 20, 20))
					x += 26.0
	# Ausbildung (Dorfplatz: Neue, Kaserne: Rekruten): je ein Balken unter der Zeile, der weiteste zuerst.
	var trains: Array = game.training(b) if bool(b.done) else []
	for k in mini(trains.size(), 4):
		var tb := Rect2(p.position.x + 16.0 + k * 68.0, y + 10.0, 60.0, 5.0)
		_cv.draw_rect(tb, Color(0.05, 0.04, 0.02, 0.55))
		_cv.draw_rect(Rect2(tb.position, Vector2(tb.size.x * float(trains[k]), tb.size.y)), UITheme.GOLD_LIGHT)
	var total := game.slots_at("b", int(b.id))
	var busy := game.workers_at("b", int(b.id), me)
	for k in total:
		_person(Vector2(x + 8 + k * 20, y + 1), 20.0, light if k < busy else UITheme.GOLD_SHADE, k >= busy)
	# Knöpfe.
	for k in 4:
		var rect := prof_rect(k)
		var act := prof_act(k)
		var locked := prof_locked(k)
		var state := ""
		if k == 2 and prof_armed:
			state = "selected"
		elif k == prof_sel or k == prof_hover:
			state = "focus"
		elif locked:
			state = "disabled"
		_box("neutral", rect, state)
		var col := UITheme.ASH_TEXT if locked else UITheme.GOLD_LIGHT
		var c := rect.get_center() + Vector2(0, -12 if k != PROF_CLOSE else 0)
		var alarm := _deny if k == _deny_prof else 0.0
		match k:
			0 when act == "troop":
				# Truppenart wählen: die gewählte Art zwischen zwei Pfeilen.
				_glyph(troop if troop != "wache" else "waechter", c + Vector2(0, 2), col)
				_line([c + Vector2(-30, -4), c + Vector2(-35, 2), c + Vector2(-30, 8)], col, 2.0)
				_line([c + Vector2(30, -4), c + Vector2(35, 2), c + Vector2(30, 8)], col, 2.0)
				var kinds := game.troop_kinds()
				for j in kinds.size():
					var dot := Vector2(rect.get_center().x + (j - (kinds.size() - 1) * 0.5) * 10.0, rect.end.y - 10.0)
					_cv.draw_circle(dot, 3.0 if str(kinds[j]) == troop else 2.0, col if str(kinds[j]) == troop else UITheme.GOLD_SHADE)
			0 when act == "tower":
				_tower_sign(c, col)
				_small_costs(rect, game.cost_of(tower_of(b)), alarm)
			0:
				_glyph("ausbauen", c, col)
				if act != "":
					_small_costs(rect, game.upgrade_cost(b), alarm)
			1 when act == "gate":
				# Tor: zwei Pfosten mit Bogen, darunter die Kosten.
				_line([c + Vector2(-12, 12), c + Vector2(-12, -6)], col, 2.4)
				_line([c + Vector2(12, 12), c + Vector2(12, -6)], col, 2.4)
				_line([c + Vector2(-12, -6), c + Vector2(-6, -12), c + Vector2(6, -12), c + Vector2(12, -6)], col, 2.0)
				_small_costs(rect, game.cost_of(gate_of(b)), alarm)
			1:
				if act == "enlist":
					_glyph(troop if troop != "wache" else "waechter", c, col)
					var u := game.unit_spec(troop)
					var cost := Res.from_dict(u.cost)
					var paid := 0
					for v in cost:
						paid += int(v)
					var acol := UITheme.LACQUER_LINE if game.arms(me) < int(u.arms) else col
					if alarm > 0.0:
						acol = acol.lerp(Color("#ffd9cc"), alarm)
					if int(u.arms) > 0:
						var ax := rect.get_center().x - 8 if paid == 0 else rect.position.x + 14
						_arm(Vector2(ax, rect.end.y - 14), 13.0, acol)
						_txt(fb, Vector2(ax + 10, rect.end.y - 9), str(int(u.arms)), 12, acol)
					if paid > 0:
						var off := 26.0 if int(u.arms) > 0 else 0.0
						_small_costs(Rect2(rect.position + Vector2(off, 0), rect.size - Vector2(off, 0)), cost, alarm)
				else:
					_person(c + Vector2(-6, 2), 26.0, col)
					_line([c + Vector2(8, -4), c + Vector2(18, -4)], col, 2.4)
					_line([c + Vector2(13, -9), c + Vector2(13, 1)], col, 2.4)
			2:
				_glyph("abriss", c, Color(0.95, 0.62, 0.55) if prof_armed else col)
				# Scharf nicht nur an der Farbe: ein Ausrufezeichen-Siegel oben rechts.
				if prof_armed:
					var seal := rect.position + Vector2(rect.size.x - 12, 12)
					_cv.draw_circle(seal, 10.0, UITheme.GOLD_LIGHT)
					_cv.draw_circle(seal, 8.5, UITheme.LACQUER_LINE)
					_txt(UITheme.font_bold(), seal + Vector2(-10, 6), "!", 17, Color("#3b2216"), HORIZONTAL_ALIGNMENT_CENTER, 20.0)
			PROF_CLOSE:
				_line([c + Vector2(-8, -8), c + Vector2(8, 8)], col, 2.6)
				_line([c + Vector2(8, -8), c + Vector2(-8, 8)], col, 2.6)


## Schild am Ziel unter dem Zeiger: Münze und Rest der Quelle, darunter die Arbeitsplätze (besetzt / frei).
func _hover() -> void:
	if hover.is_empty() or ghost != "":
		return
	var tk := str(hover.tk)
	var t := int(hover.t)
	var total := game.slots_at(tk, t)
	if total <= 0:
		return
	var busy := game.workers_at(tk, t)
	var r := -1
	var left := -1
	if tk == "n":
		r = Res.KEYS.find(str(game.cfg.nodes[game.nodes[t].kind].res))
		left = int(game.nodes[t].left)
	elif game.source_alive(tk, t):
		r = Res.KEYS.find(str(game.btype(game.building(t)).res))
	var width := maxf(total * 22.0 + 16.0, 78.0 if r >= 0 else 0.0)
	var rect := Rect2(hover_px.x - width * 0.5, hover_px.y - 66, width, 54 if r >= 0 else 30)
	rect.position.x = clampf(rect.position.x, 8.0, size.x - width - 8.0)
	rect.position.y = maxf(rect.position.y, 64.0)
	_box("plakette", rect)
	var y := rect.position.y + 15
	if r >= 0:
		_icon(r, Rect2(rect.get_center().x - (22 if left >= 0 else 10), y - 10, 20, 20))
		if left >= 0:
			_txt(UITheme.font_bold(), Vector2(rect.get_center().x + 2, y + 6), str(left), 16, UITheme.GOLD_LIGHT)
		y += 24
	var col := Color(str(KtArt.PEOPLE_LIGHT.get(str(game.players[me].people), "#ecd08f")))
	for k in total:
		var c := Vector2(rect.get_center().x - (total - 1) * 11.0 + k * 22.0, y + 1)
		_person(c, 20.0, col if k < busy else UITheme.GOLD_SHADE, k >= busy)


func _keys(pairs: Array) -> void:
	# Die Tasten stehen rechts über der Bauleiste: Dort verdecken sie keinen Platz, wie breit die Leiste auch ist.
	var x := size.x - 20.0
	var y := size.y - SLOT.y - 14.0 - 14.0
	var f := UITheme.font_body()
	var fb := UITheme.font_bold()
	var fsz := UITheme.fs(15)
	for i in range(pairs.size() - 1, -1, -1):
		var tw := f.get_string_size(pairs[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		x -= tw
		_txt(f, Vector2(x, y), pairs[i][1], fsz, UITheme.PARCHMENT)
		var mouse_key := str(pairs[i][0]).begins_with("m:")
		var kw := (34.0 if str(pairs[i][0]) == "m:drag" else 18.0) if mouse_key else maxf(22.0, fb.get_string_size(pairs[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 10.0)
		x -= kw + 6
		if mouse_key:
			# Maus-Symbol statt „Linksklick“ (Kern 6, Mattis): Die Taste ist im Bild gefüllt.
			_mouse_glyph(Vector2(x + kw * 0.5, y - 6), str(pairs[i][0]))
		else:
			_cv.draw_style_box(UITheme.kt("pergfeld"), Rect2(x, y - 16, kw, 21))
			_cv.draw_string(fb, Vector2(x, y - 1), pairs[i][0], HORIZONTAL_ALIGNMENT_CENTER, kw, 13, UITheme.TUSCHE)
		x -= 16


## Kleine Maus um c: "m:lmb" linke, "m:rmb" rechte Taste gefüllt, "m:wheel" das Rad, "m:drag" linke Taste mit Pfeilen.
func _mouse_glyph(c: Vector2, kind: String) -> void:
	var hw := 7.0
	var hh := 10.5
	# Körper: Kapsel (oben und unten rund), Pergament mit Tuschekante.
	var pts := PackedVector2Array()
	for k in 9:
		pts.append(c + Vector2(-hw, -hh + hw) + Vector2.from_angle(PI + PI * k / 8.0) * hw + Vector2(hw, 0))
	for k in 9:
		pts.append(c + Vector2(-hw, hh - hw) + Vector2.from_angle(PI * k / 8.0) * hw + Vector2(hw, 0))
	_cv.draw_colored_polygon(pts, UITheme.PARCHMENT)
	var top := c.y - hh
	var split := c.y - 1.5
	# Gefüllte Taste: die obere Hälfte links oder rechts.
	if kind in ["m:lmb", "m:drag", "m:rmb"]:
		var side := -1.0 if kind != "m:rmb" else 1.0
		var fill := PackedVector2Array([Vector2(c.x, split), Vector2(c.x, top)])
		for k in 5:
			var ang := -PI * 0.5 + side * (PI * 0.5) * k / 4.0
			fill.append(c + Vector2(0, -hh + hw) + Vector2.from_angle(ang) * hw)
		fill.append(Vector2(c.x + side * hw, split))
		_cv.draw_colored_polygon(fill, UITheme.TUSCHE)
	var outline := pts.duplicate()
	outline.append(pts[0])
	_cv.draw_polyline(outline, UITheme.TUSCHE, 1.4, true)
	_cv.draw_line(Vector2(c.x - hw, split), Vector2(c.x + hw, split), UITheme.TUSCHE, 1.2)
	_cv.draw_line(Vector2(c.x, top), Vector2(c.x, split), UITheme.TUSCHE, 1.2)
	if kind == "m:wheel":
		_cv.draw_rect(Rect2(c.x - 1.8, top + 2.5, 3.6, 6.0), UITheme.TUSCHE)
	if kind == "m:drag":
		for dx in [-1.0, 1.0]:
			var tip := Vector2(c.x + dx * 13, c.y)
			_line([tip + Vector2(-dx * 3, -3), tip, tip + Vector2(-dx * 3, 3)], UITheme.PARCHMENT, 1.8)


func _hints() -> void:
	var pairs := hint_pairs()
	if not pairs.is_empty():
		_keys(pairs)


## Tastenhinweise unten rechts: Paare [Taste, Wort]; Taste "m:lmb" usw. zeichnet ein Maus-Symbol (_mouse_glyph).
func hint_pairs() -> Array:
	var ok := _key(&"accept")
	var back := _key(&"back")
	# Mit der Maus: die Maustasten statt der Tasten (Klick wählt, Ziehen zieht den Rahmen, Rechtsklick schickt).
	if mouse and device_kind == "keyboard":
		var lk := "m:lmb"
		var rk := "m:rmb"
		if ghost == "abriss":
			return [[lk, tr("Abreißen")], [rk, tr("Zurück")]]
		elif ghost == "banner":
			return [[lk, tr("Setzen")], [rk, tr("Zurück")]]
		elif ghost != "":
			# Mausrad dreht das Teil.
			return [[lk, tr("Setzen")], ["m:wheel", tr("Drehen")], [rk, tr("Zurück")]]
		elif bar_sel >= 0 or pal_open or tr_open or bm_open or sel >= 0 or not pick.is_empty():
			return [[lk, tr("Wählen")], [back, tr("Zurück")]]
		elif not units.is_empty():
			return [[rk, tr("Schicken")], [back, tr("Zurück")]]
		else:
			return [[lk, tr("Wählen")], ["m:drag", tr("Rahmen")], [_key(&"y"), tr("Bauen")]]
	if ghost == "abriss":
		return [[ok, tr("Abreißen")], [back, tr("Zurück")]]
	elif ghost != "":
		return [[ok, tr("Setzen")], [back, tr("Zurück")]]
	elif bar_sel >= 0 or (pal_open and pal_sel >= 0) or (tr_open and tr_sel >= 0) or (bm_open and bm_sel >= 0) or prof_sel >= 0:
		return [[ok, tr("Wählen")], [back, tr("Zurück")]]
	elif not units.is_empty():
		return [[ok, tr("Befehlen")], [back, tr("Zurück")]]
	elif not selected().is_empty() or not picked().is_empty():
		return [[_key(&"up"), tr("Gebäude") if not selected().is_empty() else tr("Auswahl")], [back, tr("Zurück")], [_key(&"y"), tr("Bauen")]]
	elif not hover.is_empty():
		return [[ok, tr("Schicken")], [_key(&"x"), tr("Abrufen")], [_key(&"y"), tr("Bauen")]]
	else:
		return [[_key(&"y"), tr("Bauen")]]


## Name einer Taste auf dem Gerät in der Hand (wie im übrigen Spiel: ControllerType).
func _key(cmd: StringName) -> String:
	if device_kind == "keyboard" or pad_kind == "keyboard":
		return ControllerType.key_label(cmd)
	return ControllerType.button_text(pad_kind, cmd)


## Ruhiges Zeichnen (Kern 6, Perf): Die ganze Tafel neu zu zeichnen kostet ~6 ms. Sie zeichnet deshalb nur neu, wenn
## sich etwas zeigt (eigene Felder, Spielstand, Sprache, Größe) und sonst spätestens alle REDRAW_MAX Bilder. Was
## jedes Bild wandert (Fadenkreuz, Plakette über dem Ziel, Rahmen, Blickring der Karte), liegt auf zwei eigenen,
## kleinen Ebenen: _low unter der Tafel (wie früher zuerst gezeichnet), _top über ihr.
const REDRAW_MAX := 30
## Felder, die nicht ins Gesicht der Tafel gehen: jedes Bild neu (Ebenen), reine Zähler oder große Zwischenspeicher.
const SIG_SKIP := ["hover_px", "map_view", "box", "_tip_t", "_map_base", "_map_tex", "_sig", "_sig_n", "_sig_names",
	"_cv", "_low", "_top", "redraws", "alarm", "_flash", "_rev", "_rev_wait", "_rev_last", "_drawn",
	"_leiste", "_bar_now", "_bar_sig", "_bar_n", "bar_redraws",
	"_felder", "feld_redraws"]
var _cv: CanvasItem = self
var _low: Control
var _top: Control
var _sig := 0
var _sig_n := 0
var _sig_names: Array = []
## Wie oft die Tafel neu gezeichnet hat (Tests, Messung).
var redraws := 0


func _layers() -> void:
	_low = Control.new()
	_low.name = "Unten"  # i18n: aus
	_low.show_behind_parent = true
	_leiste = BildEbene.new()
	_leiste.name = "Leiste"  # i18n: aus
	_leiste.show_behind_parent = true
	_top = Control.new()
	_top.name = "Oben"  # i18n: aus
	# Warensymbole werden stark verkleinert und brauchen dafür Zwischengrößen. Die Ebenen übernehmen den Filter.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ebenen: Array = [_low]
	ebenen.append(_feld_anlegen("vorrat", _stock))
	ebenen.append(_feld_anlegen("volk", func():
		_folk()
		_wehr()
		_wappen()))
	ebenen.append(_feld_anlegen("nachbarn", _nachbarn))
	ebenen.append_array([_leiste, _top])
	for layer in ebenen:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_low.draw.connect(_draw_low)
	_leiste.maler.draw.connect(_draw_bar)
	_top.draw.connect(_draw_top)


## Fingerabdruck von allem, was die Tafel zeigt.
func _signature() -> int:
	if _sig_names.is_empty():
		for pr in get_script().get_script_property_list():
			var nm := str(pr.name)
			if int(pr.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not (nm in SIG_SKIP):
				_sig_names.append(nm)
	var vals: Array = [size, TranslationServer.get_locale(), InputRouter.touch_mode, alarm_on()]
	for nm in _sig_names:
		vals.append(get(nm))
	return hash(vals)


## Spielstand, den die Tafel zuletzt gezeigt hat, und wie viele Bilder ein Neuzeichnen nur wegen des Spiels schon
## wartet: Es kommt im ersten Bild ohne neuen Spielschritt (sonst fielen Schritt und Tafel in dasselbe Bild).
var _rev := -1
var _rev_wait := 0
var _rev_last := -1


func _maybe_redraw() -> void:
	if _low != null:
		_low.queue_redraw()
		_top.queue_redraw()
	_sig_n += 1
	var sg := _signature()
	var rv: int = game.rev if game != null else -1
	var stepped := rv != _rev_last
	_rev_last = rv
	var now := sg != _sig or _sig_n >= REDRAW_MAX
	if not now and rv != _rev:
		_rev_wait += 1
		now = not stepped or _rev_wait >= 3
	if now:
		_sig = sg
		_sig_n = 0
		_rev = rv
		_rev_wait = 0
		queue_redraw()


func _draw_low() -> void:
	if game == null or waiting:
		return
	_cv = _low
	_drawn.erase(str(_low.get_path()))
	if reticle and not paused:
		var c := size * 0.5
		var col := UITheme.GOLD_LIGHT if ghost == "" or ghost_ok else UITheme.LACQUER_LINE
		_cv.draw_circle(c + Vector2(0, 1), 9.0, Color(0.04, 0.03, 0.01, 0.4), false, 3.0, true)
		_cv.draw_circle(c, 9.0, col, false, 1.8, true)
		_cv.draw_circle(c, 1.6, col, true, -1.0, true)
	_hover()
	_bonus_tag()
	if box.size.x > 4.0 or box.size.y > 4.0:
		var rb := box.abs()
		_cv.draw_rect(rb, Color(0.93, 0.82, 0.56, 0.12))
		_cv.draw_rect(rb, UITheme.GOLD_LIGHT, false, 2.0)
	_cv = self


func _draw_top() -> void:
	if game == null or waiting:
		return
	_cv = _top
	_drawn.erase(str(_top.get_path()))
	var v := world_to_map(map_view)
	if map_rect().has_point(v):
		_cv.draw_circle(v, 9.0, UITheme.PARCHMENT, false, 1.6, true)
	_alarm_ring()
	_alarm()
	_stock_flash()
	_cv = self


func _draw() -> void:
	_cv = self
	redraws += 1
	_drawn.erase(str(get_path()))
	_leiste.visible = game != null and not waiting
	for f in _felder.values():
		f.ebene.visible = _leiste.visible
	if game == null:
		return
	if waiting:
		_join_sign()
		return
	_kopf()
	_minimap()
	_profile()
	_bar()
	_bar_panels()
	if finger:
		_finger_buttons()
	elif not paused:
		_hints()
	if won >= 0:
		_won_panel()


## Wartende Bildhälfte: eine Figur mit Plus und die Taste A – ohne Worte.
func _join_sign() -> void:
	var c := size * 0.5
	var rect := Rect2(c - Vector2(90, 70), Vector2(180, 140))
	_box("tafel", rect)
	var col := Color(str(KtArt.PEOPLE_LIGHT.get(str(game.players[me].people), "#ecd08f")))
	_person(c + Vector2(-22, -14), 60.0, col)
	_line([c + Vector2(22, -22), c + Vector2(46, -22)], UITheme.GOLD_LIGHT, 3.0)
	_line([c + Vector2(34, -34), c + Vector2(34, -10)], UITheme.GOLD_LIGHT, 3.0)
	var key := Rect2(c + Vector2(-18, 22), Vector2(36, 30))
	_cv.draw_style_box(UITheme.kt("pergfeld"), key)
	_cv.draw_string(UITheme.font_bold(), key.position + Vector2(0, 22), "A", HORIZONTAL_ALIGNMENT_CENTER, key.size.x, 18, UITheme.TUSCHE)


## Prüft die festen Flächen (Tests, Layout-Matrix): nichts ragt aus dem Bild, nichts überlappt.
func layout_findings() -> Array[String]:
	var out: Array[String] = []
	var rects: Array = [STOCK, FOLK, WEHR, WAPPEN, PAUSE, map_rect().grow(5.0), ALARM]
	for k in neighbours().size():
		rects.append(neighbour_rect(k))
	for i in slots.size():
		rects.append(bar_rect(i))
	# Die Schmucktafel zählt immer mit: Sie darf auch offen nichts verdecken und nicht aus dem Bild ragen.
	rects.append(pal_panel())
	# Die Fingerknöpfe zählen immer mit (auch wenn gerade keiner zu sehen ist): Ihr Platz ist fest.
	for i in FINGER_CMDS.size():
		rects.append(finger_rect(i))
	# Die Siegertafel liegt über allem, muss aber ganz ins Bild passen; ihre Knöpfe stehen fest in ihr.
	if not Rect2(Vector2.ZERO, size).encloses(won_panel()):
		out.append("Siegertafel ragt aus dem Bild")  # i18n: aus
	for i in 2:
		if not won_panel().encloses(won_rect(i)) or won_rect(i).size.y < 44.0:
			out.append("Knopf der Siegertafel")  # i18n: aus
	# Das Bau-Panel liegt über der Leiste (an Stelle der Schmucktafel): ganz im Bild, Plätze groß genug, und es
	# verdeckt weder Vorrat noch Leiste noch Fingerknöpfe.
	var bm := bm_panel()
	if not Rect2(Vector2.ZERO, size).encloses(bm):
		out.append("Bau-Panel ragt aus dem Bild")  # i18n: aus
	if BM_SLOT.x < 44.0 or BM_SLOT.y < 44.0:
		out.append("Plätze des Bau-Panels zu klein")  # i18n: aus
	var below: Array = [STOCK, FOLK, WEHR, WAPPEN, PAUSE]
	for i in slots.size():
		below.append(bar_rect(i))
	for i in FINGER_CMDS.size():
		below.append(finger_rect(i))
	for r in below:
		if bm.intersects(r):
			out.append("Bau-Panel verdeckt eine feste Fläche")  # i18n: aus
			break
	# Das Profil steht links über der Leiste: ganz im Bild, verdeckt keine feste Fläche, Knöpfe in ihm.
	var pr := prof_panel()
	if not Rect2(Vector2.ZERO, size).encloses(pr):
		out.append("Profil ragt aus dem Bild")  # i18n: aus
	for r in below:
		if pr.intersects(r):
			out.append("Profil verdeckt eine feste Fläche")  # i18n: aus
			break
	for k in 4:
		if not pr.encloses(prof_rect(k)) or prof_rect(k).size.y < 44.0 or prof_rect(k).size.x < 44.0:
			out.append("Knopf %d des Profils" % k)  # i18n: aus
	# Die Handelstafel steht am selben Ort und ist nie größer als die Schmucktafel.
	if not pal_panel().encloses(tr_panel()):
		out.append("Handelstafel größer als die Schmucktafel")  # i18n: aus
	var screen := Rect2(Vector2.ZERO, size)
	for a in rects.size():
		if not screen.encloses(rects[a]):
			out.append("Fläche %d ragt aus dem Bild" % a)  # i18n: aus
		for b in range(a + 1, rects.size()):
			if (rects[a] as Rect2).intersects(rects[b]):
				out.append("Flächen %d und %d überlappen" % [a, b])  # i18n: aus
	return out


## Prüft den zuletzt gezeichneten Text (log_text an): nichts gekürzt, nichts über dem Rahmen, in dem er steht, nichts aus
## dem Bild, keine zwei Texte übereinander, kein Text auf dem Zeichen einer Ware oder halb unter einer späteren Tafel.
func text_findings() -> Array[String]:
	return find_text_faults(text_log(), Rect2(Vector2.ZERO, size))


## Alles zuletzt Gezeichnete in Zeichenreihenfolge (log_text an).
func text_log() -> Array:
	var all: Array = []
	for layer in [_low] + _felder.values().map(func(f): return f.ebene.maler) + [_leiste.maler, self, _top]:
		all.append_array(_drawn.get(str(layer.get_path()), []))
	return all


## Auswertung einer Zeichenliste (siehe _log) in Zeichenreihenfolge; auch für den Chat (d_chat.gd).
static func find_text_faults(all: Array, screen: Rect2) -> Array[String]:
	var out: Array[String] = []
	for i in all.size():
		var a: Dictionary = all[i]
		if a.k == "box" or (a.k == "text" and str(a.s).strip_edges() == ""):
			continue
		var r: Rect2 = a.r
		var hidden := false
		var frame := {}
		for j in all.size():
			var b: Dictionary = all[j]
			if b.k != "box":
				continue
			if j > i:
				hidden = hidden or (b.r as Rect2).encloses(r)
			elif (b.r as Rect2).has_point(r.get_center()) and (frame.is_empty() or (b.r as Rect2).get_area() < (frame.r as Rect2).get_area()):
				frame = b
		if hidden:
			continue
		var what := "„%s“" % a.s  # i18n: aus
		if a.cut:
			out.append("gekürzt: " + what)  # i18n: aus
		if not screen.encloses(r):
			out.append("aus dem Bild: %s %s" % [what, r])  # i18n: aus
		if not frame.is_empty() and not in_frame(r, a.k == "icon", frame):
			out.append("über dem Rahmen: %s %s in %s" % [what, r, frame.r])  # i18n: aus
		for j in all.size():
			var b: Dictionary = all[j]
			var cut := r.intersection(b.r)
			if j == i or cut.size.x <= 0.5 or cut.size.y <= 0.5:
				continue
			if b.k == "box":
				if j > i and (frame.is_empty() or not (frame.r as Rect2).encloses(b.r) or a.k == "text"):
					out.append("halb verdeckt: %s %s von %s" % [what, r, b.r])  # i18n: aus
			elif a.k == "text" and (b.k == "icon" or j > i):
				out.append("übereinander: %s und „%s“ (%.0f × %.0f)" % [what, b.s, cut.size.x, cut.size.y])  # i18n: aus
	return out


## Liegt die Fläche ganz innerhalb der inneren Linie einer Tafel, auch an den eingezogenen Ecken (Viertelkreise)?
static func in_frame(r: Rect2, disc: bool, frame: Dictionary) -> bool:
	var room := (frame.r as Rect2).grow(-float(frame.get("inset", 0.0)) - 0.5)
	if not room.encloses(r):
		return false
	var need := float(frame.get("corner", 0.0)) + (r.size.x * 0.5 if disc else 0.0)
	for c in [room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y)]:
		var near: Vector2 = r.get_center() if disc else (c as Vector2).clamp(r.position, r.end)
		if near.distance_to(c) < need:
			return false
	return true
