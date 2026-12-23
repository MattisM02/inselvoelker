extends RefCounted
## Volkskarte im Spiel (klassisch und Archipel gleich): höchstens eine Karte offen, sie gehört dem Gerät, das sie
## geöffnet hat, und zeigt das Volk seines Spielers. Taste K / rechter Stickdruck öffnet und schließt, Zurück und A
## schließen auch; per Maus über dem eigenen Porträt geöffnet, schließt sie, sobald der Zeiger es verlässt. Solange
## sie offen ist, ruhen die übrigen Eingaben dieses Geräts; das Spiel der anderen läuft weiter.

const VolkCard = preload("res://scripts/ui/volk_card.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

var layer: CanvasLayer
## Gerät, dem die offene Karte gehört; Spieler, dessen Volk sie zeigt.
var device := -99
var player := -1
## Mit der Maus (Zeiger über dem Porträt) geöffnet.
var by_mouse := false


func is_open() -> bool:
	return is_instance_valid(layer)


## Öffnet die Karte (eine offene wird ersetzt). parent: der Bildschirm, kind: Tastenbilder dieses Geräts.
func open(parent: Node, content: Dictionary, dev: int, p: int, kind: String, mouse := false) -> void:
	close(true)
	if content.is_empty():
		return
	layer = VolkCard.overlay(content, kind)
	parent.add_child(layer)
	device = dev
	player = p
	by_mouse = mouse
	_sound("ui_confirm")


## Blendet kurz aus (UITheme.fade_out_free), Eingaben gehen sofort wieder ans Spiel. instant: eine neue Karte
## löst sie ab, dann verschwindet sie sofort.
func close(instant := false) -> void:
	if is_instance_valid(layer):
		var root := layer.get_node_or_null("Root") as Control  # i18n: aus
		if instant or root == null:
			layer.queue_free()
		else:
			UITheme.fade_out_free(layer, root)
		_sound("ui_back")
	layer = null
	device = -99
	player = -1
	by_mouse = false


## Taste eines Geräts, solange die Karte offen ist. true = verbraucht (nichts weiter tun).
## Andere Geräte bleiben frei; Start/Pause schließt die Karte und geht weiter an die Pause.
func handle(dev: int, cmd: StringName) -> bool:
	if not is_open() or dev != device:
		return false
	if by_mouse:
		# Mit der Maus geöffnet: die Tastatur spielt weiter, nur K und Zurück schließen.
		if cmd == &"volk" or cmd == &"back":
			close()
			return true
		return false
	match cmd:
		&"volk", &"back", &"accept", &"y", &"info":
			close()
			return true
		&"start":
			close()
			return false
	return true


## Die Karte selbst (für Tests und Bilder), sonst null.
func card() -> Control:
	return layer.get_node_or_null("Root/VolkCard") if is_open() else null


## Ton über das Autoload „Audio“ (beim Vorladen in Tests gibt es es noch nicht).
static func _sound(sound_name: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio = tree.root.get_node_or_null("Audio") if tree != null else null  # i18n: aus
	if audio != null:
		audio.play(sound_name, -8.0)
