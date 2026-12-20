extends RefCounted
## Protokollzeilen des Archipel-Modus für das gemeinsame Protokoll oben rechts (hud.add_log, Verlauf mit V).
## Aufbau der Sätze wie im klassischen Spiel (game_screen._on_event).

const AGame = preload("res://scripts/archipel/a_game.gd")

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
			text = tr_obj.tr("Zug %d: %s") % [g.turn, who]
			as_kind = "turn"
		"rolled":
			text = tr_obj.tr("%s würfelt %d + %d = %d.") % [who, int(d.a), int(d.b), int(d.sum)]
		"storm_moved":
			text = tr_obj.tr("%s versetzt den Sturm.") % who if p >= 0 else tr_obj.tr("Der Sturm zieht zum Marktplatz.")
		"provisioned":
			text = tr_obj.tr("%s lädt Proviant auf die Schiffe.") % who
		"sail_set":
			text = tr_obj.tr("%s setzt ein Segel.") % who
		"extra_build":
			text = tr_obj.tr("%s: 1 Quader gibt eine Bauaktion mehr.") % who
		"merchant":
			text = tr_obj.tr("Pasch! Der Händler ist bei %s.") % who
		"built":
			var what := str(d.get("what", ""))
			if what == "monument":
				text = tr_obj.tr("%s vollendet Stufe %d: %s!") % [who, int(d.get("stage", 1)), tr_obj.tr(g.monument_name(p))]
			elif BUILT.has(what):
				text = tr_obj.tr("%s baut %s.") % [who, tr_obj.tr(BUILT[what])]
		"demolished":
			text = tr_obj.tr("%s reißt %s ab.") % [who, tr_obj.tr(BUILT["prod" if d.kind == "prod" else "workshop"])]
		"crafted":
			text = tr_obj.tr("%s stellt %d %s her.") % [who, int(d.made), tr_obj.tr(AGame.NAMES[AGame.RAW + int(d.ware)])]
		"bank_trade":
			text = tr_obj.tr("%s tauscht %d %s gegen 1 %s.") % [who, int(d.rate), tr_obj.tr(AGame.NAMES[int(d.give)]), tr_obj.tr(AGame.NAMES[int(d.get)])]
		"player_trade":
			text = tr_obj.tr("%s tauscht mit %s.") % [who, name.call(int(d.other))]
		"revealed":
			if not bool(d.get("port", false)) and not (d.get("islands", []) as Array).is_empty():
				text = tr_obj.tr("%s entdeckt neues Land!") % who
	return {"text": text, "player": p, "kind": as_kind} if text != "" else {}
