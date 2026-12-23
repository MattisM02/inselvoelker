extends RefCounted
## Online-Schicht des Archipel-Bildschirms (a_screen.gd), für Host und Gast.
## Host: führt die echte Partie; Wünsche der Gäste prüft und führt NetArchipel aus, den Handel zwischen
## Spielern führt a_net_desk.gd. Gast: Die Partie ist ein Spiegel. Eigene Aktionen gehen ohne Warten an den Host
## (der Bildschirm bleibt flüssig); bis seine Antwort da ist, ruht die Bedienung („wartet“, siehe pending), die
## Antwort kommt wie alles andere als Schritt des Hosts herein. Werkbank und Bank sagt der Spiegel selbst voraus.
## Plätze mit "net" spielt ein Mensch an einem anderen Gerät (beim Gast: alle fremden Plätze). Ist ein Gast
## getrennt ("away"), spielt am Host der Computer für ihn, bis er wieder da ist.

const AGame = preload("res://scripts/archipel/a_game.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const ANetDesk = preload("res://scripts/archipel/a_net_desk.gd")

var s
var host = null
var client = null
var kit: NetArchipel = null
var desk: ANetDesk = null
## Ein Wurf wird gezeigt: Die Ereignisse dahinter warten, bis die Würfel liegen.
var _hold := false
var _held: Array = []
var _turn_seen := -1
## Gast: seit wann der Bildschirm auf eine Antwort wartet (wait) und ob „wartet“ schon zu sehen ist.
var _wait_at := -1
var _wait_shown := false
## Gast: Die eigenen Würfel wackeln schon (der Ton lief beim Drücken), bis die Augen vom Host da sind.
var _shaking := false
## Gast: Nummer des letzten Wunschs an den Handelstisch (lehnt der Host ihn ab, steht das Handelsfenster wieder da).
var _desk_id := -1

## Erst nach so langer Wartezeit erscheint „wartet“ (im eigenen Netz kommt die Antwort meist im nächsten Bild).
const WAIT_HINT_MS := 150


func _init(screen, net_host, net_client) -> void:
	s = screen
	host = net_host
	client = net_client
	if host != null:
		kit = NetArchipel.new(s.game)
		desk = ANetDesk.new(s.game)
		desk.is_bot = s.is_bot
		desk.bot_of = func(): return s.bot
		desk.delay_of = func(): return s.bot_delay
		kit.desk = desk
		host.remote_action.connect(_on_remote)
	if client != null:
		client.note.connect(_on_note)
		client.rejected.connect(_on_rejected)


func close() -> void:
	if host != null and host.remote_action.is_connected(_on_remote):
		host.remote_action.disconnect(_on_remote)
	if client != null and client.note.is_connected(_on_note):
		client.note.disconnect(_on_note)
	if client != null and client.rejected.is_connected(_on_rejected):
		client.rejected.disconnect(_on_rejected)


func is_host() -> bool:
	return host != null


## Spielt Platz p ein Mensch an einem anderen Gerät (oder, beim Gast, überhaupt jemand anderes)?
func watching(p: int) -> bool:
	return p >= 0 and p < s.seats.size() and bool(s.seats[p].get("net", false)) and not bool(s.seats[p].get("away", false))


## Stand des Handels zwischen Spielern (a_net_desk.gd, state).
func desk_state() -> Dictionary:
	return desk.state() if desk != null else s.game.desk


## Wunsch an den Handel: seat ist der eigene Platz, der ihn stellt. Beim Gast: true = unterwegs (die Antwort
## kommt mit dem nächsten Stand des Handelstischs, net_sync).
func desk_call(seat: int, a: String, args: Array) -> bool:
	if host != null:
		return bool(kit.apply(seat, a, args).ok)
	if not client.call_async(a, args):
		return false
	_desk_id = client.last_id
	return true


## Gast: Ist ein eigener Wunsch unterwegs, dessen Antwort der Bildschirm abwartet? Solange ruht die Bedienung.
func pending() -> bool:
	return client != null and client.busy()


## Gast: auf die Antwort des Hosts warten (Würfeln, Sturm, Zugende). Die Antwort ruft _advance über after_step.
func wait() -> void:
	if s.mode != "net" or _wait_at < 0:
		_wait_at = Time.get_ticks_msec()
		_wait_shown = false
	s.mode = "net"
	s.hud.set_info("")


## Gast: Der Host lehnt einen eigenen Wunsch ab. Der Bildschirm ordnet sich neu ein (der Stand blieb, wie er war).
func _on_rejected(id: int, err: String) -> void:
	if not is_instance_valid(s) or s.game == null or client.game != s.game:
		return
	Audio.play("not_allowed", -8.0)
	if err != "" and err != NetArchipel.NO_REPLY and s.hud != null:
		s.hud.toast(s.tr(err))
	if _shaking:
		_shaking = false
		s.view.hold_dice(false)
	# Was vor der Ablehnung vom Host kam, erst anwenden: Danach ordnet sich der Bildschirm nach dem neuesten Stand.
	pump()
	s._refresh()
	if id == _desk_id:
		s.trade.net_failed()
	s.trade.net_sync()
	if s.mode == "net" and not pending():
		s._advance()


func _on_note(text: String, _data: Dictionary) -> void:
	if text != "" and is_instance_valid(s) and s.hud != null:
		s.hud.toast(s.tr(text))


# ---------------------------------------------------------------- Ereignisse und Würfel

## Hält ein Ereignis zurück, solange ein Wurf gezeigt wird. true = zurückgehalten.
func hold(kind: String, d: Dictionary) -> bool:
	if _hold:
		_held.append([kind, d])
	return _hold


func holding() -> bool:
	return _hold


## Die Würfel liegen: alles Zurückgehaltene zeigen.
func release() -> void:
	_hold = false
	var list := _held
	_held = []
	for e in list:
		s._on_event(e[0], e[1])


## Eigener Wurf am Gast: Der Host würfelt. Bis seine Augen da sind, wackeln die Würfel hier schon (sofortige
## Rückmeldung); dann fliegen sie mit seinen Augen (_show_roll). false = ohne Verbindung.
func roll() -> bool:
	if not s.game.roll():
		return false
	wait()
	if not s.instant():
		_shaking = true
		Audio.play_dice_shake()
		if s.view.dice_mode() != "await":
			s.view.await_dice()
		# Die Würfel bleiben in der Hand und werden geschüttelt, bis die Augen vom Host da sind.
		s.view.hold_dice(true, 0.6)
	return true


## Der Spieler, dem der Bildschirm zusieht, hat gewürfelt: Würfel mit seinen Augen werfen.
func _show_roll() -> void:
	if s.mode == "dice":
		return
	s._token += 1
	s.mode = "dice"
	s.hud.base.hide_dice_call()
	s._throwing = s.game.dice.duplicate()
	if not _shaking:
		Audio.play_dice_shake()
	_shaking = false
	s.view.throw_dice(int(s._throwing[0]), int(s._throwing[1]), minf(s.Tempo.rate(), s.THROW_MAX))


# ---------------------------------------------------------------- Zusehen

## Ein anderer ist dran: zusehen, bis sich etwas tut.
func watch() -> void:
	var g: AGame = s.game
	s.mode = "net"
	s.hud.set_info("")
	s.hud.set_hints(s._kind(), "LB/RB: Zoom · +: Pause")
	if _turn_seen != g.turn:
		_turn_seen = g.turn
		s._bar_last = ""
		s._turn_camera()
		if not s.instant():
			s.hud.base.show_turn(g.current, s.TURN_BAND * maxf(s.bot_delay, 0.6))
		Audio.play("end_turn", -10.0)
	if g.phase == AGame.Phase.ROLL and not s.instant():
		s.view.await_dice()


## Nach jedem Schritt eines anderen: Anzeige abgleichen und, wenn der Bildschirm zusieht, weitergehen.
func after_step(rolled: bool) -> void:
	if _hold:
		if rolled:
			_show_roll()
		return
	s._refresh()
	s.trade.net_sync()
	if s.mode == "net" or (client != null and _stale_mode()):
		s._advance()


## Gast: Kam die Antwort auf einen eigenen Wunsch zu spät (call_sync gab schon auf), hat der Host ihn trotzdem
## ausgeführt, und der Bildschirm wartet noch beim alten Schritt (Würfeln, Zug, Sturm). Passt er nicht mehr zum
## Stand, ordnet er sich neu ein; sonst nähme der Host keinen Wunsch mehr an und die Partie stünde.
func _stale_mode() -> bool:
	var g: AGame = s.game
	var mine: bool = s._is_local(g.current)
	match s.mode:
		"roll":
			return g.phase != AGame.Phase.ROLL or not mine
		"main":
			return g.phase != AGame.Phase.MAIN or not mine
		"pick":
			return g.phase == AGame.Phase.GAME_OVER or not mine
	return false


## Einmal je Bild: Schritte des Hosts abholen (Gast), Computer am Handelstisch antworten lassen (Host).
func tick() -> void:
	if client != null:
		pump()
		_wait_hint()
	elif desk != null:
		desk.poll()
	s.trade.net_sync()


## Gast: wartende Schritte des Hosts anwenden. Ein Wurf hält die folgenden an, bis die Würfel liegen.
func pump() -> void:
	while not _hold and client.game == s.game and not client.inbox.is_empty():
		var item: Dictionary = client.inbox.pop_front()
		if str(item.get("t", "")) != "ev":
			continue
		var rolled := false
		for e in item.ev:
			if str(e[0]) == "rolled":
				rolled = true
		_hold = rolled and not s.instant()
		if not client.apply_batch(item):
			_hold = false
			return
		after_step(rolled)


## Gast: Dauert die Antwort spürbar, steht „wartet“ in den Tastenhinweisen (Zoom und Pause gehen weiter).
func _wait_hint() -> void:
	if s.mode != "net" or _wait_at < 0 or _wait_shown:
		return
	if not pending() or s.game.current != client.seat:
		_wait_at = -1
		return
	if Time.get_ticks_msec() - _wait_at >= WAIT_HINT_MS:
		_wait_shown = true
		s.hud.set_hints(s._kind(), "Wartet auf den Host · LB/RB: Zoom · +: Pause")


# ---------------------------------------------------------------- Host

func gate(_seat: int, _a: String) -> int:
	return NetHost.Gate.APPLY


## Host: Wunsch eines Gastes ausführen. Würfelt er, fliegen hier erst die Würfel, dann erscheint der Ertrag.
func apply(seat: int, a: String, args: Array) -> Dictionary:
	var g: AGame = s.game
	var rolls: bool = a == "roll" and seat == g.current and g.phase == AGame.Phase.ROLL and not s.instant()
	var was := _hold
	if rolls:
		# Ein Wurf, den der Computer für diesen Platz schon begonnen hat, entfällt.
		s._token += 1
		if s.mode == "dice" or s.mode == "roll":
			s.mode = "net"
		_hold = true
	var r: Dictionary = kit.apply(seat, a, args)
	if rolls and not r.ok and not was:
		release()
	return r


func _on_remote(_seat: int, a: String, _events: Array) -> void:
	if is_instance_valid(s) and s.game != null:
		after_step(a == "roll")


## Host: Gast getrennt – der Computer spielt für ihn weiter.
func away(p: int) -> void:
	if p < 0 or p >= s.seats.size() or not bool(s.seats[p].get("net", false)):
		return
	s.seats[p]["away"] = true
	s.hud.toast(I18n.fill("%s ist getrennt – der Computer übernimmt.", [s.shown_name(p)]))
	if s.mode == "net" and s.game.current == p:
		s._advance()


## Host: Gast wieder da – er spielt selbst weiter.
func back(p: int) -> void:
	if p < 0 or p >= s.seats.size() or not bool(s.seats[p].get("away", false)):
		return
	s.seats[p]["away"] = false
	s.hud.toast(I18n.fill("%s ist wieder da.", [s.shown_name(p)]))
	if s.mode == "bot" and s.game.current == p:
		s._token += 1
		s._advance()
