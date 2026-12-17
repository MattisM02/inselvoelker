shader_type spatial;
// Meer rund um die Insel: klares Küstenwasser im gedeckten Brettspielstil (docs/stil.md).
// - Abstand zur Küste aus den Landfeldern (Sechseck-Abstandsfeld, weich vereinigt, leicht verrauscht)
// - Tiefe aus dem Abstand (Flachwasser-Schelf, dann Abfall); Farbe nach Beer-Lambert: Rot wird zuerst
//   geschluckt, darum Sand -> Türkis -> Grünblau -> tiefes Petrol, ohne Kante oder Ring
// - im Flachen durchscheinender, nasser Sand mit dezenten Kaustiken
// - Brandung: unregelmäßiger Schaumsaum am Strand, läuft auf und zieht als Schaumreste zurück
// - Oberfläche: facettierte Wellen auf einem unregelmäßigen Dreiecksgitter, Himmelsspiegelung macht die Engine;
//   draußen kleine wandernde Wellenkämme, Wasserringe der Fische und Kielwasser des Segelboots (sea_life.gd)
// Kosten: ein Durchlauf, keine Bildschirmauslesung; Schleife über die Landfelder (höchstens 128).

// Keine Schatten auf dem Wasser: sonst zeichnen sich die Texel der Schattenkarte im Glanz ab.
render_mode cull_back, shadows_disabled;

uniform vec2 land[128];
uniform int land_count = 0;
uniform float shore_apothem = 1.16;  // Abstand Feldmitte -> Wasserlinie (Kante)
uniform vec3 deep : source_color = vec3(0.075, 0.235, 0.27);  // tiefes Petrol (#163f4a-nah)
uniform vec3 body : source_color = vec3(0.11, 0.42, 0.43);  // Streulicht im mittleren Wasser (Grünblau)
uniform vec3 sand : source_color = vec3(0.78, 0.72, 0.58);  // Sandgrund (aus BEACH_COLOR, nass)
uniform vec3 foam_color : source_color = vec3(0.93, 0.95, 0.93);
uniform vec3 absorb = vec3(3.0, 1.15, 0.85);  // Absorption je Kanal (Rot zuerst)
uniform float amplitude = 0.012;
uniform float wave_period = 5.0;
uniform float clock = 0.0;  // Umgebungsuhr in s (board_view.gd); steht bei „Bewegung reduzieren“
uniform vec4 ripples[3];  // Wasserringe springender Fische: x, z, Alter 0..1, Stärke
uniform vec4 wake = vec4(1000.0, 1000.0, 1.0, 0.0);  // Segelboot: x, z, Fahrtrichtung
uniform float foam_amount = 1.0;
uniform float gloss_rough = 0.16;  // Rauheit des Wassers: höher = weicherer Glanz, weniger Glitzern

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

// Sechseck mit senkrechten Seiten links/rechts (Kantennormalen bei 0°, 60°, ...), Abstand zur Kante.
float sd_hex(vec2 p, float r) {
	const vec3 k = vec3(-0.866025404, 0.5, 0.577350269);
	p = abs(p.yx);
	p -= 2.0 * min(dot(k.xy, p), 0.0) * k.xy;
	p -= vec2(clamp(p.x, -k.z * r, k.z * r), r);
	return length(p) * sign(p.y);
}

// Gradientenrauschen (glatt, ohne Gitterkanten wie beim Wertrauschen), Wertebereich etwa -0,7..0,7.
vec2 grad2(vec2 i) {
	float a = hash(i) * 6.2831853;
	return vec2(cos(a), sin(a));
}

float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad2(i), f);
	float b = dot(grad2(i + vec2(1, 0)), f - vec2(1, 0));
	float c = dot(grad2(i + vec2(0, 1)), f - vec2(0, 1));
	float d = dot(grad2(i + vec2(1, 1)), f - vec2(1, 1));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

const mat2 ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

// Abstand zur Küste in Welteinheiten (> 0 im Wasser).
float coast(vec2 p) {
	float d = 1e4;
	for (int i = 0; i < 128; i++) {
		if (i >= land_count) {
			break;
		}
		d = smin(d, sd_hex(p - land[i], shore_apothem), 0.35);
	}
	// Buchten und Landzungen: Küstenlinie leicht verrauscht, damit sie nicht geometrisch wirkt.
	d += gnoise(p * 1.4) * 0.14 + gnoise(ROT * p * 4.3 + 7.0) * 0.04;
	return d;
}

// Wellenkämme: kleine helle Sicheln, die mit dem Wind wandern, auftauchen und vergehen.
float crests(vec2 p, float t) {
	const vec2 dir = vec2(0.836, 0.549);
	vec2 q = vec2(dot(p, dir) - t * 0.16, dot(p, vec2(-dir.y, dir.x))) / vec2(1.25, 1.7);
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 cell = floor(q);
	float h = hash(cell);
	float life = t * 0.16 + h * 7.0;
	float turn = floor(life);
	float h1 = hash(cell + turn * 3.7);
	float h2 = hash(cell.yx + turn * 5.3 + 11.0);
	vec2 l = (fract(q) - vec2(0.3 + 0.4 * h1, 0.35 + 0.3 * h2)) * vec2(1.25, 1.7);
	float len = 0.1 + 0.14 * h2;
	float along = l.y / len;
	l.x += along * along * 0.045;
	float width = 0.024 * (1.0 - along * along) * sin(3.14159 * fract(life));
	return step(0.62, h1) * smoothstep(width, width * 0.5, abs(l.x)) * step(0.004, width);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Vier schräge Wellenzüge: entlang der Achsen ergäben sie rechteckige Glanzflächen.
	float t = clock * 6.2831 / wave_period;
	vec2 p = world_pos.xz;
	VERTEX.y += amplitude * 0.36 * (sin(dot(p, vec2(1.22, 0.71)) + t) + sin(dot(p, vec2(-0.83, 1.49)) + t * 0.8)
			+ 0.7 * sin(dot(p, vec2(1.93, -1.37)) + t * 1.3) + 0.6 * sin(dot(p, vec2(0.37, 0.52)) - t * 0.55));
	world_pos.y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec2 p = world_pos.xz;
	float t = clock;
	float d = coast(p);
	float dw = max(d, 0.0);

	// Tiefe: flacher Schelf an der Küste, dann Abfall der Insel unter Wasser.
	float depth = 0.07 + dw * 0.5 + smoothstep(0.3, 1.8, dw) * 1.0 + smoothstep(1.5, 5.0, dw) * 1.5;

	// Sandgrund mit Rippeln und dezenten Kaustiken (verblassen mit der Tiefe).
	float ripple = gnoise(ROT * p * vec2(7.0, 2.2) + 3.0) * 0.6 + gnoise(p * 2.3) * 0.4;
	vec3 ground = sand * (0.92 + 0.2 * ripple);
	vec2 cp = p * 2.6;
	float c1 = gnoise(cp + vec2(t * 0.3, t * 0.18));
	float c2 = gnoise(ROT * cp * 1.4 - vec2(t * 0.24, -t * 0.29) + 5.0);
	float caustic = pow(clamp(1.0 - abs(c1 - c2) * 2.2, 0.0, 1.0), 6.0);
	ground += vec3(1.0, 0.97, 0.86) * caustic * 0.22 * exp(-depth * 2.5);

	// Beer-Lambert: Licht läuft hin und zurück durch die Wassersäule.
	vec3 tr = exp(-absorb * depth * 2.0);
	vec3 scatter = mix(body, deep, smoothstep(0.1, 1.6, depth));
	vec3 col = ground * tr + scatter * (1.0 - tr);

	// Brandung: Saum direkt am Strand, läuft unregelmäßig auf und zieht zurück; Schaumreste dahinter.
	float along = gnoise(p * 0.8) * 9.0;
	float swash = 0.5 + 0.5 * sin(t * 1.1 + along);
	float edge = 0.02 + 0.13 * swash;
	float lace = 0.5 + gnoise(p * 9.0 + vec2(t * 0.12, 0.0)) * 0.7 + gnoise(ROT * p * 21.0 - vec2(0.0, t * 0.18)) * 0.35;
	float front = smoothstep(edge + 0.05, edge, d) * smoothstep(0.3, 0.55, lace);
	float contact = smoothstep(0.035, 0.0, d);
	// Schaumreste hinter dem Saum, die beim Zurückziehen ausdünnen.
	float rest_zone = smoothstep(edge + 0.3, edge + 0.04, d) * step(edge, d);
	float rest = rest_zone * smoothstep(0.62, 0.8, lace) * (1.0 - swash) * 0.55;
	// Auflaufende Wellen vor dem Strand: zwei, drei unterbrochene Schaumlinien, die zur Küste wandern.
	float roll = fract(d * 1.5 + t * 0.11 + gnoise(p * 0.9) * 0.8);
	float line = smoothstep(0.0, 0.03, roll) * smoothstep(0.13, 0.05, roll);
	float rollers = line * smoothstep(0.42, 0.62, lace) * smoothstep(0.12, 0.3, d) * smoothstep(1.35, 0.5, d) * 0.6;
	float crest = crests(p, t) * smoothstep(1.1, 1.9, dw) * 0.6;
	// Ringe springender Fische und Kielwasser des Segelboots.
	float extra = 0.0;
	for (int i = 0; i < 3; i++) {
		float rr = length(p - ripples[i].xy);
		float w = abs(rr - 0.05 - ripples[i].z * 0.42);
		extra = max(extra, smoothstep(0.024, 0.01, w) * ripples[i].w);
	}
	vec2 wp = p - wake.xy;
	float behind = -dot(wp, wake.zw);
	float aside = abs(dot(wp, vec2(-wake.w, wake.z)));
	float arm = abs(aside - 0.07 - max(behind, 0.0) * 0.2);
	extra = max(extra, smoothstep(0.03, 0.008, arm) * smoothstep(-0.2, 0.05, behind) * smoothstep(0.95, 0.1, behind)
			* smoothstep(0.3, 0.55, 0.5 + gnoise(p * 7.0) * 0.7 + 0.25 * smoothstep(0.5, 0.0, behind)) * 0.55);
	float foam = clamp(max(max(front, contact * 0.85), max(max(rest, rollers), max(crest, extra))), 0.0, 1.0) * foam_amount;

	col = mix(col, foam_color, foam);
	ALBEDO = col;
	// Low-Poly: facettierte Wellen (eine Normale je Fläche des Wellengitters).
	vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = fn.z < 0.0 ? -fn : fn;
	ROUGHNESS = mix(gloss_rough, 0.75, foam);
	SPECULAR = 0.5;
	METALLIC = 0.0;
}
