// Aufbau („Dorf“): Wolkendecke über Unerkundetem und Schleier über Erkundetem, das gerade niemand sieht. Eine Rechnung
// für zwei Stellen: das Nebelnetz (d_world.gd, FOG_SHADER) und alles Hohe, das aus ihm herausragt (bi_wind.gdshader).
uniform sampler2D fog : filter_linear, repeat_disable;
uniform float origin = -170.0;
uniform float span = 340.0;
uniform float zeit = 0.0;
uniform vec4 tone : source_color = vec4(0.92, 0.93, 0.94, 1.0);
// Schleier über Erkundetem, das gerade niemand sieht: kühler, halb durchsichtig.
uniform vec4 veil_tone : source_color = vec4(0.72, 0.75, 0.80, 1.0);
uniform float veil = 0.22;
uniform vec2 texel = vec2(0.0118, 0.0118);

// Sanftes Wogen des Netzes (m).
float schleier_woge(vec2 xz) {
	return sin(xz.x * 0.23 + zeit * 0.15) * sin(xz.y * 0.19 - zeit * 0.11) * 0.9;
}

// Farbe und Deckkraft über einem Punkt der Welt.
vec4 schleier(vec2 xz) {
	vec2 uv = (xz - origin) / span;
	// Weiche Kante: neun Proben um den Punkt (R: erkundet, G: in Sicht).
	vec2 o = texel;
	vec2 s = textureLod(fog, uv, 0.0).rg * 0.25;
	s += (textureLod(fog, uv + vec2(o.x, 0.0), 0.0).rg + textureLod(fog, uv - vec2(o.x, 0.0), 0.0).rg
		+ textureLod(fog, uv + vec2(0.0, o.y), 0.0).rg + textureLod(fog, uv - vec2(0.0, o.y), 0.0).rg) * 0.125;
	s += (textureLod(fog, uv + o, 0.0).rg + textureLod(fog, uv - o, 0.0).rg
		+ textureLod(fog, uv + vec2(o.x, -o.y), 0.0).rg + textureLod(fog, uv + vec2(-o.x, o.y), 0.0).rg) * 0.0625;
	float n = sin(xz.x * 0.31 + zeit * 0.2) * sin(xz.y * 0.27 - zeit * 0.17) * 0.5 + 0.5;
	float a = smoothstep(0.25, 0.75, 1.0 - s.r + (n - 0.5) * 0.3);
	float v = (1.0 - smoothstep(0.15, 0.85, s.g)) * smoothstep(0.3, 0.7, s.r) * veil;
	float alpha = max(a, v);
	vec3 cloud = mix(tone.rgb * 0.86, tone.rgb, n);
	return vec4(mix(veil_tone.rgb, cloud, clamp(a / max(alpha, 0.001), 0.0, 1.0)), alpha);
}
