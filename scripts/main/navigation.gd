extends Node

const RankRoute = preload("res://scripts/hltv_teams/rank_route.gd")
const State = preload("res://scripts/main/state.gd")

var scene: State

# Own at most one detached default ladder for this FACEIT session. A
# detached page receives neither input nor theme changes from other sites.
var _spare_ladder: Control

func _drop_ladder() -> void:
	if is_instance_valid(_spare_ladder): _spare_ladder.queue_free()
	_spare_ladder=null

func _exit_tree() -> void:
	_drop_ladder()

func _park_ladder(page_id: String) -> void:
	if not scene.faceit_workspace or scene.faceit_login_required:
		_drop_ladder()
		return
	if scene.active_page!="LADDER" or page_id=="LADDER": return
	var page:=scene.page_container.get_node_or_null("FaceitLadderLeaders") as Control
	if page==null or not page.has_meta("ladder_display"): return
	_drop_ladder()
	scene.page_container.remove_child(page)
	_spare_ladder=page

func take_ladder(display: Array) -> Control:
	var page:=_spare_ladder
	_spare_ladder=null
	if not is_instance_valid(page): return null
	if not display.is_empty() and page.get_meta("ladder_display",[])==display:
		return page
	page.queue_free()
	return null


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _build_shell() -> void:
	State.CareerShell.build(scene)

# Only actual navigation changes get a transition. A clock refresh, search
# filter, or match tick must not repeatedly dim the live workspace.
func _motion_route(page_id: String) -> Array:
	var route: Array = [page_id,scene.faceit_workspace]
	match page_id:
		"FACEIT": route.append_array([scene.faceit_tab,scene.room_open,scene.faceit_login_required])
		"PROFILE":
			route.append_array([scene.profile_id,scene.profile_tab])
			if scene.profile_tab=="FACEIT": route.append(scene.get_meta("ProfileFACEITView",0))
			elif scene.profile_tab=="MODES": route.append(scene.get_meta("ProfileModes",0))
		"AIM": route.append_array([scene.aim_tab,scene.get_meta("aim_platform_profile","you"),scene.aim_cup_id])
		"CYBERSHOKE": route.append_array([scene.dm_tab,scene.get_meta("dm_platform_profile","you")])
		"SOCIAL":
			route.append(scene.social_tab)
			match scene.social_tab:
				"LINK_DM": route.append(scene.link_dm_peer)
				"LINK_PROFILE": route.append(scene.get_meta("link_public_identity","you"))
				"GROUPS": route.append(scene.get_meta("LinkGroupRoom","elo:2000"))
				_: route.append(scene.social_contact_id)
		"INBOX": route.append_array([scene.mail_filter,scene.mail_selected,scene.mail_page])
		"CLUBS": route.append(scene.get_meta("club_focus_tag",""))
		"CS_UPDATES": route.append_array([scene.cs_update_tab,scene.cs_update_serial])
		"LIVE": route.append(scene.live_watch)
	return route

# The placeholder belongs to one navigation only. prepare_page detaches it
# on any later click, including another profile or a different saved tab.
func _finish_loading(page_id: String,notice: Label) -> void:
	while true:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(notice) or not notice.is_inside_tree(): return
		if not State.Views.loading(page_id): break
	if scene.active_page==page_id and notice.get_parent()==scene.page_container and not scene.closing_career:
		_show_page(page_id)

func _show_page(page_id: String, startup: SceneTree=null) -> void:
	scene.set_meta("nr_ui_language",scene.ui_language)
	# Leaving the authentication page abandons the transient profile request.
	if not scene.faceit_workspace or page_id!="FACEIT":
		if scene.has_meta("pending_faceit_profile"): scene.remove_meta("pending_faceit_profile")
		if scene.has_meta("pending_faceit_social"): scene.remove_meta("pending_faceit_social")
	if scene.scrim_live!=null and page_id!="SCRIMS": return
	if scene.activity_busy and scene.activity_name in ["OFFICIAL","TRIAL"] and page_id!="PRO_LIVE":
		return
	if page_id!="PROFILE":
		if scene.has_meta("profile_match_return"): scene.remove_meta("profile_match_return")
		if scene.has_meta("faceit_profile_origin"): scene.remove_meta("faceit_profile_origin")
	if scene.activity_busy and scene.activity_name=="DEATHMATCH" and page_id!="CYBERSHOKE":
		return
	if scene.planner_running and scene.scrim_live==null and page_id!="CALENDAR":
		return
	if scene.career.is_empty() or not is_instance_valid(scene.page_container):
		return
	if page_id=="SCENE" and not scene.faceit_workspace:
		page_id=RankRoute.resolve_scene(scene)
	# Retire the generic profile route even for old direct links/history.
	# FACEIT is the only workspace that renders PROFILE.
	if page_id=="PROFILE" and not scene.faceit_workspace:
		scene._open_profile(scene.profile_id)
		return
	# Native FACEIT routes retain the site's theme and its authentication gate,
	# including direct shortcuts from LINK and old news entries.
	if page_id in ["LIVE","LADDER","STATS","FACEIT_SEASON","FACEIT_MONTHLY"] and not scene.faceit_workspace:
		if scene.match_busy or scene.activity_busy or scene.role_selecting: return
		scene.faceit_workspace=true
		scene.faceit_login_required=not _faceit_can_resume()
	if page_id == "FACEIT":
		scene.faceit_workspace = true
	# Old SOCIAL/LFG links and browser history keep working, but the finder
	# is now a separate native FACEIT tab rather than part of Friends.
	if page_id=="SOCIAL" and scene.faceit_workspace and scene.social_tab=="LFG" and not scene.faceit_login_required and _faceit_can_resume():
		page_id="FACEIT"
		scene.faceit_tab="LFG"
		scene.social_tab="FRIENDS"
	# Account chooser is an entry gate, not a way to advance the game clock.
	if scene.faceit_workspace and (scene.faceit_login_required or not _faceit_can_resume()) and page_id in State.FACEIT_PAGES:
		if page_id=="SOCIAL" and scene.social_tab in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","COMMUNITY","FILTERS","RIVALS","PARTNERS","LFG"]:
			scene.set_meta("pending_faceit_social",scene.social_tab)
		if page_id=="FACEIT" and scene.faceit_tab=="LFG":
			scene.set_meta("pending_faceit_social","LFG")
		scene.faceit_login_required = true
		page_id = "FACEIT"
		scene.faceit_tab = "ACCOUNTS"
	# Career routes cannot silently dismiss the site; only the exit action does.
	if scene.faceit_workspace and page_id not in State.FACEIT_PAGES:
		return
	if scene.room_open and not scene.match_busy and page_id!="FACEIT" and page_id!="PROFILE":
		scene.room_open = false
	if page_id in ["SCRIMS", "CAREER", "MARKET", "CLUBS", "SCENE", "TOURNAMENTS"] and scene.startup_complete:
		scene._initialize_career_market()
	var render_started:=Time.get_ticks_usec()
	State.FaceitRules.sync_season(scene.career)
	var changed_page := scene.active_page != page_id
	if page_id!="CALENDAR" and scene.has_meta("calendar_mail_week"): scene.remove_meta("calendar_mail_week")
	if changed_page and is_instance_valid(scene.memory_watch): scene.memory_watch.note_navigation()
	# Drop a closed room's transient reference, not career.last_match.
	if not scene.room_open and not scene.match_busy and scene.room_simulator==null and not scene.room_result.is_empty(): scene.room_result={}
	# Navigation never changes the selected clock state or its partial step.
	if page_id == "AIM" and changed_page:
		scene.aim_return_page = scene.active_page if not scene.active_page.is_empty() else "OVERVIEW"
	if scene.active_page=="LIVE" and page_id!="LIVE": State.ProfileLiveMatch.clear_pin(scene)
	_park_ladder(page_id)
	scene.active_page = page_id
	if scene.page_container == null:
		return
	# The page container survives rebuilding its children. Keep an existing
	# reveal alive on same-route redraws, especially during live updates.
	if not scene.animate_pages:
		State.Motion.reset(scene.page_container)
	_clear_orphan_chat_navigation()
	_clear_fixed_page_bar()
	var waiting:=startup==null and not scene.activity_busy and not scene.match_busy and State.Views.loading(page_id)
	State.CareerShell.prepare_page(scene, page_id, changed_page,waiting)
	if waiting:
		var notice:=Label.new()
		notice.name="SiteLoading"
		notice.text="Загрузка раздела…"
		notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		notice.custom_minimum_size.y=128
		scene.page_container.add_child(notice)
		scene.top_title.text=notice.text
		_finish_loading(page_id,notice)
	elif startup!=null:
		await startup.process_frame
		if not is_inside_tree(): return
		await State.PageRouter.render(scene,page_id,startup)
		await startup.process_frame
		if not is_inside_tree(): return
		render_started=Time.get_ticks_usec()
	else:
		State.PageRouter.render(scene,page_id)
	if page_id=="FACEIT" and scene.faceit_tab=="MATCHES" and not scene.has_meta("faceit_archive_view"):
		var reflow:=Callable(scene,"_cyber_resize")
		if not scene.get_window().size_changed.is_connected(reflow): scene.get_window().size_changed.connect(reflow)

	scene.top_title.text = scene._t(scene.top_title.text)
	if scene.faceit_workspace:
		State.FaceitPortal.chrome(scene,scene.faceit_sidebar,scene.faceit_top)
	# The shared title settings view owns its typography and control sizes.
	if page_id!="MENU": State.InterfaceUI.stabilize_layout(scene.page_container)
	State.InterfaceUI.stabilize_layout(scene.fixed_page_bar)
	if scene.faceit_workspace:
		State.FaceitPalette.faceit_controls(scene.page_container)
		State.FaceitPalette.faceit_controls(scene.fixed_page_bar)
	scene.fixed_page_bar.visible = scene.fixed_page_bar.get_child_count()>0
	scene.cyber_layout_band = _cyber_band()
	_refresh_topbar()
	# A mail reader, a single profile or a match view does not consume a
	# full roster signature. Their visible controls own their own refresh.
	if scene.active_page=="SOCIAL" and State.FaceitAccounts.signed_in(scene.career):
		scene.social_presence_signature = State.Views.FaceitUI.presence_signature(scene)
	else:
		scene.social_presence_signature = ""
	scene._live_page_rendered()
	if is_instance_valid(scene.browser_shell):
		scene.browser_shell.observe()
	var platform_transition := str(scene.get_meta("platform_transition",""))
	if scene.has_meta("platform_transition"): scene.remove_meta("platform_transition")
	var motion_route := _motion_route(scene.active_page)
	var route_changed := scene.rendered_motion_route!=motion_route
	scene.rendered_motion_route=motion_route
	if scene.animate_pages and not scene.live_page_refreshing and (changed_page or route_changed or not platform_transition.is_empty()):
		# Keep the screen readable from the first frame; never delay input.
		var platform_changed := not platform_transition.is_empty()
		scene.page_fade=State.Motion.reveal(scene.page_container,0.15 if platform_changed else 0.12,0.82 if platform_changed else 0.87)
	scene._note_ui_stall("page:"+page_id,render_started)
	if changed_page and scene.startup_complete: State.Views.prioritize(scene,page_id)

# The platform session owns its theme across internal routes and rebuilds.
func _apply_page_theme(page_id: String) -> void:
	var desired: Theme = State.FaceitPortal.platform_theme() if scene.faceit_workspace else (State.Views.AimUI.platform_theme() if page_id=="TRAINING" else (State.CyberDesign.page_theme(page_id) if State.CyberDesign.enabled(page_id) else State.InterfaceUI.make_theme()))
	if scene.theme != desired:
		scene.theme = desired
	_sync_faceit_shell()
	if scene.page_container.theme != desired:
		scene.page_container.theme = desired
	if scene.page_scroll.theme != desired:
		scene.page_scroll.theme = desired
	if scene.faceit_workspace:
		var panel_style: StyleBox = scene.page_scroll.get_theme_stylebox("panel")
		var bg:=Color("#111113") if page_id in ["FACEIT_SEASON","LADDER","FACEIT_MONTHLY"] or (page_id=="FACEIT" and scene.faceit_tab=="MATCHES" and not scene.has_meta("faceit_archive_view")) else State.FaceitPortal.BG
		if not panel_style is StyleBoxFlat or panel_style.bg_color != bg or not scene.page_scroll.has_theme_stylebox_override("panel"):
			scene.page_scroll.add_theme_stylebox_override("panel",scene._make_style(bg,bg,0))
	elif State.CyberDesign.WORKSPACES.has(page_id):
		var bg:=State.CyberDesign.page_background(page_id)
		scene.shell_background.color=bg
		var panel_style: StyleBox=scene.page_scroll.get_theme_stylebox("panel")
		if not scene.page_scroll.has_theme_stylebox_override("panel") or not panel_style is StyleBoxFlat or panel_style.bg_color!=bg:
			scene.page_scroll.add_theme_stylebox_override("panel",scene._make_style(bg,bg,0))
	elif scene.page_scroll.has_theme_stylebox_override("panel"):
		scene.page_scroll.remove_theme_stylebox_override("panel")

func _sync_faceit_shell() -> void:
	if not is_instance_valid(scene.faceit_sidebar) or not is_instance_valid(scene.faceit_top):
		return
	var hltv := not scene.faceit_workspace and State.CyberDesign.is_hltv(scene.active_page)
	scene.career_sidebar.theme = State.CyberDesign.page_theme(scene.active_page) if hltv else State.CyberDesign.page_theme()
	scene.career_top.theme = State.CyberDesign.page_theme(scene.active_page) if hltv else State.CyberDesign.page_theme()
	scene.career_sidebar.visible = not scene.faceit_workspace
	scene.career_top.visible = not scene.faceit_workspace
	scene.faceit_sidebar.visible = scene.faceit_workspace and not scene.faceit_login_required and State.FaceitAccounts.signed_in(scene.career)
	scene.faceit_top.visible = scene.faceit_workspace
	if scene.faceit_workspace:
		scene.faceit_sidebar.theme = State.FaceitPortal.platform_theme()
		scene.faceit_top.theme = State.FaceitPortal.platform_theme()
	var history: bool=scene.faceit_workspace and scene.active_page=="FACEIT" and scene.faceit_tab=="MATCHES" and not scene.has_meta("faceit_archive_view")
	var leaderboard:bool=scene.faceit_workspace and scene.active_page in ["FACEIT_SEASON","LADDER","FACEIT_MONTHLY"]
	var faceit_bg:=Color("#111113") if history or leaderboard else State.FaceitPalette.FACEIT_BG
	var shell_skin_key := "faceit_leaderboards" if leaderboard else ("faceit_history_b" if history else ("faceit" if scene.faceit_workspace else ("hltv" if hltv else "career")))
	if str(scene.get_meta("applied_shell_skin",""))==shell_skin_key:
		scene.shell_background.color = faceit_bg if scene.faceit_workspace else State.CyberDesign.BG
		return
	scene.set_meta("applied_shell_skin",shell_skin_key)
	var time_panel := find_child("GlobalTimeControls",true,false) as PanelContainer
	if is_instance_valid(time_panel):
		# Keep workspace fonts; BrowserShell owns the colors of the persistent clock.
		time_panel.theme = State.FaceitPortal.platform_theme() if scene.faceit_workspace else State.CyberDesign.page_theme()
	scene.shell_sidebar.custom_minimum_size.x = 205 if leaderboard else (222 if scene.faceit_workspace else (220 if hltv else 210))
	scene.shell_background.color = faceit_bg if scene.faceit_workspace else State.CyberDesign.BG
	scene.shell_sidebar.add_theme_stylebox_override("panel",scene._make_style(Color("#151517"),Color("#2d3036"),0) if leaderboard else (scene._make_style(State.FaceitPalette.FACEIT_BG,State.FaceitPalette.FACEIT_LINE,0) if scene.faceit_workspace else scene._make_style(Color("#202b35") if hltv else Color("#0d1626"),Color("#394957") if hltv else Color("#2a394f"),0)))
	scene.shell_topbar.custom_minimum_size.y=80 if leaderboard else (58 if history else 34)
	var margin:=scene.faceit_top.get_parent() as MarginContainer
	if is_instance_valid(margin):
		margin.add_theme_constant_override("margin_left",44 if leaderboard else (28 if history else 14))
		margin.add_theme_constant_override("margin_right",31 if leaderboard else (28 if history else 14))
		for edge in ["top","bottom"]: margin.add_theme_constant_override("margin_"+edge,15 if leaderboard else (10 if history else 5))
	scene.shell_topbar.add_theme_stylebox_override("panel",scene._make_style(Color("#151517"),Color("#2d3036"),0) if leaderboard else (scene._make_style(Color("#141416"),Color("#2d3036"),0) if history else (scene._make_style(State.FaceitPalette.FACEIT_PANEL,State.FaceitPalette.FACEIT_LINE,0) if scene.faceit_workspace else scene._make_style(Color("#34485b") if hltv else Color("#111b2b"),Color("#394957") if hltv else Color("#2a394f"),0))))

func _open_career_page(page_id: String) -> void:
	if scene.planner_running:
		if page_id != "CALENDAR":
			scene.planner_pending_page = page_id
			scene.planner_pending_site = ""
			scene._cancel_calendar_simulation()
		return
	if scene.match_busy or scene.activity_busy:
		return
	# Explicit career navigation must never inherit an embedded site session.
	if scene.faceit_workspace and page_id!="FACEIT":
		if scene.match_busy or scene.activity_busy:
			return
		if is_instance_valid(scene.browser_shell): scene.browser_shell.remember_faceit_view()
		scene.faceit_workspace = false
		scene.room_open = false
	if page_id=="FACEIT" and not scene.faceit_workspace:
		_faceit_enter_site()
	elif page_id=="PROFILE":
		scene._open_link_identity("you")
	else:
		if page_id=="CLUBS": scene.set_meta("club_focus_tag","")
		if page_id=="CYBERSHOKE": scene.dm_tab = "SERVERS"
		_show_page(page_id)

func _faceit_can_resume() -> bool:
	return scene.faceit_session_confirmed and State.FaceitAccounts.signed_in(scene.career)

func _faceit_enter_site(resume_route: bool = true) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.role_selecting:
		return
	if resume_route and not scene.faceit_workspace and _faceit_can_resume() and is_instance_valid(scene.browser_shell):
		scene.browser_shell.open_site("faceit")
		return
	scene.room_open = false
	scene.faceit_workspace = true
	scene.faceit_login_required = not _faceit_can_resume()
	scene.faceit_tab = "ACCOUNTS" if scene.faceit_login_required else "PLAY"
	scene.social_notice = ""
	_show_page("FACEIT")

func _exit_faceit_workspace() -> void:
	if scene.match_busy or scene.activity_busy:
		return
	if not scene.npc_party_host.is_empty():
		var was_running := scene.clock_running
		if not await scene._await_player_boundary(): return
		# A captain may already have dissolved the group during the await.
		if not scene.npc_party_host.is_empty():
			scene._npc_party_depart("Ты покинул группу NPC.")
			scene.clock_running=was_running
		SaveManager.stage_career(scene.career)
	if is_instance_valid(scene.browser_shell): scene.browser_shell.remember_faceit_view()
	scene.room_open = false
	scene.faceit_workspace = false
	scene.faceit_login_required = false
	scene.faceit_tab = "PLAY"
	_show_page("OVERVIEW")

func _faceit_search_player(entry: LineEdit) -> void:
	if not is_instance_valid(entry) or scene.match_busy or scene.activity_busy or scene.faceit_login_required or not State.FaceitAccounts.signed_in(scene.career):
		return
	scene.ladder_search = entry.text.strip_edges()
	# Platform-wide search must not inherit a narrow ranking filter.
	scene.ladder_filter = "ALL"
	scene.ladder_sort = "ELO"
	scene.ladder_sort_ascending=false
	scene.ladder_page = 0
	_show_page("LADDER")

func _faceit_profile() -> void:
	if scene.match_busy or scene.activity_busy:
		return
	if scene.room_open:
		scene.room_open = false
	scene._open_profile("you","FACEIT")

func _faceit_open_play() -> void:
	if scene.match_busy or scene.activity_busy or scene.room_simulator!=null or not scene.pending_lobby.is_empty():
		return
	# Use the tab route so a completed match archive cannot mask the lobby.
	scene._set_faceit_tab("ACCOUNTS" if scene.faceit_login_required or not State.FaceitAccounts.signed_in(scene.career) else "PLAY")

# Fixed chrome is outside the scrolling content. Sections remain real nodes,
# so round updates and existing control references keep working on every tab.
func _clear_fixed_page_bar() -> void:
	scene.page_sections.clear()
	scene.page_section_buttons.clear()
	scene.section_key = ""
	for child in scene.fixed_page_bar.get_children():
		scene.fixed_page_bar.remove_child(child)
		child.queue_free()
	scene.fixed_page_bar.hide()

func _clear_orphan_chat_navigation() -> void:
	# Older FACEIT compact-chat builds accidentally attached unread/latest
	# controls beside the outer page ScrollContainer. Those controls survive
	# page rebuilds, so remove only that known orphan location. Real chat
	# navigation lives inside its own conversation panel and is untouched.
	if not is_instance_valid(scene.page_scroll): return
	var chrome_parent := scene.page_scroll.get_parent()
	if not chrome_parent is Control: return
	for child in chrome_parent.get_children():
		if child.name!="ChatUnreadNavigation": continue
		chrome_parent.remove_child(child)
		child.queue_free()

func _section_bar(key: String, options: Array, default_section: String) -> HFlowContainer:
	scene.section_key = key
	var bar := HFlowContainer.new()
	bar.name = "PageSectionTabs"
	bar.add_theme_constant_override("h_separation",4)
	bar.add_theme_constant_override("v_separation",3)
	scene.fixed_page_bar.add_child(bar)
	var selected := str(scene.section_preferences.get(key,default_section))
	for item in options:
		var id := str(item[0])
		var title := str(item[1] if scene.ui_language=="ru" else item[2])
		var button: Button = scene._button(title,Callable(scene,"_select_page_section").bind(id),id==selected)
		button.name = "PageSection_"+id
		button.toggle_mode = true
		button.set_pressed_no_signal(id==selected)
		scene.page_section_buttons[id]=button
		bar.add_child(button)
	return bar

func _section_content(id: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.name = "PageContent_"+id
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_constant_override("separation",4 if scene.get_viewport_rect().size.y<820.0 or scene.section_key=="MATCH" else 6)
	scene.page_container.add_child(section)
	scene.page_sections[id]=section
	return section

func _select_page_section(id: String, reset_scroll: bool = true) -> void:
	if not scene.page_sections.has(id):
		return
	if scene.section_key=="CALENDAR" and scene.planner_running and id!="PLAN":
		return
	var next_section: Control = scene.page_sections[id]
	if scene.section_key=="PERSONAL_STATS" and scene.faceit_workspace:
		State.Views.StatsUI.FaceitChrome.select_section(scene,id)
		if next_section.get_child_count()==0:
			State.Views.StatsUI.build_faceit_section(scene,id,next_section)
			# The initial section goes through the full page pass below _show_page.
			if reset_scroll:
				State.InterfaceUI.stabilize_layout(next_section)
				State.FaceitPalette.faceit_controls(next_section)
	if scene.section_key=="CALENDAR" and id=="WEEK":
		if not scene.match_busy and not scene.activity_busy and not scene.planner_running and (bool(scene.get_meta("calendar_month_dirty",false)) or int(scene.get_meta("calendar_month_rendered_day",-1))!=int(scene.career["day"])):
			State.MonthView.build(scene, next_section)
		elif next_section.has_meta("calendar_month_view_seed"):
			# Use the view captured when the page opened, not live career
			# state from the middle of a running calendar transaction.
			var view: Dictionary = next_section.get_meta("calendar_month_view_seed")
			next_section.remove_meta("calendar_month_view_seed")
			scene._mount_calendar_month_view(next_section,view)
			State.InterfaceUI.stabilize_layout(next_section)
	if scene.section_key=="TRAINING":
		# A day/identity change may arrive just before a deferred clock refresh.
		if reset_scroll and not scene._training_page_current():
			scene.section_preferences[scene.section_key]=id
			_show_page(scene.active_page)
			scene.page_scroll.set_deferred("scroll_vertical",0)
			return
		if next_section.get_child_count()==0:
			var started:=Time.get_ticks_usec()
			State.Views.TrainingView.build_section(scene, id,next_section)
			# Initial display is already polished by _show_page.
			if reset_scroll: State.InterfaceUI.stabilize_layout(next_section)
			scene._note_ui_stall("training_section:"+id,started)
	if scene.section_key=="MATCH" and next_section.has_meta("pending_match_report"):
		next_section.remove_meta("pending_match_report")
		State.Views.MatchRoomView.build_report(scene, id,next_section)
		State.InterfaceUI.stabilize_layout(next_section)
		if scene.faceit_workspace:
			State.FaceitPalette.faceit_controls(next_section)
	if scene.section_key=="CLUB_MARKET" and next_section.has_meta("build_market"):
		var build_market: Callable=next_section.get_meta("build_market")
		next_section.remove_meta("build_market")
		build_market.call()
	if scene.section_key=="PRO_SCENE" and not bool(next_section.get_meta("hltv_built",false)):
		scene.section_preferences[scene.section_key]=id
		_show_page(scene.active_page)
		return
	var section_changed := not next_section.visible
	scene.section_preferences[scene.section_key]=id
	if scene.section_key=="MATCH":
		scene.room_details_open = id=="STATS"
	for key in scene.page_sections:
		var section: Control = scene.page_sections[key]
		if key!=id and section.visible: State.Motion.reset(section)
		section.visible = key==id
	if scene.section_key=="CALENDAR" and id=="TODAY" and scene.morning_start_stamp>=0 and (section_changed or not reset_scroll):
		# The hidden clock does not need continuous writes. Project the same
		# settled presentation cursor before a newly revealed tab can paint.
		scene.clock_morning.draw_morning_today_clock(scene.clock_morning.morning_visible_stamp())
	for key in scene.page_section_buttons:
		var button: Button = scene.page_section_buttons[key]
		button.set_pressed_no_signal(key==id)
		if scene.section_key=="MATCH":
			State.Views.MatchBoard.style_tab(button,key==id)
		elif scene.faceit_workspace and scene.section_key=="PERSONAL_STATS":
			continue # The statistics header owns its selected and idle styles.
		elif scene.faceit_workspace:
			State.FaceitPortal.decorate_button(scene,button,key==id)
		elif scene.section_key=="CALENDAR":
			# Native toggle styles are scoped to this route by CalendarUI.mount.
			continue
		elif scene.section_key=="TRAINING":
			State.Views.AimTrainingBoard.style_tab(button,key==id)
		elif State.CyberDesign.is_hltv(scene.active_page):
			State.CyberDesign.Portal.tab(button,key==id)
		elif State.CyberDesign.enabled(scene.active_page):
			State.CyberDesign.action(button,key==id,State.CyberDesign.page_accent(scene.active_page),scene.active_page)
	if reset_scroll:
		scene.page_scroll.scroll_vertical = 0
		scene.page_scroll.set_deferred("scroll_vertical",0)
		if section_changed and scene.animate_pages:
			State.Motion.reveal(next_section,0.11,0.88)

func _finish_sections(default_section: String) -> void:
	var selected := str(scene.section_preferences.get(scene.section_key,default_section))
	if not scene.page_sections.has(selected):
		selected = default_section
	if scene.section_key=="CALENDAR" and scene.planner_running:
		selected = "PLAN"
	_select_page_section(selected,false)

func _faceit_jump_to(anchor: String) -> void:
	var target := scene.page_container.find_child(anchor,true,false) as Control
	if is_instance_valid(target):
		for id in scene.page_sections:
			if scene.page_sections[id].is_ancestor_of(target):
				_select_page_section(str(id))
				break
		scene.page_scroll.ensure_control_visible.call_deferred(target)

func _refresh_topbar() -> void:
	# _show_page has already built the FACEIT strip from the committed world.
	# Repeating its complete population scan here blocks the same UI frame.
	scene._refresh_clock(false)
	scene.career_status_label.text = "%s\n%s" % [str(scene.career.get("player_name", "ROOKIE")), State.InterfaceUI.career_status(State.ContractData.status(scene.career),scene.ui_language)]
	scene.career_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _cyber_band() -> int:
	if scene.active_page=="OVERVIEW":
		var start_page: Script=load("res://scripts/browser_start_page.gd")
		return 30000+int(start_page.layout_band(scene))
	if scene.active_page=="INBOX" and is_instance_valid(scene.page_scroll):
		var mail_width := scene.page_scroll.size.x
		return 20000+(2 if mail_width>=1400.0 else (1 if mail_width>=1080.0 else 0))*100+floori(scene.page_scroll.size.y/64.0)
	if scene.active_page=="FACEIT_MONTHLY":
		var monthly_layout: Script=load("res://scripts/faceit_monthly_layout.gd")
		return 10000+int(monthly_layout.band(monthly_layout.content_width(scene)))
	# Width predicates in legacy screens use three logical coordinate spaces:
	# workspace, raw scroll allocation and the root viewport. Track all three
	# until every page uses its own container, rather than losing reflow at
	# e.g. 1450/1500 (LIVE, market, profiles) under the 100% baseline.
	var workspace := State.InterfaceUI.workspace_size(scene)
	var viewport := scene.get_viewport_rect().size
	var scroll_width: float=scene.page_scroll.size.x if is_instance_valid(scene.page_scroll) and scene.page_scroll.size.x>100.0 else workspace.x+40.0
	var boundaries := [380.0,400.0,460.0,470.0,510.0,520.0,540.0,560.0,600.0,620.0,640.0,650.0,660.0,680.0,710.0,740.0,750.0,760.0,780.0,800.0,820.0,825.0,850.0,860.0,880.0,900.0,920.0,940.0,950.0,980.0,1000.0,1030.0,1050.0,1060.0,1080.0,1100.0,1120.0,1128.0,1150.0,1160.0,1180.0,1190.0,1200.0,1220.0,1240.0,1250.0,1280.0,1300.0,1370.0,1390.0,1400.0,1450.0,1500.0,1530.0,1550.0,1600.0,1800.0]
	var signature := 0
	for width in [workspace.x,scroll_width,viewport.x]:
		var band := 0
		for boundary in boundaries:
			if float(width)>=float(boundary): band+=1
		signature=signature*64+band
	var height_band := 0
	for boundary in [620.0,720.0,760.0,800.0,820.0,850.0,900.0,910.0,950.0,1000.0,1050.0,1100.0,1150.0,1200.0]:
		if viewport.y>=boundary: height_band+=1
	signature=signature*16+height_band
	if scene.active_page=="TRAINING":
		# After a session the calendar header disappears on the next layout pass.
		# The workspace can cross the compact threshold without a window resize.
		signature=signature*2+int(workspace.y>=State.Views.TrainingView.FULL_HEIGHT)
	if scene.active_page=="AIM":
		var monthly: Script=load("res://scripts/aim_monthly_ui.gd")
		signature=signature*16+int(monthly.visible_rows(scene,false))+int(workspace.y>=850.0)*2
	if scene.active_page=="FACEIT" and scene.faceit_tab=="MATCHES" and not scene.has_meta("faceit_archive_view"):
		signature=signature*2+int(scene.get_tree().root.size.y>=900)
	return signature

func _cyber_resize() -> void:
	if not is_instance_valid(scene.page_scroll):
		return
	if not scene.startup_complete or scene.cyber_resize_queued or scene.active_page not in ["OVERVIEW","SCRIMS","CAREER","SOCIAL","LIVE","PROFILE","STATS","TRAINING","AIM","CYBERSHOKE","CS_UPDATES","MARKET","SKIN_MARKET","CASE_RUSH","DARKNET","TOURNAMENTS","AWARDS","CALENDAR","CLUBS","LADDER","SCENE","ROSTER","FACEIT_SEASON","FACEIT_MONTHLY","FACEIT","PRO_STATS","INBOX","NEWS"] or scene.match_busy or scene.activity_busy:
		return
	if _cyber_band() != scene.cyber_layout_band:
		scene.cyber_resize_queued = true
		scene._cyber_reflow.call_deferred()

func _can_refresh_page() -> bool:
	if scene.scrim_live!=null: return false
	# A live presence/layout refresh must not replace an unsaved LINK editor.
	if scene.active_page=="SOCIAL" and scene.social_tab=="LINK_PROFILE" and is_instance_valid(scene.page_container):
		var editor:=scene.page_container.find_child("LinkIdentityPanel",true,false)
		if is_instance_valid(editor) and bool(editor.get_meta("link_edit_dirty",false)):
			return false
	var focus: Control = scene.get_viewport().gui_get_focus_owner()
	return not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not focus is LineEdit and not focus is TextEdit

func _cyber_reflow() -> void:
	scene.cyber_resize_queued = false
	if not scene.startup_complete or scene.match_busy or scene.activity_busy or scene.active_page not in ["OVERVIEW","SCRIMS","CAREER","SOCIAL","LIVE","PROFILE","STATS","TRAINING","AIM","CYBERSHOKE","CS_UPDATES","MARKET","SKIN_MARKET","CASE_RUSH","DARKNET","TOURNAMENTS","AWARDS","CALENDAR","CLUBS","LADDER","SCENE","ROSTER","FACEIT_SEASON","FACEIT_MONTHLY","FACEIT","PRO_STATS","INBOX","NEWS"]:
		return
	if State.CyberDesign.enabled(scene.active_page) and not _can_refresh_page():
		return
	if _cyber_band() != scene.cyber_layout_band:
		_show_page(scene.active_page)
