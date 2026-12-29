shader_type spatial;
// Strand rund um die Insel (board_view.gd, _build_base): trockener Sand mit weichen Flecken, zum Wasser hin ein
// feuchter Saum mit gewelltem Rand, dazu vereinzelt Muscheln und Kiesel. Keine Bilddateien.

uniform vec3 sand : source_color = vec3(0.804, 0.725, 0.58);
uniform vec3 nass : source_color = vec3(0.68, 0.575, 0.435);  // feuchter Sand
uniform float wasser_h = 0.1;  // Höhe des Meers (board_view.gd, SEA_H)
uniform float saum_h = 0.035;  // so hoch über dem Wasser ist der Sand feucht
uniform float saum_welle = 0.05;  // so weit schwankt der Rand des Saums in der Höhe
uniform float nass_deckung = 0.7;
uniform float saum_weich = 0.02;  // Auslauf des Saums in der Höhe
uniform float flecken = 0.07;  // Helligkeitsunterschied im trockenen Sand
// Die Flächen werden für das Licht um diesen Anteil zur Senkrechten gedreht (wie hang_licht in terrain.gdshader).
uniform float hang_licht = 0.55;
uniform vec3 muschel_a : source_color = vec3(0.97, 0.92, 0.84);
uniform vec3 muschel_b : source_color = vec3(0.90, 0.68, 0.60);
uniform vec3 kiesel : source_color = vec3(0.60, 0.55, 0.49);
uniform float fund_raster = 5.5;  // Zellen je Längeneinheit, höchstens ein Fundstück je Zelle
uniform float fund_r = 0.022;
uniform float fund_anteil = 0.55;

varying vec3 welt;
varying float schraeg;

#include "res://assets/shaders/zufall.gdshaderinc"

float rauschen(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	schraeg = step(NORMAL.y, 0.99);
}

void fragment() {
	vec2 p = welt.xz;
	vec3 c = sand * (1.0 + flecken * (rauschen(p * 2.3) + 0.6 * rauschen(p * 7.0) - 0.8));
	float hoch = welt.y - wasser_h;
	float rand = saum_h + saum_welle * (rauschen(p * 3.1 + 4.0) - 0.4);
	c = mix(c, nass, schraeg * nass_deckung * (1.0 - smoothstep(rand - saum_weich, rand + saum_weich, hoch)));
	// Fundstück der Zelle: Muschel (Fächer mit Rillen) oder Kiesel. Kleiner als ein Bildpunkt wird es blasser.
	vec2 cell = floor(p * fund_raster);
	vec2 seed = vec2(hash(cell + 21.0), hash(cell + 33.0));
	vec2 d = p - (cell + 0.25 + 0.5 * seed) / fund_raster;
	float w = 6.2831853 * hash(cell + 47.0);
	d = vec2(d.x * cos(w) + d.y * sin(w), d.y * cos(w) - d.x * sin(w)) / (fund_r * (0.75 + 0.5 * seed.y));
	float px = max(fwidth(p.x), fwidth(p.y)) / fund_r;
	float stein = step(0.55, seed.x);
	float rillen = 0.9 + 0.1 * cos(atan(d.x, d.y + 1.1) * 22.0);
	float l = length(d * vec2(1.0, mix(1.15, 1.4, stein)));
	vec3 fund = mix(mix(muschel_a, muschel_b, step(0.3, seed.x)) * rillen, kiesel, stein);
	float da = step(1.0 - fund_anteil, hash(cell + 55.0)) * schraeg * step(0.0, hoch);
	c = mix(c, c * 0.72, da * (1.0 - smoothstep(0.7, 1.5, length(d))) * min(1.0, 1.0 / px));  // Kontaktschatten
	c = mix(c, fund, da * clamp((1.0 - l) / px + 0.5, 0.0, 1.0) * min(1.0, 1.0 / px));
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
	NORMAL = normalize(mix(normalize(NORMAL), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, hang_licht));
}
