extends Control
## Kleine Erklärung zu einem Gebäude des Archipel-Modus (Mattis 20.12.2026): Name, ein kurzer Satz, sonst Symbole.
## Öffnet nur auf Tastendruck (a_screen.gd): Controller Options/Menü, einzelner Joy-Con Stickdruck, Tastatur I.
## Ein Ziel ist {key, id (wie die Kacheln in a_build.gd), p (Volk, dessen Werte gelten), built (steht schon auf der
## Karte), res, hex/slot/v/island, at (Weltpunkt) oder tile (Kachel)}. Alle Zahlen kommen aus dem Regelkern.

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABuild = preload("res://scripts/archipel/a_build.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const PictureTile = preload("res://scripts/archipel/a_picture_tile.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Board = preload("res://scripts/archipel/a_board.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Purpose = preload("res://scripts/archipel/a_purpose.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const ResData = preload("res://scripts/core/res.gd")

const ROMAN: Array = ["I", "II", "III"]
const WIDTH := 300.0
const PAD := 14.0
const GAP := 12.0
## Freier Rand unten: Aktionsleiste, Schild darüber und Infozeile.
const BOTTOM := 188.0
## In diesen Abschnitten läuft der Zug von selbst weiter; die Karte bleibt dabei offen.
const FLOW: Array = ["roll", "dice", "yield", "main"]
## So lange wird „Abreißen“ gehalten (Sekunden): kein Versehen, trotzdem zügig.
const HOLD := 0.9
## Hier lässt sich ein Gebäude auf der Karte mit der Maus anzeigen.
const MAP_MODES: Array = ["roll", "dice", "yield", "main", "bot", "pick", "slot"]
## Hier zeigt ein Klick oder Tipp auf ein beliebiges Feld seine Karte (click).
const FIELD_MODES: Array = ["roll", "dice", "yield", "main", "bot"]

var s  # a_screen.gd
## Gezeigtes Ziel ({} = Karte zu) und Inhalt (info).
var target := {}
var content := {}
var device := 0
## Gebäude der Karte unter dem Mauszeiger.
var hovered := {}
var _turn := -1
var _mode := ""
var _sel_key := ""
var _rows: Array = []
var _glyph: Control
## Fortschritt des Haltens (Sekunden, -1 = nicht gehalten) und Knopf auf der Karte.
var _held := -1.0
var _button := Rect2()


func _init(screen) -> void:
	s = screen
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	_glyph = ButtonGlyph.make("keyboard", &"x", UITheme.KEY_GLYPH)
	add_child(_glyph)


func is_open() -> bool:
	return not target.is_empty()


# ---------------------------------------------------------------- Öffnen und schließen

## Taste gedrückt: öffnet oder schließt. false, wenn es für dieses Gerät gerade nichts zu erklären gibt.
func toggle(dev: int) -> bool:
	if is_open():
		if dev != device:
			return false
		close()
		return true
	var t := current(dev)
	if t.is_empty():
		return false
	device = dev
	_turn = s.game.turn
	_mode = s.mode
	_sel_key = str(selection(dev).get("key", ""))
	Audio.play("ui_confirm", -6.0)
	_show(t)
	return true


func close() -> void:
	target = {}
	content = {}
	_held = -1.0
	visible = false


## Was die Taste für dieses Gerät jetzt erklären würde; die Maus gehört zur Tastatur und geht vor.
func current(dev: int) -> Dictionary:
	if s.is_paused() or s.hud.base.is_history_open():
		return {}
	if _gone(hovered):
		hovered = {}
	if dev == InputRouter.KEYBOARD and not hovered.is_empty() and MAP_MODES.has(s.mode):
		return hovered
	return selection(dev)


## Jedes Bild: Karte dem Ziel nachführen, bei neuem Zug, Fenster oder Pause schließen.
func update(delta := 0.0) -> void:
	if _gone(hovered):
		hovered = {}
	if not is_open():
		return
	if _gone(target):
		close()
		return
	var same: bool = s.mode == _mode or (FLOW.has(s.mode) and FLOW.has(_mode))
	if s.is_paused() or s.hud.base.is_history_open() or s.game.turn != _turn or not same:
		close()
		return
	_mode = s.mode
	var sel := selection(device)
	var sel_key := str(sel.get("key", ""))
	if bool(target.get("pinned", false)) and sel_key == _sel_key:
		_show(target)  # Angeklicktes Feld bleibt stehen, bis etwas anderes gewählt ist.
	elif device == InputRouter.KEYBOARD and not hovered.is_empty():
		_show(hovered)
	elif bool(target.get("mouse", false)) and sel_key == _sel_key:
		_show(target)  # Zeiger nur weitergewandert: das Gebäude bleibt stehen, bis etwas anderes gewählt ist.
	elif sel.is_empty():
		close()
	else:
		_show(sel)
	_sel_key = sel_key
	if _held >= 0.0 and is_open():
		_held += delta
		queue_redraw()


## Steht das Gebäude eines gemerkten Ziels nicht mehr (abgerissen oder durch ein anderes ersetzt)?
func _gone(t: Dictionary) -> bool:
	if not t.has("slot"):
		return false
	var b = s.game.slots[t.hex][t.slot]
	return b == null or b.owner != t.p or b.kind != t.id


# ---------------------------------------------------------------- Halten
# Abreißen gibt es nicht mehr: Felder und Werkstätten bleiben. Die Karte hat darum keinen Knopf zum Halten.

func press(_dev: int) -> bool:
	return false


func release(_dev: int) -> void:
	_held = -1.0


## Zeiger über der Karte bzw. über ihrem Knopf „Abreißen“.
func covers(pos: Vector2) -> bool:
	return is_open() and get_global_rect().has_point(pos)


func on_button(pos: Vector2) -> bool:
	return is_open() and _button.has_area() and _button.has_point(pos - global_position)


func _show(t: Dictionary) -> void:
	var fresh: bool = t.key != target.get("key", "")
	if fresh:
		_held = -1.0
	target = t
	var now := info(t)
	if now != content:
		content = now
		_layout()
		queue_redraw()
	_place(fresh)
	visible = true


# ---------------------------------------------------------------- Ziele

## Auswahl des Spielers am Zug: Kachel, Feld, Ecke, Bauplatz oder Hafen der Seekarte.
func selection(dev: int) -> Dictionary:
	if not s._owns(dev):
		return {}
	var g: AGame = s.game
	var p := g.current
	if s.looking():
		return {}  # Feld-Cursor: die Karte gehört dem Feld, das A geöffnet hat.
	match s.mode:
		"main":
			var id: String = s.bar.current()
			# Zeigt die Maus auf die eigene Werkstatt, ist die Werkbank-Kachel nur geliehen.
			if not s._map_shop.is_empty():
				id = s._shop_before
			return _plan(id, -1).merged({"tile": id}) if ABuild.ORDER.has(id) else {}
		"pick":
			if s._sel < 0:
				return {}
			var at: Vector3 = s.view.world_pos(s._pick_kind, s._sel)
			if s._pick_kind == "hex":
				if s._pick_back.is_valid() and s._bar_last != "upgrade":
					var t := _plan(s._bar_last, g.board.hex_res(s._sel)).merged({"at": at})
					t.key += "_%d" % s._sel
					if s._bar_last == "post":
						t["island"] = int(g.board.hexes[s._sel].island)
					return t
				for i in g.slots[s._sel].size():
					if g.slots[s._sel][i] != null and g.visible.has(s._sel) and (not s._pick_back.is_valid() or g.slots[s._sel][i].owner == p):
						return _building(s._sel, i)
				return {}
			return _plan(s._bar_last, -1).merged({"at": at})
		"slot":
			var i: int = s._slot_ids[s._slot_i]
			if g.slots[s._slot_hex][i] != null:
				return _building(s._slot_hex, i)
			var t := _plan(s._bar_last, i if s.extras.is_home_field(s._slot_hex) else g.board.hex_res(s._slot_hex)).merged({"at": s.extras.slot_pos(s._slot_hex, i)})
			t.key += "_s%d" % i
			return t
	return {}


## Etwas, das der Spieler am Zug bauen könnte (res < 0: ohne bestimmtes Feld).
func _plan(id: String, res: int) -> Dictionary:
	return {"key": "plan_" + id, "id": id, "p": s.game.current, "built": false, "res": res}


func _building(hi: int, i: int) -> Dictionary:
	var b: Dictionary = s.game.slots[hi][i]
	return {"key": "b%d_%d" % [hi, i], "id": b.kind, "p": b.owner, "built": true, "res": int(b.ware),
		"hex": hi, "slot": i, "at": s.extras.slot_pos(hi, i) + Vector3(0, 0.2, 0)}


## Alle Gebäude und Schiffe, die auf der Karte zu sehen sind.
func on_map() -> Array:
	var g: AGame = s.game
	var out: Array = []
	for hi in g.slots.size():
		if g.visible.has(hi):
			for i in g.slots[hi].size():
				if g.slots[hi][i] != null:
					out.append(_building(hi, i))
	for v in g.village.size():
		if g.village[v] < 0 or not g.vertex_visible(v):
			continue
		var at: Vector3 = s.extras.vertex_pos(v)
		out.append({"key": "d%d" % v, "id": "village", "p": g.village[v], "built": true, "v": v, "at": at + Vector3(0, 0.15, 0)})
		if g.harbor[v]:
			var node: Node3D = s.extras._nodes.get("h%d_%d" % [v, g.village[v]])
			if node != null:
				var out_dir: Vector2 = s.extras.lanes.sea_dir(v)
				out.append({"key": "v%d" % v, "id": "harbor", "p": g.village[v], "built": true, "v": v, "at": node.position + Vector3(out_dir.x, 0.1, out_dir.y) * 0.3})
	for p in g.players.size():
		for island in g.players[p].posts:
			var node: Node3D = s.extras._nodes.get("p%d_%d" % [p, island])
			if node != null and g.board.islands[island].hexes.any(func(hi): return g.visible.has(hi)):
				out.append({"key": "p%d_%d" % [p, island], "id": "post", "p": p, "built": true, "island": int(island), "at": node.position + Vector3(0, 0.2, 0)})
		if g.board.islands[g.players[p].home].hexes.any(func(hi): return g.visible.has(hi)):
			out.append({"key": "m%d" % p, "id": "monument", "p": p, "built": true, "wide": 0.55, "at": s.extras.monument_pos(p) + Vector3(0, 0.3, 0)})
	for ship in s.extras.fleet.ships:
		if ship.player >= 0 and is_instance_valid(ship.node) and ship.node.is_visible_in_tree():
			out.append({"key": "s%d_%d_%d" % [ship.player, ship.island, ship.num], "id": "ships", "p": ship.player, "built": true,
				"at": Vector3(ship.pos.x, 0.15, ship.pos.y), "ship": ship})
	return out


## Mauszeiger: merkt sich das nächste Gebäude der Karte unter pos (free = false: Zeiger über Leiste oder Fenster).
func point(pos: Vector2, free: bool) -> void:
	# Der Weg vom Gebäude zur Karte und die Karte selbst gehören noch zum Gebäude.
	if is_open() and bool(target.get("mouse", false)) and get_global_rect().grow(GAP + 4.0).has_point(pos):
		hovered = target
		return
	hovered = {}
	if not free or not MAP_MODES.has(s.mode) or range(s.game.players.size()).any(func(i): return s.hud.base.player_rect(i).has_point(pos)):
		return
	hovered = _nearest_building(pos)
	if not hovered.is_empty():
		hovered["mouse"] = true


## Das Gebäude der Karte, das dem Bildpunkt pos am nächsten ist und in Reichweite liegt ({} = keins).
func _nearest_building(pos: Vector2) -> Dictionary:
	var best := INF
	var out := {}
	for t in on_map():
		var d: float = s._world_px(t.at).distance_to(pos)
		if d < best and d < _reach(t):
			best = d
			out = t
	return out


# ---------------------------------------------------------------- Feld anklicken

## Klick oder Tipp auf freie Fläche: zeigt, was dort liegt (Gebäude, sonst das Feld, auch freie, Meer und Marktplatz),
## und hält es fest, bis etwas anderes gewählt ist. Reines Ansehen: baut nie. Nichts darunter: Karte zu.
func click(pos: Vector2) -> bool:
	if s.game == null or not FIELD_MODES.has(s.mode) or s.is_paused() or s.hud.base.is_history_open() or covers(pos):
		return false
	if s.hud.base.log_rect().has_point(pos) or s.bar.covers(pos) or range(s.game.players.size()).any(func(i): return s.hud.base.player_rect(i).has_point(pos)):
		return false
	return open_at(pos)


## Karte zu dem, was unter pos liegt, und festhalten; ohne Ziel schließt eine festgehaltene Karte.
func open_at(pos: Vector2) -> bool:
	var t := target_at(pos)
	if t.is_empty():
		if is_open() and bool(target.get("pinned", false)):
			close()
		return false
	return open_target(t)


## Karte zu Ziel t öffnen und festhalten (Maus oder Finger).
func open_target(t: Dictionary, dev := InputRouter.KEYBOARD) -> bool:
	t["mouse"] = true
	t["pinned"] = true
	device = dev
	_turn = s.game.turn
	_mode = s.mode
	_sel_key = str(selection(device).get("key", ""))
	Audio.play("ui_confirm", -6.0)
	_show(t)
	return true


## Was unter dem Bildpunkt liegt: das nächste Gebäude, sonst das Feld ({} = nichts oder im Nebel).
func target_at(pos: Vector2) -> Dictionary:
	var t := _nearest_building(pos)
	if not t.is_empty():
		return t
	var hi := hex_at(pos)
	return _field_target(hi) if hi >= 0 else {}


## Sichtbares Feld unter dem Bildpunkt (-1 = keins): der Zeigerstrahl auf Höhe der Felder, das nächste Feld zählt.
func hex_at(pos: Vector2) -> int:
	var cam: Camera3D = s.view.camera()
	if cam == null or not cam.is_inside_tree():
		return -1
	var from := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	if dir.y > -0.01:
		return -1
	var hit := from + dir * ((BoardView.TILE_H - from.y) / dir.y)
	var best := -1
	var best_d := 1.05
	for hi in s.game.board.hexes.size():
		if not s.game.visible.has(hi):
			continue
		var d := Vector2(hit.x, hit.z).distance_to(s.game.board.hexes[hi].pos)
		if d < best_d:
			best_d = d
			best = hi
	return best


## Ziel für ein Feld: ein erschlossenes Feld zeigt dieselbe Karte wie sein Gebäude, alles andere eine eigene.
func _field_target(hi: int) -> Dictionary:
	var g: AGame = s.game
	var at: Vector3 = s.view.world_pos("hex", hi) + Vector3(0, 0.1, 0)
	if g.field_owner(hi) >= 0:
		var b := _building(hi, AGame.CENTER_SLOT)
		b["at"] = at
		b["wide"] = 0.5
		return b
	var home := -1
	for p in g.players.size():
		if g.home_field(p) == hi:
			home = p
	return {"key": "f%d" % hi, "id": "field", "p": home if home >= 0 else g.current, "built": home >= 0,
		"res": g.board.hex_res(hi), "hex": hi, "at": at, "wide": 0.5}


# ---------------------------------------------------------------- Ausbauen aus der Karte

## Knopf „Ausbauen“ der Karte: {} = keiner (fremdes Feld, schon Stufe 3, nicht am Zug, kein Mausziel),
## sonst {show: true, enabled}. enabled genau dann, wenn der Regelkern den Ausbau jetzt erlaubt (Bauaktion, Kosten).
func upgrade_state(t: Dictionary) -> Dictionary:
	if t.is_empty() or str(t.get("id", "")) != "prod" or not t.has("slot") or int(t.slot) != AGame.CENTER_SLOT or not bool(t.get("mouse", false)):
		return {}
	var g: AGame = s.game
	if (s.mode != "main" and not s.looking()) or not s._owns(device) or int(t.p) != g.current:
		return {}
	var b = g.slots[t.hex][t.slot]
	if b == null or b.kind != "prod" or int(b.owner) != g.current or int(b.level) >= AGame.MAX_LEVEL:
		return {}
	return {"show": true, "enabled": g.can_upgrade(g.current, int(t.hex), int(t.slot))}


## Knopf gedrückt: derselbe Weg wie die Kachel „Feld ausbauen“ (a_build.gd).
func upgrade() -> bool:
	var st := upgrade_state(target)
	if not bool(st.get("show", false)):
		return false
	if not bool(st.enabled):
		s.bar.deny()
		return false
	return s.builder.upgrade_field(int(target.hex))


## Halbe Größe eines Ziels der Karte im Bild.
func _reach(t: Dictionary) -> float:
	var wide := float(t.get("wide", 0.24))
	return maxf(16.0, s._world_px(t.at + Vector3(wide, 0, 0)).distance_to(s._world_px(t.at)))


# ---------------------------------------------------------------- Inhalt

## Inhalt der Karte: {title, text, owner (-1 = noch nicht gebaut), level, rows}. rows: [{kind, …}], siehe _draw_row.
func info(t: Dictionary) -> Dictionary:
	var g: AGame = s.game
	var p := int(t.p)
	var res := int(t.get("res", -1))
	var built := bool(t.built)
	# Frisch nachsehen: Das Gebäude kann wachsen, während die Karte offen ist.
	var level := int(g.slots[t.hex][t.slot].level) if t.has("slot") else 0
	var out := {"title": tr(ABuild.TEXTS.get(str(t.id), "Feld")), "text": "", "owner": p if built else -1, "level": level, "rows": []}
	var rows: Array = out.rows
	match str(t.id):
		"prod":
			# Ein erschlossenes Feld: Besitzer, Ertrag je Stufe, Kosten der nächsten Stufe.
			if res >= 0:
				out.title = tr(AGame.PROD_NAMES[res])
			out.text = tr("Dieses Feld gehört seinem Volk. Es bringt Rohstoffe, wenn seine Zahl fällt.")
			rows.append({"kind": "flow", "pairs": (range(AGame.RAW) if res < 0 else [res]).map(func(r): return [r, r]), "field": true})
			_add_number(rows, t)
			rows.append({"kind": "levels", "cells": range(1, AGame.MAX_LEVEL + 1).map(func(l): return "+%d" % g.field_yield(p, t.hex, l)), "level": level})
			if level < AGame.MAX_LEVEL:
				rows.append(_cost_row(tr("Stufe %s") % ROMAN[level], g.upgrade_cost(p, t.hex, t.slot)))
		"field":
			# Ein Feld ohne Gebäude: frei, Heimatfeld, Marktplatz oder Meer.
			var h: Dictionary = g.board.hexes[int(t.hex)]
			var terrain := str(h.terrain)
			if not bool(h.land):
				out.title = tr("Meer")
			elif terrain == "market":
				out.title = tr("Marktplatz")
			elif terrain == Board.HOME_TERRAIN:
				out.title = tr("Heimatfeld")
			else:
				out.title = tr(ResData.TERRAIN_NAMES.get(terrain, terrain))
				out.text = tr("Frei")
				if res >= 0:
					rows.append({"kind": "flow", "pairs": [[res, res]], "field": true})
				_add_number(rows, t)
		"work":
			if res >= 0:
				out.title = tr(AGame.WORKSHOP_NAMES[res])
			out.level = 0
			out.text = tr("Steht auf dem Heimatfeld. Macht im eigenen Zug aus %d Rohstoffen %d Ware, so oft du willst.") % [int(g.rules.get("workshop_in", 2)), int(g.rules.get("workshop_out", 1))]
			rows.append({"kind": "flow", "pairs": (range(AGame.RAW) if res < 0 else [res]).map(func(r): return [r, AGame.RAW + r]), "field": false})
			if res >= 0:
				rows.append_array(_uses(AGame.RAW + res))
			if not built:
				rows.append(_cost_row(tr("Bauen"), g.workshop_cost(p)))
		"upgrade":
			out.text = tr("Höhere Stufen bringen mehr Rohstoffe, wenn die Zahl des Feldes fällt.")
			var steps: Array = g.rules.get("level_yield", [1, 2, 4])
			rows.append({"kind": "levels", "cells": range(1, AGame.MAX_LEVEL + 1).map(func(l): return "+%d" % (int(steps[l - 1]) + int(g.rules.get("yield_bonus", 0)))), "level": 0})
			for l in [2, 3]:
				rows.append(_cost_row(tr("Stufe %s") % ROMAN[l - 1], g.cost_of("upgrade%d" % l, p)))
		"road":
			out.text = tr("An deinen Wegen kannst du neue Dörfer bauen.")
			rows.append(_cost_row(tr("Bauen"), g.cost_of("road", p)))
		"village":
			out.text = tr("Erschließt die freien Felder ringsum auf Stufe 1. Sie gehören dann dir.")
			if built:
				var near: Array = g.board.land_hexes_of_vertex(t.v).filter(func(hi): return g.visible.has(hi) and g.board.hex_res(hi) >= 0).map(func(hi): return g.board.hex_res(hi))
				if not near.is_empty():
					rows.append({"kind": "flow", "pairs": near.map(func(r): return [r, r]), "field": true})
			else:
				rows.append(_cost_row(tr("Bauen"), g.cost_of("village", p)))
		"harbor":
			out.text = tr("Von hier fahren Schiffe bis zu %d Felder weit übers Meer.") % g.range_of(p)
			if not built:
				rows.append(_cost_row(tr("Bauen"), g.cost_of("harbor", p)))
		"ships":
			out.text = tr("Fährt auf deinem Seeweg. Was die Insel dort bringt, kommt sofort in dein Lager.")
		"sealane":
			out.text = tr("Wie ein Weg übers Meer: Am Ziel entsteht ein Dorf mit Hafen. Was die Insel bringt, kommt sofort in dein Lager.")
			rows.append(_cost_row(tr("Bauen"), g.sealane_cost(p)))
		"post":
			out.text = tr("Bringt Besitzer und Gastgeber den stärksten Rohstoff der Insel, wenn seine Zahl fällt.")
			var isl: Dictionary = g.board.islands[int(t.island)] if t.has("island") else {}
			var good := int(isl.get("strength", -1))
			var host: String = tr(s.player_name(int(isl.home_of))) if not isl.is_empty() else tr("Gastgeber")
			rows.append({"kind": "gains", "list": [[tr(s.player_name(p)), int(g.people_rule(p, "post_yield", 1)), good], [host, int(g.rules.get("post_host_bonus", 1)), good]]})
			if not built:
				rows.append(_cost_row(tr("Bauen"), g.cost_of("post", p)))
		"monument":
			var stage := int(g.players[p].monument)
			var all := g.monument_stages(p)
			out.title = tr(g.monument_name(p))
			out.text = tr("Wer zuerst alle %d Stufen vollendet, gewinnt.") % all
			out.level = stage
			rows.append({"kind": "levels", "cells": range(all).map(func(_i): return ""), "level": stage})
			if stage < all:
				rows.append(_cost_row(tr("Stufe %s") % ROMAN[stage], g.monument_cost(p)))
				var need: String = s.builder.need_text(p)
				if need != "":
					rows.append({"kind": "note", "text": need})
	var up := upgrade_state(t)
	if bool(up.get("show", false)):
		rows.append({"kind": "button", "label": tr("Ausbauen"), "enabled": bool(up.enabled)})
	return out


## Zeile „Zahl 8“ des Felds (nichts, wenn es keine Zahl hat).
func _add_number(rows: Array, t: Dictionary) -> void:
	var n := int(s.game.board.hexes[int(t.hex)].get("number", 0))
	if n > 0:
		rows.append({"kind": "note", "text": tr("Zahl %d") % n})


## Wozu 1 Stück einer Ware außer zum Bauen gut ist (a_purpose.gd): Quader = Bauaktion.
func _uses(good: int) -> Array:
	var texts := {"extra_build": tr("+%d Bauaktion, einmal je Zug")}
	return Purpose.of(s.game, s.game.current, good).filter(func(u): return texts.has(u.kind)) \
		.map(func(u): return {"kind": "use", "good": good, "text": texts[u.kind] % int(u.plus)})


func _cost_row(label: String, cost: Array) -> Dictionary:
	return {"kind": "cost", "label": label, "cost": cost}


# ---------------------------------------------------------------- Lage

## Setzt die Karte neben ihr Gebäude: ganz im Bild, nie auf dem Gebäude, den Würfeln oder den Spielertafeln.
## Bleibt stehen, solange sie dort noch passt (Schiffe und Kamera bewegen sich).
func _place(fresh: bool) -> void:
	var view := get_viewport_rect().size
	var area := Rect2(GAP, GAP, view.x - 2 * GAP, view.y - BOTTOM - GAP)
	var avoid: Array = [s.view.dice_screen_rect().grow(8.0)]
	if s.hud.base.goal.visible:
		avoid.append(s.hud.base.goal.get_global_rect())
	for i in s.game.players.size():
		avoid.append(s.hud.base.player_rect(i).merge(Rect2(0, s.hud.base.player_rect(i).position.y, AHud.LEFT_UI, 1)))
	for sign in s.hud.gains.signs:
		if is_instance_valid(sign):
			avoid.append(sign.get_global_rect())
	var spots: Array = []
	var anchor := Rect2()
	if target.has("tile"):
		anchor = tile_screen_rect(str(target.tile))
		spots.append(Vector2(anchor.get_center().x - size.x * 0.5, area.end.y - size.y))
		if not fresh and position.y == roundf(spots[0].y) and _free(position, avoid):
			return
	else:
		if target.has("ship"):
			target.at = Vector3(target.ship.pos.x, 0.15, target.ship.pos.y)
		var r := _reach(target)
		anchor = Rect2(s._world_px(target.at) - Vector2(r, r), Vector2(r, r) * 2.0)
		avoid.append(anchor)
		if not fresh and area.encloses(get_rect()) and anchor.grow(GAP * 4.0).intersects(get_rect()) and _free(position, avoid):
			return
		var mid := anchor.get_center() - size * 0.5
		spots = [Vector2(anchor.end.x + GAP, mid.y), Vector2(anchor.position.x - GAP - size.x, mid.y),
			Vector2(mid.x, anchor.position.y - GAP - size.y), Vector2(mid.x, anchor.end.y + GAP)]
	for at in spots:
		var p: Vector2 = at.clamp(area.position, area.end - size)
		if _free(p, avoid):
			position = p.round()
			return
	# Sonst der nächste freie Platz im Raster.
	var want: Vector2 = spots[0].clamp(area.position, area.end - size)
	var best := want
	var best_d := INF
	var x := area.position.x
	while x <= area.end.x - size.x:
		var y := area.end.y - size.y
		while y >= area.position.y:
			var d := Vector2(x, y).distance_to(want)
			if d < best_d and _free(Vector2(x, y), avoid):
				best_d = d
				best = Vector2(x, y)
			y -= 16.0
		x += 16.0
	position = best.round()


func _free(at: Vector2, avoid: Array) -> bool:
	var r := Rect2(at, size)
	return not avoid.any(func(a): return a.has_area() and a.intersects(r))


func tile_screen_rect(id: String) -> Rect2:
	for i in s.bar.items.size():
		if str(s.bar.items[i].id) == id:
			return s.bar.screen_rect(s.bar.tile_rect(i))
	return Rect2()


# ---------------------------------------------------------------- Zeichnen

func _k() -> float:
	return UITheme.text_scale


func _text_h() -> float:
	return UITheme.para(content.text, size.x - 2 * PAD, UITheme.fs(UITheme.FS_SMALL)).get_size().y


## Höhe je Zeile und der ganzen Karte.
func _layout() -> void:
	size.x = WIDTH * lerpf(1.0, _k(), 0.8)
	_rows = content.rows.map(func(r): return _row_h(r))
	var h := PAD + 28.0 * _k() + _text_h() + 6.0
	if int(content.owner) >= 0:
		h += 24.0 * _k()
	for r in _rows:
		h += r + 6.0
	size.y = ceilf(h + PAD - 6.0)
	# Der Knopf „Ausbauen“ sitzt immer an derselben Stelle seiner Zeile; nur seine Farbe wechselt.
	_button = Rect2()
	var y := PAD + 28.0 * _k() + _text_h() + 6.0 + (24.0 * _k() if int(content.owner) >= 0 else 0.0)
	for i in _rows.size():
		if str(content.rows[i].kind) == "button":
			_button = Rect2(PAD, y, size.x - 2 * PAD, _rows[i])
		y += _rows[i] + 6.0
	_glyph.visible = false


## Zeilen der Kette „Feld → Ware“: bis drei Paare eine, sonst zwei.
func _flow_rows(r: Dictionary) -> int:
	return 2 if r.pairs.size() > 3 else 1


const FLOW_LINE := 30.0
const FLOW_PX := 24.0


func _row_h(r: Dictionary) -> float:
	match str(r.kind):
		"flow":
			return FLOW_LINE * _flow_rows(r)
		"levels":
			return 30.0 * _k()
		"gains":
			return 26.0 * _k() * r.list.size()
		"use":
			return maxf(24.0, UITheme.para(r.text, size.x - 2 * PAD - 32.0, UITheme.fs(UITheme.FS_SMALL)).get_size().y)
		"note":
			return UITheme.para(r.text, size.x - 2 * PAD, UITheme.fs(UITheme.FS_SMALL)).get_size().y if str(r.text) != "" else 0.0
		"button":
			return 34.0 * _k()
	return 28.0 * _k()


func _draw() -> void:
	if content.is_empty():
		return
	var k := _k()
	var w := size.x - 2 * PAD
	draw_style_box(UITheme.kt("tafel"), Rect2(Vector2.ZERO, size))
	var y := PAD
	var title := UITheme.font_title()
	var head := UITheme.caps(str(content.title))
	var fs := PictureTile.fit(title, head, 20, w)
	draw_string(title, Vector2(PAD, y + 20.0 * k), head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.GOLD_LIGHT)
	y += 28.0 * k
	var bold := UITheme.font_bold()
	if int(content.owner) >= 0:
		var r := 6.0 * k
		draw_circle(Vector2(PAD + r, y + 9.0 * k), r + 1.5, UITheme.PARCHMENT)
		draw_circle(Vector2(PAD + r, y + 9.0 * k), r, s.color_of(content.owner))
		var stage := tr("Stufe %s") % ROMAN[int(content.level) - 1] if int(content.level) > 0 else ""
		var sw := bold.get_string_size(stage, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(UITheme.FS_SMALL)).x
		var who: String = tr(s.player_name(content.owner))
		var room := w - sw - 2 * r - 18.0
		draw_string(bold, Vector2(PAD + 2 * r + 8.0, y + 15.0 * k), who, HORIZONTAL_ALIGNMENT_LEFT, room, PictureTile.fit(bold, who, UITheme.FS_SMALL, room), UITheme.PARCHMENT)
		draw_string(bold, Vector2(size.x - PAD - sw, y + 15.0 * k), stage, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(UITheme.FS_SMALL), UITheme.GOLD_LIGHT)
		y += 24.0 * k
	UITheme.para(content.text, w, UITheme.fs(UITheme.FS_SMALL)).draw(get_canvas_item(), Vector2(PAD, y), UITheme.PARCHMENT)
	y += _text_h() + 6.0
	for i in _rows.size():
		_draw_row(content.rows[i], Rect2(PAD, y, w, _rows[i]))
		y += _rows[i] + 6.0


func _draw_row(r: Dictionary, area: Rect2) -> void:
	var bold := UITheme.font_bold()
	var fs := UITheme.fs(UITheme.FS_SMALL)
	var mid := area.get_center().y
	var base := mid + fs * 0.34
	match str(r.kind):
		"flow":
			# Feld (oder Rohstoff) → was daraus wird. Mehr als drei Paare stehen in zwei Reihen (3 + 2): In einer
			# Reihe wären die Symbole nur 17 px groß, kleiner als die Kosten auf der Leiste (Kritik 23.12.).
			var rows := _flow_rows(r)
			var per_row := ceili(r.pairs.size() / float(rows))
			var step: float = area.size.x / per_row
			var one: float = minf(80.0, step - 6.0)
			var px := FLOW_PX if rows > 1 else 28.0
			for i: int in r.pairs.size():
				var row: int = i / per_row
				var in_row: int = mini(per_row, r.pairs.size() - row * per_row)
				mid = area.position.y + FLOW_LINE * (row + 0.5)
				var x: float = area.position.x + (area.size.x - step * in_row) * 0.5 + step * (i % per_row + 0.5) - minf(one, step) * 0.5
				if bool(r.field):
					var hex := PackedVector2Array()
					for c in 6:
						hex.append(Vector2(x + px * 0.5, mid) + Vector2.from_angle(deg_to_rad(60.0 * c - 30.0)) * px * 0.52)
					draw_colored_polygon(hex, BoardView.TERRAIN_COLORS[Board.RES_TERRAIN[r.pairs[i][0]]])
				else:
					AHud.draw_good(self, Rect2(x, mid - px * 0.5, px, px), r.pairs[i][0])
				AHud.draw_arrow(self, Vector2(x + px + 3.0, mid), minf(one, step) - 2 * px - 6.0)
				AHud.draw_good(self, Rect2(x + minf(one, step) - px, mid - px * 0.5, px, px), r.pairs[i][1])
		"levels":
			var step: float = (area.size.x + 6.0) / r.cells.size()
			for i in r.cells.size():
				var cell := Rect2(area.position.x + step * i, area.position.y, step - 6.0, area.size.y)
				var here: bool = int(r.level) == i + 1
				draw_style_box(UITheme.panel_style(UITheme.WOOD_LIGHT if i < int(r.level) else UITheme.WOOD_DARK, UITheme.GOLD if here else UITheme.PANEL_BORDER, 2, UITheme.R_XS), cell)
				var gap := 8.0 if r.cells[i] != "" else 0.0
				var a := bold.get_string_size(ROMAN[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var b := bold.get_string_size(r.cells[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var x := cell.get_center().x - (a + b + gap) * 0.5
				draw_string(bold, Vector2(x, base), ROMAN[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.GOLD if here else UITheme.PARCHMENT_DIM)
				draw_string(bold, Vector2(x + a + gap, base), r.cells[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.PARCHMENT)
		"gains":
			var h: float = area.size.y / r.list.size()
			for i in r.list.size():
				var line: Array = r.list[i]
				var at: float = area.position.y + h * (i + 0.5)
				var right := area.end.x
				if int(line[2]) >= 0:
					AHud.draw_good(self, Rect2(right - 22, at - 11, 22, 22), line[2])
					right -= 26.0
				var num := "+%d" % int(line[1])
				var nw := bold.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(bold, Vector2(right - nw, at + fs * 0.34), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.PARCHMENT)
				var room := right - nw - 8.0 - area.position.x
				draw_string(bold, Vector2(area.position.x, at + fs * 0.34), line[0], HORIZONTAL_ALIGNMENT_LEFT, room, PictureTile.fit(bold, line[0], 16, room), UITheme.PARCHMENT_DIM)
		"cost":
			draw_string(bold, Vector2(area.position.x, base), r.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.PARCHMENT_DIM)
			var left := area.position.x + bold.get_string_size(r.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0
			var marks := PictureTile.cost_marks({"cost": r.cost})
			var step := minf(44.0 * _k(), (area.end.x - left) / maxi(1, marks.size()))
			var px := minf(22.0, step * 0.5)
			var nfs := mini(fs, int(step * 0.42))
			var x := area.end.x - step * marks.size()
			for m in marks:
				var num := str(int(m.need))
				var nw := bold.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
				AHud.draw_good(self, Rect2(x + step - px - nw - 3.0, mid - px * 0.5, px, px), int(m.res))
				draw_string(bold, Vector2(x + step - nw, mid + nfs * 0.34), num, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, UITheme.PARCHMENT)
				x += step
		"use":
			var nfs := UITheme.fs(UITheme.FS_SMALL)
			var tp := UITheme.para(r.text, area.size.x - 32.0, nfs)
			AHud.draw_good(self, Rect2(area.position.x, mid - 12.0, 24, 24), int(r.good))
			tp.draw(get_canvas_item(), Vector2(area.position.x + 32.0, mid - tp.get_size().y * 0.5), UITheme.PARCHMENT_DIM)
		"note":
			var nfs := UITheme.fs(UITheme.FS_SMALL)
			UITheme.para(r.text, area.size.x, nfs).draw(get_canvas_item(), area.position, UITheme.PARCHMENT_DIM)
		"button":
			var on := bool(r.enabled)
			# Messingplatte, wenn der Ausbau geht; sonst eine dunkle, matte Mulde (gleiche Größe, nichts springt).
			draw_style_box(UITheme.panel_style(UITheme.GOLD if on else Color(UITheme.WOOD_DARK, 0.7), UITheme.GOLD_LIGHT if on else UITheme.PANEL_BORDER, 2, UITheme.R_XS), area)
			var label := UITheme.caps(str(r.label))
			var lw := bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(bold, Vector2(area.get_center().x - lw * 0.5, base), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.INK_ON_GOLD if on else Color(UITheme.PARCHMENT_DIM, 0.6))
