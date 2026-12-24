extends Node3D
## Aufbau-Inhalt, Biome: eine Rohstoffquelle in der Landschaft, die sich abbauen lässt.
## Zeigt den Prop in seiner Stufe (voll, halb, leer) und spielt die Übergänge:
##   Baum: knackt, stürzt längs +X um, schlägt mit Staub und Blättern auf; Stumpf und Stamm bleiben.
##   Fels, Lehm, Korn, Schaf, Stamm: rütteln, Staub und Brocken, nächste Stufe.
##   Nachwachsen: zurück auf voll (Korn wächst sichtbar durch Keimling, grün, fast reif).
##
## Aufruf:
##   var q = BiQuelle.neu("tree", 1)      # Laubbaum, voll
##   q.treffer()                          # ein Schlag der Axt
##   q.abbauen()                          # eine Stufe weiter
##   q.setze_stufe(BiProps.LEER, false)   # sofort, ohne Spiel (z. B. beim Laden)

signal stufe_geaendert(stufe: int)

const P = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")
const STAUB := preload("res://scripts/aufbau/inhalt/biome/fx/fx_staub.tscn")
const SPLITTER := preload("res://scripts/aufbau/inhalt/biome/fx/fx_splitter.tscn")
const BLAETTER := preload("res://scripts/aufbau/inhalt/biome/fx/fx_blaetter.tscn")

## Staub- und Brockenfarbe je Art.
const STAUB_FARBE := {"tree": Color("#d7c3a0"), "rock": Color("#cfcac0"), "clay": Color("#c99a84"), "grain": Color("#ead9a2"), "schaf": Color("#f3ecdc")}
const BROCKEN_FARBE := {"tree": Color("#c9a877"), "rock": Color("#908f8a"), "clay": Color("#ad6d57"), "grain": Color("#dcbb66"), "schaf": Color("#efe6d0")}
const LAUB_FARBE: Array = [Color("#587a4b"), Color("#8caa62"), Color("#b2c47a"), Color("#587a4b")]

var art := "tree"
var variante := 0
var stufe := 0
## Staub, Brocken und Blätter beim Abbau (aus für stille Vorschauen).
var effekte := true

var koerper: MeshInstance3D
var _fall: MeshInstance3D
var _tween: Tween


static func neu(art_ := "tree", variante_ := 0, stufe_ := 0) -> Node3D:
	var q = load("res://scripts/aufbau/inhalt/biome/bi_quelle.gd").new()
	q.setze(art_, variante_, stufe_)
	return q


func _init() -> void:
	koerper = MeshInstance3D.new()
	koerper.name = &"Koerper"
	add_child(koerper)


## Art, Variante und Stufe sofort setzen (ohne Spiel).
func setze(art_: String, variante_ := 0, stufe_ := 0) -> void:
	art = art_
	variante = posmod(variante_, maxi(1, P.varianten(art_)))
	_stopp()
	stufe = clampi(stufe_, P.VOLL, P.LEER)
	koerper.mesh = P.mesh(art, stufe, variante)


func ist_leer() -> bool:
	return stufe >= P.LEER


## Läuft gerade ein Übergang?
func ist_bewegt() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


## Eine Stufe weiter (voll -> halb -> leer). Liefert false, wenn schon leer.
func abbauen(animiert := true) -> bool:
	if ist_leer():
		return false
	setze_stufe(stufe + 1, animiert)
	return true


func setze_stufe(neu_stufe: int, animiert := true) -> void:
	neu_stufe = clampi(neu_stufe, P.VOLL, P.LEER)
	if neu_stufe == stufe:
		return
	var alt := stufe
	_stopp()
	stufe = neu_stufe
	if not animiert or not is_inside_tree():
		koerper.mesh = P.mesh(art, stufe, variante)
	elif neu_stufe < alt:
		_wachsen()
	elif art == "tree" and alt == P.VOLL:
		_faellen()
	else:
		_brechen()
	stufe_geaendert.emit(stufe)


## Zurück auf voll. dauer > 0: Korn wächst über diese Zeit sichtbar heran, alles andere wächst aus dem Boden.
func nachwachsen(dauer := 0.0) -> void:
	if stufe == P.VOLL:
		return
	_stopp()
	stufe = P.VOLL
	if not is_inside_tree():
		koerper.mesh = P.mesh(art, stufe, variante)
	elif art == "grain" and dauer > 0.0:
		_tween = create_tween()
		for phase in 3:
			_tween.tween_callback(_zeige.bind(P.mesh("saat", 0, phase)))
			_tween.tween_property(koerper, "scale", Vector3.ONE, 0.25).from(Vector3(1.0, 0.75, 1.0)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_tween.tween_interval(maxf(0.05, dauer / 3.0 - 0.25))
		_tween.tween_callback(_zeige.bind(P.mesh(art, P.VOLL, variante)))
		_tween.tween_property(koerper, "scale", Vector3.ONE, 0.25).from(Vector3(1.0, 0.85, 1.0)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_wachsen()
	stufe_geaendert.emit(stufe)


## Ein Schlag ohne Stufenwechsel: Der Prop zuckt, ein wenig Staub.
func treffer() -> void:
	if ist_bewegt() or not is_inside_tree():
		return
	_tween = create_tween()
	if art == "tree" and stufe == P.VOLL:
		_tween.tween_property(koerper, "rotation:z", -0.035, 0.06)
		_tween.tween_property(koerper, "rotation:z", 0.02, 0.1)
		_tween.tween_property(koerper, "rotation:z", 0.0, 0.14)
	else:
		_tween.tween_property(koerper, "scale", Vector3(1.04, 0.95, 1.04), 0.06)
		_tween.tween_property(koerper, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_staub(Vector3(0, 0.3, 0), 4, 0.6)


func _zeige(mesh: Mesh) -> void:
	koerper.mesh = mesh


func _stopp() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _fall != null and is_instance_valid(_fall):
		_fall.queue_free()
	_fall = null
	koerper.position = Vector3.ZERO
	koerper.rotation = Vector3.ZERO
	koerper.scale = Vector3.ONE
	koerper.mesh = P.mesh(art, stufe, variante)


func _staub(wo: Vector3, menge: int, groesse: float) -> void:
	if not effekte:
		return
	var fx = STAUB.instantiate()
	fx.farbe = STAUB_FARBE.get(art, STAUB_FARBE["rock"])
	fx.menge = menge
	fx.groesse = groesse
	fx.position = wo
	add_child(fx)


func _brocken(wo: Vector3, menge: int, groesse: float) -> void:
	if not effekte:
		return
	var fx = SPLITTER.instantiate()
	fx.farbe = BROCKEN_FARBE.get(art, BROCKEN_FARBE["rock"])
	fx.menge = menge
	fx.groesse = groesse
	fx.position = wo
	add_child(fx)


## Baum fällt: Stumpf bleibt stehen, der Baum kippt um seinen Fuß längs +X.
func _faellen() -> void:
	var h: float = P.hoehe(art, variante)
	koerper.mesh = P.mesh(art, P.LEER, variante)
	_fall = MeshInstance3D.new()
	_fall.name = &"Fall"
	_fall.mesh = P.mesh(art, P.VOLL, variante)
	_fall.position.y = 0.2
	add_child(_fall)
	_brocken(Vector3(0, 0.4, 0), 6, 0.7)
	var liegt := -PI / 2.0 + 0.03
	_tween = create_tween()
	_tween.tween_property(_fall, "rotation:z", 0.07, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_fall, "rotation:z", liegt, 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_aufschlag.bind(h))
	_tween.tween_property(_fall, "rotation:z", liegt + 0.07, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_fall, "rotation:z", liegt, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_interval(0.3)
	_tween.tween_callback(_fall_ende)


func _aufschlag(h: float) -> void:
	_staub(Vector3(h * 0.5, 0.25, 0), 12, 1.3)
	_staub(Vector3(h * 0.8, 0.25, 0), 8, 1.0)
	if effekte:
		var fx = BLAETTER.instantiate()
		fx.einmalig = true
		fx.menge = 22
		fx.radius = 0.9
		fx.hoehe = 0.7
		fx.farbe_a = LAUB_FARBE[variante % LAUB_FARBE.size()]
		fx.farbe_b = fx.farbe_a.lightened(0.18)
		fx.position = Vector3(h * 0.72, 0, 0)
		add_child(fx)


func _fall_ende() -> void:
	if _fall != null and is_instance_valid(_fall):
		_fall.queue_free()
	_fall = null
	koerper.mesh = P.mesh(art, stufe, variante)
	_staub(Vector3(P.hoehe(art, variante) * 0.72, 0.4, 0), 8, 1.1)


## Rütteln, dann nächste Stufe mit Staub und Brocken.
func _brechen() -> void:
	var h: float = P.hoehe(art, variante)
	_tween = create_tween()
	if art == "schaf":
		# Ein kleiner Hüpfer, Wollflocken fliegen.
		_tween.tween_property(koerper, "position:y", 0.22, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_callback(_wechsel.bind(h, 7, 5))
		_tween.tween_property(koerper, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		for k in 4:
			_tween.tween_property(koerper, "position:x", 0.05 if k % 2 == 0 else -0.05, 0.045)
		_tween.tween_property(koerper, "position:x", 0.0, 0.04)
		_tween.tween_callback(_wechsel.bind(h, 12, 9))
	_tween.tween_property(koerper, "scale", Vector3.ONE, 0.22).from(Vector3(1.06, 0.9, 1.06)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _wechsel(h: float, staub: int, brocken: int) -> void:
	koerper.mesh = P.mesh(art, stufe, variante)
	var wo := Vector3(1.6, 0.25, 0) if art == "tree" else Vector3(0, h * 0.35, 0)
	_staub(wo, staub, 1.0 if art != "grain" else 0.7)
	_brocken(wo, brocken, 1.0 if art == "rock" else 0.6)


## Aus dem Boden auf volle Größe.
func _wachsen() -> void:
	koerper.mesh = P.mesh(art, stufe, variante)
	koerper.scale = Vector3(0.15, 0.15, 0.15)
	_tween = create_tween()
	_tween.tween_property(koerper, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
