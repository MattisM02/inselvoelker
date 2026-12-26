extends Node3D
## Aufbau-Inhalt, Wetter: Himmel und Licht für jede Tageszeit.
## Bringt Umgebung (Himmel als Farbverlauf, Dunst, Farbkorrektur wie docs/stil.md), Sonne, Mond, Fülllicht
## und Blitzlicht mit. Ersetzt bi_stimmung.gd, wenn die Zeit laufen soll: nur eines von beiden einhängen.
##
## Himmelsrichtungen: Osten +X, Süden +Z, Westen -X. Die Sonne zieht von Osten über Süden nach Westen.
##
##     var himmel = Himmel.new()
##     add_child(himmel)
##     himmel.setze_zeit(21.0)          # 0..24, sofort
##     himmel.nacht()                   # 0 Tag … 1 Nacht

const Farben = preload("res://scripts/aufbau/inhalt/wetter/we_farben.gd")
const SHADER := preload("res://scripts/aufbau/inhalt/wetter/we_himmel.gdshader")

## Stunde, zu der das Licht der Stilrichtlinie entspricht (später Nachmittag im Sommer).
const STIL_STUNDE := 17.6
const DUNST := 0.0006
## Nachthelligkeit (Mattis 26.12.2026: auf dem iPad zu dunkel). Richtwerte zum Nachjustieren; die Nacht bleibt kühl blau
## und dunkler als der Tag, Fenster und Fackeln leuchten weiter. Vorher: Mond 0.62, Fülllicht 0.14, Umgebung 0.62.
const NACHT_MOND := 0.8
const NACHT_FUELL_MIN := 0.22
const NACHT_UMGEBUNG_MIN := 0.8

var zeit := STIL_STUNDE
## 0 Frühling, 1 Sommer, 2 Herbst, 3 Winter (Zwischenwerte gleiten).
var jahreszeit := 1.0
## 0 klar … 1 dicht bedeckt: dämpft die Sonne und graut den Himmel.
var bedeckung := 0.0
## 0 klare Sicht … 1 dichter Nebel.
var nebel := 0.0
## 0..1, Helligkeit eines Blitzes in diesem Augenblick.
var blitz := 0.0

var umgebung: WorldEnvironment
var sonne: DirectionalLight3D
var mond: DirectionalLight3D
var fuell: DirectionalLight3D
var blitzlicht: DirectionalLight3D
var material: ShaderMaterial

var _schatten_moeglich := true
var _nacht := 0.0
var _hoehe := 30.0
var _sonne_dir := Vector3(0, 0.5, 0.86)
var _mond_dir := Vector3(0, -0.5, -0.86)
var _horizont := Color("#f2e0c6")
var _oben := Color("#8db3cf")
var _umgebung_farbe := Color("#f6e4cc")


func _init() -> void:
	var env := Environment.new()
	material = ShaderMaterial.new()
	material.shader = SHADER
	var himmel := Sky.new()
	himmel.sky_material = material
	himmel.radiance_size = Sky.RADIANCE_SIZE_32
	himmel.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = himmel
	# Umgebungslicht als Farbe aus dem Verlauf: Es folgt der Uhr sofort und kostet keine Himmelsberechnung.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.97
	env.tonemap_white = 5.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.82
	env.adjustment_contrast = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_density = DUNST
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.04
	umgebung = WorldEnvironment.new()
	umgebung.name = &"Umgebung"
	umgebung.environment = env
	add_child(umgebung)

	sonne = _licht(&"Sonne", true)
	sonne.shadow_blur = 2.5
	sonne.light_angular_distance = 2.0
	mond = _licht(&"Mond", true)
	mond.shadow_blur = 3.0
	mond.light_angular_distance = 3.0
	mond.light_color = Farben.MOND
	fuell = _licht(&"Fuelllicht", false)
	fuell.rotation_degrees = Vector3(-40.0, 140.0, 0.0)
	blitzlicht = _licht(&"Blitzlicht", false)
	blitzlicht.light_color = Farben.BLITZ
	blitzlicht.rotation_degrees = Vector3(-55.0, 20.0, 0.0)
	blitzlicht.light_energy = 0.0
	blitzlicht.visible = false
	aktualisiere()


func _ready() -> void:
	# Der Kompatibilitäts-Renderer (Web) zeichnet keine weichen Sonnenschatten in dieser Güte.
	_schatten_moeglich = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	aktualisiere()


func _licht(n: StringName, schatten: bool) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.name = n
	l.shadow_enabled = schatten
	l.directional_shadow_max_distance = 130.0
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(l)
	return l


# --- Ansteuern ----------------------------------------------------------------------------------

func setze_zeit(stunde: float) -> void:
	zeit = fposmod(stunde, 24.0)
	aktualisiere()


func setze_jahreszeit(j: float) -> void:
	jahreszeit = fposmod(j, 4.0)
	aktualisiere()


func setze_bedeckung(b: float) -> void:
	bedeckung = clampf(b, 0.0, 1.0)
	aktualisiere()


func setze_nebel(n: float) -> void:
	nebel = clampf(n, 0.0, 1.0)
	aktualisiere()


## Blitz in diesem Augenblick (0 = aus). richtung: Grad um die Hochachse, aus der das Licht kommt.
func setze_blitz(staerke: float, richtung := 20.0) -> void:
	blitz = clampf(staerke, 0.0, 1.0)
	blitzlicht.rotation_degrees = Vector3(-55.0, richtung, 0.0)
	blitzlicht.light_energy = blitz * 1.9
	blitzlicht.visible = blitz > 0.001
	material.set_shader_parameter("blitz", blitz)


# --- Abfragen -----------------------------------------------------------------------------------

## 0 heller Tag … 1 tiefe Nacht; gleitet durch die Dämmerung. Für Fenster, Fackeln und Schlafenszeit.
func nacht() -> float:
	return _nacht


## Höhe der Sonne über dem Horizont in Grad (nachts negativ).
func sonnenhoehe() -> float:
	return _hoehe


## Richtung vom Boden zur Sonne (Länge 1).
func sonnenrichtung() -> Vector3:
	return _sonne_dir


func mondrichtung() -> Vector3:
	return _mond_dir


func aufgang() -> float:
	return Farben.saison(jahreszeit)["aufgang"]


func untergang() -> float:
	return Farben.saison(jahreszeit)["untergang"]


## Farbe des Himmels am Horizont und im Zenit (schon mit Bedeckung): für Wolken, Dunst und Regen.
func horizontfarbe() -> Color:
	return _horizont


func zenitfarbe() -> Color:
	return _oben


func umgebungsfarbe() -> Color:
	return _umgebung_farbe


## Helligkeit des Tageslichts 0..1 (Sonne, Bedeckung): Wolken und Regen dunkeln damit ab.
func tageslicht() -> float:
	return clampf(sonne.light_energy / 1.75, 0.0, 1.0)


# --- Rechnen ------------------------------------------------------------------------------------

static func _richtung(azimut_grad: float, hoehe_grad: float) -> Vector3:
	var az := deg_to_rad(azimut_grad)
	var h := deg_to_rad(hoehe_grad)
	# Azimut 0 = Süden (+Z), positiv nach Westen (-X).
	return Vector3(-sin(az) * cos(h), sin(h), cos(az) * cos(h)).normalized()


static func _ausrichten(l: DirectionalLight3D, zum_licht: Vector3) -> void:
	var oben := Vector3.UP if absf(zum_licht.y) < 0.98 else Vector3.RIGHT
	l.basis = Basis.looking_at(-zum_licht, oben)


## Rechnet alles aus zeit, jahreszeit, bedeckung und nebel neu und stellt Lichter und Himmel.
func aktualisiere() -> void:
	var s: Dictionary = Farben.saison(jahreszeit)
	var auf: float = s["aufgang"]
	var unter: float = s["untergang"]
	var taglang := unter - auf
	var nachtlang := 24.0 - taglang
	var norm: float
	var azimut: float
	var mond_hoehe := -30.0
	var mond_azimut := 0.0
	if zeit >= auf and zeit <= unter:
		var f := (zeit - auf) / taglang
		_hoehe = float(s["sonnenhoehe"]) * sin(PI * f)
		azimut = lerpf(-100.0, 100.0, f)
		norm = 6.0 + 14.0 * f
	else:
		var fn := fposmod(zeit - unter, 24.0) / nachtlang
		_hoehe = -40.0 * sin(PI * fn)
		azimut = 100.0 if fn < 0.5 else -100.0
		norm = fposmod(20.0 + 10.0 * fn, 24.0)
		mond_hoehe = 46.0 * sin(PI * fn)
		mond_azimut = lerpf(-80.0, 80.0, fn)
	_sonne_dir = _richtung(azimut, _hoehe)
	_mond_dir = _richtung(mond_azimut, mond_hoehe)
	_nacht = 1.0 - smoothstep(-7.0, 5.0, _hoehe)
	var tag := 1.0 - _nacht

	var f_tag: Dictionary = Farben.tag(norm)
	# Bedeckt: Himmel graut ein, die Sonne verliert Kraft, die Schatten werden blass.
	var grau := 0.22 + 0.78 * tag
	var b_oben := Farben.BEDECKT_OBEN * grau
	var b_horizont := Farben.BEDECKT_HORIZONT * grau
	_oben = (f_tag["oben"] as Color).lerp(b_oben, bedeckung * 0.9)
	_horizont = (f_tag["horizont"] as Color).lerp(b_horizont, bedeckung * 0.9)
	var boden := Farben.BODEN_NACHT.lerp(Farben.BODEN_TAG, tag).lerp(_horizont, 0.25)
	_umgebung_farbe = (f_tag["umgebung"] as Color).lerp(Color(_horizont.r, _horizont.g, _horizont.b), bedeckung * 0.6)

	material.set_shader_parameter("oben", _oben)
	material.set_shader_parameter("horizont", _horizont)
	material.set_shader_parameter("boden", boden)
	material.set_shader_parameter("sonne_richtung", _sonne_dir)
	material.set_shader_parameter("sonne_farbe", f_tag["sonne"])
	material.set_shader_parameter("sonne_sichtbar", clampf(1.0 - bedeckung * 1.15, 0.0, 1.0) * (1.0 - nebel * 0.8))
	material.set_shader_parameter("mond_richtung", _mond_dir)
	material.set_shader_parameter("mond_farbe", Farben.MOND_SCHEIBE)
	var klar := clampf(1.0 - bedeckung * 1.2, 0.0, 1.0) * (1.0 - nebel)
	material.set_shader_parameter("mond_sichtbar", smoothstep(0.15, 0.6, _nacht) * klar)
	material.set_shader_parameter("sterne", smoothstep(0.45, 1.0, _nacht) * klar)

	# Sonne: nie flacher als 7°, sonst werden die Schatten endlos; die Stärke blendet sie aus.
	_ausrichten(sonne, _richtung(azimut, maxf(_hoehe, 7.0)))
	sonne.light_color = f_tag["sonne"]
	sonne.light_energy = float(f_tag["sonne_staerke"]) * (1.0 - bedeckung * 0.68)
	sonne.shadow_opacity = lerpf(0.85, 0.15, bedeckung)
	sonne.visible = sonne.light_energy > 0.01
	_ausrichten(mond, _richtung(mond_azimut, maxf(mond_hoehe, 14.0)))
	mond.light_energy = NACHT_MOND * smoothstep(0.0, 12.0, mond_hoehe) * _nacht * (1.0 - bedeckung * 0.6)
	mond.shadow_opacity = 0.7
	mond.visible = mond.light_energy > 0.01
	# Nur ein Licht wirft Schatten: tags die Sonne, nachts der Mond.
	sonne.shadow_enabled = _schatten_moeglich and sonne.visible
	mond.shadow_enabled = _schatten_moeglich and mond.visible and not sonne.visible
	fuell.light_color = Color("#bccbdb").lerp(Color("#7f8fc0"), _nacht)
	fuell.light_energy = lerpf(0.25, NACHT_FUELL_MIN, _nacht)

	var env := umgebung.environment
	env.ambient_light_color = _umgebung_farbe
	env.ambient_light_energy = lerpf(float(f_tag["umgebung_staerke"]), maxf(float(f_tag["umgebung_staerke"]), NACHT_UMGEBUNG_MIN), _nacht) * (1.0 + bedeckung * 0.1)
	env.fog_light_color = _horizont.lerp(Color("#efdcc4"), 0.35 * tag * (1.0 - bedeckung))
	env.fog_density = DUNST + nebel * nebel * 0.013 + bedeckung * 0.0005
	env.fog_sky_affect = clampf(nebel * 0.95, 0.0, 1.0)
	env.fog_aerial_perspective = lerpf(0.04, 0.55, nebel)
