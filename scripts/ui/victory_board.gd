extends VBoxContainer
## Siegtafel am Spielende (Inhalt unter der Überschrift des Abdeckbilds, hud.show_victory): Untertitel
## (Vorsprung bzw. fehlende Punkte), Punkte je Quelle, Punkteverlauf über die Runden, gewürfelte Zahlen,
## neue Erfolge und die Knöpfe Revanche · Lobby · Hauptmenü. Alle Größen sind fest.
## Bedienung über handle(cmd) / hover(pos); die Wahl kommt als chosen(id) mit "rematch", "lobby" oder "menu".

signal chosen(id: String)

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const WoodButton = preload("res://scripts/ui/wood_button.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const Achievements = preload("res://scripts/platform/achievements.gd")

const COLUMNS: Array[String] = ["Siedlungen", "Städte", "Handelsweg", "Wache", "SP-Karten", "Summe"]
const KEYS: Array[String] = ["settlements", "cities", "road", "army", "cards", "total"]
## Spalten dieser Tafel (Überschriften und Schlüssel der Aufschlüsselung, die letzte ist die Summe). Der
## Archipel-Modus setzt vor setup() eigene (a_base_hud.gd).
var columns: Array = COLUMNS
var keys: Array = KEYS
const BUTTONS := {"rematch": "Revanche", "lobby": "Lobby", "menu": "Hauptmenü"}
const BUTTON_SIZE := Vector2(216, 50)
## Höchstens so viele neue Erfolge mit Namen, der Rest als Zahl.
const MAX_UNLOCKED := 2
## Punkte hochzählen: Wartezeit, dann Sekunden je Spalte.
const COUNT_DELAY := 0.35
const COUNT_COLUMN := 0.28

## Knöpfe in Anzeigereihenfolge; leer ohne choices.
var buttons: Array = []
var _index := 0
## Zahlen der Punktetabelle, je Spieler {values: Array, labels: Array} in der Reihenfolge von KEYS.
var _rows: Array = []
var _counted := 0


## Überschrift und Untertitel: {title, text, lost}. humans = Plätze der Menschen; gewinnt ein Computer gegen
## mindestens einen Menschen, ist es eine Niederlage (mit fehlenden Punkten des besten Menschen).
static func headline(game, winner: int, humans: Array) -> Dictionary:
	var who: String = game.players[winner].display_name()
	if humans.is_empty():
		return {"title": "%s gewinnt!" % who, "text": "", "lost": false}
	if winner in humans:
		var second := -1
		for i in game.players.size():
			if i != winner and (second < 0 or game.total_vp(i) > game.total_vp(second)):
				second = i
		var lead: int = game.total_vp(winner) - game.total_vp(second) if second >= 0 else 0
		var text := ""
		if lead == 1:
			text = "1 Punkt Vorsprung vor %s" % game.players[second].display_name()
		elif lead > 1:
			text = "%d Punkte Vorsprung vor %s" % [lead, game.players[second].display_name()]
		return {"title": "%s gewinnt!" % who, "text": text, "lost": false}
	var best: int = humans[0]
	for i in humans:
		if game.total_vp(i) > game.total_vp(best):
			best = i
	var missing: int = maxi(0, int(game.cfg.get("win_points", 10)) - game.total_vp(best))
	var t := "%s gewinnt." % who
	if missing > 0 and humans.size() == 1:
		t = ("%s gewinnt. Dir fehlte 1 Punkt." % who) if missing == 1 else ("%s gewinnt. Dir fehlten %d Punkte." % [who, missing])
	elif missing > 0:
		var n: String = game.players[best].display_name()
		t = ("%s gewinnt. Am nächsten dran: %s, es fehlte 1 Punkt." % [who, n]) if missing == 1 \
			else ("%s gewinnt. Am nächsten dran: %s, es fehlten %d Punkte." % [who, n, missing])
	return {"title": "Niederlage", "text": t, "lost": true}


## breakdown(p) liefert die Punkte je Quelle (Hud.vp_breakdown). stats = {rolls, gained, vp}, darf fehlen.
## opts = {humans: Array, choices: Array, unlocked: Array (Kennungen neuer Erfolge), count_up: bool}.
func setup(game, winner: int, breakdown: Callable, stats: Dictionary, opts: Dictionary) -> void:
	add_theme_constant_override("separation", 8)
	alignment = BoxContainer.ALIGNMENT_CENTER
	# opts.subtitle ersetzt den Untertitel des klassischen Spiels (dort aus den Siegpunkten errechnet).
	var sub: String = str(opts.subtitle) if opts.has("subtitle") else str(headline(game, winner, opts.get("humans", [])).text)
	if sub != "":
		var l := UITheme.label(sub, "body", UITheme.PARCHMENT)
		l.name = "Untertitel"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
	add_child(_table(game, winner, breakdown))
	if opts.get("count_up", false):
		tree_entered.connect(_count_up, CONNECT_ONE_SHOT)
	var charts := _charts(game, stats)
	if charts != null:
		add_child(charts)
	var fresh: Array = opts.get("unlocked", [])
	if not fresh.is_empty():
		add_child(_unlocked(fresh))
	var choices: Array = opts.get("choices", [])
	if not choices.is_empty():
		var row := HBoxContainer.new()
		row.name = "Knoepfe"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		# Platz für den Zeiger links neben dem markierten Knopf.
		row.add_theme_constant_override("separation", UITheme.GAP_XXL)
		for id in choices:
			var b = WoodButton.new()
			b.setup(id, BUTTONS[id])
			b.custom_minimum_size = BUTTON_SIZE
			buttons.append(b)
			row.add_child(b)
		add_child(row)
		_focus(0)


func focused_id() -> String:
	return buttons[_index].id if not buttons.is_empty() else ""


func handle(cmd: StringName) -> void:
	if buttons.is_empty():
		return
	match cmd:
		&"left", &"right":
			_focus(wrapi(_index + (1 if cmd == &"right" else -1), 0, buttons.size()))
		&"accept":
			buttons[_index].press()
			chosen.emit(focused_id())


## Maus: markiert den Knopf unter dem Zeiger; nur dort löst ein Klick etwas aus.
func hover(pos: Vector2) -> StringName:
	for i in buttons.size():
		if Pointer.over(buttons[i], pos):
			_focus(i)
			return &"accept"
	return &""


func _focus(i: int) -> void:
	_index = i
	for j in buttons.size():
		buttons[j].focused = j == i


func _table(game, winner: int, breakdown: Callable) -> Control:
	var order: Array = game.players.duplicate()
	order.sort_custom(func(a, b): return game.total_vp(a.index) > game.total_vp(b.index))
	var grid := GridContainer.new()
	grid.name = "Punkte"
	grid.columns = columns.size() + 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 3)
	# Die Zeile des Siegers liegt auf einem hellen Band (wie eine Listenzeile): Sie ist auf einen Blick gefunden.
	var win_row := order.find(game.players[winner])
	grid.draw.connect(func():
		var first: Control = grid.get_child((win_row + 1) * grid.columns)
		var last: Control = grid.get_child((win_row + 2) * grid.columns - 1)
		grid.draw_style_box(UITheme.row_box(false), Rect2(first.position.x - UITheme.GAP_M, first.position.y - 1.0,
			last.position.x + last.size.x - first.position.x + 2.0 * UITheme.GAP_M, first.size.y + 2.0)))
	grid.sort_children.connect(grid.queue_redraw)
	grid.add_child(Control.new())
	for c in columns:
		var h := UITheme.label(c, "small", UITheme.PARCHMENT_DIM)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.custom_minimum_size.x = 74
		grid.add_child(h)
	for p in order:
		var who := HBoxContainer.new()
		who.add_theme_constant_override("separation", 8)
		who.add_child(Medallion.make(p.people_id, p.color(), 34))
		# Der Sieger ist die am besten lesbare Zeile: helles Gold und fett (mattes Gold war dunkler als die anderen).
		var n := UITheme.label(p.display_name(), "body", UITheme.FOCUS_TEXT if p.index == winner else UITheme.PARCHMENT)
		if p.index == winner:
			n.add_theme_font_override("font", UITheme.font_bold())
		# Wächst mit der Schriftgröße, damit auch „Computer – Seefahrerbund“ in voller Größe dasteht (keine kleinere Zeile).
		n.custom_minimum_size = Vector2(262 * UITheme.text_scale, 0)
		UITheme.fit_text(n, n.get_theme_font_size("font_size"))
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		who.add_child(n)
		grid.add_child(who)
		var b: Dictionary = breakdown.call(p.index)
		var row := {"values": [], "labels": []}
		_rows.append(row)
		for k in keys:
			var v := int(b[k])
			var total: bool = str(k) == "total"
			var l := UITheme.label(str(v) if v > 0 or total else "–", "body",
				(UITheme.FOCUS_TEXT if p.index == winner else UITheme.GOLD) if total else (UITheme.PARCHMENT if v > 0 else UITheme.PARCHMENT_DIM))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if total:
				l.add_theme_font_override("font", UITheme.font_bold())
			row.values.append(v)
			row.labels.append(l)
			grid.add_child(l)
	return grid


## Spalte für Spalte hochzählen, die Summe wächst mit. Nur Text in festen Spalten: nichts verschiebt sich,
## und die Knöpfe lassen sich dabei schon bedienen.
func _count_up() -> void:
	show_points(0.0)
	var last := keys.size() - 1
	var tw := create_tween()
	tw.tween_interval(COUNT_DELAY)
	tw.tween_method(show_points, 0.0, float(last), last * COUNT_COLUMN)


## Stand des Hochzählens: at = Zahl der schon gezählten Spalten (mit Nachkommastelle in der laufenden).
func show_points(at: float) -> void:
	var last := keys.size() - 1
	for row in _rows:
		var sum := 0
		for i in last:
			var v: int = row.values[i]
			var part := clampf(at - i, 0.0, 1.0)
			var shown := ceili(v * part - 0.001)
			sum += shown
			row.labels[i].text = "" if part <= 0.0 else (str(shown) if v > 0 else "–")
		row.labels[last].text = str(row.values[last] if at >= last else sum)
	if int(at) > _counted:
		_counted = int(at)
		var audio := get_node_or_null("/root/Audio") if is_inside_tree() else null  # fehlt in Skript-Tests ohne Autoloads
		if audio != null:
			audio.play("card_gain", -12.0, 0.9 + 0.08 * _counted)


func _charts(game, stats: Dictionary) -> Control:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", UITheme.GAP_XXL)
	var vp: Array = stats.get("vp", [])
	if vp.size() >= 2:
		var course := VpChart.new()
		course.name = "Verlauf"
		course.setup(game, vp)
		line.add_child(course)
	var rolls: Array = stats.get("rolls", [])
	if rolls.size() >= 13:
		var chart := RollChart.new()
		chart.counts = rolls
		chart.custom_minimum_size = Vector2(250, VpChart.SIZE.y)
		line.add_child(chart)
	var gained: Array = stats.get("gained", [])
	var best := -1
	for i in gained.size():
		if best < 0 or int(gained[i]) > int(gained[best]):
			best = i
	if best >= 0 and best < game.players.size() and int(gained[best]) > 0:
		var most := VBoxContainer.new()
		most.alignment = BoxContainer.ALIGNMENT_CENTER
		most.add_child(UITheme.label("Meiste Rohstoffe", "small", UITheme.PARCHMENT_DIM))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(Medallion.make(game.players[best].people_id, game.players[best].color(), 30))
		row.add_child(UITheme.label("%s: %d" % [game.players[best].short_name(), int(gained[best])], "body", UITheme.PARCHMENT))
		most.add_child(row)
		line.add_child(most)
	if line.get_child_count() == 0:
		line.free()
		return null
	return line


## Zeile „Neue Erfolge: …“ mit den Symbolen.
func _unlocked(ids: Array) -> Control:
	var row := HBoxContainer.new()
	row.name = "NeueErfolge"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.add_child(UITheme.label("Neuer Erfolg:" if ids.size() == 1 else "Neue Erfolge:", "body", UITheme.PARCHMENT_DIM))
	for id in ids.slice(0, MAX_UNLOCKED):
		var tex: Texture2D = Achievements.icon(id)
		if tex != null:
			var t := TextureRect.new()
			t.texture = tex
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.custom_minimum_size = Vector2(32, 32)
			row.add_child(t)
		row.add_child(UITheme.label(Achievements.info(id)[1], "body", UITheme.GOLD))
	if ids.size() > MAX_UNLOCKED:
		row.add_child(UITheme.label("und %d weitere" % (ids.size() - MAX_UNLOCKED), "body", UITheme.PARCHMENT_DIM))
	return row


## Siegpunkte aller Spieler über die Runden: je Spieler eine Stufenlinie in (aufgehellter) Volksfarbe, am Ende
## das Medaillon, damit die Zuordnung auch ohne Farbe klappt. Gestrichelt: das Ziel.
class VpChart extends Control:
	const SIZE := Vector2(300, 116)
	## Beschriftung in der kleinsten erlaubten Schrift (16), nie darunter: Die Siegtafel liest man vom Sofa aus.
	const FS := 16
	const TOP := 22.0
	const BOTTOM := 22.0
	const MARK := 20.0
	var rows: Array = []
	var colors: Array = []
	var goal := 10
	var rounds := 1
	var first_round := 1

	## vp = [[Zug, Punkte Spieler 0, Punkte Spieler 1, …], …]
	func setup(game, vp: Array) -> void:
		rows = vp
		custom_minimum_size = SIZE
		goal = int(game.cfg.get("win_points", 10))
		var n: int = game.players.size()
		first_round = maxi(1, ceili(float(vp[0][0]) / n))
		rounds = maxi(1, ceili(float(vp[-1][0]) / n))
		var ends: Array = []
		for i in n:
			var c: Color = game.players[i].color()
			# Dunkle Volksfarben (Weinrot, Königsblau) auf dem dunklen Holz anheben.
			colors.append(Color.from_hsv(c.h, minf(c.s, 0.72), maxf(c.v, 0.88)))
			ends.append([_y(int(vp[-1][i + 1])), i])
		# Medaillons am Linienende von oben nach unten, ohne Überlappung.
		ends.sort_custom(func(a, b): return a[0] < b[0])
		var last := -MARK
		var ys: Array = []
		for e in ends:
			last = maxf(float(e[0]) - MARK * 0.5, last + MARK)
			ys.append(last)
		var over := maxf(0.0, last + MARK - SIZE.y)
		for k in ends.size():
			var p = game.players[ends[k][1]]
			var m = Medallion.make(p.people_id, p.color(), MARK)
			m.position = Vector2(SIZE.x - MARK, ys[k] - over)
			m.size = Vector2(MARK, MARK)
			add_child(m)

	func _y(points: int) -> float:
		var h := SIZE.y - TOP - BOTTOM
		return TOP + h * (1.0 - clampf(float(points) / float(maxi(goal, 1)), 0.0, 1.15))

	func _draw() -> void:
		var font := UITheme.font_bold()
		var w := SIZE.x - MARK - 8.0
		draw_string(font, Vector2(0, 15), tr("Punkteverlauf"), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(FS), UITheme.PARCHMENT_DIM)
		draw_dashed_line(Vector2(0, _y(goal)), Vector2(w, _y(goal)), Color(UITheme.GOLD, 0.6), 1.0, 5.0)
		draw_line(Vector2(0, _y(0)), Vector2(w, _y(0)), UITheme.BRASS_DARK, 1.0)
		draw_string(font, Vector2(0, SIZE.y - 2), tr("Runde %d") % first_round, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(FS), UITheme.PARCHMENT_DIM)
		draw_string(font, Vector2(0, SIZE.y - 2), tr("Runde %d") % rounds, HORIZONTAL_ALIGNMENT_RIGHT, w, UITheme.fs(FS), UITheme.PARCHMENT_DIM)
		for i in colors.size():
			# Gleichstand: Linien leicht versetzt, damit keine ganz verschwindet.
			var off := (float(i) - (colors.size() - 1) * 0.5) * 1.5
			var pts := PackedVector2Array()
			for k in rows.size():
				var x := w * float(k) / float(rows.size() - 1)
				var y := _y(int(rows[k][i + 1])) + off
				if k > 0:
					pts.append(Vector2(x, pts[-1].y))
				pts.append(Vector2(x, y))
			draw_polyline(pts, colors[i], 2.0, true)


## Säulen der gewürfelten Summen 2–12.
class RollChart extends Control:
	var counts: Array = []

	func _draw() -> void:
		var top := 0
		for k in range(2, 13):
			top = maxi(top, int(counts[k]))
		var font := UITheme.font_bold()
		var w := size.x / 11.0
		var base := size.y - VpChart.BOTTOM
		draw_string(font, Vector2(0, 15), tr("Gewürfelt"), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(VpChart.FS), UITheme.PARCHMENT_DIM)
		for k in range(2, 13):
			var x := (k - 2) * w
			var hgt := (base - VpChart.TOP) * float(counts[k]) / float(maxi(top, 1))
			var col := UITheme.WARN if k == 7 else UITheme.GOLD
			draw_rect(Rect2(x + 4, base - hgt, w - 8, hgt), Color(col, 0.85))
			draw_string(font, Vector2(x, size.y - 2), str(k), HORIZONTAL_ALIGNMENT_CENTER, w, UITheme.fs(VpChart.FS), UITheme.PARCHMENT)
