shader_type spatial;
// Figuren und erzeugte Modelle: natürliches, weiches Licht (Godots Standardbeleuchtung mit Schatten),
// keine Kontur (docs/stil.md). Farbe aus Textur (albedo_tex) mal albedo, leicht entsättigt.
// tint (Alpha = Stärke): färbt nur die Schlüsselfarbe Blau (#3F78FF: Dach, Fahne, Belag) in die Volksfarbe;
// Helligkeitsunterschiede im Blau bleiben als Schattierung. Holz, Stein und Putz behalten ihre Farbe.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/farbraum.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform float saturation : hint_range(0.5, 2.0) = 0.8;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);

// Low-Poly (bemaltes Holz mit sichtbaren Flächen): eine Normale je Fläche aus den Bildschirmableitungen (zur Kamera gedreht).
vec3 flat_normal(vec3 v) {
	vec3 n = normalize(cross(dFdx(v), dFdy(v)));
	return n.z < 0.0 ? -n : n;
}

void fragment() {
	vec3 c = rein(texture(albedo_tex, UV).rgb) * rein(albedo.rgb);
	float key = smoothstep(0.25, 0.5, (c.b - max(c.r, c.g)) / max(c.b, 0.001)) * smoothstep(0.02, 0.08, c.b) * tint.a;
	float shade = c.b;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(g), c, saturation);
	c = mix(c, rein(tint.rgb) * (0.4 + 0.6 * shade), key);
	// Matt und pastellig wie bemaltes Holz (dunkle Töne leicht angehoben), sanftes Gegenlicht am Rand.
	// Die Volksfarbe bleibt kräftiger, damit Spieler aus der Ferne unterscheidbar sind.
	ALBEDO = raus(mix(c * 0.92 + vec3(0.05, 0.045, 0.04), c * 0.97, key));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	RIM = 0.25;
	RIM_TINT = 0.6;
	NORMAL = flat_normal(VERTEX);
}
