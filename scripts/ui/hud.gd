extends Control
## Anzeige über dem Brett im Stil eines fertigen Spiels: links die Spielerspalte (Porträt-Medaillon, darunter
## der Kartenrücken mit der Kartenzahl, Siegpunkt-Plakette und Symbole), oben ein Hinweisband, unten links die
## eigene Hand als Karten, daneben die Aktionsleiste; Dialoge (Handel, Abwerfen …) erscheinen unten rechts
## an Stelle der Aktionsleiste. Bilder und Symbole statt Erklärtext (UI-Kit: ui_theme.gd).
## Zeigt nur, was game_screen.gd freigibt; verdeckte Karten anderer Spieler erscheinen nur als Anzahl.

## Für Effekte (scripts/view/fx.gd): die Abdeckung „… ist am Zug“ wurde gezeigt.
signal overlay_shown(overlay: Control, panel: Control, color: Color)

const Res = preload("res://scripts/core/res.gd")
const VolkSymbol = preload("res://scripts/ui/volk_symbol.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const ResStrip = preload("res://scripts/ui/res_strip.gd")
const ResCoin = preload("res://scripts/ui/res_coin.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const CardSlot = preload("res://scripts/ui/card_slot.gd")
const EventRibbon = preload("res://scripts/ui/event_ribbon.gd")

const ACCENT := Color(0.81, 0.68, 0.38)  # gedeckt (docs/stil.md)
## Spielerspalte links: Lage, Tafelgröße und Abstand (Pixel bei 720 Zeilen). Am Zug rückt die Tafel ACTIVE_SHIFT
## nach rechts.
const COLUMN_POS := Vector2(10, 10)
const TILE := Vector2(236, 94)
const TILE_GAP := 6.0
const ACTIVE_SHIFT := 8.0
## Medaillon und darunter der Kartenrücken (relativ zur Tafel).
const MEDALLION_POS := Vector2(6, 3)
const MEDALLION_PX := 58.0
const CARD_POS := Vector2(20, 52)
const CARD_PX := Vector2(30, 38)
## Breite links: Spielerspalte (10 + 236 + 8 am Zug) und offene Rohstoffe (4 + Spalte + Abstand).
const LEFT_UI := 10.0 + 236.0 + 8.0 + 4.0 + 47.0 + 8.0
## Ränder (links, oben, rechts, unten), in die die Insel gesetzt wird (board_view.fit_margins): links die
## Spielerspalte (10+236+8 am Zug +6), oben das Hinweisband, unten Hand und Aktionsleiste (BAR_TOP).
## Dialoge erscheinen unten rechts an Stelle der Aktionsleiste (dort liegt meist Meer).
const BOARD_MARGINS: Array = [LEFT_UI, 56.0, 12.0, 130.0]
## Tutorial: rechts steht immer ein Menü (Aktionsbereich 372+8 breit), links der Erklärtext.
const BOARD_MARGINS_TUTORIAL: Array = [LEFT_UI, 56.0, 380.0, 130.0]
## Ruheplatz der Würfel (board_view.dice_rest) neben der Insel, damit Würfel und Summe nie Felder verdecken:
## in der Partie links unter der Spielerspalte, im Tutorial rechts (links steht dort der Erklärtext).
const DICE_REST := Vector2(130.0, 150.0)
const DICE_REST_TUTORIAL := Vector2(-170.0, 160.0)
## Unterer Rand: links die Hand (12..12+HAND_W), rechts daneben die Aktionsleiste (BAR_TOP..BAR_BOTTOM),
## darunter der Tastenhinweis (-30..-4).
const BAR_TOP := -126.0
const BAR_BOTTOM := -34.0
const HAND_W := 414.0
const RES_CARD := Vector2(44, 60)
const RES_COIN := 38.0
const DEV_CARD := Vector2(36, 50)
## So viele Kartenplätze zeigt die Hand mindestens (leere als gestrichelte Umrisse, scripts/ui/card_slot.gd).
const DEV_SLOTS := 2
## Stofffarben der Meldungen: gedämpftes Ziegelrot für Fehler („✗ …“), Holzbraun mit Messing sonst.
const TOAST_ERROR := Color("#8a4630")
const TOAST_INFO := Color("#7a5a32")

## Tutorial: Hinweis als Tafel links unter den Spielern (lange Erklärtexte) statt als Band oben.
var prompt_in_column := false
## Tutorial: Dialoge rechts oben (dort ist im Tutorial Platz) statt unten mittig.
var dialogs_right := false

var _players_row: Control
## Offene Rohstoffe je Spieler (ResStrip) rechts neben der Tafel; leer, wenn die Option aus ist.
var _res_strips: Array = []
## Option „Rohstoffe offen“ (Standard an); aus = klassisch verdeckt, nur die Kartenzahl auf der Tafel.
var open_res := true
## Angebot: Farben der Spuren, Kartengröße, Knöpfe (für die Maus) und der Knopf unter der Maus.
const OFFER_CARD := Vector2(52, 72)
const OFFER_LANE_W := 340.0
const OFFER_SLIDE := 28.0
var _offer_buttons := {}
var _offer_hovered := &""
var _tile_sigs: Array = []
## Laufende Partie (für player_name), gesetzt von prewarm/update_players.
var _game = null
var _player_count := 0
var _active := -1
var _prompt_band: CenterContainer
var _prompt_panel: PanelContainer
var _prompt: Label
## Spalten der Siegpunkt-Aufschlüsselung am Spielende.
const VP_COLUMNS: Array[String] = ["Siedlungen", "Städte", "Handelsweg", "Wache", "SP-Karten", "Summe"]
## Kleiner seit Mattis 18.12. (vorher 5 Zeilen à 26 px, 310 breit, Schrift 15); Schrift = Mindestgröße bei 720p.
const LOG_LINES := 4
const LOG_ROW_H := 21.0
const LOG_CREST := 16.0
## Schmal genug, dass auch große Inseln bei 1280x720 daneben Platz haben (Fit weicht dem Protokoll aus).
const LOG_SIZE := Vector2(256, LOG_LINES * LOG_ROW_H + 34)
const LOG_FONT := 14
## Protokoll oben rechts (Abstand zum rechten und oberen Rand).
const LOG_RIGHT := 14.0
const LOG_TOP := 50.0
## Sperrflächen im freien Bereich (board_view.fit_blocks): das Protokoll samt etwas Luft; x < 0 = vom rechten Rand.
## Dazu die Aktionsleiste unten rechts samt Titelzeile („Karte kaufen · noch 25 im Stapel“), die höher ist
## als der untere Rand: y < 0 = vom unteren Rand (sonst lägen auf großen Brettern bei 720p Hafenschilder darunter).
const BAR_BLOCK_H := 150.0
const BOARD_BLOCKS: Array = [Rect2(-LOG_SIZE.x - LOG_RIGHT - 6.0, LOG_TOP, LOG_SIZE.x + LOG_RIGHT + 6.0, LOG_SIZE.y + 6.0),
	Rect2(22.0 + HAND_W - 6.0, -BAR_BLOCK_H, 10000.0, BAR_BLOCK_H)]
## So lange bleibt eine Protokollzeile mindestens sichtbar, bevor eine neue sie verdrängt.
const LOG_MIN_SECONDS := 3.0
const HISTORY_MAX := 120
const HISTORY_SHOWN := 30
const HISTORY_SIZE := Vector2(720, 460)
var _log: VBoxContainer
## Protokoll oben rechts: sichtbare Zeilen [{text, player, turn, shown_at}], wartende Zeilen (Mindestzeit) und der
## ganze Verlauf (für die aufklappbare Liste, gruppiert nach Zug).
var _log_lines: Array = []
var _log_pending: Array = []
var history: Array = []
var _log_panel: PanelContainer
var _history: CanvasLayer = null
var _history_scroll: ScrollContainer
var _hand_panel: PanelContainer
var _hand_res: HBoxContainer
var _hand_dev: HBoxContainer
## Entwicklungskarten gerade verdeckt (Option „nur beim Halten“), Rohstoffe bleiben offen.
var _hand_dev_hidden := false
## Spieler, dessen Münzen gerade unten links liegen (andere Hand = neu aufbauen ohne Zählanimation).
var _hand_player := -1
## „Wer bin ich?“: Platz des Menschen, für den gerade gespielt wird (Du-Schild an der Tafel, Medaillon an der
## Hand); -1 = keiner.
var you := -1
## Effekte (fx.gd): Rohstoffe, die noch unterwegs sind, je Spieler [5 Zahlen]. Die Anzeige (offene Leiste, Hand,
## Kartenzahl) zeigt Spielstand minus Unterwegs: eine Zahl zählt erst hoch, wenn ihr Symbol ankommt.
var held_fn: Callable
var _hand_owner: Control
var _action_area: VBoxContainer
var _bar_area: MarginContainer
var _hint: Label
var _hint_row: HBoxContainer
var _hint_sig := ""
var _toast  # EventRibbon (scripts/ui/event_ribbon.gd); .text und .visible wie früher beim Label
var _cue  # EventRibbon: kurzer Hinweis oben statt der Aufforderungszeile
var _cue_text := ""
var _cue_at := -100000
var motion_reduced := false
## Große Augensumme nach dem Würfeln (1 s, bei 7 rot umrandet).
var _roll_sum: Label
## „A: Würfeln“ groß unter den schwebenden Würfeln (show_dice_call).
var _dice_call: Label
var _dice_call_anchor := Callable()
var _roll_timer := 0.0
## Liefert die Würfelposition im Bild; die Summe folgt ihr, solange sie sichtbar ist.
var _roll_anchor := Callable()
var _overlay: ColorRect
var _overlay_panel: PanelContainer
var _overlay_symbol
var _overlay_medallion
var _overlay_title: Label
var _overlay_text: Label
var _overlay_keys: HBoxContainer
var _dice_call_full := ""
var _overlay_extra: VBoxContainer


## Holzpaneel (ui_theme) mit knappen Innenrändern. Kopie, weil wood_panel() Styleboxen zwischenspeichert
## und teilt. (Für Effekt-Banner in fx.gd; das HUD selbst nutzt die Kit-Rahmen aus ui_theme.)
static func wood(border := ACCENT, width := 2, opacity := 0.94, tint := Color(0, 0, 0, 0), margin_x := 12, margin_y := 8) -> StyleBoxTexture:
	var sb: StyleBoxTexture = UITheme.wood_panel(border, opacity, width, tint).duplicate()
	sb.content_margin_left = margin_x
	sb.content_margin_right = margin_x
	sb.content_margin_top = margin_y
	sb.content_margin_bottom = margin_y
	return sb


## Rahmen des Kits mit eigenen Innenrändern (Kopie: frame_box wird geteilt).
static func frame(accent: Color = UITheme.BRASS, margin := Vector2(10, 6), width := 3) -> StyleBoxFlat:
	return UITheme.frame_box(accent, UITheme.WOOD, width, 10, margin)


## Messing-Beschläge an den Ecken eines Panels.
static func add_studs(panel: Control) -> void:
	panel.draw.connect(func(): UITheme.draw_corner_studs(panel, Rect2(Vector2.ZERO, panel.size)))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_players_row = Control.new()
	_players_row.name = "Players"
	_players_row.position = COLUMN_POS
	_players_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_players_row)

	# Hinweisband oben über dem Brett (was jetzt zu tun ist).
	_prompt_band = CenterContainer.new()
	_prompt_band.anchor_right = 1.0
	_prompt_band.offset_left = BOARD_MARGINS[0]
	_prompt_band.offset_right = -12
	_prompt_band.offset_top = 8
	_prompt_band.offset_bottom = 44
	_prompt_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_band)
	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", UITheme.ribbon_box())
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt = Label.new()
	_prompt.add_theme_font_override("font", UITheme.font_bold())
	_prompt.add_theme_font_size_override("font_size", UITheme.fs(18))
	_prompt.add_theme_color_override("font_color", UITheme.INK)
	_prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt)
	_prompt_band.add_child(_prompt_panel)

	# Protokoll: fünf Zeilen auf einem Band oben rechts, je Zeile das Wappen des Volks; feste Größe (Zeilen werden
	# gekürzt, der volle Text steht im Verlauf). Neue Zeilen warten, bis die älteste LOG_MIN_SECONDS sichtbar war.
	_log_panel = PanelContainer.new()
	_log_panel.anchor_left = 1.0
	_log_panel.anchor_right = 1.0
	_log_panel.offset_left = -LOG_SIZE.x - LOG_RIGHT
	_log_panel.offset_right = -LOG_RIGHT
	_log_panel.offset_top = LOG_TOP
	_log_panel.offset_bottom = LOG_TOP + LOG_SIZE.y
	_log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var log_style := UITheme.plaque_box(Color(UITheme.WOOD_DARK, 0.78), UITheme.BRASS_DARK, 10).duplicate() as StyleBoxFlat
	log_style.content_margin_top = 4
	log_style.content_margin_bottom = 2
	_log_panel.add_theme_stylebox_override("panel", log_style)
	add_child(_log_panel)
	var log_box := VBoxContainer.new()
	log_box.add_theme_constant_override("separation", 0)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_panel.add_child(log_box)
	_log = VBoxContainer.new()
	_log.add_theme_constant_override("separation", 0)
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.add_child(_log)
	var more := UITheme.label("Verlauf: V · Klick · Pausemenü", "small", UITheme.PARCHMENT_DIM)
	more.add_theme_font_size_override("font_size", UITheme.fs(12))
	more.add_theme_color_override("font_color", Color(UITheme.PARCHMENT_DIM, 0.8))
	more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_box.add_child(more)

	_action_area = VBoxContainer.new()
	_action_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_area.alignment = BoxContainer.ALIGNMENT_END
	add_child(_action_area)
	_place_action_area()

	# Eigene Hand links unten: fünf Rohstoffkarten mit Zahl, daneben die Entwicklungskarten als Bilder.
	_hand_panel = PanelContainer.new()
	_hand_panel.name = "Hand"
	_hand_panel.anchor_top = 1.0
	_hand_panel.anchor_bottom = 1.0
	_hand_panel.offset_left = 12
	_hand_panel.offset_right = 12 + HAND_W
	_hand_panel.offset_top = BAR_TOP
	_hand_panel.offset_bottom = BAR_BOTTOM
	_hand_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hand_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_panel.add_theme_stylebox_override("panel", frame(UITheme.BRASS, Vector2(10, 8)))
	add_studs(_hand_panel)
	var hand_box := HBoxContainer.new()
	hand_box.add_theme_constant_override("separation", 8)
	hand_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	# Wem die Hand gehört: Medaillon mit Name (feste Breite, Name gekürzt).
	_hand_owner = VBoxContainer.new()
	_hand_owner.name = "Besitzer"
	_hand_owner.custom_minimum_size = Vector2(56, 0)
	_hand_owner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hand_owner.add_theme_constant_override("separation", 0)
	_hand_owner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_box.add_child(_hand_owner)
	_hand_res = HBoxContainer.new()
	_hand_res.add_theme_constant_override("separation", 4)
	_hand_res.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hand_box.add_child(_hand_res)
	_hand_dev = HBoxContainer.new()
	_hand_dev.add_theme_constant_override("separation", 3)
	_hand_dev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hand_box.add_child(_hand_dev)
	_hand_panel.add_child(hand_box)
	add_child(_hand_panel)

	# Aktionsleiste (ActionBar) rechts neben der Hand.
	_bar_area = MarginContainer.new()
	_bar_area.anchor_top = 1.0
	_bar_area.anchor_bottom = 1.0
	_bar_area.anchor_right = 1.0
	_bar_area.offset_left = 22 + HAND_W
	_bar_area.offset_right = -12
	_bar_area.offset_top = BAR_TOP
	_bar_area.offset_bottom = BAR_BOTTOM
	_bar_area.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_area)

	_hint = Label.new()
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.anchor_right = 1.0
	_hint.offset_left = 12
	_hint.offset_top = -30
	_hint.offset_right = -12
	_hint.offset_bottom = -4
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override("font_size", UITheme.FS_SMALL + 1)
	_hint.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_hint.add_theme_color_override("font_outline_color", UITheme.WOOD_DARK)
	_hint.add_theme_constant_override("outline_size", 6)
	add_child(_hint)
	# Dieselben Hinweise als Zeile aus Tastenbildern (set_hint_keys); dann ist die Textzeile leer.
	_hint_row = HBoxContainer.new()
	_hint_row.name = "Tastenhinweise"
	_hint_row.anchor_top = 1.0
	_hint_row.anchor_bottom = 1.0
	_hint_row.anchor_left = 1.0
	_hint_row.anchor_right = 1.0
	_hint_row.offset_top = -34
	_hint_row.offset_bottom = -4
	_hint_row.offset_right = -14
	_hint_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint_row.alignment = BoxContainer.ALIGNMENT_END
	_hint_row.add_theme_constant_override("separation", 6)
	_hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_row)

	# Ereignis-Meldung über der Aktionsleiste: kleines Stoffband statt Textkasten (EventRibbon, Mattis 18.12.).
	_toast = EventRibbon.new()
	_toast.name = "ToastRibbon"
	_toast.small = true
	add_child(_toast)
	# Kurzer Hinweis oben (ersetzt die frühere Aufforderungszeile): was jetzt zu tun ist, z. B. im Aufbau.
	_cue = EventRibbon.new()
	_cue.name = "CueRibbon"
	_cue.small = true
	add_child(_cue)

	_roll_sum = Label.new()
	_roll_sum.name = "RollSum"
	# Steht über den Würfeln (show_roll); 48 px bei 720 = 72 px bei 1080.
	_roll_sum.size = Vector2(110, 76)
	_roll_sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roll_sum.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_roll_sum.add_theme_font_override("font", UITheme.font_bold())
	_roll_sum.add_theme_font_size_override("font_size", UITheme.fs(48))
	_roll_sum.visible = false
	add_child(_roll_sum)

	_dice_call = Label.new()
	_dice_call.name = "DiceCall"
	_dice_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dice_call.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dice_call.add_theme_font_override("font", UITheme.font_bold())
	_dice_call.add_theme_font_size_override("font_size", UITheme.fs(28))
	_dice_call.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_dice_call.add_theme_stylebox_override("normal", UITheme.frame_box(UITheme.GOLD, UITheme.WOOD, 3, 12, Vector2(18, 6)))
	_dice_call.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dice_call.visible = false
	add_child(_dice_call)

	_overlay = ColorRect.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0.05, 0.035, 0.02, 0.8)
	_overlay.visible = false
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	_overlay_panel = PanelContainer.new()
	_overlay_panel.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.GOLD, UITheme.WOOD, 3, 14, Vector2(30, 20)))
	add_studs(_overlay_panel)
	center.add_child(_overlay_panel)
	var ob := VBoxContainer.new()
	ob.alignment = BoxContainer.ALIGNMENT_CENTER
	ob.add_theme_constant_override("separation", 10)
	ob.custom_minimum_size = Vector2(520, 0)
	_overlay_panel.add_child(ob)
	_overlay_medallion = Medallion.new()
	_overlay_medallion.custom_minimum_size = Vector2(108, 108)
	_overlay_medallion.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_overlay_medallion.glow = true
	ob.add_child(_overlay_medallion)
	_overlay_symbol = VolkSymbol.new()
	_overlay_symbol.custom_minimum_size = Vector2(64, 64)
	_overlay_symbol.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ob.add_child(_overlay_symbol)
	_overlay_title = Label.new()
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_title.add_theme_font_size_override("font_size", UITheme.fs(32))
	_overlay_title.add_theme_font_override("font", UITheme.font_title())
	_overlay_title.add_theme_color_override("font_color", UITheme.GOLD)
	_overlay_title.add_theme_color_override("font_outline_color", UITheme.INK)
	_overlay_title.add_theme_constant_override("outline_size", 6)
	ob.add_child(_overlay_title)
	_overlay_extra = VBoxContainer.new()
	_overlay_extra.add_theme_constant_override("separation", 8)
	_overlay_extra.alignment = BoxContainer.ALIGNMENT_CENTER
	ob.add_child(_overlay_extra)
	_overlay_text = Label.new()
	_overlay_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_text.add_theme_font_size_override("font_size", UITheme.fs(20))
	_overlay_text.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	ob.add_child(_overlay_text)
	_overlay_keys = HBoxContainer.new()
	_overlay_keys.name = "Tasten"
	_overlay_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_keys.add_theme_constant_override("separation", 8)
	_overlay_keys.visible = false
	ob.add_child(_overlay_keys)


func _process(delta: float) -> void:
	if not _log_pending.is_empty():
		_pump_log()
	if _toast.step(delta):
		_place_toast()
	if _cue.step(delta):
		_place_cue()
	if _dice_call.visible:
		_place_dice_call()
		# Sanftes Pulsieren (heller/dunkler, immer deckend): lädt zum Würfeln ein.
		var v := 0.9 + 0.1 * sin(Time.get_ticks_msec() / 1000.0 * 4.0)
		_dice_call.modulate = Color(v, v, v, 1.0)
	if _roll_timer > 0.0:
		_roll_timer -= delta
		_place_roll_sum()
		if _roll_timer <= 0.0:
			_roll_sum.visible = false


# --- Spielerspalte ---------------------------------------------------------------

## Beim Partiestart (Ladezeit): Wappen freistellen (Platzhalter der Porträts) und Holztafeln der Effekte in
## den Volksfarben einmal erzeugen; ohne Vorwärmen ruckelt sonst der erste Zug jedes Volks.
## Name von Spieler i zum Anzeigen: „Anna“; Computer heißen nach Volk („Computer – Bergvolk“); ohne
## Spielernamen (Tutorial) der Volksname. Voller Text mit Volk: game.players[i].display_name().
func player_name(i: int) -> String:
	if _game == null or i < 0 or i >= _game.players.size():
		return ""
	return _game.players[i].short_name()


## Name auf der Spielertafel: Menschen mit ihrem Namen, Computer mit Volk (sonst sähe man dreimal „Computer“).
## „Computer – Bergvolk“ wie im Protokoll, wenn es passt, sonst „Bergvolk (PC)“, notfalls etwas kleiner.
## Rückgabe {text, px}.
static func tile_name(p, width: float, px: int) -> Dictionary:
	if not p.is_computer():
		return {"text": p.short_name(), "px": px}
	var font: Font = UITheme.font_title()
	var tries: Array = [[p.display_name(), px], ["%s (PC)" % p.people_name(), px]]
	for d in [1, 2]:
		tries.append(["%s (PC)" % p.people_name(), px - d])
	for t in tries:
		if font == null or font.get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, t[1]).x <= width:
			return {"text": t[0], "px": t[1]}
	return {"text": p.people_name(), "px": px}


func prewarm(game) -> void:
	_game = game
	# Holzbilder braucht das Spiel nicht mehr (Banner und Tafeln sind StyleBoxFlat aus dem UI-Kit).
	for p in game.players:
		Crest.texture(p.people_id)
		Medallion.avatar(p.people_id)
	for name in SymbolIcon.ACTION.values() + SymbolIcon.DEV.values():
		SymbolIcon.texture(name)


## Baut nur die Tafeln neu, deren Anzeige sich geändert hat (Signatur je Spieler): Das Spiel ruft dies
## nach jeder Eingabe auf, ein voller Neuaufbau kostete jedes Mal rund 4 ms plus Layout im nächsten Bild.
## Wie oft eine Siegpunkt-Plakette aufgeleuchtet hat (für Tests).
var vp_pulses := 0


func update_players(game) -> void:
	_game = game
	var n: int = game.players.size()
	if n != _players_row.get_child_count() or n != _tile_sigs.size():
		for c in _players_row.get_children():
			_players_row.remove_child(c)
			c.queue_free()
		_tile_sigs.clear()
		_tile_sigs.resize(n)
		for i in n:
			_players_row.add_child(Control.new())
	_player_count = n
	_active = int(game.active)
	_update_res_strips(game)
	for p in game.players:
		var sig := _tile_sig(game, p)
		if sig == _tile_sigs[p.index]:
			continue
		var before: Array = _tile_sigs[p.index] if _tile_sigs[p.index] is Array else []
		_tile_sigs[p.index] = sig
		var old: Node = _players_row.get_child(p.index)
		var tile := _player_tile(game, p)
		tile.position = _tile_pos(p.index)
		old.add_sibling(tile)
		_players_row.remove_child(old)
		old.queue_free()
		# Mehr Siegpunkte: die Stern-Plakette leuchtet kurz auf und federt (nur Skalierung, nichts verschiebt sich).
		if before.size() > 4 and int(sig[4]) > int(before[4]):
			_pulse_vp(tile)
	_update_card_counts()
	_place_column_prompt()

## Kartenzahl auf dem Kartenrücken jeder Tafel: ändert sich bei jeder ankommenden Karte, darum ohne Neuaufbau.
func _update_card_counts() -> void:
	if _game == null:
		return
	for i in mini(_players_row.get_child_count(), _game.players.size()):
		var card := _players_row.get_child(i).get_node_or_null("CardBack")
		if card == null:
			continue
		var n := shown_cards(i)
		if int(card.count) != n:
			card.count = n
			card.queue_redraw()

## Angezeigte Rohstoffe von Spieler i: Spielstand minus das, was noch zu ihm fliegt (nie unter 0).
func shown_res(i: int) -> Array:
	var out: Array = Res.empty()
	if _game == null or i < 0 or i >= _game.players.size():
		return out
	var res: Array = _game.players[i].res
	var held: Array = held_fn.call() if held_fn.is_valid() else []
	for r in Res.COUNT:
		var h := 0
		if i < held.size() and r < held[i].size():
			h = int(held[i][r])
		out[r] = maxi(0, int(res[r]) - maxi(0, h))
	return out

## Angezeigte Kartenzahl von Spieler i (wie shown_res, Entwicklungskarten zählen nicht mit).
func shown_cards(i: int) -> int:
	if _game == null or i < 0 or i >= _game.players.size():
		return 0
	var p = _game.players[i]
	return int(p.card_count()) - Res.total(p.res) + Res.total(shown_res(i))

## Ein Symbol ist angekommen (oder ein Flug wurde abgebrochen): Leisten, Hand und Kartenzahl nachziehen.
func refresh_held() -> void:
	if _game == null or _players_row == null:
		return
	_update_res_strips(_game)
	_update_card_counts()
	if _hand_panel != null and _hand_panel.visible and _hand_player >= 0 and _hand_res.get_child_count() == Res.COUNT:
		var shown := shown_res(_hand_player)
		for r in Res.COUNT:
			_hand_res.get_child(r).set_count(int(shown[r]))


## Siegpunkt-Plakette einer neuen Tafel kurz hervorheben (0,5 s): größer und heller, dann zurück.
func _pulse_vp(tile: Control) -> void:
	var plaque := tile.find_child("VpPlaque", true, false) as Control
	if plaque == null or not is_inside_tree():
		return
	var tw := plaque.create_tween()
	tw.tween_callback(func(): plaque.pivot_offset = plaque.size * 0.5)
	tw.tween_property(plaque, "scale", Vector2.ONE * 1.3, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(plaque, "modulate", Color(1.35, 1.25, 0.9), 0.12)
	tw.tween_property(plaque, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(plaque, "modulate", Color.WHITE, 0.38)
	vp_pulses += 1


## Offene Rohstoffe: je Spieler eine feste Leiste rechts neben der Tafel (wandert mit der Tafel am Zug ein Stück
## nach rechts); Zahlen ändern sich in der Leiste, die Leiste selbst wird nie neu gebaut.
func _update_res_strips(game) -> void:
	var n: int = game.players.size() if open_res else 0
	while _res_strips.size() > n:
		var old: Control = _res_strips.pop_back()
		old.get_parent().remove_child(old)
		old.queue_free()
	while _res_strips.size() < n:
		var strip = ResStrip.new()
		strip.name = "Rohstoffe%d" % _res_strips.size()
		_players_row.add_sibling(strip)
		_res_strips.append(strip)
	for i in n:
		var strip: Control = _res_strips[i]
		strip.position = _players_row.position + _tile_pos(i) + Vector2(TILE.x + 4.0, (TILE.y - strip.size.y) * 0.5)
		strip.set_counts(shown_res(i))


## Für Effekte: Bildpunkt der offenen Münze von Rohstoff r bei Spieler i (sonst der Kartenrücken).
func res_anchor(i: int, r: int) -> Vector2:
	if i >= 0 and i < _res_strips.size():
		var strip: Control = _res_strips[i]
		return strip.get_global_transform_with_canvas() * strip.coin_center(r)
	return player_anchor(i)


## Für Effekte: Bildpunkt der Münze von Rohstoff r in der eigenen Hand unten, wenn sie gerade Spieler i zeigt;
## sonst Vector2.INF.
func hand_coin_anchor(i: int, r: int) -> Vector2:
	if _hand_panel == null or not _hand_panel.visible or _hand_player != i or r < 0 or r >= _hand_res.get_child_count():
		return Vector2.INF
	var c: Control = _hand_res.get_child(r)
	if c.size == Vector2.ZERO:
		return Vector2.INF
	return c.get_global_transform_with_canvas() * (c.size * 0.5)

## Für Effekte: Bildschirmrechteck der offenen Rohstoffleiste von Spieler i (leer, wenn es keine gibt).
func strip_rect(i: int) -> Rect2:
	if i < 0 or i >= _res_strips.size():
		return Rect2()
	var strip: Control = _res_strips[i]
	return Rect2(strip.get_global_transform_with_canvas() * Vector2.ZERO, strip.size)

## Alles, was eine Spielertafel zeigt; gleiche Signatur = Tafel bleibt stehen. Die Kartenzahl fehlt bewusst:
## sie ändert sich bei jeder ankommenden Karte und wird in _update_card_counts ohne Neuaufbau gesetzt.
func _tile_sig(game, p) -> Array:
	return [p.people_id, p.color(), p.display_name(), p.index == game.active, game.public_vp(p.index),
		p.dev_cards.size(), p.played_guards, game.longest_road_holder == p.index, game.largest_army_holder == p.index,
		game.ability_cooldown(p.index), int(p.ability_charge), p.index == you]


func _tile_pos(i: int) -> Vector2:
	return Vector2(ACTIVE_SHIFT if i == _active else 0.0, i * (TILE.y + TILE_GAP))


## Tafel eines Spielers: links Medaillon, darunter der Kartenrücken mit der Zahl der Handkarten; rechts der
## Volksname, Siegpunkt-Plakette, Entwicklungskarten und Wächter, darunter Marker (Handelsweg, Wache) und die
## Abklingzeit der Volksfähigkeit.
func _player_tile(game, p) -> Control:
	var is_active: bool = p.index == game.active
	var col: Color = p.color()
	var tile := Panel.new()
	tile.size = TILE
	tile.custom_minimum_size = TILE
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = UITheme.frame_box(col if is_active else UITheme.BRASS_DARK, UITheme.WOOD.lerp(col, 0.12) if is_active else UITheme.WOOD, 3 if is_active else 2, 10, Vector2(6, 4))
	tile.add_theme_stylebox_override("panel", sb)
	if is_active:
		add_studs(tile)

	var med = Medallion.make(p.people_id, col, MEDALLION_PX)
	med.position = MEDALLION_POS
	med.size = Vector2(MEDALLION_PX, MEDALLION_PX)
	med.glow = is_active
	tile.add_child(med)
	var card = GameCard.back(col, shown_cards(p.index), CARD_PX)
	card.name = "CardBack"
	card.position = CARD_POS
	card.size = CARD_PX
	tile.add_child(card)

	var name_l := Label.new()
	# Spielername; Computer heißen wie im Protokoll „Computer – Bergvolk“, passt das nicht, kurz „Bergvolk (PC)“.
	var tn := tile_name(p, TILE.x - 78, 15)
	name_l.text = tn.text
	name_l.tooltip_text = p.display_name()
	name_l.position = Vector2(72, 2)
	name_l.size = Vector2(TILE.x - 78, 22)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.add_theme_font_override("font", UITheme.font_title())
	name_l.add_theme_font_size_override("font_size", int(tn.px))
	name_l.add_theme_color_override("font_color", UITheme.GOLD if is_active else UITheme.PARCHMENT)
	tile.add_child(name_l)

	var row := HBoxContainer.new()
	row.position = Vector2(72, 27)
	row.add_theme_constant_override("separation", 5)
	var vp_plaque := _plaque("stern", str(game.public_vp(p.index)), 22, true)
	vp_plaque.name = "VpPlaque"
	row.add_child(vp_plaque)
	row.add_child(_plaque("karten", str(p.dev_cards.size()), 16))
	row.add_child(_plaque("schild", str(p.played_guards), 16))
	tile.add_child(row)

	var marks := HBoxContainer.new()
	marks.position = Vector2(72, 60)
	marks.add_theme_constant_override("separation", 5)
	if game.longest_road_holder == p.index:
		marks.add_child(_plaque("strasse", "2", 16, false, UITheme.GOLD))
	if game.largest_army_holder == p.index:
		marks.add_child(_plaque("schild", "2", 16, false, UITheme.GOLD))
	var cd: int = game.ability_cooldown(p.index)
	if cd > 0:
		var left: int = cd - int(p.ability_charge)
		# Volksfähigkeit: „bereit“ in Grün oder die restlichen Züge mit Sanduhr (lesbar statt nur Zahl).
		if left <= 0:
			marks.add_child(_plaque_text("haken", "bereit", UITheme.OK))
		else:
			marks.add_child(_plaque_text("sanduhr", "1 Zug" if left == 1 else "%d Züge" % left, UITheme.BRASS))
	tile.add_child(marks)
	if p.index == you:
		# „Du“-Schild unten rechts: das ist dein Platz.
		var du := PanelContainer.new()
		du.name = "Du"
		du.mouse_filter = Control.MOUSE_FILTER_IGNORE
		du.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.GOLD, 10))
		var dl := Label.new()
		dl.text = "Du"
		dl.add_theme_font_override("font", UITheme.font_bold())
		dl.add_theme_font_size_override("font_size", UITheme.fs(14))
		dl.add_theme_color_override("font_color", UITheme.GOLD)
		du.add_child(dl)
		du.position = Vector2(TILE.x - 40, TILE.y - 28)
		tile.add_child(du)
	return tile


## Plakette: Symbol + Zahl auf dunklem Holz mit Messingrand. big: Siegpunkte (größer, Goldrand).
## Kleine Plakette mit Symbol und kurzem Text (z. B. Abklingzeit der Fähigkeit); Rahmen in border.
func _plaque_text(sym: String, text: String, border: Color) -> Control:
	var pc := _plaque(sym, "", 16, false, border)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UITheme.font_bold())
	l.add_theme_font_size_override("font_size", UITheme.fs(14))
	l.add_theme_color_override("font_color", border.lerp(UITheme.PARCHMENT, 0.4))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pc.get_child(0).add_child(l)
	return pc


func _plaque(sym: String, num: String, px: float, big := false, border: Color = UITheme.BRASS) -> Control:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.GOLD if big else border, 12))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.add_child(SymbolIcon.make(sym, px))
	if num != "":
		var l := Label.new()
		l.text = num
		l.add_theme_font_override("font", UITheme.font_bold())
		l.add_theme_font_size_override("font_size", 20 if big else 16)
		l.add_theme_color_override("font_color", UITheme.GOLD if big else UITheme.PARCHMENT)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
	pc.add_child(h)
	return pc


# --- Hand ------------------------------------------------------------------------

## show_dev = false: Entwicklungskarten verdeckt (Option „nur beim Halten“), Rohstoffe bleiben sichtbar.
func show_hand(game, p: int, show_dev := true) -> void:
	_hand_dev_hidden = not show_dev
	_set_hand_owner(game, p)
	if p < 0:
		_hand_panel.visible = false
		return
	_hand_panel.visible = true
	var pl = game.players[p]
	_game = game
	var shown := shown_res(p)
	for c in _hand_dev.get_children():
		_hand_dev.remove_child(c)
		c.queue_free()
	# Rohstoffe als Münzen: fünf feste Münzen, nur die Zahl ändert sich (zählt sichtbar, Lichtring).
	if _hand_res.get_child_count() != Res.COUNT or _hand_player != p:
		for c in _hand_res.get_children():
			_hand_res.remove_child(c)
			c.free()
		for r in Res.COUNT:
			_hand_res.add_child(ResCoin.make(r, int(shown[r]), RES_COIN))
		_hand_player = p
	else:
		for r in Res.COUNT:
			_hand_res.get_child(r).set_count(int(shown[r]))
	# Entwicklungskarten je Art eine Karte mit Bild, Anzahl als Plakette; neue (erst nächsten Zug) blass.
	var counts := {}
	var fresh := {}
	for c in pl.dev_cards:
		var t: String = c.type
		counts[t] = counts.get(t, 0) + 1
		if int(c.turn) >= game.turn_number and t != "victory_point":
			fresh[t] = fresh.get(t, 0) + 1
	_hand_dev.add_theme_constant_override("separation", 3 if counts.size() <= 3 else -8)
	if not show_dev and not counts.is_empty():
		# Verdeckt: nur Kartenrücken mit der Anzahl, Arten bleiben geheim.
		_hand_dev.add_child(GameCard.back(UITheme.BRASS, pl.dev_cards.size(), DEV_CARD))
	else:
		for t in Res.DEV_TYPES:
			if not counts.has(t):
				continue
			var card = GameCard.dev_card(t, counts[t], fresh.get(t, 0) >= counts[t], DEV_CARD)
			card.tooltip_text = "%s – %s" % [Res.DEV_NAMES[t], Res.DEV_TEXTS[t]]
			_hand_dev.add_child(card)
	# Freie Kartenplätze als gestrichelte Umrisse (Mattis 18.12.): die Hand wirkt nicht leer.
	while _hand_dev.get_child_count() < DEV_SLOTS:
		_hand_dev.add_child(CardSlot.make(DEV_CARD))


func _set_hand_owner(game, p: int) -> void:
	if _hand_owner.get_meta("p", -2) == p:
		return
	_hand_owner.set_meta("p", p)
	for c in _hand_owner.get_children():
		_hand_owner.remove_child(c)
		c.free()
	var pl = game.players[p]
	var med = Medallion.make(pl.people_id, pl.color(), 40.0)
	med.custom_minimum_size = Vector2(40, 40)
	med.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hand_owner.add_child(med)
	var l := Label.new()
	l.text = pl.short_name()  # „Anna“ statt „Anna – Bergvolk“ (Wappen zeigt das Volk)
	l.custom_minimum_size = Vector2(56, 0)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", UITheme.fs(12))
	l.add_theme_color_override("font_color", pl.color().lightened(0.45))
	_hand_owner.add_child(l)


func hide_hand() -> void:
	_hand_panel.visible = false


## Sind private Karten (Entwicklungskarten; bei verdeckten Rohstoffen die ganze Hand) gerade zu sehen?
func private_cards_shown() -> bool:
	return _hand_panel != null and _hand_panel.visible and not _hand_dev_hidden


# --- Texte -----------------------------------------------------------------------

func set_prompt(text: String) -> void:
	_prompt.text = text
	# Die feste Aufforderungszeile oben ist weg (Mattis 18.12.); der Text bleibt für Tests und Vorlesen.
	# Wichtige Hinweise zeigt cue() kurz als Band. Nur das Tutorial behält seine Tafel in der Spalte.
	_prompt_panel.visible = text != "" and prompt_in_column
	if prompt_in_column and _prompt_band == null:
		# Tafel in der Spalte: auf die umbrochene Größe zurück (ein Control schrumpft nicht von selbst).
		_prompt_panel.reset_size()


func set_hint(text: String) -> void:
	_hint.text = text
	_hint.visible = true
	_fill_hint_row("", "")


## Hinweiszeile als Tastenbilder: base in der Grundschreibweise („A: setzen · +: Pause“), kind = Controller.
## _hint.text behält die ausgeschriebene Fassung (für Tests und Vorlesen), sichtbar ist die Bildzeile.
func set_hint_keys(kind: String, base: String) -> void:
	_hint.text = ControllerType.hint_text(kind, base)
	_hint.visible = false
	_fill_hint_row(kind + "|" + base, base, kind)


func _fill_hint_row(sig: String, base: String, kind := "generic") -> void:
	if sig == _hint_sig:
		return
	_hint_sig = sig
	KeyHints.fill(_hint_row, kind, base, 26.0, UITheme.FS_SMALL + 1, true)


## Neue Protokollzeile. player: wessen Wappen davor steht (-1 = keins); turn: Zugnummer für den Verlauf.
## Kommt sie, solange die älteste sichtbare Zeile noch keine LOG_MIN_SECONDS stand, wartet sie kurz.
## kind: Ereignisart („turn“ wird im Verlauf zur Überschrift des Zugs).
func add_log(text: String, player := -1, turn := -1, kind := "") -> void:
	var e := {"text": text, "player": player, "turn": turn, "kind": kind, "people": "", "color": UITheme.PARCHMENT}
	if _game != null and player >= 0 and player < _game.players.size():
		e.people = _game.players[player].people_id
		e.color = _game.players[player].color()
	history.append(e)
	while history.size() > HISTORY_MAX:
		history.pop_front()
	_log_pending.append(e)
	_pump_log()
	if is_history_open():
		_fill_history()


func clear_log() -> void:
	_log_lines.clear()
	_log_pending.clear()
	_render_log()


## Sichtbare Zeilen (Text), neueste zuletzt – für Tests.
func log_texts() -> Array:
	return _log_lines.map(func(e): return e.text)


func _pump_log() -> void:
	var now := Time.get_ticks_msec()
	var changed := false
	while not _log_pending.is_empty():
		# Mindestzeit; staut es sich (schnelle Computerzüge), wird sie kürzer, damit das Band nicht hinterherhinkt.
		var wait := LOG_MIN_SECONDS if _log_pending.size() <= 2 else LOG_MIN_SECONDS / _log_pending.size()
		if _log_lines.size() >= LOG_LINES and now - int(_log_lines[0].shown_at) < int(wait * 1000.0):
			break
		if _log_lines.size() >= LOG_LINES:
			_log_lines.pop_front()
		var e: Dictionary = _log_pending.pop_front()
		e.shown_at = now
		_log_lines.append(e)
		changed = true
	if changed:
		_render_log()


func _render_log() -> void:
	for c in _log.get_children():
		_log.remove_child(c)
		c.queue_free()
	for i in _log_lines.size():
		var row := _log_row(_log_lines[i], LOG_FONT, true)
		row.modulate.a = 0.6 + 0.4 * float(i + 1) / _log_lines.size()
		_log.add_child(row)


## Eine Zeile: Wappen (oder Leerraum) und Text. clip: auf eine Zeile kürzen (Band), sonst umbrechen (Verlauf).
func _log_row(e: Dictionary, font: int, clip: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5 if clip else 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size.y = LOG_ROW_H if clip else 0.0
	var crest := TextureRect.new()
	crest.custom_minimum_size = Vector2(LOG_CREST, LOG_CREST) if clip else Vector2(20, 20)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if str(e.people) != "":
		crest.texture = Crest.texture(str(e.people))
	row.add_child(crest)
	var l := Label.new()
	l.text = str(e.text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if clip:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", UITheme.PARCHMENT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return row


## Bildschirmfläche des Protokolls (Maus: Klick öffnet den Verlauf).
func log_rect() -> Rect2:
	return _log_panel.get_global_rect() if _log_panel != null else Rect2()


# --- Verlauf -----------------------------------------------------------------------

func is_history_open() -> bool:
	return _history != null and is_instance_valid(_history)


## Verlauf der letzten Ereignisse (HISTORY_SHOWN), gruppiert nach Zug; scrollt ans Ende.
func open_history(kind := "generic") -> void:
	close_history()
	# Eigene Ebene über Würfel- und Karteneinblendungen (fx: 5), unter dem Pausemenü (10).
	_history = CanvasLayer.new()
	_history.layer = 8
	add_child(_history)
	var top := Control.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.theme = UITheme.make_theme()
	_history.add_child(top)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(center)
	var panel := PanelContainer.new()
	UITheme.menu_panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UITheme.title_label("Verlauf", 30))
	_history_scroll = ScrollContainer.new()
	_history_scroll.custom_minimum_size = HISTORY_SIZE
	_history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_history_scroll)
	var keys := KeyHints.make(kind, "Hoch/Runter: blättern · B: schließen", 26.0, 18)
	box.add_child(keys)
	_fill_history()


func _fill_history() -> void:
	if _history_scroll == null:
		return
	for c in _history_scroll.get_children():
		_history_scroll.remove_child(c)
		c.queue_free()
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_history_scroll.add_child(list)
	var shown: Array = history.slice(maxi(0, history.size() - HISTORY_SHOWN))
	var last_turn := -2
	for e in shown:
		# Überschrift je Zug: die Zugzeile selbst („Zug 5: Anna – …“), sonst „Zug 5“ bzw. „Aufbau“.
		var is_turn: bool = str(e.get("kind", "")) == "turn"
		if is_turn or int(e.turn) != last_turn:
			last_turn = int(e.turn)
			var head := UITheme.label(str(e.text) if is_turn else ("Aufbau" if last_turn <= 0 else "Zug %d" % last_turn), "body", UITheme.GOLD)
			head.add_theme_font_override("font", UITheme.font_bold())
			list.add_child(head)
			if is_turn:
				continue
		list.add_child(_log_row(e, 18, false))
	_scroll_history_end.call_deferred()


func _scroll_history_end() -> void:
	if _history_scroll != null and is_instance_valid(_history_scroll):
		_history_scroll.scroll_vertical = int(_history_scroll.get_v_scroll_bar().max_value)


func scroll_history(step: int) -> void:
	if is_history_open():
		_history_scroll.scroll_vertical += step * 60


func close_history() -> void:
	if is_history_open():
		_history.queue_free()
	_history = null
	_history_scroll = null


## Tutorial: Hinweis als Tafel links unter der Spielerspalte (lange Erklärtexte).
func _place_column_prompt() -> void:
	if not prompt_in_column:
		return
	if _prompt_band != null:
		remove_child(_prompt_band)
		_prompt_band.remove_child(_prompt_panel)
		_prompt_band.queue_free()
		_prompt_band = null
		add_child(_prompt_panel)
		move_child(_prompt_panel, 1)
		_prompt_panel.add_theme_stylebox_override("panel", frame(UITheme.BRASS, Vector2(12, 8)))
		_prompt.add_theme_color_override("font_color", UITheme.PARCHMENT)
		_prompt.add_theme_font_override("font", UITheme.font_body())
		_prompt.add_theme_font_size_override("font_size", UITheme.fs(16))  # lange Erklärtexte (bis ~270 Zeichen) enden über der Hand
		_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_prompt.custom_minimum_size = Vector2(TILE.x - 24, 0)
	_prompt_panel.reset_size()
	_prompt_panel.position = COLUMN_POS + Vector2(0, maxi(_player_count, 1) * (TILE.y + TILE_GAP) + 4)


func hide_toast() -> void:
	_toast.stop()


## Zeigt die gewürfelte Summe groß über den Würfeln; eine 7 (Sturm) bekommt einen roten Rahmen.
## storm: eine 7 rot hervorheben (aus beim Startwurf, dort ist die 7 nur eine Zahl).
func show_roll(sum: int, anchor := Callable(), seconds := 1.0, storm := true) -> void:
	_roll_anchor = anchor
	_place_roll_sum()
	_roll_sum.text = str(sum)
	var red := Color("#b3261e")
	var seven := sum == 7 and storm
	_roll_sum.add_theme_stylebox_override("normal", UITheme.frame_box(red if seven else UITheme.GOLD, UITheme.WOOD, 5 if seven else 3, 12, Vector2(10, 2)))
	_roll_sum.add_theme_color_override("font_color", Color("#ffd9d4") if seven else UITheme.PARCHMENT)
	_roll_sum.visible = true
	_roll_timer = seconds


## Hinweis zum Würfeln groß unter den schwebenden Würfeln; anchor liefert den Bildpunkt (BoardView.dice_call_pos).
## kind gesetzt (Controller-Typ): Die Taste vor dem Doppelpunkt („Enter: Würfeln“) erscheint als Tastenbild.
func show_dice_call(text: String, anchor := Callable(), kind := "") -> void:
	_dice_call_full = text
	var glyph := _dice_call.get_node_or_null("Glyph")
	if glyph != null:
		_dice_call.remove_child(glyph)
		glyph.queue_free()
	var colon := text.find(": ")
	if kind != "" and colon > 0:
		_dice_call.text = text.substr(colon + 2)
		# Links ausgerichtet: zentriert würde das Label den ungleichen Rand (Platz fürs Tastenbild) ignorieren.
		_dice_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var g := ButtonGlyph.make(kind, &"accept", 34.0)
		g.name = "Glyph"
		_dice_call.add_child(g)
		_dice_call.add_theme_stylebox_override("normal", UITheme.frame_box(UITheme.GOLD, UITheme.WOOD, 3, 12, Vector2(18, 6)))
		var box := _dice_call.get_theme_stylebox("normal").duplicate() as StyleBox
		var gw: float = g.custom_minimum_size.x
		box.content_margin_left = 18 + gw + 10
		_dice_call.add_theme_stylebox_override("normal", box)
	else:
		_dice_call.text = text
		_dice_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dice_call.add_theme_stylebox_override("normal", UITheme.frame_box(UITheme.GOLD, UITheme.WOOD, 3, 12, Vector2(18, 6)))
	_dice_call.size = Vector2.ZERO
	_dice_call_anchor = anchor
	_dice_call.visible = true
	_place_dice_call()


func hide_dice_call() -> void:
	_dice_call.visible = false


func dice_call_text() -> String:
	return _dice_call_full if _dice_call.visible else ""


func _place_dice_call() -> void:
	var vp := get_viewport_rect().size
	var at: Vector2 = _dice_call_anchor.call() if _dice_call_anchor.is_valid() else Vector2.INF
	if at == Vector2.INF:
		at = vp * 0.5 + Vector2(0, 90)
	var sz := _dice_call.get_combined_minimum_size()
	_dice_call.size = sz
	var g := _dice_call.get_node_or_null("Glyph") as Control
	if g != null:
		g.position = Vector2(18, (sz.y - g.custom_minimum_size.y) * 0.5)
	_dice_call.position = (at - Vector2(sz.x * 0.5, 0)).clamp(Vector2.ZERO, (vp - sz).max(Vector2.ZERO))


func _place_roll_sum() -> void:
	var at: Vector2 = _roll_anchor.call() if _roll_anchor.is_valid() else Vector2.INF
	if at == Vector2.INF:
		at = get_viewport_rect().size - Vector2(140, 170)
	var pos := at - Vector2(_roll_sum.size.x * 0.5, _roll_sum.size.y + 56)
	var vp := get_viewport_rect().size
	_roll_sum.position = pos.clamp(Vector2.ZERO, (vp - _roll_sum.size).max(Vector2.ZERO))


func toast(text: String, seconds := 2.5) -> void:
	# Hinweis hörbar (Fehlermeldungen „✗ …“ haben ihren eigenen Ton, siehe game_screen._on_blocked).
	if not text.begins_with("✗") and (not _toast.visible or _toast.text != text):
		var audio := get_node_or_null("/root/Audio") if is_inside_tree() else null  # fehlt in Skript-Tests ohne Autoloads
		if audio != null:
			audio.play("notify", -12.0)
	_toast.reduced = reduced_motion()
	# Fehler („✗ …“) in gedämpftem Warnrot, sonst Gold.
	_toast.accent = TOAST_ERROR if text.begins_with("✗") else TOAST_INFO
	_toast.emblem_symbol = ""
	_toast.text = text
	_toast.play(maxf(seconds - 0.36, 0.3), 0.16, 0.2)
	_place_toast()


func _place_toast() -> void:
	var vp := _vp_size()
	_toast.place_center(Vector2(vp.x * 0.5, vp.y + BAR_TOP - 34.0), vp)


## Bildgröße (logisch); außerhalb des Baums (Skript-Tests) die Grundgröße 1280x720.
func _vp_size() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)


## Kurzer Hinweis oben über dem Brett, was jetzt zu tun ist (Aufbau, Sturm versetzen, Abwerfen …), im Stil
## der Ereignis-Bänder; ersetzt die frühere feste Aufforderungszeile. player: Wappen und Farbe des Volks.
## Derselbe Text kurz hintereinander erscheint nur einmal (Bildschirm wird oft neu aufgebaut).
func cue(text: String, player := -1, seconds := 3.2) -> void:
	var now := Time.get_ticks_msec()
	if text == _cue_text and (_cue.playing() or now - _cue_at < 6000):
		return
	_cue_text = text
	_cue_at = now
	_cue.reduced = reduced_motion()
	_cue.emblem = null
	_cue.accent = UITheme.GOLD.darkened(0.2)
	if _game != null and player >= 0 and player < _game.players.size():
		_cue.accent = _game.players[player].color()
		_cue.emblem = Crest.texture(_game.players[player].people_id)
	_cue.text = text
	_cue.play(seconds, 0.2, 0.3)
	_place_cue()


func cue_text() -> String:
	return _cue.text if _cue.playing() else ""


func _place_cue() -> void:
	var vp := _vp_size()
	# Zwischen Spielerspalte und Protokoll mittig, damit das Band das Protokoll nicht verdeckt.
	var left := BOARD_MARGINS[0] as float
	var right := vp.x - (LOG_SIZE.x + LOG_RIGHT + 8.0 if _log_panel != null and _log_panel.visible else 12.0)
	_cue.place_center(Vector2((left + right) * 0.5, 30.0), vp)


## Option „Bewegung reduzieren“ auch für die Bänder der HUD (setzt game_screen.apply_settings).
func reduced_motion() -> bool:
	return motion_reduced


# --- Aktionsbereich ------------------------------------------------------------

## Dialoge unten rechts an Stelle der Aktionsleiste (Partie) bzw. rechts oben (Tutorial).
func _place_action_area() -> void:
	if dialogs_right:
		_action_area.anchor_left = 1.0
		_action_area.anchor_right = 1.0
		_action_area.anchor_top = 0.0
		_action_area.anchor_bottom = 0.0
		_action_area.offset_left = -372
		_action_area.offset_right = -12
		# Unter dem Verlauf (oben rechts) beginnen, sonst deckt das Fenster ihn halb zu.
		var top := 56.0
		if _log_panel != null and _log_panel.visible:
			top = LOG_TOP + LOG_SIZE.y + 8.0
		_action_area.offset_top = top
		_action_area.offset_bottom = top
		_action_area.grow_vertical = Control.GROW_DIRECTION_END
		_action_area.alignment = BoxContainer.ALIGNMENT_BEGIN
		# Breitere Tafeln (z. B. Abwerfen mit fünf Münzen) wachsen nach links, nicht aus dem Bild.
		_action_area.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	else:
		_action_area.anchor_left = 0.0
		_action_area.anchor_right = 1.0
		_action_area.anchor_top = 1.0
		_action_area.anchor_bottom = 1.0
		_action_area.offset_left = 22 + HAND_W
		_action_area.offset_right = -12
		_action_area.offset_top = BAR_BOTTOM
		_action_area.offset_bottom = BAR_BOTTOM
		_action_area.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_action_area.alignment = BoxContainer.ALIGNMENT_END
		_action_area.grow_horizontal = Control.GROW_DIRECTION_END


## Zeigt ein Auswahlfenster (Handel, Abwerfen …) oder – bar = true – eine Aktionsleiste unten.
## null räumt beide Plätze. Gibt zurück, ob ein Fenster (keine Leiste) offen ist.
func set_action(widget: Control, bar := false) -> bool:
	_place_action_area()
	for area in [_action_area, _bar_area]:
		for c in area.get_children():
			area.remove_child(c)
			c.queue_free()
	if widget == null:
		return false
	if widget is PanelContainer:
		widget.add_theme_stylebox_override("panel", frame(UITheme.BRASS, Vector2(10, 6) if bar else Vector2(16, 12)))
		if not bar:
			add_studs(widget)
	if not bar:
		# Unten rechts: dort liegt meist Meer, die Inselmitte bleibt frei.
		widget.size_flags_horizontal = Control.SIZE_SHRINK_END if not dialogs_right else Control.SIZE_FILL
	(_bar_area if bar else _action_area).add_child(widget)
	return not bar


# --- Überblendungen ---------------------------------------------------------------

## Vollbild-Abdeckung, z. B. "Handelsliga ist am Zug – A drücken". people_id: Porträt-Medaillon des Volks
## (sonst die Volksform). Weitere Inhalte (Angebot, Rangliste) kommen über show_offer/show_victory.
## band = false (Angebot, Sieg): ohne das Zugwechsel-Band der Effekte, ein altes Band wird ausgeblendet.
func show_overlay(title: String, text: String, symbol_shape := "", symbol_color := Color.WHITE, people_id := "", band := true) -> void:
	_overlay.visible = true
	_overlay_title.text = title
	_overlay_text.text = text
	_overlay_text.visible = text != ""
	_overlay_keys.visible = false
	for c in _overlay_extra.get_children():
		_overlay_extra.remove_child(c)
		c.queue_free()
	_overlay_medallion.visible = people_id != ""
	_overlay_symbol.visible = people_id == "" and symbol_shape != ""
	if people_id != "":
		_overlay_medallion.people_id = people_id
		_overlay_medallion.color = symbol_color
	elif symbol_shape != "":
		_overlay_symbol.shape = symbol_shape
		_overlay_symbol.color = symbol_color
	# Zugwechsel: Schild in Volksfarbe eingefasst (statt eines Farbbalkens quer übers Bild), sonst Gold.
	var edge := symbol_color if band and symbol_color != Color.WHITE else UITheme.GOLD
	_overlay_panel.add_theme_stylebox_override("panel", UITheme.frame_box(edge, UITheme.WOOD, 4 if band else 3, 14, Vector2(30, 20)))
	if band:
		overlay_shown.emit(_overlay, _overlay_panel, symbol_color)
	else:
		var old := _overlay.get_node_or_null("Volksband")
		if old != null:
			old.visible = false
		_overlay_panel.scale = Vector2.ONE


## Zusätzlicher Inhalt unter dem Titel des Abdeckbilds (z. B. die Tafel „Seit deinem Zug“).
func overlay_add(c: Control) -> void:
	_overlay_extra.add_child(c)


## Text des zusätzlichen Inhalts im Abdeckbild (für Tests).
func overlay_extra_text() -> String:
	var parts: Array[String] = []
	for l in _overlay_extra.find_children("*", "Label", true, false):
		parts.append((l as Label).text)
	return " | ".join(parts)


## Handelsangebot an einen Menschen: Die Anordnung zeigt, was wohin geht (ohne Farbcode, ohne +/−).
## Links der Anbieter, rechts du. Oben liegen die Karten, die du bekommst, auf seiner Seite und zeigen mit dem
## Pfeil zu dir; unten die Karten, die du gibst, auf deiner Seite mit Pfeil zu ihm. Beim Öffnen gleiten beide
## Reihen einmal in ihre Richtung. Darunter deine Karten „jetzt → danach“; fehlt etwas, ist die Karte
## ausgegraut mit Warnzeichen. Unten große Knöpfe Annehmen / Ablehnen (Maus über offer_hover()).
func show_offer(from_pl, to_pl, give: Array, want: Array, can_pay: bool, kind := "generic") -> void:
	show_overlay("Handelsangebot", "", "", to_pl.color(), to_pl.people_id, false)
	_overlay_medallion.visible = false
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 14)
	top.add_child(_who(from_pl, from_pl.display_name()))
	var lanes := VBoxContainer.new()
	lanes.add_theme_constant_override("separation", 10)
	lanes.custom_minimum_size = Vector2(OFFER_LANE_W, 0)
	lanes.add_child(_offer_lane(give, true))
	lanes.add_child(_offer_lane(want, false))
	top.add_child(lanes)
	top.add_child(_who(to_pl, "Du"))
	_overlay_extra.add_child(top)
	_overlay_extra.add_child(_offer_hand(to_pl.res, give, want))
	if not can_pay:
		var warn := HBoxContainer.new()
		warn.name = "NichtBezahlbar"
		warn.alignment = BoxContainer.ALIGNMENT_CENTER
		warn.add_theme_constant_override("separation", 6)
		warn.add_child(SymbolIcon.make("achtung", 24))
		warn.add_child(UITheme.label("Nicht genug Rohstoffe", "small", UITheme.PARCHMENT))
		_overlay_extra.add_child(warn)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 28)
	_offer_buttons = {
		&"accept": _offer_button("haken_hell", "Annehmen", &"accept", can_pay, kind),
		&"back": _offer_button("kreuz_hell", "Ablehnen", &"back", true, kind),
	}
	buttons.add_child(_offer_buttons[&"accept"])
	buttons.add_child(_offer_buttons[&"back"])
	_overlay_extra.add_child(buttons)
	_offer_hovered = &""


## Eine Reihe des Angebots in neutralem Rahmen. incoming (du bekommst): Karten links beim Anbieter, Pfeil
## nach rechts zu dir. Sonst (du gibst): Karten rechts bei dir, Pfeil nach links zum Anbieter.
## Die Reihe gleitet beim Öffnen einmal ein Stück in Pfeilrichtung und zurück.
func _offer_lane(amounts: Array, incoming: bool) -> Control:
	var pc := PanelContainer.new()
	pc.name = "Bekommen" if incoming else "Geben"
	pc.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.BRASS, 14))
	var clip := Control.new()
	clip.custom_minimum_size = Vector2(OFFER_LANE_W - 24, OFFER_CARD.y + 4)
	pc.add_child(clip)
	var h := HBoxContainer.new()
	h.name = "Reihe"
	h.add_theme_constant_override("separation", 6)
	clip.add_child(h)
	var cards: Array = []
	for r in Res.COUNT:
		if int(amounts[r]) > 0:
			cards.append(GameCard.res_card(r, int(amounts[r]), OFFER_CARD))
	if cards.is_empty():
		cards.append(SymbolIcon.make("kreuz_hell", 30))
	var arrow := SymbolIcon.make("pfeil" if incoming else "pfeil_links", 40)
	arrow.name = "Pfeil"
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if incoming:
		for c in cards:
			h.add_child(c)
		h.add_child(arrow)
	else:
		h.add_child(arrow)
		for c in cards:
			h.add_child(c)
	h.size = h.get_combined_minimum_size()
	var rest := clip.custom_minimum_size.x - h.size.x
	var home := Vector2(0.0 if incoming else maxf(rest, 0.0), 2)
	h.position = home
	pc.set_meta("home", home)
	pc.tooltip_text = "Du bekommst" if incoming else "Du gibst"
	# Einmal kurz in Pfeilrichtung gleiten (zum Empfänger) und zurück.
	var dir := 1.0 if incoming else -1.0
	var shift := clampf(rest, 0.0, OFFER_SLIDE) * dir
	if shift != 0.0:
		h.ready.connect(func():
			var t := h.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_interval(0.25)
			t.tween_property(h, "position:x", home.x + shift, 0.45)
			t.tween_property(h, "position:x", home.x, 0.4), CONNECT_ONE_SHOT)
	return pc


## Deine Karten „jetzt → danach“ je Rohstoff, neutral; fehlt etwas: Karte ausgegraut mit Warnzeichen.
func _offer_hand(have: Array, give: Array, want: Array) -> Control:
	var row := HBoxContainer.new()
	row.name = "Hand"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	for r in Res.COUNT:
		var before := int(have[r])
		var after := before + int(give[r]) - int(want[r])
		var v := VBoxContainer.new()
		v.name = "Res%d" % r
		v.add_theme_constant_override("separation", 2)
		var stack := Control.new()
		stack.custom_minimum_size = Vector2(40, 54)
		stack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var card = GameCard.res_card(r, before, Vector2(40, 54))
		card.dim = after < 0 or (before == 0 and after == 0)
		stack.add_child(card)
		if after < 0:
			var w := SymbolIcon.make("achtung", 20)
			w.name = "Fehlt"
			w.position = Vector2(26, -8)
			w.size = Vector2(20, 20)
			stack.add_child(w)
		v.add_child(stack)
		var t := str(before)
		if after != before:
			t = "%d → %s" % [before, str(after) if after >= 0 else "–"]
		var l := UITheme.label(t, "small", UITheme.PARCHMENT if after != before else UITheme.PARCHMENT_DIM)
		l.name = "Nachher"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(56, 0)
		v.add_child(l)
		row.add_child(v)
	return row


## Großer Symbolknopf mit Tastenbild; gesperrt (nicht bezahlbar) matt mit rotem Kreuz.
func _offer_button(sym: String, text: String, cmd: StringName, enabled: bool, kind: String) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.name = str(cmd)
	pc.custom_minimum_size = Vector2(170, 64)
	pc.set_meta("enabled", enabled)
	pc.add_theme_stylebox_override("panel", UITheme.button_box("normal" if enabled else "disabled", 12))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	pc.add_child(h)
	h.add_child(ButtonGlyph.make(kind, cmd, 30.0))
	var icon := SymbolIcon.make(sym, 34, not enabled)
	h.add_child(icon)
	var l := UITheme.label(text, "body", UITheme.PARCHMENT if enabled else UITheme.PARCHMENT_DIM)
	h.add_child(l)
	if not enabled:
		pc.tooltip_text = "Nicht genug Rohstoffe"
		pc.modulate = Color(1, 1, 1, 0.75)
	return pc


## Maus über dem Angebot: &"accept"/&"back" über dem jeweiligen Knopf (Annehmen nur, wenn bezahlbar),
## sonst &"". Hebt den Knopf unter der Maus hervor.
func offer_hover(pos: Vector2) -> StringName:
	var hit := &""
	for cmd in _offer_buttons:
		var b: Control = _offer_buttons[cmd]
		if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(pos) and b.get_meta("enabled", true):
			hit = cmd
	if hit != _offer_hovered:
		_offer_hovered = hit
		for cmd in _offer_buttons:
			var b: Control = _offer_buttons[cmd]
			if is_instance_valid(b):
				var on: bool = b.get_meta("enabled", true)
				b.add_theme_stylebox_override("panel", UITheme.button_box("focus" if cmd == hit else ("normal" if on else "disabled"), 12))
	return hit


## Siegerehrung: je Spieler die Punkte nach Quelle (Siedlungen, Städte, Längster Handelsweg, Stärkste Wache,
## Siegpunktkarten) und eine kleine Statistik (gewürfelte Zahlen, wer am meisten Rohstoffe bekam).
## stats = {rolls: Array[13] (Anzahl je Summe), gained: Array (Rohstoffe je Spieler)} – darf fehlen.
func show_victory(game, winner: int, hint: String, stats: Dictionary = {}) -> void:
	var w = game.players[winner]
	show_overlay("%s gewinnt!" % w.display_name(), hint, "", w.color(), w.people_id, false)
	var order: Array = []
	for p in game.players:
		order.append(p)
	order.sort_custom(func(a, b): return game.total_vp(a.index) > game.total_vp(b.index))
	var grid := GridContainer.new()
	grid.columns = VP_COLUMNS.size() + 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	grid.add_child(Control.new())
	for c in VP_COLUMNS:
		var h := UITheme.label(c, "small", UITheme.PARCHMENT_DIM)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.custom_minimum_size.x = 74
		grid.add_child(h)
	for p in order:
		var who := HBoxContainer.new()
		who.add_theme_constant_override("separation", 8)
		who.add_child(Medallion.make(p.people_id, p.color(), 36))
		var n := UITheme.label(p.display_name(), "body", UITheme.GOLD if p.index == winner else UITheme.PARCHMENT)
		n.custom_minimum_size = Vector2(230, 0)
		n.clip_text = true
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		who.add_child(n)
		grid.add_child(who)
		var b: Dictionary = vp_breakdown(game, p.index)
		for k in ["settlements", "cities", "road", "army", "cards", "total"]:
			var v := int(b[k])
			var l := UITheme.label(str(v) if v > 0 or k == "total" else "–", "body",
				UITheme.GOLD if k == "total" else (UITheme.PARCHMENT if v > 0 else UITheme.PARCHMENT_DIM))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if k == "total":
				l.add_theme_font_override("font", UITheme.font_bold())
			grid.add_child(l)
	_overlay_extra.add_child(grid)
	if stats.is_empty():
		return
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 24)
	var rolls: Array = stats.get("rolls", [])
	if rolls.size() >= 13:
		var chart := RollChart.new()
		chart.counts = rolls
		chart.custom_minimum_size = Vector2(330, 92)
		line.add_child(chart)
	var gained: Array = stats.get("gained", [])
	var best := -1
	for i in gained.size():
		if best < 0 or int(gained[i]) > int(gained[best]):
			best = i
	if best >= 0 and best < game.players.size() and int(gained[best]) > 0:
		var most := VBoxContainer.new()
		most.add_child(UITheme.label("Meiste Rohstoffe", "small", UITheme.PARCHMENT_DIM))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(Medallion.make(game.players[best].people_id, game.players[best].color(), 30))
		row.add_child(UITheme.label("%s: %d" % [game.players[best].short_name(), int(gained[best])], "body", UITheme.PARCHMENT))
		most.add_child(row)
		line.add_child(most)
	_overlay_extra.add_child(line)


## Siegpunkte von Spieler p nach Quelle: {settlements, cities, road, army, cards, total}.
static func vp_breakdown(game, p: int) -> Dictionary:
	var settlements := 0
	var cities := 0
	for v in game.buildings:
		if int(game.buildings[v].player) == p:
			if game.buildings[v].city:
				cities += 1
			else:
				settlements += 1
	var bonus := int(game.cfg.get("bonus_points", 2))
	var out := {
		"settlements": settlements, "cities": cities * 2,
		"road": bonus if game.longest_road_holder == p else 0,
		"army": bonus if game.largest_army_holder == p else 0,
		"cards": game.players[p].dev_count("victory_point"),
	}
	out.total = out.settlements + out.cities + out.road + out.army + out.cards
	return out


## Säulen der gewürfelten Summen 2–12 (Spielende).
class RollChart extends Control:
	var counts: Array = []

	func _draw() -> void:
		var top := 0
		for k in range(2, 13):
			top = maxi(top, int(counts[k]))
		var font := UITheme.font_bold()
		var w := size.x / 11.0
		var base := size.y - 18.0
		draw_string(font, Vector2(0, 12), tr("Gewürfelt"), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.fs(13), UITheme.PARCHMENT_DIM)
		for k in range(2, 13):
			var x := (k - 2) * w
			var hgt := (base - 18.0) * float(counts[k]) / float(maxi(top, 1))
			var col := UITheme.WARN if k == 7 else UITheme.GOLD
			draw_rect(Rect2(x + 4, base - hgt, w - 8, hgt), Color(col, 0.85))
			draw_string(font, Vector2(x, size.y - 2), str(k), HORIZONTAL_ALIGNMENT_CENTER, w, UITheme.fs(13), UITheme.PARCHMENT)


## Medaillon mit Namen darunter (Angebot); name: Beschriftung (z. B. „Du“).
func _who(p, name := "") -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var m = Medallion.make(p.people_id, p.color(), 72)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(m)
	var l := UITheme.label(name if name != "" else p.display_name(), "small")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v


func hide_overlay() -> void:
	_overlay.visible = false


## Tastenhinweis der Überblendung als Tastenbild statt Text (base in Grundschreibweise, z. B. „A: weiter“).
func overlay_keys(kind: String, base: String) -> void:
	_overlay_text.text = ControllerType.hint_text(kind, base)
	_overlay_text.visible = false
	for c in _overlay_keys.get_children():
		_overlay_keys.remove_child(c)
		c.queue_free()
	key_row(_overlay_keys, kind, base, 30.0, UITheme.FS_BODY)
	_overlay_keys.visible = true


## Füllt row mit Tastenbildern und Texten zu base (Grundschreibweise).
static func key_row(row: HBoxContainer, kind: String, base: String, glyph := 26.0, font := 18) -> void:
	KeyHints.fill(row, kind, base, glyph, font)


func overlay_visible() -> bool:
	return _overlay.visible


## Für Effekte: Bildschirmrechteck der Tafel von Spieler i (leer, solange es keine gibt).
## Aus dem Layout berechnet: gilt auch direkt nach dem Neuaufbau.
func player_rect(i: int) -> Rect2:
	if _players_row == null or i < 0 or i >= _player_count:
		return Rect2()
	return Rect2(_players_row.get_global_transform_with_canvas() * _tile_pos(i), TILE)


## Für Effekte: Bildpunkt des Kartenrückens (Kartenzahl) von Spieler i unter dem Medaillon.
## Aus dem Layout berechnet (nach Spielerindex), gilt auch direkt nach dem Neuaufbau.
func player_anchor(i: int) -> Vector2:
	var r := player_rect(i)
	if r.size == Vector2.ZERO:
		return Vector2.INF
	return r.position + CARD_POS + CARD_PX * 0.5


## Für Effekte: Bildschirmrechteck der Siegpunkt-Plakette auf der Tafel von Spieler i („+1 SP“ steigt dort auf,
## nicht zwischen zwei Tafeln). Vor dem ersten Layout aus den Tafelmaßen geschätzt.
func vp_rect(i: int) -> Rect2:
	var r := player_rect(i)
	if r.size == Vector2.ZERO:
		return Rect2()
	if i < _players_row.get_child_count():
		var pl := _players_row.get_child(i).find_child("VpPlaque", true, false) as Control
		if pl != null and pl.size != Vector2.ZERO:
			return Rect2(r.position + (pl.get_global_position() - _players_row.get_child(i).get_global_position()), pl.size)
	return Rect2(r.position + Vector2(72, 27), Vector2(52, 30))


## Für Effekte: Bildschirmrechteck der eigenen Hand (leer, wenn sie verborgen ist).
func hand_rect() -> Rect2:
	return _hand_panel.get_global_rect() if _hand_panel != null and _hand_panel.visible else Rect2()
