extends Node

# Decode the shared title texture while Godot loads the rest of the menu.
# Only the normal entry point needs it. Scripts and benchmarks stay lazy.
const STAGE := "res://assets/ui/title_arena/stage.png"
var _pending := false

func _init() -> void:
	if Engine.is_editor_hint() or DisplayServer.get_name()=="headless" or OS.has_feature("web") or OS.get_processor_count()<4: return
	var args:=OS.get_cmdline_args()
	if "--script" in args or "-s" in args or "--ftl-benchmark" in OS.get_cmdline_user_args(): return
	if not ResourceLoader.has_cached(STAGE):
		_pending=ResourceLoader.load_threaded_request(STAGE,"Texture2D")==OK

func texture() -> Texture2D:
	# Live menu nodes share the resource through Godot's cache. The autoload
	# must not keep the texture alive once the player enters a career.
	if _pending:
		_pending=false
		var decoded:=ResourceLoader.load_threaded_get(STAGE) as Texture2D
		if decoded!=null: return decoded
	return load(STAGE) as Texture2D

func _exit_tree() -> void:
	if _pending: ResourceLoader.load_threaded_get(STAGE)
