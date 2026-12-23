extends "res://tools/bilder_tour.gd"
## Golden-Bilder bewusst erneuern (nach einer gewollten Änderung am Aussehen), danach die Bilder in tests/golden/
## prüfen und committen:
##   godot --path . --audio-driver Dummy --screen 1 --fixed-fps 60 --resolution 1280x720 res://tools/golden_update.tscn
## Nur einzelne Bilder: -- --only=hauptmenue,lobby


func _init() -> void:
	golden = "update"
