extends RefCounted
## Volkswappen für die Oberfläche. Seit dem Kartentisch (23.12.2026) das Wappenschild
## res://assets/ui/schild_<volk-id>.svg (gezeichnet in kt_art.gd, geschrieben von tools/kt_assets.gd), mittig auf
## einem quadratischen Bild. Gibt es für ein Volk kein Schild, gilt das frühere Bild wappen_<volk-id>.png:
## Die Bilder haben einen hellen Hintergrund ohne Transparenz. Der wird hier einmalig freigestellt:
## Füllung vom Bildrand aus über alle Pixel, die der Randfarbe ähneln (die Wappenkontur stoppt sie,
## helle Flächen innen bleiben). Ergebnis wird je Volk zwischengespeichert. Fehlt die Datei: null.

const DIR := "res://assets/ui/"
## Arbeitsgröße: klein genug für einen schnellen Durchlauf, groß genug für 160-px-Anzeige.
const SIZE := 256
## Farbabstand (0–1 je Kanal, Summe) zur Hintergrundfarbe, bis zu dem ein Pixel als Hintergrund gilt.
const TOLERANCE := 0.16

static var _cache := {}


static func path_for(people_id: String) -> String:
	return DIR + "wappen_%s.png" % people_id


## Freigestelltes Wappen als Textur oder null, wenn keine Datei vorhanden ist.
static func texture(people_id: String) -> Texture2D:
	if _cache.has(people_id):
		return _cache[people_id]
	var tex: Texture2D = null
	var path := path_for(people_id)
	var shield := DIR + "schild_%s.svg" % people_id
	if ResourceLoader.exists(shield):
		var img: Image = (load(shield) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img = centered(img, 0.0)
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	elif ResourceLoader.exists(path):
		var src = load(path)
		if src is Texture2D:
			var img: Image = src.get_image()
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(centered(cut_out(img)))
	_cache[people_id] = tex
	return tex


## Dasselbe Wappen ohne Farbe (Fähigkeit lädt noch, ability_mark.gd).
static func gray(people_id: String) -> Texture2D:
	var key := people_id + "|grau"
	if not _cache.has(key):
		var tex := texture(people_id)
		if tex != null:
			var img := tex.get_image()
			img.adjust_bcs(1.0, 1.0, 0.0)
			tex = ImageTexture.create_from_image(img)
		_cache[key] = tex
	return _cache[key]


## Freigestelltes Wappen mittig auf ein quadratisches Bild setzen: ungleich breite durchsichtige Ränder
## (Freistellung, Bildseitenverhältnis) verschieben das Wappen sonst in Karte, Medaillon und Knopf.
static func centered(img: Image, pad := 0.04) -> Image:
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return img
	var side := int(ceil(maxi(used.size.x, used.size.y) * (1.0 + 2.0 * pad)))
	var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(img, used, Vector2i((side - used.size.x) / 2, (side - used.size.y) / 2))
	return out


## Stellt den randverbundenen Hintergrund frei (Alpha 0), mit weicher Kante.
static func cut_out(src: Image) -> Image:
	var img: Image = src.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != SIZE or img.get_height() != SIZE:
		img.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	var w := img.get_width()
	var h := img.get_height()
	var bg := img.get_pixel(0, 0)
	var seen := PackedByteArray()
	seen.resize(w * h)
	var stack := PackedInt32Array()
	for x in w:
		stack.append(x)
		stack.append((h - 1) * w + x)
	for y in h:
		stack.append(y * w)
		stack.append(y * w + w - 1)
	while not stack.is_empty():
		var i: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		if seen[i] != 0:
			continue
		seen[i] = 1
		var x := i % w
		var y := i / w
		var c := img.get_pixel(x, y)
		var d := absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b)
		if d > TOLERANCE:
			continue
		seen[i] = 2
		if x > 0:
			stack.append(i - 1)
		if x < w - 1:
			stack.append(i + 1)
		if y > 0:
			stack.append(i - w)
		if y < h - 1:
			stack.append(i + w)
	for i in w * h:
		if seen[i] == 2:
			img.set_pixel(i % w, i / w, Color(0, 0, 0, 0))
	# Weiche Kante: Randpixel neben freigestellten Flächen halb durchsichtig.
	for i in w * h:
		if seen[i] == 2:
			continue
		var x := i % w
		var y := i / w
		var near := (x > 0 and seen[i - 1] == 2) or (x < w - 1 and seen[i + 1] == 2) or (y > 0 and seen[i - w] == 2) or (y < h - 1 and seen[i + w] == 2)
		if near:
			var c := img.get_pixel(x, y)
			c.a = 0.55
			img.set_pixel(x, y, c)
	return img


## Bereitet alle Wappen aus balance.json vor (farbig und grau), eins pro Frame (kein Ruckeln beim Beitritt).
static func warm_up(node: Node) -> void:
	var f := FileAccess.open("res://data/balance.json", FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("peoples")) != TYPE_DICTIONARY:
		return
	for id in data["peoples"].keys():
		if not is_instance_valid(node) or not node.is_inside_tree():
			return
		var tree := node.get_tree()
		await tree.process_frame
		if not is_instance_valid(node):
			return
		texture(str(id))
		await tree.process_frame
		if not is_instance_valid(node):
			return
		gray(str(id))  # graue Fassung für die ladende Fähigkeit (ability_mark.gd)


## Zwischenspeicher leeren (beim Beenden, sonst bleiben die Texturen als Speicherrest übrig).
static func clear_cache() -> void:
	_cache.clear()
