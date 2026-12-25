shader_type spatial;
// Aufbau NEU, Look-Modul: Boden. Die Farbe der Landschaft kommt weiter aus den Vertexfarben (sRGB) der Welt.
// Dazu: sanfte, großflächige Farbverläufe, kleine Unregelmäßigkeiten und Kontaktschatten (Textur von look.gd).
render_mode specular_disabled;

uniform sampler2D kontakt : filter_linear, repeat_disable, hint_default_white;
uniform vec2 ursprung = vec2(-170.0);
uniform vec2 spanne = vec2(340.0);
// Wie stark die Kontaktschatten dunkeln (0 aus).
uniform float kontakt_staerke = 0.62;
// Helligkeitsschwankung der großen Verläufe (± Anteil).
uniform float verlauf = 0.055;
// Wärmere und kühlere Flecken.
uniform float waerme = 0.045;

// Feine Tupfen nah an der Kamera (Grasflecken, Krümel): Stärke und Entfernung, ab der sie verschwunden sind.
uniform float fein = 0.09;
uniform float fein_weite = 75.0;

varying vec3 wpos;

vec3 srgb_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rauschen(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Ein länglicher, weich begrenzter Fleck je Zelle, zufällig gedreht; mal heller, mal dunkler.
float tupfen(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float h = hash(i);
	float w = h * 6.2832;
	vec2 d = f - vec2(0.3 + 0.4 * hash(i + 3.1), 0.3 + 0.4 * hash(i + 7.7));
	d = vec2(d.x * cos(w) + d.y * sin(w), d.y * cos(w) - d.x * sin(w));
	d.x *= 2.2;
	float r = 0.2 + 0.2 * hash(i + 11.3);
	return (1.0 - smoothstep(r * 0.55, r, length(d))) * (h > 0.42 ? 1.0 : -0.85);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// GLES3 (Web, iPad) beleuchtet im sRGB-Raum (wie bi_wind.gdshader): die Farbe unverändert lassen, sonst wird
	// der Boden doppelt dunkel und viel satter als am PC.
	vec3 c = COLOR.rgb;
#else
	vec3 c = srgb_linear(COLOR.rgb);
#endif
	vec2 p = wpos.xz;
	// Helligkeit: kleine und mittlere Flecken (ein paar Meter), nie so groß, dass sie wie ein Schatten wirken.
	float hell = rauschen(p * 0.11) * 0.6 + rauschen(p * 0.31 + 5.3) * 0.4;
	c *= 1.0 + (hell - 0.5) * 2.0 * verlauf;
	// Farbton: großflächig mal sonniger (gelblicher), mal frischer (kühler) – ohne heller oder dunkler zu werden.
	float warm = (smoothstep(0.25, 0.75, rauschen(p * 0.035 + 17.0)) - 0.5) * 2.0;
	c *= vec3(1.0 + warm * waerme, 1.0 + warm * waerme * 0.15, 1.0 - warm * waerme * 1.6);
	// Nah an der Kamera bekommt der Boden feine Tupfen, damit er aus der Nähe nicht leer wirkt; in der Ferne (und
	// sobald ein Tupfen kleiner als ein paar Bildpunkte wäre) blenden sie aus, dort flimmert nichts.
	float nah = 1.0 - smoothstep(fein_weite * 0.3, fein_weite, length(wpos - CAMERA_POSITION_WORLD));
	nah *= 1.0 - smoothstep(0.07, 0.22, fwidth(p.x) + fwidth(p.y));
	if (nah > 0.001 && fein > 0.0) {
		float t = tupfen(p * 0.95) + 0.7 * tupfen(p * 2.1 + 4.7) + 0.6 * tupfen(p * 0.42 + 9.1);
		c *= 1.0 + t * fein * nah;
	}
	float ao = texture(kontakt, (p - ursprung) / spanne).r;
	c *= mix(1.0, ao, kontakt_staerke);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
