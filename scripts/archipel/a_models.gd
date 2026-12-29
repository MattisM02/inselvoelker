extends RefCounted
## Low-Poly-Formen aus dem Code für den Testmodus Archipel: Produktionsgebäude, Werkstätten, Hafen,
## Schiff, Handelsposten, Monumente. Keine erzeugten Assets, 0 Credits.
## Stil: sichtbare Facetten, Pastell, matt, ohne Konturen. Maße in Feld-Einheiten (Kantenlänge 1).
## Nur Dach, Fahne und Segel tragen die Volksfarbe.

const WOOD := Color("#8a6444")
const WOOD_DARK := Color("#5e432c")
const PLASTER := Color("#eadfc6")
const STONE := Color("#a8a59c")
const STONE_DARK := Color("#7d7b74")
const ROOF := Color("#a8583f")
const THATCH := Color("#cfae6a")
const CLAY := Color("#b0705a")
const LEAF := Color("#5b7446")
const LEAF_LIGHT := Color("#86a05f")
const WOOL_WHITE := Color("#f2ead6")
const SAIL := Color("#f1e4c6")
const FIRE := Color("#ffb347")
const GOODS_COLORS: Array[Color] = [
	Color("#3f6b37"), Color("#a35a3a"), Color("#a9c083"), Color("#d8b96c"), Color("#7f868e"),
	Color("#b98a55"), Color("#c26a4a"), Color("#d9cfe8"), Color("#c99a4e"), Color("#b9b6ad"),
]

static var _mats := {}
static var _meshes := {}
static var _arrays := {}  # Netz -> seine Ecken, siehe arrays()


static func mat(color: Color, emission := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f" % [color.to_html(), emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.92
	m.metallic = 0.0
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


## Macht aus einer Grundform ein Netz mit einer Normale je Fläche (sichtbare Facetten).
static func _flat(key: String, source: Mesh) -> Mesh:
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.create_from(source, 0)
	st.deindex()
	st.generate_normals()
	var out := st.commit()
	_meshes[key] = out
	_arrays[out] = st.commit_to_arrays()
	return out


## Ecken einer gemeinsamen Grundform (nur lesen). Mesh.surface_get_arrays holt sie von der Grafikkarte und wartet
## dafür rund 1 ms auf sie; ein Monument besteht aus bis zu 50 Teilen. Darum wird jede Form nur einmal gelesen.
static func arrays(mesh: Mesh) -> Array:
	if not _arrays.has(mesh):
		_arrays[mesh] = mesh.surface_get_arrays(0)
	return _arrays[mesh]


static func _inst(mesh: Mesh, color: Color, pos: Vector3, parent: Node3D, emission := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, emission)
	mi.position = pos
	parent.add_child(mi)
	return mi


## Quader; pos ist die Mitte der Unterseite.
static func box(parent: Node3D, size: Vector3, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var key := "box"
	if not _meshes.has(key):
		_meshes[key] = BoxMesh.new()
	var mi := _inst(_meshes[key], color, pos + Vector3(0, size.y * 0.5, 0), parent)
	mi.scale = size
	return mi


## Satteldach; pos ist die Mitte der Unterseite, der First läuft entlang z.
static func roof(parent: Node3D, size: Vector3, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var key := "roof"
	if not _meshes.has(key):
		var p := PrismMesh.new()
		_meshes[key] = p
	var mi := _inst(_meshes[key], color, pos + Vector3(0, size.y * 0.5, 0), parent)
	mi.scale = size
	return mi


## Zylinder oder Kegelstumpf mit sichtbaren Facetten; pos ist die Mitte der Unterseite.
static func cyl(parent: Node3D, r_bottom: float, r_top: float, h: float, sides: int, color: Color, pos := Vector3.ZERO, emission := 0.0) -> MeshInstance3D:
	var key := "cyl%d|%.3f" % [sides, r_top / maxf(0.001, r_bottom)]
	if not _meshes.has(key):
		var c := CylinderMesh.new()
		c.radial_segments = sides
		c.rings = 1
		c.bottom_radius = 1.0
		c.top_radius = r_top / maxf(0.001, r_bottom)
		c.height = 1.0
		_flat(key, c)
	var mi := _inst(_meshes[key], color, pos + Vector3(0, h * 0.5, 0), parent, emission)
	mi.scale = Vector3(r_bottom, h, r_bottom)
	return mi


## Facettierte Kugel (Baumkrone, Wolke, Schaf).
static func ball(parent: Node3D, radius: Vector3, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var key := "ball"
	if not _meshes.has(key):
		var s := SphereMesh.new()
		s.radial_segments = 7
		s.rings = 4
		s.radius = 1.0
		s.height = 2.0
		_flat(key, s)
	var mi := _inst(_meshes[key], color, pos, parent)
	mi.scale = radius
	return mi


static func flag(parent: Node3D, color: Color, pos: Vector3, h := 0.16) -> void:
	box(parent, Vector3(0.012, h, 0.012), WOOD_DARK, pos)
	box(parent, Vector3(0.07, 0.045, 0.008), color, pos + Vector3(0.04, h - 0.05, 0))


static func _house(parent: Node3D, w: float, d: float, h: float, wall: Color, roof_color: Color, pos := Vector3.ZERO) -> void:
	box(parent, Vector3(w, h, d), wall, pos)
	roof(parent, Vector3(w * 1.16, h * 0.75, d * 1.12), roof_color, pos + Vector3(0, h, 0))


## Stufe am Modell: größer, ab Stufe 2 Anbau, ab Stufe 3 Fahne in Volksfarbe.
static func _level_extras(n: Node3D, level: int, color: Color, wall: Color) -> void:
	if level >= 2:
		_house(n, 0.09, 0.09, 0.06, wall, color, Vector3(0.12, 0, 0.03))
	if level >= 3:
		flag(n, color, Vector3(-0.1, 0, -0.06), 0.24)
	n.scale = Vector3.ONE * (1.0 + 0.12 * (level - 1))


## Produktionsgebäude je Rohstoff (0 Sägemühle, 1 Lehmgrube, 2 Schäferei, 3 Bauernhof, 4 Stollen).
static func prod_building(res: int, level: int, color: Color) -> Node3D:
	var n := Node3D.new()
	match res:
		0:
			_house(n, 0.15, 0.13, 0.09, WOOD, color)
			# Stammstapel und Sägerad.
			for i in 3:
				var log := cyl(n, 0.022, 0.022, 0.14, 6, WOOD_DARK, Vector3(-0.13, 0.022 + (0.04 if i == 2 else 0.0), -0.02 + i * 0.04 - (0.02 if i == 2 else 0.0)))
				log.rotation.z = PI * 0.5
				log.position.y = 0.022 + (0.038 if i == 2 else 0.0)
			var wheel := cyl(n, 0.05, 0.05, 0.015, 8, STONE, Vector3(0.0, 0.04, 0.075))
			wheel.rotation.x = PI * 0.5
		1:
			cyl(n, 0.13, 0.1, 0.035, 7, CLAY)
			cyl(n, 0.07, 0.05, 0.04, 7, CLAY.darkened(0.25), Vector3(0, 0.005, 0))
			_house(n, 0.09, 0.08, 0.07, PLASTER, color, Vector3(0.1, 0, -0.06))
			box(n, Vector3(0.05, 0.03, 0.035), CLAY.lightened(0.1), Vector3(-0.1, 0, 0.07))
		2:
			_house(n, 0.14, 0.11, 0.07, WOOD, color)
			for i in 2:
				var x := -0.12 + i * 0.07
				ball(n, Vector3(0.03, 0.025, 0.038), WOOL_WHITE, Vector3(x, 0.035, 0.09))
				ball(n, Vector3(0.014, 0.014, 0.014), WOOD_DARK, Vector3(x, 0.045, 0.125))
			box(n, Vector3(0.2, 0.012, 0.01), WOOD_DARK, Vector3(-0.06, 0.03, 0.14))
		3:
			_house(n, 0.16, 0.13, 0.09, ROOF.lightened(0.1), color)
			cyl(n, 0.035, 0.035, 0.14, 7, PLASTER, Vector3(0.12, 0, -0.03))
			cyl(n, 0.04, 0.005, 0.04, 7, THATCH, Vector3(0.12, 0.14, -0.03))
			for i in 2:
				cyl(n, 0.022, 0.008, 0.045, 6, THATCH, Vector3(-0.12, 0, -0.04 + i * 0.07))
		_:
			# Stollen: Fels mit dunklem Eingang und Stützbalken.
			# Eine flache Seite nach vorn, sonst ragt eine Felskante durch den Eingang.
			cyl(n, 0.13, 0.05, 0.14, 6, STONE).rotation.y = PI / 6.0
			cyl(n, 0.08, 0.03, 0.09, 5, STONE_DARK, Vector3(0.1, 0, -0.04))
			box(n, Vector3(0.06, 0.07, 0.02), Color("#2b241d"), Vector3(0, 0, 0.106))
			box(n, Vector3(0.08, 0.014, 0.03), WOOD, Vector3(0, 0.07, 0.106))
			box(n, Vector3(0.012, 0.07, 0.03), WOOD, Vector3(-0.035, 0, 0.106))
			box(n, Vector3(0.012, 0.07, 0.03), WOOD, Vector3(0.035, 0, 0.106))
			flag(n, color, Vector3(0.0, 0.12, 0.0), 0.1)
	_level_extras(n, level, color, PLASTER)
	return n


## Werkstatt je Rohstoff (0 Zimmerei, 1 Ziegelei, 2 Weberei, 3 Backhaus, 4 Steinmetz): Haus mit Schornstein
## und einem Zeichen der Ware davor. Je Stufe ein Schornstein mehr.
static func workshop(raw: int, level: int, color: Color) -> Node3D:
	var n := Node3D.new()
	var wall: Color = [WOOD, CLAY.lightened(0.15), PLASTER, PLASTER.darkened(0.06), STONE][raw]
	_house(n, 0.17, 0.13, 0.1, wall, color)
	for i in level:
		box(n, Vector3(0.03, 0.11, 0.03), STONE_DARK, Vector3(-0.05 + i * 0.05, 0.1, -0.03))
	var ware: Color = GOODS_COLORS[5 + raw]
	match raw:
		0:
			for i in 3:
				box(n, Vector3(0.13, 0.012, 0.035), ware, Vector3(0, 0.012 * i, 0.11))
		1:
			for i in 3:
				box(n, Vector3(0.04, 0.025, 0.03), ware, Vector3(-0.045 + i * 0.045, 0, 0.11))
			box(n, Vector3(0.04, 0.025, 0.03), ware, Vector3(0, 0.025, 0.11))
		2:
			var roll := cyl(n, 0.025, 0.025, 0.1, 7, ware, Vector3(0, 0.03, 0.11))
			roll.rotation.z = PI * 0.5
			roll.position.y = 0.03
		3:
			for i in 2:
				ball(n, Vector3(0.03, 0.02, 0.022), ware, Vector3(-0.035 + i * 0.07, 0.02, 0.11))
			cyl(n, 0.05, 0.04, 0.06, 7, STONE, Vector3(0.12, 0, 0.02))
		_:
			box(n, Vector3(0.07, 0.05, 0.05), ware, Vector3(-0.03, 0, 0.11))
			box(n, Vector3(0.045, 0.035, 0.04), ware.darkened(0.08), Vector3(0.05, 0, 0.115))
	n.scale = Vector3.ONE * (1.0 + 0.1 * (level - 1))
	return n


## Einfaches Dorf (falls kein Modell des Volks geladen werden kann).
static func village(color: Color) -> Node3D:
	var n := Node3D.new()
	cyl(n, 0.2, 0.2, 0.03, 8, WOOL_WHITE)
	_house(n, 0.16, 0.14, 0.12, PLASTER, color, Vector3(-0.04, 0.03, 0))
	_house(n, 0.1, 0.1, 0.08, WOOD, color, Vector3(0.1, 0.03, 0.05))
	return n


## Hafen: Steg ins Meer mit Pollern, Fass und Wimpel in Volksfarbe. Der Steg zeigt nach +z.
static func harbor(color: Color) -> Node3D:
	var n := Node3D.new()
	box(n, Vector3(0.12, 0.02, 0.5), WOOD, Vector3(0, 0.03, 0.25))
	box(n, Vector3(0.34, 0.02, 0.12), WOOD, Vector3(0, 0.03, 0.5))
	for x in [-0.15, 0.15]:
		cyl(n, 0.018, 0.018, 0.1, 6, WOOD_DARK, Vector3(x, -0.02, 0.5))
	for z in [0.12, 0.34]:
		cyl(n, 0.014, 0.014, 0.07, 6, WOOD_DARK, Vector3(0.05, -0.02, z))
	cyl(n, 0.03, 0.03, 0.05, 7, WOOD_DARK, Vector3(-0.1, 0.05, 0.5))
	flag(n, color, Vector3(0.12, 0.05, 0.5), 0.2)
	return n


## Frachter: Rumpf, Mast, Segel in Volksfarbe. Bug zeigt nach +z.
static func ship(color: Color) -> Node3D:
	var n := Node3D.new()
	box(n, Vector3(0.11, 0.045, 0.26), WOOD, Vector3(0, 0.0, 0))
	var bow := roof(n, Vector3(0.11, 0.09, 0.045), WOOD, Vector3(0, 0, 0.0))
	bow.rotation.x = PI * 0.5
	bow.position = Vector3(0, 0.0225, 0.17)
	box(n, Vector3(0.09, 0.02, 0.2), WOOD_DARK, Vector3(0, 0.045, 0))
	box(n, Vector3(0.014, 0.24, 0.014), WOOD_DARK, Vector3(0, 0.045, 0.02))
	box(n, Vector3(0.15, 0.13, 0.012), SAIL, Vector3(0, 0.12, 0.03))
	box(n, Vector3(0.15, 0.03, 0.014), color, Vector3(0, 0.22, 0.03))
	box(n, Vector3(0.05, 0.03, 0.05), GOODS_COLORS[5], Vector3(0, 0.065, -0.07))
	# Zweites Segel am Vormast: nur sichtbar, wenn das Schiff eines bekommen hat (1 Tuch).
	var extra := Node3D.new()
	extra.name = "Segel"
	extra.visible = false
	n.add_child(extra)
	box(extra, Vector3(0.012, 0.19, 0.012), WOOD_DARK, Vector3(0, 0.045, 0.125))
	box(extra, Vector3(0.12, 0.1, 0.012), SAIL, Vector3(0, 0.1, 0.135))
	box(extra, Vector3(0.12, 0.022, 0.014), color, Vector3(0, 0.178, 0.135))
	return n


## Handelsposten: Marktstand mit gestreifter Markise in Volksfarbe.
static func post(color: Color) -> Node3D:
	var n := Node3D.new()
	box(n, Vector3(0.16, 0.05, 0.09), WOOD, Vector3(0, 0, 0))
	for x in [-0.07, 0.07]:
		box(n, Vector3(0.012, 0.14, 0.012), WOOD_DARK, Vector3(x, 0, -0.04))
	var awning := box(n, Vector3(0.19, 0.012, 0.13), color, Vector3(0, 0.13, 0))
	awning.rotation.x = 0.35
	box(n, Vector3(0.04, 0.03, 0.04), GOODS_COLORS[3], Vector3(-0.04, 0.05, 0))
	box(n, Vector3(0.04, 0.03, 0.04), GOODS_COLORS[1], Vector3(0.04, 0.05, 0))
	return n


## Sockel eines Bauplatzes (helle Steinplatte), damit freie und belegte Plätze im Feld lesbar sind.
static func slot_pad(free: bool) -> Node3D:
	var n := Node3D.new()
	cyl(n, 0.17, 0.17, 0.012, 8, Color("#e6dcc0") if free else Color("#d8ccac"))
	return n


## Monument des Volks in der Stufe 0–3 (0 = Bauplatz mit Gerüst). Etwa 0,5 breit.
static func monument(people: String, stage: int, color: Color) -> Node3D:
	var n := Node3D.new()
	cyl(n, 0.3, 0.32, 0.03, 8, Color("#e6dcc0"))
	if stage <= 0:
		# Bauplatz: Pfosten und ein Stapel Steine.
		for x in [-0.12, 0.12]:
			for z in [-0.12, 0.12]:
				box(n, Vector3(0.016, 0.16, 0.016), WOOD_DARK, Vector3(x, 0.03, z))
		box(n, Vector3(0.1, 0.04, 0.07), STONE, Vector3(0, 0.03, 0))
		return n
	match people:
		"bergvolk":
			# Bergfried: Turm aus Quadern, wächst Geschoss um Geschoss, zuletzt Zinnen und Fahne.
			box(n, Vector3(0.3, 0.2, 0.3), STONE, Vector3(0, 0.03, 0))
			box(n, Vector3(0.07, 0.1, 0.02), Color("#2b241d"), Vector3(0, 0.03, 0.15))
			if stage >= 2:
				box(n, Vector3(0.25, 0.22, 0.25), STONE.lightened(0.06), Vector3(0, 0.23, 0))
			if stage >= 3:
				box(n, Vector3(0.3, 0.05, 0.3), STONE_DARK, Vector3(0, 0.45, 0))
				for x in [-0.12, 0.0, 0.12]:
					for z in [-0.12, 0.12]:
						box(n, Vector3(0.05, 0.05, 0.05), STONE, Vector3(x, 0.5, z))
				for z in [0.0]:
					for x in [-0.12, 0.12]:
						box(n, Vector3(0.05, 0.05, 0.05), STONE, Vector3(x, 0.5, z))
				roof(n, Vector3(0.2, 0.12, 0.2), color, Vector3(0, 0.5, 0))
				flag(n, color, Vector3(0, 0.6, 0), 0.2)
		"waldlaeufer":
			# Baumhalle: Halle unter einem alten Baum, der mit jeder Stufe größer wird.
			_house(n, 0.34, 0.24, 0.12, WOOD, color, Vector3(0.04, 0.03, 0.06))
			cyl(n, 0.05, 0.035, 0.26 + 0.1 * stage, 6, WOOD_DARK, Vector3(-0.12, 0.03, -0.1))
			ball(n, Vector3(0.14, 0.11, 0.14) * (0.8 + 0.25 * stage), LEAF, Vector3(-0.12, 0.3 + 0.12 * stage, -0.1))
			if stage >= 2:
				ball(n, Vector3(0.1, 0.08, 0.1) * (0.8 + 0.2 * stage), LEAF_LIGHT, Vector3(0.02, 0.3 + 0.1 * stage, -0.14))
				_house(n, 0.14, 0.12, 0.08, WOOD.lightened(0.1), color, Vector3(-0.16, 0.03, 0.14))
			if stage >= 3:
				ball(n, Vector3(0.12, 0.09, 0.12), LEAF_LIGHT, Vector3(-0.22, 0.52, -0.04))
				for i in 3:
					ball(n, Vector3(0.015, 0.015, 0.015), FIRE, Vector3(-0.1 + i * 0.09, 0.2, 0.2))
				flag(n, color, Vector3(0.18, 0.2, 0.06), 0.2)
		"handelsliga":
			# Großes Kontor: Markthalle, dann Obergeschoss, zuletzt Kran und Fahnen.
			box(n, Vector3(0.42, 0.13, 0.26), PLASTER, Vector3(0, 0.03, 0))
			for i in 4:
				box(n, Vector3(0.03, 0.13, 0.27), WOOD_DARK, Vector3(-0.18 + i * 0.12, 0.03, 0))
			if stage < 2:
				roof(n, Vector3(0.46, 0.1, 0.3), color, Vector3(0, 0.16, 0))
			if stage >= 2:
				box(n, Vector3(0.38, 0.1, 0.24), PLASTER.darkened(0.05), Vector3(0, 0.16, 0))
				roof(n, Vector3(0.44, 0.13, 0.28), color, Vector3(0, 0.26, 0))
			if stage >= 3:
				box(n, Vector3(0.02, 0.34, 0.02), WOOD_DARK, Vector3(0.24, 0.03, 0.12))
				var arm := box(n, Vector3(0.2, 0.018, 0.018), WOOD_DARK, Vector3(0.2, 0.36, 0.12))
				arm.rotation.z = 0.25
				box(n, Vector3(0.05, 0.05, 0.05), GOODS_COLORS[5], Vector3(0.12, 0.2, 0.12))
				flag(n, color, Vector3(-0.15, 0.36, 0), 0.16)
				flag(n, color, Vector3(0.08, 0.36, 0), 0.16)
		_:
			# Leuchtturm: weiß-blau gebändert, zuletzt Laterne mit Feuer.
			var bands := [0, 1] if stage == 1 else ([0, 1, 2, 3] if stage == 2 else [0, 1, 2, 3, 4])
			var y := 0.03
			var r := 0.15
			for i in bands:
				var h := 0.11
				cyl(n, r, r - 0.014, h, 8, WOOL_WHITE if i % 2 == 0 else color, Vector3(0, y, 0))
				y += h
				r -= 0.014
			if stage >= 3:
				cyl(n, r + 0.04, r + 0.04, 0.02, 8, STONE_DARK, Vector3(0, y, 0))
				cyl(n, r * 0.75, r * 0.75, 0.07, 6, FIRE, Vector3(0, y + 0.02, 0), 2.5)
				cyl(n, r + 0.03, 0.01, 0.08, 8, color, Vector3(0, y + 0.09, 0))
			_house(n, 0.12, 0.1, 0.07, PLASTER, color, Vector3(0.19, 0.03, 0.04))
	return n
