extends RefCounted

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

# A matchroom action is bound to the displayed account ID, never a nickname.
# Keep the current room/scoreboard alive when clicking social controls.
func _match_friend_available() -> bool:
	return State.FaceitAccounts.signed_in(scene.career) and not scene.activity_busy and not scene.planner_running and (not scene.match_busy or scene._playing_room())

func _add_match_friend_action(parent: Control, id: String) -> void:
	if id.is_empty() or id == "you":
		return
	var button: Button = scene._button("ADD FRIEND", Callable(scene,"_match_friend_action").bind(id), false)
	button.name = "MatchFriend_" + id
	button.set_meta("match_friend_id", id)
	button.custom_minimum_size = Vector2(0, 26)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	parent.add_child(button)
	_update_match_friend_button(button, id)

func _update_match_friend_button(button: Button, id: String) -> void:
	var status := State.FaceitRules.friend_status(scene.career,id)
	var reason := ""
	var caption := "ADD FRIEND"
	match status:
		"FRIEND":
			caption = "REMOVE FRIEND"
			if scene.match_busy:
				reason = "MATCH IN PROGRESS"
		"PENDING":
			caption = "CANCEL REQUEST"
		"INCOMING":
			caption = "ACCEPT FRIEND REQUEST"
			reason = State.FaceitRules.friend_accept_reason(scene.career,id)
		_:
			reason = State.FaceitRules.friend_request_reason(scene.career,id)
			if not reason.is_empty():
				caption = "FRIEND REQUEST DECLINED" if status == "DECLINED" else reason
	button.text = scene._t(caption)
	if status == "PENDING":
		button.text = "Заявка отправлена · отменить"
	button.disabled = not _match_friend_available() or not reason.is_empty()
	button.tooltip_text = scene._t(reason) if not reason.is_empty() else (scene._t("WAITING FOR THEIR RESPONSE") if status == "PENDING" else button.text)
	if not State.FaceitAccounts.signed_in(scene.career):
		button.tooltip_text = "Войди в FACEIT"

func _refresh_match_friend_buttons() -> void:
	if not is_instance_valid(scene.page_container) or not (scene.active_page == "LIVE" or (scene.active_page == "FACEIT" and scene.room_open)):
		return
	for node in scene.page_container.find_children("MatchFriend_*","Button",true,false):
		var button := node as Button
		if is_instance_valid(button) and button.has_meta("match_friend_id"):
			_update_match_friend_button(button,str(button.get_meta("match_friend_id")))
	for notice in scene.page_container.find_children("MatchFriendNotice*","Label",true,false):
		notice.text = scene.match_friend_notice
		notice.visible = not scene.match_friend_notice.is_empty()

func _add_match_friend_notice(parent: Control) -> void:
	var notice: Label = scene._label(scene.match_friend_notice,12,State.TEXT,true)
	notice.name = "MatchFriendNotice"
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.visible = not scene.match_friend_notice.is_empty()
	parent.add_child(notice)

func _match_friend_action(id: String) -> void:
	if not _match_friend_available() or id == "you" or id.is_empty():
		return
	var profile := State.FaceitRules.contact_profile(scene.career,id)
	var status := State.FaceitRules.friend_status(scene.career,id)
	var message := ""
	match status:
		"FRIEND":
			if scene.match_busy:
				return
			State.FaceitRules.set_friend(scene.career,id,false)
			scene.party_ids.erase(id)
			message = "FRIEND REMOVED"
		"PENDING":
			message = "FRIEND REQUEST CANCELLED" if State.FaceitRules.cancel_friend(scene.career,id) else "FRIEND REQUEST UNAVAILABLE"
		"INCOMING":
			message = "FRIEND REQUEST ACCEPTED" if State.FaceitRules.respond_friend(scene.career,id,true) else "FRIEND REQUEST UNAVAILABLE"
		_:
			message = State.FaceitRules.request_friend(scene.career,id)
	scene.social_notice = message
	scene.match_friend_notice = str(profile.get("name",id)) + " · " + scene._t(message)
	# The running match commits once at completion; don't save a partial match.
	if not scene.match_busy and not SaveManager.stage_career(scene.career):
		scene.match_friend_notice += " · " + scene._t("SAVE FAILED")
	_refresh_match_friend_buttons()

func _set_friend(id: String, enabled: bool) -> void:
	if not State.FaceitAccounts.signed_in(scene.career):
		return
	if scene.match_busy or scene.activity_busy or id == "you" or State.FaceitWorld.profile(scene.career, id).is_empty():
		return
	if enabled:
		if State.FaceitRules.friend_status(scene.career,id) == "INCOMING":
			scene.social_notice = "FRIEND REQUEST ACCEPTED" if State.FaceitRules.respond_friend(scene.career,id,true) else "FRIEND REQUEST UNAVAILABLE"
		else:
			scene.social_notice = State.FaceitRules.request_friend(scene.career,id)
	else:
		State.FaceitRules.set_friend(scene.career,id,false)
		scene.party_ids.erase(id)
		scene.social_notice = "FRIEND REMOVED"
	scene._save_faceit_social()

func _respond_friend_request(id: String, accept: bool) -> void:
	if scene.match_busy or scene.activity_busy:
		return
	var changed:=State.FaceitRules.respond_friend(scene.career,id,accept)
	if changed:
		scene.social_notice = "FRIEND REQUEST ACCEPTED" if accept else "FRIEND REQUEST DECLINED"
	else:
		scene.social_notice = "FRIEND REQUEST UNAVAILABLE"
	scene._save_faceit_social(id if changed and not accept else "")

func _set_follow(id: String,enabled: bool) -> void:
	if scene.match_busy or scene.activity_busy or not State.FaceitAccounts.signed_in(scene.career) or id=="you" or State.FaceitWorld.profile(scene.career,id).is_empty():
		return
	if State.FaceitRules.Followers.set_follow(scene.career,id,State.FaceitRules.Followers.key(scene.career,"you"),enabled,int(scene.career["day"])):
		scene._save_faceit_social()

func _cancel_friend_request(id: String) -> void:
	if scene.match_busy or scene.activity_busy:
		return
	if State.FaceitRules.cancel_friend(scene.career,id):
		scene.social_notice = "FRIEND REQUEST CANCELLED"
		scene._save_faceit_social()

func _respond_invite(id: String, accept: bool) -> void:
	if scene.match_busy or scene.activity_busy:
		return
	if accept and not scene.npc_party_host.is_empty():
		scene.social_notice="Ты не капитан этой пати. Сначала покинь её."
		scene._save_faceit_social()
		return
	if accept:
		var candidate := scene.party_ids.duplicate()
		if not candidate.has(id):
			candidate.append(id)
		var reason := State.FaceitRules.validate_party(scene.career,candidate,id)
		if reason.is_empty():
			reason = State.FaceitRules.party_accept_reason(scene.career,id)
		if not reason.is_empty():
			scene.social_notice = reason
			scene._save_faceit_social()
			return
	if not State.FaceitRules.consume_invite(scene.career,id,accept,scene.party_ids.size() < State.FaceitWorld.PARTY_LIMIT or scene.party_ids.has(id)):
		return
	if accept and not scene.party_ids.has(id):
		State.SharedQueue.leave(scene.career,id,State.SharedQueue.stamp(int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"])))
		scene.party_ids.append(id)
	State.PartySessions.resolve_plan(scene.career,id,accept)
	scene.social_notice = "PARTY INVITATION ACCEPTED" if accept else "PARTY INVITATION DECLINED"
	scene._save_faceit_social()
