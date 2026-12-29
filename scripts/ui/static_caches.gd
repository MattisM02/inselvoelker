extends RefCounted
## Leert die statischen Zwischenspeicher (Texturen, Schriften, Stilboxen, Modelle) vor dem Beenden.
## Godot räumt statische Variablen erst nach seiner Leck-Prüfung ab; ohne das meldet es beim
## Beenden „ObjectDB instances leaked“ und „resources still in use“.

const _Crest = preload("res://scripts/ui/crest.gd")
const _GameCard = preload("res://scripts/ui/game_card.gd")
const _Medallion = preload("res://scripts/ui/medallion.gd")
const _SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const _UiTheme = preload("res://scripts/ui/ui_theme.gd")
const _BoardView = preload("res://scripts/view/board_view.gd")
const _ControllerType = preload("res://scripts/ui/controller_type.gd")
const _LateLoad = preload("res://scripts/core/late_load.gd")
const _Baked = preload("res://scripts/ui/baked.gd")
const _KtArt = preload("res://scripts/ui/kt_art.gd")
const _ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")


static func clear() -> void:
	_LateLoad.clear()
	_Baked.wait_all()
	# Figurenmodelle und Kartenbilder lädt dieselbe Warteschlange (_LateLoad.clear holt den laufenden Auftrag ab).
	_Crest._cache.clear()
	_GameCard._tex.clear()
	_Medallion._avatars.clear()
	_SymbolIcon._tex.clear()
	_UiTheme._fonts.clear()
	_UiTheme._textures.clear()
	_UiTheme.KtBox._paths.clear()
	_UiTheme.KtBox._tex.clear()
	_UiTheme.KtBox._netze.clear()
	_KtArt._cache.clear()
	_ButtonGlyph._caps.clear()
	_UiTheme._boxes.clear()
	_BoardView._scenes.clear()
	_BoardView._meshes.clear()
	_ControllerType._hint_re = null
