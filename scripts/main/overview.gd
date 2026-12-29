extends RefCounted

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _cyber_dashboard():
	if not scene.cyber_dashboard_checked:
		scene.cyber_dashboard_checked = true
		var candidate: Script = ResourceLoader.load("res://scripts/cyber_dashboard.gd","Script") as Script
		if candidate != null and candidate.can_instantiate():
			scene.cyber_dashboard_script = candidate
		else:
			push_warning("Optional NEON dashboard could not compile; using the recovery overview.")
	return scene.cyber_dashboard_script

func _build_overview(startup: SceneTree=null) -> void:
	# A live room can leave its contextual strip mounted up to navigation.
	# Restore the current family before the wide home skin binds the buttons.
	var current_scope := scene.clock_controls.clock_speed_scope()
	for toggle in scene.clock_toggle_buttons:
		if is_instance_valid(toggle) and toggle.is_inside_tree() and not toggle.is_queued_for_deletion():
			scene.clock_controls.mount_clock_speed_scope(toggle,current_scope)
	scene.overview_complete=false
	await preload("res://scripts/browser_start_page.gd").build(scene,scene.page_container,startup)
	if not is_instance_valid(scene): return
	scene.overview_complete=scene.page_container.get_child_count()>0

func _showing_faceit_archive() -> bool:
	return scene.active_page=="FACEIT" and scene.has_meta("faceit_archive_view") and not scene.room_open and not scene.match_busy and not scene.activity_busy and not scene.role_selecting

func _build_faceit() -> void:
	if _showing_faceit_archive():
		load("res://scripts/profile_match_details_ui.gd").build_archive(scene,scene.page_container)
		return
	if scene.role_selecting:
		scene._section_bar("NEGOTIATION",[["ROLES","Роли и позиции","Roles & positions"],["TEAMS","Составы","Teams"]],"ROLES")
		var roles_section: VBoxContainer = scene._section_content("ROLES")
		State.Views.RoleDialog.build(scene, roles_section)
		State.FaceitPortal.room_overview(scene,scene.pending_lobby,true,scene._section_content("TEAMS"))
		scene._finish_sections("ROLES")
		return
	if scene.room_open:
		State.Views.MatchRoomView.build(scene)
		return
	if scene.faceit_login_required or not State.FaceitAccounts.signed_in(scene.career) or scene.faceit_tab=="ACCOUNTS":
		if not scene.faceit_login_required and State.FaceitAccounts.signed_in(scene.career): State.FaceitPortal.header(scene)
		State.FaceitPortal.accounts(scene)
		return
	if scene.faceit_tab=="AVATARS":
		State.FaceitPortal.header(scene)
		State.FaceitPortal.avatars(scene)
		return
	if scene.faceit_tab=="MATCHES":
		State.FaceitPortal.match_history(scene)
		return
	if scene.faceit_tab=="LFG":
		load("res://scripts/link_sections.gd").lfg(scene,scene.page_container)
		return
	if scene.faceit_tab=="REPORTS":
		State.Views.FaceitUI.moderation_center(scene,scene.page_container)
		return
	State.FaceitPortal.dashboard(scene)

func _build_faceit_party(parent: Control) -> void:
	State.Views.FaceitLobby.party(scene,parent)

func _build_faceit_activity(parent: Control) -> void:
	State.Views.FaceitLobby._queue_activity(scene,parent)

func _build_faceit_queue(parent: Control) -> void:
	State.Views.QueueView.build(scene, parent)

# Re-evaluate the ordinary restrictions at first paint and upon unlock.
# In between, update only a label and the disabled CTA at a committed clock step.
func _refresh_queue_action(initial: bool = false) -> void:
	if not is_instance_valid(scene.find_match_button) or not is_instance_valid(scene.match_status_label): return
	var waiting := scene.find_match_button.has_meta("queue_penalty")
	if not initial and not waiting: return
	var left := State.SharedQueue.cooldown_remaining(scene.career,"you",scene._live_page_stamp()) if not scene.match_busy else 0
	if left>0:
		if waiting and int(scene.find_match_button.get_meta("queue_penalty"))==left: return
		scene.find_match_button.set_meta("queue_penalty",left)
		scene.find_match_button.disabled=true
		scene.find_match_button.text="ПОИСК ЧЕРЕЗ %d МИН"%left
		var note := scene.queue_decline_note if not scene.queue_decline_note.is_empty() else "Матч не принят"
		scene.match_status_label.text="%s · осталось %d игровых мин."%[note,left]
		scene.match_status_label.add_theme_color_override("font_color",State.RED)
		State.InterfaceUI.set_button_hint(scene.find_match_button,scene.match_status_label.text+" На паузе штраф не сокращается.")
		return
	if waiting:
		scene.find_match_button.remove_meta("queue_penalty")
		scene.find_match_button.text=scene._t("FIND MATCH   →")
	scene.queue_decline_note=""
	var searching := scene.match_busy and scene.pending_lobby.is_empty()
	var npc_led := not scene.npc_party_host.is_empty()
	var guest_ready: bool = scene._npc_party_ready()
	var reason := State.Calendar.reason(scene.career,"FACEIT",false,-1,not npc_led,guest_ready)
	var queue_reason: String = scene._t("Finish the current activity first.") if scene.activity_busy else (scene._t("Awaiting match acceptance.") if scene.match_busy and not searching else (scene._t(reason) if not scene.match_busy else ""))
	scene.find_match_button.disabled = scene.queue_cancel_pending or scene.activity_busy or (scene.match_busy and not searching) or (not scene.match_busy and not reason.is_empty())
	if not scene.match_busy and State.PartySessions.break_wait_possible(scene.career,scene.party_ids):
		scene.find_match_button.disabled = true
		if queue_reason.is_empty(): queue_reason = State.FaceitPortal.words(scene,"A teammate is away. Wait or remove the unavailable slot.","Напарник отошёл. Дождись его или убери из группы.")
	if not scene.match_busy and not scene.activity_busy and queue_reason.is_empty():
		var party_reason:=State.FaceitRules.queue_party_reason(scene.career,scene.party_ids)
		if not party_reason.is_empty(): queue_reason=scene._t(party_reason)
		if queue_reason.is_empty() and not scene.party_ids.is_empty():
			var live_ids:=State.FaceitWorld.live_ids(scene.career)
			for id in scene.party_ids:
				if State.Moderation.banned(scene.career,str(id)) or live_ids.has(State.FaceitAccounts.owner_id(str(id))) or not State.FaceitRules.available(scene.career,str(id),int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"])):
					queue_reason="%s · %s"%[str(State.FaceitWorld.profile(scene.career,str(id)).get("name",id)),scene._t(State.FaceitRules.presence(scene.career,str(id)))]
					break
		if not queue_reason.is_empty(): scene.find_match_button.disabled=true
	if npc_led and not scene.match_busy:
		scene.find_match_button.text="ЖДЁМ КАПИТАНА" if guest_ready else "ПОИСК ЗАПУСКАЕТ КАПИТАН"
		scene.find_match_button.disabled=true
		if not guest_ready:
			queue_reason="Нажми «Готов» в группе, когда захочешь играть. Подтверждение не снимает паузу."
		elif queue_reason.is_empty(): queue_reason="Ты готов. Капитан начнёт поиск, когда группа будет готова и игровое время идёт."
	State.InterfaceUI.set_button_hint(scene.find_match_button,queue_reason)
	var status := State.InterfaceUI.event_text(scene.match_status,scene.ui_language) if not scene.match_status.is_empty() else "Готов к поиску матча"
	if scene.find_match_button.disabled and not queue_reason.is_empty(): status=queue_reason
	scene.match_status_label.text=status
	scene.match_status_label.add_theme_color_override("font_color",State.RED if scene.find_match_button.disabled and not scene.match_busy else State.TEXT)
