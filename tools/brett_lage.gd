extends SceneTree
## Misst die Lage des Bretts in der Gesamtansicht (klassisch je Brettgröße und Archipel, je Seed): Abstand der
## Brettmitte zur Mitte des freien Bereichs (waagrecht/senkrecht, Pixel bei 720 Zeilen) und Anteil am freien
## Bereich. 1920x1080 hat denselben sichtbaren Bereich wie 1280x720. Ohne Fenster:
## Godot --headless --audio-driver Dummy -s res://tools/brett_lage.gd

const BoardView = preload("res://scripts/view/board_view.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const Game = preload("res://scripts/core/game.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AViewModel = preload("res://scripts/archipel/a_view_model.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")

const VIEW := Vector2(1280, 720)


func _init() -> void:
	for preset in ["standard", "gross", "riesig", "archipel"]:
		var line := ""
		var worst := 0.0
		var minfill := 9.0
		for sd in range(1, 21):
			var r := measure(preset, sd)
			line += " %d:%+.0f/%+.0f/%.2f" % [sd, r.dx, r.dy, r.fill]
			worst = maxf(worst, absf(r.dx))
			minfill = minf(minfill, r.fill)
		print("%s: waagrecht höchstens %.0f px, Anteil mindestens %.2f |%s" % [preset, worst, minfill, line])
	quit()


## Lage des Bretts preset (oder „archipel“) mit Seed sd: {dx, dy, fill, free, bounds}.
static func measure(preset: String, sd: int) -> Dictionary:
	var board
	var m: Array = Hud.BOARD_MARGINS
	var block_list: Array = Hud.BOARD_BLOCKS
	if preset == "archipel":
		var ag = AGame.new()
		ag.setup(ag.load_config(), ["handelsliga", "bergvolk", "waldlaeufer"], sd)
		var avm = AViewModel.new()
		avm.setup(ag)
		board = avm.board
		m = [AHud.LEFT_UI, 56, 12, 150]
		block_list = [AHud.ABaseHud.BLOCK]
	else:
		var g = Game.new()
		g.setup(Game.load_config("res://data/balance.json", preset), ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"], sd)
		board = g.board
	var free := Rect2(m[0], m[1], VIEW.x - m[0] - m[2], VIEW.y - m[1] - m[3])
	var bv = BoardView.new()
	bv._board = board
	var shape: Dictionary = bv.fit_shape(false)
	var res: Dictionary = BoardView.fit_spread(shape, BoardView.CAMERA_DIR, BoardView.CAMERA_FOV, VIEW, free, BoardView.block_rects(block_list, VIEW))
	var fit: Dictionary = res.fit
	var b: Rect2 = BoardView.projected_bounds(shape.points, fit.position, fit.target, BoardView.CAMERA_FOV, VIEW)
	bv.free()
	return {"dx": b.get_center().x - free.get_center().x, "dy": b.get_center().y - free.get_center().y,
		"fill": maxf(b.size.x / free.size.x, b.size.y / free.size.y), "free": free, "bounds": b}
