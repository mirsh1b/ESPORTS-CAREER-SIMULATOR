extends RefCounted

const PATH := "user://next_round_settings.cfg"
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const FPS_LIMITS := [60, 120, 144, 240, 0]
const UNCONFIRMED_DISPLAY := Vector2i(-1, -1)
# A process-local preference signature, not the current window geometry.
static var _confirmed_display := UNCONFIRMED_DISPLAY
static var _display_generation := 0

static func defaults() -> Dictionary:
	return {"mode": 1, "resolution": 2, "vsync": true, "fps": 1, "volume": 100}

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
	values["fps"] = clampi(int(values["fps"]), 0, FPS_LIMITS.size() - 1)
	values["volume"] = clampi(int(values["volume"]), 0, 100)
	values["vsync"] = bool(values["vsync"])
	return values

static func save_settings(values: Dictionary, path: String = PATH) -> bool:
	var config := ConfigFile.new()
	for key in defaults():
		config.set_value("settings", key, values.get(key, defaults()[key]))
	return config.save(path) == OK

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
