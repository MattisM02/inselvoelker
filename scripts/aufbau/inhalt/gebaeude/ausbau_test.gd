extends Node
## Aufbau-Inhalt, Gebäude: Test der Ausbau-Stufen. Lädt nur die Demo der Ausbau-Stufen (demo_ausbau.tscn) und die
## Bibliothek, prüft jede Stufe jedes aufwertbaren Typs (ausbau_pruefung.gd).
## Aufruf: godot --headless --audio-driver Dummy --path . res://scripts/aufbau/inhalt/gebaeude/ausbau_test.tscn
## Mit „-- --werte“ druckt er je Typ und Stufe Höhe, Dreiecke und Ausdehnung.

const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")
const Pruefung = preload("res://scripts/aufbau/inhalt/gebaeude/ausbau_pruefung.gd")

var _fails := 0
var _checks := 0


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)  # i18n: aus


func _ready() -> void:
	var demo: Node3D = (load("res://scripts/aufbau/inhalt/gebaeude/demo_ausbau.tscn") as PackedScene).instantiate()  # i18n: aus
	add_child(demo)
	for i in 3:
		await get_tree().process_frame
	var soll := 0
	for typ in Gebaeude.Ausbau.STUFEN:
		soll += Gebaeude.max_ausbau(typ)
	check(demo.gebaeude.size() == soll, "Demo zeigt jede Ausbau-Stufe jedes Typs (%d von %d)" % [demo.gebaeude.size(), soll])  # i18n: aus
	check(demo.typen.size() == Gebaeude.Ausbau.STUFEN.size(), "Demo hat je Typ eine Reihe")  # i18n: aus
	for i in demo.typen.size():
		demo.zeige(i)
	await get_tree().process_frame
	Pruefung.pruefe(check)
	if OS.get_cmdline_user_args().has("--werte"):  # i18n: aus
		_werte()
	print("Gebäude-Ausbau: %d Prüfungen, %d Fehler" % [_checks, _fails])  # i18n: aus
	get_tree().quit(1 if _fails > 0 else 0)


func _werte() -> void:
	var col: Color = Gebaeude.VOELKER.handelsliga
	for typ in Gebaeude.Ausbau.STUFEN:
		var zeile := "%-15s r %.1f" % [typ, Gebaeude.radius(typ)]  # i18n: aus
		for stufe in range(1, Gebaeude.max_ausbau(typ) + 1):
			var m := Gebaeude.mesh_ausbau(typ, col, stufe) as ArrayMesh
			var box := m.get_aabb()
			var weit := maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))
			zeile += "  | %d: %.1f hoch, %d Dreiecke, bis %.2f" % [stufe, box.end.y, m.surface_get_array_len(0) / 3, weit]  # i18n: aus
			if Pruefung.TURMFUSS.has(typ):
				zeile += ", Fuß %.2f" % Pruefung.mauerbreite(m)  # i18n: aus
		print(zeile)
