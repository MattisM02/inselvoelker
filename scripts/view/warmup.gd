extends Node3D
## Vorwärmen beim Partiestart (zählt als Ladezeit): Jede Figur, jede Markierung und der Sturm werden
## einmal unter dem Brett gezeichnet, damit Shader und Pipelines kompiliert sind, bevor sie im Spiel
## zum ersten Mal erscheinen. Danach entfernt sich der Knoten selbst.
## Nutzt die Bausteine von board_view.gd, damit die Materialien genau dieselben sind.

const FRAMES := 3

var _frames := 0


## Legt die Vorwärm-Figuren unter das Brett von view; game liefert die Spieler.
static func start(view, game) -> Node3D:
	var w = load("res://scripts/view/warmup.gd").new()
	w.name = "Warmup"
	view.add_child(w)
	w._fill(view, game)
	return w


func _fill(view, game) -> void:
	if game == null or game.board == null:
		return
	var v0 := 0
	var e0 := 0
	var h0 := _land_hex(game)
	# Unter der Landmasse: wird gezeichnet (und kompiliert), ist aber verdeckt.
	var below := Vector3(0, -0.6, 0)
	var col: Color = view._player_color(0)
	# Figuren je Volk zweimal einzeln (wie beim Fallen) und zweimal zusammengefasst (MultiMesh wie im Spiel).
	var single := Node3D.new()
	var batched := Node3D.new()
	add_child(single)
	add_child(batched)
	for p in game.players.size():
		for parent in [single, single, batched, batched]:
			var road: Node3D = view._make_road(e0, p)
			road.position += below
			parent.add_child(road)
			for city in [false, true]:
				var b: Node3D = view._make_building(p, city)
				b.position = view.world_pos("vertex", v0) + below
				parent.add_child(b)
	view._batch(batched, self)
	var storm: Node3D = view._instance("storm", Callable(view, "_make_storm"))
	if storm != null:
		storm.position = view.world_pos("hex", h0) + below
		add_child(storm)
	# Konfetti der Siegfeier (CPUParticles3D mit Vertex-Farbe).
	var confetti := CPUParticles3D.new()
	confetti.mesh = load("res://scripts/view/victory_fx.gd").burst_mesh()
	confetti.amount = 2
	confetti.position = view.world_pos("hex", h0) + below
	add_child(confetti)
	# Platzwahl: Markierungen (Glas) und die hervorgehobene Auswahl je Art.
	for kind in ["vertex", "edge", "hex"]:
		var id: int = h0 if kind == "hex" else (v0 if kind == "vertex" else e0)
		var m := MeshInstance3D.new()
		m.mesh = view.marker_mesh(kind)
		m.material_override = view._glass(col, 0.75, 0.0)
		m.position = view.world_pos(kind, id) + below
		add_child(m)
		_add_selected(view, kind, id, col, below)


## Baut die Auswahl-Hervorhebung mit board_view._build_selected und hängt sie hierher um;
## der Auswahl-Zustand des Bretts bleibt dabei unverändert.
func _add_selected(view, kind: String, id: int, col: Color, below: Vector3) -> void:
	var saved := [view._target_kind, view._target_color, view._selected, view._selected_node]
	view._selected_node = null
	view._target_kind = kind
	view._target_color = col
	view._selected = id
	view._build_selected()
	var node: Node3D = view._selected_node
	view._target_kind = saved[0]
	view._target_color = saved[1]
	view._selected = saved[2]
	view._selected_node = saved[3]
	if node == null:
		return
	node.get_parent().remove_child(node)
	node.position += below
	add_child(node)


func _land_hex(game) -> int:
	for i in game.board.hexes.size():
		if game.board.hexes[i].land:
			return i
	return 0


func _process(_delta: float) -> void:
	_frames += 1
	if _frames > FRAMES:
		queue_free()
