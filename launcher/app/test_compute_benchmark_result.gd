extends SceneTree
# Exercise the launcher labels/bars without _ready(), login, device probes,
# subprocesses, a display, or user:// data. All benchmark reports are synthetic.
var _launcher: Variant
var _panel: AcceptDialog
var _gpu_label: Label
var _advice: Label
var _cpu: ProgressBar
var _gpu: ProgressBar

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool,detail: String) -> bool:
	if not ok:
		push_error("LAB_GPU_DIAG FAIL: "+detail)
		quit(1)
	return ok

func _child(node: Node,name: String) -> void:
	node.name=name
	_panel.add_child(node)

func _row(waves: int,batch: int,accepted: int,phase: String) -> Dictionary:
	var jobs := batch*waves
	return {
		"reference_sha256":("a" if phase=="faceit" else "b").repeat(64),
		"per_second":float(jobs)/12.0,
		"events_per_second":float(jobs*650)/12.0 if phase=="dm" else 0.0,
		"batch_size":batch,"jobs":jobs,"gpu_jobs":accepted,"p95_ms":8.0,
		"mismatch":0,"quarantined":false
	}

func _report(mode: String,faceit_waves: int,dm_waves: int,faceit_accepted: int,dm_accepted: int) -> Dictionary:
	return {
		"protocol":1,"state":"done","mode":mode,"workers":7,
		"results":{
			"faceit":_row(faceit_waves,256,faceit_accepted,"faceit"),
			"dm":_row(dm_waves,64,dm_accepted,"dm")
		}
	}

func _show(hybrid: Dictionary) -> void:
	_launcher.bench_cuda=hybrid
	_launcher._bench_render()

func _run() -> void:
	var script: Variant = load("res://launcher.gd")
	if not _require(script is GDScript and script.can_instantiate(),"launcher parser/load"): return
	_launcher=script.new()
	_panel=AcceptDialog.new()
	_panel.name="CudaComputeMode"
	_launcher.add_child(_panel)
	_child(Button.new(),"RunComputeBenchmark")
	_child(ProgressBar.new(),"BenchmarkProgress")
	_child(Label.new(),"BenchmarkStage")
	_child(Label.new(),"BenchmarkCPU")
	_gpu_label=Label.new()
	_child(_gpu_label,"BenchmarkCUDA")
	_advice=Label.new()
	_child(_advice,"BenchmarkAdvice")
	_cpu=ProgressBar.new()
	_child(_cpu,"BenchmarkCPUBar")
	_gpu=ProgressBar.new()
	_child(_gpu,"BenchmarkCUDABar")
	_launcher.bench_cpu=_report("cpu",120,120,0,0)
	_launcher.bench_progress=1.0

	# Measured rates look 12.5% and 10% higher. Neither used any accepted GPU result.
	_show(_report("cuda",135,132,0,0))
	if not _require(_gpu.value==0.0 and _cpu.value==100.0,"CPU fallback must not score a CUDA bar"): return
	if not _require("нет принятых результатов GPU" in _gpu_label.text and not "%" in _advice.text and not "CUDA Beta" in _advice.text,"fallback must not claim GPU gains"): return
	print("LAB_GPU_DIAG ZERO ",_gpu_label.text," | ",_advice.text)

	_show(_report("cuda",135,132,0,80*64))
	if not _require(_gpu.value==0.0 and "DM +" in _advice.text and "FACEIT: только CPU" in _advice.text and not "FACEIT +" in _advice.text and not "CUDA Beta" in _advice.text,"DM alone is not an end-to-end CUDA verdict"): return
	print("LAB_GPU_DIAG PARTIAL_DM ",_advice.text)
	_show(_report("cuda",135,132,80*256,0))
	if not _require(_gpu.value==0.0 and "FACEIT +" in _advice.text and "DM: только CPU" in _advice.text and not "DM +" in _advice.text and not "CUDA Beta" in _advice.text,"FACEIT alone is not an end-to-end CUDA verdict"): return
	print("LAB_GPU_DIAG PARTIAL_FACEIT ",_advice.text)

	var both := _report("cuda",135,132,80*256,80*64)
	_show(both)
	if not _require(_gpu.value>_cpu.value and "CUDA Beta" in _advice.text and _gpu_label.text.begins_with("CPU + CUDA"),"clean two-phase hybrid comparison"): return
	print("LAB_GPU_DIAG BOTH ",_advice.text)
	_show(_report("cuda",135,110,80*256,80*64))
	if not _require(_advice.text.begins_with("CPU Stable") and "DM -" in _advice.text,"existing per-workload speed gate"): return

	var mismatch: Dictionary = both.duplicate(true)
	mismatch["results"]["dm"]["reference_sha256"]="f".repeat(64)
	_show(mismatch)
	if not _require(_gpu.value==0.0 and "точности CUDA" in _advice.text,"reference mismatch must suppress comparison"): return
	var quarantined: Dictionary = both.duplicate(true)
	quarantined["results"]["faceit"]["quarantined"]=true
	_show(quarantined)
	if not _require(_gpu.value==0.0 and "точности CUDA" in _advice.text,"quarantine must suppress comparison"): return
	var native_mismatch: Dictionary = both.duplicate(true)
	native_mismatch["results"]["dm"]["mismatch"]=1
	_show(native_mismatch)
	if not _require(_gpu.value==0.0 and "точности CUDA" in _advice.text,"native mismatch must suppress comparison"): return
	var concurrency: Dictionary = both.duplicate(true)
	concurrency["workers"]=8
	_show(concurrency)
	if not _require(_gpu.value==0.0 and "условия сравнения не совпали" in _advice.text,"nonmatching CPU worker budget must suppress comparison"): return
	_launcher.bench_message="Проверочный статус лаунчера"
	_show(both)
	if not _require(_advice.text==_launcher.bench_message,"launcher error/status precedence unchanged"): return

	_launcher.free()
	print("LAB_GPU_DIAG PASS")
	quit(0)
