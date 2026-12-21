extends SceneTree
const Save = preload("res://scripts/save_manager.gd")
const UI = preload("res://scripts/interface_ui.gd")

func _initialize() -> void:
	var save := Save.new()
	save.slot_directory = "user://release_slots_%d" % Time.get_ticks_usec()
	save.legacy_path = save.slot_directory.path_join("legacy.json")
	if UI.load_preferences(save.slot_directory.path_join("missing.cfg"))["language"] != "ru":
		push_error("Default language is not Russian")
		save.free()
		quit(1)
		return
	for slot in range(1, 4):
		if not save.create_slot(slot, "Игрок%d" % slot):
			_fail(save, "Create failed")
			return
		var c := save.load_career()
		c["elo"] = 1000 + slot * 100
		c["day"] = 10 + slot
		if not save.save_career(c) or not save.save_career(c):
			_fail(save, "Save failed")
			return
	for slot in range(1, 4):
		if not save.open_slot(slot):
			_fail(save, "Open failed")
			return
		var path := save.slot_path(slot)
		var legacy_primary:=ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(legacy_primary+".bak") or DirAccess.copy_absolute(legacy_primary,legacy_primary+".bak")!=OK:
			_fail(save,"Expected a single checkpoint before seeding the legacy backup")
			return
		var broken := FileAccess.open(path, FileAccess.WRITE)
		if broken == null:
			_fail(save, "Corruption fixture failed")
			return
		broken.store_string("{broken")
		broken.close()
		var restored := save.load_career()
		if int(restored.get("elo", 0)) != 1000 + slot * 100 or int(restored.get("day", 0)) != 10 + slot or restored.get("player_name", "") != "Игрок%d" % slot:
			_fail(save, "Slot recovery or isolation failed")
			return
		if not save.save_career(restored):
			_fail(save, "Recovery write failed")
			return
	save.leave_slot()
	for slot in range(1, 4):
		save.delete_slot(slot)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save.slot_directory))
	save.free()
	print("PASS: three isolated slots, Cyrillic names, backup recovery and Russian defaults.")
	quit(0)

func _fail(save: Node, message: String) -> void:
	push_error(message)
	save.free()
	quit(1)
