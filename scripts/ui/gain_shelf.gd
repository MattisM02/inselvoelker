extends Control
## Ablage der Ertragsschilder (gain_sign.gd) nach dem Wurf: Das Spiel läuft weiter, die Schilder bleiben noch
## `read` Sekunden voll lesbar stehen, unabhängig von Zugwechsel, Kamera und anderen Tafeln. Je Spieler gibt es zwei
## feste Plätze: Kommt der nächste Ertrag früher, steht er daneben; beim dritten rücken die beiden alten zu einem
## gemeinsamen Schild zusammen. So verschwindet nichts vor Ablauf seiner Lesezeit.
## tick() ruft der Besitzer auf; ohne Aufruf (Pause, Abdeckbild) ruht die Zeit.

const GainSign = preload("res://scripts/ui/gain_sign.gd")

var signs: Array = []  # ruhende Schilder, ältestes zuerst


func _init() -> void:
	name = "GainShelf"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Neues Schild am freien Platz neben Spieler seat; sind beide belegt, übernimmt das jüngere die Mengen des älteren.
func open(seat: int, color: Color, icons: Array, at: Vector2) -> GainSign:
	var mine := signs.filter(func(s): return s.seat == seat)
	if mine.size() >= 2:
		var old: GainSign = mine.pop_front()
		if old.left > 0.0:
			mine[0].absorb(old)
		_drop(old)
	var s := GainSign.new()
	s.lane = 1 if not mine.is_empty() and mine[0].lane == 0 else 0
	s.setup(seat, color, icons)
	add_child(s)
	s.place(at)
	return s


## Ab jetzt läuft die Lesezeit.
func rest(s: GainSign, read: float) -> void:
	if not s.visible:
		s.queue_free()
		return
	s.left = read
	signs.append(s)


func tick(delta: float, fade: float, reduced: bool) -> void:
	for s in signs.duplicate():
		s.pulse(delta, reduced)
		s.left -= delta
		s.keep_up()
		# Die Ausblendung kommt nach der vollen Lesezeit, nicht davon abgezogen.
		if s.left <= (0.0 if reduced else -fade):
			_drop(s)
		elif s.left < 0.0:
			s.modulate.a = 1.0 + s.left / fade


## Räumt alle ruhenden Schilder weg; true = es stand eines da.
func dismiss() -> bool:
	var any := not signs.is_empty()
	for s in signs.duplicate():
		_drop(s)
	return any


func _drop(s: GainSign) -> void:
	signs.erase(s)
	s.visible = false
	s.queue_free()
