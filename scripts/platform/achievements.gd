extends RefCounted
## Erfolge von Inselvölker: Liste (Kennung, Name, Beschreibung) und der Beobachter einer Partie,
## der aus den Spielereignissen (Game.event) Erfolge freischaltet. Die Liste steht auch in docs/steam.md;
## die Kennungen müssen dort und in Steamworks gleich heißen.
## Erfolge zählen nur für Menschen; nach Testhilfen (Rohstoffe geben, Sofortsieg) zählt die Partie nicht mehr.
## Sieg-Erfolge (Sieg, Volk, alle Völker, Blitzsieg, sehr großes Brett) gibt es im klassischen Spiel nur, wenn das
## Siegziel mindestens die Vorgabe des Bretts ist (10/15/20; Mattis 23.12.2026). Das Archipel hat kein
## einstellbares Ziel und spielt immer auf seine Vorgabe.
## Das Archipel zählt für die allgemeinen Erfolge (Partie beenden, Sieg, Sieg mit Volk, alle Völker, Blitzsieg),
## die übrigen gibt es nur im klassischen Spiel.

const SteamLayer = preload("res://scripts/platform/steam.gd")
const PlayerStats = preload("res://scripts/core/player_stats.gd")

## [Kennung, Name, Beschreibung]; Spielertexte auf Deutsch (übersetzt über TranslationServer).
const LIST: Array = [
	["FINISH_GAME", "Erste Überfahrt", "Eine Partie bis zum Ende spielen."],
	["FIRST_WIN", "Inselherrschaft", "Eine Partie gewinnen."],
	["TUTORIAL", "Gelehrig", "Die Anleitung (Teil 1) abschließen."],
	["TUTORIAL_2", "Meisterschüler", "Den zweiten Teil der Anleitung abschließen."],
	["WIN_HANDELSLIGA", "Kaufmannsglück", "Mit der Handelsliga gewinnen."],
	["WIN_BERGVOLK", "Aus dem Berg", "Mit dem Bergvolk gewinnen."],
	["WIN_WALDLAEUFER", "Pfad durch den Wald", "Mit den Waldläufern gewinnen."],
	["WIN_SEEFAHRERBUND", "Herr der Küsten", "Mit dem Seefahrerbund gewinnen."],
	["ALL_PEOPLES", "Kenner aller Völker", "Mit jedem der vier Völker gewinnen."],
	["FIRST_CITY", "Stadtrecht", "Die erste Stadt bauen."],
	["ALL_CITIES", "Städtebund", "Alle eigenen Städte in einer Partie bauen."],
	["LONGEST_ROAD", "Lange Handelsstraße", "Den Längsten Handelsweg erringen."],
	["ROAD_10", "Endlose Wege", "Einen Handelsweg aus 10 Straßen am Stück bauen."],
	["LARGEST_ARMY", "Starke Wache", "Die Stärkste Wache erringen."],
	["TRADE_PLAYERS", "Handschlag", "Einen Handel mit einem Mitspieler abschließen."],
	["HARBOR_2", "Hafenmeister", "Über einen Rohstoffhafen 2:1 tauschen."],
	["ABILITY", "Volksgeist", "Die Fähigkeit des eigenen Volks einsetzen."],
	["STORM", "Sturmrufer", "Den Sturm auf ein anderes Feld versetzen."],
	["MONOPOLY_BIG", "Marktschreier", "Mit einem Handelsmonopol mindestens 5 Rohstoffe einsammeln."],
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


## Erfolge eines Siegs, die beide Spiele teilen: Sieg, Sieg mit dem Volk, alle Völker, Blitzsieg.
class Wins:
	## Spielt die Partie mindestens auf die Vorgabe des Bretts (win_points_board aus Game.load_config)?
	static func full_goal(cfg: Dictionary) -> bool:
		var wp := int(cfg.get("win_points", 10))
		return wp >= int(cfg.get("win_points_board", wp))

	static func give(give_id: Callable, people: String, rounds: int) -> void:
		give_id.call("FIRST_WIN")
		if WIN_BY_PEOPLE.has(people):
			give_id.call(WIN_BY_PEOPLE[people])
		if WIN_BY_PEOPLE.values().all(func(id): return SteamLayer.is_unlocked(id)):
			give_id.call("ALL_PEOPLES")
		if rounds > 0 and rounds <= FAST_ROUNDS:
			give_id.call("FAST_WIN")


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
	## Aus rücknehmbaren Aktionen (Bauen, Bankhandel): [Kennung, Schritt]. Endgültig erst, wenn die Aktion
	## nicht mehr zurückgenommen werden kann (nächstes andere Ereignis, Speichern, Verlassen); „undo“ verwirft sie.
	var _held: Array = []
	## Rücknehmbare Schritte des laufenden Zugs, in der Reihenfolge von game.undo_stack.
	var _steps: Array = []
	var _step := 0
	var _cur_step := -1

	func _init(g, is_human: Callable, options := {}) -> void:
		game = g
		_is_human = is_human
		_options = options
		# Testpartie (nur mit --dev): zählt nicht.
		tainted = bool(options.get("test", false))
		game.event.connect(_on_event)

	## Zurückgehaltene Erfolge endgültig freischalten.
	func flush() -> void:
		var held := _held
		_held = []
		_steps.clear()
		_cur_step = -1
		for h in held:
			_unlock(h[0])

	## Kann die Aktion, die dieses Ereignis auslöst, noch zurückgenommen werden? (Gast: der Host entscheidet.)
	func _undoable() -> bool:
		return int(game.phase) == int(game.Phase.MAIN) and (bool(game.undo_enabled) or "net_undo" in game)

	func _human(p) -> bool:
		return typeof(p) in [TYPE_INT, TYPE_FLOAT] and int(p) >= 0 and _is_human.call(int(p))

	func _give(id: String) -> void:
		if _cur_step >= 0:
			_held.append([id, _cur_step])
		else:
			_unlock(id)

	func _unlock(id: String) -> void:
		if tainted:
			return
		if SteamLayer.unlock(id):
			unlocked_now.append(id)

	func _on_event(kind: String, d: Dictionary) -> void:
		if kind == "undo":
			if not _steps.is_empty():
				var s: int = _steps.pop_back()
				_held = _held.filter(func(h): return h[1] != s)
			return
		if kind in game.UNDO_EVENTS and _undoable():
			_step += 1
			_steps.append(_step)
			_cur_step = _step
		else:
			flush()
		match kind:
			"debug_give", "debug_win":
				tainted = true
			"built":
				if d.get("kind") == "city" and _human(d.player):
					_give("FIRST_CITY")
					if int(game.players[int(d.player)].cities_left) <= 0:
						_give("ALL_CITIES")
				# Weg aus 10 Straßen, auch wenn der Titel schon vorher beim Spieler lag.
				if d.get("kind") == "road" and _human(d.player) and game.road_length(int(d.player)) >= 10:
					_give("ROAD_10")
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
		if not _human(p) or not Wins.full_goal(game.cfg):
			return
		Wins.give(_give, str(game.players[p].people_id), rounds if game.turn_number > 0 else 0)
		if str(_options.get("board", "")) == "riesig":
			_give("BIG_BOARD")


## Beobachtet eine Partie des Archipels: nur die allgemeinen Erfolge (Partie beenden, Sieg, Volk, Blitzsieg).
class ArchipelTracker:
	extends RefCounted

	var game
	var _is_human: Callable
	var tainted := false
	var unlocked_now: Array = []

	## test: Testpartie (nur mit --dev), zählt nicht.
	func _init(g, is_human: Callable, test := false) -> void:
		game = g
		_is_human = is_human
		tainted = test
		game.event.connect(_on_event)

	func _human(p: int) -> bool:
		return p >= 0 and p < game.players.size() and _is_human.call(p)

	func _give(id: String) -> void:
		if not tainted and SteamLayer.unlock(id):
			unlocked_now.append(id)

	func _on_event(kind: String, d: Dictionary) -> void:
		if kind != "game_over":
			return
		var any_human := false
		for i in game.players.size():
			if _human(i):
				any_human = true
		if any_human:
			_give("FINISH_GAME")
		var w := int(d.get("winner", -1))
		if _human(w):
			Wins.give(_give, str(game.players[w].people), int(game.round_no))
