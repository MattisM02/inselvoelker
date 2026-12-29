shader_type spatial;
// Wolkenbank im Archipel-Modus: eine zusammenhängende Decke aus runden, facettierten Ballen über allen verdeckten
// Feldern, mit klarer Kante und einem weichen Schatten auf dem Wasser davor.
// Deckung aus einer kleinen Textur (a_fog.gd): R = vor dem Aufdecken, G = danach, blend blendet über.
// Die Ballen entstehen im Vertex-Teil (Gitter), das Licht aus der Fläche jedes Dreiecks; je Bildpunkt ein einziger
// Texturzugriff: läuft auch auf schwacher Grafik.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;

uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec4 area = vec4(-10.0, -10.0, 20.0, 20.0);  // x, z, Breite, Tiefe der Textur in der Welt
uniform float blend = 1.0;
uniform float clock = 0.0;
uniform vec4 dice = vec4(0.0, 0.0, 1.0, 0.0);  // Würfelplatz: x, z, Radius, Stärke 0..1
uniform float dice_soft = 1.3;
uniform vec3 light_tone : source_color = vec3(1.0, 0.97, 0.92);  // warm beschienen
uniform vec3 shade_tone : source_color = vec3(0.60, 0.71, 0.79);  // kühle Seiten
uniform vec3 water_shade : source_color = vec3(0.10, 0.30, 0.34);  // Schatten auf dem Wasser
uniform float water_shade_alpha = 0.3;
uniform float ball = 1.9;  // Abstand der Ballen in der Welt
uniform float hoch = 0.5;  // Höhe der größten Ballen über der Unterkante
uniform float gitter = 0.3;  // Weite einer Gitterzelle; die Ecken rücken davon ein Stück aus der Reihe
uniform float woelbung = 1.3;  // so viel stärker als gebaut wölbt sich das Licht über die Ballen
uniform float verlauf = 0.22;  // so weich gehen benachbarte Ballen ineinander über (Höhenanteil)
uniform float facetten = 0.5;  // wie stark die einzelnen Flächen das Licht brechen
uniform float bruch = 0.16;  // höchstens so weit weicht eine Fläche vom Licht ihrer Umgebung ab
uniform vec3 sonne = vec3(-0.5, 0.72, -0.48);  // tief von links hinten (wie board_view.gd)

varying float puff;
varying vec3 ort;

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

// Höhe 0..1 der Ballen: je Feld eine Kuppel, leicht wandernd; die höchste gewinnt, mit weichem Übergang.
// Die Kuppeln laufen flach aus: Senkrechte Ränder ergäben steile, grell beleuchtete Splitter.
float ballen(vec2 p) {
	vec2 q = p / ball + vec2(clock * 0.028, clock * 0.01) + 40.0;
	vec2 i = floor(q);
	float h = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 feld = i + vec2(float(x), float(y));
			vec2 z = hash2(feld);
			float r = 0.72 + 0.36 * z.y;
			vec2 d = (feld + 0.2 + 0.6 * z - q) / r;
			float k = max(0.0, 1.0 - dot(d, d)) * r;
			float e = max(verlauf - abs(h - k), 0.0) / verlauf * step(0.001, min(h, k));
			h = max(h, k) + e * e * verlauf * 0.25;
		}
	}
	return clamp(h, 0.0, 1.0);
}

void vertex() {
	// Unregelmäßiges Netz: So sind die Facetten verschieden groß, ohne Rasterlinien.
	VERTEX.xz += (hash2(floor(VERTEX.xz / gitter + 0.5) + 200.0) - 0.5) * gitter * 0.7;
	vec2 c2 = textureLod(cover, (VERTEX.xz - area.xy) / area.zw, 0.0).rg;
	float c = mix(c2.r, c2.g, blend);
	puff = ballen(VERTEX.xz);
	VERTEX.y += smoothstep(0.0, 0.6, c) * hoch * puff;
	ort = VERTEX;
}

void fragment() {
	vec2 c2 = texture(cover, (ort.xz - area.xy) / area.zw).rg;
	// Auflösen in Ballen: dünne Stellen reißen zuerst auf.
	float t = smoothstep(puff * 0.5, puff * 0.5 + 0.5, blend);
	float c = mix(c2.r, c2.g, t);
	float hole = dice.w * (1.0 - smoothstep(dice.z, dice.z + dice_soft, distance(ort.xz, dice.xy) + (puff - 0.5) * 0.5));
	c *= 1.0 - hole;
	// Der Rand folgt den Ballen: hohe reichen weiter hinaus als die Mulden dazwischen.
	float rand = c * 1.35 - (1.0 - puff) * 1.15;
	float wolke = smoothstep(0.02, 0.2, rand);
	// Fläche des Dreiecks: flache Facetten statt weicher Verläufe.
	vec3 w = ort * vec3(1.0, woelbung, 1.0);
	vec3 n = normalize(cross(dFdx(w), dFdy(w)));
	n *= sign(n.y);
	// Hell sind die Kuppen, kühl die Fugen zwischen den Ballen; die Facetten brechen das Licht nur leicht.
	float lit = smoothstep(0.42, 0.98, puff * 0.85 + clamp(dot(n, normalize(sonne)) - 0.72, -bruch, bruch) * facetten + 0.08);
	ALBEDO = mix(water_shade, mix(shade_tone, light_tone, lit) * 1.25, wolke);
	ALPHA = max(wolke * 0.96, smoothstep(0.0, 0.45, c) * water_shade_alpha);
}
