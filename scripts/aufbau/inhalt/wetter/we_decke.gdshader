// Aufbau-Inhalt, Wetter: Decke über fremden Meshes (material_overlay) – Nässe, Schnee, Jahreszeit.
// Liest die Vertexfarbe des Meshes darunter und zeichnet es mit geänderter Oberfläche noch einmal,
// durchsichtig, wo nichts zu ändern ist. So braucht kein fremdes Material angefasst zu werden.
//   Jahreszeit: nur Grünes wird umgefärbt (Laub, Gras, Wiese), Holz und Stein bleiben.
//   Nässe: dunkler, glatter, mit einem Schimmer des Himmels im flachen Blick. Keine Wasserfläche.
//   Schnee: dünne weiße Schicht, zuerst auf flachen Flächen, zuletzt an den Hängen.
// Wind: `wiegen` = 1 wiederholt die Auslenkung von bi_wind.gdshader (UV.x), damit die Decke auf
// wogendem Korn und Bäumen liegen bleibt.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_disabled;

uniform float nass = 0.0;
uniform float schnee = 0.0;
uniform vec3 schnee_farbe : source_color = vec3(0.94, 0.95, 0.96);
uniform vec3 saison_ton : source_color = vec3(0.85, 0.54, 0.2);
uniform float saison = 0.0;
uniform vec3 himmel : source_color = vec3(0.7, 0.75, 0.8);
uniform float wiegen = 0.0;
// 1 = dieses Mesh ist ein Boden, dessen eigenes Material die Nässe selbst zeigt (scripts/dorf/look.gd setzt das je
// Mesh mit set_instance_shader_parameter). Dort lässt die Decke Nässe und Schimmer weg: Sie zeichnete den Boden
// sonst glatt und mit Himmelsschimmer über dessen Struktur – nachts im Regen sah er aus wie stehendes Wasser.
// Schnee und Jahreszeit bleiben.
instance uniform float boden_eigen = 0.0;
uniform float wind = 1.0;
uniform vec2 wind_richtung = vec2(0.94, 0.34);

varying vec3 farbe_srgb;
varying vec3 welt;
varying float streuung;

float zufall(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

// Weiches Rauschen 0..1 über die Fläche.
float wolke(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = zufall(vec3(i, 1.7));
	float b = zufall(vec3(i + vec2(1.0, 0.0), 1.7));
	float c = zufall(vec3(i + vec2(0.0, 1.0), 1.7));
	float d = zufall(vec3(i + vec2(1.0, 1.0), 1.7));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	if (wiegen > 0.5 && UV.x > 0.0001) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float ph = TIME * 1.6 - dot(wp.xz, wind_richtung) * 0.42;
		float s = (0.3 + sin(ph) * 0.7 + sin(ph * 2.7 + wp.z * 0.9) * 0.22) * UV.x * wind;
		vec3 off = vec3(wind_richtung.x, 0.0, wind_richtung.y) * s;
		VERTEX += (vec4(off, 0.0) * MODEL_MATRIX).xyz;
	}
	farbe_srgb = COLOR.rgb;
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Je Objekt (auch je MultiMesh-Instanz) ein eigener Wert: Nicht jeder Baum färbt sich gleich.
	streuung = zufall(floor(MODEL_MATRIX[3].xyz * 4.0));
	// Einen Hauch zur Kamera ziehen, damit die Decke nie mit dem Mesh darunter flimmert.
	vec3 zur_kamera = CAMERA_POSITION_WORLD - welt;
	float weit = length(zur_kamera);
	vec3 zug = zur_kamera / max(weit, 0.001) * (0.004 + weit * 0.0003);
	VERTEX += (vec4(zug, 0.0) * MODEL_MATRIX).xyz / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec3 s = farbe_srgb;
	vec3 c = mix(pow((s + vec3(0.055)) / 1.055, vec3(2.4)), s / 12.92, lessThan(s, vec3(0.04045)));
	float hell = dot(c, vec3(0.2126, 0.7152, 0.0722));

	// Jahreszeit: Grünanteil der Vertexfarbe entscheidet.
	float gruen = clamp((s.g - max(s.r, s.b * 1.05)) * 7.0, 0.0, 1.0);
	vec3 ton = saison_ton * mix(0.72, 1.28, streuung);
	ton.g *= mix(1.12, 0.86, streuung);
	vec3 umgefaerbt = ton * (hell / max(dot(saison_ton, vec3(0.2126, 0.7152, 0.0722)), 0.05));
	float a_saison = saison * gruen;
	vec3 aus = a_saison > 0.0 ? mix(c, umgefaerbt, 0.9 * a_saison) : c;

	// Nässe.
	vec3 n_welt = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float flach = clamp(n_welt.y, 0.0, 1.0);
	float a_nass = nass * mix(0.55, 1.0, flach) * (1.0 - boden_eigen);
	aus *= mix(1.0, 0.6, a_nass);
	float blick = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	// Schnee: Grenze wandert mit der Menge von flach nach steil; kantig je Fläche, mit etwas Streuung.
	// Solange wenig liegt, bleiben Flecken frei (weiches Muster über das Land).
	float korn = zufall(floor(welt * 1.3)) * 0.14;
	float flecken = (wolke(welt.xz * 0.21) * 0.6 + wolke(welt.xz * 0.9 + 7.3) * 0.25) / 0.85;
	float grenze = mix(1.3, 0.2, schnee);
	float a_schnee = smoothstep(grenze, grenze + 0.1, n_welt.y + korn + (flecken - 0.5) * 0.9 * (1.0 - schnee))
		* step(0.001, schnee);
	aus = mix(aus, schnee_farbe, a_schnee);

	ALBEDO = aus;
	ROUGHNESS = 1.0;
	// Schimmer: Nasse Flächen spiegeln den Himmel, je flacher der Blick, desto mehr.
	EMISSION = himmel * (0.03 + 0.5 * blick) * a_nass * (1.0 - a_schnee);
	ALPHA = clamp(max(max(a_saison, a_nass * 0.92), a_schnee), 0.0, 1.0);
}
