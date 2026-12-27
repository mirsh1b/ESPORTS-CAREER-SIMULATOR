extends Node
# Start the existing Windows account check while Godot loads the main
# scene, fonts and dashboard. Only the authenticated launcher binds actions.
const Remember=preload("res://remembered_account.gd")
const Supervisor=preload("res://windows_game_process.gd")
const STAGE_PATH := "res://ui/launcher_home/stage.png"

# Keep each request until a view is ready to accept the texture. A failed
# account restore can destroy that view while the decoder is still running.
var _pending := {}
var _retiring := false
var expected:=""
var _restore: Thread
var _standby: Thread

func _init() -> void:
	if Engine.is_editor_hint() or OS.has_environment("NR_LAUNCHER_TEST") or DisplayServer.get_name()=="headless": return
	var args:=OS.get_cmdline_user_args()
	if "--preview" in args or "--apply-launcher-update" in args or "--confirm-launcher-update" in args: return
	# Decode the home artwork in parallel with loading the scene and fonts.
	_request_art(STAGE_PATH)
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

func _request_art(path: String) -> void:
	if not _pending.has(path) and not ResourceLoader.has_cached(path):
		if ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			_pending[path]=[]

func bind_art(image: TextureRect, path: String) -> void:
	_request_art(path)
	if not _pending.has(path):
		image.texture=load(path) as Texture2D
		return
	_pending[path].append(image.set_texture)
	set_process(true)

func _process(_delta: float) -> void:
	if _retiring and not _standby.is_alive(): _discard_standby()
	var waiting:=false
	for path in _pending.keys():
		var receivers: Array=_pending[path]
		if receivers.is_empty(): continue
		if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			waiting=true
			continue
		_pending.erase(path)
		var texture:=ResourceLoader.load_threaded_get(path) as Texture2D
		for receive: Callable in receivers:
			if receive.is_valid(): receive.call(texture)
	set_process(_retiring or waiting)

func _ready() -> void:
	set_process(false)
	if _standby!=null: get_tree().create_timer(15.0).timeout.connect(retire)

func finish() -> String:
	if _restore==null: return ""
	while _restore.is_alive(): await get_tree().process_frame
	var account: String=_restore.wait_to_finish()
	_restore=null
	expected=""
	return account

func claim() -> Dictionary:
	if _retiring or _standby==null or _standby.is_alive(): return {}
	var process: Dictionary=_standby.wait_to_finish()
	_standby=null
	return process

func retire() -> void:
	if _standby==null: return
	if _standby.is_alive():
		_retiring=true
		set_process(true)
	else:
		_discard_standby()

func _discard_standby() -> void:
	Supervisor.discard(_standby.wait_to_finish())
	_standby=null
	_retiring=false

func _exit_tree() -> void:
	for path in _pending: ResourceLoader.load_threaded_get(path)
	_pending.clear()
	if _standby!=null: _discard_standby()
	if _restore!=null: _restore.wait_to_finish()
