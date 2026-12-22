extends RefCounted
## Schiffe des Archipels als Low-Poly-Modelle: geschwungener Rumpf mit Spitzbug und Heckkastell, bauchiges Rahsegel in
## Volksfarbe, Wimpel am Masttopp. Den Rumpf nutzt auch der Händler (a_merchant.gd).
## Bug zeigt nach +z, Wasserlinie bei y = 0. Ohne schwarze Kanten; Facetten durch eine Normale je Fläche.

const Models = preload("res://scripts/archipel/a_models.gd")

const CREAM := Color("#f3e7cb")

static var _mats := {}


## Frachter des Spielers in Volksfarbe color, etwa 0,38 lang: hoher Mast mit großem, gewölbtem Segel samt Wappen,
## Heck mit Kajüte, Reling, Kisten und Fässer an Deck, Bugspriet. Holz in zwei Tönen.
static func ship(color: Color) -> Node3D:
	var n := Node3D.new()
	var light := Models.WOOD.lightened(0.1)
	hull(n, 0.38, 0.15, 0.06, Models.WOOD, Models.WOOD_DARK, light, 0.022)
	# Kajüte am Heck mit Dach und Fenster.
	Models.box(n, Vector3(0.1, 0.05, 0.075), light, Vector3(0, 0.05, -0.13))
	var roof := Models.roof(n, Vector3(0.115, 0.03, 0.085), Models.WOOD_DARK, Vector3(0, 0.1, -0.13))
	Models.box(n, Vector3(0.03, 0.022, 0.004), Color("#f4d58a"), Vector3(0, 0.065, -0.0925))
	# Mast, Rah, Segel mit Wappen, Wimpel, Bugspriet.
	Models.cyl(n, 0.009, 0.007, 0.37, 6, Models.WOOD_DARK, Vector3(0, 0.045, 0.02))
	Models.box(n, Vector3(0.25, 0.01, 0.01), Models.WOOD_DARK, Vector3(0, 0.375, 0.026))
	_sail(n, Vector3(0, 0.38, 0.03), 0.24, 0.22, 0.045, color, color, 0)
	_crest(n, Vector3(0, 0.275, 0.03 + 0.045 * 0.98 + 0.004), 0.048, color, 1.0)
	_crest(n, Vector3(0, 0.275, 0.03 + 0.045 * 0.98 - 0.004), 0.048, color, -1.0)
	_pennant(n, Vector3(0, 0.42, 0.02), 0.1, color)
	var sprit := Models.cyl(n, 0.006, 0.004, 0.1, 5, Models.WOOD_DARK, Vector3(0, 0.07, 0.2))
	sprit.rotation.x = 1.15
	# Ladung: zwei Kisten, zwei Fässer.
	Models.box(n, Vector3(0.042, 0.032, 0.042), Models.WOOD.lightened(0.2), Vector3(0.03, 0.05, -0.045))
	Models.box(n, Vector3(0.034, 0.026, 0.034), Models.WOOD.darkened(0.05), Vector3(-0.03, 0.05, -0.05))
	for x in [-0.032, 0.032]:
		Models.cyl(n, 0.017, 0.017, 0.032, 7, Color("#9b6a3f"), Vector3(x, 0.05, 0.085))
	# Zweites Segel bleibt als leerer Knoten, damit ältere Aufrufe es finden.
	var extra := Node3D.new()
	extra.name = "Segel"
	extra.visible = false
	n.add_child(extra)
	return n


# ---------------------------------------------------------------- Bauteile

## Rumpf: Spanten von hinten (Spiegel) nach vorn (Spitzbug), Deck in deck, obere Planke in band, Reling rail hoch.
static func hull(parent: Node3D, length: float, width: float, height: float, wood: Color, band: Color, deck: Color, rail := 0.0) -> void:
	# Spant: z-Anteil der Länge, halbe Breite, Höhe des Schandecks (Sprung zu Bug und Heck), Tiefe des Kiels.
	var frames := [[-0.5, 0.36, 1.25, 0.55], [-0.3, 0.47, 1.0, 0.85], [0.0, 0.5, 0.92, 1.0], [0.25, 0.42, 1.0, 0.9], [0.43, 0.22, 1.2, 0.6], [0.53, 0.0, 1.45, 0.2]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for f in frames:
		var z: float = f[0] * length
		var w: float = f[1] * width
		var top: float = f[2] * height
		var keel: float = -f[3] * height * 0.55
		# Schandeck, Knick der Bordwand, Kiel (links nach rechts).
		rings.append([Vector3(-w, top, z), Vector3(-w * 0.82, top * 0.45, z), Vector3(-w * 0.5, keel * 0.6, z), Vector3(0, keel, z),
			Vector3(w * 0.5, keel * 0.6, z), Vector3(w * 0.82, top * 0.45, z), Vector3(w, top, z)])
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for k in a.size() - 1:
			var c := band if k == 0 or k == a.size() - 2 else wood
			_quad(st, a[k], a[k + 1], b[k + 1], b[k], c)
	# Spiegel am Heck.
	var back: Array = rings[0]
	for k in range(1, back.size() - 1):
		_tri(st, back[0], back[k + 1], back[k], wood.darkened(0.08))
	# Deck etwas unter dem Schandeck.
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var da := Vector3(a[0].x * 0.9, a[0].y - 0.008, a[0].z)
		var db := Vector3(b[0].x * 0.9, b[0].y - 0.008, b[0].z)
		_quad(st, da, Vector3(-da.x, da.y, da.z), Vector3(-db.x, db.y, db.z), db, deck)
	# Reling: niedrige Brüstung auf dem Schandeck, außen und innen sichtbar.
	if rail > 0.0:
		for side in [0, rings[0].size() - 1]:
			for i in rings.size() - 1:
				var a: Vector3 = rings[i][side]
				var b: Vector3 = rings[i + 1][side]
				_quad(st, a, b, b + Vector3(0, rail, 0), a + Vector3(0, rail, 0), band.lightened(0.05))
		var l: Vector3 = rings[0][0]
		var r: Vector3 = rings[0][-1]
		_quad(st, l, r, r + Vector3(0, rail, 0), l + Vector3(0, rail, 0), band.lightened(0.05))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _vertex_mat()
	parent.add_child(mi)


## Wappen: heller Schild mit Raute in Volksfarbe, Breite 2·r, zeigt nach +z (face 1) oder -z (face -1).
static func _crest(parent: Node3D, at: Vector3, r: float, color: Color, face := 1.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector3(-r, r, 0), Vector3(r, r, 0), Vector3(r, -r * 0.2, 0), Vector3(0, -r * 1.25, 0), Vector3(-r, -r * 0.2, 0)]
	for k in range(1, pts.size() - 1):
		_tri(st, at + pts[0], at + pts[k], at + pts[k + 1], CREAM)
	var d := r * 0.5
	var c := at + Vector3(0, 0, 0.002 * face)
	_quad(st, c + Vector3(0, d, 0), c + Vector3(d * 0.8, 0, 0), c + Vector3(0, -d, 0), c + Vector3(-d * 0.8, 0, 0), color.darkened(0.15))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _vertex_mat()
	parent.add_child(mi)


## Rahsegel: w breit, h hoch, oben an top, nach vorn um belly gewölbt; Streifen in stripe (Anzahl stripes).
static func _sail(parent: Node3D, top: Vector3, w: float, h: float, belly: float, cloth: Color, stripe: Color, stripes: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 4
	var rows := 6
	var grid: Array = []
	for r in rows + 1:
		var row: Array = []
		var v := float(r) / rows
		for c in cols + 1:
			var u := float(c) / cols
			var bulge := sin(PI * u) * sin(PI * minf(1.0, v * 1.1)) * belly
			# Unten etwas schmaler, wie ein Segel im Wind.
			row.append(top + Vector3((u - 0.5) * w * (1.0 - 0.12 * v), -v * h, bulge))
		grid.append(row)
	for r in rows:
		var c_row := stripe if (stripes == 1 and r in [2, 3]) or (stripes == 2 and r in [1, 4]) else cloth
		c_row = c_row.darkened(0.04 * absf(r - rows * 0.5) / rows * 2.0)
		for c in cols:
			_quad(st, grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c], c_row)
			_quad(st, grid[r][c + 1], grid[r][c], grid[r + 1][c], grid[r + 1][c + 1], c_row.darkened(0.06))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _vertex_mat()
	parent.add_child(mi)


## Wimpel: schmales Dreieck am Masttopp, weht nach hinten (-z).
static func _pennant(parent: Node3D, at: Vector3, length: float, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := at + Vector3(0, 0.012, 0)
	var b := at - Vector3(0, 0.012, 0)
	var mid := at + Vector3(0.01, 0.0, -length * 0.5)
	var tip := at + Vector3(-0.004, -0.008, -length)
	_tri(st, a, b, mid, color)
	_tri(st, b, a, mid, color.darkened(0.08))
	_tri(st, mid, b, tip, color)
	_tri(st, b, mid, tip, color.darkened(0.08))
	_tri(st, a, mid, tip, color)
	_tri(st, mid, a, tip, color.darkened(0.08))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _vertex_mat()
	parent.add_child(mi)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(st, a, b, c, color)
	_tri(st, a, c, d, color)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	# Eine Normale je Dreieck: sichtbare Facetten wie bei den übrigen Modellen.
	var nrm := (c - a).cross(b - a).normalized()
	for p in [a, b, c]:
		st.set_color(color)
		st.set_normal(nrm)
		st.add_vertex(p)


static func _vertex_mat() -> StandardMaterial3D:
	if _mats.has("v"):
		return _mats.v
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.92
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats.v = m
	return m
