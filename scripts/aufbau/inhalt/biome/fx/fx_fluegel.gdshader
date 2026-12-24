// Aufbau-Inhalt, Biome: Flügelschlag für Vögel und Schmetterlinge (MultiMesh).
// Die Flügel liegen entlang X; je weiter außen, desto stärker der Schlag.
// INSTANCE_CUSTOM.x: Phase 0..1, INSTANCE_CUSTOM.y: eigenes Tempo 0..1.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform float tempo = 9.0;
uniform float hub = 0.55;

varying vec3 farbe;

void vertex() {
	float f = sin(TIME * tempo * (0.8 + INSTANCE_CUSTOM.y * 0.4) + INSTANCE_CUSTOM.x * 6.2832);
	VERTEX.y += abs(VERTEX.x) * f * hub;
	vec3 c = COLOR.rgb;
	farbe = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	ALBEDO = farbe;
	ROUGHNESS = 1.0;
}
