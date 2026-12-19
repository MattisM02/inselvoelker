shader_type spatial;
// Kielwasser der Schiffe im Archipel-Modus (a_fleet.gd): kleine Schaumflocken, die hinter dem Schiff auseinandertreiben
// und vergehen. Alle Schiffe in einem MultiMesh. In der ungenutzten Hochachse jeder Flocke stecken Geburtszeit,
// Stärke und Seite (volle Genauigkeit; die Zusatzdaten eines MultiMesh haben nur 16 Bit).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;

#include "res://assets/shaders/sea_waves.gdshaderinc"

uniform float clock = 0.0;  // Uhr der Flotte
uniform float sea_clock = 0.0;  // Uhr der Wellen
uniform float life = 2.6;
uniform vec3 foam : source_color = vec3(0.95, 0.98, 0.96);

varying float strength;

void vertex() {
	float age = (clock - MODEL_MATRIX[1].x) / life;
	strength = MODEL_MATRIX[1].y * smoothstep(0.0, 0.08, age) * pow(max(1.0 - age, 0.0), 1.5);
	float side = MODEL_MATRIX[1].z;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 right = MODEL_MATRIX[0].xyz;
	vec3 fwd = MODEL_MATRIX[2].xyz;
	float size = strength > 0.0 ? 0.55 + 0.9 * age : 0.0;
	at += (right * VERTEX.x + fwd * VERTEX.z) * size + normalize(right + vec3(1e-6)) * side * (0.02 + 0.2 * age);
	at.y = 0.1 + 0.07 * sea_wave(at.xz, sea_clock, 5.0);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	ALBEDO = foam;
	ALPHA = strength * 0.62;
}
