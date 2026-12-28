shader_type spatial;
// Rauchfahne als weiche Ballen (Billboard-Quads): steigen in `period` Sekunden `rise` hoch, wachsen, ziehen mit dem
// Wind und verwehen. Die Ballen überlappen sich zu einer Fahne, ohne Umriss, von oben links warm beschienen.
// Ganz ohne CPU: alle Ballen des Bretts sind ein MultiMesh, die Phase steht in INSTANCE_CUSTOM.x.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.95, 0.85, 1.0);  // beschienene Seite
uniform vec4 shade : source_color = vec4(0.90, 0.81, 0.70, 1.0);  // abgewandte Seite
uniform float brightness = 1.4;  // gleicht aus, dass die Farbkorrektur des Bretts helle Töne dämpft
uniform float opacity = 0.66;  // Deckkraft in der Mitte eines Ballens
uniform float rise = 0.3;
uniform float period = 4.5;
uniform float size_start = 0.05;
uniform float size_end = 0.17;
uniform vec2 drift = vec2(0.13, -0.05);  // so weit zieht der Wind den Rauch (x, z)
uniform float clock = 0.0;  // Umgebungsuhr der Brettansicht (bei „Bewegung reduzieren“ steht sie, die Fahne bleibt)
varying float age;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	age = fract(clock / period + phase);
	float sway = sin(age * 5.0 + phase * 9.0) * 0.018 * age;
	vec3 off = vec3(drift.x * age * age + sway, age * rise, drift.y * age * age - sway);
	vec3 center = (MODEL_MATRIX * vec4(off, 1.0)).xyz;
	// INSTANCE_CUSTOM.y: 1 = Quelle ausgeblendet (Bauwagen hinter einem Gebäude), Ballen schrumpfen auf 0.
	float s = mix(size_start, size_end, sqrt(age)) * (1.0 - INSTANCE_CUSTOM.y);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = center + (right * VERTEX.x + up * VERTEX.y) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = dot(p, p);
	float fade = smoothstep(0.0, 0.1, age) * (1.0 - smoothstep(0.35, 1.0, age));
	ALBEDO = mix(shade.rgb, color.rgb, smoothstep(-0.9, 0.5, dot(p, vec2(-0.5, -0.8)))) * brightness;
	ALPHA = opacity * fade * (1.0 - smoothstep(0.35, 1.0, d));
}
