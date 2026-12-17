extends RefCounted
## Erfolge von Inselvölker: Liste (Kennung, Name, Beschreibung) und der Beobachter einer Partie,
## der aus den Spielereignissen (Game.event) Erfolge freischaltet. Die Liste steht auch in docs/steam.md;
## die Kennungen müssen dort und in Steamworks gleich heißen.
## Erfolge zählen nur für Menschen; nach Testhilfen (Rohstoffe geben, Sofortsieg) zählt die Partie nicht mehr.

const SteamLayer = preload("res://scripts/platform/steam.gd")
const PlayerStats = preload("res://scripts/core/player_stats.gd")

## [Kennung, Name, Beschreibung]; Spielertexte auf Deutsch (übersetzt über TranslationServer).
const LIST: Array = [
	["FINISH_GAME", "Erste Überfahrt", "Eine Partie bis zum Ende spielen."],
	["FIRST_WIN", "Inselherrschaft", "Eine Partie gewinnen."],
	["TUTORIAL", "Gelehrig", "Die Anleitung (Teil 1) abschließen."],
	["TUTORIAL_2", "Meisterschüler", "Auch den zweiten Teil der Anleitung abschließen."],
	["WIN_HANDELSLIGA", "Kaufmannsglück", "Mit der Handelsliga gewinnen."],
	["WIN_BERGVOLK", "Aus dem Berg", "Mit dem Bergvolk gewinnen."],
	["WIN_WALDLAEUFER", "Pfad durch den Wald", "Mit den Waldläufern gewinnen."],
	["WIN_SEEFAHRERBUND", "Herr der Küsten", "Mit dem Seefahrerbund gewinnen."],
	["ALL_PEOPLES", "Kenner aller Völker", "Mit jedem der vier Völker gewonnen."],
	["FIRST_CITY", "Stadtrecht", "Die erste Stadt bauen."],
	["ALL_CITIES", "Städtebund", "Alle vier eigenen Städte in einer Partie bauen."],
	["LONGEST_ROAD", "Lange Handelsstraße", "Den Längsten Handelsweg erringen."],
	["ROAD_10", "Endlose Wege", "Einen Handelsweg aus 10 Straßen am Stück bauen."],
	["LARGEST_ARMY", "Starke Wache", "Die Stärkste Wache erringen."],
	["TRADE_PLAYERS", "Handschlag", "Einen Handel mit einem Mitspieler abschließen."],
	["HARBOR_2", "Hafenmeister", "Über einen Rohstoffhafen 2:1 tauschen."],
	["ABILITY", "Volksgeist", "Die Fähigkeit des eigenen Volks einsetzen."],
	["STORM", "Sturmrufer", "Den Sturm auf ein anderes Feld versetzen."],
	["MONOPOLY_BIG", "Marktschreier", "Mit einer Monopolkarte mindestens 5 Rohstoffe einsammeln."],
	["BIG_HARVEST", "Reiche Ernte", "Bei einem Wurf mindestens 5 Rohstoffe erhalten."],
	["BIG_BOARD", "Weite See", "Eine Partie auf dem sehr großen Brett gewinnen."],
	["FAST_WIN", "Blitzsieg", "Eine Partie in höchstens 15 Runden gewinnen."],
]
const WIN_BY_PEOPLE := {
	"handelsliga": "WIN_HANDELSLIGA",
	"bergvolk": "WIN_BERGVOLK",
	"waldlaeufer": "WIN_WALDLAEUFER",
	"seefahrerbund": "WIN_SEEFAHRERBUND",
}
const FAST_ROUNDS := 15
const ICON_DIR := "res://assets/achievements/"


static func ids() -> Array:
	return LIST.map(func(a): return a[0])


static func info(id: String) -> Array:
	for a in LIST:
		if a[0] == id:
			return a
	return []


## Symbol eines Erfolgs (locked = noch gesperrt) oder null.
static func icon(id: String, locked := false) -> Texture2D:
	var p := ICON_DIR + id + ("_locked" if locked else "") + ".png"
	return load(p) if ResourceLoader.exists(p) else null


## Alle Spielertexte der Erfolge (für die Übersetzungsprüfung).
static func all_texts() -> Array:
	var out: Array = []
	for a in LIST:
		out.append(a[1])
		out.append(a[2])
	return out


## Beobachtet eine Partie und schaltet Erfolge frei.
class Tracker:
	extends RefCounted

	var game
	var _is_human: Callable
	var _options: Dictionary
	## Nach Testhilfen zählt die Partie nicht mehr.
	var tainted := false
	## In dieser Partie neu freigeschaltet (Siegtafel).
	var unlocked_now: Array = []

	func _init(g, is_human: Callable, options := {}) -> void:
		game = g
		_is_human = is_human
		_options = options
		game.event.connect(_on_event)

	func _human(p) -> bool:
		return typeof(p) in [TYPE_INT, TYPE_FLOAT] and int(p) >= 0 and _is_human.call(int(p))

	func _give(id: String) -> void:
		if tainted:
			return
		if SteamLayer.unlock(id):
			unlocked_now.append(id)

	func _on_event(kind: String, d: Dictionary) -> void:
		match kind:
			"debug_give", "debug_win":
				tainted = true
			"built":
				if d.get("kind") == "city" and _human(d.player):
					_give("FIRST_CITY")
					if int(game.players[int(d.player)].cities_left) <= 0:
						_give("ALL_CITIES")
			"longest_road":
				if _human(d.player):
					_give("LONGEST_ROAD")
					if int(d.get("length", 0)) >= 10:
						_give("ROAD_10")
			"largest_army":
				if _human(d.player):
					_give("LARGEST_ARMY")
			"trade_done":
				if _human(d.get("from")) or _human(d.get("to")):
					_give("TRADE_PLAYERS")
			"bank_trade":
				if _human(d.player) and int(d.get("rate", 4)) == 2:
					_give("HARBOR_2")
			"ability":
				if _human(d.player):
					_give("ABILITY")
			"storm":
				if _human(d.player):
					_give("STORM")
			"monopoly":
				if _human(d.player) and int(d.get("count", 0)) >= 5:
					_give("MONOPOLY_BIG")
			"produced":
				var gains: Array = d.get("gains", [])
				for pi in gains.size():
					var sum := 0
					for n in gains[pi]:
						sum += int(n)
					if sum >= 5 and _human(pi):
						_give("BIG_HARVEST")
			"win":
				if d.get("debug", false):
					tainted = true
				_on_win(int(d.player))

	func _on_win(p: int) -> void:
		var any_human := false
		for i in game.players.size():
			if _human(i):
				any_human = true
		var rounds := ceili(float(game.turn_number) / maxf(1.0, float(game.players.size())))
		if any_human:
			_give("FINISH_GAME")
			if not tainted:
				var mine: Array = game.players.filter(func(q): return _human(q.index)).map(func(q): return str(q.people_id))
				PlayerStats.record(mine, str(game.players[p].people_id), rounds)
		if not _human(p):
			return
		_give("FIRST_WIN")
		var people := str(game.players[p].people_id)
		if WIN_BY_PEOPLE.has(people):
			_give(WIN_BY_PEOPLE[people])
		if WIN_BY_PEOPLE.values().all(func(id): return SteamLayer.is_unlocked(id)):
			_give("ALL_PEOPLES")
		if str(_options.get("board", "")) == "riesig":
			_give("BIG_BOARD")
		if game.turn_number > 0 and rounds <= FAST_ROUNDS:
			_give("FAST_WIN")
