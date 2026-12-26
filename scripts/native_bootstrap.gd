extends Node
# Payload is part of the authenticated game pack, never downloaded at runtime.
# Only load our exact build, and never trust a previously extracted DLL blindly.
const PAYLOAD := "res://generated/native_runtime/"
const Cuda = preload("res://scripts/cuda_hybrid.gd")
const CudaDevice = preload("res://scripts/cuda_device_select.gd")
var _cuda_frame_at := 0
var _cuda_sample_at := 0
var _cuda_log_at := 0
var _cuda_slow_frames := 0
var _cuda_frames := 0
var _cuda_pressure := false
const SUPPORTED_ENGINE_BUILDS := {
	"4.8.stable.official.6b1d9928d": [4, 8, 0, "6b1d9928d"]
}

func _init() -> void:
	TranslationServer.set_locale("ru")
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" and args.size()==3 and args[0]=="--ftl-benchmark" and args[1] in ["cpu","cuda"]:
		OS.set_environment("NR_CUDA_MODE","off" if args[1]=="cpu" else "hybrid-experimental")
		OS.set_environment("NR_CUDA_LOG","0")
	if not FileAccess.file_exists(PAYLOAD+"manifest.json"): return
	if OS.has_environment("NR_DISABLE_NATIVE") and OS.get_environment("NR_DISABLE_NATIVE")=="1": return
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(PAYLOAD+"manifest.json"))
	if not manifest is Dictionary: return
	var engine := str(manifest.get("engine",""))
	if not SUPPORTED_ENGINE_BUILDS.has(engine) or not _engine_matches(engine) or manifest.get("platform","")!=OS.get_name() or not OS.has_feature("x86_64"): return
	var platform := OS.get_name()
	if platform not in ["Linux","Windows"]: return
	var ready := true
	for id in ["core","round"]:
		var class_name_: String = "NRNativeCoreV1" if id=="core" else "NRNativeRoundV1"
		if ClassDB.class_exists(class_name_): continue
		if id=="round" and manifest.get("cuda_experimental",false)==true:
			# A unified package includes both modules. Never load CUDA just
			# because the renderer reports NVIDIA (Optimus can render on Intel).
			var request := OS.get_environment("NR_CUDA_MODE") if OS.has_environment("NR_CUDA_MODE") else str(manifest.get("cuda_default_mode","auto"))
			var loaded := false
			if request in ["auto","shadow","hybrid","hybrid-experimental"] and ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"cuda_driver_probe"):
				var devices: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"cuda_driver_probe")
				var selected: Dictionary=CudaDevice.select(manifest,devices) if devices is PackedFloat64Array else {}
				if not selected.is_empty():
					OS.set_environment("NR_CUDA_DEVICE",str(selected["ordinal"]))
					OS.set_environment("NR_CUDA_MODE","hybrid-experimental" if request=="auto" else request)
					loaded=_load_payload("round",str(manifest.get("round","")),platform)
					if loaded:
						Cuda.initialize()
						if Cuda.mode!=0:
							print("CUDA AUTO: device ",selected["ordinal"]," SM ",selected["cc"]," driver ",selected["driver"]," mode ",Cuda.mode)
						else:
							print("CUDA AUTO: runtime unavailable, using native CPU calculations")
						if Cuda.mode==2:
							if not OS.has_environment("NR_ENABLE_NATIVE_DM"): OS.set_environment("NR_ENABLE_NATIVE_DM","1")
							if not OS.has_environment("NR_CUDA_WAVES"): OS.set_environment("NR_CUDA_WAVES","1")
			if not loaded:
				OS.set_environment("NR_CUDA_MODE","off")
				print("CUDA AUTO: CPU fallback (disabled, unavailable or incompatible device/driver/payload)")
			if not loaded and not ClassDB.class_exists(&"NRNativeRoundV1"):
				loaded=_load_payload("round",str(manifest.get("round_cpu","")),platform,"round_cpu")
			if not loaded and not ClassDB.class_exists(&"NRNativeRoundV1"): ready=false
		elif not _load_payload(id,str(manifest.get(id,"")),platform): ready=false
	if ready and ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_exists(&"NRNativeRoundV1"):
		# Static members may already have initialized while loading the main scene.
		# Switch them only after both libraries are registered.
		var batches=load("res://scripts/simulation_batches.gd")
		batches.available=ClassDB.class_has_method(&"NRNativeCoreV1",&"simulation_batch_v1")
		batches.enabled=batches.available and OS.get_environment("NR_DISABLE_SIM_BATCHES")!="1"
		batches.world=batches.world_supported()
		batches.updates=batches.world and ClassDB.class_has_method(&"NRNativeCoreV1",&"dm_roster_ids_v1") and OS.get_environment("NR_DISABLE_NPC_UPDATES")!="1"
		# Refresh only scripts initialized before registration. Scripts loaded
		# later probe ClassDB themselves. Use the owners of inherited flags.
		var activity = ResourceLoader.get_cached_ref("res://scripts/npc_activity/common.gd")
		if activity!=null:
			activity.native_ranked_enabled=true
			activity.native_daily_enabled=activity._native_daily_supported()
		var attributes = ResourceLoader.get_cached_ref("res://scripts/player_attributes/common.gd")
		if attributes!=null:
			attributes.native_growth_enabled=ClassDB.class_has_method(&"NRNativeCoreV1",&"grow_attributes")
		var training = ResourceLoader.get_cached_ref("res://scripts/npc_training_plan.gd")
		if training!=null: training.native_motivation_enabled=true
		var calendar_time=ResourceLoader.get_cached_ref("res://scripts/life_activity_time.gd")
		if calendar_time!=null: calendar_time.native_queries_enabled=calendar_time.native_available()
		var rounds = ResourceLoader.get_cached_ref("res://scripts/native_faceit_round.gd")
		if rounds!=null: rounds.enabled=true
		# Experimental DM remains off in ordinary releases until parity and
		# performance gates pass on both supported platforms.
		if OS.get_environment("NR_ENABLE_NATIVE_DM")=="1":
			var dm: Script=load("res://scripts/dm_combat_kernel.gd")
			if dm!=null and dm.can_instantiate():
				dm.native_dm_enabled=dm.native_available()
				if dm.native_dm_enabled: print("NATIVE DM EXPERIMENT READY")
		print("NATIVE CORE READY: verified core and round libraries")

func _ready() -> void:
	if DisplayServer.get_name()=="Windows":
		get_tree().root.window_input.connect(_refresh_native_fullscreen_mode)
	Cuda.initialize()
	if Cuda.mode!=0:
		var waves: Script=load("res://scripts/cuda_match_wave.gd")
		if waves!=null: waves.prime()
	set_process(Cuda.mode!=0)
	if Cuda.mode!=0:
		process_mode=Node.PROCESS_MODE_ALWAYS
		_cuda_frame_at=Time.get_ticks_usec()
		_cuda_sample_at=_cuda_frame_at
		_cuda_log_at=_cuda_frame_at
		print("CUDA HYBRID EXPERIMENT MODE: ",Cuda.mode)

func _refresh_native_fullscreen_mode(event: InputEvent) -> void:
	if not event is InputEventKey or not event.is_action_pressed(&"ui_toggle_fullscreen"): return
	var window := get_tree().root
	if not window.fullscreen_shortcut_enabled or not window.has_focus() or window.get_last_exclusive_window()!=window: return
	for popup: Window in window.get_embedded_subwindows():
		if popup.exclusive or not popup.get_flag(Window.FLAG_NO_FOCUS) or not popup.get_flag(Window.FLAG_MOUSE_PASSTHROUGH): return
	var scene := get_tree().current_scene
	if is_instance_valid(scene):
		for child in scene.get_children():
			if child is CanvasLayer and child.visible and child.has_method("popup_centered"): return
	# Godot 4.8 emits this signal before its native Alt+Enter check. Its
	# getter refreshes the cached Window mode after an OS or DisplayServer
	# change. Leave the actual shortcut, focus and saved preset to their owners.
	window.get_mode()

func _process(_delta: float) -> void:
	var now:=Time.get_ticks_usec()
	# Wall frame interval, not GPU utilization inferred from FPS. This is a
	# conservative renderer-latency guard, not a promise of GPU preemption.
	if DisplayServer.get_name()!="headless":
		_cuda_frames+=1
		if now-_cuda_frame_at>25000: _cuda_slow_frames+=1
		if now-_cuda_sample_at>=250000:
			var busy:=_cuda_frames>0 and _cuda_slow_frames*3>=_cuda_frames
			if busy!=_cuda_pressure:
				_cuda_pressure=busy
				Cuda.pressure(busy)
			_cuda_frames=0
			_cuda_slow_frames=0
			_cuda_sample_at=now
	_cuda_frame_at=now
	if OS.get_environment("NR_CUDA_LOG")=="1" and now-_cuda_log_at>=15000000:
		_cuda_log_at=now
		print("CUDA_METRICS ",JSON.stringify(Cuda.metrics()))

func _load_payload(id:String,digest:String,platform:String,source_id:String="") -> bool:
	if digest.length()!=64 or not digest.is_valid_hex_number(false): return false
	var source := PAYLOAD+(id if source_id.is_empty() else source_id)+".bin"
	if not FileAccess.file_exists(source) or FileAccess.get_sha256(source)!=digest: return false
	var root := ProjectSettings.globalize_path("user://native_runtime/"+digest)
	if DirAccess.make_dir_recursive_absolute(root)!=OK: return false
	var binary := root.path_join("nr_"+id+(".dll" if platform=="Windows" else ".so"))
	if not FileAccess.file_exists(binary) or FileAccess.get_sha256(binary)!=digest:
		var temporary := binary+".%d.%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()]
		var out := FileAccess.open(temporary,FileAccess.WRITE)
		if out==null: return false
		out.store_buffer(FileAccess.get_file_as_bytes(source))
		out.close()
		if FileAccess.get_sha256(temporary)!=digest:
			DirAccess.remove_absolute(temporary)
			return false
		if DirAccess.rename_absolute(temporary,binary)!=OK:
			DirAccess.remove_absolute(temporary)
			if not FileAccess.file_exists(binary) or FileAccess.get_sha256(binary)!=digest: return false
	if FileAccess.get_sha256(binary)!=digest: return false
	# Private per-process descriptor: no unverified config file is loaded.
	var descriptor := root.path_join("nr_%s_%d.gdextension"%[id,OS.get_process_id()])
	var config := ConfigFile.new()
	config.set_value("configuration","entry_symbol","nr_native_core_init" if id=="core" else "nr_native_round_init")
	config.set_value("configuration","compatibility_minimum","4.8")
	config.set_value("libraries","windows.x86_64" if platform=="Windows" else "linux.x86_64",binary)
	if config.save(descriptor)!=OK: return false
	var status := GDExtensionManager.load_extension(descriptor)
	return status==GDExtensionManager.LOAD_STATUS_OK or status==GDExtensionManager.LOAD_STATUS_ALREADY_LOADED

func _engine_matches(engine: String) -> bool:
	var expected: Array = SUPPORTED_ENGINE_BUILDS.get(engine, [])
	if expected.size()!=4: return false
	var v:=Engine.get_version_info()
	return int(v.get("major",0))==int(expected[0]) and int(v.get("minor",0))==int(expected[1]) and int(v.get("patch",0))==int(expected[2]) and str(v.get("hash","")).begins_with(str(expected[3]))
