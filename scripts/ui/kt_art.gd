extends RefCounted
## Gezeichnete Bilder des Stils „Kartentisch“ (DESIGN.md): Linien-Symbole in einer Strichstärke, gestochene Münzen
## für Rohstoffe und Waren, Wappenschilde der Völker, Siegel, Trenner und Kopfornament. Alles ist eigenes SVG
## (Quelle: Designkonzept 2, kit.js) und wird zur Laufzeit in der gebrauchten Größe gerastert und
## zwischengespeichert – keine Bilddateien, keine erzeugten Bilder.
## Größen in Pixeln bei 720 Zeilen; gerastert wird mit OVERSAMPLE, damit es bei 1080 und 1440 Zeilen scharf bleibt.

const OVERSAMPLE := 2.0
const TUSCHE := "#2a1f14"  # i18n: aus

## Linien-Symbole (viewBox 48 × 48, Strich 3, runde Enden); Farbe über currentColor.
const ICONS := {
	"strasse": '<path d="M9 43C13 31 27 30 27 20C27 13 21 10 23 5"/><path d="M23 43C27 33 41 32 41 20C41 11 34 10 36 5"/><path d="M17 39l1-3M24 30l2-2M33 24l1-3M33 14l-1-3" stroke-width="1.8"/>',  # i18n: aus
	"siedlung": '<path d="M6 25L24 9l18 16"/><path d="M11 21v20h26V21"/><path d="M21 41V30h6v11"/><path d="M31 13V8h4v9"/>',  # i18n: aus
	"stadt": '<path d="M7 42V14h4v4h3v-4h4v10h12V14h4v4h3v-4h4v28Z"/><path d="M20 42v-8a4 4 0 0 1 8 0v8"/><path d="M12 26v4M36 26v4"/>',  # i18n: aus
	"kaufen": '<rect x="11" y="6" width="22" height="31" rx="3" transform="rotate(-8 22 21)"/><circle cx="34" cy="34" r="8.5" fill="var(--ikgrund,#30261a)"/><circle cx="34" cy="34" r="4.5" stroke-width="1.8"/>',  # i18n: aus
	"handel": '<path d="M8 17h29M30 10l7 7l-7 7"/><path d="M40 31H11M18 24l-7 7l7 7"/>',  # i18n: aus
	"spielen": '<rect x="8" y="14" width="21" height="29" rx="3"/><path d="M38 30V8M31 15l7-7l7 7"/><path d="M14 22h9M14 28h9" stroke-width="1.8"/>',  # i18n: aus
	"zurueck": '<path d="M14 20h16a9 9 0 0 1 0 18H20"/><path d="M21 12l-8 8l8 8"/>',  # i18n: aus
	"sanduhr": '<path d="M13 6h22M13 42h22"/><path d="M16 6c0 12 16 24 16 36M32 6c0 12-16 24-16 36"/><path d="M20 38h8" stroke-width="1.8"/>',  # i18n: aus
	"schloss": '<rect x="11" y="22" width="26" height="19" rx="3"/><path d="M17 22v-6a7 7 0 0 1 14 0v6"/><path d="M24 29v5"/>',  # i18n: aus
	"stern": '<path d="M24 5l5.6 12.3l13.4 1.6l-9.9 9.2l2.6 13.3L24 34.8l-11.7 6.6l2.6-13.3L5 18.9l13.4-1.6Z" fill="currentColor" stroke-width="1.6"/>',  # i18n: aus
	"karten": '<rect x="8" y="12" width="20" height="28" rx="3" transform="rotate(-10 18 26)"/><rect x="20" y="9" width="20" height="28" rx="3" transform="rotate(8 30 23)" fill="var(--ikgrund,#30261a)"/>',  # i18n: aus
	"waechter": '<path d="M10 8h28v16c0 10-7 15-14 18c-7-3-14-8-14-18Z"/><path d="M24 14v20M17 22h14"/>',  # i18n: aus
	"haken": '<path d="M9 25l10 10L40 12" stroke-width="4"/>',  # i18n: aus
	"kreuzx": '<path d="M12 12l24 24M36 12L12 36" stroke-width="4"/>',  # i18n: aus
	"plus": '<path d="M24 10v28M10 24h28" stroke-width="4"/>',  # i18n: aus
	"minus": '<path d="M10 24h28" stroke-width="4"/>',  # i18n: aus
	"pfeil": '<path d="M8 24h30M28 13l11 11l-11 11" stroke-width="3.4"/>',  # i18n: aus
	"links": '<path d="M32 8L14 24l18 16Z" fill="currentColor"/>',  # i18n: aus
	"rechts": '<path d="M16 8l18 16L16 40Z" fill="currentColor"/>',  # i18n: aus
	"info": '<circle cx="24" cy="24" r="18"/><path d="M24 22v13" stroke-width="3.6"/><circle cx="24" cy="14" r="1.6" fill="currentColor"/>',  # i18n: aus
	"wuerfel": '<rect x="8" y="8" width="32" height="32" rx="6"/><circle cx="17" cy="17" r="2" fill="currentColor"/><circle cx="31" cy="31" r="2" fill="currentColor"/><circle cx="24" cy="24" r="2" fill="currentColor"/>',  # i18n: aus
	"kreuz": '<path d="M18 5h12v13h13v12H30v13H18V30H5V18h13Z" fill="#4a3f2c" stroke="#c4b494" stroke-width="2"/>',  # i18n: aus
	"kreuzlr": '<path d="M18 5h12v13h13v12H30v13H18V30H5V18h13Z" fill="#4a3f2c" stroke="#c4b494" stroke-width="2"/><path d="M5 18h13v12H5ZM30 18h13v12H30Z" fill="#ecd08f" stroke="none"/>',  # i18n: aus
	"kreuzou": '<path d="M18 5h12v13h13v12H30v13H18V30H5V18h13Z" fill="#4a3f2c" stroke="#c4b494" stroke-width="2"/><path d="M18 5h12v13H18ZM18 30h12v13H18Z" fill="#ecd08f" stroke="none"/>',  # i18n: aus
	"psx": '<path d="M12 12l24 24M36 12L12 36" stroke="#a6c0c4" stroke-width="4"/>',  # i18n: aus
	"pso": '<circle cx="24" cy="24" r="14" stroke="#e79078" stroke-width="4"/>',  # i18n: aus
	"psq": '<rect x="10" y="10" width="28" height="28" stroke="#d9a9cf" stroke-width="4"/>',  # i18n: aus
	"pst": '<path d="M24 8l17 30H7Z" stroke="#a9c97a" stroke-width="4"/>',  # i18n: aus
}

## Rohstoffe und Waren: Töne der Münze (hell, dunkel) und das Bild in Tusche (viewBox 48 × 48).
const COINS := {
	"wood": {"a": "#bfcc98", "b": "#93a66e", "z": '<path d="M33 12H12a5 12 0 0 0 0 24H33"/><ellipse cx="33" cy="24" rx="8" ry="12"/><ellipse cx="33" cy="24" rx="3.6" ry="5.6" stroke-width="1.5"/><path d="M14 19h10M12 29h12" stroke-width="1.5"/><path d="M21 12l-3-6"/>'},  # i18n: aus
	"brick": {"a": "#c47f60", "b": "#99502f", "z": '<rect x="6" y="28" width="17" height="11" rx="1"/><rect x="25" y="28" width="17" height="11" rx="1"/><rect x="15.5" y="15" width="17" height="11" rx="1"/><path d="M10 33h7M29 33h7M19.5 20h7" stroke-width="1.5"/>'},  # i18n: aus
	"wool": {"a": "#f4eeda", "b": "#d6ccb0", "z": '<circle cx="23" cy="24" r="15.5"/><path d="M10.500 17c9 1 19 8 23 19M8 25c8 0 16 6 19 13.500M16 10.500c9 1.500 18 9 21 19" stroke-width="1.6"/><path d="M29 10c-8 4-16 14-17 24M36 17c-7 2-15 11-17 21" stroke-width="1.6"/><path d="M35 35c4 1 7 4 8 8" stroke-width="2"/>'},  # i18n: aus
	"grain": {"a": "#ecc96a", "b": "#c99c38", "z": '<path d="M24 45V15"/><path d="M24 15c-3-4-2-9 0-12c2 3 3 8 0 12Z"/><path d="M24 24c-6-1-8-6-7-10c4 1 7 5 7 10ZM24 24c6-1 8-6 7-10c-4 1-7 5-7 10ZM24 33c-6-1-8-6-7-10c4 1 7 5 7 10ZM24 33c6-1 8-6 7-10c-4 1-7 5-7 10ZM24 41c-5-1-7-5-6-8c3 1 6 4 6 8ZM24 41c5-1 7-5 6-8c-3 1-6 4-6 8Z" stroke-width="2"/>'},  # i18n: aus
	"ore": {"a": "#b3c0c6", "b": "#84959d", "z": '<path d="M6 37l4-15l9-10l12-2l9 8l3 15l-7 7H12Z"/><path d="M19 12l3 10H10M22 22l18-4M22 22l3 21" stroke-width="1.5"/><path d="M13 30l3.5-3.5l3.5 3.5l-3.5 3.5ZM28 27l3.5-4.5l3.5 4.5l-3.5 4.5ZM24 13.5l2.2-2.2l2.2 2.2l-2.2 2.2Z" fill="currentColor"/>'},  # i18n: aus
	"planks": {"a": "#cdb07c", "b": "#a8854f", "z": '<rect x="5" y="10" width="34" height="8" rx="1"/><rect x="9" y="20" width="34" height="8" rx="1"/><rect x="5" y="30" width="34" height="8" rx="1"/><path d="M11 14h14M17 24h16M11 34h12" stroke-width="1.4"/><circle cx="34.5" cy="14" r=".9" fill="currentColor"/><circle cx="13.5" cy="24" r=".9" fill="currentColor"/><circle cx="34.5" cy="34" r=".9" fill="currentColor"/>'},  # i18n: aus
	"tiles": {"a": "#d58a66", "b": "#ad5c3e", "z": '<path d="M6 9h36"/><path d="M6 9v6a6 6 0 0 0 12 0V9M18 15a6 6 0 0 0 12 0V9M30 15a6 6 0 0 0 12 0V9"/><path d="M12 21v4a6 6 0 0 0 12 0v-4M24 25a6 6 0 0 0 12 0v-4"/><path d="M6 27v6a6 6 0 0 0 12 0v-2M18 33a6 6 0 0 0 12 0v-2M30 33a6 6 0 0 0 12 0v-6"/>'},  # i18n: aus
	"cloth": {"a": "#bccdd0", "b": "#8fa6ab", "z": '<path d="M7 13c9-5 17 4 34-2v22c-17 6-25-3-34 2Z"/><path d="M17 11.500v21M29 14.500v21" stroke-width="1.5"/><path d="M11 38v4M17 37v4M23 38.500v4M29 40v4M35 39.500v4" stroke-width="1.6"/>'},  # i18n: aus
	"bread": {"a": "#e6bb78", "b": "#c08f48", "z": '<path d="M5 29c0-11 8-17 19-17s19 6 19 17c0 6-4 8-8 8H13c-4 0-8-2-8-8Z"/><path d="M15 17l4 10M23 15.500l4 10M31 17l4 9" stroke-width="1.8"/>'},  # i18n: aus
	"block": {"a": "#cfcabb", "b": "#a39d8b", "z": '<path d="M24 7l17 8l-17 9L7 15Z"/><path d="M7 15v17l17 9V24M41 15v17l-17 9"/><path d="M12 22v6M30 30l6-3" stroke-width="1.5"/>'},  # i18n: aus
}
## Waren sind eckig mit eingezogenen Ecken, Rohstoffe rund (zweites Merkmal neben dem Bild).
const GOODS := ["planks", "tiles", "cloth", "bread", "block"]  # i18n: aus

## Wappenschild: Umriss (viewBox 100 × 123), Heroldsbild je Volkszeichen, Wappenbild je Volk.
const SHIELD := "M6,6H94V58C94,92 70,110 50,117C30,110 6,92 6,58Z"  # i18n: aus
const HERALD := {
	"circle": '<circle cx="50" cy="52" r="29"/>',  # i18n: aus
	"triangle": '<path d="M50,17L85,79H15Z"/>',  # i18n: aus
	"diamond": '<path d="M50,13L84,54L50,97L16,54Z"/>',  # i18n: aus
	"square": '<rect x="23" y="24" width="54" height="54" rx="2"/>',  # i18n: aus
}
const CHARGE := {
	"handelsliga": '<path d="M50 34v32M41 68h18M33 40h34"/><circle cx="50" cy="32.500" r="2.200" fill="#2a1f14"/><path d="M33 40l-5 13M33 40l5 13M26.500 53h13a6.500 5 0 0 1-13 0ZM67 40l-5 13M67 40l5 13M60.500 53h13a6.500 5 0 0 1-13 0Z" stroke-width="2"/>',  # i18n: aus
	"bergvolk": '<path d="M39 72l20-27M53 41c6 0 11 4 13 10"/><path d="M61 72L44 49"/><path d="M38 49l7-7l5 5l-7 7Z" fill="#2a1f14"/><path d="M50 27l-5 8M50 27l5 8" stroke-width="2"/>',  # i18n: aus
	"waldlaeufer": '<path d="M50 28L39 45h6L35 61h12v13h6V61h12L55 45h6Z"/>',  # i18n: aus
	"seefahrerbund": '<circle cx="50" cy="35" r="4"/><path d="M50 39v32M40 46h20"/><path d="M32 58c2 9 10 13 18 13c8 0 16-4 18-13"/><path d="M32 58l-3 6M32 58l6 3M68 58l3 6M68 58l-6 3" stroke-width="2"/>',  # i18n: aus
}
const PEOPLE := {
	"handelsliga": {"color": "#E07A2E", "shape": "circle"},  # i18n: aus
	"bergvolk": {"color": "#76132F", "shape": "triangle"},  # i18n: aus
	"waldlaeufer": {"color": "#6C2A92", "shape": "diamond"},  # i18n: aus
	"seefahrerbund": {"color": "#6AA3E0", "shape": "square"},  # i18n: aus
}
## Auf dunklem Grund aufgehellte Volksfarbe für Linien und Namen (Kontrast mindestens 4,5 : 1).
const PEOPLE_LIGHT := {"handelsliga": "#eb9450", "bergvolk": "#dc7f93", "waldlaeufer": "#bd95dc", "seefahrerbund": "#8dbbe8"}  # i18n: aus

const _HEAD_SIDE := '<path d="M143 22h24c12 0 17-11 29-11c10 0 14 8 9 13.500c-4 4-10 1-8-3.500"/><path d="M167 22c10 0 14 9 24 9c6 0 9-3 7.500-6.500"/><path d="M214 22h34"/><circle cx="253" cy="22" r="2.200" fill="currentColor" stroke="none"/><path d="M148 22c4-7 11-7 15 0c-4 7-11 7-15 0Z" stroke-width="1.4"/>'  # i18n: aus

static var _cache := {}


## Rastert svg (Breite und Höhe in Pixeln bei 720 Zeilen im svg-Kopf) und merkt sich das Bild unter key.
static func _raster(key: String, svg: String) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	if _cache.size() > 400:
		_cache.clear()
	var img := Image.new()
	var err := img.load_svg_from_string(svg, OVERSAMPLE)
	if err != OK or img.is_empty():
		push_error("kt_art: SVG nicht lesbar (%s)" % key)  # i18n: aus
		img = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _hex(c: Color) -> String:
	return "#" + c.to_html(false)  # i18n: aus


static func _head(view: String, w: float, h: float, extra := "") -> String:  # i18n: aus
	return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="%s" width="%.2f" height="%.2f" %s>' % [view, w, h, extra]  # i18n: aus


## Linien-Symbol name (ICONS) in px × px. color: Strich; ground: Fläche hinter überlappenden Teilen (Tafelton).
static func icon(name: String, px: float, color: Color = Color("#c9a45c"), ground: Color = Color("#30261a")) -> Texture2D:  # i18n: aus
	var key := "ik|%s|%.1f|%s|%s" % [name, px, color.to_html(), ground.to_html(false)]  # i18n: aus
	if _cache.has(key):
		return _cache[key]
	var inner: String = str(ICONS.get(name, ICONS["info"])).replace("currentColor", _hex(color)).replace("var(--ikgrund,#30261a)", _hex(ground))  # i18n: aus
	var svg := _head("0 0 48 48", px, px, 'fill="none" stroke="%s" stroke-opacity="%.3f" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"' % [_hex(color), color.a]) + inner + "</svg>"  # i18n: aus
	return _raster(key, svg)


## Eingezogene Ecken als SVG-Pfad (wie KtBox.path): Größe w × h, Radius r, Einzug o.
static func _notched(w: float, h: float, r: float, o: float) -> String:
	var x0 := o
	var y0 := o
	var x1 := w - o
	var y1 := h - o
	var a := "A%s,%s 0 0 0 " % [r, r]  # i18n: aus
	return "M%s,%sH%s%s%s,%sV%s%s%s,%sH%s%s%s,%sV%s%s%s,%sZ" % [x0 + r, y0, x1 - r, a, x1, y0 + r, y1 - r, a, x1 - r, y1,  # i18n: aus
		x0 + r, a, x0, y1 - r, y0 + r, a, x0 + r, y0]


## Gestochene Münze für Rohstoff oder Ware key (COINS) in px × px. Rohstoffe rund, Waren eckig mit eingezogenen
## Ecken. Unter 38 Pixel ohne Schraffur und Innenring, Strich kräftiger.
static func coin(key: String, px: float) -> Texture2D:
	var ck := "mz|%s|%.1f" % [key, px]  # i18n: aus
	if _cache.has(ck):
		return _cache[ck]
	return _raster(ck, coin_svg(key, px, px * 1.5 <= 56.0))


## SVG-Text der Münze (auch für die Dateien in assets/icons, tools/kt_assets.gd). small: ohne Schraffur und Innenring.
static func coin_svg(key: String, px: float, small: bool) -> String:
	var r: Dictionary = COINS.get(key, COINS["wood"])  # i18n: aus
	var good := GOODS.has(key)
	var rim := _notched(64, 64, 9, 2) if good else ""  # i18n: aus
	var outline := ('<path d="%s"' % rim) if good else '<circle cx="32" cy="32" r="30"'  # i18n: aus
	var svg := _head("0 0 64 64", px, px)  # i18n: aus
	svg += '<defs><radialGradient id="g" cx="38%%" cy="30%%" r="80%%"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>' % [r.a, r.b]  # i18n: aus
	svg += '<clipPath id="c">%s</clipPath></defs>' % (('<path d="%s"/>' % rim) if good else '<circle cx="32" cy="32" r="29"/>')  # i18n: aus
	svg += '%s fill="url(#g)" stroke="%s" stroke-width="%s"/>' % [outline, TUSCHE, "3" if small else "2.2"]  # i18n: aus
	if not small:
		svg += '<g clip-path="url(#c)" stroke="%s" stroke-width="1" opacity=".22">' % TUSCHE  # i18n: aus
		for i in 7:
			svg += '<path d="M%d,64L64,%d"/>' % [30 + i * 6, 30 + i * 6]  # i18n: aus
		svg += "</g>"  # i18n: aus
		var inner := ('<path d="%s"' % _notched(64, 64, 9, 6.5)) if good else '<circle cx="32" cy="32" r="25.5"'  # i18n: aus
		svg += '%s fill="none" stroke="%s" stroke-width="1" opacity=".6"/>' % [inner, TUSCHE]  # i18n: aus
	var t := 9.0 if small else 10.5
	svg += '<g transform="translate(%s,%s) scale(%s)" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % [  # i18n: aus
		t, t, 0.958 if small else 0.896, TUSCHE, "3.1" if small else "2.3", str(r.z).replace("currentColor", TUSCHE)]  # i18n: aus
	return svg


## Farbe zu Weiß (t > 0) oder Schwarz (t < 0) mischen.
static func _shift(c: Color, t: float) -> Color:
	return c.lerp(Color.WHITE if t > 0.0 else Color.BLACK, absf(t))


## Wappenschild des Volks people_id, px breit und 1,2 × px hoch: Feld in Volksfarbe (color überschreibt sie), heller
## Papierrand, Schraffur, helles Heroldsbild in Form des Volkszeichens, darin das Wappenbild in Tusche.
## Unter 30 Pixel ohne Wappenbild und Schraffur. shape überschreibt das Volkszeichen.
static func shield(people_id: String, px: float, color = null, shape := "") -> Texture2D:  # i18n: aus
	var p: Dictionary = PEOPLE.get(people_id, {"color": "#8f7340", "shape": "circle"})  # i18n: aus
	var col: Color = color if color is Color else Color(str(p.color))
	var form: String = shape if shape != "" else str(p.shape)  # i18n: aus
	var ck := "schild|%s|%.1f|%s|%s" % [people_id, px, col.to_html(false), form]  # i18n: aus
	if _cache.has(ck):
		return _cache[ck]
	return _raster(ck, shield_svg(people_id, px, col, form, px * 1.5 < 44.0))


## SVG-Text des Wappenschilds (auch für die Dateien in assets/ui, tools/kt_assets.gd).
static func shield_svg(people_id: String, px: float, col: Color, form: String, small: bool) -> String:
	var svg := _head("0 0 100 123", px, roundf(px * 1.2))  # i18n: aus
	svg += '<defs><clipPath id="c"><path d="%s"/></clipPath><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>' % [  # i18n: aus
		SHIELD, _hex(_shift(col, 0.14)), _hex(_shift(col, -0.2))]
	svg += '<path d="%s" fill="url(#g)" stroke="#f1e6c8" stroke-width="%s" stroke-linejoin="round"/>' % [SHIELD, "9" if small else "5"]  # i18n: aus
	svg += '<path d="%s" fill="none" stroke="#1b150e" stroke-width="%s"/>' % [SHIELD, "3.5" if small else "2"]  # i18n: aus
	if not small:
		svg += '<g clip-path="url(#c)" stroke="#1b150e" stroke-width="1.1" opacity=".3">'  # i18n: aus
		for i in 12:
			svg += '<path d="M%d,123L110,%d"/>' % [52 + i * 6, 65 + i * 6]  # i18n: aus
		svg += '</g><path d="M12,12H88V57C88,87 67,103 50,110C33,103 12,87 12,57Z" fill="none" stroke="#f1e6c8" stroke-width="1.1" opacity=".55"/>'  # i18n: aus
	svg += '<g fill="#f1e6c8" stroke="#1b150e" stroke-width="%s" stroke-linejoin="round">%s</g>' % ["4" if small else "2.2", HERALD.get(form, HERALD["circle"])]  # i18n: aus
	if not small and CHARGE.has(people_id):
		svg += '<g fill="none" stroke="%s" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">%s</g>' % [TUSCHE, CHARGE[people_id]]  # i18n: aus
	svg += "</svg>"  # i18n: aus
	return svg


## Siegel für Siegpunkte (ohne Zahl): dunkle Scheibe mit Goldring, Punktkranz und Stern oben.
static func seal(px: float) -> Texture2D:
	var svg := _head("0 0 48 48", px, px)  # i18n: aus
	svg += '<circle cx="24" cy="24" r="22" fill="#1a140d" stroke="#ecd08f" stroke-width="2.4"/>'  # i18n: aus
	if px >= 24.0:
		svg += '<circle cx="24" cy="24" r="17.5" fill="none" stroke="#8f7340" stroke-width="1.2" stroke-dasharray="1.5 3.2"/>'  # i18n: aus
	svg += '<path d="M24 1.5l2 4.3l4.7.6l-3.5 3.2l.9 4.7L24 12l-4.1 2.3l.9-4.7l-3.5-3.2l4.7-.6Z" fill="#ecd08f" stroke="#1a140d" stroke-width="1.2"/></svg>'  # i18n: aus
	return _raster("siegel|%.1f" % px, svg)  # i18n: aus


## Trenner: Linie mit Raute in der Mitte, width breit, 13 hoch.
static func divider(width: float, color: Color = Color("#c9a45c")) -> Texture2D:  # i18n: aus
	var b := roundf(width * 1.5)
	var m := b * 0.5
	var c := _hex(color)
	var svg := _head("0 0 %d 20" % int(b), width, 13.33, 'fill="none" stroke="%s" stroke-width="1.5" stroke-linecap="round"' % c)  # i18n: aus
	svg += '<path d="M4 10H%sM%s 10H%s"/><path d="M4 6.5H%sM%s 6.5H%s" opacity=".5" stroke-width="1"/>' % [m - 26, m + 26, b - 4, m - 40, m + 40, b - 4]  # i18n: aus
	svg += '<path d="M%s 2l8 8l-8 8l-8-8Z"/><path d="M%s 6.5l3.5 3.5l-3.5 3.5l-3.5-3.5Z" fill="%s" stroke="none"/>' % [m, m, c]  # i18n: aus
	svg += '<circle cx="%s" cy="10" r="1.8" fill="%s" stroke="none"/><circle cx="%s" cy="10" r="1.8" fill="%s" stroke="none"/></svg>' % [m - 19, c, m + 19, c]  # i18n: aus
	return _raster("trenner|%.1f|%s" % [width, color.to_html()], svg)  # i18n: aus


## Kopfornament mit zwei Schnörkeln über Titeln: width breit, Höhe width × 44 / 260.
static func head_ornament(width: float, color: Color = Color("#c9a45c")) -> Texture2D:  # i18n: aus
	var c := _hex(color)
	var side := _HEAD_SIDE.replace("currentColor", c)  # i18n: aus
	var svg := _head("0 0 260 44", width, roundf(width * 44.0 / 260.0), 'fill="none" stroke="%s" stroke-width="1.8" stroke-linecap="round"' % c)  # i18n: aus
	svg += '<path d="M130 8l9 14l-9 14l-9-14Z"/><path d="M130 15l4.5 7l-4.5 7l-4.5-7Z" fill="%s" stroke="none"/>%s<g transform="translate(260,0) scale(-1,1)">%s</g></svg>' % [c, side, side]  # i18n: aus
	return _raster("kopf|%.1f|%s" % [width, color.to_html()], svg)  # i18n: aus


## Windrose (Hauptmenü, Erfolgskarte, Wasser): px × px in einer Farbe.
static func compass(px: float, color: Color = Color("#2a1f14")) -> Texture2D:  # i18n: aus
	var c := _hex(color)
	var s := ""  # i18n: aus
	for i in 32:
		var a := i * PI / 16.0
		var l := 6.0 if i % 4 else 12.0
		s += '<path d="M%.2f,%.2fL%.2f,%.2f" stroke-width="1"/>' % [100 + sin(a) * 78, 100 - cos(a) * 78, 100 + sin(a) * (78 - l), 100 - cos(a) * (78 - l)]  # i18n: aus
	for i in 8:
		var a := (PI / 4.0 + i * PI / 2.0) if i < 4 else (i * PI / 2.0)
		var l := 46.0 if i < 4 else 74.0
		var b := 8.0 if i < 4 else 10.0
		var x := sin(a)
		var y := -cos(a)
		var qx := cos(a)
		var qy := sin(a)
		s += '<path d="M%.2f,%.2fL%.2f,%.2fL%.2f,%.2fZ"/>' % [100 + x * l, 100 + y * l, 100 + qx * b, 100 + qy * b, 100 - qx * b, 100 - qy * b]  # i18n: aus
		s += '<path d="M%.2f,%.2fL%.2f,%.2fL100,100Z" fill="%s"/>' % [100 + x * l, 100 + y * l, 100 + qx * b, 100 + qy * b, c]  # i18n: aus
	var svg := _head("0 0 200 200", px, px, 'fill="none" stroke="%s" stroke-width="1.4" stroke-linejoin="round"' % c)  # i18n: aus
	svg += '<circle cx="100" cy="100" r="84"/><circle cx="100" cy="100" r="78"/><circle cx="100" cy="100" r="50" stroke-width="1"/>%s</svg>' % s  # i18n: aus
	return _raster("kompass|%.1f|%s" % [px, color.to_html()], svg)  # i18n: aus


## Bild in rect zeichnen (Aufruf aus _draw); modulate z. B. für „0 ist ausgegraut“ (Deckkraft 0,45).
static func draw(ci: CanvasItem, tex: Texture2D, rect: Rect2, modulate := Color.WHITE) -> void:
	ci.draw_texture_rect(tex, rect, false, modulate)


## Bild als Control in fester Größe (px bei 720 Zeilen).
static func rect(tex: Texture2D, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.custom_minimum_size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
