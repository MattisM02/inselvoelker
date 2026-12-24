extends RefCounted
## Würfeln per Eingabe: Schütteln erkennen (Joy-Con-Bewegungssensor) und Hinweistexte je Gerät.
## Ohne Autoloads, damit Tests es direkt laden können.

const ControllerType = preload("res://scripts/ui/controller_type.gd")
const KEYBOARD := -1  # wie InputRouter.KEYBOARD


## Text unter den schwebenden Würfeln (je nach Gerät, mit Schütteln nur bei Bewegungssensor).
## kind: Controller-Typ (ControllerType), bestimmt die Beschriftung der Bestätigen-Taste.
static func roll_call(device: int, shake: bool, kind := "generic") -> String:
	if device == KEYBOARD and ControllerType.touch:
		return ControllerType.hint_text("touch", "A: Würfeln")
	if device == KEYBOARD:
		var keys := keyboard_roll_keys()
		if keys == [KEY_SPACE, KEY_ENTER]:
			return "Leertaste / Enter: Würfeln"
		# Umbelegt (Optionen „Tastenbelegung“): die Tasten nennen, die jetzt würfeln.
		var names: Array[String] = []
		for k in keys:
			names.append(TranslationServer.translate(ControllerType.keycode_label(k)))
		return " / ".join(names) + ": " + TranslationServer.translate("Würfeln")
	return ControllerType.hint_text(kind, "A: Würfeln") + (" · oder schütteln" if shake else "")


## Tasten der Tastatur, die würfeln (wie A): die Leertaste, solange sie keine andere Haupttaste ist, und die
## Haupttaste von „Bestätigen“ (Grundbelegung Enter; siehe InputRouter.keymap).
static func keyboard_roll_keys() -> Array:
	var accept := int(ControllerType.key_overrides.get(&"accept", KEY_ENTER))
	var out: Array = []
	var space_taken := false
	for cmd in ControllerType.key_overrides:
		if cmd != &"accept" and int(ControllerType.key_overrides[cmd]) == KEY_SPACE:
			space_taken = true
	if not space_taken and accept != KEY_SPACE:
		out.append(KEY_SPACE)
	out.append(accept)
	return out


## Kann dieses Gerät per Schütteln würfeln (Controller mit Bewegungssensor, z. B. Joy-Con)?
static func can_shake(device: int) -> bool:
	return device >= 0 and Input.has_joy_motion_sensors(device)


## Ist acc gegenüber dem geglätteten Wert avg ein Ruck über threshold_g (in Vielfachen von g)?
static func is_shake(acc: Vector3, avg: Vector3, g: float, threshold_g: float) -> bool:
	return (acc - avg).length() / maxf(g, 0.001) > threshold_g


## Würfeln durch Gedrückthalten: Kraft 0..1 nach held Sekunden; voll nach full Sekunden (dice.hold_full).
static func hold_force(held: float, full: float) -> float:
	return clampf(held / maxf(full, 0.05), 0.0, 1.0)
