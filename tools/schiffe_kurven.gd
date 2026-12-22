extends SceneTree
## Seewege des Archipels von oben als Bild und in Zahlen: wie stark sie knicken, wie oft sie hin und her schlagen und wie
## nah sie dem Land kommen. Ohne Fenster:
##   godot --headless --audio-driver Dummy --path . -s res://tools/schiffe_kurven.gd -- <ordner> [karten]

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const AExtras = preload("res://scripts/archipel/a_extras.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const PX := 40.0  # Bildpunkte je Feld-Einheit


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if not args.is_empty() else "user://schiffe_kurven"
	var n := int(args[1]) if args.size() > 1 else 6
	DirAccess.make_dir_recursive_absolute(out)
	var all := {"lines": 0.0, "len": 0.0, "bend": 0.0, "max_bend": 0.0, "flips": 0.0, "near": 0.0, "pts": 0.0, "min_land": INF}
	for i in n:
		var sd := 100 + i
		var m := _map(sd, 2 + i % 3, "%s/karte_%d.png" % [out, sd])
		for k in m:
			if k == "max_bend":
				all[k] = maxf(all[k], m[k])
			elif k == "min_land":
				all[k] = minf(all[k], m[k])
			else:
				all[k] += m[k]
	print("Seewege %d, Länge im Mittel %.2f, Drehung je Einheit %.3f rad (höchstens %.2f rad auf 0,5), Richtungswechsel der Kurve je 10 Einheiten %.2f, Punkte näher als 1,6 am Land %.1f %%, kleinster Landabstand %.2f" % [
		all.lines, all.len / maxf(1.0, all.lines), all.bend / maxf(0.01, all.len), all.max_bend, 10.0 * all.flips / maxf(0.01, all.len), 100.0 * all.near / maxf(1.0, all.pts), all.min_land])
	quit(0)


func _map(sd: int, players: int, path: String) -> Dictionary:
	var g := AGame.new()
	g.setup(AGame.load_config(), PEOPLES.slice(0, players), sd)
	var bot := ABot.new(sd)
	var ex := AExtras.new()
	ex.setup(g, [Color.RED, Color.GREEN, Color.BLUE, Color.WHITE])
	var fleet = ex.fleet
	while g.phase != AGame.Phase.GAME_OVER and g.round_no <= 12:
		bot.step(g)
		fleet.sync()
	for hi in g.board.hexes.size():
		g.visible[hi] = true
	var lines: Array = fleet.drawn.map(func(w): return w.pts)
	var loops: Array = []
	for w in fleet.drawn:
		loops.append_array(w.get("extra", []))
	var m := {"lines": float(lines.size()), "len": 0.0, "bend": 0.0, "max_bend": 0.0, "flips": 0.0, "near": 0.0, "pts": 0.0, "min_land": INF}
	var lo := Vector2(INF, INF)
	var hi := -lo
	for h in g.board.hexes:
		var p: Vector2 = h.pos
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2(2, 2)
	hi += Vector2(2, 2)
	var img := Image.create(int((hi.x - lo.x) * PX), int((hi.y - lo.y) * PX), false, Image.FORMAT_RGB8)
	for y in img.get_height():
		for x in img.get_width():
			var q := lo + Vector2(x, y) / PX
			var d: float = fleet.lanes.land_dist(q)
			img.set_pixel(x, y, Color(0.86, 0.8, 0.62) if d < 1.05 else (Color(0.55, 0.75, 0.78) if d < 1.6 else Color(0.42, 0.66, 0.72)))
	for pts: PackedVector2Array in lines:
		var ev := _even(pts, 0.1)
		var turn := []
		for i in range(1, ev.size() - 1):
			turn.append((ev[i] - ev[i - 1]).angle_to(ev[i + 1] - ev[i]))
		m.len += 0.1 * (ev.size() - 1)
		for t in turn:
			m.bend += absf(t)
		for i in range(0, turn.size() - 5):
			var s := 0.0
			for k in 5:
				s += turn[i + k]
			m.max_bend = maxf(m.max_bend, absf(s))
		# Richtungswechsel: Vorzeichen der über 1 Einheit gemittelten Krümmung, nur deutliche Kurven zählen.
		var last := 0
		for i in range(0, turn.size() - 10, 2):
			var s := 0.0
			for k in 10:
				s += turn[i + k]
			var sg := 0 if absf(s) < 0.08 else signi(int(signf(s)))
			if sg != 0 and last != 0 and sg != last:
				m.flips += 1.0
			if sg != 0:
				last = sg
		for i in range(6, ev.size() - 6):
			var d: float = fleet.lanes.land_dist(ev[i])
			m.pts += 1.0
			m.near += 1.0 if d < 1.6 else 0.0
			m.min_land = minf(m.min_land, d)
		var sharp := {}
		for i in range(0, turn.size() - 5):
			var s := 0.0
			for k in 5:
				s += turn[i + k]
			if absf(s) > 0.3:
				for k in 7:
					sharp[i + k] = true
		for i in ev.size():
			var col := Color(1.0, 0.85, 0.1) if sharp.has(i) else Color(0.55, 0.2, 0.15)
			var p := (ev[i] - lo) * PX
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					var x := int(p.x) + dx
					var y := int(p.y) + dy
					if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
						img.set_pixel(x, y, col)
	for pts: PackedVector2Array in loops:
		for q in pts:
			var p := (q - lo) * PX
			if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
				img.set_pixel(int(p.x), int(p.y), Color(0.3, 0.3, 0.8))
	# Stege (Ecke bis Querkopf) und Liegeplätze (Rumpf 0,9 lang in Bugrichtung).
	for vi in g.board.vertices.size():
		if g.harbor[vi] and g.village[vi] >= 0:
			var a2: Vector2 = g.board.vertices[vi].pos
			var b2: Vector2 = a2 + fleet.lanes.sea_dir(vi) * 0.92
			for k in 20:
				var p := (a2.lerp(b2, k / 19.0) - lo) * PX
				img.set_pixel(int(p.x), int(p.y), Color(0.25, 0.15, 0.05))
	for s in fleet.ships:
		if s.ways.is_empty():
			continue
		for t in s.ways:
			var at: Vector2 = t.pts[-1]
			var h: Vector2 = t.dir(t.length)
			for k in 30:
				var p := (at + h * (k / 29.0 - 0.5) * 0.9 - lo) * PX
				for d in range(-3, 4):
					var q := p + Vector2(-h.y, h.x) * d
					if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
						img.set_pixel(int(q.x), int(q.y), Color(0.95, 0.95, 0.9))
	img.save_png(path)
	ex.free()
	return m


static func _even(line: PackedVector2Array, gap: float) -> PackedVector2Array:
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	var n := maxi(2, roundi(total / gap))
	var out := PackedVector2Array([line[0]])
	var seg := 0
	var done := 0.0
	for i in range(1, n + 1):
		var want := total * i / n
		while seg < line.size() - 2 and done + line[seg].distance_to(line[seg + 1]) < want:
			done += line[seg].distance_to(line[seg + 1])
			seg += 1
		out.append(line[seg].lerp(line[seg + 1], clampf((want - done) / maxf(line[seg].distance_to(line[seg + 1]), 0.00001), 0.0, 1.0)))
	return out
