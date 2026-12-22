extends Control
## Klau-Minispiel bei einer 7 (K-05): Die Karten des Gegners liegen verdeckt aufgefächert vor dem Dieb.
## Links/Rechts (oder Maus) hebt eine Karte an, A zieht sie heraus, dann kommt picked(index). Welche Karte es ist,
## entscheidet danach der Zufall der Spiellogik (verdeckt ist jede Karte gleich wahrscheinlich); reveal(r) dreht sie
## um und lässt sie zur Hand fliegen. Mehrere Gegner: Hoch/Runter wechselt (auch Klick aufs Medaillon).
## Gezeichnet wird alles auf einer eigenen Ebene über dem Bildschirm (steal_show.gd: Blur, Fächer ohne Tafel). Dieses
## Fenster selbst ist im HUD unsichtbar und leer; es reicht Eingaben weiter. Die Ebene spielt nach dem Ziehen zu Ende,
## auch wenn das Fenster schon abgeräumt ist.

signal picked(index: int)
signal cancelled

const StealShow = preload("res://scripts/ui/steal_show.gd")

var kind := "generic":
	set(v):
		kind = v
		show_layer.kind = v
var back_allowed := false:
	set(v):
		back_allowed = v
		show_layer.back_allowed = v
var reduced := false:
	set(v):
		reduced = v
		show_layer.reduced = v
var show_layer = StealShow.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ZERO
	show_layer.picked.connect(_on_picked)
	add_child(show_layer)


## Herausgezogen: Die Ebene wechselt an die Wurzel und spielt dort zu Ende (Umdrehen, Flug), auch wenn das HUD
## dieses Fenster gleich danach abräumt.
func _on_picked(i: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and show_layer.get_parent() == self:
		show_layer.reparent(tree.root)
	picked.emit(i)


func setup(people: String, col: Color, who: String, cards: int) -> void:
	show_layer.setup(people, col, who, cards)


## Mehrere Gegner: [{id, people, color, name, cards}].
func setup_victims(list: Array, start := 0) -> void:
	show_layer.setup_victims(list, start)


func victim() -> int:
	return show_layer.victim()


func index() -> int:
	return show_layer.index()


func count() -> int:
	return show_layer.count()


func busy() -> bool:
	return show_layer.busy()


func reveal(r: int, target_fn := Callable()) -> float:
	return show_layer.reveal(r, target_fn) if is_instance_valid(show_layer) else -1.0


func handle(cmd: StringName) -> void:
	if cmd == &"back" and back_allowed and not show_layer.busy():
		cancelled.emit()
		return
	show_layer.handle(cmd)


func hover(pos: Vector2) -> StringName:
	return show_layer.hover(pos)
