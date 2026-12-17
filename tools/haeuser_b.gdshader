shader_type spatial;
// Storyboard Häuser, Vorschlag B: Blockouts mit Farbe je Fläche (Vertexfarbe), Facetten wie im Spiel.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
vec3 flat_normal(vec3 v) {
	vec3 n = normalize(cross(dFdx(v), dFdy(v)));
	return n.z < 0.0 ? -n : n;
}
void fragment() {
	ALBEDO = COLOR.rgb * 0.95 + vec3(0.02, 0.018, 0.016);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	RIM = 0.2;
	RIM_TINT = 0.6;
	NORMAL = flat_normal(VERTEX);
}
