extends PanelContainer
## Tafel in der Online-Lobby: beim Host der Einladungscode und ob Mitspieler über das Internet hereinkommen
## (sonst, was zu tun ist); beim Gast nur „Verbunden“. Feste Größe: nichts in der Lobby verschiebt sich.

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
	_code.add_theme_font_size_override("font_size", 24)
	_code.add_theme_color_override("font_color", UITheme.GOLD)
	_code.clip_text = true
	box.add_child(_code)
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override("font_size", 14)
	_info.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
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
	var lan: String = session.code_lan()
	match session.reach:
		OnlineSession.Reach.TRYING:
			_info.text = "Kopiert. Gilt im selben WLAN – die Freigabe für das Internet wird gerade versucht …"
		OnlineSession.Reach.OPEN:
			_info.text = "Kopiert. Gilt über das Internet. Für Mitspieler im selben WLAN: %s" % lan
		OnlineSession.Reach.MANUAL:
			_info.text = "Internet: erst im Router Port %d (UDP) an %s weiterleiten. Im selben WLAN: %s" % [session.port, session.lan_ip, lan]
		_:
			_info.text = "Kopiert. Gilt im selben WLAN. Für das Internet: im Router Port %d (UDP) an %s weiterleiten, dann neu hosten." % [session.port, session.lan_ip]
