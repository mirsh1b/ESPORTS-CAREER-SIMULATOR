extends SceneTree

# File-only fixture. Sample dates are input data, not simulated calendar days.
const Attributes = preload("res://scripts/player_attributes.gd")
const Writer = preload("res://scripts/career_checkpoint_stream.gd")
const Codec = preload("res://scripts/career_save_codec.gd")
const Manager = preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	_run.call_deferred()

func _fixture(samples: int) -> Dictionary:
	var career := {"player_name":"Проверка","elo":1000,"faceit_players":[],"identity_knowledge_v1":{}}
	for i in 128:
		var id := "npc_%04d"%i
		var person := {"id":id,"skill":45.0+i*0.1}
		var data := Attributes.ensure(person,id)
		var skills: Array = Attributes.MECHANICS+Attributes.MENTAL
		for j in samples:
			var skill: String = skills[(i+j)%skills.size()]
			data.attributes[skill]+=0.00314159265*(1+(i+j)%4)
			if j%4==0: data.maps.MIRAGE+=0.0123456789
			data.age_day=j+1
			data.training_units+=0.25
			Attributes.record_history(person,j+1)
		career.faceit_players.append(person)
		career.identity_knowledge_v1[id]={}
	return career

func _run() -> void:
	var manager := Manager.new()
	root.add_child(manager)
	var path := ProjectSettings.globalize_path("user://history_%d.json"%Time.get_ticks_usec())
	for samples in [35,525]:
		var career := _fixture(samples)
		var started := Time.get_ticks_usec()
		var memory := OS.get_static_memory_usage()
		var copy := manager._career_snapshot(career)
		var captured := Time.get_ticks_usec()
		var added := OS.get_static_memory_usage()-memory
		var report := Writer.new().write_checkpoint(path,copy)
		var written := Time.get_ticks_usec()
		assert(not report.is_empty() and Codec.verify_digest(path,report.digest))
		var file := FileAccess.open(path,FileAccess.READ)
		var size := file.get_length()
		file.close()
		copy.clear()
		var reading := Time.get_ticks_usec()
		var decoded: Dictionary = manager._prepare_primary_load(path).data
		var loaded := Time.get_ticks_usec()
		assert(decoded.faceit_players.size()==128)
		assert(decoded.faceit_players[0].development.history_v1[0].is_read_only())
		for i in 128:
			assert(decoded.faceit_players[i]==JSON.parse_string(JSON.stringify(career.faceit_players[i],"",true,true)))
		assert(Codec.read_dictionary(path,true).player_name==career.player_name)
		print("HISTORY_STORAGE ",JSON.stringify({"phase":OS.get_environment("HISTORY_PHASE"),"samples_per_npc":samples,"snapshot_us":captured-started,"snapshot_bytes":added,"write_us":written-captured,"load_us":loaded-reading,"file_bytes":size,"raw_bytes":report.raw_bytes}))
		# Reject a late integrity failure after the reader submitted earlier batches.
		var broken:=FileAccess.open(path,FileAccess.READ_WRITE)
		broken.seek(12)
		broken.store_8(33)
		broken.close()
		assert(manager._prepare_primary_load(path).is_empty())
		assert(DirAccess.remove_absolute(path)==OK)
	manager.free()
	print("PASS HISTORY_STORAGE")
	quit()
