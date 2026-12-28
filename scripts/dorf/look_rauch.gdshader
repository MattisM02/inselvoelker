shader_type spatial;
// Aufbau („Dorf“): Kaminrauch. Alle Ballen aller Kamine liegen in einem MultiMesh (d_rauch.gd) und werden zusammen
// gezeichnet; Aufsteigen, Wachsen, Verwehen und Ausblenden rechnet dieser Shader aus der Uhrzeit, ohne Skript.
// Der Rauch nimmt das Licht der Welt an (Sonne, Mond, Himmel): am Tag hell, abends warm, nachts gedämpft.
//
// INSTANCE_CUSTOM: x = Versatz im Umlauf (0..1), y und z = Zufall je Ballen, w = Größe.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert_wrap, specular_disabled, shadows_disabled;

uniform vec3 farbe : source_color = vec3(0.9, 0.87, 0.82);
// Deckkraft in der Mitte eines Ballens.
uniform float deckkraft = 0.6;
// Lebensdauer (s), Steighöhe (m), Größe am Kamin und am Ende.
uniform float dauer = 5.0;
uniform float hoehe = 3.4;
uniform float gross_start = 0.32;
uniform float gross_ende = 1.35;
// Wie weit (m) der Rauch je Windstärke verweht und wie weit er von selbst pendelt.
uniform float verwehen = 1.1;
uniform float pendeln = 0.16;
// Weicher Rand: ab welchem Winkel zum Blick die Fläche voll deckt (0 harte Kante).
uniform float rand = 0.75;
// Von der Wetter-Bibliothek geführt (melde_windmaterial).
uniform float wind = 1.0;
uniform vec2 wind_richtung = vec2(0.94, 0.34);

varying float sicht;

void vertex() {
	float alter = fract(TIME / dauer + INSTANCE_CUSTOM.x);
	float a = INSTANCE_CUSTOM.y * TAU + alter * 1.5;
	mat2 dreh = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xz = dreh * VERTEX.xz;
	NORMAL.xz = dreh * NORMAL.xz;
	VERTEX *= mix(gross_start, gross_ende, sqrt(alter)) * INSTANCE_CUSTOM.w;
	vec2 weg = wind_richtung * wind * verwehen * alter * alter;
	weg += vec2(sin(TAU * (INSTANCE_CUSTOM.y + alter)), cos(TAU * (INSTANCE_CUSTOM.z + alter))) * pendeln * alter;
	VERTEX += vec3(weg.x, hoehe * pow(alter, 0.8), weg.y);
	sicht = smoothstep(0.0, 0.1, alter) * (1.0 - smoothstep(0.35, 1.0, alter));
}

void fragment() {
	ALBEDO = farbe;
	ROUGHNESS = 1.0;
	ALPHA = deckkraft * sicht * smoothstep(0.0, rand, dot(normalize(NORMAL), normalize(VIEW)));
}
