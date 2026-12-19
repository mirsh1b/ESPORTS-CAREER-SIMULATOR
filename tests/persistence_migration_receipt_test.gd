extends SceneTree
## Existing migration backups only: exact bytes decide, never slot times,
## file sizes, source claims or another role's successful verification.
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

func _bytes(path: String) -> int:
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null: return -1
	var n: int=f.get_length()
	f.close()
	return n

func _run() -> void:
	var manager:=Save.new()
	root.add_child(manager)
	var folder: String=ProjectSettings.globalize_path("user://proof-qa-%d"%Time.get_ticks_usec())
	_check(DirAccess.make_dir_recursive_absolute(folder)==OK,"fixture directory")
	manager.slot_directory=folder
	manager.legacy_path=folder.path_join("isolated-legacy")
	var primary: String=manager.slot_path(1)
	var other: String=manager.slot_path(2)
	var path: String=primary+IDENTITY
	var distinct_role: String=primary+COMBAT
	var distinct_slot: String=other+IDENTITY
	var legacy: String=primary+EARNED
	var logical: String=_wire(path,"650","Alpha")
	var physical: String=FileAccess.get_sha256(path)
	_check(not logical.is_empty() and Codec.verify_digest(path,logical) and physical!=logical,"control exact framed bytes and distinct logical/physical digests")
	_check(manager._backup_before_migration(primary,IDENTITY),"first actual migration check accepts the verified framed backup")
	_check(manager._migration_backup_proofs.get(path)==physical,"receipt follows physical input, not a header or caller-provided digest")
	_check(manager._backup_before_migration(primary,IDENTITY,folder.path_join("not-used"),"c".repeat(64)),"existing backup policy is not replaced by caller claims")
	_check(FileAccess.get_sha256(path)==physical and not FileAccess.file_exists(primary),"successful reuse never rewrites backup or creates a primary")
	_check(DirAccess.copy_absolute(path,distinct_role)==OK and DirAccess.copy_absolute(path,distinct_slot)==OK,"same bytes under two different contexts")
	_check(not manager._migration_backup_proofs.has(distinct_role) and not manager._migration_backup_proofs.has(distinct_slot),"proof not copied to different slot/role")
	_check(manager._backup_before_migration(primary,COMBAT) and manager._backup_before_migration(other,IDENTITY),"each independently verified backup follows the same readability requirement")
	_check(manager._migration_backup_proofs.get(distinct_role)==physical and manager._migration_backup_proofs.get(distinct_slot)==physical,"records bound to their actual independent paths")
	var size: int=_bytes(path)
	var invalid: String=_wire(path,'\"x\"',"Alpha")
	var changed: String=FileAccess.get_sha256(path)
	_check(size==_bytes(path) and changed!=physical and Codec.verify_digest(path,invalid),"same-size replacement with valid physical encoding but invalid rating")
	_check(not manager._backup_before_migration(primary,IDENTITY),"replacement gets actual validation and is denied")
	_check(not manager._migration_backup_proofs.has(path) and FileAccess.get_sha256(path)==changed,"damage evicts proof and existing evidence is not destroyed")
	_check(manager._backup_before_migration(primary,COMBAT) and manager._backup_before_migration(other,IDENTITY),"changes in one context cannot invalidate distinct verified copies")
	var changed_valid: String=_wire(path,"850","Bravo")
	_check(size==_bytes(path) and Codec.verify_digest(path,changed_valid),"replacement can be a different valid career with the same extent")
	_check(manager._backup_before_migration(primary,IDENTITY) and manager._migration_backup_proofs.get(path)==FileAccess.get_sha256(path),"established old policy accepts a readable prior backup without reassigning it or its career")
	_check(Codec.read_dictionary(path,true)==JSON.parse_string('{"player_name":"Bravo","elo":850}'),"projection keeps replacement identity and rating")
	_check(_plain(legacy,'{"player_name":"История 🎮","elo":1234}') and manager._backup_before_migration(primary,EARNED),"legacy readable exact fallback still allowed")
	_check(not manager._migration_backup_proofs.has(legacy),"legacy fallback without a same-handle physical proof cannot seed the cache")
	_check(_plain(legacy,'{"player_name":"История 🎮","elo":null}') and not manager._backup_before_migration(primary,EARNED),"legacy damage still independently denied")
	_check(DirAccess.remove_absolute(path)==OK,"test deletion")
	_check(not manager._backup_before_migration(primary,IDENTITY),"a missing backup cannot be validated by previously observed bytes")
	_check(DirAccess.copy_absolute(distinct_role,primary)==OK,"valid independent source for ordinary migration copy")
	_check(not manager._backup_before_migration(primary,IDENTITY,primary,"f".repeat(64)) and not FileAccess.file_exists(path+".tmp"),"ordinary staged copy rejects an incorrect source digest")
	_check(manager._backup_before_migration(primary,IDENTITY,primary,physical) and FileAccess.get_sha256(path)==physical,"normal staging copies the exact original bytes without replacing source")
	_check(FileAccess.get_sha256(primary)==physical,"original source remains intact")
	for i: int in range(Save.MIGRATION_BACKUP_PROOFS+9):
		var slot: String=folder.path_join("aux_%d"%i)
		_check(DirAccess.copy_absolute(primary,slot+IDENTITY)==OK and manager._backup_before_migration(slot,IDENTITY),"bounded exact proof %d"%i)
	_check(manager._migration_backup_proofs.size()==Save.MIGRATION_BACKUP_PROOFS,"proof cache is bounded across settings, paths and slots")
	_check(manager._backup_before_migration(primary,IDENTITY) and FileAccess.get_sha256(path)==physical,"evicted data remains accepted after a fresh parse")
	_check(manager.delete_slot(1),"normal isolated slot deletion")
	_check(not manager._migration_backup_proofs.has(path) and not FileAccess.file_exists(path),"deleted slot cannot leave its old proof or archive behind")
	_check(FileAccess.get_sha256(distinct_slot)==physical,"other slot's bytes unaffected by deletion")
	_check(DirAccess.copy_absolute(distinct_slot,path)==OK and not manager._migration_backup_proofs.has(path),"identical bytes at a reused filename start a new role context")
	_check(manager._backup_before_migration(primary,IDENTITY) and manager._migration_backup_proofs.get(path)==physical,"recreated file obtains a new actual read proof")
	var directory:=DirAccess.open(folder)
	if directory!=null:
		for file: String in directory.get_files(): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	manager.free()
	for problem: String in failures: push_error(problem)
	if failures.is_empty(): print("MIGRATION RECEIPT PASS: %d exact production checks on scope, same-size replacement, legacy fallback, source-copy integrity and bounded retry."%checks)
	quit(int(not failures.is_empty()))
