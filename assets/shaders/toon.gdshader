shader_type spatial;
// Figuren und erzeugte Modelle: natürliches, weiches Licht (Godots Standardbeleuchtung mit Schatten),
// keine Kontur (docs/stil.md). Farbe aus Textur (albedo_tex) mal albedo, leicht entsättigt.
// tint (Alpha = Stärke): färbt das ganze Modell einheitlich in die Volksfarbe; Helligkeitsunterschiede
// der Textur (Fenster, Türen, Kanten) bleiben als Schattierung erhalten.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform float saturation : hint_range(0.5, 2.0) = 0.8;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// Stil-Prototyp (0 = heute): weicheres, mattes Material wie bemaltes, geschliffenes Holz mit sanftem Saum.
uniform float soft = 0.0;
// Low-Poly: bemaltes Holz mit sichtbaren Flächen (eine Normale je Fläche).
uniform float facet = 0.0;

// Low-Poly: eine Normale je Fläche aus den Bildschirmableitungen (zur Kamera gedreht).
vec3 flat_normal(vec3 v) {
	vec3 n = normalize(cross(dFdx(v), dFdy(v)));
	return n.z < 0.0 ? -n : n;
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * albedo.rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	// Beim Einfärben die Grundtextur erst entsättigen: ihr Eigenfarbton (z. B. rosa Dächer) soll die
	// Volksfarbe nicht verschieben, nur ihre Helligkeit bleibt als Schattierung.
	c = mix(vec3(g), c, saturation * (1.0 - tint.a));
	c = mix(c, tint.rgb * (0.62 + 0.55 * g), tint.a);
	// Weicher: dunkle Töne leicht angehoben (pastellig), matter, sanftes Gegenlicht am Rand.
	c = mix(c, c * 0.92 + vec3(0.05, 0.045, 0.04), soft);
	ALBEDO = c;
	ROUGHNESS = mix(0.78, 0.95, soft);
	SPECULAR = mix(0.25, 0.1, soft);
	RIM = 0.25 * soft;
	RIM_TINT = 0.6;
	if (facet > 0.5) {
		NORMAL = flat_normal(VERTEX);
	}
}
