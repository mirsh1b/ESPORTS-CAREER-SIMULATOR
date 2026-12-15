extends SceneTree

# Native path: menu > resume test slot > HLTV > Career > Progress. The
# variant changes assertions, never the clicks, viewport or sampling.
const Layout=preload("res://scripts/interface_ui.gd")
const OUT="res://test-output/ui-progress"
const SIZE_DESKTOP:=Vector2i(1920,1080)
const SIZE_LAPTOP:=Vector2i(1280,720)
const LOGICAL_WIDE:=Vector2i(1680,900) # Leave room for the real HLTV sidebar.
const LOGICAL_NARROW:=Vector2i(530,900)
const SAMPLES:=20
var game: Control
var scroll: ScrollContainer
var body: Control
var graphical:=false
var strict:=false
var mounts:=0
var checks: Array[Dictionary]=[]
var samples: Array[Dictionary]=[]
var shots: Array[Dictionary]=[]

func _initialize() -> void:
	call_deferred("_run")

func _frame() -> void:
	await process_frame
	if graphical: await RenderingServer.frame_post_draw

func _settle(count: int=4) -> void:
	for _i in range(count): await _frame()

func _need(ok: bool,what: String) -> bool:
	if not ok:
		push_error("UI_PROGRESS_FATAL "+what)
		quit(1)
	return ok

func _button(host: Node,id: String) -> Button:
	return host.find_child(id,true,false) as Button

func _click(host: Node,id: String) -> bool:
	var b:=_button(host,id)
	if not _need(is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled,"Unavailable "+id): return false
	b.pressed.emit()
	return true

func _card(tier: String) -> Control:
	return body.find_child("ScoutReport_"+tier,true,false) as Control

func _nodes() -> Dictionary:
	var desk:=body.get_node_or_null("CareerContractsDesk") as Control
	var progress:=body.find_child("CareerProgressGroup",true,false) as Control
	var scouts:=body.find_child("CyberScouts",true,false) as Control
	var t3:=_card("T3")
	var t2:=_card("T2")
	var t1:=_card("T1")
	var details:=body.find_child("ScoutFactors_T3",true,false) as Control
	var toggle:=_button(body,"ScoutToggle_T3")
	if [desk,progress,scouts,t3,t2,t1,details,toggle].has(null): return {}
	return {"desk":desk,"progress":progress,"scouts":scouts,"t3":t3,"t2":t2,"t1":t1,"details":details,"toggle":toggle}

func _geometry() -> Dictionary:
	var n:=_nodes()
	if n.is_empty(): return {}
	var t3: Control=n["t3"]
	var t2: Control=n["t2"]
	var t1: Control=n["t1"]
	var desk: Control=n["desk"]
	var progress: Control=n["progress"]
	var scouts: Control=n["scouts"]
	var details: Control=n["details"]
	var toggle: Button=n["toggle"]
	var visible:=root.get_visible_rect().size
	var workspace:=Layout.workspace_size(game).x
	var stacked:=t3.get_global_rect().end.y<=t2.get_global_rect().position.y+1.0 and t2.get_global_rect().end.y<=t1.get_global_rect().position.y+1.0
	var hbar:=scroll.get_h_scroll_bar()
	var x_overflow:=maxf(0.0,hbar.max_value-hbar.page) if hbar.visible else 0.0
	return {"window":[root.size.x,root.size.y],"viewport":[roundi(visible.x),roundi(visible.y)],
		"workspace_width":roundi(workspace),"page_scroll_width":roundi(scroll.size.x),
		"page_width":roundi(body.size.x),"progress_min_width":roundi(progress.get_combined_minimum_size().x),
		"scout_min_width":roundi(scouts.get_combined_minimum_size().x),"horizontal_overflow":roundi(x_overflow),
		"stacked":stacked,"expected_stacked":workspace<1280.0,"three_cards":t3.is_visible_in_tree() and t2.is_visible_in_tree() and t1.is_visible_in_tree(),
		"desk_id":desk.get_instance_id(),"toggle_id":toggle.get_instance_id(),"details":details.is_visible_in_tree()}

func _fit_ok(g: Dictionary) -> bool:
	return not g.is_empty() and bool(g["three_cards"]) and int(g["horizontal_overflow"])<=1 and bool(g["stacked"])==bool(g["expected_stacked"])

func _timed_resize(size: Vector2i,stage: String,index: int) -> Dictionary:
	var started:=Time.get_ticks_usec()
	var before_mounts:=mounts
	var before:=_geometry()
	root.size=size
	var last: Dictionary={}
	var current: Dictionary={}
	var stable:=0
	var max_frame_us:=0
	var frame_started:=started
	var settled:=false
	var logical:=not stage.begins_with("native-")
	while Time.get_ticks_usec()-started<1600000:
		await _frame()
		var tick:=Time.get_ticks_usec()
		max_frame_us=maxi(max_frame_us,tick-frame_started)
		frame_started=tick
		current=_geometry()
		var at_target: bool=not current.is_empty() and current["window"]==[size.x,size.y] and (not logical or current["viewport"]==[size.x,size.y])
		if at_target and current==last:
			stable+=1
			if stable>=2:
				settled=true
				break
		else:
			stable=0
		last=current
	var status:="settled" if settled else "timeout"
	var row:={"stage":stage,"sample":index,"target":[size.x,size.y],"status":status,
		"settle_us":Time.get_ticks_usec()-started,"longest_frame_us":max_frame_us,
		"desk_mounts":mounts-before_mounts,"fit_ok":_fit_ok(current),"geometry":current,
		"same_desk":not current.is_empty() and before.get("desk_id")==current["desk_id"]}
	samples.append(row)
	print("UI_PROGRESS_SAMPLE ",JSON.stringify(row))
	return row

func _shot(key: String) -> bool:
	if not graphical: return true
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if not _need(image!=null and not image.is_empty() and image.get_width()>300 and image.get_height()>300,"No game pixels "+key): return false
	var colors:={}
	for j in range(18):
		for i in range(18):
			colors[image.get_pixel(floori((i+0.5)*image.get_width()/18.0),floori((j+0.5)*image.get_height()/18.0)).to_html()]=true
	if not _need(colors.size()>=16,"Blank or unreadable game capture "+key): return false
	var filename:=key+".png"
	var path:=OUT.path_join(filename)
	if not _need(image.save_png(path)==OK,"PNG write "+key): return false
	shots.append({"file":filename,"width":image.get_width(),"height":image.get_height(),"colors":colors.size(),"sha256":FileAccess.get_sha256(path)})
	return true

func _keyboard_toggle() -> void:
	var toggle:=_button(body,"ScoutToggle_T3")
	toggle.grab_focus()
	var press:=InputEventKey.new()
	press.keycode=KEY_ENTER
	press.physical_keycode=KEY_ENTER
	press.pressed=true
	root.push_input(press)
	var release:=InputEventKey.new()
	release.keycode=KEY_ENTER
	release.physical_keycode=KEY_ENTER
	root.push_input(release)
	await _settle(2)

func _configure_menu(menu: Node,folder: String) -> bool:
	var settings:=folder.path_join("settings.cfg")
	var cfg:=ConfigFile.new()
	cfg.set_value("settings","mode",0)
	cfg.set_value("settings","resolution",2)
	cfg.set_value("settings","vsync",false)
	cfg.set_value("settings","fps",0)
	cfg.set_value("settings","volume",0)
	menu.set("settings_path",settings)
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	return cfg.save(settings)==OK

func _run() -> void:
	strict=OS.get_cmdline_user_args().has("--expect-retained")
	graphical=DisplayServer.get_name()!="headless"
	if not _need(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))==OK,"Output directory"): return
	var saves:=root.get_node("SaveManager")
	var folder:="user://ui_progress_probe_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	if not _need(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK,"Isolated slot directory"): return
	var f:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	if not _need(f!=null,"Isolated slot write"): return
	f.store_string(JSON.stringify({"player_name":"UiProgressProbe","elo":1550,"day":12}))
	f.close()
	var packed:=load("res://scenes/menu.tscn") as PackedScene
	if not _need(packed!=null,"Menu scene load"): return
	var menu:=packed.instantiate() as Control
	if not _need(_configure_menu(menu,folder),"Synthetic windowed settings"): return
	root.add_child(menu)
	current_scene=menu
	var deadline:=Time.get_ticks_msec()+30000
	while menu.get("menu_boot_complete")!=true and Time.get_ticks_msec()<deadline: await process_frame
	if not _need(menu.get("menu_boot_complete")==true,"Menu startup"): return
	await _settle()
	if not _click(menu,"HomeSaveSlots"): return
	var slot_wait:=Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<slot_wait:
		var resume:=_button(menu,"MenuLoadSlot1")
		if is_instance_valid(resume) and not resume.disabled and resume.is_visible_in_tree(): break
		await _frame()
	if not _click(menu,"MenuLoadSlot1"): return
	deadline=Time.get_ticks_msec()+120000
	while current_scene==menu and Time.get_ticks_msec()<deadline: await process_frame
	if not _need(current_scene!=menu and current_scene!=null,"Menu did not load slot"): return
	game=current_scene as Control
	if not _need(game.get("startup_complete")==true and game.scene_file_path=="res://scenes/main.tscn","Career startup"): return
	game.set("clock_running",false)
	var career: Dictionary=game.get("career")
	var initial_day:=int(career.get("day",0))
	var initial_elo:=int(career.get("elo",-1))
	var initial_minute:=int(career.get("calendar",{}).get("minute",-1))
	var initial_matches:=int(career.get("matches",0))
	if not _need(str(career.get("player_name",""))=="UiProgressProbe" and initial_day==12 and initial_elo==1550,"Wrong save"): return
	root.mode=Window.MODE_WINDOWED
	root.size=SIZE_DESKTOP
	var initial_scale_size:=root.content_scale_size
	var initial_scale_mode:=root.content_scale_mode
	var initial_scale_aspect:=root.content_scale_aspect
	var initial_scale_factor:=root.content_scale_factor
	if not _need(initial_scale_size==Vector2i(2133,1200) and is_equal_approx(initial_scale_factor,1.0),"Unexpected shipping scale"): return
	var browser:=game.get("browser_shell") as Control
	if not _need(is_instance_valid(browser),"Career browser missing"): return
	browser.call("open_site","scene")
	await _settle()
	if not _click(game,"CareerNavCAREER"): return
	await _settle()
	if not _click(game,"CareerTabPROGRESS"): return
	await _settle()
	scroll=game.get("page_scroll") as ScrollContainer
	body=game.get("page_container") as Control
	if not _need(game.get("active_page")=="CAREER" and not _nodes().is_empty(),"Career > Progress missing"): return
	body.child_entered_tree.connect(func(n: Node):
		if n.name=="CareerContractsDesk": mounts+=1)
	for size in [SIZE_DESKTOP,SIZE_LAPTOP]:
		var stage:="native-%dx%d"%[size.x,size.y]
		var result:=await _timed_resize(size,stage,0)
		if not _need(result["status"]=="settled","Requested physical resolution did not settle: "+stage): return
		var issues:=Layout.layout_defects(body)
		checks.append({"stage":stage,"fit":bool(result["fit_ok"]),"settled":result["status"]=="settled","defects":issues})
		if not await _shot(stage): return
	if not _need(root.content_scale_size==initial_scale_size and root.content_scale_mode==initial_scale_mode and root.content_scale_aspect==initial_scale_aspect and root.content_scale_factor==initial_scale_factor,"Shipping scale changed"): return
	# Deliberate logical stress, separate from the shipping-size screenshots.
	# 1680 leaves >=1280 workspace width with the real career sidebar; 1460
	# is also measured explicitly since it may already be stacked.
	root.content_scale_size=Vector2i.ZERO
	root.size=LOGICAL_WIDE
	await _settle()
	var is_wide:=_geometry()
	if not _need(not is_wide.is_empty() and not bool(is_wide["expected_stacked"]),"Stress precondition did not reach wide Scout layout"): return
	for i in range(SAMPLES+2):
		var target:=LOGICAL_NARROW if i%2==0 else LOGICAL_WIDE
		var stage:="warmup" if i<2 else "logical-sweep"
		var resize:=await _timed_resize(target,stage,i-2)
		if not _need(resize["status"]=="settled","Target logical size did not settle"): return
	var reported_wide:=await _timed_resize(Vector2i(1460,900),"reported-1460",0)
	var reported_narrow:=await _timed_resize(LOGICAL_NARROW,"reported-530",0)
	if not _need(reported_wide["status"]=="settled" and reported_narrow["status"]=="settled","Could not observe 1460→530 in the real viewport"): return
	if not await _shot("logical-530"): return
	await _timed_resize(LOGICAL_WIDE,"focus-prepare",0)
	await _keyboard_toggle()
	var open_state:=_geometry()
	if not _need(bool(open_state.get("details",false)),"Keyboard could not expand Scout details"): return
	var toggle:=_button(body,"ScoutToggle_T3")
	var focused: bool=root.gui_get_focus_owner()==toggle
	var button_case:=await _timed_resize(LOGICAL_NARROW,"focus-button",0)
	var button_end:=_geometry()
	checks.append({"stage":"focus-button","fit":bool(button_case["fit_ok"]),"settled":button_case["status"]=="settled",
		"same_desk":bool(button_case["same_desk"]),"retained_focus":focused and is_instance_valid(toggle) and root.gui_get_focus_owner()==toggle,
		"details":bool(button_end.get("details",false)),"defects":Layout.layout_defects(body)})
	if not await _shot("logical-530-keyboard"): return
	await _timed_resize(LOGICAL_WIDE,"focus-edit-prepare",0)
	var address:=browser.get("address") as LineEdit
	if not _need(is_instance_valid(address),"Browser address editor missing"): return
	address.text="локальный ui-probe"
	address.grab_focus()
	await _settle(2)
	if not _need(root.gui_get_focus_owner()==address,"Editor focus precondition"): return
	var edit_case:=await _timed_resize(LOGICAL_NARROW,"focus-editor",0)
	checks.append({"stage":"focus-editor","fit":bool(edit_case["fit_ok"]),"settled":edit_case["status"]=="settled",
		"same_desk":bool(edit_case["same_desk"]),"retained_focus":root.gui_get_focus_owner()==address and address.text=="локальный ui-probe",
		"defects":Layout.layout_defects(body)})
	if not await _shot("logical-530-editor"): return
	var no_clock_change: bool=int(career.get("day",0))==initial_day and int(career.get("elo",-1))==initial_elo and int(career.get("calendar",{}).get("minute",-1))==initial_minute and int(career.get("matches",0))==initial_matches
	var passed:=no_clock_change
	if strict:
		for check in checks:
			passed=passed and bool(check["fit"]) and bool(check["settled"]) and check["defects"].is_empty()
			passed=passed and bool(check.get("same_desk",true)) and bool(check.get("retained_focus",true)) and bool(check.get("details",true))
		for sample in samples:
			if sample["stage"]=="logical-sweep":
				passed=passed and sample["status"]=="settled" and bool(sample["fit_ok"]) and int(sample["desk_mounts"])==0
	var report:={"mode":"candidate" if strict else "baseline observation", "passed":passed,"clock_unchanged":no_clock_change,"scene":game.scene_file_path,
		"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),"graphics":graphical,
		"renderer":RenderingServer.get_current_rendering_method() if graphical else "n/a","fps_limit":Engine.max_fps,
		"video_adapter":{"driver":RenderingServer.get_current_rendering_driver_name() if graphical else "n/a",
			"name":RenderingServer.get_video_adapter_name() if graphical else "",
			"vendor":RenderingServer.get_video_adapter_vendor() if graphical else "",
			"api_version":RenderingServer.get_video_adapter_api_version() if graphical else ""},
		"scale_size":[initial_scale_size.x,initial_scale_size.y],"scale_factor":initial_scale_factor,
		"checks":checks,"samples":samples,"screenshots":shots}
	var output:=FileAccess.open(OUT.path_join("probe.json"),FileAccess.WRITE)
	if not _need(output!=null,"Probe report write"): return
	output.store_string(JSON.stringify(report,"\t")+"\n")
	output.close()
	print("UI_PROGRESS_RESULT ",JSON.stringify({"passed":passed,"checks":checks,"clock_unchanged":no_clock_change,"graphics":graphical}))
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	var music:=root.get_node_or_null("Soundtrack")
	if is_instance_valid(music): music.call("shutdown")
	quit(0 if passed else 1)
