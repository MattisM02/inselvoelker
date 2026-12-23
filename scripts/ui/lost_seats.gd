extends RefCounted
## Getrennte Controller, gemeinsam für klassisches Spiel und Archipel (game_screen, a_screen):
## Abdeckbild „Controller von X getrennt“, Platzwahl „Wer bist du?“ bei mehreren getrennten Plätzen.

const Hud = preload("res://scripts/ui/hud.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const I18n = preload("res://scripts/core/i18n.gd")

## So lange nach dem Abdeckbild zählt kein Druck: Wer gerade hämmert, übernimmt nicht aus Versehen.
const GUARD_MS := 600

const TITLE := "Controller von %s getrennt"
const TEXT := "Controller wieder verbinden oder mit einem anderen Gerät den Platz übernehmen. Bis dahin ruht die Partie."
const WHO := "Wer bist du? %d Plätze sind getrennt – wähle deinen eigenen."
const KEYS := "A: Platz übernehmen"
const KEYS_MANY := "Links/Rechts: Platz wählen · A: Platz übernehmen"
const TAKEN := "%s spielt jetzt mit %s weiter."


static func keys(lost: int) -> String:
	return KEYS_MANY if lost > 1 else KEYS


## Tastenbilder: die eines verbundenen Controllers, sonst die der Tastatur.
static func kind() -> String:
	var pads: Array = InputRouter.connected_joypads()
	return InputRouter.device_kind(int(pads[0])) if not pads.is_empty() else "keyboard"


## Abdeckbild für den gewählten Platz zeigen. lost = Anzahl getrennter Plätze.
static func show(hud, who: String, color: Color, people_id: String, lost: int) -> void:
	var text: String = tr_text(TEXT)
	if lost > 1:
		text += "\n" + I18n.fill(WHO, [lost])
	hud.show_overlay(I18n.fill(TITLE, [who]), "", "", color, people_id)
	# Erklärung zuerst, darunter die Tasten (gleiche Schrift wie der Text des Abdeckbilds).
	var label: Label = hud._overlay_text.duplicate()
	label.name = "lost_text"
	label.text = text
	label.visible = true
	hud.overlay_add(label)
	var row := HBoxContainer.new()
	row.name = "lost_keys"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	Hud.key_row(row, kind(), keys(lost), 30.0, UITheme.FS_BODY)
	hud.overlay_add(row)


static func tr_text(de: String) -> String:
	return String(TranslationServer.translate(de))
