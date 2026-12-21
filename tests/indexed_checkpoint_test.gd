extends SceneTree
# File-only regression fixture; no match engine, world generation or calendar.
const Stream = preload("res://scripts/career_checkpoint_stream.gd")
const Codec = preload("res://scripts/career_save_codec.gd")
const Cold = preload("res://scripts/cold_match_archive.gd")
const Index = preload("res://scripts/career_checkpoint_index.gd")
const Save = preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	call_deferred("_run")

func _card(day: int) -> Dictionary:
	return {"day":day,"map":"MIRAGE","our_score":16,"enemy_score":14,"scoreboard":[{"id":"probe","name":"Игрок","kills":18}]}

func _run() -> void:
	var path := ProjectSettings.globalize_path("user://qa_indexed_checkpoint_%d.json"%Time.get_ticks_usec())
	var archive := {"serial":3,"maps":{}}
	var career := {"player_name":"Probe","elo":650,"day":1,"profile_match_archive":archive}
	archive[Cold.FIELD]={
		"version":1,
		"index":{"1":"p1","2":"p2"},
		"pages":{
			"p1":{"records":{"1":{"card":_card(1),"identity":{"private":"not public"}}}},
			"p2":{"records":{"2":{"card":_card(2)}}}
		}
	}
	var first := Stream.new().write_checkpoint(path,career)
	assert(not first.is_empty() and Codec.read_text(path)==JSON.stringify(career,"",true,true))
	assert(Codec.verify_digest(path,first["digest"]) and Index.publish(path,career,first))
	assert(Index.read_card(path,"2")==_card(2))
	assert(Index.read_card(path,"1")==_card(1) and not Index.read_card(path,"1").has("identity"))
	assert(Index.read_card(path,"missing").is_empty())
	# A packed page is shareable only if it is an immutable scalar dictionary.
	var prepared := Cold.prepare_for_write(career)
	var packed_career: Dictionary=prepared["career"]
	var packed_path := path+".packed"
	var packed_first := Stream.new().write_checkpoint(packed_path,packed_career)
	assert(Codec.verify_digest(packed_path,packed_first["digest"]))
	var packed_second := Stream.new().write_checkpoint(packed_path+".next",packed_career,packed_path,packed_first,{},true)
	assert(bool(packed_second.get("unchanged",false)) and int(packed_second.get("reused_pages",0))==2)
	assert(not FileAccess.file_exists(packed_path+".next"))
	DirAccess.remove_absolute(packed_path)
	var same := Stream.new().write_checkpoint(path+".next",career,path,first,{},true)
	assert(bool(same.get("unchanged",false)) and not FileAccess.file_exists(path+".next"))
	# Inserting a lexicographically intermediate page shifts offsets but not
	# the bytes of other pages. The new checkpoint remains standalone.
	var state: Dictionary=archive[Cold.FIELD]
	state["pages"]["p10"]={"records":{"3":{"card":_card(3)}}}
	state["index"]["3"]="p10"
	var changed := Stream.new().write_checkpoint(path+".next",career,path,first,{},true)
	assert(not changed.is_empty() and not bool(changed.get("unchanged",false)))
	assert(int(changed.get("reused_frames",0))>0)
	assert(Codec.read_text(path+".next")==JSON.stringify(career,"",true,true))
	assert(Codec.verify_digest(path+".next",changed["digest"]))
	assert(Index.publish(path+".next",career,changed))
	assert(Index.read_card(path+".next","2")==_card(2) and Index.read_card(path+".next","3")==_card(3))
	# A stale index must fail its source binding instead of returning a card.
	assert(DirAccess.copy_absolute(path+Index.SUFFIX,path+".next"+Index.SUFFIX)==OK)
	assert(Index.read_card(path+".next","2").is_empty())
	var manager := Save.new()
	root.add_child(manager)
	# Exercise the real manager on a large-enough career to select NRZ2.
	var roster: Array=[]
	for i in range(128): roster.append({"id":"npc_%d"%i})
	career["faceit_players"]=roster
	assert(manager._write_disk(path,career))
	career["day"]=2
	assert(manager._write_disk(path,career))
	var primary_hash := FileAccess.get_sha256(path)
	assert(not FileAccess.file_exists(path+".bak"))
	var primary_mtime := FileAccess.get_modified_time(path)
	assert(manager._write_disk(path,career))
	assert(FileAccess.get_sha256(path)==primary_hash and not FileAccess.file_exists(path+".bak"))
	assert(FileAccess.get_modified_time(path)==primary_mtime and not FileAccess.file_exists(path+".tmp"))
	assert(manager.read_archived_match_from_disk("2",path)==_card(2))
	DirAccess.remove_absolute(path+Index.SUFFIX)
	assert(manager.read_archived_match_from_disk("2",path)==_card(2),"Missing index must fall back to portable checkpoint")
	manager.free()
	for suffix in ["",".next",".bak",".tmp",".bak.tmp",".pre_compression.bak",Index.SUFFIX,Index.SUFFIX+".tmp",".next"+Index.SUFFIX]:
		DirAccess.remove_absolute(path+suffix)
	print("PASS: direct page reads, shifted-frame reuse, no-op checkpoint, stale/missing index fallback")
	quit()
