shader_type spatial;
// Meer rund um die Insel (designkonzept_v2, Abschnitt 2, gedeckte Palette aus docs/stil.md): zwei Farbtöne, wenige kleine weiße
// Wellenkämme, die nach Südost wandern, sanfte Vertex-Wellen. Keine Spiegelung, keine Transparenz.
render_mode specular_disabled;

uniform vec3 deep : source_color = vec3(0.09, 0.26, 0.3);  // tiefes Blaugrün
uniform vec3 mid : source_color = vec3(0.14, 0.34, 0.37);
uniform vec3 crest : source_color = vec3(0.7, 0.78, 0.76);
uniform float amplitude = 0.015;
uniform float wave_period = 4.0;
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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 6.2831 / wave_period;
	VERTEX.y += amplitude * (sin(world_pos.x * 1.3 + t) + sin(world_pos.z * 1.7 + t * 0.8)) * 0.5;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 drift = vec2(0.15, 0.15) * TIME * 0.7071;
	float n = vnoise(p * 0.35 + 3.0);
	vec3 c = mix(deep, mid, smoothstep(0.35, 0.65, n));
	// Wellenkämme: kleine weiße Flecken (Comic), wandern nach Südost.
	float w = vnoise((p - drift) * 3.4) * 0.6 + vnoise((p - drift) * 7.1 + 11.0) * 0.4;
	c = mix(c, crest, smoothstep(0.86, 0.875, w));
	ALBEDO = c;
	ROUGHNESS = 0.6;
}
