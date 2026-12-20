shader_type spatial;
// Seeweg auf der normalen Karte: weiche, halbdurchsichtige Bahn auf dem Wasser, über die helle Bugwellen nach Hause
// laufen (-UV.x). UV.x = Länge ab dem Heimathafen, UV.y = Abstand zur Mitte, UV2.x = Abstand zur Mitte einer früheren
// Bahn (9 = keine): Deren Teil bleibt frei, damit sich zusammenlaufende Bahnen nicht doppelt decken.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 deep : source_color = vec4(0.05, 0.27, 0.31, 1.0);   // Schatten im Wasser, trägt helle Farben
uniform vec4 foam : source_color = vec4(1.0, 0.99, 0.94, 1.0);
uniform float strength = 1.0;
uniform float radius = 0.08;
uniform float period = 0.5;
uniform float waves = 1.0;
uniform float travel = 0.0;

float soft(float d, float r) {
	return 1.0 - smoothstep(r * 0.35, r, abs(d));
}

void fragment() {
	float body = soft(UV.y, radius * 1.25) * tint.a;
	float shade = soft(UV.y, radius * 2.2) * 0.38;
	// Bugwelle: Spitze voraus, die Arme laufen nach hinten aus.
	float x = (fract((UV.x - abs(UV.y) * 1.3 - travel) / period) - 0.5) * period;
	float crest = waves * (1.0 - smoothstep(radius * 0.2, radius * 0.75, abs(x))) * soft(UV.y, radius * 1.6);
	vec3 c = mix(deep.rgb, tint.rgb, body / max(body + shade * (1.0 - body), 0.001));
	float a = body + shade * (1.0 - body);
	ALBEDO = mix(c, foam.rgb, crest * 0.9);
	a = mix(a, 0.95, crest * 0.9);
	float taken = soft(UV2.x, radius * 2.2);
	ALPHA = a * strength * COLOR.a * (1.0 - taken);
}
