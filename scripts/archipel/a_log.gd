extends RefCounted
## Protokollzeilen des Archipel-Modus für das gemeinsame Protokoll oben rechts (hud.add_log, Verlauf mit V).
## Aufbau der Sätze wie im klassischen Spiel (game_screen._on_event).

const AGame = preload("res://scripts/archipel/a_game.gd")
const AGains = preload("res://scripts/archipel/a_gains.gd")
const I18n = preload("res://scripts/core/i18n.gd")

const BUILT := {
	"road": "einen Weg", "village": "ein Dorf", "prod": "ein Ertragsgebäude", "workshop": "eine Werkstatt",
	"upgrade": "einen Ausbau", "harbor": "einen Hafen", "ship": "ein Schiff", "cross": "ein Dorf in der Ferne",
	"post": "einen Handelsposten",
}


## Zeile zu einem Ereignis des Regelkerns: {text, player, kind} oder {} (kein Eintrag). name: Callable(p) -> Anzeigename.
static func line(g: AGame, kind: String, d: Dictionary, name: Callable, tr_obj: Object) -> Dictionary:
	var p := int(d.get("player", -1))
	var who: String = name.call(p) if p >= 0 else ""
	var text := ""
	var as_kind := kind
	match kind:
		"turn_started":
			text = I18n.fill("Zug %d: %s", [g.turn, who])
			as_kind = "turn"
		"rolled":
			text = I18n.fill("%s würfelt %d + %d = %d.", [who, int(d.a), int(d.b), int(d.sum)])
		"storm_moved":
			text = I18n.fill("%s versetzt den Sturm.", [who]) if p >= 0 else tr_obj.tr("Der Sturm zieht zum Marktplatz.")
		"provisioned":
			text = I18n.fill("%s lädt Proviant auf die Schiffe.", [who])
		"sail_set":
			text = I18n.fill("%s setzt ein Segel.", [who])
		"extra_build":
			text = I18n.fill("%s: 1 Quader gibt eine Bauaktion mehr.", [who])
		"merchant":
			text = I18n.fill("Pasch! Der Händler ist bei %s.", [who])
		"built":
			var what := str(d.get("what", ""))
			if what == "monument":
				text = I18n.fill("%s vollendet Stufe %d: %s!", [who, int(d.get("stage", 1)), tr_obj.tr(g.monument_name(p))])
			elif BUILT.has(what):
				text = I18n.fill("%s baut %s.", [who, tr_obj.tr(BUILT[what])])
		"demolished":
			text = I18n.fill("%s reißt %s ab.", [who, tr_obj.tr(BUILT["prod" if d.kind == "prod" else "workshop"])])
		"crafted":
			text = I18n.fill("%s stellt %d %s her.", [who, int(d.made), tr_obj.tr(AGame.NAMES[AGame.RAW + int(d.ware)])])
		"bank_trade":
			text = I18n.fill("%s tauscht %d %s gegen 1 %s.", [who, int(d.rate), tr_obj.tr(AGame.NAMES[int(d.give)]), tr_obj.tr(AGame.NAMES[int(d.get)])])
		"player_trade":
			text = I18n.fill("%s tauscht mit %s.", [who, name.call(int(d.other))])
		"revealed":
			if not bool(d.get("port", false)) and not (d.get("islands", []) as Array).is_empty():
				text = I18n.fill("%s entdeckt neues Land!", [who])
	return {"text": text, "player": p, "kind": as_kind} if text != "" else {}


## Zeilen dazu, was bei wem angekommen ist (gains aus AGains.of): im Lager, im fremden Hafen, verfallen.
static func gain_lines(kind: String, gains: Array, name: Callable, tr_obj: Object) -> Array:
	return gain_rows(kind, gains, name, tr_obj).map(func(r): return r.text)


## Wie gain_lines, dazu je Zeile die Zahlen fürs Band: [{text, tally = {head, gains: [{player, amounts}]}}].
static func gain_rows(kind: String, gains: Array, name: Callable, tr_obj: Object) -> Array:
	var now: Array[String] = []
	var wait: Array[String] = []
	var gone: Array[String] = []
	var nums := [[], [], []]
	var posts: Array[String] = []
	var post_nums: Array = []
	for e in gains:
		var post: Array = e.get("extra", {}).get(AGains.POST, AGame.empty()) if kind == "yield" else AGame.empty()
		if AGame.total(post) > 0:
			posts.append("%s: %s" % [name.call(int(e.player)), _goods(post, tr_obj)])
			post_nums.append({"player": int(e.player), "amounts": post.duplicate()})
			e = e.duplicate()
			e.stock = range(AGame.GOODS).map(func(i): return int(e.stock[i]) - int(post[i]))
		var there := AGame.empty()
		var lost: Array = e.lost.duplicate()
		for island in e.harbor:
			for i in AGame.GOODS:
				there[i] += int(e.harbor[island][i])
				lost[i] += int(e.harbor_lost[island][i])
		var k := 0
		for pair in [[now, e.stock], [wait, there], [gone, lost]]:
			if AGame.total(pair[1]) > 0:
				pair[0].append("%s: %s" % [name.call(int(e.player)), _goods(pair[1], tr_obj)])
				nums[k].append({"player": int(e.player), "amounts": (pair[1] as Array).duplicate()})
			k += 1
	var out: Array = []
	if kind == "yield":
		if not now.is_empty() or posts.is_empty():
			out.append({"text": tr_obj.tr("Ertrag: ") + ("; ".join(now) if not now.is_empty() else tr_obj.tr("nichts")), "tally": {"head": "Ertrag: ", "gains": nums[0]}})
		if not posts.is_empty():
			out.append({"text": tr_obj.tr("Posten: ") + "; ".join(posts), "tally": {"head": "Posten: ", "gains": post_nums}})
	elif kind in ["fleiss", "ship_arrived", "revealed"] and not now.is_empty():
		var head: String = {"fleiss": "Fleiß: ", "revealed": "Entdeckung: "}.get(kind, "Schiff: ")
		out.append({"text": tr_obj.tr(head) + "; ".join(now), "tally": {"head": head, "gains": nums[0]}})
	if not wait.is_empty():
		out.append({"text": tr_obj.tr("Wartet im Hafen: ") + "; ".join(wait), "tally": {"head": "Wartet im Hafen: ", "gains": nums[1]}})
	if not gone.is_empty():
		out.append({"text": tr_obj.tr("Lager voll, verfällt: ") + "; ".join(gone), "tally": {"head": "Lager voll, verfällt: ", "gains": nums[2]}})
	return out


## Zeile „Sturm: …“: was der Sturm auf seinem Feld verhindert hat (A-03), {} = nichts.
static func storm_row(d: Dictionary, name: Callable, tr_obj: Object) -> Dictionary:
	var by := {}
	for e in d.get("blocked", []):
		var p := int(e.player)
		if not by.has(p):
			by[p] = AGame.empty()
		by[p][int(e.good)] += int(e.n)
	if by.is_empty():
		return {}
	var parts: Array[String] = []
	var nums: Array = []
	for p in by:
		parts.append("%s: %s" % [name.call(p), _goods(by[p], tr_obj)])
		nums.append({"player": p, "amounts": by[p]})
	return {"text": tr_obj.tr("Sturm: ") + "; ".join(parts), "tally": {"head": "Sturm: ", "gains": nums}}


static func _goods(a: Array, tr_obj: Object) -> String:
	var parts: Array[String] = []
	for i in AGame.GOODS:
		if int(a[i]) > 0:
			parts.append("%d %s" % [int(a[i]), tr_obj.tr(AGame.NAMES[i])])
	return ", ".join(parts)
