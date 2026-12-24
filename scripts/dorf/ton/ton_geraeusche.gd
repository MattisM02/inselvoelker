extends RefCounted
## Geräusche für Aufbau NEU, aus dem Code gebaut (keine Dateien, keine Credits): Axt, Spitzhacke, Spaten, Sichel,
## Schere, Hammer, Amboss, Schritte, fallender Baum, Glocke, Tor, Markt, Schaf, Donner, Horn.
## Jedes Geräusch ist ein Rezept aus Teilen (Klang = abklingende Schwingungen, Rausch = gefiltertes Rauschen,
## Stimme = Ton mit Mundformen, Horn = warmer Blechton). Das Volk färbt es über STIL (Tonlage, Metall, Rauheit,
## Nachklang, Dumpfheit) – je Baustil und Werkstoff anders. Gleiches Rezept + gleiches Volk = immer derselbe Klang.

const RATE := 22050
## Lauter als die Platzhalter, aber weich genug fürs Dorf.
const SPITZE := 0.5

## Klangfarbe je Volk. ton = Tonlage, metall = Anteil heller Metallklänge, rau = Rauschanteil,
## lang = Nachklang, dumpf = 1 → so hell wie das Rezept, kleiner → dumpfer.
const STIL := {
	"bergvolk": {"ton": 0.8, "metall": 1.3, "rau": 0.9, "lang": 0.85, "dumpf": 0.9},
	"handelsliga": {"ton": 1.0, "metall": 1.0, "rau": 0.9, "lang": 1.0, "dumpf": 1.0},
	"waldlaeufer": {"ton": 1.15, "metall": 0.6, "rau": 0.8, "lang": 1.1, "dumpf": 0.8},
	"seefahrerbund": {"ton": 0.92, "metall": 0.9, "rau": 1.4, "lang": 1.2, "dumpf": 1.05},
}
const NEUTRAL := {"ton": 1.0, "metall": 1.0, "rau": 1.0, "lang": 1.0, "dumpf": 1.0}

## Rezepte: "<ereignis>" oder "<ereignis>/<art>". d = Länge in s. t = Beginn des Teils in s.
## klang: m = [[Hz, Stärke, Zerfall je s], …]; rausch: lp/hp in Hz, an = Anstieg in s, zerfall, stark;
## stimme: f→bis, vib = Zittern (Hz), mund = Formanten; horn: f, an, aus.
const REZEPTE := {
	"abbau_treffer/holz": {"d": 0.32, "teile": [
		{"art": "klang", "m": [[170, 0.9, 38], [390, 0.5, 55], [820, 0.25, 80]]},
		{"art": "rausch", "lp": 2500, "zerfall": 70, "stark": 0.5}]},
	"abbau_treffer/stein": {"d": 0.34, "teile": [
		{"art": "klang", "m": [[1850, 0.5, 45], [2740, 0.4, 60], [4100, 0.2, 90]], "metall": true},
		{"art": "klang", "m": [[140, 0.5, 60]]},
		{"art": "rausch", "lp": 6000, "hp": 1800, "zerfall": 120, "stark": 0.4}]},
	"abbau_treffer/lehm": {"d": 0.42, "teile": [
		{"art": "rausch", "lp": 500, "zerfall": 18, "stark": 0.9},
		{"art": "klang", "m": [[95, 0.7, 30]]},
		{"art": "rausch", "t": 0.12, "lp": 900, "zerfall": 30, "stark": 0.3}]},
	"abbau_treffer/getreide": {"d": 0.36, "teile": [
		{"art": "rausch", "lp": 5000, "hp": 1500, "an": 0.07, "zerfall": 14, "stark": 0.6}]},
	"abbau_treffer/wolle": {"d": 0.22, "teile": [
		{"art": "klang", "m": [[3800, 0.3, 300]], "metall": true},
		{"art": "rausch", "lp": 7000, "hp": 3000, "zerfall": 200, "stark": 0.3},
		{"art": "klang", "t": 0.07, "m": [[3500, 0.28, 300]], "metall": true},
		{"art": "rausch", "t": 0.07, "lp": 7000, "hp": 3000, "zerfall": 200, "stark": 0.3}]},
	"abbau_treffer": {"d": 0.3, "teile": [
		{"art": "klang", "m": [[200, 0.8, 40], [450, 0.4, 60]]},
		{"art": "rausch", "lp": 2000, "zerfall": 70, "stark": 0.4}]},
	"bau_treffer": {"d": 0.26, "teile": [
		{"art": "klang", "m": [[260, 0.8, 45], [610, 0.45, 60]]},
		{"art": "rausch", "lp": 3000, "zerfall": 90, "stark": 0.4},
		{"art": "klang", "t": 0.01, "m": [[2300, 0.2, 120]], "metall": true}]},
	"bau_gesetzt": {"d": 0.42, "teile": [
		{"art": "klang", "m": [[110, 0.9, 28]]},
		{"art": "rausch", "lp": 700, "zerfall": 25, "stark": 0.6},
		{"art": "klang", "t": 0.02, "m": [[600, 0.4, 70]]}]},
	"bau_abgebrochen": {"d": 0.7, "teile": [
		{"art": "klang", "m": [[230, 0.7, 30], [510, 0.4, 45]]},
		{"art": "rausch", "lp": 2500, "zerfall": 40, "stark": 0.4},
		{"art": "klang", "t": 0.13, "m": [[190, 0.6, 30], [440, 0.3, 45]]},
		{"art": "klang", "t": 0.29, "m": [[260, 0.5, 30], [580, 0.3, 45]]},
		{"art": "rausch", "t": 0.29, "lp": 2500, "zerfall": 40, "stark": 0.3}]},
	"gebaeude_fertig": {"d": 1.5, "teile": [
		{"art": "klang", "m": [[140, 0.8, 28]]},
		{"art": "klang", "t": 0.1, "m": [[392, 0.5, 3.2], [784, 0.35, 4.0], [1082, 0.25, 5.0], [2117, 0.1, 7.0]],
			"metall": true},
		{"art": "klang", "t": 0.5, "m": [[490, 0.5, 3.2], [980, 0.35, 4.0], [1352, 0.25, 5.0], [2646, 0.1, 7.0]],
			"metall": true}]},
	"weg_gelegt": {"d": 0.2, "teile": [
		{"art": "klang", "m": [[900, 0.4, 120], [1400, 0.2, 150]]},
		{"art": "rausch", "lp": 3000, "zerfall": 100, "stark": 0.4}]},
	"schmuck_gesetzt": {"d": 0.3, "teile": [
		{"art": "klang", "m": [[190, 0.8, 40], [520, 0.3, 70]]},
		{"art": "rausch", "lp": 1200, "zerfall": 50, "stark": 0.3}]},
	"abgeraeumt": {"d": 0.45, "teile": [
		{"art": "rausch", "lp": 900, "zerfall": 14, "stark": 0.7},
		{"art": "rausch", "t": 0.11, "lp": 700, "zerfall": 16, "stark": 0.5},
		{"art": "klang", "t": 0.2, "m": [[120, 0.5, 30]]},
		{"art": "rausch", "t": 0.24, "lp": 1100, "zerfall": 20, "stark": 0.4}]},
	"last_abgelegt/holz": {"d": 0.4, "teile": [
		{"art": "klang", "m": [[140, 0.8, 35], [330, 0.4, 60]]},
		{"art": "rausch", "lp": 1500, "zerfall": 60, "stark": 0.3}]},
	"last_abgelegt/stein": {"d": 0.4, "teile": [
		{"art": "klang", "m": [[110, 0.7, 40], [900, 0.3, 70]]},
		{"art": "rausch", "lp": 3500, "hp": 800, "zerfall": 60, "stark": 0.4}]},
	"last_abgelegt/lehm": {"d": 0.4, "teile": [
		{"art": "rausch", "lp": 500, "zerfall": 20, "stark": 0.8},
		{"art": "klang", "m": [[85, 0.5, 30]]}]},
	"last_abgelegt/wolle": {"d": 0.35, "teile": [{"art": "rausch", "lp": 600, "zerfall": 22, "stark": 0.5}]},
	"last_abgelegt/getreide": {"d": 0.35, "teile": [
		{"art": "rausch", "lp": 1500, "hp": 300, "zerfall": 15, "stark": 0.6}]},
	"last_abgelegt": {"d": 0.4, "teile": [
		{"art": "klang", "m": [[140, 0.8, 35], [330, 0.4, 60]]},
		{"art": "rausch", "lp": 1500, "zerfall": 60, "stark": 0.3}]},
	"schritt": {"d": 0.16, "teile": [{"art": "rausch", "lp": 700, "zerfall": 40, "stark": 0.5, "an": 0.012}]},
	"quelle_erschoepft/holz": {"d": 1.8, "teile": [
		{"art": "horn", "f": 120, "bis": 80, "an": 0.3, "aus": 0.5, "stark": 0.25, "zittern": 26},
		{"art": "rausch", "t": 0.85, "lp": 6000, "hp": 2500, "zerfall": 6, "stark": 0.3},
		{"art": "klang", "t": 0.9, "m": [[70, 1.0, 12], [140, 0.5, 20]]},
		{"art": "rausch", "t": 0.9, "lp": 500, "zerfall": 8, "stark": 0.7}]},
	"quelle_erschoepft/stein": {"d": 1.4, "teile": [
		{"art": "klang", "m": [[2100, 0.3, 80], [3300, 0.2, 100]], "metall": true},
		{"art": "rausch", "lp": 4000, "hp": 800, "zerfall": 18, "stark": 0.5},
		{"art": "klang", "t": 0.1, "m": [[60, 0.9, 10]]},
		{"art": "rausch", "t": 0.25, "lp": 1800, "zerfall": 6, "stark": 0.4}]},
	"quelle_erschoepft": {"d": 1.2, "teile": [
		{"art": "rausch", "lp": 1400, "zerfall": 6, "stark": 0.6},
		{"art": "klang", "t": 0.05, "m": [[80, 0.8, 12]]}]},
	"gebaeude_gewaehlt": {"d": 0.3, "teile": [
		{"art": "klang", "m": [[240, 0.8, 45], [560, 0.35, 70]]},
		{"art": "rausch", "lp": 1500, "zerfall": 80, "stark": 0.25}]},
	"befehl_abgelehnt": {"d": 0.28, "teile": [
		{"art": "klang", "m": [[150, 0.8, 22], [310, 0.3, 40]]},
		{"art": "rausch", "lp": 800, "zerfall": 40, "stark": 0.2}]},
	"banner_gesetzt": {"d": 0.7, "teile": [
		{"art": "klang", "m": [[95, 0.8, 25]]},
		{"art": "rausch", "lp": 700, "zerfall": 25, "stark": 0.4},
		{"art": "rausch", "t": 0.12, "lp": 2200, "hp": 500, "an": 0.1, "zerfall": 5, "stark": 0.35, "flattern": 9}]},
	"ausbildung_start/waechter": {"d": 0.85, "teile": [
		{"art": "rausch", "lp": 1800, "hp": 400, "an": 0.1, "zerfall": 7, "stark": 0.4},
		{"art": "klang", "t": 0.3, "m": [[220, 0.7, 40], [520, 0.3, 60]]},
		{"art": "rausch", "t": 0.45, "lp": 3500, "hp": 1200, "zerfall": 40, "stark": 0.3}]},
	"ausbildung_start": {"d": 0.9, "teile": [
		{"art": "horn", "f": 190, "bis": 150, "an": 0.2, "aus": 0.3, "stark": 0.18, "zittern": 22},
		{"art": "klang", "t": 0.25, "m": [[150, 0.6, 30]]},
		{"art": "klang", "t": 0.4, "m": [[2093, 0.35, 5], [3136, 0.2, 7], [4186, 0.1, 9]], "metall": true}]},
	"ausbildung_fertig/waechter": {"d": 1.0, "teile": [
		{"art": "klang", "m": [[200, 0.8, 30], [480, 0.4, 50]]},
		{"art": "klang", "t": 0.01, "m": [[1500, 0.4, 14], [2250, 0.25, 18]], "metall": true},
		{"art": "rausch", "lp": 4000, "hp": 1000, "zerfall": 30, "stark": 0.3}]},
	"ausbildung_fertig": {"d": 1.0, "teile": [
		{"art": "klang", "m": [[150, 0.7, 28]]},
		{"art": "horn", "t": 0.05, "f": 210, "bis": 170, "an": 0.1, "aus": 0.25, "stark": 0.15, "zittern": 20},
		{"art": "klang", "t": 0.3, "m": [[1568, 0.3, 5], [2349, 0.2, 7], [3136, 0.1, 9]], "metall": true}]},
	"einheit_gewaehlt": {"d": 0.7, "teile": [
		{"art": "klang", "m": [[1300, 0.3, 14], [1950, 0.2, 18]], "metall": true},
		{"art": "rausch", "lp": 5000, "hp": 1500, "zerfall": 30, "stark": 0.3},
		{"art": "klang", "t": 0.05, "m": [[190, 0.5, 40]]}]},
	"waffe_fertig": {"d": 1.0, "teile": [
		{"art": "klang", "m": [[1180, 0.6, 6], [1790, 0.5, 8], [2650, 0.35, 12], [3980, 0.2, 20]], "metall": true},
		{"art": "klang", "m": [[130, 0.7, 30]]},
		{"art": "klang", "t": 0.3, "m": [[1180, 0.5, 6], [1790, 0.4, 8], [2650, 0.3, 12]], "metall": true}]},
	"tier": {"d": 0.65, "teile": [
		{"art": "stimme", "f": 380, "bis": 310, "zittern": 30, "stark": 0.45, "mund": [900, 1500]}]},
	"donner": {"d": 2.4, "teile": [
		{"art": "rausch", "lp": 3000, "hp": 800, "zerfall": 25, "stark": 0.35},
		{"art": "rausch", "t": 0.1, "lp": 260, "an": 0.35, "zerfall": 1.6, "stark": 1.0},
		{"art": "rausch", "t": 0.9, "lp": 180, "an": 0.3, "zerfall": 2.2, "stark": 0.6}]},
	"warnung": {"d": 1.1, "teile": [
		{"art": "horn", "f": 247, "an": 0.04, "aus": 0.1, "stark": 0.5, "d": 0.3},
		{"art": "horn", "t": 0.4, "f": 247, "an": 0.04, "aus": 0.1, "stark": 0.5, "d": 0.5}]},
	"sieg": {"d": 1.5, "teile": [
		{"art": "horn", "f": 392, "an": 0.03, "aus": 0.08, "stark": 0.4, "d": 0.25},
		{"art": "horn", "t": 0.25, "f": 494, "an": 0.03, "aus": 0.08, "stark": 0.4, "d": 0.25},
		{"art": "horn", "t": 0.5, "f": 587, "an": 0.03, "aus": 0.08, "stark": 0.4, "d": 0.25},
		{"art": "horn", "t": 0.75, "f": 784, "an": 0.04, "aus": 0.4, "stark": 0.45, "d": 0.6}]},
	"rueckzug": {"d": 1.3, "teile": [
		{"art": "horn", "f": 587, "an": 0.04, "aus": 0.1, "stark": 0.4, "d": 0.3},
		{"art": "horn", "t": 0.32, "f": 494, "an": 0.04, "aus": 0.1, "stark": 0.4, "d": 0.3},
		{"art": "horn", "t": 0.64, "f": 392, "an": 0.04, "aus": 0.4, "stark": 0.4, "d": 0.5}]},
	"kampf/treffer": {"d": 0.3, "teile": [
		{"art": "klang", "m": [[1500, 0.5, 40], [2300, 0.4, 50]], "metall": true},
		{"art": "klang", "m": [[170, 0.6, 50]]},
		{"art": "rausch", "lp": 5000, "hp": 1000, "zerfall": 80, "stark": 0.3}]},
	"kampf/schild": {"d": 0.32, "teile": [
		{"art": "klang", "m": [[180, 0.9, 30], [420, 0.4, 50]]},
		{"art": "rausch", "lp": 1500, "zerfall": 60, "stark": 0.3}]},
	"kampf/fall": {"d": 0.5, "teile": [
		{"art": "klang", "m": [[85, 0.9, 16]]},
		{"art": "rausch", "lp": 600, "zerfall": 14, "stark": 0.5}]},
	"kampf": {"d": 0.3, "teile": [
		{"art": "klang", "m": [[900, 0.4, 35], [1700, 0.3, 45]], "metall": true},
		{"art": "klang", "m": [[160, 0.6, 45]]}]},
	# Dinge, die der Kern noch nicht meldet, aber die Bibliothek schon kann (Bus: melde("tor", …)).
	"tor": {"d": 0.9, "teile": [
		{"art": "horn", "f": 90, "bis": 120, "an": 0.2, "aus": 0.3, "stark": 0.2, "zittern": 17, "d": 0.5},
		{"art": "klang", "t": 0.55, "m": [[75, 0.9, 14], [210, 0.4, 30]]},
		{"art": "rausch", "t": 0.55, "lp": 900, "zerfall": 14, "stark": 0.4}]},
	"markt": {"d": 1.2, "teile": [
		{"art": "klang", "m": [[2400, 0.2, 40], [3600, 0.12, 60]], "metall": true},
		{"art": "klang", "t": 0.25, "m": [[2200, 0.18, 40]], "metall": true},
		{"art": "rausch", "lp": 2200, "hp": 500, "an": 0.2, "zerfall": 3, "stark": 0.2, "flattern": 5},
		{"art": "klang", "t": 0.7, "m": [[2600, 0.16, 50], [3900, 0.1, 70]], "metall": true}]},
}


## Der Klang zu Ereignis, Unterart und Volk, oder null, wenn es kein Rezept gibt (dann bleibt der Platzhalter).
static func erzeuge(was: String, art := "", volk := "") -> AudioStreamWAV:
	var rezept = REZEPTE.get(was + "/" + art, REZEPTE.get(was, null)) if art != "" else REZEPTE.get(was, null)
	if rezept == null:
		return null
	return _baue(rezept as Dictionary, STIL.get(volk, NEUTRAL), hash([was, art, volk]))


static func hat_rezept(was: String, art := "") -> bool:
	return REZEPTE.has(was + "/" + art) or REZEPTE.has(was)


static func _baue(rezept: Dictionary, stil: Dictionary, samen: int) -> AudioStreamWAV:
	var d := float(rezept.d) * float(stil.lang) ** 0.5
	var n := int(d * RATE)
	var puffer := PackedFloat32Array()
	puffer.resize(n)
	var zufall := RandomNumberGenerator.new()
	zufall.seed = samen
	for teil in rezept.teile:
		_mische(puffer, teil as Dictionary, stil, zufall)
	var hoch := 0.0
	for i in n:
		hoch = maxf(hoch, absf(puffer[i]))
	var gain := SPITZE / maxf(hoch, 0.001)
	# Am Ende sicher auf null (kein Knacken), am Anfang kurzer Einsatz.
	var aus := int(0.012 * RATE)
	var wav_daten := PackedByteArray()
	wav_daten.resize(n * 2)
	for i in n:
		var h := minf(1.0, float(n - i) / aus) * minf(1.0, float(i) / (0.0015 * RATE))
		wav_daten.encode_s16(i * 2, int(clampf(puffer[i] * gain * h, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = wav_daten
	return wav


static func _mische(puffer: PackedFloat32Array, teil: Dictionary, stil: Dictionary, zufall: RandomNumberGenerator) -> void:
	var n := puffer.size()
	var start := int(float(teil.get("t", 0.0)) * RATE)
	var ton := float(stil.ton)
	var lang := float(stil.lang)
	match str(teil.art):
		"klang":
			var staerke := float(stil.metall) if bool(teil.get("metall", false)) else 1.0
			for m in teil.m:
				var hz := float(m[0]) * ton
				if hz >= RATE * 0.45:
					continue
				var amp := float(m[1]) * staerke
				var zerfall := float(m[2]) / lang
				var w := TAU * hz / RATE
				# Dumpfer = hohe Teilklänge zerfallen schneller.
				var dumpf := 1.0 + maxf(0.0, hz - 600.0) / 3000.0 * (1.0 - float(stil.dumpf)) * 6.0
				for i in range(start, n):
					var tt := float(i - start) / RATE
					var e := exp(-zerfall * dumpf * tt)
					if e < 0.003:
						break
					puffer[i] += sin(w * (i - start)) * amp * e
		"rausch":
			var lp := clampf(float(teil.get("lp", 4000.0)) * float(stil.dumpf) * ton ** 0.5, 80.0, 9000.0)
			var hp := float(teil.get("hp", 0.0))
			var a_lp := 1.0 - exp(-TAU * lp / RATE)
			var a_hp := 1.0 - exp(-TAU * maxf(hp, 20.0) / RATE)
			var zerfall := float(teil.get("zerfall", 30.0)) / lang
			var stark := float(teil.get("stark", 0.5)) * float(stil.rau)
			var an := float(teil.get("an", 0.0))
			var flattern := float(teil.get("flattern", 0.0))
			var tief := 0.0
			var langsam := 0.0
			# Gefiltertes Rauschen verliert Pegel – ausgleichen, damit lp/hp die Lautstärke nicht verschieben.
			var ausgleich := 1.0 / sqrt(maxf(a_lp, 0.02))
			if hp > 0.0:
				ausgleich *= 1.4
			for i in range(start, n):
				var tt := float(i - start) / RATE
				var e := exp(-zerfall * tt)
				if e < 0.003:
					break
				if an > 0.0:
					e *= minf(1.0, tt / an)
				if flattern > 0.0:
					e *= 0.65 + 0.35 * sin(TAU * flattern * tt)
				tief = lerpf(tief, zufall.randf_range(-1.0, 1.0), a_lp)
				var s := tief
				if hp > 0.0:
					langsam = lerpf(langsam, tief, a_hp)
					s = tief - langsam
				puffer[i] += s * e * stark * minf(ausgleich, 4.0)
		"stimme":
			var d := float(teil.get("d", 0.6))
			var f0 := float(teil.f) * ton
			var f1 := float(teil.get("bis", teil.f)) * ton
			var zittern := float(teil.get("zittern", 0.0))
			var mund: Array = teil.get("mund", [800.0, 1400.0])
			var ph := 0.0
			var stark := float(teil.get("stark", 0.4))
			var count := int(d * RATE)
			for k in count:
				var i := start + k
				if i >= n:
					break
				var tt := float(k) / count
				var hz := lerpf(f0, f1, tt) * (1.0 + 0.06 * sin(TAU * zittern * float(k) / RATE))
				ph += TAU * hz / RATE
				var s := 0.0
				var h := 1
				while hz * h < 5000.0 and h < 24:
					var fh := hz * h
					var form := 0.0
					for fm in mund:
						form += exp(-pow((fh - float(fm)) / 350.0, 2.0))
					s += sin(ph * h) * (form + 0.08) / float(h) ** 0.5
					h += 1
				puffer[i] += s * stark * 0.5 * sin(PI * tt) ** 0.6
		"horn":
			var d := float(teil.get("d", 0.8))
			var f0 := float(teil.f) * ton
			var f1 := float(teil.get("bis", teil.f)) * ton
			var an := float(teil.get("an", 0.05))
			var aus := float(teil.get("aus", 0.2))
			var stark := float(teil.get("stark", 0.4))
			var zittern := float(teil.get("zittern", 0.0))
			var ph := 0.0
			var count := int(d * RATE)
			for k in count:
				var i := start + k
				if i >= n:
					break
				var tt := float(k) / RATE
				var hz := lerpf(f0, f1, float(k) / count) * (1.0 + (0.02 * sin(TAU * zittern * tt) if zittern > 0.0 else 0.0))
				ph += TAU * hz / RATE
				var e := minf(1.0, tt / an) * minf(1.0, (d - tt) / aus)
				# Warmer Blechton: Grundton mit fallenden Obertönen.
				var s := sin(ph) + 0.55 * sin(2.0 * ph) + 0.3 * sin(3.0 * ph) + 0.15 * sin(4.0 * ph)
				puffer[i] += s * e * stark * float(stil.metall) ** 0.3
