extends RefCounted
## Gezeichnete Kleinteile der Oberfläche (Münzen, Medaillons, Zeichen) einmal in eine Textur rechnen:
## jedes Polygon und jeder Kreis kostet sonst in jedem Bild einen eigenen Draw Call.
## Nutzung in _draw():  var t := Baked.texture(self, "schlüssel", größe, func(ci): ci.draw_…)
##                      if t != null: draw_texture_rect(t, …)  else: direkt zeichnen
## Beim ersten Mal kommt null (direkt zeichnen); ist das Bild fertig, wird das Element neu gezeichnet.
## Ohne Grafik (headless, Tests) bleibt es immer beim direkten Zeichnen.

const PAD := 2.0  # durchsichtiger Rand, damit geglättete Kanten nicht abgeschnitten werden
const SUPERSAMPLE := 2.0
const MAX_ENTRIES := 256

## Schlüssel -> Texture2D (fertig) oder Array von WeakRefs (wartende Elemente).
static var _cache := {}


## Bild von size (UI-Einheiten, zuzüglich PAD ringsum) oder null, solange es noch nicht fertig ist.
static func texture(ci: CanvasItem, key: String, size: Vector2, draw: Callable) -> Texture2D:
	if DisplayServer.get_name() == "headless" or not ci.is_inside_tree():
		return null
	# In Schritten von 0,25: sonst entstünde beim Ziehen am Fenster für jede Größe ein neues Bild.
	var s := clampf(ceilf(ci.get_viewport().get_final_transform().get_scale().x * 4.0) / 4.0, 1.0, 4.0) * SUPERSAMPLE
	var full := "%s|%.2f" % [key, s]
	var have = _cache.get(full)
	if have is Texture2D:
		return have
	if have is Array:
		have.append(weakref(ci))
		return null
	if _cache.size() >= MAX_ENTRIES:
		for k in _cache.keys():
			if _cache[k] is Texture2D:
				_cache.erase(k)
	_cache[full] = [weakref(ci)]
	_queue.append([full, size, s, draw])
	if not _pumping:
		_pumping = true
		_pump.call_deferred()
	return null


## Höchstens so viele Bilder je Bild anfangen: Öffnet eine Tafel mit vielen neuen Kleinteilen, verteilt sich das
## Backen (je Bild eine eigene Zeichenfläche) auf die nächsten Bilder, statt eins um bis zu 6 ms zu verlängern.
const PER_FRAME := 3
static var _queue: Array = []
static var _pumping := false


static func _pump() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	while not _queue.is_empty():
		for i in mini(PER_FRAME, _queue.size()):
			var job: Array = _queue.pop_front()
			_bake(job[0], job[1], job[2], job[3])
		if not _queue.is_empty():
			await tree.process_frame
	_pumping = false


## Zeichnet ein Bild aus texture() an die Stelle rect (ohne PAD gerechnet).
static func blit(ci: CanvasItem, tex: Texture2D, rect: Rect2, mod := Color.WHITE) -> void:
	ci.draw_texture_rect(tex, rect.grow(PAD), false, mod)


static func _bake(full: String, size: Vector2, s: float, draw: Callable) -> void:
	# Auftraggeber schon freigegeben: nichts backen (sonst ein leeres Bild im Speicher); wer noch wartet,
	# zeichnet neu und fragt selbst wieder an.
	if not draw.is_valid():
		var waiting = _cache.get(full)
		_cache.erase(full)
		if waiting is Array:
			for w in waiting:
				var ci = w.get_ref()
				if ci != null:
					ci.queue_redraw()
		return
	var tree := Engine.get_main_loop() as SceneTree
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size = Vector2i(((size + Vector2(PAD, PAD) * 2.0) * s).ceil())
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := Control.new()
	painter.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	painter.size = size
	painter.scale = Vector2(s, s)
	painter.position = Vector2(PAD, PAD) * s
	# Ist der Auftraggeber schon weg (Lambda ohne Objekt), nichts zeichnen statt SCRIPT ERROR.
	painter.draw.connect(func(): if draw.is_valid(): draw.call(painter))
	vp.add_child(painter)
	tree.root.add_child(vp)
	await RenderingServer.frame_post_draw
	# Ohne Warten auf die Grafikkarte zurücklesen (get_image() hielt das Bild 3–6 ms an); geht das nicht,
	# wie bisher direkt.
	# Über call(): Im Web-Export (WebGL) gibt es RenderingDevice nicht, das Skript ließe sich dort sonst nicht laden.
	var rd: Object = RenderingServer.call("get_rendering_device") if RenderingServer.has_method("get_rendering_device") else null
	var rid: RID = RenderingServer.call("texture_get_rd_texture", vp.get_texture().get_rid()) if rd != null else RID()
	if rid.is_valid():
		var fmt: Object = rd.call("texture_get_format", rid)
		if int(fmt.get("format")) in [ClassDB.class_get_integer_constant("RenderingDevice", "DATA_FORMAT_R8G8B8A8_UNORM"), ClassDB.class_get_integer_constant("RenderingDevice", "DATA_FORMAT_R8G8B8A8_SRGB")]:
			var w := int(fmt.get("width"))
			var h := int(fmt.get("height"))
			var err: int = rd.call("texture_get_data_async", rid, 0, func(data: PackedByteArray):
				vp.queue_free()
				if data.size() != w * h * 4:
					_cache.erase(full)
					return
				_got(full, Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)))
			if err == OK:
				return
	var img := vp.get_texture().get_image()
	vp.queue_free()
	_got(full, img)


static func _got(full: String, img: Image) -> void:
	if img == null or img.is_empty():
		_cache.erase(full)
		return
	img.convert(Image.FORMAT_RGBA8)
	# Farben sind mit der Deckkraft verrechnet; zurückrechnen im Hintergrund (Pixelschleife). Jede Aufgabe wird
	# abgeholt (WorkerThreadPool verlangt das, sonst bleibt sie offen, auch beim Beenden): in _finish bzw. wait_all.
	var id := WorkerThreadPool.add_task(func():
		_unpremultiply(img)
		_finish.call_deferred(full, img))
	_tasks[full] = id


## Offene Hintergrund-Aufgaben (Schlüssel -> Aufgaben-ID).
static var _tasks := {}


## Beim Beenden (static_caches.gd): auf alle offenen Aufgaben warten, dann die Bilder loslassen.
static func wait_all() -> void:
	for full in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[full])
	_tasks.clear()
	_queue.clear()
	_cache.clear()


static func _unpremultiply(img: Image) -> void:
	var b := img.get_data()
	for i in range(0, b.size(), 4):
		var a := b[i + 3]
		if a > 0 and a < 255:
			b[i] = mini(255, b[i] * 255 / a)
			b[i + 1] = mini(255, b[i + 1] * 255 / a)
			b[i + 2] = mini(255, b[i + 2] * 255 / a)
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, b)


static func _finish(full: String, img: Image) -> void:
	# Die Aufgabe hat _finish als Letztes angestoßen: Warten dauert höchstens einen Augenblick.
	if _tasks.has(full):
		WorkerThreadPool.wait_for_task_completion(_tasks[full])
		_tasks.erase(full)
	var waiting = _cache.get(full)
	_cache[full] = ImageTexture.create_from_image(img)
	if waiting is Array:
		for w in waiting:
			var ci = w.get_ref()
			if ci != null:
				ci.queue_redraw()
