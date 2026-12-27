extends SceneTree
## Real writer/capture/restore without a game day. Scope: a cancelled
## capture must not replace the exact prior good checkpoint or pending save.
const Save = preload("res://scripts/save_manager.gd")
const Codec = preload("res://scripts/career_save_codec.gd")
const Stream = preload("res://scripts/career_checkpoint_stream.gd")
var checks: int=0
var failures: Array[String]=[]

class HeldFirstWriter:
	extends "res://scripts/save_manager.gd"
	var first: bool=true
	var opened:=Semaphore.new()
	var resume:=Semaphore.new()
	func _write_disk(path: String,career: Dictionary,frozen_archive: Dictionary={}) -> bool:
		# Suspend the first actual writer at its entry, before opening any
		# file. The base writer still handles all compression/replacement.
		if first:
			first=false
			opened.post()
			resume.wait()
		return super._write_disk(path,career,frozen_archive)

func _initialize() -> void: _run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok and failures.size()<16: failures.append(label)

func _state(day: int,big: bool=false) -> Dictionary:
	var c: Dictionary={"player_name":"Точная карьера 🎮","elo":640+day,"day":day,"calendar":{"minute":480},"future":{"array":[day,1.12345678901234567,"Ж"]}}
	if not big: return c
	c["faceit_players"]=[]
	c["identity_knowledge_v1"]={}
	for i: int in range(150):
		var diary: Array=[]
		for j: int in range(18):
			diary.append({"day":j+day,"action":"Матч","fatigue":float(j)/13.0,"unknown":[i,j,"ничего не теряется"]})
		c.faceit_players.append({"id":"npc_%d"%i,"condition":{"history":diary},"history":[{"day":day,"small_i":i}]})
		var event: Dictionary={"day":day,"event":"матч-%d"%i,"kind":"Итог"}
		c.identity_knowledge_v1["npc_%d"%i]={"_ranked_reply_baseline":{"known":{"last_day":day,"events":{str(event.event):event},"days":{str(day):event}}}}
	return c

func _exact(path: String, expected: Dictionary) -> bool:
	return Codec.read_dictionary(path)==JSON.parse_string(JSON.stringify(expected,"",true,true))

func _actual_snapshots(folder: String) -> void:
	var manager:=Save.new()
	root.add_child(manager)
	var main: String=folder.path_join("career_1")
	var other: String=folder.path_join("career_2")
	manager.save_path=other
	_check(manager.save_career(_state(20)),"write other slot")
	manager.save_path=main
	_check(manager.save_career(_state(11)) and manager.save_career(_state(12)),"ordinary repeated primary writes")
	var pending: Dictionary=_state(13,true)
	var ticket: Dictionary=Stream.new().write_checkpoint(main+".tmp",pending)
	var tmp_digest: String=FileAccess.get_sha256(main+".tmp")
	var regular_digest: String=FileAccess.get_sha256(main)
	_check(not FileAccess.file_exists(main+".bak"),"no rotating backup")
	var other_digest: String=FileAccess.get_sha256(other)
	_check(Codec.verify_digest(main+".tmp",str(ticket.get("digest",""))) and _exact(main+".tmp",pending),"interrupted old .tmp is a complete new checkpoint")
	var stop: Dictionary={"attempt":0,"notified":false}
	var before: Dictionary=_state(14,true)
	var maps: Array=[]
	for i in 256:
		maps.append({"id":i,"map":"NUKE","note":"Проверка матча 🎮 ".repeat(160)})
	before.world_prehistory={"match_count":maps.size(),"maps":maps}
	manager._prepare_prehistory(before)
	_check(is_same(manager._frozen_prehistory,before.world_prehistory) and maps.is_read_only(),"immutable fixture certified")
	print("CAPTURE frozen maps=",maps.size())
	var next:=func(label: String) -> void:
		if label.begins_with("Игроки и статистика"): stop.notified=true
	var cancel:=func() -> bool:
		stop.attempt+=1
		return int(stop.attempt)==1
	var accepted: bool=await manager.queue_settled_save(before,next,cancel)
	_check(manager._exit_archive_worker==null,"cancel joins archive preparation")
	_check(not accepted and stop.notified and int(stop.attempt)>=2,"cancel after actual paused capture starts but before handoff")
	_check(FileAccess.get_sha256(main)==regular_digest and not FileAccess.file_exists(main+".bak"),"cancel leaves only the unchanged primary")
	_check(FileAccess.get_sha256(main+".tmp")==tmp_digest and not manager._autosave_thread.is_started(),"cancel keeps the prior interrupted checkpoint and launches no writer")
	var did_switch: Dictionary={"actual":false}
	var switch_slot:=func(label: String) -> void:
		if not did_switch.actual and label.begins_with("Игроки и статистика"):
			did_switch.actual=true
			manager.save_path=other
	accepted=await manager.queue_settled_save(before,switch_slot)
	_check(manager._exit_archive_worker==null,"slot change joins archive preparation")
	_check(not accepted and did_switch.actual,"slot switch during capture invalidates its old ownership")
	_check(FileAccess.get_sha256(other)==other_digest and not FileAccess.file_exists(other+".tmp"),"switch cannot commit an old snapshot into another slot")
	_check(FileAccess.get_sha256(main)==regular_digest and FileAccess.get_sha256(main+".tmp")==tmp_digest,"switch keeps the exact old slot and recovery point")
	manager.save_path=main
	_check(await manager.queue_settled_save(before),"subsequent owned capture accepted through the same actual path")
	_check(await manager.flush_queued_saves(),"real writer and independent verification complete")
	_check(_exact(main,before),"final full roster, Unicode, future fields and history restored")
	_check(is_same(manager._stream_checkpoint_cache.get("frozen_archive"),before.world_prehistory),"verified archive retains source identity")
	before.elo+=1
	_check(await manager.queue_settled_save(before),"subsequent capture with a verified archive")
	_check(await manager.flush_queued_saves() and _exact(main,before),"fresh mutable rows beside unchanged prehistory")
	_check(manager._stream_checkpoint_cache.get("frozen_reused",false),"second write reuses verified frames")
	_check(not FileAccess.file_exists(main+".bak"),"successful commit leaves no previous checkpoint")
	_check(not FileAccess.file_exists(main+".tmp") and FileAccess.get_sha256(other)==other_digest,"completed write leaves no stage or cross-slot change")
	manager.free()

func _pending_writer(folder: String) -> void:
	var manager:=HeldFirstWriter.new()
	root.add_child(manager)
	var path: String=folder.path_join("career_3")
	manager.save_path=path
	var ok: bool=manager.queue_autosave(_state(31))
	var entered: bool=false
	if ok:
		var timeout: int=Time.get_ticks_msec()+2000
		while not entered and Time.get_ticks_msec()<timeout:
			entered=manager.opened.try_wait()
			if not entered: await process_frame
	_check(entered,"real earlier writer held at deterministic barrier")
	if entered:
		_check(manager.queue_social_save(_state(32)),"an ordinary newer pending checkpoint is owned")
		var pending: Dictionary=manager._pending_social_snapshot
		_check(int(pending.get("day",0))==32,"right pending save before new capture")
		var state: Dictionary={"checks":0}
		var cancel:=func() -> bool:
			state.checks+=1
			return int(state.checks)==1
		var accepted: bool=await manager.queue_settled_save(_state(33,true),Callable(),cancel)
		_check(not accepted,"cancel later detached capture while earlier writer and pending save exist")
		_check(is_same(manager._pending_social_snapshot,pending) and int(manager._pending_social_snapshot.get("day",0))==32,"original pending snapshot still owns the queue")
	manager.resume.post()
	_check(await manager.flush_queued_saves(),"both older owned parts finish after cancellation")
	_check(_exact(path,_state(32)) and not FileAccess.file_exists(path+".bak"),"only previously authorized snapshots reach disk, in order")
	manager.free()

func _run() -> void:
	var folder: String=ProjectSettings.globalize_path("user://cancelled-capture-%d"%Time.get_ticks_usec())
	_check(DirAccess.make_dir_recursive_absolute(folder)==OK,"fixture directory")
	paused=true
	await _actual_snapshots(folder)
	await _pending_writer(folder)
	paused=false
	var directory:=DirAccess.open(folder)
	if directory!=null:
		for file: String in directory.get_files(): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	for problem: String in failures: push_error(problem)
	if failures.is_empty(): print("CANCELLED CAPTURE PASS: %d real writer, slot ownership, prior .tmp bytes and pending-save order checks."%checks)
	quit(int(not failures.is_empty()))
