extends RefCounted
## Zustand eines Spielers: Volk, Handkarten, Figurenvorrat, Fähigkeit.

const Res = preload("res://scripts/core/res.gd")

## Name für Computergegner (player_name); angezeigt als „Computer – <Volk>“.
const BOT_NAME := "Computer"

var index := 0
## Spielername („Anna“, BOT_NAME für Computer); "" = nur der Volksname (Tutorial, Tests).
var player_name := ""
var people_id := ""
var people: Dictionary = {}
var res: Array = Res.empty()
## Entwicklungskarten auf der Hand: {type, turn} (turn = Zug, in dem gekauft)
var dev_cards: Array = []
var played_guards := 0
var roads_left := 15
var settlements_left := 5
var cities_left := 4
var ability_charge := 0
var ability_used_this_turn := false
var dev_played_this_turn := false


## Name des Volks („Seefahrerbund“).
func people_name() -> String:
	return str(people.get("name", "Spieler %d" % (index + 1)))


## Voller Name für Texte: „Anna – Seefahrerbund“, „Computer – Bergvolk“ oder nur der Volksname.
func display_name() -> String:
	if player_name == "":
		return people_name()
	return "%s – %s" % [player_name, people_name()]


## Kurzer Name: „Anna“; Computer heißen nach Volk („Computer – Bergvolk“), ohne Namen der Volksname.
func short_name() -> String:
	if player_name == "" or player_name == BOT_NAME:
		return display_name()
	return player_name


func is_computer() -> bool:
	return player_name == BOT_NAME


func color() -> Color:
	return Color(str(people.get("color", "#ffffff")))


func mod(key: String, default_value = null):
	return people.get("modifiers", {}).get(key, default_value)


func ability() -> Dictionary:
	return people.get("ability", {})


func card_count() -> int:
	return Res.total(res)


func dev_count(type: String) -> int:
	var n := 0
	for c in dev_cards:
		if c.type == type:
			n += 1
	return n
