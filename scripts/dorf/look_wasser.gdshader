shader_type spatial;
// Teiche und Seen im Dorf: am Ufer hell und durchsichtig, zur Mitte tiefer und satter, dazu ein heller Saum am Rand.
// Die Fläche ist aus kleinen Dreiecken gebaut (d_world.gd _water_mesh), jedes schimmert für sich ein wenig heller oder
// dunkler: ruhiges Wasser im Low-Poly-Stil. Alles steckt im Mesh (UV.x = Wassertiefe in m, UV.y = Zufallszahl des
// Dreiecks), kein Texturzugriff.
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 flach : source_color = vec3(0.62, 0.80, 0.76);
uniform vec3 tief : source_color = vec3(0.29, 0.53, 0.56);
uniform vec3 saum : source_color = vec3(0.84, 0.90, 0.80);
uniform float saum_staerke = 0.45;
// Ab dieser Tiefe (m) ist das Wasser ganz satt.
uniform float satt_ab = 0.9;
uniform float deckkraft_ufer = 0.45;
uniform float deckkraft_tief = 0.92;
// Heller Saum bis zu dieser Tiefe (m); er läuft um saum_hub (m) auf und ab.
uniform float saum_tiefe = 0.10;
uniform float saum_hub = 0.03;
// Unterschied zwischen den Dreiecken und Tempo des Schimmerns.
uniform float schimmer = 0.09;
uniform float tempo = 0.7;
// Wind 0 … gut 1 (wetter.gd): Bei Wind schimmert das Wasser stärker.
uniform float wind = 1.0;

void fragment() {
	float tiefe = max(UV.x, 0.0);
	float t = smoothstep(0.0, satt_ab, tiefe);
	float welle = sin(TIME * tempo + UV.y * TAU);
	// Der Web-Renderer rechnet in sRGB, dort wirkt derselbe Faktor etwa doppelt so stark.
	float stark = schimmer * (0.6 + 0.4 * wind) * (OUTPUT_IS_SRGB ? 0.5 : 1.0);
	vec3 farbe = mix(flach, tief, t) * (1.0 + stark * welle);
	float kante = saum_tiefe + saum_hub * sin(TIME * tempo * 0.8);
	float am_rand = saum_staerke * (1.0 - smoothstep(0.0, kante, tiefe));
	ALBEDO = mix(farbe, saum, am_rand);
	ALPHA = mix(deckkraft_ufer, deckkraft_tief, t);
	ROUGHNESS = 0.3;
	SPECULAR = 0.5;
}
