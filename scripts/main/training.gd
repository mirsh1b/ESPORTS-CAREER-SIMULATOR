extends Node

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _roster_club_schedule(tag: String,compact: bool) -> void:
	State.Views.TournamentUI.Hub.overview_life(scene,scene.page_container,tag,true,compact)

func _open_retired_archive(archive: ItemList) -> void:
	var selected := archive.get_selected_items()
	if not selected.is_empty():
		scene._open_profile(str(archive.get_item_metadata(selected[0])))

func _living_day() -> void:
	scene._calendar_sleep()

func _training_scope() -> Array:
	return [scene.career.get("day"),State.FaceitAccounts.active_id(scene.career),scene.career.get("matches"),scene.career.get("role_kd_daily_version")]

func _training_page_current() -> bool:
	var sessions:=scene.page_sections.get("SESSIONS") as Control
	return is_instance_valid(sessions) and sessions.get_meta("training_scope",[])==_training_scope()

func _training_clock_revision() -> int:
	var development := State.Attributes.ensure(scene.career)
	# History is archival UI data; exclude it from the live refresh signature.
	var revision_development := development.duplicate()
	revision_development.erase("history_v1")
	revision_development.erase("history_version")
	# player_data returns a new wrapper with the same development reference.
	# Strip only that wrapper field or the full timeline re-enters the hash.
	var role_view:=State.Roles.player_data(scene.career)
	role_view.erase("development")
	var cal:=State.Calendar.state(scene.career)
	return hash([_training_scope(),revision_development,State.Form.ensure(scene.career),role_view,State.DynamicCareer.training_factor(scene.career),State.Calendar.reason(scene.career,"TRAINING"),State.Calendar.reason(scene.career,"REST"),cal["energy"],cal["history"],scene.activity_busy,scene.match_busy,scene.planner_running])

func _training_board_navigate(target: String) -> void:
	match target:
		"AIM","CYBERSHOKE","CALENDAR": scene._open_career_page(target)
		"SESSIONS","CONDITION","SKILLS","ROLES": scene._select_page_section(target)

func _training_board_selected(kind: String) -> void:
	scene.set_meta("training_selected_kind",kind)

func _training_skill_view_changed(days: int,key: String) -> void:
	scene.set_meta("training_skill_period",days)
	scene.set_meta("training_skill_metric",key)

func _training_skill_details(details: VBoxContainer) -> void:
	State.Views.TrainingView.skill_details(scene, details)

func _toggle_training_history(bar: Control,current_roots: Array,historical_roots: Array,historical_day: int) -> void:
	State.Views.TrainingView.toggle_training_history(scene, bar, current_roots, historical_roots, historical_day)

func _tournament_day() -> void:
	scene._calendar_sleep()

# A review suggestion opens the existing focus session without spending time,
# energy or experience. The player explicitly starts the session.
func _open_analysis_training(focus: String) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running or not State.Attributes.FOCUS.has(focus):
		return
	scene.section_preferences["TRAINING"]="SESSIONS"
	scene.set_meta("training_selected_kind",focus)
	scene._open_career_page("TRAINING")
	scene.call_deferred("_focus_analysis_training",focus)

func _open_analysis_dm(report: Dictionary) -> void:
	if scene.clock_step_active:
		if not await scene.clock_idle.await_idle_clock_boundary(): return
	if scene.match_busy or scene.activity_busy or scene.planner_running:
		return
	if not State.DM.start_program(scene.career,report):
		return
	scene._pause_clock(false)
	scene.dm_tab = "SERVERS"
	# Only preset the editable selector. Joining and the session clock remain manual.
	var target := 0
	if scene.career["cybershoke"]["program"].get("status","")=="TRAINING":
		var chosen := int(scene.get_meta("dm_target_minutes",0))
		target = chosen if chosen in State.DMProgress.DURATIONS and chosen>=State.DM.OPENING_REQUIRED and chosen<=State.DM.OPENING_MAX else State.DM.OPENING_MAX
	scene.set_meta("dm_target_minutes",target)
	scene.dm_weapon = "AK-47"
	scene.dm_style = "TAP"
	if not SaveManager.stage_career(scene.career):
		scene.dm_notice = "Ошибка сохранения"
	scene._show_page("CYBERSHOKE")

func _focus_analysis_training(focus: String) -> void:
	if scene.active_page!="TRAINING" or not is_instance_valid(scene.page_container) or not is_instance_valid(scene.page_scroll):
		return
	var board:=scene.page_container.find_child("AimTrainingBoard",true,false)
	if is_instance_valid(board) and is_instance_of(board,State.Views.AimTrainingBoard): board.select_kind(focus)
	var target := scene.page_container.find_child("TrainingSelectedStart",true,false) as Control
	if not is_instance_valid(target):
		target=scene.page_container.find_child("TrainingStart_"+focus.replace(" ","_"),true,false) as Control
	if is_instance_valid(target) and target.is_visible_in_tree():
		scene.page_scroll.ensure_control_visible(target)

func _train(category: String) -> void:
	if not await scene._await_player_boundary(): return
	if scene.clock_step_active:
		if not await scene.clock_idle.await_idle_clock_boundary(): return
	if scene.aim_cups.booking_prompt(State.Calendar.TRAIN_MINUTES,Callable(scene,"_train").bind(category)): return
	if scene.match_busy or scene.activity_busy or not State.Attributes.FOCUS.has(category) or float(State.Attributes.progress_state(State.Attributes.ensure(scene.career))["used"]) >= State.Attributes.DAILY_PRACTICE_LIMIT - 0.00001 or not State.Calendar.begin(scene.career, "TRAINING"):
		return
	var start := State.Calendar.stamp(scene.career)
	await scene._timed_activity("TRAINING", State.Calendar.TRAIN_MINUTES)
	State.CareerProgress.apply_training(scene.career,category)
	State.Calendar.record(scene.career, "TRAINING", start, category)
	scene._finish_activity()
