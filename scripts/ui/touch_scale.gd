extends RefCounted
## UI-Größe für Finger auf kleinem Bild (Handy quer, kleines Tablet): Die Oberfläche ist für 1280×720 gebaut und wird
## per canvas_items auf das Fenster verkleinert, am Handy quer (844×390 CSS-Punkte) auf 0,54. Dann sind Knöpfe und
## Schrift zu klein für den Finger. Mit Finger hebt diese Vorgabe die UI-Größe (content_scale_factor) so weit an, dass
## ein Canvas-Punkt mindestens MIN_CSS CSS-Punkte groß ist, höchstens bis MAX_FACTOR (wie UI-Größe 125 %: logisch
## 576 Zeilen, das kleinste Bild, für das alle Tafeln gebaut und geprüft sind). Dazu Schrift 115 %. Eingestellte
## größere Werte gelten weiter. Treffflächen wachsen für den Finger zusätzlich unsichtbar (InputRouter._probe).
## Ohne Finger (Windows mit Maus, Tastatur, Controller) bleibt alles bei der eingestellten UI-Größe.

const WebEnv = preload("res://scripts/platform/web_env.gd")

## Gewünschter Maßstab Canvas -> CSS-Punkte mit Finger. 0,85: Grundschrift 16 -> 13,6 Punkte, 52er Knopf -> 44.
const MIN_CSS := 0.85
## Größte Anhebung wie die größte UI-Größe (125 %): logische Bildhöhe 576; darunter überlappen Spielertafeln und Hand.
const MAX_FACTOR := 1.25
const BASE := Vector2(1280.0, 720.0)

## Schriftgröße mit Finger auf kleinem Bild (wie Option „Schriftgröße 115 %“; 130 % sprengt die Aktionsleiste).
const TEXT := 1.15

## Eingestellte UI-Größe (Settings ui_scale / 100).
static var user := 1.0
## Für Tests: Finger erzwingen (-1 = automatisch, 0 = nein, 1 = ja).
static var force := -1
## Für Tests und Messwerkzeuge: Fenstergröße (Geräte-px) statt der echten, ZERO = echte.
static var window_override := Vector2.ZERO
## Ist die Anhebung gerade wirksam? (Dann muss sie beim Abschalten zurückgenommen werden.)
static var raised := false


## Bedient ein Finger das Spiel? Im Browser auf einem Gerät mit Touchscreen von Anfang an (sonst würde das erste
## Tippen alles unter dem Finger umbauen), überall sonst erst, wenn wirklich ein Finger getippt hat.
static func finger() -> bool:
	if force >= 0:
		return force == 1
	var router := _router()
	if router != null and bool(router.touch_mode):
		return true
	return WebEnv.is_web() and DisplayServer.is_touchscreen_available()


## CSS-Punkte je Canvas-Punkt bei UI-Größe 1 für ein Fenster dieser Größe (Geräte-px) und Pixeldichte.
static func base_css(window: Vector2, dpr: float) -> float:
	if window.x <= 0.0 or window.y <= 0.0:
		return 1.0
	return minf(window.x / BASE.x, window.y / BASE.y) / maxf(dpr, 0.01)


## Anhebung für Finger: 1, wenn das Bild groß genug ist, sonst bis MAX_FACTOR.
static func boost(window: Vector2, dpr: float) -> float:
	return clampf(MIN_CSS / base_css(window, dpr), 1.0, MAX_FACTOR)


## Wirksame UI-Größe für dieses Fenster.
static func factor_for(window: Vector2, dpr: float, with_finger: bool) -> float:
	if not with_finger:
		return user
	return maxf(user, boost(window, dpr))


## Schriftgröße: eingestellte, mit Finger auf kleinem Bild mindestens TEXT. Gilt für neu gebaute Tafeln (im Browser
## steht der Finger schon beim Start fest).
static func text_for(user_text: float, root: Window) -> float:
	if root == null or not finger() or boost(_window(root), dpr()) <= 1.0:
		return user_text
	return maxf(user_text, TEXT)


## UI-Größe auf das Hauptfenster anwenden (nach Optionen, Fingerwechsel, Größenänderung).
static func apply(root: Window) -> void:
	if root == null:
		return
	var f := factor_for(_window(root), dpr(), finger())
	raised = not is_equal_approx(f, user)
	if not is_equal_approx(root.content_scale_factor, f):
		root.content_scale_factor = f


## Mindest-Trefferfläche für den Finger (Apple/Android: 44 Punkte).
const TARGET_PT := 44.0
## Reserve gegen Rundung und leichtes Verkleinern (fit_box) beim Abstand für den Finger.
const RESERVE_PT := 2.0


## CSS-Punkte je Canvas-Punkt im Hauptfenster (wie die Oberfläche gerade gezeichnet wird).
static func pt_per_px(root: Window) -> float:
	if root == null or DisplayServer.get_name() == "headless" and window_override == Vector2.ZERO:
		return 1.0
	var w := _window(root)
	return base_css(w, dpr()) * factor_for(w, dpr(), finger())


## Mit Finger: Mindestabstand (Canvas-px) von Zeile zu Zeile bzw. Taste zu Taste, damit jede mindestens TARGET_PT
## Punkte trifft (die Fingerkuppe teilt die Lücke zwischen zwei Zielen). Ohne Finger 0: am PC bleibt alles, wie es ist.
static func pitch_px(root: Window) -> float:
	if not finger():
		return 0.0
	return ceilf((TARGET_PT + RESERVE_PT) / maxf(pt_per_px(root), 0.01))


## Nach Fingerwechsel oder Größenänderung: nur eingreifen, wenn ein Finger spielt oder die Anhebung zurück muss
## (Bild-Werkzeuge setzen content_scale_factor selbst und ändern danach die Fenstergröße).
static func refresh(root: Window) -> void:
	if finger() or raised:
		apply(root)


static func _window(root: Window) -> Vector2:
	if window_override != Vector2.ZERO:
		return window_override
	# Headless (Tests, Werkzeuge) ist das Fenster 64×64: dort nie anheben.
	return BASE if DisplayServer.get_name() == "headless" else Vector2(root.size)


static func dpr() -> float:
	if DisplayServer.get_name() == "headless":
		return 1.0
	return maxf(DisplayServer.screen_get_scale(), 1.0) if WebEnv.is_web() else 1.0


static func _router() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("InputRouter")
