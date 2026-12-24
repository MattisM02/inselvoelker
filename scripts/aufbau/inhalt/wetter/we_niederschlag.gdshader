// Aufbau-Inhalt, Wetter: Regen und Schnee als ein Mesh aus vielen kleinen Flächen.
// Jede Fläche trägt ihren festen Platz in einem Kasten (VERTEX 0..1), die Ecke (UV -1..1) und zwei
// Zufallswerte (UV2). Der Vertex-Shader lässt sie fallen und setzt sie oben wieder ein. Der Kasten ist an
// der Welt verankert und wandert mit `mitte`: Die Tropfen bleiben stehen, wenn die Kamera schwenkt.
// Kein Partikelsystem, keine CPU-Arbeit, läuft gleich auf Desktop und im Web.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 mitte = vec3(0.0, 20.0, 0.0);
uniform vec3 kasten = vec3(90.0, 44.0, 90.0);
// Zurückgelegter Weg in Metern (x, z Drift; y Fall), von we_niederschlag.gd aufaddiert.
uniform vec3 versatz = vec3(0.0);
// Richtung des Falls (Länge 1): daran richtet sich der Regenstrich aus.
uniform vec3 fallrichtung = vec3(0.0, -1.0, 0.0);
uniform float menge = 0.0;
uniform float laenge = 1.1;
uniform float breite = 0.035;
uniform float taumeln = 0.0;
// 0 = Regenstrich, 1 = Schneeflocke (Raute zur Kamera).
uniform float flocke = 0.0;
uniform vec4 farbe : source_color = vec4(0.83, 0.87, 0.91, 0.5);

varying float deck;

void vertex() {
	float id = UV2.x;
	float z = UV2.y;
	vec3 p = VERTEX * kasten;
	p.xz += versatz.xz * (0.85 + 0.3 * z);
	p.y += versatz.y * (0.8 + 0.4 * z);
	p.xz += taumeln * vec2(sin(versatz.y * 0.9 + z * 40.0), cos(versatz.y * 0.7 + z * 31.0));
	p = mod(p - mitte, kasten) - kasten * 0.5 + mitte;
	// Oben und unten im Kasten ausblenden: nichts erscheint oder verschwindet mit einem Ruck.
	float rel = (p.y - mitte.y) / kasten.y + 0.5;
	deck = smoothstep(0.0, 0.08, rel) * smoothstep(1.0, 0.9, rel);
	vec3 zur_kamera = CAMERA_POSITION_WORLD - p;
	float weit = length(zur_kamera);
	zur_kamera /= max(weit, 0.001);
	// Ganz nah an der Kamera wären die Striche Balken.
	deck *= smoothstep(5.0, 16.0, weit);
	// Aus der Ferne mindestens einen Pixel breit bleiben.
	float b = max(breite, weit * 0.0008) * (0.7 + 0.6 * z);
	vec3 hoch = mix(fallrichtung, INV_VIEW_MATRIX[1].xyz, flocke);
	vec3 seite = normalize(cross(hoch, zur_kamera));
	float l = mix(laenge * (0.7 + 0.6 * z), b, flocke);
	if (id > menge) {
		l = 0.0;
		b = 0.0;
	}
	p += seite * UV.x * b + hoch * UV.y * l * 0.5 * mix(1.0, 2.0, flocke);
	VERTEX = p;
}

void fragment() {
	vec2 q = abs(UV);
	// Flocke: Raute. Strich: zu den Enden hin dünner werdend.
	float form = mix(1.0 - smoothstep(0.6, 1.0, q.y), step(q.x + q.y, 1.0), flocke);
	ALBEDO = farbe.rgb;
	ALPHA = farbe.a * form * deck;
}
