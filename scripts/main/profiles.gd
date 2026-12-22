extends RefCounted

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _set_profile_tab(tab: String) -> void:
	if scene.active_page != "PROFILE" or not tab in ["ATTRIBUTES","FACEIT","CAREER","SOCIAL","MODES","CHEMISTRY"]:
		return
	if scene.faceit_workspace and tab not in ["FACEIT","SOCIAL","MODES","CHEMISTRY"] and not (tab=="CAREER" and scene.profile_id!="you" and not scene.profile_id.begins_with("npc_alt_")):
		return
	if not scene.faceit_workspace:
		_open_link_identity(scene.profile_id)
		return
	# Keep old explicit social actions compatible with the unified FACEIT profile.
	if scene.faceit_workspace and tab=="SOCIAL":
		scene.profile_tab="FACEIT"
		scene.set_meta("ProfileFACEITView",5 if scene.profile_id!="you" else 4)
	else:
		scene.profile_tab = tab
		if scene.faceit_workspace and tab=="FACEIT": scene.set_meta("ProfileFACEITView",0)
	scene.page_scroll.set_deferred("scroll_vertical",0)
	scene._show_page("PROFILE")

# Every nickname opens the native profile of its platform.
# Explicit FACEIT account links stay separate from LINK identity links.
func _open_context_profile(id: String, requested_tab: String = "") -> void:
	if requested_tab in ["FACEIT","CHEMISTRY","SOCIAL","CAREER","RIVAL"]:
		_open_profile(id,requested_tab)
		return
	if scene.faceit_workspace:
		_open_profile(id,requested_tab)
		return
	match scene.active_page:
		"CYBERSHOKE":
			scene._dm_open_platform_profile(id)
			return
		"AIM":
			scene._aim_open_platform_profile(id)
			return
	if scene.active_page=="SOCIAL":
		_open_link_contact_profile(id)
		return
	_open_profile(id)

# A FACEIT chat can contain an undisclosed alias or purchased account.
# Do not route these to their physical owner's LINK profile.
func _link_contact_has_identity(id: String) -> bool:
	if id.is_empty() or id.begins_with("npc_alt_"): return false
	# A LINK author is a person, even after selling or buying a FACEIT account.
	if not scene.faceit_workspace and scene.active_page=="SOCIAL" and scene.social_tab in ["LINK_DM","LINK_PROFILE","GROUPS","COMMUNITY","LINK_GUIDE","LINK_HQ","LINK_PEOPLE"]:
		if id=="you": return true
		return not load("res://scripts/link_private_inbox.gd").author(scene.career,id,true).is_empty()
	var p := State.FaceitWorld.profile(scene.career,id)
	if p.is_empty() or bool(p.get("is_alias",false)): return false
	if scene.faceit_workspace or scene.active_page=="SOCIAL":
		return load("res://scripts/link_faceit_connections.gd").person_fields_visible(scene.career,p)
	return not bool(p.get("account_buyer",false)) or load("res://scripts/link_sections.gd").faceit_connection(scene.career,p)

func _open_link_contact_profile(id: String) -> void:
	if _link_contact_has_identity(id):
		_open_link_identity(id)
	else:
		_open_profile(id,"FACEIT")

func _open_link_dm(id: String) -> void:
	if scene.career.is_empty() or id=="you" or scene.match_busy or scene.activity_busy or scene.planner_running or scene.dm_waiting or scene.room_open or scene.role_selecting: return
	if scene.faceit_workspace: return
	var inbox=load("res://scripts/link_private_inbox.gd")
	if inbox.author(scene.career,id,true).is_empty(): return
	scene.link_dm_peer=id
	if scene.has_meta("link_dm_query"): scene.remove_meta("link_dm_query")
	scene.faceit_workspace=false
	scene.faceit_login_required=false
	scene.social_notice=""
	scene.social_tab="LINK_DM"
	scene._show_page("SOCIAL")
	if is_instance_valid(scene.page_scroll): scene.page_scroll.set_deferred("scroll_vertical",0)

func _save_link_private() -> void:
	var saved: bool=SaveManager.stage_career(scene.career)
	if scene.active_page=="SOCIAL" and not scene.faceit_workspace and scene.social_tab=="LINK_DM":
		scene._show_page("SOCIAL")
		if not saved: scene.page_container.add_child(scene._label("Не удалось сохранить изменения LINK. Пока они только в памяти.",12,State.RED,true))

# An open results screen is not proof of settlement. Only a profile reached
# from the credited room may leave through _show_page's normal site cleanup.
# This check is read-only: no second result application, saving or room reset.
func _profile_room_settled() -> bool:
	if not scene.room_open or not scene.faceit_workspace or scene.active_page!="PROFILE" or scene.profile_return!="FACEIT": return false
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.dm_waiting or scene.role_selecting or scene.incident_waiting: return false
	if scene.room_simulator!=null or not scene.pending_lobby.is_empty() or scene.closing_career or scene.close_requested: return false
	if not is_instance_valid(scene.page_container) or scene.clock_step_active: return false
	if scene.faceit_login_required or not scene._faceit_can_resume() or scene.has_meta("faceit_archive_view"): return false
	if scene.room_result.is_empty() or scene.room_result.has("_settlement_error") or not is_same(scene.room_result,scene.career.get("last_match")): return false
	var match_id:=str(scene.room_result.get("profile_match_id",""))
	var archive: Variant=scene.career.get("profile_match_archive")
	if match_id.is_empty() or not archive is Dictionary or not archive.get("maps") is Dictionary: return false
	var card: Variant=archive["maps"].get(match_id)
	if not card is Dictionary: return false
	var finished: Variant=card.get("finished_at")
	return (finished is int or finished is float) and is_finite(float(finished)) and float(finished)>=0.0

func _open_link_identity(id: String,expected_uid: String="") -> void:
	if scene.career.is_empty() or id.is_empty(): return
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.dm_waiting or scene.role_selecting: return
	if scene.room_open and (id!=scene.profile_id or not _profile_room_settled()): return
	var from_alias := id.begins_with("npc_alt_")
	var source_slot := id
	if from_alias:
		var from_contact: bool=scene.active_page=="SOCIAL" and scene.social_tab in ["FRIENDS","MESSAGES"] and scene.social_contact_id==id
		if not scene.faceit_workspace or not ((scene.active_page=="PROFILE" and scene.profile_id==id) or from_contact) or expected_uid.is_empty(): return
		var alias := State.FaceitWorld.profile(scene.career,id)
		if str(alias.get("account_uid",id))!=expected_uid: return
		id=load("res://scripts/link_faceit_connections.gd").linked_alias_person(scene.career,alias)
		if id.is_empty(): return
	var person := State.FaceitWorld.profile(scene.career,id)
	if person.is_empty() or bool(person.get("is_alias",false)): return
	# Reject a stale primary-account shortcut just as we do for an alias.
	if not from_alias and not expected_uid.is_empty() and load("res://scripts/link_faceit_connections.gd").faceit_profile_uid(person)!=expected_uid: return
	# FACEIT-to-LINK navigation requires an authorized current connection.
	var from_faceit_social := scene.active_page=="SOCIAL" and scene.social_tab not in ["LINK_DM","LINK_PROFILE","GROUPS","COMMUNITY","LINK_GUIDE","LINK_HQ","LINK_PEOPLE"]
	if (scene.faceit_workspace or from_faceit_social) and not from_alias and not load("res://scripts/link_sections.gd").faceit_connection(scene.career,person): return
	if scene.faceit_workspace and is_instance_valid(scene.browser_shell): scene.browser_shell.remember_faceit_view()
	# Preserve the source platform so a LINK identity opened from AIM,
	# CYBERSHOKE, FACEIT or a conversation can return to the exact context.
	# When navigating between LINK profiles, keep the original origin.
	if not (scene.active_page=="SOCIAL" and scene.social_tab=="LINK_PROFILE" and not scene.faceit_workspace):
		scene.set_meta("link_identity_origin",{
			"id":id,"page":scene.active_page,"faceit_workspace":scene.faceit_workspace,
			"faceit_login_required":scene.faceit_login_required,"profile_id":scene.profile_id,
			"profile_tab":scene.profile_tab,"tab":scene.social_tab,"peer":scene.link_dm_peer,
			"contact":scene.social_contact_id,
			"scroll":scene.page_scroll.scroll_vertical if is_instance_valid(scene.page_scroll) else 0
		})
	elif scene.has_meta("link_identity_origin"):
		var origin: Dictionary=scene.get_meta("link_identity_origin",{}).duplicate()
		origin["id"]=id
		scene.set_meta("link_identity_origin",origin)
	if from_alias and scene.active_page=="PROFILE":
		scene._remember_character_platform("LINK",source_slot)
		var back: Dictionary=scene.get_meta("character_platform_return_LINK",{})
		back["id"]=id
		back["account_slot"]=source_slot
		back["account_uid"]=expected_uid
		scene.set_meta("character_platform_return_LINK",back)
	elif scene.active_page=="PROFILE" and scene.profile_id==id:
		scene._remember_character_platform("LINK",id)
	elif scene.active_page!="SOCIAL" or scene.social_tab!="LINK_PROFILE" or str(scene.get_meta("link_public_identity","you"))!=id:
		if scene.has_meta("character_platform_return_LINK"): scene.remove_meta("character_platform_return_LINK")
	scene.faceit_workspace=false
	scene.faceit_login_required=false
	scene.set_meta("link_public_identity",id)
	scene.social_tab="LINK_PROFILE"
	scene._show_page("SOCIAL")
	if is_instance_valid(scene.page_scroll): scene.page_scroll.set_deferred("scroll_vertical",0)

func _back_from_link_identity(id: String) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running: return
	var origin: Dictionary=scene.get_meta("link_identity_origin",{})
	if origin.get("id","")!=id: return
	scene.remove_meta("link_identity_origin")
	if scene.has_meta("link_public_identity"): scene.remove_meta("link_public_identity")
	var return_page := str(origin.get("page","SOCIAL"))
	scene.faceit_workspace=bool(origin.get("faceit_workspace",false))
	scene.faceit_login_required=bool(origin.get("faceit_login_required",false))
	scene.profile_id=str(origin.get("profile_id",scene.profile_id))
	scene.profile_tab=str(origin.get("profile_tab",scene.profile_tab))
	scene.social_tab=str(origin.get("tab","LINK_DM"))
	scene.link_dm_peer=str(origin.get("peer",""))
	scene.social_contact_id=str(origin.get("contact",""))
	scene._show_page(return_page)
	if is_instance_valid(scene.page_scroll): scene.page_scroll.set_deferred("scroll_vertical",int(origin.get("scroll",0)))

func _open_profile(id: String, requested_tab: String = "", restored_view: int = -1) -> void:
	# Legacy callers default to LINK outside FACEIT; explicit account
	# requests and anonymous accounts must stay on the FACEIT platform.
	if scene.career.is_empty() or id.is_empty(): return
	var target := State.FaceitWorld.profile(scene.career,id)
	if target.is_empty(): return
	# Busy matches/training still allow a read-only quick preview. Apply this
	# before LINK routing so a generic click cannot silently disappear.
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.dm_waiting:
		_preview_profile(id)
		return
	if not scene.faceit_workspace and (scene.room_open or scene.role_selecting): return
	# Explicit FACEIT sub-tabs (SOCIAL, CAREER, RIVAL, CHEMISTRY, etc.) must
	# remain on FACEIT. Only an unqualified profile click defaults to LINK.
	if not scene.faceit_workspace and requested_tab.is_empty() and _link_contact_has_identity(id):
		_open_link_identity(id)
		return
	if not scene._faceit_can_resume():
		var origin: Dictionary={}
		if not scene.faceit_workspace:
			origin={"page":scene.active_page,"social_tab":scene.social_tab,"peer":scene.link_dm_peer,"contact":scene.social_contact_id,"identity":str(scene.get_meta("link_public_identity","you")),"scroll":scene.page_scroll.scroll_vertical if is_instance_valid(scene.page_scroll) else 0}
		scene._faceit_enter_site()
		scene.set_meta("pending_faceit_profile",{"id":id,"tab":requested_tab,"origin":origin})
		return
	if not scene.faceit_workspace:
		scene.set_meta("faceit_profile_origin",{"page":scene.active_page,"social_tab":scene.social_tab,"peer":scene.link_dm_peer,"contact":scene.social_contact_id,"identity":str(scene.get_meta("link_public_identity","you")),"scroll":scene.page_scroll.scroll_vertical if is_instance_valid(scene.page_scroll) else 0})
		scene.faceit_workspace=true
		scene.faceit_login_required=false
	if scene.has_meta("profile_match_return") and scene.get_meta("profile_match_return").get("target","")!=id: scene.remove_meta("profile_match_return")
	if scene.career.is_empty() or id.is_empty() or State.FaceitWorld.profile(scene.career,id).is_empty():
		return
	if scene.active_page!="PROFILE":
		scene.profile_return_scroll = scene.page_scroll.scroll_vertical if is_instance_valid(scene.page_scroll) else 0
	scene.profile_tab = "FACEIT"
	if requested_tab in ["FACEIT","SOCIAL","CAREER","CHEMISTRY"]:
		scene.profile_tab = requested_tab
	if requested_tab == "RIVAL":
		scene.profile_tab = "SOCIAL"
		scene.set_meta("ProfileSOCIALView",2)
	if scene.faceit_workspace and scene.profile_tab in ["FACEIT","SOCIAL"]:
		# Explicit rival shortcuts go to relationships; ordinary names open overview.
		scene.profile_tab="FACEIT"
		var relationship_index:=5 if id!="you" else 4
		scene.set_meta("ProfileFACEITView",relationship_index if requested_tab=="RIVAL" or (requested_tab=="SOCIAL" and not scene.room_open) else (3 if requested_tab=="SOCIAL" else 0))
	# A return from a recorded match already knows the desired subview.
	# Install it before building the profile or updating browser history.
	if restored_view>=0: scene.set_meta("ProfileFACEITView",restored_view)
	scene.profile_id = id
	scene.profile_return = scene.active_page if scene.active_page != "PROFILE" else scene.profile_return
	scene._show_page("PROFILE")

func _back_from_profile() -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.active_page!="PROFILE":
		return
	if scene.faceit_workspace and scene._return_from_character_platform("FACEIT",scene.profile_id):
		if scene.has_meta("faceit_profile_origin"): scene.remove_meta("faceit_profile_origin")
		return
	if scene.has_meta("profile_match_return") and load("res://scripts/profile_match_details_ui.gd").return_to_match(scene): return
	if scene.has_meta("faceit_profile_origin"):
		var origin: Dictionary=scene.get_meta("faceit_profile_origin")
		scene.remove_meta("faceit_profile_origin")
		scene.faceit_workspace=false
		scene.faceit_login_required=false
		scene.social_tab=str(origin.get("social_tab","LINK_DM"))
		scene.link_dm_peer=str(origin.get("peer",""))
		scene.social_contact_id=str(origin.get("contact",""))
		scene.set_meta("link_public_identity",str(origin.get("identity","you")))
		scene._show_page(str(origin.get("page","OVERVIEW")))
		if is_instance_valid(scene.page_scroll): scene.page_scroll.set_deferred("scroll_vertical",int(origin.get("scroll",0)))
		return
	var destination := scene.profile_return
	var scroll := scene.profile_return_scroll
	scene._show_page(destination)
	if scene.active_page==destination and is_instance_valid(scene.page_scroll):
		scene.page_scroll.set_deferred("scroll_vertical",scroll)

func _open_club_page(tag: String,view: int=0,source_profile_id: String="") -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.role_selecting or scene.dm_waiting:
		return
	if scene.room_open and (source_profile_id.is_empty() or source_profile_id!=scene.profile_id or not _profile_room_settled()): return
	# Checking a tag must not materialize a roster before the hub builds it.
	if tag.is_empty() or State.GameData.scene_club(tag).is_empty():
		return
	if scene.faceit_workspace and is_instance_valid(scene.browser_shell): scene.browser_shell.remember_faceit_view()
	scene.faceit_workspace = false
	scene.set_meta("club_focus_tag",tag)
	scene.set_meta("ClubHubView",clampi(view,0,5))
	scene._show_page("CLUBS")
	if is_instance_valid(scene.page_scroll):
		scene.page_scroll.set_deferred("scroll_vertical",0)

# Keep links recognisable without breaking each platform’s visual identity.
func _profile_hover_color() -> Color:
	if scene.active_page=="CYBERSHOKE": return Color("#74e3cf")
	if scene.active_page=="AIM": return Color("#b39aff")
	if scene.faceit_workspace: return State.FaceitPortal.ORANGE
	return State.ACCENT

# Compact, keyboard-accessible link for tables which already have an avatar.
# Empty slots remain plain non-interactive text.
func _nickname_button(id: String, caption: String, font_size: int = 13, tint: Color = State.TEXT, show_club: bool=false) -> Button:
	var button := Button.new()
	button.name = "NicknameLink"
	button.set_meta("profile_id",id)
	button.text = caption
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_font_size_override("font_size",font_size)
	button.custom_minimum_size = Vector2(0,font_size+4)
	button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	button.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
	button.add_theme_color_override("font_color",tint)
	button.add_theme_color_override("font_disabled_color",tint)
	button.add_theme_color_override("font_hover_color",State.FaceitPortal.ORANGE if scene.faceit_workspace else State.ACCENT)
	button.add_theme_color_override("font_pressed_color",State.FaceitPortal.ORANGE if scene.faceit_workspace else State.ACCENT)
	button.disabled = id.is_empty() or State.FaceitWorld.profile(scene.career,id).is_empty()
	button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	button.tooltip_text = caption if button.disabled else caption+" · "+("Открыть профиль")
	State.ProfileHover.button(button,_profile_hover_color())
	button.pressed.connect(Callable(scene,"_open_context_profile").bind(id))
	if show_club: State.ClubBadge.attach_current(scene,button,id)
	return button

# Read-only player card; no navigation, saves, or changes to the current match.
func _preview_profile(id: String) -> void:
	if is_instance_valid(scene.role_choice_window) and scene.role_choice_window.visible: return
	if scene.career.is_empty() or id.is_empty() or is_instance_valid(scene.get_node_or_null("QuickPlayerProfile")): return
	var person := State.FaceitWorld.profile(scene.career,id)
	if person.is_empty(): return
	var identity_visible: bool=id=="you" or (not id.begins_with("npc_alt_") and not bool(person.get("is_alias",false)) and ((not scene.faceit_workspace and not scene.match_busy and not scene.room_open) or load("res://scripts/link_sections.gd").faceit_connection(scene.career,person)))
	var detail := ""
	if identity_visible:
		detail=State.AgeUI.append_caption(scene._t(str(person.get("preferred_role","RIFLER"))),person,int(scene.career.get("day",1)),scene.ui_language)
		if id=="you": detail+=" · %.1f OVR"%float(person.get("skill",0.0))
	var can_open := not scene.match_busy and not scene.activity_busy and not scene.planner_running and not scene.dm_waiting
	var preview: Script=preload("res://scripts/faceit_quick_profile.gd")
	preview.open(scene,id,person,State.FaceitWorld.stats(person),State.VisualAssets.account_avatar(scene.career,id),detail,can_open)
