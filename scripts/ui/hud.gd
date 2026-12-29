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
const PixelXform = preload("res://scripts/ui/pixel_xform.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const OfferCard = preload("res://scripts/ui/offer_card.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const ResStrip = preload("res://scripts/ui/res_strip.gd")
const LogTally = preload("res://scripts/ui/log_tally.gd")
const ResCoin = preload("res://scripts/ui/res_coin.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const AbilityMark = preload("res://scripts/ui/ability_mark.gd")
const Crest = preload("res://scripts/ui/crest.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const TouchScale = preload("res://scripts/ui/touch_scale.gd")
const CardSlot = preload("res://scripts/ui/card_slot.gd")
const EventRibbon = preload("res://scripts/ui/event_ribbon.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const VictoryBoard = preload("res://scripts/ui/victory_board.gd")

## Volksfähigkeit von Spieler p ist gerade bereit geworden, der Ring leuchtet auf (Ton: game_screen.gd).
signal ability_ready(p)

const ACCENT := UITheme.GOLD
## Spielerspalte links: Lage, Tafelgröße und Abstand (Pixel bei 720 Zeilen). Am Zug rückt die Tafel ACTIVE_SHIFT
## nach rechts.
const COLUMN_POS := Vector2(10, 10)
## Mit Kopfband rückt die Spalte unter das Band.
const COLUMN_POS_HEAD := Vector2(10, UITheme.HEAD_BAND_H + 6.0)
const TILE := Vector2(236, 94)
const TILE_GAP := 6.0
const ACTIVE_SHIFT := 8.0
## Medaillon und darunter der Kartenrücken (relativ zur Tafel).
const MEDALLION_POS := Vector2(6, 3)
const MEDALLION_PX := 58.0
## Siegel der Siegpunkte auf der Spielertafel.
const SEAL_PX := 30.0
## Aufleuchten der Fähigkeit kurz nach der Glocke des Zugwechsels, nicht gleichzeitig.
const ABILITY_FLASH_DELAY := 0.4
const CARD_POS := Vector2(6, 52)
const CARD_PX := Vector2(30, 38)
## Breite links: Spielerspalte (10 + 236 + 8 am Zug) und offene Rohstoffe (4 + Spalte + Abstand).
const LEFT_UI := 10.0 + 236.0 + 8.0 + 4.0 + 47.0 + 8.0
## Ränder (links, oben, rechts, unten), in die die Insel gesetzt wird (board_view.fit_margins): links die
## Spielerspalte (10+236+8 am Zug +6), oben das Hinweisband, unten Hand und Aktionsleiste (BAR_TOP).
## Dialoge erscheinen unten rechts an Stelle der Aktionsleiste (dort liegt meist Meer).
const BOARD_MARGINS: Array = [LEFT_UI, 56.0, 12.0, 130.0]
## Tutorial: rechts steht immer ein Menü (Aktionsbereich 372+8 breit), links der Erklärtext.
const BOARD_MARGINS_TUTORIAL: Array = [LEFT_UI, 56.0, 380.0, 130.0]
## Lektion 1: über der Aktionsleiste bleibt Platz für die Hinweistafel, kein Hafenschild liegt darunter.
const BOARD_MARGINS_LESSON1: Array = [LEFT_UI, 40.0, 12.0, 240.0]
## Ruheplatz der Würfel (board_view.dice_rest) neben der Insel, damit sie nie Felder verdecken:
## in der Partie links unter der Spielerspalte, im Tutorial rechts (links steht dort der Erklärtext).
const DICE_REST := Vector2(130.0, 150.0)
## Unterer Rand: links die Hand (12..12+HAND_W), rechts daneben die Aktionsleiste (BAR_TOP..BAR_BOTTOM),
## darunter der Tastenhinweis (-30..-4).
const BAR_TOP := -126.0
const BAR_BOTTOM := -34.0
const HAND_W := 414.0
## Textbreite der Mitteltafel (Zugwechsel, Abwurf, Sieg …).
const OVERLAY_TEXT_W := 520.0
const RES_CARD := Vector2(44, 60)
const RES_COIN := 38.0
## Abstand der Münzen in der Hand und der offenen Leiste zur Spielertafel: Dorthin (links neben eine Münze) rückt der
## Stapel wartender Münzen beim Ertrag (res_room).
const HAND_RES_SEP := 4
const STRIP_GAP := 4.0
const DEV_CARD := Vector2(36, 50)
## So viele Kartenplätze zeigt die Hand mindestens (leere als gestrichelte Umrisse, scripts/ui/card_slot.gd).
const DEV_SLOTS := 2
## Stofffarben der Meldungen: gedämpftes Ziegelrot für Fehler („✗ …“), Holzbraun mit Messing sonst.
const TOAST_ERROR := UITheme.CLOTH_ERROR
const TOAST_INFO := UITheme.CLOTH_INFO

## Anleitung, Lektion 2: Dialoge rechts oben statt unten mittig.
var dialogs_right := false

var _players_row: Control
## Offene Rohstoffe je Spieler (ResStrip) rechts neben der Tafel; leer, wenn die Option aus ist.
var _res_strips: Array = []
## Option „Rohstoffe offen“ (Standard an); aus = klassisch verdeckt, nur die Kartenzahl auf der Tafel.
var open_res := true
## Angebot: Farben der Spuren, Kartengröße, Knöpfe (für die Maus) und der Knopf unter der Maus.
## Tafel des offenen Handelsangebots und ihre Knöpfe (accept, back).
var _offer: OfferCard
var _offer_buttons := {}
var _tile_sigs: Array = []
## Laufende Partie (für player_name), gesetzt von prewarm/update_players.
var _game = null
var _player_count := 0
var _active := -1
var _prompt: Label
## Kleiner seit Mattis 18.12. (vorher 5 Zeilen à 26 px, 310 breit, Schrift 15); Schrift = Mindestgröße bei 720p.
const LOG_LINES := 4
const LOG_ROW_H := 21.0
const LOG_CREST := 20.0
## Schmal genug, dass auch große Inseln bei 1280x720 daneben Platz haben (Fit weicht dem Protokoll aus).
const LOG_SIZE := Vector2(256, LOG_LINES * LOG_ROW_H + 8)
const LOG_FONT := UITheme.FS_SMALL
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
## Gemessene Zeilen zu _log_lines ({e, need, row}) und wofür gemessen (Sprache, Breite, Schrift), siehe _render_log().
var _log_rows: Array = []
var _log_made_for: Array = []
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
## Name des Besitzers als Schild auf der oberen Kante der Hand (ganz, nie gekürzt).
var _hand_plate: PanelContainer
var _hand_name: Label
var _action_area: VBoxContainer
var _bar_area: MarginContainer
var _hint: Label
var _hint_row: HBoxContainer
var _hint_shade: Control
## Kopfband (Kartentisch): Zug, wer am Zug ist, Ziel.
var _head: Panel
var _head_turn: Label
var _head_shield: TextureRect
var _head_name: Label
var _head_goal: Label
var _head_sig := []
var _head_orn: Control
var _head_left: HBoxContainer
## Kartenrand (Vignette) hinter der ganzen Oberfläche.
var _vignette: TextureRect
const TURN_FRAME_CONTRAST := 3.0
## Deckkraft des Scheins um die Tafel am Zug (in der Rahmenfarbe; leiser als der Fokus-Schein eines Knopfs).
const TURN_GLOW := 0.26
## Verlauf hinter der Tastenzeile: Höhe und Deckkraft am unteren Rand.
const HINT_SHADE_H := 64.0
const HINT_SHADE_A := 0.66
var _hint_sig := ""
## Grundtext und Gerät der Tastenzeile (Neuaufbau beim Sprachwechsel).
var _hint_base := ""
var _hint_kind := "generic"
## Sofa (mehrere Menschen an diesem Rechner): Wappen des Menschen, dem die Tastenzeile gilt, vor den Tasten.
## {people, color}; leer = keins (ein Mensch, Computer am Zug).
var _hint_owner := {}
const HINT_OWNER_PX := 30.0
var _toast  # EventRibbon (scripts/ui/event_ribbon.gd); .text und .visible wie früher beim Label
var _cue  # EventRibbon: kurzer Hinweis oben statt der Aufforderungszeile
var _cue_text := ""
var _cue_player := -1
var _cue_at := -100000
var motion_reduced := false
## Spieler → Sekunden bis zum Aufleuchten seiner eben bereit gewordenen Volksfähigkeit.
var _ability_flash := {}
## „A: Würfeln“ groß unter den schwebenden Würfeln (show_dice_call).
var _dice_call: Label
var _dice_call_anchor := Callable()
var _overlay: ColorRect
var _overlay_panel: PanelContainer
## Hülle um den Inhalt der Überblendung (verkleinert ihn auf kleiner Fläche, siehe _fit_rooms).
var _overlay_fit: Container
var _overlay_symbol
var _overlay_medallion
var _overlay_title: Label
var _overlay_text: Label
var _overlay_keys: HBoxContainer
var _dice_call_full := ""
## Geräteart, für die das Würfelschild gerade steht (Wechsel Finger/Tastatur baut es neu).
var _dice_call_kind := ""
var _overlay_extra: VBoxContainer


## Holzpaneel (ui_theme) mit knappen Innenrändern. Kopie, weil wood_panel() Styleboxen zwischenspeichert
## und teilt. (Für Effekt-Banner in fx.gd; das HUD selbst nutzt die Kit-Rahmen aus ui_theme.)
static func wood(border := ACCENT, width := 2, opacity := 0.94, tint := Color(0, 0, 0, 0), margin_x := 12, margin_y := 8) -> StyleBox:
	var sb: StyleBox = UITheme.wood_panel(border, opacity, width, tint).duplicate()
	sb.content_margin_left = margin_x
	sb.content_margin_right = margin_x
	sb.content_margin_top = margin_y
	sb.content_margin_bottom = margin_y
	return sb


## Rahmen des Kits mit eigenen Innenrändern (Kopie: frame_box wird geteilt).
static func frame(accent: Color = UITheme.BRASS, margin := Vector2(10, 6), width := 3) -> StyleBox:
	return UITheme.frame_box(accent, UITheme.WOOD, width, UITheme.R_M, margin)


## Messing-Beschläge an den Ecken eines Panels.
static func add_studs(panel: Control) -> void:
	panel.draw.connect(func(): UITheme.draw_corner_studs(panel, Rect2(Vector2.ZERO, panel.size)))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# _ready läuft erneut, wenn die Leiste neu eingehängt wird.
	if not resized.is_connected(_fit_rooms):
		resized.connect(_fit_rooms)
	if is_inside_tree() and not get_viewport().size_changed.is_connected(_apply_inset):
		get_viewport().size_changed.connect(_apply_inset)
	var router := get_node_or_null("/root/InputRouter") if is_inside_tree() else null
	if router != null and not router.touch_mode_changed.is_connected(_on_touch_mode):
		router.touch_mode_changed.connect(_on_touch_mode)
	# Spielt schon ein Finger (Partie am Handy gestartet), kommt kein Wechsel mehr: Leiste gleich angehoben legen.
	if TouchScale.finger():
		_on_touch_mode.call_deferred(true)

	_players_row = Control.new()
	_players_row.name = "Players"
	_players_row.position = COLUMN_POS_HEAD if _head_band() else COLUMN_POS
	_players_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_players_row)

	# Hinweisband oben über dem Brett (was jetzt zu tun ist).
	_prompt = Label.new()
	_prompt.visible = false
	add_child(_prompt)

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
	# Kartentisch: Das Protokoll wird gelesen, also Pergament mit Tusche.
	var old_style := UITheme.plaque_box(Color(UITheme.WOOD_DARK, 0.78), UITheme.BRASS_DARK, UITheme.R_M)
	var log_style := UITheme.kt("perg").duplicate()
	log_style.shadow_size = 3.0
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		log_style.set_content_margin(side, old_style.get_margin(side))
	log_style.corner = UITheme.R_S
	log_style.inner_color = Color(0, 0, 0, 0)  # vier Zeilen füllen das Band bis an den Rand: nur die Außenlinie
	log_style.content_margin_top = 4
	log_style.content_margin_bottom = 4
	_log_panel.add_theme_stylebox_override("panel", log_style)
	_log_panel.self_modulate.a = 0.0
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
	# Wem die Hand gehört: Medaillon (feste Breite); der Name steht ganz auf einem Schild an der oberen Kante
	# (Kritik 23.12. F7: unter dem Medaillon war nur Platz für „Waldlä…“).
	_hand_owner = VBoxContainer.new()
	_hand_owner.name = "Besitzer"
	_hand_owner.custom_minimum_size = Vector2(44, 0)
	_hand_owner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hand_owner.add_theme_constant_override("separation", 0)
	_hand_owner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_box.add_child(_hand_owner)
	_hand_res = HBoxContainer.new()
	_hand_res.add_theme_constant_override("separation", HAND_RES_SEP)
	_hand_res.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hand_box.add_child(_hand_res)
	_hand_dev = HBoxContainer.new()
	_hand_dev.add_theme_constant_override("separation", 3)
	_hand_dev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hand_box.add_child(_hand_dev)
	_hand_panel.add_child(hand_box)
	add_child(_hand_panel)
	_hand_plate = PanelContainer.new()
	_hand_plate.name = "HandPlate"
	_hand_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_plate.visible = false
	_hand_plate.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.BRASS, UITheme.R_M))
	_hand_name = Label.new()
	_hand_name.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	# Pergament statt aufgehellter Volksfarbe: Weinrot und Purpur waren auf Holz kaum lesbar; das Volk zeigt das Medaillon.
	_hand_name.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_hand_plate.add_child(_hand_name)
	add_child(_hand_plate)
	_hand_panel.item_rect_changed.connect(_place_hand_plate)
	_hand_panel.visibility_changed.connect(_place_hand_plate)
	_hand_plate.resized.connect(_place_hand_plate)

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
	_hint.add_theme_font_size_override("font_size", UITheme.FS_BODY)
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
	# Sprachwechsel: dieselbe Zeile in der neuen Sprache (mit Zusatz „Volk“), nicht nur die Grundzeile.
	_hint_row.set_meta("refill", func():
		var sig := _hint_sig
		_hint_sig = ""
		_fill_hint_row(sig, _hint_base, _hint_kind))
	add_child(_hint_row)
	# Hinter allem: Verlauf am unteren Rand, damit die Tastenzeile über Sand und Wasser lesbar bleibt.
	_hint_shade = UITheme.band(false, UITheme.FOOT_BAND_H)
	_hint_shade.name = "TastenSchatten"  # i18n: aus
	add_child(_hint_shade)
	move_child(_hint_shade, 0)
	if _head_band():
		_build_head()
	_vignette = UITheme.vignette()
	_vignette.name = "Kartenrand"  # i18n: aus
	add_child(_vignette)
	move_child(_vignette, 0)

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

	_dice_call = Label.new()
	_dice_call.name = "DiceCall"
	_dice_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dice_call.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dice_call.add_theme_font_override("font", UITheme.font_bold())
	_dice_call.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_LEAD))
	_dice_call.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_dice_call.add_theme_stylebox_override("normal", UITheme.frame_box(UITheme.GOLD, UITheme.WOOD, 3, UITheme.R_L, Vector2(18, 6)))
	_dice_call.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dice_call.visible = false
	add_child(_dice_call)

	_overlay = ColorRect.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = UITheme.SCRIM
	_overlay.visible = false
	add_child(_overlay)
	_apply_inset()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	_overlay_panel = PanelContainer.new()
	_overlay_panel.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.GOLD, UITheme.WOOD, 3, UITheme.R_L, Vector2(30, 20)))
	add_studs(_overlay_panel)
	center.add_child(_overlay_panel)
	var ob := VBoxContainer.new()
	ob.alignment = BoxContainer.ALIGNMENT_CENTER
	ob.add_theme_constant_override("separation", UITheme.GAP_L)
	ob.custom_minimum_size = Vector2(OVERLAY_TEXT_W, 0)
	ob.draw.connect(_draw_overlay_crown.bind(ob))
	# Siegtafel & Co. passen auch bei UI-Größe 125 % (1024×576) ganz ins Bild (siehe _fit_rooms).
	_overlay_fit = UITheme.fit_box(ob, Vector2.ZERO)
	_overlay_panel.add_child(_overlay_fit)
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
	_overlay_title.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_HEADING))
	_overlay_title.add_theme_font_override("font", UITheme.font_title())
	_overlay_title.add_theme_color_override("font_color", UITheme.GOLD)
	_overlay_title.add_theme_color_override("font_outline_color", UITheme.INK)
	_overlay_title.add_theme_constant_override("outline_size", 6)
	_overlay_title.draw.connect(_draw_overlay_title_divider)
	ob.add_child(_overlay_title)
	_overlay_extra = VBoxContainer.new()
	_overlay_extra.add_theme_constant_override("separation", 8)
	_overlay_extra.alignment = BoxContainer.ALIGNMENT_CENTER
	ob.add_child(_overlay_extra)
	_overlay_text = Label.new()
	_overlay_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_text.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	_overlay_text.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	ob.add_child(_overlay_text)
	# Gehört zur Überschrift: direkt darunter, vor weiterem Inhalt.
	ob.move_child(_overlay_text, _overlay_title.get_index() + 1)
	_overlay_keys = HBoxContainer.new()
	_overlay_keys.name = "Tasten"
	_overlay_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_keys.add_theme_constant_override("separation", 8)
	_overlay_keys.visible = false
	ob.add_child(_overlay_keys)


func _process(delta: float) -> void:
	if not _log_pending.is_empty():
		_pump_log()
	if not _ability_flash.is_empty() and not overlay_visible():
		_run_ability_flash(delta)
	if _toast.step(delta):
		_place_toast()
	if _cue.step(delta):
		_place_cue()
	if _dice_call.visible:
		_place_dice_call()
		# Sanftes Pulsieren (heller/dunkler, immer deckend): lädt zum Würfeln ein.
		var v := 0.9 + 0.1 * sin(Time.get_ticks_msec() / 1000.0 * 4.0)
		_dice_call.modulate = Color(v, v, v, 1.0)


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
		# 8 Pixel Luft: Bei UI 125 % läuft die gesperrte Cinzel durch das Raster ein paar Pixel breiter als gemessen.
		# Gemessen wird der Text, wie er erscheint: Das Schild übersetzt ihn (Englisch „Highlanders (PC)“ ist breiter).
		if font == null or font.get_string_size(str(TranslationServer.translate(t[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, t[1]).x <= width - 8.0:
			return {"text": t[0], "px": t[1]}
	return {"text": p.people_name(), "px": px}


func prewarm(game) -> void:
	_game = game
	# Holztafeln der Würfel-Bühne (roll_stage, start_roll_fx, bot_stage): je Form einmal rechnen, Farben sind dann billig.
	for shape in [[0.96, 3], [0.96, 4], [0.96, 5], [0.94, 3]]:
		UITheme.wood_panel(UITheme.GOLD, shape[0], shape[1])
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
	_active = _active_of(game)
	_update_head(game)
	_update_res_strips(game)
	for p in game.players:
		var sig := _tile_sig(game, p)
		if sig == _tile_sigs[p.index]:
			continue
		var before: Array = _tile_sigs[p.index] if _tile_sigs[p.index] is Array else []
		_tile_sigs[p.index] = sig
		var old: Node = _players_row.get_child(p.index)
		# Nur Zahlen, Ladering oder „am Zug“ anders: die Tafel bleibt stehen und wird angepasst. Ein Neuaufbau
		# kostete mit Layout und Zeichnen rund 5 ms je Tafel, beim Zugwechsel also zwei Mal.
		var was_mark = old.get_node_or_null("AbilityMark")
		var was := [was_mark.people, was_mark.state(), was_mark.level] if was_mark != null else []
		if not before.is_empty() and _tile_update(old, game, p, before, sig):
			old.position = _tile_pos(p.index)
			_note_ability_was(p.index, was, old)
			if before.size() > 4 and int(sig[4]) > int(before[4]):
				_pulse_vp(old)
			continue
		var tile := _player_tile(game, p)
		tile.position = _tile_pos(p.index)
		old.add_sibling(tile)
		_note_ability(p.index, old, tile)
		_players_row.remove_child(old)
		old.queue_free()
		# Mehr Siegpunkte: die Stern-Plakette leuchtet kurz auf und federt (nur Skalierung, nichts verschiebt sich).
		if before.size() > 4 and int(sig[4]) > int(before[4]):
			_pulse_vp(tile)
	_update_card_counts()


## Volksfähigkeit gerade bereit geworden: Ring leuchtet einmal auf. Wartet, bis kein Abdeckbild davor liegt.
func _note_ability(p: int, old: Node, tile: Control) -> void:
	var m = old.get_node_or_null("AbilityMark")
	_note_ability_was(p, [m.people, m.state(), m.level] if m != null else [], tile)


## was = [Volk, Zustand, Stufe] des Ladekreises vorher (leer = keiner).
func _note_ability_was(p: int, was: Array, tile: Control) -> void:
	var mark = tile.get_node_or_null("AbilityMark")
	if was.is_empty() or mark == null or was[0] != mark.people:
		return
	if was[1] == "loading" and mark.state() == "ready":
		_ability_flash[p] = ABILITY_FLASH_DELAY
	elif mark.level > int(was[2]):
		mark.flash()


func _run_ability_flash(delta: float) -> void:
	for p in _ability_flash.keys():
		_ability_flash[p] -= delta
		if _ability_flash[p] <= 0.0:
			_ability_flash.erase(p)
			var mark = _players_row.get_child(p).get_node_or_null("AbilityMark") if p < _players_row.get_child_count() else null
			if mark != null and mark.state() == "ready":
				mark.flash()
				ability_ready.emit(p)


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
	# Kartentisch: Die Zahl wechselt, das Siegel leuchtet golden auf und klingt aus; die Größe bleibt.
	tw.tween_property(plaque, "modulate", Color(1.5, 1.4, 1.0), UITheme.T_FAST)
	tw.tween_property(plaque, "modulate", Color.WHITE, UITheme.T_SLOW)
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
		strip.position = _players_row.position + _tile_pos(i) + Vector2(TILE.x + STRIP_GAP, (TILE.y - strip.size.y) * 0.5)
		strip.set_counts(shown_res(i))


## Für Effekte: Bildpunkt der offenen Münze von Rohstoff r bei Spieler i (sonst der Kartenrücken).
func res_anchor(i: int, r: int) -> Vector2:
	if i >= 0 and i < _res_strips.size():
		var strip: Control = _res_strips[i]
		return PixelXform.drawn(strip) * strip.coin_center(r)
	return player_anchor(i)


## Freier Platz (eigene Einheiten der Hand) schräg links oben neben einer Münze der Hand: links daneben endet das
## Feld der Nachbarmünze (rechts von ihrem Bild ist oben frei, unten sitzt ihre Zahl), darüber ist die Tafel leer.
const HAND_REST_ROOM := 7.0
const HAND_REST_LIFT := 12.0


## Für Effekte: freier Platz (Bildpunkte) links neben der Münze, auf der eine Münze r für Spieler i landet – so weit
## darf eine wartende Münze dorthin rücken, ohne etwas anderes zu verdecken. In der Hand der Platz schräg links oben
## (dazu res_lift), in der offenen Leiste ihr Rand und der Abstand zur Tafel.
func res_room(i: int, r: int) -> float:
	if hand_coin_anchor(i, r).is_finite():
		# Nur so weit nach links, wie sie auch nach oben ausweichen kann: Ohne Platz darüber bliebe sie sonst auf der
		# Zahl der Nachbarmünze liegen.
		var k := _hand_scale()
		return lerpf(HAND_RES_SEP, HAND_REST_ROOM, res_lift(i, r) / (HAND_REST_LIFT * k)) * k
	return ResStrip.PAD.x + STRIP_GAP


func _hand_scale() -> float:
	return _hand_panel.get_global_transform_with_canvas().get_scale().x


## Für Effekte: so weit (Bildpunkte) darf eine wartende Münze dabei nach oben rücken. In der offenen Leiste gar
## nicht: Die Zeile darüber gehört einem anderen Rohstoff.
func res_lift(i: int, r: int) -> float:
	if hand_coin_anchor(i, r).is_finite():
		# Nie über den oberen Rand der Hand hinaus.
		var c: Control = _hand_res.get_child(r)
		var above: float = c.get_global_rect().position.y - _hand_panel.get_global_rect().position.y
		return clampf(above, 0.0, HAND_REST_LIFT * _hand_scale())
	return 0.0


## Für Effekte: Deckkraft (0..1) des Münzbilds von Rohstoff r in der Anzeige von Spieler i. Liegt eine Münze, die
## gleich aufbricht, deckungsgleich auf dem Symbol, zeichnet die Anzeige es darunter nicht (0): So ändert sich in
## dem Bild, in dem die Münze erscheint, kein Bildpunkt. Hebt sie ab, blendet das Symbol darunter weich wieder ein.
## full: in voller Farbe, auch wenn die Zahl schon 0 zeigt (es warten noch Münzen darauf).
func res_cover(i: int, r: int, a: float, full := false) -> void:
	var c := hand_coin(i, r)
	if c != null:
		if "face_a" in c:
			c.face_a = a
			c.face_full = full
	elif i >= 0 and i < _res_strips.size():
		_res_strips[i].set_face(r, a, full)


## Für Effekte: das Feld der Münze von Rohstoff r in der Hand, wenn sie gerade Spieler i zeigt (sonst null). Seine
## Plakette mit der Zahl zeichnen die Effekte über einer Münze, die dort ankommt oder aufbricht.
func hand_coin(i: int, r: int) -> Control:
	if not hand_coin_anchor(i, r).is_finite():
		return null
	return _hand_res.get_child(r)


## Für Effekte: Größenfaktor, mit dem das Symbol für Rohstoff r bei Spieler i gerade gezeichnet wird (Puls nach einer
## angekommenen Münze, sonst 1). Die nächste Münze gleitet in genau dieser Größe hinein.
func res_pulse(i: int, r: int) -> float:
	var c := hand_coin(i, r)
	if c != null:
		return c.pulse_scale() if c.has_method("pulse_scale") else 1.0
	if i >= 0 and i < _res_strips.size():
		return _res_strips[i].pulse_scale(r)
	return 1.0


## Für Effekte: Bildpunkt der Münze von Rohstoff r in der eigenen Hand unten, wenn sie gerade Spieler i zeigt;
## sonst Vector2.INF.
func hand_coin_anchor(i: int, r: int) -> Vector2:
	if _hand_panel == null or not _hand_panel.visible or _hand_player != i or r < 0 or r >= _hand_res.get_child_count():
		return Vector2.INF
	var c: Control = _hand_res.get_child(r)
	if c.size == Vector2.ZERO:
		return Vector2.INF
	# Mitte der Münze selbst (links oben im Feld), nicht des ganzen Felds mit der Zahl-Plakette.
	return PixelXform.drawn(c) * (Vector2(c.px, c.px) * 0.5 if "px" in c else c.size * 0.5)

## Für Effekte: Durchmesser (Bildpunkte) der Münze von Rohstoff r in der Hand, wenn sie gerade Spieler i zeigt, sonst
## 0. Die Hand kann verkleinert sein (enge Anzeige, UI 125 %): Eine fliegende Münze geht in genau dieser Größe auf.
func hand_coin_d(i: int, r: int) -> float:
	if not hand_coin_anchor(i, r).is_finite():
		return 0.0
	var c: Control = _hand_res.get_child(r)
	return (float(c.px) if "px" in c else c.size.y) * _hand_panel.get_global_transform_with_canvas().get_scale().x


## Für Effekte: Durchmesser (Bildpunkte) der offenen Münze von Rohstoff r bei Spieler i (0 = keine Leiste).
func res_coin_d(i: int, _r: int) -> float:
	if i < 0 or i >= _res_strips.size():
		return 0.0
	var strip: Control = _res_strips[i]
	return strip.coin_px() * strip.get_global_transform_with_canvas().get_scale().x


## Für Effekte: Bildschirmrechteck der offenen Rohstoffleiste von Spieler i (leer, wenn es keine gibt).
func strip_rect(i: int) -> Rect2:
	if i < 0 or i >= _res_strips.size():
		return Rect2()
	var strip: Control = _res_strips[i]
	return Rect2(strip.get_global_transform_with_canvas() * Vector2.ZERO, strip.size)

## Alles, was eine Spielertafel zeigt; gleiche Signatur = Tafel bleibt stehen. Die Kartenzahl fehlt bewusst:
## sie ändert sich bei jeder ankommenden Karte und wird in _update_card_counts ohne Neuaufbau gesetzt.
func _tile_sig(game, p) -> Array:
	return [p.people_id, p.color(), p.display_name(), p.index == _active_of(game), game.public_vp(p.index),
		p.dev_cards.size(), p.played_guards, game.longest_road_holder == p.index, game.largest_army_holder == p.index,
		game.ability_cooldown(p.index), int(p.ability_charge), p.index == you, p.ability_level()]


## Signaturfelder, die _tile_body_update ohne Neuaufbau setzen kann (Platz 3, „am Zug“, kann immer jede Tafel).
## Klassisch: Siegpunkte, Entwicklungskarten, Wächter, Abklingzeit, Ladung, Stufe der Volksfähigkeit.
func _tile_live_fields() -> Array:
	return [4, 5, 6, 9, 10, 12]


## Passt eine stehende Tafel an die neue Signatur an; false = geht nicht, dann wird sie neu gebaut.
func _tile_update(tile: Control, game, p, before: Array, sig: Array) -> bool:
	if before.size() != sig.size():
		return false
	var live := _tile_live_fields()
	for k in sig.size():
		if k != 3 and not live.has(k) and sig[k] != before[k]:
			return false
	if not _tile_body_update(tile, game, p, before, sig):
		return false
	if bool(before[3]) != bool(sig[3]):
		_tile_set_active(tile, p, bool(sig[3]))
	return true


## Inhalt (Zahlen, Ladering) der klassischen Tafel ohne Neuaufbau nachziehen.
func _tile_body_update(tile: Control, game, p, before: Array, sig: Array) -> bool:
	var mark = tile.get_node_or_null("AbilityMark")
	if (int(sig[9]) > 0) != (mark != null):
		return false  # Ladering kommt oder geht: neu bauen
	var labels := [["VpPlaque", str(game.public_vp(p.index))], ["DevPlaque", str(p.dev_cards.size())], ["GuardPlaque", str(p.played_guards)]]
	for pair in labels:
		var pl := tile.find_child(pair[0], true, false)
		var ls: Array = pl.find_children("*", "Label", true, false) if pl != null else []
		if ls.is_empty():
			return false
		(ls[0] as Label).text = pair[1]
	if mark != null and (before[9] != sig[9] or before[10] != sig[10] or before[12] != sig[12]):
		mark.cooldown = maxi(1, int(sig[9]))
		mark.charge = int(p.ability_charge)
		mark.level = p.ability_level()
		mark.max_level = p.ability_max_level()
		mark.queue_redraw()
	return true


## Rahmen, Beschläge, Namensfarbe und Schein des Porträts für „am Zug“ oder nicht.
func _tile_set_active(tile: Control, p, is_active: bool) -> void:
	var col: Color = p.color()
	tile.add_theme_stylebox_override("panel", _tile_box(col, is_active))
	_set_studs(tile, is_active)
	var med = tile.get_node_or_null("TileMedallion")
	if med != null:
		med.glow = is_active and tile.get_node_or_null("AbilityMark") == null
	var name_l := tile.get_node_or_null("TileName") as Label
	if name_l != null:
		name_l.add_theme_color_override("font_color", UITheme.FOCUS_TEXT if is_active else UITheme.PARCHMENT)
	tile.queue_redraw()


## Rahmen einer Spielertafel: wartend eine leise Linie; am Zug Doppellinie in der (aufgehellten) Volksfarbe, ein Hauch
## Volksfarbe in der Fläche und ein weicher Schein in derselben Farbe um die Tafel (außerhalb, ohne Layout).
static func _tile_box(col: Color, is_active: bool) -> StyleBox:
	if not is_active:
		return UITheme.frame_box(UITheme.BRASS_DARK, UITheme.WOOD, 2, UITheme.R_M, Vector2(6, 4))
	var key := col.to_html()
	if not _turn_boxes.has(key):
		var sb: StyleBox = UITheme.frame_box(_turn_frame(col), UITheme.WOOD.lerp(col, 0.12), 3, UITheme.R_M, Vector2(6, 4)).duplicate()
		sb.glow = true
		sb.focus_color = _turn_frame(col)
		sb.glow_alpha = TURN_GLOW
		_turn_boxes[key] = sb
	return _turn_boxes[key]


static var _turn_boxes := {}


## Rahmenfarbe der Tafel am Zug: die Volksfarbe, bei dunklen Völkern (Bergvolk 1,3:1 auf Holz)
## so weit aufgehellt, dass der Rahmen deutlicher ist als der matte Messingrand der anderen Tafeln (2,0:1).
static func _turn_frame(col: Color) -> Color:
	return UITheme.people_text(col, UITheme.WOOD, 0.0, TURN_FRAME_CONTRAST)


## Beschläge in den Ecken (am Zug) an- oder abschalten.
func _set_studs(tile: Control, on: bool) -> void:
	if on and not tile.has_meta("studs"):
		var cb := func(): UITheme.draw_corner_studs(tile, Rect2(Vector2.ZERO, tile.size))
		tile.draw.connect(cb)
		tile.set_meta("studs", cb)
	elif not on and tile.has_meta("studs"):
		tile.draw.disconnect(tile.get_meta("studs"))
		tile.remove_meta("studs")


## Kopfband über dem Spiel (Kartentisch): links Zug und wer am Zug ist, mittig das Ornament, rechts das Ziel.
## Der Archipel-Modus füllt es mit Monumentstufen als Ziel (a_base_hud.gd).
func _head_band() -> bool:
	return true


func _build_head() -> void:
	_head = UITheme.band(true, UITheme.HEAD_BAND_H)
	_head.name = "Kopfband"  # i18n: aus
	add_child(_head)
	move_child(_head, 0)
	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 14
	left.add_child(KtArt.rect(KtArt.icon("wuerfel", 20.0), Vector2(20, 20)))
	_head_turn = UITheme.label("", "mark")
	_head_turn.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	left.add_child(_head_turn)
	var dot := Label.new()
	dot.text = "◆"
	dot.add_theme_font_size_override("font_size", UITheme.MIN_FONT)
	dot.add_theme_color_override("font_color", UITheme.GOLD_SHADE)
	left.add_child(dot)
	_head_shield = KtArt.rect(KtArt.shield("", 17.0), Vector2(17, 21))
	left.add_child(_head_shield)
	_head_name = UITheme.label("", "mark")
	_head_name.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	left.add_child(_head_name)
	for c in left.get_children():
		(c as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_head.add_child(left)
	var orn := KtArt.rect(KtArt.head_ornament(130.0, UITheme.OLD_GOLD), Vector2(130, 22))
	orn.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	orn.offset_left = -65
	orn.offset_right = 65
	orn.offset_top = -11
	orn.offset_bottom = 11
	_head.add_child(orn)
	_head_orn = orn
	_head_left = left
	_head_goal = UITheme.label("", "mark")
	_head_goal.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	_head_goal.name = "KopfZiel"  # i18n: aus
	_head_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_head_goal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Rechtsbündig und nach links wachsend: Ein langes Ziel („Goal: 3 monument stages“ bei UI 125 %) bleibt im Bild.
	_head_goal.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_head_goal.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_head_goal.offset_right = -16
	_head_goal.offset_left = -16
	_head.add_child(_head_goal)


func _update_head(game) -> void:
	if _head == null or game == null:
		return
	var act := _active_of(game)
	var p = game.players[act] if act >= 0 and act < game.players.size() else null
	_set_head(int(game.turn_number), act, p, tr("Ziel: %d Punkte") % int(game.cfg.get("win_points", 10)))


## Inhalt des Kopfbands: Zug (0 = Aufbau), wer am Zug ist (Spieler p, Index act) und das Ziel als fertiger Text.
## Klassisch und Archipel (a_base_hud.gd) füllen es gleich; neu gesetzt wird nur, wenn sich etwas ändert.
func _set_head(turn: int, act: int, p, goal_text: String) -> void:
	var sig := [turn, act, p.people_id if p != null else "", p.display_name() if p != null else "", goal_text, TranslationServer.get_locale()]
	if sig == _head_sig:
		return
	_head_sig = sig
	_head_turn.text = tr("Aufbau") if turn <= 0 else tr("Zug %d") % turn
	_head_name.text = str(sig[3])
	_head_shield.texture = KtArt.shield(str(sig[2]), 17.0, p.color() if p != null else null)
	_head_shield.visible = p != null
	_head_goal.text = goal_text
	# Lange Namen, große Schrift: Das Ornament weicht, bevor der Text hineinläuft.
	var half := _head_orn.size.x * 0.5 + 16.0
	_head_orn.visible = _head_left.offset_left + _head_left.get_combined_minimum_size().x < _vp_size().x * 0.5 - half \
		and _vp_size().x - 16.0 - _head_goal.get_minimum_size().x > _vp_size().x * 0.5 + half


## Wer am Zug ist (Tafel hervorgehoben und eingerückt). Der Archipel-Modus überschreibt das (a_base_hud.gd).
func _active_of(game) -> int:
	return int(game.active)


func _tile_pos(i: int) -> Vector2:
	return Vector2(ACTIVE_SHIFT if i == _active else 0.0, i * (TILE.y + TILE_GAP))


## Tafel eines Spielers, in beiden Spielen dieselbe: Rahmen (am Zug in Volksfarbe mit Beschlägen), links das
## Medaillon, rechts der Name in Zierschrift; was das jeweilige Spiel zählt, ergänzt _tile_body.
func _player_tile(game, p) -> Control:
	var is_active: bool = p.index == _active_of(game)
	var col: Color = p.color()
	var tile := Panel.new()
	tile.size = TILE
	tile.custom_minimum_size = TILE
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", _tile_box(col, is_active))
	_set_studs(tile, is_active)

	var med = Medallion.make(p.people_id, col, MEDALLION_PX)
	med.position = MEDALLION_POS
	med.size = Vector2(MEDALLION_PX, MEDALLION_PX)
	med.glow = is_active
	med.name = "TileMedallion"
	tile.add_child(med)

	var name_l := Label.new()
	name_l.name = "TileName"
	# Spielername; Computer heißen wie im Protokoll „Computer – Bergvolk“, passt das nicht, kurz „Bergvolk (PC)“.
	var tn := tile_name(p, TILE.x - 78, 15)
	# Abschneiden vor dem Text: Sonst merkt sich das Schild die Breite des ganzen Namens und ragt über die Tafel.
	name_l.clip_text = true
	name_l.text = tn.text
	name_l.tooltip_text = p.display_name()
	name_l.position = Vector2(72, 2)
	name_l.add_theme_font_override("font", UITheme.font_title())
	name_l.add_theme_font_size_override("font_size", int(tn.px))
	# Lange Namen werden kleiner, dann „…“.
	UITheme.fit_text(name_l, int(tn.px))
	name_l.custom_minimum_size.y = 0.0
	name_l.size = Vector2(TILE.x - 84, 22)
	name_l.add_theme_color_override("font_color", UITheme.FOCUS_TEXT if is_active else UITheme.PARCHMENT)
	tile.add_child(name_l)
	_tile_body(tile, game, p)
	if p.index == you:
		# „Du“-Schild unten rechts: das ist dein Platz.
		var du := PanelContainer.new()
		du.name = "Du"
		du.mouse_filter = Control.MOUSE_FILTER_IGNORE
		du.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.GOLD, UITheme.R_M))
		var dl := Label.new()
		dl.text = "Du"
		dl.add_theme_font_override("font", UITheme.font_bold())
		dl.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
		dl.add_theme_color_override("font_color", UITheme.GOLD)
		du.add_child(dl)
		# An der rechten unteren Ecke ausgerichtet: bei großer Schrift wächst das Schild nach innen, nie aus der Tafel.
		var du_size := du.get_combined_minimum_size()
		du.position = Vector2(minf(TILE.x - 40.0, TILE.x - du_size.x - 6.0), minf(TILE.y - 28.0, TILE.y - du_size.y - 6.0))
		tile.add_child(du)
	return tile


## Inhalt der Tafel im klassischen Spiel: unter dem Medaillon der Kartenrücken mit der Zahl der Handkarten; rechts
## Siegpunkt-Plakette, Entwicklungskarten und Wächter, darunter Marker (Handelsweg, Wache); um
## das Porträt der Ladering der Volksfähigkeit. Plätze: Zeile 1 bei (72, 27), Zeile 2 bei (72, 60).
func _tile_body(tile: Control, game, p) -> void:
	# Volksfähigkeit als Ring um das Porträt, für alle sichtbar (ability_mark.gd). Er ersetzt den Goldschein am Zug,
	# damit Gold am Porträt nur „bereit“ heißt; wer dran ist, zeigen Rahmen und Einrückung.
	var cd: int = game.ability_cooldown(p.index)
	if cd > 0:
		tile.get_node("TileMedallion").glow = false
		var mark = AbilityMark.make(p.people_id, p.color(), int(p.ability_charge), cd, MEDALLION_PX, true, true)
		mark.level = p.ability_level()
		mark.max_level = p.ability_max_level()
		mark.position = MEDALLION_POS
		tile.add_child(mark)
		# Das Wappenschild unten rechts am Porträt liegt dort, wo der Ring verläuft: als eigene Lage über dem Ring,
		# sonst schneidet der Ring quer durch das Wappen.
		var med = tile.get_node("TileMedallion")
		if Medallion.avatar(p.people_id) != null:
			_shield_over_ring(tile, med, p)
	var card = GameCard.back(p.color(), shown_cards(p.index), CARD_PX)
	card.name = "CardBack"
	card.position = CARD_POS
	card.size = CARD_PX
	tile.add_child(card)
	var row := HBoxContainer.new()
	row.position = Vector2(72, 27)
	row.add_theme_constant_override("separation", 5)
	var vp_plaque := _plaque("stern", str(game.public_vp(p.index)), 22, true)
	vp_plaque.name = "VpPlaque"
	row.add_child(vp_plaque)
	var dev_plaque := _plaque("karten", str(p.dev_cards.size()), 16)
	dev_plaque.name = "DevPlaque"
	row.add_child(dev_plaque)
	var guard_plaque := _plaque("schild", str(p.played_guards), 16)
	guard_plaque.name = "GuardPlaque"
	row.add_child(guard_plaque)
	tile.add_child(row)

	var marks := HBoxContainer.new()
	marks.position = Vector2(72, 60)
	marks.add_theme_constant_override("separation", 5)
	# Titel als „+2“ in Gold: nicht mit dem Wächter-Zähler (Schild + Anzahl) zu verwechseln.
	var bonus := "+%d" % int(game.cfg.get("bonus_points", 2))
	if game.longest_road_holder == p.index:
		marks.add_child(_title_plaque("strasse", bonus, "Längster Handelsweg"))
	if game.largest_army_holder == p.index:
		marks.add_child(_title_plaque("schild", bonus, "Stärkste Wache"))
	tile.add_child(marks)


## Wappenschild des Porträts als eigene Lage über dem Ladering (Medaillon zeichnet es dann nicht selbst).
func _shield_over_ring(tile: Control, med, p) -> void:
	med.shield = false
	var crest := Control.new()
	crest.name = "TileShield"
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	crest.position = MEDALLION_POS
	crest.size = Vector2(MEDALLION_PX, MEDALLION_PX)
	var pid: String = p.people_id
	var pcol: Color = p.color()
	crest.draw.connect(func(): Medallion._shield(crest, crest.size, pid, pcol, UITheme.OFF_TINT if med.dim else Color.WHITE))
	tile.add_child(crest)


## Plakette: Symbol + Zahl auf dunklem Holz mit Messingrand. big: Siegpunkte (größer, Goldrand).
func _plaque(sym: String, num: String, px: float, big := false, border: Color = UITheme.BRASS) -> Control:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if big and sym == "stern":
		# Siegpunkte: Siegel mit der Zahl in Goldlicht (KtArt.seal), feste Größe.
		pc.free()
		return UITheme.seal_badge(num, SEAL_PX)
	# Zähler: Linien-Symbol und Zahl ohne Kasten; ein Titel (eigene Randfarbe) bleibt eine kleine Plakette.
	var plain := not big and border == UITheme.BRASS
	if plain:
		var none := StyleBoxEmpty.new()
		none.set_content_margin_all(2)
		pc.add_theme_stylebox_override("panel", none)
	else:
		pc.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.GOLD if big else border, UITheme.R_L))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.add_child(SymbolIcon.make(sym, px + 4.0 if plain else px))
	if num != "":
		var l := Label.new()
		l.text = num
		l.add_theme_font_override("font", UITheme.font_bold())
		l.add_theme_font_size_override("font_size", UITheme.FS_BODY if big else UITheme.FS_SMALL)
		l.add_theme_color_override("font_color", UITheme.GOLD if big else UITheme.PARCHMENT)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
	pc.add_child(h)
	return pc


## Titel (Längster Handelsweg, Stärkste Wache): Symbol und „+2“ in Gold, Goldrand.
func _title_plaque(sym: String, num: String, _title: String) -> Control:
	var pc := _plaque(sym, num, 16, false, UITheme.GOLD)
	pc.name = "Title_" + sym
	var h: HBoxContainer = pc.get_child(0)
	(h.get_child(1) as Label).add_theme_color_override("font_color", UITheme.GOLD)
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
	# Abstand aus dem gemessenen Rest der Hand: Karten fächern sich so eng auf, dass keine unter die Aktionsleiste
	# ragt (vorher lag bei drei Arten die dritte halb unter der Leiste).
	var n := maxi(1, counts.size() if show_dev else 1)
	var room := HAND_W - 20.0 - _hand_owner.get_combined_minimum_size().x - _hand_res.get_combined_minimum_size().x - 16.0
	var sep := 3 if n <= 1 else clampi(floori((room - n * DEV_CARD.x) / (n - 1)), -26, 3)
	_hand_dev.add_theme_constant_override("separation", sep)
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
	_hand_name.text = pl.short_name()  # „Anna“ statt „Anna – Bergvolk“ (Wappen zeigt das Volk)
	_place_hand_plate()


## Namensschild links auf der oberen Kante der Hand, halb über dem Rahmen.
func _place_hand_plate() -> void:
	if _hand_plate == null:
		return
	_hand_plate.visible = _hand_panel.visible and _hand_name.text != ""
	_hand_plate.reset_size()
	var k := _hand_panel.scale.x
	_hand_plate.position = Vector2(_hand_panel.position.x + 14.0 * k, _hand_panel.position.y - _hand_plate.size.y * 0.5 * k)


func hide_hand() -> void:
	_hand_panel.visible = false


## Sind private Karten (Entwicklungskarten; bei verdeckten Rohstoffen die ganze Hand) gerade zu sehen?
func private_cards_shown() -> bool:
	return _hand_panel != null and _hand_panel.visible and not _hand_dev_hidden


# --- Texte -----------------------------------------------------------------------

func set_prompt(text: String) -> void:
	_prompt.text = text
	# Die feste Aufforderungszeile oben ist weg (Mattis 18.12.); der Text bleibt für Tests und Vorlesen.
	# Wichtige Hinweise zeigt cue() kurz als Band, die Anleitung hat eine eigene Tafel (coach.gd).

func set_hint(text: String) -> void:
	_hint.text = text
	_hint.visible = true
	_fill_hint_row("", "")
	_hint_shade.modulate.a = 0.0 if text == "" else 1.0


## Hinweiszeile als Tastenbilder: base in der Grundschreibweise („A: setzen · +: Pause“), kind = Controller.
## _hint.text behält die ausgeschriebene Fassung (für Tests und Vorlesen), sichtbar ist die Bildzeile.
func set_hint_keys(kind: String, base: String) -> void:
	_hint.text = ControllerType.hint_text(kind, base)
	_hint.visible = false
	_fill_hint_row(kind + "|" + base + "|" + str(_hint_owner.get("people", "")), base, kind)


## Pause offen: Die Tastenzeile des Spiels verschwindet, sonst stünden zwei Zeilen mit widersprüchlichen Tasten
## untereinander („Esc Weiter“ über „Esc Pause“). Nur ausgeblendet; Inhalt und Lage bleiben.
func cover_hints(on: bool) -> void:
	_hint_row.visible = not on
	_hint_shade.visible = not on
	_hint.modulate.a = 0.0 if on else 1.0


## Wem die nächste Tastenzeile gilt (Sofa): people = Volk des Menschen, leer = niemand Bestimmtes.
## Steht vor set_hint_keys; die Tasten selbst bleiben, wo sie sind (die Zeile wächst nach links).
func set_hint_owner(people: String, col := Color.WHITE) -> void:
	_hint_owner = {} if people == "" else {"people": people, "color": col}


## Volk des Wappens, das gerade vor der Tastenzeile steht (Sofa), sonst leer.
func hint_owner() -> String:
	var med := _hint_row.get_node_or_null("HintOwner")
	return str(med.people_id) if med != null else ""


## Maus: Befehl der Tastenzeile unten rechts unter pos, leer = keiner.
func hint_hover(pos: Vector2) -> StringName:
	return KeyHints.hover(_hint_row, pos)


func _fill_hint_row(sig: String, base: String, kind := "generic") -> void:
	if sig == _hint_sig:
		return
	_hint_sig = sig
	_hint_base = base
	_hint_kind = kind
	KeyHints.fill(_hint_row, kind, base, UITheme.KEY_GLYPH, UITheme.FS_BODY, true)
	# Der Verlauf gehört zur Zeile: ohne Tasten (Fenster mit eigenen Tasten offen) bleibt der Rand frei.
	_hint_shade.modulate.a = 0.0 if base == "" else 1.0
	if base != "" and not _hint_owner.is_empty():
		# Sofa: Wappen in Spielerfarbe vorn, damit jeder sieht, wessen Gerät diese Tasten meint.
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(4, 0)
		_hint_row.add_child(gap)
		_hint_row.move_child(gap, 0)
		var med = Medallion.make(str(_hint_owner.people), _hint_owner.color, HINT_OWNER_PX)
		med.name = "HintOwner"
		med.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		med.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint_row.add_child(med)
		_hint_row.move_child(med, 0)
	# Auf der Aktionsleiste (beide Spiele) steht dazu die Taste der Volkskarte (K / rechter Stickdruck).
	if KeyHints.is_bar(base):
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(16, 0)
		_hint_row.add_child(gap)
		var key := ButtonGlyph.make(kind, &"volk", UITheme.KEY_GLYPH)
		key.set_meta("cmd", &"volk")
		_hint_row.add_child(key)
		var l := KeyHints.key_text(kind, "Volk", UITheme.FS_BODY, true)
		l.set_meta("cmd", &"volk")
		_hint_row.add_child(l)
	# Mit Finger: Die Knöpfe füllen die (dann 44 Punkte hohe) Zeile ganz, sonst träfe die Fingerkuppe am oberen Rand
	# schon die Leiste darüber. Am PC unverändert.
	if TouchScale.finger():
		for c in _hint_row.get_children():
			if c is Label and c.has_meta("cmd"):
				(c as Control).size_flags_vertical = Control.SIZE_FILL


## Neue Protokollzeile. player: wessen Wappen davor steht (-1 = keins); turn: Zugnummer für den Verlauf.
## Kommt sie, solange die älteste sichtbare Zeile noch keine LOG_MIN_SECONDS stand, wartet sie kurz.
## kind: Ereignisart („turn“ wird im Verlauf zur Überschrift des Zugs).
## tally (optional) = {head: "Ertrag: ", gains: [{player, amounts}]}: Das Band zeigt die Meldung dann als Bildzeile
## (log_tally.gd: Wappen, Menge, Symbol) statt als Satz; der Verlauf behält den Satz.
func add_log(text: String, player := -1, turn := -1, kind := "", tally := {}) -> void:
	var e := {"text": text, "player": player, "turn": turn, "kind": kind, "people": "", "color": UITheme.PARCHMENT}
	if not tally.is_empty() and not (tally.get("gains", []) as Array).is_empty():
		e.tally = tally
	if _game != null and player >= 0 and player < _game.players.size():
		e.people = _game.players[player].people_id
		e.color = _game.players[player].color()
	e.short = _short_log_text(text)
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


## Text fürs Band: Das Wappen zeigt schon das Volk, also steht der Spieler kurz da („Bergvolk“ statt
## „Computer – Bergvolk“, „Anna“ statt „Anna – Seefahrerbund“). Der Verlauf behält den vollen Text.
func _short_log_text(text: String) -> String:
	if _game == null:
		return text
	for p in _game.players:
		if p.has_method("display_name") and str(p.player_name) != "":
			text = text.replace(p.display_name(), p.people_name() if p.is_computer() else str(p.player_name))
	return text


## Übersetzter Text fürs Band. Vor der Zeile steht das Wappen des Spielers, also entfällt sein Name am Anfang
## („würfelt 1 + 5 = 6.“); mitten im Satz und in der Zugzeile („Zug 8: Anna“) bleiben Namen stehen.
func _log_band_text(e: Dictionary) -> String:
	var text := tr(str(e.get("short", e.text)))
	var p := int(e.player)
	if str(e.people) == "" or _game == null or p < 0 or p >= _game.players.size():
		return text
	var own := tr(_short_log_text(_game.players[p].display_name())) + " "
	return text.substr(own.length()) if text.begins_with(own) else text


## Das Band ist LOG_LINES Zeilen hoch und bleibt so groß. Eine Meldung, die nicht in eine Zeile passt, bekommt
## zwei statt „…“; gezeigt werden die neuesten Meldungen, die zusammen hineinpassen.
## Stehende Zeilen bleiben, wie sie sind: Bei jeder Meldung alle neu zu bauen kostete im Browser fast 2 ms.
func _render_log() -> void:
	var box := _log_panel.get_theme_stylebox("panel")
	var width := LOG_SIZE.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT) - LOG_CREST - 5.0
	var font := UITheme.font_body()
	# Andere Sprache, Breite oder Schrift: alles neu ausmessen.
	var made_for := [TranslationServer.get_locale(), width, font]
	var old := _log_rows
	var fresh := made_for != _log_made_for
	_log_made_for = made_for
	_log_rows = []
	for e in _log_lines:
		var known := old.filter(func(r): return not fresh and is_same(r.e, e))
		_log_rows.append(known[0] if not known.is_empty() else _log_measure(e, width, font))
	var first := _log_rows.size()
	var used := 0
	while first > 0 and used + int(_log_rows[first - 1].need) <= LOG_LINES:
		first -= 1
		used += int(_log_rows[first].need)
	for r in old:
		var at := _log_rows.find_custom(func(n): return is_same(n, r))
		if at < first and r.row != null:
			_log.remove_child(r.row)
			r.row.queue_free()
			r.row = null
	for i in _log_rows.size():
		var r: Dictionary = _log_rows[i]
		if i < first:
			# Zu lang, um noch hineinzupassen: Die gemessene Bildzeile kommt nie ins Band.
			if r.get("tally") != null:
				r.tally.free()
				r.tally = null
			continue
		if r.row == null:
			r.row = _log_row(r.e, int(r.e.get("fs", LOG_FONT)), true, int(r.need), r.get("tally"))
			r.tally = null
			_log.add_child(r.row)
		r.row.modulate.a = 0.6 + 0.4 * float(i - first + 1) / (_log_rows.size() - first)
	# Vor dem ersten Eintrag kein leerer Kasten; nur unsichtbar, damit Platz und Ausweichen der Tafeln gleich bleiben.
	_log_panel.self_modulate.a = 0.0 if _log_lines.is_empty() else 1.0


## Wie viele Zeilen des Bands eine Meldung braucht: {e, need, row (noch keine)}.
func _log_measure(e: Dictionary, width: float, font: Font) -> Dictionary:
	if e.has("tally"):
		var tally := _tally(e, width)
		return {"e": e, "need": tally.lines, "row": null, "tally": tally}
	# So viele Zeilen, wie der Text umbrochen braucht (nie „…“); passt er selbst so nicht, wird die Schrift kleiner.
	var t := _log_band_text(e)
	e.erase("fs")
	var fs := LOG_FONT
	var n := _text_lines(font, t, width, fs)
	while n > LOG_LINES and fs > 10:
		fs -= 1
		n = _text_lines(font, t, width, fs)
	if fs != LOG_FONT:
		e.fs = fs
	return {"e": e, "need": mini(n, LOG_LINES), "row": null}


func _text_lines(font: Font, t: String, width: float, fs: int) -> int:
	# Zeilenhöhe mit derselben Messung (get_height zählt die gekürzten Ober- und Unterlängen anders).
	var one := font.get_multiline_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).y
	var two := font.get_multiline_string_size("0\n0", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).y
	var h := font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, width, fs).y
	return maxi(1, 1 + roundi((h - one) / maxf(1.0, two - one)))


## Bild eines Guts im Protokoll (Archipel setzt seine zehn Güter); Standard: die fünf Rohstoffe.
var log_icon := Callable()


## Bildzeile zu einer Ertragsmeldung, in die Breite width gelegt.
func _tally(e: Dictionary, width: float) -> LogTally:
	var t := LogTally.new()
	t.head = tr(str(e.tally.get("head", ""))).strip_edges().trim_suffix(":")
	t.font_size = LOG_FONT
	for g in e.tally.gains:
		var items: Array = []
		for i in (g.amounts as Array).size():
			if int(g.amounts[i]) > 0:
				items.append([int(g.amounts[i]), log_icon.call(i) if log_icon.is_valid() else Res.icon(i)])
		var p := int(g.player)
		if not items.is_empty():
			t.groups.append({"crest": Crest.texture(_game.players[p].people_id) if _game != null and p >= 0 and p < _game.players.size() else null, "items": items})
	t.arrange(width + LOG_CREST + 5.0, LOG_LINES)
	return t


## Eine Zeile: Wappen (oder Leerraum) und Text. clip: Band (umbrochen auf lines Zeilen), sonst Verlauf.
## tally: schon gemessene Bildzeile, sonst entsteht sie hier.
func _log_row(e: Dictionary, font: int, clip: bool, lines := 1, tally: LogTally = null) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5 if clip else 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size.y = LOG_ROW_H * lines if clip else 0.0
	if clip and e.has("tally"):
		if tally == null:
			var box := _log_panel.get_theme_stylebox("panel")
			tally = _tally(e, LOG_SIZE.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT) - LOG_CREST - 5.0)
		row.add_child(tally)
		return row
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
	l.text = _log_band_text(e) if clip else str(e.text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if clip:
		if lines > 1:
			# Umbruch; die feste Breite kommt vom Band (autowrap meldet keine Mindestbreite).
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.max_lines_visible = lines
			l.custom_minimum_size.y = LOG_ROW_H * lines
			crest.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		else:
			l.clip_text = true
	else:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", UITheme.INK if clip else UITheme.PARCHMENT)
	if clip:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return row


## Bildschirmfläche des Protokolls (Maus: Klick öffnet den Verlauf).
func log_rect() -> Rect2:
	if _log_panel == null:
		return Rect2()
	var r := _log_panel.get_global_rect()
	# Mit Finger trifft das Protokoll (öffnet den Verlauf) mindestens 44 Punkte hoch, auch mit nur einer Zeile:
	# nach unten verlängert, dort liegt nichts anderes Antippbares. Am PC die Tafel selbst.
	var px := TouchScale.pitch_px(get_tree().root) if is_inside_tree() else 0.0
	if r.size.y < px:
		r.size.y = px
	return r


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
	dim.color = UITheme.SCRIM_LIGHT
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
	box.add_theme_constant_override("separation", UITheme.GAP_L)
	panel.add_child(box)
	box.add_child(UITheme.title_label("Verlauf", UITheme.FS_HEADING))
	_history_scroll = ScrollContainer.new()
	_history_scroll.custom_minimum_size = HISTORY_SIZE
	_history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_history_scroll)
	var keys := KeyHints.make(kind, "Hoch/Runter: blättern · B: schließen")
	box.add_child(keys)
	_fill_history()
	UITheme.fade_in(top)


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


func hide_toast() -> void:
	_toast.stop()


## Hinweis zum Würfeln groß unter den schwebenden Würfeln; anchor liefert den Bildpunkt (BoardView.dice_call_pos).
## kind gesetzt (Controller-Typ): Die Taste vor dem Doppelpunkt („Enter: Würfeln“) erscheint als Tastenbild.
## Finger bzw. Taste/Maus gewechselt: Schild unter den Würfeln des Tastatur-Geräts neu („Tippen“ oder „Enter“).
func _on_touch_mode(_on: bool) -> void:
	# Finger kommt oder geht: Aktionsleiste und Hinweiszeile einmal neu legen (danach fest).
	_fit_rooms.call_deferred()
	_place_action_area.call_deferred()
	if _dice_call != null and _dice_call.visible and _dice_call_kind in ["keyboard", "touch"]:
		var DiceInput = load("res://scripts/game/dice_input.gd")
		show_dice_call(DiceInput.roll_call(DiceInput.KEYBOARD, false, _dice_call_kind), _dice_call_anchor, _dice_call_kind)


func show_dice_call(text: String, anchor := Callable(), kind := "") -> void:
	_dice_call_kind = kind
	text = tr(text)  # vor dem Zerlegen: „Würfeln“ allein steht nicht in der Tabelle
	_dice_call_full = text
	var glyph := _dice_call.get_node_or_null("Glyph")
	if glyph != null:
		_dice_call.remove_child(glyph)
		glyph.queue_free()
	var colon := text.find(": ")
	# Touch: kein Tastenbild, der ganze Satz („Tippen: Würfeln“) steht im Schild.
	if kind != "" and colon > 0 and ControllerType.eff(kind) != "touch":
		_dice_call.text = text.substr(colon + 2)
		# Links ausgerichtet: zentriert würde das Label den ungleichen Rand (Platz fürs Tastenbild) ignorieren.
		_dice_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var g := ButtonGlyph.make(kind, &"accept", UITheme.KEY_GLYPH_LARGE)
		g.name = "Glyph"
		_dice_call.add_child(g)
		_dice_call.add_theme_stylebox_override("normal", UITheme.frame_box(UITheme.GOLD, UITheme.WOOD, 3, UITheme.R_L, Vector2(18, 6)))
		var box := _dice_call.get_theme_stylebox("normal").duplicate() as StyleBox
		var gw: float = g.custom_minimum_size.x
		box.content_margin_left = 18 + gw + 10
		_dice_call.add_theme_stylebox_override("normal", box)
	else:
		_dice_call.text = text
		_dice_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dice_call.add_theme_stylebox_override("normal", UITheme.frame_box(UITheme.GOLD, UITheme.WOOD, 3, UITheme.R_L, Vector2(18, 6)))
	_dice_call.size = Vector2.ZERO
	_dice_call_anchor = anchor
	_dice_call.visible = true
	_place_dice_call()


func hide_dice_call() -> void:
	_dice_call.visible = false


func dice_call_text() -> String:
	return _dice_call_full if _dice_call.visible else ""


func _place_dice_call() -> void:
	var vp := _vp_size()
	var at: Vector2 = _dice_call_anchor.call() if _dice_call_anchor.is_valid() else Vector2.INF
	if at == Vector2.INF:
		at = vp * 0.5 + Vector2(0, 90)
	else:
		at.x -= UITheme.hud_inset(get_viewport_rect().size)  # Anker in Bildkoordinaten, die Oberfläche ist eingerückt
	var sz := _dice_call.get_combined_minimum_size()
	_dice_call.size = sz
	var g := _dice_call.get_node_or_null("Glyph") as Control
	if g != null:
		g.position = Vector2(18, (sz.y - g.custom_minimum_size.y) * 0.5)
	_dice_call.position = (at - Vector2(sz.x * 0.5, 0)).clamp(Vector2.ZERO, (vp - sz).max(Vector2.ZERO))


func toast(text: String, seconds := 2.5, quiet := false) -> void:
	# Hinweis hörbar (Fehlermeldungen „✗ …“ haben ihren eigenen Ton, siehe game_screen._on_blocked).
	if not quiet and not text.begins_with("✗") and (not _toast.visible or _toast.text != text):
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
	var at := Vector2(vp.x * 0.5, vp.y + BAR_TOP - finger_lift() - TOAST_LIFT)
	# Offenes Fenster unten rechts (Handel, Karten, Auswahl), das bis unter das Band reicht: Das Band steht dann
	# über dem Fenster statt auf seinem Text.
	var top := _action_window_top(vp.x * 0.5 + TOAST_HALF_W)
	if top >= 0.0:
		at.y = minf(at.y, maxf(top - TOAST_LIFT, TOAST_MIN_Y))
	_toast.place_center(at, vp)


## Abstand der Bandmitte zur Kante darunter (Leiste oder Fenster), halbe Breite des kleinen Bands und die
## höchste Lage (darüber steht das Hinweis-Band).
const TOAST_LIFT := 34.0
const TOAST_HALF_W := 250.0
const TOAST_MIN_Y := 118.0


## Oberkante eines offenen Fensters im Aktionsbereich, das links von x beginnt (in HUD-Koordinaten); -1 = keins.
func _action_window_top(x: float) -> float:
	if _action_area == null or not _action_area.is_inside_tree():
		return -1.0
	var top := -1.0
	for c in _action_area.get_children():
		if not (c is Control) or not c.visible or _detached.has(c) or c.size.y < 1.0:
			continue
		var r: Rect2 = get_global_transform().affine_inverse() * (c as Control).get_global_rect()
		if r.position.x < x:
			top = r.position.y if top < 0.0 else minf(top, r.position.y)
	return top


## Bildgröße (logisch); außerhalb des Baums (Skript-Tests) die Grundgröße 1280x720.
## Platz für Überblendung und Auswahlfenster nach der Bildgröße: Was größer ist, wird verkleinert statt
## abgeschnitten (UI-Größe 110/125 % = 1164×655 / 1024×576).
func _fit_rooms() -> void:
	var vp := _vp_size()
	_fit_bottom(vp.x)
	if _overlay_fit != null:
		var frame := _overlay_panel.get_theme_stylebox(&"panel").get_minimum_size()
		_overlay_fit.max_size = vp - frame - Vector2(24, 16)
	var area := _action_area
	if area == null:
		return
	var w := 360.0 if dialogs_right else vp.x - (22.0 + HAND_W) - 12.0
	var top := (LOG_TOP + LOG_SIZE.y + 8.0) if dialogs_right else 12.0
	var h := vp.y - top - absf(BAR_BOTTOM) - finger_lift() - 8.0
	for c in area.get_children():
		if c.has_method("factor"):
			c.max_size = Vector2(w, h)


## Hand und Aktionsleiste brauchen nebeneinander 1280 (UITheme.HUD_MIN_W). Ist die Oberfläche schmaler (UI-Größe
## 110/125 % bei 16:9, 16:10, 4:3), werden beide zusammen verkleinert, statt dass „Zug beenden“ rechts aus dem Bild
## ragt. Feste Lage je Bildgröße; Hover und Fokus ändern daran nichts.
## Mit Finger auf kleinem Bild: so viel höher stehen Aktionsleiste und Hinweiszeile, damit die Hinweisknöpfe
## (Handeln, Zugende, Pause, Volk) mindestens 44 Punkte hoch sind (Canvas-px; 0 am PC). Gilt fest, solange der
## Finger spielt (gesetzt beim ersten Tippen bzw. im Browser mit Touchscreen von Anfang an).
func finger_lift() -> float:
	if not is_inside_tree() or not lift_for_finger:
		return 0.0
	return lift_px()


## Wie finger_lift, ohne HUD (Archipel-Leiste a_action_bar.gd, Infozeile a_hud.gd).
static func lift_px() -> float:
	return maxf(0.0, TouchScale.pitch_px((Engine.get_main_loop() as SceneTree).root) - HINT_ROW_H)


## Höhe der Hinweiszeile am unteren Rand (über 4 px Rand), am PC.
const HINT_ROW_H := 30.0
## Ohne false hebt sich die Leiste mit Finger an (klassisch und Archipel).
var lift_for_finger := true


func _fit_bottom(w: float) -> void:
	if _hand_panel == null or _bar_area == null:
		return
	var lift := finger_lift()
	_hint_row.offset_top = -4.0 - HINT_ROW_H - lift
	_hint.offset_top = -30.0 - lift
	var k := minf(1.0, w / UITheme.HUD_MIN_W)
	var h := BAR_BOTTOM - BAR_TOP
	_hand_panel.scale = Vector2(k, k)
	_hand_panel.offset_left = 12.0 * k
	_hand_panel.offset_right = 12.0 * k + HAND_W
	# Unterkante bleibt bei BAR_BOTTOM: die (unskalierte) Fläche beginnt um h · k darüber.
	_hand_panel.offset_top = BAR_BOTTOM - h * k
	_hand_panel.offset_bottom = _hand_panel.offset_top + h
	_bar_area.scale = Vector2(k, k)
	_bar_area.offset_left = (22.0 + HAND_W) * k
	_bar_area.offset_right = _bar_area.offset_left + (w - 12.0 - _bar_area.offset_left) / k - w
	_bar_area.offset_bottom = _hand_panel.offset_bottom - lift
	_bar_area.offset_top = _hand_panel.offset_top - lift
	if _hand_plate != null:
		_hand_plate.scale = Vector2(k, k)
	_place_hand_plate()


func _vp_size() -> Vector2:
	if not is_inside_tree():
		return Vector2(1280, 720)
	var v := get_viewport_rect().size
	return v - Vector2(2.0 * UITheme.hud_inset(v), 0.0)


## Breite Bildschirme (über 16:9): Die Oberfläche steht mittig in 16:9 (UITheme.hud_inset); Abdunkelung und
## Schatten unter der Tastenzeile reichen trotzdem über das ganze Bild.
func _apply_inset() -> void:
	if not is_inside_tree():
		return
	var inset := UITheme.hud_inset(get_viewport_rect().size)
	offset_left = inset
	offset_right = -inset
	for c in [_overlay, _hint_shade, _head, _vignette]:
		if c != null:
			c.offset_left = -inset
			c.offset_right = inset


## Kurzer Hinweis oben über dem Brett, was jetzt zu tun ist (Aufbau, Sturm versetzen, Abwerfen …), im Stil
## der Ereignis-Bänder; ersetzt die frühere feste Aufforderungszeile. player: Wappen und Farbe des Volks – sie sagen,
## wer gemeint ist, der Name gehört nicht in den Text (er steht in der Kopfzeile).
## Derselbe Text für denselben Spieler kurz hintereinander erscheint nur einmal (Bildschirm wird oft neu aufgebaut).
func cue(text: String, player := -1, seconds := 3.2) -> void:
	var now := Time.get_ticks_msec()
	if text == _cue_text and player == _cue_player and (_cue.playing() or now - _cue_at < 6000):
		return
	_cue_text = text
	_cue_player = player
	_cue_at = now
	_cue.reduced = reduced_motion()
	_cue.emblem = null
	_cue.accent = UITheme.GOLD.darkened(0.2)
	if _game != null and player >= 0 and player < _game.players.size():
		_cue.accent = _game.players[player].color()
		_cue.emblem = Crest.texture(_game.players[player].people_id)
	# Höchstens so breit wie die Lücke zwischen Spielerspalte und Protokoll (schmale Fenster, große Schrift).
	_cue.max_w = _cue_room()
	_cue.text = text
	_cue.play(seconds, 0.2, 0.3)
	_place_cue()


## Hinweis-Band sofort wegnehmen (die Aufforderung ist erledigt).
func hide_cue() -> void:
	_cue.stop()
	_cue_text = ""


func cue_text() -> String:
	return _cue.text if _cue.playing() else ""


func _place_cue() -> void:
	var vp := _vp_size()
	# Zwischen Spielerspalte und Protokoll mittig, damit das Band das Protokoll nicht verdeckt.
	var gap := _cue_gap()
	_cue.place_center(Vector2(gap.x + gap.y * 0.5, 30.0 + (UITheme.HEAD_BAND_H if _head_band() else 0.0)), vp)


## Lücke für das Hinweis-Band: (linker Rand, Breite).
func _cue_gap() -> Vector2:
	var vp := _vp_size()
	var left := BOARD_MARGINS[0] as float
	var right := vp.x - (LOG_SIZE.x + LOG_RIGHT + 8.0 if _log_panel != null and _log_panel.visible else 12.0)
	return Vector2(left, right - left)


## Breitestes Hinweis-Band ohne die Enden: so breit wie die Lücke (die Enden und der Rand des Bands sind
## durchsichtig, das sichtbare Band bleibt darin).
func _cue_room() -> float:
	return minf(EventRibbon.MAX_W, maxf(EventRibbon.MIN_W, _cue_gap().y))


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
		_action_area.offset_top = BAR_BOTTOM - finger_lift()
		_action_area.offset_bottom = BAR_BOTTOM - finger_lift()
		_action_area.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_action_area.alignment = BoxContainer.ALIGNMENT_END
		_action_area.grow_horizontal = Control.GROW_DIRECTION_END


## Zeigt ein Auswahlfenster (Handel, Abwerfen …) oder – bar = true – eine Aktionsleiste unten.
## null räumt beide Plätze. Gibt zurück, ob ein Fenster (keine Leiste) offen ist.
func set_action(widget: Control, bar := false) -> bool:
	_place_action_area()
	var target: Control = _bar_area if bar else _action_area
	var now := Time.get_ticks_msec()
	if _action_area.get_child_count() > 0:
		_window_seen_ms = now
	for c in _action_area.get_children():
		_window_out(c)
	for c in _bar_area.get_children():
		if c == widget and bar:
			continue
		# Leisten erst am Ende des Bilds abhängen und freigeben: Kommt im selben Durchlauf dieselbe Leiste wieder
		# (Aktionsleiste nach jeder Eingabe, game_screen._main_menu), bleibt sie einfach stehen. Abhängen und
		# wieder Einhängen zeichnete und ordnete jeden Knopf neu (rund 8 ms). Bis dahin ruht sie.
		if not _detached.has(c):
			_detached.append(c)
			c.set_meta("hud_process_mode", c.process_mode)
			c.process_mode = Node.PROCESS_MODE_DISABLED
	if not _detached.is_empty() and not _free_queued:
		_free_queued = true
		_free_detached.call_deferred()
	if widget == null:
		return false
	if _detached.has(widget):
		_detached.erase(widget)
		widget.process_mode = widget.get_meta("hud_process_mode", Node.PROCESS_MODE_INHERIT)
		widget.remove_meta("hud_process_mode")
		if widget.get_parent() == target:
			return not bar
	if widget is PanelContainer:
		widget.add_theme_stylebox_override("panel", frame(UITheme.BRASS, Vector2(10, 6) if bar else Vector2(16, 12)))
		if not bar:
			add_studs(widget)
	if not bar:
		# Unten rechts: dort liegt meist Meer, die Inselmitte bleibt frei.
		widget.size_flags_horizontal = Control.SIZE_SHRINK_END if not dialogs_right else Control.SIZE_FILL
	if widget.get_parent() != null:
		widget.get_parent().remove_child(widget)
	if bar:
		_bar_area.add_child(widget)
	else:
		var box := UITheme.fit_box(widget, Vector2.ZERO)
		# Löst es ein Fenster ab, das gerade ausblendet, verschwindet das alte sofort (nie zwei übereinander).
		for g in _window_ghosts.get_children() if _window_ghosts != null else []:
			g.queue_free()
		_action_area.add_child(box)
		_fit_rooms()
		# Ein Fenster, das neu aufgeht, blendet kurz ein (Lage und Größe fest, Eingaben sofort). Löst ein Fenster
		# ein anderes ab oder baut sich neu (jede Eingabe im Handel), steht es sofort da, sonst flackerte es.
		if now - _window_seen_ms > WINDOW_FADE_GAP_MS:
			UITheme.fade_in(box, UITheme.T_FAST)
		_window_seen_ms = now
	# Noch einmal mit Inhalt: Folgt im selben Bild ein gleich großes Fenster, meldet der Container keine neue
	# Mindestgröße, und das Fenster läge unter dem Bildrand.
	_place_action_area()
	# Manche Fenster kennen ihre Höhe erst nach der Größenberechnung am Ende des Bilds.
	_place_action_area.call_deferred()
	return not bar


## Wann zuletzt ein Auswahlfenster offen war; kurz danach blendet ein neues nicht ein (set_action).
const WINDOW_FADE_GAP_MS := 300
var _window_seen_ms := -100000

## Geschlossene Fenster, die noch ausblenden (UITheme.fade_out_free): am selben Platz, ohne Eingabe.
var _window_ghosts: Control


## Fenster c ist zu: sofort aus dem Fensterplatz (Eingaben gelten gleich wieder dem Spiel), dort, wo es stand,
## blendet es in T_FAST aus.
func _window_out(c: Control) -> void:
	var at := c.global_position
	var sz := c.size
	_action_area.remove_child(c)
	if not is_inside_tree() or sz == Vector2.ZERO:
		c.queue_free()
		return
	if _window_ghosts == null:
		_window_ghosts = Control.new()
		_window_ghosts.name = "WindowGhosts"
		_window_ghosts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_window_ghosts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_action_area.get_parent().add_child(_window_ghosts)
		_action_area.get_parent().move_child(_window_ghosts, _action_area.get_index())
	_window_ghosts.add_child(c)
	c.global_position = at
	c.size = sz
	UITheme.fade_out_free(c)


## Abgehängte Fenster und Leisten, die am Ende des Bilds freigegeben werden (set_action).
var _detached: Array = []
var _free_queued := false


func _free_detached() -> void:
	_free_queued = false
	for c in _detached:
		if is_instance_valid(c):
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			if c.get_meta("hud_keep", false):
				# Wird wiederverwendet (Aktionsleiste); wer es aufhebt, gibt es frei.
				c.process_mode = c.get_meta("hud_process_mode", Node.PROCESS_MODE_INHERIT)
				c.remove_meta("hud_process_mode")
			else:
				c.queue_free()
	_detached.clear()


## Leiste oder Fenster ist weggeräumt und wird am Ende des Bilds freigegeben (kann mit set_action zurückkommen).
func is_detached(widget: Control) -> bool:
	return is_instance_valid(widget) and _detached.has(widget)


# --- Überblendungen ---------------------------------------------------------------

## Vollbild-Abdeckung, z. B. groß „Handelsliga“ (title), klein darunter „ist am Zug“ (text). people_id: Porträt-Medaillon des Volks
## (sonst die Volksform). Weitere Inhalte (Angebot, Rangliste) kommen über show_offer/show_victory.
## band = false (Angebot, Sieg): ohne das Zugwechsel-Band der Effekte, ein altes Band wird ausgeblendet.
func show_overlay(title: String, text: String, symbol_shape := "", symbol_color := Color.WHITE, people_id := "", band := true) -> void:
	_overlay.visible = true
	_overlay_crown = false
	_fit_rooms()
	UITheme.fit_line_off(_overlay_title)
	_overlay_title.add_theme_color_override("font_color", UITheme.GOLD)
	_overlay_title.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_HEADING))
	# Ausgewogen umbrechen (Kritik 23.12. F8: „AM ZUG“ stand allein in Zeile 2). Nur auf Deutsch: Übersetzte Titel
	# sind anders gebaut („Turn: …“) und brechen von selbst um; der Text bleibt der deutsche Schlüssel.
	_overlay_title.text = title
	if atr(title) == title:
		_overlay_title.text = UITheme.balanced_lines(title, UITheme.font_title(), UITheme.fs(UITheme.FS_HEADING),
			OVERLAY_TEXT_W - 12.0)
	_overlay_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_medallion.custom_minimum_size = Vector2(108, 108)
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
	_overlay_panel.add_theme_stylebox_override("panel", UITheme.frame_box(edge, UITheme.WOOD, 4 if band else 3, UITheme.R_L, Vector2(30, 20)))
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


## Tafel „Seit deinem Zug“ im Abdeckbild: fill(einhängen, Platz) baut sie ein. Das Porträt steht
## schon in der Tafel, das große darüber entfällt, ebenso die Zeile unter dem Namen.
func overlay_summary(fill: Callable) -> void:
	_overlay_medallion.visible = false
	_overlay_text.visible = false
	# Titel einzeilig: auch bei großer Schrift bleibt der Platz für die Tafel.
	var font: Font = UITheme.font_title()
	var px := UITheme.fs(UITheme.FS_HEADING)
	_overlay_title.text = _overlay_title.text.replace("\n", " ")  # Umbruch aus show_overlay zurücknehmen
	while px > 18 and font.get_string_size(_overlay_title.atr(_overlay_title.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 620.0:
		px -= 1
	_overlay_title.add_theme_font_size_override("font_size", px)
	_overlay_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	var v := get_viewport_rect().size
	fill.call(overlay_add, Vector2(v.x - 120.0, v.y - 195.0))
	# Der Titel kann dabei schmaler geworden sein: Das Schild im nächsten Bild neu einpassen und mittig setzen.
	(_overlay_panel.get_parent() as Container).queue_sort.call_deferred()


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
## by_name: Sofa (mehrere Menschen hier) – der Empfänger steht mit Namen statt „Du“ da.
func show_offer(from_pl, to_pl, give: Array, want: Array, can_pay: bool, kind := "generic", by_name := false) -> void:
	show_overlay("Handelsangebot", "", "", to_pl.color(), to_pl.people_id, false)
	_overlay_medallion.visible = false
	_offer = OfferCard.new()
	_offer.setup(from_pl, to_pl, to_pl.res, give, want, can_pay, kind, to_pl.short_name() if by_name else "Du")
	_offer_buttons = _offer.buttons
	_overlay_extra.add_child(_offer)


## Maus über dem Angebot: &"accept"/&"back" über dem jeweiligen Knopf, sonst &"".
func offer_hover(pos: Vector2) -> StringName:
	return _offer.hover(pos) if is_instance_valid(_offer) else &""


## Siegtafel (victory_board.gd) im Abdeckbild; bei einer Niederlage gedämpfte Überschrift. stats und opts siehe dort.
## Liefert die Tafel (Knöpfe über handle/hover).
func show_victory(game, winner: int, hint: String, stats: Dictionary = {}, opts: Dictionary = {}) -> Control:
	var w = game.players[winner]
	var head: Dictionary = VictoryBoard.headline(game, winner, opts.get("humans", []))
	show_overlay(head.title, hint, "", w.color(), w.people_id, false)
	# Der Titel steht in einer Zeile (Schriftstufen statt Umbruch, auch auf Englisch und bei 720 Zeilen).
	UITheme.fit_line(_overlay_title)
	# Kleiner als beim Zugwechsel: die Tafel soll auch bei 720 Zeilen ganz ins Bild passen.
	_overlay_medallion.custom_minimum_size = Vector2(72, 72)
	if head.lost:
		_overlay_title.add_theme_color_override("font_color", UITheme.PARCHMENT)
	# Kartentisch: Gewinner im Lichtkegel, Kopfornament hinter dem Porträt, Trenner unter dem Titel.
	_overlay_crown = true
	_overlay_title.queue_redraw()
	(_overlay_medallion.get_parent() as CanvasItem).queue_redraw()
	var board = VictoryBoard.new()
	board.setup(game, winner, func(p): return vp_breakdown(game, p), stats, opts)
	_overlay_extra.add_child(board)
	return board


## Siegtafel: Kopf mit Lichtkegel und Ornament (show_victory setzt es, show_overlay nimmt es zurück).
var _overlay_crown := false
## Lichtkegel von oben auf das Porträt: oben so breit, unten so breit (Pixel bei 720 Zeilen), Deckkraft oben.
const CROWN_CONE := Vector2(40, 250)
const CROWN_CONE_ALPHA := 0.3


## Hinter dem Porträt der Siegtafel (aus dem draw-Signal der Spalte, also unter dem Porträt): Lichtkegel in Pergament,
## der vom oberen Rand der Tafel auf den Gewinner fällt, und das Kopfornament, dessen Schnörkel links und rechts
## neben dem Porträt herausstehen.
func _draw_overlay_crown(ob: Control) -> void:
	if not _overlay_crown or not _overlay_medallion.visible:
		return
	var m: Rect2 = _overlay_medallion.get_rect()
	var cx: float = m.get_center().x
	var top := -ob.position.y - 30.0
	var bottom: float = m.end.y + m.size.y * 0.9
	var lit := Color(UITheme.PARCHMENT, CROWN_CONE_ALPHA)
	var off := Color(UITheme.PARCHMENT, 0.0)
	ob.draw_polygon(PackedVector2Array([Vector2(cx - CROWN_CONE.x * 0.5, top), Vector2(cx + CROWN_CONE.x * 0.5, top),
		Vector2(cx + CROWN_CONE.y * 0.5, bottom), Vector2(cx - CROWN_CONE.y * 0.5, bottom)]),
		PackedColorArray([lit, lit, off, off]))
	var ow := roundf(m.size.x * 3.6)
	var orn: Texture2D = load("res://scripts/ui/kt_art.gd").head_ornament(ow)
	var oh := roundf(ow * 44.0 / 260.0)
	ob.draw_texture_rect(orn, Rect2(cx - ow * 0.5, m.get_center().y - oh * 0.5, ow, oh), false)


## Trenner unter dem Titel der Siegtafel.
func _draw_overlay_title_divider() -> void:
	if _overlay_crown:
		UITheme.draw_head_divider(_overlay_title)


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


func hide_overlay() -> void:
	_overlay.visible = false


## Tastenhinweis der Überblendung als Tastenbild statt Text (base in Grundschreibweise, z. B. „A: weiter“).
func overlay_keys(kind: String, base: String) -> void:
	for c in _overlay_keys.get_children():
		_overlay_keys.remove_child(c)
		c.queue_free()
	key_row(_overlay_keys, kind, base, UITheme.KEY_GLYPH_LARGE, UITheme.FS_BODY)
	_overlay_keys.visible = true


## Füllt row mit Tastenbildern und Texten zu base (Grundschreibweise).
static func key_row(row: HBoxContainer, kind: String, base: String, glyph := UITheme.KEY_GLYPH, font := UITheme.FS_BODY) -> void:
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
