shader_type spatial;
// Dunkle Comic-Kontur: Rückseiten entlang der Normalen aufgeblasen.
render_mode unshaded, cull_front, depth_draw_opaque;

uniform vec4 color : source_color = vec4(0.169, 0.114, 0.071, 1.0);
uniform float width = 0.012;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
