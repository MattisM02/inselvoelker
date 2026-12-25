extends RefCounted
## PLATZHALTER-Töne für Aufbau NEU, nur aus dem Code erzeugt (keine Dateien, keine Higgsfield-Credits).
## Sie zeigen, DASS ein Ereignis ankommt, nicht wie es später klingt: leise, kurz, weich. Sobald ein echter Ton
## unter assets/sfx/dorf/ liegt, nimmt dorf_ton.gd ihn statt des Platzhalters (siehe LIESMICH.md).

const RATE := 22050
## Höchster Ausschlag (1.0 = voll). Bewusst weit unter den echten Effekten.
const SPITZE := 0.22

## Bauplan: Form "ton" (weicher Sinus), "klopf" (dumpfer Schlag mit kurzem Geräusch), "rausch" (gefiltertes
## Rauschen). f = Tonhöhe in Hz, bis = Tonhöhe am Ende (Gleiten), d = Länge in s, folge = Tonschritte
## (Vielfache von f, nacheinander gespielt).
static func erzeuge(plan: Dictionary) -> AudioStreamWAV:
	var form := str(plan.get("form", "ton"))
	var f := float(plan.get("f", 440.0))
	var bis := float(plan.get("bis", f))
	var d := clampf(float(plan.get("d", 0.12)), 0.02, 1.5)
	var folge: Array = plan.get("folge", [1.0])
	var n := int(d * RATE)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	# Fester Startwert: derselbe Plan klingt immer gleich (kein Zufall, der Tests oder Online berührt).
	var zufall := RandomNumberGenerator.new()
	zufall.seed = hash(plan)
	var teil := maxi(1, n / maxi(1, folge.size()))
	var phase := 0.0
	var tief := 0.0
	for i in n:
		var k := mini(i / teil, folge.size() - 1)
		var lokal := float(i - k * teil) / float(teil)
		var gesamt := float(i) / float(n)
		var hz := lerpf(f, bis, gesamt) * float(folge[k])
		phase += TAU * hz / RATE
		# Weicher Einsatz (kein Knacken), dann Ausklang je Tonschritt.
		var huelle := minf(1.0, lokal * teil / (0.006 * RATE)) * exp(-4.5 * lokal)
		var s := 0.0
		match form:
			"klopf":
				tief = lerpf(tief, zufall.randf_range(-1.0, 1.0), 0.2)
				s = sin(phase) * 0.8 + sin(phase * 2.3) * 0.12 * exp(-20.0 * lokal) + tief * 0.35 * exp(-40.0 * lokal)
			"rausch":
				tief = lerpf(tief, zufall.randf_range(-1.0, 1.0), clampf(hz / 6000.0, 0.02, 0.9))
				s = tief
			_:
				# Weich wie ein kleines Holzspiel: Grundton und ein schnell verklingender vierter Teilton.
				s = sin(phase) * 0.86 + sin(phase * 2.0) * 0.08 + sin(phase * 4.0) * 0.1 * exp(-18.0 * lokal)
		# Am Ende sicher auf null.
		huelle *= minf(1.0, (1.0 - gesamt) * n / (0.006 * RATE))
		bytes.encode_s16(i * 2, int(clampf(s * huelle * SPITZE, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav


## Größter Ausschlag eines erzeugten Tons (0..1), für Tests.
static func spitze(wav: AudioStreamWAV) -> float:
	var best := 0
	for i in wav.data.size() / 2:
		best = maxi(best, absi(wav.data.decode_s16(i * 2)))
	return best / 32767.0
