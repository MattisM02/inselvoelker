shader_type canvas_item;
// Aufbau NEU, Look-Modul: leichte, warme Vignette am Bildrand (unter der Oberfläche).

uniform float staerke = 0.2;
uniform vec4 farbe : source_color = vec4(0.24, 0.17, 0.11, 1.0);

void fragment() {
	vec2 d = UV - 0.5;
	float v = smoothstep(0.55, 1.05, length(d * vec2(1.0, 0.82)) * 1.35);
	COLOR = vec4(farbe.rgb, v * staerke);
}
