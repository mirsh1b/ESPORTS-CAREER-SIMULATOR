extends RefCounted

# First-run directory migration only. Copy opaque bytes, never deserialize,
# modify or remove a source career. A source receipt prevents deleted slots
# from resurrecting on later launches.
# Storage identity is independent of the window title. Existing ftl-v1
# installations keep their careers and receipts in place across rebrands.
const STORAGE_NAME := "From FACEIT to Legend"
const OLD_NAMES := ["NEXT ROUND","NextRound","From faceit to legend"]
const RECEIPTS := ".directory-migration-v1"
const RECOVERED := "recovered-careers"

static func _same_path(a: String,b: String) -> bool:
	return a.to_lower()==b.to_lower() if OS.get_name()=="Windows" else a==b

static func _safe_directory(path: String) -> bool:
	var parent := DirAccess.open(path.get_base_dir())
	return parent!=null and not parent.is_link(path.get_file()) and DirAccess.dir_exists_absolute(path)

static func _entry(path: String) -> Dictionary:
	var f := FileAccess.open(path,FileAccess.READ)
	if f==null: return {}
	var size := f.get_length()
	f.close()
	var digest := FileAccess.get_sha256(path)
	return {"size":size,"sha256":digest} if digest.length()==64 else {}

static func _matches(path: String,entry: Dictionary) -> bool:
	if not FileAccess.file_exists(path): return false
	var f := FileAccess.open(path,FileAccess.READ)
	if f==null: return false
	var size := f.get_length()
	f.close()
	return size==int(entry.get("size",-1)) and FileAccess.get_sha256(path)==entry.get("sha256","")

# Known save groups, including opaque recovery evidence and sidecars.
# Group boundaries prevent combining unrelated primary/backup files.
static func _groups(root: String) -> Dictionary:
	if not _safe_directory(root): return {"error":"Нет доступа к папке "+root}
	var groups: Dictionary={}
	var top := DirAccess.open(root)
	if top==null: return {"error":"Не удалось открыть "+root}
	top.include_hidden=true
	var legacy := "next_round_career.json"
	for name in top.get_files():
		if name==legacy or name.begins_with(legacy+"."):
			if top.is_link(name): return {"error":"Сохранение является ссылкой: "+name}
			if not groups.has(legacy): groups[legacy]=[]
			groups[legacy].append(name)
	if top.dir_exists("careers"):
		if top.is_link("careers"): return {"error":"Папка карьер является ссылкой"}
		var slots := DirAccess.open(root.path_join("careers"))
		if slots==null: return {"error":"Не удалось открыть слоты"}
		slots.include_hidden=true
		var pattern := RegEx.new()
		pattern.compile("^career_[1-9][0-9]*\\.json($|\\.)")
		for name in slots.get_files():
			var match_result := pattern.search(name)
			if name!=".legacy_imported" and match_result==null: continue
			if slots.is_link(name): return {"error":"Слот является ссылкой: "+name}
			var group := "careers/"+name
			if name!=".legacy_imported":
				group="careers/"+name.substr(0,name.find(".json")+5)
			if not groups.has(group): groups[group]=[]
			groups[group].append("careers/"+name)
	for key in groups:
		groups[key].sort()
	return {"groups":groups}

static func _mkdir(path: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(path)!=OK: return false
	return _safe_directory(path)

static func _write_receipt(path: String,value: Dictionary) -> bool:
	if FileAccess.file_exists(path): return true
	var tmp := path+".stage-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	var f := FileAccess.open(tmp,FileAccess.WRITE)
	if f==null: return false
	f.store_string(JSON.stringify(value,"",true,true))
	f.flush()
	var ok := f.get_error()==OK
	f.close()
	if not ok or FileAccess.file_exists(path) or DirAccess.rename_absolute(tmp,path)!=OK:
		DirAccess.remove_absolute(tmp)
		return FileAccess.file_exists(path)
	return true

static func _order(name: String,base: String) -> int:
	if name==base+".tmp": return 2
	if name==base: return 1
	return 0

static func _copy_group(source: String,dest: String,base: String,names: Array,existing: Array,receipt_root: String) -> Dictionary:
	var entries: Dictionary={}
	var mapping: Dictionary={}
	for item in names:
		var name: String=item
		var entry := _entry(source.path_join(name))
		if entry.is_empty(): return {"error":"Не удалось прочитать "+name}
		entries[name]=entry
		mapping[name]=name
	# Copying changes mtime. Preserve the old recovery ordering: an obsolete
	# pending write is evidence, not a new preferred checkpoint.
	if entries.has(base) and entries.has(base+".tmp") and FileAccess.get_modified_time(source.path_join(base+".tmp"))<FileAccess.get_modified_time(source.path_join(base)):
		mapping[base+".tmp"]=base+".migration-older-tmp"
	# Never merge independently occupied slots, including unknown sidecars.
	var target_entries: Dictionary={}
	for name in names: target_entries[mapping[name]]=entries[name]
	var conflict := false
	for name in existing:
		if not target_entries.has(name) or not _matches(dest.path_join(name),target_entries[name]):
			conflict=true
			break
	var all_present := not conflict
	for name in target_entries:
		if not _matches(dest.path_join(name),target_entries[name]):
			all_present=false
			break
	if all_present: return {"copied":0,"conflict":false}
	var identity := JSON.stringify([source,base,entries],"",true,true).sha256_text()
	var stage := receipt_root.path_join("stage-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec()))
	if not _mkdir(stage): return {"error":"Не удалось создать временную папку переноса"}
	for item in names:
		var name: String=item
		var relative: String=name if conflict else mapping[name]
		var target := stage.path_join(relative)
		if not _mkdir(target.get_base_dir()) or DirAccess.copy_absolute(source.path_join(name),target)!=OK or not _matches(target,entries[name]):
			return {"error":"Не удалось скопировать и проверить "+name}
	# A writer in an older running game can change its checkpoint during copy.
	var current := _groups(source)
	if current.has("error") or current["groups"].get(base,[])!=names: return {"error":"Старые сохранения меняются. Закрой старую игру и перезапусти новую."}
	for name in names:
		if not _matches(source.path_join(name),entries[name]): return {"error":"Старые сохранения меняются. Закрой старую игру и перезапусти новую."}
	if conflict:
		var recovery := dest.path_join(RECOVERED)
		if not _mkdir(recovery): return {"error":"Не удалось создать папку конфликтующих карьер"}
		var final := recovery.path_join(identity)
		if DirAccess.dir_exists_absolute(final):
			if not _safe_directory(final): return {"error":"Небезопасный путь восстановления"}
			for name in names:
				if not _matches(final.path_join(name),entries[name]): return {"error":"Существующая восстановленная копия не совпадает"}
			# The redundant stage is intentionally left as evidence on a retry.
			return {"copied":0,"conflict":true}
		if DirAccess.rename_absolute(stage,final)!=OK: return {"error":"Не удалось завершить восстановление конфликтующей карьеры"}
		return {"copied":names.size(),"conflict":true}
	# Publish backups/evidence first, then primary, then the eligible pending
	# checkpoint. Do not overwrite any existing bytes, even on a retry.
	var ordered: Array=names.duplicate()
	ordered.sort_custom(func(x,y): return _order(mapping[x],base)<_order(mapping[y],base))
	for name in ordered:
		var relative: String=mapping[name]
		var target := dest.path_join(relative)
		if not _mkdir(target.get_base_dir()): return {"error":"Нет доступа к новой папке"}
		if FileAccess.file_exists(target):
			if not _matches(target,entries[name]): return {"error":"Новая карьера изменилась во время переноса"}
			DirAccess.remove_absolute(stage.path_join(relative))
			continue
		if DirAccess.rename_absolute(stage.path_join(relative),target)!=OK or not _matches(target,entries[name]):
			return {"error":"Не удалось опубликовать "+relative}
	# Only remove empty staging directories, never source or destination data.
	DirAccess.remove_absolute(stage.path_join("careers"))
	DirAccess.remove_absolute(stage)
	return {"copied":names.size(),"conflict":false}

static func migrate(destination: String, sources: Array[String]) -> Dictionary:
	if not _mkdir(destination) or not _mkdir(destination.path_join("careers")):
		return {"ok":false,"error":"Нет доступа к новой папке сохранений"}
	var receipts := destination.path_join(RECEIPTS)
	if not _mkdir(receipts): return {"ok":false,"error":"Нет доступа к журналу переноса"}
	var copied := 0
	var conflicts := 0
	for source in sources:
		if _same_path(source,destination) or not DirAccess.dir_exists_absolute(source): continue
		var key := (source.to_lower() if OS.get_name()=="Windows" else source).sha256_text()
		var marker := receipts.path_join(key+".json")
		if FileAccess.file_exists(marker):
			var saved: Variant=JSON.parse_string(FileAccess.get_file_as_string(marker))
			if not saved is Dictionary or saved.get("source","")!=key or saved.get("complete",false)!=true:
				return {"ok":false,"error":"Повреждён журнал переноса: "+marker}
			continue
		var listing := _groups(source)
		if listing.has("error"): return {"ok":false,"error":listing["error"]}
		var groups: Dictionary=listing["groups"]
		if groups.is_empty(): continue
		var keys := groups.keys()
		keys.sort()
		for group in keys:
			var current := _groups(destination)
			if current.has("error"): return {"ok":false,"error":current["error"]}
			var result := _copy_group(source,destination,group,groups[group],current["groups"].get(group,[]),receipts)
			if result.has("error"): return {"ok":false,"error":result["error"]}
			copied+=int(result["copied"])
			if result["conflict"]: conflicts+=1
		if not _write_receipt(marker,{"complete":true,"source":key,"directory":source}):
			return {"ok":false,"error":"Не удалось сохранить журнал переноса"}
	return {"ok":true,"copied":copied,"conflicts":conflicts,"recovery":destination.path_join(RECOVERED)}

static func migrate_current() -> Dictionary:
	return _migrate_storage(ProjectSettings.globalize_path("user://").trim_suffix("/"))

static func _migrate_storage(destination: String) -> Dictionary:
	# CI and custom --user-data-dir must stay isolated. No host paths are
	# searched unless this is the explicitly configured storage directory.
	if destination.get_file()!=STORAGE_NAME or destination.get_base_dir().get_file().to_lower()!="app_userdata":
		return {"ok":true,"copied":0,"conflicts":0}
	var parent := destination.get_base_dir()
	var sources: Array[String]=[]
	for name in OLD_NAMES:
		var sibling := parent.path_join(name)
		if not _same_path(sibling,destination): sources.append(sibling)
	# Support historical custom paths directly below the platform data root.
	var data_root := parent.get_base_dir().get_base_dir()
	for name in OLD_NAMES + [STORAGE_NAME]:
		var alternate := data_root.path_join(name)
		if not _same_path(alternate,destination) and not sources.has(alternate): sources.append(alternate)
	return migrate(destination,sources)
