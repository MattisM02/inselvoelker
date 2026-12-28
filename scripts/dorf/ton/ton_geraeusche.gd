extends RefCounted
## Geräusche für Aufbau NEU, aus dem Code gebaut (keine Dateien, keine Credits): Axt, Spitzhacke, Spaten, Sichel,
## Schere, Hammer, Amboss, Schritte, fallender Baum, Glocke, Laute, Horn, Tor, Markt, Schaf, Donner.
## Jedes Geräusch ist ein Rezept aus mehreren Schichten (Klang = abklingende Schwingungen, Rausch = gefiltertes
## Rauschen, Glocke = Glockenteiltöne mit Schwebung, Zupf = gezupfte Saite wie eine Laute, Horn = warmer Blechton,
## Stimme = Ton mit Mundformen). Danach ein gemeinsamer Feinschliff: Rumpeln und Schärfe weg, Spitzen sanft
## gerundet, ein kleiner Raumhall, alle Klänge auf dieselbe Lautheit gebracht (pegel im Rezept verschiebt sie).
## Das Volk färbt alles über STIL (Tonlage, Metall, Rauheit, Nachklang, Dumpfheit, Raum).
## Gleiches Rezept + Volk + Variante = immer derselbe Klang. Varianten 1… sind leicht verstimmte Geschwister, damit
## zwanzig Axthiebe nicht wie einer klingen.

const RATE := 22050
## Höchster Ausschlag (1.0 = voll).
const SPITZE := 0.5
## Ziel-Lautheit (RMS der hörbaren Stellen, dB unter voll). Ein Rezept verschiebt sie mit "pegel".
const ZIEL_DB := -18.0
## Raumhall, wenn das Rezept nichts sagt (0 = trocken, 0.3 = Halle).
const HALL := 0.14
## Länger als das wird kein Klang (Hall eingerechnet).
const MAX_S := 2.55
## Nachklang des Halls in s, der hinten angehängt wird.
const HALL_S := 0.32
## Varianten, wenn das Rezept nichts sagt.
const VARIANTEN := 3

## Klangfarbe je Volk. ton = Tonlage, metall = Anteil heller Metallklänge, rau = Rauschanteil,
## lang = Nachklang, dumpf = 1 → so hell wie das Rezept, kleiner → dumpfer, raum = Hall (Steinhallen ↔ offener Wald).
const STIL := {
	"bergvolk": {"ton": 0.8, "metall": 1.3, "rau": 0.9, "lang": 0.85, "dumpf": 0.9, "raum": 1.35},
	"handelsliga": {"ton": 1.0, "metall": 1.0, "rau": 0.9, "lang": 1.0, "dumpf": 1.0, "raum": 1.0},
	"waldlaeufer": {"ton": 1.15, "metall": 0.6, "rau": 0.8, "lang": 1.1, "dumpf": 0.8, "raum": 0.75},
	"seefahrerbund": {"ton": 0.92, "metall": 0.9, "rau": 1.4, "lang": 1.2, "dumpf": 1.05, "raum": 0.9},
}
const NEUTRAL := {"ton": 1.0, "metall": 1.0, "rau": 1.0, "lang": 1.0, "dumpf": 1.0, "raum": 1.0}

## Teiltöne einer kleinen Bronzeglocke: [Verhältnis, Stärke, schnellerer Zerfall].
const GLOCKE := [[0.5, 0.22, 0.55], [1.0, 1.0, 1.0], [1.19, 0.42, 1.25], [1.5, 0.28, 1.5], [2.0, 0.5, 1.9],
	[2.51, 0.16, 2.6], [3.01, 0.1, 3.3]]

## Rezepte: "<ereignis>" oder "<ereignis>/<art>". d = Länge in s, pegel = dB zur Ziel-Lautheit, hall = Raum,
## hell = obere Grenze in Hz, varianten = wie viele Geschwister. t = Beginn einer Schicht in s.
## klang: m = [[Hz, Stärke, Zerfall je s], …], an = Einschwingen in s, schweb = Schwebung (0.002 = leicht);
## rausch: lp/hp in Hz, an = Anstieg in s, zerfall, stark, flattern = Hz; glocke: f, stark, zerfall;
## zupf: f, stark, klingen (s bis fast still), hell 0…1; horn: f→bis, an, aus, d, stark, zittern;
## stimme: f→bis, zittern, mund = Formanten.
const REZEPTE := {
	# --- Abbau: Werkzeug trifft Werkstoff ---
	"abbau_treffer/holz": {"d": 0.42, "pegel": -2.0, "varianten": 4, "teile": [
		{"art": "rausch", "hp": 700, "lp": 3400, "zerfall": 150, "stark": 0.55},
		{"art": "klang", "m": [[178, 0.9, 30], [404, 0.55, 46], [752, 0.3, 66], [1236, 0.14, 95]], "an": 0.001},
		{"art": "klang", "m": [[92, 0.45, 28]]},
		{"art": "rausch", "t": 0.02, "lp": 1600, "hp": 250, "zerfall": 30, "stark": 0.12}]},
	"abbau_treffer/stein": {"d": 0.42, "pegel": -3.5, "varianten": 4, "hell": 6000, "teile": [
		{"art": "klang", "m": [[1640, 0.42, 42], [2460, 0.3, 58], [3480, 0.14, 85]], "metall": true, "schweb": 0.003},
		{"art": "klang", "m": [[128, 0.55, 46], [310, 0.2, 60]]},
		{"art": "rausch", "lp": 4500, "hp": 1100, "zerfall": 80, "stark": 0.4},
		{"art": "rausch", "t": 0.035, "lp": 2600, "hp": 500, "zerfall": 20, "stark": 0.16, "flattern": 23}]},
	"abbau_treffer/lehm": {"d": 0.5, "pegel": -2.5, "varianten": 4, "teile": [
		{"art": "rausch", "lp": 460, "an": 0.008, "zerfall": 16, "stark": 0.9},
		{"art": "klang", "m": [[84, 0.7, 25], [158, 0.28, 38]], "an": 0.004},
		{"art": "rausch", "t": 0.1, "lp": 1300, "hp": 280, "zerfall": 22, "stark": 0.24},
		{"art": "rausch", "t": 0.17, "lp": 1100, "hp": 250, "zerfall": 28, "stark": 0.14}]},
	"abbau_treffer/getreide": {"d": 0.42, "pegel": -5.5, "varianten": 4, "hell": 4800, "teile": [
		{"art": "rausch", "hp": 1000, "lp": 3600, "an": 0.06, "zerfall": 15, "stark": 0.5},
		{"art": "rausch", "t": 0.05, "hp": 2200, "lp": 5600, "zerfall": 24, "stark": 0.18, "flattern": 31},
		{"art": "klang", "t": 0.06, "m": [[2880, 0.05, 28]], "metall": true}]},
	"abbau_treffer/wolle": {"d": 0.36, "pegel": -6.5, "varianten": 4, "hell": 6200, "teile": [
		{"art": "klang", "m": [[3100, 0.16, 240]], "metall": true},
		{"art": "rausch", "hp": 2100, "lp": 5400, "zerfall": 160, "stark": 0.24},
		{"art": "klang", "t": 0.095, "m": [[2900, 0.14, 240]], "metall": true},
		{"art": "rausch", "t": 0.095, "hp": 2100, "lp": 5400, "zerfall": 160, "stark": 0.22},
		{"art": "rausch", "lp": 1100, "an": 0.03, "zerfall": 13, "stark": 0.22}]},
	"abbau_treffer": {"d": 0.38, "pegel": -3.0, "varianten": 4, "teile": [
		{"art": "rausch", "hp": 600, "lp": 3000, "zerfall": 140, "stark": 0.45},
		{"art": "klang", "m": [[200, 0.8, 36], [452, 0.42, 54], [860, 0.18, 80]], "an": 0.001},
		{"art": "klang", "m": [[100, 0.35, 30]]}]},
	# --- Bauen ---
	"bau_treffer": {"d": 0.4, "pegel": -2.5, "varianten": 4, "teile": [
		{"art": "rausch", "hp": 500, "lp": 3600, "zerfall": 160, "stark": 0.4},
		{"art": "klang", "m": [[298, 0.85, 40], [688, 0.5, 56], [1248, 0.24, 80]], "an": 0.001},
		{"art": "klang", "m": [[2340, 0.17, 62], [3110, 0.09, 90]], "metall": true},
		{"art": "klang", "m": [[128, 0.4, 34]]}]},
	"bau_gesetzt": {"d": 0.75, "pegel": 0.0, "hall": 0.18, "teile": [
		{"art": "klang", "m": [[88, 1.0, 19], [176, 0.4, 30]], "an": 0.003},
		{"art": "klang", "m": [[420, 0.45, 44], [905, 0.2, 68]]},
		{"art": "rausch", "lp": 800, "zerfall": 24, "stark": 0.45},
		{"art": "klang", "t": 0.09, "m": [[478, 0.3, 50], [1010, 0.12, 74]]},
		{"art": "rausch", "t": 0.04, "lp": 1500, "hp": 250, "an": 0.04, "zerfall": 8, "stark": 0.22}]},
	"bau_abgebrochen": {"d": 0.85, "pegel": -2.0, "teile": [
		{"art": "klang", "m": [[232, 0.7, 30], [512, 0.38, 46], [930, 0.14, 70]]},
		{"art": "rausch", "lp": 2400, "hp": 300, "zerfall": 42, "stark": 0.35},
		{"art": "klang", "t": 0.13, "m": [[192, 0.6, 30], [436, 0.3, 46]]},
		{"art": "klang", "t": 0.27, "m": [[160, 0.55, 28], [372, 0.26, 44]]},
		{"art": "rausch", "t": 0.27, "lp": 1600, "hp": 250, "zerfall": 30, "stark": 0.28},
		{"art": "klang", "t": 0.33, "m": [[96, 0.6, 18]]},
		{"art": "rausch", "t": 0.3, "lp": 1200, "hp": 200, "an": 0.06, "zerfall": 7, "stark": 0.18}]},
	"gebaeude_fertig": {"d": 2.0, "pegel": 0.5, "hall": 0.26, "varianten": 1, "teile": [
		{"art": "klang", "m": [[140, 0.8, 26], [330, 0.32, 44]]},
		{"art": "rausch", "hp": 400, "lp": 2800, "zerfall": 140, "stark": 0.3},
		{"art": "glocke", "t": 0.09, "f": 392, "stark": 0.42, "zerfall": 2.4},
		{"art": "zupf", "t": 0.4, "f": 196, "stark": 0.26, "klingen": 1.4, "hell": 0.45},
		{"art": "zupf", "t": 0.46, "f": 294, "stark": 0.22, "klingen": 1.3, "hell": 0.45},
		{"art": "zupf", "t": 0.52, "f": 392, "stark": 0.2, "klingen": 1.2, "hell": 0.5},
		{"art": "glocke", "t": 0.5, "f": 587, "stark": 0.36, "zerfall": 2.2}]},
	"weg_gelegt": {"d": 0.3, "pegel": -5.5, "varianten": 4, "teile": [
		{"art": "klang", "m": [[700, 0.34, 88], [1150, 0.18, 118], [310, 0.3, 60]]},
		{"art": "rausch", "lp": 2500, "hp": 380, "zerfall": 42, "stark": 0.42},
		{"art": "rausch", "t": 0.05, "lp": 2000, "hp": 400, "zerfall": 55, "stark": 0.18}]},
	"schmuck_gesetzt": {"d": 0.55, "pegel": -4.5, "teile": [
		{"art": "klang", "m": [[196, 0.7, 40], [520, 0.3, 66]], "an": 0.002},
		{"art": "rausch", "lp": 1300, "zerfall": 50, "stark": 0.28},
		{"art": "klang", "t": 0.05, "m": [[1320, 0.12, 9], [2640, 0.05, 14]], "metall": true, "schweb": 0.002}]},
	"abgeraeumt": {"d": 0.95, "pegel": -1.0, "hall": 0.18, "teile": [
		{"art": "rausch", "lp": 900, "an": 0.01, "zerfall": 10, "stark": 0.62},
		{"art": "klang", "t": 0.08, "m": [[108, 0.62, 22], [240, 0.22, 34]]},
		{"art": "klang", "t": 0.15, "m": [[380, 0.34, 44], [820, 0.18, 60]]},
		{"art": "klang", "t": 0.25, "m": [[296, 0.3, 44], [660, 0.14, 62]]},
		{"art": "rausch", "t": 0.11, "lp": 1500, "hp": 280, "an": 0.1, "zerfall": 5, "stark": 0.28},
		{"art": "rausch", "t": 0.3, "lp": 2400, "hp": 700, "zerfall": 18, "stark": 0.12, "flattern": 17}]},
	# --- Tragen und Ablegen ---
	"last_abgelegt/holz": {"d": 0.5, "pegel": -4.0, "varianten": 3, "teile": [
		{"art": "klang", "m": [[150, 0.8, 30], [342, 0.45, 48], [690, 0.18, 70]], "an": 0.002},
		{"art": "klang", "t": 0.08, "m": [[174, 0.55, 34], [398, 0.28, 52]]},
		{"art": "rausch", "lp": 1500, "zerfall": 50, "stark": 0.24}]},
	"last_abgelegt/stein": {"d": 0.5, "pegel": -4.5, "varianten": 3, "teile": [
		{"art": "klang", "m": [[110, 0.62, 40], [905, 0.28, 64], [1420, 0.16, 84]]},
		{"art": "rausch", "lp": 3400, "hp": 800, "zerfall": 56, "stark": 0.36},
		{"art": "klang", "t": 0.07, "m": [[980, 0.2, 70], [1530, 0.1, 90]]},
		{"art": "rausch", "t": 0.07, "lp": 2800, "hp": 700, "zerfall": 60, "stark": 0.18}]},
	"last_abgelegt/lehm": {"d": 0.45, "pegel": -4.5, "varianten": 3, "teile": [
		{"art": "rausch", "lp": 460, "an": 0.006, "zerfall": 18, "stark": 0.8},
		{"art": "klang", "m": [[80, 0.6, 25]], "an": 0.004},
		{"art": "klang", "t": 0.05, "m": [[150, 0.2, 40]]}]},
	"last_abgelegt/wolle": {"d": 0.4, "pegel": -6.5, "varianten": 3, "teile": [
		{"art": "rausch", "lp": 620, "an": 0.012, "zerfall": 19, "stark": 0.5},
		{"art": "klang", "m": [[90, 0.4, 28]], "an": 0.006}]},
	"last_abgelegt/getreide": {"d": 0.45, "pegel": -5.5, "varianten": 3, "hell": 5000, "teile": [
		{"art": "rausch", "lp": 2800, "hp": 450, "an": 0.02, "zerfall": 12, "stark": 0.5},
		{"art": "klang", "m": [[100, 0.35, 30]], "an": 0.004}]},
	"last_abgelegt": {"d": 0.5, "pegel": -4.0, "varianten": 3, "teile": [
		{"art": "klang", "m": [[150, 0.8, 30], [342, 0.45, 48], [690, 0.18, 70]], "an": 0.002},
		{"art": "rausch", "lp": 1500, "zerfall": 50, "stark": 0.24}]},
	"schritt": {"d": 0.2, "pegel": -11.0, "hall": 0.04, "varianten": 4, "teile": [
		{"art": "rausch", "lp": 640, "an": 0.009, "zerfall": 38, "stark": 0.55},
		{"art": "klang", "m": [[74, 0.24, 40]], "an": 0.006},
		{"art": "rausch", "t": 0.01, "hp": 1500, "lp": 3600, "zerfall": 60, "stark": 0.07}]},
	# --- Quelle verbraucht ---
	"quelle_erschoepft/holz": {"d": 2.15, "pegel": 0.5, "hall": 0.2, "varianten": 2, "teile": [
		{"art": "horn", "f": 138, "bis": 84, "an": 0.3, "aus": 0.4, "d": 0.8, "stark": 0.2, "zittern": 26},
		{"art": "rausch", "t": 0.72, "hp": 1400, "lp": 5000, "an": 0.3, "zerfall": 5, "stark": 0.24},
		{"art": "klang", "t": 1.02, "m": [[64, 1.0, 10], [128, 0.5, 16], [260, 0.2, 26]], "an": 0.004},
		{"art": "rausch", "t": 1.02, "lp": 600, "zerfall": 7, "stark": 0.7},
		{"art": "rausch", "t": 1.04, "hp": 1500, "lp": 4500, "zerfall": 13, "stark": 0.26, "flattern": 18}]},
	"quelle_erschoepft/stein": {"d": 1.6, "pegel": -0.5, "hall": 0.22, "varianten": 2, "teile": [
		{"art": "klang", "m": [[2080, 0.26, 80], [3260, 0.16, 100]], "metall": true},
		{"art": "rausch", "lp": 3800, "hp": 800, "zerfall": 18, "stark": 0.45},
		{"art": "klang", "t": 0.1, "m": [[60, 0.9, 9], [126, 0.35, 15]], "an": 0.006},
		{"art": "rausch", "t": 0.22, "lp": 1700, "hp": 200, "zerfall": 5, "stark": 0.38, "flattern": 13}]},
	"quelle_erschoepft": {"d": 1.3, "pegel": -1.0, "hall": 0.2, "varianten": 2, "teile": [
		{"art": "rausch", "lp": 1300, "an": 0.02, "zerfall": 6, "stark": 0.6},
		{"art": "klang", "t": 0.05, "m": [[80, 0.8, 11], [168, 0.3, 18]], "an": 0.004}]},
	# --- Auswahl und Befehle (dezent, kurz, wie Holz und Leder) ---
	"gebaeude_gewaehlt": {"d": 0.4, "pegel": -6.5, "hall": 0.12, "teile": [
		{"art": "klang", "m": [[232, 0.8, 42], [540, 0.34, 64]], "an": 0.002},
		{"art": "klang", "t": 0.075, "m": [[252, 0.48, 46], [586, 0.2, 66]], "an": 0.002},
		{"art": "rausch", "lp": 1500, "zerfall": 80, "stark": 0.2}]},
	"befehl_bestaetigt": {"d": 0.32, "pegel": -8.0, "hall": 0.1, "varianten": 3, "teile": [
		{"art": "klang", "m": [[520, 0.6, 58], [1310, 0.18, 90]], "an": 0.0015},
		{"art": "klang", "t": 0.065, "m": [[656, 0.45, 58], [1650, 0.13, 90]], "an": 0.0015},
		{"art": "rausch", "lp": 1200, "an": 0.01, "zerfall": 30, "stark": 0.12}]},
	"befehl_zurueck": {"d": 0.32, "pegel": -8.0, "hall": 0.1, "varianten": 3, "teile": [
		{"art": "klang", "m": [[656, 0.5, 58], [1650, 0.14, 90]], "an": 0.0015},
		{"art": "klang", "t": 0.065, "m": [[520, 0.55, 54], [1310, 0.15, 86]], "an": 0.0015},
		{"art": "rausch", "lp": 1200, "an": 0.01, "zerfall": 30, "stark": 0.12}]},
	"befehl_abgelehnt": {"d": 0.4, "pegel": -7.0, "hall": 0.08, "teile": [
		{"art": "klang", "m": [[160, 0.8, 22], [322, 0.24, 40]], "an": 0.003},
		{"art": "klang", "t": 0.1, "m": [[132, 0.7, 22], [266, 0.2, 40]], "an": 0.003},
		{"art": "rausch", "lp": 600, "zerfall": 40, "stark": 0.18}]},
	"banner_gesetzt": {"d": 0.9, "pegel": -2.5, "hall": 0.16, "teile": [
		{"art": "klang", "m": [[94, 0.9, 23], [200, 0.3, 38]], "an": 0.003},
		{"art": "rausch", "lp": 700, "zerfall": 25, "stark": 0.38},
		{"art": "rausch", "t": 0.1, "hp": 400, "lp": 2000, "an": 0.09, "zerfall": 4, "stark": 0.32, "flattern": 9}]},
	"einheit_gewaehlt": {"d": 0.6, "pegel": -6.5, "teile": [
		{"art": "klang", "m": [[1300, 0.24, 16], [1950, 0.16, 20]], "metall": true, "schweb": 0.002},
		{"art": "rausch", "hp": 1500, "lp": 4400, "zerfall": 32, "stark": 0.22},
		{"art": "rausch", "lp": 1200, "an": 0.03, "zerfall": 14, "stark": 0.24},
		{"art": "klang", "t": 0.05, "m": [[190, 0.42, 40]], "an": 0.002}]},
	# --- Ausbildung ---
	"ausbildung_start/waechter": {"d": 0.95, "pegel": -4.0, "teile": [
		{"art": "rausch", "hp": 400, "lp": 1800, "an": 0.08, "zerfall": 7, "stark": 0.34},
		{"art": "klang", "t": 0.26, "m": [[1450, 0.28, 30], [2180, 0.2, 40], [3050, 0.09, 60]], "metall": true,
			"schweb": 0.002},
		{"art": "klang", "t": 0.26, "m": [[220, 0.5, 40], [500, 0.2, 56]]},
		{"art": "rausch", "t": 0.38, "hp": 2400, "lp": 5000, "zerfall": 28, "stark": 0.14, "flattern": 38}]},
	"ausbildung_start": {"d": 1.1, "pegel": -4.5, "hall": 0.2, "varianten": 2, "teile": [
		{"art": "klang", "m": [[150, 0.55, 30]], "an": 0.002},
		{"art": "zupf", "t": 0.02, "f": 294, "stark": 0.32, "klingen": 0.9, "hell": 0.5},
		{"art": "glocke", "t": 0.12, "f": 880, "stark": 0.32, "zerfall": 3.4}]},
	"ausbildung_fertig/waechter": {"d": 1.25, "pegel": -2.0, "hall": 0.2, "teile": [
		{"art": "klang", "m": [[200, 0.8, 30], [480, 0.38, 50]], "an": 0.002},
		{"art": "klang", "t": 0.01, "m": [[1500, 0.34, 12], [2262, 0.22, 16], [3400, 0.09, 22]], "metall": true,
			"schweb": 0.002},
		{"art": "rausch", "hp": 1000, "lp": 4000, "zerfall": 30, "stark": 0.26},
		{"art": "horn", "t": 0.16, "f": 196, "an": 0.06, "aus": 0.25, "d": 0.6, "stark": 0.2}]},
	"ausbildung_fertig": {"d": 1.6, "pegel": -2.0, "hall": 0.24, "varianten": 1, "teile": [
		{"art": "zupf", "f": 262, "stark": 0.3, "klingen": 1.1, "hell": 0.5},
		{"art": "zupf", "t": 0.1, "f": 330, "stark": 0.28, "klingen": 1.1, "hell": 0.5},
		{"art": "zupf", "t": 0.2, "f": 392, "stark": 0.28, "klingen": 1.2, "hell": 0.55},
		{"art": "glocke", "t": 0.3, "f": 784, "stark": 0.24, "zerfall": 3.0}]},
	# --- Wehr ---
	"waffe_fertig": {"d": 1.65, "pegel": -2.5, "hall": 0.2, "hell": 7000, "varianten": 2, "teile": [
		{"art": "klang", "m": [[1180, 0.55, 6], [1790, 0.45, 8], [2650, 0.28, 12], [3980, 0.12, 20]], "metall": true,
			"schweb": 0.0015},
		{"art": "klang", "m": [[130, 0.7, 30]], "an": 0.002},
		{"art": "rausch", "hp": 2000, "lp": 6000, "zerfall": 200, "stark": 0.26},
		{"art": "klang", "t": 0.32, "m": [[1180, 0.42, 6], [1790, 0.35, 8], [2650, 0.22, 12]], "metall": true,
			"schweb": 0.0015},
		{"art": "klang", "t": 0.32, "m": [[130, 0.5, 30]]},
		{"art": "rausch", "t": 0.7, "hp": 2400, "lp": 6800, "an": 0.05, "zerfall": 3.4, "stark": 0.16}]},
	"kampf/treffer": {"d": 0.42, "pegel": -3.0, "varianten": 4, "hell": 6500, "teile": [
		{"art": "klang", "m": [[1500, 0.48, 38], [2300, 0.38, 48], [3300, 0.18, 70]], "metall": true, "schweb": 0.003},
		{"art": "klang", "m": [[170, 0.6, 48]]},
		{"art": "rausch", "hp": 1000, "lp": 5000, "zerfall": 80, "stark": 0.3}]},
	"kampf/schild": {"d": 0.45, "pegel": -2.0, "varianten": 4, "teile": [
		{"art": "klang", "m": [[180, 0.9, 28], [420, 0.4, 48], [760, 0.18, 70]], "an": 0.002},
		{"art": "rausch", "lp": 1500, "zerfall": 60, "stark": 0.3},
		{"art": "klang", "m": [[1100, 0.09, 40]], "metall": true}]},
	"kampf/fall": {"d": 0.65, "pegel": -2.0, "varianten": 3, "teile": [
		{"art": "klang", "m": [[85, 0.9, 16], [170, 0.3, 26]], "an": 0.005},
		{"art": "rausch", "lp": 600, "an": 0.01, "zerfall": 14, "stark": 0.5},
		{"art": "klang", "t": 0.08, "m": [[1300, 0.1, 40]], "metall": true},
		{"art": "rausch", "t": 0.08, "hp": 1500, "lp": 4000, "zerfall": 30, "stark": 0.14}]},
	"kampf": {"d": 0.38, "pegel": -4.0, "varianten": 4, "teile": [
		{"art": "klang", "m": [[900, 0.38, 35], [1700, 0.28, 45]], "metall": true, "schweb": 0.003},
		{"art": "klang", "m": [[160, 0.6, 45]]},
		{"art": "rausch", "hp": 800, "lp": 4000, "zerfall": 90, "stark": 0.24}]},
	"warnung": {"d": 1.35, "pegel": -3.0, "hall": 0.24, "varianten": 1, "teile": [
		{"art": "klang", "m": [[70, 0.8, 13]], "an": 0.004},
		{"art": "horn", "f": 233, "an": 0.06, "aus": 0.12, "d": 0.42, "stark": 0.5},
		{"art": "klang", "t": 0.55, "m": [[70, 0.8, 13]], "an": 0.004},
		{"art": "horn", "t": 0.55, "f": 233, "an": 0.06, "aus": 0.3, "d": 0.7, "stark": 0.5}]},
	"sieg": {"d": 2.1, "pegel": -2.0, "hall": 0.3, "varianten": 1, "teile": [
		{"art": "horn", "f": 392, "an": 0.03, "aus": 0.08, "stark": 0.36, "d": 0.24},
		{"art": "horn", "t": 0.24, "f": 494, "an": 0.03, "aus": 0.08, "stark": 0.36, "d": 0.24},
		{"art": "horn", "t": 0.48, "f": 587, "an": 0.03, "aus": 0.08, "stark": 0.36, "d": 0.24},
		{"art": "horn", "t": 0.72, "f": 784, "an": 0.04, "aus": 0.45, "stark": 0.4, "d": 0.75},
		{"art": "zupf", "t": 0.72, "f": 196, "stark": 0.22, "klingen": 1.3, "hell": 0.45},
		{"art": "zupf", "t": 0.76, "f": 294, "stark": 0.2, "klingen": 1.3, "hell": 0.45},
		{"art": "glocke", "t": 0.74, "f": 784, "stark": 0.2, "zerfall": 2.4}]},
	"rueckzug": {"d": 1.6, "pegel": -3.0, "hall": 0.26, "varianten": 1, "teile": [
		{"art": "horn", "f": 587, "an": 0.04, "aus": 0.1, "stark": 0.36, "d": 0.3},
		{"art": "horn", "t": 0.32, "f": 466, "an": 0.04, "aus": 0.1, "stark": 0.36, "d": 0.3},
		{"art": "horn", "t": 0.64, "f": 392, "an": 0.04, "aus": 0.45, "stark": 0.38, "d": 0.6},
		{"art": "klang", "t": 0.64, "m": [[66, 0.6, 9]], "an": 0.005}]},
	# --- Welt ---
	"tier": {"d": 0.75, "pegel": -5.0, "varianten": 3, "teile": [
		{"art": "stimme", "f": 380, "bis": 310, "zittern": 30, "stark": 0.45, "mund": [900, 1500]},
		{"art": "rausch", "t": 0.1, "lp": 1500, "hp": 300, "an": 0.05, "zerfall": 6, "stark": 0.16, "flattern": 7}]},
	"donner": {"d": 2.3, "pegel": 1.0, "hall": 0.12, "varianten": 2, "teile": [
		{"art": "rausch", "hp": 800, "lp": 2800, "zerfall": 22, "stark": 0.3},
		{"art": "rausch", "t": 0.08, "lp": 240, "an": 0.35, "zerfall": 1.5, "stark": 1.0},
		{"art": "rausch", "t": 0.3, "lp": 520, "hp": 90, "an": 0.2, "zerfall": 3, "stark": 0.3, "flattern": 3},
		{"art": "rausch", "t": 0.85, "lp": 160, "an": 0.3, "zerfall": 2.1, "stark": 0.6}]},
	# Dinge, die der Kern noch nicht meldet, aber die Bibliothek schon kann (Bus: melde("tor", …)).
	"tor": {"d": 1.0, "pegel": -2.0, "hall": 0.2, "teile": [
		{"art": "horn", "f": 90, "bis": 125, "an": 0.15, "aus": 0.3, "stark": 0.2, "zittern": 17, "d": 0.5},
		{"art": "klang", "t": 0.55, "m": [[75, 0.9, 14], [210, 0.4, 30]], "an": 0.004},
		{"art": "rausch", "t": 0.55, "lp": 900, "zerfall": 14, "stark": 0.4}]},
	"markt": {"d": 1.4, "pegel": -4.5, "hall": 0.22, "hell": 6500, "teile": [
		{"art": "klang", "m": [[2400, 0.18, 40], [3600, 0.1, 60]], "metall": true, "schweb": 0.004},
		{"art": "klang", "t": 0.09, "m": [[2210, 0.16, 40]], "metall": true},
		{"art": "klang", "t": 0.21, "m": [[2620, 0.14, 46], [3930, 0.08, 66]], "metall": true},
		{"art": "rausch", "lp": 2200, "hp": 500, "an": 0.2, "zerfall": 3, "stark": 0.16, "flattern": 5},
		{"art": "glocke", "t": 0.42, "f": 1046, "stark": 0.2, "zerfall": 3.2}]},
}


## Der Klang zu Ereignis, Unterart und Volk, oder null, wenn es kein Rezept gibt (dann bleibt der Platzhalter).
## variante 0 ist der Grundklang, 1… sind leicht verstimmte Geschwister (siehe varianten()).
static func erzeuge(was: String, art := "", volk := "", variante := 0) -> AudioStreamWAV:
	var rezept = _rezept(was, art)
	if rezept == null:
		return null
	var kasten: Array = [null]
	_baue(kasten, rezept as Dictionary, STIL.get(volk, NEUTRAL), hash([was, art, volk]), variante, null)
	return kasten[0]


## Wie erzeuge, aber in Scheiben über mehrere Bilder (Browser ohne Threads): Der Bau hält an, sobald takt voll ist, und
## geht mit takt.naechste() weiter. Der fertige Klang (derselbe wie aus erzeuge) steht danach in kasten[0].
static func erzeuge_in_scheiben(kasten: Array, takt: Takt, was: String, art := "", volk := "", variante := 0) -> void:
	var rezept = _rezept(was, art)
	if rezept != null:
		_baue(kasten, rezept as Dictionary, STIL.get(volk, NEUTRAL), hash([was, art, volk]), variante, takt)


## So oft (je 64 Proben) schaut der Bau auf die Uhr.
const TAKT_PROBEN := 63


## Zeitscheibe für erzeuge_in_scheiben.
class Takt:
	signal weiter
	var _ende := 0

	func _init(us: int) -> void:
		_ende = Time.get_ticks_usec() + us

	func voll() -> bool:
		return Time.get_ticks_usec() >= _ende

	func naechste(us: int) -> void:
		_ende = Time.get_ticks_usec() + us
		weiter.emit()


static func hat_rezept(was: String, art := "") -> bool:
	return REZEPTE.has(was + "/" + art) or REZEPTE.has(was)


## Wie viele Geschwister ein Klang hat (1 = immer derselbe, z. B. Fanfaren).
static func varianten(was: String, art := "") -> int:
	var rezept = _rezept(was, art)
	return 0 if rezept == null else int((rezept as Dictionary).get("varianten", VARIANTEN))


static func _rezept(was: String, art: String):
	return REZEPTE.get(was + "/" + art, REZEPTE.get(was, null)) if art != "" else REZEPTE.get(was, null)


static func _baue(kasten: Array, rezept: Dictionary, stil_volk: Dictionary, samen: int, variante: int, takt: Takt) -> void:
	var stil := stil_volk.duplicate()
	var zufall := RandomNumberGenerator.new()
	zufall.seed = samen
	var wackel := 0.0
	if variante > 0:
		# Geschwister: etwas andere Tonlage, Nachklang und Stärke je Schicht, gleiches Rezept.
		var wz := RandomNumberGenerator.new()
		wz.seed = hash([samen, variante])
		stil.ton = float(stil.ton) * wz.randf_range(0.965, 1.035)
		stil.lang = float(stil.lang) * wz.randf_range(0.9, 1.1)
		zufall.seed = hash([samen, variante, 1])
		wackel = 0.16
	var hall := float(rezept.get("hall", HALL)) * float(stil.get("raum", 1.0))
	var d := float(rezept.d) * float(stil.lang) ** 0.5
	var schwanz := HALL_S * clampf(hall / 0.2, 0.3, 1.4) if hall > 0.0 else 0.0
	d = minf(d + schwanz, MAX_S)
	var n := int(d * RATE)
	var puffer := PackedFloat32Array()
	puffer.resize(n)
	for teil in rezept.teile:
		await _mische(puffer, teil as Dictionary, stil, zufall, wackel, takt)
	await _feinschliff(puffer, float(rezept.get("hell", 8500.0)) * float(stil.dumpf), hall, takt)
	# Lautheit statt Spitze angleichen: Hörner und Klopfer klingen gleich laut gemeint, nichts sticht heraus.
	var hoch := 0.0
	var summe := 0.0
	var zaehl := 0
	for i in n:
		if takt != null and (i & TAKT_PROBEN) == 0 and takt.voll():
			await takt.weiter
		hoch = maxf(hoch, absf(puffer[i]))
	for i in n:
		if takt != null and (i & TAKT_PROBEN) == 0 and takt.voll():
			await takt.weiter
		if absf(puffer[i]) > hoch * 0.02:
			summe += puffer[i] * puffer[i]
			zaehl += 1
	var rms := sqrt(summe / maxf(zaehl, 1))
	var gain := minf(db_to_linear(ZIEL_DB + float(rezept.get("pegel", 0.0))) / maxf(rms, 1e-6), SPITZE / maxf(hoch, 1e-6))
	# Am Ende sicher auf null (kein Knacken), am Anfang kurzer Einsatz.
	var aus := int(0.03 * RATE)
	var wav_daten := PackedByteArray()
	wav_daten.resize(n * 2)
	for i in n:
		if takt != null and (i & TAKT_PROBEN) == 0 and takt.voll():
			await takt.weiter
		var h := minf(1.0, float(n - 1 - i) / aus) * minf(1.0, float(i) / (0.0015 * RATE))
		wav_daten.encode_s16(i * 2, int(clampf(puffer[i] * gain * h, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = wav_daten
	kasten[0] = wav


## Gemeinsamer Feinschliff: Rumpeln unter 40 Hz und Schärfe über `hell` weg, Spitzen sanft gerundet (wie ein
## warmes Band), dann ein kleiner Raum (vier Kammfilter, zwei Allpässe, gedämpft).
static func _feinschliff(puffer: PackedFloat32Array, hell: float, hall: float, takt: Takt) -> void:
	var n := puffer.size()
	var a_lp := 1.0 - exp(-TAU * clampf(hell, 1500.0, 10000.0) / RATE)
	var a_hp := 1.0 - exp(-TAU * 40.0 / RATE)
	var lp := 0.0
	var tief := 0.0
	var hoch := 0.0
	for i in n:
		if takt != null and (i & TAKT_PROBEN) == 0 and takt.voll():
			await takt.weiter
		lp = lerpf(lp, puffer[i], a_lp)
		tief = lerpf(tief, lp, a_hp)
		puffer[i] = lp - tief
		hoch = maxf(hoch, absf(puffer[i]))
	if hoch <= 0.0:
		return
	var k := 1.6
	var norm := 1.0 / tanh(k)
	for i in n:
		if takt != null and (i & TAKT_PROBEN) == 0 and takt.voll():
			await takt.weiter
		puffer[i] = tanh(k * puffer[i] / hoch) * norm
	if hall <= 0.0:
		return
	var kamm: Array[int] = [655, 818, 906, 964]
	var allp: Array[int] = [110, 37]
	var nass := PackedFloat32Array()
	nass.resize(n)
	for verz in kamm:
		var ring := PackedFloat32Array()
		ring.resize(verz)
		var pos := 0
		var daempf := 0.0
		for i in n:
			if takt != null and (i & TAKT_PROBEN) == 0 and takt.voll():
				await takt.weiter
			var y := ring[pos]
			daempf = lerpf(y, daempf, 0.32)
			ring[pos] = puffer[i] + daempf * 0.64
			nass[i] += y * 0.25
			pos = (pos + 1) % verz
	for verz in allp:
		var ring := PackedFloat32Array()
		ring.resize(verz)
		var pos := 0
		for i in n:
			if takt != null and (i & TAKT_PROBEN) == 0 and takt.voll():
				await takt.weiter
			var y := ring[pos]
			var x := nass[i]
			ring[pos] = x + y * 0.5
			nass[i] = y - x * 0.5
			pos = (pos + 1) % verz
	var trocken := 1.0 - hall * 0.5
	for i in n:
		if takt != null and (i & TAKT_PROBEN) == 0 and takt.voll():
			await takt.weiter
		puffer[i] = puffer[i] * trocken + nass[i] * hall * 1.6


static func _mische(puffer: PackedFloat32Array, teil: Dictionary, stil: Dictionary, zufall: RandomNumberGenerator,
		wackel: float, takt: Takt) -> void:
	var start := int(float(teil.get("t", 0.0)) * RATE)
	if start > 0 and wackel > 0.0:
		start = maxi(0, start + int(zufall.randf_range(-0.006, 0.006) * RATE))
	var mehr := 1.0 + zufall.randf_range(-wackel, wackel) if wackel > 0.0 else 1.0
	var ton := float(stil.ton)
	match str(teil.art):
		"klang":
			var staerke := (float(stil.metall) if bool(teil.get("metall", false)) else 1.0) * mehr
			await _klang(puffer, start, teil.m, float(teil.get("an", 0.0015)), float(teil.get("schweb", 0.0)), stil, staerke, takt)
		"glocke":
			var f := float(teil.f)
			var z := float(teil.get("zerfall", 3.0))
			var m: Array = []
			for g in GLOCKE:
				m.append([f * float(g[0]), float(g[1]) * float(teil.get("stark", 0.4)), z * float(g[2])])
			await _klang(puffer, start, m, 0.002, 0.0012, stil, float(stil.metall) ** 0.5 * mehr, takt)
		"rausch":
			await _rausch(puffer, start, teil, stil, zufall, mehr, takt)
		"zupf":
			await _zupf(puffer, start, teil, stil, zufall, mehr, takt)
		"stimme":
			var d := float(teil.get("d", 0.6))
			var n := puffer.size()
			var f0 := float(teil.f) * ton
			var f1 := float(teil.get("bis", teil.f)) * ton
			var zittern := float(teil.get("zittern", 0.0))
			var mund: Array = teil.get("mund", [800.0, 1400.0])
			var ph := 0.0
			var stark := float(teil.get("stark", 0.4)) * mehr
			var count := int(d * RATE)
			for k in count:
				if takt != null and (k & TAKT_PROBEN) == 0 and takt.voll():
					await takt.weiter
				var i := start + k
				if i >= n:
					break
				var tt := float(k) / count
				var hz := lerpf(f0, f1, tt) * (1.0 + 0.06 * sin(TAU * zittern * float(k) / RATE))
				ph += TAU * hz / RATE
				var s := 0.0
				var h := 1
				while hz * h < 5000.0 and h < 24:
					var fh := hz * h
					var form := 0.0
					for fm in mund:
						form += exp(-pow((fh - float(fm)) / 350.0, 2.0))
					s += sin(ph * h) * (form + 0.08) / float(h) ** 0.5
					h += 1
				puffer[i] += s * stark * 0.5 * sin(PI * tt) ** 0.6
		"horn":
			await _horn(puffer, start, teil, stil, zufall, mehr, takt)


## Abklingende Teiltöne mit weichem Einschwingen; schweb > 0 legt einen leicht verstimmten Zwilling daneben
## (Schwebung wie bei echten Glocken und Klingen, klingt voller als ein reiner Sinus).
static func _klang(puffer: PackedFloat32Array, start: int, m: Array, an: float, schweb: float, stil: Dictionary,
		staerke: float, takt: Takt) -> void:
	var n := puffer.size()
	var ton := float(stil.ton)
	var lang := float(stil.lang)
	var an_s := maxf(an, 0.0005) * RATE
	for p in m:
		var hz := float(p[0]) * ton
		if hz >= RATE * 0.45:
			continue
		var amp := float(p[1]) * staerke
		var zerfall := float(p[2]) / lang
		# Dumpfer = hohe Teilklänge zerfallen schneller.
		var dumpf := 1.0 + maxf(0.0, hz - 600.0) / 3000.0 * (1.0 - float(stil.dumpf)) * 6.0
		# Schwingung per Rekursion (zwei Multiplikationen statt sin je Probe), Hüllen ebenso.
		var c1 := 2.0 * cos(TAU * hz / RATE)
		var c2 := 2.0 * cos(TAU * hz * (1.0 + schweb) / RATE)
		var a1 := 0.0
		var b1 := -sin(TAU * hz / RATE)
		var a2 := 0.0
		var b2 := -sin(TAU * hz * (1.0 + schweb) / RATE)
		var anteil := 0.62 if schweb > 0.0 else 1.0
		var k := exp(-zerfall * dumpf / RATE)
		var k_ein := exp(-1.0 / an_s)
		var e := amp
		var rest := 1.0
		var ende := mini(n, start + int(log(500.0 * maxf(amp, 0.01)) / maxf(zerfall * dumpf, 0.1) * RATE) + 1)
		for i in range(start, ende):
			if takt != null and (i & TAKT_PROBEN) == 0 and takt.voll():
				await takt.weiter
			var s1 := c1 * a1 - b1
			b1 = a1
			a1 = s1
			var s := s1
			if schweb > 0.0:
				var s2 := c2 * a2 - b2
				b2 = a2
				a2 = s2
				s = s1 * anteil + s2 * (1.0 - anteil)
			puffer[i] += s * e * (1.0 - rest)
			e *= k
			rest *= k_ein


static func _rausch(puffer: PackedFloat32Array, start: int, teil: Dictionary, stil: Dictionary,
		zufall: RandomNumberGenerator, mehr: float, takt: Takt) -> void:
	var n := puffer.size()
	var ton := float(stil.ton)
	var lang := float(stil.lang)
	var lp := clampf(float(teil.get("lp", 4000.0)) * float(stil.dumpf) * ton ** 0.5, 80.0, 9000.0)
	var hp := float(teil.get("hp", 0.0))
	var a_lp := 1.0 - exp(-TAU * lp / RATE)
	var a_hp := 1.0 - exp(-TAU * maxf(hp, 20.0) / RATE)
	var zerfall := float(teil.get("zerfall", 30.0)) / lang
	var stark := float(teil.get("stark", 0.5)) * float(stil.rau) * mehr
	var an := maxf(float(teil.get("an", 0.0)), 0.0015)
	var flattern := float(teil.get("flattern", 0.0))
	var tief := 0.0
	var tief2 := 0.0
	var langsam := 0.0
	# Gefiltertes Rauschen verliert Pegel – ausgleichen, damit lp/hp die Lautstärke nicht verschieben.
	var ausgleich := minf(1.0 / sqrt(maxf(a_lp, 0.02)), 4.0) * (1.4 if hp > 0.0 else 1.0)
	var ph := zufall.randf() * TAU
	var k := exp(-zerfall / RATE)
	var ez := 1.0
	var ende := mini(n, start + int(log(500.0) / maxf(zerfall, 0.1) * RATE) + 1)
	for i in range(start, ende):
		if takt != null and (i & TAKT_PROBEN) == 0 and takt.voll():
			await takt.weiter
		var tt := float(i - start) / RATE
		var e := ez * minf(1.0, tt / an)
		ez *= k
		if flattern > 0.0:
			e *= 0.65 + 0.35 * sin(TAU * flattern * tt + ph)
		# Zwei Pole: weicher als ein einfacher Tiefpass, keine Zischelspitzen.
		tief = lerpf(tief, zufall.randf_range(-1.0, 1.0), a_lp)
		tief2 = lerpf(tief2, tief, minf(1.0, a_lp * 1.6))
		var s := tief2
		if hp > 0.0:
			langsam = lerpf(langsam, tief2, a_hp)
			s = tief2 - langsam
		puffer[i] += s * e * stark * ausgleich * 1.25


## Gezupfte Saite (Karplus-Strong), klingt wie eine Laute: warm, gedämpft, ohne Schärfe.
static func _zupf(puffer: PackedFloat32Array, start: int, teil: Dictionary, stil: Dictionary,
		zufall: RandomNumberGenerator, mehr: float, takt: Takt) -> void:
	var n := puffer.size()
	var f := float(teil.f) * float(stil.ton)
	var laenge := maxi(2, int(round(RATE / f)))
	var ring := PackedFloat32Array()
	ring.resize(laenge)
	var hell := clampf(float(teil.get("hell", 0.5)), 0.0, 1.0)
	var weich := lerpf(0.25, 0.8, hell)
	var v := 0.0
	var hoch := 0.001
	for i in laenge:
		v = lerpf(v, zufall.randf_range(-1.0, 1.0), weich)
		ring[i] = v
		hoch = maxf(hoch, absf(v))
	for i in laenge:
		ring[i] /= hoch
	var c := lerpf(0.5, 0.2, hell)
	var klingen := maxf(0.1, float(teil.get("klingen", 1.0)) * float(stil.lang))
	var verlust := pow(0.001, (float(laenge) / RATE) / klingen)
	var stark := float(teil.get("stark", 0.3)) * mehr
	var count := mini(int(klingen * 1.2 * RATE), n - start)
	var pos := 0
	var aus := int(0.04 * RATE)
	for k in count:
		if takt != null and (k & TAKT_PROBEN) == 0 and takt.voll():
			await takt.weiter
		var y := ring[pos]
		var nach := ring[(pos + 1) % laenge]
		ring[pos] = verlust * ((1.0 - c) * y + c * nach)
		pos = (pos + 1) % laenge
		var h := minf(1.0, float(k) / (0.002 * RATE)) * minf(1.0, float(count - k) / aus)
		puffer[start + k] += y * stark * h


## Warmer Blechton: je lauter, desto heller (wie ein echtes Horn), sanftes Vibrato nach dem Einsatz, etwas Atem.
static func _horn(puffer: PackedFloat32Array, start: int, teil: Dictionary, stil: Dictionary,
		zufall: RandomNumberGenerator, mehr: float, takt: Takt) -> void:
	var n := puffer.size()
	var ton := float(stil.ton)
	var d := float(teil.get("d", 0.8))
	var f0 := float(teil.f) * ton
	var f1 := float(teil.get("bis", teil.f)) * ton
	var an := maxf(float(teil.get("an", 0.05)), 0.01)
	var aus := maxf(float(teil.get("aus", 0.2)), 0.01)
	var stark := float(teil.get("stark", 0.4)) * float(stil.metall) ** 0.3 * mehr
	var zittern := float(teil.get("zittern", 0.0))
	var ph := 0.0
	var atem := 0.0
	var count := int(d * RATE)
	for k in count:
		if takt != null and (k & TAKT_PROBEN) == 0 and takt.voll():
			await takt.weiter
		var i := start + k
		if i >= n:
			break
		var tt := float(k) / RATE
		var vib := 0.02 * sin(TAU * zittern * tt) if zittern > 0.0 else 0.006 * smoothstep(0.12, 0.3, tt) * sin(TAU * 5.4 * tt)
		var hz := lerpf(f0, f1, float(k) / count) * (1.0 + vib)
		ph += TAU * hz / RATE
		var e := smoothstep(0.0, 1.0, minf(1.0, tt / an)) * smoothstep(0.0, 1.0, minf(1.0, (d - tt) / aus))
		var glanz := 0.28 + 0.4 * e
		var s := 0.0
		var amp := 1.0
		var summe := 0.0
		for h in range(1, 7):
			if hz * h >= RATE * 0.45:
				break
			s += sin(ph * h) * amp
			summe += amp
			amp *= glanz
		atem = lerpf(atem, zufall.randf_range(-1.0, 1.0), 0.25)
		puffer[i] += (s / summe * 1.6 + atem * 0.05) * e * stark
