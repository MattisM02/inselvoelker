shader_type spatial;
// Seekarte: Seeweg als Band auf dem Wasser, durchgezogen oder gestrichelt; die Striche wandern in
// Fahrtrichtung (+UV.x). UV.x = Länge ab Hafen, UV.y = Abstand zur Mitte, beides in Weltmaß.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 casing : source_color = vec4(0.14, 0.09, 0.06, 1.0);
uniform float radius = 0.05;
uniform float rim = 0.02;    // dunkler Saum, 0 = keiner
uniform float period = 0.5;  // Abstand der Striche
uniform float dash = 1.0;    // 1 = Striche, 0 = durchgezogen
uniform float shine = 0.0;   // helle wandernde Striche auf durchgezogener Linie
uniform vec4 shine_tint : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform float travel = 0.0;  // zurückgelegter Weg der Striche

float stroke(vec2 uv, float r) {
	float x = (fract((uv.x - travel) / period) - 0.5) * period;
	return length(vec2(max(abs(x) - period * 0.2, 0.0), uv.y)) - r;
}

void fragment() {
	float line = dash > 0.5 ? stroke(UV, radius) : abs(UV.y) - radius;
	float aa = max(fwidth(UV.y), 0.0005);
	float body = 1.0 - smoothstep(-aa, aa, line);
	float outer = rim > 0.0 ? 1.0 - smoothstep(-aa, aa, line - rim) : 0.0;
	float glint = shine * (1.0 - smoothstep(-aa, aa, stroke(UV, radius * 0.45)));
	ALBEDO = mix(casing.rgb, mix(tint.rgb, shine_tint.rgb, glint), body);
	ALPHA = max(body, outer * 0.7) * tint.a * COLOR.a;
}
