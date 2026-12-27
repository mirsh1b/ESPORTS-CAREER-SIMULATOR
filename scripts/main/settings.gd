extends RefCounted

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _build_menu() -> void:
	scene.shell_topbar.hide()
	scene.page_container.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scene.page_container.get_parent().size_flags_vertical=Control.SIZE_EXPAND_FILL
	var view: Control = State.Views.CareerSettings.new()
	view.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scene.page_container.add_child(view)
	view.open(scene)

func _set_ui_preferences(_language: String, _scale: float, animations: bool, persist: bool = true) -> void:
	# Loading can yield for world generation. Never rebuild a career shell
	# against partially restored data, or compete with startup's own shell.
	if not scene.startup_complete:
		if persist and State.InterfaceUI.save_preferences("ru",State.InterfaceUI.SCALE_DEFAULT,animations,scene.preferences_path)!=OK:
			push_warning("Interface preferences could not be saved.")
		return
	var old_page := scene.active_page
	var old_workspace := scene.faceit_workspace
	scene.ui_language = "ru"
	scene.ui_scale = State.InterfaceUI.SCALE_DEFAULT
	scene.animate_pages = animations
	if persist and State.InterfaceUI.save_preferences(scene.ui_language, scene.ui_scale, scene.animate_pages, scene.preferences_path) != OK:
		push_warning("Interface preferences could not be saved.")
	scene.get_window().content_scale_factor = scene.ui_scale
	# Keep match/dialog state; only replace the two shell controls.
	for child in scene.get_children():
		if child.name == "CareerWorkspace" or child is HBoxContainer or child is ColorRect:
			scene.remove_child(child)
			child.queue_free()
	scene.nav_buttons.clear()
	scene.faceit_workspace = false
	# Build the shared chrome in career style even while FACEIT/AIM is open.
	scene.active_page = "OVERVIEW"
	scene._build_shell()
	scene.faceit_workspace = old_workspace
	scene._show_page(old_page)

func _set_queue_hour(hour: int) -> void:
	if scene.match_busy:
		return
	State.FaceitRules.social(scene.career)["queue_hour"] = clampi(hour, 0, 23)
	_save_faceit_social()

func _set_npc_restriction(id: String, kind: String, enabled: bool) -> void:
	if (scene.match_busy and kind == "blocked") or State.FaceitWorld.profile(scene.career, id).is_empty():
		return
	State.FaceitRules.set_restriction(scene.career, id, kind, enabled)
	if kind == "blocked" and enabled:
		for member in scene.party_ids.duplicate():
			if str(member) == id or State.FaceitAccounts.owner_id(str(member)) == id:
				scene.party_ids.erase(member)
	_save_faceit_social()

func _join_community(name: String) -> void:
	if not scene.match_busy and not scene.activity_busy and State.FaceitRules.join_community(scene.career, name):
		_save_faceit_social()

func _enter_qualification() -> void:
	if not scene.match_busy and not scene.activity_busy and State.FaceitRules.start_qualification(scene.career):
		_save_faceit_social()

func _save_faceit_social(declined_id: String = "") -> void:
	State.PartySessions.sync_idle(scene.career,scene.party_ids,scene.party_idle)
	# Blocking or removing a friend can alter the roster while time is paused.
	# Reconcile before rendering/saving instead of letting the next tick
	# dissolve the entire group or display a stale captain.
	if not scene.npc_party_host.is_empty() and scene.party_ids!=scene.npc_party_host.get("members",[]) and not scene.match_busy:
		scene._prune_guest_party()
		declined_id=""
	var saved: bool = SaveManager.stage_career(scene.career)
	if saved and not declined_id.is_empty() and State.Views.FaceitUI.refresh_declined_request(scene,declined_id):
		if is_instance_valid(scene.browser_shell): scene.browser_shell.refresh_status()
	elif not State.Views.AimUI.refresh_cups(scene): scene._show_page(scene.active_page)
	if not saved:
		scene.page_container.add_child(scene._label("Не удалось сохранить изменения общения. Пока они только в памяти.", 12, State.RED, true))

func _calendar_reason(kind: String) -> String:
	return State.Calendar.reason(scene.career, kind)

func _simulate_remaining() -> void:
	if scene.incident_waiting: return
	if scene.match_busy and scene.room_open and is_instance_valid(scene.room_pause_button):
		scene.room_quick_sim = true
		scene.room_paused = false
		scene._show_page("FACEIT")

func _select_cs_update(tab: String,serial: int) -> void:
	if scene.active_page!="CS_UPDATES" or scene.match_busy or scene.activity_busy or not tab in ["NOTES","META"]: return
	scene.cs_update_tab=tab
	scene.cs_update_serial=maxi(-1,serial)
	scene._show_page("CS_UPDATES")

func _refresh_cs_updates() -> void:
	if scene.active_page=="CS_UPDATES" and not scene.match_busy and not scene.activity_busy:
		scene._show_page("CS_UPDATES")

func _refresh_strain_meters() -> void:
	if not is_instance_valid(scene.calendar_strain_meter) and not is_instance_valid(scene.faceit_strain_meter):
		return
	var condition := State.Form.ensure(scene.career)
	if is_instance_valid(scene.calendar_strain_meter):
		State.RecoveryMeter.refresh(scene,scene.calendar_strain_meter,condition)
	if is_instance_valid(scene.faceit_strain_meter):
		State.RecoveryMeter.refresh(scene,scene.faceit_strain_meter,condition)

func _refresh_clock(refresh_faceit_population: bool=true) -> void:
	scene.clock_display.refresh_clock(refresh_faceit_population)

func _refresh_sleep_progress_ui() -> void:
	scene.clock_display.refresh_sleep_progress_ui()
