shader_type spatial;
// Kontur zu prop_toon.gdshader: gleiche Windauslenkung, dann Rückseiten entlang der Normalen aufgeblasen.
render_mode unshaded, cull_front, depth_draw_opaque;

uniform vec4 color : source_color = vec4(0.169, 0.114, 0.071, 1.0);
uniform float width = 0.010;
uniform float wind = 0.0;
uniform float wind_period = 3.2;
uniform float calm = 1.0;
uniform float hop = 0.0;

void vertex() {
	float ph = dot(MODEL_MATRIX[3].xz, vec2(1.7, 2.3));
	if (hop > 0.0) {
		float t = TIME + fract(ph) * 6.5;
		float k = mod(t, 6.5);
		float a = 0.349 * floor(t / 6.5) * step(0.01, calm);
		mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.xz = r * VERTEX.xz;
		NORMAL.xz = r * NORMAL.xz;
		VERTEX.y += hop * calm * sin(clamp(k / 0.3, 0.0, 1.0) * PI);
	}
	float s = sin(TIME * 6.2831 / wind_period + ph) * wind * calm * max(VERTEX.y, 0.0);
	VERTEX.x += s;
	VERTEX.z += s * 0.5;
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
