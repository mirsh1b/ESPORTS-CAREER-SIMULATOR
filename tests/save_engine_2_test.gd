extends SceneTree
# Stored-data fixture only: no game calendar, NPC population or match simulation.
const Stream = preload("res://scripts/career_checkpoint_stream.gd")
const Codec = preload("res://scripts/career_save_codec.gd")
const History = preload("res://scripts/npc_career_history.gd")
const Save = preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var base := ProjectSettings.globalize_path("user://qa_save_engine_2_%d"%Time.get_ticks_usec())
	var card := {"day":-2,"map":"MIRAGE","our_score":16,"enemy_score":14,"scoreboard":[{"id":"npc_probe","team":1,"rating":1.123456789012345,"elo_before":900,"elo_after":882,"kills":20,"deaths":21,"assists":5}]}
	var maps: Array=[]
	for i in range(150): maps.append(card.duplicate(true))
	var career := {"player_name":"Игрок 🚀","elo":650,"day":1,"unknown_future":{"text":"a\\b\n\"я\"","values":[null,true,42,1.123456789012345]},"world_prehistory":{"version":2,"match_count":maps.size(),"maps":maps},"faceit_players":[{"id":"npc_probe","career_chronicle":{"samples":PackedInt32Array([1,900,450])}}]}
	var manager := Save.new()
	root.add_child(manager)
	# A later invalid leaf must not freeze any already visited live branch.
	var untouched: Dictionary={"nested":[1,2]}
	var invalid: Dictionary={"match_count":2,"maps":[untouched,{"new_value":PackedInt32Array([3])}]}
	manager._prepare_prehistory({"world_prehistory":invalid})
	assert(not untouched.is_read_only() and not untouched["nested"].is_read_only())
	assert(not invalid.is_read_only() and not invalid["maps"].is_read_only())
	var snapshot: Dictionary=manager._career_snapshot(career)
	assert(is_same(snapshot["world_prehistory"],career["world_prehistory"]))
	assert(snapshot["world_prehistory"].is_read_only() and snapshot["world_prehistory"]["maps"].is_read_only())
	assert(snapshot["world_prehistory"]["maps"][0]["scoreboard"][0].is_read_only())
	var first := Stream.new().write_checkpoint(base,snapshot,"",{},snapshot["world_prehistory"])
	var expected:=JSON.stringify(snapshot,"",true,true)
	assert(first.get("digest","")==expected.sha256_text())
	assert(Codec.read_text(base)==expected and Codec.verify_digest(base,first["digest"]))
	var checked:=Codec.read_dictionary_with_file_digest(base)
	assert(checked["digest"]==FileAccess.get_sha256(base))
	assert(checked["data"]==Codec.read_dictionary(base))
	# Extra bytes are not part of a complete checkpoint, even if its raw
	# digest and all of the former frames are otherwise correct.
	var corrupt_path:=base+".trailing"
	assert(DirAccess.copy_absolute(base,corrupt_path)==OK)
	var corrupt:=FileAccess.open(corrupt_path,FileAccess.READ_WRITE)
	assert(corrupt!=null)
	corrupt.seek_end()
	corrupt.store_8(0)
	corrupt.close()
	assert(Codec.read_dictionary_with_file_digest(corrupt_path).get("data",{}).is_empty())
	assert(not Codec.verify_digest(corrupt_path,first["digest"]))
	DirAccess.remove_absolute(corrupt_path)
	assert(int(first["encoded_frames"])>0)
	career["day"]=2
	career["unknown_future"]["text"]="новые данные"
	var next: Dictionary=manager._career_snapshot(career)
	var second := Stream.new().write_checkpoint(base+".next",next,base,first,next["world_prehistory"])
	assert(bool(second.get("frozen_reused",false)) and int(second.get("reused_frames",0))>0)
	assert(Codec.read_text(base+".next")==JSON.stringify(next,"",true,true))
	assert(Codec.read_text(base)==expected,"The prior checkpoint must be untouched")
	assert(Codec.verify_digest(base+".next",second["digest"]))
	var profile := History.report(career,{"id":"npc_probe","elo":882,"skill":45.0})
	assert(profile["best"].size()>0 and profile["best"][0]["score"]=="14:16")
	assert(profile["best"][0]["map"]=="MIRAGE" and profile["samples"][0][1]==900)
	# A complete checkpoint is standalone; no frame-index/old-file dependency.
	DirAccess.remove_absolute(base)
	assert(Codec.verify_digest(base+".next",second["digest"]))
	# Exercise the production atomic writer and verify the standalone checkpoint.
	assert(manager._write_disk(base,career,career["world_prehistory"]))
	career["day"]=3
	assert(manager._write_disk(base,career,career["world_prehistory"]))
	assert(int(manager._read(base)["day"])==3 and not FileAccess.file_exists(base+".bak"))
	assert(manager._read(base)["unknown_future"]["text"]=="новые данные")
	History.clear_index()
	for suffix in ["",".next",".bak",".tmp",".bak.tmp",".pre_compression.bak"]:
		DirAccess.remove_absolute(base+suffix)
	manager.free()
	print("PASS: standalone NRZ2, exact Unicode/float JSON, immutable history reuse, indexed v2 history and atomic replacement")
	quit()
