extends RefCounted

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _open_social_contact(id: String) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.dm_waiting or scene.room_open or scene.role_selecting: return
	if not scene._faceit_can_resume() or not State.FaceitRules.can_message(scene.career,id):
		return
	scene.faceit_workspace=true
	scene.faceit_login_required=false
	scene.social_tab = "FRIENDS" if State.FaceitRules.is_friend(scene.career,id) else "MESSAGES"
	scene.social_filter = ""
	scene.social_status_filter = 0
	scene.social_show_inquiry = false
	scene.social_contact_id = id
	scene._show_page("SOCIAL")
	scene.page_scroll.set_deferred("scroll_vertical", 0)

# Explicit cross-platform navigation. A saved LINK route never opens an
# account inbox, and competitive tabs always use the FACEIT login gate.
func _open_faceit_social(tab: String) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.dm_waiting or scene.room_open or scene.role_selecting: return
	if not tab in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","COMMUNITY","FILTERS","RIVALS","PARTNERS","LFG"]: return
	scene.faceit_workspace=true
	scene.faceit_login_required=not scene._faceit_can_resume()
	scene.social_tab=tab
	if scene.faceit_login_required:
		if scene.has_meta("pending_faceit_profile"): scene.remove_meta("pending_faceit_profile")
		scene.set_meta("pending_faceit_social",tab)
		scene.faceit_tab="ACCOUNTS"
		scene._show_page("FACEIT")
		return
	if tab=="LFG":
		scene.social_tab="FRIENDS"
		scene._set_faceit_tab("LFG")
		return
	scene._show_page("SOCIAL")
	if is_instance_valid(scene.page_scroll): scene.page_scroll.set_deferred("scroll_vertical",0)

func _set_social_tab(tab: String) -> void:
	if tab in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","FILTERS","RIVALS","PARTNERS","LFG"] or (tab=="COMMUNITY" and scene.faceit_workspace):
		_open_faceit_social(tab)
		return
	if not tab in ["COMMUNITY","LINK_PROFILE","GROUPS","LINK_GUIDE","LINK_DM","LINK_HQ","LINK_PEOPLE","LINK_FRIENDS","LINK_REQUESTS"]: return
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.dm_waiting or scene.room_open or scene.role_selecting: return
	if scene.faceit_workspace and is_instance_valid(scene.browser_shell): scene.browser_shell.remember_faceit_view()
	scene.faceit_workspace=false
	scene.faceit_login_required=false
	if scene.has_meta("character_platform_return_LINK"): scene.remove_meta("character_platform_return_LINK")
	if scene.has_meta("link_identity_origin"): scene.remove_meta("link_identity_origin")
	if scene.has_meta("pending_faceit_social"): scene.remove_meta("pending_faceit_social")
	if tab=="LINK_PROFILE" and scene.has_meta("link_public_identity"): scene.remove_meta("link_public_identity")
	scene.social_tab = tab
	scene._show_page("SOCIAL")
	if is_instance_valid(scene.page_scroll): scene.page_scroll.set_deferred("scroll_vertical",0)

func _clear_social_contact() -> void:
	scene.social_contact_id = ""
	scene._show_page("SOCIAL")

func _send_social_message(id: String,value: String,preserve_draft: bool=false) -> void:
	if scene.match_busy or scene.activity_busy or not State.FaceitRules.can_message(scene.career,id):
		return
	var before := scene.party_ids.size()
	var was_friend := State.FaceitRules.is_friend(scene.career,id)
	if State.FaceitRules.send_message(scene.career,id,value,scene.party_ids,not scene.npc_party_host.is_empty()):
		if was_friend and not State.FaceitRules.is_friend(scene.career,id):
			scene.social_notice = "FRIENDSHIP ENDED"
			scene.social_tab = "MESSAGES"
		elif scene.party_ids.size()>before:
			scene.social_notice = "PARTY INVITATION ACCEPTED"
		if not preserve_draft: scene.social_drafts.erase(id)
		scene.social_contact_id = id
		scene._save_faceit_social()

func _social_action(id: String, action: String) -> void:
	if scene.match_busy or scene.activity_busy:
		return
	if State.FaceitRules.presence(scene.career,id,scene.party_ids) in ["ONLINE","PARTY",State.SharedQueue.STATUS] and State.FaceitRules.is_friend(scene.career,id) and State.SocialDialogue.contact(scene.career, State.FaceitRules.social(scene.career), id, action):
		scene._save_faceit_social()

func _favorite_friend(id: String) -> void:
	if not State.FaceitRules.is_friend(scene.career, id):
		return
	var value := State.SocialDialogue.bond(State.FaceitRules.social(scene.career), id)
	value["favorite"] = not bool(value["favorite"])
	scene._save_faceit_social()

func _social_filter_changed(value: String) -> void:
	scene.social_filter = value
	# Apply only when submitted; avoids rebuilding the focused text field.

func _apply_social_filter(_value: String = "") -> void:
	scene._show_page("SOCIAL")

# Cross-site shortcuts retain the exact general profile, not only its owner.
func _remember_character_platform(site: String,id: String) -> void:
	if scene.active_page=="SOCIAL" and scene.social_tab=="LINK_PROFILE" and str(scene.get_meta("link_public_identity","you"))==id:
		scene.set_meta("character_platform_return_"+site,{"id":id,"link":true,"scroll":scene.page_scroll.scroll_vertical if is_instance_valid(scene.page_scroll) else 0})
		return
	if scene.active_page!="PROFILE" or scene.profile_id!=id: return
	scene.set_meta("character_platform_return_"+site,{"id":id,"workspace":scene.faceit_workspace,"tab":scene.profile_tab,"return":scene.profile_return,"return_scroll":scene.profile_return_scroll,"scroll":scene.page_scroll.scroll_vertical if is_instance_valid(scene.page_scroll) else 0,"faceit_view":int(scene.get_meta("ProfileFACEITView",0)),"mode_view":int(scene.get_meta("ProfileModes",0))})
	if scene.faceit_workspace and site=="LINK":
		var passport:=scene.page_container.find_child("FaceitDossierPassportToggle",true,false) as Button
		if passport!=null:
			var state: Dictionary=scene.get_meta("character_platform_return_"+site)
			state["dossier_passport_open"]=passport.button_pressed
			scene.set_meta("character_platform_return_"+site,state)


func _return_from_character_platform(site: String,id: String) -> bool:
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.dm_waiting or scene.room_open or scene.role_selecting: return false
	var key := "character_platform_return_"+site
	var saved: Dictionary=scene.get_meta(key,{})
	if saved.is_empty() or str(saved.get("id",""))!=id or State.FaceitWorld.profile(scene.career,id).is_empty(): return false
	var account_slot := str(saved.get("account_slot",""))
	if not account_slot.is_empty():
		var account := State.FaceitWorld.profile(scene.career,account_slot)
		var owner: String=load("res://scripts/link_faceit_connections.gd").linked_alias_person(scene.career,account)
		var expected_owner := str(saved.get("link_person",id))
		if owner.is_empty() or owner!=expected_owner or str(account.get("account_uid",account_slot))!=str(saved.get("account_uid","")):
			scene.remove_meta(key)
			if site=="LINK": scene._show_page("SOCIAL")
			return false
	scene.remove_meta(key)
	if site=="LINK" and scene.has_meta("link_public_identity"): scene.remove_meta("link_public_identity")
	if bool(saved.get("link",false)):
		# The saved LINK route has already passed the account-UID validation above.
		var link_person:=str(saved.get("link_person",id))
		if account_slot.is_empty():
			scene._open_link_identity(link_person)
		else:
			scene._open_link_identity(account_slot,str(saved.get("account_uid","")))
		if is_instance_valid(scene.page_scroll): scene.page_scroll.set_deferred("scroll_vertical",int(saved.get("scroll",0)))
		return scene.active_page=="SOCIAL"
	if not account_slot.is_empty():
		if not State.FaceitAccounts.signed_in(scene.career): return false
		id=account_slot
	scene.faceit_workspace=bool(saved.get("workspace",false)) and State.FaceitAccounts.signed_in(scene.career)
	scene.faceit_login_required=false
	scene.profile_id=id
	scene.profile_tab=str(saved.get("tab","FACEIT"))
	scene.profile_return=str(saved.get("return","OVERVIEW"))
	scene.profile_return_scroll=int(saved.get("return_scroll",0))
	scene.set_meta("ProfileFACEITView",int(saved.get("faceit_view",0)))
	scene.set_meta("ProfileModes",int(saved.get("mode_view",0)))
	scene.set_meta("platform_transition",site)
	scene._show_page("PROFILE")
	if site=="LINK" and scene.faceit_workspace and saved.has("dossier_passport_open"):
		var dossier:=scene.page_container.find_child("FaceitDossier",true,false) as Control
		if dossier!=null:
			_restore_link_dossier(dossier,id,saved)
			return true
	if is_instance_valid(scene.page_scroll): scene.page_scroll.set_deferred("scroll_vertical",int(saved.get("scroll",0)))
	return scene.active_page=="PROFILE"

# A newly built narrow passport is collapsed. Rebuild the same geometry before
# restoring its scroll; an earlier set_deferred is clamped by the empty range.
func _restore_link_dossier(dossier: Control,id: String,saved: Dictionary) -> void:
	var toggle:=dossier.find_child("FaceitDossierPassportToggle",true,false) as Button
	if toggle!=null:toggle.button_pressed=bool(saved.dossier_passport_open)
	for i in 2:
		await scene.get_tree().process_frame
		if not is_instance_valid(dossier) or not dossier.is_inside_tree() or dossier.is_queued_for_deletion() or scene.active_page!="PROFILE" or scene.profile_id!=id:return
		if str(scene.profile_tab)!=str(saved.get("tab","FACEIT")) or int(scene.get_meta("ProfileFACEITView",0))!=int(saved.get("faceit_view",0)):return
	var origin:=dossier.find_child("FaceitProfileLink",true,false) as Button
	if origin!=null and origin.is_visible_in_tree() and not origin.disabled:origin.grab_focus()
	scene.page_scroll.set_deferred("scroll_vertical",int(saved.get("scroll",0)))

func _faceit_open_platform_profile(id: String,expected_uid: String="") -> void:
	if scene.career.is_empty() or State.FaceitWorld.profile(scene.career,id).is_empty(): return
	if scene.active_page=="SOCIAL" and scene.social_tab=="LINK_PROFILE" and id!="you":
		var source := str(scene.get_meta("link_public_identity","you"))
		if id.begins_with("npc_alt_"):
			var alias := State.FaceitWorld.profile(scene.career,id)
			if expected_uid.is_empty() or str(alias.get("account_uid",id))!=expected_uid or source!=load("res://scripts/link_faceit_connections.gd").linked_alias_person(scene.career,alias): return
		elif source!=id or not load("res://scripts/link_sections.gd").faceit_connection(scene.career,State.FaceitWorld.profile(scene.career,id)): return
	elif not expected_uid.is_empty(): return
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.dm_waiting or scene.room_open or scene.role_selecting:
		scene._preview_profile(id)
		return
	if not scene._faceit_can_resume():
		scene._faceit_enter_site()
		return
	if id.begins_with("npc_alt_") and not expected_uid.is_empty():
		scene.set_meta("character_platform_return_FACEIT",{"id":id,"link":true,"link_person":str(scene.get_meta("link_public_identity","")),"account_slot":id,"account_uid":expected_uid,"scroll":scene.page_scroll.scroll_vertical if is_instance_valid(scene.page_scroll) else 0})
	else:
		_remember_character_platform("FACEIT",id)
	scene.faceit_workspace=true
	scene.faceit_login_required=false
	scene.set_meta("platform_transition","FACEIT")
	scene._open_profile(id,"FACEIT")
	if is_instance_valid(scene.page_scroll): scene.page_scroll.set_deferred("scroll_vertical",0)
