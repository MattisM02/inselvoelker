extends SceneTree
## Vorher/Nachher der Tastenhinweise: Windows- und Apple-Tastatur (entwuerfe/apple_tastatur/tasten_<modus>.png).
## Start mit Fenster: godot --audio-driver Dummy --screen 1 -s res://tools/apple_glyphs.gd

const ControllerType = preload("res://scripts/ui/controller_type.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")


func _initialize() -> void:
	root.size = Vector2i(380, 330)
	for modus in [["windows", false], ["apple", true]]:
		ControllerType.apple_override = modus[1]
		var bg := ColorRect.new()
		bg.color = Color("#2c2418")
		bg.size = Vector2(380, 330)
		root.add_child(bg)
		var box := VBoxContainer.new()
		box.position = Vector2(30, 20)
		bg.add_child(box)
		var t := Label.new()
		t.text = "Mac / iPad" if modus[1] else "Windows"
		t.add_theme_font_size_override("font_size", 22)
		box.add_child(t)
		for cmd in [&"accept", &"back", &"paste", &"copy", &"backspace", &"up", &"down"]:
			var row := HBoxContainer.new()
			box.add_child(row)
			row.add_child(ButtonGlyph.make("keyboard", cmd, 36.0))
			var l := Label.new()
			l.text = "  " + str(cmd)
			row.add_child(l)
		await create_timer(0.6).timeout
		await process_frame
		root.get_texture().get_image().save_png("res://entwuerfe/apple_tastatur/tasten_%s.png" % modus[0])
		bg.queue_free()
		await process_frame
	ControllerType.apple_override = null
	quit()
