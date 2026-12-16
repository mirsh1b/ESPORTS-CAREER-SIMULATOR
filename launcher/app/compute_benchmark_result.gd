extends RefCounted
# Comparison of total hybrid workload rates, not GPU-only speed or game FPS.
const PHASES := ["faceit","dm"]
const LABELS := ["FACEIT","DM"]

static func _hold(detail: String,advice: String) -> Dictionary:
	return {"score":0.0,"detail":detail,"advice":advice}

static func _workers(report: Dictionary) -> int:
	var value: Variant = report.get("workers")
	if not (value is int or value is float) or not is_finite(float(value)) or float(value)<1.0 or float(value)>1000000.0 or float(value)!=floorf(float(value)): return 0
	return int(value)

# Launcher's report validator has already checked finite rates and counts.
static func compare(cpu: Dictionary,hybrid: Dictionary) -> Dictionary:
	if cpu.get("mode")!="cpu" or hybrid.get("mode")!="cuda" or _workers(cpu)==0 or _workers(cpu)!=_workers(hybrid):
		return _hold("CPU + CUDA · несопоставимые прогоны","CPU Stable · условия сравнения не совпали")
	var cpu_rows: Dictionary = cpu["results"]
	var hybrid_rows: Dictionary = hybrid["results"]
	var ratios: Array[float] = []
	var shares: Array[float] = []
	for key in PHASES:
		var baseline: Dictionary = cpu_rows[key]
		var measured: Dictionary = hybrid_rows[key]
		if baseline["reference_sha256"]!=measured["reference_sha256"] or float(baseline["mismatch"])>0.0 or float(measured["mismatch"])>0.0 or bool(baseline.get("quarantined",false)) or bool(measured.get("quarantined",false)):
			return _hold("CPU + CUDA · точность не подтверждена","CPU Stable · проверка точности CUDA не пройдена")
		var ratio := float(measured["per_second"])/maxf(0.001,float(baseline["per_second"]))
		if not is_finite(ratio) or ratio<=0.0:
			return _hold("CPU + CUDA · несопоставимые прогоны","CPU Stable · результат сравнения некорректен")
		ratios.append(ratio)
		# This is the fraction of results accepted in the measured interval.
		# Warmup, shadow work, and CPU fallback aren't GPU results.
		shares.append(float(measured["gpu_jobs"])/float(measured["jobs"])*100.0)
	if shares[0]==0.0 and shares[1]==0.0:
		return _hold("CPU + CUDA · нет принятых результатов GPU","CPU Stable · GPU не дал принятых результатов ни в FACEIT, ни в DM")
	if shares[0]==0.0 or shares[1]==0.0:
		var measured := 0 if shares[0]>0.0 else 1
		var fallback := 1-measured
		return _hold(
			"CPU + CUDA · только %s принял результаты GPU"%LABELS[measured],
			"%s %+.0f%% в гибриде · GPU %.1f%% задач / %s: только CPU · общего вывода нет"%[LABELS[measured],(ratios[measured]-1.0)*100.0,shares[measured],LABELS[fallback]]
		)
	var score := sqrt(ratios[0]*ratios[1])
	if not is_finite(score) or score<=0.0:
		return _hold("CPU + CUDA · несопоставимые прогоны","CPU Stable · результат сравнения некорректен")
	var recommend := "CUDA Beta" if score>=1.08 and minf(ratios[0],ratios[1])>=0.95 else "CPU Stable"
	return {
		"score":score,"detail":"",
		"advice":"%s · FACEIT %+.0f%% / DM %+.0f%% · GPU %.1f%% / %.1f%% задач"%[recommend,(ratios[0]-1.0)*100.0,(ratios[1]-1.0)*100.0,shares[0],shares[1]]
	}
