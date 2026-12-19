extends CanvasLayer
const TextReadability = preload("res://scripts/ui_text_readability.gd")
## Optional diagnostics. Hardware counters are never replaced with estimated FPS-based load.
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const MUTED := Color("91a0b7")
const WHITE := Color("edf4ff")
const CYAN := Color("62d8ef")
const GREEN := Color("63e1ac")
const AMBER := Color("f6c36b")
const RED := Color("ff8190")
const FRAME_WINDOW_US := 2000000
var panel: PanelContainer
var fps_value: Label
var fps_detail: Label
var values: Dictionary = {}
var meters: Dictionary = {}
var cpu_previous := PackedInt64Array()
var sample_due := 0.0
var fps_sample_us := 0
var fps_draws := 0
var probe: Dictionary = {}
var probe_kind := ""
var probe_age := 0.0
var probe_output := PackedByteArray()
var peak_observed_ram:=0
var frame_last_us := -1
var frame_peak_ms := 0.0
var frame_peak_due := 0

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	panel.hide()
	RenderingServer.frame_post_draw.connect(_on_frame_drawn)
	set_process(false)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F3 or event.physical_keycode == KEY_F3):
		get_viewport().set_input_as_handled()
		panel.visible = not panel.visible
		set_process(panel.visible)
		# A new F3 session must not display the previous session's peak.
		frame_last_us = -1
		frame_peak_ms = 0.0
		frame_peak_due = 0
		values["ПИК КАДРА"].text = "—"
		if panel.visible:
			cpu_previous.clear()
			sample_due = 0.0
			fps_sample_us = Time.get_ticks_usec()
			fps_draws = 0
			fps_value.text = "—"
			fps_detail.text = "FPS"
			_set_metric("CPU", -1.0)
			_set_metric("GPU", -1.0)
			values["ОЗУ"].text = "—"
		else:
			_stop_probe()

func _style(bg: Color, radius: int, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(1)
	s.border_color = border
	return s

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", maxi(TextReadability.CAPTION, size))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _build() -> void:
	panel = PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -388
	panel.offset_right = -18
	panel.offset_top = 18
	panel.offset_bottom = 18
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_END
	var skin := _style(Color(0.035, 0.055, 0.09, 0.96), 10, Color("34485d"))
	skin.shadow_color = Color(0, 0, 0, 0.35)
	skin.shadow_size = 6
	skin.content_margin_left = 14
	skin.content_margin_right = 14
	skin.content_margin_top = 10
	skin.content_margin_bottom = 11
	panel.add_theme_stylebox_override("panel", skin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	panel.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var title := _label("ПРОИЗВОДИТЕЛЬНОСТЬ", 13, MUTED)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_label("F3", 12, CYAN))
	var fps_row := HBoxContainer.new()
	fps_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	body.add_child(fps_row)
	fps_value = _label("—", 38, GREEN)
	fps_row.add_child(fps_value)
	fps_detail = _label("FPS", 13, MUTED)
	fps_detail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fps_row.add_child(fps_detail)
	var separator := HSeparator.new()
	body.add_child(separator)
	_add_metric(body, "CPU", "система", CYAN, true)
	_add_metric(body, "GPU", "система", GREEN, true)
	_add_metric(body, "ОЗУ", "игра", AMBER, false)
	_add_metric(body, "ПИК ОЗУ", "наблюд.", AMBER, false)
	_add_metric(body, "ПИК КАДРА", "2 сек.", AMBER, false)
	_add_metric(body, "ПОТОКИ", "пул", CYAN, false)
	_add_metric(body, "ОЧЕРЕДЬ", "задачи", CYAN, false)
	_add_metric(body, "СИСТЕМЫ", "в работе", CYAN, false)
	_add_metric(body, "УЗЛЫ", "сцена", CYAN, false)
	_add_metric(body, "РЕСУРСЫ", "", CYAN, false)
	_add_metric(body, "СИРОТЫ", "вне дерева", AMBER, false)
	_ignore_mouse(panel)

func _ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)

func _add_metric(parent: VBoxContainer, key: String, scope: String, accent: Color, has_meter: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	parent.add_child(row)
	row.add_child(_label(key, 15, accent))
	var caption := _label(scope, 12, MUTED)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var value := _label("—", 15, WHITE)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	values[key] = value
	if has_meter:
		var meter := ProgressBar.new()
		meter.show_percentage = false
		meter.custom_minimum_size.y = 6
		meter.add_theme_stylebox_override("background", _style(Color("253246"), 2))
		meter.add_theme_stylebox_override("fill", _style(accent, 2))
		parent.add_child(meter)
		meters[key] = meter

func _set_metric(key: String, value: float) -> void:
	var valid := is_finite(value) and value >= 0.0
	var amount := clampf(value, 0.0, 100.0) if valid else 0.0
	values[key].text = "%d%%" % roundi(amount) if valid else "—"
	meters[key].value = amount

func _set_ram(bytes: int) -> void:
	values["ОЗУ"].text = ("%.2f ГиБ" % (float(bytes) / 1073741824.0)) if bytes >= 0 else "—"
	if bytes>=0: peak_observed_ram=maxi(peak_observed_ram,bytes)
	values["ПИК ОЗУ"].text="%.2f ГиБ"%(float(peak_observed_ram)/1073741824.0) if peak_observed_ram>0 else "—"

func _on_frame_drawn() -> void:
	# MAX may service several worker completions between two actual draws.
	if not panel.visible: return
	fps_draws+=1
	var now := Time.get_ticks_usec()
	if frame_last_us < 0:
		# Anchor at the first draw, not halfway through input.
		frame_peak_due = now + FRAME_WINDOW_US
	else:
		frame_peak_ms = maxf(frame_peak_ms,float(now-frame_last_us)/1000.0)
		if now >= frame_peak_due:
			values["ПИК КАДРА"].text = "%.1f мс"%frame_peak_ms
			frame_peak_ms = 0.0
			frame_peak_due = now + FRAME_WINDOW_US
	frame_last_us = now

func _process(delta: float) -> void:
	var now:=Time.get_ticks_usec()
	if now-fps_sample_us>=400000:
		var fps := roundi(fps_draws*1000000.0/(now-fps_sample_us))
		fps_draws=0
		fps_sample_us=now
		fps_value.text = str(fps)
		fps_value.add_theme_color_override("font_color", GREEN if fps >= 60 else (AMBER if fps >= 30 else RED))
		fps_detail.text = "FPS  /  ≈%.1f мс" % (1000.0 / fps) if fps > 0 else "FPS"
		var compute:=Scheduler.metrics()
		values["ПОТОКИ"].text="%d/%d"%[int(compute["active_workers"]),int(compute["capacity"])]
		values["ОЧЕРЕДЬ"].text=str(compute["queued_jobs"])
		# Assigned pool slots, not fabricated hardware utilization. The OS CPU
		# counter above remains the authority for actual system load.
		var details: PackedStringArray=[]
		var assigned: Dictionary=compute.get("workers_by_job",{})
		for job in assigned:
			var name:=str(job)
			var short_name:="LIVE" if name.contains("LIVE") else "DM" if name.contains("DM ") else "AIM" if name.contains("AIM") else "ЭКО" if name.contains("economy") else "ТРЕН" if name.contains("training") else "МАТЧИ"
			if not short_name in details: details.append(short_name)
		values["СИСТЕМЫ"].text=" · ".join(details) if not details.is_empty() else "—"
	if not probe.is_empty():
		probe_age += delta
		_poll_probe()
	sample_due -= delta
	if sample_due <= 0.0:
		sample_due = 1.0 if OS.get_name() == "Linux" else 5.0
		values["УЗЛЫ"].text=str(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		values["РЕСУРСЫ"].text=str(int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)))
		values["СИРОТЫ"].text=str(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))) if OS.is_debug_build() else "—"
		if OS.get_name() == "Linux":
			_sample_linux()
		elif OS.get_name() == "Windows" and probe.is_empty():
			_sample_windows()

func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	# procfs reports a zero file size; read actual lines instead.
	var lines := PackedStringArray()
	for i in range(128):
		var line := file.get_line()
		if file.eof_reached() and line.is_empty():
			break
		lines.append(line)
		if file.eof_reached():
			break
	return "\n".join(lines)

func _sample_linux() -> void:
	var line := _read("/proc/stat").get_slice("\n", 0).split(" ", false)
	if line.size() >= 9 and line[0] == "cpu":
		var total := 0
		for i in range(1, 9):
			total += int(line[i])
		var idle := int(line[4]) + int(line[5])
		if cpu_previous.size() == 2 and total > cpu_previous[0]:
			_set_metric("CPU", 100.0 * (1.0 - float(idle - cpu_previous[1]) / float(total - cpu_previous[0])))
		cpu_previous = PackedInt64Array([total, idle])
	for row in _read("/proc/self/status").split("\n"):
		if row.begins_with("VmRSS:"):
			_set_ram(int(row.trim_prefix("VmRSS:").strip_edges().get_slice(" ", 0)) * 1024)
			break
	if RenderingServer.get_video_adapter_name().to_lower().contains("llvmpipe"):
		_set_metric("GPU", -1.0)
		return
	var busy := -1.0
	for card in DirAccess.get_directories_at("/sys/class/drm"):
		var text := _read("/sys/class/drm/" + card + "/device/gpu_busy_percent").strip_edges()
		if text.is_valid_float():
			busy = maxf(busy, text.to_float())
	if busy >= 0.0:
		_set_metric("GPU", busy)
	elif probe.is_empty() and FileAccess.file_exists("/usr/bin/nvidia-smi"):
		_start_probe("/usr/bin/nvidia-smi", ["--query-gpu=utilization.gpu", "--format=csv,noheader,nounits"], "nvidia")

func _sample_windows() -> void:
	var exe := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	if not FileAccess.file_exists(exe):
		return
	var command := "$ErrorActionPreference='Stop'; $c=-1; $g=-1; $r=-1; "
	command += "try {$r=(Get-Process -Id %d).WorkingSet64} catch {}; " % OS.get_process_id()
	command += "try {$c=(Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter \"Name='_Total'\" -OperationTimeoutSec 2).PercentProcessorTime} catch {}; "
	command += "try {$e=@(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -OperationTimeoutSec 2); if($e.Count -gt 0){$g=0; $eng=@{}; foreach($v in $e){$k=$v.Name -replace '^pid_\\d+_',''; $eng[$k]=[double]$eng[$k]+[double]$v.UtilizationPercentage}; foreach($v in $eng.Values){$g=[Math]::Max($g,$v)}}} catch {}; "
	command += "@{cpu=$c;gpu=$g;ram=$r}|ConvertTo-Json -Compress"
	_start_probe(exe, ["-NoLogo", "-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-Command", command], "windows")

func _start_probe(exe: String, args: PackedStringArray, kind: String) -> void:
	probe = OS.execute_with_pipe(exe, args, false)
	probe_kind = kind
	probe_age = 0.0
	probe_output.clear()

func _poll_probe() -> void:
	var pid := int(probe.get("pid", -1))
	if pid > 0 and OS.is_process_running(pid):
		if probe_age > 8.0:
			if probe_kind == "windows":
				_set_metric("CPU", -1.0)
				_set_ram(-1)
			_stop_probe()
			_set_metric("GPU", -1.0)
		return
	# Both probe commands have bounded, small stdout. Read after exit only.
	var pipe: FileAccess = probe.get("stdio")
	if pipe != null: probe_output.append_array(pipe.get_buffer(4096))
	var output := probe_output.get_string_from_utf8().strip_edges()
	if probe_kind == "windows":
		var data = JSON.parse_string(output) if not output.is_empty() else null
		_set_metric("CPU", float(data.get("cpu", -1)) if data is Dictionary else -1.0)
		_set_metric("GPU", float(data.get("gpu", -1)) if data is Dictionary else -1.0)
		_set_ram(int(data.get("ram", -1)) if data is Dictionary else -1)
	else:
		var busy := -1.0
		for line in output.split("\n"):
			if line.strip_edges().is_valid_float():
				busy = maxf(busy, line.strip_edges().to_float())
		_set_metric("GPU", busy)
	probe.clear()
	probe_output.clear()

func _stop_probe() -> void:
	var pid := int(probe.get("pid", -1))
	if pid > 0 and OS.is_process_running(pid):
		OS.kill(pid)
	probe.clear()
	probe_output.clear()

func _exit_tree() -> void:
	_stop_probe()
