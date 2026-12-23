shader_type canvas_item;
// Weichzeichner für den Menühintergrund: Das Brett wird klein gerendert (SubViewport, ca. 1/4 der
// Auflösung) und hier mit 19 Abtastpunkten hochskaliert. Danach warm abgedunkelt und mit Vignette.
// blur = 0 zeigt das Bild scharf (Hauptmenü); side_shade dunkelt dann nur die linke Seite hinter dem Menü ab.

uniform float blur : hint_range(0.0, 8.0) = 1.7;
uniform vec4 shade : source_color = vec4(0.141, 0.090, 0.059, 1.0); // Holz dunkel #24170f
uniform float shade_amount : hint_range(0.0, 1.0) = 0.35;
uniform float vignette : hint_range(0.0, 1.0) = 0.45;
uniform float side_shade : hint_range(0.0, 1.0) = 0.0;
uniform float side_width = 0.56; // Anteil der Bildbreite, bis zu dem die Abdunklung ausläuft
uniform vec4 side_color : source_color = vec4(0.086, 0.067, 0.043, 1.0); // Mulde #16110b

void fragment() {
	// Zwei Ringe (6 + 12 Punkte) um die Mitte: weich, ohne Treppen der kleinen Vorlage.
	vec2 px = TEXTURE_PIXEL_SIZE * blur;
	vec4 c = texture(TEXTURE, UV) * 0.16;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472;
		c += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * px) * 0.06;
	}
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 0.5236 + 0.26;
		c += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * px * 2.0) * 0.04;
	}
	vec3 col = mix(c.rgb, shade.rgb, shade_amount);
	// Verlauf in Tinte hinter Titel und Knöpfen (Kartentisch): 90 % am Rand, 80 % bei 54 % der Breite, dann aus.
	float x = clamp(UV.x / side_width, 0.0, 1.0);
	float side = x < 0.536 ? mix(0.90, 0.80, x / 0.536) : mix(0.80, 0.0, (x - 0.536) / 0.464);
	col = mix(col, side_color.rgb, side_shade * side);
	float d = distance(UV, vec2(0.5, 0.45));
	col *= 1.0 - vignette * smoothstep(0.35, 0.85, d);
	COLOR = vec4(col, 1.0);
}
