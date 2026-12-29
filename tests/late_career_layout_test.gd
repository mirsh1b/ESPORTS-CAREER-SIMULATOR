extends SceneTree
const Generations = preload("res://scripts/npc_generations.gd")
const Bio = preload("res://scripts/player_bio.gd")
const UI = preload("res://scripts/interface_ui.gd")
var game: Control
var overflow: Array = []
var screens := 0

func _initialize() -> void:
	call_deferred("_run")

func settle() -> void:
	for i in range(4):
		await process_frame
	await create_timer(0.06).timeout

func press(id: String) -> void:
	var b := game.find_child(id,true,false) as Button
	assert(is_instance_valid(b) and not b.disabled and b.is_visible_in_tree(),"Unavailable button: "+id)
	b.pressed.emit()
	await settle()

func measure(name: String,shot: bool=false) -> void:
	await settle()
	var scroll := game.get("page_scroll") as ScrollContainer
	var bar := scroll.get_v_scroll_bar()
	var vertical := bar.visible
	var extra := maxi(0,ceili(bar.max_value-bar.page)) if vertical else 0
	var horizontal := scroll.get_h_scroll_bar().visible
	var box := game.get("page_container") as Control
	var defects := UI.layout_defects(box)
	screens+=1
	print("LATE LAYOUT ",root.size.x,"x",root.size.y," ",name," | extra=",extra," | horizontal=",horizontal," | labels=",defects.size())
	if vertical or horizontal or not defects.is_empty():
		overflow.append("%s %s: %dpx, horizontal=%s, labels=%d"%[str(root.size),name,extra,str(horizontal),defects.size()])
	if shot and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/late-%d-%s.png"%[root.size.x,name])==OK)

func visit(page: String) -> void:
	game.call("_open_career_page",page)
	await settle()
	assert(game.get("active_page")==page)

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://late_ui_%d" % Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var file := FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"LateLayoutProbe","elo":1550,"day":100}))
	file.close()
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as Control
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene=menu
	var deadline := Time.get_ticks_msec()+30000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline: await process_frame
	assert(bool(menu.get("menu_boot_complete")))
	menu.call("_open_slot",1)
	deadline=Time.get_ticks_msec()+120000
	while current_scene==menu and Time.get_ticks_msec()<deadline: await process_frame
	assert(current_scene!=menu and current_scene!=null)
	game=current_scene as Control
	assert(bool(game.get("startup_complete")))
	await preload("res://tests/career_computer.gd").enter(self)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1280,720)
	var c: Dictionary=game.get("career")

	game.set("clock_running",false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
	# A populated day-3654 fixture checks layout capacity, not a simulated career.
	c["day"]=3654
	var gen := Generations.state(c)
	for i in range(130):
		var id := "npc_%04d"%(8000+i)
		gen["retired"][id]={"id":id,"name":"Archive %04d"%i,"elo":1500+i,"retired_day":3650-i}
	var history: Array = []
	for i in range(100):
		history.append({"day":3654-i,"activity":"TRAINING","start":"09:00","end":"10:00","detail":"Record %03d"%i})
	c["calendar"]["history"]=history
	var longest := ""
	var longest_id := ""
	for p in c.get("faceit_players",[]):
		var id := str(p["id"])
		var desc := str(Bio.describe({"id":id},"ru").get("text",""))
		if desc.length()>longest.length():
			longest=desc
			longest_id=id
	for size in [Vector2i(1280,720),Vector2i(1600,900)]:
		root.size=size
		await settle()
		await visit("SCENE")
		await press("PageSection_GENERATIONS")
		var archive := game.find_child("RetiredPlayerArchive",true,false) as ItemList
		var forward := game.find_child("RetiredNext",true,false) as Button
		assert(archive!=null and forward!=null)
		var seen := {}
		while true:
			for i in range(archive.item_count):
				seen[archive.get_item_metadata(i)]=true
			if forward.disabled: break
			forward.pressed.emit()
			await process_frame
		assert(seen.size()==130,"Archived players must all remain reachable")
		await measure("retired-archive",true)
		await visit("CALENDAR")
		await press("PageSection_HISTORY")
		var pager = game.find_child("CalendarActivityHistory",true,false)
		assert(pager!=null and pager.body.get_child_count()==100)
		var reached := {}
		for index in range(pager.page_count):
			pager.select_page(index)
			await process_frame
			for row in pager.body.get_children():
				if row.is_visible_in_tree(): reached[row.get_instance_id()]=true
		assert(reached.size()==100,"Every retained activity must be reachable")
		print("LATE REACHABILITY: ",root.size," 130 retired profiles / 100 activities")
		await measure("calendar-history",true)
		for page in ["OVERVIEW","TRAINING","CAREER","SOCIAL","CALENDAR","SCENE","AWARDS","ROSTER"]:
			await visit(page)
			var sections: Dictionary = game.get("page_section_buttons")
			for key in sections.keys():
				var btn := sections.get(key) as Button
				if is_instance_valid(btn) and btn.is_visible_in_tree() and not btn.disabled:
					btn.pressed.emit()
					await measure(page.to_lower()+"-"+str(key).to_lower())
					if page=="TRAINING":
						var scroll := game.get("page_scroll") as ScrollContainer
						assert(not scroll.get_v_scroll_bar().visible and not scroll.get_h_scroll_bar().visible,"Training section must fit: "+str(key))
						if key=="SESSIONS":
							var focus_tabs := game.find_child("TrainingFocusTabs",true,false) as TabContainer
							var drills := {}
							for index in range(focus_tabs.get_tab_count() if focus_tabs!=null else 1):
								if focus_tabs!=null: focus_tabs.current_tab=index
								await measure("training-focus-%d"%index,true)
								assert(not scroll.get_v_scroll_bar().visible and not scroll.get_h_scroll_bar().visible)
								for button in game.find_children("TrainingStart_*","Button",true,false):
									if button.is_visible_in_tree(): drills[button.name]=true
							assert(drills.size()==6,"Every training action must remain visible on a page")
						if key=="SKILLS":
							var skill_tabs := game.find_child("TrainingSkillTabs",true,false) as TabContainer
							var groups := {}
							for index in range(skill_tabs.get_tab_count() if skill_tabs!=null else 1):
								if skill_tabs!=null: skill_tabs.current_tab=index
								await measure("training-skill-%d"%index,true)
								assert(not scroll.get_v_scroll_bar().visible and not scroll.get_h_scroll_bar().visible,"Skill subpage must fit")
								for group in game.find_children("TrainingSkillGroup_*","VBoxContainer",true,false):
									if group.is_visible_in_tree(): groups[group.name]=true
							assert(groups.size()==3,"All skill groups must remain reachable")
						if key=="ROLES":
							var role_pager = game.find_child("TrainingRoleList",true,false)
							assert(role_pager!=null)
							var role_rows := {}
							for index in range(role_pager.page_count):
								role_pager.select_page(index)
								await measure("training-role-%d"%index,true)
								assert(not scroll.get_v_scroll_bar().visible and not scroll.get_h_scroll_bar().visible)
								for row in role_pager.body.get_children():
									if row.is_visible_in_tree(): role_rows[row.get_instance_id()]=true
							assert(role_rows.size()==5,"Every role action must remain reachable")
			if sections.is_empty():
				var tabs := game.find_child("CyberOverview" if page=="OVERVIEW" else "AnnualAwardsTabs",true,false) as TabContainer
				if tabs!=null and page in ["OVERVIEW","AWARDS"]:
					for index in range(tabs.get_tab_count()):
						tabs.current_tab=index
						await measure(page.to_lower()+"-"+str(index),true)
				else: await measure(page.to_lower())
		assert(not longest_id.is_empty())
		game.call("_open_profile",longest_id)
		await settle()
		for tab in ["ATTRIBUTES","FACEIT","CAREER","SOCIAL"]:
			game.call("_set_profile_tab",tab)
			await settle()
			var views := game.find_child("Profile"+tab+"ViewTabs",true,false) as TabContainer
			if views==null: continue
			for index in range(views.get_tab_count()):
				views.current_tab=index
				await measure("profile-"+tab.to_lower()+"-"+str(index),true)
				var label := game.find_child("PlayerBiography",true,false) as Label
				if label!=null and label.is_visible_in_tree():
					assert(str(label.get_meta("full_text",label.text))==longest)
					var pages: PackedStringArray = label.get_meta("text_pages",PackedStringArray([label.text]))
					assert("".join(pages)==longest)
	print("LATE AUDIT: ",screens," screens; ",overflow.size()," layout findings; 130 archive records; 100 activity records; longest biography ",longest.length()," chars")
	for issue in overflow: print("LATE REMAINING ",issue)
	print("PASS late-career data reachability and layout inventory")
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot",1))
	quit()
