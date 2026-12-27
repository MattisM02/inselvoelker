extends Node
## Aufbau („Dorf“): Text bleibt in seinem Rahmen (Mattis 26.12.2026: „Text darf nie einen Rahmen überschneiden“).
## Zeichnet die Oberfläche in allen Lagen – jedes Gebäude in Infozeile, Plakette und Karte, jede Auswahlkarte, volle Lager,
## Handel, Alarm, Sieg, Chat mit langen Namen und Zeilen – in mehreren Bildgrößen, Deutsch und Englisch, und wertet aus,
## was wohin gezeichnet wurde (d_hud.gd, text_findings).
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/dorf_text_test.tscn
## Bilder (mit Fenster): godot --audio-driver Dummy --screen 1 --resolution 1280x720 --path . res://tests/dorf_text_test.tscn
##   -- --shots=<ordner>

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DHud = preload("res://scripts/dorf/d_hud.gd")
const DChat = preload("res://scripts/dorf/d_chat.gd")
const NetChat = preload("res://scripts/net/net_chat.gd")
const Dekor = preload("res://scripts/aufbau/inhalt/dekor/dekor.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

## Kleinste Fläche: 1024 × 576 (UI-Größe 125 %); 1366 × 1024 das iPad.
const SIZES := [Vector2(1280, 720), Vector2(1024, 576), Vector2(1366, 1024)]
const LONG_NAME := "Wilhelmine-Maximiliane W"
const LONG_LINE := "Schickt mir bitte sofort zwanzig Holz, sonst überrennen die Räuber heute Nacht mein ganzes Dorf samt Sägewerk und Hof!!"
const NO_SPACE := "Donaudampfschifffahrtsgesellschaftskapitänsmützenabzeichenverleihungsurkundenvordruckschubladenschlüsselanhängerkettchen"


class ChatHost:
	extends RefCounted
	signal remote_chat(gid: int, seat: int, text: String)

	func broadcast(_msg: Dictionary) -> void:
		pass


var scr
var hud
var _fails := 0
var _checks := 0
var _shots := ""
var _seen := {}
var _where := ""


func check(cond: bool, msg: String) -> bool:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)
	return cond


func _ready() -> void:
	ErrorGuard.install()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(_shots)
	DHud.log_text = true
	_faults()
	await _run()
	DHud.log_text = false
	print("dorf_text_test: %d Prüfungen, %d Fehler" % [_checks, _fails])
	get_tree().quit(ErrorGuard.code(_fails == 0))


## Gegenprobe: Die Auswertung findet jede Art von Fehler.
func _faults() -> void:
	var view := Rect2(0, 0, 400, 300)
	var box := {"k": "box", "r": Rect2(10, 10, 100, 40), "s": "", "cut": false}
	var ok := {"k": "text", "r": Rect2(20, 20, 60, 14), "s": "gut", "cut": false}
	check(DHud.find_text_faults([box, ok], view).is_empty(), "Text im Rahmen ist sauber")
	var wide := ok.duplicate()
	wide.r = Rect2(20, 20, 95, 14)
	check(DHud.find_text_faults([box, wide], view).size() == 1, "Text über dem Rahmen fällt auf")
	var cut := ok.duplicate()
	cut.cut = true
	check(DHud.find_text_faults([box, cut], view).size() == 1, "gekürzter Text fällt auf")
	check(DHud.find_text_faults([ok, {"k": "text", "r": Rect2(70, 20, 60, 14), "s": "zwei", "cut": false}], view).size() == 1, "übereinander fällt auf")
	var tight := {"k": "box", "r": Rect2(10, 10, 100, 40), "s": "", "cut": false, "inset": 5.0, "corner": 6.0}
	check(DHud.find_text_faults([tight, ok], view).is_empty(), "Text innerhalb der inneren Linie ist sauber")
	check(DHud.find_text_faults([tight, {"k": "text", "r": Rect2(16, 18, 60, 14), "s": "Ecke", "cut": false}], view).size() == 1, "Text an der eingezogenen Ecke fällt auf")
	check(DHud.find_text_faults([ok, {"k": "icon", "r": Rect2(70, 20, 18, 18), "s": "wood", "cut": false}], view).size() == 1, "Text auf einem Zeichen fällt auf")
	check(DHud.find_text_faults([ok, {"k": "box", "r": Rect2(50, 0, 60, 60), "s": "", "cut": false}], view).size() == 1, "halb verdeckt fällt auf")
	check(DHud.find_text_faults([ok, {"k": "box", "r": Rect2(0, 0, 200, 100), "s": "", "cut": false}], view).is_empty(), "ganz verdeckt zählt nicht")


## Tafel zeichnen lassen und auswerten; shot: Bild unter diesem Namen (nur Deutsch).
func _look(what: String, shot := false, cut_ok := false) -> void:
	hud.queue_redraw()
	hud._low.queue_redraw()
	hud._top.queue_redraw()
	if scr.chat_view != null:
		scr.chat_view.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var found: Array[String] = hud.text_findings()
	if scr.chat_view != null:
		found.append_array(DHud.find_text_faults(scr.chat_view.drawn, Rect2(Vector2.ZERO, hud.size)))
		# Knopf und Zeilen des Chats liegen auf keiner Tafel der Leiste.
		for a in scr.chat_view.drawn:
			for b in hud.text_log() + [{"k": "box", "r": hud.map_rect().grow(5.0)}]:
				if a.k == "box" and b.k == "box" and (a.r as Rect2).intersects(b.r):
					found.append("Chat %s auf Tafel %s" % [a.r, b.r])
	for f in found:
		if cut_ok and f.begins_with("gekürzt"):
			continue
		var key := "%s | %s" % [_where, f]
		if not _seen.has(key):
			_seen[key] = true
			check(false, "%s | %s | %s" % [_where, what, f])
	_checks += 1
	if shot and _shots != "" and TranslationServer.get_locale().begins_with("de"):
		scr.world.update(1.0, 0.016, true)
		for k in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shots.path_join("%s_%s.png" % [_where.get_slice(" ", 0), what]))


func _run() -> void:
	var was := TranslationServer.get_locale()
	for lang in ["de", "en"]:
		I18n.apply(lang)
		for win in SIZES:
			_where = "%dx%d %s" % [win.x, win.y, lang]
			await _screen(win)
	TranslationServer.set_locale(was)


func _screen(win: Vector2) -> void:
	var factor := 1.0
	if _shots != "":
		# Mit Fenster: gleiche Fläche über den Maßstab der Oberfläche.
		get_window().size = Vector2i(win) if win.x > 1100.0 else Vector2i(win * 1.25)
		factor = 1.0 if win.x > 1100.0 else 1.25
	get_window().content_scale_factor = factor
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": true}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": LONG_NAME},
		{"device": -10, "people": "bergvolk", "bot": true, "name": LONG_NAME, "level": "easy"}], {"test": true}, 7)
	scr.set_process(false)
	scr.bots.clear()
	hud = scr.hud
	await get_tree().process_frame
	if _shots == "":
		hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
		hud.size = win
	for k in (150 if _shots != "" else 1):
		await get_tree().process_frame
		if hud.thumbs_ready():
			break
	check(hud.layout_findings().is_empty(), "%s: feste Flächen %s" % [_where, str(hud.layout_findings())])
	await _top_row()
	await _panels()
	await _cards()
	await _chat()
	hud.won = 0
	await _look("sieg", true)
	hud.won = -1
	scr.queue_free()
	scr = null
	await get_tree().process_frame
	get_window().content_scale_factor = 1.0


## Kopfleiste: leere und volle Lager, viele Bewohner, Alarm.
func _top_row() -> void:
	var g = scr.game
	var pl: Dictionary = g.players[0]
	pl.res = [0, 0, 0, 0, 0]
	await _look("hud_leer")
	pl.res = [120, 1200, 999, 1480, 888]
	pl.arms = 188
	hud.alarm_ping(pl.start)
	await _look("hud_voll", true)
	hud.alarm = {}
	for mode in [[true, "keyboard"], [false, "pad"]]:
		hud.mouse = mode[0]
		hud.device_kind = mode[1]
		await _look("hinweise")
	hud.mouse = true
	hud.device_kind = "keyboard"


## Bau-Panel, Schmucktafel, Handel; jedes Gebäude in Infozeile und Plakette, mit und ohne Rathaus-Stufe.
func _panels() -> void:
	var g = scr.game
	g.players[0].res = [12, 6, 2, 3, 1]
	hud.bm_open = true
	for locked in [true, false]:
		if not locked:
			for t in g.cfg.buildings:
				(g.cfg.buildings[t] as Dictionary).erase("stufe")
		for row in hud.menu.size():
			for col in (hud.menu[row] as Array).size():
				hud.bm_sel = row * hud.BM_PAGE + col
				var type := str(hud.menu[row][col])
				await _look("bau_%s%s" % [type, "_gesperrt" if locked else ""], type in ["saegewerk", "speicherhaus", "eckturm"])
	hud.bm_sel = -1
	hud.bm_open = false
	hud.ghost_box = Rect2(hud.size * 0.5 + Vector2(-60, -30), Vector2(120, 80))
	for row in hud.menu.size():
		for type in hud.menu[row]:
			hud.ghost = type
			hud.ghost_bonus = 25 if g.field_biome(type) != "" else 0
			await _look("geist_" + type, type in ["saegewerk", "lehmgrube", "acker"])
	hud.ghost_bonus = 0
	hud.ghost = "steinmauer"
	hud.line_n = 24
	hud.line_cost = [48, 0, 0, 0, 72]
	await _look("mauerlinie", true)
	hud.line_n = 0
	hud.ghost = ""
	hud.pal_open = true
	for tab in hud.pal_tabs.size():
		hud.pal_show_tab(tab)
		await _look("schmuck_%s" % hud.pal_tabs[tab], tab == 1)
	hud.pal_open = false
	hud.tr_open = true
	await _look("handel", true)
	hud.tr_open = false


## Karten: jedes Gebäude (im Bau und fertig, jede Stufe), Figuren, Schmuck, Wege, Beiwerk, Quellen, Nachbar, Lager, Tiere.
func _cards() -> void:
	var g = scr.game
	var at: Vector2 = g.players[0].start + Vector2(9, 3)
	for type in g.cfg.buildings:
		if str(type) != "dorfplatz":
			g._add_building(str(type), 0, at.x, at.y, 0, true)
		var b: Dictionary = g.buildings[-1] if str(type) != "dorfplatz" else g.buildings[0]
		hud.sel = int(b.id)
		var was = b.get("lvl", 1)
		for lv in range(1, maxi(1, g.max_level(str(type))) + 1):
			b.lvl = lv
			await _look("karte_%s_%d" % [type, lv], lv == 1 and str(type) in ["saegewerk", "lager", "dorfplatz", "speicherhaus", "steinmauer", "kaserne"])
		b.lvl = was
		if str(type) != "dorfplatz":
			b.done = false
			b.work = 10
			await _look("karte_%s_im_bau" % type)
			g.buildings.erase(b)
	hud.sel = -1
	hud.units = g.islanders.filter(func(i): return int(i.p) == 0).map(func(i): return int(i.id))
	await _look("karte_figuren", true)
	hud.units = []
	for type in g.cfg.decor:
		g.decor.append({"id": 90000, "type": str(type), "p": 0, "x": at.x, "z": at.y, "rot": 0, "gift": false})
		hud.pick = {"k": "d", "id": 90000}
		if not hud.picked().is_empty():
			await _look("auswahl_schmuck_" + str(type))
			g.decor[-1].gift = true
			await _look("auswahl_geschenk_" + str(type))
		g.decor.pop_back()
	for type in Dekor.ARTEN:
		hud.pick = {"k": "p", "x": at.x + 70.0, "z": at.y, "typ": str(type)}
		await _look("auswahl_beiwerk_" + str(type))
	var kinds := {}
	for t in g.nodes.size():
		if not kinds.has(str(g.nodes[t].kind)):
			kinds[str(g.nodes[t].kind)] = true
			hud.pick = {"k": "n", "id": t}
			await _look("auswahl_quelle_" + str(g.nodes[t].kind), str(g.nodes[t].kind) == "clay")
	for b in g.buildings:
		if int(b.p) == 1:
			hud.pick = {"k": "f", "id": int(b.id)}
			await _look("auswahl_nachbar", true)
			break
	for c in g.camps:
		hud.pick = {"k": "c", "id": int(c.id)}
		await _look("auswahl_raeuber", true)
		break
	for wall in ["palisade", "steinmauer"]:
		var pair := [g._add_building(wall, 0, at.x + 52.0, at.y + 50.0, 0, true), g._add_building(wall, 0, at.x + 50.0, at.y + 52.0, 2, true)]
		hud.pick = {"k": "e", "x": at.x + 50.0, "z": at.y + 50.0, "typ": wall}
		check(not hud.picked().is_empty(), "Mauerecke gewählt")
		await _look("auswahl_ecke_" + wall, true)
		for b in pair:
			g.buildings.erase(b)
	for art in hud.ANIMAL_NAMES:
		for hof in [false, true]:
			hud.pick = {"k": "t", "art": art, "hof": hof}
			await _look("auswahl_tier_" + art, art == "zitronenfalter" and not hof)
	hud.pick = {}


func _chat() -> void:
	scr.net_host = ChatHost.new()
	scr._chat_setup()
	var cv: DChat = scr.chat_view
	if _shots == "":
		cv.set_anchors_preset(Control.PRESET_TOP_LEFT)
		cv.size = hud.size
	for m in ["Hallo", LONG_LINE, NO_SPACE, "ok", LONG_LINE, "Bis gleich!"]:
		scr.chat.lines.append({"p": 0 if m.length() < 20 else 1, "m": m, "ms": float(scr.chat.clock.call())})
	await _look("chat", true, true)
	cv.toggle(true)
	await _look("chat_offen_leer")
	cv.draft = LONG_LINE
	await _look("chat_offen_lang", true, true)
	hud.bm_open = true
	hud.bm_sel = 0
	await _look("chat_mit_bau_panel", true, true)
	cv.toggle(false)
	await _look("chat_mit_bau_panel_zu", true, true)
	hud.bm_open = false
	hud.bm_sel = -1
	hud.pal_open = true
	await _look("chat_mit_schmuck", false, true)
	hud.pal_open = false
	scr.chat_view.queue_free()
	scr.chat_view = null
	scr.net_host = null
