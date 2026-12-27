extends Node

# Decode the shared title texture while Godot loads the rest of the menu.
# Only the normal entry point needs it. Scripts and benchmarks stay lazy.
const STAGE := "res://assets/ui/title_arena/stage.png"
const Brand = preload("res://scripts/game_brand.gd")
var _pending := {}

func _init() -> void:
	if Engine.is_editor_hint() or DisplayServer.get_name()=="headless" or OS.has_feature("web") or OS.get_processor_count()<4: return
	var args:=OS.get_cmdline_args()
	if "--script" in args or "-s" in args or "--ftl-benchmark" in OS.get_cmdline_user_args(): return
	request()

func request() -> void:
	if OS.has_feature("web"): return
	for path: String in [Brand.FULL_PATH, STAGE, Brand.COMPACT_PATH]:
		if _pending.has(path) or ResourceLoader.has_cached(path): continue
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			_pending[path]=true

func collect(path: String) -> Texture2D:
	# Leave in-flight requests owned by the autoload if a menu closes early.
	while _pending.has(path) and ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	if _pending.erase(path):
		return ResourceLoader.load_threaded_get(path) as Texture2D
	return ResourceLoader.get_cached_ref(path) as Texture2D

func texture() -> Texture2D:
	# The live menu owns the reference. Never pin the stage during a career.
	return load(STAGE) as Texture2D

func _exit_tree() -> void:
	for path in _pending: ResourceLoader.load_threaded_get(path)
	_pending.clear()
