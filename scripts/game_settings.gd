extends RefCounted

const PATH := "user://next_round_settings.cfg"
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const FPS_LIMITS := [60, 120, 144, 240, 0]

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

static func apply(values: Dictionary,previous: Dictionary = {}) -> void:
	Engine.max_fps = FPS_LIMITS[int(values["fps"])]
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, int(values["volume"]) == 0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, float(values["volume"]) / 100.0)))
	if DisplayServer.get_name() == "headless":
		return
	var mode := int(values["mode"])
	var resolution := int(values["resolution"])
	# Startup has no prior values. Saving only audio, FPS or interface
	# settings must not reset a window the player moved or resized by hand.
	if mode!=int(previous.get("mode",-1)) or (mode==0 and resolution!=int(previous.get("resolution",-1))):
		var target := DisplayServer.WINDOW_MODE_WINDOWED
		if mode == 1:
			target = DisplayServer.WINDOW_MODE_MAXIMIZED
		elif mode == 2:
			target = DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(target)
		if mode == 0:
			var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			var desired: Vector2i = RESOLUTIONS[resolution]
			var window_size := Vector2i(mini(desired.x, usable.size.x), mini(desired.y, usable.size.y))
			DisplayServer.window_set_size(window_size)
			DisplayServer.window_set_position(usable.position + Vector2i((usable.size - window_size) / 2))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(values["vsync"]) else DisplayServer.VSYNC_DISABLED)
