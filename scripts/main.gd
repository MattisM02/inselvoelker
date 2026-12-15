extends Node
## Einstieg: Hauptmenü -> Beitritts- und Volksauswahl -> Partie -> zurück zur Auswahl.
## Aus dem Hauptmenü auch Tutorial und Optionen; aus der Partie über das Pausemenü zurück ins Hauptmenü.
## Jeder Bildschirm wird neu erzeugt, damit nie zwei gleichzeitig auf Controller reagieren.

const Lobby = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const GameScreen = preload("res://scripts/game/game_screen.gd")
const Tutorial = preload("res://scripts/game/tutorial.gd")
const Settings = preload("res://scripts/core/settings.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const BoardView = preload("res://scripts/view/board_view.gd")

var _menu_layer: CanvasLayer
var _lobby_layer: CanvasLayer
var _game
var _tutorial
## Fester Spiel-Seed für Tests; -1 = zufällig (normales Spiel).
var game_seed := -1
## Speicherort der Optionen; leer = nicht laden/speichern (Tests).
var settings_path := Settings.PATH
var settings: Dictionary = Settings.defaults()


func _ready() -> void:
	if settings_path != "":
		settings = Settings.load_settings(settings_path)
	Settings.apply_audio(settings)
	# Figurenmodelle schon im Hauptmenü im Hintergrund laden, damit der Spielstart nicht darauf wartet.
	BoardView.preload_models()
	_show_menu()


## Aktueller Bildschirm: "menu", "lobby", "game" oder "tutorial".
func screen() -> String:
	if _game != null:
		return "game"
	if _tutorial != null:
		return "tutorial"
	if _lobby_layer != null:
		return "lobby"
	return "menu"


func _clear_screens() -> void:
	for layer in [_menu_layer, _lobby_layer]:
		if is_instance_valid(layer):
			layer.queue_free()
	_menu_layer = null
	_lobby_layer = null
	if is_instance_valid(_game):
		_game.queue_free()
	_game = null
	if is_instance_valid(_tutorial):
		_tutorial.queue_free()
	_tutorial = null


func _show_menu() -> void:
	_clear_screens()
	_menu_layer = CanvasLayer.new()
	add_child(_menu_layer)
	var menu = MainMenu.new()
	menu.settings = settings
	menu.settings_path = settings_path
	_menu_layer.add_child(menu)
	menu.play_requested.connect(func():
		settings = menu.settings
		_show_lobby.call_deferred())
	menu.tutorial_requested.connect(func():
		settings = menu.settings
		_start_tutorial.call_deferred())
	menu.quit_requested.connect(func(): get_tree().quit())


func _show_lobby() -> void:
	_clear_screens()
	_lobby_layer = CanvasLayer.new()
	add_child(_lobby_layer)
	var lobby = Lobby.new()
	lobby.theme = UiTheme.make_theme()
	lobby.defaults = {"hold_to_show": settings.hold_to_show, "board": settings.board}
	_lobby_layer.add_child(lobby)
	lobby.start_requested.connect(_start_game)
	lobby.back_requested.connect(_show_menu.call_deferred)


func _start_game(seats: Array, options: Dictionary) -> void:
	_clear_screens()
	_game = GameScreen.new()
	add_child(_game)
	_game.finished.connect(_show_lobby.call_deferred)
	_game.quit_to_menu.connect(_show_menu.call_deferred)
	_game.start(seats, options, game_seed)


func _start_tutorial() -> void:
	_clear_screens()
	_tutorial = Tutorial.new()
	add_child(_tutorial)
	_tutorial.finished.connect(_show_menu.call_deferred)
	_tutorial.start()
