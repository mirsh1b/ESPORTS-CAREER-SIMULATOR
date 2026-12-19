extends RefCounted
## Separate cosmetic preference. No save slot, timer or telemetry touches it.
const PATH := "user://next_round_clock_ui.cfg"
const GROUP := "ordinary_clock"
const KEY := "instant_confirmed_minutes"

static func enabled(path: String = PATH) -> bool:
	var config := ConfigFile.new()
	if config.load(path)!=OK: return false
	var value: Variant=config.get_value(GROUP,KEY,false)
	return value is bool and value

static func store(value: bool,path: String = PATH) -> Error:
	var config := ConfigFile.new()
	# Only this experimentation preference lives here. A malformed file
	# starts off and can be recovered by an explicit Settings click.
	if config.load(path)!=OK: config=ConfigFile.new()
	config.set_value(GROUP,KEY,value)
	var stage := path+".stage-%d.tmp"%OS.get_process_id()
	var result := config.save(stage)
	if result==OK:
		var verified := ConfigFile.new()
		result=verified.load(stage)
		if result==OK:
			var check: Variant=verified.get_value(GROUP,KEY,null)
			if not check is bool or check!=value: result=ERR_FILE_CORRUPT
	if result==OK:
		result=DirAccess.rename_absolute(ProjectSettings.globalize_path(stage),ProjectSettings.globalize_path(path))
	if result!=OK and FileAccess.file_exists(stage):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(stage))
	return result
