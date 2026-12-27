extends "res://launcher.gd"
var opened: Array[String] = []
var launched: Array[String] = []
var last_resume:=false
func _release_base() -> String:
	return OS.get_environment("NR_TEST_BASE")
func _open_external(path: String) -> int:
	opened.append(path)
	return OK
func _launch_task(manifest: Dictionary, _direct: bool) -> Callable:
	# Run the real verification worker without creating a Windows supervisor.
	return super._launch_task(manifest,true)
func _start_game(prepared: Dictionary) -> int:
	last_resume=prepared.get("resume",false)
	launched.append(prepared["path"])
	return -1

var self_handoffs := 0
func _self_supported() -> bool:
	return true
func _self_number() -> int:
	return 1
func _self_target() -> String:
	return ProjectSettings.globalize_path("user://test-launcher.exe")
func _handoff_self(target: String, token: String, manifest: Dictionary) -> bool:
	assert(SelfUpdate.verified(SelfUpdate.staged(target,token),manifest))
	self_handoffs += 1
	DirAccess.remove_absolute(SelfUpdate.staged(target,token))
	self_remote = {}
	busy = false
	refresh()
	return true

func stall_limit_ms() -> int:
	return 1000 if OS.has_environment("NR_TEST_RANGES") else 25000

var simulate_tls := false
func manifest_godot(url: String) -> Array:
	if simulate_tls:
		return [HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR,0,PackedStringArray(),PackedByteArray()]
	return await super.manifest_godot(url)

# Record metadata ordering without replacing the real HTTP fixture.
var manifest_requests: Array[String] = []
func request_manifest(url: String, label_text: String) -> Array:
	manifest_requests.append(label_text)
	return await super.request_manifest(url,label_text)
