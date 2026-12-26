extends RefCounted
## Nachrichtenformat des Online-Spiels: JSON-Text mit einfachen Daten (Zahlen, Text, Listen, Wörterbücher).
## Es wird nie ein Objekt oder Code aus dem Netz erzeugt (kein bytes_to_var, kein str_to_var). Jede Nachricht
## hat eine Größengrenze; Nachrichten der Gäste werden zusätzlich Feld für Feld geprüft (check_client).

## 3: Nachrichten ab 200 Bytes gepackt (NetLink._pack). 4: Zustellsicherung über dem Transport (net_sicher.gd).
## 5: Chat im Dorf (net_chat.gd, Nachricht "chat"): Ein alter Host hätte einen neuen Gast beim ersten Satz getrennt.
const VERSION := 5
## Partie: So oft fragt der Gast nach (ping), und so lange darf von der Gegenseite nichts kommen, bevor es „hakt“.
const PING_MS := 1000
const STALL_MS := 3000
## Kennung des unverschlüsselten ersten Pakets (danach ist alles verschlüsselt).
const MAGIC := "IVO1"
## Größte Nachricht eines Gastes (Aktionen sind winzig) und des Hosts (Spielzustand, mehrere Schritte).
const MAX_CLIENT_BYTES := 2048
const MAX_HOST_BYTES := 512 * 1024
const MAX_DEPTH := 12
const MAX_NODES := 60000
const MAX_NAME := 24
## Längste Chatzeile auf der Leitung (Zeichen); net_chat.gd kürzt vorher auf 120.
const MAX_CHAT := 200
const RES_COUNT := 5

## Aktionen, die ein Gast wünschen darf: Name -> Prüfer der Argumente.
## Was ein Gast in der Lobby darf: Volk wechseln, bereit melden/lösen, Volk direkt wählen.
const LOBBY_CMDS: Array = ["left", "right", "accept", "back", "pick"]
const ACTIONS: Array[String] = [
	"place_setup_settlement", "place_setup_road", "roll", "discard", "move_storm", "steal",
	"build_road", "build_settlement", "build_city", "buy_dev", "bank_trade", "propose_trade",
	"respond_trade", "cancel_trade", "play_dev", "build_free_road", "finish_free_roads", "use_ability", "buy_ability_level", "end_turn", "undo",
]
const DEV_TYPES: Array[String] = ["guard", "road_building", "discovery", "monopoly"]


static func encode(msg: Dictionary) -> PackedByteArray:
	return JSON.stringify(msg).to_utf8_buffer()


## Bytes -> Nachricht ({} bei allem, was nicht passt: zu groß, kein JSON, kein Wörterbuch, zu tief, ohne "t").
## Nachrichten bis zur Größe einer Gast-Nachricht müssen gültiges UTF-8 ohne Nullzeichen sein: Sonst ersetzt die
## Engine Zeichen still und schreibt je Nachricht eine Fehlerzeile ins Log (große Spielstände des Hosts: ohne Prüfung).
static func decode(data: PackedByteArray, max_bytes: int) -> Dictionary:
	if data.is_empty() or data.size() > max_bytes:
		return {}
	if data.size() <= MAX_CLIENT_BYTES and not utf8_ok(data):
		return {}
	var text := data.get_string_from_utf8()
	if text == "":
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var count := [0]
	var out = _normal(json.data, 0, count)
	if not out is Dictionary or not out.get("t") is String:
		return {}
	return out


## Gültiges UTF-8 ohne Nullzeichen (kürzeste Form, keine Ersatzhälften, höchstens U+10FFFF).
static func utf8_ok(data: PackedByteArray) -> bool:
	var i := 0
	var n := data.size()
	while i < n:
		var b := data[i]
		if b < 0x80:
			if b == 0:
				return false
			i += 1
			continue
		var more := 0
		var lo := 0x80
		var hi := 0xbf
		if b >= 0xc2 and b <= 0xdf:
			more = 1
		elif b >= 0xe0 and b <= 0xef:
			more = 2
			if b == 0xe0:
				lo = 0xa0
			elif b == 0xed:
				hi = 0x9f
		elif b >= 0xf0 and b <= 0xf4:
			more = 3
			if b == 0xf0:
				lo = 0x90
			elif b == 0xf4:
				hi = 0x8f
		else:
			return false
		if i + more >= n:
			return false
		for k in more:
			var c := data[i + 1 + k]
			if c < (lo if k == 0 else 0x80) or c > (hi if k == 0 else 0xbf):
				return false
		i += more + 1
	return true


## JSON kennt nur Kommazahlen und Text-Schlüssel: ganze Zahlen und Zahl-Schlüssel wiederherstellen.
## Liefert null, wenn die Daten zu tief oder zu groß sind.
static func _normal(v, depth: int, count: Array):
	count[0] += 1
	if depth > MAX_DEPTH or count[0] > MAX_NODES:
		return null
	if v is float:
		if is_nan(v) or is_inf(v):
			return null
		return int(v) if v == floorf(v) and absf(v) < 9.0e15 else v
	if v is Array:
		var out: Array = []
		for x in v:
			var n = _normal(x, depth + 1, count)
			if n == null and x != null:
				return null
			out.append(n)
		return out
	if v is Dictionary:
		var out := {}
		for k in v:
			var n = _normal(v[k], depth + 1, count)
			if n == null and v[k] != null:
				return null
			var key = k
			if k is String and k.is_valid_int() and k.length() <= 9:
				key = int(k)
			out[key] = n
		return out
	if v is String or v is bool or v == null:
		return v
	return null


static func _is_int(v, lo: int, hi: int) -> bool:
	return v is int and v >= lo and v <= hi


static func _is_res_list(v) -> bool:
	if not v is Array or v.size() != RES_COUNT:
		return false
	for x in v:
		if not _is_int(x, 0, 99):
			return false
	return true


## Prüft eine Nachricht eines Gastes. "" = in Ordnung, sonst der Grund (die Verbindung wird dann getrennt).
static func check_client(msg: Dictionary) -> String:
	match str(msg.get("t", "")):
		"join":
			if not _is_int(msg.get("v"), 0, 9999):
				return "Version fehlt"
			if not msg.get("name") is String or msg.name.length() > MAX_NAME:
				return "Name ungültig"
			if not msg.get("token", "") is String or str(msg.get("token", "")).length() > 64:
				return "Kennung ungültig"
			return ""
		"lobby":
			if not msg.get("cmd") in LOBBY_CMDS:
				return "Befehl ungültig"
			if not _is_int(msg.get("v", 0), 0, 64):
				return "Volk ungültig"
			return ""
		"act":
			if not _is_int(msg.get("id"), 0, 1 << 30):
				return "Nummer fehlt"
			if not msg.get("a") is String or not msg.get("args") is Array:
				return "Aktion fehlt"
			return check_action(msg.a, msg.args)
		"do":
			# Archipel: Die Aktionen kennt der Regelkern (NetArchipel prüft Name und Angaben); hier nur die Form.
			if not _is_int(msg.get("id"), 0, 1 << 30):
				return "Nummer fehlt"
			var a = msg.get("a")
			if not a is String or a.length() < 1 or a.length() > 40 or not a.is_valid_ascii_identifier():
				return "Aktion fehlt"
			if not msg.get("args") is Array or msg.args.size() > 8:
				return "Aktion fehlt"
			return ""
		"ptr":
			# Zeiger des Spielers am Zug (NetPointer): Art der Auswahl und Stelle, sonst nichts.
			var k = msg.get("k")
			if msg.size() != 3 or not k is String or not k in ["", "vertex", "edge", "hex"] or not _is_int(msg.get("i"), -1, 100000):
				return "Zeiger ungültig"
			return ""
		"chat":
			# Chatzeile (net_chat.gd): nur Text, nicht zu lang. Säubern und Drossel macht der Host.
			var m = msg.get("m")
			if msg.size() != 2 or not m is String or (m as String).length() < 1 or (m as String).length() > MAX_CHAT:
				return "Chat ungültig"
			return ""
		"ping":
			return "" if _is_int(msg.get("n", 0), 0, 1 << 30) else "Ping ungültig"
		"bye":
			return ""
	return "Unbekannte Nachricht"


## Prüft Name und Argumente einer Aktion (Typen und Wertebereiche; ob sie erlaubt ist, entscheidet der Regelkern).
static func check_action(a: String, args: Array) -> String:
	if not a in ACTIONS:
		return "Unbekannte Aktion"
	var ok := false
	match a:
		"roll", "buy_dev", "buy_ability_level", "finish_free_roads", "end_turn", "undo", "cancel_trade":
			ok = args.is_empty()
		"place_setup_settlement", "place_setup_road", "move_storm", "build_road", "build_settlement", "build_city", "build_free_road":
			ok = args.size() == 1 and _is_int(args[0], 0, 100000)
		"steal":
			ok = args.size() == 1 and _is_int(args[0], 0, 7)
		"discard":
			ok = args.size() == 1 and _is_res_list(args[0])
		"bank_trade":
			ok = args.size() == 2 and _is_int(args[0], 0, RES_COUNT - 1) and _is_int(args[1], 0, RES_COUNT - 1)
		"propose_trade":
			ok = args.size() == 3 and _is_int(args[0], 0, 7) and _is_res_list(args[1]) and _is_res_list(args[2])
		"respond_trade":
			# [annehmen] oder [annehmen, Nummer des Angebots] (dann gilt die Antwort nur für genau dieses).
			ok = args.size() in [1, 2] and args[0] is bool and (args.size() == 1 or _is_int(args[1], 0, 1 << 30))
		"play_dev":
			ok = args.size() == 2 and args[0] is String and args[0] in DEV_TYPES and args[1] is Dictionary and _dev_args_ok(args[0], args[1])
		"use_ability":
			ok = args.size() == 1 and args[0] is Dictionary and _ability_args_ok(args[0])
	return "" if ok else "Ungültige Angaben"


static func _dev_args_ok(type: String, d: Dictionary) -> bool:
	match type:
		"discovery":
			var picks = d.get("res")
			if d.size() != 1 or not picks is Array or picks.size() != 2:
				return false
			return _is_int(picks[0], 0, RES_COUNT - 1) and _is_int(picks[1], 0, RES_COUNT - 1)
		"monopoly":
			return d.size() == 1 and _is_int(d.get("res"), 0, RES_COUNT - 1)
	return d.is_empty()


static func _ability_args_ok(d: Dictionary) -> bool:
	for k in d:
		if not k in ["give", "get", "victim"]:
			return false
	if d.has("give") and not _is_int(d.give, 0, RES_COUNT - 1):
		return false
	if d.has("get") and not _is_int(d.get("get"), 0, RES_COUNT - 1):
		return false
	if d.has("victim") and not _is_int(d.victim, 0, 7):
		return false
	return true
