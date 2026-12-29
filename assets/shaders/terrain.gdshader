shader_type spatial;
// Prozedurale Oberfläche der Feldplatten (keine Bilddateien, keine Credits).
// Muster je Landschaft, Koordinaten aus der Welt-XZ-Ebene, damit benachbarte Felder nicht gleich aussehen.
// 0 Wald, 1 Hügel, 2 Weide, 3 Acker, 4 Gebirge, 5 Wüste, 6 Meer

uniform int terrain = 0;
uniform vec3 base_color : source_color = vec3(0.18, 0.42, 0.2);
uniform vec3 side_color : source_color = vec3(0.36, 0.24, 0.15);
// Bis zu dieser Höhe reicht der schmale Rand der Platte über dem Sand (board_view.gd, TILE_H).
uniform float rim_h = -1.0;
uniform float rim_tone = 0.86;  // Ton des Rands gegenüber der Fläche
// Sanfte Hänge: Die Flächen werden für das Licht um diesen Anteil zur Senkrechten gedreht. Die Sonne steht nur 30°
// hoch; ohne das bekommen einzelne Reihen von Dreiecken gar kein Licht und liegen als dunkle Streifen auf dem Feld.
uniform float hang_licht = 0.5;
// Gebirge: ab dieser Höhe (Feldkoordinaten) Schneekuppe; sehr hoch = aus.
uniform float snow_h = 99.0;
// Low-Poly: facettierte Schattierung, ruhige Flächen mit klaren Kanten und Kontaktschatten unter den
// Requisiten (wie eingebackene Umgebungsverdeckung, ohne SSAO).
// Requisiten des Felds in Feldkoordinaten: (x, z, Radius); gleiche Lage in jedem Feld dieser Landschaft.
uniform vec3 ao_spots[16];
uniform int ao_count = 0;
// Wiesenblumen (Weide): kleine Blüten in lockeren Gruppen, höchstens eine je Zelle des Blumenrasters.
uniform vec3 bloom_a : source_color = vec3(0.98, 0.95, 0.86);  // Cremeweiß
uniform vec3 bloom_b : source_color = vec3(0.95, 0.77, 0.76);  // zartes Rosa
uniform vec3 bloom_heart : source_color = vec3(0.93, 0.76, 0.36);
uniform float bloom_grid = 9.0;  // Zellen je Längeneinheit
uniform float bloom_r = 0.024;  // Halbmesser einer Blüte
uniform float bloom_share = 0.5;  // Anteil belegter Zellen in einer Gruppe

varying vec3 world_pos;
varying vec3 world_normal;
varying float local_y;
varying vec2 tile_c;

// Low-Poly: eine Normale je Fläche aus den Bildschirmableitungen (zur Kamera gedreht).
vec3 flat_normal(vec3 v) {
	vec3 n = normalize(cross(dFdx(v), dFdy(v)));
	return n.z < 0.0 ? -n : n;
}

#include "res://assets/shaders/zufall.gdshaderinc"

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// Abstand zur nächsten Zellkante (für Risse und Steinplatten).
float cell_edge(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash(i + g), hash(i + g + 17.0));
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}

// Rippeln im Sand und Furchen im Acker: helle Kämme, warme Schattenseiten. wellen = Wellen je Längeneinheit.
uniform float sand_wellen = 8.0;
uniform float sand_tiefe = 0.24;  // Helligkeitsunterschied zwischen Kamm und Tal
uniform float acker_wellen = 6.4;
uniform float acker_tiefe = 0.12;
uniform vec3 mulde_ton : source_color = vec3(0.93, 0.84, 0.72);  // Farbstich in den Tälern

// Wellen in Richtung dir, verbogen um bogen: 0 im Tal, 1 auf dem Kamm; steile Lee-, flache Luvseite.
float rippeln(vec2 p, vec2 dir, float dichte, float bogen) {
	float ph = (dot(p, dir) * dichte + bogen) * 6.2831853;
	return 0.5 + 0.5 * sin(ph + 0.55 * sin(ph));
}

// Mulden abdunkeln und wärmen. Werden die Wellen feiner als ein paar Bildpunkte, laufen sie aus statt zu flimmern.
vec3 mulden(vec3 c, float kamm, float tiefe, float dichte, vec2 p) {
	float px = max(fwidth(p.x), fwidth(p.y)) * dichte;
	float k = (1.0 - kamm) * (1.0 - smoothstep(0.2, 0.45, px));
	return c * (1.0 + tiefe * 0.35 - tiefe * k) * mix(vec3(1.0), mulde_ton, k * tiefe * 4.0);
}

// Farbe und Deckkraft (a) der Wiesenblume an der Stelle p. Weiche Kante über die Größe eines Bildpunkts; ist die
// Blüte kleiner als dieser, wird sie blasser statt zu flimmern.
vec4 bloom(vec2 p) {
	vec2 cell = floor(p * bloom_grid);
	float here = step(1.0 - bloom_share, hash(cell + 3.0)) * step(0.52, vnoise(cell * 0.31 + 11.0));
	vec2 seed = vec2(hash(cell + 5.0), hash(cell + 9.0));
	vec2 d = p - (cell + 0.28 + 0.44 * seed) / bloom_grid;
	float px = max(fwidth(p.x), fwidth(p.y));
	float r = bloom_r * (0.8 + 0.4 * seed.y);
	float petals = r * (0.8 + 0.2 * cos(5.0 * atan(d.y, d.x) + 6.28 * seed.x));
	float l = length(d);
	vec3 col = mix(bloom_a, bloom_b, step(0.62, seed.x));
	col = mix(col, bloom_heart, clamp((r * 0.36 - l) / px + 0.5, 0.0, 1.0));
	return vec4(col, here * clamp((petals - l) / px + 0.5, 0.0, 1.0) * min(1.0, 2.0 * r / px));
}

// Waldboden: helle Moospolster mit klarem Rand, dazu einzelne gefallene Blätter.
uniform vec3 moos_ton : source_color = vec3(0.47, 0.58, 0.27);
uniform float moos_deckung = 0.38;
uniform vec3 laub_a : source_color = vec3(0.80, 0.58, 0.30);  // Ocker
uniform vec3 laub_b : source_color = vec3(0.60, 0.68, 0.34);  // helles Grün
uniform float laub_raster = 7.0;  // Zellen je Längeneinheit, höchstens ein Blatt je Zelle
uniform float laub_r = 0.03;  // halbe Länge eines Blatts
uniform float laub_anteil = 0.4;

vec3 waldboden(vec3 c, vec2 p) {
	float m = 0.7 * vnoise(p * 5.5 + 7.0) + 0.3 * vnoise(p * 13.0);
	c = mix(c, moos_ton, smoothstep(0.62, 0.7, m) * moos_deckung);
	vec2 cell = floor(p * laub_raster);
	vec2 seed = vec2(hash(cell + 5.0), hash(cell + 9.0));
	vec2 d = p - (cell + 0.28 + 0.44 * seed) / laub_raster;
	float w = 6.2831853 * hash(cell + 13.0);
	d = vec2(d.x * cos(w) + d.y * sin(w), d.y * cos(w) - d.x * sin(w)) / laub_r;
	// Blattform: Spindel, spitz an beiden Enden. Kleiner als ein Bildpunkt wird es blasser statt zu flimmern.
	float px = max(fwidth(p.x), fwidth(p.y)) / laub_r;
	float rand = 0.45 * (1.0 - d.x * d.x) - abs(d.y);
	float a = step(1.0 - laub_anteil, hash(cell + 3.0)) * clamp(rand / px + 0.5, 0.0, 1.0) * min(1.0, 0.9 / px);
	return mix(c, mix(laub_a, laub_b, step(0.5, seed.x)), a);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	local_y = VERTEX.y;
	tile_c = MODEL_MATRIX[3].xz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 c = base_color;
	float n = fbm(p * 3.0);
	if (terrain == 0) {  // Wald: dunkles Gras (Moos und Laub weiter unten)
		c *= 0.8 + 0.4 * n;
	} else if (terrain == 1) {  // Hügel: Lehm mit Rissen
		c *= 0.88 + 0.25 * n;
		c = mix(c * 0.6, c, smoothstep(0.02, 0.08, cell_edge(p * 4.0)));
	} else if (terrain == 2) {  // Weide: helles Gras (Blumen weiter unten)
		c *= 0.85 + 0.3 * n;
	} else if (terrain == 3) {  // Acker (Furchen weiter unten)
		c *= 0.93 + 0.1 * n;
	} else if (terrain == 4) {  // Gebirge: Steinplatten
		float e = cell_edge(p * 3.0 + n);
		c *= 0.82 + 0.3 * vnoise(p * 9.0);
		c = mix(c * 0.55, c, smoothstep(0.03, 0.12, e));
	} else if (terrain == 5) {  // Wüste: Sand (Rippeln weiter unten)
		c *= 0.95 + 0.08 * n;
	} else {  // Meer: bewegte Wellen mit hellen Kämmen
		vec2 q = p * 2.2 + vec2(TIME * 0.06, TIME * 0.04);
		float w = fbm(q + fbm(q * 1.7 - TIME * 0.05));
		c *= 0.8 + 0.35 * w;
		c = mix(c, vec3(0.75, 0.88, 0.95), smoothstep(0.66, 0.74, w) * 0.5);
	}
	// Seitenflächen und steile Flanken: Erde, Lehm oder Fels (je Landschaft), dunkleres Wasser beim Meer.
	// Harte Stufe statt Verlauf: Comic-Look, die Flanke hebt sich klar vom Belag ab.
	float side = 1.0 - smoothstep(0.5, 0.56, world_normal.y);
	vec3 sc = terrain == 6 ? base_color * 0.6 : side_color * (0.82 + 0.3 * n);
	if (terrain == 4 || terrain == 1) {
		// Fels und Lehm: Schichtlinien in der Flanke.
		sc *= 0.86 + 0.18 * step(0.5, fract(local_y * 22.0 + n * 0.8));
	}
	// Der schmale Rand der Platte trägt den Ton des Felds, sonst liegt er im Schatten als schwarzer Strich um jedes Feld.
	float rim = side * step(local_y, rim_h);
	c = mix(c, mix(sc, base_color * rim_tone, rim), side);
	// Gebirge: Schneekuppe oben (auch auf steilen Hängen, mit ausgefranstem Rand).
	float snow = step(snow_h + 0.08 * (n - 0.5), local_y);
	c = mix(c, vec3(0.96, 0.97, 1.0) * (0.92 + 0.08 * world_normal.y), snow);
	{
		vec2 q = world_pos.xz - tile_c;
		// Sechseckabstand (Ecken oben/unten, Kanten links/rechts): 1 = Kante der Platte.
		float hd = max(abs(q.x), max(abs(q.x * 0.5 + q.y * 0.866), abs(q.x * 0.5 - q.y * 0.866))) / 0.8314;
		// Ruhigere, malerische Fläche: Muster halb zurück zur Grundfarbe, große weiche Farbwolken.
		vec3 calm = base_color * (0.92 + 0.16 * fbm(p * 0.9 + 3.0));
		c = mix(c, mix(calm, c, 0.45), (1.0 - side) * (1.0 - snow));
		if (terrain == 0) {
			c = mix(c, waldboden(c, p), 1.0 - side);
		} else if (terrain == 2) {
			vec4 b = bloom(p);
			c = mix(c, b.rgb, b.a * (1.0 - side));
		} else if (terrain == 5) {
			// Rippeln in weichen Feldern: mal deutlich, mal fast verweht.
			float feld = 0.35 + 0.65 * smoothstep(0.35, 0.65, vnoise(p * 1.7 + 31.0));
			float kamm = rippeln(p, vec2(0.8, -0.6), sand_wellen, 1.1 * vnoise(p * 1.3 + 5.0) + 0.25 * vnoise(p * 4.0));
			c = mix(c, mulden(c, kamm, sand_tiefe * feld, sand_wellen, p), 1.0 - side);
		} else if (terrain == 3) {
			float kamm = rippeln(p, vec2(0.5, 0.87), acker_wellen, 0.12 * vnoise(p * 3.0));
			c = mix(c, mulden(c, kamm, acker_tiefe, acker_wellen, p), 1.0 - side);
		}
		// Umgebungsverdeckung: Kontaktschatten unter Requisiten, leicht dunklere Fugen.
		float ao = 0.0;
		for (int i = 0; i < 16; i++) {
			if (i >= ao_count) {
				break;
			}
			float d = length(q - ao_spots[i].xy) / ao_spots[i].z;
			ao = max(ao, (1.0 - smoothstep(0.35, 1.0, d)) * 0.42);
		}
		ao = max(ao, smoothstep(0.93, 1.02, hd) * 0.18);
		c *= 1.0 - ao;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.12;
	float auf = max(rim, hang_licht * (1.0 - side));
	NORMAL = normalize(mix(flat_normal(VERTEX), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, auf));
}
