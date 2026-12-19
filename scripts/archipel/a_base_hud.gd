extends "res://scripts/ui/hud.gd"
## Gemeinsame Bausteine des klassischen HUD im Archipel-Modus (docs/stil.md, „Gemeinsame Bausteine“): dieselbe
## Spielertafel, dieselbe Rohstoffspalte, dasselbe Protokoll, dieselben Bänder und Abdeckbilder – am selben Platz.
## Hier steht nur, was Archipel anders zählt: Monument-Stufen statt Siegpunkten, Schiffe, Seewege, Bauaktionen und
## neben den Rohstoffen eine zweite Spalte für die Waren. _game ist die Brücke a_view_model.gd (Namen, Farben,
## Völker), a der Regelkern.

const AGame = preload("res://scripts/archipel/a_game.gd")

## Breite links wie Hud.LEFT_UI, dazu die Spalte der Waren.
const LEFT_UI_ARCHIPEL := LEFT_UI + 2.0 + 47.0

var a: AGame
## Bilder der fünf Waren für die zweite Spalte (setzt a_hud.gd).
var ware_icons: Array = []
var _ware_strips: Array = []


func _ready() -> void:
	super._ready()
	# Hand und Aktionsleiste des klassischen Spiels gibt es hier nicht (eigene Leiste in a_hud.gd).
	_hand_panel.visible = false
	_log_panel.visible = false


func _active_of(_g) -> int:
	return a.current if a != null and a.phase != AGame.Phase.GAME_OVER else -1


func _tile_sig(game, p) -> Array:
	var pl: Dictionary = a.players[p.index]
	var builds := a.builds_left if p.index == _active_of(game) and a.phase == AGame.Phase.MAIN else -1
	# Platz 4 wie im klassischen Spiel der Siegfortschritt: steigt er, leuchtet die Stern-Plakette auf.
	return [p.people_id, p.color(), p.display_name(), p.index == _active_of(game), int(pl.monument),
		a.ship_count(p.index), pl.routes.size(), builds, p.index == you]


## Zeile 1: Monument-Stufen (Stern wie die Siegpunkte), Schiffe, Seewege. Zeile 2: freie Bauaktionen, wenn man dran ist.
func _tile_body(tile: Control, _g, p) -> void:
	var pl: Dictionary = a.players[p.index]
	var row := HBoxContainer.new()
	row.position = Vector2(72, 27)
	row.add_theme_constant_override("separation", 5)
	var stages := _plaque("stern", "%d/%d" % [int(pl.monument), a.monument_stages(p.index)], 22, true)
	stages.name = "VpPlaque"
	row.add_child(stages)
	row.add_child(_plaque("schiff", str(a.ship_count(p.index)), 16))
	row.add_child(_plaque("seeweg", str(pl.routes.size()), 16))
	tile.add_child(row)
	if p.index == _active_of(_g) and a.phase == AGame.Phase.MAIN:
		var marks := HBoxContainer.new()
		marks.position = Vector2(72, 60)
		marks.add_child(_plaque("hammer", str(a.builds_left), 16, false, UITheme.GOLD if a.builds_left > 0 else UITheme.BRASS_DARK))
		tile.add_child(marks)


## Rohstoffe 0–4 aus dem Lager (im Archipel immer offen).
func shown_res(i: int) -> Array:
	return (a.players[i].stock as Array).slice(0, AGame.RAW) if a != null and i >= 0 and i < a.players.size() else Res.empty()


func _update_card_counts() -> void:
	pass


## Zweite Spalte rechts neben den Rohstoffen: die Ware steht in der Zeile ihres Rohstoffs.
func _update_res_strips(game) -> void:
	super._update_res_strips(game)
	while _ware_strips.size() < _res_strips.size():
		var strip = ResStrip.new()
		strip.name = "Waren%d" % _ware_strips.size()
		strip.icons = ware_icons
		_players_row.add_sibling(strip)
		_ware_strips.append(strip)
	for i in _ware_strips.size():
		_ware_strips[i].position = _res_strips[i].position + Vector2(ResStrip.SIZE.x + 2.0, 0)
		_ware_strips[i].set_counts((a.players[i].stock as Array).slice(AGame.RAW, AGame.GOODS))


## Bildpunkt des Guts (0–4 Rohstoffe, 5–9 Waren) in den Spalten von Spieler i: Ziel für Ertrag und Handel.
func good_anchor(i: int, good: int) -> Vector2:
	if good < AGame.RAW or i < 0 or i >= _ware_strips.size():
		return res_anchor(i, clampi(good, 0, AGame.RAW - 1))
	var strip: Control = _ware_strips[i]
	return strip.get_global_transform_with_canvas() * strip.coin_center(good - AGame.RAW)


## Bezugspunkt der Ertragsschilder von Spieler i: rechts neben der Spalte seiner Waren.
func gain_anchor(i: int) -> Vector2:
	var strip: Control = _ware_strips[i]
	return strip.position + Vector2(ResStrip.SIZE.x + 8.0, ResStrip.SIZE.y * 0.5)
