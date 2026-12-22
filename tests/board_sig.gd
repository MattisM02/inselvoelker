extends RefCounted
## Abdruck eines gebauten Bretts (BoardView) für Tests: jeder Knoten mit Lage, Sichtbarkeit, Mesh und Material,
## sortiert – unabhängig von der Reihenfolge im Szenenbaum und davon, welche Ansicht ein Material erzeugt hat.
## Zwei Ansichten mit gleichem Abdruck zeigen dasselbe Brett. Bewegtes (Möwen, Boote, Mühlenflügel, Rauch, Meer-Uhr)
## zählt nur mit dem, was nicht von der Zeit abhängt.

const SKIP_PARAMS := ["clock", "ripples", "wake"]


## live: Ansicht einer laufenden Partie. Würfel, Marken, Auswahl, Zoom und die gerade fahrende Kamera gehören zum
## Augenblick, nicht zum Brett, und zählen nicht mit.
static func of(view, live := false) -> Array:
	var out: Array = []
	for c in view.get_children():
		if live and (c.name == "Dice" or c.name == "Markers"):
			continue
		if c.name == "Pieces":
			# Figuren heißen je nach Reihenfolge des Bauens verschieden (die erste ihrer Art trägt den Modellnamen).
			for piece in c.get_children():
				_walk(piece, Transform3D.IDENTITY, true, "Pieces/P", out, live)
			continue
		_walk(c, Transform3D.IDENTITY, true, String(c.name), out, live)
	out.sort()
	var props: Array = []
	for hi in view._hex_props:
		props.append([int(hi), (view._hex_props[hi] as Array).map(func(e): return [e[1], e[2], e[3], bool(e[0].get_meta("gone", false))])])
	props.sort()
	var signs: Array = view._sign_nodes.keys()
	signs.sort()
	out.append("state props=%s sails=%d smoke=%d signs=%s fit=%s egg=%d" % [props, view._sails.size(), view._smoke_count, signs, _round(view._fit),
		view._easter_egg_hex()])
	if not live:
		out.append("view zoom=%.3f dice=%s sel=%d targets=%s" % [view._zoom, _v(view._dice_anchor), view._selected, view._target_ids])
	return out


## Laufende Archipel-Partie: Zeigt ihre (über Entdeckungen ergänzte) Ansicht dasselbe Brett wie eine frisch aus dem
## Spielstand gebaute? "" = ja, sonst der Unterschied.
static func live_diff(screen) -> String:
	var view = screen.view
	view.finish_extend()
	# Requisiten, die seither einem Gebäude gewichen sind, stecken klein im zusammengefassten Mesh; ein frisches
	# Brett fasst sie gar nicht erst mit zusammen. Für den Vergleich fasst die Ansicht neu zusammen (wie nach extend).
	view._ext_stage = "batch"
	view.finish_extend()
	var fresh = view.get_script().new()
	fresh.fit_margins = view.fit_margins
	fresh.fit_blocks = view.fit_blocks
	fresh.dice_rest = view.dice_rest
	fresh.piece_symbols = view.piece_symbols
	fresh.archipel_props = view.archipel_props
	fresh._prop_blockers = view._prop_blockers.duplicate(true)
	fresh.set_process(false)
	screen.add_child(fresh)
	fresh.build(screen.vm)
	var d := diff(of(view, true), of(fresh, true))
	# Die Kamera des Spiels gilt wieder.
	screen.remove_child(fresh)
	fresh.free()
	if view.camera() != null:
		view.camera().current = true
	return d


## Erste Stelle, an der sich zwei Abdrücke unterscheiden ("" = gleich): für die Fehlermeldung.
static func diff(a: Array, b: Array) -> String:
	if a == b:
		return ""
	var only_a: Array = a.filter(func(x): return not b.has(x))
	var only_b: Array = b.filter(func(x): return not a.has(x))
	var cut := func(x): return str(x).left(230)
	return "%d/%d Einträge; nur links (%d): %s; nur rechts (%d): %s" % [a.size(), b.size(), only_a.size(), only_a.slice(0, 4).map(cut), only_b.size(), only_b.slice(0, 4).map(cut)]


static func _walk(n: Node, parent: Transform3D, parent_vis: bool, path: String, out: Array, live := false) -> void:
	if n.is_queued_for_deletion():
		return
	var t := parent
	var vis := parent_vis
	if n is Node3D:
		t = parent * (n as Node3D).transform
		vis = parent_vis and (n as Node3D).visible
	var nm := String(n.name)
	if nm.begins_with("@"):
		nm = n.get_class()
	var line := "%s|%s|%s" % [path, n.get_class(), "v" if vis else "-"]
	if nm == "SeaLife":
		out.append("%s|shore=%.3f" % [line, float(n._shore)])
		return
	if nm.begins_with("Boat") and n.get_parent().name == "Static":
		out.append("%s|%.1f,%.1f" % [line, t.origin.x, t.origin.z])
		return
	if n is MultiMeshInstance3D:
		if n.has_meta("batch"):
			line = "%s/Batch|v=%s" % [path.get_base_dir(), vis]  # nur der erste heißt „Batch“
		var mm: MultiMesh = n.multimesh
		var moving := nm == "SailsBatch" or nm == "SmokeBatch"
		var inst: Array = []
		for k in mm.instance_count:
			var it := t * mm.get_instance_transform(k)
			inst.append(_v(it.origin) if moving else _t(it))
		inst.sort()
		# Ohne Fenster merkt sich der Renderer keine Instanzen (alle gleich): Dort zählen Anzahl und die Einzelstücke.
		out.append("%s|n=%d|%s|%s|%d|%s|%s" % [line, mm.instance_count, _mesh(mm.mesh), _mat(n.material_override).left(120), n.cast_shadow, _t(t), inst])
		return
	if n is MeshInstance3D:
		var mats: Array = []
		if n.mesh != null:
			for si in n.mesh.get_surface_count():
				mats.append(_mat(n.get_active_material(si)))
		line += "|%s|%s|%d|%s" % [_mesh(n.mesh), mats, n.cast_shadow, n.has_meta("batched")]
	elif n is Label3D:
		line += "|%s|%d" % [n.text, n.font_size]
	elif n is Sprite3D:
		line += "|%s" % [n.texture.get_size() if n.texture != null else Vector2.ZERO]
	elif n is Camera3D:
		line += "|%.2f" % n.fov
	if n is Node3D and not (live and n is Camera3D):
		line += "|" + _t(t)
	out.append(line)
	for c in n.get_children():
		var cn := String(c.name)
		_walk(c, t, vis, path + "/" + (c.get_class() if cn.begins_with("@") else cn), out, live)


static func _mesh(m: Mesh) -> String:
	if m == null:
		return "null"
	var s := "%s:%d:%s" % [m.get_class(), m.get_surface_count(), _aabb(m.get_aabb())]
	if m is TextMesh:
		s += ":" + (m as TextMesh).text
	elif m is ArrayMesh:
		for si in m.get_surface_count():
			s += ":%d" % (m as ArrayMesh).surface_get_array_len(si)
	return s


static func _mat(m: Material) -> String:
	if m == null:
		return "null"
	if m is ShaderMaterial:
		var sh: Shader = m.shader
		var s := "S:%d" % (sh.code.hash() if sh != null else 0)
		if sh != null:
			for u in sh.get_shader_uniform_list():
				if SKIP_PARAMS.has(str(u.name)):
					continue
				var val = m.get_shader_parameter(u.name)
				if val is Texture2D:
					val = "tex%s" % val.get_size()
				s += ";%s=%s" % [u.name, val]
		return s
	if m is BaseMaterial3D:
		return "B:%s:%s:%d:%d" % [m.albedo_color.to_html(), m.albedo_texture.get_size() if m.albedo_texture != null else Vector2.ZERO, m.shading_mode, m.transparency]
	return m.get_class()


static func _round(d: Dictionary) -> String:
	var parts: Array = []
	for k in d:
		parts.append("%s=%s" % [k, _v(d[k]) if d[k] is Vector3 else str(d[k])])
	parts.sort()
	return str(parts)


static func _v(p: Vector3) -> String:
	return "(%.3f,%.3f,%.3f)" % [p.x, p.y, p.z] if p.is_finite() else "inf"


static func _aabb(a: AABB) -> String:
	return _v(a.position) + _v(a.size)


static func _t(t: Transform3D) -> String:
	return "%s%s%s%s" % [_v(t.origin), _v(t.basis.x), _v(t.basis.y), _v(t.basis.z)]
