extends RefCounted

const DMProgress = preload("res://scripts/dm_progress.gd")
const Planner = preload("res://scripts/career_planner.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Views = preload("res://scripts/career_ui/views.gd")

var ui: Control


func _init(scene: Control) -> void:
	ui = scene


# Restore once per career, not during page rebuilds: coach drills and unsaved
# choices must keep working. Planner sessions never set target_minutes.
func restore_dm_setup() -> void:
	var state: Dictionary = ui.career["cybershoke"]
	var candidates: Array = [state.get("last_manual_setup"), state.get("last_session")]
	candidates.append_array(state["history"])
	for entry in candidates:
		if not entry is Dictionary or not entry.has("target_minutes"):
			continue
		var weapon := str(entry.get("weapon",""))
		if weapon not in DM.WEAPONS:
			continue
		var style := str(entry.get("style",""))
		var limit: Variant = entry.get("target_minutes")
		ui.dm_weapon = weapon
		ui.dm_style = style if style in DM.styles(weapon) else "BALANCED"
		var duration := 0
		for allowed in DMProgress.DURATIONS:
			if (limit is int or limit is float) and limit == allowed:
				duration = int(allowed)
				break
		ui.set_meta("dm_target_minutes",duration)
		return


# Remember only a completed step, not a cancelled queue or a zero-minute visit.
# Keep the three fields independent of the capped history and the calendar.
func remember_dm_setup(active: Dictionary) -> void:
	var state: Dictionary = ui.career["cybershoke"]
	var previous: Variant = state.get("last_manual_setup")
	if previous is Dictionary and previous.get("weapon")==active["weapon"] and previous.get("style")==active["style"] and previous.get("target_minutes")==active["target_minutes"]:
		return
	state["last_manual_setup"] = {"weapon":active["weapon"],"style":active["style"],"target_minutes":active["target_minutes"]}


func switch_tab(tab: String) -> void:
	if ui.activity_busy or ui.match_busy or not tab in ["SERVERS","RECORDS","PERSONAL","ANALYTICS","SUBSCRIPTIONS","PROFILES","SEASON","COACH"]:
		return
	ui.dm_tab = tab
	ui.dm_notice = ""
	ui._show_page("CYBERSHOKE")


func open_platform_profile(id: String) -> void:
	if preload("res://scripts/dm_profile_preview.gd").resolve(ui,id).is_empty(): return
	if is_instance_valid(ui.role_choice_window) and ui.role_choice_window.visible: return
	if ui.activity_busy or ui.match_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting:
		preview_dm_profile(id)
		return
	if ui.active_page=="CYBERSHOKE" and ui.dm_tab=="PROFILES" and str(ui.get_meta("dm_platform_profile",""))==id: return
	if ui.active_page=="CYBERSHOKE" and ui.dm_tab!="PROFILES":
		if ui.has_meta("character_platform_return_CYBERSHOKE"): ui.remove_meta("character_platform_return_CYBERSHOKE")
		ui.set_meta("dm_profile_return",ui.dm_tab)
		ui.set_meta("dm_profile_return_scroll",ui.page_scroll.scroll_vertical if is_instance_valid(ui.page_scroll) else 0)
	ui._remember_character_platform("CYBERSHOKE",id)
	ui.faceit_workspace=false
	ui.faceit_login_required=false
	ui.set_meta("dm_platform_profile",id)
	ui.set_meta("platform_transition","CYBERSHOKE")
	switch_tab("PROFILES")
	if is_instance_valid(ui.page_scroll): ui.page_scroll.set_deferred("scroll_vertical",0)


func back_from_platform_profile() -> void:
	if ui.active_page!="CYBERSHOKE" or ui.dm_tab!="PROFILES" or ui.activity_busy or ui.match_busy or ui.planner_running or ui.dm_waiting: return
	if ui._return_from_character_platform("CYBERSHOKE",str(ui.get_meta("dm_platform_profile","you"))): return
	var target := str(ui.get_meta("dm_profile_return","SERVERS"))
	var scroll: int = int(ui.get_meta("dm_profile_return_scroll",0))
	if ui.has_meta("dm_profile_return"): ui.remove_meta("dm_profile_return")
	if ui.has_meta("dm_profile_return_scroll"): ui.remove_meta("dm_profile_return_scroll")
	switch_tab(target)
	if is_instance_valid(ui.page_scroll): ui.page_scroll.set_deferred("scroll_vertical",scroll)


# Live DM must not be left just to inspect another participant.
func preview_dm_profile(id: String) -> void:
	preload("res://scripts/dm_profile_preview.gd").open(ui,id)


func can_browse_servers() -> bool:
	if ui.match_busy or ui.close_requested or ui.closing_career: return false
	if not ui.activity_busy: return true
	# The queue uses dm_server as its destination. Only a settled live
	# visit in the roster view may use that control to browse other maps.
	if not ui.dm_session.roster_mode or ui.dm_waiting or not ui._dm_clock_available(): return false
	var active: Dictionary = ui.career.get("cybershoke",{}).get("session",{})
	return active.has("live_ticks") and not bool(active.get("spent",false)) and not DMProgress.target_reached(active)


func select(index: int) -> void:
	if index<0 or index>=DM.MAPS.size() or index==ui.dm_server or not can_browse_servers(): return
	if ui.activity_busy:
		Views.DMUI.preview_server(ui,index)
		return
	ui.dm_server = index
	ui.dm_notice = ""
	ui._show_page("CYBERSHOKE")


func weapon_changed(index: int) -> void:
	if ui.dm_waiting or index<0 or index>=DM.WEAPONS.size():
		return
	ui.dm_weapon = str(DM.WEAPONS[index])
	if not ui.dm_style in DM.styles(ui.dm_weapon):
		ui.dm_style = "BALANCED"
	DM.change_loadout(ui.career,ui.dm_weapon,ui.dm_style)
	var picker := ui.page_container.find_child("DMStyle",true,false) as OptionButton
	if is_instance_valid(picker):
		picker.clear()
		var styles := DM.styles(ui.dm_weapon)
		for option in styles:
			picker.add_item(Views.DMUI.style_name(ui,str(option)))
		picker.select(styles.find(ui.dm_style))
	Views.DMUI.refresh(ui)


func style_changed(index: int) -> void:
	var styles := DM.styles(ui.dm_weapon)
	if ui.dm_waiting or index<0 or index>=styles.size():
		return
	ui.dm_style = str(styles[index])
	DM.change_loadout(ui.career,ui.dm_weapon,ui.dm_style)
	Views.DMUI.refresh(ui)


func buy(plan: String) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running:
		return
	if DM.buy(ui.career,plan):
		ui.dm_notice = "Подписка активирована"
		if not SaveManager.stage_career(ui.career):
			ui.dm_notice = "Ошибка сохранения"
	else:
		ui.dm_notice = "Недостаточно средств или тариф недоступен"
	ui._show_page("CYBERSHOKE")


func alerts(enabled: bool) -> void:
	if ui.activity_busy or ui.match_busy or DM.tier(ui.career)!="ELITE":
		return
	DM.state(ui.career)["pro_alerts"] = enabled
	if not SaveManager.stage_career(ui.career):
		ui.dm_notice = "Ошибка сохранения"
