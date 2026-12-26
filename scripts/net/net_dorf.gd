extends RefCounted
## Dorf (Aufbau NEU) online. Wie beim alten Aufbau (net_aufbau.gd) geht nicht der Stand über die Leitung, sondern die
## Mitschrift des Hosts (d_game.gd journal): jeder ausgeführte Befehl und jeder Zeitschritt. Der Gast spielt sie auf
## seinem Abbild nach (d_replica.gd) und hat danach denselben Stand; das Dorf kennt nach dem Anlegen der Welt keinen
## Zufall mehr. Alle 2,5 Sekunden geht eine Prüfsumme mit; stimmt sie beim Gast nicht, holt er sich den Stand neu.
## Der Gast entscheidet nie selbst: Seine Befehle sind Wünsche, der Host prüft sie (why_not) und schickt sie mit der
## Mitschrift an alle zurück.

const DGame = preload("res://scripts/dorf/d_game.gd")
const DReplica = preload("res://scripts/dorf/d_replica.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const Res = preload("res://scripts/core/res.gd")
const Tempo = preload("res://scripts/core/tempo.gd")

## So viele Zeitschritte liegen zwischen zwei Prüfsummen.
const CHECK_EVERY := 25
## Wunsch eines Gastes: den ganzen Stand neu schicken (sein Abbild weicht ab).
const RESYNC := "resync"
const ERR_NOT_YOU := "Das ist nicht dein Platz."
const ERR_NO := "Das geht gerade nicht."
const ERR_BAD := "Ungültige Angaben"
## Befehle, die ein Gast wünschen darf (alle Befehle des Regelkerns).
const COMMANDS: Array[String] = ["send", "recall", "build", "train", "enlist", "rally", "home", "offer", "accept", "withdraw",
	"cancel", "decor", "path", "raze"]

var game: DGame
var _seq := 0
var _checked := 0


func _init(g: DGame = null) -> void:
	game = g
	if game != null and game.journal == null:
		# Der Host rechnet ab jetzt mit genau den Zahlen, die der Gast aus dem Text liest (sonst wichen die letzten
		# Stellen der Kommazahlen ab und mit ihnen nach und nach die Wege der Insulaner).
		game.from_dict(game.cfg, NetArchipel.unpack(NetArchipel.pack(game.to_dict())))
		game.journal = []


## Die Ereignisse entstehen beim Gast selbst (er spielt nach): Sie gehen nicht über die Leitung.
func wants_events() -> bool:
	return false


# ---------------------------------------------------------------- Wünsche

func check(_seat: int, a: String, args: Array) -> String:
	if a == RESYNC:
		return "" if args.is_empty() else ERR_BAD
	return "" if a in COMMANDS and args.size() <= 8 else ERR_BAD


func may(seat: int, _a: String) -> String:
	if seat < 0 or seat >= game.players.size():
		return ERR_NOT_YOU
	return ""


## Wunsch prüfen und ausführen: {ok, err}. Der Befehl steht danach in der Mitschrift und geht so an alle.
func apply(seat: int, a: String, args: Array) -> Dictionary:
	var no := may(seat, a)
	if no == "":
		no = check(seat, a, args)
	if no != "":
		return {"ok": false, "err": no}
	if a == RESYNC:
		return {"ok": true, "err": "", "resync": true}
	var ok := game.cmd(seat, a, args)
	return {"ok": ok, "err": "" if ok else ERR_NO}


# ---------------------------------------------------------------- Mitschrift

## Was seit dem letzten Mal geschah; leert die Mitschrift.
func snap() -> Dictionary:
	var ops: Array = game.journal
	game.journal = []
	if not ops.is_empty() and game.tick - _checked >= CHECK_EVERY:
		_checked = game.tick
		ops.append(["h", game.tick, game.checksum()])
	_seq += ops.size()
	return {"ops": ops, "at": _seq, "rate": roundi(Tempo.rate() * 1000.0)}


func change_hash(s: Dictionary) -> int:
	return int(s.at)


func state_for(s: Dictionary, _seat: int, _open: bool) -> Dictionary:
	return {"ops": s.ops, "rate": s.rate}


func event_for(_kind: String, _data: Dictionary, _seat: int, _open: bool) -> Dictionary:
	return {}


func full_for(_seat: int, _open: bool) -> Dictionary:
	return full_of(game)


static func full_of(g: DGame) -> Dictionary:
	return {"mode": "dorf", "state": NetArchipel.pack(g.to_dict())}


# ---------------------------------------------------------------- Abbild beim Gast

## Abbild aus dem Anfangsstand des Hosts: [Abbild, ""] oder [null, Fehler].
static func mirror_from(st: Dictionary) -> Array:
	var bad := "Ungültige Nachricht vom Host."
	if str(st.get("mode", "")) != "dorf" or not st.get("state") is Dictionary:
		return [null, bad]
	var cfg := DGame.load_config()
	if cfg.is_empty():
		return [null, "Konfiguration fehlerhaft."]
	var d := NetArchipel.unpack(st.state)
	var g: DReplica = DReplica.new()
	if not state_ok(cfg, d) or not g.from_dict(cfg, d):
		return [null, "Ungültiger Spielzustand vom Host."]
	return [g, ""]


static func _num(v) -> bool:
	return v is int or v is float


## Hat jedes Feld, das from_dict liest, die richtige Art? (Ein fremder Host soll den Gast nicht zum Absturz bringen.)
static func _fields(d, nums: Array, texts: Array) -> bool:
	if not d is Dictionary:
		return false
	for k in nums:
		if not _num(d.get(k)):
			return false
	for k in texts:
		if not d.get(k) is String:
			return false
	return true


static func state_ok(cfg: Dictionary, d: Dictionary) -> bool:
	if d.is_empty() or not d.get("players") is Array or d.players.size() < 1 or d.players.size() > 8:
		return false
	for k in ["patches", "nodes", "buildings", "islanders"]:
		if not d.get(k) is Array or d[k].size() > 20000:
			return false
	for pl in d.players:
		if not _fields(pl, ["sx", "sz"], ["people"]) or str(pl.people).length() > 32:
			return false
		if not pl.get("res") is Array or pl.res.size() != Res.COUNT:
			return false
		for r in pl.res:
			if not _num(r):
				return false
		if pl.has("offer") and not pl.offer is Array:
			return false
	if d.has("karte") and (not d.karte is String or str(d.karte).length() > 32):
		return false
	for pt in d.patches:
		if not _fields(pt, ["x", "z", "r"], ["kind"]):
			return false
	for nd in d.nodes:
		if not _fields(nd, ["x", "z", "left", "var"], ["kind"]):
			return false
	for b in d.buildings:
		if not _fields(b, ["id", "p", "x", "z", "rot", "work", "queue", "train"], ["type"]) or not b.get("done") is bool:
			return false
	for i in d.islanders:
		if not _fields(i, ["id", "p", "x", "z", "t", "res", "n", "w", "hx", "hz"], ["task", "tk", "st"]) or not i.get("quit") is bool:
			return false
	for piece in d.get("decor", []):
		if not _fields(piece, ["id", "p", "x", "z", "rot"], ["type"]):
			return false
	if not d.get("decor", []) is Array or not d.get("paths", []) is Array:
		return false
	return true
