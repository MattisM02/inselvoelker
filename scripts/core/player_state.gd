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
## Gekaufte Stufen der Volksfähigkeit (Stufen in ability.levels, Preise in ability.level_costs).
var ability_bought := 0
var dev_played_this_turn := false
## Höchste bisher erreichte Punktzahl und der Zug, in dem sie erreicht wurde (Gleichstand, wenn die
## Partie ohne Sieger endet: wer zuletzt Punkte gewann, liegt vorn).
var vp_seen := 0
var vp_turn := -1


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


## Name auf Tafeln (Sieg, Sturm): Computer nur mit ihrem Volk („Seefahrerbund“), Menschen mit Name und Volk.
func table_name() -> String:
	return people_name() if is_computer() else display_name()


func is_computer() -> bool:
	return player_name == BOT_NAME


func color() -> Color:
	return Color(str(people.get("color", "#ffffff")))


## Volksfarbe der 3D-Figuren: "board_color" aus balance.json, wo Licht und Dämpfung der Spielwelt eine helle
## Volksfarbe zu blass machen (Waldläufer-Rosa), sonst dieselbe wie color().
func board_color() -> Color:
	return Color(str(people.get("board_color", people.get("color", "#ffffff"))))


func mod(key: String, default_value = null):
	return people.get("modifiers", {}).get(key, default_value)


## Volksfähigkeit auf der aktuellen Stufe: "amount" um amount_plus erhöht, "cooldown" um cooldown_minus
## gekürzt (mindestens 2), dazu "level" (1 …). Ohne "levels" unverändert.
func ability() -> Dictionary:
	var base: Dictionary = people.get("ability", {})
	var levels: Array = base.get("levels", [])
	if levels.is_empty():
		return base
	var lv: Dictionary = levels[ability_level() - 1]
	var out := base.duplicate()
	out.erase("levels")
	out.erase("text_more")
	out.erase("level_costs")
	out["level"] = ability_level()
	out["amount"] = int(base.get("amount", 1)) + int(lv.get("amount_plus", 0))
	if out.amount > int(base.get("amount", 1)) and base.has("text_more"):
		out["text"] = base.text_more
	var cd := int(base.get("cooldown", 0))
	if cd > 0:
		out["cooldown"] = maxi(mini(cd, 2), cd - int(lv.get("cooldown_minus", 0)))
	return out


## Stufe der Volksfähigkeit (1 bis ability_max_level): 1 plus die gekauften Stufen.
func ability_level() -> int:
	return mini(1 + ability_bought, ability_max_level())


## Höchste Stufe der Volksfähigkeit (1 ohne Stufen).
func ability_max_level() -> int:
	return maxi(1, people.get("ability", {}).get("levels", []).size())


func card_count() -> int:
	return Res.total(res)


func dev_count(type: String) -> int:
	var n := 0
	for c in dev_cards:
		if c.type == type:
			n += 1
	return n
