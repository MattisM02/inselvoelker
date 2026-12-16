extends SceneTree
## Bringt ein erzeugtes GLB auf die Konventionen aus scripts/view/board_view.gd:
## Ursprung in der Mitte der Unterseite, Breite über die Flachseiten = sqrt(3) * Kante * TILE_SCALE.
## Aufruf:
##   godot --headless --path . --script res://tools/normalize_glb.gd -- <eingabe.glb> <ausgabe.glb> [drehung_grad] [breite]
## Die optionale Drehung um Y richtet ein flach-oben-Sechseck spitz oben aus (meist 30 oder 90).
## breite: Zielbreite in X (Standard: ein ganzes Feld). Requisiten (deco_*) z. B. 0.32.
## Straßen: breite als "LxB" (z. B. 0.62x0.2) streckt auf genau L in X und B in Z;
## die Höhe folgt dem kleineren der beiden Faktoren, damit die Straße flach bleibt.

const TILE_SCALE := 0.975
## Größte Kantenlänge eingebetteter Texturen. Figuren sind im Bild nur ca. 30–80 px groß;
## 2048er-Texturen von Higgsfield kosten sonst je Modell 16 MB Speicher.
const MAX_TEX := 512


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Aufruf: -- <eingabe.glb> <ausgabe.glb> [drehung_grad] [breite]")
		quit(1)
		return
	var yaw := deg_to_rad(float(args[2])) if args.size() > 2 else 0.0
	var size_arg: String = args[3] if args.size() > 3 else ""
	var width := float(size_arg) if size_arg != "" else sqrt(3.0) * TILE_SCALE

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(args[0], state) != OK:
		push_error("Kann %s nicht lesen" % args[0])
		quit(1)
		return
	var model: Node3D = doc.generate_scene(state)
	var shrunk := _shrink_textures(model)
	model.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)

	var box := _bounds(model, model.transform)
	# Ohne Meshes (oder nur flache/leere) gibt es keine Größe: sonst Division durch null.
	# Straßen ("LxB") brauchen Ausdehnung in X und Z, sonst die maßgebliche Seite.
	var stretch := "x" in size_arg
	var base := maxf(box.size.x, box.size.z) if args.size() > 3 else box.size.x
	if base <= 0.0 or (stretch and (box.size.x <= 0.0 or box.size.z <= 0.0)):
		push_error("%s enthält keine Meshes mit Ausdehnung – nichts zu normalisieren." % args[0])
		model.free()
		quit(1)
		return
	# Felder über die Breite in X, Requisiten über die größere Grundfläche.
	var s := width / base
	var sv := Vector3.ONE * s
	if stretch:
		var lb := size_arg.split("x")
		var sx := float(lb[0]) / box.size.x
		var sz := float(lb[1]) / box.size.z
		sv = Vector3(sx, minf(sx, sz), sz)
	var c := box.get_center()
	var root := Node3D.new()
	root.name = args[1].get_file().get_basename()
	root.add_child(model)
	model.owner = root
	_own(model, root)
	model.transform = Transform3D(Basis.from_scale(sv), -Vector3(c.x, box.position.y, c.z) * sv) * model.transform

	var out := GLTFDocument.new()
	var out_state := GLTFState.new()
	out.append_from_scene(root, out_state)
	var err := out.write_to_filesystem(out_state, args[1])
	var b := _bounds(root, Transform3D.IDENTITY)
	print("%s: Faktor %s, Maße %s, Texturen verkleinert %d, Fehler %d" % [args[1], sv, b.size, shrunk, err])
	root.free()  # sonst meldet Godot beim Beenden Speicherlecks
	quit(err)


## Verkleinert alle Albedo-Texturen über MAX_TEX auf MAX_TEX (Seitenverhältnis bleibt). Gibt die Anzahl zurück.
func _shrink_textures(n: Node) -> int:
	var done := {}  # Originaltextur -> verkleinerte, damit geteilte Texturen überall ersetzt werden
	var meshes := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.push_front(n)
	for mi in meshes:
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if not (mat is BaseMaterial3D):
				continue
			var bm := mat as BaseMaterial3D
			var tex := bm.albedo_texture
			if tex == null:
				continue
			if done.has(tex):
				bm.albedo_texture = done[tex]
				continue
			if maxi(tex.get_width(), tex.get_height()) <= MAX_TEX:
				continue
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			var k := float(MAX_TEX) / maxi(img.get_width(), img.get_height())
			img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
			var small := ImageTexture.create_from_image(img)
			bm.albedo_texture = small
			done[tex] = small
	return done.size()


## Umhüllender Quader aller Meshes, im Raum des Startknotens.
func _bounds(n: Node, xf: Transform3D) -> AABB:
	var box := AABB()
	var first := true
	var stack := [[n, xf]]
	while stack:
		var e = stack.pop_back()
		var node: Node = e[0]
		var t: Transform3D = e[1]
		if node is Node3D and node != n:
			t = t * node.transform
		if node is MeshInstance3D and node.mesh:
			var a: AABB = t * node.mesh.get_aabb()
			box = a if first else box.merge(a)
			first = false
		for ch in node.get_children():
			stack.append([ch, t])
	return box


func _own(n: Node, owner_node: Node) -> void:
	for ch in n.get_children():
		ch.owner = owner_node
		_own(ch, owner_node)
