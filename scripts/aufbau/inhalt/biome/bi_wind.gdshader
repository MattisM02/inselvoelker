// Aufbau-Inhalt, Biome: das eine Material für Boden und alle Props.
// Vertexfarbe (sRGB) als Farbe, matte Facetten. UV.x ist die Windauslenkung des Punkts in Metern bei
// Windstärke 1 (0 = steht fest). Die Welle läuft in Windrichtung über das Land, deshalb wogt ein Kornfeld
// als Ganzes und Bäume neigen sich nacheinander. Funktioniert auch in MultiMesh.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform float wind = 1.0;
uniform vec2 wind_richtung = vec2(0.94, 0.34);

varying vec3 farbe;

void vertex() {
	if (UV.x > 0.0001) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float ph = TIME * 1.6 - dot(wp.xz, wind_richtung) * 0.42;
		float s = (0.3 + sin(ph) * 0.7 + sin(ph * 2.7 + wp.z * 0.9) * 0.22) * UV.x * wind;
		vec3 off = vec3(wind_richtung.x, 0.0, wind_richtung.y) * s;
		VERTEX += (vec4(off, 0.0) * MODEL_MATRIX).xyz;
	}
	vec3 c = COLOR.rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// GLES3 (Web, iPad) beleuchtet im sRGB-Raum: die Farbe unverändert lassen, sonst wird sie doppelt dunkel.
	farbe = c;
#else
	farbe = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#endif
}

void fragment() {
	ALBEDO = farbe;
	ROUGHNESS = 1.0;
}
