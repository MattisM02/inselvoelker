// Gleiche Farben in beiden Renderern. Windows (Mobile) gibt dem Shader Texturen und source_color-Werte linear und
// erwartet ALBEDO linear. Der Web-Renderer (Compatibility) rechnet mit sRGB-Werten: Entsättigen, Aufhellen und
// Malnehmen ergäben dort viel kräftigere Farben. Darum: rein() auf jede gelesene Farbe, raus() auf das Ergebnis,
// dazwischen linear rechnen. Vertexfarben (COLOR) kommen in beiden gleich an und brauchen nichts.
vec3 rein(vec3 v) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(v / 12.92, pow((v + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), v));
#else
	return v;
#endif
}

vec3 raus(vec3 v) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(v * 12.92, 1.055 * pow(max(v, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), v));
#else
	return v;
#endif
}
