extends SceneTree
# Storage-only fixture. No NPC generation, match settlement or calendar.
const Codec=preload("res://scripts/career_save_codec.gd")
const Writer=preload("res://scripts/career_checkpoint_stream.gd")
const Index=preload("res://scripts/career_checkpoint_index.gd")
const Cold=preload("res://scripts/cold_match_archive.gd")
const Manager=preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	call_deferred("_measure")

func _measure() -> void:
	var dir:=ProjectSettings.globalize_path("user://compact_storage_"+str(Time.get_ticks_usec()))
	assert(DirAccess.make_dir_recursive_absolute(dir)==OK)
	var path:=dir.path_join("probe.json")
	var profiles: Array=[]
	var knowledge: Dictionary={}
	for i in 128:
		var observer: String="npc_%04d"%i
		profiles.append({"id":observer,"unknown":["Ёж\n🚀",null,-0.312345678912345]})
		knowledge[observer]={"legacy":1}
	var history: Array=[]
	var development: Array=[]
	var days: Dictionary={}
	var events: Dictionary={}
	for day in range(1,1202):
		var id:=str(day)
		history.append({"action":"учёба","day":day,"form":day*0.001234567891,"fatigue":0.0})
		development.append({"day":day,"maps":{"A":0.4},"attributes":{"a":1.0+floori(day/50.0)},"k":day%10})
		var sample:={"day":day,"event":id,"kind":"COOPERATIVE"}
		events[id]=sample
		days[id]=sample.duplicate()
	# Multiple encounters on one day, nonidentical rows, and legacy shapes.
	events["extra"]={"day":1201,"event":"extra","kind":"HOSTILE"}
	days["9"].erase("event")
	days["10"]["kind"]="HOSTILE"
	var memory:={"last_day":1201,"events":events,"days":days}
	knowledge["npc_0000"]["_ranked_reply_baseline"]={"a":memory,"b":[{"legacy":true}]}
	profiles[0]["condition"]={"history":history}
	var imported: Array=[]
	for i in 16: imported.append({"day":i,"custom":[i]})
	profiles[2]["condition"]={"history":imported}
	profiles[0]["development"]={"history_v1":development}
	profiles[0]["history"]=[{"a":1},{"a":2},{"a":3},{"a":4},{"b":5},{"b":6}]
	# Exercise multiple compression frames, escaped separators, Unicode,
	# one oversized row, and a complete second set of observer batches.
	profiles[1]["memo"]="ж\n,\"".repeat(145000)
	for i in range(2,100): knowledge["npc_%04d"%i]["memo"]="текст\n".repeat(1200)
	var c:={"player_name":"Проба","elo":777,"day":1201,"faceit_players":profiles,"identity_knowledge_v1":knowledge}
	var original:=JSON.stringify(c,"",true,true)
	var expected: Dictionary=JSON.parse_string(original)
	var first:=Writer.new().write_checkpoint(path,c)
	assert(not first.is_empty() and Codec.verify_digest(path,first.digest))
	assert(JSON.stringify(c,"",true,true)==original)
	var decoded:=Codec.read_dictionary_with_file_digest(path)
	assert(decoded.digest==FileAccess.get_sha256(path) and decoded.data==expected)
	assert(Codec.read_dictionary(path,true)=={"player_name":expected.player_name,"elo":expected.elo})
	assert(JSON.parse_string(Codec.read_text(path))==expected)
	var restored: Array=decoded.data.faceit_players[0].development.history_v1
	restored[1].maps.A=50
	assert(restored[0].maps.A==0.4 and restored[2].maps.A==0.4)
	# Page names sort after the enclosing root field. They must never be
	# mistaken for new top-level sections, even after many small pages.
	var indexed:=c.duplicate()
	var pages: Dictionary={}
	var ids: Dictionary={}
	for i in 12:
		var id:=str(i)
		ids[id]="z"+id
		pages[ids[id]]={"records":{id:{"card":{"day":i,"map":"Карта","rating":1.125}}}}
	indexed["profile_match_archive"]={Cold.FIELD:{"version":1,"pages":pages,"index":ids}}
	var second:=Writer.new().write_checkpoint(path+".indexed",indexed)
	assert(not second.is_empty() and Index.publish(path+".indexed",indexed,second))
	assert(Index.read_card(path+".indexed","11")=={"day":11,"map":"Карта","rating":1.125})
	assert(Codec.read_dictionary(path+".indexed")==JSON.parse_string(JSON.stringify(indexed,"",true,true)))
	var manager:=Manager.new()
	root.add_child(manager)
	# Only the private loader may seal scalar form rows. Unknown nested
	# values must remain mutable and isolated from subsequent snapshots.
	var opened: Dictionary=manager._prepare_primary_load(path)
	assert(opened.data==expected)
	var form: Array=opened.data.faceit_players[0].condition.history
	assert(not form.is_read_only() and form[0].is_read_only() and form[-1].is_read_only())
	assert(form[0].get_typed_key_builtin()==TYPE_STRING)
	assert(not decoded.data.faceit_players[0].condition.history[0].is_read_only())
	var unknown: Array=opened.data.faceit_players[2].condition.history
	assert(not unknown[0].is_read_only())
	var snapshot:=manager._career_snapshot(opened.data)
	unknown[0].custom[0]=-1
	assert(snapshot.faceit_players[2].condition.history[0].custom[0]==0)
	manager.save_path=path
	assert(manager._write_disk(path,c))
	var initial_digest:=FileAccess.get_sha256(path)
	var legacy_bytes:=FileAccess.get_file_as_bytes(path)
	paused=true
	assert(await manager.queue_settled_save(c))
	assert(await manager.flush_queued_saves())
	assert(FileAccess.get_sha256(path)==initial_digest)
	c.faceit_players[0].condition.history[-1].action="выход"
	assert(await manager.queue_settled_save(c))
	assert(await manager.flush_queued_saves())
	paused=false
	assert(Codec.read_dictionary(path)==JSON.parse_string(JSON.stringify(c,"",true,true)))
	assert(not FileAccess.file_exists(path+".bak"))
	var legacy_copy:=FileAccess.open(path+".bak",FileAccess.WRITE)
	legacy_copy.store_buffer(legacy_bytes)
	legacy_copy.close()
	assert(FileAccess.get_sha256(path+".bak")==initial_digest)
	var bytes:=FileAccess.get_file_as_bytes(path)
	assert(bytes.slice(0,4).get_string_from_ascii()==Codec.TABLE_MAGIC)
	var bad:=bytes.duplicate()
	bad[3]=50
	for broken in [bad,bytes.slice(0,bytes.size()-1)]:
		var target:=FileAccess.open(path,FileAccess.WRITE)
		target.store_buffer(broken)
		target.close()
		assert(Codec.read_dictionary(path).is_empty())
		assert(manager._read_recoverable(path)==expected)
	print("COMPACT STORAGE | days=",history.size()," events=",events.size()," raw=",first.raw_bytes," standard=",original.to_utf8_buffer().size()," legacy recovery OK")
	manager.free()
	for filename in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(filename))
	DirAccess.remove_absolute(dir)
	quit()
