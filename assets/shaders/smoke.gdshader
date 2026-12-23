shader_type spatial;
// Comic-Rauchwölkchen als Billboard-Quad: steigt in `period` Sekunden `rise` hoch, wächst und blendet aus.
// Ganz ohne CPU: alle Wölkchen des Bretts sind ein MultiMesh, die Phase steht in INSTANCE_CUSTOM.x.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.937, 0.902, 0.839, 1.0);
uniform vec4 ink : source_color = vec4(0.169, 0.114, 0.071, 1.0);
uniform float rise = 0.25;
uniform float period = 4.0;
uniform float size = 0.09;
uniform float calm = 1.0;
uniform float clock = 0.0;  // Umgebungsuhr der Brettansicht (läuft mit calm langsamer bzw. steht bei 0)
varying float age;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	age = fract(clock / period + phase);
	vec3 off = vec3((sin(age * 5.0 + phase * 9.0) * 0.03 + age * 0.05) * calm, age * rise * calm, 0.0);
	vec3 center = (MODEL_MATRIX * vec4(off, 1.0)).xyz;
	// INSTANCE_CUSTOM.y: 1 = Quelle ausgeblendet (Bauwagen hinter einem Gebäude), Wölkchen schrumpfen auf 0.
	float s = size * (0.55 + 0.6 * age) * (1.0 - INSTANCE_CUSTOM.y);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = center + (right * VERTEX.x + up * VERTEX.y) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	if (d > 1.0) {
		discard;
	}
	float a = (1.0 - smoothstep(0.75, 1.0, age)) * smoothstep(0.0, 0.12, age);
	ALBEDO = mix(color.rgb, ink.rgb, smoothstep(0.78, 0.86, d));
	ALPHA = a;
}
