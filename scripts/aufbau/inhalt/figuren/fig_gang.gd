extends RefCounted
## Gehen, Laufen, Marsch, Säen, Ruhe, Feiern und Kampf der Insulaner und Wächter.
##
## Wie die Arbeiten (fig_arbeit.gd) mit festen Füßen: Jeder Fuß hat eine Bahn am Boden, das Becken wandert darüber,
## die Beine rechnet derselbe Zwei-Glieder-Löser. So rutscht kein Stiefel, das Gewicht liegt sichtbar auf dem
## Standbein, und Arme und Kopf schwingen etwas später nach (Nachschwingen statt Gleichtakt).
## Gerechnet wird einmal je Tätigkeit (64 Stützstellen), danach liest fig_posen.gd nur noch ab.
##
## Raum der Figur: +Z vorn, +X links (die rechte Hand liegt bei -X), Meter. Vorzeichen der Gelenke wie in
## fig_posen.gd (Schulter x < 0 = nach vorn, Ellbogen x < 0 = beugen, Rumpf x > 0 = vorbeugen, y > 0 = nach links).

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
const A = preload("res://scripts/aufbau/inhalt/figuren/fig_arbeit.gd")

const N := P.PROBEN

static var _folgen := {}
static var _messung := {}


## Pose der Tätigkeit nr zum Takt t (0..1): zwischen zwei Stützstellen gemischt wie im Shader.
static func pose(nr: int, t: float, p: FigRig.Pose) -> void:
	var f := folge(nr)
	var x := fposmod(t, 1.0) * N
	var a := mini(int(x), N - 1)
	var b := (a + 1) % N
	var w := x - a
	var pa: FigRig.Pose = f[a]
	var pb: FigRig.Pose = f[b]
	if w < 0.0001:
		for j in p.d.size():
			p.d[j] = pa.d[j]
	else:
		for j in p.d.size():
			p.d[j] = Quaternion.from_euler(pa.d[j]).slerp(Quaternion.from_euler(pb.d[j]), w).get_euler()
	p.ort = pa.ort.lerp(pb.ort, w)
	p.wz = pa.wz


static func folge(nr: int) -> Array:
	if _folgen.has(nr):
		return _folgen[nr]
	var f: Array = []
	A._mess = {}
	for s in N:
		var p := FigRig.Pose.new(P.GELENKE.size())
		_stelle(nr, float(s) / N, p)
		P.erde(p, nr not in P.SPRUNG)
		f.append(p)
	_folgen[nr] = f
	_messung[nr] = A._mess
	return f


## Wie gut der Löser die Füße traf (größter Abstand in Metern). Für den Test.
static func messung(nr: int) -> Dictionary:
	folge(nr)
	return _messung[nr]


# --- Bausteine ----------------------------------------------------------------------

static func v(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)


static func _c(t: float) -> float:
	return cos(TAU * t)


static func _s(t: float) -> float:
	return sin(TAU * t)


## Glatter Übergang 0 → 1 zwischen a und b.
static func _w(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)


## Beschleunigt 0 → 1 zwischen a und b (hart ankommen: Schlag, Stoß, Aufsetzen).
static func _hart(t: float, a: float, b: float) -> float:
	var k := clampf((t - a) / (b - a), 0.0, 1.0)
	return k * k * k


## Gebremst 0 → 1 zwischen a und b (ausschwingen).
static func _aus(t: float, a: float, b: float) -> float:
	var k := 1.0 - clampf((t - a) / (b - a), 0.0, 1.0)
	return 1.0 - k * k


## Füße fest an zwei Standorten (x, z), die Fersen dürfen sich heben. kipp > 0 hebt die Ferse.
static func _stand(p: FigRig.Pose, links: Vector3, rechts: Vector3, gl := 0.12, gr := -0.12, kl := 0.0, kr := 0.0) -> void:
	A._merke("bein_l", A._bein(p, 1.0, links, gl, kl))
	A._merke("bein_r", A._bein(p, -1.0, rechts, gr, kr))


## Arme hängen locker: leicht abgespreizt, Ellbogen etwas gebeugt; schwing pendelt nach.
static func _arme_locker(p: FigRig.Pose, schwing := 0.0, beuge := 0.22) -> void:
	p.d[P.OL] += v(schwing, 0.0, 0.09)
	p.d[P.OR] += v(-schwing, 0.0, -0.09)
	p.d[P.UL].x -= beuge
	p.d[P.UR].x -= beuge


## Hand zu einem Ziel im Raum eines Gelenks (Rumpf oder Kopf), überblendet mit der Armhaltung, die schon steht:
## w = 0 lässt den Arm, w = 1 legt das Handgelenk genau aufs Ziel. ell dreht den Ellbogen nach außen.
static func _greif(p: FigRig.Pose, seite: float, gelenk: int, ziel: Vector3, w: float, ell := 0.0) -> void:
	# Auch bei w = 0 rechnet der Löser: So bleibt die Schreibweise der Winkel über den ganzen Durchlauf gleich,
	# und der Shader mischt zwischen zwei Stützstellen ohne Sprung.
	var k := clampf(w, 0.0, 1.0)
	var frei := A._hand(p, seite)
	var dort := A._xf(p, gelenk) * ziel
	# Unterwegs auf einem Bogen vor dem Körper, nicht quer hindurch.
	var bogen := A._xf(p, P.R).basis * Vector3(0.0, 0.0, 0.22 * sin(PI * k))
	A._arm(p, seite, frei.lerp(dort, k) + bogen, ell * k)


## Atmen: Brust hebt sich, Schultern gehen mit. Ein Atemzug je 1/zuege Durchlauf.
static func _atem(t: float, p: FigRig.Pose, zuege := 2.0, staerke := 1.0) -> void:
	var a := _s(t * zuege)
	p.d[P.R].x -= 0.016 * a * staerke
	p.d[P.K].x += 0.012 * a * staerke
	p.d[P.OL].z += 0.018 * a * staerke
	p.d[P.OR].z -= 0.018 * a * staerke


# --- Gangarten ----------------------------------------------------------------------
# Ein Durchlauf sind zwei Schritte: Bei t = 0 setzt die linke Ferse vorn auf, bei 0,5 die rechte. Jeder Fuß steht
# `stand` des Durchlaufs am Boden und läuft dabei genau mit dem Boden zurück (Weg je Durchlauf = P.SCHRITT[nr]).
# Das Becken ist über dem Standbein am höchsten (beim Laufen in der Flugphase) und kippt zur Schwungseite.

const GANG := {
	P.GEHEN: {
		"stand": 0.54, "hub": 0.085, "tief": -0.075, "bob": 0.02, "pendel": 0.03, "gier": 0.16, "kipp": 0.05,
		"vor": 0.07, "gegen": 0.24, "arm": 0.5, "ell": 0.32, "ell_vor": 0.32, "ferse": 0.25, "rolle": 0.62, "spur": 0.1,
	},
	P.LAUFEN: {
		"stand": 0.3, "hub": 0.16, "tief": -0.125, "bob": 0.035, "pendel": 0.025, "gier": 0.22, "kipp": 0.05,
		"vor": 0.24, "gegen": 0.36, "arm": 0.85, "ell": 1.25, "ell_vor": 0.3, "ferse": 0.2, "rolle": 0.75, "spur": 0.09,
		"flug": true, "tangente": 0.45,
	},
	P.MARSCH: {
		"stand": 0.55, "hub": 0.13, "tief": -0.075, "bob": 0.018, "pendel": 0.018, "gier": 0.07, "kipp": 0.03,
		"vor": -0.02, "gegen": 0.0, "arm": 0.0, "ell": 0.0, "ell_vor": 0.0, "ferse": 0.22, "rolle": 0.45, "spur": 0.11,
		"stampf": 0.022,
	},
	P.WAFFE_TRAGEN: {
		"stand": 0.55, "hub": 0.08, "tief": -0.075, "bob": 0.02, "pendel": 0.03, "gier": 0.12, "kipp": 0.045,
		"vor": 0.05, "gegen": 0.1, "arm": 0.45, "ell": 0.3, "ell_vor": 0.3, "ferse": 0.3, "rolle": 0.6, "spur": 0.1,
	},
	P.SAEEN: {
		"stand": 0.62, "hub": 0.06, "tief": -0.05, "bob": 0.014, "pendel": 0.026, "gier": 0.1, "kipp": 0.035,
		"vor": 0.08, "gegen": 0.0, "arm": 0.25, "ell": 0.3, "ell_vor": 0.0, "ferse": 0.25, "rolle": 0.5, "spur": 0.1,
	},
}


## Bahn eines Fußes: Phase phi (0 = Ferse setzt auf), seite +1 links / -1 rechts. Gibt [Standort, Fersenkipp].
static func _fuss(phi: float, seite: float, weg: float, g: Dictionary) -> Array:
	var stand: float = g.stand
	var halb := weg * stand * 0.5
	var z := 0.0
	var hoch := 0.0
	var kipp := 0.0
	if phi < stand:
		z = halb - weg * phi
		# Erst auf der Ferse (Spitze hoch), dann flach, am Ende rollt er über den Ballen ab.
		kipp = -float(g.ferse) * (1.0 - smoothstep(0.0, 0.1, phi)) + float(g.rolle) * smoothstep(stand - 0.2, stand, phi)
	else:
		var s := (phi - stand) / (1.0 - stand)
		# Der Fuß löst sich mit der Bodengeschwindigkeit und setzt mit ihr wieder auf (beim Laufen nur zum Teil,
		# sonst holte er zu weit vor und zurück).
		var tempo := weg * (1.0 - stand) * float(g.get("tangente", 1.0))
		var h00 := 2.0 * s * s * s - 3.0 * s * s + 1.0
		var h10 := s * s * s - 2.0 * s * s + s
		var h01 := -2.0 * s * s * s + 3.0 * s * s
		var h11 := s * s * s - s * s
		z = h00 * -halb + h10 * -tempo + h01 * halb + h11 * -tempo
		# Der Fuß hebt sich früh (Knie kommt vor), senkt sich spät und flach.
		hoch = float(g.hub) * pow(sin(PI * pow(s, 0.8)), 1.6)
		kipp = lerpf(float(g.rolle), -float(g.ferse), smoothstep(0.05, 0.85, s))
	return [Vector3(seite * float(g.spur), hoch, z + 0.02), kipp]


static func _gang(nr: int, t: float, p: FigRig.Pose) -> void:
	var g: Dictionary = GANG[nr]
	var weg: float = P.SCHRITT[nr]
	var stand: float = g.stand
	var mitte := stand * 0.5
	var l := _fuss(fposmod(t, 1.0), 1.0, weg, g)
	var r := _fuss(fposmod(t + 0.5, 1.0), -1.0, weg, g)
	# Becken: hoch über dem Standbein, tief im Doppelschritt; beim Laufen hoch in der Flugphase.
	var takt2 := _c(2.0 * (t - mitte))
	var hub := float(g.bob) * takt2
	if g.get("flug", false):
		hub = -float(g.bob) * takt2
	# Stampfen: Gleich nach dem Aufsetzen sackt das Becken kurz und fest ein.
	if g.has("stampf"):
		for auf in [0.0, 0.5]:
			hub -= float(g.stampf) * FigRig.puls(fposmod(t - auf + 0.1, 1.0), 0.1, 0.14, 0.3)
	var seit := float(g.pendel) * _c(t - mitte)
	p.ort = Vector3(seit, float(g.tief) + hub, 0.0)
	var gier := -float(g.gier) * _c(t)
	var roll := float(g.kipp) * _c(t - mitte)
	p.d[P.W] = Vector3(0.0, gier, roll)
	# Rumpf: vorgeneigt, dreht gegen das Becken, gleicht das Kippen aus, nickt mit jedem Schritt.
	p.d[P.R] = Vector3(float(g.vor) + 0.018 * _c(2.0 * (t - mitte - 0.06)), -gier * (1.0 + float(g.gegen)), -roll * 0.8)
	# Kopf hält den Blick ruhig nach vorn.
	p.d[P.K] = Vector3(-float(g.vor) * 0.6 - 0.012 * _c(2.0 * (t - mitte - 0.1)), gier * float(g.gegen) * 0.7, roll * 0.25)
	A._merke("bein_l", A._bein(p, 1.0, l[0], 0.08, l[1]))
	A._merke("bein_r", A._bein(p, -1.0, r[0], -0.08, r[1]))
	# Arme gegen die Beine, ein wenig verspätet; vorn beugt sich der Ellbogen mehr.
	var arm := float(g.arm)
	var schwung := _c(t - 0.04)
	p.d[P.OL] = v(arm * schwung, 0.0, 0.08)
	p.d[P.OR] = v(-arm * schwung, 0.0, -0.08)
	p.d[P.UL].x = -float(g.ell) - float(g.ell_vor) * maxf(0.0, -schwung)
	p.d[P.UR].x = -float(g.ell) - float(g.ell_vor) * maxf(0.0, schwung)
	p.d[P.HL] = v(0.12 * schwung, 0, 0)
	p.d[P.HR] = v(-0.12 * schwung, 0, 0)
	match nr:
		P.MARSCH:
			# Speer an der Schulter, Schild vor dem Leib; beide Arme fest, nur der Körper federt.
			p.d[P.OR] = v(-0.48, 0.0, -0.12)
			p.d[P.UR] = v(-1.08)
			P._halt(p, -1.66)
			p.d[P.OL] = v(-0.38 + 0.04 * schwung, -0.3, 0.1)
			p.d[P.UL] = v(-1.15)
		P.WAFFE_TRAGEN:
			# Speer geschultert, der Schildarm schwingt mit.
			p.d[P.OR] = v(-0.85, 0, -0.12)
			p.d[P.UR] = v(-1.5)
			P._halt(p, -2.15)
			p.d[P.OL] = v(0.42 * schwung, 0, 0.1)
			p.d[P.UL] = v(-0.4 - 0.15 * maxf(0.0, -schwung))
		P.SAEEN:
			# Die Rechte greift in den Beutel und wirft im weiten Bogen aus, immer zum linken Schritt.
			p.wz = P.WZ_SAAT
			var griff := 1.0 - _w(t, 0.0, 0.16) + _w(t, 0.84, 1.0)
			var wurf := _hart(t, 0.32, 0.5) * (1.0 - _aus(t, 0.55, 0.86))
			p.d[P.R] += v(0.04 * griff, 0.3 * wurf - 0.22 * griff)
			p.d[P.K] += v(0.06, -0.25 * wurf)
			p.d[P.OR] = v(-0.4 - 0.75 * wurf, -0.9 * griff + 0.75 * wurf, -0.15 - 0.8 * wurf)
			p.d[P.UR] = v(-1.25 * griff - 0.25 * (1.0 - wurf))
			p.d[P.HR] = v(-0.4 * griff + 0.3 * wurf, 0, 0)
			p.d[P.OL] = v(-0.3, -0.2, 0.1)
			p.d[P.UL] = v(-1.1)


# --- Ruhe ---------------------------------------------------------------------------

## Wo die Hände in der Hüfte liegen und wo die Stirn ist (Raum von Rumpf bzw. Kopf, Ruhepose).
const HUEFTE_L := Vector3(0.25, 0.66, -0.02)
const HUEFTE_R := Vector3(-0.25, 0.66, -0.02)
const STIRN_R := Vector3(-0.05, 1.42, 0.27)

## Standorte der Füße in Ruhe: etwas mehr als hüftbreit, der rechte leicht zurück.
const FL0 := Vector3(0.13, 0.0, 0.03)
const FR0 := Vector3(-0.13, 0.0, -0.04)


## Gewicht wandert zwischen den Beinen (Spielbein, Standbein). w: -1 ganz rechts … +1 ganz links.
static func _gewicht(p: FigRig.Pose, w: float, tief := -0.025) -> void:
	p.ort = Vector3(0.045 * w, tief - 0.012 * absf(w), 0.0)
	# Das Becken hebt sich über dem Standbein, die freie Hüfte sinkt; der Rumpf richtet sich dagegen auf.
	p.d[P.W] = Vector3(0.0, 0.05 * w, 0.06 * w)
	p.d[P.R] = Vector3(0.02, -0.04 * w, -0.075 * w)
	p.d[P.K] = Vector3(0.0, 0.0, 0.02 * w)


static func _warten(t: float, p: FigRig.Pose) -> void:
	# Ein Durchlauf: aufs linke Bein, kurz bleiben, aufs rechte. Die Arme pendeln etwas nach.
	var w := sin(TAU * t + 0.4 * sin(TAU * t))
	_gewicht(p, w)
	_atem(t, p, 2.0)
	p.d[P.K] += v(0.03 * _s(t * 2.0 + 0.1), 0.12 * _s(t + 0.15))
	_arme_locker(p, 0.03 * _s(t - 0.08), 0.2)
	p.d[P.OL].z += 0.03 * maxf(0.0, w)
	p.d[P.OR].z -= 0.03 * maxf(0.0, -w)
	_stand(p, FL0, FR0, 0.14, -0.16, 0.0, 0.0)


static func _umsehen(t: float, p: FigRig.Pose) -> void:
	# Hand über die Augen, Blick erst weit nach links, dann nach rechts; das Gewicht geht mit.
	var links := FigRig.puls(t, 0.04, 0.2, 0.44)
	var rechts := FigRig.puls(t, 0.5, 0.68, 0.94)
	var blick := links - rechts
	_gewicht(p, 0.7 * blick)
	_atem(t, p, 2.0, 0.6)
	p.d[P.W].y += 0.16 * blick
	p.d[P.R] += v(-0.03 * absf(blick), 0.32 * blick)
	p.d[P.K] = v(-0.14 * absf(blick), 0.7 * blick, 0.05 * blick)
	var schirm := _w(t, 0.0, 0.2) * (1.0 - _w(t, 0.8, 1.0))
	_arme_locker(p, 0.0, 0.2)
	_stand(p, FL0, FR0, 0.14 + 0.05 * blick, -0.16 + 0.05 * blick, 0.12 * rechts, 0.12 * links)
	_greif(p, -1.0, P.K, STIRN_R + v(0.0, 0.03, 0.04), schirm, -0.5)
	p.d[P.HR] = v(0.9, 0.0, 0.5) * schirm
	_greif(p, 1.0, P.R, HUEFTE_L, 0.7 * schirm, 0.9)


static func _strecken(t: float, p: FigRig.Pose) -> void:
	# Hoch auf die Zehen, Arme gefaltet über den Kopf, leicht ins Hohlkreuz; dann lösen und Schultern kreisen.
	var hoch := _aus(t, 0.08, 0.34) * (1.0 - _w(t, 0.56, 0.78))
	var kreis := FigRig.puls(t, 0.7, 0.82, 0.97)
	_gewicht(p, 0.0, -0.02 + 0.05 * hoch)
	_atem(t, p, 1.0, 1.6 * (1.0 - hoch))
	p.d[P.R] += v(-0.2 * hoch, 0.04 * _s(t * 2.0) * hoch, 0.06 * _s(t * 2.0) * hoch)
	p.d[P.K] += v(-0.42 * hoch + 0.1 * kreis, 0.0, 0.0)
	_arme_locker(p, 0.0, 0.2 * (1.0 - hoch))
	p.d[P.OL] += v(-2.75, -0.15, 0.32) * hoch + v(-0.3, 0, 0.25) * kreis
	p.d[P.OR] += v(-2.75, 0.15, -0.32) * hoch + v(-0.3, 0, -0.25) * kreis
	p.d[P.UL].x -= 0.55 * hoch
	p.d[P.UR].x -= 0.55 * hoch
	p.d[P.HL] = v(-0.4 * hoch, 0, 0)
	p.d[P.HR] = v(-0.4 * hoch, 0, 0)
	_stand(p, FL0, FR0, 0.14, -0.16, 0.85 * hoch, 0.85 * hoch)


static func _stirn(t: float, p: FigRig.Pose) -> void:
	# Mit dem Unterarm über die Stirn, tief ausatmen, die Linke stemmt sich in die Hüfte.
	var arm := _aus(t, 0.06, 0.22) * (1.0 - _w(t, 0.6, 0.8))
	var wisch := _s(t * 2.0) * FigRig.puls(t, 0.18, 0.32, 0.55)
	var puh := FigRig.puls(t, 0.55, 0.72, 0.98)
	var huefte := _w(t, 0.1, 0.3) * (1.0 - _w(t, 0.82, 0.98))
	_gewicht(p, -0.6 * huefte)
	_atem(t, p, 2.0, 0.6)
	p.d[P.R] += v(0.08 * arm + 0.08 * puh, 0.0)
	p.d[P.K] += v(0.25 * arm - 0.12 * puh, 0.12 * wisch - 0.1 * arm, 0.08 * wisch)
	_arme_locker(p, 0.0, 0.2)
	p.d[P.OL].z += 0.04 * puh
	p.d[P.OR].z -= 0.04 * puh
	_stand(p, FL0, FR0, 0.14, -0.16, 0.0, 0.0)
	_greif(p, -1.0, P.K, STIRN_R + v(0.1 * wisch, 0.0, 0.0), arm, -0.6)
	p.d[P.HR] = v(0.5, 0, 0.4) * arm
	_greif(p, 1.0, P.R, HUEFTE_L, huefte, 0.9)
	p.d[P.HL] = v(0.3, 0, -0.9) * huefte


## Reden: Gewicht wechselt, die Hände erklären abwechselnd, der Kopf nickt zu den Worten.
static func _reden(t: float, p: FigRig.Pose) -> void:
	var w := sin(TAU * (t - 0.1))
	var r1 := FigRig.puls(t, 0.04, 0.16, 0.36)
	var l1 := FigRig.puls(t, 0.3, 0.42, 0.6)
	var beide := FigRig.puls(t, 0.62, 0.74, 0.94)
	_gewicht(p, 0.5 * w)
	_atem(t, p, 3.0, 0.5)
	p.d[P.R] += v(0.04 * beide, 0.14 * r1 - 0.14 * l1)
	p.d[P.K] += v(0.07 * _s(t * 6.0) * (r1 + l1 + beide) - 0.04, -0.12 * r1 + 0.12 * l1, 0.06 * _s(t * 2.0))
	_arme_locker(p, 0.0, 0.25)
	p.d[P.OR] += v(-0.7, 0.3, -0.18) * (r1 + beide)
	p.d[P.UR].x -= 1.2 * r1 + 1.0 * beide + 0.15 * _s(t * 6.0) * r1
	p.d[P.HR] = v(-0.6 * r1, 0, -0.5 * (r1 + beide))
	p.d[P.OL] += v(-0.7, -0.3, 0.18) * (l1 + beide)
	p.d[P.UL].x -= 1.2 * l1 + 1.0 * beide + 0.15 * _s(t * 6.0) * l1
	p.d[P.HL] = v(-0.6 * l1, 0, 0.5 * (l1 + beide))
	_stand(p, FL0, FR0, 0.16, -0.2, 0.0, 0.1 * maxf(0.0, w))


## Feierabend: Hände in die Hüften, zurücklehnen und den Rücken dehnen, dann zufrieden nicken.
static func _feierabend(t: float, p: FigRig.Pose) -> void:
	var hueften := _w(t, 0.0, 0.14) * (1.0 - _w(t, 0.86, 1.0))
	var dehn := FigRig.puls(t, 0.12, 0.3, 0.52)
	var nick := FigRig.puls(t, 0.55, 0.62, 0.7) + FigRig.puls(t, 0.68, 0.75, 0.84)
	_gewicht(p, 0.35 * _s(t + 0.25))
	_atem(t, p, 1.5, 1.0 + dehn)
	p.d[P.R] += v(-0.22 * dehn, 0.1 * _s(t * 2.0) * dehn)
	p.d[P.K] += v(-0.2 * dehn + 0.16 * nick, 0.0)
	_arme_locker(p, 0.0, 0.2)
	_stand(p, FL0 + v(0.02), FR0 + v(-0.02), 0.2, -0.22, 0.0, 0.0)
	_greif(p, 1.0, P.R, HUEFTE_L, hueften, 0.9)
	_greif(p, -1.0, P.R, HUEFTE_R, hueften, -0.9)
	p.d[P.HL] = v(0.3, 0, -0.9) * hueften
	p.d[P.HR] = v(0.3, 0, 0.9) * hueften


## Winken: das Gewicht auf links, die Rechte hoch, Unterarm und Hand winken, der Kopf neigt sich freundlich.
static func _winken(t: float, p: FigRig.Pose) -> void:
	var hoch := _aus(t, 0.0, 0.12) * (1.0 - _w(t, 0.9, 1.0))
	var wink := _s(t * 3.0) * hoch
	_gewicht(p, 0.55 * hoch)
	_atem(t, p, 2.0, 0.5)
	p.d[P.R] += v(-0.04 * hoch, 0.06 * hoch, 0.06 * hoch)
	p.d[P.K] += v(-0.08 * hoch, -0.12 * hoch, -0.12 * hoch + 0.03 * wink)
	_arme_locker(p, 0.0, 0.2)
	p.d[P.OR] += v(-0.25, 0.0, -2.1 - 0.08 * wink) * hoch
	p.d[P.UR] = v(0.0, 0.0, -0.4 * wink - 0.35 * hoch)
	p.d[P.UR].x -= 0.35 * hoch
	p.d[P.HR] = v(0, 0, -0.35 * wink)
	_stand(p, FL0, FR0, 0.14, -0.16, 0.0, 0.18 * hoch)


## Jubeln: ausholen in die Hocke, hoch mit beiden Armen, weich landen (zwei Sprünge je Durchlauf).
static func _jubeln(t: float, p: FigRig.Pose) -> void:
	var u := fposmod(t * 2.0, 1.0)
	# 0..0,25 Hocke, 0,25..0,7 in der Luft, 0,7..1 Landung und federn.
	var flug := 0.0
	if u >= 0.25 and u < 0.7:
		var k := (u - 0.25) / 0.45
		flug = 4.0 * k * (1.0 - k)
	var hock := FigRig.puls(u, -0.05, 0.2, 0.3) + FigRig.puls(u, 0.68, 0.8, 1.05)
	var arme := 0.55 + 0.45 * (_aus(u, 0.12, 0.3) * (1.0 - _w(u, 0.72, 1.0)))
	p.ort = Vector3(0.0, 0.2 * flug - 0.09 * hock, 0.0)
	p.d[P.R] = v(0.18 * hock - 0.14 * flug, 0.0)
	p.d[P.K] = v(-0.35 * arme + 0.12 * hock, 0.18 * _s(t))
	p.d[P.OL] = v(-2.65 * arme, 0.0, 0.2 + 0.4 * arme + 0.15 * _s(u * 2.0))
	p.d[P.OR] = v(-2.65 * arme, 0.0, -0.2 - 0.4 * arme - 0.15 * _s(u * 2.0 + 0.25))
	p.d[P.UL].x = -0.2 - 0.9 * hock * (1.0 - arme) - 0.35 * (1.0 - arme)
	p.d[P.UR].x = -0.2 - 0.9 * hock * (1.0 - arme) - 0.35 * (1.0 - arme)
	# Füße: am Boden fest, in der Luft angezogen.
	var fuss := 0.2 * flug - 0.06 * flug
	var zieh := 0.6 * flug
	_stand(p, FL0 + v(0, fuss), FR0 + v(0, fuss), 0.14, -0.16, zieh, zieh)


# --- Wächter ------------------------------------------------------------------------

static func _wache(t: float, p: FigRig.Pose) -> void:
	# Stramm, der Speer steht senkrecht neben dem Fuß; ab und zu geht der Blick zur Seite.
	var blick := FigRig.puls(t, 0.3, 0.42, 0.56) - FigRig.puls(t, 0.68, 0.8, 0.94)
	_gewicht(p, 0.12 * _s(t), -0.012)
	_atem(t, p, 2.0, 0.8)
	p.d[P.R].x -= 0.04
	p.d[P.K] += v(-0.03, 0.6 * blick)
	p.d[P.OR] = v(-0.62, 0, -0.16)
	p.d[P.UR] = v(-0.95)
	P._halt(p, -PI * 0.5)
	p.d[P.OL] = v(-0.3, -0.25, 0.12)
	p.d[P.UL] = v(-1.15)
	_stand(p, Vector3(0.12, 0, 0.0), Vector3(-0.12, 0, 0.0), 0.06, -0.06)


## Angriff: Gewicht zurück und Speer zurückziehen (Anlauf), Ausfall nach vorn mit hartem Stoß (Aufprall bei 0,5),
## kurz nachfedern, zurück in die Grundstellung.
const ANGRIFF_STOSS := 0.5


static func _angriff(t: float, p: FigRig.Pose) -> void:
	var zurueck := _w(t, 0.04, 0.36) * (1.0 - _w(t, 0.38, ANGRIFF_STOSS))
	var vor := _hart(t, 0.38, ANGRIFF_STOSS) * (1.0 - _aus(t, 0.62, 0.98))
	var feder := FigRig.puls(t, ANGRIFF_STOSS, 0.53, 0.62)
	# Der vordere (linke) Fuß gleitet im Ausfall nach vorn und kommt danach zurück.
	var schritt := _hart(t, 0.36, 0.47) * (1.0 - _w(t, 0.66, 0.92))
	var heb := FigRig.puls(t, 0.36, 0.42, 0.48) + FigRig.puls(t, 0.66, 0.79, 0.92)
	p.ort = Vector3(0.0, -0.06 - 0.03 * zurueck - 0.1 * vor, -0.08 * zurueck + 0.16 * vor + 0.02 * feder)
	p.d[P.W] = v(0, -0.35 * zurueck + 0.25 * vor, 0)
	p.d[P.R] = v(0.06 - 0.06 * zurueck + 0.28 * vor + 0.04 * feder, -0.25 * zurueck + 0.18 * vor, 0.0)
	p.d[P.K] = v(-0.08 - 0.2 * vor, 0.5 * zurueck - 0.35 * vor)
	p.d[P.OR] = v(0.35 * zurueck - 0.45 - 1.25 * vor, 0.15, -0.22 + 0.1 * zurueck)
	p.d[P.UR] = v(-1.35 - 0.35 * zurueck + 1.25 * vor)
	P._halt(p, -0.1 + 0.08 * vor + 0.04 * feder)
	p.d[P.OL] = v(-0.75 - 0.1 * vor, -0.75, 0.1)
	p.d[P.UL] = v(-1.3)
	_stand(p, Vector3(0.14, 0.05 * heb, 0.14 + 0.22 * schritt), Vector3(-0.13, 0, -0.16), 0.15, -0.35, 0.0, 0.3 * vor)


## Block: geduckt hinter dem Schild; der Treffer (0,4375) stößt Schild und Körper zurück, der hintere Fuß stemmt.
const BLOCK_TREFFER := 0.4375


static func _block(t: float, p: FigRig.Pose) -> void:
	var ruck := _hart(t, BLOCK_TREFFER - 0.03, BLOCK_TREFFER) * (1.0 - _aus(t, BLOCK_TREFFER, 0.75))
	var lauer := 0.5 + 0.5 * _s(t * 2.0 + 0.1)
	p.ort = Vector3(0.0, -0.15 - 0.015 * lauer + 0.02 * ruck, -0.07 * ruck)
	p.d[P.W] = v(0, -0.28, 0)
	p.d[P.R] = v(0.25 - 0.18 * ruck, -0.02 + 0.06 * ruck, 0.0)
	p.d[P.K] = v(0.08 - 0.06 * ruck, 0.3 - 0.05 * ruck)
	p.d[P.OL] = v(-1.15 + 0.3 * ruck, -1.0, 0.1)
	p.d[P.UL] = v(-1.45 + 0.15 * ruck)
	p.d[P.OR] = v(0.3 + 0.08 * ruck, 0, -0.3)
	p.d[P.UR] = v(-1.3)
	P._halt(p, -1.25)
	_stand(p, Vector3(0.15, 0, 0.2), Vector3(-0.13, 0, -0.2), 0.1, -0.4, 0.0, 0.18 + 0.15 * ruck)


## Üben am Pfahl: Ausfallschritt mit zwei schnellen Stößen, dann den Schild hoch und zurück.
const UEBEN_STOSS := [0.25, 0.40625]


static func _ueben(t: float, p: FigRig.Pose) -> void:
	var s1 := _hart(t, 0.15, UEBEN_STOSS[0]) * (1.0 - _aus(t, 0.27, 0.34))
	var s2 := _hart(t, 0.32, UEBEN_STOSS[1]) * (1.0 - _aus(t, 0.44, 0.56))
	var stoss := maxf(s1, s2)
	var aus := _w(t, 0.08, 0.2) * (1.0 - _w(t, 0.56, 0.7))
	var deck := FigRig.puls(t, 0.58, 0.72, 0.94)
	var heb := FigRig.puls(t, 0.06, 0.13, 0.2) + FigRig.puls(t, 0.56, 0.63, 0.7)
	p.ort = Vector3(0.0, -0.06 - 0.06 * aus - 0.04 * stoss - 0.03 * deck, 0.1 * aus + 0.1 * stoss - 0.04 * deck)
	p.d[P.W] = v(0, -0.3 * aus + 0.2 * stoss, 0)
	p.d[P.R] = v(0.08 + 0.22 * stoss - 0.06 * deck, -0.15 * aus + 0.15 * stoss - 0.2 * deck)
	p.d[P.K] = v(-0.05 - 0.1 * stoss, 0.3 * aus - 0.2 * stoss + 0.2 * deck)
	p.d[P.OR] = v(0.2 - 1.45 * stoss, 0.1, -0.15)
	p.d[P.UR] = v(-1.3 + 1.15 * stoss)
	P._halt(p, -0.2 + 0.2 * stoss)
	p.d[P.OL] = v(-0.6 - 0.55 * deck, -0.5 - 0.5 * deck, 0.1)
	p.d[P.UL] = v(-1.2 - 0.3 * deck)
	_stand(p, Vector3(0.13, 0.05 * heb, 0.06 + 0.24 * aus), Vector3(-0.12, 0, -0.14), 0.12, -0.3, 0.0, 0.2 * stoss)


# --- Truppen (Fassung 3): Bogenschuss, Spähen, Horn -----------------------------------

## Lage des Bogens in der linken Hand: Die Sehne liegt vom Griff aus entgegen `vor` (zum Schützen hin), die
## Wurfarme stehen längs `auf` (wird senkrecht zu `vor` gerichtet).
static func _bogen_basis(vor: Vector3, auf: Vector3) -> Basis:
	var s := P.bogen_sehne()
	var ruhe := Basis(s, Vector3(0, 0, 1).cross(s), Vector3(0, 0, 1))
	var a := -vor.normalized()
	var c := (auf - a * auf.dot(a)).normalized()
	return Basis(a, c.cross(a), c) * ruhe.transposed()


## Dreht ein Handgelenk so, dass die Hand im Raum der Figur die Lage `soll` hat (w = Anteil, 0 = locker).
static func _hand_lage(p: FigRig.Pose, hand: int, unterarm: int, soll: Basis, w := 1.0) -> void:
	var lokal := (A._xf(p, unterarm).basis.inverse() * soll).orthonormalized()
	p.d[hand] = Quaternion.IDENTITY.slerp(lokal.get_rotation_quaternion(), clampf(w, 0.0, 1.0)).get_euler()


## Bogenschuss: seitlich zum Ziel (+Z). Pfeil aus dem Köcher, auflegen, Bogen heben und zum Kinn ausziehen,
## halten, lösen (P.BOGEN_SCHUSS): die Zughand schnellt zurück, der Bogen kippt nach, dann senken.
static func _bogen(t: float, p: FigRig.Pose) -> void:
	var schuss := P.BOGEN_SCHUSS
	var nach := t >= schuss
	var heben := _w(t, 0.22, 0.42) * (1.0 - _w(t, schuss + 0.08, 0.94))
	var koecher := FigRig.puls(t, 0.0, 0.1, 0.21)
	var ruck := FigRig.puls(t, schuss, schuss + 0.03, schuss + 0.22)
	# Heben und Ausziehen gehen zusammen: So bleibt die Sehne in Reichweite der Zughand.
	var zug := _w(t, 0.24, 0.46)
	var haft := _w(t, 0.14, 0.26)
	var dreh := _w(t, 0.15, 0.27)
	if nach:
		zug = 1.0 + 0.24 * _aus(t, schuss, schuss + 0.035)
		haft = 1.0 - _w(t, schuss + 0.06, 0.98)
		# Die Hand löst sich gleich nach dem Schuss, solange der Arm noch oben ist.
		dreh = 1.0 - _w(t, schuss + 0.02, schuss + 0.1)
	if t >= 0.125 and t < 0.46875:
		p.wz = P.WZ_PFEIL
	elif t >= 0.46875 and t < schuss:
		p.wz = P.WZ_ZUG
	p.ort = Vector3(0.0, -0.04 - 0.015 * heben, 0.0)
	p.d[P.W] = v(0.0, -0.55 - 0.37 * heben, 0.0)
	p.d[P.R] = v(0.04 - 0.07 * heben - 0.03 * ruck, -0.1 - 0.35 * heben - 0.2 * koecher, 0.0)
	# Der Kopf bleibt beim Ziel, wie weit sich der Körper auch abwendet.
	p.d[P.K] = v(-0.02 - 0.03 * heben, -((p.d[P.W] as Vector3).y + (p.d[P.R] as Vector3).y) - 0.08, 0.04 * heben)
	_atem(t, p, 2.0, 0.5 * (1.0 - heben))
	_arme_locker(p, 0.0, 0.3)
	_stand(p, Vector3(0.05, 0, 0.2), Vector3(-0.06, 0, -0.2), -0.2, -1.05)
	var frei := A._hand(p, -1.0)
	# Anker der Zughand rechts am Kinn; von dort liegt der Pfeil nach vorn, leicht erhoben.
	var vor := Vector3(0.0, 0.1, 1.0).normalized()
	var quer := Vector3(-0.9, 0.44, 0.0)
	quer = (quer - vor * quer.dot(vor)).normalized()
	var nocke := A._xf(p, P.K) * Vector3(-0.15, 1.17, 0.09) - quer * 0.04
	var g1 := _bogen_basis(vor, Vector3(0.1, 1.0, 0.0).rotated(Vector3.RIGHT, 0.35 * ruck))
	var g0 := _bogen_basis(Vector3(0.25, -0.2, 0.95), Vector3(0.5, 0.8, 0.3))
	var g := Basis(g0.get_rotation_quaternion().slerp(g1.get_rotation_quaternion(), heben))
	var links1 := nocke + vor * P.BOGEN_AUSZUG - g1 * (P.BOGEN_GRIFF - (P.GELENKE[P.HL][2] as Vector3))
	# Gesenkt liegt der Bogen quer vor dem Leib, die Sehne zum Körper: dort legt die Rechte den Pfeil auf.
	var links := Vector3(0.02, 0.82, 0.25).lerp(links1, heben) + vor * 0.02 * ruck
	A._merke("bogenhand", A._arm(p, 1.0, links, 0.2))
	_hand_lage(p, P.HL, P.UL, g)
	# Zughand: über die rechte Schulter zum Köcher, dann an die Sehne, die sie bis zum Anker auszieht.
	var hl := A._xf(p, P.HL)
	var sehne := hl * (P.BOGEN_GRIFF + P.bogen_sehne() * lerpf(P.BOGEN_SEHNE, P.BOGEN_AUSZUG, zug))
	var richt := -(hl.basis * P.bogen_sehne())
	var quer_r := Vector3(-0.9, 0.44, 0.0)
	quer_r = (quer_r - richt * quer_r.dot(richt)).normalized()
	A._merke("zughand", A._arm(p, -1.0, frei.lerp(sehne + quer_r * 0.04, haft), -0.8 * haft))
	# Der Griff zum Köcher in Gelenkwinkeln (Oberarm hoch, Ellbogen ganz gebeugt): so schwingt der Arm ruhig hinauf.
	for e in [[P.OR, v(-2.5, 0.0, -0.3)], [P.UR, v(-2.05)]]:
		p.d[e[0]] = Quaternion.from_euler(p.d[e[0]]).slerp(Quaternion.from_euler(e[1]), koecher).get_euler()
	_hand_lage(p, P.HR, P.UR, Basis(quer_r.cross(richt), quer_r, richt), dreh)


## Spähen: rechtes Knie am Boden, linker Fuß aufgestellt, Hand über den Augen; der Blick wandert weit nach
## links und nach rechts, die Linke stützt sich aufs Knie.
static func _spaehen(t: float, p: FigRig.Pose) -> void:
	var links := FigRig.puls(t, 0.06, 0.24, 0.46)
	var rechts := FigRig.puls(t, 0.52, 0.7, 0.94)
	var blick := links - rechts
	p.ort = Vector3(0.0, -0.31 + 0.012 * _s(t * 2.0), 0.03)
	p.d[P.W] = v(0.0, 0.1 * blick, 0.0)
	p.d[P.R] = v(0.3 + 0.05 * absf(blick), 0.3 * blick, 0.0)
	p.d[P.K] = v(-0.3, 0.6 * blick, 0.05 * blick)
	_atem(t, p, 2.0, 0.6)
	_arme_locker(p, 0.0, 0.3)
	_stand(p, Vector3(0.14, 0, 0.21), Vector3(-0.13, 0, -0.3), 0.12, -0.1, 0.0, 1.3)
	_greif(p, -1.0, P.K, STIRN_R + v(0.0, 0.03, 0.04), 1.0, -0.5)
	p.d[P.HR] = v(0.9, 0.0, 0.5)
	var knie := A._xf(p, P.SL) * ((P.GELENKE[P.SL][2] as Vector3) + Vector3(0.0, 0.06, 0.08))
	# Dreht sich der Rumpf weg, löst sich die Hand ein Stück vom Knie statt den Arm zu überstrecken.
	var schulter := A._xf(p, P.R) * (P.GELENKE[P.OL][2] as Vector3)
	A._merke("kniehand", A._arm(p, 1.0, schulter + (knie - schulter).limit_length(0.45), 0.5))
	p.d[P.HL] = v(0.5, 0.0, 0.0)


## Hornsignal: Stand breit, die Rechte führt das Horn an den Mund, Kopf in den Nacken, die Brust voraus
## (Ton ab P.HORN_TON), die Linke stemmt sich in die Hüfte.
static func _horn(t: float, p: FigRig.Pose) -> void:
	var hoch := _aus(t, 0.04, 0.2) * (1.0 - _w(t, 0.78, 0.96))
	var blas := FigRig.puls(t, 0.2, P.HORN_TON + 0.05, 0.74)
	p.wz = P.WZ_HORN
	_gewicht(p, 0.25 * hoch)
	_atem(t, p, 1.0, 1.0 - blas)
	p.d[P.R] += v(-0.1 * blas, 0.25 * hoch)
	p.d[P.K] += v(-0.2 * hoch - 0.1 * blas, -0.2 * hoch)
	_arme_locker(p, 0.0, 0.2)
	_stand(p, FL0 + v(0.03), FR0 + v(-0.03), 0.2, -0.22)
	_greif(p, 1.0, P.R, HUEFTE_L, hoch, 0.9)
	p.d[P.HL] = v(0.3, 0, -0.9) * hoch
	# Das Horn zeigt vom Mund nach vorn oben; der Unterarm kommt von unten rechts.
	var kb := A._xf(p, P.K)
	var achse := kb.basis * Vector3(0.0, 0.42, 0.9).normalized()
	var arm := kb.basis * Vector3(-0.45, -0.85, 0.1)
	arm = (arm - achse * arm.dot(achse)).normalized()
	var soll := Basis(arm.cross(achse), arm, achse)
	var ziel := kb * Vector3(0.0, 1.215, 0.2) - soll * (P.HORN_MUND - (P.GELENKE[P.HR][2] as Vector3))
	var bogen := A._xf(p, P.R).basis * Vector3(0.0, 0.0, 0.2 * sin(PI * hoch))
	var rest := A._arm(p, -1.0, A._hand(p, -1.0).lerp(ziel, hoch) + bogen, -0.6 * hoch)
	A._merke("hornhand", rest)
	_hand_lage(p, P.HR, P.UR, soll, hoch)


# --- Verteiler ----------------------------------------------------------------------

static func _stelle(nr: int, t: float, p: FigRig.Pose) -> void:
	if GANG.has(nr):
		_gang(nr, t, p)
		return
	match nr:
		P.WARTEN:
			_warten(t, p)
		P.UMSEHEN:
			_umsehen(t, p)
		P.STRECKEN:
			_strecken(t, p)
		P.STIRN:
			_stirn(t, p)
		P.WINKEN:
			_winken(t, p)
		P.JUBELN:
			_jubeln(t, p)
		P.WACHE:
			_wache(t, p)
		P.ANGRIFF:
			_angriff(t, p)
		P.BLOCK:
			_block(t, p)
		P.UEBEN:
			_ueben(t, p)
		P.REDEN:
			_reden(t, p)
		P.FEIERABEND:
			_feierabend(t, p)
		P.BOGEN:
			_bogen(t, p)
		P.SPAEHEN:
			_spaehen(t, p)
		P.HORN:
			_horn(t, p)
