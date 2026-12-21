extends SceneTree
## Only a verified primary permits cleanup of a slot’s old copies.
const Codec = preload("res://scripts/career_save_codec.gd")
const Save = preload("res://scripts/save_manager.gd")
const IDENTITY: String=".pre_identity_uid_v1.bak"
const COMBAT: String=".pre_combat_history_v1.bak"
const EARNED: String=".pre_earned_world_v1.bak"
var checks: int=0
var failures: Array[String]=[]

func _initialize() -> void: _run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok and failures.size()<16: failures.append(label)

func _plain(path: String, data: String) -> bool:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return false
	file.store_string(data)
	file.flush()
	var ok: bool=file.get_error()==OK
	file.close()
	return ok

func _wire(path: String, elo: String, label: String) -> String:
	var frames: Array[String]=["{","\"elo\":"+elo,",\"player_name\":"+JSON.stringify(label),"}"]
	var payloads: Array[PackedByteArray]=[]
	var sha:=HashingContext.new()
	if not Codec.start_digest(sha,false): return ""
	var count: int=0
	for frame: String in frames:
		var raw: PackedByteArray=frame.to_utf8_buffer()
		if sha.update(raw)!=OK: return ""
		payloads.append(raw)
		count+=raw.size()
	var digest: String=sha.finish().hex_encode()
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return ""
	file.store_buffer(Codec.CHUNK_MAGIC.to_ascii_buffer())
	file.store_64(count)
	file.store_buffer(digest.to_ascii_buffer())
	for raw: PackedByteArray in payloads:
		file.store_32(raw.size())
		file.store_32(0)
		file.store_buffer(raw)
	file.flush()
	var ok: bool=file.get_error()==OK
	file.close()
	return digest if ok else ""

func _run() -> void:
	var manager:=Save.new()
	root.add_child(manager)
	var folder: String=ProjectSettings.globalize_path("user://proof-qa-%d"%Time.get_ticks_usec())
	_check(DirAccess.make_dir_recursive_absolute(folder)==OK,"fixture directory")
	manager.slot_directory=folder
	manager.legacy_path=folder.path_join("isolated-legacy")
	var primary: String=manager.slot_path(1)
	var other: String=manager.slot_path(2)
	var missing:=manager.slot_path(3)
	var logical:=_wire(primary,"650","Alpha")
	var physical:=FileAccess.get_sha256(primary)
	_check(not logical.is_empty() and Codec.verify_digest(primary,logical) and physical!=logical,"control exact framed bytes")
	var receipt:=Codec.read_identity_receipt(primary)
	_check(receipt.digest==physical and receipt.data.player_name=="Alpha","receipt binds parsed identity to physical bytes")
	var fixture:='{"player_name":"Probe","elo":850,"day":7,"future_field":"keep"}'
	var backups:=Save.SlotArtifacts.MIGRATION_BACKUPS+[".bak",".bak.tmp",IDENTITY+".tmp",EARNED+".compact.tmp",".pre_roster_1300.bak",".pre_roster_latest.bak",".pre_roster_previous.bak.tmp"]
	var kept:=[".archive-index.json",".size-report.json",".browser.json",".launcher-profile.json",".tmp",".pre_roster_notes.bak",".pre_manual.bak",".corrupt.1",".recovered.2",".previous.3"]
	for suffix: String in backups+kept:
		_check(_plain(primary+suffix,fixture),"fixture "+suffix)
	_check(_plain(other,"broken") and _plain(other+".bak",fixture) and _plain(other+COMBAT,fixture),"damaged slot")
	_check(_plain(missing+".bak",fixture),"backup-only slot")
	_check(_plain(manager.legacy_path,fixture) and _plain(manager.legacy_path+IDENTITY,fixture),"legacy career")
	manager.cleanup_legacy_backups()
	_check(FileAccess.get_sha256(primary)==physical,"primary unchanged")
	for suffix: String in backups:
		_check(not FileAccess.file_exists(primary+suffix),"removed "+suffix)
	for suffix: String in kept:
		_check(FileAccess.get_file_as_string(primary+suffix)==fixture,"preserved "+suffix)
	_check(not FileAccess.file_exists(manager.legacy_path+IDENTITY) and FileAccess.get_file_as_string(manager.legacy_path)==fixture,"plain legacy cleanup")
	_check(FileAccess.file_exists(other+".bak") and FileAccess.file_exists(other+COMBAT) and FileAccess.file_exists(missing+".bak"),"sole recovery sources retained")
	_check(manager.repair_slot(2) and manager.repair_slot(3),"damaged and absent primaries recover")
	manager.cleanup_legacy_backups()
	for path: String in [other,missing]:
		_check(FileAccess.get_file_as_string(path)==fixture and Save.SlotArtifacts.backup_paths(path).is_empty(),"exact recovery without extra copies")
	# Same length and name, invalid Elo. A previous successful receipt cannot authorize deletion.
	_check(not _wire(primary,"1e9","Alpha").is_empty(),"replace valid primary")
	var size:=FileAccess.get_file_as_bytes(primary).size()
	_check(not _wire(primary,"[0]","Alpha").is_empty() and FileAccess.get_file_as_bytes(primary).size()==size,"same-size malformed file")
	_check(_plain(primary+".bak",fixture),"replacement recovery source")
	manager.cleanup_legacy_backups()
	_check(FileAccess.get_file_as_string(primary+".bak")==fixture,"bad replacement retains fallback")
	_check(manager.delete_slot(1),"explicit deletion")
	_check(not FileAccess.file_exists(primary+".bak") and FileAccess.file_exists(primary+".pre_manual.bak"),"strict deletion scope")
	manager.save_path=other
	manager.active_slot=2
	var loaded:=await manager.load_career_cooperative()
	_check(loaded.get("future_field")=="keep" and int(loaded.get("earned_world_upgrade_v1",0))==1,"full migration preserves unknown fields")
	_check(Save.SlotArtifacts.backup_paths(other).is_empty() and not FileAccess.file_exists(other+".tmp"),"no migration snapshots")
	_check(int(manager._read(other).get("combat_history_recovery_v1",0))==1,"combined migration persisted")
	_check(bool(manager.save_career_emergency(loaded).get("saved",false)) and Save.SlotArtifacts.backup_paths(other).is_empty(),"emergency checkpoint")
	var directory:=DirAccess.open(folder)
	if directory!=null:
		for file: String in directory.get_files(): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	manager.free()
	for problem: String in failures: push_error(problem)
	if failures.is_empty(): print("MIGRATION RECEIPT PASS: %d exact production checks on scope, same-size replacement, recovery and migration without backups."%checks)
	quit(int(not failures.is_empty()))
