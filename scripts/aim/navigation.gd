extends RefCounted

const FaceitWorld = preload("res://scripts/faceit_world.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Views = preload("res://scripts/career_ui/views.gd")

var ui: Control


func _init(scene: Control) -> void:
	ui = scene


func open_platform_profile(id: String) -> void:
	if ui.career.is_empty() or id.is_empty() or id.begins_with("npc_alt_"): return
	var p := FaceitWorld.profile(ui.career,id)
	if p.is_empty() or bool(p.get("is_alias",false)): return
	if ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting:
		ui._preview_profile(id)
		return
	if ui.active_page=="AIM" and ui.aim_tab=="PROFILES" and str(ui.get_meta("aim_platform_profile","you"))==id: return
	if ui.active_page=="AIM" and ui.aim_tab!="PROFILES":
		if ui.has_meta("character_platform_return_AIM"): ui.remove_meta("character_platform_return_AIM")
		ui.set_meta("aim_profile_return",ui.aim_tab)
		ui.set_meta("aim_profile_return_scroll",ui.page_scroll.scroll_vertical if is_instance_valid(ui.page_scroll) else 0)
	ui._remember_character_platform("AIM",id)
	ui.faceit_workspace=false
	ui.faceit_login_required=false
	ui.set_meta("aim_platform_profile",id)
	ui.set_meta("platform_transition","AIM")
	ui.aim_tab="PROFILES"
	ui._show_page("AIM")
	if is_instance_valid(ui.page_scroll): ui.page_scroll.set_deferred("scroll_vertical",0)


func back_from_platform_profile() -> void:
	if ui.active_page!="AIM" or ui.aim_tab!="PROFILES" or ui.match_busy or ui.activity_busy or ui.planner_running: return
	var id := str(ui.get_meta("aim_platform_profile","you"))
	if ui._return_from_character_platform("AIM",id): return
	var tab := str(ui.get_meta("aim_profile_return","LADDER"))
	var scroll: int = int(ui.get_meta("aim_profile_return_scroll",0))
	if ui.has_meta("aim_profile_return"): ui.remove_meta("aim_profile_return")
	if ui.has_meta("aim_profile_return_scroll"): ui.remove_meta("aim_profile_return_scroll")
	switch_tab(tab if tab!="PROFILES" else "LADDER")
	if is_instance_valid(ui.page_scroll): ui.page_scroll.set_deferred("scroll_vertical",scroll)


func switch_tab(tab: String) -> void:
	if ui.match_busy or ui.activity_busy or not tab in ["DUELS","CUPS","HISTORY","LADDER","MONTHLY","PROFILES"]:
		return
	if tab=="PROFILES" and ui.aim_tab!="PROFILES":
		open_platform_profile("you")
		return
	ui.aim_tab = tab
	ui.page_scroll.set_deferred("scroll_vertical",0)
	ui._show_page("AIM")


func close() -> void:
	if ui.match_busy or ui.activity_busy:
		return
	if is_instance_valid(ui.browser_shell):
		ui.browser_shell.leave_aim()
	else:
		ui._show_page(ui.aim_return_page if ui.aim_return_page != "AIM" else "OVERVIEW")


func refresh_history() -> void:
	var started := Time.get_ticks_usec()
	if not Views.AimUI.refresh_history(ui):
		ui._show_page("AIM")
		return
	if is_instance_valid(ui.browser_shell): ui.browser_shell.observe()
	ui._note_ui_stall("aim_history_navigation",started)


func filter_history(index: int) -> void:
	var filters := ["ALL","RIFLE","PISTOL","AWP"]
	if index < 0 or index >= filters.size():
		return
	ui.aim_history_filter = filters[index]
	ui.aim_history_index = -1
	ui.aim_history_page = 0
	refresh_history()


func pick_history(index: int) -> void:
	ui.aim_history_index = index
	refresh_history()


func history_turn(delta: int) -> void:
	ui.aim_history_page = maxi(0,ui.aim_history_page+delta)
	ui.aim_history_index = -1
	refresh_history()


func select_mode(index: int) -> void:
	if ui.match_busy or ui.activity_busy or index < 0 or index >= Aim.MODES.size():
		return
	# Only the skill preview and cash duels use a manual mode.
	ui.aim_mode = Aim.MODES[index]
	ui.aim_notice = ""
	ui._show_page("AIM")
