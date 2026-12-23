extends RefCounted
## Handel im Archipel: bindet das gemeinsame Handelsfenster (scripts/ui/trade_panel.gd) an Regelkern und Bildschirm.
## Bank, Marktplatz, Handelshafen, Fahrender Händler und Angebote an Menschen und Computer. Der Regelkern kennt nur
## den fertigen Tausch; wer gefragt wird und was er antwortet, steht hier.

const AGame = preload("res://scripts/archipel/a_game.gd")
const ATradeAI = preload("res://scripts/archipel/a_trade_ai.gd")
const TradePanel = preload("res://scripts/ui/trade_panel.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")

## So lange prüft ein Computer ein Angebot (Sekunden bei normalem Tempo).
const THINK := 0.9
## Nach so vielen Absagen in einem Zug hört ein Computer nicht mehr zu.
const MAX_REFUSALS := 3
const REASON_NO_MORE := "handelt in diesem Zug nicht mehr"

var s
var panel: TradePanel
## Wer gerade auf ein Angebot antwortet (-1 = niemand).
var asked := -1
var _turn := -1
var _state := {}
## Letztes Angebot je Spieler.
var _last := {}
var _queue: Array = []
var _offer := {}
var _refusals := {}
## Online (Handelstisch des Hosts, a_net_desk.gd): Nummer des eigenen Angebots, auf dessen Ausgang das Fenster
## wartet; wen das Wartefenster gerade zeigt; welches Angebot die Tafel hier zeigt und wohin es danach zurückgeht.
var _net_n := -1
var _net_asked := -2
var _net_shown: Array = []
var _net_back := ""


func _init(screen) -> void:
	s = screen


## Öffnet das Fenster. Ist der Händler da, ist er gewählt; sonst steht das letzte Angebot dieses Zugs noch da.
func open() -> void:
	var g: AGame = s.game
	if _turn != g.turn:
		_turn = g.turn
		_state = {}
		_refusals = {}
	if g.merchant_left > 0:
		_state.erase("net")
		_state["target"] = TradePanel.TRADER
	_show()


func _show(waiting := -1) -> void:
	var g: AGame = s.game
	var p := g.current
	asked = -1
	_state["last"] = _last.get(p, {})
	if int(_state.get("target", 0)) == TradePanel.TRADER and g.merchant_left <= 0:
		_state.erase("target")
		_state.erase("net")
	panel = TradePanel.new()
	panel.kind = s._kind()
	var opts := {"bank": bank_info(p), "names": AGame.NAMES, "waiting": waiting, "room": _room(p), "goods": AGame.GOODS if _wares_around() else AGame.RAW, "multi": true}
	if g.merchant_left > 0:
		opts["trader"] = trader_info(p)
	panel.setup(g.players[p].stock.duplicate(), _partners(p), _state, opts)
	_state = panel.state()
	panel.offered.connect(_on_offered)
	panel.banked.connect(_on_banked)
	panel.counter_taken.connect(_on_counter)
	panel.refused.connect(func(_why): Audio.play("not_allowed", -8.0))
	panel.cancelled.connect(func():
		_state = panel.state()
		close())
	s.mode = "trade" if waiting < 0 else "trade_wait"
	s.bar.close()
	s.hud.set_info("")
	s.hud.set_hints(panel.kind, "")
	s.hud.show_window(panel)


## Ein anderes Gerät hat einen getrennten Platz übernommen: Fenster bzw. Angebot mit dessen Tastenbildern neu
## zeigen; Entwurf, Partner und Auswahl bleiben.
func reshow() -> void:
	if s.mode == "trade" and panel != null:
		_state = panel.state()
		_show()
	elif s.mode == "offer" and asked >= 0:
		_queue.push_front(asked)
		_ask_next()


## Fenster zu, zurück zur Knopfleiste.
func close() -> void:
	_queue = []
	asked = -1
	panel = null
	s.hud.hide_window()
	s.show_main()


## Besitzt überhaupt jemand Waren? Sonst bleibt die zweite Kartenreihe weg.
func _wares_around() -> bool:
	return s.game.players.any(func(pl): return AGame.total(pl.stock.slice(AGame.RAW)) > 0)


func _partners(p: int) -> Array:
	var out: Array = []
	for i in s.game.players.size():
		if i != p and not s.game.has_left(i):
			var stock: Array = s.game.players[i].stock.duplicate()
			out.append({"id": i, "name": s.player_name(i), "people": s.game.players[i].people, "color": s.color_of(i), "cap": stock, "room": _room(i),
				"can_pay": func(want: Array) -> bool: return AGame.covers(stock, want)})
	return out


## Wie viel je Gut noch ins Lager passt.
func _room(p: int) -> Array:
	return range(AGame.GOODS).map(func(i): return s.game.room_for(p, i))


## Kurse ohne den Händler; Waren nimmt die Bank nicht.
func bank_info(p: int) -> Dictionary:
	var g: AGame = s.game
	var rates := AGame.empty()
	var from: Array = []
	var plain := int(g.people_rule(p, "bank_rate", 4))
	var usual := int(g.rules.get("bank_rate", 4))
	for i in AGame.GOODS:
		if i < AGame.RAW:
			rates[i] = g.base_rate(p, i)
		var source := ""
		if i < AGame.RAW and rates[i] < plain:
			source = "Hafen" if g.port_applies(p, i) and int(g.board.trade_port.rate) == rates[i] else "Markt"
		elif i < AGame.RAW and plain < usual and rates[i] == plain:
			source = "Volk"  # i18n: aus
		from.append(source)
	return {"rates": rates, "from": from, "stock": _raw_stock(), "people": g.players[p].people, "color": s.color_of(p)}


func trader_info(p: int) -> Dictionary:
	var g: AGame = s.game
	var rates := AGame.empty()
	for i in AGame.RAW:
		rates[i] = g.bank_rate(p, i)
	return {"rates": rates, "normal": bank_info(p).rates, "stock": _raw_stock(), "left": g.merchant_left,
		"total": maxi(g.merchant_left, int(g.rules.get("merchant_trades", 2)))}


func _raw_stock() -> Array:
	# Die Bank des Archipels geht nie leer: großer Vorrat statt echter Zahl.
	return range(AGame.GOODS).map(func(i): return 99 if i < AGame.RAW else 0)


func _on_banked(to: int, give: int, get_good: int) -> void:
	var g: AGame = s.game
	_last[g.current] = panel.state().last
	_state = {}
	# Mehrfachtausch (8:2 …): derselbe Tausch so oft wie gewählt, jeder einzeln vom Regelkern geprüft.
	var done := 0
	for i in panel.shop_times():
		if not g.bank_trade(g.current, give, get_good, to == TradePanel.TRADER):
			break
		done += 1
	if done == 0:
		Audio.play("not_allowed", -8.0)
	s._refresh()
	# Der Händler bleibt, bis seine Tausche aufgebraucht sind: gleich der nächste.
	if to == TradePanel.TRADER and g.merchant_left > 0:
		open()
	else:
		close()


## Angebot reihum: wer beim Monument am weitesten zurückliegt, wird zuerst gefragt.
func _on_offered(to: Array, give: Array, want: Array) -> void:
	_state = panel.state()
	_last[s.game.current] = _state.last
	if s.net != null:
		# Online fragt der Host reihum; net_sync zeigt, wer überlegt und was herauskam. Jedes Angebot zählt die
		# Nummer des Handelstischs um eins weiter (beim Gast kommt der neue Stand erst mit der Antwort).
		var n0 := int(s.net.desk_state().get("n", 0))
		if s.net.desk_call(s.game.current, "trade_offer", [to, give, want]):
			_net_n = n0 + 1
			_net_asked = -2
			net_sync()
		else:
			Audio.play("not_allowed", -8.0)
			_show()
		return
	_offer = {"give": give, "want": want}
	_queue = to.duplicate()
	var players: Array = s.game.players
	_queue.sort_custom(func(a, b): return players[a].monument < players[b].monument or (players[a].monument == players[b].monument and a < b))
	_ask_next()


func _on_counter(to: int, give: Array, want: Array) -> void:
	_queue = []
	if s.net != null:
		if s.net.desk_call(s.game.current, "trade_counter", [to, give, want]):
			_state = {}
			s._refresh()
			close()
		else:
			Audio.play("not_allowed", -8.0)
		return
	_trade(to, give, want)


func _ask_next() -> void:
	if _queue.is_empty():
		_show()
		return
	var to: int = _queue.pop_front()
	if s.is_bot(to):
		_show(to)
		s._after(THINK * s.bot_delay, func(): _bot_answer(to))
		return
	# Mensch: dieselbe Angebotstafel wie im klassischen Spiel, beantwortet mit dem eigenen Gerät.
	asked = to
	s.mode = "offer"
	var can_pay := AGame.covers(s.game.players[to].stock, _offer.want)
	s.hud.show_offer(s.vm.players[s.game.current], s.vm.players[to], s.game.players[to].stock, _offer.give, _offer.want, can_pay, s._kind(), s.sofa())
	var dev := int(s.seats[s.game.current].get("device", -1))
	if can_withdraw(dev):
		s.hud.set_info(ControllerType.hint_text(InputRouter.device_kind(dev), "Warte auf die Antwort von %s. B: Angebot zurückziehen." % s.player_name(to)))
		s.hud.set_hints(InputRouter.device_kind(dev), "B: Angebot zurückziehen")


## Darf device das Angebot zurückziehen? Nur lokal, nur das Gerät des Anbieters und nicht das des Gefragten
## (am geteilten Controller ist B schon das Ablehnen).
func can_withdraw(device: int) -> bool:
	if s.net != null or asked < 0 or s.mode != "offer":
		return false
	var from: int = s.game.current
	if s.is_bot(from) or not s._is_local(from) or int(s.seats[from].device) != device:
		return false
	return not (s._is_local(asked) and int(s.seats[asked].device) == device)


## Angebot zurückziehen: niemand wird mehr gefragt, das Fenster steht mit dem Angebot wieder da.
func withdraw() -> void:
	_queue = []
	asked = -1
	s.hud.hide_offer()
	s.hud.set_info("")
	s.hud.set_hints("", "")
	Audio.play("trade_no", -4.0)
	_show()


func _bot_answer(to: int) -> void:
	if s.mode != "trade_wait":
		return
	var g: AGame = s.game
	if int(_refusals.get(to, 0)) >= MAX_REFUSALS:
		_decline(to, REASON_NO_MORE, {})
		return
	var v := ATradeAI.verdict(g, s.bot, to, g.current, _offer.give, _offer.want)
	if v.yes:
		_trade(to, _offer.give, _offer.want)
		return
	_refusals[to] = int(_refusals.get(to, 0)) + 1
	_decline(to, v.reason, ATradeAI.find_counter(g, s.bot, to, g.current, _offer.give, _offer.want))


## Antwort des gefragten Menschen (Angebotstafel).
func answer(yes: bool) -> void:
	if s.net != null:
		# Mit der Nummer des gezeigten Angebots: Ein Ja zu einem inzwischen zurückgezogenen gilt nicht.
		var args: Array = [yes, int(_net_shown[0])] if not _net_shown.is_empty() else [yes]
		if not s.net.desk_call(asked, "trade_answer", args):
			Audio.play("not_allowed", -8.0)
		net_sync()
		return
	var to := asked
	if to < 0:
		return
	asked = -1
	s.hud.hide_offer()
	s.hud.set_info("")
	if yes and not AGame.covers(s.game.players[to].stock, _offer.want):
		# Kann nicht zahlen: wie ein Nein, ohne Grund (verrät nichts über die Hand).
		s.hud.toast("Du kannst das nicht bezahlen.")
		yes = false
	if yes:
		_trade(to, _offer.give, _offer.want)
	else:
		_decline(to, "", {})


func _decline(to: int, reason: String, counter: Dictionary) -> void:
	Audio.play("trade_no", -4.0)
	var answers: Dictionary = _state.get("answers", {})
	answers[to] = {"give": _offer.give, "want": _offer.want, "reason": reason, "counter": counter}
	_state["answers"] = answers
	_ask_next()


func _trade(to: int, give: Array, want: Array) -> void:
	var g: AGame = s.game
	if not g.player_trade(g.current, give, to, want):
		Audio.play("not_allowed", -8.0)
	_state = {}
	s._refresh()
	close()


# ---------------------------------------------------------------- Online

## Gast: Der Host lehnt das eigene Angebot ab (z. B. inzwischen nicht mehr bezahlbar): Fenster wieder zeigen.
func net_failed() -> void:
	if _net_n < 0 or not (s.mode == "trade_wait" or s.mode == "trade"):
		return
	_net_n = -1
	_show()


## Zieht das eigene Angebot zurück, solange noch jemand überlegt.
func net_cancel() -> void:
	s.net.desk_call(s.game.current, "trade_cancel", [])
	net_sync()


## Gleicht Fenster und Angebotstafel mit dem Handelstisch des Hosts ab (nach jeder Änderung des Zustands).
func net_sync() -> void:
	if s.net == null or s.game == null:
		return
	var d: Dictionary = s.net.desk_state()
	if d.is_empty():
		return
	var from := int(d.get("from", -1))
	var who := int(d.get("asked", -1))
	var n := int(d.get("n", 0))
	if from >= 0 and who >= 0 and from < s.seats.size() and who < s.seats.size() and s._is_local(who):
		# Ein Mensch an diesem Gerät ist gefragt: dieselbe Angebotstafel wie am Tisch.
		if _net_shown != [n, who] and s.mode in ["net", "trade_wait", "trade"]:
			_net_shown = [n, who]
			_net_back = "net" if s.mode == "net" else "trade_wait"
			asked = who
			_offer = {"give": d.get("give", []), "want": d.get("want", [])}
			s.mode = "offer"
			s.hud.show_offer(s.vm.players[from], s.vm.players[who], s.game.players[who].stock, _offer.give, _offer.want, true, s._kind(), s.sofa())
		return
	if s.mode == "offer" and not _net_shown.is_empty():
		# Beantwortet, zurückgezogen oder verfallen: Tafel weg, zurück zu dem, was vorher war.
		_net_shown = []
		asked = -1
		s.hud.hide_offer()
		s.mode = _net_back
		if s.mode == "net":
			s._advance()
	if _net_n != n or not (s.mode == "trade_wait" or s.mode == "trade"):
		return
	if from >= 0:
		if who != _net_asked:
			_net_asked = who
			_show(who)
		return
	_net_n = -1
	if str(d.get("done", "")) == "trade":
		_state = {}
		s._refresh()
		close()
	else:
		Audio.play("trade_no", -4.0)
		_state["answers"] = (d.get("answers", {}) as Dictionary).duplicate(true)
		_show()
