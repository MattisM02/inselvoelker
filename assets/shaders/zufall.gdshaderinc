// Zufallszahl 0..1 je Rasterzelle (ganzzahlige Koordinaten, auch negative). Rechnet mit Ganzzahlen: Dieselbe Zelle
// gibt auf jeder Grafikkarte und auf jedem Rechenweg denselben Wert. Die übliche Formel fract(sin(…) * 43758.5)
// vergrößert Rundungsfehler, dann springen Muster an den Zellgrenzen.
float hash(vec2 cell) {
	uvec2 q = uvec2(ivec2(floor(cell + 0.5))) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n >> 8u) / 16777216.0;
}
