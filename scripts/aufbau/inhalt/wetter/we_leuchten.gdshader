// Aufbau-Inhalt, Wetter: Material für alles, was nachts leuchtet (Fensterscheiben, Flammen).
// Vertexfarbe mal Grundfarbe als Anstrich, Vertexfarbe mal Glutfarbe mal `leuchten` als Eigenlicht:
// dunkle Sprossen im Fenster leuchten kaum, die Scheibe voll. UV.x lässt Flammen züngeln.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec3 grund : source_color = vec3(0.29, 0.23, 0.19);
uniform vec3 glut : source_color = vec3(1.0, 0.78, 0.47);
uniform float leuchten = 0.0;
uniform float zuengeln = 0.0;

varying vec3 farbe;

void vertex() {
	if (zuengeln > 0.0 && UV.x > 0.0001) {
		vec3 wp = MODEL_MATRIX[3].xyz;
		float ph = TIME * 9.0 + wp.x * 3.1 + wp.z * 5.3;
		VERTEX.x += sin(ph + VERTEX.y * 6.0) * UV.x * zuengeln;
		VERTEX.z += cos(ph * 1.31 + VERTEX.y * 5.0) * UV.x * zuengeln;
		VERTEX.y += sin(ph * 0.7) * UV.x * zuengeln * 0.8;
	}
	vec3 c = COLOR.rgb;
	farbe = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	ALBEDO = farbe * grund;
	ROUGHNESS = 1.0;
	EMISSION = farbe * glut * leuchten;
}
