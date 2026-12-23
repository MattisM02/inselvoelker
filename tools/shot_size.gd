extends RefCounted
## Echte Bildgröße für die Bild-Werkzeuge: --size=1920x1080 nach „--“. Godots --resolution reicht nicht, weil das
## Spiel beim Start seine eigene Fenstergröße einstellt (settings.gd); deshalb nach dem Start setzen und vor jedem
## Bild prüfen. Randlos, damit Windows das Fenster nicht auf den Bildschirm verkleinert, und auf dem Bildschirm, auf
## dem das Fenster schon liegt (--screen 1 bleibt der Dell).


## Gewünschte Größe aus den Startargumenten, ZERO = keine Vorgabe.
static func wanted() -> Vector2i:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var v := a.trim_prefix("--size=")
			return Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
	return Vector2i.ZERO


## Fenster auf size bringen; true, wenn es geändert wurde (dann ein paar Bilder warten).
static func apply(w: Window, size: Vector2i) -> bool:
	if size == Vector2i.ZERO or w.size == size:
		return false
	var screen := w.current_screen
	w.mode = Window.MODE_WINDOWED
	w.borderless = true
	w.max_size = Vector2i.ZERO
	w.size = size
	w.position = DisplayServer.screen_get_position(screen)
	return true
