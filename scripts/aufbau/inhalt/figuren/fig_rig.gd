extends RefCounted
## Figuren-Bibliothek für den Aufbau: Gerüst (Gelenke), gebackene Posen und der eine Shader für alle Figuren.
##
## Eine Figur ist EIN Mesh mit EINEM Material. Jede Ecke gehört zu einem Gelenk (UV.x); die Bewegung rechnet der
## Vertex-Shader aus einer kleinen Posen-Textur. So lassen sich hunderte Figuren in einem MultiMesh zeichnen.
##
## INSTANCE_CUSTOM je Figur:
##   x = Takt: Phase der Animation im Bogenmaß, ein Durchlauf = TAU (2 Pi)
##   y = Tätigkeit als Zahl (siehe fig_posen.gd bzw. fig_tiere.gd)
##   z = Keim 0..1 für kleine Farbvarianten (0 = Grundfarben)
##   w = Überblenden: vorherige Tätigkeit + Anteil 0..0,99 (0 = kein Überblenden)
##       oder negativ: kein Überblenden, der Shader zählt den Takt selbst weiter, x + |w| * uhr (Bogenmaß je Sekunde)
##
## Ecken: COLOR = Farbe, UV.x = Gelenk, UV.y = Maske (0 fest, 1 Haut, 2 Haar, 3 Stoff/Wolle/Gefieder),
## UV2.y = Gruppe: 1 Bauch, 2 Brust (Körperbau aus dem Keim), 10..13 Frisur, 20..23 Bart (eine Variante je Keim).
## CUSTOM0 = dieselbe Farbe roh (RGBA8, a = 1); der Shader nimmt sie vor COLOR, damit Web/iPad (GLES3) nicht schwarz wird.
## UV2.x = Werkzeug-Nummer (0 = immer sichtbar, sonst nur, wenn die Tätigkeit dieses Werkzeug zeigt;
## 32 + n = immer sichtbar, außer die Tätigkeit zeigt Werkzeug n).

## Stützstellen je Durchlauf; dazwischen mischt der Shader linear. Ein Gerüst kann mehr verlangen (neu(..., proben)):
## Die Menschen nehmen 64, damit ein Aufprall hart bleibt.
const PROBEN := 24

const SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
uniform sampler2D posen : filter_nearest, repeat_disable;
uniform sampler2D rig : filter_nearest, repeat_disable;
uniform int gelenke = 14;
uniform int proben = 24;
uniform int anzahl = 1;
// Uhr für Figuren, die ihren Takt nicht selbst schreiben (w negativ).
uniform float uhr = 0.0;
varying vec3 tint;

// Drehung aus einem Drehvektor (Achse mal Winkel). Solche Vektoren lassen sich ohne Sprünge mischen.
mat3 dreh(vec3 r) {
	float w = length(r);
	if (w < 0.00001) {
		return mat3(1.0);
	}
	vec3 k = r / w;
	float s = sin(w);
	float c = cos(w);
	float u = 1.0 - c;
	return mat3(
		vec3(c + k.x * k.x * u, k.x * k.y * u + k.z * s, k.x * k.z * u - k.y * s),
		vec3(k.x * k.y * u - k.z * s, c + k.y * k.y * u, k.y * k.z * u + k.x * s),
		vec3(k.x * k.z * u + k.y * s, k.y * k.z * u - k.x * s, c + k.z * k.z * u));
}

vec4 probe(int anim, int a, int b, float t, int j) {
	int w = gelenke + 1;
	return mix(texelFetch(posen, ivec2(a * w + j, anim), 0), texelFetch(posen, ivec2(b * w + j, anim), 0), t);
}

void vertex() {
	int j = int(UV.x + 0.5);
	int anim = clamp(int(INSTANCE_CUSTOM.y + 0.5), 0, anzahl - 1);
	float blende = max(INSTANCE_CUSTOM.w, 0.0);
	int alt = clamp(int(blende), 0, anzahl - 1);
	float alt_w = fract(blende);
	float takt = INSTANCE_CUSTOM.x + max(-INSTANCE_CUSTOM.w, 0.0) * uhr;
	float f = fract(takt / TAU) * float(proben);
	int a = min(int(f), proben - 1);
	int b = (a + 1) % proben;
	float t = f - float(a);
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	int zeig = int(UV2.x + 0.5);
	if (zeig > 0) {
		int wz = int(texelFetch(posen, ivec2(a * (gelenke + 1) + gelenke, anim), 0).w + 0.5);
		// Ab 32 umgekehrt: immer sichtbar, außer das Werkzeug zeig - 32 ist gezeigt (ruhende Sehne, Horn am Gürtel).
		if (zeig >= 32 ? wz == zeig - 32 : wz != zeig) {
			v = texelFetch(rig, ivec2(j, 0), 0).xyz;
		}
	}
	// Gruppen (UV2.y): 1 Bauch, 2 Brust wachsen mit dem Körperbau aus dem Keim; 10..13 Frisur, 20..23 Bart: nur die
	// gewählte Variante bleibt, die anderen fallen auf ihr Gelenk zusammen. Keim 0 = Grundform (Variante 0).
	int gruppe = int(UV2.y + 0.5);
	float k0 = INSTANCE_CUSTOM.z;
	if (gruppe >= 10) {
		int art = gruppe / 10;
		int wahl = 0;
		if (k0 > 0.0005) {
			wahl = int(fract(k0 * (art == 1 ? 5.13 : 11.7)) * 3.999);
		}
		if (gruppe - art * 10 != wahl) {
			v = texelFetch(rig, ivec2(j, 0), 0).xyz;
		}
	} else if (gruppe > 0 && k0 > 0.0005) {
		float bau = fract(k0 * 2.71) * 2.0 - 1.0;
		float breit = 1.0 + (gruppe == 1 ? 0.08 : 0.045) * bau;
		v.x *= breit;
		v.z *= (gruppe == 1 && v.z > 0.0) ? 1.0 + 0.2 * bau : breit;
	}
	for (int i = 0; i < 6; i++) {
		if (j < 0) {
			break;
		}
		vec4 r = texelFetch(rig, ivec2(j, 0), 0);
		vec3 e = probe(anim, a, b, t, j).xyz;
		if (alt_w > 0.001) {
			e = mix(e, probe(alt, a, b, t, j).xyz, alt_w);
		}
		mat3 m = dreh(e);
		v = r.xyz + m * (v - r.xyz);
		n = m * n;
		j = int(r.w + 0.5) - 1;
	}
	vec3 o = probe(anim, a, b, t, gelenke).xyz;
	if (alt_w > 0.001) {
		o = mix(o, probe(alt, a, b, t, gelenke).xyz, alt_w);
	}
	VERTEX = v + o;
	NORMAL = n;
	// Farbe der Ecke: bevorzugt roh aus CUSTOM0 (siehe fig_netz.teil), sonst COLOR. Im GLES3-/Web-Renderer ist
	// COLOR hier schon mit der Instanzfarbe des MultiMesh multipliziert (ohne use_colors schwarz).
	vec3 c3 = CUSTOM0.a > 0.5 ? CUSTOM0.rgb : COLOR.rgb;
	float keim = INSTANCE_CUSTOM.z;
	if (keim > 0.0005) {
		int maske = int(UV.y + 0.5);
		float h1 = fract(keim * 7.31);
		float h2 = fract(keim * 13.7);
		float h3 = fract(keim * 3.17);
		if (maske == 1) {
			c3 *= mix(vec3(1.04, 1.03, 1.02), vec3(0.74, 0.66, 0.6), h1 * h1);
		} else if (maske == 2) {
			c3 = mix(c3, vec3(0.82, 0.68, 0.42), step(0.62, h2));
			c3 = mix(c3, vec3(0.24, 0.19, 0.16), step(0.82, h2));
			c3 *= 0.85 + 0.3 * h3;
		} else if (maske == 3) {
			c3 *= mix(vec3(0.84, 0.86, 0.9), vec3(1.05, 1.02, 0.96), h3);
		}
		c3 = clamp(c3, vec3(0.0), vec3(1.0));
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// GLES3 (Web, iPad) beleuchtet im sRGB-Raum: die Farbe unverändert lassen, sonst wird sie doppelt dunkel.
	tint = c3;
#else
	tint = mix(pow((c3 + vec3(0.055)) / 1.055, vec3(2.4)), c3 / 12.92, lessThan(c3, vec3(0.04045)));
#endif
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
"""


## Eine Pose: Drehung je Gelenk (Euler wie Basis.from_euler; die Textur speichert sie als Drehvektor), Versatz der ganzen Figur, gezeigtes Werkzeug.
class Pose:
	var d: Array = []
	var ort := Vector3.ZERO
	var wz := 0

	func _init(n: int) -> void:
		d.resize(n)
		d.fill(Vector3.ZERO)


static var _cache := {}


## Gerüst anlegen. gelenke: Array aus [Name, Elter (-1 = keiner), Drehpunkt]. namen: Tätigkeiten in der
## Reihenfolge ihrer Nummern. posen: `func(nr: int, t: float, p: Pose)` füllt die Pose zum Takt t (0..1).
static func neu(name: String, gelenke: Array, namen: Array, posen: Callable, proben := PROBEN) -> Dictionary:
	if _cache.has(name):
		return _cache[name]
	var rig := {"name": name, "gelenke": gelenke, "posen": posen, "namen": namen, "index": {}, "proben": proben}
	for i in gelenke.size():
		rig.index[str(gelenke[i][0])] = i
	_cache[name] = rig
	return rig


static func pose(rig: Dictionary, nr: int, t: float) -> Pose:
	var p := Pose.new((rig.gelenke as Array).size())
	(rig.posen as Callable).call(nr, fposmod(t, 1.0), p)
	return p


## Nummer einer Tätigkeit zu ihrem Namen (-1, wenn unbekannt).
static func nummer(rig: Dictionary, name: String) -> int:
	return (rig.namen as Array).find(name)


## Lage eines Gelenks (im Raum der Figur) zur Tätigkeit nr im Takt t (0..1): derselbe Weg wie im Shader.
## Damit lassen sich Dinge an Hand oder Kopf heften oder Posen prüfen.
static func gelenk_xf(rig: Dictionary, nr: int, t: float, gelenk: int) -> Transform3D:
	return _kette(rig, pose(rig, nr, t), gelenk)


static func _kette(rig: Dictionary, p: Pose, gelenk: int) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var j := gelenk
	while j >= 0:
		var g: Array = rig.gelenke[j]
		var punkt: Vector3 = g[2]
		var b := Basis.from_euler(p.d[j])
		xf = Transform3D(b, punkt - b * punkt) * xf
		j = int(g[1])
	xf.origin += p.ort
	return xf


## Ein Punkt der Ruhepose (z. B. Stiefelsohle) nach der Bewegung.
static func punkt(rig: Dictionary, nr: int, t: float, gelenk: int, ruhe: Vector3) -> Vector3:
	return gelenk_xf(rig, nr, t, gelenk) * ruhe


## Posen-Textur: Zeile = Tätigkeit, je Stützstelle (gelenke + 1) Texel: Drehvektoren (Achse mal Winkel), dann
## Versatz (w = Werkzeug). Drehvektoren schließen stetig an die vorige Stützstelle an, auch über das Ende hinweg.
static func posen_bild(rig: Dictionary) -> Image:
	var n: int = (rig.gelenke as Array).size()
	var anims: int = (rig.namen as Array).size()
	var proben: int = rig.get("proben", PROBEN)
	var breite := proben * (n + 1)
	var daten := PackedFloat32Array()
	daten.resize(breite * anims * 4)
	for nr in anims:
		var folge: Array = []
		for s in proben:
			var p := pose(rig, nr, float(s) / proben)
			var o := (nr * breite + s * (n + 1)) * 4
			daten[o + n * 4] = p.ort.x
			daten[o + n * 4 + 1] = p.ort.y
			daten[o + n * 4 + 2] = p.ort.z
			daten[o + n * 4 + 3] = float(p.wz)
			folge.append(p.d)
		for j in n:
			# Zwei Runden: Die zweite schließt die erste Stützstelle an die letzte an.
			var vor := Vector3.ZERO
			var q: Array = []
			for s in proben:
				q.append(Basis.from_euler(folge[s][j]).get_rotation_quaternion())
			for runde in 2:
				for s in proben:
					vor = _drehvektor(q[s], vor)
					var o := (nr * breite + s * (n + 1) + j) * 4
					daten[o] = vor.x
					daten[o + 1] = vor.y
					daten[o + 2] = vor.z
	return Image.create_from_data(breite, anims, false, Image.FORMAT_RGBAF, daten.to_byte_array())


## Euler-Drehung (wie Basis.from_euler) als Drehvektor, und zwar als der, der `nah` am nächsten liegt
## (dieselbe Drehung lässt sich um volle Umläufe versetzt schreiben).
static func drehvektor(euler: Vector3, nah := Vector3.ZERO) -> Vector3:
	return _drehvektor(Basis.from_euler(euler).get_rotation_quaternion(), nah)


static func _drehvektor(q: Quaternion, nah: Vector3) -> Vector3:
	var winkel := q.get_angle()
	if winkel < 0.000001:
		return Vector3.ZERO if nah.length() < PI else nah.normalized() * TAU
	var achse := q.get_axis().normalized()
	var best := achse * winkel
	for k in [-1.0, 1.0]:
		var anders: Vector3 = achse * (winkel + TAU * float(k))
		if anders.distance_squared_to(nah) < best.distance_squared_to(nah):
			best = anders
	return best


static func rig_bild(rig: Dictionary) -> Image:
	var n: int = (rig.gelenke as Array).size()
	var daten := PackedFloat32Array()
	daten.resize(n * 4)
	for j in n:
		var punkt: Vector3 = rig.gelenke[j][2]
		daten[j * 4] = punkt.x
		daten[j * 4 + 1] = punkt.y
		daten[j * 4 + 2] = punkt.z
		daten[j * 4 + 3] = float(int(rig.gelenke[j][1]) + 1)
	return Image.create_from_data(n, 1, false, Image.FORMAT_RGBAF, daten.to_byte_array())


## Das eine Material des Gerüsts (für MultiMesh und einzelne MeshInstance3D gleich).
static func material(rig: Dictionary) -> ShaderMaterial:
	if rig.has("material"):
		return rig.material
	var shader: Shader = _cache.get("_shader")
	if shader == null:
		shader = Shader.new()
		shader.code = SHADER
		_cache["_shader"] = shader
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("posen", ImageTexture.create_from_image(posen_bild(rig)))
	mat.set_shader_parameter("rig", ImageTexture.create_from_image(rig_bild(rig)))
	mat.set_shader_parameter("gelenke", (rig.gelenke as Array).size())
	mat.set_shader_parameter("proben", int(rig.get("proben", PROBEN)))
	mat.set_shader_parameter("anzahl", (rig.namen as Array).size())
	rig.material = mat
	return mat


# --- Bausteine für Posen ------------------------------------------------------------

static func s(t: float) -> float:
	return sin(TAU * t)


static func c(t: float) -> float:
	return cos(TAU * t)


## Hügel: 0 bei a, 1 bei b, 0 bei c2 (weich).
static func puls(t: float, a: float, b: float, c2: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(b, c2, t))


## Schlag: holt bis `oben` aus (0 → 1), fährt bis `treff` beschleunigt herab (1 → 0), federt kurz nach und ruht.
static func hieb(t: float, oben := 0.5, treff := 0.64) -> float:
	if t < oben:
		return smoothstep(0.0, oben, t)
	if t < treff:
		var k := (t - oben) / (treff - oben)
		return 1.0 - k * k
	return 0.09 * puls(t, treff, treff + 0.07, treff + 0.2)


## Mischt zwei Teilposen (Dictionary Gelenk → Vector3) nach w (0 = a, 1 = b) in p hinein.
static func misch(p: Pose, a: Dictionary, b: Dictionary, w: float) -> void:
	for j in a:
		p.d[j] += (a[j] as Vector3) * (1.0 - w)
	for j in b:
		p.d[j] += (b[j] as Vector3) * w
