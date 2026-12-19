extends RefCounted

const PATH := "user://next_round_settings.cfg"
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const FPS_LIMITS := [60, 144, 240, 300, 500]
const DEFAULT_FPS_INDEX := 4
const FPS_SCHEMA := 2

static func fps_labels() -> Array:
	return FPS_LIMITS.map(func(limit): return str(limit))
const UNCONFIRMED_DISPLAY := Vector2i(-1, -1)
const AUTOSAVE_INTERVAL_KEY := "autosave_interval_minutes"
const AUTOSAVE_INTERVAL_MINUTES := [5,10,15]
const DEFAULT_AUTOSAVE_INTERVAL_MINUTES := 10

# Option IDs are real minutes, never gameplay minutes or dropdown indices.
static func valid_autosave_interval(value: Variant) -> bool:
	return value is int and value in AUTOSAVE_INTERVAL_MINUTES

static func normalize_autosave_interval(value: Variant) -> int:
	return int(value) if valid_autosave_interval(value) else DEFAULT_AUTOSAVE_INTERVAL_MINUTES

static func autosave_next_after(now_ms: int,value: Variant) -> int:
	return now_ms+normalize_autosave_interval(value)*60*1000
# A process-local preference signature, not the current window geometry.
static var _confirmed_display := UNCONFIRMED_DISPLAY
static var _display_generation := 0

static func defaults() -> Dictionary:
	return {"mode": 1, "resolution": 2, "vsync": false, "fps": DEFAULT_FPS_INDEX, "volume": 100,
		AUTOSAVE_INTERVAL_KEY:DEFAULT_AUTOSAVE_INTERVAL_MINUTES}

static func load_settings(path: String = PATH) -> Dictionary:
	var values := defaults()
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return values
	for key in values:
		# A parseable config can still contain invalid Variant types. Keep the
		# default for that field rather than aborting menu initialization.
		var stored: Variant = config.get_value("settings", key, values[key])
		if typeof(stored) == typeof(values[key]):
			values[key] = stored
	values["mode"] = clampi(int(values["mode"]), 0, 2)
	values["resolution"] = clampi(int(values["resolution"]), 0, RESOLUTIONS.size() - 1)
	# Legacy indices referred to a different list. Switch every old profile
	# to the new default once; subsequent saved selections take precedence.
	if config.get_value("settings","fps_schema",0)!=FPS_SCHEMA:
		values["fps"]=DEFAULT_FPS_INDEX
		values["vsync"]=false
	elif int(values["fps"])<0 or int(values["fps"])>=FPS_LIMITS.size():
		values["fps"]=DEFAULT_FPS_INDEX
	values["volume"] = clampi(int(values["volume"]), 0, 100)
	values["vsync"] = bool(values["vsync"])
	values[AUTOSAVE_INTERVAL_KEY]=normalize_autosave_interval(values[AUTOSAVE_INTERVAL_KEY])
	return values

static func save_settings(values: Dictionary, path: String = PATH) -> bool:
	var config := ConfigFile.new()
	config.set_value("settings","fps_schema",FPS_SCHEMA)
	var fallback:=defaults()
	for key in fallback:
		var value: Variant=values.get(key,fallback[key])
		if key==AUTOSAVE_INTERVAL_KEY:
			# An older graphics-only caller must not reset a chosen interval.
			if not values.has(key): value=load_settings(path)[AUTOSAVE_INTERVAL_KEY]
			value=normalize_autosave_interval(value)
		config.set_value("settings", key, value)
	return config.save(path) == OK

# In-career selection writes only one preference, not the career or the
# other options. A failed stage/replacement leaves the old config intact.
static func save_autosave_interval_minutes(minutes: int,path: String=PATH) -> Error:
	if not valid_autosave_interval(minutes): return ERR_INVALID_PARAMETER
	var config:=ConfigFile.new()
	if FileAccess.file_exists(path):
		var old_error:=config.load(path)
		if old_error!=OK: return old_error
		var prior: Variant=config.get_value("settings",AUTOSAVE_INTERVAL_KEY,DEFAULT_AUTOSAVE_INTERVAL_MINUTES)
		if valid_autosave_interval(prior) and int(prior)==minutes: return OK
	config.set_value("settings",AUTOSAVE_INTERVAL_KEY,minutes)
	var stage:=path+".autosave-setting.tmp"
	var result:=config.save(stage)
	if result==OK:
		var verify:=ConfigFile.new()
		result=verify.load(stage)
		if result==OK and (not valid_autosave_interval(verify.get_value("settings",AUTOSAVE_INTERVAL_KEY,null)) or verify.get_value("settings",AUTOSAVE_INTERVAL_KEY)!=minutes):
			result=ERR_FILE_CORRUPT
	if result==OK:
		result=DirAccess.rename_absolute(ProjectSettings.globalize_path(stage),ProjectSettings.globalize_path(path))
	if result!=OK and FileAccess.file_exists(stage): DirAccess.remove_absolute(ProjectSettings.globalize_path(stage))
	return result

static func apply(values: Dictionary) -> void:
	Engine.max_fps = FPS_LIMITS[int(values["fps"])]
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, int(values["volume"]) == 0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, float(values["volume"]) / 100.0)))
	if DisplayServer.get_name() == "headless":
		return
	var mode := int(values["mode"])
	var choice := Vector2i(mode,int(values["resolution"]) if mode==0 else -1)
	if choice!=_confirmed_display: _apply_display_geometry(choice)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(values["vsync"]) else DisplayServer.VSYNC_DISABLED)

static func _apply_display_geometry(choice: Vector2i) -> void:
	_display_generation += 1
	var generation := _display_generation
	# A failed or partial change should not keep pretending either preset
	# was applied. A manual resize/Alt+Enter does not make a new request.
	_confirmed_display = UNCONFIRMED_DISPLAY
	var target := DisplayServer.WINDOW_MODE_WINDOWED
	if choice.x==1:
		target = DisplayServer.WINDOW_MODE_MAXIMIZED
	elif choice.x==2:
		target = DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(target)
	var wanted := Vector2i.ZERO
	if choice.x==0:
		var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var desired: Vector2i = RESOLUTIONS[choice.y]
		wanted = Vector2i(mini(desired.x,usable.size.x),mini(desired.y,usable.size.y))
		DisplayServer.window_set_size(wanted)
		DisplayServer.window_set_position(usable.position+Vector2i((usable.size-wanted)/2))
	if not _confirm_display(choice,target,wanted,generation):
		_confirm_after_window_layout(choice,target,wanted,generation)

static func _confirm_display(choice: Vector2i,target: int,wanted: Vector2i,generation: int) -> bool:
	if generation!=_display_generation or DisplayServer.window_get_mode()!=target: return false
	if choice.x==0 and (wanted.x<=0 or wanted.y<=0 or DisplayServer.window_get_size()!=wanted): return false
	_confirmed_display = choice
	return true

static func _confirm_after_window_layout(choice: Vector2i,target: int,wanted: Vector2i,generation: int) -> void:
	# Some compositors notify the window size after returning from the
	# setters. Wait briefly without applying anything a second time.
	var tree := Engine.get_main_loop() as SceneTree
	if not is_instance_valid(tree): return
	await tree.process_frame
	if generation!=_display_generation: return
	if _confirm_display(choice,target,wanted,generation): return
	await tree.process_frame
	_confirm_display(choice,target,wanted,generation)
