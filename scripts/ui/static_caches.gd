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


static func clear() -> void:
	_LateLoad.clear()
	_Baked.wait_all()
	# Hintergrund-Ladeaufträge der Figurenmodelle (BoardView.preload_models) abholen: nicht abgeholte
	# Aufträge bleiben sonst als Speicherrest übrig.
	for f in ResourceLoader.list_directory(_BoardView.MODEL_DIR):
		var path: String = _BoardView.MODEL_DIR + f
		if f.ends_with(".glb") and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)
	# Ebenso die Kartenbilder (GameCard.warm_up), falls das Spiel endet, bevor alle abgeholt sind.
	for f in ResourceLoader.list_directory(_GameCard.CARD_DIR):
		var path: String = _GameCard.CARD_DIR + f
		if f.ends_with(".webp") and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.process_frame.is_connected(_GameCard._collect):
		tree.process_frame.disconnect(_GameCard._collect)
	_Crest._cache.clear()
	_GameCard._tex.clear()
	_Medallion._avatars.clear()
	_SymbolIcon._tex.clear()
	_UiTheme._fonts.clear()
	_UiTheme._textures.clear()
	_UiTheme._wood_cache.clear()
	_UiTheme._boxes.clear()
	_BoardView._scenes.clear()
	_BoardView._meshes.clear()
	_ControllerType._hint_re = null
