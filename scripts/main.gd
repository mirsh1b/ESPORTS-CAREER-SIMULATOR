extends "res://scripts/main/state.gd"

const OverviewView = preload("res://scripts/career_home_view.gd")

var startup_controller := preload("res://scripts/main/startup.gd").new(self)
var navigation_controller := preload("res://scripts/main/navigation.gd").new(self)
var overview_controller := preload("res://scripts/main/overview.gd").new(self)
var training_controller := preload("res://scripts/main/training.gd").new(self)
var party_controller := preload("res://scripts/main/party.gd").new(self)
var search_controller := preload("res://scripts/main/search.gd").new(self)
var room_controller := preload("res://scripts/main/room.gd").new(self)
var profiles_controller := preload("res://scripts/main/profiles.gd").new(self)
var friends_controller := preload("res://scripts/main/friends.gd").new(self)
var widgets_controller := preload("res://scripts/main/widgets.gd").new(self)
var career_controller := preload("res://scripts/main/career.gd").new(self)
var mail_controller := preload("res://scripts/main/mail.gd").new(self)
var settings_controller := preload("res://scripts/main/settings.gd").new(self)
var session_controller := preload("res://scripts/main/session.gd").new(self)
var refresh_controller := preload("res://scripts/main/refresh.gd").new(self)
var activities_controller := preload("res://scripts/main/activities.gd").new(self)
var planner_controller := preload("res://scripts/main/planner.gd").new(self)
var calendar_controller := preload("res://scripts/main/calendar.gd").new(self)
var live_controller := preload("res://scripts/main/live.gd").new(self)
var accounts_controller := preload("res://scripts/main/accounts.gd").new(self)
var social_controller := preload("res://scripts/main/social.gd").new(self)

func _init() -> void:
	# Tie suspended timers and calendar steps to this scene, outside its visible controls.
	add_child(aim_duels, false, Node.INTERNAL_MODE_BACK)
	add_child(aim_cups, false, Node.INTERNAL_MODE_BACK)
	add_child(dm_session, false, Node.INTERNAL_MODE_BACK)
	add_child(clock_advance, false, Node.INTERNAL_MODE_BACK)
	add_child(clock_idle, false, Node.INTERNAL_MODE_BACK)
	add_child(clock_morning, false, Node.INTERNAL_MODE_BACK)
	add_child(startup_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(navigation_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(training_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(party_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(search_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(room_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(career_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(mail_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(session_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(activities_controller, false, Node.INTERNAL_MODE_BACK)
	add_child(planner_controller, false, Node.INTERNAL_MODE_BACK)

func _ready() -> void:
	ComputeScheduler.start_dispatcher()
	# Set the shared interface density before startup yields or creates the career HUD.
	get_window().content_scale_factor = ui_scale
	await _initialize_startup()
	startup_finished = true

func _confirm_return_to_menu() -> void:
	session_controller._confirm_return_to_menu()

func _confirm_quit_game() -> void:
	session_controller._confirm_quit_game()

func _confirm_session_end(quit_game: bool) -> void:
	session_controller._confirm_session_end(quit_game)

func _return_to_menu() -> void:
	await session_controller._return_to_menu()

func _t(value: String) -> String:
	return InterfaceUI.translate(value, ui_language)

func _advance_clock(minutes: int, occupied: bool = false, extra_excluded: Array = [], smooth: bool = false, refresh_clock: bool = true, settled_progress: Callable = Callable(), stop_requested: Callable = Callable(), idle_max: bool = false, rest: Calendar.ManualRest = null) -> void:
	await clock_advance.advance_clock(minutes, occupied, extra_excluded, smooth, refresh_clock, settled_progress, stop_requested, idle_max, rest)

func _planner_stop_requested() -> bool:
	return clock_advance.planner_stop_requested()

func _advance_planner_clock(minutes: int, occupied: bool = false, extra_excluded: Array = [], interrupt_sleep: bool=false) -> void:
	await clock_advance.advance_planner_clock(minutes, occupied, extra_excluded, interrupt_sleep)

func _prepare_live_segment(start: int,minutes: int) -> void:
	clock_advance.prepare_live_segment(start, minutes)

func _advance_live_segment(start: int, minutes: int, excluded: Array, tree: SceneTree = null, dispatch: Variant = null) -> void:
	await clock_advance.advance_live_segment(start, minutes, excluded, tree, dispatch)

func _build_clock_controls(parent: Control, global: bool = false) -> void:
	clock_controls.build_clock_controls(parent, global)

func _scoped_clock_speed_pressed(speed: float, scope: int, owner: Button, generation: int) -> void:
	clock_controls.scoped_clock_speed_pressed(speed, scope, owner, generation)

func _playing_room() -> bool:
	return clock_controls.playing_room()

func _set_room_speed(speed: float) -> void:
	clock_controls.set_room_speed(speed)

func _dm_clock_available() -> bool:
	return clock_controls.dm_clock_available()

func _dm_clock_button_defocused() -> bool:
	return clock_controls.dm_clock_button_defocused()

func _clock_toggle_pressed() -> void:
	clock_controls.clock_toggle_pressed()

func _clock_speed_pressed(speed: float,dm_only: bool = false) -> void:
	clock_controls.clock_speed_pressed(speed, dm_only)

func _dm_watch_speeds() -> Array:
	return clock_controls.dm_watch_speeds()

func _refresh_time_controls() -> void:
	clock_controls.refresh_time_controls()

func _set_morning_speed(speed: float) -> void:
	clock_playback.set_morning_speed(speed)

func _set_clock_speed(speed: float,dm_only: bool = false) -> void:
	clock_playback.set_clock_speed(speed, dm_only)

func _notification(what: int) -> void:
	if what==NOTIFICATION_PAUSED or what==NOTIFICATION_DISABLED:
		_max_pacing.stop()

var _final_quit:=false

func _exit_tree() -> void:
	_max_pacing.stop()
	ComputeScheduler.stop_dispatcher()
	if is_instance_valid(Soundtrack): Soundtrack.set_radio_embedded(false)
	Chronicle.clear_index()
	NPCActivity.clear_runtime_memos()
	DM.ScopeIndex.clear()
	VisualAssets.clear_cache()
	VisualKit.clear_cache()
	MemoryNativeIcons.clear_cache()
	MemoryBrowserArt.clear_cache()
	MemoryPortraits.clear_cache()
	MemoryDMArt.clear_cache()
	if is_instance_valid(SaveManager): SaveManager.release_runtime_prehistory(career)
	if _final_quit:
		preload("res://scripts/save_manager/exit_release.gd").new().run(career)

func _pause_clock(_save: bool = true, user_input: bool = false) -> void:
	_max_pacing.stop()
	clock_playback.pause_clock(_save, user_input)

func _max_clock_running() -> bool:
	if not startup_complete or career.is_empty() or closing_career or close_requested or _close_save_failed: return false
	if _player_boundary_pending or clock_playback.clock_input_recent() or match_busy or planner_running: return false
	if activity_busy:
		if activity_name=="REST": return rest_speed==0
		return activity_name=="END DAY / SLEEP" and morning_speed==MorningSkipSpeed.MAXIMUM and not _morning_cancel
	return clock_running and clock_speed==ClockRates.CLOCK_MAX_SPEED and not is_instance_valid(role_choice_window) and not has_node("RestOptions")

func _process(delta: float) -> void:
	clock_idle.paint(delta)

func _await_player_boundary() -> bool:
	return await clock_idle.await_player_boundary()

func _idle_segment_committed(stamp: int) -> void:
	clock_idle.idle_segment_committed(stamp)

func _toggle_clock() -> void:
	clock_playback.toggle_clock()

func _aim_open_platform_profile(id: String) -> void:
	aim_navigation.open_platform_profile(id)

func _aim_back_from_platform_profile() -> void:
	aim_navigation.back_from_platform_profile()

func _aim_switch_tab(tab: String) -> void:
	aim_navigation.switch_tab(tab)

func _aim_close() -> void:
	aim_navigation.close()

func _aim_filter_history(index: int) -> void:
	aim_navigation.filter_history(index)

func _aim_pick_history(index: int) -> void:
	aim_navigation.pick_history(index)

func _aim_history_turn(delta: int) -> void:
	aim_navigation.history_turn(delta)

func _aim_select_mode(index: int) -> void:
	aim_navigation.select_mode(index)

func _aim_find_money(stake: int) -> void:
	await aim_duels.find_money(stake)

func _aim_cancel_search() -> void:
	aim_duels.cancel_search()

func _aim_find() -> void:
	await aim_duels.find()

func _aim_decline(ticket: int) -> void:
	await aim_duels.decline(ticket)

func _refresh_aim_pairing() -> void:
	aim_duels.refresh_aim_pairing()

func _open_duel_offers() -> void:
	aim_duels.open_duel_offers()

func _build_duel_challenges(parent: Control) -> void:
	aim_duels.build_duel_challenges(parent)

func _respond_duel_offer(id: String,accept: bool) -> void:
	await aim_duels.respond_duel_offer(id, accept)

func _aim_play(cup: bool = false,challenge_id: String = "",money: bool = false,ranked_ticket: int=0) -> void:
	await aim_duels.play(cup, challenge_id, money, ranked_ticket)

func _aim_pick_cup(id: String) -> void:
	aim_cups.pick_cup(id)

func _aim_enter_cup() -> void:
	await aim_cups.enter_cup()

func _aim_leave_cup() -> void:
	await aim_cups.leave_cup()

func _dm_tab(tab: String) -> void:
	dm_lobby.switch_tab(tab)

func _dm_open_platform_profile(id: String) -> void:
	dm_lobby.open_platform_profile(id)

func _dm_back_from_platform_profile() -> void:
	dm_lobby.back_from_platform_profile()

func _dm_refresh_coach() -> void:
	dm_coaching.refresh_coach()

func _dm_coach_buy(plan: int = 1,shown_cost: int = -1,shown_tier: int = -1) -> void:
	dm_coaching.coach_buy(plan, shown_cost, shown_tier)

func _dm_coach_prepare() -> void:
	dm_coaching.coach_prepare()

func _dm_coach_draft(displayed_day: int) -> void:
	dm_coaching.coach_draft(displayed_day)

func _dm_coach_week(first: int,shown: Array,weapon: String,style: String) -> void:
	dm_coaching.coach_week(first, shown, weapon, style)

func _dm_can_browse_servers() -> bool:
	return dm_lobby.can_browse_servers()

func _dm_select(index: int) -> void:
	dm_lobby.select(index)

func _dm_weapon_changed(index: int) -> void:
	dm_lobby.weapon_changed(index)

func _dm_style_changed(index: int) -> void:
	dm_lobby.style_changed(index)

func _dm_buy(plan: String) -> void:
	dm_lobby.buy(plan)

func _dm_alerts(enabled: bool) -> void:
	dm_lobby.alerts(enabled)

func _dm_leave_pressed() -> void:
	dm_session.leave_pressed()

func _dm_leave() -> void:
	dm_session.leave()

func _dm_roster_selected(active: Dictionary) -> bool:
	return dm_session.roster_selected(active)

func _dm_switch_view(active: Dictionary,roster: bool) -> bool:
	return dm_session.switch_view(active, roster)

func _dm_saved_roster_speed(active: Dictionary) -> float:
	return dm_session.saved_roster_speed(active)

func _dm_restore_roster_speed(active: Dictionary) -> void:
	dm_session.restore_roster_speed(active)

func _dm_voice_tail_visible(source: Dictionary,visit: int) -> bool:
	return dm_session.voice_tail_visible(source, visit)

func _dm_enter(pro: bool = false) -> void:
	await dm_session.enter(pro)

func _initialize_startup() -> void:
	await startup_controller._initialize_startup()

func _initialize_career_market() -> void:
	startup_controller._initialize_career_market()

func _build_shell() -> void:
	navigation_controller._build_shell()

func _show_page(page_id: String) -> void:
	navigation_controller._show_page(page_id)

func _apply_page_theme(page_id: String) -> void:
	navigation_controller._apply_page_theme(page_id)

func _open_career_page(page_id: String) -> void:
	navigation_controller._open_career_page(page_id)

func _faceit_can_resume() -> bool:
	return navigation_controller._faceit_can_resume()

func _faceit_enter_site(resume_route: bool = true) -> void:
	navigation_controller._faceit_enter_site(resume_route)

func _exit_faceit_workspace() -> void:
	await navigation_controller._exit_faceit_workspace()

func _faceit_search_player(entry: LineEdit) -> void:
	navigation_controller._faceit_search_player(entry)

func _faceit_profile() -> void:
	navigation_controller._faceit_profile()

func _faceit_open_play() -> void:
	navigation_controller._faceit_open_play()

func _section_bar(key: String, options: Array, default_section: String) -> HFlowContainer:
	return navigation_controller._section_bar(key, options, default_section)

func _section_content(id: String) -> VBoxContainer:
	return navigation_controller._section_content(id)

func _select_page_section(id: String, reset_scroll: bool = true) -> void:
	navigation_controller._select_page_section(id, reset_scroll)

func _finish_sections(default_section: String) -> void:
	navigation_controller._finish_sections(default_section)

func _refresh_topbar() -> void:
	navigation_controller._refresh_topbar()

func _cyber_resize() -> void:
	navigation_controller._cyber_resize()

func _can_refresh_page() -> bool:
	return navigation_controller._can_refresh_page()

func _cyber_reflow() -> void:
	navigation_controller._cyber_reflow()

func startup_layout_pending() -> bool:
	if not is_instance_valid(page_container): return false
	var home:=page_container.get_node_or_null("BrowserStartPage") as OverviewView
	return is_instance_valid(home) and home.is_visible_in_tree() and home.first_paint_pending

func _build_overview() -> void:
	overview_controller._build_overview()

func _showing_faceit_archive() -> bool:
	return overview_controller._showing_faceit_archive()

func _build_faceit() -> void:
	overview_controller._build_faceit()

func _build_faceit_party(parent: Control) -> void:
	overview_controller._build_faceit_party(parent)

func _build_faceit_activity(parent: Control) -> void:
	overview_controller._build_faceit_activity(parent)

func _build_faceit_queue(parent: Control) -> void:
	overview_controller._build_faceit_queue(parent)

func _refresh_queue_action(initial: bool = false) -> void:
	overview_controller._refresh_queue_action(initial)

func _roster_club_schedule(tag: String,compact: bool) -> void:
	training_controller._roster_club_schedule(tag, compact)

func _open_retired_archive(archive: ItemList) -> void:
	training_controller._open_retired_archive(archive)

func _training_scope() -> Array:
	return training_controller._training_scope()

func _training_page_current() -> bool:
	return training_controller._training_page_current()

func _training_clock_revision() -> int:
	return training_controller._training_clock_revision()

func _training_board_navigate(target: String) -> void:
	training_controller._training_board_navigate(target)

func _training_board_selected(kind: String) -> void:
	training_controller._training_board_selected(kind)

func _training_skill_view_changed(days: int,key: String) -> void:
	training_controller._training_skill_view_changed(days, key)

func _training_skill_details(details: VBoxContainer) -> void:
	training_controller._training_skill_details(details)

func _toggle_training_history(bar: Control,current_roots: Array,historical_roots: Array,historical_day: int) -> void:
	training_controller._toggle_training_history(bar, current_roots, historical_roots, historical_day)

func _tournament_day() -> void:
	training_controller._tournament_day()

func _open_analysis_training(focus: String) -> void:
	training_controller._open_analysis_training(focus)

func _open_analysis_dm(report: Dictionary) -> void:
	await training_controller._open_analysis_dm(report)

func _focus_analysis_training(focus: String) -> void:
	training_controller._focus_analysis_training(focus)

func _train(category: String) -> void:
	await training_controller._train(category)

func _toggle_party(enabled: bool, id: String) -> void:
	await party_controller._toggle_party(enabled, id)

func _open_npc_parties(id: String="") -> void:
	party_controller._open_npc_parties(id)

func _request_join_npc_party(id: String,_public_lfg: bool = true,expected_members: Array = [],expected_offer: Dictionary = {}) -> void:
	await party_controller._request_join_npc_party(id, _public_lfg, expected_members, expected_offer)

func _npc_party_now() -> int:
	return party_controller._npc_party_now()

func _npc_party_ready() -> bool:
	return party_controller._npc_party_ready()

func _npc_party_ready_button() -> Button:
	return party_controller._npc_party_ready_button()

func _toggle_npc_party_ready(button: Button,host: Dictionary,leader: String,generation: int) -> void:
	party_controller._toggle_npc_party_ready(button, host, leader, generation)

func _npc_party_caption() -> String:
	return party_controller._npc_party_caption()

func _npc_party_end(message: String) -> void:
	party_controller._npc_party_end(message)

func _npc_party_depart(message: String) -> void:
	party_controller._npc_party_depart(message)

func _leave_party_from_panel(npc_led: bool,cancel_search: bool=false,search_id: int=-1) -> void:
	await party_controller._leave_party_from_panel(npc_led, cancel_search, search_id)

func _leave_npc_host_party() -> void:
	await party_controller._leave_npc_host_party()

func _npc_party_record_rejection(leader: String,action: String) -> void:
	party_controller._npc_party_record_rejection(leader, action)

func _npc_party_event(speaker: String, message: String) -> void:
	party_controller._npc_party_event(speaker, message)

func _npc_party_after_match(result: Dictionary) -> void:
	party_controller._npc_party_after_match(result)

func _npc_party_tick() -> void:
	party_controller._npc_party_tick()

func _leave_party_for_sleep() -> void:
	party_controller._leave_party_for_sleep()

func _leave_party_for_activity() -> void:
	party_controller._leave_party_for_activity()

func _leave_own_party() -> void:
	await party_controller._leave_own_party()

func _prune_guest_party() -> void:
	party_controller._prune_guest_party()

func _run_match(npc_started: bool=false) -> void:
	await search_controller._run_match(npc_started)

func _refresh_queue_count(refresh_population: bool = true) -> void:
	search_controller._refresh_queue_count(refresh_population)

func _refresh_search_console() -> void:
	search_controller._refresh_search_console()

func _player_cancel_search() -> void:
	search_controller._player_cancel_search()

func _cancel_search(refresh: bool = true) -> void:
	search_controller._cancel_search(refresh)

func _decline_match(expired: bool = false) -> void:
	search_controller._decline_match(expired)

func _accept_match() -> void:
	search_controller._accept_match()

func _refresh_role_preview() -> void:
	room_controller._refresh_role_preview()

func _choose_match_role(role: String) -> void:
	room_controller._choose_match_role(role)

func _choose_ct(position: String) -> void:
	room_controller._choose_ct(position)

func _set_insist(value: bool) -> void:
	room_controller._set_insist(value)

func _confirm_roles() -> void:
	await room_controller._confirm_roles()

func _choose_incident(action: String) -> void:
	room_controller._choose_incident(action)

func _toggle_room_pause() -> void:
	room_controller._toggle_room_pause()

func _room_our_ct() -> bool:
	return room_controller._room_our_ct()

func _refresh_economy_preview() -> void:
	room_controller._refresh_economy_preview()

func _match_team_name(side: int) -> String:
	return room_controller._match_team_name(side)

func _request_rematch() -> void:
	await room_controller._request_rematch()

func _finish_match(result: Dictionary) -> void:
	room_controller._finish_match(result)

func _open_previous_room() -> void:
	room_controller._open_previous_room()

func _close_room() -> void:
	room_controller._close_room()

func _toggle_match_details() -> void:
	room_controller._toggle_match_details()

func _set_profile_tab(tab: String) -> void:
	profiles_controller._set_profile_tab(tab)

func _open_context_profile(id: String, requested_tab: String = "") -> void:
	profiles_controller._open_context_profile(id, requested_tab)

func _open_link_dm(id: String) -> void:
	profiles_controller._open_link_dm(id)

func _save_link_private() -> void:
	profiles_controller._save_link_private()

func _profile_room_settled() -> bool:
	return profiles_controller._profile_room_settled()

func _open_link_identity(id: String,expected_uid: String="") -> void:
	profiles_controller._open_link_identity(id, expected_uid)

func _back_from_link_identity(id: String) -> void:
	profiles_controller._back_from_link_identity(id)

func _open_profile(id: String, requested_tab: String = "", restored_view: int = -1) -> void:
	profiles_controller._open_profile(id, requested_tab, restored_view)

func _back_from_profile() -> void:
	profiles_controller._back_from_profile()

func _open_club_page(tag: String,view: int=0,source_profile_id: String="") -> void:
	profiles_controller._open_club_page(tag, view, source_profile_id)

func _profile_hover_color() -> Color:
	return profiles_controller._profile_hover_color()

func _nickname_button(id: String, caption: String, font_size: int = 13, tint: Color = TEXT, show_club: bool=false) -> Button:
	return profiles_controller._nickname_button(id, caption, font_size, tint, show_club)

func _preview_profile(id: String) -> void:
	profiles_controller._preview_profile(id)

func _add_match_friend_action(parent: Control, id: String) -> void:
	friends_controller._add_match_friend_action(parent, id)

func _refresh_match_friend_buttons() -> void:
	friends_controller._refresh_match_friend_buttons()

func _add_match_friend_notice(parent: Control) -> void:
	friends_controller._add_match_friend_notice(parent)

func _match_friend_action(id: String) -> void:
	friends_controller._match_friend_action(id)

func _set_friend(id: String, enabled: bool) -> void:
	friends_controller._set_friend(id, enabled)

func _respond_friend_request(id: String, accept: bool) -> void:
	friends_controller._respond_friend_request(id, accept)

func _set_follow(id: String,enabled: bool) -> void:
	friends_controller._set_follow(id, enabled)

func _cancel_friend_request(id: String) -> void:
	friends_controller._cancel_friend_request(id)

func _respond_invite(id: String, accept: bool) -> void:
	friends_controller._respond_invite(id, accept)

func _add_prospect_badge(parent: Control, kind: String) -> void:
	widgets_controller._add_prospect_badge(parent, kind)

func _refresh_match_chat() -> void:
	widgets_controller._refresh_match_chat()

func _update_room_score(room_just_built: bool = false) -> void:
	widgets_controller._update_room_score(room_just_built)

func _on_map_selected(index: int) -> void:
	widgets_controller._on_map_selected(index)

func _build_map_cards(parent: Control = null) -> void:
	widgets_controller._build_map_cards(parent)

func _profile_button(id: String, title: String, icon_size: int = 32, min_width: int = 120, requested_tab: String = "", show_club: bool=false, context: Dictionary={}) -> Button:
	return widgets_controller._profile_button(id, title, icon_size, min_width, requested_tab, show_club, context)

func _hltv_profile_hint(button: Button,id: String,title: String) -> void:
	widgets_controller._hltv_profile_hint(button, id, title)

func _add_page_header(kicker: String, title: String, description: String) -> void:
	widgets_controller._add_page_header(kicker, title, description)

func _add_stat_card(parent: Control, title: String, value: String, note: String) -> void:
	widgets_controller._add_stat_card(parent, title, value, note)

func _card(parent: Control, heading: String = "", subheading: String = "", min_height: float = 0.0) -> VBoxContainer:
	return widgets_controller._card(parent, heading, subheading, min_height)

func _badge(text_value: String, background: Color, foreground: Color) -> PanelContainer:
	return widgets_controller._badge(text_value, background, foreground)

func _button(text_value: String, callback: Callable, accent: bool) -> Button:
	return widgets_controller._button(text_value, callback, accent)

func _label(text_value: String, size: int, color: Color, strong: bool) -> Label:
	return widgets_controller._label(text_value, size, color, strong)

func _make_style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
	return widgets_controller._make_style(background, border, radius)

func _progress(value: float, fill_color: Color) -> ProgressBar:
	return widgets_controller._progress(value, fill_color)

func _signed(value: int) -> String:
	return widgets_controller._signed(value)

func _open_pro_link_setup() -> void:
	career_controller._open_pro_link_setup()

func _career_action(action: String, tag: String = "") -> void:
	await career_controller._career_action(action, tag)

func _career_button(parent: Control, title: String, action: String, tag: String = "", accent: bool = false) -> void:
	career_controller._career_button(parent, title, action, tag, accent)

func _career_line(parent: Control, value: String, strong: bool = false) -> void:
	career_controller._career_line(parent, value, strong)

func _build_career() -> void:
	career_controller._build_career()

func _career_progress(parent: Control) -> void:
	career_controller._career_progress(parent)

func _open_role_choice(required: bool = false) -> void:
	career_controller._open_role_choice(required)

func _set_preferred_role(role: String) -> void:
	career_controller._set_preferred_role(role)

func _train_role(role: String) -> void:
	await career_controller._train_role(role)

func _career_condition(parent: Control) -> void:
	career_controller._career_condition(parent)

func _career_goals(goal_parent: Control) -> void:
	career_controller._career_goals(goal_parent)

func _career_transfer(transfer_parent: Control) -> void:
	career_controller._career_transfer(transfer_parent)

func _mail_refresh() -> void:
	mail_controller._mail_refresh()

func _mail_open(id: int) -> void:
	mail_controller._mail_open(id)

func _mail_filter(value: String) -> void:
	mail_controller._mail_filter(value)

func _mail_page(delta: int) -> void:
	mail_controller._mail_page(delta)

func _mail_read_all() -> void:
	mail_controller._mail_read_all()

func _mail_action(action: String,id: int) -> void:
	await mail_controller._mail_action(action, id)

func _mail_clock_revision() -> int:
	return mail_controller._mail_clock_revision()

func _build_inbox() -> void:
	mail_controller._build_inbox()

func _build_menu() -> void:
	settings_controller._build_menu()

func _set_ui_preferences(_language: String, _scale: float, animations: bool, persist: bool = true) -> void:
	settings_controller._set_ui_preferences(_language, _scale, animations, persist)

func _set_npc_restriction(id: String, kind: String, enabled: bool) -> void:
	settings_controller._set_npc_restriction(id, kind, enabled)

func _join_community(name: String) -> void:
	settings_controller._join_community(name)

func _enter_qualification() -> void:
	settings_controller._enter_qualification()

func _save_faceit_social(declined_id: String = "") -> void:
	settings_controller._save_faceit_social(declined_id)

func _calendar_reason(kind: String) -> String:
	return settings_controller._calendar_reason(kind)

func _simulate_remaining() -> void:
	settings_controller._simulate_remaining()

func _select_cs_update(tab: String,serial: int) -> void:
	settings_controller._select_cs_update(tab, serial)

func _refresh_cs_updates() -> void:
	settings_controller._refresh_cs_updates()

func _refresh_strain_meters() -> void:
	settings_controller._refresh_strain_meters()

func _refresh_clock(refresh_faceit_population: bool=true) -> void:
	settings_controller._refresh_clock(refresh_faceit_population)

func _refresh_sleep_progress_ui() -> void:
	settings_controller._refresh_sleep_progress_ui()

func _on_save_finished(path: String, _success: bool) -> void:
	session_controller._on_save_finished(path, _success)

func _note_ui_stall(stage: String, started: int) -> void:
	session_controller._note_ui_stall(stage, started)

func _sample_runtime_memory() -> bool:
	return session_controller._sample_runtime_memory()

func get_autosave_interval_minutes() -> int:
	return session_controller.get_autosave_interval_minutes()

func set_autosave_interval_minutes(minutes: int) -> void:
	session_controller.set_autosave_interval_minutes(minutes)

func _update_autosave_deadline(minutes: int) -> void:
	session_controller._update_autosave_deadline(minutes)

func _periodic_checkpoint(before_capture: Callable = Callable()) -> bool:
	return session_controller._periodic_checkpoint(before_capture)

func _show_exit_dialog() -> void:
	session_controller._show_exit_dialog()

func _wait_for_close() -> void:
	session_controller._wait_for_close()

func _cancel_pending_close() -> void:
	session_controller._cancel_pending_close()

func _set_stay_after_exit_save(value: bool) -> void:
	session_controller._set_stay_after_exit_save(value)

func _request_force_exit() -> void:
	session_controller._request_force_exit()

func show_close_finalizing() -> void:
	# Only the accepted, verified quit reaches this callback. Stay, failed
	# writes, emergency close and returning to the menu keep their owners.
	_final_quit=closing_career
	session_controller.show_close_finalizing()

func _request_emergency_exit() -> void:
	session_controller._request_emergency_exit()

func prepare_close() -> bool:
	return await session_controller.prepare_close()

func begin_emergency_close() -> void:
	session_controller.begin_emergency_close()

func finish_emergency_close() -> void:
	await session_controller.finish_emergency_close()

func _is_faceit_play_dashboard() -> bool:
	return refresh_controller._is_faceit_play_dashboard()

func _live_page_interval() -> int:
	return refresh_controller._live_page_interval()

func _live_page_stamp() -> int:
	return refresh_controller._live_page_stamp()

func _live_page_rendered() -> void:
	refresh_controller._live_page_rendered()

func _mark_live_page_refresh() -> void:
	refresh_controller._mark_live_page_refresh()

func _live_page_safe() -> bool:
	return refresh_controller._live_page_safe()

func _flush_live_page_refresh() -> bool:
	return refresh_controller._flush_live_page_refresh()

func _timed_activity(kind: String, minutes: int, pacing_speed: int = 1) -> void:
	await activities_controller._timed_activity(kind, minutes, pacing_speed)

func _finish_activity() -> void:
	activities_controller._finish_activity()

func _can_start_rest() -> bool:
	return activities_controller._can_start_rest()

func _calendar_rest() -> void:
	activities_controller._calendar_rest()

func _calendar_rest_for(minutes: int, speed: int = 0, nap: bool = false) -> void:
	await activities_controller._calendar_rest_for(minutes, speed, nap)

func _morning_segment_committed(stamp: int) -> void:
	activities_controller._morning_segment_committed(stamp)

func _morning_stop_requested() -> bool:
	return activities_controller._morning_stop_requested()

func _blackout_sleep() -> void:
	await activities_controller.blackout_sleep()

func _calendar_sleep() -> void:
	await activities_controller._calendar_sleep()

func _remember_planner_draft(day: int, plan: Dictionary) -> void:
	planner_controller._remember_planner_draft(day, plan)

func _select_planner_day(day: int) -> void:
	planner_controller._select_planner_day(day)

func _save_planner_plan(day: int, plan: Dictionary, weekly: bool) -> void:
	planner_controller._save_planner_plan(day, plan, weekly)

func _clear_planner_day(day: int) -> void:
	planner_controller._clear_planner_day(day)

func _open_planner_coach() -> void:
	planner_controller._open_planner_coach()

func _set_planner_days(value: int) -> void:
	planner_controller._set_planner_days(value)

func _planner_settled_observer() -> Callable:
	return planner_controller._planner_settled_observer()

func _planner_show_committed_step(stamp: int, epoch: int) -> void:
	planner_controller._planner_show_committed_step(stamp, epoch)

func _refresh_planner_controls() -> void:
	planner_controller._refresh_planner_controls()

func _request_planner_site(site: String) -> void:
	planner_controller._request_planner_site(site)

func _cancel_calendar_simulation() -> void:
	planner_controller._cancel_calendar_simulation()

func _simulate_calendar_days() -> void:
	await planner_controller._simulate_calendar_days()

func _calendar_change_week(direction: int) -> void:
	calendar_controller._calendar_change_week(direction)

func _calendar_clock_revision() -> int:
	return calendar_controller._calendar_clock_revision()

func _mount_calendar_month_view(week_page: Control, view: Dictionary) -> void:
	calendar_controller._mount_calendar_month_view(week_page, view)

func _refresh_calendar_dashboard(s: Dictionary, settled_date: bool = true) -> void:
	calendar_controller._refresh_calendar_dashboard(s, settled_date)

func _calendar_dashboard_time_rail(minute: int) -> void:
	calendar_controller._calendar_dashboard_time_rail(minute)

func _build_calendar() -> void:
	calendar_controller._build_calendar()

func _open_live_list() -> void:
	live_controller._open_live_list()

func _set_live_filter(value: String) -> void:
	live_controller._set_live_filter(value)

func _toggle_live_follow(id: String,lobby: Dictionary={}) -> void:
	live_controller._toggle_live_follow(id, lobby)

func _watch_live(id: String) -> void:
	live_controller._watch_live(id)

func _build_live_matches() -> void:
	live_controller._build_live_matches()

func _choose_negotiation_style(index: int) -> void:
	live_controller._choose_negotiation_style(index)

func _back_teammate(id: String) -> void:
	live_controller._back_teammate(id)

func _rate_teammate(id: String, positive: bool) -> void:
	live_controller._rate_teammate(id, positive)

func _set_faceit_tab(tab: String) -> void:
	accounts_controller._set_faceit_tab(tab)

func _faceit_account_busy() -> bool:
	return accounts_controller._faceit_account_busy()

func _faceit_transition(action: String, value: String = "", pin: String = "", position := 0) -> void:
	accounts_controller._faceit_transition(action, value, pin, position)

func _faceit_sign_in_input(id: String, pin: LineEdit) -> void:
	accounts_controller._faceit_sign_in_input(id, pin)

func _faceit_delete_input(id: String) -> void:
	accounts_controller._faceit_delete_input(id)

func _faceit_create_input(entry: LineEdit) -> void:
	accounts_controller._faceit_create_input(entry)

func _faceit_rename_input(entry: LineEdit) -> void:
	accounts_controller._faceit_rename_input(entry)

func _faceit_sign_out() -> void:
	accounts_controller._faceit_sign_out()

func _faceit_pin_input(old_pin: LineEdit, new_pin: LineEdit) -> void:
	accounts_controller._faceit_pin_input(old_pin, new_pin)

func _faceit_set_avatar(choice: int) -> void:
	accounts_controller._faceit_set_avatar(choice)

func _reset_faceit_account_view(logged_out: bool = false) -> void:
	accounts_controller._reset_faceit_account_view(logged_out)

func _account_action(action: String, value: String) -> void:
	accounts_controller._account_action(action, value)

func _ask_boost_contact(target: String, contact: String) -> void:
	accounts_controller._ask_boost_contact(target, contact)

func _submit_faceit_report(id: String, reason: String) -> void:
	accounts_controller._submit_faceit_report(id, reason)

func _open_social_contact(id: String) -> void:
	social_controller._open_social_contact(id)

func _open_faceit_social(tab: String) -> void:
	social_controller._open_faceit_social(tab)

func _set_social_tab(tab: String) -> void:
	social_controller._set_social_tab(tab)

func _clear_social_contact() -> void:
	social_controller._clear_social_contact()

func _send_social_message(id: String,value: String,preserve_draft: bool=false) -> void:
	social_controller._send_social_message(id, value, preserve_draft)

func _social_action(id: String, action: String) -> void:
	social_controller._social_action(id, action)

func _favorite_friend(id: String) -> void:
	social_controller._favorite_friend(id)

func _remember_character_platform(site: String,id: String) -> void:
	social_controller._remember_character_platform(site, id)

func _return_from_character_platform(site: String,id: String) -> bool:
	return social_controller._return_from_character_platform(site, id)

func _faceit_open_platform_profile(id: String,expected_uid: String="") -> void:
	social_controller._faceit_open_platform_profile(id, expected_uid)
