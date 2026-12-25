extends "res://tools/aufbau_umgebung_bogen.gd"
## Nahe Kontaktbögen für Grafik Runde 2: je vier Bäume groß im Bild, die Felsen und die Bodendecker aus der Nähe.
## Beschriftung als Streifen UNTER dem Bild.
## godot --audio-driver Dummy --screen 1 --path . res://tools/aufbau_grafik2_bogen.tscn -- --ordner=entwuerfe/aufbau_grafik2/<name>


func _ready() -> void:
	_schrift = load(SCHRIFT) if ResourceLoader.exists(SCHRIFT) else null
	add_child(Stimmung.new())
	kamera = Camera3D.new()
	kamera.fov = 38.0
	kamera.far = 600.0
	add_child(kamera)
	var ordner := "entwuerfe/aufbau_grafik2"
	var nur: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ordner="):
			ordner = a.trim_prefix("--ordner=")
		elif a.begins_with("--nur="):
			nur = Array(a.trim_prefix("--nur=").split(","))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://").path_join(ordner))
	var saetze := {
		"nah_baeume_a": [_baeume_nah.bind(0), "Nah: Tanne, Laubbaum, Birke, junge Tanne"],
		"nah_baeume_b": [_baeume_nah.bind(4), "Nah: Kiefer, Eiche, Fichte, Ahorn"],
		"nah_felsen": [_felsen_nah, "Nah: Erzfels in zwei Formen (voll, angebrochen) – vorn Findlinge und Lesesteine"],
		"nah_decker": [_decker_nah, "Nah: Büsche, Blumen, Gräser, Farne, Heidekraut, Pilze, Totholz, Jungbäume"],
	}
	for name in saetze:
		if not nur.is_empty() and not nur.has(name):
			continue
		_neu()
		(saetze[name][0] as Callable).call()
		await _warte(0.4)
		await _speichere(await _foto(), saetze[name][1], ordner.path_join("%s.png" % name))
	get_tree().quit()


func _baeume_nah(ab: int) -> void:
	_boden(F.BODEN["wald"])
	for k in 4:
		_stelle(P.mesh("tree", P.VOLL, ab + k), Vector3((k - 1.5) * 4.6, 0, 0), 0.5)
	_blick(Vector3(0, 3.0, 0), 19.0, 26.0)


func _felsen_nah() -> void:
	_boden(F.BODEN["fels"])
	for v in P.varianten("rock"):
		_stelle(P.mesh("rock", P.VOLL, v), Vector3(-5.2 + v * 3.6, 0, -1.0), 0.4)
		_stelle(P.mesh("rock", P.HALB, v), Vector3(1.9 + v * 3.4, 0, -1.0), 0.4)
	for v in P.varianten("findling"):
		_stelle(P.mesh("findling", 0, v), Vector3(-4.4 + v * 3.2, 0, 2.6), 0.6)
	for v in P.varianten("stein"):
		_stelle(P.mesh("stein", 0, v), Vector3(1.0 + v * 1.5, 0, 2.8), 0.3)
	_blick(Vector3(0, 0.6, 0.6), 13.5, 34.0)


func _decker_nah() -> void:
	_boden(F.BODEN["wiese"])
	var reihen: Array = ["busch", "blume", "gras", "farn", "heidekraut", "pilz", "totholz", "jungbaum"]
	var x := -6.4
	var z := -1.6
	for art in reihen:
		for v in P.varianten(art):
			_stelle(P.mesh(art, 0, v), Vector3(x, 0, z), 0.4)
			x += 1.55 if art != "totholz" else 2.6
			if x > 6.6:
				x = -6.4
				z += 2.0
	_blick(Vector3(0, 0.4, 1.0), 13.0, 36.0)
