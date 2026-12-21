extends RefCounted

# Strict allowlist of files written by previous versions. A manual copy,
# quarantine file or another slot must never match.
const MIGRATION_BACKUPS := [
	".pre_faceit_v5.bak", ".pre_roles_v3.bak", ".pre_age_v2.bak", ".pre_age_v3.bak",
	".pre_identity_uid_v1.bak", ".pre_loan_profile_v2.bak", ".pre_darknet_indexes_v1.bak",
	".pre_boost_only.bak", ".pre_compression.bak", ".pre_combat_history_v1.bak",
	".pre_skin_archive_v1.bak", ".pre_catalog_media_removal_v1.bak",
	".pre_earned_world_v1.bak", ".pre_faceit_result_recovery_v1.bak",
]

static func roster_backups(absolute: String,include_staging: bool=false) -> Array[String]:
	var result: Array[String]=[]
	if absolute.is_empty(): return result
	var directory:=DirAccess.open(absolute.get_base_dir())
	if directory==null: return result
	var prefix:=absolute.get_file()+".pre_roster_"
	for name in directory.get_files():
		if not name.begins_with(prefix) or directory.is_link(name): continue
		var ending: String=".bak.tmp" if include_staging and name.ends_with(".bak.tmp") else ".bak"
		if not name.ends_with(ending): continue
		var key:=name.substr(prefix.length(),name.length()-prefix.length()-ending.length())
		if key not in ["latest","previous"] and (not key.is_valid_int() or int(key)<=0 or str(int(key))!=key): continue
		result.append(absolute.get_base_dir().path_join(name))
	return result

static func backup_paths(absolute: String) -> Array[String]:
	var paths: Array[String]=[]
	if absolute.is_empty(): return paths
	var directory:=DirAccess.open(absolute.get_base_dir())
	if directory==null or directory.is_link(absolute.get_file()): return paths
	var prefix:=absolute.get_file()
	for name in directory.get_files():
		if not name.begins_with(prefix+".") or directory.is_link(name): continue
		var suffix:=name.trim_prefix(prefix)
		var base:=suffix.trim_suffix(".compact.tmp") if suffix.ends_with(".compact.tmp") else suffix.trim_suffix(".tmp")
		if suffix in [".bak",".bak.tmp"] or base in MIGRATION_BACKUPS:
			paths.append(absolute.get_base_dir().path_join(name))
	for path in roster_backups(absolute,true):
		paths.append(path)
		if path.ends_with(".bak.tmp") and directory.file_exists(path.get_file()+".tmp") and not directory.is_link(path.get_file()+".tmp"):
			paths.append(path+".tmp")
	return paths

# The caller owns the slot and has validated the primary. An old combat
# snapshot can still supply evidence for a pending stats reconciliation.
static func remove_backups(absolute: String,keep_combat: bool=false) -> bool:
	var ok:=true
	for path in backup_paths(absolute):
		if keep_combat and path==absolute+".pre_combat_history_v1.bak": continue
		if DirAccess.remove_absolute(path)!=OK:
			push_warning("Не удалось удалить старую копию карьеры: "+path)
			ok=false
	return ok

static func remove(absolute: String) -> bool:
	if absolute.is_empty() or not remove_backups(absolute): return false
	# Keep corrupt/recovered evidence and all other slots. Remove primary last.
	for suffix in [".size-report.json.tmp",".size-report.json",".launcher-profile.json.tmp",".launcher-profile.json",".browser.json.tmp",".browser.json",".archive-index.json.tmp",".archive-index.json",".repair.tmp",".migration-older-tmp",".tmp",""]:
		var target := absolute+str(suffix)
		if FileAccess.file_exists(target) and DirAccess.remove_absolute(target)!=OK: return false
	return true
