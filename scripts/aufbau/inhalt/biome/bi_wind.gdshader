// Aufbau-Inhalt, Biome: das eine Material für Boden und alle Props.
// Vertexfarbe (sRGB) als Farbe, matte Facetten. UV.x ist die Windauslenkung des Punkts in Metern bei
// Windstärke 1 (0 = steht fest). Die Welle läuft in Windrichtung über das Land, deshalb wogt ein Kornfeld
// als Ganzes und Bäume neigen sich nacheinander. Funktioniert auch in MultiMesh.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform float wind = 1.0;
uniform vec2 wind_richtung = vec2(0.94, 0.34);

// Schleier des Unerkundeten über allem, was aus dem Nebelnetz ragt (0 aus; bi_mesh.gd schleier_an). netz: Höhe des
// Netzes je Ecke, netz_ab: Höhe über dem Fuß (m), ab der eine Ecke überhaupt danach fragt (Gras und Büsche nie).
#include "res://scripts/aufbau/inhalt/biome/bi_schleier.gdshaderinc"
uniform float schleier_an = 0.0;
uniform sampler2D netz : filter_nearest, repeat_disable;
uniform float netz_zelle = 4.0;
uniform float netz_ab = 3.0;

varying vec3 farbe;
varying vec4 dunst;
varying vec3 ort;

// Höhe einer Ecke des Netzes, mit ihrer Woge.
float netz_ecke(ivec2 i) {
	ivec2 m = textureSize(netz, 0) - ivec2(1);
	return texelFetch(netz, clamp(i, ivec2(0), m), 0).r + schleier_woge(vec2(origin) + vec2(i) * netz_zelle);
}

// Höhe des Netzes über einem Punkt: genau seine zwei Dreiecke je Feld (d_world.gd _build_fog), sonst tönten Netz und
// Baum an der Schnittkante doppelt oder gar nicht.
float netz_hoehe(vec2 xz) {
	vec2 p = (xz - origin) / netz_zelle;
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	float b = netz_ecke(i + ivec2(1, 0));
	float d = netz_ecke(i + ivec2(0, 1));
	if (f.x + f.y < 1.0) {
		float a = netz_ecke(i);
		return a + (b - a) * f.x + (d - a) * f.y;
	}
	float e = netz_ecke(i + ivec2(1, 1));
	return e + (d - e) * (1.0 - f.x) + (b - e) * (1.0 - f.y);
}

void vertex() {
	if (UV.x > 0.0001) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float ph = TIME * 1.6 - dot(wp.xz, wind_richtung) * 0.42;
		float s = (0.3 + sin(ph) * 0.7 + sin(ph * 2.7 + wp.z * 0.9) * 0.22) * UV.x * wind;
		vec3 off = vec3(wind_richtung.x, 0.0, wind_richtung.y) * s;
		VERTEX += (vec4(off, 0.0) * MODEL_MATRIX).xyz;
	}
	dunst = vec4(0.0);
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (schleier_an > 0.5) {
		if (ort.y - MODEL_MATRIX[3].y > netz_ab) {
			dunst = schleier(ort.xz);
		}
	}
	vec3 c = COLOR.rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// GLES3 (Web, iPad) beleuchtet im sRGB-Raum: die Farbe unverändert lassen, sonst wird sie doppelt dunkel.
	farbe = c;
#else
	farbe = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#endif
}

void fragment() {
	ALBEDO = farbe;
	if (dunst.a > 0.03 && ort.y > netz_hoehe(ort.xz)) {
		ALBEDO = mix(farbe, dunst.rgb, dunst.a);
	}
	ROUGHNESS = 1.0;
}
