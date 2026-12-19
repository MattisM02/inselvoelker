shader_type spatial;
// Nebelbank im Archipel-Modus: eine zusammenhängende, flache, weiche Decke über allen verdeckten Feldern.
// Deckung aus einer kleinen Textur (a_fog.gd): R = vor dem Aufdecken, G = danach, blend blendet über.
// Rauschen nur im Vertex-Teil (Gitter), je Bildpunkt ein einziger Texturzugriff: läuft auch auf schwacher Grafik.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;

uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec4 area = vec4(-10.0, -10.0, 20.0, 20.0);  // x, z, Breite, Tiefe der Textur in der Welt
uniform float blend = 1.0;
uniform float clock = 0.0;
uniform vec4 dice = vec4(0.0, 0.0, 1.0, 0.0);  // Würfelplatz: x, z, Radius, Stärke 0..1
uniform float dice_soft = 1.3;
uniform vec3 light_tone : source_color = vec3(1.0, 0.97, 0.92);  // warm beschienen
uniform vec3 shade_tone : source_color = vec3(0.66, 0.75, 0.80);  // kühle Mulden

varying float puff;
varying float lit;
varying vec2 spot;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

float billow(vec2 p) {
	vec2 a = p * vec2(0.5, 0.64) + vec2(clock * 0.035, clock * 0.012) + 40.0;
	vec2 b = p * vec2(1.15, 1.35) - vec2(clock * 0.02, -clock * 0.03) + 90.0;
	return vnoise(a) * 0.68 + vnoise(b) * 0.32;
}

void vertex() {
	spot = VERTEX.xz;
	vec2 c2 = textureLod(cover, (spot - area.xy) / area.zw, 0.0).rg;
	float c = mix(c2.r, c2.g, blend);
	puff = billow(spot);
	const float e = 0.3;
	vec2 slope = vec2(billow(spot + vec2(e, 0.0)) - puff, billow(spot + vec2(0.0, e)) - puff) / e;
	// Sonne tief von links hinten (wie board_view.gd).
	lit = smoothstep(0.1, 0.9, puff * 0.9 + dot(slope, vec2(0.7, -0.45)) + 0.1);
	VERTEX.y += c * (0.1 + 0.24 * puff);
}

void fragment() {
	vec2 c2 = texture(cover, (spot - area.xy) / area.zw).rg;
	// Auflösen in Schwaden: dünne Stellen reißen zuerst auf.
	float t = smoothstep(puff * 0.5, puff * 0.5 + 0.5, blend);
	float c = mix(c2.r, c2.g, t);
	float hole = dice.w * (1.0 - smoothstep(dice.z, dice.z + dice_soft, distance(spot, dice.xy) + (puff - 0.5) * 0.5));
	// Am Rand dünnt der Nebel nach dem Rauschen aus, innen ist er fast dicht.
	float body = smoothstep(0.0, 1.0, c * 1.65 - (1.0 - puff) * 0.65);
	ALBEDO = mix(shade_tone, light_tone, lit) * 1.3;
	ALPHA = body * mix(0.8, 0.97, puff) * (1.0 - hole);
}
