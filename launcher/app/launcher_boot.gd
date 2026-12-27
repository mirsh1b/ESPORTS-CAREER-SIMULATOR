extends Node
# Start the existing Windows account check while Godot loads the main
# scene, fonts and dashboard. Only the authenticated launcher binds actions.
const Remember=preload("res://remembered_account.gd")
const Supervisor=preload("res://windows_game_process.gd")
const STAGE_PATH := "res://ui/launcher_home/stage.png"

var expected:=""
var _restore: Thread
var _standby: Thread

func _init() -> void:
	if Engine.is_editor_hint() or OS.has_environment("NR_LAUNCHER_TEST") or DisplayServer.get_name()=="headless": return
	var args:=OS.get_cmdline_user_args()
	if "--preview" in args or "--apply-launcher-update" in args or "--confirm-launcher-update" in args: return
	# Decode the home artwork in parallel with loading the scene and fonts.
	if not ResourceLoader.has_cached(STAGE_PATH):
		ResourceLoader.load_threaded_request(STAGE_PATH,"Texture2D")
	if not Remember.supported(): return
	var saved:=Remember.read_state()
	if str(saved.get("protected","")).is_empty(): return
	expected=str(saved.get("account",""))
	_restore=Thread.new()
	if _restore.start(Callable(Remember,"restore").bind(expected))!=OK:
		_restore=null
		return
	# No game paths or options are sent until the account has been verified.
	_standby=Thread.new()
	if _standby.start(Callable(Supervisor,"warm").bind(expected=="demon2"))!=OK:
		_standby=null
		return

func _ready() -> void:
	if _standby!=null: get_tree().create_timer(15.0).timeout.connect(retire)

func finish() -> String:
	if _restore==null: return ""
	while _restore.is_alive(): await get_tree().process_frame
	var account: String=_restore.wait_to_finish()
	_restore=null
	expected=""
	return account

func claim() -> Dictionary:
	if _standby==null or _standby.is_alive(): return {}
	var process: Dictionary=_standby.wait_to_finish()
	_standby=null
	return process

func retire() -> void:
	if _standby==null: return
	Supervisor.discard(_standby.wait_to_finish())
	_standby=null

func _exit_tree() -> void:
	retire()
	if _restore!=null: _restore.wait_to_finish()
