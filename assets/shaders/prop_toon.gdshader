shader_type spatial;
// Requisiten im Comic-Look (wie toon.gdshader) plus Wind: Bäume, Ähren und Palmen wiegen sich ohne CPU-Kosten.
// Auslenkung wächst mit der Höhe über dem Modellursprung; Phase aus der Weltposition, damit nicht alle gleich schwingen.
render_mode diffuse_toon, specular_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform int bands : hint_range(2, 4) = 3;
uniform float shadow_floor : hint_range(0.0, 1.0) = 0.5;
uniform float saturation : hint_range(0.5, 2.0) = 1.0;
uniform float wind = 0.0;  // Auslenkung je Höheneinheit (0 = starr)
uniform float wind_period = 3.2;  // Sekunden
uniform float calm = 1.0;  // 0,5 während einer Eingabeaufforderung, 0 bei „Bewegung reduzieren“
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
	ALBEDO = mix(vec3(g), c, saturation);
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float steps = float(max(bands - 1, 1));
	float stepped = floor(ndl * steps + 0.5) / steps;
	DIFFUSE_LIGHT += mix(shadow_floor, 1.0, stepped) * ATTENUATION * LIGHT_COLOR / PI * ALBEDO;
}
