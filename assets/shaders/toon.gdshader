shader_type spatial;
// Comic-Look: Licht in wenigen harten Stufen statt weichem Verlauf.
// Farbe aus Textur (albedo_tex) mal albedo; Kontur kommt aus outline.gdshader (next_pass).
render_mode diffuse_toon, specular_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform int bands : hint_range(2, 4) = 3;
uniform float shadow_floor : hint_range(0.0, 1.0) = 0.45;
uniform float saturation : hint_range(0.5, 2.0) = 1.25;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * albedo.rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(vec3(g), c, saturation);
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float stepped = floor(ndl * float(bands) + 0.5) / float(bands);
	DIFFUSE_LIGHT += mix(shadow_floor, 1.0, stepped) * LIGHT_COLOR / PI * ALBEDO;
}
