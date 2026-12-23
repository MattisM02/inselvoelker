extends Node
## Protokoll der Anleitung: spielt Lektion 1 und 2 mit einem Gerät durch (Tastatur, Xbox, PlayStation, Joy-Con)
## und schreibt jeden Hinweistext, jede Tastenzeile und den Würfelruf so, wie der Spieler sie liest, in eine
## Textdatei. Zum Prüfen, ob jede genannte Taste und jeder Schritt zum echten Spiel passt.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tools/anleitung_protokoll.tscn --
##   --out=<datei.txt> [--kind=keyboard|xbox|playstation|joycon_r] [--lang=en]

const Res = preload("res://scripts/core/res.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")

const PAD := 7  # Gerätenummer für den nachgespielten Controller

var _out := "user://anleitung_protokoll.txt"
var _kind := "keyboard"
var _lang := ""
var _lines: Array[String] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--kind="):
			_kind = a.get_slice("=", 1)
		elif a.begins_with("--lang="):
			_lang = a.get_slice("=", 1)
	if _kind != "keyboard":
		InputRouter._kinds[PAD] = _kind
	var main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	add_child(main)
	await _frames(2)
	if _lang != "":
		preload("res://scripts/core/i18n.gd").apply(_lang)
	await _frames(5)
	for lesson in [1, 2]:
		_lines.append("=== Lektion %d (%s, %s) ===" % [lesson, _kind, _lang if _lang != "" else "de"])
		main._start_tutorial(lesson)
		await _frames(10)
		var tut = main.get("_tutorial")
		tut.bot_delay = 0.0
		_press(&"left")  # Gerät melden: ab jetzt nennen alle Hinweise seine Tasten
		await _frames(2)
		var shown := ""
		for i in 8000:
			if not is_instance_valid(tut):
				break
			var now: String = "%s|%s|%s|%s" % [tut.step, tut._shown_text(), tut._hint_base, tut._rolling.is_valid()]
			if now != shown:
				shown = now
				_lines.append("[%s] %s" % [tut.step, tut._shown_text()])
				_lines.append("    Tasten: %s" % _key_line(tut._hint_base))
				if tut._rolling.is_valid():
					_lines.append("    Würfelruf: %s" % _dice_text(tut))
				if tut.step.ends_with("done"):
					break
			var w = tut._widget
			if w != null and w.get("mode") == "counts":
				var before: int = Res.total(w._counts)
				_press(&"up")
				if Res.total(w._counts) == before:
					_press(&"right")
				_press(&"accept")
			elif w != null or tut._board_kind != "" or tut._rolling.is_valid():
				_press(&"accept")
			await _frames(3)
		if is_instance_valid(tut):
			tut.finished.emit()
		await _frames(10)
	var f := FileAccess.open(_out, FileAccess.WRITE)
	f.store_string("\n".join(_lines) + "\n")
	f.close()
	print("ANLEITUNG_PROTOKOLL %s (%d Zeilen)" % [_out, _lines.size()])
	Audio.quit_game(0)


## Tastenzeile so, wie die Tastenbilder sie zeigen: „Enter: Bestätigen · Tab: Pause“.
func _key_line(base: String) -> String:
	var parts: Array[String] = []
	for p in ControllerType.hint_pairs(base):
		var names: Array[String] = []
		for k in p.keys:
			names.append(_key_name(k))
		parts.append(("%s: %s" % ["/".join(names), p.text]) if not names.is_empty() else "„%s“" % p.text)
	return " · ".join(parts)


func _key_name(k: StringName) -> String:
	match k:
		&"updown":
			return "Hoch/Runter" if _kind == "keyboard" else "⯅⯆"
		&"leftright":
			return "Links/Rechts" if _kind == "keyboard" else "⯇⯈"
		&"up":
			return "Hoch"
		&"F1", &"F8":
			return String(k)
	return ControllerType.button_text(_kind, k)


func _dice_text(tut) -> String:
	return str(tut.hud.get("_dice_call_full"))


func _press(a: StringName) -> void:
	var d: int = InputRouter.KEYBOARD if _kind == "keyboard" else PAD
	InputRouter.pressed.emit(d, a)
	InputRouter.released.emit(d, a)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
