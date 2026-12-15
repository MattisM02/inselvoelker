extends Node
## Einstieg: Beitritts- und Volksauswahl, dann die Partie, danach zurück zur Auswahl.
## Lobby und Partie werden jeweils neu erzeugt, damit nie beide auf Controller reagieren.

const Lobby = preload("res://scripts/ui/lobby.gd")
const GameScreen = preload("res://scripts/game/game_screen.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")

var _lobby_layer: CanvasLayer
var _game
## Fester Spiel-Seed für Tests; -1 = zufällig (normales Spiel).
var game_seed := -1


func _ready() -> void:
	_show_lobby()


func _show_lobby() -> void:
	_lobby_layer = CanvasLayer.new()
	add_child(_lobby_layer)
	var lobby = Lobby.new()
	lobby.theme = UiTheme.make_theme()
	_lobby_layer.add_child(lobby)
	lobby.start_requested.connect(_start_game)


func _start_game(seats: Array, options: Dictionary) -> void:
	_lobby_layer.queue_free()
	_lobby_layer = null
	_game = GameScreen.new()
	add_child(_game)
	_game.finished.connect(_end_game)
	_game.start(seats, options, game_seed)


func _end_game() -> void:
	_game.queue_free()
	_game = null
	_show_lobby.call_deferred()
