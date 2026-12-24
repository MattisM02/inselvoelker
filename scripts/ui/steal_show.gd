extends CanvasLayer
## Bühne des Klau-Minispiels (K-05): eine eigene Ebene über Brett und HUD. Beim Öffnen blendet der ganze Bildschirm
## weich in einen Blur, davor stehen frei (ohne Tafel) die Gegner, die verdeckt aufgefächerten Karten und die Tasten.
## Ablauf: Karten gleiten gestaffelt in den Fächer → A zieht die angehobene Karte heraus (nach oben, größer), die
## übrigen gleiten zurück → picked(index) → die Spiellogik zieht (Zufall wie bisher) → reveal(r) dreht die Karte um
## (Flip über die Y-Achse) und zeigt den Rohstoff → sie fliegt zur eigenen Hand, der Blur blendet weich aus.
## Die Ebene hängt an der Wurzel des Baums: Sie spielt zu Ende, auch wenn das HUD das Fenster schon abgeräumt hat,
## und gibt sich danach selbst frei. Online (Gast) kommt reveal erst mit der Antwort des Hosts; bis dahin bleibt
## die Karte verdeckt.

signal picked(index: int)
signal victim_changed(id: int)

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const Res = preload("res://scripts/core/res.gd")

const STAGE := Vector2(640, 330)
const CARD := Vector2(96, 134)
## Gezogene Karte: Mitte über dem Fächer, etwas größer.
const PULL_AT := Vector2(320, 112)
const PULL_SCALE := 1.45
## Kleinster Maßstab des Fächers (Karte dann 48×67: für den Finger noch groß genug).
const MIN_SCALE := 0.5
const BLUR_IN := 0.3
const BLUR_OUT := 0.4
const DEAL_SECONDS := 0.42
const DEAL_STAGGER := 0.045
const PULL_SECONDS := 0.45
const FLIP_SECONDS := 0.42
const HOLD_SECONDS := 0.5
const FLY_SECONDS := 0.5
## Ohne Antwort (Netz) fliegt die Karte nach so langer Zeit verdeckt weiter.
const WAIT_LIMIT := 3.0
const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	float lod = amount * 3.4;
	vec2 o = SCREEN_PIXEL_SIZE * amount * 7.0;
	vec3 c = textureLod(screen_tex, uv, lod).rgb * 0.2;
	c += textureLod(screen_tex, uv + vec2(o.x, o.y), lod).rgb * 0.1;
	c += textureLod(screen_tex, uv + vec2(-o.x, o.y), lod).rgb * 0.1;
	c += textureLod(screen_tex, uv + vec2(o.x, -o.y), lod).rgb * 0.1;
	c += textureLod(screen_tex, uv + vec2(-o.x, -o.y), lod).rgb * 0.1;
	c += textureLod(screen_tex, uv + vec2(o.x * 1.6, 0.0), lod).rgb * 0.1;
	c += textureLod(screen_tex, uv - vec2(o.x * 1.6, 0.0), lod).rgb * 0.1;
	c += textureLod(screen_tex, uv + vec2(0.0, o.y * 1.6), lod).rgb * 0.1;
	c += textureLod(screen_tex, uv - vec2(0.0, o.y * 1.6), lod).rgb * 0.1;
	// Gedämpft und leicht warm, zum Rand hin etwas dunkler: Karten und Schrift stehen klar davor.
	float edge = smoothstep(0.25, 0.95, distance(uv, vec2(0.5)));
	vec3 calm = c * (1.0 - 0.26 * amount - 0.18 * amount * edge) + vec3(0.025, 0.015, 0.0) * amount;
	COLOR = vec4(calm, 1.0);
}
"""

var kind := "generic"
var back_allowed := false
## Bewegung reduzieren: kein Staffeln und kein Flug, kurze Überblendungen statt Bewegung.
var reduced := false
## Gegner: [{id, people, color, name, cards}]; mehrere: Hoch/Runter (oder Klick aufs Medaillon) wechselt.
var _victims: Array = []
var _vi := 0
var _n := 0
var _color := UITheme.BRASS
var _index := 0
## open → pull → wait → flip → hold → fly → gone
var _phase := "open"
var _t := 0.0
var _deal_t := 0.0
var _blur := 0.0
var _blur_shader: ShaderMaterial
## Einmal übersetzter Weichzeichner für alle Klau-Szenen (neu übersetzt kostete jeder Klau rund 5 ms).
static var _shader: Shader


static func blur_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	return _shader


## Weichzeichner einmal unsichtbar zeichnen lassen (Partiebeginn), damit der erste Klau nicht ruckelt.
static func warm(parent: Node) -> void:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(2, 2)
	r.modulate.a = 0.01
	var m := ShaderMaterial.new()
	m.shader = blur_shader()
	r.material = m
	parent.add_child(r)
	for i in 3:
		if not is_instance_valid(r) or not r.is_inside_tree():
			return
		await r.get_tree().process_frame
	if is_instance_valid(r):
		r.queue_free()
## Je Karte die aktuelle Lage {pos, ang} (Mitte der Karte, im Fächer).
var _cards: Array = []
var _from_pos := Vector2.ZERO
var _from_ang := 0.0
var _res := -1
var _target_fn := Callable()
var _fly_from := Vector2.ZERO
var _hover_victim := -1
## Maßstab von Fächer und Karten: 1 auf großem Bild, kleiner, wenn die Fläche (Handy quer, Finger-Anhebung) nicht reicht.
var _k := 1.0

var _fade: ColorRect
var _ui: Control
var _box: VBoxContainer
var _head: HBoxContainer
var _medals: Array = []
var _who: Label
var _stage: Control
var _keys: HBoxContainer
var _caption: Label
var _foot: Control


func _init() -> void:
	layer = 9
	_fade = ColorRect.new()
	_fade.name = &"Weichzeichner"
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blur_shader = ShaderMaterial.new()
	_blur_shader.shader = blur_shader()
	_fade.material = _blur_shader
	add_child(_fade)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_ui = center
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 4)
	center.add_child(_box)
	_head = HBoxContainer.new()
	_head.alignment = BoxContainer.ALIGNMENT_CENTER
	_head.add_theme_constant_override("separation", 12)
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := UITheme.fixed_slot(_head, 56)
	_box.add_child(top)
	# Ergebnis („Gezogen: Holz“) erscheint an der Stelle des Gegnernamens, über der umgedrehten Karte.
	_caption = UITheme.label("", "subhead", UITheme.GOLD)
	_caption.add_theme_font_override("font", UITheme.font_title())
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_caption.modulate.a = 0.0
	_soft_shadow(_caption)
	top.add_child(_caption)
	_stage = Control.new()
	_stage.name = &"Faecher"
	_stage.custom_minimum_size = STAGE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage.draw.connect(_draw_stage)
	_box.add_child(_stage)
	_foot = Control.new()
	var foot := _foot
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.custom_minimum_size = Vector2(STAGE.x, 34)
	_box.add_child(foot)
	_keys = HBoxContainer.new()
	_keys.name = "Tasten"
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_keys.add_theme_constant_override("separation", 6)
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot.add_child(_keys)
	_apply_blur()
	_fit()


## Maßstab des Fächers für eine sichtbare Fläche (Canvas-Punkte): ganz, wenn sie reicht, sonst bis MIN_SCALE kleiner.
static func scale_for(vp: Vector2) -> float:
	return clampf(minf((vp.y - 116.0) / STAGE.y, (vp.x - 24.0) / STAGE.x), MIN_SCALE, 1.0)


## Fächer an die Bildfläche anpassen (Kopf 56 + Fuß 34 + Abstände ≈ 116 Punkte gehören dazu).
func _fit() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var vp := Vector2(1280, 720)
	if tree != null and tree.root != null:
		vp = tree.root.get_visible_rect().size
	var k := scale_for(vp)
	if is_equal_approx(k, _k) and _stage.custom_minimum_size != STAGE:
		return
	_k = k
	_stage.custom_minimum_size = STAGE * _k
	_foot.custom_minimum_size = Vector2(STAGE.x * _k, 34)
	_stage.queue_redraw()


## Ein Gegner (Volk, Farbe, Name, Kartenzahl).
func setup(people: String, col: Color, who: String, cards: int) -> void:
	setup_victims([{"id": 0, "people": people, "color": col, "name": who, "cards": cards}])


## Mehrere Gegner zur Wahl (start: Index des zuerst gewählten).
func setup_victims(list: Array, start := 0) -> void:
	_victims = list.duplicate()
	for c in _head.get_children():
		_head.remove_child(c)
		c.free()
	_medals.clear()
	var many := _victims.size() > 1
	for v in _victims:
		var m := Medallion.make(str(v.people), v.color, 46 if many else 44)
		_head.add_child(m)
		_medals.append(m)
	_who = UITheme.label("", "subhead", UITheme.GOLD)
	_who.add_theme_font_override("font", UITheme.font_title())
	_soft_shadow(_who)
	_head.add_child(_who)
	var base := "Links/Rechts: Karte wählen · A: ziehen"
	if many:
		base = "Links/Rechts: Karte wählen · Hoch/Runter: Gegner · A: ziehen"
	if back_allowed:
		base += " · B: zurück"
	KeyHints.fill(_keys, kind, base)
	for c in _keys.get_children():
		if c is Label:
			_soft_shadow(c)
	_choose_victim(clampi(start, 0, _victims.size() - 1), false)


func victim() -> int:
	return int(_victims[_vi].id) if not _victims.is_empty() else -1


func index() -> int:
	return _index


func count() -> int:
	return _n


## Gezogen (oder schon unterwegs): keine Eingaben mehr.
func busy() -> bool:
	return _phase != "open"


func finished() -> bool:
	return _phase == "gone"


## Wartet die gezogene Karte auf ihren Rohstoff (oder dreht sie sich gerade um)?
func revealing() -> bool:
	return _phase == "wait" or _phase == "flip"


func handle(cmd: StringName) -> void:
	if busy():
		return
	match cmd:
		&"left":
			_select(_index - 1)
		&"right":
			_select(_index + 1)
		&"up":
			if _victims.size() > 1:
				_choose_victim(posmod(_vi - 1, _victims.size()))
			else:
				_select(_index - 1)
		&"down":
			if _victims.size() > 1:
				_choose_victim(posmod(_vi + 1, _victims.size()))
			else:
				_select(_index + 1)
		&"victim":
			if _hover_victim >= 0:
				_choose_victim(_hover_victim)
		&"accept":
			_take()


## Maus: Medaillon → Gegner wechseln (Klick), Karte unter dem Zeiger hebt sich (Klick zieht sie).
func hover(pos: Vector2) -> StringName:
	if busy():
		return &""
	_hover_victim = -1
	if _victims.size() > 1:
		for i in _medals.size():
			var m: Control = _medals[i]
			if m.get_global_rect().grow(4).has_point(pos):
				_hover_victim = i
				return &"victim" if i != _vi else &""
	var local := (pos - _stage.global_position) / _k
	# Rechts liegt oben: von rechts nach links prüfen.
	for i in range(_n - 1, -1, -1):
		if _card_hit(i, local):
			var router := _router()
			if router != null and bool(router.touch_pointer):
				# Finger: erstes Tippen hebt die Karte, das zweite auf dieselbe Karte zieht sie (wie auf dem Brett).
				if router.claim_board("k" + str(_vi) + "_" + str(i)) and i != _index:
					_select(i)
				return &""
			if i != _index:
				_select(i)
			return &"accept"
	return &""


## Rohstoff der gezogenen Karte (r < 0: unbekannt, sie bleibt verdeckt). target_fn: Bildpunkt, zu dem sie fliegt.
## Gibt zurück, wann sie dort ankommt (Sekunden ab jetzt), -1 wenn gerade keine Karte wartet.
func reveal(r: int, target_fn := Callable()) -> float:
	if _phase != "wait":
		return -1.0
	_res = r
	_target_fn = target_fn
	_set_phase("flip" if r >= 0 else "hold")
	if r >= 0:
		_sound("card_flip", -3.0)
		_caption.text = tr("Gezogen: %s") % tr(Res.NAMES[r])
	return (_flip_secs() if r >= 0 else 0.0) + _hold_secs() + _fly_secs()


func _flip_secs() -> float:
	return 0.24 if reduced else FLIP_SECONDS


func _hold_secs() -> float:
	return HOLD_SECONDS if _res >= 0 else 0.15


func _fly_secs() -> float:
	return 0.3 if reduced else FLY_SECONDS


func _choose_victim(i: int, glide := true) -> void:
	if _victims.is_empty():
		return
	var changed := i != _vi
	_vi = i
	var v: Dictionary = _victims[i]
	_n = maxi(int(v.cards), 1)
	_color = v.color
	_index = _n / 2
	_who.text = str(v.name)
	for k in _medals.size():
		_medals[k].set("glow", k == i and _medals.size() > 1)
		_medals[k].set("dim", k != i)
		_medals[k].queue_redraw()
	# Neu austeilen: die Karten gleiten gestaffelt von unten in den Fächer.
	_cards.clear()
	for k in _n:
		_cards.append({"pos": _deal_start(k), "ang": 0.0})
	_deal_t = 0.0 if glide or not reduced else DEAL_SECONDS
	if changed:
		_sound("ui_move", -6.0)
		victim_changed.emit(victim())
	_stage.queue_redraw()


func _select(i: int) -> void:
	i = clampi(i, 0, _n - 1)
	if i == _index:
		return
	_index = i
	_sound("ui_move", -6.0)
	_stage.queue_redraw()


func _take() -> void:
	if _n <= 0:
		return
	_from_pos = _cards[_index].pos
	_from_ang = _cards[_index].ang
	_set_phase("pull")


func _set_phase(p: String) -> void:
	_phase = p
	_t = 0.0
	if p == "fly":
		_fly_from = _stage.global_position + PULL_AT * _k


func _process(delta: float) -> void:
	_fit()
	_t += delta
	_deal_t += delta
	# Blur weich ein (geöffnet) und weich aus (beim Flug).
	var want := 0.0 if _phase == "fly" or _phase == "gone" else 1.0
	var speed := 1.0 / (BLUR_OUT if want < _blur else BLUR_IN)
	if reduced:
		speed *= 1.3
	_blur = move_toward(_blur, want, delta * speed)
	_apply_blur()
	var ui_a := 1.0
	match _phase:
		"open":
			_glide(delta)
		"pull":
			_glide(delta)
			if _t >= (0.18 if reduced else PULL_SECONDS):
				_set_phase("wait")
				picked.emit(_index)
		"wait":
			if _t >= WAIT_LIMIT:
				reveal(-1, _target_fn)
		"hold":
			ui_a = 1.0 - smoothstep(0.0, _hold_secs(), _t) * 0.6
			if _t >= _hold_secs():
				_set_phase("fly")
		"flip":
			if _t >= _flip_secs():
				_set_phase("hold")
		"fly":
			ui_a = 0.4 * (1.0 - smoothstep(0.0, 0.25, _t))
			if _t >= _fly_secs() and _blur <= 0.0:
				_set_phase("gone")
				queue_free()
	var cap := _caption_alpha()
	_caption.modulate.a = cap
	_head.modulate.a = ui_a * (1.0 - cap)
	_keys.modulate.a = ui_a * (1.0 - _step(_phase != "open", 0.2))
	_stage.queue_redraw()


## Sanfter 0→1-Verlauf seit Beginn der Phase, sobald on.
func _step(on: bool, secs: float) -> float:
	return smoothstep(0.0, secs, _t) if on else 0.0


func _caption_alpha() -> float:
	match _phase:
		"flip":
			return smoothstep(_flip_secs() * 0.5, _flip_secs(), _t)
		"hold":
			return 1.0 if _res >= 0 else 0.0
		"fly":
			return (1.0 - smoothstep(0.0, 0.2, _t)) if _res >= 0 else 0.0
	return 0.0


func _apply_blur() -> void:
	var a := smoothstep(0.0, 1.0, _blur)
	_blur_shader.set_shader_parameter(&"amount", a)
	_fade.visible = a > 0.001
	_ui.modulate.a = clampf(_blur * 1.6, 0.0, 1.0) if _phase == "open" else 1.0


## Karten weich in ihre Lage: beim Austeilen gestaffelt mit Auslauf, danach gedämpft (Anheben beim Wählen).
func _glide(delta: float) -> void:
	var k := 1.0 - exp(-delta * 16.0)
	for i in _n:
		var target: Array = _pose(i)
		var appear := clampf((_deal_t - i * (0.0 if reduced else DEAL_STAGGER)) / (0.15 if reduced else DEAL_SECONDS), 0.0, 1.0)
		var c: Dictionary = _cards[i]
		if appear < 1.0 and not reduced:
			var e := 1.0 - pow(1.0 - appear, 3.0)
			var start := _deal_start(i)
			c.pos = start.lerp(target[0], e)
			c.ang = lerpf(0.0, target[1], e)
		else:
			c.pos = (c.pos as Vector2).lerp(target[0], k)
			c.ang = lerpf(c.ang, target[1], k)
		c["appear"] = appear


func _deal_start(i: int) -> Vector2:
	return Vector2(STAGE.x * 0.5 + (i - (_n - 1) * 0.5) * 6.0, STAGE.y + CARD.y * 0.9)


## Abstand der Karten: breit bei wenigen, enger bei vielen.
func _spacing() -> float:
	return minf(CARD.x * 0.62, (STAGE.x - CARD.x - 60.0) / maxf(_n - 1, 1))


## Lage der Karte i im Fächer: [Mitte, Drehung]. Flacher Bogen, gedreht um die Unterkante.
func _pose(i: int) -> Array:
	var mid := (_n - 1) * 0.5
	var off := i - mid
	var spread := clampf(0.5 / maxf(mid, 1.0), 0.04, 0.12)
	var ang := off * spread
	var bottom := Vector2(STAGE.x * 0.5 + off * _spacing(), STAGE.y - 18.0 + off * off * 2.2 * minf(1.0, 6.0 / maxf(_n, 1)))
	if i == _index and _phase == "open":
		bottom.y -= 26.0
	if _phase != "open" and i != _index:
		bottom.y += 40.0
	return [bottom + Vector2(0, -CARD.y * 0.5).rotated(ang), ang]


func _card_hit(i: int, local: Vector2) -> bool:
	if i >= _cards.size():
		return false
	var c: Dictionary = _cards[i]
	var p: Vector2 = (local - c.pos).rotated(-float(c.ang))
	return Rect2(-CARD * 0.5, CARD).grow(4).has_point(p)


func _draw_stage() -> void:
	var others_a := 1.0
	if _phase != "open":
		others_a = 1.0 - 0.45 * smoothstep(0.0, 0.3, _t if _phase == "pull" else 1.0)
		if _phase == "hold" or _phase == "fly":
			others_a *= 1.0 - smoothstep(0.0, 0.3, _t if _phase == "hold" else 1.0)
	for i in _n:
		if i == _index and _phase != "open":
			continue
		var c: Dictionary = _cards[i]
		var a := others_a * smoothstep(0.0, 0.35, float(c.get("appear", 1.0)))
		if a <= 0.01:
			continue
		_draw_card(c.pos, c.ang, Vector2.ONE, a, -1, i == _index and _phase == "open")
	if _phase != "open" and _index < _cards.size():
		_draw_taken()


## Die gezogene Karte je nach Phase: herausgleiten, warten, umdrehen, zeigen, zur Hand fliegen.
func _draw_taken() -> void:
	var pos := PULL_AT
	var ang := 0.0
	var sc := Vector2.ONE * PULL_SCALE
	var face := -1
	var alpha := 1.0
	var shade := 0.0
	match _phase:
		"pull":
			var e := _ease(clampf(_t / (0.18 if reduced else PULL_SECONDS), 0.0, 1.0))
			pos = _from_pos.lerp(PULL_AT, e) + Vector2(0, -18.0 * sin(e * PI))
			ang = lerpf(_from_ang, 0.0, e)
			sc = Vector2.ONE * lerpf(1.0, PULL_SCALE, e)
		"wait":
			if not reduced:
				pos.y += -3.0 * sin(_t * 3.2)
		"flip":
			var k := clampf(_t / _flip_secs(), 0.0, 1.0)
			if reduced:
				# Ohne Drehung: Rückseite blendet in die Vorderseite über.
				_draw_card(pos, 0.0, sc, 1.0, -1, false)
				_draw_card(pos, 0.0, sc, smoothstep(0.0, 1.0, k), _res, false)
				return
			var e := _ease(k)
			var cosv := cos(e * PI)
			sc = Vector2(PULL_SCALE * maxf(absf(cosv), 0.02), PULL_SCALE * (1.0 + 0.07 * sin(e * PI)))
			pos.y -= 14.0 * sin(e * PI)
			face = _res if e >= 0.5 else -1
			shade = 0.35 * (1.0 - absf(cosv))
		"hold":
			face = _res
			if not reduced:
				sc *= 1.0 + 0.03 * sin(clampf(_t / _hold_secs(), 0.0, 1.0) * PI)
		"fly":
			face = _res
			var k := clampf(_t / _fly_secs(), 0.0, 1.0)
			if reduced or not _target_fn.is_valid():
				alpha = 1.0 - smoothstep(0.0, 1.0, k)
			else:
				var to: Vector2 = _target_fn.call()
				if not to.is_finite():
					to = _fly_from
				var e := _ease(k)
				var lift := clampf(_fly_from.distance_to(to) * 0.2, 30.0, 140.0)
				var ctrl := _fly_from + Vector2((to.x - _fly_from.x) * 0.3, -lift)
				var g := _fly_from.lerp(ctrl, e).lerp(ctrl.lerp(to, e), e)
				pos = (g - _stage.global_position) / _k
				sc = Vector2.ONE * lerpf(PULL_SCALE, 0.42, e)
				ang = sin(e * PI) * 0.18 * (1.0 if to.x >= _fly_from.x else -1.0)
				alpha = 1.0 - smoothstep(0.82, 1.0, k)
		"gone":
			return
	_draw_card(pos, ang, sc, alpha, face, false, shade)


static func _ease(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


## Karte mit Mitte pos: face < 0 Rückseite (Rand in Gegnerfarbe), sonst die Rohstoffkarte. shade: Dunkel beim Kippen.
func _draw_card(pos: Vector2, ang: float, sc: Vector2, alpha: float, face: int, lifted: bool, shade := 0.0) -> void:
	_stage.draw_set_transform(pos * _k, ang, sc * _k)
	var r := Rect2(-CARD * 0.5, CARD)
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0, 0, 0, (0.4 if lifted else 0.3) * alpha)
	shadow.set_corner_radius_all(UITheme.R_L)
	shadow.shadow_color = Color(0, 0, 0, 0.22 * alpha)
	shadow.shadow_size = 8
	_stage.draw_style_box(shadow, Rect2(r.position + Vector2(3, 6 if lifted else 4), r.size))
	var tex: Texture2D = GameCard.texture("back") if face < 0 else null
	if face >= 0 and face < Res.COUNT:
		# Kartentisch: offene Rohstoffkarte als Pergamentkarte mit Münze.
		GameCard.draw_res_card(_stage, r, face, false, false, alpha)
	elif tex != null:
		_stage.draw_texture_rect(tex, r, false, Color(1, 1, 1, alpha))
		if face < 0:
			var frame := StyleBoxFlat.new()
			frame.draw_center = false
			frame.border_color = Color(_color, 0.95 * alpha)
			frame.set_border_width_all(4)
			frame.set_corner_radius_all(UITheme.R_S)
			frame.anti_aliasing = true
			_stage.draw_style_box(frame, r)
	else:
		var b := StyleBoxFlat.new()
		b.bg_color = Color((Res.COLORS[face] if face >= 0 else UITheme.WOOD.lerp(_color, 0.28)), alpha)
		b.border_color = Color(UITheme.BRASS, alpha)
		b.set_border_width_all(3)
		b.set_corner_radius_all(UITheme.R_S)
		_stage.draw_style_box(b, r)
	if shade > 0.0:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.1, 0.06, 0.03, shade * alpha)
		s.set_corner_radius_all(UITheme.R_S)
		_stage.draw_style_box(s, r)
	if lifted:
		var sel := StyleBoxFlat.new()
		sel.draw_center = false
		sel.border_color = Color(UITheme.GOLD, alpha)
		sel.set_border_width_all(3)
		sel.set_corner_radius_all(UITheme.R_M)
		sel.expand_margin_left = 3
		sel.expand_margin_right = 3
		sel.expand_margin_top = 3
		sel.expand_margin_bottom = 3
		sel.anti_aliasing = true
		_stage.draw_style_box(sel, r)
	_stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Weicher Schatten statt Tafel: Schrift bleibt auf dem Blur lesbar.
static func _soft_shadow(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0.06, 0.03, 0.01, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 8)


static func _router() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(^"InputRouter") if tree != null else null


## Ton über den Audio-Autoload (zur Laufzeit gesucht: Tests laden dieses Skript ohne Autoloads).
static func _sound(id: String, db: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: Node = tree.root.get_node_or_null(^"Audio") if tree != null else null
	if audio != null:
		audio.play(id, db)
