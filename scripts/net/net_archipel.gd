extends RefCounted
## Archipel online: Aktionen und Zustand gehen allgemein über die Leitung, keine Regel ist einzeln verdrahtet.
##
## Aktionen: Jede Methode des Regelkerns (a_game.gd), zu der es ein „can_…“ gibt (build_road / can_build_road),
## ist eine Aktion, dazu die wenigen ohne ein solches Gegenstück (EXTRA). Ihre Angaben werden aus der
## Signatur geprüft: Typ und – nach dem Namen der Angabe – der gültige Bereich (LIMITS). Eine neue Regel mit
## „can_…“ läuft damit von selbst online.
## Zustand: alle Felder des Regelkerns außer Karte, Zufall und Seed (SKIP). Die Karte geht einmal zum Start
## hinaus; was im Nebel liegt, kennt der Gast nicht (Gelände und Zahl erst, wenn das Feld aufgedeckt ist).
## Der Gast entscheidet nie selbst: Sein Spiegel (mirror_script) schickt jede Aktion an den Host, ohne auf die
## Antwort zu warten; der Zustand des Hosts gilt. Nur reine Lagerrechnungen ohne Zufall und Nebel (PREDICT) rechnet
## der Spiegel sofort selbst vor, damit Werkbank und Bank ohne Verzögerung antworten.

const AGame = preload("res://scripts/archipel/a_game.gd")
const Board = preload("res://scripts/archipel/a_board.gd")

## Aktionen ohne „can_…“-Gegenstück.
const EXTRA: Array[String] = ["roll", "move_storm", "end_turn", "uncraft"]
## Nie über die Leitung: Der Tausch zwischen Spielern braucht die Zustimmung des anderen (a_net_desk.gd).
const DENY: Array[String] = ["player_trade", "roll_with", "draw_dice", "setup", "from_dict"]
## Handel zwischen Spielern (a_net_desk.gd): Name -> darf nur der Spieler am Zug.
const DESK := {"trade_offer": true, "trade_answer": false, "trade_counter": true, "trade_cancel": true}
## Aktionen, die der Spiegel des Gastes sofort selbst vorhersagt (still, ohne Ereignisse): Sie verschieben nur
## Waren im eigenen Lager nach Regeln, die der Gast vollständig kennt. Der Host prüft und bestätigt sie wie jede
## andere; lehnt er ab, gilt wieder sein letzter Stand.
const PREDICT: Array[String] = ["craft", "uncraft", "bank_trade"]
## Felder des Regelkerns, die nie hinausgehen.
const SKIP: Array[String] = ["cfg", "rules", "board", "rng", "seed_value"]
## Gelände eines Felds im Nebel beim Gast.
const FOG := "fog"
const ERR_NOT_YOU := "Du bist gerade nicht dran."
const ERR_NO := "Das geht gerade nicht."
const ERR_BAD := "Ungültige Angaben"
const MAX_STATE_BYTES := 4 * 1024 * 1024
## Antwort: gilt für die Leitung als Fehlschlag.
const NO_REPLY := "Keine Verbindung zum Host."

static var _actions := {}
static var _fields: Array = []
static var _mirror: GDScript = null

var game: AGame
## Handel zwischen Spielern (nur am Host).
var desk = null
## Belege dieses Zugs (Rückgaben von Aktionen): Nur ein solcher Beleg darf als Angabe zurückkommen.
var _receipts: Array = []
var _receipt_turn := -1


func _init(g: AGame = null) -> void:
	game = g


# ---------------------------------------------------------------- Aktionen

## Alle Aktionen: Name -> {args: [[Name, Typ]], need (Angaben ohne Vorgabewert), ret (Typ)}.
static func actions() -> Dictionary:
	if not _actions.is_empty():
		return _actions
	var by := {}
	for m in (AGame as Script).get_script_method_list():
		by[str(m.name)] = m
	for n in by:
		var m: Dictionary = by[n]
		if n.begins_with("_") or n.begins_with("can_") or n.ends_with("_block") or DENY.has(n) or int(m.flags) & METHOD_FLAG_STATIC:
			continue
		if not _has_check(by, n) and not EXTRA.has(n):
			continue
		var args: Array = []
		for a in m.args:
			args.append([str(a.name), int(a.type)])
		_actions[n] = {"args": args, "need": args.size() - (m.default_args as Array).size(), "ret": int(m["return"].type),
			"defaults": m.default_args}
	return _actions


## Gibt es zur Methode n eine Prüfung im Regelkern? Entweder can_<n> oder ein Hinderungsgrund <n>_block bzw.
## <Stamm>_block, wenn n auf _<Stamm> endet (set_sail -> sail_block).
static func _has_check(by: Dictionary, n: String) -> bool:
	if by.has("can_" + n) or by.has(n + "_block"):
		return true
	for other in by:
		var o := str(other)
		if o.ends_with("_block") and n.ends_with("_" + o.trim_suffix("_block")):
			return true
	return false


## Größter erlaubter Wert + 1 für eine Zahl-Angabe dieses Namens; -1: Name unbekannt.
static func limit_of(g: AGame, n: String) -> int:
	if n == "p":
		return g.players.size()
	if n == "ei" or n.contains("edge"):
		return g.board.edges.size()
	if n == "vi" or n.ends_with("_v") or n.contains("vertex"):
		return g.board.vertices.size()
	if n == "hi" or n.contains("hex"):
		return g.board.hexes.size()
	if n == "s" or n.contains("slot"):
		return AGame.SLOTS_PER_HEX
	if n == "island" or n == "isl":
		return g.board.islands.size()
	if n in ["ware", "give", "get", "good", "raw", "res"]:
		return AGame.GOODS
	return -1


static func _goods_ok(v) -> bool:
	if not v is Array or v.size() > 16:
		return false
	for x in v:
		if not x is int or x < 0 or x > 999:
			return false
	return true


## Prüft die Angaben einer Aktion (Typen, Bereiche, Belege). "" oder der Grund.
func check(seat: int, a: String, args: Array) -> String:
	var all := actions()
	if not all.has(a):
		return "Unbekannte Aktion"
	var info: Dictionary = all[a]
	if args.size() < int(info.need) or args.size() > info.args.size():
		return ERR_BAD
	for i in args.size():
		var n := str(info.args[i][0])
		var v = args[i]
		match int(info.args[i][1]):
			TYPE_INT:
				if not v is int:
					return ERR_BAD
				if n == "p":
					if v != seat:
						return ERR_BAD
					continue
				var lim := limit_of(game, n)
				if v < 0 or v >= (lim if lim >= 0 else 10):
					return ERR_BAD
			TYPE_BOOL:
				if not v is bool:
					return ERR_BAD
			TYPE_ARRAY:
				if not _goods_ok(v):
					return ERR_BAD
			TYPE_DICTIONARY:
				if not v is Dictionary or not _receipts.has(v):
					return ERR_BAD
			TYPE_STRING:
				if not v is String or v.length() > 24 or not v.is_valid_ascii_identifier():
					return ERR_BAD
			_:
				return ERR_BAD
	return ""


## Darf Platz seat Aktion a jetzt wünschen? "" oder der Grund.
func may(seat: int, a: String) -> String:
	if seat < 0 or seat >= game.players.size():
		return ERR_NOT_YOU
	if game.phase == AGame.Phase.GAME_OVER:
		return "Die Partie ist vorbei."
	if DESK.has(a):
		return "" if not DESK[a] or seat == game.current else ERR_NOT_YOU
	return "" if seat == game.current else ERR_NOT_YOU


## Aktion prüfen und ausführen: {ok, err, ret}. ret ist die Rückgabe des Regelkerns (true oder ein Beleg).
func apply(seat: int, a: String, args: Array) -> Dictionary:
	var no := may(seat, a)
	if no != "":
		return {"ok": false, "err": no}
	if DESK.has(a):
		var done: bool = desk != null and desk.act(seat, a, args)
		return {"ok": done, "err": "" if done else ERR_NO, "ret": done}
	if _receipt_turn != game.turn:
		_receipt_turn = game.turn
		_receipts.clear()
	var bad := check(seat, a, args)
	if bad != "":
		return {"ok": false, "err": bad}
	var r = game.callv(a, args)
	var ok: bool = (r is bool and r) or (r is Dictionary and not r.is_empty())
	if not ok:
		return {"ok": false, "err": ERR_NO}
	for v in args:
		if v is Dictionary:
			_receipts.erase(v)
	if r is Dictionary:
		_receipts.append(r.duplicate(true))
	return {"ok": true, "err": "", "ret": r}


# ---------------------------------------------------------------- Zustand

## Namen der Felder des Regelkerns, die übertragen werden.
static func fields() -> Array:
	if _fields.is_empty():
		for p in (AGame as Script).get_script_property_list():
			var n := str(p.name)
			if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not n.begins_with("_") and not SKIP.has(n):
				_fields.append(n)
	return _fields


## Tiefe Kopie aus einfachen Daten; alles andere (Objekte, Vektoren) wird zu null.
static func plain(v):
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = plain(v[k])
		return out
	if v is Array:
		var out: Array = []
		for x in v:
			out.append(plain(x))
		return out
	if v is int or v is float or v is bool or v is String or v == null:
		return v
	if v is StringName:
		return str(v)
	return null


## Zustand der Partie ohne Karte, Zufall und Seed. Dazu, was von der Karte aufgedeckt ist ("seen": Feld ->
## [Gelände, Zahl]), der Handelshafen, sobald sein Ufer offen liegt, und der Handel zwischen Spielern ("desk").
func snap() -> Dictionary:
	var d := {}
	for n in fields():
		d[n] = plain(game.get(n))
	var seen := {}
	for hi in game.visible:
		var h: Dictionary = game.board.hexes[hi]
		if h.land:
			seen[int(hi)] = [str(h.terrain), int(h.number)]
	d["seen"] = seen
	var tp: Dictionary = game.board.trade_port
	d["port"] = {"edge": int(tp.edge), "resource": int(tp.resource), "rate": int(tp.rate)} if not tp.is_empty() and game.port_visible() else {}
	d["desk"] = desk.state() if desk != null else {}
	return d


func change_hash(s: Dictionary) -> int:
	return s.hash()


## Zustand für die Leitung: fast nur Nullen und -1, also gepackt ({"z": Base64}).
static func pack(d: Dictionary) -> Dictionary:
	# Volle Genauigkeit: Der Aufbau rechnet mit den Wegpunkten seiner Insulaner weiter; gerundet liefe das Abbild
	# beim Gast (und der geladene Spielstand) nach einiger Zeit anders als die Partie.
	var raw := JSON.stringify(d, "", true, true).to_utf8_buffer()
	return {"z": Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE)), "n": raw.size()}


## Gegenstück zu pack: {} bei allem, was nicht passt.
static func unpack(d: Dictionary) -> Dictionary:
	if not d.get("z") is String or not d.get("n") is int or d.n <= 0 or d.n > MAX_STATE_BYTES:
		return {}
	var raw := Marshalls.base64_to_raw(d.z).decompress(d.n, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != d.n:
		return {}
	var json := JSON.new()
	if json.parse(raw.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return {}
	var out = _typed(json.data, 0)
	return out if out is Dictionary else {}


## JSON kennt nur Kommazahlen und Text-Schlüssel: ganze Zahlen und Zahl-Schlüssel wiederherstellen.
static func _typed(v, depth: int):
	if depth > 12:
		return null
	if v is float:
		return int(v) if v == floorf(v) and absf(v) < 9.0e15 else v
	if v is Array:
		var out: Array = []
		for x in v:
			out.append(_typed(x, depth + 1))
		return out
	if v is Dictionary:
		var out := {}
		for k in v:
			out[int(k) if k is String and k.is_valid_int() and k.length() <= 9 else k] = _typed(v[k], depth + 1)
		return out
	return v


func state_for(s: Dictionary, _seat: int, _open: bool) -> Dictionary:
	return pack(s)


func event_for(_kind: String, data: Dictionary, _seat: int, _open: bool) -> Dictionary:
	return plain(data)


## Anfangszustand für einen Gast: Karte ohne das, was im Nebel liegt, und der Zustand.
func full_for(_seat: int, _open: bool) -> Dictionary:
	var b: Board = game.board
	var land: Array = []
	for h in b.hexes:
		if h.land:
			land.append([int(h.coord.x), int(h.coord.y), int(h.island), str(h.kind)])
	var isl: Array = []
	for i in b.islands:
		isl.append({"kind": str(i.kind), "home_of": int(i.home_of), "anchor": [int(i.anchor.x), int(i.anchor.y)],
			"strength": int(i.strength), "missing": int(i.missing), "owner": int(i.get("owner", -1))})
	return {"mode": "archipel", "board": {"radius": b.radius, "land": land, "islands": isl}, "state": pack(snap())}


# ---------------------------------------------------------------- Spiegel beim Gast

## Karte beim Gast aus den Angaben des Hosts. Liefert die Karte oder null.
static func board_from(d) -> Board:
	if not d is Dictionary or not d.get("radius") is int or d.radius < 1 or d.radius > 20:
		return null
	if not d.get("land") is Array or not d.get("islands") is Array or d.islands.size() > 64:
		return null
	var b := Board.new()
	b.radius = d.radius
	for i in d.islands:
		if not i is Dictionary or not i.get("anchor") is Array or i.anchor.size() != 2 or not i.anchor[0] is int or not i.anchor[1] is int:
			return null
		b.islands.append({"id": b.islands.size(), "kind": str(i.get("kind", "")), "home_of": int(i.get("home_of", -1)), "hexes": [],
			"anchor": Vector2i(i.anchor[0], i.anchor[1]), "strength": int(i.get("strength", -1)), "missing": int(i.get("missing", -1)),
			"owner": int(i.get("owner", -1))})
	var land := {}
	for e in d.land:
		if not e is Array or e.size() != 4 or not e[0] is int or not e[1] is int or not e[2] is int or not e[3] is String:
			return null
		if e[2] < 0 or e[2] >= b.islands.size() or not e[3] in ["home", "main", "market", "islet"]:
			return null
		land[Vector2i(e[0], e[1])] = e
	for q in range(-b.radius, b.radius + 1):
		for r in range(-b.radius, b.radius + 1):
			var c := Vector2i(q, r)
			if Board.hex_distance(c) > b.radius:
				continue
			var e = land.get(c)
			b.hex_at[c] = b.hexes.size()
			b.hexes.append({"coord": c, "pos": Board.hex_center(c), "land": e != null, "vertices": [],
				"terrain": FOG if e != null else "sea", "number": 0, "island": int(e[2]) if e != null else -1,
				"kind": str(e[3]) if e != null else "sea"})
			if e != null:
				b.islands[int(e[2])].hexes.append(b.hexes.size() - 1)
				land.erase(c)
	if not land.is_empty() or not b.hex_at.has(Vector2i.ZERO) or not b.hexes[b.hex_at[Vector2i.ZERO]].land:
		return null
	b.market_hex = b.hex_at[Vector2i.ZERO]
	b._build_topology()
	b.vertex_island.resize(b.vertices.size())
	for vi in b.vertices.size():
		b.vertex_island[vi] = -1
		for hi in b.vertices[vi].hexes:
			if b.hexes[hi].land:
				b.vertex_island[vi] = int(b.hexes[hi].island)
	return b


## Klasse des Spiegels: der Regelkern, in dem jede Aktion an den Host geht (rpc) statt selbst zu rechnen.
static func mirror_script() -> GDScript:
	if _mirror != null:
		return _mirror
	var names := {TYPE_INT: "int", TYPE_BOOL: "bool", TYPE_ARRAY: "Array", TYPE_DICTIONARY: "Dictionary", TYPE_STRING: "String", TYPE_FLOAT: "float"}  # i18n: aus
	var src := "extends \"res://scripts/archipel/a_game.gd\"\n"  # i18n: aus
	src += "var rpc := Callable()\nvar desk := {}\n"  # i18n: aus
	src += "func apply_state(d: Dictionary) -> bool:\n\treturn load(\"res://scripts/net/net_archipel.gd\").apply_state(self, d)\n"  # i18n: aus
	src += "func emit_event(kind: String, data: Dictionary) -> void:\n\tevent.emit(kind, data)\n"  # i18n: aus
	var all := actions()
	for n in all:
		var info: Dictionary = all[n]
		var parts: Array = []
		var use: Array = []
		for i in info.args.size():
			var a: Array = info.args[i]
			var part: String = str(a[0])
			if names.has(a[1]):
				part += ": " + str(names[a[1]])  # i18n: aus
			if i >= int(info.need):
				part += " = " + var_to_str(info.defaults[i - int(info.need)])  # i18n: aus
			parts.append(part)
			use.append(str(a[0]))
		var ret := int(info.ret)
		var tail: String = (" -> " + str(names[ret])) if names.has(ret) else ""  # i18n: aus
		src += "func %s(%s)%s:\n" % [n, ", ".join(parts), tail]  # i18n: aus
		if PREDICT.has(n):
			# Vorhersage: erst selbst rechnen (ohne Ereignisse, die kommen mit der Antwort), nur Machbares schicken.
			src += "\tif not rpc.is_valid():\n\t\treturn %s\n" % ("{}" if ret == TYPE_DICTIONARY else "false")  # i18n: aus
			src += "\tset_block_signals(true)\n\tvar mine = super(%s)\n\tset_block_signals(false)\n" % ", ".join(use)  # i18n: aus
			src += "\tif mine:\n\t\trpc.call(\"%s\", [%s], mine)\n\treturn mine\n" % [n, ", ".join(use)]  # i18n: aus
			continue
		src += "\tvar r = rpc.call(\"%s\", [%s], null) if rpc.is_valid() else null\n" % [n, ", ".join(use)]  # i18n: aus
		match ret:
			TYPE_BOOL:
				src += "\treturn r is bool and r\n"  # i18n: aus
			TYPE_DICTIONARY:
				src += "\treturn r if r is Dictionary else {}\n"  # i18n: aus
			TYPE_INT:
				src += "\treturn r if r is int else 0\n"  # i18n: aus
			_:
				src += "\treturn r\n"  # i18n: aus
	var s := GDScript.new()
	s.source_code = src
	if s.reload() != OK:
		push_error("Archipel online: Spiegel lässt sich nicht bauen")
		return null
	_mirror = s
	return s


## Spiegel der Partie aus dem Anfangszustand des Hosts: [Spiegel, ""] oder [null, Fehler].
static func mirror_from(st: Dictionary) -> Array:
	var bad := "Ungültige Nachricht vom Host."
	var b := board_from(st.get("board"))
	var state = st.get("state")
	if b == null or not state is Dictionary:
		return [null, bad]
	var d := unpack(state)
	var pl = d.get("players")
	if not pl is Array or pl.size() < 2 or pl.size() > 8:
		return [null, bad]
	var script := mirror_script()
	if script == null:
		return [null, "Konfiguration fehlerhaft."]
	var g = script.new()
	g.cfg = AGame.config_for(AGame.load_config(), pl.size())
	g.rules = g.cfg.get("rules", {})
	if g.cfg.is_empty():
		return [null, "Konfiguration fehlerhaft."]
	g.board = b
	g.village.resize(b.vertices.size())
	g.harbor.resize(b.vertices.size())
	g.road.resize(b.edges.size())
	for hi in b.hexes.size():
		g.slots.append([])
	if not apply_state(g, state):
		return [null, "Ungültiger Spielzustand vom Host."]
	return [g, ""]


static func _same_kind(a, b) -> bool:
	return typeof(a) == typeof(b) or (a is Array and b is Array) or ((a is int or a is float) and (b is int or b is float))


## Zustand vom Host in den Spiegel übernehmen. false, wenn er nicht zur Partie passt (dann nichts geändert).
static func apply_state(g, packed: Dictionary) -> bool:
	var d := unpack(packed)
	if d.is_empty():
		return false
	var b: Board = g.board
	for n in fields():
		if not d.has(n) or not _same_kind(d[n], g.get(n)):
			return false
	var pl: Array = d.players
	if pl.is_empty() or (not g.players.is_empty() and pl.size() != g.players.size()):
		return false
	for p in pl.size():
		var e = pl[p]
		if not e is Dictionary or not e.get("stock") is Array or e.stock.size() != AGame.GOODS or not e.get("people") is String:
			return false
		for k in ["routes", "posts"]:
			if not e.get(k) is Dictionary:
				return false
		if not e.get("home") is int or e.home < 0 or e.home >= b.islands.size() or not e.get("monument") is int:
			return false
	if d.village.size() != b.vertices.size() or d.harbor.size() != b.vertices.size() or d.road.size() != b.edges.size() \
			or d.slots.size() != b.hexes.size():
		return false
	for row in d.slots:
		if not row is Array:
			return false
	if d.current < 0 or d.current >= pl.size() or d.phase < 0 or d.phase > AGame.Phase.GAME_OVER or d.winner >= pl.size():
		return false
	if d.storm_hex < 0 or d.storm_hex >= b.hexes.size() or not d.dice is Array or d.dice.size() != 2:
		return false
	var seen = d.get("seen", {})
	if not seen is Dictionary:
		return false
	for hi in seen:
		var e = seen[hi]
		if not hi is int or hi < 0 or hi >= b.hexes.size() or not b.hexes[hi].land or not e is Array or e.size() != 2 \
				or not e[0] is String or not e[1] is int or not (e[0] == "market" or e[0] == Board.HOME_TERRAIN or Board.RES_TERRAIN.has(e[0])):
			return false
	for n in fields():
		var cur = g.get(n)
		if cur is Array and cur.is_typed():
			var a: Array = cur.duplicate()
			a.assign(d[n])
			g.set(n, a)
		else:
			g.set(n, d[n])
	for hi in seen:
		b.hexes[hi].terrain = str(seen[hi][0])
		b.hexes[hi].number = int(seen[hi][1])
	var port = d.get("port", {})
	b.trade_port = {}
	if port is Dictionary and port.get("edge") is int and port.edge >= 0 and port.edge < b.edges.size():
		b.set_trade_port(port.edge, int(port.get("resource", -1)), int(port.get("rate", 3)))
	var desk = d.get("desk", {})
	g.desk = desk if desk is Dictionary else {}
	return true
