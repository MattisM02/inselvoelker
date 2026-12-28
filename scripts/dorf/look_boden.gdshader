shader_type spatial;
// Aufbau NEU, Look-Modul: Boden. Ein natürlicher, matter Untergrund unter der stilisierten Welt.
// - Die Farbe der Landschaft kommt aus einer kleinen Farbkarte (eine Farbe je Rasterecke, von look.gd aus den
//   Vertexfarben der Welt gemittelt). Sie wird leicht verzogen abgetastet: Die Landschaften laufen in unregelmäßigen
//   Säumen ineinander statt entlang der Rasterkanten. Ohne Karte gilt die Vertexfarbe.
// - Aus der Farbe liest der Shader, was dort liegt (Gras, Erde, Fels), und gibt jeder Oberfläche ihr eigenes Korn:
//   Gras fleckig mit trockenen und satten Stellen, Erde mit Krümeln und feinen Rissen, Fels mit Bändern und Sprüngen.
// - Ein sanftes Relief (nur in der Normale, die Höhe bleibt) lässt das Licht leicht über den Boden spielen – nur bei
//   hohem Taglicht. Nachts und bei tiefer Sonne trägt stattdessen eine matte Struktur in der Farbe (Büschel, Krumen):
//   Der Boden sieht dann nie wie stehendes Wasser aus, auch nass nicht.
// - Kontaktschatten unter Gebäuden, Bäumen und Felsen (Textur von look.gd).
// Alles Rauschen kommt aus zwei kleinen, kachelbaren Texturen mit Mipmaps: In der Ferne mittelt es sich von selbst
// heraus (kein Flimmern), und es kostet auf dem iPad nur ein paar Texturzugriffe.
render_mode specular_disabled;

uniform sampler2D kontakt : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D farbkarte : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D korn : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D zellen : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
// Höfe: festgetretene Erde um die Gebäude (0 Wiese … 1 Hof, von look.gd; Werte dort in HOF).
uniform sampler2D hof : filter_linear, repeat_disable, hint_default_black;
uniform vec3 hof_ton = vec3(0.67, 0.545, 0.384);
uniform float hof_staerke = 0.0;
uniform vec2 ursprung = vec2(-170.0);
uniform vec2 spanne = vec2(340.0);
// Farbkarte: Zahl der Rasterecken (0 = keine Karte, Vertexfarbe nehmen) und Weite einer Rasterzelle in Metern.
uniform vec2 karte_ecken = vec2(0.0);
uniform float zelle = 1.5;
// Wie weit (Meter) die Säume zwischen den Landschaften ausfransen.
uniform float saum = 1.3;
// Wie stark die Kontaktschatten dunkeln (0 aus).
uniform float kontakt_staerke = 0.62;
// Helligkeitsschwankung der großen Verläufe (± Anteil).
uniform float verlauf = 0.055;
// Wärmere und kühlere Flecken.
uniform float waerme = 0.045;
// Feines Korn nah an der Kamera (Halme, Krümel): Stärke.
uniform float fein = 0.09;
// Sanftes Relief im Licht (0 aus).
uniform float relief = 0.3;
// Die folgenden fünf Werte setzt look.gd laufend aus Tageszeit, Lichthöhe und Nässe (Richtwerte dort als Konstanten):
// Matte Struktur in der Farbe selbst (Grasbüschel, Erdkrumen, Steinchen) – unabhängig vom Licht. Sie macht den
// Boden auch im flachen Nachtlicht griffig; ohne sie ist eine weich schattierte Fläche nachts ein Teich.
uniform float struktur = 0.5;
// Anteil der großen, weichen Flecken (Helligkeit, Wärme, trockene und satte Stellen). Nachts kleiner: Weiche helle
// Flecken auf dunklem Grund lesen sich wie Wolken, die sich in stehendem Wasser spiegeln.
uniform float flecken = 1.0;
// Anteil des Reliefs im Licht. Nachts und bei tiefem Licht aus: Dann werden die weichen Buckel zu Kräuselwellen.
uniform float relief_licht = 1.0;
// Nachts den Boden ins Erdige ziehen (0 aus): weniger Blau in der Farbe, denn Gras unter blauem Mondlicht wird
// sonst türkis wie ein See. (Entsättigen hilft nicht: Grau nimmt die Farbe des Lichts an und wird blau.)
uniform float erdig = 0.0;
// Helligkeit des nassen Bodens (1 trocken). Nasse Erde ist dunkler, aber nicht glatt und ohne Schimmer: Die Struktur
// bleibt. Die Wetter-Decke lässt den Boden dafür aus (boden_eigen in we_decke.gdshader).
uniform float nass_ton = 1.0;
// Aufschlag des Regens: kleine helle Ringe, die kurz aufgehen (0 aus … 1 dicht). Werte in look.gd (TROPFEN).
uniform float tropfen = 0.0;
uniform float tropfen_feld = 0.9;
uniform float tropfen_dauer = 0.45;
uniform float tropfen_radius = 0.15;
uniform float tropfen_hell = 0.36;

// Büschel und Krumen: ab welchem Wert des Rauschens (Mittel 0,5) ein Fleck beginnt und wie breit seine Kante ist.
const float BUESCHEL_AB = 0.545;
const float BUESCHEL_KANTE = 0.035;
// Ton, zu dem der Boden bei „erdig“ = 1 wandert (Rot, Grün, Blau als Faktor; gleich hell wie vorher).
const vec3 ERDIG = vec3(1.07, 1.0, 0.72);

varying vec3 wpos;

vec3 srgb_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 linear_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

// Gedrehte Abtastungen derselben Textur, damit sich die Lagen nicht decken und keine Kachel zu sehen ist.
vec2 dreh_a(vec2 p) {
	return vec2(p.x * 0.798 - p.y * 0.602, p.x * 0.602 + p.y * 0.798);
}

vec2 dreh_b(vec2 p) {
	return vec2(p.x * 0.292 + p.y * 0.956, -p.x * 0.956 + p.y * 0.292);
}

// Höhe des Reliefs (0..1): kleine, weiche Buckel von knapp einem Meter. Bewusst nichts Größeres (Wellen von
// mehreren Metern wirken im Licht wie Wolken auf dem Gras) und nichts Feineres (das wird im Licht zu Riffeln).
float hoehe(vec2 p) {
	return textureLod(korn, p.yx / 6.3 + 0.71, 2.0).r;
}

vec3 zufall3(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// Ein Ring je Feld und Takt, jedes Mal an einer anderen Stelle des Felds. px: Meter je Bildpunkt.
float ringe(vec2 p, float px) {
	vec2 feld = floor(p / tropfen_feld);
	float takt = TIME / tropfen_dauer + zufall3(feld).x * 17.0;
	vec3 z = zufall3(feld + mod(floor(takt), 97.0) * vec2(7.0, 13.0));
	if (z.z > tropfen) {
		return 0.0;
	}
	float t = fract(takt);
	float rand = tropfen_radius * 1.2 / tropfen_feld;
	vec2 mitte = (feld + mix(vec2(rand), vec2(1.0 - rand), z.xy)) * tropfen_feld;
	float breit = max(tropfen_radius * 0.16, px * 0.75);
	float ab = abs(length(p - mitte) - tropfen_radius * sqrt(t));
	return (1.0 - smoothstep(breit * 0.4, breit, ab)) * (1.0 - t);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float gross = texture(korn, p / 113.0).r;
	float mittel = texture(korn, dreh_a(p) / 19.0 + 0.37).r;
	float klein = texture(korn, p.yx / 4.7 + 0.71).r;
	float halm = texture(korn, dreh_b(p) / 1.3).r;
	float krume = texture(korn, dreh_a(p) / 0.47 + 0.19).r;

	// Farbe der Landschaft, an ausgefransten Säumen gemischt.
	vec3 roh = COLOR.rgb;
	if (karte_ecken.x > 1.0) {
		vec2 q = p + (vec2(mittel, klein) - 0.5) * 2.0 * saum;
		roh = texture(farbkarte, ((q - ursprung) / zelle + 0.5) / karte_ecken).rgb;
	}
	// Um die Häuser ist das Gras weggetreten: Der Rand franst mit dem Korn aus, einzelne Büschel bleiben stehen.
	float tritt = texture(hof, (p - ursprung) / spanne).r;
	tritt = smoothstep(0.2, 0.75, tritt + (mittel - 0.5) * 0.4 + (klein - 0.5) * 0.45) * step(0.004, tritt);
	roh = mix(roh, hof_ton, tritt * hof_staerke);
	// Was liegt hier? Gras ist grüner als rot, Fels fast farblos, der Rest ist Erde (Lehm, Acker, Weg, Nadelstreu).
	float bunt = max(roh.r, max(roh.g, roh.b)) - min(roh.r, min(roh.g, roh.b));
	float gras = smoothstep(0.015, 0.07, roh.g - roh.r);
	float fels = (1.0 - gras) * (1.0 - smoothstep(0.05, 0.12, bunt));
	float erde = max(0.0, 1.0 - gras - fels);

	// Alle Flecken und das Korn rechnen im linearen Raum, auf jedem Renderer gleich stark.
	vec3 c = srgb_linear(roh);

	// Helligkeit: große, mittlere und kleine Flecken; nie so groß und stark, dass sie wie ein Schatten wirken.
	float hell = (gross - 0.5) * 1.0 + (mittel - 0.5) * 0.75 + (klein - 0.5) * 0.3;
	c *= 1.0 + hell * 2.0 * verlauf * flecken * (1.0 - 0.4 * fels);
	// Farbton: großflächig mal sonniger (gelblicher), mal frischer (kühler) – ohne heller oder dunkler zu werden.
	float warm = (smoothstep(0.3, 0.7, texture(korn, dreh_b(p) / 71.0 + 0.53).r) - 0.5) * 2.0 * flecken;
	c *= vec3(1.0 + warm * waerme, 1.0 + warm * waerme * 0.15, 1.0 - warm * waerme * 1.6);

	// Gras: einzelne trockene, gelbliche Stellen und satte, dunklere Büschel; aus der Nähe feine Halme (zwei
	// Richtungen lang gezogenes Korn, je nach Stelle gemischt).
	float trocken = smoothstep(0.58, 0.78, mittel * 0.7 + klein * 0.3);
	float satt = smoothstep(0.56, 0.78, (1.0 - mittel) * 0.7 + (1.0 - klein) * 0.3);
	float strich_a = texture(korn, dreh_a(p) * vec2(4.6, 0.8) + 0.11).r;
	float strich_b = texture(korn, dreh_b(p) * vec2(0.9, 5.2) + 0.67).r;
	float halme = mix(strich_a, strich_b, smoothstep(0.4, 0.6, mittel)) - 0.5;
	vec3 g = c * mix(vec3(1.0), vec3(1.07, 1.02, 0.86), trocken * 0.3 * flecken);
	g *= mix(vec3(1.0), vec3(0.9, 0.96, 0.9), satt * 0.45 * flecken);
	g *= 1.0 + (halme * 2.0 + (halm - 0.5) * 0.7 + (krume - 0.5) * 0.6) * fein * 2.0;
	// Matte Struktur: kurze Striche von etwa 10 x 60 cm (lang gezogenes Korn, leicht verbogen), in Gruppen von knapp
	// einem Meter gebündelt – dichte, dunkle Büschel und helle, trockene Halme mit fester Kante. Striche statt
	// weicher Verläufe: so liest sich die Fläche als Bewuchs. In der Ferne mitteln sich beide Lagen heraus (das Korn
	// liegt dann bei 0,5, unter beiden Schwellen), und weil sie gleich groß sind, bleibt die Helligkeit dieselbe.
	float strich = texture(korn, dreh_a(p + (vec2(klein, mittel) - 0.5) * 1.6) * vec2(1.5, 0.3) + 0.29).r;
	float lage = strich * 0.62 + klein * 0.38;
	float dicht = smoothstep(BUESCHEL_AB, BUESCHEL_AB + BUESCHEL_KANTE, lage);
	float licht = smoothstep(BUESCHEL_AB, BUESCHEL_AB + BUESCHEL_KANTE, 1.0 - lage);
	g *= 1.0 - dicht * struktur * 0.2;
	g *= mix(vec3(1.0), vec3(1.13, 1.11, 0.97), licht * struktur);

	// Erde: krümelig, mit helleren Steinchen; feine dunkle Trockenrisse nur stellenweise.
	float riss = texture(zellen, dreh_b(p) / 3.1 + (klein - 0.5) * 0.08).r;
	float kante = 1.0 - smoothstep(0.0, 0.11, riss);
	vec3 e = c * (1.0 + ((krume - 0.5) * 1.5 + (halm - 0.5) * 0.9) * fein * 2.0);
	e *= 1.0 - kante * 0.17 * smoothstep(0.45, 0.65, halm * 0.5 + klein * 0.5);
	e *= 1.0 + smoothstep(0.7, 0.82, krume) * fein * 1.6;
	// Erde: dunkle, feuchte Krumen und helle Steinchen, dieselben Lagen wie die Büschel.
	e *= 1.0 - dicht * struktur * 0.16;
	e *= 1.0 + licht * struktur * 0.11;

	// Fels: Bänder im Gestein, vereinzelte Sprünge, etwas warmer Bewuchs.
	float platte = texture(zellen, dreh_a(p) / 8.5 + 0.23 + (klein - 0.5) * 0.05).r;
	float sprung = (1.0 - smoothstep(0.0, 0.05, platte)) * smoothstep(0.5, 0.7, gross * 0.4 + mittel * 0.6);
	float band = texture(korn, vec2(p.x * 0.05 + p.y * 0.02, p.y * 0.17 - p.x * 0.06) + 0.41).r;
	vec3 f = c * (1.0 + (band - 0.5) * 0.1 + ((krume - 0.5) * 1.6 + (halm - 0.5) * 1.0) * fein * 2.0);
	f *= 1.0 - sprung * 0.2;
	// Feine Adern: dort, wo das Rauschen seine Mitte kreuzt, läuft eine dünne dunkle Linie (kein Wabenmuster).
	float ader = (1.0 - smoothstep(0.0, 0.035, abs(klein - 0.5))) * smoothstep(0.45, 0.6, mittel);
	f *= 1.0 - ader * 0.16;
	f *= mix(vec3(1.0), vec3(1.04, 1.02, 0.92), smoothstep(0.62, 0.82, klein) * 0.4);
	f *= 1.0 - dicht * struktur * 0.09;
	f *= 1.0 + licht * struktur * 0.06;

	c = g * gras + e * erde + f * fels;
	// Nacht: wärmerer, erdiger Ton. Die Helligkeit bleibt (die Nacht-Mindesthelligkeit der Wetter-Bibliothek gilt).
	c *= mix(vec3(1.0), ERDIG, erdig) * nass_ton;
	float px = length(fwidth(p));
	if (tropfen > 0.0) {
		// Weit weg, wo ein Ring nur noch ein, zwei Bildpunkte groß wäre, würde es flimmern: dort ausblenden.
		float da = 1.0 - smoothstep(tropfen_radius * 0.3, tropfen_radius * 0.7, px);
		if (da > 0.0) {
			c *= 1.0 + ringe(p, px) * da * tropfen_hell;
		}
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// GLES3 (Web, iPad) beleuchtet im sRGB-Raum (wie bi_wind.gdshader): die Farbe geht dort als sRGB hinaus, sonst
	// wird der Boden doppelt dunkel und viel satter als am PC.
	c = linear_srgb(max(c, vec3(0.0)));
#endif

	float ao = texture(kontakt, (p - ursprung) / spanne).r;
	c *= mix(1.0, ao, kontakt_staerke);
	ALBEDO = c;
	ROUGHNESS = 1.0;

#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// Sanftes Relief: nur die Normale kippt ein wenig, der Boden bleibt, wo er ist. Im Web gespart.
	if (relief * relief_licht > 0.001) {
		float h0 = hoehe(p);
		float schritt = 0.35;
		vec2 hang = vec2(hoehe(p + vec2(schritt, 0.0)) - h0, hoehe(p + vec2(0.0, schritt)) - h0) / schritt;
		// Fels kantiger, Gras weicher; Risse und Sprünge drücken sich leicht ein.
		hang *= relief * relief_licht * (0.7 + 0.8 * fels);
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		n = normalize(n - vec3(hang.x, 0.0, hang.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
#endif
}
