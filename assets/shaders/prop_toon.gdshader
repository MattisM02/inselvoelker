shader_type spatial;
// Requisiten mit natürlichem, weichem Licht (wie toon.gdshader, ohne Kontur) plus Wind: Bäume, Ähren und
// Palmen wiegen sich ohne CPU-Kosten. Auslenkung wächst mit der Höhe über dem Modellursprung; Phase aus der
// Weltposition, damit nicht alle gleich schwingen.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform float saturation : hint_range(0.5, 2.0) = 0.72;
uniform float wind = 0.0;  // Auslenkung je Höheneinheit (0 = starr)
uniform float wind_period = 3.2;  // Sekunden
uniform float calm = 1.0;  // 0,5 während einer Eingabeaufforderung, 0 bei „Bewegung reduzieren“
uniform float soft = 0.0;  // Stil-Prototyp: matter, pastellig, sanftes Gegenlicht (0 = heute)
uniform float facet = 0.0;  // Low-Poly: facettierte Bäume, Felsen, Büsche (eine Normale je Fläche)

// Low-Poly: eine Normale je Fläche aus den Bildschirmableitungen (zur Kamera gedreht).
vec3 flat_normal(vec3 v) {
	vec3 n = normalize(cross(dFdx(v), dFdy(v)));
	return n.z < 0.0 ? -n : n;
}
uniform float hop = 0.0;  // Schafe: Hüpfer alle 6,5 s (0,3 s hoch), dabei je Hüpfer 20° weitergedreht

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
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * albedo.rgb * COLOR.rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(g), c, saturation);
	ALBEDO = mix(c, c * 0.92 + vec3(0.05, 0.045, 0.04), soft);
	ROUGHNESS = mix(0.85, 0.97, soft);
	SPECULAR = mix(0.2, 0.08, soft);
	RIM = 0.25 * soft;
	RIM_TINT = 0.6;
	if (facet > 0.5) {
		NORMAL = flat_normal(VERTEX);
	}
}
