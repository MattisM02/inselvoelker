// Wellen der Meeresfläche: dieselbe Rechnung wie BoardView.sea_wave(), damit Schiffe und Kielwasser auf dem Wasser liegen.
// Vier schräge Wellenzüge: entlang der Achsen ergäben sie rechteckige Glanzflächen.
float sea_wave(vec2 p, float clock, float period) {
	float t = clock * 6.2831 / period;
	return 0.36 * (sin(dot(p, vec2(1.22, 0.71)) + t) + sin(dot(p, vec2(-0.83, 1.49)) + t * 0.8)
			+ 0.7 * sin(dot(p, vec2(1.93, -1.37)) + t * 1.3) + 0.6 * sin(dot(p, vec2(0.37, 0.52)) - t * 0.55));
}
