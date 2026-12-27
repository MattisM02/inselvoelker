extends Node3D
## Sichtbare Treffer im Dorf (Mattis 26.12.2026): Wird etwas beschädigt, blitzt es kurz warm auf, zuckt, ein paar Splitter
## fliegen, und eine kleine Leiste zeigt für BAR_T Sekunden, wie viel noch steht. Nur Ansicht: Der Regelkern meldet die
## Treffer (wall_hit, camp_hit, tower_shot, guard_hit), d_world.gd hängt sie hier an.
## Schlüssel: "b<Nummer>" Mauer, "c<Nummer>" Räubertrupp unterwegs, "l<Nummer>" Lager, "f<Nummer>" Figur.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

## Dauer von Zucken und Aufblitzen, der Leiste und ihres Ausblendens (Sekunden).
const SHAKE_T := 0.38
const FLASH_T := 0.16
## Länger als der Abstand zweier Schläge (strike_every, 4 s): Während eines Angriffs bleibt sie stehen.
const BAR_T := 4.6
const BAR_FADE := 0.5
## Deckkraft des Aufblitzens am Anfang.
const FLASH_A := 0.36
const BAR_H := 0.2
## So viele Splitterwolken höchstens zugleich (große Kämpfe, iPad).
const CHIPS_MAX := 10

## „Bewegung reduzieren“: kein Zucken, keine Splitter; Aufblitzen und Leiste bleiben.
var reduced := false
var _shake := {}
var _flash: Array = []
var _bars := {}
var _chips := 0
var _chip_mesh: BoxMesh


func _ready() -> void:
	# Der erste Treffer soll nicht ruckeln: Leiste, Blitz und Splitter einmal winzig unter dem Boden zeichnen.
	var warm := MeshInstance3D.new()
	warm.mesh = _chip()
	warm.scale = Vector3.ONE * 0.05
	warm.position.y = -0.3
	warm.material_overlay = _flash_material()
	add_child(warm)
	get_tree().create_timer(1.0).timeout.connect(warm.queue_free)


## Zucken beginnen (key siehe oben); value() gibt den Verlauf.
func shake(key: String) -> void:
	if not reduced:
		_shake[key] = 0.0


## Ausschlag -1 … 1, klingt ab; 0 = ruhig.
func value(key: String) -> float:
	if not _shake.has(key):
		return 0.0
	var t := float(_shake[key])
	return sin(t * TAU * 2.0) * (1.0 - t)


## Körper kurz warm aufblitzen lassen.
func flash(body: MeshInstance3D) -> void:
	var mat := _flash_material()
	body.material_overlay = mat
	_flash.append({"body": body, "mat": mat, "t": 0.0})


static func _flash_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.9, 0.68, FLASH_A)
	return mat


func _chip() -> BoxMesh:
	if _chip_mesh == null:
		_chip_mesh = BoxMesh.new()
		_chip_mesh.size = Vector3(0.16, 0.1, 0.12)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 1.0
		_chip_mesh.material = mat
	return _chip_mesh


## Splitter in der Farbe des Getroffenen, von at in Richtung dir.
func chips(at: Vector3, dir: Vector3, col: Color, amount := 8) -> void:
	if reduced or _chips >= CHIPS_MAX:
		return
	_chips += 1
	var ps := CPUParticles3D.new()
	ps.mesh = _chip()
	ps.amount = amount
	ps.lifetime = 0.55
	ps.one_shot = true
	ps.explosiveness = 1.0
	ps.color = col
	ps.direction = (dir + Vector3.UP * 0.9).normalized()
	ps.spread = 38.0
	ps.initial_velocity_min = 1.8
	ps.initial_velocity_max = 3.6
	ps.angular_velocity_min = -360.0
	ps.angular_velocity_max = 360.0
	ps.gravity = Vector3(0, -9.0, 0)
	var small := Curve.new()
	small.add_point(Vector2(0, 1.0))
	small.add_point(Vector2(0.7, 0.9))
	small.add_point(Vector2(1, 0.0))
	ps.scale_amount_curve = small
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.position = at
	add_child(ps)
	ps.emitting = true
	ps.finished.connect(func() -> void:
		_chips -= 1
		ps.queue_free())


## Leiste über at zeigen: v = Anteil (0 … 1), der noch steht, before = vor dem Treffer. Die Füllung sinkt weich.
func bar(key: String, at: Vector3, v: float, before: float, width := 1.7) -> void:
	v = clampf(v, 0.0, 1.0)
	if not _bars.has(key):
		var back := _quad(Vector2(width + 0.1, BAR_H + 0.1), Color(UITheme.TUSCHE, 0.82), 0)
		var fill := _quad(Vector2(width, BAR_H), UITheme.GOLD_LIGHT, 1)
		back.add_child(fill)
		add_child(back)
		_bars[key] = {"node": back, "fill": fill, "w": width, "v": clampf(before, v, 1.0), "t": 0.0, "to": v}
	var b: Dictionary = _bars[key]
	b.to = v
	b.t = 0.0
	(b.node as Node3D).position = at
	_fill(b)


## Leiste mitführen (Trupp unterwegs); ohne Leiste geschieht nichts.
func place(key: String, at: Vector3) -> void:
	if _bars.has(key):
		(_bars[key].node as Node3D).position = at


func has_bar(key: String) -> bool:
	return _bars.has(key)


## Kämpft das gerade noch (Leiste vor Kurzem erneuert)?
func fresh(key: String) -> bool:
	return _bars.has(key) and float(_bars[key].t) < BAR_T


func drop(key: String) -> void:
	if _bars.has(key):
		(_bars[key].node as Node3D).queue_free()
		_bars.erase(key)
	_shake.erase(key)


func _quad(sz: Vector2, col: Color, order: int) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = sz
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = true
	mat.render_priority = 20 + order
	mat.albedo_color = col
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _fill(b: Dictionary) -> void:
	var q := (b.fill as MeshInstance3D).mesh as QuadMesh
	var w := maxf(0.02, float(b.w) * float(b.v))
	q.size = Vector2(w, BAR_H)
	q.center_offset = Vector3((w - float(b.w)) * 0.5, 0, 0)
	((b.fill as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = \
		UITheme.LACQUER_LINE.lerp(UITheme.GOLD_LIGHT, clampf((float(b.v) - 0.15) / 0.45, 0.0, 1.0))


func tick(delta: float) -> void:
	for key in _shake.keys():
		_shake[key] = float(_shake[key]) + delta / SHAKE_T
		if float(_shake[key]) >= 1.0:
			_shake.erase(key)
	for k in range(_flash.size() - 1, -1, -1):
		var f: Dictionary = _flash[k]
		f.t = float(f.t) + delta / FLASH_T
		if not is_instance_valid(f.body) or float(f.t) >= 1.0:
			if is_instance_valid(f.body) and (f.body as MeshInstance3D).material_overlay == f.mat:
				(f.body as MeshInstance3D).material_overlay = null
			_flash.remove_at(k)
			continue
		(f.mat as StandardMaterial3D).albedo_color.a = FLASH_A * (1.0 - float(f.t))
	for key in _bars.keys():
		var b: Dictionary = _bars[key]
		b.t = float(b.t) + delta
		if float(b.t) >= BAR_T + BAR_FADE:
			(b.node as Node3D).queue_free()
			_bars.erase(key)
			continue
		if absf(float(b.v) - float(b.to)) > 0.001:
			b.v = lerpf(float(b.v), float(b.to), 1.0 - exp(-10.0 * delta))
			_fill(b)
		var a := clampf((BAR_T + BAR_FADE - float(b.t)) / BAR_FADE, 0.0, 1.0)
		((b.node as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.82 * a
		((b.fill as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = a
