extends CanvasLayer
## Tafel „Bitte Gerät drehen“ (nur im Browser, siehe web_env.gd): Im Hochformat ist das Spiel nicht bedienbar
## (Maßstab 0,3, Schrift unter 5 px). Die Tafel liegt über allem und schluckt Zeiger und Finger, bis das Bild
## wieder quer steht. Alles wird in Bruchteilen der Bildbreite gezeichnet, weil das Bild im Hochformat stark
## verkleinert ist: Der Text bleibt so am Handy lesbar.

const UITheme = preload("res://scripts/ui/ui_theme.gd")

## Schrifthöhe und Symbolgröße als Anteil der Bildbreite.
const TEXT_SHARE := 0.07
const ICON_SHARE := 0.34

var _panel: Control
var _spin := 0.0


func _init() -> void:
	layer = 120  # über Überblendung (100) und Meldungen
	visible = false
	_panel = Control.new()
	_panel.name = "Tafel"  # i18n: aus
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.draw.connect(_draw_panel)
	add_child(_panel)
	set_process(false)


func set_shown(on: bool) -> void:
	if on == visible:
		return
	visible = on
	_spin = 0.0
	set_process(on)
	_panel.queue_redraw()


## Text der Tafel: am Gerät mit Touch drehen, am Rechner das Fenster breiter ziehen.
static func message() -> String:
	if DisplayServer.is_touchscreen_available():
		return "Bitte Gerät drehen"
	return "Bitte Fenster breiter ziehen"


func _process(delta: float) -> void:
	# Das Gerät im Symbol kippt langsam ins Querformat und zurück.
	_spin = fmod(_spin + delta / 2.4, 1.0)
	_panel.queue_redraw()


func _draw_panel() -> void:
	var size := _panel.size
	_panel.draw_rect(Rect2(Vector2.ZERO, size), UITheme.NIGHT_EDGE)
	var unit := size.x
	var mid := size * 0.5
	# Gerät: abgerundetes Rechteck, das von hoch nach quer kippt (weich hin und zurück).
	var t := smoothstep(0.15, 0.6, _spin) - smoothstep(0.8, 1.0, _spin)
	var icon := unit * ICON_SHARE
	var body := Vector2(icon * 0.56, icon)
	var center := mid - Vector2(0, unit * 0.16)
	_panel.draw_set_transform(center, -t * PI * 0.5)
	var box := StyleBoxFlat.new()
	box.bg_color = UITheme.LEATHER
	box.border_color = UITheme.OLD_GOLD
	box.set_border_width_all(maxi(2, int(unit * 0.008)))
	box.set_corner_radius_all(int(icon * 0.08))
	box.anti_aliasing_size = 1.0
	_panel.draw_style_box(box, Rect2(-body * 0.5, body))
	var inner := StyleBoxFlat.new()
	inner.bg_color = UITheme.NIGHT
	inner.set_corner_radius_all(int(icon * 0.03))
	var inset := body * Vector2(0.12, 0.1)
	_panel.draw_style_box(inner, Rect2(-body * 0.5 + inset, body - inset * 2.0))
	_panel.draw_set_transform(Vector2.ZERO, 0.0)
	# Text: Titelschrift, so groß wie die Breite erlaubt.
	var font := UITheme.font_title()
	var text := tr(message()).to_upper()
	var fs := int(unit * TEXT_SHARE)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var room := size.x * 0.88
	if w > room:
		fs = int(fs * room / w)
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := Vector2(mid.x - w * 0.5, center.y + icon * 0.5 + unit * 0.14)
	_panel.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.GOLD_LIGHT)
