shader_type spatial;
// Prozedurale Oberfläche der Feldplatten (keine Bilddateien, keine Credits).
// Muster je Landschaft, Koordinaten aus der Welt-XZ-Ebene, damit benachbarte Felder nicht gleich aussehen.
// 0 Wald, 1 Hügel, 2 Weide, 3 Acker, 4 Gebirge, 5 Wüste, 6 Meer

uniform int terrain = 0;
uniform vec3 base_color : source_color = vec3(0.18, 0.42, 0.2);
uniform vec3 side_color : source_color = vec3(0.36, 0.24, 0.15);
// Gebirge: ab dieser Höhe (Feldkoordinaten) Schneekuppe; sehr hoch = aus.
uniform float snow_h = 99.0;
// Stil-Prototyp (Tiny-Glade-Stimmung, 0 = heute): weiche, ausgefranste Feldränder in rim_color, ruhigere
// Muster und Kontaktschatten unter den Requisiten (wie eingebackene Umgebungsverdeckung, ohne SSAO).
uniform float organic = 0.0;
// Low-Poly (Stil lowpoly): facettierte Schattierung und ruhige Flächen; ao_on: Kontaktschatten ohne weiche Ränder.
uniform float facet = 0.0;
uniform float ao_on = 0.0;
uniform vec3 rim_color : source_color = vec3(0.8, 0.72, 0.58);
// Requisiten des Felds in Feldkoordinaten: (x, z, Radius); gleiche Lage in jedem Feld dieser Landschaft.
uniform vec3 ao_spots[16];
uniform int ao_count = 0;

varying vec3 world_pos;
varying vec3 world_normal;
varying float local_y;
varying vec2 tile_c;

// Low-Poly: eine Normale je Fläche aus den Bildschirmableitungen (zur Kamera gedreht).
vec3 flat_normal(vec3 v) {
	vec3 n = normalize(cross(dFdx(v), dFdy(v)));
	return n.z < 0.0 ? -n : n;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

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
	float rough = 0.9;
	if (terrain == 0) {  // Wald: dunkles Gras mit Moosflecken
		c *= 0.8 + 0.4 * n;
		c = mix(c, base_color * 0.55, smoothstep(0.55, 0.7, fbm(p * 1.4 + 7.0)) * 0.6);
	} else if (terrain == 1) {  // Hügel: Lehm mit Rissen
		c *= 0.88 + 0.25 * n;
		c = mix(c * 0.6, c, smoothstep(0.02, 0.08, cell_edge(p * 4.0)));
	} else if (terrain == 2) {  // Weide: helles Gras, Blumentupfer
		c *= 0.85 + 0.3 * n;
		float dots = step(0.985, hash(floor(p * 28.0)));
		c = mix(c, vec3(0.98, 0.95, 0.8), dots * 0.8);
	} else if (terrain == 3) {  // Acker: Furchen in Reihen
		float rows = sin((p.x * 0.5 + p.y * 0.87) * 40.0 + n * 2.0) * 0.5 + 0.5;
		c *= 0.78 + 0.3 * rows + 0.1 * n;
	} else if (terrain == 4) {  // Gebirge: Steinplatten
		float e = cell_edge(p * 3.0 + n);
		c *= 0.82 + 0.3 * vnoise(p * 9.0);
		c = mix(c * 0.55, c, smoothstep(0.03, 0.12, e));
	} else if (terrain == 5) {  // Wüste: Dünenwellen
		float dunes = sin((p.x * 0.8 - p.y * 0.6) * 9.0 + n * 5.0) * 0.5 + 0.5;
		// Kräftige Dünenwellen mit hellen Kämmen: gleicher Sand wie Fugen und Rand, trotzdem als Feld erkennbar.
		c *= 0.8 + 0.3 * dunes + 0.08 * n;
		c = mix(c, c * 1.25, smoothstep(0.82, 0.97, dunes) * 0.6);
		rough = 1.0;
	} else {  // Meer: bewegte Wellen mit hellen Kämmen
		vec2 q = p * 2.2 + vec2(TIME * 0.06, TIME * 0.04);
		float w = fbm(q + fbm(q * 1.7 - TIME * 0.05));
		c *= 0.8 + 0.35 * w;
		c = mix(c, vec3(0.75, 0.88, 0.95), smoothstep(0.66, 0.74, w) * 0.5);
		rough = 0.45;
	}
	// Seitenflächen und steile Flanken: Erde, Lehm oder Fels (je Landschaft), dunkleres Wasser beim Meer.
	// Harte Stufe statt Verlauf: Comic-Look, die Flanke hebt sich klar vom Belag ab.
	float side = 1.0 - smoothstep(0.5, 0.56, world_normal.y);
	vec3 sc = terrain == 6 ? base_color * 0.6 : side_color * (0.82 + 0.3 * n);
	if (terrain == 4 || terrain == 1) {
		// Fels und Lehm: Schichtlinien in der Flanke.
		sc *= 0.86 + 0.18 * step(0.5, fract(local_y * 22.0 + n * 0.8));
	}
	c = mix(c, sc, side);
	// Gebirge: Schneekuppe oben (auch auf steilen Hängen, mit ausgefranstem Rand).
	float snow = step(snow_h + 0.08 * (n - 0.5), local_y);
	c = mix(c, vec3(0.96, 0.97, 1.0) * (0.92 + 0.08 * world_normal.y), snow);
	if (organic > 0.0 || facet > 0.0 || ao_on > 0.0) {
		vec2 q = world_pos.xz - tile_c;
		// Sechseckabstand (Ecken oben/unten, Kanten links/rechts): 1 = Kante der Platte.
		float hd = max(abs(q.x), max(abs(q.x * 0.5 + q.y * 0.866), abs(q.x * 0.5 - q.y * 0.866))) / 0.8314;
		// Ruhigere, malerische Fläche: Muster halb zurück zur Grundfarbe, große weiche Farbwolken.
		vec3 calm = base_color * (0.92 + 0.16 * fbm(p * 0.9 + 3.0));
		c = mix(c, mix(calm, c, 0.45), max(organic, facet) * (1.0 - side) * (1.0 - snow));
		// Weicher, ausgefranster Rand: der Belag läuft unregelmäßig in Sand/Erde aus statt an der Sechseckkante.
		float fray = (fbm(p * 5.0 + 11.0) - 0.5) * 0.14 + (vnoise(p * 23.0) - 0.5) * 0.04;
		float rim = smoothstep(0.76, 0.94, hd + fray) * (1.0 - side);
		c = mix(c, rim_color * (0.9 + 0.15 * n), rim * organic);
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
		c *= 1.0 - ao * max(organic, ao_on);
		rough = mix(rough, 1.0, max(organic, facet));
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.12, max(organic, facet));
	if (facet > 0.5) {
		NORMAL = flat_normal(VERTEX);
	}
}
