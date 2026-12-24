extends SceneTree
## Spielt alle Ereignisse des Ton-Busses nacheinander vor (PLATZHALTER oder echte Töne, je nachdem was da ist).
##   godot --path . --screen 1 -s res://scripts/dorf/ton/ton_probe.gd
## Mit Fenster starten – ohne Fenster (--headless) bleibt es still.

const DorfTon = preload("res://scripts/dorf/ton/dorf_ton.gd")
const PAUSE := 0.75


func _initialize() -> void:
	var ton := DorfTon.new()
	root.add_child(ton)
	for n in DorfTon.EREIGNISSE:
		var spec: Dictionary = DorfTon.EREIGNISSE[n]
		var arten: Array = [""]
		arten.append_array((spec.get("arten", {}) as Dictionary).keys())
		var voelker: Array = DorfTon.VOLK_LAGE.keys() if bool(spec.get("volk", false)) else [""]
		for art in arten:
			for volk in voelker:
				var paar: Array = ton.ton_fuer(n, art, volk)
				print("%s %s %s  (%s)" % [n, art, volk, "Platzhalter" if paar[1] else "echter Ton"])
				ton.melde(n, {"art": art, "volk": volk})
				await create_timer(maxf(PAUSE, (paar[0] as AudioStream).get_length() + 0.3)).timeout
	quit()
