extends PanelContainer
## Tafel in der Online-Lobby: beim Host der kurze Einladungscode mit Knopf „Kopieren“ und ob er schon über das
## Internet gilt; beim Gast nur „Verbunden“. Feste Größe: nichts in der Lobby verschiebt sich, auch der Knopf nicht.
## Kopieren: Klick auf Knopf oder Code, Controller LT, Tastatur Strg+C oder H (Lobby ruft copy_code()).
## Beim Hosten liegt der Code sofort in der Zwischenablage; ein Häkchen am Code zeigt das kurz an.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")

const SIZE := Vector2(1150, 76)
const CODE_W := 520.0
const COPY_SIZE := Vector2(190, 42)
## So lange steht „Kopiert ✓“ am Knopf.
const COPIED_SECONDS := 1.6
## Häkchen am Code nach dem selbsttätigen Kopieren: so lange sichtbar, davon die letzte Spanne Ausblenden.
const TICK_SIZE := 28.0
const TICK_SECONDS := 3.0
const TICK_FADE := 0.6

var session: OnlineSession
var _code: Label
var _info: Label
var _row: HBoxContainer
var _copy: Panel
var _copy_text: Label
var _copied := ""
var _copied_time := 0.0
## Häkchen am Code: feste Fläche in der Zeile (auch unsichtbar belegt), damit der Knopf nie rückt.
var _tick: Control
var _tick_time := 0.0
var _hover := false
## Zuletzt in die Zwischenablage gelegter Text (auch ohne Zwischenablage, für Tests).
var last_copied := ""


func _ready() -> void:
	custom_minimum_size = SIZE
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = 8
	offset_bottom = 8 + SIZE.y
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.BRASS_DARK, Color(UITheme.WOOD_DARK, 0.92), 2, UITheme.R_M, Vector2(14, 3)))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	# Code und Knopf in einer Zeile fester Breite: Der Code steht rechtsbündig direkt am Knopf.
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", UITheme.GAP_L)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_row)
	_code = Label.new()
	_code.custom_minimum_size = Vector2(CODE_W, COPY_SIZE.y)
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_code.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_code.add_theme_font_override("font", UITheme.font_bold())
	_code.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_LEAD))
	_code.add_theme_color_override("font_color", UITheme.GOLD)
	_code.clip_text = true
	_code.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_code)
	_tick = SymbolIcon.make("haken", TICK_SIZE)
	_tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tick.modulate.a = 0.0
	_row.add_child(_tick)
	# Der Knopf ist eine Fläche fester Größe, die Schrift liegt mittig darin und wird beschnitten: Das Häkchen in
	# „Kopiert ✓“ kommt aus einer Ersatzschrift und ist höher als die Buchstaben. Hinge die Größe am Text,
	# wüchse der Knopf beim Kopieren und bei großer Schrift.
	_copy = Panel.new()
	_copy.custom_minimum_size = COPY_SIZE
	_copy.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_copy.clip_contents = true
	_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_copy)
	_copy_text = Label.new()
	_copy_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_copy_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_copy_text.clip_text = true
	_copy_text.add_theme_font_override("font", UITheme.font_bold())
	_copy_text.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	_copy_text.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_copy_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_copy.add_child(_copy_text)
	_copy_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_copy_text.grow_vertical = Control.GROW_DIRECTION_BOTH
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Schrift des Spiels (ohne Angabe käme hier die Systemschrift), so groß wie Nebentext überall.
	_info.add_theme_font_override("font", UITheme.font_body())
	_info.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	_info.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_info.custom_minimum_size = Vector2(SIZE.x - 28, 20)
	_info.clip_text = true
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_info)
	if session != null:
		session.status_changed.connect(refresh)
	_style_copy()
	refresh()


func _process(delta: float) -> void:
	if _tick_time > 0.0:
		_tick_time = maxf(_tick_time - delta, 0.0)
		_tick.modulate.a = clampf(_tick_time / TICK_FADE, 0.0, 1.0)
	if _copied_time > 0.0:
		_copied_time -= delta
		if _copied_time <= 0.0:
			_style_copy()


## Gibt es etwas zu kopieren (Host mit Code)?
func can_copy() -> bool:
	return session != null and session.role == "host" and copy_text() != ""


## Steht gerade das Häkchen „automatisch kopiert“ am Code?
func tick_shown() -> bool:
	return _tick != null and _tick.modulate.a > 0.0


## Was „Kopieren“ in die Zwischenablage legt: nur der Code (Einfügen beim Beitreten klappt so sicher);
## steht der lange Ersatzcode da, dieser.
func copy_text() -> String:
	if session == null or session.role != "host":
		return ""
	var spare := _spare()
	return spare if spare != "" else session.best_code()


## Knopf, Code-Klick, LT oder Strg+C: Code in die Zwischenablage, kurz „Kopiert ✓“ am Knopf.
func copy_code() -> bool:
	var text := copy_text()
	if text == "":
		return false
	_put(text)
	_copied_time = COPIED_SECONDS
	_style_copy()
	Audio.play("ui_confirm", -8.0)
	return true


## Liegt pos auf dem Knopf oder dem Code (beides kopiert)?
func over_copy(pos: Vector2) -> bool:
	if not is_visible_in_tree() or not can_copy():
		return false
	return _copy.get_global_rect().has_point(pos) or _code.get_global_rect().has_point(pos)


## Maus über Knopf oder Code: Knopf leuchtet (Größe und Text bleiben gleich).
func set_hover(on: bool) -> void:
	if on != _hover:
		_hover = on
		_style_copy()


func copy_label() -> String:
	return _copy_text.text if _copy_text != null else ""


func _style_copy() -> void:
	if _copy == null:
		return
	var done := _copied_time > 0.0
	_copy_text.text = "Kopiert ✓" if done else "Kopieren"
	_copy.add_theme_stylebox_override("panel", UITheme.button_box("hover" if (_hover or done) else "normal"))
	_copy_text.add_theme_color_override("font_color", UITheme.GOLD if done else UITheme.PARCHMENT)


func _put(text: String) -> void:
	last_copied = text
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) and DisplayServer.get_name() != "headless":
		DisplayServer.clipboard_set(text)


## Ersatzcode (lang, mit Adresse), nur wenn der Treffpunkt im Internet ausfällt und er angezeigt wird.
func _spare() -> String:
	if session.meet_failed() and session.reach == OnlineSession.Reach.OPEN:
		return session.code_public()
	return ""


func refresh() -> void:
	if session == null or _code == null:
		return
	if session.role == "guest":
		_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_code.custom_minimum_size.x = SIZE.x - 28
		_copy.visible = false
		_tick.visible = false
		_code.text = "Online-Lobby"
		_info.text = "Verbunden. Volk wählen und bereit melden – der Host startet die Partie."
		return
	var code: String = session.best_code()
	_code.text = tr("Einladungscode:  %s") % code
	# Der Code liegt gleich in der Zwischenablage (zum Einfügen in eine Nachricht an die Mitspieler).
	var text := copy_text()
	if text != _copied and text != "":
		_copied = text
		_put(text)
		_tick_time = TICK_SECONDS
		_tick.modulate.a = 1.0
	# Eine Zeile, die sagt, wo der Code gerade gilt (dass er kopiert ist, zeigt das Häkchen). Der Ersatzcode steht nur da, wenn der Treffpunkt ausfällt.
	if session.meet_failed():
		var spare := _spare()
		if spare != "":
			_info.text = tr("Der Treffpunkt im Internet ist nicht erreichbar – Ersatzcode: %s") % spare
		else:
			_info.text = "Gilt gerade nur im selben WLAN – der Treffpunkt im Internet ist nicht erreichbar."
	elif not OnlineSession.internet_enabled:
		_info.text = "Gilt im selben WLAN."
	elif session.meet_online():
		_info.text = "Gib den Code deinen Mitspielern – mehr ist nicht nötig."
	else:
		_info.text = "Der Code wird gerade freigeschaltet …"
