extends Node

# No game-script dependencies. The engine logger collects errors from
# the whole session, including failures outside the career scene.
class Capture extends Logger:
	var lock: Mutex = Mutex.new()
	var entries: Array[String] = []
	func _log_error(function: String,file: String,line: int,code: String,rationale: String,_notify: bool,error_type: int,_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		var message: String = rationale if not rationale.is_empty() else code
		record("%s (%s:%d, %s)" % [message,file,line,function])
	func _log_message(message: String,error: bool) -> void:
		if error and (message.contains("SCRIPT ERROR") or message.contains("Parse Error") or message.contains("Compile Error")):
			record(message.strip_edges())
	func record(message: String) -> void:
		lock.lock()
		if not entries.has(message):
			entries.append(message)
			if entries.size()>120:
				entries.pop_front()
		lock.unlock()
	func snapshot() -> Array[String]:
		lock.lock()
		var result: Array[String] = entries.duplicate()
		lock.unlock()
		return result

const REPORT_PATH := "user://logs/startup-health.txt"
var capture: Capture = Capture.new()
var last_report: String = ""
var last_launch_report: String = ""
var next_flush: float = 0.0
var stage: String = "Autoload"
var installed: bool = false

func _enter_tree() -> void:
	if "--ftl-benchmark" in OS.get_cmdline_user_args():
		set_process(false)
		return
	OS.add_logger(capture)
	installed = true
	set_process(true)

func _ready() -> void:
	if not installed: return
	if DisplayServer.get_name() != "headless":
		print("Графика игры: %s / %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://logs"))
	flush_report()

func mark(value: String) -> void:
	stage = value
	flush_report()

func details() -> String:
	var entries: Array[String] = capture.snapshot()
	var lines := PackedStringArray()
	for i in range(mini(12,entries.size())):
		lines.append(entries[i])
	return "\n".join(lines)

func flush_report() -> void:
	var entries: Array[String] = capture.snapshot()
	var lines := PackedStringArray()
	for entry in entries:
		lines.append(entry)
	var report: String = "ESPORTS CAREER SIMULATOR startup health\nEngine: "+str(Engine.get_version_info().get("string","?"))+"\nStage: "+stage+"\n"+ "\n".join(lines)+"\n"
	if report!=last_report:
		var file: FileAccess = FileAccess.open(REPORT_PATH,FileAccess.WRITE)
		if file!=null:
			file.store_string(report)
			file.close()
			last_report=report
	# Optional, per-process handshake supplied by the native launcher. No save data
	# is touched. A shared log can be missing or held by another process on Windows.
	var launch_path := OS.get_environment("NR_GAME_STARTUP_REPORT")
	if not launch_path.is_empty() and report!=last_launch_report:
		var launch_file := FileAccess.open(launch_path,FileAccess.WRITE)
		if launch_file!=null:
			launch_file.store_string("PID: "+str(OS.get_process_id())+"\n"+report)
			launch_file.flush()
			launch_file.close()
			last_launch_report=report

func _process(delta: float) -> void:
	next_flush+=delta
	if next_flush>=1.0:
		next_flush=0.0
		flush_report()

func _exit_tree() -> void:
	if installed:
		OS.remove_logger(capture)
		installed=false
