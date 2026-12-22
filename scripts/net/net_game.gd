extends "res://scripts/core/game.gd"
## Partie beim Gast: ein Spiegel des Zustands, den der Host schickt. Jede Aktion geht als Wunsch an den
## Host und liefert {ok, pending}; erst die Antwort des Hosts ändert den Zustand (apply_state) und löst die
## Ereignisse aus. Der Gast rechnet nie selbst Regeln oder Zufall aus.

## Schickt einen Wunsch: (Aktion, Argumente) -> Nummer (>= 0) oder -1 ohne Verbindung.
var send_request := Callable()
## Vom Host: welche Aktion der Spieler am Zug zurücknehmen kann ("" = keine).
var net_undo := ""


func _request(a: String, args: Array) -> Dictionary:
	var id: int = send_request.call(a, args) if send_request.is_valid() else -1
	if id < 0:
		return _fail("Keine Verbindung zum Host.")
	return {"ok": true, "err": "", "pending": true, "id": id}


## Zustand vom Host übernehmen. false, wenn er nicht zur Partie passt (dann nichts geändert).
func apply_state(d: Dictionary) -> bool:
	var pl = d.get("players")
	if not pl is Array or pl.size() != players.size():
		return false
	for f in STATE_FIELDS:
		if not d.has(f) or not _same_kind(d[f], get(f)):
			return false
	for pd in pl:
		if not pd is Dictionary:
			return false
		for f in PLAYER_STATE_FIELDS:
			if not pd.has(f) or not _same_kind(pd[f], players[0].get(f)):
				return false
	for f in STATE_FIELDS:
		set(f, _deep(d[f]))
	for i in players.size():
		for f in PLAYER_STATE_FIELDS:
			players[i].set(f, _deep(pl[i][f]))
	net_undo = str(d.get("undo", ""))
	return true


static func _same_kind(a, b) -> bool:
	return typeof(a) == typeof(b) or (a is Array and b is Array)


## Ereignis des Hosts an Anzeige und Ton weitergeben.
func emit_event(kind: String, data: Dictionary) -> void:
	event.emit(kind, data)


func can_undo() -> bool:
	return phase == Phase.MAIN and net_undo != ""


func undo_kind() -> String:
	return net_undo if can_undo() else ""


# --- Aktionen: alle gehen an den Host --------------------------------------------

func draw_dice(_forced := 0) -> Array:
	return pending_dice.duplicate() if pending_dice.size() == 2 else [1, 1]

func roll(_forced := 0) -> Dictionary:
	return _request("roll", [])

func roll_for_order(_forced := 0) -> Dictionary:
	return _request("roll", [])

func place_setup_settlement(v: int) -> Dictionary:
	return _request("place_setup_settlement", [v])

func place_setup_road(ei: int) -> Dictionary:
	return _request("place_setup_road", [ei])

func discard(_p: int, amounts: Array) -> Dictionary:
	return _request("discard", [amounts])

func move_storm(hi: int) -> Dictionary:
	return _request("move_storm", [hi])

func steal(victim: int) -> Dictionary:
	return _request("steal", [victim])

func build_road(ei: int) -> Dictionary:
	return _request("build_road", [ei])

func build_settlement(v: int) -> Dictionary:
	return _request("build_settlement", [v])

func build_city(v: int) -> Dictionary:
	return _request("build_city", [v])

func buy_dev() -> Dictionary:
	return _request("buy_dev", [])

func buy_ability_level() -> Dictionary:
	return _request("buy_ability_level", [])

func bank_trade(give: int, get_res: int) -> Dictionary:
	return _request("bank_trade", [give, get_res])

func propose_trade(to: int, give: Array, want: Array) -> Dictionary:
	return _request("propose_trade", [to, give, want])

## Mit der Nummer des gezeigten Angebots: Hat der Anbieter es inzwischen zurückgezogen oder geändert, gilt das Ja nicht.
func respond_trade(accept: bool, _reason := "", n := -1) -> Dictionary:
	if n < 0:
		n = int(pending_trade.get("n", -1))
	return _request("respond_trade", [accept] if n < 0 else [accept, n])

func cancel_trade() -> Dictionary:
	return _request("cancel_trade", [])

func play_dev(type: String, args := {}) -> Dictionary:
	return _request("play_dev", [type, args])

func build_free_road(ei: int) -> Dictionary:
	return _request("build_free_road", [ei])

func finish_free_roads() -> Dictionary:
	return _request("finish_free_roads", [])

func use_ability(args := {}) -> Dictionary:
	return _request("use_ability", [args])

func end_turn() -> Dictionary:
	return _request("end_turn", [])

func undo() -> Dictionary:
	return _request("undo", [])

func debug_give(_p: int, _n: int) -> Dictionary:
	return _fail("Online nicht möglich.")

func debug_win(_p: int) -> Dictionary:
	return _fail("Online nicht möglich.")
