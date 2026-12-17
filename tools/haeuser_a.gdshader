shader_type spatial;
// Storyboard Häuser, Vorschlag A: vorhandene Modelle, nur Dach/Fahne/Belag in Volksfarbe, Rest Holz und Stein.
// Maske aus Textur-Farbton (key) und/oder nach oben zeigenden Flächen ab Höhe y_min (Modellraum).
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 people : source_color = vec4(1.0);
uniform vec3 key = vec3(0.0);        // Farbton-Anteile (r,g,b)/Summe; 0 = aus
uniform float key_tol = 0.12;
uniform float key_y = -9.0;          // Farbton zählt erst ab dieser Höhe
uniform float up_min = 2.0;          // ab dieser Neigung gilt eine Fläche als Dach (2 = aus)
uniform float y_min = 0.0;
uniform float g_mid = 0.35;          // mittlere Helligkeit des Dachs in der Textur
uniform vec4 wood : source_color = vec4(0.5, 0.36, 0.24, 1.0);
uniform float wood_mix = 0.35;       // zieht den Rest zur gedeckten Holz-/Steinfarbe
uniform float rest_sat = 0.55;
varying float ly;
vec3 flat_normal(vec3 v) {
	vec3 n = normalize(cross(dFdx(v), dFdy(v)));
	return n.z < 0.0 ? -n : n;
}
void vertex() { ly = VERTEX.y; }
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 n = flat_normal(VERTEX);
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	vec3 s = sqrt(c);
	vec3 h = s / max(s.r + s.g + s.b, 0.05);
	float m = 0.0;
	if (key.r + key.g + key.b > 0.0 && ly > key_y) {
		m = 1.0 - smoothstep(key_tol * 0.8, key_tol * 1.2, distance(h, key));
	}
	if (up > up_min && ly > y_min) { m = 1.0; }
	vec3 rest = mix(vec3(g), c, rest_sat);
	rest = mix(rest, wood.rgb * (0.45 + 1.6 * g), wood_mix);
	vec3 roof = people.rgb * clamp(0.80 + 0.45 * (g / g_mid - 1.0), 0.55, 1.12);
	ALBEDO = mix(rest * 0.92 + vec3(0.02, 0.018, 0.016), roof * 0.95 + vec3(0.02), m);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	RIM = 0.2;
	RIM_TINT = 0.6;
	NORMAL = n;
}
