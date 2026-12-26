extends "res://tools/dorf_shots.gd"
## Aufbau NEU, Boden: dieselben Standbilder des Bodens bei Tag, Dämmerung und Nacht (klar und Regen), weit, mittel
## und nah – für Vorher/Nachher-Vergleiche des Boden-Looks (scripts/dorf/look.gd, look_boden.gdshader).
## Aufruf (Fenster, Zweitbildschirm):
##   godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_boden_shots.tscn -- --out=<ordner>
## Bogen mit Beschriftung unter dem Bild und Messwerte: tools/dorf_boden_bogen.py.

## Blicke: Name, Versatz zum Dorfplatz, Drehung, Neigung, Abstand.
const BLICKE: Array = [
	["weit", Vector2(0, 0), 0.6, 62.0, 140.0],
	["flach", Vector2(0.5, 1.5), 0.75, 40.0, 90.0],
	["dorf", Vector2(0.5, 1.5), 0.75, 52.0, 58.0],
	["nah", Vector2(1, 2), 3.6, 40.0, 30.0],
]
## Zeiten: Name, Stunde, Wetter.
const ZEITEN: Array = [
	["tag", 12.5, "klar"],
	["regen", 12.5, "regen"],
	["abend", 20.3, "klar"],
	["mondaufgang", 21.6, "klar"],
	["nacht", 0.5, "klar"],
	["nacht_regen", 0.5, "regen"],
]


func _run() -> void:
	get_window().size = Vector2i(1600, 900)
	print("boden: renderer=%s stufe=%s" % [RenderingServer.get_current_rendering_method(), scr.world.look.stufe])
	# Wolkenschatten wandern mit der echten Zeit: für gleiche Vorher-/Nachher-Bilder aus.
	scr.world.wetter.wolken.schatten = false
	var s: Vector2 = game.players[0].start
	game.players[0].res = [60, 40, 20, 20, 10]
	_build("huette", s + Vector2(7, 3), 1)
	_forward(22.0)
	_build("huette", s + Vector2(-7, 5), 7)
	_forward(40.0)
	var nur := ""
	for a in OS.get_cmdline_user_args():
		# Versuche: einzelne Werte des Boden-Materials überschreiben (--p:relief=0), nur eine Zeit (--nur=nacht).
		if a.begins_with("--p:"):
			scr.world.look.boden_material.set_shader_parameter(a.trim_prefix("--p:").get_slice("=", 0), float(a.get_slice("=", 1)))
		elif a.begins_with("--nur="):
			nur = a.get_slice("=", 1)
		elif a == "--boden_schatten=0":
			scr.world.look.boden.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in ZEITEN:
		if nur != "" and not str(z[0]).begins_with(nur):
			continue
		_zeit(float(z[1]), str(z[2]))
		for b in BLICKE:
			_cam(s + (b[1] as Vector2), float(b[2]), float(b[3]), float(b[4]))
			await _shot("%s_%s" % [z[0], b[0]], false)
	get_tree().quit()


func _zeit(stunde: float, art: String) -> void:
	scr.world.hour = stunde
	scr.world.wetter.setze(art, 0.8, 0.0)
	scr.world.wetter.setze_zeit(stunde)
	scr.world.wetter.sofort()
