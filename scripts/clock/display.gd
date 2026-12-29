extends RefCounted

const PlayerMail = preload("res://scripts/player_mail.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Challenges=preload("res://scripts/faceit_ui/challenges.gd")
const Views = preload("res://scripts/career_ui/views.gd")

var ui: Control


func _init(scene: Control) -> void:
	ui = scene


func refresh_clock(refresh_faceit_population: bool=true) -> void:
	# An incompletely initialized career is not a running clock.
	if ui.career.is_empty() or not ui.career.has("day"):
		return
	var s := Calendar.state(ui.career)
	var navigation_locked: bool = ui.match_busy or ui.activity_busy or ui.planner_running
	for node in ui.nav_buttons.values():
		var nav_button := node as Button
		if is_instance_valid(nav_button):
			var disabled: bool = navigation_locked and not ui.planner_running
			if nav_button.disabled!=disabled: nav_button.disabled=disabled
	if ui.active_page=="MENU" and is_instance_valid(ui.page_container):
		var return_button := ui.page_container.find_child("SettingsReturnToMenu",true,false) as Button
		var exit_locked: bool = navigation_locked or ui.clock_step_active or ui.closing_career or ui.close_requested or ui._close_save_failed
		if is_instance_valid(return_button) and return_button.disabled!=exit_locked:
			return_button.disabled=exit_locked
	ui._refresh_calendar_dashboard(s,ui.morning_start_stamp<0)
	ui._refresh_strain_meters()
	if ui.active_page=="CS_UPDATES" and int(ui.get_meta("cs_updates_day",-1))!=int(ui.career.get("day",1)):
		ui.set_meta("cs_updates_day",int(ui.career.get("day",1)))
		ui._refresh_cs_updates.call_deferred()
	ui._refresh_time_controls()
	ui._refresh_planner_controls()
	ui._refresh_match_friend_buttons()
	if ui.active_page=="FACEIT" and refresh_faceit_population:
		Views.FaceitLobby.refresh_online(ui)
	if ui.active_page in ["FACEIT","SOCIAL","AIM"]:
		Challenges.refresh_duel_challenges(ui)
	# Share a fresh count immediately before both badges are drawn.
	var unread := PlayerMail.unread(ui.career)
	var mail_nav := ui.nav_buttons.get("INBOX") as Button
	if is_instance_valid(mail_nav):
		var mail_caption := ("ПОЧТА") + (" · %d" % unread if unread>0 else "")
		if mail_nav.text!=mail_caption: mail_nav.text=mail_caption
	if is_instance_valid(ui.browser_shell):
		ui.browser_shell.refresh_status(unread)

	if ui.active_page == "AIM" and is_instance_valid(ui.page_container):
		var aim_energy := ui.page_container.find_child("AimEnergy",true,false) as Label
		if is_instance_valid(aim_energy):
			var aim_energy_caption: String = ("Энергия %d/100") % int(s["energy"])
			if aim_energy.text!=aim_energy_caption: aim_energy.text=aim_energy_caption
		# The live HUD paints its progress from the same committed round.
		# Its 3D subtree contains neither an idle queue nor a cash countdown.
		if ui.aim_live_session.is_empty(): Views.AimUI.refresh_duel_queue(ui)
		Views.AimUI.refresh_cups(ui)


func refresh_sleep_progress_ui() -> void:
	# The continuous minute presenter already owns both real clock labels.
	# Don't repeat its paint at the boundary of each outer slice.
	if ui.career.is_empty() or not ui.career.has("day"):
		return
	var s := Calendar.state(ui.career)
	if ui.morning_start_stamp<0:
		# A standalone status refresh has no animated owner to paint it.
		var minute := int(s["minute"])
		ui.clock_controls.refresh_global_time_status(minute,ui._playing_room(),minute>=Calendar.NIGHT or minute<Calendar.MORNING)
	ui._refresh_calendar_dashboard(s,ui.morning_start_stamp<0)
	ui._refresh_strain_meters()
	if ui.active_page=="CS_UPDATES" and int(ui.get_meta("cs_updates_day",-1))!=int(ui.career.get("day",1)):
		ui.set_meta("cs_updates_day",int(ui.career.get("day",1)))
		ui._refresh_cs_updates.call_deferred()
	if is_instance_valid(ui.browser_shell):
		ui.browser_shell.refresh_status()
	if ui.active_page=="AIM" and is_instance_valid(ui.page_container):
		var aim_energy := ui.page_container.find_child("AimEnergy",true,false) as Label
		if is_instance_valid(aim_energy):
			var aim_energy_caption: String = ("Энергия %d/100") % int(s["energy"])
			if aim_energy.text!=aim_energy_caption: aim_energy.text=aim_energy_caption
		var aim_progress := ui.page_container.find_child("AimLiveProgress",true,false) as ProgressBar
		if is_instance_valid(aim_progress):
			var aim_progress_value: float = float(ui.activity_progress)
			if aim_progress.value!=aim_progress_value: aim_progress.value=aim_progress_value
		Views.AimUI.refresh_duel_queue(ui)
		Views.AimUI.refresh_cups(ui)
