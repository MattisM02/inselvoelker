extends SceneTree
## Misst alle Klänge aus dem Code (Ereignisse und Atmosphäre): Spitze, Lautheit (RMS in dB), Spitzenfaktor,
## Helligkeit (ungefähre Schwerpunkt-Frequenz) und Bauzeit. Mit Ordner schreibt es die Klänge als WAV zum Anhören.
##   godot --headless --audio-driver Dummy --path . -s res://scripts/dorf/ton/ton_messung.gd -- [ordner]

const Geraeusche = preload("res://scripts/dorf/ton/ton_geraeusche.gd")
const Atmo = preload("res://scripts/dorf/ton/dorf_atmo.gd")


func _initialize() -> void:
	var ordner := ""
	for a in OS.get_cmdline_user_args():
		ordner = a
	if ordner != "":
		DirAccess.make_dir_recursive_absolute(ordner)
	var summe_ms := 0.0
	print("%-34s %6s %7s %6s %7s %6s %7s" % ["klang", "spitze", "rms_db", "faktor", "hell_hz", "len_s", "ms"])
	for r in Geraeusche.REZEPTE:
		var teile: PackedStringArray = (r as String).split("/")
		var t0 := Time.get_ticks_usec()
		var w: AudioStreamWAV = Geraeusche.erzeuge(teile[0], teile[1] if teile.size() > 1 else "", "")
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		summe_ms += ms
		_zeile(r, w, ms)
		if ordner != "":
			w.save_to_wav(ordner.path_join((r as String).replace("/", "_") + ".wav"))
	for k in ["wind", "regen", "grillen"]:
		var t0 := Time.get_ticks_usec()
		var w: AudioStreamWAV = Atmo.Atmo_Klang.schleife(k)
		_zeile("atmo:" + k, w, (Time.get_ticks_usec() - t0) / 1000.0)
		if ordner != "":
			w.save_to_wav(ordner.path_join("atmo_" + k + ".wav"))
	for k in Atmo.RUFE:
		var t0 := Time.get_ticks_usec()
		var w: AudioStreamWAV = Atmo.Atmo_Klang.ruf(k)
		_zeile("ruf:" + k, w, (Time.get_ticks_usec() - t0) / 1000.0)
		if ordner != "":
			w.save_to_wav(ordner.path_join("ruf_" + k + ".wav"))
	print("Bauzeit aller Ereignis-Klänge (ein Volk, eine Variante): %.0f ms" % summe_ms)
	quit()


func _zeile(name: String, w: AudioStreamWAV, ms: float) -> void:
	var m := messe(w)
	print("%-34s %6.2f %7.1f %6.1f %7.0f %6.2f %7.1f" % [name, m.spitze, m.rms_db, m.faktor, m.hell, w.get_length(), ms])


## Spitze (0..1), RMS über die lauten Stellen in dB, Spitzenfaktor, Helligkeit in Hz (aus der Steigung).
static func messe(w: AudioStreamWAV) -> Dictionary:
	var n := w.data.size() / 2
	var spitze := 0.0
	var summe := 0.0
	var diff := 0.0
	var zaehl := 0
	var vorher := 0.0
	for i in n:
		var v := w.data.decode_s16(i * 2) / 32767.0
		spitze = maxf(spitze, absf(v))
		if absf(v) > 0.003:
			summe += v * v
			diff += (v - vorher) * (v - vorher)
			zaehl += 1
		vorher = v
	var rms := sqrt(summe / maxf(zaehl, 1))
	# Für einen Sinus gilt rms(diff)/rms = 2·sin(π f / rate) ≈ 2π f / rate.
	var hell := asin(clampf(sqrt(diff / maxf(summe, 1e-9)) * 0.5, 0.0, 1.0)) * w.mix_rate / PI
	return {"spitze": spitze, "rms_db": linear_to_db(maxf(rms, 1e-6)), "faktor": spitze / maxf(rms, 1e-6), "hell": hell}
