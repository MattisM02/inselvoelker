extends RefCounted
## Würfeln per Eingabe: Schütteln erkennen (Joy-Con-Bewegungssensor) und Hinweistexte je Gerät.
## Ohne Autoloads, damit Tests es direkt laden können.

const ControllerType = preload("res://scripts/ui/controller_type.gd")
const KEYBOARD := -1  # wie InputRouter.KEYBOARD


## Text unter den schwebenden Würfeln (je nach Gerät, mit Schütteln nur bei Bewegungssensor).
## kind: Controller-Typ (ControllerType), bestimmt die Beschriftung der Bestätigen-Taste.
static func roll_call(device: int, shake: bool, kind := "generic") -> String:
	if device == KEYBOARD:
		return "Leertaste / Enter: Würfeln"
	return ControllerType.hint_text(kind, "A: Würfeln") + (" · oder schütteln" if shake else "")


## Kann dieses Gerät per Schütteln würfeln (Controller mit Bewegungssensor, z. B. Joy-Con)?
static func can_shake(device: int) -> bool:
	return device >= 0 and Input.has_joy_motion_sensors(device)


## Ist acc gegenüber dem geglätteten Wert avg ein Ruck über threshold_g (in Vielfachen von g)?
static func is_shake(acc: Vector3, avg: Vector3, g: float, threshold_g: float) -> bool:
	return (acc - avg).length() / maxf(g, 0.001) > threshold_g


## Würfeln durch Gedrückthalten: Kraft 0..1 nach held Sekunden; voll nach full Sekunden (dice.hold_full).
static func hold_force(held: float, full: float) -> float:
	return clampf(held / maxf(full, 0.05), 0.0, 1.0)
