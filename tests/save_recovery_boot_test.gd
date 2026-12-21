extends SceneTree

const Migration = preload("res://scripts/career_directory_migration.gd")

func _initialize() -> void:
	call_deferred("_run")

func require(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func _run() -> void:
	var saves: Node = root.get_node_or_null("SaveManager")
	if not require(saves!=null and saves.has_method("slot_info"),"SaveManager autoload unavailable"):
		return
	var health: Node = root.get_node_or_null("StartupHealth")
	if not require(health!=null and health.has_method("details"),"Independent startup logger unavailable"):
		return
	if not require(_legacy_schema_regression(),"Legacy schema ownership, weekly samples and unknown fields"):
		return
	if not require(_weekend_rooms_regression(),"All 48 valid active weekend rooms survive reload"):
		return
	var folder: String = "user://isolated_recovery_%d" % Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("legacy.json"))
	if not require(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK,"Fixture directory"):
		return
	if not _storage_regression(ProjectSettings.globalize_path(folder),saves): return
	for slot in range(1,4):
		var path: String = str(saves.call("slot_path",slot))
		var file: FileAccess = FileAccess.open(path,FileAccess.WRITE)
		if not require(file!=null,"Fixture write"):
			return
		file.store_string(JSON.stringify({"player_name":"Probe%d"%slot,"elo":1000+slot,"day":12,"future_field":"keep"}))
		file.close()
		if not require(bool(saves.call("open_slot",slot)),"Slot open"):
			return
		if not require(int(saves.call("slot_info",slot)["elo"])==1000+slot,"Slot isolation"):
			return
		var legacy_bytes:=FileAccess.get_file_as_bytes(path)
		if not require(bool(saves.call("save_career",{"player_name":"Probe%d"%slot,"elo":2000+slot,"day":13})),"New save"): return
		if not require(not FileAccess.file_exists(path+".bak"),"New save created a backup"): return
		var copy:=FileAccess.open(path+".bak",FileAccess.WRITE)
		if not require(copy!=null,"Legacy backup fixture"): return
		copy.store_buffer(legacy_bytes)
		copy.close()
		var broken: FileAccess = FileAccess.open(path,FileAccess.WRITE)
		if not require(broken!=null,"Fixture corruption"):
			return
		broken.store_string("invalid json")
		broken.close()
		if not require(bool(saves.call("open_slot",slot)),"Backup recovery failed"):
			return
		if not require(int(saves.call("slot_info",slot)["elo"])==1000+slot,"Backup Elo lost"):
			return
		var directory: DirAccess = DirAccess.open(folder)
		var retained: bool = false
		for filename in directory.get_files():
			if filename.begins_with("career_%d.json.corrupt."%slot):
				retained=true
		if not require(retained and not FileAccess.file_exists(path+".bak"),"Expected quarantine and a single restored primary"):
			return
	# A crash may leave a newer complete temporary file beside an older backup.
	# Repair must promote only the newest complete snapshot.
	var interrupted_path: String = str(saves.call("slot_path",1))
	for fixture in [["", "invalid json"], [".bak", JSON.stringify({"player_name":"Probe1","elo":1100,"day":12})], [".tmp", JSON.stringify({"player_name":"Probe1","elo":1500,"day":13})]]:
		var handle := FileAccess.open(interrupted_path+str(fixture[0]),FileAccess.WRITE)
		if not require(handle!=null,"Interrupted save fixture write"):
			return
		handle.store_string(str(fixture[1]))
		handle.close()
	if not require(bool(saves.call("open_slot",1)),"Interrupted save recovery failed"):
		return
	if not require(int(saves.call("slot_info",1)["elo"])==1500,"Newer temporary snapshot was not recovered"):
		return
	var second_failure := FileAccess.open(interrupted_path,FileAccess.WRITE)
	if not require(second_failure!=null,"Second corruption fixture write"):
		return
	second_failure.store_string("second failure")
	second_failure.close()
	if not require(not bool(saves.call("open_slot",1)),"A second corruption must not resurrect stale data"): return
	# A valid older primary must not mask a complete interrupted checkpoint.
	var old_primary := FileAccess.open(interrupted_path,FileAccess.WRITE)
	old_primary.store_string(JSON.stringify({"player_name":"Probe1","elo":1500,"day":13}))
	old_primary.close()
	var newest := FileAccess.open(interrupted_path+".tmp",FileAccess.WRITE)
	var exact := JSON.stringify({"player_name":"Probe1","elo":1600,"day":14,"unknown":{"nested":[1,2,3]}},"  ")+"\n"
	newest.store_string(exact)
	newest.close()
	if not require(int(saves.call("slot_info",1)["elo"])==1600,"Valid older primary masked pending checkpoint"): return
	if not require(bool(saves.call("open_slot",1)),"Valid-primary recovery failed"): return
	if not require(int(saves.call("_read",interrupted_path)["elo"])==1600,"Pending checkpoint was not promoted"): return
	if not require(FileAccess.get_file_as_string(interrupted_path)==exact,"Recovery must preserve the exact source bytes"): return
	if not require(not FileAccess.file_exists(interrupted_path+".bak") and not FileAccess.file_exists(interrupted_path+".tmp"),"Repair left extra copies"): return
	saves.call("leave_slot")
	var cleanup: DirAccess = DirAccess.open(folder)
	for filename in cleanup.get_files():
		cleanup.remove(filename)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("PASS: independent save autoload, diagnostic logger and recovery for three slots")
	quit(0)

func _storage_regression(sandbox: String, saves: Node) -> bool:
	# Test the actual storage layout entirely inside this run's fixture.
	var relative := str(ProjectSettings.get_setting_with_override("application/config/custom_user_dir_name"))
	var engine_dir := "Godot" if OS.get_name()=="Windows" else "godot"
	var custom: bool = ProjectSettings.get_setting("application/config/use_custom_user_dir")==true
	if not require(custom and relative==engine_dir+"/app_userdata/From FACEIT to Legend",
			"Existing ftl-v1 location must survive the title change"): return false
	var current := sandbox.path_join(relative)
	var old := current.get_base_dir().path_join("NEXT ROUND")
	var occupied := "careers/career_1.json"
	var vacant := "careers/career_2.json"
	var profile := vacant+".browser.json"
	var previous := JSON.stringify({"player_name":"Старая карьера","elo":1550,"future_field":"keep"})
	var active := JSON.stringify({"player_name":"Действующая карьера","elo":1850})
	var fixtures := {
		current.path_join(occupied):active,
		old.path_join(occupied):previous,
		old.path_join(vacant):previous,
		old.path_join(vacant+".bak"):JSON.stringify({"player_name":"Старая карьера","elo":1500}),
		old.path_join(profile):"{}"
	}
	for path: String in fixtures:
		if not require(DirAccess.make_dir_recursive_absolute(path.get_base_dir())==OK,"Storage fixture directory"): return false
		var file := FileAccess.open(path,FileAccess.WRITE)
		if not require(file!=null,"Storage fixture write"): return false
		file.store_string(fixtures[path])
		file.close()
	var result := Migration._migrate_storage(current)
	if not require(result.get("ok",false) and result.get("conflicts")==1,"Keep conflicting slots separate"): return false
	for path: String in fixtures:
		if not require(FileAccess.get_file_as_string(path)==fixtures[path],"Existing saves changed during import"): return false
	var recovery := DirAccess.open(current.path_join(Migration.RECOVERED))
	if not require(recovery!=null and recovery.get_directories().size()==1,"Conflicting career missing"): return false
	var conflict := recovery.get_current_dir().path_join(recovery.get_directories()[0])
	if not require(FileAccess.get_file_as_string(conflict.path_join(occupied))==previous,"Conflicting career changed"): return false
	var restored: Dictionary = saves.call("_read_recoverable",current.path_join(vacant))
	if not require(restored.get("elo")==1550 and restored.get("future_field")=="keep","Imported career unreadable"): return false
	for name: String in [vacant,vacant+".bak",profile]:
		var path := current.path_join(name)
		if not require(FileAccess.get_sha256(path)==FileAccess.get_sha256(old.path_join(name)),"Imported save or sidecar changed"): return false
		if not require(DirAccess.remove_absolute(path)==OK,"Delete synthetic imported slot"): return false
	var again := Migration._migrate_storage(current)
	if not require(again.get("ok",false) and again.get("copied")==0 and not FileAccess.file_exists(current.path_join(vacant)),
			"Deleted slot resurrected on restart"): return false
	for path: String in fixtures: DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(conflict.path_join(occupied))
	var receipts := DirAccess.open(current.path_join(Migration.RECEIPTS))
	for name in receipts.get_files(): receipts.remove(name)
	for path: String in [
		conflict.path_join("careers"),conflict,conflict.get_base_dir(),receipts.get_current_dir(),
		old.path_join("careers"),old,current.path_join("careers"),current,current.get_base_dir(),sandbox.path_join(engine_dir)
	]:
		DirAccess.remove_absolute(path)
	print("PASS: existing ftl-v1 careers, conflicting slots, NEXT ROUND import and migration receipts")
	return true

func _legacy_schema_regression() -> bool:
	var schema := load("res://scripts/save_schema.gd") as Script
	var history := load("res://scripts/npc_career_history.gd") as Script
	var legacy := {"player_name":"Старый сейв","elo":1550,"day":730,"matches":42,"future_field":{"keep":[1,2,3]},"player_mail":{"messages":[]},"faceit_players":[{"id":"npc_0001","name":"Probe","elo":2000,"skill":80.0,"career_chronicle":{"version":1,"since":1,"samples":[[1,1900,780],[8,2000,800]],"wages":140,"prizes":50}}]}
	var original := legacy.duplicate(true)
	var copied: Dictionary = schema.call("normalize",legacy)
	var owned_input := legacy.duplicate(true)
	var owned: Dictionary = schema.call("normalize",owned_input,true)
	if legacy!=original or not is_same(owned_input,owned) or JSON.stringify(copied)!=JSON.stringify(owned):
		return false
	if owned["future_field"]!=original["future_field"] or owned["elo"]!=1550 or owned["day"]!=730 or owned["matches"]!=42:
		return false
	var npc: Dictionary = owned["faceit_players"][0]
	if not npc["career_chronicle"]["samples"] is PackedInt32Array or npc["career_chronicle"]["samples"].size()!=6:
		return false
	var roundtrip: Dictionary = schema.call("normalize",JSON.parse_string(JSON.stringify(owned)),true)
	var report: Dictionary = history.call("report",roundtrip,roundtrip["faceit_players"][0])
	return report["samples"].size()==3 and report["wages"]==140 and report["prizes"]==50 and roundtrip["future_field"]==JSON.parse_string(JSON.stringify(original["future_field"]))

func _weekend_rooms_regression() -> bool:
	var schema := load("res://scripts/save_schema.gd") as Script
	var rooms: Array=[]
	for i in range(48):
		var lobby := {"ours":[],"theirs":[],"map":"MIRAGE","our_avg":1200.0,"enemy_avg":1200.0}
		for j in range(10):
			var id := "npc_%04d"%(i*10+j)
			lobby["ours" if j<5 else "theirs"].append({"id":id,"name":id,"elo":1200,"skill":45.0})
		rooms.append({"id":str(i+1),"seed":i+1,"rounds":i%13,"lobby":lobby,"finished":false})
	var expected: Array=rooms.duplicate(true)
	var restored: Dictionary=schema.call("normalize_live",JSON.parse_string(JSON.stringify({"active":rooms,"recent":[],"serial":0,"carry":0,"last_spawn":0})))
	return restored["active"]==JSON.parse_string(JSON.stringify(expected)) and int(restored["serial"])==48
