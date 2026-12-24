extends Node
## Musik im Browser nachladen (W3): Im Web-Export steckt die Musik nicht in index.pck (rund 24 MB weniger beim
## ersten Download), sondern in einem eigenen Paket neben index.pck (tools/musik_pack.gd, tools/export_web.sh).
## Nach dem ersten Menübild holt dieser Knoten musik.json (Name des Pakets), lädt das Paket einmal nach user://
## (im Browser: IndexedDB, bleibt für den nächsten Besuch) und hängt es ein; dann blendet die Musik ein.
## Fehler beim Nachladen: still weiter ohne Musik. Unter Windows nie aktiv (Musik liegt im Paket).

const Manifest := "musik.json"
const CacheDir := "user://musik"

## Für Tests: Basis-URL des Servers (sonst aus der Adresse der Seite) und ob es auch außerhalb des Browsers läuft.
var base_url := ""
var force := false
## Fertig (true = Musik eingehängt). Für Tests und Messung.
signal done(ok: bool)

var _http: HTTPRequest


static func wanted() -> bool:
	return OS.has_feature("web") and not ResourceLoader.exists(Audio.MUSIC_DIR + "1_aufbruch.ogg")


func _ready() -> void:
	if not (force or wanted()):
		queue_free.call_deferred()
		return
	if base_url == "":
		base_url = _page_dir()
	_http = HTTPRequest.new()
	_http.download_chunk_size = 1 << 20
	_http.timeout = 120.0
	add_child(_http)
	_run.call_deferred()


func _run() -> void:
	var ok := await _fetch()
	if ok:
		Audio.music_arrived()
	print("web_musik: ", "Musik da" if ok else "ohne Musik")
	done.emit(ok)
	queue_free()


func _fetch() -> bool:
	if base_url == "":
		return false
	# Kleines Verzeichnis zuerst: Name des Pakets (mit Prüfsumme im Namen, damit ein neues Spiel neu lädt).
	_http.download_file = ""
	if _http.request(base_url + Manifest, ["Cache-Control: no-cache"]) != OK:  # i18n: aus
		return false
	var r: Array = await _http.request_completed
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return false
	var info = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if not (info is Dictionary) or not str(info.get("datei", "")).is_valid_filename():
		return false
	var file: String = info.datei
	var path := CacheDir.path_join(file)
	DirAccess.make_dir_recursive_absolute(CacheDir)
	if not FileAccess.file_exists(path) or FileAccess.get_size(path) != int(info.get("groesse", -1)):
		_http.download_file = path
		if _http.request(base_url + file) != OK:
			return false
		r = await _http.request_completed
		_http.download_file = ""
		if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200 or FileAccess.get_size(path) != int(info.get("groesse", -1)):
			DirAccess.remove_absolute(path)
			return false
	_drop_old(file)
	# Nicht ersetzen: das Paket enthält nur Musik, nichts darf Dateien des Spiels überschreiben.
	return ProjectSettings.load_resource_pack(path, false) and ResourceLoader.exists(Audio.MUSIC_DIR + "1_aufbruch.ogg")


## Ältere Musikpakete aus früheren Fassungen löschen (Platz im Browser).
func _drop_old(keep: String) -> void:
	for f in DirAccess.get_files_at(CacheDir):
		if f != keep:
			DirAccess.remove_absolute(CacheDir.path_join(f))


## Ordner der Seite, z. B. http://127.0.0.1:8379/ für http://127.0.0.1:8379/index.html?x=1.
static func _page_dir() -> String:
	if not OS.has_feature("web"):
		return ""
	var href = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)  # i18n: aus
	if not (href is String):
		return ""
	return href.substr(0, href.rfind("/") + 1)
