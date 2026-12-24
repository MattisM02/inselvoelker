// Aufbau-Inhalt, Wetter: Himmel als Farbverlauf (kein HDRI, keine Textur).
// Verlauf Zenit → Horizont → Boden, Sonne und Mond als kantige Scheiben (Achteck), Sterne als kleine
// Rauten in einem festen Raster. Alle Werte setzt we_himmel.gd.
shader_type sky;

uniform vec3 oben : source_color = vec3(0.55, 0.70, 0.81);
uniform vec3 horizont : source_color = vec3(0.95, 0.88, 0.78);
uniform vec3 boden : source_color = vec3(0.44, 0.51, 0.34);
uniform vec3 sonne_richtung = vec3(0.0, 0.5, 0.86);
uniform vec3 sonne_farbe : source_color = vec3(1.0, 0.83, 0.64);
uniform float sonne_sichtbar = 1.0;
uniform vec3 mond_richtung = vec3(0.0, 0.5, -0.86);
uniform vec3 mond_farbe : source_color = vec3(0.95, 0.94, 0.86);
uniform float mond_sichtbar = 0.0;
uniform float sterne = 0.0;
uniform float blitz = 0.0;

float zufall(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Abstand zur Mitte einer n-eckigen Scheibe um die Richtung m (0 in der Mitte), als Winkelmaß.
float vieleck(vec3 d, vec3 m, float n, out vec2 p) {
	vec3 u = normalize(cross(m, abs(m.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 v = cross(m, u);
	float vorn = dot(d, m);
	p = vec2(dot(d, u), dot(d, v));
	if (vorn <= 0.0) {
		return 10.0;
	}
	float w = atan(p.y, p.x);
	float teil = 6.28318 / n;
	return length(p) * cos(mod(w + teil * 0.5, teil) - teil * 0.5);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 c = mix(horizont, oben, pow(clamp(d.y, 0.0, 1.0), 0.55));
	if (d.y < 0.0) {
		c = mix(horizont, boden, clamp(-d.y * 5.0, 0.0, 1.0));
	}
	// Warmer Schein um die Sonne, am stärksten in der Dämmerung nahe am Horizont.
	float zur_sonne = max(dot(d, sonne_richtung), 0.0);
	float flach = 1.0 - clamp(sonne_richtung.y * 2.2, 0.0, 1.0);
	c += sonne_farbe * (pow(zur_sonne, 24.0) * 0.22 + pow(zur_sonne, 4.0) * 0.16 * flach) * sonne_sichtbar
		* smoothstep(-0.12, 0.05, d.y);

	// Sterne: je Rasterzelle höchstens eine Raute, zum Horizont hin weniger.
	if (sterne > 0.001 && d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.45) * 17.0;
		vec2 zelle = floor(uv);
		float z = zufall(zelle);
		if (z > 0.8) {
			vec2 mitte = zelle + 0.5 + (vec2(zufall(zelle + 3.1), zufall(zelle + 7.7)) - 0.5) * 0.6;
			vec2 q = abs(uv - mitte);
			float gross = 0.05 + 0.07 * zufall(zelle + 11.3);
			float funkeln = 0.75 + 0.25 * sin(TIME * (0.6 + z * 1.7) + z * 50.0);
			float stern = step(q.x + q.y, gross);
			c += vec3(1.0, 0.96, 0.86) * stern * sterne * funkeln * smoothstep(0.02, 0.3, d.y) * 1.1;
		}
	}

	// Mond: Achteck mit Sichel-Schatten.
	vec2 pm;
	float rm = vieleck(d, mond_richtung, 8.0, pm);
	if (rm < 0.05 && mond_sichtbar > 0.001) {
		float schatten = step(0.047, length(pm - vec2(0.026, 0.012)));
		c = mix(c, mond_farbe * mix(0.62, 1.25, schatten), mond_sichtbar);
	}
	c += mond_farbe * pow(max(dot(d, mond_richtung), 0.0), 60.0) * 0.1 * mond_sichtbar;

	// Sonne: Achteck, weich nur über einen Pixelrand.
	vec2 ps;
	float rs = vieleck(d, sonne_richtung, 8.0, ps);
	c = mix(c, sonne_farbe * 1.9 + vec3(0.25), (1.0 - smoothstep(0.043, 0.046, rs)) * sonne_sichtbar);

	c += vec3(0.75, 0.82, 1.0) * blitz * (0.2 + 0.2 * clamp(d.y, 0.0, 1.0));
	COLOR = c;
}
