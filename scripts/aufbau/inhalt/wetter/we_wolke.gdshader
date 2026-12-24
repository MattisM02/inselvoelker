// Aufbau-Inhalt, Wetter: das eine Material aller Wolken.
// Vertexfarbe (sRGB) mal Tönung, matte Facetten. Etwas Eigenlicht aus dem Himmel, damit die Unterseiten
// nie schwarz werden; der Blitz hellt die Wolken von innen auf.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform vec3 toenung : source_color = vec3(1.0);
uniform vec3 himmelslicht : source_color = vec3(0.6, 0.65, 0.7);
uniform float eigenlicht = 0.35;
uniform float blitz = 0.0;

varying vec3 farbe;

void vertex() {
	vec3 c = COLOR.rgb;
	farbe = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	ALBEDO = farbe * toenung;
	ROUGHNESS = 1.0;
	EMISSION = farbe * toenung * himmelslicht * eigenlicht + vec3(0.8, 0.86, 1.0) * blitz;
}
