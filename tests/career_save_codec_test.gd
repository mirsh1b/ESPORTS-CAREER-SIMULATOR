extends SceneTree
const Codec = preload("res://scripts/career_save_codec.gd")
const Save = preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var save := Save.new()
	root.add_child(save)
	var path := ProjectSettings.globalize_path("user://qa_lossless_%d.json" % Time.get_ticks_usec())
	var c := {"player_name":"Тест","elo":650,"day":1,"history": "История NPC / ".repeat(110000),"unknown_future":{"value":123,"list":[1,2,3]}}
	var original := JSON.stringify(c)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(original)
	file.close()
	assert(save._write_disk(path,c))
	assert(Codec.compressed(path))
	assert(Codec.read_text(path)==original)
	assert(Codec.verify_digest(path,original.sha256_text()))
	assert(not Codec.verify_digest(path,"wrong".sha256_text()))
	assert(save._read(path)["history"]==c["history"])
	assert(not FileAccess.file_exists(path+".pre_compression.bak"))
	assert(not FileAccess.file_exists(path+".bak"))
	c["day"]=2
	assert(save._write_disk(path,c))
	assert(int(save._read(path)["day"])==2 and Codec.compressed(path) and not FileAccess.file_exists(path+".bak"))
	assert(not FileAccess.file_exists(path+".pre_compression.bak"))
	file=FileAccess.open(path,FileAccess.READ_WRITE)
	file.seek(12)
	file.store_8(120)
	file.close()
	assert(save._read(path).is_empty())
	assert(save._read_recoverable(path).is_empty())
	assert(Codec.write_text(path+".bak",original))
	assert(int(save._read_recoverable(path)["day"])==1)
	assert(save._write_disk(path,c))
	assert(int(save._read(path)["day"])==2 and not FileAccess.file_exists(path+".bak"))
	var tiny := path+".tiny"
	assert(Codec.write_text(tiny,"{\"player_name\":\"Probe\",\"elo\":650}"))
	assert(not Codec.compressed(tiny) and not save._read(tiny).is_empty())
	file=FileAccess.open(path+".tmp",FileAccess.WRITE)
	file.store_string("NRZ1")
	file.close()
	assert(save._read(path+".tmp").is_empty())
	# The final planner checkpoint must supersede any earlier queued snapshot.
	save.save_path = path
	c["day"]=3
	assert(save.queue_social_save(c))
	c["day"]=4
	assert(save.queue_social_save(c))
	c["day"]=99
	assert(await save.flush_queued_saves())
	assert(int(save._read(path)["day"])==4)
	var dir := DirAccess.open(path.get_base_dir())
	for name in dir.get_files():
		if name.begins_with(path.get_file()): dir.remove(name)
	save.free()
	print("PASS: lossless compressed career, legacy migration, checksum, corrupt-primary recovery and small JSON")
	quit()
