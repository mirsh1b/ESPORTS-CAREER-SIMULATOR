extends SceneTree

# No scene, world generation, calendar ticks or real saves. Exercise the
# entry API, its arrival handoff, the normal slot writer/reader and age views.
const Dates = preload("res://scripts/career_dates.gd")
const Birth = preload("res://scripts/career_creation_birth.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const Saves = preload("res://scripts/save_manager.gd")
const Task = preload("res://scripts/world_generation_task.gd")
const Data = preload("res://scripts/game_data.gd")
const Recovery = preload("res://scripts/combat_history_recovery.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# Statically resolve the shipped menu and its inherited create handlers,
	# without instantiating the scene or entering a graphical game session.
	var menu_script := load("res://scripts/main_menu_arena.gd") as Script
	assert(menu_script!=null and menu_script.can_instantiate())
	print("PASS: native creation entrypoint compiled (not started)")
	var quick := Dates.career_start_day(1)
	var full := Dates.career_start_day(360)
	assert(Dates.date_text(quick)=="02.12.2026" and Dates.date_text(full)=="26.11.2027")
	for days: int in Dates.WORLD_HISTORY_DAYS:
		var start := Dates.career_start_day(days)
		assert(Dates.exact_years(Dates.date(Birth.resolved_day(null,start)),start)==18.0)
		var birthday := Birth.resolved_day(null,start)
		assert(Birth.valid_day(float(birthday),start))
		assert(not Birth.valid_day(birthday-1,start) and not Birth.valid_day(birthday+1,start))
		for age in range(19,24):
			var date := Birth.default_date(start)
			date.x-=age-18
			assert(Birth.resolved_day(date,start)==Dates.INVALID_DAY)
		for pending in [false,true]:
			var arrival := Data.fresh_career()
			var development := Attributes.ensure(arrival)
			arrival["day"]=start
			arrival["_world_generation_active"]=true
			if pending: arrival[Birth.PENDING_FIELD]=birthday
			assert(Task._apply_arrival_birth(arrival,start))
			assert(development["age_exact"]==18.0 and development["training_start_day"]==start)
			assert(Attributes.age_ceiling(development)==85.0)
			assert(development["history_v1"][0]["age_ceiling"]==85.0)
			assert(development["history_v1"].size()==1 and development["history_v1"][0]["day"]==start)
	assert(Birth.resolved_day(Vector3i(2008,12,2),quick)!=Dates.INVALID_DAY)
	assert(Birth.resolved_day(Vector3i(2008,12,3),quick)==Dates.INVALID_DAY)
	assert(Birth.resolved_day(Vector3i(2008,12,1),quick)==Dates.INVALID_DAY)
	assert(Birth.resolved_day(Vector3i(2009,5,1),full)==Dates.INVALID_DAY)
	for invalid: Variant in [Vector3i(2005,2,29),Vector3i(2004,4,31),Vector3i(2005,0,9),Vector3i(2005,4,0),"2004-02-29",23]:
		assert(Birth.resolved_day(invalid,full)==Dates.INVALID_DAY)
	assert(Dates.days_in_month(2000,2)==29 and Dates.days_in_month(2100,2)==28)
	# A year from November 2027 spans 366 days. With no stored end_day,
	# even a previously custom birthday must be reset to the date of entry.
	var prior := {"day":full+365,"world_prehistory":{"days":360.0},"development":{"birth_day":Dates.day_from_date(Vector3i(2004,2,29))}}
	var diary := {"history_v1":[{"day":full,"peak_age":24,"potential":99.0,"age_ceiling":69.3}]}
	Birth.migrate_player(prior,diary)
	assert(diary["history_v1"][0]["age_ceiling"]==85.0)
	var repaired := Attributes.ensure(prior)
	assert(repaired["age"]==18 and is_equal_approx(repaired["age_exact"],18.0+365.0/366.0))
	assert(is_equal_approx(Attributes.age_ceiling(repaired),85.0+4.0*365.0/366.0))
	assert(AgeUI.years(prior,full+366)==19)
	print("PASS: new-career date bounds, six history lengths and Gregorian date validation")

	var save := Saves.new()
	root.add_child(save)
	save.slot_directory="user://birth_date_test_%d" % Time.get_ticks_usec()
	save.legacy_path=save.slot_directory.path_join("no_legacy.json")
	var old := Data.fresh_career()
	old["player_name"]="Старый персонаж"
	old["elo"]=1880
	old["matches"]=48
	old["day"]=Dates.day_from_date(Vector3i(2036,12,2))
	old["combat_history_recovery_v1"]=Recovery.VERSION
	old["earned_world_upgrade_v1"]=1
	old["skin_archive_cleanup_v1"]=true
	old["reference_roles_v3"]=true
	var legacy_development := Attributes.ensure(old,"you")
	assert(int(legacy_development["age"])>23)
	old["world_prehistory"]={"days":360,"end_day":full,"maps":[]}
	legacy_development.erase("player_start_day")
	legacy_development["birth_day"]=Dates.day_from_date(Vector3i(2010,12,1))
	legacy_development["age"]=26
	legacy_development["age_exact"]=26.0
	legacy_development["training_start_day"]=1
	legacy_development["history_v1"][0]["age"]=26
	var earned: Dictionary=legacy_development["attributes"].duplicate(true)
	save.save_path=save.slot_path(1)
	assert(save.save_career(old))
	var old_path := save.save_path
	var old_digest := FileAccess.get_sha256(old_path)
	assert(old_digest.length()==64)
	save.leave_slot()

	assert(save.prepare_new_slot(2,"Персонаж","ENTRY",Vector3i(2002,12,2),1).is_empty())
	assert(save.prepare_new_slot(2,"Персонаж","ENTRY",Vector3i(2004,2,29),2).is_empty())
	assert(not save.create_slot(2,"Персонаж","ENTRY",Vector3i(2008,12,3),1))
	assert(not FileAccess.file_exists(save.slot_path(2)))
	# A formerly valid selection cannot start a worker with longer history.
	assert(save.prepare_new_slot(2,"Персонаж","ENTRY",Vector3i(2007,12,2),1).is_empty())
	var stale := save.prepare_new_slot(2,"Персонаж","ENTRY",null,1)
	assert(not stale.is_empty())
	assert(Task.new().start(null,stale,360)==ERR_INVALID_PARAMETER)
	assert(Task.generate_new(null,stale,Callable(),360).is_empty())

	var chosen := Vector3i(2009,11,26)
	var birth_day := Dates.day_from_date(chosen)
	var fresh := save.prepare_new_slot(2,"Персонаж","AWP",chosen,360)
	assert(fresh.get(Birth.PENDING_FIELD)==birth_day and int(fresh["day"])==1)
	var original := Attributes.ensure(fresh,"you")
	var initial_skills: Dictionary = original["attributes"].duplicate(true)
	assert(int(original["age"])==18)
	# Simulate only the completed handoff, not any gameplay or world history.
	fresh["day"]=full
	fresh["_world_generation_active"]=true
	assert(Task._apply_arrival_birth(fresh,full))
	assert(not fresh.has(Birth.PENDING_FIELD))
	assert(int(original["birth_day"])==birth_day and int(original["age"])==18)
	assert(original["attributes"]==initial_skills and fresh["preferred_role"]=="AWP" and int(fresh["elo"])==650)
	assert(original["history_v1"].size()==1 and int(original["history_v1"][0]["day"])==full and int(original["history_v1"][0]["age"])==18)
	fresh.erase("_world_generation_active")
	fresh["world_prehistory"]={"days":360,"end_day":full,"maps":[]}
	fresh["combat_history_recovery_v1"]=Recovery.VERSION
	fresh["earned_world_upgrade_v1"]=1
	fresh["reference_roles_v3"]=true
	var invalid := fresh.duplicate(true)
	invalid["development"]["birth_day"]=Dates.day_from_date(Vector3i(2011,12,20))
	assert(not save.commit_new_slot(2,invalid) and not FileAccess.file_exists(save.slot_path(2)))
	invalid=fresh.duplicate(true)
	invalid[Birth.PENDING_FIELD]=birth_day
	assert(not save.commit_new_slot(2,invalid) and not FileAccess.file_exists(save.slot_path(2)))
	assert(await save.commit_new_slot_cooperative(2,fresh))
	assert(FileAccess.get_sha256(old_path)==old_digest,"Creating a new career rewrote an existing slot")
	save.leave_slot()
	assert(await save.open_slot_for_load(2))
	var restored: Dictionary=await save.load_career_cooperative()
	assert(not restored.is_empty() and not restored.has(Birth.PENDING_FIELD))
	assert(int(restored["development"]["birth_day"])==birth_day and int(restored["day"])==full)
	assert(AgeUI.birth_text(restored,full)=="26.11.2009" and restored["development"]["age_exact"]==18.0)
	assert(AgeUI.years(restored,full+365)==18 and AgeUI.years(restored,full+366)==19)
	# Existing slots from the age picker keep their custom birthday on disk.
	restored["development"]["birth_day"]=Dates.day_from_date(Vector3i(2004,2,29))
	if restored.has("career_life"): restored["career_life"]["birth_day"]=restored["development"]["birth_day"]
	restored["development"]["age_day"]=full-1
	Attributes.sync_age(restored,full,false)
	assert(save.save_career(restored))
	save.leave_slot()
	assert(await save.open_slot_for_load(2))
	restored=await save.load_career_cooperative()
	assert(AgeUI.birth_text(restored,full)=="29.02.2004" and AgeUI.caption(restored,full,"ru")=="23 года")
	var leap := Dates.day_from_date(Vector3i(2028,2,29))
	assert(AgeUI.years(restored,leap-1)==23 and AgeUI.years(restored,leap)==24)
	assert(not Attributes.is_birthday(restored["development"],leap-1) and Attributes.is_birthday(restored["development"],leap))
	var march := Dates.day_from_date(Vector3i(2029,3,1))
	assert(AgeUI.years(restored,march-1)==24 and AgeUI.years(restored,march)==25)
	assert(not Attributes.is_birthday(restored["development"],march-1) and Attributes.is_birthday(restored["development"],march))
	print("PASS: rejected invalid slot requests; exact leap birth survived real slot save and reload")

	save.leave_slot()
	assert(await save.open_slot_for_load(1))
	var legacy: Dictionary=await save.load_career_cooperative()
	assert(not legacy.is_empty())
	assert(int(legacy["elo"])==1880 and int(legacy["matches"])==48 and int(legacy["day"])==int(old["day"]))
	assert(not legacy.has(Birth.PENDING_FIELD))
	var migrated: Dictionary=legacy["development"]
	assert(AgeUI.birth_text(legacy,int(legacy["day"]))=="26.11.2009" and AgeUI.years(legacy,int(legacy["day"]))==27)
	assert(migrated["age"]==27 and is_equal_approx(migrated["age_exact"],27.0+6.0/365.0))
	assert(migrated["training_start_day"]==full and migrated["history_v1"][0]["age"]==27)
	var loaded: Dictionary=migrated["attributes"].duplicate(true)
	assert(loaded.size()==earned.size())
	for key in earned: assert(is_equal_approx(loaded[key],earned[key]),str(key)+": "+str([loaded[key],earned[key]]))
	assert(Attributes.ensure(legacy)["attributes"]==loaded)
	assert(save.save_career(legacy))
	save.leave_slot()
	assert(await save.open_slot_for_load(1))
	var again := save.load_career()
	assert(again["development"]["birth_day"]==migrated["birth_day"] and again["development"]["age"]==27)
	assert(again["development"]["attributes"]==loaded)
	var ancient := old.duplicate(true)
	ancient.erase("world_prehistory")
	assert(Attributes.ensure(ancient)["age"]==28 and AgeUI.birth_text(ancient,int(old["day"]))=="01.12.2008")
	save.leave_slot()
	save.free()
	print("PASS: isolated slot, age from arrival, earned progress and repeated load")
	print("CAREER_BIRTH_DATE PASS")
	quit()
