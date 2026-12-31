extends SceneTree

# Static storage fixture. No calendar ticks or simulated matches.
const Save=preload("res://scripts/save_manager.gd")
const Identities=preload("res://scripts/save_manager/match_identity_snapshot.gd")

func _initialize() -> void:
	_run.call_deferred()

func _fixture() -> Dictionary:
	var people: Array=[]
	for i in 128: people.append({"id":"npc_%04d"%i})
	var boards: Dictionary={}
	for i in 2400:
		var board: Dictionary={}
		for j in 10:
			var id: String=people[(i+j)%people.size()].id
			board[id]={"account_uid":"faceit_primary_"+id,"operator_id":id,"owner_id":id,
				"slot":"primary","nick":"Игрок «%d»\n🎮"%j}
		boards[str(i)]=board
	return {"player_name":"Проверка","elo":850.0,"day":12.0,"combat_history_recovery_v1":1.0,
		"faceit_players":people,"identity_knowledge_v1":{},"profile_match_archive":{"maps":{},
		"identity_by_match":boards,"cold_match_archive_v1":{"version":1.0,"pages":{},"index":{}}}}

func _save(manager: Save,c: Dictionary) -> void:
	paused=true
	assert(await manager.queue_settled_save(c))
	assert(await manager.flush_queued_saves())
	paused=false

func _run() -> void:
	var dir:=ProjectSettings.globalize_path("user://identity_blocks_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	assert(DirAccess.make_dir_recursive_absolute(dir)==OK)
	var manager:=Save.new()
	root.add_child(manager)
	manager.slot_directory=dir
	var path:=manager.slot_path(1)
	var original:=_fixture()
	var receipt:=Save.StreamCheckpoint.new().write_checkpoint(path,original)
	assert(not receipt.is_empty() and Save.Codec.verify_digest(path,receipt.digest))
	var hash:=FileAccess.get_sha256(path)
	var direct:=manager._prepare_owned_restore(path,1,{},true)
	assert(manager._verified_primary_digests.get(path)==hash and direct.parsed==original)
	assert(await manager.open_slot_for_load(1))
	var c: Dictionary=manager._prepare_career_restore().parsed
	var matches: Dictionary=c.profile_match_archive.identity_by_match
	assert(c==original and matches["0"].is_read_only() and not matches.is_read_only())
	if not OS.has_feature("web") and OS.get_processor_count()>=4:
		assert(manager._identity_blocks!=null)
		assert(not manager._identity_blocks.unchanged(matches).is_empty())
		var renamed:=matches.duplicate()
		renamed["other"]=renamed["0"]
		renamed.erase("0")
		assert(manager._identity_blocks.unchanged(renamed).is_empty())
	await _save(manager,c)
	assert(Save.Codec.read_dictionary(path)==original and FileAccess.get_sha256(path)==hash)
	print("PASS unchanged match identities, direct restore and menu handover")

	# Changing a single ID while retaining the same board count must
	# invalidate the old blocks, even when the new row is sealed again.
	var replacement: Dictionary=matches["0"].duplicate(true)
	replacement.npc_0000.nick="Другой ник"
	replacement.npc_0000.owner_id="new_owner"
	matches["0"]=replacement
	Identities.compact_owned(c)
	if manager._identity_blocks!=null:
		assert(manager._identity_blocks.unchanged(matches).is_empty())
	await _save(manager,c)
	assert(FileAccess.get_sha256(path)!=hash and Save.Codec.read_dictionary(path)==c)
	assert(manager._identity_blocks==null)
	manager.leave_slot()
	assert(manager._identity_blocks==null)
	print("PASS replaced sealed board, changed owner and slot cleanup")

	# A failed primary cannot supply a cache or checksum for the backup.
	assert(DirAccess.copy_absolute(path,path+".bak")==OK)
	var damaged:=FileAccess.open(path,FileAccess.READ_WRITE)
	damaged.seek(12)
	damaged.store_8(120)
	damaged.close()
	var recovered:=manager._prepare_owned_restore(path,1,{},true)
	assert(recovered.source==path+".bak" and recovered.parsed==c)
	assert(manager._identity_blocks==null)
	assert(manager._verified_primary_digests.get(path)!=FileAccess.get_sha256(path))
	print("PASS corrupted primary rejected and intact recovery data retained")

	assert(not Save.StreamCheckpoint.new().write_checkpoint(path,original).is_empty())
	var restored: Dictionary=manager._prepare_owned_restore(path,1,{},true).parsed
	restored.profile_match_archive.identity_by_match.erase("1")
	var snapshot:=manager._autosave_snapshot(restored)
	assert(manager._identity_blocks==null)
	assert(snapshot.profile_match_archive.identity_by_match==restored.profile_match_archive.identity_by_match)
	original.profile_match_archive.erase("cold_match_archive_v1")
	assert(not Save.StreamCheckpoint.new().write_checkpoint(path,original).is_empty())
	assert(manager._prepare_owned_restore(path,1,{},true).parsed==original)
	assert(manager._identity_blocks==null)
	print("PASS pruned directory and archive without cold pages release cached blocks")
	manager.free()
	for file in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)
	quit()
