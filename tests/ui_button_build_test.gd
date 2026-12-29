extends SceneTree

const UI = preload("res://scripts/interface_ui.gd")
const Faceit = preload("res://scripts/faceit_portal/kit.gd")
const Career = preload("res://scripts/cyber_design.gd")
const PAGES := ["FACEIT","OVERVIEW","TRAINING","CLUBS"]
const STATES := ["normal","hover","pressed","hover_pressed","focus","disabled"]
var phase := "local"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="): phase=arg.trim_prefix("--phase=")
	_run.call_deferred()

func _decorate(button: Button, page: String, primary: bool) -> void:
	if page=="FACEIT":
		Faceit.decorate_button(null,button,primary)
	else:
		Career.action(button,primary,Career.page_accent(page),page)

# Reproduce the old two-pass result using independent local overrides.
func _reference(button: Button, page: String, primary: bool) -> void:
	var accent := Career.page_accent(page)
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	var pressed: StyleBoxFlat
	if page=="FACEIT":
		accent=Faceit.ORANGE
		normal=Faceit._native_surface(Color("#ff712e") if primary else Color("#242831"),Color("#ff915a") if primary else Color("#393f4a"))
		hover=Faceit._native_surface(Color("#ff905a") if primary else Color("#30333b"),accent)
		pressed=Faceit._native_surface(Color("#ff621f") if primary else Color("#38271e"),accent)
		button.add_theme_stylebox_override("disabled",Faceit._native_surface(Color("#1b1e24"),Color("#30343e")))
	else:
		var raised := Career.page_raised(page)
		var edge := Career.page_edge(page)
		if Career.is_hltv(page):
			normal=Career.Portal.surface(Color("#236293") if primary else raised,Career.Portal.SKY if primary else Career.Portal.EDGE,6)
			hover=Career.Portal.surface(Color("#337bb0") if primary else Color("#375874"),Career.Portal.SKY,6)
		else:
			var radius := 7 if page=="TRAINING" else 5
			normal=UI.surface(accent.darkened(0.64) if primary else raised,accent.darkened(0.28) if primary else edge,radius)
			if primary: normal.border_width_bottom=2
			hover=UI.surface(accent.darkened(0.51) if primary else raised.lerp(accent,0.16),accent,radius)
			hover.shadow_color=Color.TRANSPARENT
		pressed=normal.duplicate() as StyleBoxFlat
		pressed.bg_color=accent.darkened(0.60)
		pressed.border_color=accent
		pressed.border_width_bottom=2
		button.add_theme_stylebox_override("disabled",UI.surface(Career.page_panel(page),edge.darkened(0.25),5))
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",pressed)
	UI.SurfaceDetails.action(button,accent)

func _check(page: String, primary: bool, mode: int) -> void:
	var expected := Button.new()
	var actual := Button.new()
	for button in [expected,actual]:
		if mode!=0: button.text="Играть"
		if mode==2: button.icon=GradientTexture1D.new()
	_reference(expected,page,primary)
	_decorate(actual,page,primary)
	var seen := []
	for key in STATES:
		var a := expected.get_theme_stylebox(key)
		var b := actual.get_theme_stylebox(key)
		assert(b is StyleBoxFlat and b not in seen)
		seen.append(b)
		assert(a.get_minimum_size()==b.get_minimum_size() and a.get_meta_list()==b.get_meta_list())
		for property in a.get_property_list():
			if int(property.usage)&PROPERTY_USAGE_STORAGE:
				assert(a.get(property.name)==b.get(property.name),"%s %s %s" % [page,key,property.name])
	expected.free()
	actual.free()

func _queue() -> void:
	var screen := Control.new()
	root.add_child(screen)
	var controls: Array[Label]=[]
	for i in 1000:
		var label := Label.new()
		label.add_theme_font_size_override("font_size",8)
		screen.add_child(label)
		controls.append(label)
	var driver := UI.TextReadability.new()
	screen.add_child(driver)
	var before := OS.get_static_memory_usage()
	for label in controls: driver._on_node_added(label)
	print("UI_BENCH phase=",phase," pending_nodes=",driver._pending.size()," queue_bytes=",OS.get_static_memory_usage()-before)
	controls[0].free()
	controls[1].reparent(root)
	await process_frame
	assert(driver._pending.is_empty())
	assert(controls[1].get_theme_font_size("font_size")==8)
	assert(controls[2].get_theme_font_size("font_size")>=UI.TextReadability.CAPTION)
	controls[1].free()
	screen.free()

func _run() -> void:
	for page in PAGES:
		for primary in [false,true]:
			for mode in 3: _check(page,primary,mode)
		var samples: Array[int]=[]
		for run in 9:
			var buttons: Array[Button]=[]
			var start := Time.get_ticks_usec()
			for i in 100:
				var button := Button.new()
				button.text="Играть"
				_decorate(button,page,i%2==0)
				buttons.append(button)
			samples.append(Time.get_ticks_usec()-start)
			for button in buttons: button.free()
		samples.sort()
		print("UI_BENCH phase=",phase," page=",page," buttons=100 median_us=",samples[4])
	await _queue()
	print("PASS: button states, independent resources and delayed typography")
	quit()
