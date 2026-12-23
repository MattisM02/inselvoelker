extends SceneTree
## Schreibt die gestochenen Münzen (Rohstoffe, Waren) und die Wappenschilde des Kartentischs als SVG-Dateien nach
## assets/icons und assets/ui. Quelle der Zeichnung ist scripts/ui/kt_art.gd; nach einer Änderung dort neu laufen
## lassen: godot --headless --path . -s res://tools/kt_assets.gd, danach --import.

const KtArt = preload("res://scripts/ui/kt_art.gd")


func _init() -> void:
	for key in ["wood", "brick", "wool", "grain", "ore"]:  # i18n: aus
		_write("res://assets/icons/res_%s.svg" % key, KtArt.coin_svg(key, 64, false))  # i18n: aus
		_write("res://assets/icons/res_%s_klein.svg" % key, KtArt.coin_svg(key, 64, true))  # i18n: aus
	for key in ["planks", "tiles", "cloth", "bread", "block"]:  # i18n: aus
		_write("res://assets/icons/ware_%s.svg" % key, KtArt.coin_svg(key, 64, false))  # i18n: aus
	for id in KtArt.PEOPLE:
		var p: Dictionary = KtArt.PEOPLE[id]
		_write("res://assets/ui/schild_%s.svg" % id, KtArt.shield_svg(id, 100, Color(str(p.color)), str(p.shape), false))  # i18n: aus
		_write("res://assets/ui/schild_%s_klein.svg" % id, KtArt.shield_svg(id, 100, Color(str(p.color)), str(p.shape), true))  # i18n: aus
	quit()


func _write(path: String, svg: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(svg + "\n")
	f.close()
	print("kt_assets: ", path)  # i18n: aus
