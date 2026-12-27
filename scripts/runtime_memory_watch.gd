extends Node
## Low-rate diagnostics outside save data. No simulation or gameplay mutation.
const PATH:="user://memory-diagnostics.csv"
const MAX_LOG_BYTES:=1024*1024
const DAYS_PER_SAMPLE:=30
const NAV_PER_SAMPLE:=100
var _last_bucket:=-1
var _last_sample_ms:=-15000
var _navigation:=0
var _navigation_at_sample:=0
var _session:=int(Time.get_unix_time_from_system())
var _sample: Dictionary={}
var _probe: Dictionary={}
var _starting: Thread
var _output:=PackedByteArray()
var _deadline:=0

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(false)

func note_navigation() -> void:
	_navigation+=1

func wants_sample(day: int) -> bool:
	if not _sample.is_empty(): return false
	return floori(float(maxi(1,day)-1)/DAYS_PER_SAMPLE)!=_last_bucket or (_navigation-_navigation_at_sample>=NAV_PER_SAMPLE and Time.get_ticks_msec()-_last_sample_ms>=15000)

static func _size(value: Variant) -> int:
	return value.size() if value is Array or value is Dictionary else 0

func observe(c: Dictionary,slot: int,page: String,cache_bytes: int,cache_entries: int,index_metrics: Dictionary) -> void:
	var day:=int(c.get("day",1))
	if not wants_sample(day): return
	_last_bucket=floori(float(maxi(1,day)-1)/DAYS_PER_SAMPLE)
	_last_sample_ms=Time.get_ticks_msec()
	_navigation_at_sample=_navigation
	_sample={"unix":int(Time.get_unix_time_from_system()),"session":_session,"slot":slot,"day":day,"page":page,"navigation":_navigation,
		"engine_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodes":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans":int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) if OS.is_debug_build() else -1,
		"texture_bytes":cache_bytes,"texture_entries":cache_entries,
		"index_bytes":int(index_metrics.get("packed_bytes",0)),
		"ranked_maps":_size(c.get("profile_match_archive",{}).get("maps",{})),
		"prehistory_maps":_size(c.get("world_prehistory",{}).get("maps",[])),
		"official_maps":_size(c.get("pro_stats",{}).get("maps",[])),
		"npc":_size(c.get("faceit_players",[])),
		"retired":_size(c.get("npc_generations",{}).get("retired",{}))}
	if OS.get_name()=="Linux":
		_finish(_linux_rss())
	elif OS.get_name()=="Windows":
		var exe:=OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
		if FileAccess.file_exists(exe):
			var command:="$ErrorActionPreference='Stop'; [Console]::WriteLine((Get-Process -Id %d).WorkingSet64)"%OS.get_process_id()
			# Creating a PowerShell process can itself block for a frame.
			# Keep all scene and diagnostic state on the main thread.
			_starting=Thread.new()
			if _starting.start(_open_probe.bind(exe,command),Thread.PRIORITY_LOW)==OK:
				_deadline=Time.get_ticks_msec()+8000
				_output.clear()
				set_process(true)
				return
			_starting=null
		_finish(-1)
	else: _finish(-1)

func _linux_rss() -> int:
	var file:=FileAccess.open("/proc/self/status",FileAccess.READ)
	if file==null: return -1
	for i in range(128):
		var line:=file.get_line()
		if line.begins_with("VmRSS:"):
			return int(line.trim_prefix("VmRSS:").strip_edges().get_slice(" ",0))*1024
		if file.eof_reached(): break
	return -1

static func _open_probe(exe: String, command: String) -> Dictionary:
	return OS.execute_with_pipe(exe,["-NoLogo","-NoProfile","-NonInteractive","-WindowStyle","Hidden","-Command",command],false)

func _join_probe() -> void:
	_probe=_starting.wait_to_finish()
	_starting=null

func _process(_delta: float) -> void:
	if _starting!=null:
		if _starting.is_alive(): return
		_join_probe()
	var pid:=int(_probe.get("pid",-1))
	# The command prints just one number. Do not touch the pipe while the
	# child is starting/running; even a nominally nonblocking pipe is not
	# needed until exit. A timeout still terminates a stuck probe.
	if pid>0 and OS.is_process_running(pid):
		if Time.get_ticks_msec()>=_deadline: _finish(-1)
		return
	var pipe: FileAccess=_probe.get("stdio")
	if pipe!=null: _output.append_array(pipe.get_buffer(128))
	var value:=_output.get_string_from_utf8().strip_edges()
	_finish(int(value) if value.is_valid_int() and int(value)>0 else -1)

func _finish(rss: int) -> void:
	var pid:=int(_probe.get("pid",-1))
	if pid>0 and OS.is_process_running(pid): OS.kill(pid)
	_probe={}
	_output.clear()
	set_process(false)
	if _sample.is_empty(): return
	_sample["rss_bytes"]=rss
	_write_sample(_sample)
	_sample={}

func _write_sample(sample: Dictionary) -> void:
	if FileAccess.file_exists(PATH):
		var check:=FileAccess.open(PATH,FileAccess.READ)
		if check!=null:
			var rotate:=check.get_length()>=MAX_LOG_BYTES
			check.close()
			if rotate:
				var previous:=ProjectSettings.globalize_path(PATH+".1")
				if FileAccess.file_exists(previous) and DirAccess.remove_absolute(previous)!=OK: return
				if DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH),previous)!=OK: return
	var exists:=FileAccess.file_exists(PATH)
	var file:=FileAccess.open(PATH,FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if file==null: return
	var fields:=PackedStringArray(["unix","session","slot","day","page","navigation","rss_bytes","engine_bytes","objects","resources","nodes","orphans","texture_bytes","texture_entries","index_bytes","ranked_maps","prehistory_maps","official_maps","npc","retired"])
	if file.get_length()==0: file.store_csv_line(fields)
	file.seek_end()
	var values:=PackedStringArray()
	for key in fields: values.append(str(sample.get(key,"")))
	file.store_csv_line(values)
	file.close()

func _exit_tree() -> void:
	if _starting!=null: _join_probe()
	_finish(-1)
