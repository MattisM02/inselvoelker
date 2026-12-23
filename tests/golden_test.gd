extends "res://tools/bilder_tour.gd"
## Golden-Bild-Test: fester Rundgang (tools/bilder_tour.gd), jedes Bild mit tests/golden/<name>.webp verglichen.
## Braucht ein Fenster und feste Bildrate:
##   godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 --resolution 1280x720 res://tests/golden_test.tscn
## Abweichungen: neues Bild und Differenzbild in ../entwuerfe/golden_diff (oder -- --out=<ordner>).
## Gewollte Änderung? Referenzen mit res://tools/golden_update.tscn erneuern und die Bilder mit committen.


func _init() -> void:
	golden = "compare"
	out = ProjectSettings.globalize_path("res://").path_join("../entwuerfe/golden_diff")
