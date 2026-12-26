extends SceneTree

const Supervisor = preload("res://windows_game_process.gd")
const Launcher = preload("res://launcher.tscn")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.has_environment("NR_LAUNCHER_TEST") or FileAccess.file_exists("user://settings.json"):
		quit(2)
		return
	OS.set_environment("NR_CUDA_MODE", "hybrid-experimental")
	var file := FileAccess.open("user://settings.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"compute_mode":"cuda", "game_renderer":"gl_compatibility"}))
	file.close()
	var app = Launcher.instantiate()
	root.add_child(app)
	await process_frame
	app.show_tab(4)
	await process_frame
	var saved = JSON.parse_string(FileAccess.get_file_as_string("user://settings.json"))
	var valid := OS.get_environment("NR_CUDA_MODE") == "off"
	valid = valid and not saved.has("compute_mode") and saved.get("game_renderer") == "gl_compatibility"
	valid = valid and not app.has_method("show_cuda_mode") and not app.launcher_home.refs.has("ComputeMode")
	valid = valid and app.find_child("SettingsComputeMode", true, false) == null
	for standalone in [true, false]:
		var request := Supervisor.command("game.exe", "game.log", standalone, false, "session")
		var cmd := Supervisor.supervisor_script()
		valid = valid and request.arguments.contains("--main-pack")==(not standalone)
		valid = valid and not request.arguments.contains("hybrid-experimental")
		valid = valid and "$env:NR_CUDA_MODE='off'" in cmd and not "hybrid-experimental" in cmd
	print("CPU ONLY: ", valid)
	quit(0 if valid else 1)
