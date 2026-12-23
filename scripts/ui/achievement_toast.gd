extends CanvasLayer
## Kurze Meldung „Erfolg freigeschaltet“ als Ereignis-Band (event_ribbon.gd: Symbol im Medaillon, Name) oben in der
## Mitte unter dem Hinweisband, mehrere nacheinander. Liegt über Spiel und Anleitung (main.gd), nimmt keine Eingaben an.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const EventRibbon = preload("res://scripts/ui/event_ribbon.gd")
const Achievements = preload("res://scripts/platform/achievements.gd")

const TOP := 56.0
const FADE := UITheme.T_STD
const SHOW_SECONDS := 3.2

## Liefert true, solange nichts erscheinen soll (die offene Siegtafel nennt die neuen Erfolge selbst).
var muted := Callable()
## Liefert true, solange eine Tafel mit Titelband offen ist (Zugwechsel, „Seit deinem Zug“, Angebot, Pause):
## Das Band läge darüber; die Meldung wartet und kommt danach (eine gerade laufende beginnt dann von vorn).
var held := Callable()
## Liefert true bei „Bewegung reduzieren“.
var reduced := Callable()
var queue: Array = []
## Gerade gezeigter Erfolg ("" = keiner).
var current := ""
var ribbon: EventRibbon


func _ready() -> void:
	layer = 90
	ribbon = EventRibbon.new()
	ribbon.name = "AchievementRibbon"
	ribbon.kicker = "Erfolg freigeschaltet"
	ribbon.accent = UITheme.GOLD.darkened(0.2)
	add_child(ribbon)


func push(id: String) -> void:
	if not Achievements.info(id).is_empty():
		queue.append(id)


func _process(delta: float) -> void:
	if muted.is_valid() and muted.call():
		queue.clear()
		current = ""
		ribbon.stop()
		return
	if (held.is_valid() and held.call()) or _top_busy():
		if current != "":
			queue.push_front(current)
			current = ""
			ribbon.stop()
		return
	if current != "":
		if ribbon.step(delta):
			_place()
		else:
			current = ""
	if current == "" and not queue.is_empty():
		_show(queue.pop_front())


## Läuft oben in der Mitte schon ein anderes Band (Zugwechsel, ausgespielte Karte, Ereignis)? Dann wartet die Meldung.
func _top_busy() -> bool:
	var vh := ribbon.get_viewport_rect().size.y
	for r in get_tree().get_nodes_in_group(EventRibbon.GROUP):
		if r != ribbon and r.playing() and r.is_visible_in_tree() and r.get_global_rect().position.y < vh * 0.35:
			return true
	return false


func _show(id: String) -> void:
	current = id
	ribbon.reduced = reduced.is_valid() and reduced.call()
	ribbon.emblem = Achievements.icon(id)
	ribbon.title = Achievements.info(id)[1]
	ribbon.play(SHOW_SECONDS, FADE, FADE)
	_place()
	Audio.play("bonus", -8.0)


func _place() -> void:
	ribbon.position = Vector2((ribbon.get_viewport_rect().size.x - ribbon.size.x) * 0.5, TOP)
