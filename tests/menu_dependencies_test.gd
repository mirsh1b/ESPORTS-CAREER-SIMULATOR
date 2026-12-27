extends SceneTree

# Complement native_runtime_flags_test.gd, which preloads these classes
# before the native extensions register. Exercise the opposite order here.
func _initialize() -> void:
	var menu := load("res://scenes/menu.tscn") as PackedScene
	assert(menu!=null and menu.can_instantiate() and root.has_node("SaveManager"))
	for file in ["combat_history_recovery", "faceit_world/staff", "npc_activity", "player_attributes", "native_faceit_round",
			"career_birth_picker", "world_generation_task", "role_choice", "player_portraits"]:
		assert(not ResourceLoader.has_cached("res://scripts/"+file+".gd"), "Unexpected menu dependency: "+file)
	print("PASS: menu and save browser loaded without career simulation modules")

	var activity = load("res://scripts/npc_activity.gd")
	var attributes = load("res://scripts/player_attributes.gd")
	var rounds = load("res://scripts/native_faceit_round.gd")
	var native := ClassDB.class_exists(&"NRNativeCoreV1")
	assert(activity.native_daily_enabled==activity._native_daily_supported())
	assert(activity.native_ranked_enabled==(native and ClassDB.class_has_method(&"NRNativeCoreV1",&"compute")))
	assert(attributes.native_growth_enabled==(native and ClassDB.class_has_method(&"NRNativeCoreV1",&"grow_attributes")))
	assert(rounds.enabled==rounds.available())
	print("PASS: late-loaded gameplay modules detected native runtime ",native)
	quit()
