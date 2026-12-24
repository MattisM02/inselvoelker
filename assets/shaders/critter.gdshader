shader_type spatial;
// Kleine Low-Poly-Tiere und das Segelboot (scripts/view/sea_life.gd): Farben je Ecke, eine Normale je Fläche.
// Flügelschlag über INSTANCE_CUSTOM.x (Winkel der Flügel in rad); UV.x = Abstand vom Gelenk am Körper mit
// Vorzeichen der Seite, 0 = bewegt sich nicht. So reicht ein Draw Call für alle Möwen.
render_mode cull_disabled;

uniform float elbow = 0.13;  // Knick zwischen innerem und äußerem Flügel
uniform float root = 0.025;  // Abstand des Gelenks von der Körpermitte

void vertex() {
	float span = abs(UV.x);
	if (span > 0.0) {
		float side = sign(UV.x);
		float inner = min(span, elbow);
		float outer = span - inner;
		float a = INSTANCE_CUSTOM.x;
		// Die Flügelspitze zieht nach: beim Schlag nach unten zeigt sie noch nach oben.
		float b = -a * 0.55 - 0.12;
		VERTEX.y += sin(a) * inner + sin(b) * outer;
		VERTEX.z = side * (root + cos(a) * inner + cos(b) * outer);
	}
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = n.z < 0.0 ? -n : n;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = COLOR.rgb;  // Web-Renderer: Vertexfarben kommen dort schon linear an (W2)
#else
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
#endif
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
