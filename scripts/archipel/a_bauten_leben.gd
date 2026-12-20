extends Node3D
## Kleine Bewegungen an den Archipel-Gebäuden aus a_bauten.gd: drehende Räder und Flügel, schwingender Stoff,
## pendelnde Lasten, Rauch und Glut. Wurzel jedes Gebäudes. Mit ruhig = true steht alles still
## (Option „Bewegung reduzieren“); manuell = true lässt nur vor() die Zeit laufen (Aufnahmen).

var ruhig := false
var manuell := false
var _t := 0.0
var _wait := 0.0
const STEP := 1.0 / 30.0
var _spin: Array = []
var _sway: Array = []
var _bob: Array = []
var _smoke: Array = []
var _glow: Array = []


## Dreht node gleichmäßig um seine eigene Achse (Bogenmaß je Sekunde).
func spin(node: Node3D, axis: Vector3, speed: float) -> void:
	_spin.append([node, axis.normalized(), speed, node.transform.basis])


## Schwenkt node um seine Ausgangslage hin und her.
func sway(node: Node3D, axis: Vector3, amp: float, freq: float, phase := 0.0) -> void:
	_sway.append([node, axis.normalized(), amp, freq, phase, node.transform.basis])


## Schiebt node entlang dir hin und her.
func bob(node: Node3D, dir: Vector3, freq: float, phase := 0.0) -> void:
	_bob.append([node, dir, freq, phase, node.position])


## Rauchwölkchen: steigen von origin auf, werden größer und lösen sich auf.
func smoke(puffs: Array, origin: Vector3, rise: float, drift: Vector3, period: float, size: float) -> void:
	_smoke.append([puffs, origin, rise, drift, period, size])
	_apply()


## Glut: die Leuchtkraft des Materials flackert.
func glow(material: StandardMaterial3D, base: float, amp: float, freq: float) -> void:
	_glow.append([material, base, amp, freq])


func _ready() -> void:
	# Gebäude ohne Bewegung kosten nichts; die anderen starten versetzt.
	set_process(not (_spin.is_empty() and _sway.is_empty() and _bob.is_empty() and _smoke.is_empty() and _glow.is_empty()))
	_wait = randf() * STEP


## Die kleinen Bewegungen laufen mit 30 Schritten je Sekunde: bei vollen Inseln (über 200 Gebäude)
## kostet das die halbe Rechenzeit und ist an Rädern, Rauch und Stoff nicht zu sehen.
func _process(delta: float) -> void:
	if ruhig or manuell:
		return
	_wait += delta
	if _wait < STEP:
		return
	vor(_wait)
	_wait = 0.0


func vor(delta: float) -> void:
	_t += delta
	_apply()


func _apply() -> void:
	for s in _spin:
		(s[0] as Node3D).transform.basis = (s[3] as Basis) * Basis(s[1], s[2] * _t)
	for s in _sway:
		var a: float = sin(_t * float(s[3]) + float(s[4])) * float(s[2])
		(s[0] as Node3D).transform.basis = (s[5] as Basis) * Basis(s[1], a)
	for s in _bob:
		(s[0] as Node3D).position = (s[4] as Vector3) + (s[1] as Vector3) * sin(_t * float(s[2]) + float(s[3]))
	for s in _smoke:
		var puffs: Array = s[0]
		for i in puffs.size():
			var u := fposmod(_t / float(s[4]) + float(i) / puffs.size(), 1.0)
			var p: Node3D = puffs[i]
			var wob := Vector3(sin(u * 9.0 + i * 2.1), 0, cos(u * 7.0 + i * 1.3)) * 0.012 * u
			p.position = (s[1] as Vector3) + Vector3.UP * float(s[2]) * u + (s[3] as Vector3) * u * u + wob
			var fade := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.62, 1.0, u))
			p.scale = Vector3.ONE * float(s[5]) * (0.45 + 1.1 * u) * fade
			p.rotation.y = u * 2.0 + i
	for s in _glow:
		var k := 0.5 + 0.5 * sin(_t * float(s[3])) * sin(_t * float(s[3]) * 0.37 + 1.0)
		(s[0] as StandardMaterial3D).emission_energy_multiplier = float(s[1]) + float(s[2]) * k
