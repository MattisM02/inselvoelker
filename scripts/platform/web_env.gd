extends Node
## Eigenheiten des Browsers (Web-Export). Unter Windows, Linux und auf der Konsole ist nichts davon aktiv:
## is_web() ist dort immer falsch, und main.gd hängt diesen Knoten nur im Browser ein.
## - Vollbild: Browser erlauben es nur auf einen Klick oder Tastendruck hin und beenden es selbst mit Esc.
##   Der Knoten gleicht deshalb ab, was wirklich zu sehen ist (mode_seen), und hält Esc im Vollbild für das
##   Spiel fest, wo der Browser das kann (Keyboard Lock: Chrome, Edge).
## - Tab im Hintergrund: Der Browser hält das Spiel an. Beim Verdecken meldet der Knoten Fokusverlust (das
##   Spiel pausiert wie beim Raustabben unter Windows) und schaltet den Ton stumm.
## - Privates Fenster: Spielstände leben nur bis zum Schließen; storage_note() liefert den Hinweis fürs Menü.
## - Hochformat: Tafel „Bitte Gerät drehen“ (rotate_notice.gd) über allem.

signal storage_note_changed

## Tests: 1 = so tun, als liefe das Spiel im Browser; 0 = nie; -1 = echt.
static var force := -1
## Privates Fenster erkannt (Browser-Auskunft, siehe _PRIVATE_JS).
static var private_window := false

## Vollbild wie es die Optionen gerade zeigen (true = Vollbild) und Rückmeldung, wenn der Browser etwas
## anderes zeigt (z. B. Esc hat das Vollbild beendet, oder der Browser hat es verweigert).
var mode_wanted := Callable()
var mode_seen := Callable()

## So lange darf die Anzeige vom Wunsch abweichen, bevor sie als verweigert gilt (der Wechsel braucht einige Bilder).
const _SETTLE_S := 0.6
const _BUS := 0  # Master

var _full := false
var _differs_s := 0.0
var _hidden := false
var _muted_before := false
var _vis_cb: JavaScriptObject
var _private_known := false
var _notice: CanvasLayer

## Privates Fenster: Chrome/Edge geben dort weniger Speicherplatz frei als der Skriptspeicher groß ist;
## Firefox kennt dort keine Service Worker; Safari verweigert das Dateisystem der Seite.
const _PRIVATE_JS := """
(function () {
	window.__iv_privat = null;
	var fertig = function (v) { if (window.__iv_privat === null) { window.__iv_privat = v; } };
	try {
		if (navigator.storage && navigator.storage.persist) { navigator.storage.persist().catch(function () {}); }
		var ua = navigator.userAgent;
		if (/Firefox/.test(ua)) { fertig(navigator.serviceWorker === undefined); return; }
		if (window.performance && performance.memory && navigator.storage && navigator.storage.estimate) {
			navigator.storage.estimate().then(function (e) {
				fertig(e.quota < performance.memory.jsHeapSizeLimit);
			}, function () { fertig(false); });
			return;
		}
		if (navigator.storage && navigator.storage.getDirectory) {
			navigator.storage.getDirectory().then(function () { fertig(false); }, function () { fertig(true); });
			return;
		}
		fertig(false);
	} catch (e) { fertig(false); }
})();
"""  # i18n: aus


static func is_web() -> bool:
	return force == 1 or (force < 0 and OS.has_feature("web"))


## Hinweis fürs Hauptmenü, wenn Spielstände in diesem Browser nicht bleiben; sonst leer.
static func storage_note() -> String:
	if not is_web():
		return ""
	if private_window:
		return "Privates Fenster: Spielstände gehen beim Schließen verloren."
	if force < 0 and not OS.is_userfs_persistent():
		return "Dieser Browser speichert nichts: Spielstände gehen beim Schließen verloren."
	return ""


## Im Hochformat ist das Spiel nicht bedienbar (Maßstab 0,3): Tafel „Bitte Gerät drehen“.
## Handy und Tablet im Browser: Die 3D-Welt wird mit höchstens so vielen Bildpunkten gerechnet (1600 × 900).
## Ein Handy meldet leicht 2532 × 1170 Bildpunkte, hat aber einen Bruchteil der Grafikleistung eines PCs; Texte und
## Tafeln bleiben in voller Schärfe (sie liegen über der 3D-Welt).
const MAX_3D_PIXELS := 1600 * 900
const MIN_3D_SCALE := 0.5


## Anteil der Auflösung für die 3D-Welt (1 = voll) bei dieser Bildgröße; ohne Touch (PC) immer 1.
static func cap_3d(size: Vector2i, touch: bool) -> float:
	if not touch or size.x * size.y <= MAX_3D_PIXELS:
		return 1.0
	return clampf(sqrt(float(MAX_3D_PIXELS) / float(size.x * size.y)), MIN_3D_SCALE, 1.0)


static func portrait(size: Vector2) -> bool:
	return size.y > size.x


## Einladungslink (vorbereitet für Online im Browser, N1): Code aus der Adresse, z. B.
## https://…/?code=K7P2QX -> "K7P2QX"; ungültig oder ohne Code "". Verbindet nichts.
static func invite_code() -> String:
	if not OS.has_feature("web"):
		return ""
	var loc = JavaScriptBridge.get_interface("location")
	if loc == null:
		return ""
	return load("res://scripts/net/net_code.gd").from_query(str(loc.search))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_notice = load("res://scripts/ui/rotate_notice.gd").new()
	add_child(_notice)
	if not OS.has_feature("web"):
		return
	_full = _is_full()
	JavaScriptBridge.eval(_PRIVATE_JS, true)
	_vis_cb = JavaScriptBridge.create_callback(_on_visibility)
	var doc := JavaScriptBridge.get_interface("document")
	if doc != null:
		doc.addEventListener("visibilitychange", _vis_cb)
	_report_first_frame()


## Das Ladebild der Seite (tools/web/shell.html) bleibt stehen, bis das Menü wirklich zu sehen ist.
func _report_first_frame() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	JavaScriptBridge.eval("if (window.ivBereit) { window.ivBereit(); }", true)  # i18n: aus


func _process(delta: float) -> void:
	var size := Vector2(get_tree().root.size)
	_notice.set_shown(portrait(size))
	if not OS.has_feature("web"):
		return
	_poll_private()
	var full := _is_full()
	if full != _full:
		_full = full
		_lock_keys(full)
	if mode_wanted.is_valid() and bool(mode_wanted.call()) != full:
		_differs_s += delta
		if _differs_s >= _SETTLE_S and mode_seen.is_valid():
			_differs_s = 0.0
			mode_seen.call(full)
	else:
		_differs_s = 0.0


static func _is_full() -> bool:
	return DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED


## Im Vollbild gehört Esc sonst dem Browser (verlässt das Vollbild); mit Keyboard Lock kommt Esc im Spiel an
## (Pause/Zurück), langes Halten verlässt das Vollbild weiterhin. Am Handy das Querformat festhalten.
func _lock_keys(on: bool) -> void:
	if on:
		JavaScriptBridge.eval("""
			try { if (navigator.keyboard && navigator.keyboard.lock) { navigator.keyboard.lock(['Escape']).catch(function () {}); } } catch (e) {}
			try { if (screen.orientation && screen.orientation.lock) { screen.orientation.lock('landscape').catch(function () {}); } } catch (e) {}
		""", true)  # i18n: aus
	else:
		JavaScriptBridge.eval("""
			try { if (navigator.keyboard && navigator.keyboard.unlock) { navigator.keyboard.unlock(); } } catch (e) {}
		""", true)  # i18n: aus


func _poll_private() -> void:
	if _private_known:
		return
	var v = JavaScriptBridge.eval("window.__iv_privat === null ? -1 : (window.__iv_privat ? 1 : 0)", true)  # i18n: aus
	if v == null or int(v) < 0:
		return
	_private_known = true
	if int(v) == 1 and not private_window:
		private_window = true
		storage_note_changed.emit()


## Tab verdeckt oder wieder vorn. Läuft direkt im Ereignis des Browsers, auch wenn das Spiel gerade steht.
func _on_visibility(_args: Array) -> void:
	var hidden := str(JavaScriptBridge.eval("document.visibilityState", true)) == "hidden"  # i18n: aus
	set_hidden(hidden)


## Verdeckt: Fokusverlust melden (die Partie pausiert, gehaltene Tasten lösen sich) und Ton aus.
func set_hidden(hidden: bool) -> void:
	if hidden == _hidden:
		return
	_hidden = hidden
	if hidden:
		_muted_before = AudioServer.is_bus_mute(_BUS)
		AudioServer.set_bus_mute(_BUS, true)
	else:
		AudioServer.set_bus_mute(_BUS, _muted_before)
	# Meist meldet der Browser den Fokusverlust schon selbst (Spielfläche verliert den Fokus); nur nachholen.
	var router := get_node_or_null("/root/InputRouter")
	if router != null and bool(router.focused) == hidden:
		get_tree().root.propagate_notification(
			NOTIFICATION_APPLICATION_FOCUS_OUT if hidden else NOTIFICATION_APPLICATION_FOCUS_IN)
