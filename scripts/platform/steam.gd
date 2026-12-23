extends RefCounted
## Steam-Schicht: Erfolge (Achievements) und Steam-Rückrufe, ohne Steam-SDK-Pflicht.
## Ist GodotSteam installiert (Singleton „Steam“), meldet sie freigeschaltete Erfolge an Steam.
## Ohne GodotSteam tut sie nach außen nichts: Erfolge werden nur lokal in user://achievements.cfg vermerkt,
## damit sie beim ersten Start mit Steam nachgereicht werden können.
## Nutzung: const SteamLayer = preload("res://scripts/platform/steam.gd")
##          SteamLayer.init()                # einmal beim Start (main.gd)
##          SteamLayer.tick()                # jedes Bild (Steam-Rückrufe)
##          SteamLayer.unlock("FIRST_WIN")

## Steam-App-ID; 0 = noch keine (dann nimmt GodotSteam die steam_appid.txt bzw. den Steam-Client).
const SafeFile = preload("res://scripts/core/safe_file.gd")

const APP_ID := 0
const LOCAL_PATH := "user://achievements.cfg"
const SECTION := "erfolge"

## Pfad der lokalen Liste; leer = nichts speichern. main.gd setzt LOCAL_PATH, Tests lassen ihn leer.
static var path := ""
## GodotSteam-Singleton oder null.
static var _steam: Object = null
static var _tried := false
## Lokal freigeschaltete Erfolge: id -> Unix-Zeit.
static var _local: Dictionary = {}
static var _loaded := false
## Freigeschaltet, aber noch nicht an Steam gemeldet (z. B. vor dem ersten Start mit Steam).
static var _pending: Array = []
## Wird bei jedem neuen Erfolg mit der Kennung aufgerufen (Meldung im Spiel, main.gd).
static var on_unlock := Callable()


## Versucht Steam zu starten. Liefert true, wenn Steam läuft. Ohne GodotSteam: false, kein Fehler.
static func init() -> bool:
	if _tried:
		return _steam != null
	_tried = true
	_load()
	if not Engine.has_singleton("Steam"):
		return false
	var s: Object = Engine.get_singleton("Steam")
	var ok := false
	if s.has_method("steamInitEx"):
		var r = s.call("steamInitEx", true, APP_ID)
		ok = typeof(r) == TYPE_DICTIONARY and int(r.get("status", 1)) == 0
	elif s.has_method("steamInit"):
		var r2 = s.call("steamInit", true)
		ok = typeof(r2) == TYPE_DICTIONARY and int(r2.get("status", 0)) == 1
	if not ok:
		push_warning("Steam nicht gestartet: Spiel läuft ohne Steam weiter.")
		return false
	_steam = s
	# Lokal schon freigeschaltete Erfolge nachreichen.
	for id in _local:
		_pending.append(id)
	_flush()
	return true


static func available() -> bool:
	return _steam != null


## Steam-Rückrufe verarbeiten; ohne Steam nichts.
static func tick() -> void:
	if _steam != null and _steam.has_method("run_callbacks"):
		_steam.call("run_callbacks")


## Schaltet einen Erfolg frei (doppelt ist harmlos). Liefert true, wenn er neu ist.
static func unlock(id: String) -> bool:
	_load()
	if _local.has(id):
		return false
	_local[id] = int(Time.get_unix_time_from_system())
	_save()
	_pending.append(id)
	_flush()
	if on_unlock.is_valid():
		on_unlock.call(id)
	return true


static func is_unlocked(id: String) -> bool:
	_load()
	return _local.has(id)


static func unlocked() -> Array:
	_load()
	return _local.keys()


## Neu laden (z. B. nach Ändern von path); in Tests: alles vergessen.
static func reset() -> void:
	_local = {}
	_pending = []
	_loaded = false


static func _flush() -> void:
	if _steam == null or _pending.is_empty():
		return
	for id in _pending:
		if _steam.has_method("setAchievement"):
			_steam.call("setAchievement", id)
	if _steam.has_method("storeStats"):
		_steam.call("storeStats")
	_pending.clear()


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_local = {}
	if path == "":
		return
	var cf := ConfigFile.new()
	if SafeFile.load_config(cf, path) != OK:
		return
	if cf.has_section(SECTION):
		for key in cf.get_section_keys(SECTION):
			_local[key] = int(cf.get_value(SECTION, key, 0))


static func _save() -> void:
	if path == "":
		return
	var cf := ConfigFile.new()
	for id in _local:
		cf.set_value(SECTION, id, _local[id])
	var err := SafeFile.save_config(cf, path)
	if err != OK:
		push_warning("Erfolge nicht gespeichert (%s)" % error_string(err))
