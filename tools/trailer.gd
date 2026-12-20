extends Node
## Aufnahmen für den Trailer: jede Einstellung ist eine Szene aus einer echten Partie (Computer spielen sie mit festem
## Startwert nach), gefilmt mit eigener Kamerafahrt. Schnitt, Musik und Ton macht tools/trailer.py; dort steht der Aufruf.
##   --shot=<name>    Einstellung aus SHOTS
##   --probe=<ordner> Bilder einzeln speichern, alle --every=20 Bilder (trailer.py nimmt jedes)

const Game = preload("res://scripts/core/game.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const GameScreen = preload("res://scripts/game/game_screen.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const AScreen = preload("res://scripts/archipel/a_screen.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Settings = preload("res://scripts/core/settings.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")

const PEOPLES := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const FPS := 60
## Ein Schlag der Musik (1_aufbruch, 84 BPM) in Sekunden; auch in tools/trailer.py.
const BEAT := 60.0 / 84.0
## So lange läuft die Szene vor der Aufnahme (Shader, Kamera und Meer eingeschwungen).
const PREROLL := 3.0
## Nachlauf, damit der Schnitt nie ins Leere greift.
const TAIL := 0.15
## Diese Insel steht auch im Hauptmenü.
const ISLAND := 20261216
const SEA := 7
## Dorthin zieht der Sturm in der Einstellung „sturm“.
const STORM_HEX := 1

## Name -> [Schläge, Spiel (k = klassisch, a = Archipel), Startwert, Schritte der Computer vorab, Oberfläche zeigen]
const SHOTS := {
	"meer": [8, "k", ISLAND, 349, false],
	"wurf": [4, "k", ISLAND, 221, false],
	"ertrag": [4, "k", ISLAND, 221, true],
	"siedlung": [2, "k", ISLAND, 144, false],
	"stadt": [2, "k", ISLAND, 165, false],
	"wachsen": [4, "k", ISLAND, 16, false],
	"volk0": [2, "k", ISLAND, 349, false],
	"volk1": [2, "k", ISLAND, 349, false],
	"volk2": [2, "k", ISLAND, 349, false],
	"volk3": [2, "k", ISLAND, 349, false],
	"sturm": [4, "k", ISLAND, 264, false],
	"handel": [4, "k", ISLAND, 215, true],
	"archipel": [4, "a", SEA, 286, false],
	"schiffe": [4, "a", SEA, 286, false],
	"bauten": [4, "a", SEA, 0, false],
	"monument": [3, "a", SEA, 286, false],
	"ende": [7.3, "k", ISLAND, 349, false],
}

var _name := ""
var _probe := ""
var _every := 20
var _screen
var _view
var _game
var _bot
## Kamera als Funktion der Zeit (Sekunden ab Aufnahmebeginn) -> [Ort, Blickziel]; leer = Kamera des Spiels.
var _cam := Callable()
## [[Sekunde, Aktion], …], der Reihe nach.
var _plan: Array = []
var _t := -PREROLL
var _length := 0.0
var _over: CanvasLayer
var _frame := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_name = a.get_slice("=", 1)
		elif a.begins_with("--probe="):
			_probe = a.get_slice("=", 1)
		elif a.begins_with("--every="):
			_every = int(a.get_slice("=", 1))
	if not SHOTS.has(_name) or DisplayServer.get_name() == "headless":
		push_error("trailer: --shot=<%s> und ein Fenster nötig" % "|".join(SHOTS.keys()))
		get_tree().quit(1)
		return
	var w := get_window()
	w.borderless = true
	w.size = Vector2i(1920, 1080)
	w.position = DisplayServer.screen_get_position(w.current_screen)
	var s: Dictionary = Settings.defaults()
	w.msaa_3d = Viewport.MSAA_8X
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	Settings.apply_audio(s)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(Settings.BUS_MUSIC), true)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	process_priority = -100  # vor Brett und Schiffen: Kamera und Aktionen gelten schon im selben Bild
	var shot: Array = SHOTS[_name]
	_length = shot[0] * BEAT
	_over = CanvasLayer.new()
	_over.layer = 50
	add_child(_over)
	if shot[1] == "k":
		_classic(shot[2], shot[3])
	else:
		_archipel(shot[2], shot[3])
	if not shot[4]:
		_hide_ui()
	call("_shot_" + _name.rstrip("0123456789"))


## Partie mit festem Startwert bis zum Schritt nachspielen und im echten Spielbildschirm öffnen.
func _classic(sd: int, steps: int) -> void:
	_bot = Bot.new(sd, Bot.load_weights())
	var g := Game.new()
	g.setup(Game.load_config("res://data/balance.json"), PEOPLES, sd)
	for i in steps:
		_bot.step(g)
	var seats := PEOPLES.map(func(p): return {"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	if _name == "handel":
		seats[3].merge({"device": InputRouter.KEYBOARD, "bot": false}, true)  # das Angebot geht an einen Menschen
	_screen = GameScreen.new()
	_screen.bot_delay = 100000.0  # die Züge macht das Drehbuch
	get_tree().node_added.connect(_no_easter_egg)
	add_child(_screen)
	_screen.start_loaded(seats, {"state": SaveGame.to_dict(g), "options": {"board": "", "open_res": true, "intro": false}, "extra": {}}, 0)
	_game = _screen.game
	_view = _screen.view
	for p in _game.players:
		p.player_name = ""  # nur der Volksname auf den Tafeln
	_screen._refresh()
	for part in [_screen.hud._log_panel, _screen.hud._hint_row]:
		part.modulate.a = 0.0  # leeres Protokoll und Tastenhinweise


func _archipel(sd: int, steps: int) -> void:
	_bot = ABot.new(sd)
	var g := AGame.new()
	g.setup(AGame.load_config(), PEOPLES, sd, [])
	for i in steps:
		if g.phase == AGame.Phase.ROLL:
			g.roll()
		else:
			_bot.step(g)
	var seats := PEOPLES.map(func(p): return {"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	_screen = AScreen.new()
	_screen.bot_delay = 100000.0
	get_tree().node_added.connect(_no_easter_egg)
	add_child(_screen)
	_screen.start_loaded({"state": g.to_dict(), "seats": seats, "options": {}, "bot_seed": sd}, -10)
	_game = _screen.game
	_view = _screen.view


## Das Osterei (Bauwagen) bleibt eine Überraschung: beim Aufbau des Bretts gilt „kein Feld“.
func _no_easter_egg(n: Node) -> void:
	if n.name == "Static" and "_egg_hex" in n.get_parent():
		n.get_parent()._egg_hex = -1


func _hide_ui() -> void:
	for c in _screen.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	_view._dice.visible = false
	_view.set_piece_symbols(false)
	_view.set_targets("", [], Color.WHITE)


## Reine Kulisse wie im Hauptmenü: ohne Zahlenchips, Hafenschilder, Volkssymbole und Sturm.
func _scenery() -> void:
	_game.storm_hex = -1
	_view.piece_added.disconnect(_screen.fx._on_piece_added)  # der Neuaufbau ist kein Bauen: kein Staub
	_view.scenery = true
	_view.piece_symbols = false
	_view.build(_game)
	_wide_sea()


## Für flache Blicke bis zum Horizont: dasselbe Meer noch einmal rundherum.
func _wide_sea() -> void:
	var sea: MeshInstance3D = _view._static.get_node("Sea")
	var step: float = sea.mesh.custom_aabb.size.x - 0.8
	for x in range(-2, 3):
		for z in range(-2, 3):
			if x != 0 or z != 0:
				var far := sea.duplicate() as MeshInstance3D
				far.position += Vector3(x, 0, z) * step - Vector3(0, 0.02, 0)
				_view._static.add_child(far)


func _process(delta: float) -> void:
	_t += delta
	_frame += 1
	while not _plan.is_empty() and _t >= _plan[0][0]:
		_plan.pop_front()[1].call()
	if _cam.is_valid():
		var c: Array = _cam.call(clampf(_t, -PREROLL, _length + TAIL))
		_view.cam_override = {"position": c[0], "target": c[1]}
	if _t >= 0.0 and _t - delta < 0.0:
		print("TRAILER_START %d" % _frame)
	if _probe != "" and _t >= 0.0 and _t < _length + TAIL and int(round(_t * FPS)) % _every == 0:
		_still(int(round(_t * FPS)))
	if _t > _length + TAIL:
		get_tree().quit()


func _still(n: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%04d.png" % [_probe, _name, n])


# --- Kamera -----------------------------------------------------------------------

## Fahrt um at: Winkel in Grad (dreh 0 = Blick von Süden), Abstand in Feldkanten; a und b sind [dreh, neigung, abstand].
func _orbit(at: Vector3, a: Array, b: Array, shift := Vector3.ZERO) -> void:
	_cam = func(t: float) -> Array:
		var k := t / _length
		var yaw := deg_to_rad(lerpf(a[0], b[0], k))
		var tilt := deg_to_rad(lerpf(a[1], b[1], k))
		var to := at + shift * k
		return [to + Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt)) * lerpf(a[2], b[2], k), to]


## Ruhige Fahrt ab der Spielkamera (für Bilder mit Anzeige): um diesen Anteil näher heran.
func _push(part: float) -> void:
	_at(0.0, func():
		var at: Vector3 = _view._cam_pos
		var to: Vector3 = _view._cam_target
		_cam = func(t: float) -> Array: return [at.lerp(to, part * maxf(t, 0.0) / _length), to])


func _at(beat: float, fn: Callable) -> void:
	_plan.append([beat * BEAT, fn])
	_plan.sort_custom(func(a, b): return a[0] < b[0])


func _step() -> void:
	_bot.step(_game)
	_screen._refresh()


# --- Texttafeln -------------------------------------------------------------------

func _card(text: String, px: int, y: float, from: float, to: float, sub := "") -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.offset_top = y * 2.0
	box.modulate.a = 0.0
	if y > 0.0:
		# Weicher dunkler Verlauf am unteren Rand, damit die Schrift auf jedem Bild lesbar ist.
		var shade := TextureRect.new()
		var grad := GradientTexture2D.new()
		grad.gradient = Gradient.new()
		grad.gradient.colors = PackedColorArray([Color(UITheme.WOOD_DARK, 0.0), Color(UITheme.WOOD_DARK, 0.8)])
		grad.fill_to = Vector2(0, 1)
		shade.texture = grad
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.offset_top = 470.0
		shade.show_behind_parent = true
		_over.add_child(shade)
		_over.move_child(shade, 0)
		shade.modulate.a = 0.0
		_fade(shade, from, to)
	box.add_child(UITheme.title_label(text, px))
	if sub != "":
		var l := Label.new()
		l.text = sub
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", UITheme.font_body())
		l.add_theme_font_size_override("font_size", 36)
		l.add_theme_color_override("font_color", UITheme.PARCHMENT)
		l.add_theme_color_override("font_shadow_color", Color(0.08, 0.05, 0.02, 0.7))
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 10)
		box.add_child(l)
	_over.add_child(box)
	_fade(box, from, to)


## Ein- und ausblenden (Schläge); from < 0 = steht schon seit der vorigen Einstellung, to < 0 = bleibt stehen.
func _fade(c: Control, from: float, to: float) -> void:
	if from < 0.0:
		c.modulate.a = 1.0
	else:
		_at(from, func(): create_tween().tween_property(c, "modulate:a", 1.0, 0.4))
	if to > 0.0:
		_at(to, func(): create_tween().tween_property(c, "modulate:a", 0.0, 0.35))


# --- Einstellungen ----------------------------------------------------------------

func _shot_meer() -> void:
	_scenery()
	_cam = func(t: float) -> Array:
		var k := smoothstep(-0.4, 1.15, t / _length)
		var from := Vector3(-9.0, 2.2, 17.0)
		var to := Vector3(-3.0, 5.2, 11.0)
		return [from.lerp(to, k), Vector3(0.5, 0.4, 0.0).lerp(Vector3(0, 0.2, 0.3), k)]
	_card("Inselvölker", 54, -230, 1.5, 6.8)


func _shot_wurf() -> void:
	_view._dice.visible = true
	_cam = func(t: float) -> Array:
		var k := t / _length
		return [Vector3(0, 12.6, 9.6).lerp(Vector3(0, 11.4, 8.9), k), Vector3(0, 0, 0.6)]
	_screen._roll_token += 1  # der Computer wirft nicht von selbst
	_view.dice_landed.disconnect(_screen._on_dice_landed)
	_view.await_dice()
	_at(1.0, func():
		_view.throw_dice(3, 2)
		Audio.play_dice_shake())


## Derselbe Wurf im Spielbild: gelandet beim Schnitt, dann fliegen die Rohstoffe zu den Tafeln.
func _shot_ertrag() -> void:
	_screen._roll_token += 1
	_at(-0.9, func(): _screen._throw())
	_push(0.07)


func _shot_siedlung() -> void:
	_orbit(_view.world_pos("vertex", 10) + Vector3(0, 0.2, 0), [-16, 34, 4.6], [-8, 32, 4.1])
	_at(0.7, _step)


func _shot_stadt() -> void:
	_orbit(_view.world_pos("vertex", 6) + Vector3(0, 0.3, 0), [20, 32, 4.6], [12, 30, 4.1])
	_at(0.7, _step)


## Die ganze Partie im Zeitraffer: jeder Bau in der echten Reihenfolge, ohne das Drumherum.
func _shot_wachsen() -> void:
	_orbit(Vector3(0, 0, 0.3), [-28, 42, 14.5], [12, 38, 12.5])
	_game.set_block_signals(true)
	for i in 54:
		_at(i * 3.7 / 54.0, func():
			var n: int = _game.roads.size() * 100 + _pieces()
			for k in 60:
				if _game.phase == Game.Phase.GAME_OVER or _game.roads.size() * 100 + _pieces() != n:
					break
				_bot.step(_game)
			_game.storm_hex = -1
			_view.sync(_game)
			if i % 4 == 0:
				Audio.play("build_road" if i % 8 == 0 else "build_settlement", -8.0))


func _pieces() -> int:
	var n := 0
	for v in _game.buildings:
		n += 2 if bool(_game.buildings[v].get("city", false)) else 1
	return n


## Je Volk ein Ort: [Ecke, Kamera Anfang, Kamera Ende].
const HOMES := [
	[41, [112, 25, 3.6], [124, 23, 3.2]],
	[16, [-62, 24, 3.6], [-50, 22, 3.2]],
	[45, [42, 24, 3.4], [54, 22, 3.0]],
	[2, [-38, 24, 3.6], [-26, 22, 3.2]],
]


func _shot_volk() -> void:
	_scenery()
	var p := int(_name.right(1))
	_orbit(_view.world_pos("vertex", HOMES[p][0]) + Vector3(0, 0.25, 0), HOMES[p][1], HOMES[p][2])
	var m := Medallion.new()
	m.people_id = PEOPLES[p]
	m.color = _game.players[p].color()
	m.position = Vector2(56, 494)
	m.size = Vector2(170, 170)
	_over.add_child(m)
	_card("Vier Völker, eine Insel", 56, 280, 0.0 if p == 0 else -2.0, 1.45 if p == 3 else -1.0)


func _shot_sturm() -> void:
	_game.set_block_signals(true)
	while _game.phase != Game.Phase.MOVE_STORM:
		_bot.step(_game)
	_game.set_block_signals(false)
	_screen.fx.layer.visible = true
	_screen.fx.storm_cloud._layer.visible = true
	_orbit(_view.world_pos("hex", STORM_HEX) + Vector3(0, 0.4, 0), [14, 36, 7.5], [4, 32, 5.8])
	_at(0.2, func():
		_step()
		# Ohne Tafeln kein Ziel für die gestohlene Karte: keine fliegende Münze im Bild.
		for f in _screen.fx._flyers:
			f.active = false
			f.node.visible = false)


func _shot_handel() -> void:
	_screen.hud._hand_panel.modulate.a = 0.0
	_push(0.07)
	_at(-0.6, func():
		_bot.step(_game)
		_screen._advance())
	_at(2.0, func(): _screen._do(_game.respond_trade(true)))


func _shot_archipel() -> void:
	_wide_sea()
	var mid := Vector3.ZERO
	for p in 4:
		mid += _screen.home_center(p) * 0.25
	_orbit(mid + Vector3(0, 0, 2.5), [-34, 31, 33], [-16, 34, 28])
	_at(-3.5, _step)
	_card("Und ein ganzes Archipel", 56, 280, 0.0, 3.4)


func _shot_schiffe() -> void:
	_orbit(_screen.home_center(2) + Vector3(2.2, 0, 1.2), [-50, 27, 8.5], [-34, 25, 8.0])
	_at(-3.2, _step)


## Eine Heimatinsel im Zeitraffer: Stände derselben Partie, ein Schritt je Viertelschlag.
func _shot_bauten() -> void:
	_orbit(_screen.home_center(1) + Vector3(0, 0.2, 0), [-34, 33, 8.2], [-8, 29, 6.8])
	_screen.extras.fog.position.y = -50.0  # Nebelfetzen am Bildrand
	var sim := AGame.new()
	sim.from_dict(AGame.load_config(), _game.to_dict())
	var last := [0]
	for i in 15:
		_at(0.25 + i * 0.22, func():
			var to := int(276 * pow((i + 1) / 15.0, 2.4))
			for k in to - last[0]:
				if sim.phase == AGame.Phase.ROLL:
					sim.roll()
				else:
					_bot.step(sim)
			last[0] = to
			var d: Dictionary = sim.to_dict()
			_game.from_dict(AGame.load_config(), d)
			_game.storm_hex = -1
			_screen.vm.refresh(_game)
			_view.sync(_screen.vm)
			_screen.extras.sync()
			if i % 3 == 0:
				Audio.play("build_settlement", -8.0))


func _shot_monument() -> void:
	_orbit(_screen.extras.monument_pos(1) + Vector3(0, 0.55, 0), [-26, 20, 4.8], [2, 17, 3.9])
	for k in 3:
		_at(k * 1.0 + 0.02, func():
			_game.players[1].monument = k + 1
			_screen.extras.sync()
			Audio.play("build_settlement" if k < 2 else "vp"))


func _shot_ende() -> void:
	_scenery()
	_cam = func(t: float) -> Array:
		var k := smoothstep(-0.2, 1.3, t / _length)
		return [Vector3(8.0, 6.2, 13.5).lerp(Vector3(9.5, 5.2, 14.8), k), Vector3(0, 2.4, 0).lerp(Vector3(0, 2.8, 0), k)]
	_card("Inselvölker", 100, -175, 0.0, -1.0, "1 bis 4 Spieler, am Sofa oder online")
