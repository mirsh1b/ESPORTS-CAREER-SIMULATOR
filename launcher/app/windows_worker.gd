extends RefCounted

const Build = preload("res://worker_build.gd")
const PAYLOAD := "res://launcher-worker.bin"

static func available() -> bool:
	return OS.get_name()=="Windows" and Build.SHA256.length()==64 and FileAccess.file_exists(PAYLOAD)

# The downloaded launcher remains a single file. Authenticate the installed
# worker against the embedded bytes on every use, including a cache hit.
static func start(mode: String) -> Dictionary:
	if not available() or mode not in ["login","launch"]: return {}
	var folder:=ProjectSettings.globalize_path("user://runtime/"+Build.SHA256)
	var path:=folder.path_join("launcher-worker.exe")
	if not FileAccess.file_exists(path):
		if DirAccess.make_dir_recursive_absolute(folder)!=OK: return {}
		var temp:=path+".%d-%d.tmp"%[OS.get_process_id(),OS.get_thread_caller_id()]
		var file:=FileAccess.open(temp,FileAccess.WRITE)
		if file==null: return {}
		file.store_buffer(FileAccess.get_file_as_bytes(PAYLOAD))
		file.close()
		if FileAccess.get_sha256(temp)!=Build.SHA256 or DirAccess.rename_absolute(temp,path)!=OK:
			DirAccess.remove_absolute(temp)
	if FileAccess.get_sha256(path)!=Build.SHA256: return {}
	return OS.execute_with_pipe(path,PackedStringArray([mode]),false)
