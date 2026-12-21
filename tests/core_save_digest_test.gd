extends SceneTree
const Save = preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var save := Save.new()
	var path := "user://core_digest_%d.json"%Time.get_ticks_usec()
	save.save_path = path
	var c := {"player_name":"Probe","elo":650,"revision":1}
	assert(save.save_career(c))
	c["revision"] = 2
	assert(save.queue_autosave(c))
	c["revision"] = 3
	assert(save._finish_autosave(true))
	assert(int(save._read(path)["revision"])==2 and not FileAccess.file_exists(path+".bak"))
	# A changed but valid primary must not be mistaken for the cached revision.
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"player_name":"External","elo":999,"revision":99}))
	f.close()
	assert(save.save_career(c))
	assert(int(save._read(path)["revision"])==3 and not FileAccess.file_exists(path+".bak"))
	# The previous digest is no longer sufficient after external corruption.
	f = FileAccess.open(path,FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	c["revision"] = 4
	assert(save.save_career(c))
	assert(int(save._read(path)["revision"])==4)
	assert(not FileAccess.file_exists(path+".bak"))
	var absolute := ProjectSettings.globalize_path(path)
	for name in DirAccess.get_files_at(absolute.get_base_dir()):
		if name.begins_with(absolute.get_file()): DirAccess.remove_absolute(absolute.get_base_dir().path_join(name))
	save.free()
	print("PASS: isolated autosave, external valid replacement, corrupted primary, single checkpoint")
	quit()
