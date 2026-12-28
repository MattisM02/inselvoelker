shader_type spatial;
// Aufbau NEU, Look-Modul: Kontaktschatten unter Figuren und Tieren. Ein flacher, weicher Fleck je Figur, der den
// Boden darunter eine Spur dunkelt. Läuft auf jedem Renderer – auch dort, wo es keine Sonnenschatten gibt (Web,
// iPad): Die Figuren stehen sichtbar auf dem Boden, statt zu schweben.
//
// Die Flecken bekommen genau die Lagen der Figuren (alle in einem MultiMesh, look.gd); alles Weitere rechnet dieser
// Shader: flach legen, an die Höhenkarte des Bodens schmiegen, und wer fliegt (Vögel), wirft keinen Fleck.
//
// Schwarz mit wenig Deckkraft statt „malnehmen“: Der Mobile-Renderer rechnet die Farbkurve schon im Material, ein
// Weiß zum Malnehmen käme dort gedämpft an und dunkelte das ganze Viereck.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

// Höhe des Bodens je Rasterecke (Meter) und die Lage des Rasters in der Welt.
uniform sampler2D hoehen : filter_linear, repeat_disable;
uniform vec2 ursprung = vec2(0.0);
uniform vec2 karte_ecken = vec2(2.0);
uniform float zelle = 1.5;
// Wie stark der Fleck in der Mitte dunkelt (0 aus).
uniform float staerke = 0.26;
// Abstand über dem Boden (gegen Flimmern) und die Flughöhe, ab der es keinen Fleck mehr gibt.
uniform float hoch = 0.05;
uniform float flug = 0.7;

float boden(vec2 xz) {
	return textureLod(hoehen, ((xz - ursprung) / zelle + 0.5) / karte_ecken, 0.0).r;
}

void vertex() {
	vec3 fuss = MODEL_MATRIX[3].xyz;
	// Die Fläche ist 1 breit; die Breite des Flecks steht je Figur im Puffer (look.gd).
	float groesse = length(MODEL_MATRIX[0].xyz) * INSTANCE_CUSTOM.x;
	// Wer in der Luft ist, bekommt keinen Fleck (die Ecken fallen auf einen Punkt zusammen).
	float am_boden = step(fuss.y - boden(fuss.xz), flug);
	vec2 xz = fuss.xz + VERTEX.xz * groesse * am_boden;
	VERTEX = (VIEW_MATRIX * vec4(xz.x, boden(xz) + hoch, xz.y, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float f = 1.0 - smoothstep(0.3, 1.0, d);
	ALBEDO = vec3(0.0);
	ALPHA = f * staerke;
}
