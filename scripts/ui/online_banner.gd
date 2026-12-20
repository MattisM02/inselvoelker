extends PanelContainer
## Tafel in der Online-Lobby: beim Host der kurze Einladungscode und ob er schon über das Internet gilt; beim Gast nur „Verbunden“. Feste Größe: nichts in der Lobby verschiebt sich.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")

const SIZE := Vector2(1150, 70)

var session: OnlineSession
var _code: Label
var _info: Label
var _copied := ""


func _ready() -> void:
	custom_minimum_size = SIZE
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = 10
	offset_bottom = 10 + SIZE.y
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.BRASS_DARK, Color(UITheme.WOOD_DARK, 0.92), 2, 10, Vector2(14, 3)))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(box)
	_code = Label.new()
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code.add_theme_font_override("font", UITheme.font_bold())
	_code.add_theme_font_size_override("font_size", UITheme.fs(24))
	_code.add_theme_color_override("font_color", UITheme.GOLD)
	_code.clip_text = true
	box.add_child(_code)
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Schrift des Spiels (ohne Angabe käme hier die Systemschrift), so groß wie Nebentext überall.
	_info.add_theme_font_override("font", UITheme.font_body())
	_info.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	_info.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_info.custom_minimum_size = Vector2(SIZE.x - 28, 20)
	_info.clip_text = true
	box.add_child(_info)
	if session != null:
		session.status_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if session == null or _code == null:
		return
	if session.role == "guest":
		_code.text = "Online-Lobby"
		_info.text = "Verbunden. Volk wählen und bereit melden – der Host startet die Partie."
		return
	var code: String = session.best_code()
	_code.text = "Einladungscode:  %s" % code
	# Der Code liegt gleich in der Zwischenablage (zum Einfügen in eine Nachricht an die Mitspieler).
	if code != _copied and code != "" and DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) and DisplayServer.get_name() != "headless":
		_copied = code
		DisplayServer.clipboard_set(code)
	# Eine Zeile, die sagt, wo der Code gerade gilt. Der Ersatzcode steht nur da, wenn der Treffpunkt ausfällt.
	if session.meet_failed():
		var spare: String = session.code_public() if session.reach == OnlineSession.Reach.OPEN else ""
		if spare != "":
			_info.text = "Kopiert. Der Treffpunkt im Internet ist nicht erreichbar – Ersatzcode: %s" % spare
		else:
			_info.text = "Kopiert. Gilt gerade nur im selben WLAN – der Treffpunkt im Internet ist nicht erreichbar."
	elif not OnlineSession.internet_enabled:
		_info.text = "Kopiert. Gilt im selben WLAN."
	elif session.meet_online():
		_info.text = "Kopiert. Gib den Code deinen Mitspielern – mehr ist nicht nötig."
	else:
		_info.text = "Kopiert. Der Code wird gerade freigeschaltet …"
