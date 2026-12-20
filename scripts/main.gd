extends Control

const ClockRates = preload("res://scripts/clock/rates.gd")

const CareerColors = preload("res://scripts/career_ui/colors.gd")
const CareerShell = preload("res://scripts/career_ui/shell.gd")
const RestDialog = preload("res://scripts/calendar/rest_dialog.gd")
const MonthView = preload("res://scripts/calendar/month_view.gd")
const RoleDialog = preload("res://scripts/faceit/role_dialog.gd")
const IncidentDialog = preload("res://scripts/faceit/incident_dialog.gd")
const QueueView = preload("res://scripts/faceit/queue_view.gd")
const MatchBoard = preload("res://scripts/faceit/match_board.gd")
const MatchRoomView = preload("res://scripts/faceit/match_room.gd")
const TrainingView = preload("res://scripts/training/training_view.gd")
const PageRouter = preload("res://scripts/career_ui/page_router.gd")
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const Motion = preload("res://scripts/ui_motion.gd")
const DMProgress = preload("res://scripts/dm_progress.gd")
const MorningSkipSpeed = preload("res://scripts/morning_skip_speed.gd")
const LiveCenter = preload("res://scripts/faceit_live_center.gd")
const ProfileLiveMatch = preload("res://scripts/profile_live_match.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const Broadcast = preload("res://scripts/matchroom_broadcast.gd")
const MatchAnalysis = preload("res://scripts/match_analysis.gd")
const Memories = preload("res://scripts/career_memories.gd")
const PlayerMail = preload("res://scripts/player_mail.gd")
const CareerNetwork = preload("res://scripts/career_network.gd")
const MailUI = preload("res://scripts/player_mail_ui.gd")
var mail_filter := "ALL"
var mail_selected := 0
var mail_page := 0
var mail_notice := ""
var mail_query := ""
var mail_sort := 0
var mail_category := 0
const PartySessions = preload("res://scripts/party_sessions.gd")
const CaptainLFG = preload("res://scripts/faceit_party_recruitment.gd")
const NPCActivity = preload("res://scripts/npc_activity.gd")
const SharedQueue = preload("res://scripts/shared_faceit_queue.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const MemoryWatch=preload("res://scripts/runtime_memory_watch.gd")
const MemoryNativeIcons=preload("res://scripts/ui_native_icons.gd")
const MemoryBrowserArt=preload("res://scripts/browser_site_art.gd")
const MemoryPortraits=preload("res://scripts/player_portraits.gd")
const MemoryDMArt=preload("res://scripts/dm_loadout_art.gd")
var memory_watch: MemoryWatch
const Respect = preload("res://scripts/player_respect.gd")

const ProLiveUI = preload("res://scripts/pro_live_match_ui.gd")

const CyberDesign = preload("res://scripts/cyber_design.gd")
const VisualKit = preload("res://scripts/ui_visuals.gd")
const ExitDialogUI = preload("res://scripts/exit_dialog.gd")
const CareerModal = preload("res://scripts/career_modal.gd")
const BrowserShell = preload("res://scripts/browser_shell.gd")
var browser_shell: VBoxContainer
var browser_state := {}
var cyber_dashboard_script
var cyber_dashboard_checked := false
const ContractsWorkspace = preload("res://scripts/contracts_workspace.gd")
const CyberCareer = preload("res://scripts/cyber_career_ui.gd")

const DynamicCareer = preload("res://scripts/dynamic_career.gd")

const BuildInfo = preload("res://scripts/build_info.gd")

const ContractData = preload("res://scripts/career_contract_data.gd")

const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const RecoveryMeter = preload("res://scripts/recovery_meter.gd")

const GameData = preload("res://scripts/game_data.gd")
const MatchSimulator = preload("res://scripts/match_simulator.gd")
const ComputeScheduler = preload("res://scripts/compute_scheduler.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const MatchIncidents = preload("res://scripts/match_incidents.gd")
const FaceitWorld = preload("res://scripts/faceit_world.gd")
const FaceitAccounts = preload("res://scripts/faceit_accounts.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const BoostEvidence = preload("res://scripts/identity_boost_evidence.gd")
const FaceitPortal = preload("res://scripts/faceit_portal.gd")
const FaceitPalette = preload("res://scripts/ui_neutral_palette.gd")
const MusicUI = preload("res://scripts/music_settings_ui.gd")
const AutosavePreferencesUI = preload("res://scripts/autosave_preferences_ui.gd")
const OrdinaryClockPrefs = preload("res://scripts/ordinary_clock_prefs.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const RoleChoice = preload("res://scripts/role_choice.gd")
var role_choice_window: Window
const MatchmakingDesign = preload("res://scripts/faceit_matchmaking_design.gd")
const ProCareer = preload("res://scripts/pro_career.gd")
const ClubMarket = preload("res://scripts/club_market.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const GameSettings = preload("res://scripts/game_settings.gd")
const VisualAssets = preload("res://scripts/visual_assets.gd")
const PlayerProfile = preload("res://scripts/player_profile.gd")
const CareerProgress = preload("res://scripts/career_progress.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Planner = preload("res://scripts/career_planner.gd")
const PlannerUI = preload("res://scripts/career_planner_ui.gd")
const CalendarUI = preload("res://scripts/calendar_ui.gd")
const CalendarToday = preload("res://scripts/calendar_today_ui.gd")
const MonthUI = preload("res://scripts/calendar_month_ui.gd")
const CalendarJournal = preload("res://scripts/calendar_journal_ui.gd")
const AimUI = preload("res://scripts/aim_hub_ui.gd")
const AimDevelopmentUI = preload("res://scripts/aim_development_ui.gd")
const AimTrainingBoard = preload("res://scripts/aim_training_board.gd")
const DM = preload("res://scripts/cybershoke.gd")
const DMUI = preload("res://scripts/cybershoke_ui.gd")
const ProfileHover = preload("res://scripts/profile_hover.gd")
var dm_tab := "SERVERS"
var dm_server := 0
var dm_weapon := "AK-47"
var dm_style := "BALANCED"
var dm_notice := ""
var dm_waiting := false
var dm_stop := false
var dm_paused := true
var dm_speed := 1.0
var dm_lag_seconds := 0.0

var aim_mode := "RIFLE"
var aim_tab := "DUELS"
var aim_cup_id := ""
var aim_history_filter := "ALL"
var aim_history_index := -1
var aim_history_page := 0
var aim_return_page := "OVERVIEW"
var aim_notice := ""
var aim_opponent := ""
var aim_ranked_searching := false
var aim_search_intent: Dictionary = {}
var aim_cancel_requested := false
var aim_busy_ids: Array = []
var aim_live_session: Dictionary = {}
const FaceitRules = preload("res://scripts/faceit_rules.gd")
const SocialDialogue = preload("res://scripts/social_dialogue.gd")
const FaceitUI = preload("res://scripts/faceit_ui.gd")
const Roles = preload("res://scripts/role_system.gd")
const Tournaments = preload("res://scripts/tournaments.gd")
const TournamentUI = preload("res://scripts/tournament_ui.gd")
const Awards = preload("res://scripts/annual_awards.gd")
var faceit_award_season := 0
var awards_year := 0
const LiveFaceit = preload("res://scripts/live_faceit.gd")

const BG := InterfaceUI.BG
const SIDEBAR := InterfaceUI.SIDEBAR
const PANEL := InterfaceUI.PANEL
const PANEL_ALT := InterfaceUI.PANEL_ALT
const LINE := InterfaceUI.LINE
const TEXT := InterfaceUI.TEXT
const MUTED := InterfaceUI.MUTED
const FAINT := InterfaceUI.FAINT
const ACCENT := InterfaceUI.ACCENT
const ACCENT_DARK := InterfaceUI.ACCENT_DARK
const RED := CareerColors.RED
const BLUE := CareerColors.BLUE

var career: Dictionary = {}
var live_world := LiveFaceit.new()
var live_watch := ""
var live_filter := "ALL"
var startup_complete := false
var overview_complete := false
var market_initialized := false
var startup_stage := "Reading career save"
var page_fade: Tween
var rendered_motion_route: Array = []
var map_cards: Array[Button] = []
var map_picker_ref: OptionButton
var active_page := "OVERVIEW"
var selected_map := "MIRAGE"
var page_container: VBoxContainer
var fixed_page_bar: VBoxContainer
var page_sections: Dictionary = {}
var page_section_buttons: Dictionary = {}
var section_preferences: Dictionary = {}
var section_key := ""
var top_title: Label
var career_status_label: Label
var nav_buttons: Dictionary = {}
var page_scroll: ScrollContainer
var find_match_button: Button
var match_status_label: Label
var queue_count_label: Label
var queue_console: Dictionary = {}
var match_busy := false
var activity_busy := false
var activity_name := ""
var activity_progress := 0
var activity_return_page := ""
var pro_live_session: Dictionary = {}
var pro_live_stage := ""
var pro_live_skip_requested := false
# Ordinary career time, not the independent DM/ROOM/Next Morning clocks.
var _max_pacing := preload("res://scripts/calendar/max_clock_pacing.gd").new()
const MorningStopButton = preload("res://scripts/morning_stop_button.gd")
var morning_stop_button: MorningStopButton
var _morning_requested := false
var _morning_cancel := false
var _morning_rearm_at := 0
var morning_speed := 1.0
# Presentation only: never write interpolated minutes into the career.
var morning_start_stamp := -1
var morning_target_stamp := -1
var morning_committed_stamp := -1
var morning_display_stamp := -1.0
var morning_motion := MorningSkipSpeed.new()
var morning_last_drawn := -1
# Optional wall-time diagnostics. No probe writes or timers when disabled.
var _morning_ui_trace: Dictionary = {}
var clock_running := false
var clock_speed := 1.0
var clock_step_active := false
var _player_boundary_pending := false
# A user action gets a rendered frame before any new world step or full redraw.
var clock_input_frame := -1
var global_clock_status: Label
var global_calendar_button: Button
var clock_toggle_buttons: Array[Button] = []
# Embedded arena buttons and the active DM top row share a keyboard-focus
# registry. Ordinary and room top rows are managed independently.
var clock_speed_buttons: Array[Button] = []
var clock_sleep_buttons: Array[Button] = []
var morning_speed_buttons: Array[Button] = []
var clock_accumulator := 0.0
var _ordinary_eager_paint_opt_in := false
var autosave_interval_minutes:=GameSettings.DEFAULT_AUTOSAVE_INTERVAL_MINUTES
var next_autosave_ms := 0
var _autosave_after_frame := -1
var close_requested := false
var closing_career := false
var _close_save_failed := false
var _returning_to_menu := false
var _quit_after_return := false
var _return_checkpoint_ready := false
var _stay_after_exit_save := false
var exit_dialog: CanvasLayer
var menu_return_confirmation: CanvasLayer
var close_restore_valid := false
var close_restore_clock_running := false
var close_restore_clock_accumulator := 0.0
var close_restore_room_paused := true
var clock_refresh_due := false
var clock_refresh_not_before := 0
var last_live_refresh := 0
var live_page_bucket := -1
var live_page_day := -1
var live_page_match_serial := -1
var live_page_refreshing := false
const LIVE_PAGE_MIN_MS := 750
# Keep automatic play dashboard rebuilds separate from cheap live counters.
const FACEIT_PLAY_REFRESH_MS := 1800
var _ui_stall_last_log: Dictionary = {}
var cyber_layout_band := -1
var cyber_resize_queued := false
var calendar_status_label: Label
var calendar_progress_label: Label
var calendar_energy_bar: Range
var calendar_condition_label: Label
var calendar_fatigue_bar: ProgressBar
var calendar_strain_meter: VBoxContainer
var faceit_strain_meter: VBoxContainer
var calendar_dashboard: Dictionary = {}
var calendar_week_offset := 0
var planner_day := 1
var planner_days := 0
var planner_start_day := 0
var planner_started_usec := 0
var planner_start_minute := 0
var planner_seconds_per_day := 0.0
var planner_target_day := 0
var planner_step_name := ""
const PLANNER_DISPLAY_INTERVAL_MS := 125
var planner_committed_stamp := -1
var planner_display_epoch := 0
var planner_display_last_ms := -1
var planner_drafts: Dictionary = {}
var planner_running := false
var planner_profile: Dictionary = {}
var planner_pending_page := ""
var planner_pending_site := ""
var planner_cancel := false
var calendar_start_stamp := ""
var room_quick_sim := false
var incident_window: Control
var incident_waiting := false
var incident_event: Dictionary = {}
var incident_answer := ""
var match_status := ""
var party_ids: Array = []
# Transient, per-member patience. No idle group is a permanent NPC reservation.
var party_idle: Dictionary = {}
# Transient like the existing lobby membership; never resurrect a stale party on reload.
var npc_party_host: Dictionary = {}
const NpcPartyDecisions = preload("res://scripts/npc_party_decisions.gd")
const NpcPartySession = preload("res://scripts/faceit/npc_party_session.gd")
var social_contact_id := ""
var social_notice := ""
var match_friend_notice := ""
var social_filter := ""
var social_tab := "FRIENDS"
var link_dm_peer := ""
var social_status_filter := 0
var social_drafts: Dictionary = {}
var social_presence_signature := ""
var social_show_inquiry := false
var pending_lobby: Dictionary = {}
var room_result: Dictionary = {}
var room_open := false
var room_round := 0
var room_score_label: Label
var room_phase_label: Label
var accept_dialog: ConfirmationDialog
var ladder_page := 0
var vote_map: OptionButton
var profile_id := "you"
var profile_tab := "FACEIT"
var faceit_tab := "PLAY"
# Website entry requires confirmation without deleting the selected saved account.
var faceit_login_required := false
# A successful local login belongs to this career scene, not a browser tab.
var faceit_session_confirmed := false
# Session ownership is independent of the currently displayed FACEIT page.
const FACEIT_PAGES := ["FACEIT","PROFILE","LADDER","STATS","SOCIAL","LIVE","FACEIT_SEASON","FACEIT_MONTHLY"]
var faceit_workspace := false
var faceit_sidebar: ScrollContainer
var faceit_top: HBoxContainer
var career_sidebar: ScrollContainer
var career_top: HBoxContainer
var shell_background: ColorRect
var shell_sidebar: PanelContainer
var shell_topbar: PanelContainer
var profile_return := "LADDER"
var profile_return_scroll := 0
var ladder_filter := "ALL"
var ladder_sort := "ELO"
var ladder_sort_ascending := false
var ladder_search := ""
var stats_page := 0
var cs_update_tab := "NOTES"
var cs_update_serial := -1
var ui_language := "ru"
var ui_scale := InterfaceUI.SCALE_DEFAULT
var animate_pages := true
var preferences_path := InterfaceUI.PREFS_PATH
var settings_path := GameSettings.PATH
var scoreboard_sort := "KILLS"
var scoreboard_ascending := false
var queue_generation := 0
var queue_clock_advancing := false
var queue_cancel_pending := false
var queue_cancel_refresh := true
var queue_search_info: Dictionary = {}
var queue_decline_note := ""
var match_pacing_scale := 1.0 # Regression tests can accelerate waits without changing the state machine.
const REST_SPEEDS := RestDialog.REST_SPEEDS
var rest_speed := 0 # No artificial timer at maximum speed.
var room_stage := "WARMUP"
var role_selecting := false
var requested_role := "ENTRY"
var requested_ct := ""
var insist_role := false
var role_preview: Dictionary = {}
var negotiation_context: Dictionary = {}
const Negotiation = preload("res://scripts/role_negotiation.gd")
var room_note_label: Label
var room_position_label: Label
var room_simulator: MatchSimulator
var room_paused := false
var room_speed := 1.0
var room_tactic := "AUTO_META"
var room_buy := "AUTO"
var room_pause_button: Button
var room_economy_label: Label
var room_cells: Array = []
var room_rows: Array[Control] = []
var room_journal: TextEdit
var room_journal_round := -1
var room_timeline: GridContainer
var room_timeline_round := -1
var room_details_open := false
const SEARCH_STEP_MINUTES := SharedQueue.POLL_MINUTES
const SEARCH_LIMIT_MINUTES := SharedQueue.MAX_WAIT_MINUTES
const MatchOffer = preload("res://scripts/faceit/match_offer.gd")
const ACCEPT_SECONDS := MatchOffer.ACCEPT_SECONDS
const WARMUP_SECONDS := 4.0
const ROUND_SECONDS := 1.0
const BREAK_SECONDS := 3.0
const FACEIT_ORANGE := CareerColors.FACEIT_ORANGE


var startup_finished := false
var startup_progress := 0

var aim_navigation := preload("res://scripts/aim/navigation.gd").new(self)
var aim_duels := preload("res://scripts/aim/duels.gd").new(self)
var aim_cups := preload("res://scripts/aim/cups.gd").new(self)
var dm_lobby := preload("res://scripts/dm/lobby.gd").new(self)
var dm_coaching := preload("res://scripts/dm/coaching.gd").new(self)
var dm_session := preload("res://scripts/dm/session.gd").new(self)
var clock_controls := preload("res://scripts/clock/controls.gd").new(self)
var clock_advance := preload("res://scripts/clock/advance.gd").new(self)
var clock_idle := preload("res://scripts/clock/idle.gd").new(self)
var clock_playback := preload("res://scripts/clock/playback.gd").new(self)
var clock_display := preload("res://scripts/clock/display.gd").new(self)
var clock_morning := preload("res://scripts/clock/morning.gd").new(self)


func _init() -> void:
	# Tie suspended timers and calendar steps to this scene, outside its visible controls.
	add_child(aim_duels, false, Node.INTERNAL_MODE_BACK)
	add_child(aim_cups, false, Node.INTERNAL_MODE_BACK)
	add_child(dm_session, false, Node.INTERNAL_MODE_BACK)
	add_child(clock_advance, false, Node.INTERNAL_MODE_BACK)
	add_child(clock_idle, false, Node.INTERNAL_MODE_BACK)
	add_child(clock_morning, false, Node.INTERNAL_MODE_BACK)


func _ready() -> void:
	_ordinary_eager_paint_opt_in=OrdinaryClockPrefs.enabled()
	ComputeScheduler.start_dispatcher()
	# Set the shared interface density before startup yields or creates the career HUD.
	get_window().content_scale_factor = ui_scale
	await _initialize_startup()
	startup_finished = true

func _initialize_startup() -> void:
	await get_tree().process_frame
	print("Career startup: ", BuildInfo.diagnostic())
	startup_stage = "Reading career save"
	startup_progress = 0
	career = await SaveManager.load_career_cooperative()
	if career.is_empty():
		startup_stage = "Save could not be read; original files retained"
		return
	Calendar.state(career)
	startup_stage = "Restoring role data"
	startup_progress = 1
	await get_tree().process_frame
	await get_tree().process_frame
	Roles.player_data(career)
	startup_stage = "Loading FACEIT world"
	startup_progress = 2
	await get_tree().process_frame
	await get_tree().process_frame
	FaceitWorld.ensure_world(career)
	# The catalog is the base population, not a cap: restored former pros
	# and other returned identities occupy valid extra slots. Validate the
	# complete ordered roster instead of rejecting a legitimate larger world.
	var loaded_people: Variant = career.get("faceit_players",[])
	if not loaded_people is Array or not FaceitWorld.roster_complete(loaded_people,career):
		var actual_count: int = int(loaded_people.size()) if loaded_people is Array else 0
		push_error("Career population validation failed: %d active rows, base catalog %d; invalid or missing slots/identities." % [actual_count,FaceitWorld.POPULATION])
		startup_stage = "World population incomplete; original save retained"
		return
	startup_stage = "Restoring live rooms"
	startup_progress = 3
	await get_tree().process_frame
	await get_tree().process_frame
	live_world.reconcile_restored_rooms(career)
	SharedQueue.release_human(career)
	DM.recover(career)
	dm_lobby.restore_dm_setup()
	startup_stage = "Restoring social and season data"
	startup_progress = 4
	await get_tree().process_frame
	await get_tree().process_frame
	var social_state: Dictionary = FaceitRules.social(career)
	if social_state.is_empty():
		startup_stage = "Social state initialization failed; original save retained"
		return
	Moderation.state(career)
	SharedQueue.refresh(career,int(career["day"]),int(Calendar.state(career)["minute"]),FaceitWorld.live_ids(career))
	startup_stage = "Restoring FACEIT season"
	startup_progress = 5
	await get_tree().process_frame
	await get_tree().process_frame
	var season_state: Dictionary = FaceitRules.sync_season(career)
	if season_state.is_empty():
		startup_stage = "Season initialization failed; original save retained"
		return
	startup_stage = "Restoring professional contract data"
	startup_progress = 6
	await get_tree().process_frame
	await get_tree().process_frame
	ContractData.state(career)
	startup_stage = "Restoring NPC finances"
	startup_progress = 7
	await get_tree().process_frame
	await get_tree().process_frame
	load("res://scripts/skin_market.gd").bootstrap(career)
	# Repair a legacy completed trial once at restoration. Reading mail
	# must never issue an offer, decide a match or post a payment.
	var restored_trial: Dictionary=career.get("pro_career",{}).get("trial",{})
	if bool(restored_trial.get("offer",false)) and int(restored_trial.get("expires",0))>int(career.get("day",1)):
		ProCareer.offers(career)
	PlayerMail.sync(career)
	startup_stage = "Restoring tournament calendar"
	startup_progress = 8
	await get_tree().process_frame
	await get_tree().process_frame
	Tournaments.state(career)
	Memories.legacy(career,{"match_archive":FaceitAccounts.primary(career,"match_archive",[]),"stats_totals":FaceitAccounts.primary(career,"stats_totals",{})})
	Awards.close_before(career, int(career["day"]))
	career["peak_elo"] = maxi(int(career.get("peak_elo", 650)), int(career.get("elo", 650)))
	startup_stage = "Preparing interface"
	startup_progress = 9
	await get_tree().process_frame
	await get_tree().process_frame
	var prefs := InterfaceUI.load_preferences(preferences_path)
	ui_language = "ru"
	set_meta("nr_ui_language",ui_language)
	ui_scale = float(prefs["scale"])
	animate_pages = bool(prefs["animations"])
	theme = InterfaceUI.make_theme()
	var text_pass := InterfaceUI.TextReadability.new()
	text_pass.name="CareerTextReadability"
	add_child(text_pass)
	_build_shell()
	if not is_instance_valid(page_container) or not is_instance_valid(page_scroll):
		return
	startup_stage = "Building career overview"
	startup_progress = 10
	await get_tree().process_frame
	await get_tree().process_frame
	_show_page("OVERVIEW")
	if not overview_complete or page_container.get_child_count() == 0:
		return
	startup_stage = "Ready"
	startup_complete = true
	memory_watch=MemoryWatch.new()
	memory_watch.name="RuntimeMemoryWatch"
	add_child(memory_watch)
	autosave_interval_minutes=GameSettings.load_settings(settings_path)[GameSettings.AUTOSAVE_INTERVAL_KEY]
	next_autosave_ms=GameSettings.autosave_next_after(Time.get_ticks_msec(),autosave_interval_minutes)
	SaveManager.save_finished.connect(_on_save_finished)
	_refresh_clock()
	print("Career ready: ", career.get("player_name", ""), " day ", career.get("day", 1))
	# The expensive market is initialized lazily when opening a relevant page.
	# Do not run any optional simulation or save writes during scene handover.
	if RoleChoice.needs_choice(career):
		_open_role_choice.call_deferred(true)


func _initialize_career_market() -> void:
	if market_initialized or not startup_complete or career.is_empty():
		return
	print("Restoring club market")
	var clubs := ClubMarket.state(career)
	for tag in GameData.club_tags():
		if not clubs.get("clubs",{}).has(tag):
			push_warning("Club market is incomplete: "+tag+". Career remains open.")
			return
	print("Restoring scouting offers")
	var pro_script: Script = ResourceLoader.load("res://scripts/pro_career.gd", "Script") as Script
	if pro_script == null or not pro_script.can_instantiate():
		push_error("pro_career.gd failed to compile; contract data retained. Inspect the first parse error.")
		return
	ProCareer.scout(career)
	market_initialized = true
	print("Club market and scouting ready")


func _build_shell() -> void:
	CareerShell.build(self)


# Only actual navigation changes get a transition. A clock refresh, search
# filter, or match tick must not repeatedly dim the live workspace.
func _motion_route(page_id: String) -> Array:
	var route: Array = [page_id,faceit_workspace]
	match page_id:
		"FACEIT": route.append_array([faceit_tab,room_open,faceit_login_required])
		"PROFILE":
			route.append_array([profile_id,profile_tab])
			if profile_tab=="FACEIT": route.append(get_meta("ProfileFACEITView",0))
			elif profile_tab=="MODES": route.append(get_meta("ProfileModes",0))
		"AIM": route.append_array([aim_tab,get_meta("aim_platform_profile","you"),aim_cup_id])
		"CYBERSHOKE": route.append_array([dm_tab,get_meta("dm_platform_profile","you")])
		"SOCIAL":
			route.append(social_tab)
			match social_tab:
				"LINK_DM": route.append(link_dm_peer)
				"LINK_PROFILE": route.append(get_meta("link_public_identity","you"))
				"GROUPS": route.append(get_meta("LinkGroupRoom","elo:2000"))
				_: route.append(social_contact_id)
		"INBOX": route.append_array([mail_filter,mail_selected,mail_page])
		"CLUBS": route.append(get_meta("club_focus_tag",""))
		"CS_UPDATES": route.append_array([cs_update_tab,cs_update_serial])
		"LIVE": route.append(live_watch)
	return route

func _show_page(page_id: String) -> void:
	set_meta("nr_ui_language",ui_language)
	# Leaving the authentication page abandons the transient profile request.
	if not faceit_workspace or page_id!="FACEIT":
		if has_meta("pending_faceit_profile"): remove_meta("pending_faceit_profile")
		if has_meta("pending_faceit_social"): remove_meta("pending_faceit_social")
	if activity_busy and activity_name in ["OFFICIAL","TRIAL"] and page_id!="PRO_LIVE":
		return
	if page_id!="PROFILE":
		if has_meta("profile_match_return"): remove_meta("profile_match_return")
		if has_meta("faceit_profile_origin"): remove_meta("faceit_profile_origin")
	if activity_busy and activity_name=="DEATHMATCH" and page_id!="CYBERSHOKE":
		return
	if planner_running and page_id!="CALENDAR":
		return
	if career.is_empty() or not is_instance_valid(page_container):
		return
	# Retire the generic profile route even for old direct links/history.
	# FACEIT is the only workspace that renders PROFILE.
	if page_id=="PROFILE" and not faceit_workspace:
		_open_profile(profile_id)
		return
	# Native FACEIT routes retain the site's theme and its authentication gate,
	# including direct shortcuts from LINK and old news entries.
	if page_id in ["LIVE","LADDER","STATS","FACEIT_SEASON","FACEIT_MONTHLY"] and not faceit_workspace:
		if match_busy or activity_busy or role_selecting: return
		faceit_workspace=true
		faceit_login_required=not _faceit_can_resume()
	if page_id == "FACEIT":
		faceit_workspace = true
	# Old SOCIAL/LFG links and browser history keep working, but the finder
	# is now a separate native FACEIT tab rather than part of Friends.
	if page_id=="SOCIAL" and faceit_workspace and social_tab=="LFG" and not faceit_login_required and _faceit_can_resume():
		page_id="FACEIT"
		faceit_tab="LFG"
		social_tab="FRIENDS"
	# Account chooser is an entry gate, not a way to advance the game clock.
	if faceit_workspace and (faceit_login_required or not _faceit_can_resume()) and page_id in FACEIT_PAGES:
		if page_id=="SOCIAL" and social_tab in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","COMMUNITY","FILTERS","RIVALS","PARTNERS","LFG"]:
			set_meta("pending_faceit_social",social_tab)
		if page_id=="FACEIT" and faceit_tab=="LFG":
			set_meta("pending_faceit_social","LFG")
		faceit_login_required = true
		page_id = "FACEIT"
		faceit_tab = "ACCOUNTS"
	# Career routes cannot silently dismiss the site; only the exit action does.
	if faceit_workspace and page_id not in FACEIT_PAGES:
		return
	if room_open and not match_busy and page_id!="FACEIT" and page_id!="PROFILE":
		room_open = false
	if page_id in ["CAREER", "MARKET", "CLUBS", "SCENE", "TOURNAMENTS"] and startup_complete:
		_initialize_career_market()
	var render_started:=Time.get_ticks_usec()
	FaceitRules.sync_season(career)
	var changed_page := active_page != page_id
	if page_id!="CALENDAR" and has_meta("calendar_mail_week"): remove_meta("calendar_mail_week")
	if changed_page and is_instance_valid(memory_watch): memory_watch.note_navigation()
	# Drop a closed room's transient reference, not career.last_match.
	if not room_open and not match_busy and room_simulator==null and not room_result.is_empty(): room_result={}
	# Navigation never changes the selected clock state or its partial step.
	if page_id == "AIM" and changed_page:
		aim_return_page = active_page if not active_page.is_empty() else "OVERVIEW"
	if active_page=="LIVE" and page_id!="LIVE": ProfileLiveMatch.clear_pin(self)
	active_page = page_id
	if page_container == null:
		return
	# The page container survives rebuilding its children. Keep an existing
	# reveal alive on same-route redraws, especially during live updates.
	if not animate_pages:
		Motion.reset(page_container)
	_clear_orphan_chat_navigation()
	_clear_fixed_page_bar()
	CareerShell.prepare_page(self, page_id, changed_page)
	PageRouter.render(self, page_id)

	top_title.text = _t(top_title.text)
	if faceit_workspace:
		FaceitPortal.chrome(self,faceit_sidebar,faceit_top)
	InterfaceUI.stabilize_layout(page_container)
	InterfaceUI.stabilize_layout(fixed_page_bar)
	if faceit_workspace:
		FaceitPalette.faceit_controls(page_container)
		FaceitPalette.faceit_controls(fixed_page_bar)
	fixed_page_bar.visible = fixed_page_bar.get_child_count()>0
	cyber_layout_band = _cyber_band()
	_refresh_topbar()
	# A mail reader, a single profile or a match view does not consume a
	# full roster signature. Their visible controls own their own refresh.
	if active_page=="SOCIAL" and FaceitAccounts.signed_in(career):
		social_presence_signature = FaceitUI.presence_signature(self)
	else:
		social_presence_signature = ""
	_live_page_rendered()
	if is_instance_valid(browser_shell):
		browser_shell.observe()
	var platform_transition := str(get_meta("platform_transition",""))
	if has_meta("platform_transition"): remove_meta("platform_transition")
	var motion_route := _motion_route(active_page)
	var route_changed := rendered_motion_route!=motion_route
	rendered_motion_route=motion_route
	if animate_pages and not live_page_refreshing and (changed_page or route_changed or not platform_transition.is_empty()):
		# Keep the screen readable from the first frame; never delay input.
		var platform_changed := not platform_transition.is_empty()
		page_fade=Motion.reveal(page_container,0.15 if platform_changed else 0.12,0.82 if platform_changed else 0.87)
	_note_ui_stall("page:"+page_id,render_started)


# The platform session owns its theme across internal routes and rebuilds.
func _apply_page_theme(page_id: String) -> void:
	var desired: Theme = FaceitPortal.platform_theme() if faceit_workspace else (AimUI.platform_theme() if page_id=="TRAINING" else (CyberDesign.page_theme(page_id) if CyberDesign.enabled(page_id) else InterfaceUI.make_theme()))
	if theme != desired:
		theme = desired
	_sync_faceit_shell()
	if page_container.theme != desired:
		page_container.theme = desired
	if page_scroll.theme != desired:
		page_scroll.theme = desired
	if faceit_workspace:
		var panel_style: StyleBox = page_scroll.get_theme_stylebox("panel")
		if not panel_style is StyleBoxFlat or panel_style.bg_color != FaceitPortal.BG or not page_scroll.has_theme_stylebox_override("panel"):
			page_scroll.add_theme_stylebox_override("panel",_make_style(FaceitPortal.BG,FaceitPortal.BG,0))
	elif CyberDesign.WORKSPACES.has(page_id):
		var bg:=CyberDesign.page_background(page_id)
		shell_background.color=bg
		var panel_style: StyleBox=page_scroll.get_theme_stylebox("panel")
		if not page_scroll.has_theme_stylebox_override("panel") or not panel_style is StyleBoxFlat or panel_style.bg_color!=bg:
			page_scroll.add_theme_stylebox_override("panel",_make_style(bg,bg,0))
	elif page_scroll.has_theme_stylebox_override("panel"):
		page_scroll.remove_theme_stylebox_override("panel")


func _sync_faceit_shell() -> void:
	if not is_instance_valid(faceit_sidebar) or not is_instance_valid(faceit_top):
		return
	var hltv := not faceit_workspace and CyberDesign.is_hltv(active_page)
	career_sidebar.theme = CyberDesign.page_theme(active_page) if hltv else CyberDesign.page_theme()
	career_top.theme = CyberDesign.page_theme(active_page) if hltv else CyberDesign.page_theme()
	career_sidebar.visible = not faceit_workspace
	career_top.visible = not faceit_workspace
	faceit_sidebar.visible = faceit_workspace and not faceit_login_required and FaceitAccounts.signed_in(career)
	faceit_top.visible = faceit_workspace
	if faceit_workspace:
		faceit_sidebar.theme = FaceitPortal.platform_theme()
		faceit_top.theme = FaceitPortal.platform_theme()
	var shell_skin_key := "faceit" if faceit_workspace else ("hltv" if hltv else "career")
	if str(get_meta("applied_shell_skin",""))==shell_skin_key:
		shell_background.color = FaceitPalette.FACEIT_BG if faceit_workspace else CyberDesign.BG
		return
	set_meta("applied_shell_skin",shell_skin_key)
	var time_panel := find_child("GlobalTimeControls",true,false) as PanelContainer
	if is_instance_valid(time_panel):
		# Keep workspace fonts; BrowserShell owns the colors of the persistent clock.
		time_panel.theme = FaceitPortal.platform_theme() if faceit_workspace else CyberDesign.page_theme()
	shell_sidebar.custom_minimum_size.x = 222 if faceit_workspace else (220 if hltv else 210)
	shell_background.color = FaceitPalette.FACEIT_BG if faceit_workspace else CyberDesign.BG
	shell_sidebar.add_theme_stylebox_override("panel",_make_style(FaceitPalette.FACEIT_BG,FaceitPalette.FACEIT_LINE,0) if faceit_workspace else _make_style(Color("#202b35") if hltv else Color("#0d1626"),Color("#394957") if hltv else Color("#2a394f"),0))
	shell_topbar.add_theme_stylebox_override("panel",_make_style(FaceitPalette.FACEIT_PANEL,FaceitPalette.FACEIT_LINE,0) if faceit_workspace else _make_style(Color("#34485b") if hltv else Color("#111b2b"),Color("#394957") if hltv else Color("#2a394f"),0))


func _open_career_page(page_id: String) -> void:
	if planner_running:
		if page_id != "CALENDAR":
			planner_pending_page = page_id
			planner_pending_site = ""
			_cancel_calendar_simulation()
		return
	if match_busy or activity_busy:
		return
	# Explicit career navigation must never inherit an embedded site session.
	if faceit_workspace and page_id!="FACEIT":
		if match_busy or activity_busy:
			return
		if is_instance_valid(browser_shell): browser_shell.remember_faceit_view()
		faceit_workspace = false
		room_open = false
	if page_id=="FACEIT" and not faceit_workspace:
		_faceit_enter_site()
	elif page_id=="PROFILE":
		_open_link_identity("you")
	else:
		if page_id=="CLUBS": set_meta("club_focus_tag","")
		if page_id=="CYBERSHOKE": dm_tab = "SERVERS"
		_show_page(page_id)

func _faceit_can_resume() -> bool:
	return faceit_session_confirmed and FaceitAccounts.signed_in(career)

func _faceit_enter_site(resume_route: bool = true) -> void:
	if match_busy or activity_busy or planner_running or role_selecting:
		return
	if resume_route and not faceit_workspace and _faceit_can_resume() and is_instance_valid(browser_shell):
		browser_shell.open_site("faceit")
		return
	room_open = false
	faceit_workspace = true
	faceit_login_required = not _faceit_can_resume()
	faceit_tab = "ACCOUNTS" if faceit_login_required else "PLAY"
	social_notice = ""
	_show_page("FACEIT")

func _exit_faceit_workspace() -> void:
	if match_busy or activity_busy:
		return
	if not npc_party_host.is_empty():
		var was_running := clock_running
		if not await _await_player_boundary(): return
		# A captain may already have dissolved the group during the await.
		if not npc_party_host.is_empty():
			_npc_party_depart("Ты покинул группу NPC.")
			clock_running=was_running
		SaveManager.stage_career(career)
	if is_instance_valid(browser_shell): browser_shell.remember_faceit_view()
	room_open = false
	faceit_workspace = false
	faceit_login_required = false
	faceit_tab = "PLAY"
	_show_page("OVERVIEW")


func _faceit_search_player(entry: LineEdit) -> void:
	if not is_instance_valid(entry) or match_busy or activity_busy or faceit_login_required or not FaceitAccounts.signed_in(career):
		return
	ladder_search = entry.text.strip_edges()
	# Platform-wide search must not inherit a narrow ranking filter.
	ladder_filter = "ALL"
	ladder_sort = "ELO"
	ladder_sort_ascending=false
	ladder_page = 0
	_show_page("LADDER")


func _faceit_profile() -> void:
	if match_busy or activity_busy:
		return
	if room_open:
		room_open = false
	_open_profile("you")


func _faceit_open_play() -> void:
	if match_busy or activity_busy or room_simulator!=null or not pending_lobby.is_empty():
		return
	# Use the tab route so a completed match archive cannot mask the lobby.
	_set_faceit_tab("ACCOUNTS" if faceit_login_required or not FaceitAccounts.signed_in(career) else "PLAY")


# Fixed chrome is outside the scrolling content. Sections remain real nodes,
# so round updates and existing control references keep working on every tab.
func _clear_fixed_page_bar() -> void:
	page_sections.clear()
	page_section_buttons.clear()
	section_key = ""
	for child in fixed_page_bar.get_children():
		fixed_page_bar.remove_child(child)
		child.queue_free()
	fixed_page_bar.hide()


func _clear_orphan_chat_navigation() -> void:
	# Older FACEIT compact-chat builds accidentally attached unread/latest
	# controls beside the outer page ScrollContainer. Those controls survive
	# page rebuilds, so remove only that known orphan location. Real chat
	# navigation lives inside its own conversation panel and is untouched.
	if not is_instance_valid(page_scroll): return
	var chrome_parent := page_scroll.get_parent()
	if not chrome_parent is Control: return
	for child in chrome_parent.get_children():
		if child.name!="ChatUnreadNavigation": continue
		chrome_parent.remove_child(child)
		child.queue_free()

func _section_bar(key: String, options: Array, default_section: String) -> HFlowContainer:
	section_key = key
	var bar := HFlowContainer.new()
	bar.name = "PageSectionTabs"
	bar.add_theme_constant_override("h_separation",4)
	bar.add_theme_constant_override("v_separation",3)
	fixed_page_bar.add_child(bar)
	var selected := str(section_preferences.get(key,default_section))
	for item in options:
		var id := str(item[0])
		var title := str(item[1] if ui_language=="ru" else item[2])
		var button := _button(title,Callable(self,"_select_page_section").bind(id),id==selected)
		button.name = "PageSection_"+id
		button.toggle_mode = true
		button.set_pressed_no_signal(id==selected)
		page_section_buttons[id]=button
		bar.add_child(button)
	return bar

func _section_content(id: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.name = "PageContent_"+id
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_constant_override("separation",4 if get_viewport_rect().size.y<820.0 or section_key=="MATCH" else 6)
	page_container.add_child(section)
	page_sections[id]=section
	return section

func _select_page_section(id: String, reset_scroll: bool = true) -> void:
	if not page_sections.has(id):
		return
	if section_key=="CALENDAR" and planner_running and id!="PLAN":
		return
	var next_section: Control = page_sections[id]
	if section_key=="CALENDAR" and id=="WEEK":
		if not match_busy and not activity_busy and not planner_running and (bool(get_meta("calendar_month_dirty",false)) or int(get_meta("calendar_month_rendered_day",-1))!=int(career["day"])):
			MonthView.build(self, next_section)
		elif next_section.has_meta("calendar_month_view_seed"):
			# Use the view captured when the page opened, not live career
			# state from the middle of a running calendar transaction.
			var view: Dictionary = next_section.get_meta("calendar_month_view_seed")
			next_section.remove_meta("calendar_month_view_seed")
			_mount_calendar_month_view(next_section,view)
			InterfaceUI.stabilize_layout(next_section)
	if section_key=="TRAINING":
		# A day/identity change may arrive just before a deferred clock refresh.
		if reset_scroll and not _training_page_current():
			section_preferences[section_key]=id
			_show_page(active_page)
			page_scroll.set_deferred("scroll_vertical",0)
			return
		if next_section.get_child_count()==0:
			var started:=Time.get_ticks_usec()
			TrainingView.build_section(self, id,next_section)
			# Initial display is already polished by _show_page.
			if reset_scroll: InterfaceUI.stabilize_layout(next_section)
			_note_ui_stall("training_section:"+id,started)
	if section_key=="MATCH" and next_section.has_meta("pending_match_report"):
		next_section.remove_meta("pending_match_report")
		MatchRoomView.build_report(self, id,next_section)
		InterfaceUI.stabilize_layout(next_section)
		if faceit_workspace:
			FaceitPalette.faceit_controls(next_section)
	if section_key=="CLUB_MARKET" and next_section.has_meta("build_market"):
		var build_market: Callable=next_section.get_meta("build_market")
		next_section.remove_meta("build_market")
		build_market.call()
	if section_key=="PRO_SCENE" and not bool(next_section.get_meta("hltv_built",false)):
		section_preferences[section_key]=id
		_show_page(active_page)
		return
	var section_changed := not next_section.visible
	section_preferences[section_key]=id
	if section_key=="MATCH":
		room_details_open = id=="STATS"
	for key in page_sections:
		var section: Control = page_sections[key]
		if key!=id and section.visible: Motion.reset(section)
		section.visible = key==id
	if section_key=="CALENDAR" and id=="TODAY" and morning_start_stamp>=0 and (section_changed or not reset_scroll):
		# The hidden clock does not need continuous writes. Project the same
		# settled presentation cursor before a newly revealed tab can paint.
		clock_morning.draw_morning_today_clock(clock_morning.morning_visible_stamp())
	for key in page_section_buttons:
		var button: Button = page_section_buttons[key]
		button.set_pressed_no_signal(key==id)
		if section_key=="MATCH":
			MatchBoard.style_tab(button,key==id)
		elif faceit_workspace:
			FaceitPortal.decorate_button(self,button,key==id)
		elif section_key=="CALENDAR":
			# Native toggle styles are scoped to this route by CalendarUI.mount.
			continue
		elif section_key=="TRAINING":
			AimTrainingBoard.style_tab(button,key==id)
		elif CyberDesign.is_hltv(active_page):
			CyberDesign.Portal.tab(button,key==id)
		elif CyberDesign.enabled(active_page):
			CyberDesign.action(button,key==id,CyberDesign.page_accent(active_page),active_page)
	if reset_scroll:
		page_scroll.scroll_vertical = 0
		page_scroll.set_deferred("scroll_vertical",0)
		if section_changed and animate_pages:
			Motion.reveal(next_section,0.11,0.88)

func _finish_sections(default_section: String) -> void:
	var selected := str(section_preferences.get(section_key,default_section))
	if not page_sections.has(selected):
		selected = default_section
	if section_key=="CALENDAR" and planner_running:
		selected = "PLAN"
	_select_page_section(selected,false)

func _faceit_jump_to(anchor: String) -> void:
	var target := page_container.find_child(anchor,true,false) as Control
	if is_instance_valid(target):
		for id in page_sections:
			if page_sections[id].is_ancestor_of(target):
				_select_page_section(str(id))
				break
		page_scroll.ensure_control_visible.call_deferred(target)


func _refresh_topbar() -> void:
	# _show_page has already built the FACEIT strip from the committed world.
	# Repeating its complete population scan here blocks the same UI frame.
	_refresh_clock(false)
	career_status_label.text = "%s\n%s" % [str(career.get("player_name", "ROOKIE")), InterfaceUI.career_status(ContractData.status(career),ui_language)]
	career_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# Exit is a deliberate action in Settings, not a navigation shortcut.
func _confirm_return_to_menu() -> void:
	if closing_career or close_requested or _close_save_failed: return
	if active_page!="MENU" or faceit_workspace or match_busy or activity_busy or planner_running or clock_step_active: return
	_confirm_session_end(false)

func _confirm_quit_game() -> void:
	if closing_career or close_requested or _close_save_failed or active_page!="MENU": return
	_confirm_session_end(true)

func _confirm_session_end(quit_game: bool) -> void:
	if is_instance_valid(menu_return_confirmation): return
	var dialog := CareerModal.new()
	menu_return_confirmation=dialog
	dialog.name="CareerExitConfirmation"
	dialog.eyebrow_text="КАРЬЕРА / ЗАВЕРШЕНИЕ СЕССИИ"
	dialog.heading_text="Закрыть игру?" if quit_game else "Вернуться в главное меню?"
	dialog.message_text="Игра безопасно завершит текущую сессию и проверит запись карьеры. Если сохранение не удастся, появится сообщение об ошибке." if quit_game else "Сохраним карьеру и откроем главное меню. Все остальные карьеры останутся на диске."
	dialog.accept_text="Сохранить и закрыть" if quit_game else "Сохранить и выйти"
	dialog.cancel_text="Остаться в игре"
	dialog.confirmed.connect(func():
		dialog.queue_free()
		if quit_game: Soundtrack.call("request_quit")
		else: _return_to_menu())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _return_to_menu() -> void:
	if closing_career or close_requested or _close_save_failed: return
	if activity_busy or planner_running or clock_step_active:
		CareerModal.notice(self,"Активность не завершена","Сначала заверши текущую активность, затем возвращайся в главное меню.")
		return
	if match_busy:
		CareerModal.notice(self,"Матч ещё идёт","Сначала заверши матч или отклони найденную игру.")
		return
	# Freeze the settled session and use the same verified writer as OS close.
	var tree := get_tree()
	var previous_input := tree.root.gui_disable_input
	var previous_clock := clock_running
	var previous_accumulator := clock_accumulator
	_returning_to_menu = true
	_stay_after_exit_save = false
	closing_career = true
	clock_running = false
	clock_accumulator = 0.0
	_show_exit_dialog()
	exit_dialog.call("set_saving",false,true)
	# The modal owns input while the career is frozen. A viewport-wide lock
	# would also block the exit/recovery buttons.
	# Match OS close: capture the settled world in slices instead of cloning
	# the entire mutable career for a live social-event save.
	var previous_pause:=tree.paused
	var previous_tint:=modulate
	tree.paused=true
	modulate.a=0.0
	await tree.process_frame
	var saved := false
	if await SaveManager.queue_settled_save(career,Callable(exit_dialog,"set_write_stage") if is_instance_valid(exit_dialog) else Callable()):
		var progress:=Callable()
		if is_instance_valid(exit_dialog):
			exit_dialog.call("set_writing")
			progress=Callable(exit_dialog,"set_write_stage")
		saved = await SaveManager.flush_queued_saves(progress)
	# Menu shares this SceneTree. Restore on success, failure and Stay.
	modulate=previous_tint
	tree.paused=previous_pause
	if saved and is_instance_valid(browser_shell):
		browser_shell.flush_memory()
	if _stay_after_exit_save:
		_stay_after_exit_save = false
		_returning_to_menu = false
		_quit_after_return = false
		closing_career = false
		clock_running = previous_clock
		clock_accumulator = previous_accumulator
		tree.root.gui_disable_input = previous_input
		if is_instance_valid(exit_dialog): exit_dialog.hide()
		_refresh_time_controls()
		if not saved: CareerModal.notice(self,"Ошибка сохранения","Карьера осталась открытой. Новая контрольная точка не подтверждена.",true)
		return
	if saved and _quit_after_return:
		_return_checkpoint_ready = true
		_returning_to_menu = false
		Soundtrack.call("request_quit")
		return
	if saved:
		var changed := tree.change_scene_to_file("res://scenes/menu.tscn")
		if changed == OK:
			tree.root.gui_disable_input = previous_input
			return
	_returning_to_menu = false
	_quit_after_return = false
	closing_career = false
	clock_running = previous_clock
	clock_accumulator = previous_accumulator
	tree.root.gui_disable_input = previous_input
	if is_instance_valid(exit_dialog): exit_dialog.hide()
	CareerModal.notice(self,"Ошибка возврата в меню" if saved else "Ошибка сохранения","Карьера сохранена, но меню не открылось." if saved else "Не удалось подтвердить новую запись. Последняя проверенная копия не удаляется. Попробуй ещё раз.",true)
	_refresh_time_controls()


func _cyber_dashboard():
	if not cyber_dashboard_checked:
		cyber_dashboard_checked = true
		var candidate: Script = ResourceLoader.load("res://scripts/cyber_dashboard.gd","Script") as Script
		if candidate != null and candidate.can_instantiate():
			cyber_dashboard_script = candidate
		else:
			push_warning("Optional NEON dashboard could not compile; using the recovery overview.")
	return cyber_dashboard_script

func _build_overview() -> void:
	# A live room can leave its contextual strip mounted up to navigation.
	# Restore the current family before the wide home skin binds the buttons.
	var current_scope := clock_controls.clock_speed_scope()
	for toggle in clock_toggle_buttons:
		if is_instance_valid(toggle) and toggle.is_inside_tree() and not toggle.is_queued_for_deletion():
			clock_controls.mount_clock_speed_scope(toggle,current_scope)
	overview_complete=false
	preload("res://scripts/browser_start_page.gd").build(self,page_container)
	overview_complete=page_container.get_child_count()>0


func _showing_faceit_archive() -> bool:
	return active_page=="FACEIT" and has_meta("faceit_archive_view") and not room_open and not match_busy and not activity_busy and not role_selecting

func _build_faceit() -> void:
	if _showing_faceit_archive():
		load("res://scripts/profile_match_details_ui.gd").build_archive(self,page_container)
		return
	if role_selecting:
		_section_bar("NEGOTIATION",[["ROLES","Роли и позиции","Roles & positions"],["TEAMS","Составы","Teams"]],"ROLES")
		var roles_section := _section_content("ROLES")
		RoleDialog.build(self, roles_section)
		FaceitPortal.room_overview(self,pending_lobby,true,_section_content("TEAMS"))
		_finish_sections("ROLES")
		return
	if room_open:
		MatchRoomView.build(self)
		return
	if faceit_login_required or not FaceitAccounts.signed_in(career) or faceit_tab=="ACCOUNTS":
		if not faceit_login_required and FaceitAccounts.signed_in(career): FaceitPortal.header(self)
		FaceitPortal.accounts(self)
		return
	if faceit_tab=="AVATARS":
		FaceitPortal.header(self)
		FaceitPortal.avatars(self)
		return
	if faceit_tab=="MATCHES":
		FaceitPortal.match_history(self)
		return
	if faceit_tab=="LFG":
		load("res://scripts/link_sections.gd").lfg(self,page_container)
		return
	if faceit_tab=="REPORTS":
		FaceitPortal.header(self)
		FaceitUI.moderation_center(self,page_container)
		return
	FaceitPortal.dashboard(self)


func _build_faceit_party(parent: Control) -> void:
	FaceitUI.party(self,parent)

func _build_faceit_activity(parent: Control) -> void:
	FaceitUI._queue_activity(self,parent)


func _build_faceit_queue(parent: Control) -> void:
	QueueView.build(self, parent)


# Re-evaluate the ordinary restrictions at first paint and upon unlock.
# In between, update only a label and the disabled CTA at a committed clock step.
func _refresh_queue_action(initial: bool = false) -> void:
	if not is_instance_valid(find_match_button) or not is_instance_valid(match_status_label): return
	var waiting := find_match_button.has_meta("queue_penalty")
	if not initial and not waiting: return
	var left := SharedQueue.cooldown_remaining(career,"you",_live_page_stamp()) if not match_busy else 0
	if left>0:
		if waiting and int(find_match_button.get_meta("queue_penalty"))==left: return
		find_match_button.set_meta("queue_penalty",left)
		find_match_button.disabled=true
		find_match_button.text="ПОИСК ЧЕРЕЗ %d МИН"%left
		var note := queue_decline_note if not queue_decline_note.is_empty() else "Матч не принят"
		match_status_label.text="%s · осталось %d игровых мин."%[note,left]
		match_status_label.add_theme_color_override("font_color",RED)
		InterfaceUI.set_button_hint(find_match_button,match_status_label.text+" На паузе штраф не сокращается.")
		return
	if waiting:
		find_match_button.remove_meta("queue_penalty")
		find_match_button.text=_t("FIND MATCH   →")
	queue_decline_note=""
	var searching := match_busy and pending_lobby.is_empty()
	var npc_led := not npc_party_host.is_empty()
	var guest_ready := _npc_party_ready()
	var reason := Calendar.reason(career,"FACEIT",false,-1,not npc_led,guest_ready)
	var queue_reason := _t("Finish the current activity first.") if activity_busy else (_t("Awaiting match acceptance.") if match_busy and not searching else (_t(reason) if not match_busy else ""))
	find_match_button.disabled = queue_cancel_pending or activity_busy or (match_busy and not searching) or (not match_busy and not reason.is_empty())
	if not match_busy and PartySessions.break_wait_possible(career,party_ids):
		find_match_button.disabled = true
		if queue_reason.is_empty(): queue_reason = FaceitPortal.words(self,"A teammate is away. Wait or remove the unavailable slot.","Напарник отошёл. Дождись его или убери из группы.")
	if not match_busy and not activity_busy and queue_reason.is_empty():
		var party_reason:=FaceitRules.queue_party_reason(career,party_ids)
		if not party_reason.is_empty(): queue_reason=_t(party_reason)
		if queue_reason.is_empty() and not party_ids.is_empty():
			var live_ids:=FaceitWorld.live_ids(career)
			for id in party_ids:
				if Moderation.banned(career,str(id)) or live_ids.has(FaceitAccounts.owner_id(str(id))) or not FaceitRules.available(career,str(id),int(career["day"]),int(Calendar.state(career)["minute"])):
					queue_reason="%s · %s"%[str(FaceitWorld.profile(career,str(id)).get("name",id)),_t(FaceitRules.presence(career,str(id)))]
					break
		if not queue_reason.is_empty(): find_match_button.disabled=true
	if npc_led and not match_busy:
		find_match_button.text="ЖДЁМ КАПИТАНА" if guest_ready else "ПОИСК ЗАПУСКАЕТ КАПИТАН"
		find_match_button.disabled=true
		if not guest_ready:
			queue_reason="Нажми «Готов» в группе, когда захочешь играть. Подтверждение не снимает паузу."
		elif queue_reason.is_empty(): queue_reason="Ты готов. Капитан начнёт поиск, когда группа будет готова и игровое время идёт."
	InterfaceUI.set_button_hint(find_match_button,queue_reason)
	var status := InterfaceUI.event_text(match_status,ui_language) if not match_status.is_empty() else "Готов к поиску матча"
	if find_match_button.disabled and not queue_reason.is_empty(): status=queue_reason
	match_status_label.text=status
	match_status_label.add_theme_color_override("font_color",RED if find_match_button.disabled and not match_busy else TEXT)


func _roster_club_schedule(tag: String,compact: bool) -> void:
	TournamentUI.Hub.overview_life(self,page_container,tag,true,compact)


func _open_retired_archive(archive: ItemList) -> void:
	var selected := archive.get_selected_items()
	if not selected.is_empty():
		_open_profile(str(archive.get_item_metadata(selected[0])))


func _living_day() -> void:
	_calendar_sleep()


func _training_scope() -> Array:
	return [career.get("day"),FaceitAccounts.active_id(career),career.get("matches"),career.get("role_kd_daily_version")]

func _training_page_current() -> bool:
	var sessions:=page_sections.get("SESSIONS") as Control
	return is_instance_valid(sessions) and sessions.get_meta("training_scope",[])==_training_scope()

func _training_clock_revision() -> int:
	var development := Attributes.ensure(career)
	# History is archival UI data; exclude it from the live refresh signature.
	var revision_development := development.duplicate()
	revision_development.erase("history_v1")
	revision_development.erase("history_version")
	# player_data returns a new wrapper with the same development reference.
	# Strip only that wrapper field or the full timeline re-enters the hash.
	var role_view:=Roles.player_data(career)
	role_view.erase("development")
	var cal:=Calendar.state(career)
	return hash([_training_scope(),revision_development,Form.ensure(career),role_view,DynamicCareer.training_factor(career),Calendar.reason(career,"TRAINING"),Calendar.reason(career,"REST"),cal["energy"],cal["history"],activity_busy,match_busy,planner_running])

func _training_board_navigate(target: String) -> void:
	match target:
		"AIM","CYBERSHOKE","CALENDAR": _open_career_page(target)
		"SESSIONS","CONDITION","SKILLS","ROLES": _select_page_section(target)

func _training_board_selected(kind: String) -> void:
	set_meta("training_selected_kind",kind)

func _training_skill_view_changed(days: int,key: String) -> void:
	set_meta("training_skill_period",days)
	set_meta("training_skill_metric",key)

func _training_skill_details(details: VBoxContainer) -> void:
	TrainingView.skill_details(self, details)


func _toggle_training_history(bar: Control,current_roots: Array,historical_roots: Array,historical_day: int) -> void:
	TrainingView.toggle_training_history(self, bar, current_roots, historical_roots, historical_day)


func _tournament_day() -> void:
	_calendar_sleep()


# A review suggestion opens the existing focus session without spending time,
# energy or experience. The player explicitly starts the session.
func _open_analysis_training(focus: String) -> void:
	if match_busy or activity_busy or planner_running or not Attributes.FOCUS.has(focus):
		return
	section_preferences["TRAINING"]="SESSIONS"
	set_meta("training_selected_kind",focus)
	_open_career_page("TRAINING")
	call_deferred("_focus_analysis_training",focus)

func _open_analysis_dm(report: Dictionary) -> void:
	if clock_step_active:
		if not await clock_idle.await_idle_clock_boundary(): return
	if match_busy or activity_busy or planner_running:
		return
	if not DM.start_program(career,report):
		return
	_pause_clock(false)
	dm_tab = "SERVERS"
	# Only preset the editable selector. Joining and the session clock remain manual.
	var target := 0
	if career["cybershoke"]["program"].get("status","")=="TRAINING":
		var chosen := int(get_meta("dm_target_minutes",0))
		target = chosen if chosen in DMProgress.DURATIONS and chosen>=DM.OPENING_REQUIRED and chosen<=DM.OPENING_MAX else DM.OPENING_MAX
	set_meta("dm_target_minutes",target)
	dm_weapon = "AK-47"
	dm_style = "TAP"
	if not SaveManager.stage_career(career):
		dm_notice = "Ошибка сохранения"
	_show_page("CYBERSHOKE")

func _focus_analysis_training(focus: String) -> void:
	if active_page!="TRAINING" or not is_instance_valid(page_container) or not is_instance_valid(page_scroll):
		return
	var board:=page_container.find_child("AimTrainingBoard",true,false) as AimTrainingBoard
	if is_instance_valid(board): board.select_kind(focus)
	var target := page_container.find_child("TrainingSelectedStart",true,false) as Control
	if not is_instance_valid(target):
		target=page_container.find_child("TrainingStart_"+focus.replace(" ","_"),true,false) as Control
	if is_instance_valid(target) and target.is_visible_in_tree():
		page_scroll.ensure_control_visible(target)

func _train(category: String) -> void:
	if not await _await_player_boundary(): return
	if clock_step_active:
		if not await clock_idle.await_idle_clock_boundary(): return
	if aim_cups.booking_prompt(Calendar.TRAIN_MINUTES,Callable(self,"_train").bind(category)): return
	if match_busy or activity_busy or not Attributes.FOCUS.has(category) or float(Attributes.progress_state(Attributes.ensure(career))["used"]) >= Attributes.DAILY_PRACTICE_LIMIT - 0.00001 or not Calendar.begin(career, "TRAINING"):
		return
	var start := Calendar.stamp(career)
	await _timed_activity("TRAINING", Calendar.TRAIN_MINUTES)
	CareerProgress.apply_training(career,category)
	Calendar.record(career, "TRAINING", start, category)
	_finish_activity()


func _toggle_party(enabled: bool, id: String) -> void:
	if not npc_party_host.is_empty(): return
	if not await _await_player_boundary(): return
	if clock_step_active:
		if not await clock_idle.await_idle_clock_boundary(): return
	if not FaceitAccounts.signed_in(career):
		return
	if match_busy or activity_busy:
		return
	if enabled and not party_ids.has(id):
		var candidate := party_ids.duplicate()
		candidate.append(id)
		var reason := FaceitRules.validate_party(career,candidate)
		if not reason.is_empty():
			social_notice = reason
			_save_faceit_social()
			return
		var online := FaceitRules.available(career,id,int(career["day"]),int(Calendar.state(career)["minute"]))
		var busy: bool = FaceitWorld.live_ids(career).has(FaceitAccounts.owner_id(id)) or Moderation.banned(career, id)
		for member in party_ids:
			if FaceitAccounts.owner_id(str(member)) == FaceitAccounts.owner_id(id):
				busy = true
		social_notice = FaceitRules.request_party(career,id,online,busy)
		if social_notice == "PARTY INVITATION ACCEPTED":
			SharedQueue.leave(career,id,SharedQueue.stamp(int(career["day"]),int(Calendar.state(career)["minute"])))
			party_ids.append(id)
			PartySessions.resolve_plan(career,id,true)
	elif not enabled:
		party_ids.erase(id)
		FaceitRules.social(career)["requeue_until"].erase(id)
	_save_faceit_social()


func _open_npc_parties(id: String="") -> void:
	if match_busy or activity_busy or room_open or planner_running or dm_waiting or role_selecting: return
	if not id.is_empty():
		var p := FaceitWorld.profile(career,id)
		if p.is_empty(): return
		set_meta("FaceitPartyFinderFilters",{"query":str(p.get("name",id))})
	_open_faceit_social("LFG")

func _request_join_npc_party(id: String,_public_lfg: bool = true,expected_members: Array = [],expected_offer: Dictionary = {}) -> void:
	var was_running := clock_running
	var was_guest := not npc_party_host.is_empty()
	if not await _await_player_boundary(): return
	if clock_step_active:
		if not await clock_idle.await_idle_clock_boundary(): return
	if was_guest and npc_party_host.is_empty(): return
	if match_busy or room_open or activity_busy or planner_running or dm_waiting or role_selecting or not FaceitAccounts.signed_in(career):
		clock_running=was_running
		return
	if not party_ids.is_empty():
		social_notice="LEAVE YOUR PARTY FIRST"
	else:
		var advert := SharedQueue.LFG.advert(career,id)
		var members: Array=advert.get("members",[])
		var changed := not expected_members.is_empty() and members!=expected_members
		if not expected_offer.is_empty():
			changed=changed or advert.is_empty() or int(advert.get("posted",-1))!=int(expected_offer.get("posted",-2)) or SharedQueue.LFG.target_size(advert)!=int(expected_offer.get("target",0))
		if changed:
			social_notice="Объявление изменилось. Выбери актуальную пати."
		else:
			var feedback: Dictionary={}
			var result:=FaceitRules.request_join_party(career,members,true,feedback)
			social_notice=str(feedback.get("notice","Заявка в пати отклонена." if result=="PARTY INVITATION DECLINED" else result))
			if result=="JOINED NPC PARTY":
				var now := _npc_party_now()
				var target := SharedQueue.LFG.target_size(advert)
				CaptainLFG.stop(self)
				SharedQueue.LFG.transfer(career,id,now,members)
				party_ids=members.duplicate()
				PartySessions.sync_idle(career,party_ids,party_idle)
				var leader := str(members[0])
				var ready := now+SharedQueue.LFG.captain_delay(leader,now)
				var inherited: Dictionary=advert.get("pressure",{}).duplicate(true)
				inherited.erase("you")
				npc_party_host={"leader":leader,"members":members.duplicate(),"ready_account":"","ready_at":ready,"played":int(advert.get("matches",0)),"retry":0,"pressure":inherited,"events":[],"target":target,"wait_until":ready+NpcPartyDecisions.waiting_budget(leader),"excluded":advert.get("excluded",[]).duplicate()}
				if target>members.size()+1:
					NpcPartySession.plan_recruit(npc_party_host, ready)
					_npc_party_event(leader,"Ты с нами. Теперь найдём третьего.")
				for member in party_ids: SharedQueue.leave(career,str(member),now)
				faceit_tab="PLAY"
				clock_running=true
				clock_accumulator=0.0
				var saved: bool=SaveManager.stage_career(career)
				_show_page("FACEIT")
				if not saved: page_container.add_child(_label("Не удалось сохранить изменения общения. Пока они только в памяти.",12,RED,true))
				return
	clock_running=was_running
	_save_faceit_social()

func _npc_party_now() -> int:
	return SharedQueue.stamp(int(career.get("day",1)),int(Calendar.state(career)["minute"]))

# Session intent only: never store consent in a save or transfer it to
# another account. A captain can still recruit while the guest decides.
func _npc_party_ready() -> bool:
	if npc_party_host.is_empty() or party_ids.is_empty() or party_ids.size()>FaceitRules.PARTY_LIMIT: return false
	if party_ids!=npc_party_host.get("members",[]) or not npc_party_host.get("leader","") in party_ids: return false
	var account := str(npc_party_host.get("ready_account",""))
	return not account.is_empty() and account==str(career.get("faceit_accounts",{}).get("active",""))

func _npc_party_ready_button() -> Button:
	var button := Button.new()
	button.name="NpcPartyReady"
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size",15)
	button.pressed.connect(_toggle_npc_party_ready.bind(button,npc_party_host,str(npc_party_host.get("leader","")),queue_generation))
	_paint_npc_party_ready(button)
	return button

func _paint_npc_party_ready(button: Button) -> void:
	var confirmed := _npc_party_ready()
	button.text="Снять готовность" if confirmed else "Готов"
	button.tooltip_text="Снять готовность до начала поиска. Капитан может не дождаться." if confirmed else "Капитан начнёт поиск, когда группа будет готова и игровое время идёт."
	button.disabled=npc_party_host.is_empty() or match_busy or role_selecting or not pending_lobby.is_empty() or activity_busy or dm_waiting or planner_running or queue_cancel_pending
	MatchBoard.style_tab(button,not confirmed,true)

func _toggle_npc_party_ready(button: Button,host: Dictionary,leader: String,generation: int) -> void:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled or button.is_queued_for_deletion(): return
	if not startup_complete or closing_career or close_requested or _close_save_failed or _player_boundary_pending: return
	if match_busy or role_selecting or queue_cancel_pending or activity_busy or planner_running or dm_waiting or not pending_lobby.is_empty(): return
	if room_open and (room_result.is_empty() or room_result.has("_settlement_error")): return
	if active_page!="FACEIT" or not faceit_workspace or faceit_login_required or not FaceitAccounts.signed_in(career): return
	if generation!=queue_generation or not is_same(host,npc_party_host) or leader!=str(host.get("leader","")): return
	if not leader in party_ids or party_ids!=host.get("members",[]) or party_ids.size()>FaceitRules.PARTY_LIMIT: return
	# Only flip intent, even on a cooperative clock slice. The next settled
	# captain tick is the sole entry point. Never unpause or restart a timer.
	host["ready_account"]="" if _npc_party_ready() else FaceitAccounts.active_id(career)
	_paint_npc_party_ready(button)
	host["refresh_ready"]=true
	if not clock_step_active: _refresh_npc_party_status()

func _refresh_npc_party_status() -> void:
	for parent in [page_container,fixed_page_bar]:
		if is_instance_valid(parent):
			var status := parent.find_child("NpcPartyCaptainStatus",true,false) as Label
			if is_instance_valid(status): status.text=_npc_party_caption()
	if npc_party_host.erase("refresh_ready") and _is_faceit_play_dashboard(): _refresh_queue_action(true)

func _npc_party_caption() -> String:
	if npc_party_host.is_empty(): return ""
	var leader := str(npc_party_host["leader"])
	var nick := str(FaceitWorld.profile(career,leader).get("name",leader))
	var wait := maxi(0,int(npc_party_host["ready_at"])-_npc_party_now())
	var status := ("Поиск не раньше чем через %d мин."%wait) if wait>0 else "Ожидает готовности группы"
	if match_busy: status="Поиск или матч"
	elif not clock_running: status="Игровое время на паузе"
	elif int(npc_party_host.get("recruit_until",0))>_npc_party_now(): status="Ищет третьего участника"
	if not match_busy:
		status=("Ты готов" if _npc_party_ready() else "Нажми «Готов»")+" · "+status
		if int(career.get("calendar",{}).get("energy",100))<Calendar.MATCH_ENERGY:
			status+=" · При старте спишется остаток энергии. Усталость сохранится."
	return "Капитан: %s · %s · %s · сыграно %d"%[nick,"Дуо" if int(npc_party_host.get("target",party_ids.size()+1))==2 else "Трио",status,int(npc_party_host.get("played",0))]

func _npc_session() -> NpcPartySession:
	return NpcPartySession.new(career, npc_party_host, party_ids, party_idle)

func _npc_party_end(message: String) -> void:
	if npc_party_host.is_empty(): return
	var session := _npc_session()
	session.finish(message)
	_apply_party_session(session)

func _apply_party_session(session: NpcPartySession) -> void:
	party_ids = session.members
	if not session.notice.is_empty(): social_notice = session.notice
	if npc_party_host.is_empty() and has_meta("party_waiting"):
		remove_meta("party_waiting")

func _npc_party_depart(message: String) -> void:
	if npc_party_host.is_empty(): return
	var remaining := party_ids.duplicate()
	var played := int(npc_party_host.get("played",0))
	var pressure: Dictionary=npc_party_host.get("pressure",{}).duplicate()
	var excluded: Array=npc_party_host.get("excluded",[]).duplicate()
	pressure.erase("you")
	_npc_party_end(message)
	if remaining.size()==2: SharedQueue.LFG.resume_npc_duo(career,remaining,played,pressure,excluded)

# Resolve only the action described when this control was drawn. A stale
# button must never cancel a new search, a match offer or role selection.
func _leave_party_from_panel(npc_led: bool,cancel_search: bool=false,search_id: int=-1) -> void:
	if not startup_complete or closing_career or close_requested or _close_save_failed or _player_boundary_pending: return
	if activity_busy or dm_waiting or planner_running or role_selecting or room_open or queue_cancel_pending: return
	if npc_led != (not npc_party_host.is_empty()): return
	if cancel_search:
		if npc_led and match_busy and pending_lobby.is_empty() and search_id==queue_generation: _player_cancel_search()
		return
	if match_busy: return
	if npc_led: await _leave_npc_host_party()
	else: await _leave_own_party()

func _leave_npc_host_party() -> void:
	if match_busy or activity_busy or planner_running or npc_party_host.is_empty(): return
	var was_running := clock_running
	if not await _await_player_boundary(): return
	if not npc_party_host.is_empty():
		_npc_party_depart("Ты покинул группу NPC.")
		clock_running=was_running
	_save_faceit_social()

func _npc_party_record_rejection(leader: String,action: String) -> void:
	var old:=FaceitRules.npc_party_review(career,leader)
	FaceitRules.record_npc_party_review(career,leader,maxf(2.0,float(old.get("pressure",0.0))),action,_npc_party_now()+180)

func _npc_reviewed_room() -> Dictionary:
	if room_open and not match_busy and not room_result.get("npc_party_notes", []).is_empty():
		return room_result
	return {}

func _npc_party_event(speaker: String, message: String) -> void:
	var session := _npc_session()
	session.record_event(speaker, message, _npc_reviewed_room())
	_apply_party_session(session)

func _npc_party_after_match(result: Dictionary) -> void:
	var session := _npc_session()
	session.after_match(result, _npc_party_now())
	_apply_party_session(session)
	if not npc_party_host.is_empty():
		clock_running = true
		clock_accumulator = 0.0

func _npc_party_tick() -> void:
	if npc_party_host.is_empty() or match_busy or activity_busy or planner_running or close_requested or closing_career or _player_boundary_pending: return
	if party_ids!=npc_party_host.get("members",[]):
		_npc_party_end("Группа NPC распалась: состав изменился.")
		_pause_after_guest_loss()
		_show_page(active_page)
		return
	_refresh_npc_party_status()
	if not clock_running or not faceit_workspace or faceit_login_required or role_selecting or dm_waiting or not FaceitAccounts.signed_in(career): return
	if is_instance_valid(get_node_or_null("RestOptions")) or is_instance_valid(role_choice_window): return
	for child in find_children("*","Window",true,false):
		if child is Window and child.visible: return
	if room_open and (room_result.is_empty() or room_result.has("_settlement_error")): return
	var now := _npc_party_now()
	if now<int(npc_party_host["ready_at"]): return
	var guest_ready := _npc_party_ready()
	var recruiting := int(npc_party_host.get("target",2))==3 and party_ids.size()==1
	if not guest_ready and not recruiting: return
	if not Calendar.reason(career,"FACEIT",false,-1,false,guest_ready).is_empty() or not FaceitRules.queue_party_reason(career,party_ids).is_empty(): return
	if SharedQueue.cooldown_remaining(career,"you",now)>0: return
	var live := FaceitWorld.live_ids(career)
	for id in party_ids:
		if live.has(FaceitAccounts.owner_id(str(id))) or Moderation.banned(career,str(id)) or SharedQueue.cooldown_remaining(career,str(id),now)>0 or not FaceitRules.available(career,str(id),int(career["day"]),int(Calendar.state(career)["minute"])): return
	if recruiting:
		var session := _npc_session()
		var outcome := session.recruit(now, _npc_reviewed_room())
		_apply_party_session(session)
		if outcome == NpcPartySession.Recruitment.JOINED:
			_save_faceit_social()
		if outcome != NpcPartySession.Recruitment.INACTIVE: return
	if not guest_ready:
		# A timed-out trio can fall back to a duo, but not start without us.
		if recruiting: PartySessions.refresh_wait_ui(self)
		return
	room_open=false
	faceit_tab="PLAY"
	_run_match(true)

func _run_match(npc_started: bool=false) -> void:
	if not npc_party_host.is_empty() and not npc_started: return
	if not await _await_player_boundary(): return
	if clock_step_active:
		if not await clock_idle.await_idle_clock_boundary(): return
	section_preferences["FACEIT_HOME"]="QUEUE"
	if faceit_login_required or not FaceitAccounts.signed_in(career):
		faceit_tab = "ACCOUNTS"
		_show_page("FACEIT")
		return
	if not npc_started and aim_cups.booking_prompt(Calendar.MATCH_RESERVE,Callable(self,"_run_match")): return
	var guest_ready := npc_started and _npc_party_ready()
	if npc_started and not guest_ready: return
	if not startup_complete or match_busy or room_open or activity_busy or planner_running or close_requested or closing_career or not Calendar.reason(career,"FACEIT",false,-1,false,guest_ready).is_empty():
		return
	var queue_now := SharedQueue.stamp(int(career["day"]),int(Calendar.state(career)["minute"]))
	var cooldown_left := SharedQueue.cooldown_remaining(career,"you",queue_now)
	if cooldown_left>0:
		match_status = ""
		_show_page("FACEIT")
		return
	var before_party:=party_ids.duplicate()
	_prune_guest_party()
	if before_party!=party_ids or (npc_started and npc_party_host.is_empty()):
		match_status=FaceitPortal.words(self,"Party changed. Review the current roster.","Состав пати изменился. Проверь группу.")
		_show_page("FACEIT")
		return
	var party_error := FaceitRules.queue_party_reason(career,party_ids)
	if not party_error.is_empty():
		match_status = _t(party_error) + " · " + _t("Remove incompatible party members.")
		_show_page("FACEIT")
		return
	for id in party_ids:
		if Moderation.banned(career, str(id)):
			match_status = "A party member is suspended from FACEIT."
			_show_page("FACEIT")
			return
		if FaceitWorld.live_ids(career).has(FaceitAccounts.owner_id(str(id))):
			match_status = _t("A party member is in a live match. Advance time or watch them finish.")
			_show_page("FACEIT")
			return
		var party_cooldown := SharedQueue.cooldown_remaining(career,str(id),queue_now)
		if party_cooldown>0:
			match_status = "%s · FACEIT cooldown: %d min" % [str(FaceitWorld.profile(career,str(id)).get("name",id)),party_cooldown]
			_show_page("FACEIT")
			return
		if not FaceitRules.available(career,str(id),int(career["day"]),int(Calendar.state(career)["minute"])):
			match_status = "%s · %s" % [str(FaceitWorld.profile(career,str(id)).get("name",id)),_t(FaceitRules.presence(career,str(id)))]
			_show_page("FACEIT")
			return
	clock_running = false
	match_busy = true
	queue_generation += 1
	var token := queue_generation
	var queued_map := selected_map
	var queued_party := party_ids.duplicate()
	pending_lobby = {}
	var started_at := SharedQueue.stamp(int(career["day"]),int(Calendar.state(career)["minute"]))
	CaptainLFG.stop(self)
	SharedQueue.begin_human(career,queued_party,started_at)
	queue_cancel_pending=false
	queue_cancel_refresh=true
	queue_search_info.clear()
	clock_accumulator=0.0
	var ranges := FaceitRules.search_ranges(career,queued_party)
	if ranges.is_empty():
		_cancel_search(false)
		if npc_started: _npc_party_end("Капитан завершил поиск: нет подходящего диапазона.")
		match_status = "Поиск недоступен. Попробуй позже."
		_show_page("FACEIT")
		return
	var waited_minutes := 0
	var failure_reason := ""
	var last_step_us := 0
	# The same elapsed-time bands apply to human and autonomous anchors.
	var radius := int(ranges[0])
	SharedQueue.set_human_radius(career,radius)
	queue_search_info={"stamp":started_at,"waited":0,"radius":radius,"queued":SharedQueue.count(career),"compatible":-1}
	_show_page("FACEIT")
	while true:
		if token!=queue_generation or not match_busy: return
		# Search owns the clock while normal manual time is locked. Use the
		# ordinary three-minute quantum and selected career-time rate. Count
		# simulation work toward pacing rather than sleeping on top of it.
		var step := mini(SEARCH_STEP_MINUTES,SEARCH_LIMIT_MINUTES-waited_minutes)
		if step<=0: break
		var rate:=clock_playback.normalize_ordinary_clock()
		var interval: float = 0.0 if rate==ClockRates.CLOCK_MAX_SPEED else ClockRates.step_interval(step,rate)*maxf(0.05,match_pacing_scale)
		var delay := maxf(0.0,interval-float(last_step_us)/1000000.0)
		if delay>0.0:
			await get_tree().create_timer(delay).timeout
		else:
			await get_tree().process_frame
		if token!=queue_generation or not match_busy: return
		var step_started := Time.get_ticks_usec()
		var before := SharedQueue.stamp(int(career["day"]),int(Calendar.state(career)["minute"]))
		queue_clock_advancing=true
		await _advance_clock(step,true,queued_party,true)
		queue_clock_advancing=false
		# A cooperative simulation can yield to Cancel or OS-close. Never
		# unlock the career or save it halfway through a calendar segment.
		if queue_cancel_pending:
			var refresh_cancel := queue_cancel_refresh and not close_requested
			_cancel_search(refresh_cancel)
			return
		if token!=queue_generation or not match_busy: return
		var after := SharedQueue.stamp(int(career["day"]),int(Calendar.state(career)["minute"]))
		if after<=before: break
		waited_minutes=after-started_at
		if waited_minutes>=SEARCH_LIMIT_MINUTES and SharedQueue.state(career)["human"].get("phase","")!="OFFER": break
		radius=SharedQueue.Policy.stage_radius(ranges,waited_minutes)
		SharedQueue.set_human_radius(career,radius)
		failure_reason=Calendar.reason(career,"FACEIT",false,-1,false,guest_ready and queued_party==party_ids and _npc_party_ready())
		if not failure_reason.is_empty(): break
		# Friends cannot be silently retained past the start of work, practice,
		# an injury or another real commitment.
		for id in queued_party:
			if not FaceitRules.available(career,str(id),int(career["day"]),int(Calendar.state(career)["minute"])) or Moderation.banned(career,str(id)):
				failure_reason="%s · %s" % [str(FaceitWorld.profile(career,str(id)).get("name",id)),_t(FaceitRules.presence(career,str(id)))]
				break
		if not failure_reason.is_empty(): break
		queue_search_info={"stamp":after,"waited":waited_minutes,"radius":radius,"compatible":-1}
		pending_lobby=FaceitWorld.search_shared(career,queued_party,queued_map,-1,radius,aim_busy_ids,queue_search_info)
		# Keep the count captured before invitation decisions. If an NPC
		# declines, the older compatible pool must not be shown as current.
		if pending_lobby.get("ours",[]).size()==5 and pending_lobby.get("theirs",[]).size()==5:
			if active_page=="FACEIT": _show_page("FACEIT")
			_offer_match(token)
			return
		pending_lobby={}
		var registry := SharedQueue.state(career)
		var declined := int(registry.get("last_player_declines",0))
		registry["last_player_declines"]=0
		if declined>0:
			queue_search_info["declined"]=declined
			queue_search_info["compatible"]=-1
		# LIVE can sample inside the three-minute segment. An earlier count
		# is labelled as such, never silently promoted to a new reservation.
		elif int(queue_search_info["compatible"])<0:
			var measured: Dictionary=registry["human"].get("diagnostics",{})
			var sample := int(measured.get("stamp",-1))
			if sample>=before and sample<after and int(measured.get("radius",-1))==radius and int(measured.get("queued",-1))==int(queue_search_info["queued"]):
				queue_search_info["compatible"]=int(measured.get("compatible",-1))
				queue_search_info["sample_age"]=after-sample
		_refresh_queue_count()
		last_step_us=Time.get_ticks_usec()-step_started
	_cancel_search(false)
	if failure_reason.is_empty():
		match_status = ("Поиск завершён: нет подходящего матча за %d мин.") % waited_minutes
	else:
		match_status = _t(failure_reason)
	if npc_started and not npc_party_host.is_empty():
		var leader := str(npc_party_host["leader"])
		var p := FaceitWorld.profile(career,leader)
		var now := _npc_party_now()
		if failure_reason.is_empty() and int(npc_party_host.get("retry",0))<1 and SharedQueue.LFG.wants_next(p,now,1,false):
			npc_party_host["retry"]=1
			NpcPartySession.schedule(npc_party_host, now+SharedQueue.LFG.captain_delay(leader,now,true))
			clock_running=true
			clock_accumulator=0.0
		else:
			_npc_party_event(leader,"Не получилось найти матч. Заканчиваю этот поиск.")
			_npc_party_end("Капитан завершил поиск и распустил группу.")
		SaveManager.stage_career(career)
	_show_page(active_page)


func _refresh_queue_count(refresh_population: bool = true) -> void:
	if is_instance_valid(queue_count_label):
		var queued := SharedQueue.count(career)
		var needed := maxi(0,9-party_ids.size())
		var caption := ("NPC в очереди: %d · нужно вне группы: %d") % [queued,needed]
		if match_busy and pending_lobby.is_empty() and queued<needed:
			caption += (" · не хватает минимум %d") % (needed-queued)
		var stamp := SharedQueue.stamp(int(career["day"]),int(Calendar.state(career)["minute"]))
		var radius := int(SharedQueue.state(career)["human"].get("radius",-1))
		if match_busy and pending_lobby.is_empty() and not queue_cancel_pending:
			var current := int(queue_search_info.get("stamp",-1))==stamp and int(queue_search_info.get("radius",-2))==radius and int(queue_search_info.get("queued",-1))==queued
			var compatible := int(queue_search_info.get("compatible",-1)) if current else -1
			if compatible>=0:
				caption += ("\nПодходят по ELO: %d / %d") % [compatible,needed]
			if queued<needed:
				var arrival := SharedQueue.STEP-posmod(stamp,SharedQueue.STEP)
				caption += ("\nСледующая проверка новых NPC: через %d мин") % arrival
		if queue_count_label.text!=caption: queue_count_label.text=caption
		var hint := "Общая очередь NPC. Подходящие — обычные кандидаты последней попытки с учётом ELO, занятости, блокировок и доступности. Матч требует принятия приглашения."
		if queue_count_label.tooltip_text!=hint: queue_count_label.tooltip_text=hint
		if queue_count_label.autowrap_mode!=TextServer.AUTOWRAP_WORD_SMART: queue_count_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if queue_count_label.mouse_filter!=Control.MOUSE_FILTER_PASS: queue_count_label.mouse_filter=Control.MOUSE_FILTER_PASS
	_refresh_search_console()
	if refresh_population and active_page=="FACEIT":
		FaceitUI.refresh_online(self,false,true)

func _refresh_search_console() -> void:
	if queue_console.is_empty(): return
	var searching := match_busy and pending_lobby.is_empty() and not room_open
	if not searching:
		MatchmakingDesign.refresh_search_console(queue_console,{"active":false},ui_language=="ru")
		return
	if queue_search_info.is_empty(): return
	# One immutable-per-step view for the pinned status and both counters.
	var view := queue_search_info.duplicate()
	view["active"]=true
	view["cancelling"]=queue_cancel_pending
	view["limit"]=SEARCH_LIMIT_MINUTES
	view["needed"]=maxi(0,9-party_ids.size())
	view["arrival"]=SharedQueue.STEP-posmod(int(view["stamp"]),SharedQueue.STEP)
	view["speed"]=ClockRates.ordinary(clock_speed)
	if int(view["queued"])==0: view["compatible"]=0
	if not queue_cancel_pending:
		var radius := int(view["radius"])
		var range_text := "ELO ±%d"%radius if radius<999999 else "любой ELO"
		match_status="Поиск · %s · %02d / %d игровых мин"%[range_text,int(view["waited"]),SEARCH_LIMIT_MINUTES]
		if is_instance_valid(match_status_label) and match_status_label.text!=match_status:
			match_status_label.text=match_status
	MatchmakingDesign.refresh_search_console(queue_console,view,ui_language=="ru")


# Match-found overlay uses its own graphite/orange chrome. Do not recolor the
# rest of FACEIT or replace the actual map vote with a decorative image.
func _offer_match(token: int) -> void:
	SharedQueue.reserve_human(career,pending_lobby,false)
	_refresh_queue_count()
	match_status = "Match found · choose map, then accept."
	if is_instance_valid(match_status_label):
		match_status_label.text = InterfaceUI.event_text(match_status,ui_language)
	accept_dialog=ConfirmationDialog.new()
	var width := mini(900,maxi(480,int(get_viewport_rect().size.x)-36))
	var offer := MatchOffer.new()
	offer.build(accept_dialog, get_viewport_rect().size, width, _t("FACEIT · MATCH FOUND"), _label, pending_lobby, selected_map)
	vote_map = offer.vote_map
	accept_dialog.confirmed.connect(func():
		if token==queue_generation: _accept_match())
	accept_dialog.canceled.connect(func():
		if token==queue_generation: _decline_match())
	add_child(accept_dialog)
	MatchOffer.present(accept_dialog,width)
	MatchmakingDesign.play_match_found(self)
	if animate_pages: MatchmakingDesign.animate_match_offer(offer.frame)
	for remaining in range(ACCEPT_SECONDS, 0, -1):
		if token != queue_generation or not match_busy or room_open:
			return
		if is_instance_valid(offer.countdown):
			offer.countdown.text="%02d"%remaining
			if remaining<=5: offer.countdown.add_theme_color_override("font_color",RED)
		if is_instance_valid(offer.timer_bar): offer.timer_bar.value=remaining
		await get_tree().create_timer(1.0 * match_pacing_scale).timeout
	if token == queue_generation and not room_open:
		_decline_match(true)


func _close_accept_dialog() -> void:
	MatchmakingDesign.stop_match_found(self)
	if is_instance_valid(accept_dialog):
		accept_dialog.hide()
		accept_dialog.queue_free()
	accept_dialog = null
	vote_map = null


func _player_cancel_search() -> void:
	if not match_busy or (room_open and not role_selecting): return
	if not npc_party_host.is_empty(): set_meta("npc_party_cancel_departure",true)
	_cancel_search()

func _cancel_search(refresh: bool = true) -> void:
	# Role selection has reserved players but has not started the match.
	# A live match must settle rather than be silently cancelled.
	if not match_busy or (room_open and not role_selecting):
		return
	if queue_clock_advancing:
		queue_cancel_pending=true
		queue_cancel_refresh=queue_cancel_refresh and refresh
		match_status="Отмена поиска · завершаем текущий шаг мира"
		if is_instance_valid(match_status_label): match_status_label.text=match_status
		if is_instance_valid(find_match_button): find_match_button.disabled=true
		_refresh_search_console()
		return
	queue_cancel_pending=false
	queue_cancel_refresh=true
	queue_search_info.clear()
	queue_generation += 1
	_close_accept_dialog()
	SharedQueue.release_human(career)
	pending_lobby = {}
	match_busy = false
	room_open = false
	role_selecting = false
	match_status = "Search cancelled. Ready to queue."
	if has_meta("npc_party_cancel_departure"):
		remove_meta("npc_party_cancel_departure")
		_npc_party_depart("Ты отменил свой поиск и покинул группу NPC.")
		match_status="Ты вышел из поиска. Остальные участники решают сами, продолжать ли игру."
		SaveManager.stage_career(career)
	if refresh:
		_show_page(active_page)


func _decline_match(expired: bool = false) -> void:
	var now := SharedQueue.stamp(int(career["day"]),int(Calendar.state(career)["minute"]))
	SharedQueue.leave(career,"you",now,SharedQueue.DECLINE_COOLDOWN)
	_cancel_search(false)
	if not npc_party_host.is_empty():
		var leader := str(npc_party_host["leader"])
		npc_party_host["ready_account"]=""
		var count := int(npc_party_host.get("declines",0))+1
		npc_party_host["declines"]=count
		var traits := NpcPartyDecisions.Personality.traits(leader)
		var threshold := 1 if int(traits["patience"])<35 else 2 if int(traits["patience"])<75 else 3
		if count>=threshold:
			_npc_party_event(leader,"Ты не принял матч. Продолжим без тебя.")
			_npc_party_record_rejection(leader,"DECLINE")
			_npc_party_depart("Капитан исключил тебя после отклонения матча.")
		else:
			NpcPartySession.schedule(npc_party_host, now+SharedQueue.DECLINE_COOLDOWN+SharedQueue.LFG.captain_delay(leader,now))
			_npc_party_event(leader,"Не приняли матч. Подождём окончания блокировки.")
			clock_running=true
			clock_accumulator=0.0
	queue_decline_note = "Время принятия истекло" if expired else "Матч отклонён"
	match_status = ""
	_show_page(active_page)


func _accept_match() -> void:
	if not match_busy or pending_lobby.is_empty() or room_open:
		return
	var map_choice := selected_map
	if is_instance_valid(vote_map):
		map_choice = vote_map.get_item_text(vote_map.selected)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# Role selection reserves the offer; only actual start consumes the queue.
	SharedQueue.reserve_human(career,pending_lobby,false)
	FaceitRules.vote(pending_lobby, map_choice, "EU CENTRAL", rng)
	queue_generation += 1
	_close_accept_dialog()
	room_open = true
	role_selecting = true
	room_round = 0
	room_details_open = false
	section_preferences["MATCH"]="OVERVIEW"
	section_preferences["NEGOTIATION"]="ROLES"
	requested_role = str(career["preferred_role"])
	requested_ct = ""
	insist_role = false
	var relationships: Dictionary = FaceitRules.social(career)["relationships"].duplicate(true)
	negotiation_context = {"seed": Negotiation.roll_seed(pending_lobby["ours"], relationships, rng), "style": "BALANCED", "relationships": relationships, "backed_id": ""}
	_refresh_role_preview()
	_show_page("FACEIT")
	if animate_pages and active_page=="FACEIT" and room_open and role_selecting:
		MatchmakingDesign.animate_lobby_entry(self,str(pending_lobby.get("map","")),ui_language=="ru")


func _refresh_role_preview() -> void:
	role_preview = Roles.assign(pending_lobby["ours"], requested_role, insist_role, requested_ct, str(pending_lobby["map"]), negotiation_context)


func _choose_match_role(role: String) -> void:
	if not role_selecting or not role in Roles.ROLES:
		return
	requested_role = role
	_refresh_role_preview()
	_show_page("FACEIT")


func _choose_ct(position: String) -> void:
	if not role_selecting:
		return
	requested_ct = position
	_refresh_role_preview()
	_show_page("FACEIT")


func _set_insist(value: bool) -> void:
	if not role_selecting:
		return
	insist_role = value
	_refresh_role_preview()
	_show_page("FACEIT")


func _confirm_roles() -> void:
	if not role_selecting or not match_busy or pending_lobby.is_empty():
		return
	var queued_party: Array = pending_lobby.get("party_ids",party_ids)
	var party_error := FaceitRules.queue_party_reason(career,queued_party)
	if not party_error.is_empty():
		_cancel_search()
		match_status = _t(party_error)
		_show_page("FACEIT")
		return
	if not FaceitAccounts.matches_session(career,pending_lobby) or not FaceitWorld.matches_npc_sessions(career,pending_lobby):
		_cancel_search(false)
		match_status = "Состав изменился. Начни новый поиск."
		_show_page("FACEIT")
		return
	var guest_ready: bool=_npc_party_ready() and pending_lobby.get("party_ids",[])==party_ids and pending_lobby.get("ours",[]).size()==5 and pending_lobby.get("theirs",[]).size()==5
	if not Calendar.begin(career,"FACEIT",false,-1,guest_ready):
		return
	if guest_ready: npc_party_host["ready_account"]=""
	role_selecting = false
	FaceitWorld.claim_shared(career,pending_lobby)
	SharedQueue.reserve_human(career,pending_lobby,true)
	calendar_start_stamp = Calendar.stamp(career)
	room_quick_sim = false
	incident_waiting = false
	incident_event = {}
	incident_answer = ""
	match_friend_notice = ""
	await _advance_clock(10, true)
	Roles.prepare(pending_lobby,requested_role,insist_role,requested_ct,str(pending_lobby["map"]),negotiation_context)
	room_stage = "WARMUP"
	room_paused = false
	room_speed = 1.0
	room_tactic = "AUTO_META"
	room_buy = "AUTO"
	scoreboard_sort = "KILLS"
	scoreboard_ascending = false
	pending_lobby["party_ids"] = queued_party.duplicate()
	pending_lobby["friend_cohesion"] = SocialDialogue.cohesion(FaceitRules.social(career), queued_party)
	room_simulator = MatchSimulator.new()
	pending_lobby["match_start"]=Form.dm_clock(career)
	pending_lobby["warmup_policy"]=MatchSimulator.RoundV4.WARMUP_POLICY
	room_result = room_simulator.start_match(career, str(pending_lobby["map"]), -1, pending_lobby)
	room_simulator.interactive_incidents = true
	_show_page("FACEIT")
	for remaining in range(int(WARMUP_SECONDS), 0, -1):
		room_stage = "WARMUP · %ds" % remaining
		_update_room_score()
		await _wait_room(1.0)
	var format_version := MatchFormat.version_of(room_result)
	var half_rounds := MatchFormat.half(format_version)
	var regulation := MatchFormat.regulation(format_version)
	while not room_simulator.finished:
		if room_round == half_rounds or MatchFormat.overtime_reset(room_round,format_version):
			room_stage = "HALFTIME · SIDE SWITCH" if room_round == half_rounds else ("OVERTIME · MR3" if room_round == regulation else "OVERTIME · SIDE SWITCH")
			_update_room_score()
			await _wait_room(BREAK_SECONDS)
			# MR15 uses the same three-minute round slot as background LIVE.
			# The presentation break does not add a second clock charge.
			if format_version < MatchFormat.CURRENT:
				await _advance_clock(5, true)
		room_stage = "LIVE"
		_update_room_score()
		await _wait_room(ROUND_SECONDS)
		var incidents_before: int = room_result.get("incidents",[]).size()
		room_simulator.play_round(room_tactic, room_buy)
		if not room_simulator.incident_pending.is_empty():
			await _resolve_live_incident()
		# Both automatic NPC replies and manual replies affect the relationship once.
		var resolved: Array = room_result.get("incidents",[])
		for idx in range(incidents_before,resolved.size()):
			var settled: Dictionary = resolved[idx]
			var challenge := _apply_incident_social(settled,str(settled["action"]))
			if not challenge.is_empty(): settled["duel_challenge"]=challenge
		# The deciding score is known before the last cooperative calendar step.
		# Do not leave the previous round on screen or announce uncredited Elo.
		if room_simulator.finished:
			room_round = room_result["rounds"].size()
			_update_room_score()
			_room_finish_progress("Подводим итоги матча…")
			# Even when no background room needs a frame, paint the score first.
			await get_tree().process_frame
			if closing_career: return
		await _advance_clock(MatchFormat.ROUND_MINUTES if format_version >= MatchFormat.CURRENT else 2, true)
		if not room_simulator.finished:
			room_round = room_result["rounds"].size()
			_update_room_score()
	_finish_match(room_result)
	room_simulator = null


# A dialog must survive page re-renders: it is attached to the root, not the
# match page, and the round coroutine stops until an explicit answer.
func _resolve_live_incident() -> void:
	if room_simulator==null or room_simulator.incident_pending.is_empty(): return
	incident_event = room_simulator.incident_pending.duplicate(true)
	incident_waiting = true
	incident_answer = ""
	IncidentDialog.open(self)
	while incident_waiting and is_inside_tree():
		await get_tree().process_frame
	if room_simulator!=null and not incident_answer.is_empty():
		room_simulator.resolve_incident(incident_event,incident_answer)
	incident_event = {}

func _apply_incident_social(event: Dictionary,action: String) -> Dictionary:
	var target := str(event.get("target",""))
	var speaker := str(event.get("speaker",""))
	var other := speaker if target=="you" else target
	if other=="you" or not [target,speaker].has("you"): return {}
	var social := FaceitRules.social(career)
	var effect := MatchIncidents.effect(action)
	SocialDialogue.adjust(social,other,int(effect["trust"]),0,int(effect["tension"]))
	var challenge: Dictionary={}
	# Only the player can issue a challenge on their own behalf.
	if action=="DUEL" and target=="you":
		var day := int(career.get("day",1))
		var chance := clampf(0.25+MatchIncidents.toxicity(other)*0.45,0.25,0.70)
		var roll := float(posmod(("%s/%d/%d"%[other,day,int(event["round"])]).hash(),10000))/10000.0
		challenge=FaceitRules.conflict_duel(career,other,int(event["round"]),roll<chance)
		challenge["name"]=str(event.get("speaker_name",other))
	var journal: Array = career.get("match_conflict_history",[])
	journal.append({"day":int(career.get("day",1)),"npc":other,"action":action,"round":int(event["round"])})
	while journal.size()>80: journal.pop_front()
	career["match_conflict_history"] = journal
	return challenge

func _choose_incident(action: String) -> void:
	if not incident_waiting or not action in MatchIncidents.ACTIONS: return
	if action=="GRIEF" and bool(incident_event.get("grief_forbidden",false)): return
	incident_answer = action
	incident_waiting = false
	if is_instance_valid(incident_window):
		incident_window.queue_free()
		incident_window = null


func _wait_room(seconds: float) -> void:
	var remaining := seconds * match_pacing_scale
	while remaining > 0.0:
		await get_tree().process_frame
		if room_quick_sim:
			return
		if not room_paused:
			remaining -= get_process_delta_time() * room_speed


func _toggle_room_pause() -> void:
	if not _playing_room() or room_quick_sim:
		return
	room_paused = not room_paused
	if is_instance_valid(room_pause_button):
		room_pause_button.text = _t("RESUME" if room_paused else "PAUSE")
	if is_instance_valid(room_phase_label):
		var prefix := _t("PAUSED · ")
		var caption := room_phase_label.text.trim_prefix(prefix)
		room_phase_label.text = prefix+caption if room_paused else caption
	# Pausing does not change score, economy, journal or match chat.
	clock_playback.clock_control_feedback()


# Live views follow the upcoming round; final and archived views use the last played side.
func _room_our_ct() -> bool:
	var rounds: Array=room_result.get("rounds",[])
	if match_busy and room_simulator!=null and not room_simulator.finished:
		return MatchFormat.ct_side(room_simulator.starts_ct,room_round,room_simulator.overtime_rules_version)
	if not rounds.is_empty():
		var recorded:=str(rounds.back().get("side",""))
		if recorded=="CT": return true
		if recorded=="T": return false
	return false


func _refresh_economy_preview() -> void:
	if not is_instance_valid(room_economy_label) or room_simulator == null:
		return
	var ours := room_simulator.economy_preview(0, room_buy)
	var theirs := room_simulator.economy_preview(1)
	var view: Dictionary=room_economy_label.get_meta("broadcast",{})
	if not view.is_empty():
		Broadcast.update_economy(view,ours,theirs,[_t(str(ours.get("plan",""))),_t(str(theirs.get("plan","")))],_room_our_ct())
		room_economy_label.visible=not view["root"].visible
	if ours.is_empty() or theirs.is_empty():
		room_economy_label.text = _t("MATCH COMPLETE")
		return
	room_economy_label.text = _t("NEXT ROUND · TEAM BANK $%d · %d/5 rifle-ready · %s\nOPPONENT · $%d · %d/5 rifle-ready · %s%s") % [int(ours["cash"]), int(ours["ready"]), _t(str(ours["plan"])), int(theirs["cash"]), int(theirs["ready"]), _t(str(theirs["plan"])), _t(" · ECONOMY RESET") if bool(ours["reset"]) else ""]


func _match_team_name(side: int) -> String:
	return MatchBoard.match_team_name(self, side)


func _request_rematch() -> void:
	if not npc_party_host.is_empty(): return
	# Play again is a normal new search, never an instant private ranked room.
	if match_busy or activity_busy or not Calendar.reason(career,"FACEIT").is_empty(): return
	room_open=false
	await _run_match()


func _set_profile_tab(tab: String) -> void:
	if active_page != "PROFILE" or not tab in ["ATTRIBUTES","FACEIT","CAREER","SOCIAL","MODES","CHEMISTRY"]:
		return
	if faceit_workspace and tab not in ["FACEIT","SOCIAL","MODES","CHEMISTRY"] and not (tab=="CAREER" and profile_id!="you" and not profile_id.begins_with("npc_alt_")):
		return
	if not faceit_workspace:
		_open_link_identity(profile_id)
		return
	# Keep old explicit social actions compatible with the unified FACEIT profile.
	if faceit_workspace and tab=="SOCIAL":
		profile_tab="FACEIT"
		set_meta("ProfileFACEITView",5 if profile_id!="you" else 4)
	else:
		profile_tab = tab
		if faceit_workspace and tab=="FACEIT": set_meta("ProfileFACEITView",0)
	page_scroll.set_deferred("scroll_vertical",0)
	_show_page("PROFILE")


# Every nickname opens the native profile of its platform.
# Explicit FACEIT account links stay separate from LINK identity links.
func _open_context_profile(id: String, requested_tab: String = "") -> void:
	if requested_tab in ["FACEIT","CHEMISTRY","SOCIAL","CAREER","RIVAL"]:
		_open_profile(id,requested_tab)
		return
	if faceit_workspace:
		_open_profile(id,requested_tab)
		return
	match active_page:
		"CYBERSHOKE":
			_dm_open_platform_profile(id)
			return
		"AIM":
			_aim_open_platform_profile(id)
			return
	if active_page=="SOCIAL":
		_open_link_contact_profile(id)
		return
	_open_profile(id)

# A FACEIT chat can contain an undisclosed alias or purchased account.
# Do not route these to their physical owner's LINK profile.
func _link_contact_has_identity(id: String) -> bool:
	if id.is_empty() or id.begins_with("npc_alt_"): return false
	# A LINK author is a person, even after selling or buying a FACEIT account.
	if not faceit_workspace and active_page=="SOCIAL" and social_tab in ["LINK_DM","LINK_PROFILE","GROUPS","COMMUNITY","LINK_GUIDE","LINK_HQ","LINK_PEOPLE"]:
		if id=="you": return true
		return not load("res://scripts/link_private_inbox.gd").author(career,id,true).is_empty()
	var p := FaceitWorld.profile(career,id)
	if p.is_empty() or bool(p.get("is_alias",false)): return false
	if faceit_workspace or active_page=="SOCIAL":
		return load("res://scripts/link_faceit_connections.gd").person_fields_visible(career,p)
	return not bool(p.get("account_buyer",false)) or load("res://scripts/link_sections.gd").faceit_connection(career,p)

func _open_link_contact_profile(id: String) -> void:
	if _link_contact_has_identity(id):
		_open_link_identity(id)
	else:
		_open_profile(id,"FACEIT")

func _open_link_dm(id: String) -> void:
	if career.is_empty() or id=="you" or match_busy or activity_busy or planner_running or dm_waiting or room_open or role_selecting: return
	if faceit_workspace: return
	var inbox=load("res://scripts/link_private_inbox.gd")
	if inbox.author(career,id,true).is_empty(): return
	link_dm_peer=id
	if has_meta("link_dm_query"): remove_meta("link_dm_query")
	faceit_workspace=false
	faceit_login_required=false
	social_notice=""
	social_tab="LINK_DM"
	_show_page("SOCIAL")
	if is_instance_valid(page_scroll): page_scroll.set_deferred("scroll_vertical",0)

func _save_link_private() -> void:
	var saved: bool=SaveManager.stage_career(career)
	if active_page=="SOCIAL" and not faceit_workspace and social_tab=="LINK_DM":
		_show_page("SOCIAL")
		if not saved: page_container.add_child(_label("Не удалось сохранить изменения LINK. Пока они только в памяти.",12,RED,true))

# An open results screen is not proof of settlement. Only a profile reached
# from the credited room may leave through _show_page's normal site cleanup.
# This check is read-only: no second result application, saving or room reset.
func _profile_room_settled() -> bool:
	if not room_open or not faceit_workspace or active_page!="PROFILE" or profile_return!="FACEIT": return false
	if match_busy or activity_busy or planner_running or dm_waiting or role_selecting or incident_waiting: return false
	if room_simulator!=null or not pending_lobby.is_empty() or closing_career or close_requested: return false
	if not is_instance_valid(page_container) or clock_step_active: return false
	if faceit_login_required or not _faceit_can_resume() or has_meta("faceit_archive_view"): return false
	if room_result.is_empty() or room_result.has("_settlement_error") or not is_same(room_result,career.get("last_match")): return false
	var match_id:=str(room_result.get("profile_match_id",""))
	var archive: Variant=career.get("profile_match_archive")
	if match_id.is_empty() or not archive is Dictionary or not archive.get("maps") is Dictionary: return false
	var card: Variant=archive["maps"].get(match_id)
	if not card is Dictionary: return false
	var finished: Variant=card.get("finished_at")
	return (finished is int or finished is float) and is_finite(float(finished)) and float(finished)>=0.0

func _open_link_identity(id: String,expected_uid: String="") -> void:
	if career.is_empty() or id.is_empty(): return
	if match_busy or activity_busy or planner_running or dm_waiting or role_selecting: return
	if room_open and (id!=profile_id or not _profile_room_settled()): return
	var from_alias := id.begins_with("npc_alt_")
	var source_slot := id
	if from_alias:
		var from_contact: bool=active_page=="SOCIAL" and social_tab in ["FRIENDS","MESSAGES"] and social_contact_id==id
		if not faceit_workspace or not ((active_page=="PROFILE" and profile_id==id) or from_contact) or expected_uid.is_empty(): return
		var alias := FaceitWorld.profile(career,id)
		if str(alias.get("account_uid",id))!=expected_uid: return
		id=load("res://scripts/link_faceit_connections.gd").linked_alias_person(career,alias)
		if id.is_empty(): return
	var person := FaceitWorld.profile(career,id)
	if person.is_empty() or bool(person.get("is_alias",false)): return
	# Reject a stale primary-account shortcut just as we do for an alias.
	if not from_alias and not expected_uid.is_empty() and load("res://scripts/link_faceit_connections.gd").faceit_profile_uid(person)!=expected_uid: return
	# FACEIT-to-LINK navigation requires an authorized current connection.
	var from_faceit_social := active_page=="SOCIAL" and social_tab not in ["LINK_DM","LINK_PROFILE","GROUPS","COMMUNITY","LINK_GUIDE","LINK_HQ","LINK_PEOPLE"]
	if (faceit_workspace or from_faceit_social) and not from_alias and not load("res://scripts/link_sections.gd").faceit_connection(career,person): return
	if faceit_workspace and is_instance_valid(browser_shell): browser_shell.remember_faceit_view()
	# Preserve the source platform so a LINK identity opened from AIM,
	# CYBERSHOKE, FACEIT or a conversation can return to the exact context.
	# When navigating between LINK profiles, keep the original origin.
	if not (active_page=="SOCIAL" and social_tab=="LINK_PROFILE" and not faceit_workspace):
		set_meta("link_identity_origin",{
			"id":id,"page":active_page,"faceit_workspace":faceit_workspace,
			"faceit_login_required":faceit_login_required,"profile_id":profile_id,
			"profile_tab":profile_tab,"tab":social_tab,"peer":link_dm_peer,
			"contact":social_contact_id,
			"scroll":page_scroll.scroll_vertical if is_instance_valid(page_scroll) else 0
		})
	elif has_meta("link_identity_origin"):
		var origin: Dictionary=get_meta("link_identity_origin",{}).duplicate()
		origin["id"]=id
		set_meta("link_identity_origin",origin)
	if from_alias and active_page=="PROFILE":
		_remember_character_platform("LINK",source_slot)
		var back: Dictionary=get_meta("character_platform_return_LINK",{})
		back["id"]=id
		back["account_slot"]=source_slot
		back["account_uid"]=expected_uid
		set_meta("character_platform_return_LINK",back)
	elif active_page=="PROFILE" and profile_id==id:
		_remember_character_platform("LINK",id)
	elif active_page!="SOCIAL" or social_tab!="LINK_PROFILE" or str(get_meta("link_public_identity","you"))!=id:
		if has_meta("character_platform_return_LINK"): remove_meta("character_platform_return_LINK")
	faceit_workspace=false
	faceit_login_required=false
	set_meta("link_public_identity",id)
	social_tab="LINK_PROFILE"
	_show_page("SOCIAL")
	if is_instance_valid(page_scroll): page_scroll.set_deferred("scroll_vertical",0)

func _back_from_link_identity(id: String) -> void:
	if match_busy or activity_busy or planner_running: return
	var origin: Dictionary=get_meta("link_identity_origin",{})
	if origin.get("id","")!=id: return
	remove_meta("link_identity_origin")
	if has_meta("link_public_identity"): remove_meta("link_public_identity")
	var return_page := str(origin.get("page","SOCIAL"))
	faceit_workspace=bool(origin.get("faceit_workspace",false))
	faceit_login_required=bool(origin.get("faceit_login_required",false))
	profile_id=str(origin.get("profile_id",profile_id))
	profile_tab=str(origin.get("profile_tab",profile_tab))
	social_tab=str(origin.get("tab","LINK_DM"))
	link_dm_peer=str(origin.get("peer",""))
	social_contact_id=str(origin.get("contact",""))
	_show_page(return_page)
	if is_instance_valid(page_scroll): page_scroll.set_deferred("scroll_vertical",int(origin.get("scroll",0)))

func _open_profile(id: String, requested_tab: String = "", restored_view: int = -1) -> void:
	# Legacy callers default to LINK outside FACEIT; explicit account
	# requests and anonymous accounts must stay on the FACEIT platform.
	if career.is_empty() or id.is_empty(): return
	var target := FaceitWorld.profile(career,id)
	if target.is_empty(): return
	# Busy matches/training still allow a read-only quick preview. Apply this
	# before LINK routing so a generic click cannot silently disappear.
	if match_busy or activity_busy or planner_running or dm_waiting:
		_preview_profile(id)
		return
	if not faceit_workspace and (room_open or role_selecting): return
	# Explicit FACEIT sub-tabs (SOCIAL, CAREER, RIVAL, CHEMISTRY, etc.) must
	# remain on FACEIT. Only an unqualified profile click defaults to LINK.
	if not faceit_workspace and requested_tab.is_empty() and _link_contact_has_identity(id):
		_open_link_identity(id)
		return
	if not _faceit_can_resume():
		var origin: Dictionary={}
		if not faceit_workspace:
			origin={"page":active_page,"social_tab":social_tab,"peer":link_dm_peer,"contact":social_contact_id,"identity":str(get_meta("link_public_identity","you")),"scroll":page_scroll.scroll_vertical if is_instance_valid(page_scroll) else 0}
		_faceit_enter_site()
		set_meta("pending_faceit_profile",{"id":id,"tab":requested_tab,"origin":origin})
		return
	if not faceit_workspace:
		set_meta("faceit_profile_origin",{"page":active_page,"social_tab":social_tab,"peer":link_dm_peer,"contact":social_contact_id,"identity":str(get_meta("link_public_identity","you")),"scroll":page_scroll.scroll_vertical if is_instance_valid(page_scroll) else 0})
		faceit_workspace=true
		faceit_login_required=false
	if has_meta("profile_match_return") and get_meta("profile_match_return").get("target","")!=id: remove_meta("profile_match_return")
	if career.is_empty() or id.is_empty() or FaceitWorld.profile(career,id).is_empty():
		return
	if active_page!="PROFILE":
		profile_return_scroll = page_scroll.scroll_vertical if is_instance_valid(page_scroll) else 0
	profile_tab = "FACEIT"
	if requested_tab in ["FACEIT","SOCIAL","CAREER","CHEMISTRY"]:
		profile_tab = requested_tab
	if requested_tab == "RIVAL":
		profile_tab = "SOCIAL"
		set_meta("ProfileSOCIALView",2)
	if faceit_workspace and profile_tab in ["FACEIT","SOCIAL"]:
		# Explicit rival shortcuts go to relationships; ordinary names open overview.
		profile_tab="FACEIT"
		var relationship_index:=5 if id!="you" else 4
		set_meta("ProfileFACEITView",relationship_index if requested_tab=="RIVAL" or (requested_tab=="SOCIAL" and not room_open) else (3 if requested_tab=="SOCIAL" else 0))
	# A return from a recorded match already knows the desired subview.
	# Install it before building the profile or updating browser history.
	if restored_view>=0: set_meta("ProfileFACEITView",restored_view)
	profile_id = id
	profile_return = active_page if active_page != "PROFILE" else profile_return
	_show_page("PROFILE")


func _back_from_profile() -> void:
	if match_busy or activity_busy or planner_running or active_page!="PROFILE":
		return
	if faceit_workspace and _return_from_character_platform("FACEIT",profile_id):
		if has_meta("faceit_profile_origin"): remove_meta("faceit_profile_origin")
		return
	if has_meta("profile_match_return") and load("res://scripts/profile_match_details_ui.gd").return_to_match(self): return
	if has_meta("faceit_profile_origin"):
		var origin: Dictionary=get_meta("faceit_profile_origin")
		remove_meta("faceit_profile_origin")
		faceit_workspace=false
		faceit_login_required=false
		social_tab=str(origin.get("social_tab","LINK_DM"))
		link_dm_peer=str(origin.get("peer",""))
		social_contact_id=str(origin.get("contact",""))
		set_meta("link_public_identity",str(origin.get("identity","you")))
		_show_page(str(origin.get("page","OVERVIEW")))
		if is_instance_valid(page_scroll): page_scroll.set_deferred("scroll_vertical",int(origin.get("scroll",0)))
		return
	var destination := profile_return
	var scroll := profile_return_scroll
	_show_page(destination)
	if active_page==destination and is_instance_valid(page_scroll):
		page_scroll.set_deferred("scroll_vertical",scroll)

func _open_club_page(tag: String,view: int=0,source_profile_id: String="") -> void:
	if match_busy or activity_busy or planner_running or role_selecting or dm_waiting:
		return
	if room_open and (source_profile_id.is_empty() or source_profile_id!=profile_id or not _profile_room_settled()): return
	# Checking a tag must not materialize a roster before the hub builds it.
	if tag.is_empty() or GameData.scene_club(tag).is_empty():
		return
	if faceit_workspace and is_instance_valid(browser_shell): browser_shell.remember_faceit_view()
	faceit_workspace = false
	set_meta("club_focus_tag",tag)
	set_meta("ClubHubView",clampi(view,0,5))
	_show_page("CLUBS")
	if is_instance_valid(page_scroll):
		page_scroll.set_deferred("scroll_vertical",0)

# Keep links recognisable without breaking each platform’s visual identity.
func _profile_hover_color() -> Color:
	if active_page=="CYBERSHOKE": return Color("#74e3cf")
	if active_page=="AIM": return Color("#b39aff")
	if faceit_workspace: return FaceitPortal.ORANGE
	return ACCENT

# Compact, keyboard-accessible link for tables which already have an avatar.
# Empty slots remain plain non-interactive text.
func _nickname_button(id: String, caption: String, font_size: int = 13, tint: Color = TEXT, show_club: bool=false) -> Button:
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
	button.add_theme_color_override("font_hover_color",FaceitPortal.ORANGE if faceit_workspace else ACCENT)
	button.add_theme_color_override("font_pressed_color",FaceitPortal.ORANGE if faceit_workspace else ACCENT)
	button.disabled = id.is_empty() or FaceitWorld.profile(career,id).is_empty()
	button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	button.tooltip_text = caption if button.disabled else caption+" · "+("Открыть профиль")
	ProfileHover.button(button,_profile_hover_color())
	button.pressed.connect(Callable(self,"_open_context_profile").bind(id))
	if show_club: ClubBadge.attach_current(self,button,id)
	return button

# Read-only player card; no navigation, saves, or changes to the current match.
func _preview_profile(id: String) -> void:
	if is_instance_valid(role_choice_window) and role_choice_window.visible: return
	if career.is_empty() or id.is_empty() or is_instance_valid(get_node_or_null("QuickPlayerProfile")): return
	var person := FaceitWorld.profile(career,id)
	if person.is_empty(): return
	var identity_visible: bool=id=="you" or (not id.begins_with("npc_alt_") and not bool(person.get("is_alias",false)) and ((not faceit_workspace and not match_busy and not room_open) or load("res://scripts/link_sections.gd").faceit_connection(career,person)))
	var detail := ""
	if identity_visible:
		detail=AgeUI.append_caption(_t(str(person.get("preferred_role","RIFLER"))),person,int(career.get("day",1)),ui_language)
		if id=="you": detail+=" · %.1f OVR"%float(person.get("skill",0.0))
	var can_open := not match_busy and not activity_busy and not planner_running and not dm_waiting
	var preview: Script=preload("res://scripts/faceit_quick_profile.gd")
	preview.open(self,id,person,FaceitWorld.stats(person),VisualAssets.account_avatar(career,id),detail,can_open)

# A matchroom action is bound to the displayed account ID, never a nickname.
# Keep the current room/scoreboard alive when clicking social controls.
func _match_friend_available() -> bool:
	return FaceitAccounts.signed_in(career) and not activity_busy and not planner_running and (not match_busy or _playing_room())

func _add_match_friend_action(parent: Control, id: String) -> void:
	if id.is_empty() or id == "you":
		return
	var button := _button("ADD FRIEND", Callable(self,"_match_friend_action").bind(id), false)
	button.name = "MatchFriend_" + id
	button.set_meta("match_friend_id", id)
	button.custom_minimum_size = Vector2(0, 26)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	parent.add_child(button)
	_update_match_friend_button(button, id)

func _update_match_friend_button(button: Button, id: String) -> void:
	var status := FaceitRules.friend_status(career,id)
	var reason := ""
	var caption := "ADD FRIEND"
	match status:
		"FRIEND":
			caption = "REMOVE FRIEND"
			if match_busy:
				reason = "MATCH IN PROGRESS"
		"PENDING":
			caption = "CANCEL REQUEST"
		"INCOMING":
			caption = "ACCEPT FRIEND REQUEST"
			reason = FaceitRules.friend_accept_reason(career,id)
		_:
			reason = FaceitRules.friend_request_reason(career,id)
			if not reason.is_empty():
				caption = "FRIEND REQUEST DECLINED" if status == "DECLINED" else reason
	button.text = _t(caption)
	if status == "PENDING":
		button.text = "Заявка отправлена · отменить"
	button.disabled = not _match_friend_available() or not reason.is_empty()
	button.tooltip_text = _t(reason) if not reason.is_empty() else (_t("WAITING FOR THEIR RESPONSE") if status == "PENDING" else button.text)
	if not FaceitAccounts.signed_in(career):
		button.tooltip_text = "Войди в FACEIT"

func _refresh_match_friend_buttons() -> void:
	if not is_instance_valid(page_container) or not (active_page == "LIVE" or (active_page == "FACEIT" and room_open)):
		return
	for node in page_container.find_children("MatchFriend_*","Button",true,false):
		var button := node as Button
		if is_instance_valid(button) and button.has_meta("match_friend_id"):
			_update_match_friend_button(button,str(button.get_meta("match_friend_id")))
	for notice in page_container.find_children("MatchFriendNotice*","Label",true,false):
		notice.text = match_friend_notice
		notice.visible = not match_friend_notice.is_empty()

func _add_match_friend_notice(parent: Control) -> void:
	var notice := _label(match_friend_notice,12,TEXT,true)
	notice.name = "MatchFriendNotice"
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.visible = not match_friend_notice.is_empty()
	parent.add_child(notice)

func _match_friend_action(id: String) -> void:
	if not _match_friend_available() or id == "you" or id.is_empty():
		return
	var profile := FaceitRules.contact_profile(career,id)
	var status := FaceitRules.friend_status(career,id)
	var message := ""
	match status:
		"FRIEND":
			if match_busy:
				return
			FaceitRules.set_friend(career,id,false)
			party_ids.erase(id)
			message = "FRIEND REMOVED"
		"PENDING":
			message = "FRIEND REQUEST CANCELLED" if FaceitRules.cancel_friend(career,id) else "FRIEND REQUEST UNAVAILABLE"
		"INCOMING":
			message = "FRIEND REQUEST ACCEPTED" if FaceitRules.respond_friend(career,id,true) else "FRIEND REQUEST UNAVAILABLE"
		_:
			message = FaceitRules.request_friend(career,id)
	social_notice = message
	match_friend_notice = str(profile.get("name",id)) + " · " + _t(message)
	# The running match commits once at completion; don't save a partial match.
	if not match_busy and not SaveManager.stage_career(career):
		match_friend_notice += " · " + _t("SAVE FAILED")
	_refresh_match_friend_buttons()

func _set_friend(id: String, enabled: bool) -> void:
	if not FaceitAccounts.signed_in(career):
		return
	if match_busy or activity_busy or id == "you" or FaceitWorld.profile(career, id).is_empty():
		return
	if enabled:
		if FaceitRules.friend_status(career,id) == "INCOMING":
			social_notice = "FRIEND REQUEST ACCEPTED" if FaceitRules.respond_friend(career,id,true) else "FRIEND REQUEST UNAVAILABLE"
		else:
			social_notice = FaceitRules.request_friend(career,id)
	else:
		FaceitRules.set_friend(career,id,false)
		party_ids.erase(id)
		social_notice = "FRIEND REMOVED"
	_save_faceit_social()


func _respond_friend_request(id: String, accept: bool) -> void:
	if match_busy or activity_busy:
		return
	var changed:=FaceitRules.respond_friend(career,id,accept)
	if changed:
		social_notice = "FRIEND REQUEST ACCEPTED" if accept else "FRIEND REQUEST DECLINED"
	else:
		social_notice = "FRIEND REQUEST UNAVAILABLE"
	_save_faceit_social(id if changed and not accept else "")


func _set_follow(id: String,enabled: bool) -> void:
	if match_busy or activity_busy or not FaceitAccounts.signed_in(career) or id=="you" or FaceitWorld.profile(career,id).is_empty():
		return
	if FaceitRules.Followers.set_follow(career,id,FaceitRules.Followers.key(career,"you"),enabled,int(career["day"])):
		_save_faceit_social()

func _cancel_friend_request(id: String) -> void:
	if match_busy or activity_busy:
		return
	if FaceitRules.cancel_friend(career,id):
		social_notice = "FRIEND REQUEST CANCELLED"
		_save_faceit_social()


func _respond_invite(id: String, accept: bool) -> void:
	if match_busy or activity_busy:
		return
	if accept and not npc_party_host.is_empty():
		social_notice="Ты не капитан этой пати. Сначала покинь её."
		_save_faceit_social()
		return
	if accept:
		var candidate := party_ids.duplicate()
		if not candidate.has(id):
			candidate.append(id)
		var reason := FaceitRules.validate_party(career,candidate,id)
		if reason.is_empty():
			reason = FaceitRules.party_accept_reason(career,id)
		if not reason.is_empty():
			social_notice = reason
			_save_faceit_social()
			return
	if not FaceitRules.consume_invite(career,id,accept,party_ids.size() < FaceitWorld.PARTY_LIMIT or party_ids.has(id)):
		return
	if accept and not party_ids.has(id):
		SharedQueue.leave(career,id,SharedQueue.stamp(int(career["day"]),int(Calendar.state(career)["minute"])))
		party_ids.append(id)
	PartySessions.resolve_plan(career,id,accept)
	social_notice = "PARTY INVITATION ACCEPTED" if accept else "PARTY INVITATION DECLINED"
	_save_faceit_social()


func _room_finish_progress(stage: String) -> void:
	if is_instance_valid(room_phase_label):
		room_phase_label.text = "ИТОГОВЫЙ СЧЁТ"
	if not is_instance_valid(room_economy_label) or not room_economy_label.is_inside_tree(): return
	var controls := room_economy_label.get_parent().get_node_or_null("RoomRoundControls") as Control
	if is_instance_valid(controls): controls.hide()
	room_economy_label.visible = true
	room_economy_label.text = stage


func _finish_match(result: Dictionary) -> void:
	if pending_lobby.is_empty() or not match_busy or not room_open or closing_career:
		return
	# Claim completion and settle synchronously. In either outcome the lobby
	# is consumed before we yield, so a signal cannot credit this match twice.
	var started := Time.get_ticks_usec()
	match_busy = false
	_settle_room_result(result)
	_note_ui_stall("faceit_settlement",started)

	# Paint the final page before any elapsed-time checkpoint. Match
	# completion itself does not pause the game tree or start a write.
	_autosave_after_frame = Engine.get_process_frames()
	_show_page("FACEIT")


func _settle_room_result(result: Dictionary) -> bool:
	if not CareerProgress.apply_faceit_result(career, pending_lobby, result):
		var rejection := CareerProgress.faceit_rejection_reason(career,pending_lobby,result)
		SharedQueue.release_human(career)
		pending_lobby = {}
		# Keep the final score on screen even when settlement was rejected.
		# Never present rejected Elo as awarded or enable post-match actions.
		room_result = result.duplicate(false)
		room_result["_settlement_error"] = rejection if not rejection.is_empty() else "UNKNOWN"
		room_round = room_result.get("rounds",[]).size() if room_result.get("rounds",[]) is Array else 0
		room_open = true
		_npc_party_end("Серия остановлена: результат матча не засчитан.")
		match_status = "Матч завершён, но результат не засчитан."
		return false
	var won:=int(result["our_score"])>int(result["enemy_score"])
	PartySessions.record_match(career,pending_lobby.get("party_ids",[]),won)
	SharedQueue.release_human(career)
	if npc_party_host.is_empty():
		var departures:=PackedStringArray()
		for id in PartySessions.decide_own_rematch(career,party_ids,party_idle,won):
			departures.append(str(FaceitWorld.profile(career,str(id)).get("name",id)))
		if not departures.is_empty():
			social_notice=FaceitPortal.words(self,"Finished playing: ","Завершили игровую сессию: ")+"; ".join(departures)
	else:
		_npc_party_after_match(result)
	# Only a settled match renews patience for another session.
	PartySessions.sync_idle(career,party_ids,party_idle,true)
	DM.review_program(career,MatchAnalysis.analyze(result))
	_prune_guest_party()
	Calendar.record(career, "FACEIT", calendar_start_stamp, "%s  %d:%d" % [result["map"], result["our_score"], result["enemy_score"]])
	room_result = result
	# Let readers see the deciding round or the end of the chat transcript.
	if section_preferences.get("MATCH") not in ["CHAT","BOARD","EVENTS"]:
		section_preferences["MATCH"]="OVERVIEW"
	pending_lobby = {}
	room_round = result["rounds"].size()
	match_status = "Матч завершён: %d - %d  |  %s ELO" % [int(result["our_score"]), int(result["enemy_score"]), _signed(int(result["elo_delta"]))]
	return true


func _open_previous_room() -> void:
	if not FaceitAccounts.signed_in(career):
		faceit_tab = "ACCOUNTS"
		_show_page("FACEIT")
		return
	if match_busy or activity_busy:
		return
	room_details_open = false
	section_preferences["MATCH"]="OVERVIEW"
	if has_meta("npc_party_room_loss"): remove_meta("npc_party_room_loss")
	room_result = career.get("last_match", {})
	if room_result.get("lobby", {}).is_empty():
		return
	room_round = room_result.get("rounds", []).size()
	room_open = true
	_show_page("FACEIT")


func _close_room() -> void:
	if match_busy:
		return
	room_open = false
	_show_page("FACEIT")


func _toggle_match_details() -> void:
	if match_busy:
		return
	_select_page_section("BOARD" if room_details_open else "STATS")


func _add_prospect_badge(parent: Control, kind: String) -> void:
	if kind.is_empty():
		return
	var badge := _label(Attributes.prospect_label(kind,ui_language),11,Attributes.prospect_color(kind),true)
	badge.name = "TalentBadge"
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	badge.tooltip_text = Attributes.prospect_hint(kind,ui_language)
	badge.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(badge)

func _add_faceit_player(parent: Control, p: Dictionary) -> void:
	var card := _card(parent, "", "", 76)
	var margin := card.get_parent() as MarginContainer
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	card.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	card.add_child(row)
	var nickname := _profile_button(str(p["id"]), "%s%s" % [p["name"], _t(" · YOU") if p["id"] == "you" else ""], 36)
	ClubBadge.attach_current(self,nickname,str(p["id"]))
	nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(nickname)
	row.add_child(_label("%d ELO  ·  #%d" % [int(p["elo"]), int(p["rank"])], 12, FACEIT_ORANGE, true))
	if load("res://scripts/link_faceit_connections.gd").person_fields_visible(career,p):
		_add_prospect_badge(card,Attributes.prospect_kind(p))
	if FaceitWorld.public_rating_anomaly(p,p.get("stats",{})):
		var warning := _label("Необычные результаты · не доказательство", 11, Color("#f4bd63"), true)
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(warning)
	if bool(p.get("potential_smurf", false)):
		card.add_child(_label("Potential smurf", 11, Color("#f4bd63"), true))
	var s: Dictionary = p["stats"]
	var line := "%d matches  ·  Last %d:  %.0f%% WR  |  %.1f K  |  %.2f K/D  |  %.0f%% HS" % [int(p["matches"]), int(s["count"]), float(s["winrate"]), float(s["avg_kills"]), float(s["kd"]), float(s["hs"])]
	if int(s["count"]) == 0:
		line = "%d matches  ·  No recorded recent stats" % int(p["matches"])
	var line_label := _label(line, 11, MUTED, false)
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(line_label)
	if p.has("role"):
		card.add_child(_label(_t("%s  ·  %.1f ROLE SKILL  ·  CT %s") % [p["role"],float(p["role_skill"]),p["ct_position"]], 11, ACCENT if p["id"]=="you" else TEXT, false))
	if not match_busy:
		var detail: Dictionary = room_result.get("player_stats", {}).get(p["id"], {})
		if not detail.is_empty():
			card.add_child(_label(_t("THIS MATCH  ·  %d K / %d D  ·  %d HS") % [int(detail["kills"]), int(detail["deaths"]), int(detail["headshots"])], 10, TEXT, false))


func _refresh_match_chat() -> void:
	MatchRoomView.refresh_match_chat(self)

func _update_room_score(room_just_built: bool = false) -> void:
	MatchRoomView.update_room_score(self, room_just_built)


func _on_map_selected(index: int) -> void:
	if match_busy or activity_busy or index < 0 or index >= VisualAssets.MAPS.size():
		return
	selected_map = VisualAssets.MAPS[index]
	if is_instance_valid(map_picker_ref):
		map_picker_ref.select(index)
	var preferred:=page_container.find_child("FaceitPreferredMap",true,false) as Label
	if is_instance_valid(preferred): preferred.text=selected_map
	var artwork := fixed_page_bar.find_child("FaceitLobbyArtwork",true,false) as TextureRect
	if is_instance_valid(artwork): artwork.texture=VisualAssets.map_art(selected_map)
	QueueView.refresh_map_cards(self)


func _build_map_cards(parent: Control = null) -> void:
	QueueView.build_map_cards(self, parent)


func _profile_button(id: String, title: String, icon_size: int = 32, min_width: int = 120, requested_tab: String = "", show_club: bool=false, context: Dictionary={}) -> Button:
	var identity := id
	if id.is_empty() or (id != "you" and not id.begins_with("npc_")):
		var found := PlayerProfile.resolve_id(career,id,title)
		if not found.is_empty():
			identity = found
	icon_size = maxi(18, roundi(float(icon_size) * 0.85))
	var button := _button("", Callable(self, "_open_context_profile").bind(identity,requested_tab), false)
	# Nicknames are user data, not translation keys.
	button.text = title
	button.icon = VisualAssets.account_avatar(career,identity if not identity.is_empty() else title)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", icon_size)
	var width := min_width if min_width > 0 else maxi(76, icon_size + 15 + title.length() * 8)
	button.custom_minimum_size = Vector2(width, icon_size + 6)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text = _t("Open profile: ") + title
	button.set_meta("profile_id",identity)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var person := FaceitWorld.profile(career,identity) if not identity.is_empty() else {}
	button.disabled = person.is_empty()
	# Generic account buttons can be rendered by archived matches, friends,
	# ladders and popups. Never use an owner's private age in their tooltip.
	if active_page in ["SCENE","CLUBS","PRO_STATS","TOURNAMENTS","ROSTER","MARKET"] and not faceit_workspace:
		# Verify the current account only when the hint is actually requested.
		# Never eagerly scan the entire account inventory once per roster cell.
		button.mouse_entered.connect(_hltv_profile_hint.bind(button,identity,title))
		button.mouse_exited.connect(func(): button.tooltip_text=_t("Open profile: ")+title)
	elif LinkConnections.person_fields_visible(career,person,"you",context.get("verification")):
		var age_hint := AgeUI.hint(person,int(career.get("day",1)),ui_language)
		if not age_hint.is_empty(): button.tooltip_text += "\n"+age_hint
	ProfileHover.button(button,_profile_hover_color())
	if show_club: ClubBadge.attach_current(self,button,identity,false,ClubBadge.INLINE_SIZE,context)
	return button


func _hltv_profile_hint(button: Button,id: String,title: String) -> void:
	if not is_instance_valid(button): return
	button.tooltip_text=_t("Open profile: ")+title
	var person := FaceitWorld.profile(career,id)
	if LinkConnections.person_fields_visible(career,person):
		var age_hint := AgeUI.hint(person,int(career.get("day",1)),ui_language)
		if not age_hint.is_empty(): button.tooltip_text+="\n"+age_hint

func _add_page_header(kicker: String, title: String, description: String) -> void:
	if not faceit_workspace and CyberDesign.enabled(active_page):
		CyberDesign.header(self, page_container, kicker, title, description)
		return
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 3)
	page_container.add_child(header)
	header.add_child(_label(kicker, 11, ACCENT, true))
	var heading := _label(title, 31, TEXT, true)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(heading)
	var accent_rule := ColorRect.new()
	accent_rule.color = FaceitPortal.ORANGE if faceit_workspace else ACCENT
	accent_rule.custom_minimum_size = Vector2(42, 3)
	accent_rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	accent_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(accent_rule)
	var description_label := _label(description, 14, MUTED, false)
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(description_label)


func _add_stat_card(parent: Control, title: String, value: String, note: String) -> void:
	var card := _card(parent, title, "", 108)
	card.add_child(_label(value, 30, ACCENT if title == "CURRENT ELO" else TEXT, true))
	card.add_child(_label(note, 11, MUTED, false))


func _card(parent: Control, heading: String = "", subheading: String = "", min_height: float = 0.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0, InterfaceUI.compact_card_height(min_height))
	var card_skin: StyleBoxFlat = _make_style(FaceitPalette.FACEIT_PANEL,FaceitPalette.FACEIT_LINE,5) if faceit_workspace else (CyberDesign.workspace_card(active_page,CyberDesign.page_accent(active_page),not heading.is_empty()) if CyberDesign.enabled(active_page) else InterfaceUI.card_style())
	var card_accent: Color = FaceitPortal.ORANGE if faceit_workspace else (CyberDesign.page_accent(active_page) if CyberDesign.enabled(active_page) else ACCENT)
	panel.add_theme_stylebox_override("panel", InterfaceUI.SurfaceDetails.card(card_skin,card_skin.border_color,card_accent,not heading.is_empty()))
	parent.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	margin.add_child(column)
	if not heading.is_empty():
		var heading_label := _label(heading, 15 if faceit_workspace else 16, FaceitPortal.WHITE if faceit_workspace else (CyberDesign.WHITE if CyberDesign.enabled(active_page) else TEXT), true)
		heading_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(heading_label)
	if not subheading.is_empty():
		var subheading_label := _label(subheading, 11, MUTED, false)
		subheading_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(subheading_label)
	return column


func _badge(text_value: String, background: Color, foreground: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.add_theme_stylebox_override("panel", _make_style(background, background, 6))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 9)
	margin.add_theme_constant_override("margin_right", 9)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	badge.add_child(margin)
	margin.add_child(_label(text_value, 9, foreground, true))
	return badge


func _button(text_value: String, callback: Callable, accent: bool) -> Button:
	var button := Button.new()
	button.text = _t(text_value)
	if accent: button.add_theme_font_override("font",InterfaceUI.TextReadability.BOLD)
	button.custom_minimum_size = Vector2(0, 31)
	if not CyberDesign.is_hltv(active_page) or button.text.length()>32:
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", InterfaceUI.TextReadability.CONTROL_TEXT)
	button.tooltip_text = button.text
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_stylebox_override("disabled", _make_style(PANEL_ALT, LINE, 8))
	button.add_theme_color_override("font_color", BG if accent else TEXT)
	button.add_theme_color_override("font_hover_color", BG if accent else ACCENT)
	button.add_theme_color_override("font_pressed_color", BG if accent else ACCENT)
	button.add_theme_stylebox_override("normal", _make_style(ACCENT if accent else PANEL_ALT, ACCENT if accent else LINE, 8))
	button.add_theme_stylebox_override("hover", _make_style(Color(0.84, 1.0, 0.40, 1.0) if accent else Color(0.10, 0.13, 0.16, 1.0), ACCENT if accent else LINE, 8))
	button.add_theme_stylebox_override("pressed", _make_style(ACCENT if accent else PANEL, ACCENT if accent else LINE, 8))
	if faceit_workspace:
		FaceitPortal.decorate_button(self,button,accent)
	elif CyberDesign.enabled(active_page):
		CyberDesign.action(button,accent,CyberDesign.page_accent(active_page),active_page)
	else:
		InterfaceUI.SurfaceDetails.action(button,ACCENT)
	if callback.get_method() in [&"_open_profile",&"_open_context_profile",&"_preview_profile"]:
		ProfileHover.button(button,_profile_hover_color())
	button.pressed.connect(callback)
	return button


func _label(text_value: String, size: int, color: Color, strong: bool) -> Label:
	var label := Label.new()
	label.text = _t(text_value)
	label.add_theme_font_size_override("font_size", InterfaceUI.compact_font(size))
	var ink := color
	if faceit_workspace:
		if color == ACCENT:
			ink = FaceitPortal.ORANGE
		elif color == TEXT:
			ink = FaceitPortal.WHITE
		elif color == MUTED or color == FAINT:
			ink = FaceitPortal.MUTED
		else:
			ink = FaceitPalette.faceit_ink(color)
	elif CyberDesign.enabled(active_page):
		ink = CyberDesign.ink(color,active_page)
	label.add_theme_color_override("font_color", ink)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if label.text.length() > 32 else TextServer.AUTOWRAP_OFF
	if strong:
		label.add_theme_font_override("font", InterfaceUI.strong_font(InterfaceUI.make_theme().default_font))
	return label


func _make_style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
	if not faceit_workspace and CyberDesign.enabled(active_page):
		background = CyberDesign.surface_color(background,active_page)
		border = CyberDesign.surface_color(border,active_page)
	var style := StyleBoxFlat.new()
	style.bg_color = FaceitPalette.faceit_surface(background) if faceit_workspace else InterfaceUI.surface_tint(background)
	style.border_color = FaceitPalette.faceit_surface(border) if faceit_workspace else InterfaceUI.surface_tint(border)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style


func _progress(value: float, fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = clampf(value, 0.0, 100.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 9)
	bar.add_theme_stylebox_override("background", _make_style(FaceitPalette.FACEIT_RAISED,FaceitPalette.FACEIT_LINE,4) if faceit_workspace else (_make_style(CyberDesign.ALT, CyberDesign.LINE, 5) if CyberDesign.enabled(active_page) else _make_style(PANEL_ALT, PANEL_ALT, 5)))
	var ink := FaceitPortal.ORANGE if faceit_workspace and fill_color==ACCENT else (CyberDesign.ink(fill_color,active_page) if not faceit_workspace and active_page=="TRAINING" else (CyberDesign.ink(fill_color) if not faceit_workspace and CyberDesign.enabled(active_page) else fill_color))
	bar.add_theme_stylebox_override("fill", InterfaceUI.SurfaceDetails.progress_fill(_make_style(ink, ink, 5),ink))
	return bar


func _add_rule(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.color = FaceitPalette.FACEIT_LINE if faceit_workspace else LINE
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.custom_minimum_size = Vector2(0, 1)
	parent.add_child(rule)


func _tier_progress() -> float:
	var elo := int(career.get("elo", 650))
	var target: Dictionary = GameData.next_target(elo)
	var floor_value := int(target["floor"])
	var target_value := int(target["elo"])
	if target_value <= floor_value:
		return 100.0
	return clampf(float(elo - floor_value) / float(target_value - floor_value) * 100.0, 0.0, 100.0)


func _tier_unlocked(tier: String) -> bool:
	var elo := int(career.get("elo", 650))
	match tier:
		"T3":
			return elo >= 1400
		"T2":
			return elo >= 1750
		"T1":
			return elo >= 2100
	return false


func _signed(value: int) -> String:
	return ("+" if value >= 0 else "") + str(value)


func _skip_pro_live() -> void:
	if activity_busy and active_page=="PRO_LIVE":
		pro_live_skip_requested=true


func _open_pro_link_setup() -> void:
	faceit_workspace=false
	faceit_login_required=false
	social_notice="Для профессионального контракта нужно создать профиль LINK и привязать к нему хотя бы один аккаунт FACEIT. Публиковать связь не обязательно."
	_set_social_tab("LINK_PROFILE")


func _career_action(action: String, tag: String = "") -> void:
	if not await _await_player_boundary(): return
	if clock_step_active:
		if not await clock_idle.await_idle_clock_boundary(): return
	if match_busy or activity_busy:
		return
	if action in ["sign","official","renew","loan"] and not ProCareer.profile_link_ready(career):
		_open_pro_link_setup()
		return
	if action == "amateur_map":
		var amateur: Dictionary = ContractData.state(career)["amateur"]
		if not ProCareer.AmateurRoster.match_reason(career).is_empty() or int(career["day"]) < int(amateur["next_day"]):
			return
	if action in ["trial_match","official"]:
		var kind: String="TRIAL" if action=="trial_match" else "OFFICIAL"
		var ps := ContractData.state(career)
		var deal: Dictionary=ps["trial"] if action=="trial_match" else ps["contract"]
		if deal.is_empty() or (action=="trial_match" and bool(deal.get("offer",false))) or (action=="official" and int(ps["bench_since"])>0):
			return
		if not Calendar.begin(career,kind):
			return
		var start := Calendar.stamp(career)
		var session: Dictionary=ProCareer.prepare_live(career,action=="trial_match",-1,true)
		if session.is_empty():
			Calendar.cancel_match_start(career)
			ProCareer.note(career,"No available lineup at this time. Try again later.")
			_finish_activity()
			return
		_leave_party_for_activity()
		pro_live_session=session
		pro_live_stage="PRE-MATCH"
		pro_live_skip_requested=false
		activity_return_page="CAREER"
		activity_busy=true
		activity_name=kind
		activity_progress=0
		_show_page("PRO_LIVE")
		await get_tree().create_timer(0.65).timeout
		var simulator: Variant=session["simulator"]
		var format_version := MatchFormat.version_of(simulator.result)
		var half_rounds := MatchFormat.half(format_version)
		while not bool(simulator.finished):
			var completed_rounds: int=simulator.result.get("rounds",[]).size()
			if completed_rounds==half_rounds or MatchFormat.overtime_reset(completed_rounds,format_version):
				pro_live_stage="HALFTIME · SIDE SWITCH" if completed_rounds==half_rounds else "OVERTIME · SIDE SWITCH"
				ProLiveUI.refresh(self,page_container,pro_live_session,pro_live_stage)
				if not pro_live_skip_requested:
					await get_tree().create_timer(0.7).timeout
			pro_live_stage="LIVE · ROUND %d" % (completed_rounds+1)
			ProLiveUI.refresh(self,page_container,pro_live_session,pro_live_stage)
			if not pro_live_skip_requested:
				await get_tree().create_timer(0.24*maxf(0.1,match_pacing_scale)).timeout
			if not is_inside_tree():
				return
			simulator.play_round()
			var played_rounds: int=simulator.result.get("rounds",[]).size()
			pro_live_stage="LIVE · ROUND %d" % played_rounds
			ProLiveUI.refresh(self,page_container,pro_live_session,pro_live_stage)
			if not pro_live_skip_requested:
				await get_tree().create_timer(0.34*maxf(0.1,match_pacing_scale)).timeout
		if not is_inside_tree():
			return
		pro_live_stage="FINAL"
		ProLiveUI.refresh(self,page_container,pro_live_session,pro_live_stage)
		if not ProCareer.finish_live(career,pro_live_session,false):
			var rejected: Array = career.get("recovery_pro_results",[]) if career.get("recovery_pro_results",[]) is Array else []
			rejected.append({"day":int(career.get("day",1)),"tag":str(pro_live_session.get("tag","")),"trial":bool(pro_live_session.get("trial_match",false)),"result":simulator.result.duplicate(true),"reason":"PRO_SETTLEMENT_REJECTED"})
			career["recovery_pro_results"]=rejected
			activity_busy=false
			activity_name=""
			pro_live_session={}
			pro_live_stage=""
			Calendar.cancel_match_start(career)
			ProCareer.note(career,"Матч не засчитан. Результат оставлен в памяти для диагностики.")
			_show_page("CAREER")
			_finish_activity()
			return
		var duration:=int(ProCareer.state(career).get("last_manual_duration",60))
		var participants: Array=session.get("participant_ids",[])
		if duration>0:
			await _advance_clock(duration,true,participants,true)
		Calendar.record(career,kind,start,str(deal.get("tag","")))
		if not pro_live_skip_requested:
			await get_tree().create_timer(1.0).timeout
		pro_live_session={}
		pro_live_stage=""
		pro_live_skip_requested=false
		activity_busy=false
		activity_name=""
		activity_progress=0
		activity_return_page=""
		_show_page("CAREER")
		_finish_activity()
		return
	match action:
		"dynamic_goal":
			DynamicCareer.choose_goal(career, tag)
		"transfer_request":
			DynamicCareer.request_transfer(career)
		"transfer_withdraw":
			DynamicCareer.withdraw_request(career)
		"trial":
			ProCareer.start_trial(career, tag)
		"sign":
			ProCareer.sign(career, tag)
		"coach_support":
			ProCareer.coach_talk(career,true)
		"coach_conflict":
			ProCareer.coach_talk(career,false)
		"loan":
			ProCareer.loan(career,tag)
		"negotiate_salary":
			ProCareer.negotiate(career,tag,115,100)
		"negotiate_bonus":
			ProCareer.negotiate(career,tag,100,125)
		"amateur_create":
			if not ProCareer.create_amateur(career,tag):
				CareerModal.notice(self,"Команда не создана","Нужно от 10 матчей на основном аккаунте, название из 2–24 символов и четыре доступных друга.")
				return
		"amateur_map":
			if not Calendar.begin(career,"OFFICIAL"):
				return
			var start := Calendar.stamp(career)
			if ProCareer.amateur_match(career,-1,true):
				await _timed_activity("AMATEUR CUP",int(ContractData.state(career).get("last_manual_duration",60)))
				Calendar.record(career,"AMATEUR CUP",start)
			else:
				Calendar.cancel_match_start(career)
				ProCareer.note(career,"No available lineup at this time. Try again later.")
			_finish_activity()
			return
		"decline":
			ProCareer.decline(career)
		"renew":
			ProCareer.renew(career)
	var saved := SaveManager.stage_career(career)
	_show_page("CAREER")
	if not saved:
		page_container.add_child(_label("Не удалось сохранить прогресс. Он пока только в памяти.", 13, RED, true))


func _career_button(parent: Control, title: String, action: String, tag: String = "", accent: bool = false) -> void:
	var b := _button(title, Callable(self, "_career_action").bind(action, tag), accent)
	b.disabled = match_busy or activity_busy or (action in ["trial_match", "official"] and not Calendar.reason(career, "TRIAL" if action == "trial_match" else "OFFICIAL").is_empty())
	parent.add_child(b)


func _career_line(parent: Control, value: String, strong: bool = false) -> void:
	var l := _label(value, 13, TEXT if strong else MUTED, strong)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)


func _build_career() -> void:
	var desk:=ContractsWorkspace.new()
	desk.name="CareerContractsDesk"
	page_container.add_child(desk)
	desk.setup(self)

# Build the financial report only when its tab is opened.
func _career_progress(parent: Control) -> void:
	var s:=ContractData.state(career)
	var stages := ["UNKNOWN PLAYER","FACEIT PROSPECT","SEMI-PRO","T3 PROFESSIONAL","T2 PROFESSIONAL","T1 STAR","SCENE LEGEND"]
	var summary := _card(parent, "CAREER STATUS", stages[ProCareer.stage(career)], 0)
	summary.add_child(_button("CLUB MARKET & FINANCES",Callable(self,"_show_page").bind("MARKET"),false))
	var authority := Respect.breakdown(career)
	_career_line(summary,("УВАЖЕНИЕ %.0f / 100 · %s") % [authority["score"],Respect.tier(float(authority["score"]),ui_language)],true)
	_career_line(summary,_t("REPUTATION %.0f / 100  ·  PROFESSIONALISM %.0f / 100  ·  WIN BONUSES $%d") % [float(s["reputation"]),float(s["professionalism"]),int(s["win_bonuses"])],true)
	var career_metrics := GridContainer.new()
	career_metrics.name="CareerFinancialReadouts"
	career_metrics.columns=4 if CyberDesign.width(self)>=740.0 else 2
	career_metrics.add_theme_constant_override("h_separation",6)
	career_metrics.add_theme_constant_override("v_separation",5)
	summary.add_child(career_metrics)
	for item in [[ "Баланс","$%d"%int(s["balance"]),CyberDesign.GREEN],["Заработано","$%d"%int(s["earned"]),CyberDesign.GOLD],["Про-карты",str(int(s["matches"])),CyberDesign.CYAN],["Победы",str(int(s["wins"])),CyberDesign.WHITE]]:
		CyberDesign.metric(self,career_metrics,str(item[0]),str(item[1]),item[2])
	var mean := 0.0 if int(s["matches"]) == 0 else float(s["rating_sum"]) / float(s["matches"])
	_career_line(summary, _t("AVERAGE RATING  %.2f   ·   T3 %d / T2 %d / T1 %d appearances") % [mean, int(s["appearances"]["T3"]), int(s["appearances"]["T2"]), int(s["appearances"]["T1"])])
	_career_line(summary,_t("BEST OFFICIAL RATING %.2f · T1 TITLES %d · TRANSFER FEES $%d") % [float(s["best_rating"]),int(s["t1_titles"]),int(s["transfer_fees"])])

func _open_role_choice(required: bool = false) -> void:
	if is_instance_valid(role_choice_window) or match_busy or activity_busy or planner_running:
		return
	clock_running = false
	clock_accumulator = 0.0
	var ru := ui_language=="ru"
	var dialog := Window.new()
	role_choice_window = dialog
	dialog.name = "PlayerRoleChoice"
	dialog.title = ("Выбери игровую роль" if ru else "Choose your playing role") if required else ("Сменить игровую роль" if ru else "Change playing role")
	dialog.transient = true
	dialog.exclusive = true
	dialog.unresizable = true
	dialog.visible = false
	add_child(dialog)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,20)
	dialog.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	margin.add_child(column)
	column.add_child(_label("Твоя основная роль" if ru else "Your preferred role",23,TEXT,true))
	column.add_child(_label("Выбери роль для карьеры. Все накопленные навыки, матчи и ELO сохраняются." if ru else "Choose your career role. All mastery, matches and Elo are preserved.",14,MUTED,false))
	var picker := RoleChoice.picker(str(career.get("preferred_role","ENTRY")),ru)
	picker.name = "PlayerRolePicker"
	column.add_child(picker)
	var description := _label(RoleChoice.description(RoleChoice.selected(picker),ru),15,TEXT,false)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.y = 58
	column.add_child(description)
	picker.item_selected.connect(func(_index: int):
		description.text = RoleChoice.description(RoleChoice.selected(picker),ru))
	var notice := _label("Роль можно менять в профиле между матчами." if ru else "Change your role in the profile between matches.",13,MUTED,false)
	column.add_child(notice)
	var confirm := _button("ПОДТВЕРДИТЬ РОЛЬ" if ru else "CONFIRM ROLE",func():
		var previous := str(career.get("preferred_role","ENTRY"))
		var confirmed: bool = not RoleChoice.needs_choice(career)
		if not RoleChoice.choose(career,RoleChoice.selected(picker)): return
		Roles.player_data(career)
		if not SaveManager.stage_career(career):
			career["preferred_role"] = previous
			career["role_choice_confirmed"] = confirmed
			notice.text = "Не удалось сохранить. Повтори попытку." if ru else "Save failed. Try again."
			return
		role_choice_window = null
		dialog.queue_free()
		_show_page(active_page),true)
	confirm.name = "PlayerRoleConfirm"
	column.add_child(confirm)
	dialog.close_requested.connect(func():
		if not required:
			role_choice_window = null
			dialog.queue_free())
	if not required:
		var cancel := _button("ОТМЕНА" if ru else "CANCEL",func():
			role_choice_window = null
			dialog.queue_free(),false)
		column.add_child(cancel)
	dialog.popup_centered(Vector2i(530,365 if required else 410))

func _set_preferred_role(role: String) -> void:
	if match_busy or activity_busy or planner_running or not RoleChoice.choose(career,role):
		return
	var started:=Time.get_ticks_usec()
	var profile:=Roles.player_data(career)
	var saved: bool = SaveManager.stage_career(career)
	if saved and active_page=="TRAINING" and section_key=="TRAINING" and not clock_step_active and not clock_refresh_due and _training_page_current():
		var roles:=page_sections.get("ROLES") as Control
		if is_instance_valid(roles) and roles.is_visible_in_tree() and AimDevelopmentUI.refresh_role_choice(self,roles,profile):
			set_meta("training_clock_revision",_training_clock_revision())
			_note_ui_stall("training_role_choice",started)
			return
	_show_page(active_page)
	if not saved:
		page_container.add_child(_label("Не удалось сохранить выбранную роль. Изменение пока только в памяти.", 12, RED, true))


func _train_role(role: String) -> void:
	if not await _await_player_boundary(): return
	if clock_step_active:
		if not await clock_idle.await_idle_clock_boundary(): return
	if aim_cups.booking_prompt(Calendar.TRAIN_MINUTES,Callable(self,"_train_role").bind(role)): return
	if match_busy or activity_busy or not role in Roles.ROLES or float(Attributes.progress_state(Attributes.ensure(career))["used"]) >= Attributes.DAILY_PRACTICE_LIMIT - 0.00001 or not Calendar.begin(career, "TRAINING"):
		return
	var start := Calendar.stamp(career)
	await _timed_activity("TRAINING", Calendar.TRAIN_MINUTES)
	var personal: Dictionary = Roles.player_data(career)
	Roles.train(personal,role,0.9 * Attributes.practice_quality(career) * DynamicCareer.training_factor(career))
	Attributes.train_role(career, role, DynamicCareer.training_factor(career))
	Form.update(career,"TRAIN",int(career["day"]))
	ProCareer.tick(career, 6)
	DynamicCareer.activity(career, "TRAINING")
	Calendar.record(career, "TRAINING", start, role)
	_finish_activity()


func _t(value: String) -> String:
	return InterfaceUI.translate(value, ui_language)


func _mail_refresh() -> void:
	if active_page!="INBOX": return
	_show_page("INBOX")
	page_scroll.set_deferred("scroll_vertical",0)

func _mail_save() -> void:
	if not SaveManager.stage_career(career):
		mail_notice = "Не удалось поставить сохранение в очередь."

func _mail_open(id: int) -> void:
	if id!=0 and (match_busy or activity_busy or planner_running): return
	mail_selected=id
	mail_notice=""
	var m := PlayerMail.find(career,id)
	if PlayerMail.mark_read(career,m):
		_mail_save()
	_mail_refresh()

func _mail_filter(value: String) -> void:
	mail_filter=value
	mail_page=0
	mail_selected=0
	mail_notice=""
	_mail_refresh()

func _mail_page(delta: int) -> void:
	mail_page=maxi(0,mail_page+delta)
	mail_selected=0
	_mail_refresh()

func _mail_read_all() -> void:
	if match_busy or activity_busy or planner_running: return
	PlayerMail.read_all(career)
	_mail_save()
	_mail_refresh()

# An invitation can go stale during the same clock step as the click.
# Resolve the exact letter on committed time before granting guest passes.
func _mail_mix_action(action: String,id: int,key: String,expires: int) -> void:
	if active_page!="INBOX" or mail_selected!=id or key.is_empty(): return
	var account:=FaceitAccounts.active_id(career)
	var running:=clock_running
	var frame:=clock_input_frame
	var guest_party:=npc_party_host
	var was_guest:=not guest_party.is_empty()
	if not await _await_player_boundary(): return
	# A forced guest departure may have paused the clock during this wait.
	# A surviving group keeps its host object when another NPC takes over.
	var lost_guest:=was_guest and (npc_party_host.is_empty() or not is_same(npc_party_host,guest_party))
	if running and frame==clock_input_frame and not lost_guest: clock_running=true
	if active_page!="INBOX" or mail_selected!=id or FaceitAccounts.active_id(career)!=account: return
	var m:=PlayerMail.find(career,id)
	if m.get("kind")!="MIX" or m.get("tag")!=key or int(m.get("expires",0))!=expires: return
	var active:=PlayerMail.opportunity(career,m)
	mail_notice=""
	if active.is_empty() or active.get("key")!=key or int(active.get("expires",0))!=expires:
		mail_notice="Срок ответа истёк." if int(career["day"])>=expires else "Приглашение больше не действует."
		_mail_refresh()
		return
	if action=="check":
		_mail_refresh()
		return
	if action=="accept":
		var gate:=MailUI.mix_gate(self)
		if not gate.is_empty():
			# The letter renders the live reason; never pin a stale failure above it.
			_mail_refresh()
			return
		var saved: Dictionary=m.get("terms",{})
		if saved.get("members")!=active.get("members") or saved.get("member_uids")!=active.get("member_uids"):
			mail_notice="Состав изменился. Проверь актуальное приглашение."
			_mail_refresh()
			return
		var members:=CareerNetwork.accept_mix(career,active)
		if members.is_empty():
			_mail_refresh()
			return
		CaptainLFG.stop(self)
		party_ids=members
		PartySessions.sync_idle(career,party_ids,party_idle)
	elif action!="decline" or not CareerNetwork.decline_mix(career,active):
		_mail_refresh()
		return
	m["status"]="ACCEPTED" if action=="accept" else "DECLINED"
	PlayerMail.mark_read(career,m)
	PlayerMail.sync(career)
	if not SaveManager.stage_career(career):
		mail_notice="Ошибка сохранения. Пати собрана только в памяти. Открой FACEIT → Играть." if action=="accept" else "Ошибка сохранения. Решение только в памяти."
	elif action=="accept":
		# Player-led, not an NPC-hosted ready check. Never initiate matchmaking.
		faceit_login_required=not _faceit_can_resume()
		section_preferences["FACEIT_HOME"]="QUEUE"
		_set_faceit_tab("PLAY")
		return
	else:
		mail_notice="Приглашение отклонено."
	_mail_refresh()

func _mail_action(action: String,id: int) -> void:
	if match_busy or activity_busy or planner_running: return
	var m := PlayerMail.find(career,id)
	if m.is_empty(): return
	if m.get("kind")=="MIX" and action in ["check","accept","decline"]:
		await _mail_mix_action(action,id,str(m.get("tag","")),int(m.get("expires",0)))
		return
	var active := PlayerMail.opportunity(career,m)
	if action=="accept" and not active.is_empty() and str(m.get("kind",""))=="OFFER" and not ProCareer.profile_link_ready(career):
		_open_pro_link_setup()
		return
	mail_notice=""
	if action=="archive":
		if not active.is_empty() or PlayerMail.requires_open(m): return
		m["archived"]=not bool(m.get("archived",false))
		# Archiving does not imply opening a letter or acknowledging a reward.
		mail_selected=0
		_mail_save()
	else:
		var ok := false
		if not active.is_empty() and action in ["accept","decline"]:
			match str(m["kind"]):
				"INTRO":
					if FaceitAccounts.active_id(career)=="main" and FaceitAccounts.signed_in(career):
						ok=FaceitRules.respond_friend(career,str(m["tag"]),action=="accept")
				"TRIAL","OFFER":
					if action=="accept":
						ok=ProCareer.start_trial(career,str(m["tag"])) if m["kind"]=="TRIAL" else ProCareer.sign(career,str(m["tag"]))
					else:
						ok=ProCareer.decline_one(career,str(m["kind"]),str(m["tag"]),int(m["expires"]))
		if ok:
			m["status"]="ACCEPTED" if action=="accept" else "DECLINED"
			PlayerMail.mark_read(career,m)
			mail_notice="Решение принято."
			PlayerMail.sync(career)
			if not SaveManager.stage_career(career):
				mail_notice="Ошибка сохранения — решение только в памяти."
		else:
			mail_notice="Предложение недоступно или условия не выполнены."
	_mail_refresh()

func _mail_clock_revision() -> int:
	# Bounded mailbox only: avoid rebuilding every 15 game minutes while
	# the player is reading. Day changes still refresh deadlines.
	var reader: Array=[]
	if mail_selected!=0:
		var letter:=PlayerMail.find(career,mail_selected)
		if not letter.is_empty():
			reader=[mail_selected,room_open,role_selecting,dm_waiting,MailUI.Links.destination(self,letter)]
			# Availability of a mix, a friend request or a trial can change
			# without changing its letter. Preserve periodic action checks.
			if not PlayerMail.opportunity(career,letter).is_empty() or letter.get("subject","")=="EXPIRY_REMINDER":
				reader.append(_live_page_stamp())
	return hash([int(career.get("day",1)),PlayerMail.state(career)["messages"],match_busy,activity_busy,planner_running,party_ids,FaceitAccounts.active_id(career),FaceitAccounts.signed_in(career),reader])

func _build_inbox() -> void:
	# Mail provides its own title, scoped theme and scrolling reading pane.
	shell_topbar.hide()
	shell_background.color=MailUI.BG
	page_container.theme=MailUI.platform_theme()
	page_scroll.theme=page_container.theme
	page_scroll.add_theme_stylebox_override("panel",MailUI.paint(MailUI.BG))
	page_container.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var margin := page_container.get_parent() as MarginContainer
	if is_instance_valid(margin): margin.size_flags_vertical=Control.SIZE_EXPAND_FILL
	MailUI.build(self,page_container)
	set_meta("mail_clock_revision",_mail_clock_revision())


func _build_menu() -> void:
	_add_page_header("БРАУЗЕР / НАСТРОЙКИ","Настройки","Настройки интерфейса хранятся отдельно от карьеры.")
	var menu := HFlowContainer.new()
	page_container.add_child(menu)
	menu.add_child(_button("Новая вкладка",Callable(self,"_show_page").bind("OVERVIEW"),true))
	var views := InterfaceUI.workspace_tabs(self,page_container,"CareerSettings",["Интерфейс","Музыка"])
	var settings := _card(views[0],"ИНТЕРФЕЙС","",0)
	settings.add_theme_constant_override("separation",16)
	settings.add_child(_label("Масштаб интерфейса · " + InterfaceUI.SCALE_LABELS[0],16,TEXT,true))
	var animations := CheckButton.new()
	animations.text = _t("PAGE ANIMATIONS")
	animations.button_pressed = animate_pages
	animations.toggled.connect(func(enabled: bool): _set_ui_preferences(ui_language, ui_scale, enabled))
	settings.add_child(animations)
	var autosave := HFlowContainer.new()
	autosave.add_theme_constant_override("h_separation",12)
	autosave.add_theme_constant_override("v_separation",5)
	settings.add_child(autosave)
	var autosave_caption := _label(AutosavePreferencesUI.TITLE,16,TEXT,true)
	autosave_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	autosave.add_child(autosave_caption)
	autosave.add_child(AutosavePreferencesUI.career_option(
		Callable(self,"get_autosave_interval_minutes"),Callable(self,"set_autosave_interval_minutes")))
	var autosave_hint := _label(AutosavePreferencesUI.HINT,13,MUTED,false)
	autosave_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings.add_child(autosave_hint)
	_add_ordinary_clock_option(settings)
	var music_panel := _card(views[1],"","",0)
	var music_ui := MusicUI.new()
	music_ui.language = ui_language
	music_panel.add_child(music_ui)
	var shortcuts := _card(views[0],"БЫСТРЫЙ ДОСТУП","",0)
	for shortcut in [["F3","Показать или скрыть показатели производительности"],["F8","Открыть или закрыть радио"]]:
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",14)
		shortcuts.add_child(row)
		var key:=_label(shortcut[0],14,ACCENT,true)
		key.custom_minimum_size=Vector2(58,36)
		key.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		key.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		key.add_theme_stylebox_override("normal",InterfaceUI.surface(PANEL_ALT,LINE,4))
		row.add_child(key)
		var hint:=_label(shortcut[1],15,TEXT,false)
		hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(hint)
	var exit_panel := _card(views[0],"ЗАВЕРШЕНИЕ СЕССИИ","",0)
	exit_panel.name="CareerSessionActions"
	var description := _label("Карьера сохранится перед выходом. Можно вернуться к выбору слота или закрыть игру.",16,MUTED,false)
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	exit_panel.add_child(description)
	var session_actions := HFlowContainer.new()
	session_actions.add_theme_constant_override("h_separation",10)
	session_actions.add_theme_constant_override("v_separation",8)
	exit_panel.add_child(session_actions)
	var return_button := _button("В главное меню",Callable(self,"_confirm_return_to_menu"),true)
	return_button.name="SettingsReturnToMenu"
	return_button.custom_minimum_size=Vector2(230,44)
	return_button.disabled=match_busy or activity_busy or planner_running or clock_step_active or closing_career or close_requested or _close_save_failed
	return_button.tooltip_text="Сначала заверши активность" if return_button.disabled else "Сохранить карьеру и вернуться к выбору слота"
	session_actions.add_child(return_button)
	var quit_button := _button("Закрыть игру",Callable(self,"_confirm_quit_game"),false)
	quit_button.name="SettingsQuitGame"
	quit_button.custom_minimum_size=Vector2(190,44)
	quit_button.disabled=closing_career or close_requested or _close_save_failed
	quit_button.tooltip_text="Безопасное завершение сессии с сохранением"
	session_actions.add_child(quit_button)


func _add_ordinary_clock_option(content: Container) -> void:
	var option := CheckButton.new()
	option.name = "CareerOrdinaryFastPaint"
	option.text = "Эксперимент: быстрые часы MAX"
	option.accessibility_name = option.text
	option.focus_mode = Control.FOCUS_ALL
	option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	option.custom_minimum_size.y = 42
	var explanation := "На обычной скорости MAX показывает подтверждённые минуты сразу, иногда по несколько за раз. Расчёт игры не ускоряется."
	option.tooltip_text = explanation
	option.accessibility_description = explanation
	option.set_pressed_no_signal(_ordinary_eager_paint_opt_in)
	content.add_child(option)
	var hint := _label(explanation,13,MUTED,false)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)
	option.toggled.connect(func(enabled: bool) -> void:
		if enabled==_ordinary_eager_paint_opt_in: return
		if closing_career or close_requested or OrdinaryClockPrefs.store(enabled)!=OK:
			option.set_pressed_no_signal(_ordinary_eager_paint_opt_in)
			hint.text="Не удалось сохранить настройку. "+explanation
			return
		_ordinary_eager_paint_opt_in=enabled
		hint.text=explanation
	)


func _set_ui_preferences(_language: String, _scale: float, animations: bool, persist: bool = true) -> void:
	# Loading can yield for world generation. Never rebuild a career shell
	# against partially restored data, or compete with startup's own shell.
	if not startup_complete:
		if persist and InterfaceUI.save_preferences("ru",InterfaceUI.SCALE_DEFAULT,animations,preferences_path)!=OK:
			push_warning("Interface preferences could not be saved.")
		return
	var old_page := active_page
	var old_workspace := faceit_workspace
	ui_language = "ru"
	ui_scale = InterfaceUI.SCALE_DEFAULT
	animate_pages = animations
	if persist and InterfaceUI.save_preferences(ui_language, ui_scale, animate_pages, preferences_path) != OK:
		push_warning("Interface preferences could not be saved.")
	get_window().content_scale_factor = ui_scale
	# Keep match/dialog state; only replace the two shell controls.
	for child in get_children():
		if child.name == "CareerWorkspace" or child is HBoxContainer or child is ColorRect:
			remove_child(child)
			child.queue_free()
	nav_buttons.clear()
	faceit_workspace = false
	# Build the shared chrome in career style even while FACEIT/AIM is open.
	active_page = "OVERVIEW"
	_build_shell()
	faceit_workspace = old_workspace
	_show_page(old_page)


func _set_queue_hour(hour: int) -> void:
	if match_busy:
		return
	FaceitRules.social(career)["queue_hour"] = clampi(hour, 0, 23)
	_save_faceit_social()

func _set_npc_restriction(id: String, kind: String, enabled: bool) -> void:
	if (match_busy and kind == "blocked") or FaceitWorld.profile(career, id).is_empty():
		return
	FaceitRules.set_restriction(career, id, kind, enabled)
	if kind == "blocked" and enabled:
		for member in party_ids.duplicate():
			if str(member) == id or FaceitAccounts.owner_id(str(member)) == id:
				party_ids.erase(member)
	_save_faceit_social()

func _join_community(name: String) -> void:
	if not match_busy and not activity_busy and FaceitRules.join_community(career, name):
		_save_faceit_social()

func _enter_qualification() -> void:
	if not match_busy and not activity_busy and FaceitRules.start_qualification(career):
		_save_faceit_social()

func _save_faceit_social(declined_id: String = "") -> void:
	PartySessions.sync_idle(career,party_ids,party_idle)
	# Blocking or removing a friend can alter the roster while time is paused.
	# Reconcile before rendering/saving instead of letting the next tick
	# dissolve the entire group or display a stale captain.
	if not npc_party_host.is_empty() and party_ids!=npc_party_host.get("members",[]) and not match_busy:
		_prune_guest_party()
		declined_id=""
	var saved: bool = SaveManager.stage_career(career)
	if saved and not declined_id.is_empty() and FaceitUI.refresh_declined_request(self,declined_id):
		if is_instance_valid(browser_shell): browser_shell.refresh_status()
	elif not AimUI.refresh_cups(self): _show_page(active_page)
	if not saved:
		page_container.add_child(_label("Не удалось сохранить изменения общения. Пока они только в памяти.", 12, RED, true))

func _calendar_reason(kind: String) -> String:
	return Calendar.reason(career, kind)


func _simulate_remaining() -> void:
	if incident_waiting: return
	if match_busy and room_open and is_instance_valid(room_pause_button):
		room_quick_sim = true
		room_paused = false
		_show_page("FACEIT")


func _select_cs_update(tab: String,serial: int) -> void:
	if active_page!="CS_UPDATES" or match_busy or activity_busy or not tab in ["NOTES","META"]: return
	cs_update_tab=tab
	cs_update_serial=maxi(-1,serial)
	_show_page("CS_UPDATES")

func _refresh_cs_updates() -> void:
	if active_page=="CS_UPDATES" and not match_busy and not activity_busy:
		_show_page("CS_UPDATES")

func _refresh_strain_meters() -> void:
	if not is_instance_valid(calendar_strain_meter) and not is_instance_valid(faceit_strain_meter):
		return
	var condition := Form.ensure(career)
	if is_instance_valid(calendar_strain_meter):
		RecoveryMeter.refresh(self,calendar_strain_meter,condition)
	if is_instance_valid(faceit_strain_meter):
		RecoveryMeter.refresh(self,faceit_strain_meter,condition)

func _refresh_clock(refresh_faceit_population: bool=true) -> void:
	clock_display.refresh_clock(refresh_faceit_population)


func _refresh_sleep_progress_ui() -> void:
	clock_display.refresh_sleep_progress_ui()


# Release the live roster before any independent activity advances the world.
# A player leaving an NPC-led trio uses the existing NPC continuation decision.
func _release_party(message: String) -> void:
	CaptainLFG.stop(self)
	if has_meta("party_waiting"): remove_meta("party_waiting")
	if has_meta("npc_party_cancel_departure"): remove_meta("npc_party_cancel_departure")
	if party_ids.is_empty() and npc_party_host.is_empty():
		PartySessions.sync_idle(career,party_ids,party_idle)
		return
	if not npc_party_host.is_empty():
		_npc_party_depart(message)
	else:
		var members:=party_ids.duplicate()
		for id in party_idle.keys():
			if not id in members: members.append(id)
		PartySessions.clear_departed(career,members)
		party_ids.clear()
		party_idle.clear()
		social_notice=message

func _leave_party_for_sleep() -> void:
	_release_party(FaceitPortal.words(self,"You left the party to sleep. Teammates are free to continue playing.","Ты вышел из пати на время сна. Напарники могут продолжить играть."))

func _leave_party_for_activity() -> void:
	_release_party(FaceitPortal.words(self,"You left the party for another activity.","Ты вышел из пати для другого занятия. Напарники свободны."))

func _leave_own_party() -> void:
	if party_ids.is_empty() or not npc_party_host.is_empty(): return
	var was_running:=clock_running
	if not await _await_player_boundary(): return
	_release_party(FaceitPortal.words(self,"You left the party.","Ты покинул пати."))
	clock_running=was_running
	_save_faceit_social()


# Only after automatic loss of the player's NPC-led group. The calendar
# transaction (including LIVE) settles normally; stop scheduling the next
# step, not the current match, an explicit activity or the save pipeline.
func _pause_after_guest_loss() -> void:
	clock_running=false
	clock_accumulator=0.0
	if close_restore_valid:
		# Cancelling a concurrent OS close must not undo the later pause.
		close_restore_clock_running=false
		close_restore_clock_accumulator=0.0
	if room_open and not match_busy:
		set_meta("npc_party_room_loss",{"queue":queue_generation,"notice":social_notice})

func _prune_guest_party() -> void:
	if match_busy: return
	var was_guest := not npc_party_host.is_empty()
	PartySessions.sync_idle(career,party_ids,party_idle)
	var previous := party_ids.duplicate()
	var old_breaks: Dictionary = FaceitRules.social(career).get("party_sessions",{}).get("breaks",{}).duplicate() if FaceitAccounts.signed_in(career) else {}
	PartySessions.tick(career,party_ids)
	var departures := PackedStringArray()
	for raw in previous:
		if not raw in party_ids:
			var person := FaceitWorld.profile(career,str(raw))
			var status := FaceitRules.presence(career,str(raw))
			var reason := FaceitRules.party_departure_label(career,str(raw),status,ui_language=="ru") if status not in ["ONLINE","PARTY","ON BREAK",SharedQueue.STATUS] else FaceitPortal.words(self,"Agreed session ended","Договорённая серия закончилась")
			departures.append(str(person.get("name",raw))+" · "+reason)
	for member in party_ids.duplicate():
		var id := str(member)
		var status := FaceitRules.presence(career,id)
		var reason := FaceitRules.party_reason(career,id)
		var pause := FaceitRules.party_break(career,id,status)
		var departure := ""
		if PartySessions.member_replaced(career,party_idle,id):
			departure=FaceitPortal.words(self,"Account no longer available","Аккаунт больше недоступен")
		elif status not in ["ONLINE","PARTY",SharedQueue.STATUS] and pause.is_empty():
			departure=FaceitRules.party_departure_label(career,id,status,ui_language=="ru")
		elif not reason.is_empty():
			departure=_t(reason)
		elif npc_party_host.is_empty() and PartySessions.idle_expired(party_idle,id,_npc_party_now()):
			departure=FaceitPortal.words(self,"Finished waiting","Не дождался начала игры")
		if departure.is_empty(): continue
		party_ids.erase(id)
		var person := FaceitWorld.profile(career,id)
		departures.append("%s · %s" % [str(person.get("name",id)),departure])
	PartySessions.sync_idle(career,party_ids,party_idle)

	if not npc_party_host.is_empty() and party_ids!=npc_party_host.get("members",[]):
		# An actual departure may leave a playable duo. Never adopt an
		# unsolicited addition or silently give captaincy to the player.
		var original: Array=npc_party_host.get("members",[])
		if party_ids.is_empty() or party_ids.any(func(id): return not id in original):
			_npc_party_end("Группа NPC распалась: участник ушёл по своим делам.")
		else:
			npc_party_host["members"]=party_ids.duplicate()
			if not npc_party_host["leader"] in party_ids:
				npc_party_host["leader"]=str(party_ids[0])
				npc_party_host["ready_account"]=""
				npc_party_host["pressure"]={}
				npc_party_host["captain_pressure"]={}
			NpcPartySession.schedule(npc_party_host, maxi(_npc_party_now()+3,int(npc_party_host["ready_at"])))
			npc_party_host["target"]=party_ids.size()+1
			npc_party_host.erase("recruit_until")
			_npc_party_event(str(npc_party_host["leader"]),"Состав изменился. Продолжим оставшейся группой.")
	# Captains keep their own patience even when the player browses another
	# site or is in a short rest. A known NPC break may extend it, once
	# within a bounded session horizon, never indefinitely.
	if not npc_party_host.is_empty():
		var known_return:=0
		for raw in party_ids:
			var pause:=FaceitRules.party_break(career,str(raw),FaceitRules.presence(career,str(raw)))
			if not pause.is_empty(): known_return=maxi(known_return,int(pause["until"]))
		var ready:=int(npc_party_host.get("ready_at",_npc_party_now()))
		var deadline:=int(npc_party_host.get("wait_until",ready+60))
		if known_return>_npc_party_now() and _npc_party_now()<deadline:
			deadline=maxi(deadline,mini(ready+120,known_return+NpcPartyDecisions.waiting_budget(str(npc_party_host["leader"]))))
			npc_party_host["wait_until"]=deadline
		if _npc_party_now()>=deadline:
			_npc_party_event(str(npc_party_host["leader"]),"Слишком долго ждём готовности. Давай в другой раз.")
			_npc_party_depart("Капитан завершил ожидание.")
	if not departures.is_empty():
		social_notice=FaceitPortal.words(self,"Left the party: ","Покинули пати: ")+"; ".join(departures)
	# _npc_party_end also clears party_waiting, so finish_wait alone cannot
	# catch a dissolved group. A surviving duo with a new captain is intact.
	var lost_guest := was_guest and npc_party_host.is_empty()
	if lost_guest: _pause_after_guest_loss()
	var new_breaks: Dictionary = FaceitRules.social(career).get("party_sessions",{}).get("breaks",{}) if FaceitAccounts.signed_in(career) else {}
	if lost_guest or previous!=party_ids or old_breaks!=new_breaks:
		if active_page=="FACEIT" or (active_page=="SOCIAL" and social_tab=="PARTNERS"):
			PartySessions.refresh_wait_ui(self)
	PartySessions.finish_wait(self)


func _advance_clock(minutes: int, occupied: bool = false, extra_excluded: Array = [], smooth: bool = false, refresh_clock: bool = true, settled_progress: Callable = Callable(), stop_requested: Callable = Callable(), idle_max: bool = false) -> void:
	await clock_advance.advance_clock(minutes, occupied, extra_excluded, smooth, refresh_clock, settled_progress, stop_requested, idle_max)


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


func _on_save_finished(path: String, _success: bool) -> void:
	if path == SaveManager.save_path and startup_complete and not closing_career:
		_refresh_time_controls()


func _note_ui_stall(stage: String, started: int) -> void:
	var elapsed:=Time.get_ticks_usec()-started
	if elapsed<35000: return
	var now:=Time.get_ticks_msec()
	if now-int(_ui_stall_last_log.get(stage,-5000))<5000: return
	_ui_stall_last_log[stage]=now
	var paused := not clock_running
	if clock_controls.dm_clock_active() and not dm_waiting:
		var state: Variant = career.get("cybershoke")
		var visit: Variant = state.get("session") if state is Dictionary else null
		# A confirmed visit owns its pause separately from the world clock.
		# open_live creates the cursor; finish removes it before archiving.
		if visit is Dictionary and visit.get("live_ticks") is int:
			paused = dm_paused
	print("[FTL frame] %s %.1f ms | page=%s | paused=%s"%[stage,float(elapsed)/1000.0,active_page,str(paused)])

func _sample_runtime_memory() -> bool:
	if not is_instance_valid(memory_watch) or career.is_empty(): return false
	if not memory_watch.wants_sample(int(career.get("day",1))): return false
	var started:=Time.get_ticks_usec()
	var bytes:=0
	var entries:=0
	for metric in [VisualAssets.cache_metrics(),VisualKit.cache_metrics(),MemoryNativeIcons.cache_metrics(),MemoryBrowserArt.cache_metrics(),MemoryPortraits.cache_metrics(),MemoryDMArt.cache_metrics()]:
		bytes+=int(metric.get("estimated_bytes",0))
		entries+=int(metric.get("entries",0))
	memory_watch.observe(career,SaveManager.active_slot,active_page,bytes,entries,Chronicle.cache_metrics())
	_note_ui_stall("memory_probe",started)
	return true

func get_autosave_interval_minutes() -> int:
	return autosave_interval_minutes

func set_autosave_interval_minutes(minutes: int) -> void:
	if not GameSettings.valid_autosave_interval(minutes) or minutes==autosave_interval_minutes or closing_career or close_requested: return
	if GameSettings.save_autosave_interval_minutes(minutes,settings_path)!=OK:
		push_warning("Не удалось сохранить интервал автосохранения.")
		return
	autosave_interval_minutes=minutes
	# A preference change starts one fresh wall-clock window, never a save
	# or backlog replay. Already owned writes/explicit exits keep their path.
	if startup_complete and next_autosave_ms>0:
		next_autosave_ms=GameSettings.autosave_next_after(Time.get_ticks_msec(),autosave_interval_minutes)

# Only this path admits gameplay checkpoints. Its callers are settled
# boundaries: the idle main loop and completed planner/DM steps.
func _periodic_checkpoint(before_capture: Callable = Callable()) -> bool:
	if not startup_complete or career.is_empty() or closing_career or close_requested or _close_save_failed or get_tree().paused or clock_step_active or _player_boundary_pending:
		return false
	if Engine.get_process_frames() <= _autosave_after_frame: return false
	# Never combine diagnostic sampling and a save snapshot in the same frame.
	if _sample_runtime_memory(): return true
	var now := Time.get_ticks_msec()
	if next_autosave_ms <= 0 or now < next_autosave_ms:
		return false
	# The deadline is absolute real time. Defer without copying while unsafe;
	# once admitted, even a failed attempt consumes this interval.
	if SaveManager.autosave_deferred(career): return false
	next_autosave_ms=GameSettings.autosave_next_after(now,autosave_interval_minutes)
	if before_capture.is_valid(): before_capture.call()
	var started:=Time.get_ticks_usec()
	var queued:=SaveManager.queue_autosave(career)
	_note_ui_stall("autosave_snapshot",started)
	if queued and is_instance_valid(browser_shell):
		browser_shell.flush_memory()
	return true


func _notification(what: int) -> void:
	if what==NOTIFICATION_PAUSED or what==NOTIFICATION_DISABLED:
		_max_pacing.stop()

func _exit_tree() -> void:
	_max_pacing.stop()
	ComputeScheduler.stop_dispatcher()
	if is_instance_valid(Soundtrack): Soundtrack.set_radio_embedded(false)
	Chronicle.clear_index()
	NPCActivity.clear_runtime_memos()
	VisualAssets.clear_cache()
	VisualKit.clear_cache()
	MemoryNativeIcons.clear_cache()
	MemoryBrowserArt.clear_cache()
	MemoryPortraits.clear_cache()
	MemoryDMArt.clear_cache()
	if is_instance_valid(SaveManager): SaveManager.release_runtime_prehistory(career)

func _close_activity_label() -> String:
	if match_busy:
		if room_open: return "МАТЧ FACEIT · В ПРОЦЕССЕ"
		if not pending_lobby.is_empty(): return "ПОДТВЕРЖДЕНИЕ МАТЧА"
		return "ПОИСК МАТЧА FACEIT"
	if planner_running: return "ПЛАНИРОВЩИК КАРЬЕРЫ"
	if clock_step_active: return "ШАГ ИГРОВОГО ВРЕМЕНИ"
	if activity_busy and not activity_name.is_empty(): return _t(activity_name)
	return "ТЕКУЩАЯ АКТИВНОСТЬ"

func _show_exit_dialog() -> void:
	if is_instance_valid(menu_return_confirmation):
		menu_return_confirmation.hide()
		menu_return_confirmation.queue_free()
	if not is_instance_valid(exit_dialog):
		exit_dialog = ExitDialogUI.new()
		exit_dialog.name = "ExitDialog"
		exit_dialog.connect("stay_requested",Callable(self,"_cancel_pending_close"))
		exit_dialog.connect("wait_requested",Callable(self,"_wait_for_close"))
		exit_dialog.connect("emergency_exit_requested",Callable(self,"_request_emergency_exit"))
		exit_dialog.connect("stay_after_save_changed",Callable(self,"_set_stay_after_exit_save"))
		exit_dialog.connect("force_exit_requested",Callable(self,"_request_force_exit"))
		add_child(exit_dialog)
	exit_dialog.call("set_activity_label",_close_activity_label())
	if not exit_dialog.visible:
		exit_dialog.call("popup_centered")

func _wait_for_close() -> void:
	if _close_save_failed:
		_close_save_failed = false
		Soundtrack.call_deferred("request_quit")

func _cancel_pending_close() -> void:
	if closing_career or (not close_requested and not _close_save_failed):
		return
	dm_session.capture_elapsed()
	close_requested = false
	_close_save_failed = false
	planner_cancel = false
	dm_stop = false
	if close_restore_valid:
		clock_running = close_restore_clock_running
		clock_accumulator = close_restore_clock_accumulator
		if _playing_room(): room_paused = close_restore_room_paused
	close_restore_valid = false
	if is_instance_valid(exit_dialog): exit_dialog.hide()
	_refresh_time_controls()

func _set_stay_after_exit_save(value: bool) -> void:
	if closing_career: _stay_after_exit_save=value

func _request_force_exit() -> void:
	if not closing_career or not is_instance_valid(exit_dialog) or not exit_dialog.visible: return
	# Only a second explicit click in the modal reaches this path. Never try
	# to join a potentially stalled writer and never remove recovery files.
	if OS.kill(OS.get_process_id())!=OK:
		exit_dialog.call("set_force_failure")

func show_close_finalizing() -> void:
	if is_instance_valid(exit_dialog):
		exit_dialog.call("set_save_result",{"saved":true,"recoverable":true})

func _request_emergency_exit() -> void:
	Soundtrack.call("request_emergency_quit")

func prepare_close() -> bool:
	if _return_checkpoint_ready: return true
	if _returning_to_menu:
		_quit_after_return = true
		return false
	if closing_career: return false
	if not startup_complete or career.is_empty(): return true
	var studio := get_node_or_null("DrillStudio")
	if is_instance_valid(studio) and studio.has_method("close_for_exit"):
		# The editor applies synchronously to the live career. Release its
		# pause before this normal exit takes ownership of the final write.
		studio.call("close_for_exit")
	_close_save_failed = false
	# Searches and unstarted role selection can be cancelled safely.
	# Do not rebuild a page just before saving and quitting.
	if match_busy and (not room_open or role_selecting):
		_cancel_search(false)
	if match_busy or activity_busy or planner_running or clock_step_active:
		if not close_requested:
			close_restore_clock_running = clock_running
			close_restore_clock_accumulator = clock_accumulator
			close_restore_room_paused = room_paused
			close_restore_valid = true
		clock_running = false
		clock_accumulator = 0.0
		dm_session.capture_elapsed()
		close_requested = true
		if planner_running:
			planner_cancel = true
		if activity_name == "DEATHMATCH":
			dm_stop = true
		if _playing_room():
			room_paused = false
		_show_exit_dialog()
		return false
	if not close_restore_valid:
		close_restore_clock_running = clock_running
		close_restore_clock_accumulator = clock_accumulator
		close_restore_room_paused = room_paused
		close_restore_valid = true
	clock_running = false
	clock_accumulator = 0.0
	close_requested = false
	_stay_after_exit_save = false
	closing_career = true
	# Use the existing single-writer queue for the final verified snapshot.
	# The career is frozen, but the renderer keeps running during compression.
	var tree := get_tree()
	var previous_input := tree.root.gui_disable_input
	_show_exit_dialog()
	exit_dialog.call("set_saving",false)
	# Stop ordinary page timers and gameplay before the first capture slice.
	# The exit CanvasLayer processes when paused, including Stay and force-exit.
	var previous_pause:=tree.paused
	var previous_tint:=modulate
	tree.paused=true
	# Cull the settled workspace without hiding controls or disturbing focus.
	# The independent exit layer stays live even on a large match page.
	modulate.a=0.0
	await tree.process_frame
	var saved:=false
	if await SaveManager.queue_settled_save(career,Callable(exit_dialog,"set_write_stage") if is_instance_valid(exit_dialog) else Callable()):
		var progress:=Callable()
		if is_instance_valid(exit_dialog):
			exit_dialog.call("set_writing")
			progress=Callable(exit_dialog,"set_write_stage")
		saved=await SaveManager.flush_queued_saves(progress)
	if not saved or _stay_after_exit_save:
		modulate=previous_tint
		tree.paused=previous_pause
	if saved and is_instance_valid(browser_shell):
		browser_shell.flush_memory()
	if _stay_after_exit_save:
		_stay_after_exit_save = false
		closing_career = false
		close_requested = false
		_close_save_failed = false
		if close_restore_valid:
			clock_running = close_restore_clock_running
			clock_accumulator = close_restore_clock_accumulator
			if _playing_room(): room_paused = close_restore_room_paused
		close_restore_valid = false
		planner_cancel = false
		dm_stop = false
		tree.root.gui_disable_input = previous_input
		if is_instance_valid(exit_dialog): exit_dialog.hide()
		_refresh_time_controls()
		if not saved: CareerModal.notice(self,"Ошибка сохранения","Карьера осталась открытой. Новая контрольная точка не подтверждена.",true)
		return false
	if saved: return true
	tree.root.gui_disable_input = previous_input
	closing_career = false
	_close_save_failed = true
	_show_exit_dialog()
	exit_dialog.call("set_save_failure")
	return false


func begin_emergency_close() -> void:
	if not startup_complete or career.is_empty():
		return
	# Freeze new work. This explicitly requested exit abandons unfinished
	# gameplay, not any already-started atomic file replacement.
	if match_busy and (not room_open or role_selecting):
		_cancel_search(false)
	clock_running = false
	clock_accumulator = 0.0
	close_requested = true
	if planner_running:
		planner_cancel = true
	if activity_name == "DEATHMATCH":
		dm_stop = true
	if _playing_room():
		room_paused = true
	closing_career = true
	_stay_after_exit_save = false
	_show_exit_dialog()
	exit_dialog.call("set_saving")

func finish_emergency_close() -> void:
	# Do not snapshot the unfinished live career. Allow an already-started
	# checkpoint to complete using the original atomic writer.
	await SaveManager.flush_queued_saves()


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


# Expensive ranking and history views update at real simulation boundaries,
# not each rendered frame. Small live controls use their existing fast paths.
func _is_faceit_play_dashboard() -> bool:
	return active_page=="FACEIT" and faceit_tab=="PLAY" and not room_open and not role_selecting and not faceit_login_required and not has_meta("faceit_archive_view")

func _live_page_interval() -> int:
	match active_page:
		"LIVE": return 3
		"CYBERSHOKE": return 0 if dm_tab=="SERVERS" else 15
		"FACEIT": return 0 if faceit_tab in ["ACCOUNTS","AVATARS"] or room_open or _showing_faceit_archive() else 15
		"AIM": return 0 if aim_tab=="CUPS" else 15
		"SOCIAL","INBOX","DARKNET": return 15
		"PROFILE": return 15
		"PRO_STATS": return 1440
		"SCENE","CLUBS": return 60
		"LADDER","FACEIT_MONTHLY","FACEIT_SEASON","STATS": return 60
		"TRAINING","CALENDAR","CAREER","MARKET","SKIN_MARKET","TOURNAMENTS","ROSTER","AWARDS","NEWS": return 30
		_: return 0

func _live_page_stamp() -> int:
	return (int(career.get("day",1))-1)*1440+int(career.get("calendar",{}).get("minute",0))

func _personal_stats_revision() -> int:
	# World matches do not change the active account's personal statistics.
	return hash([FaceitAccounts.active_id(career),career.get("elo"),career.get("peak_elo"),career.get("matches"),career.get("wins"),career.get("losses"),career.get("streak"),career.get("stats_totals",{}),career.get("map_stats",{}),career.get("match_archive",[]).size()])

func _live_page_serial() -> int:
	# Official statistics must not rebuild when unrelated FACEIT maps settle.
	if active_page in ["PRO_STATS","SCENE","CLUBS","TOURNAMENTS"]: return int(career.get("pro_stats",{}).get("serial",0))
	return int(career.get("profile_match_archive",{}).get("serial",0))

func _live_page_rendered() -> void:
	if active_page=="STATS": set_meta("personal_stats_ui_revision",_personal_stats_revision())
	last_live_refresh=Time.get_ticks_msec()
	var interval := _live_page_interval()
	live_page_bucket = floori(float(_live_page_stamp())/float(maxi(1,interval)))
	live_page_day = int(career.get("day",1))
	live_page_match_serial = _live_page_serial()
	clock_refresh_due = false

func _mark_live_page_refresh() -> void:
	if active_page=="STATS" and int(get_meta("personal_stats_ui_revision",-1))==_personal_stats_revision(): return
	var interval := _live_page_interval()
	if interval<=0: return
	var bucket := floori(float(_live_page_stamp())/float(interval))
	var day := int(career.get("day",1))
	var serial := _live_page_serial()
	var match_sensitive := active_page in ["LADDER","FACEIT_MONTHLY","FACEIT_SEASON","FACEIT","PRO_STATS","SCENE","CLUBS","TOURNAMENTS","STATS"]
	# The play dashboard updates its online and queue controls in place.
	# Keep the regular 15-game-minute rank/readiness refresh; ignore unrelated
	# NPC match serials here, not on the actual rankings/history pages.
	if _is_faceit_play_dashboard(): match_sensitive=false
	# Profile cards are rebuilt at their existing 15-minute boundary, not
	# on unrelated world matches. Navigation still renders current data.
	# Rankings refresh after a settlement immediately, plus an hourly fallback
	# for eligibility/moderation changes that do not append a match.
	# Do not leave a just-expired invitation cooldown on screen until the
	# next 15-minute bucket. Reuse the normal safe, coalesced page refresh.
	var lfg_due: bool=active_page=="FACEIT" and faceit_tab=="LFG" and not faceit_login_required and not room_open and not role_selecting and not _showing_faceit_archive() and _live_page_stamp()>=int(get_meta("FaceitLfgChangeAt",2147483647))
	if not lfg_due and active_page!="STATS" and day==live_page_day and bucket==live_page_bucket and (not match_sensitive or serial==live_page_match_serial): return
	if not clock_refresh_due:
		clock_refresh_due=true
		clock_refresh_not_before=Time.get_ticks_msec()+20

func _live_page_safe() -> bool:
	if not _can_refresh_page() or not is_instance_valid(page_container): return false
	# Do not replace an in-progress budgeted directory with another refresh.
	if active_page in ["SCENE","CLUBS"] and get_tree().has_group("hltv_building"): return false
	if (is_instance_valid(exit_dialog) and exit_dialog.visible) or (is_instance_valid(menu_return_confirmation) and menu_return_confirmation.visible): return false
	for child in get_children():
		if child is CareerModal and child.visible: return false
	# OptionButton popups, confirmation windows and profile dialogs must not
	# disappear when a new round or a new day is published.
	for child in find_children("*","Window",true,false):
		if child is Window and child.visible: return false
	return true

func _flush_live_page_refresh() -> bool:
	if not clock_refresh_due: return false
	var now := Time.get_ticks_msec()
	# Heavy profile and training pages may contain a full archive or many
	# controls. Coalesce successive settlements; live match cadence is unchanged.
	var minimum := 250 if active_page=="LIVE" else (2500 if active_page in ["PRO_STATS","SCENE","CLUBS","TOURNAMENTS","ROSTER","MARKET"] else (1500 if active_page in ["PROFILE","TRAINING","LADDER","FACEIT_MONTHLY","FACEIT_SEASON","CYBERSHOKE"] else LIVE_PAGE_MIN_MS))
	if _is_faceit_play_dashboard(): minimum=FACEIT_PLAY_REFRESH_MS
	if now<clock_refresh_not_before or now-last_live_refresh<minimum: return false
	# While a popup or active reading interaction protects the page, do not
	# scan the entire control tree every rendered frame. The pending refresh
	# remains queued and resumes within 80 ms after the guard clears.
	if not _live_page_safe():
		clock_refresh_not_before=now+80
		return false
	if active_page in ["SOCIAL","DARKNET"]:
		for observer in get_tree().get_nodes_in_group("chat_read_observers"):
			if is_instance_valid(observer) and observer.protects_refresh(self):
				clock_refresh_not_before=now+80
				return false
	last_live_refresh=now
	var scroll_x := page_scroll.scroll_horizontal if is_instance_valid(page_scroll) else 0
	var scroll_y := page_scroll.scroll_vertical if is_instance_valid(page_scroll) else 0
	var handled := false
	match active_page:
		"LIVE": handled=LiveCenter.refresh(self)
		"AIM": handled=AimUI.refresh_cups(self)
		"OVERVIEW": handled=true
		"TRAINING": handled=int(get_meta("training_clock_revision",-1))==_training_clock_revision()
		"CALENDAR": handled=int(get_meta("calendar_clock_revision",-1))==_calendar_clock_revision()
		"CAREER":
			var contracts:=page_container.get_node_or_null("CareerContractsDesk")
			if is_instance_valid(contracts):
				contracts.call("refresh_from_clock")
				handled=true
		"INBOX":
			PlayerMail.sync(career)
			handled=int(get_meta("mail_clock_revision",-1))==_mail_clock_revision()
		"CYBERSHOKE":
			if dm_tab=="RECORDS": handled=DMUI.refresh_records(self)
		"SKIN_MARKET":
			var site := page_container.find_child("SkinMarketPage",true,false)
			if is_instance_valid(site):
				site.call("refresh_from_clock")
				handled=true
		"DARKNET":
			var site := page_container.find_child("DarknetPage",true,false)
			if is_instance_valid(site):
				site.call("refresh_from_clock")
				handled=true
		"SOCIAL":
			if faceit_workspace and social_tab in ["FRIENDS","MESSAGES"] and FaceitAccounts.signed_in(career): handled=FaceitUI.refresh_contacts(self)
	if not handled:
		live_page_refreshing=true
		_show_page(active_page)
		live_page_refreshing=false
	_live_page_rendered()
	if is_instance_valid(page_scroll):
		page_scroll.set_deferred("scroll_horizontal",scroll_x)
		page_scroll.set_deferred("scroll_vertical",scroll_y)
	return true


func _toggle_clock() -> void:
	clock_playback.toggle_clock()


func _timed_activity(kind: String, minutes: int, pacing_speed: int = 1) -> void:
	activity_return_page = active_page
	clock_running = false
	clock_accumulator = 0.0
	activity_busy = true
	activity_name = kind
	activity_progress = 0
	# Only a brief ordinary rest can coexist with a party. Each NPC still
	# has their own patience and may leave before the player finishes.
	if kind!="REST" or minutes>30: _leave_party_for_activity()
	if not (kind=="AIM_DUEL" and active_page=="AIM" and aim_tab=="CUPS" and AimUI.refresh_cups(self)):
		_show_page(active_page if faceit_workspace else ("AIM" if kind == "AIM_DUEL" and active_page == "AIM" else "CALENDAR"))
	var remaining := minutes
	while remaining > 0:
		if pacing_speed > 0:
			await get_tree().create_timer(0.35 * maxf(0.05, match_pacing_scale) / float(pacing_speed)).timeout
		else:
			await get_tree().process_frame
		var step := mini(30, remaining)
		# MAX rest can use the same transaction-local roster and frame clock
		# as the morning skip. Keep every 30-minute social settlement.
		await _advance_clock(step,true,[],true,true,Callable(),Callable(),pacing_speed==0)
		remaining -= step
		activity_progress = roundi(100.0 * float(minutes - remaining) / maxf(1.0, minutes))
		_refresh_clock()


func _finish_activity() -> void:
	var had_aim_live := not aim_live_session.is_empty()
	activity_busy = false
	activity_name = ""
	activity_progress = 0
	if had_aim_live:
		aim_live_session.clear()
	var valid := SaveManager.stage_career(career)
	var destination := activity_return_page if active_page == "CALENDAR" and not activity_return_page.is_empty() else active_page
	activity_return_page = ""
	if had_aim_live or destination!="AIM" or not is_instance_valid(AimUI.cup_host(self)):
		_show_page(destination)
	else:
		# The existing host is refreshed by _refresh_clock below. Do not
		# compute the same cup projection twice at the settled timestamp.
		_refresh_clock()
	if not valid:
		page_container.add_child(_label("Не удалось подтвердить состояние карьеры после активности.", 13, RED, true))


func _can_start_rest() -> bool:
	return startup_complete and not career.is_empty() and not match_busy and not activity_busy and not planner_running and not room_open and not close_requested and not closing_career and not is_instance_valid(role_choice_window) and not RoleChoice.needs_choice(career)


func _calendar_rest() -> void:
	RestDialog.open(self)


func _calendar_rest_for(minutes: int, speed: int = 0) -> void:
	if not await _await_player_boundary(): return
	if clock_step_active:
		if not await clock_idle.await_idle_clock_boundary(): return
	if aim_cups.booking_prompt(minutes,Callable(self,"_calendar_rest_for").bind(minutes,speed)): return
	if not _can_start_rest() or not speed in REST_SPEEDS or minutes<15 or minutes>240 or not Calendar.begin(career, "REST"):
		return
	var start := Calendar.stamp(career)
	rest_speed = speed
	await _timed_activity("REST", minutes, rest_speed)
	for hour in range(floori(float(minutes)/60.0)):
		Calendar.complete_rest(career)
		DynamicCareer.activity(career, "REST")
	var remainder := minutes%60
	if remainder>0: Calendar.complete_rest(career,remainder)
	Calendar.record(career, "REST", start)
	_finish_activity()


func _morning_segment_committed(stamp: int) -> void:
	clock_morning.morning_segment_committed(stamp)


func _morning_stop_requested() -> bool:
	return clock_morning.morning_stop_requested()


func _calendar_sleep() -> void:
	await clock_morning.sleep_until_morning()


# Old button callbacks must not edit a date that has elapsed or a date
# outside the current month, even if a scene was rebuilt during a click.
func _planner_date_editable(day: int) -> bool:
	if career.is_empty() or match_busy or activity_busy or planner_running or not Planner.has_coach(career):
		return false
	var today := int(career["day"])
	return day>=today and day<=Calendar.Dates.month_bounds(today).y

func _remember_planner_draft(day: int, plan: Dictionary) -> void:
	if _planner_date_editable(day):
		var cleaned := Planner.clean_plan(plan)
		if cleaned == Planner.clean_plan(Planner.plan(career,day)):
			planner_drafts.erase(str(day))
		else:
			planner_drafts[str(day)] = cleaned
		set_meta("calendar_month_dirty",true)
		_pause_clock(false)

func _select_planner_day(day: int) -> void:
	if match_busy or activity_busy or planner_running:
		return
	section_preferences["CALENDAR"]="PLAN"
	planner_day = clampi(day,int(career["day"]),Calendar.Dates.month_bounds(int(career["day"])).y)
	calendar_week_offset = 0
	var focused := get_viewport().gui_get_focus_owner()
	var focus_key := str(focused.name) if is_instance_valid(focused) else ""
	_show_page("CALENDAR")
	page_scroll.scroll_vertical=0
	if not focus_key.is_empty():
		var target: Button
		if focus_key in ["PlannerPreviousDay","PlannerNextDay","PlannerToday"]:
			target=page_container.find_child(focus_key,true,false) as Button
		if not is_instance_valid(target) or target.disabled:
			target=page_container.find_child("PlannerDay%d"%planner_day,true,false) as Button
		if is_instance_valid(target): target.grab_focus.call_deferred()


func _save_planner_plan(day: int, plan: Dictionary, weekly: bool) -> void:
	if not _planner_date_editable(day):
		return
	_pause_clock(false)
	Planner.set_plan(career,day,plan,weekly)
	planner_drafts.erase(str(day))
	var saved := SaveManager.stage_career(career)
	_show_page("CALENDAR")
	if not saved:
		page_container.add_child(_label("Не удалось сохранить прогресс. Он пока только в памяти.",13,RED,true))


func _clear_planner_day(day: int) -> void:
	if not _planner_date_editable(day):
		return
	_pause_clock(false)
	Planner.clear_date(career,day)
	planner_drafts.erase(str(day))
	var saved := SaveManager.stage_career(career)
	_show_page("CALENDAR")
	if not saved:
		page_container.add_child(_label("Не удалось сохранить прогресс. Он пока только в памяти.",13,RED,true))


# Open the actual shop, not the last restored DM tab. No charge or renewal.
func _open_planner_coach() -> void:
	if active_page!="CALENDAR" or career.is_empty() or activity_busy or match_busy or planner_running or room_open: return
	if is_instance_valid(browser_shell): browser_shell.remember_faceit_view()
	_dm_tab("COACH")


func _set_planner_days(value: int) -> void:
	if match_busy or activity_busy or planner_running or not Planner.has_coach(career):
		return
	planner_days = clampi(value,0,Planner.MAX_DAYS)
	clock_running = false
	clock_accumulator = 0.0
	_refresh_clock()


func _planner_duration(seconds: float) -> String:
	var total := maxi(0, ceili(seconds))
	if total >= 3600:
		return "%d:%02d:%02d" % [floori(float(total)/3600.0), floori(float(total%3600)/60.0), total%60]
	return "%d:%02d" % [floori(float(total)/60.0), total%60]


func _planner_settled_observer() -> Callable:
	return Callable(self,"_planner_show_committed_step").bind(planner_display_epoch) if planner_running else Callable()


func _planner_elapsed_minutes() -> int:
	var start := (planner_start_day-1)*1440+planner_start_minute
	return maxi(0,planner_committed_stamp-start)


func _planner_goal_minutes() -> int:
	return maxi(1,(planner_target_day-planner_start_day)*1440-planner_start_minute)


func _planner_show_committed_step(stamp: int, epoch: int) -> void:
	# Presentation only. Calendar owns commits and saving; a cancelled or
	# replaced run's callbacks must never repaint the next plan.
	if not planner_running or epoch!=planner_display_epoch or stamp<=planner_committed_stamp: return
	planner_committed_stamp=stamp
	activity_progress=mini(99,floori(100.0*float(_planner_elapsed_minutes())/float(_planner_goal_minutes())))
	if active_page!="CALENDAR" or not is_instance_valid(page_container) or page_container.is_queued_for_deletion(): return
	var now := Time.get_ticks_msec()
	if planner_display_last_ms>=0 and now-planner_display_last_ms<PLANNER_DISPLAY_INTERVAL_MS: return
	planner_display_last_ms=now
	_refresh_planner_estimate()
	_refresh_planner_running_status(page_container.find_child("CalendarSimulationStatus",true,false) as Label)
	if is_instance_valid(calendar_status_label) and not calendar_status_label.is_queued_for_deletion():
		clock_idle.display_calendar_minute(stamp)
	if is_instance_valid(calendar_progress_label) and not calendar_progress_label.is_queued_for_deletion():
		calendar_progress_label.text=clock_controls.time_activity_caption()+"  ·  %d%%"%activity_progress
	if is_instance_valid(global_clock_status) and not global_clock_status.is_queued_for_deletion():
		var minute := posmod(stamp,1440)
		clock_controls.refresh_global_time_status(minute,false,minute>=Calendar.NIGHT or minute<Calendar.MORNING,floori(float(stamp)/1440.0)+1)


func _refresh_planner_running_status(status: Label) -> void:
	if not is_instance_valid(status) or status.is_queued_for_deletion() or planner_committed_stamp<0: return
	var day := floori(float(planner_committed_stamp)/1440.0)+1
	var target := planner_target_day-planner_start_day
	var done := clampi(day-planner_start_day,0,target)
	var stamp := Calendar.date_text(day)+"  "+Calendar.clock_text(posmod(planner_committed_stamp,1440))
	var ru := ui_language=="ru"
	var message := ("%d / %d дней · %s" if ru else "%d / %d days · %s") % [done,target,stamp]
	var wallet: Variant = career.get("pro_career")
	if wallet is Dictionary and Planner.Coach.tier(wallet,planner_committed_stamp)==0:
		message += " · " + ("Срок тренера истёк. Завершаем шаг." if ru else "Coach access expired. Finishing the step.")
	elif planner_cancel:
		message += " · " + ("Остановка…" if ru else "Stopping…")
	elif not planner_step_name.is_empty():
		message += " · " + _t(planner_step_name)
	if status.text!=message: status.text=message


func _refresh_planner_estimate() -> void:
	if not is_instance_valid(page_container) or page_container.is_queued_for_deletion(): return
	var panel := page_container.find_child("CalendarSimulationMetrics",true,false) as Control
	if not is_instance_valid(panel) or panel.is_queued_for_deletion(): return
	panel.visible = planner_running or planner_days>0
	var ru := ui_language=="ru"
	var remaining := float(planner_days)
	var rate := planner_seconds_per_day
	var fraction := 0.0
	var completed := 0
	var target := planner_days
	if planner_running:
		var advanced := _planner_elapsed_minutes()
		var total := _planner_goal_minutes()
		remaining = float(maxi(0,total-advanced))/1440.0
		fraction = minf(float(advanced)/float(total),0.99)
		target = planner_target_day-planner_start_day
		completed = clampi(floori(float(planner_committed_stamp)/1440.0)+1-planner_start_day,0,target)
		if advanced>=60 and planner_started_usec>0 and planner_step_name!="SAVE" and not planner_cancel:
			rate = float(Time.get_ticks_usec()-planner_started_usec)*1440.0/(1000000.0*float(advanced))
			planner_seconds_per_day = rate
	var eta := panel.find_child("CalendarETAValue",true,false) as Label
	var pace := panel.find_child("CalendarPaceValue",true,false) as Label
	var count := panel.find_child("CalendarDaysValue",true,false) as Label
	var detail := panel.find_child("CalendarETADetail",true,false) as Label
	var progress := panel.find_child("CalendarSimulationProgress",true,false) as ProgressBar
	if is_instance_valid(count): count.text = "%d / %d" % [completed,target]
	if is_instance_valid(eta): eta.text = _planner_duration(rate*remaining) if rate>0.0 and remaining>0.0 and not (planner_running and planner_cancel) else "—"
	if is_instance_valid(pace): pace.text = _planner_duration(rate) if rate>0.0 else "—"
	if is_instance_valid(progress): progress.value = fraction*100.0
	if is_instance_valid(detail):
		if planner_running and planner_cancel:
			detail.text = "Остановка запрошена · завершаем безопасный шаг…" if ru else "Stop requested · settling the current step…"
		elif planner_running and remaining<=0.0:
			detail.text = "Завершаем текущий шаг…" if ru else "Settling the current step…"
		elif rate<=0.0:
			detail.text = "Оценка появится после первого игрового часа." if ru else "Estimate available after the first simulated hour."
		else:
			detail.text = "По фактической скорости · нагрузка NPC может менять прогноз" if ru else "Measured speed · NPC workload may change the estimate"


func _refresh_planner_controls() -> void:
	if active_page != "CALENDAR" or not is_instance_valid(page_container) or page_container.is_queued_for_deletion():
		return
	var status := page_container.find_child("CalendarSimulationStatus",true,false) as Label
	var licensed := Planner.has_coach(career)
	if not licensed and not planner_running and not is_instance_valid(status): return
	var pending := PlannerUI.pending_day(self)
	_refresh_planner_estimate()
	var start := page_container.find_child("CalendarStartSimulation",true,false) as Button
	var stop := page_container.find_child("CalendarStopSimulation",true,false) as Button
	var day := int(career.get("day",1))
	var ru := ui_language == "ru"
	if is_instance_valid(status):
		if planner_running:
			_refresh_planner_running_status(status)
		elif not licensed:
			status.text="Необходим тренер CYBERSHOKE."
		elif pending>0:
			status.text="Сохрани или сбрось изменения за %s."%Calendar.date_text(pending)
		elif planner_days*1440-int(Calendar.state(career)["minute"])>Planner.coach_minutes(career):
			status.text="Когда доступ истечёт, новые занятия не начнутся."
		elif planner_days > 0:
			status.text = ("%s → %s · Ожидание запуска" if ru else "%s → %s · Waiting to start") % [Calendar.display_date(day,ui_language),Calendar.display_date(day+planner_days,ui_language)]
		else:
			status.text = "Выбери количество дней. Время на паузе." if ru and not clock_running else ("Choose days. Time is paused." if not ru and not clock_running else ("Выбери дни или поставь часы на паузу." if ru else "Choose days or pause the clock."))
	if is_instance_valid(start):
		start.disabled = not licensed or not startup_complete or activity_busy or match_busy or planner_running or planner_days<=0 or pending>0
		var start_reason: String = _t("Career is still loading.") if not startup_complete else _t("Finish the current activity first.") if activity_busy or match_busy else _t("Simulation is already running.") if planner_running else _t("Choose the number of days to simulate.")
		if pending>0: start_reason="Есть несохранённый план за %s."%Calendar.date_text(pending)
		InterfaceUI.set_button_hint(start,start_reason if licensed else "Необходим тренер CYBERSHOKE.")
	if is_instance_valid(stop):
		stop.disabled = not planner_running or planner_cancel
		InterfaceUI.set_button_hint(stop,("Остановка запрошена." if ru else "Stop requested.") if planner_cancel else _t("No simulation is running."))


func _request_planner_site(site: String) -> void:
	if planner_running:
		planner_pending_site = site
		planner_pending_page = ""
		_cancel_calendar_simulation()


func _cancel_calendar_simulation() -> void:
	if planner_running:
		planner_cancel = true
		_refresh_planner_controls()
		_refresh_time_controls()


func _simulate_calendar_days() -> void:
	if not Planner.has_coach(career): return
	if not await _await_player_boundary(): return
	if clock_step_active:
		if not await clock_idle.await_idle_clock_boundary(): return
	if active_page != "CALENDAR" or not startup_complete or match_busy or activity_busy or room_open or planner_running or planner_days<=0 or not Planner.has_coach(career):
		return
	_pause_clock(false)
	for key in planner_drafts.keys():
		if int(key)<int(career["day"]):
			planner_drafts.erase(key)
	if not planner_drafts.is_empty():
		CareerModal.notice(self,"Расписание изменено","Сначала сохрани или сбрось изменения расписания.")
		return
	if aim_cups.booking_prompt(1440,Callable(self,"_simulate_calendar_days")): return
	# The planner runs its own matchmaking/activities, never a hidden manual lobby.
	_leave_party_for_activity()
	planner_running = true
	planner_cancel = false
	planner_profile = {"calendar_us":0,"midnight_us":0,"dm_us":0,"live_us":0,"social_us":0,"checkpoint_submit_us":0}
	planner_pending_page = ""
	planner_pending_site = ""
	var run_started := Time.get_ticks_usec()
	activity_busy = true
	activity_return_page = "CALENDAR"
	activity_name = "SIMULATE DAYS"
	activity_progress = 0
	var days := clampi(planner_days,1,Planner.MAX_DAYS)
	var before := Planner.snapshot(career)
	var target := int(career["day"])+days
	planner_start_day = int(career["day"])
	planner_start_minute = int(Calendar.state(career)["minute"])
	planner_started_usec = Time.get_ticks_usec()
	planner_target_day = target
	planner_committed_stamp = (planner_start_day-1)*1440+planner_start_minute
	planner_display_epoch += 1
	planner_display_last_ms = -1
	planner_step_name = ""
	_show_page("CALENDAR")
	await get_tree().process_frame
	while int(career["day"])<target and not _planner_stop_requested():
		var old_stamp := Calendar.stamp(career)
		planner_step_name = await Planner.step(career,Callable(self,"_advance_planner_clock"),Callable(self,"_planner_stop_requested"),Callable(self,"_advance_planner_clock").bind(true))
		if Calendar.stamp(career)==old_stamp:
			planner_cancel = true
			break
		_sample_runtime_memory()
		# A planner step is fully settled: checkpoint only if the wall-clock timer is due.
		if not planner_cancel and not close_requested and Time.get_ticks_msec() >= next_autosave_ms:
			var checkpoint_started := Time.get_ticks_usec()
			_periodic_checkpoint(func(): Planner.report(career,before,days,true))
			planner_profile["checkpoint_submit_us"] = int(planner_profile["checkpoint_submit_us"])+Time.get_ticks_usec()-checkpoint_started
		_refresh_clock()
		await get_tree().process_frame
	var incomplete := int(career["day"])<target
	var final_report := Planner.report(career,before,days,planner_cancel or incomplete)
	if incomplete and not Planner.has_coach(career):
		final_report["coach_expired"]=true
	# Plan completion settles live state; it does not start a save.
	planner_profile["total_us"] = Time.get_ticks_usec()-run_started
	planner_profile["days"] = int(career["day"])-int(before["day"])
	print("PLANNER_PROFILE ",JSON.stringify(planner_profile))
	planner_running = false
	planner_committed_stamp = -1
	planner_days = 0
	planner_step_name = ""
	planner_day = int(career["day"])
	for key in planner_drafts.keys():
		if int(key)<planner_day:
			planner_drafts.erase(key)
	calendar_week_offset = 0
	var pending_page := planner_pending_page
	var pending_site := planner_pending_site
	planner_pending_page = ""
	planner_pending_site = ""
	_finish_activity()
	if not close_requested:
		if not pending_site.is_empty() and is_instance_valid(browser_shell):
			browser_shell.open_site(pending_site)
		elif not pending_page.is_empty():
			_open_career_page(pending_page)


func _calendar_change_week(direction: int) -> void:
	if match_busy or activity_busy or planner_running:
		return
	var earliest := -floori(float(int(career["day"])-1)/7.0)
	section_preferences["CALENDAR"]="WEEK"
	calendar_week_offset = 0 if direction==0 else clampi(calendar_week_offset+direction,earliest,522)
	_show_page("CALENDAR")


func _calendar_clock_revision() -> int:
	# The persistent clock/condition/planner labels refresh in _refresh_clock.
	# Rebuild only when a schedule, fixture, activity or action eligibility changes.
	return hash([career.get("day"),Calendar.state(career).get("history",[]),Planner.state(career),planner_drafts,planner_day,calendar_week_offset,Planner.coach_tier(career),ContractData.state(career),Tournaments.state(career),Attributes.ensure(career).get("age"),Calendar.reason(career,"REST")])


func _mount_calendar_month_view(week_page: Control, view: Dictionary) -> void:
	MonthUI.build(week_page,view["title"],view["ru"],view["today"],view["preview_day"],view["rows"],view["busy"],view["width"],Callable(self,"_select_planner_day"))

func _calendar_dashboard_value(key: String, caption: String) -> void:
	var label := calendar_dashboard.get(key) as Label
	if is_instance_valid(label) and label.text!=caption: label.text=caption

func _refresh_calendar_dashboard(s: Dictionary, settled_date: bool = true) -> void:
	if active_page!="CALENDAR" or not is_instance_valid(calendar_dashboard.get("root")): return
	var root := calendar_dashboard.get("root") as Control
	if not is_instance_valid(root) or root.is_queued_for_deletion(): return
	var shown_stamp := (planner_committed_stamp if planner_running else clock_idle.visible_idle_stamp()) if settled_date else -1
	var shown_minute := posmod(shown_stamp,1440) if shown_stamp>=0 else int(s["minute"])
	if settled_date and is_instance_valid(calendar_status_label):
		var stamp := clock_controls.clock_display_date(floori(float(shown_stamp)/1440.0)+1)+"  "+Calendar.clock_text(shown_minute) if shown_stamp>=0 else Calendar.display_stamp(career,ui_language)
		if calendar_status_label.text!=stamp: calendar_status_label.text=stamp
	if is_instance_valid(calendar_progress_label):
		var caption := clock_controls.time_activity_caption()+"  ·  %d%%"%activity_progress if activity_busy else (clock_controls.faceit_busy_status() if match_busy else _t("TIME RUNNING" if clock_running else "TIME PAUSED"))
		if calendar_progress_label.text!=caption: calendar_progress_label.text=caption
	_calendar_dashboard_value("energy",str(int(s["energy"])))
	if settled_date: _calendar_dashboard_time_rail(shown_minute)
	if is_instance_valid(calendar_energy_bar) and calendar_energy_bar.value!=float(s["energy"]):
		calendar_energy_bar.value=float(s["energy"])
	var condition := Form.ensure(career)
	for key in ["form","fatigue","confidence"]:
		var value := float(condition.get(key,0.0))
		_calendar_dashboard_value(key,"%.0f"%value)
		var bar := calendar_dashboard.get(key+"_bar") as ProgressBar
		if is_instance_valid(bar) and bar.value!=value: bar.value=value
	var strain := Form.strain(condition)
	_calendar_dashboard_value("readiness_note","Форма, усталость и уверенность меняются в ходе игрового дня.")
	_calendar_dashboard_value("recovery_note","Нагрузка: 1 ч отдыха −1,6 · 8 ч сна −12." if strain>=15.0 else "Нагрузка остаётся низкой.")
	_calendar_dashboard_value("penalty","−%.1f"%(strain*0.10) if strain>=0.5 else "0")
	_calendar_dashboard_value("floor","%.1f%%"%Form.minimum_fatigue(strain))
	_calendar_dashboard_value("state",CalendarUI.caption(_t(Calendar.fatigue_label(career))))
	_calendar_dashboard_value("streak",str(int(s["matches_since_break"])))
	_calendar_dashboard_value("sleep",CalendarJournal.duration(int(s["last_sleep_minutes"])) if int(s["last_sleep_minutes"])>0 else "—")
	_calendar_dashboard_value("training","%d / %d"%[int(s["training"]),Calendar.MAX_TRAINING])
	_calendar_dashboard_value("matches",str(int(s["matches"])))
	var panel := calendar_dashboard.get("strain_panel") as PanelContainer
	if is_instance_valid(panel):
		var ink := RecoveryMeter.tint(strain)
		if panel.get_meta("calendar_strain_tint",Color.TRANSPARENT)!=ink:
			panel.set_meta("calendar_strain_tint",ink)
			var skin := CalendarUI.skin(CalendarUI.PAPER.lerp(ink,0.035),CalendarUI.EDGE.lerp(ink,0.30),16,26,26)
			skin.border_width_left=3
			panel.add_theme_stylebox_override("panel",skin)

func _calendar_dashboard_time_rail(minute: int) -> void:
	if not is_instance_valid(calendar_dashboard.get("root")): return
	var bar := calendar_dashboard.get("day_bar") as ProgressBar
	if is_instance_valid(bar) and bar.value!=float(minute): bar.value=float(minute)

func _build_calendar() -> void:
	planner_day = clampi(planner_day,int(career["day"]),Calendar.Dates.month_bounds(int(career["day"])).y)
	var tabs := _section_bar("CALENDAR",[["PLAN","План дня","Day planner"],["WEEK","Месяц","Month"],["TODAY","Сегодня","Today"],["HISTORY","История","History"]],"PLAN")
	var width := CyberDesign.width(self)
	CalendarUI.mount(self,tabs,width)
	var plan_page := _section_content("PLAN")
	var today_page := _section_content("TODAY")
	var week_page := _section_content("WEEK")
	var history_page := _section_content("HISTORY")
	PlannerUI.build(self,plan_page,width)
	var s := Calendar.state(career)
	# Seed the mounted Today clock on reveal during a transition, or from
	# the regular topbar refresh afterward. Never paint a hidden minute.
	CalendarToday.build(self,today_page,width)
	# _show_page always calls _refresh_topbar after this synchronous build.
	# Avoid updating the same toolbar, recovery and planner controls twice.
	var month_visible := str(section_preferences.get("CALENDAR","PLAN"))=="WEEK"
	MonthView.build(self, week_page,morning_start_stamp>=0 and not month_visible)
	var journal := CalendarJournal.new()
	history_page.add_child(journal)
	journal.setup(self,s["history"],width)
	_finish_sections("PLAN")
	set_meta("calendar_clock_revision",_calendar_clock_revision())


func _open_live_list() -> void:
	if match_busy or activity_busy or planner_running:
		return
	if active_page=="LIVE" and faceit_workspace:
		return
	_show_page("LIVE")


func _set_live_filter(value: String) -> void:
	if not value in ["ALL","FRIENDS","PROFESSIONALS","TOP ELO","FOLLOWING","RECENT"]:
		return
	if active_page!="LIVE" or (live_filter==value and ProfileLiveMatch.pinned(self).is_empty()):
		return
	ProfileLiveMatch.clear_pin(self)
	live_filter = value
	live_watch = ""
	set_meta("live_list_page",0)
	LiveCenter.refresh(self,true)
	browser_shell.observe()


func _toggle_live_follow(id: String,lobby: Dictionary={}) -> void:
	if match_busy or activity_busy:
		return
	live_world.toggle_follow(career,id,lobby)
	if not SaveManager.stage_career(career):
		social_notice = "Не удалось сохранить прогресс. Он пока только в памяти."
	if active_page=="LIVE":
		if live_filter=="FOLLOWING" and not live_world.find_game(career,live_watch) in LiveCenter.filter_games(self):
			live_watch=""
		LiveCenter.refresh(self,true)
	else:
		_show_page(active_page)


func _watch_live(id: String) -> void:
	if match_busy or activity_busy or planner_running or live_world.find_game(career,id).is_empty():
		return
	var pin := ProfileLiveMatch.pinned(self)
	if not pin.is_empty() and (pin.get("id")!=id or ProfileLiveMatch.pinned_game(self).is_empty()):
		ProfileLiveMatch.clear_pin(self)
		live_watch=""
	if live_watch==id and active_page=="LIVE" and faceit_workspace:
		return
	if live_watch != id:
		match_friend_notice = ""
	live_watch = id
	if active_page=="LIVE" and faceit_workspace:
		LiveCenter.refresh(self,true)
		browser_shell.observe()
	else:
		_show_page("LIVE")


func _toggle_live_clock() -> void:
	_toggle_clock()


func _build_live_matches() -> void:
	LiveCenter.build(self)


func _choose_negotiation_style(index: int) -> void:
	if not role_selecting or index < 0 or index >= Negotiation.STYLES.size():
		return
	negotiation_context["style"] = Negotiation.STYLES[index]
	_refresh_role_preview()
	_show_page("FACEIT")

func _back_teammate(id: String) -> void:
	if not role_selecting:
		return
	negotiation_context["backed_id"] = id
	_refresh_role_preview()
	_show_page("FACEIT")

func _rate_teammate(id: String, positive: bool) -> void:
	if not match_busy and not activity_busy and FaceitRules.rate_teammate(career, id, positive):
		_save_faceit_social()


func _set_faceit_tab(tab: String) -> void:
	if match_busy or activity_busy or role_selecting or planner_running or not tab in ["PLAY","MATCHES","ACCOUNTS","AVATARS","REPORTS","LFG"]:
		return
	if (faceit_login_required or not FaceitAccounts.signed_in(career)) and tab!="ACCOUNTS":
		return
	if has_meta("faceit_archive_view"): remove_meta("faceit_archive_view")
	# A completed match is not a navigation lock. Live rooms are still guarded.
	room_open=false
	faceit_tab = tab
	_show_page("FACEIT")
	page_scroll.set_deferred("scroll_vertical",0)


func _faceit_account_busy() -> bool:
	return match_busy or activity_busy or room_open or role_selecting or planner_running or dm_waiting or clock_step_active or not npc_party_host.is_empty() or FaceitAccounts.session_busy(career)


func _faceit_transition(action: String, value: String = "", pin: String = "", position := 0) -> void:
	if not party_ids.is_empty() or not npc_party_host.is_empty():
		social_notice=FaceitPortal.words(self,"Leave the party before changing accounts.","Сначала покинь пати, затем меняй аккаунт.")
		_show_page("FACEIT")
		return
	if _faceit_account_busy():
		return
	var deleting_active := action == "delete" and FaceitAccounts.active_id(career) == value
	var status := FaceitAccounts.transition(career, action, value, pin, Callable(SaveManager, "stage_career"), position)
	if status == "OK":
		if action == "delete":
			var notice := FaceitPortal.words(self,"Account permanently deleted.","Аккаунт удалён.")
			if deleting_active:
				_faceit_account_changed(notice, true)
			else:
				social_notice = notice
				faceit_tab = "ACCOUNTS"
				_show_page("FACEIT")
			return
		_faceit_account_changed(FaceitPortal.words(self,"Account updated.","Аккаунт обновлён.") if action!="logout" else "", action=="logout")
		return
	if status == "SAVE_FAILED":
		social_notice = FaceitPortal.words(self,"Save failed. Account and balance were not changed.","Не удалось сохранить. Аккаунт и баланс не изменились.")
	elif action == "create" and not FaceitAccounts.can_afford_registration(career):
		social_notice = FaceitPortal.words(self,"Registration requires $100.","Для регистрации необходимо $100.")
	else:
		social_notice = FaceitPortal.words(self,"Account action failed: check nickname, limit or PIN.","Действие не выполнено: проверь ник, лимит или PIN.")
	faceit_tab = "ACCOUNTS"
	_show_page("FACEIT")


func _faceit_sign_in_input(id: String, pin: LineEdit) -> void:
	_faceit_transition("switch", id, pin.text if is_instance_valid(pin) else "")


func _faceit_delete_input(id: String) -> void:
	if _faceit_account_busy():
		return
	var account: Dictionary = FaceitAccounts.state(career)["own"].get(id, {})
	if account.is_empty():
		return
	var dialog := ConfirmationDialog.new()
	dialog.name = "FaceitDeleteConfirm"
	dialog.title = FaceitPortal.words(self,"Delete FACEIT account?","Удалить FACEIT-аккаунт?")
	dialog.ok_button_text = FaceitPortal.words(self,"Delete permanently","Удалить навсегда")
	dialog.cancel_button_text = FaceitPortal.words(self,"Cancel","Отмена")
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = 390
	var warning := Label.new()
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.text = FaceitPortal.words(self,"Delete %s? Elo, matches and contacts of this account will be lost. Your character, skills and money will remain. No refund.","Удалить %s? Рейтинг, матчи и контакты этого аккаунта будут потеряны. Персонаж, навыки и деньги останутся. Возврата денег нет.") % str(account["name"])
	body.add_child(warning)
	if FaceitAccounts.state(career)["own"].size() == 1:
		var last := Label.new()
		last.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		last.text = FaceitPortal.words(self,"This is your last account. Ranked play requires a new or purchased account.","Это последний аккаунт. Для рейтинговых матчей потребуется новый или купленный аккаунт.")
		body.add_child(last)
	var pin := LineEdit.new()
	pin.secret = true
	pin.max_length = 8
	pin.placeholder_text = FaceitPortal.words(self,"Account PIN","PIN аккаунта")
	pin.visible = not str(account.get("pin_digest", "")).is_empty()
	body.add_child(pin)
	dialog.add_child(body)
	add_child(dialog)
	dialog.confirmed.connect(func():
		_faceit_transition("delete", id, pin.text)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.get_ok_button().add_theme_stylebox_override("normal",_make_style(Color("#a92d35"),Color("#c33b44"),4))
	dialog.get_ok_button().add_theme_stylebox_override("hover",_make_style(Color("#cf4049"),Color("#ef646c"),4))
	dialog.get_ok_button().add_theme_stylebox_override("pressed",_make_style(Color("#822029"),Color("#a92d35"),4))
	dialog.popup_centered()


func _faceit_create_input(entry: LineEdit) -> void:
	if is_instance_valid(entry):
		_faceit_transition("create", entry.text, "", int(entry.get_meta("picker_slot",0)))


func _faceit_rename_input(entry: LineEdit) -> void:
	if is_instance_valid(entry):
		_faceit_transition("rename", entry.text)


func _faceit_sign_out() -> void:
	_faceit_transition("logout")


func _faceit_pin_input(old_pin: LineEdit, new_pin: LineEdit) -> void:
	if match_busy or activity_busy or room_open or not is_instance_valid(old_pin) or not is_instance_valid(new_pin):
		return
	var ok := FaceitAccounts.set_local_pin(career,old_pin.text,new_pin.text)
	if ok:
		social_notice = FaceitPortal.words(self,"Local PIN updated.","Локальный PIN обновлён.")
		if not SaveManager.stage_career(career):
			social_notice = "Не удалось сохранить прогресс. Он пока только в памяти."
	else:
		social_notice = FaceitPortal.words(self,"Incorrect current PIN or invalid new PIN.","Неверный текущий PIN или недопустимый новый PIN.")
	_show_page("FACEIT")


func _faceit_set_avatar(choice: int) -> void:
	if match_busy or activity_busy or room_open:
		return
	if FaceitAccounts.set_avatar(career,choice):
		if not SaveManager.stage_career(career):
			social_notice = "Не удалось сохранить прогресс. Он пока только в памяти."
		_show_page("PROFILE" if active_page=="PROFILE" else "FACEIT")


func _reset_faceit_account_view(logged_out: bool = false) -> void:
	CaptainLFG.stop(self,true)
	faceit_session_confirmed = not logged_out and FaceitAccounts.signed_in(career)
	faceit_login_required = faceit_workspace and not faceit_session_confirmed
	if is_instance_valid(browser_shell): browser_shell.reset_faceit_routes()
	SharedQueue.release_human(career)
	clock_running = false
	clock_accumulator = 0.0
	queue_generation += 1
	party_ids.clear()
	npc_party_host.clear()
	party_idle.clear()
	if has_meta("party_waiting"): remove_meta("party_waiting")
	if has_meta("npc_party_cancel_departure"): remove_meta("npc_party_cancel_departure")
	pending_lobby = {}
	room_result = {}
	room_open = false
	social_contact_id = ""
	# LINK routes/drafts belong to the person; account reset only clears FACEIT.
	if faceit_workspace or not social_tab in ["LINK_DM","LINK_PROFILE","GROUPS","COMMUNITY","LINK_GUIDE","LINK_HQ","LINK_PEOPLE"]:
		social_tab = "FRIENDS"
	social_drafts.clear()
	social_filter = ""
	social_status_filter = 0
	social_show_inquiry = false
	social_presence_signature = ""
	match_friend_notice = ""
	profile_id = "you"
	profile_tab = "FACEIT"
	profile_return = "LADDER"
	profile_return_scroll = 0
	ladder_filter = "ALL"
	ladder_sort = "ELO"
	ladder_sort_ascending=false
	ladder_search = ""
	ladder_page = 0
	stats_page = 0
	section_preferences["FACEIT_HOME"] = "QUEUE"
	if FaceitAccounts.has_account(career):
		FaceitRules.social(career)
		FaceitRules.sync_season(career)
	match_status = ""
	social_notice = ""
	faceit_tab = "ACCOUNTS" if logged_out else "PLAY"

func _faceit_account_changed(notice: String, logged_out: bool = false) -> void:
	var destination: Dictionary=get_meta("pending_faceit_profile",{})
	var social_destination := str(get_meta("pending_faceit_social",""))
	if has_meta("pending_faceit_profile"): remove_meta("pending_faceit_profile")
	if has_meta("pending_faceit_social"): remove_meta("pending_faceit_social")
	_reset_faceit_account_view(logged_out)
	social_notice = notice
	if not logged_out and _faceit_can_resume() and not destination.is_empty() and not FaceitWorld.profile(career,str(destination.get("id",""))).is_empty():
		var origin: Dictionary=destination.get("origin",{})
		if not origin.is_empty(): set_meta("faceit_profile_origin",origin)
		_open_profile(str(destination["id"]),str(destination.get("tab","")))
		return
	if not logged_out and _faceit_can_resume() and social_destination in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","COMMUNITY","FILTERS","RIVALS","PARTNERS","LFG"]:
		_open_faceit_social(social_destination)
		return
	_show_page("FACEIT")


func _account_action(action: String, value: String) -> void:
	_faceit_transition(action, value)


func _account_investigate(id: String, method: String) -> void:
	if match_busy or activity_busy:
		return
	if FaceitAccounts.investigate_method(career, id, method):
		_save_faceit_social()


func _ask_boost_contact(target: String, contact: String) -> void:
	if match_busy or activity_busy or target==contact or not FaceitRules.is_friend(career,contact) or FaceitRules.is_muted(career,contact) or not FaceitRules.can_message(career,contact): return
	var uid:=BoostEvidence.account_uid(career,FaceitWorld.profile(career,target))
	if uid.is_empty(): return
	var day:=int(career.get("day",1))
	var ru:=ui_language=="ru"
	var notice: String=""
	var status:=FaceitRules.presence(career,contact,party_ids)
	var shared:=false
	if not status in ["ONLINE",SharedQueue.STATUS]:
		notice="Знакомый сейчас недоступен." if ru else "Your contact is unavailable."
	else:
		var profile:=FaceitWorld.profile(career,contact)
		var stamp:=BoostEvidence.Session.capture(career,profile)
		var observer:=str(stamp.get("operator_id",""))
		var event: String="private-inquiry:%s:%s:%d"%[contact,uid,day]
		if not observer.is_empty():
			shared=BoostEvidence.discuss(career,observer,"you",uid,BoostEvidence.history(profile),event,day,true)
		notice=("Знакомый замечал необычную игру. Это только его мнение, не доказательство." if ru else "Your contact noticed unusual play. This is an opinion, not proof.") if shared else ("Новых сведений от знакомого нет." if ru else "No new information from this contact.")
	set_meta("boost_contact_notice",{"uid":uid,"day":day,"text":notice})
	if shared: _save_faceit_social()
	else: _show_page(active_page)


func _submit_faceit_report(id: String, reason: String) -> void:
	if match_busy or activity_busy:
		return
	if Moderation.submit_player(career, id, reason):
		_save_faceit_social()


func _open_social_contact(id: String) -> void:
	if match_busy or activity_busy or planner_running or dm_waiting or room_open or role_selecting: return
	if not _faceit_can_resume() or not FaceitRules.can_message(career,id):
		return
	faceit_workspace=true
	faceit_login_required=false
	social_tab = "FRIENDS" if FaceitRules.is_friend(career,id) else "MESSAGES"
	social_filter = ""
	social_status_filter = 0
	social_show_inquiry = false
	social_contact_id = id
	_show_page("SOCIAL")
	page_scroll.set_deferred("scroll_vertical", 0)


# Explicit cross-platform navigation. A saved LINK route never opens an
# account inbox, and competitive tabs always use the FACEIT login gate.
func _open_faceit_social(tab: String) -> void:
	if match_busy or activity_busy or planner_running or dm_waiting or room_open or role_selecting: return
	if not tab in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","COMMUNITY","FILTERS","RIVALS","PARTNERS","LFG"]: return
	faceit_workspace=true
	faceit_login_required=not _faceit_can_resume()
	social_tab=tab
	if faceit_login_required:
		if has_meta("pending_faceit_profile"): remove_meta("pending_faceit_profile")
		set_meta("pending_faceit_social",tab)
		faceit_tab="ACCOUNTS"
		_show_page("FACEIT")
		return
	if tab=="LFG":
		social_tab="FRIENDS"
		_set_faceit_tab("LFG")
		return
	_show_page("SOCIAL")
	if is_instance_valid(page_scroll): page_scroll.set_deferred("scroll_vertical",0)

func _set_social_tab(tab: String) -> void:
	if tab in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","FILTERS","RIVALS","PARTNERS","LFG"] or (tab=="COMMUNITY" and faceit_workspace):
		_open_faceit_social(tab)
		return
	if not tab in ["COMMUNITY","LINK_PROFILE","GROUPS","LINK_GUIDE","LINK_DM","LINK_HQ","LINK_PEOPLE"]: return
	if match_busy or activity_busy or planner_running or dm_waiting or room_open or role_selecting: return
	if faceit_workspace and is_instance_valid(browser_shell): browser_shell.remember_faceit_view()
	faceit_workspace=false
	faceit_login_required=false
	if has_meta("character_platform_return_LINK"): remove_meta("character_platform_return_LINK")
	if has_meta("link_identity_origin"): remove_meta("link_identity_origin")
	if has_meta("pending_faceit_social"): remove_meta("pending_faceit_social")
	if tab=="LINK_PROFILE" and has_meta("link_public_identity"): remove_meta("link_public_identity")
	social_tab = tab
	_show_page("SOCIAL")
	if is_instance_valid(page_scroll): page_scroll.set_deferred("scroll_vertical",0)


func _clear_social_contact() -> void:
	social_contact_id = ""
	_show_page("SOCIAL")


func _send_social_message(id: String,value: String,preserve_draft: bool=false) -> void:
	if match_busy or activity_busy or not FaceitRules.can_message(career,id):
		return
	var before := party_ids.size()
	var was_friend := FaceitRules.is_friend(career,id)
	if FaceitRules.send_message(career,id,value,party_ids,not npc_party_host.is_empty()):
		if was_friend and not FaceitRules.is_friend(career,id):
			social_notice = "FRIENDSHIP ENDED"
			social_tab = "MESSAGES"
		elif party_ids.size()>before:
			social_notice = "PARTY INVITATION ACCEPTED"
		if not preserve_draft: social_drafts.erase(id)
		social_contact_id = id
		_save_faceit_social()

func _social_action(id: String, action: String) -> void:
	if match_busy or activity_busy:
		return
	if FaceitRules.presence(career,id,party_ids) in ["ONLINE","PARTY",SharedQueue.STATUS] and FaceitRules.is_friend(career,id) and SocialDialogue.contact(career, FaceitRules.social(career), id, action):
		_save_faceit_social()


func _favorite_friend(id: String) -> void:
	if not FaceitRules.is_friend(career, id):
		return
	var value := SocialDialogue.bond(FaceitRules.social(career), id)
	value["favorite"] = not bool(value["favorite"])
	_save_faceit_social()


func _social_filter_changed(value: String) -> void:
	social_filter = value
	# Apply only when submitted; avoids rebuilding the focused text field.


func _apply_social_filter(_value: String = "") -> void:
	_show_page("SOCIAL")

# Cross-site shortcuts retain the exact general profile, not only its owner.
func _remember_character_platform(site: String,id: String) -> void:
	if active_page=="SOCIAL" and social_tab=="LINK_PROFILE" and str(get_meta("link_public_identity","you"))==id:
		set_meta("character_platform_return_"+site,{"id":id,"link":true,"scroll":page_scroll.scroll_vertical if is_instance_valid(page_scroll) else 0})
		return
	if active_page!="PROFILE" or profile_id!=id: return
	set_meta("character_platform_return_"+site,{"id":id,"workspace":faceit_workspace,"tab":profile_tab,"return":profile_return,"return_scroll":profile_return_scroll,"scroll":page_scroll.scroll_vertical if is_instance_valid(page_scroll) else 0,"faceit_view":int(get_meta("ProfileFACEITView",0)),"mode_view":int(get_meta("ProfileModes",0))})

func _return_from_character_platform(site: String,id: String) -> bool:
	if match_busy or activity_busy or planner_running or dm_waiting or room_open or role_selecting: return false
	var key := "character_platform_return_"+site
	var saved: Dictionary=get_meta(key,{})
	if saved.is_empty() or str(saved.get("id",""))!=id or FaceitWorld.profile(career,id).is_empty(): return false
	var account_slot := str(saved.get("account_slot",""))
	if not account_slot.is_empty():
		var account := FaceitWorld.profile(career,account_slot)
		var owner: String=load("res://scripts/link_faceit_connections.gd").linked_alias_person(career,account)
		var expected_owner := str(saved.get("link_person",id))
		if owner.is_empty() or owner!=expected_owner or str(account.get("account_uid",account_slot))!=str(saved.get("account_uid","")):
			remove_meta(key)
			if site=="LINK": _show_page("SOCIAL")
			return false
	remove_meta(key)
	if site=="LINK" and has_meta("link_public_identity"): remove_meta("link_public_identity")
	if bool(saved.get("link",false)):
		# The saved LINK route has already passed the account-UID validation above.
		var link_person:=str(saved.get("link_person",id))
		if account_slot.is_empty():
			_open_link_identity(link_person)
		else:
			_open_link_identity(account_slot,str(saved.get("account_uid","")))
		if is_instance_valid(page_scroll): page_scroll.set_deferred("scroll_vertical",int(saved.get("scroll",0)))
		return active_page=="SOCIAL"
	if not account_slot.is_empty():
		if not FaceitAccounts.signed_in(career): return false
		id=account_slot
	faceit_workspace=bool(saved.get("workspace",false)) and FaceitAccounts.signed_in(career)
	faceit_login_required=false
	profile_id=id
	profile_tab=str(saved.get("tab","FACEIT"))
	profile_return=str(saved.get("return","OVERVIEW"))
	profile_return_scroll=int(saved.get("return_scroll",0))
	set_meta("ProfileFACEITView",int(saved.get("faceit_view",0)))
	set_meta("ProfileModes",int(saved.get("mode_view",0)))
	set_meta("platform_transition",site)
	_show_page("PROFILE")
	if is_instance_valid(page_scroll): page_scroll.set_deferred("scroll_vertical",int(saved.get("scroll",0)))
	return active_page=="PROFILE"

func _faceit_open_platform_profile(id: String,expected_uid: String="") -> void:
	if career.is_empty() or FaceitWorld.profile(career,id).is_empty(): return
	if active_page=="SOCIAL" and social_tab=="LINK_PROFILE" and id!="you":
		var source := str(get_meta("link_public_identity","you"))
		if id.begins_with("npc_alt_"):
			var alias := FaceitWorld.profile(career,id)
			if expected_uid.is_empty() or str(alias.get("account_uid",id))!=expected_uid or source!=load("res://scripts/link_faceit_connections.gd").linked_alias_person(career,alias): return
		elif source!=id or not load("res://scripts/link_sections.gd").faceit_connection(career,FaceitWorld.profile(career,id)): return
	elif not expected_uid.is_empty(): return
	if match_busy or activity_busy or planner_running or dm_waiting or room_open or role_selecting:
		_preview_profile(id)
		return
	if not _faceit_can_resume():
		_faceit_enter_site()
		return
	if id.begins_with("npc_alt_") and not expected_uid.is_empty():
		set_meta("character_platform_return_FACEIT",{"id":id,"link":true,"link_person":str(get_meta("link_public_identity","")),"account_slot":id,"account_uid":expected_uid,"scroll":page_scroll.scroll_vertical if is_instance_valid(page_scroll) else 0})
	else:
		_remember_character_platform("FACEIT",id)
	faceit_workspace=true
	faceit_login_required=false
	set_meta("platform_transition","FACEIT")
	_open_profile(id,"FACEIT")
	if is_instance_valid(page_scroll): page_scroll.set_deferred("scroll_vertical",0)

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


func _career_condition(parent: Control) -> void:
	var d := DynamicCareer.state(career)
	var form := Form.ensure(career)
	var phase := str(d["phase"])
	var tint := CyberDesign.RED if phase=="CAREER CRISIS" else (CyberDesign.GREEN if phase=="BREAKTHROUGH" else CyberDesign.PINK)
	var card := CyberDesign.accent_card(self,parent,"DYNAMIC CAREER","",tint)
	card.name = "CyberDynamicCareer"
	card.add_child(_badge(_t(phase),CyberDesign.ALT,tint))
	CyberDesign.meter(self,card,"MOTIVATION",float(d["motivation"]),CyberDesign.PINK)
	CyberDesign.meter(self,card,"CONFIDENCE",float(form["confidence"]),CyberDesign.CYAN)
	CyberDesign.meter(self,card,"FORM",float(form["form"]),CyberDesign.VIOLET)
	var counts := CyberDesign.row(card,true,4)
	CyberDesign.metric(self,counts,"BREAKTHROUGHS",str(int(d["breakthroughs"])),CyberDesign.GREEN)
	CyberDesign.metric(self,counts,"CRISES",str(int(d["crises"])),CyberDesign.RED)
	CyberDesign.metric(self,counts,"COMEBACKS",str(int(d["comebacks"])),CyberDesign.VIOLET)
	CyberDesign.separator(card)
	card.add_child(_label("CAREER TIMELINE",13,CyberDesign.PINK,true))
	var timeline := card
	for index in range(mini(4,d["events"].size())):
		var entry: Dictionary = d["events"][index]
		_career_line(timeline,"%s %d · %s · %s" % [_t("DAY"),entry["day"],_t(str(entry["kind"])),InterfaceUI.event_text(str(entry.get("detail","")),ui_language)])
	if d["events"].is_empty():
		_career_line(timeline,"No messages yet.")

func _career_goals(goal_parent: Control) -> void:
	var d:=DynamicCareer.state(career)
	var ps:=ContractData.state(career)
	var goals := CyberDesign.accent_card(self,goal_parent,"PERSONAL GOAL","",CyberDesign.VIOLET)
	goals.name = "CyberPersonalGoal"
	var goal: Dictionary = d["goal"]
	if goal.get("status","")=="ACTIVE":
		_career_line(goals,_t(str(DynamicCareer.GOAL_DESCRIPTIONS.get(str(goal["kind"]), ""))),true)
		var remaining_days := maxi(0,int(goal["deadline"])-int(career["day"]))
		var percent := clampf(100.0*float(goal["progress"])/maxf(1.0,float(goal["target"])),0.0,100.0)
		goals.add_child(_badge(CyberCareer.loc(self,"%d days left","Осталось %d дн.") % remaining_days,CyberDesign.ALT,CyberDesign.PINK))
		_career_line(goals,"%d / %d · %d%%" % [goal["progress"],goal["target"],roundi(percent)],true)
		goals.add_child(_progress(percent,CyberDesign.CYAN))
		_career_line(goals,CyberCareer.loc(self,"Deadline: day %d","Дедлайн: день %d") % int(goal["deadline"]))
		goals.add_child(_label(CyberCareer.loc(self,"Success: +9 motivation","Награда: +9 мотивации"),12,CyberDesign.GREEN,true))
		goals.add_child(_label(CyberCareer.loc(self,"Failure: −5 motivation","Штраф: −5 мотивации"),12,CyberDesign.RED,true))
	else:
		if not goal.is_empty():
			_career_line(goals,"%s · %s" % [_t(str(goal.get("kind",""))),_t(str(goal.get("status","")))])
		_career_line(goals,_t("CHOOSE A 14-DAY GOAL"))
		var actions := HFlowContainer.new()
		goals.add_child(actions)
		for kind in DynamicCareer.GOALS:
			if kind=="PRO FORM" and ps["contract"].is_empty() and ps["trial"].is_empty():
				continue
			if kind=="COMEBACK" and d["phase"]!="CAREER CRISIS" and int(ps["bench_since"])==0 and int(d["released_day"])==0:
				continue
			_career_button(actions,_t(str(DynamicCareer.GOAL_DESCRIPTIONS[kind])),"dynamic_goal",str(kind))
	_career_line(goals,"%s: %d · %s: %d" % [_t("GOAL COMPLETED"),d["completed"],_t("GOAL MISSED"),d["failed"]])

func _career_transfer(transfer_parent: Control) -> void:
	var d:=DynamicCareer.state(career)
	var ps:=ContractData.state(career)
	var transfer := CyberDesign.accent_card(self,transfer_parent,"TRANSFER REQUEST")
	transfer.name = "CyberTransferRequest"
	var request: Dictionary = d["request"]
	if not request.is_empty():
		transfer.add_child(_badge(_t(str(request.get("status",""))),CyberDesign.ALT,CyberDesign.GREEN if request.get("status","")=="APPROVED" else CyberDesign.VIOLET))
		if request.get("status","")=="PENDING":
			_career_line(transfer,"%s %d" % [_t("DECISION DAY"),request["decision_day"]])
		elif request.get("status","")=="APPROVED":
			var reduced := DynamicCareer.transfer_fee(career)
			var original := int(ps["contract"].get("buyout",0))
			_career_line(transfer,CyberCareer.loc(self,"Club is accepting offers.","Клуб готов рассматривать предложения."),true)
			_career_line(transfer,"%s $%d · %s %d" % [_t("REDUCED BUYOUT"),reduced,_t("DAY"),request["expires"]])
			if original>0:
				transfer.add_child(_label("$%d → $%d · −%d%%" % [original,reduced,roundi(100.0*(1.0-float(reduced)/float(original)))],15,CyberDesign.GREEN,true))
		if request.get("status","") in ["PENDING","APPROVED"]:
			_career_button(transfer,"WITHDRAW TRANSFER REQUEST","transfer_withdraw")
	else:
		_career_line(transfer,"No active transfer request.")
	if not ps["contract"].is_empty() and ps["loan"].is_empty() and int(career["day"])>=int(d["request_cooldown"]) and not request.get("status","") in ["PENDING","APPROVED"]:
		_career_button(transfer,"REQUEST TRANSFER","transfer_request")


func _cyber_band() -> int:
	if active_page=="OVERVIEW":
		var start_page: Script=load("res://scripts/browser_start_page.gd")
		return 30000+int(start_page.layout_band(self))
	if active_page=="INBOX" and is_instance_valid(page_scroll):
		var mail_width := page_scroll.size.x
		return 20000+(2 if mail_width>=1400.0 else (1 if mail_width>=1080.0 else 0))*100+floori(page_scroll.size.y/64.0)
	if active_page=="FACEIT_MONTHLY":
		var monthly_layout: Script=load("res://scripts/faceit_monthly_layout.gd")
		return 10000+int(monthly_layout.band(monthly_layout.content_width(self)))
	# Width predicates in legacy screens use three logical coordinate spaces:
	# workspace, raw scroll allocation and the root viewport. Track all three
	# until every page uses its own container, rather than losing reflow at
	# e.g. 1450/1500 (LIVE, market, profiles) under the 100% baseline.
	var workspace := InterfaceUI.workspace_size(self)
	var viewport := get_viewport_rect().size
	var scroll_width: float=page_scroll.size.x if is_instance_valid(page_scroll) and page_scroll.size.x>100.0 else workspace.x+40.0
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
	if active_page=="AIM":
		var monthly: Script=load("res://scripts/aim_monthly_ui.gd")
		signature=signature*16+int(monthly.visible_rows(self,false))+int(workspace.y>=850.0)*2
	return signature

func _cyber_resize() -> void:
	if not is_instance_valid(page_scroll):
		return
	if not startup_complete or cyber_resize_queued or active_page not in ["OVERVIEW","CAREER","SOCIAL","LIVE","PROFILE","STATS","TRAINING","AIM","CYBERSHOKE","CS_UPDATES","MARKET","SKIN_MARKET","DARKNET","TOURNAMENTS","AWARDS","CALENDAR","CLUBS","LADDER","SCENE","ROSTER","FACEIT_SEASON","FACEIT_MONTHLY","FACEIT","PRO_STATS","INBOX","NEWS"] or match_busy or activity_busy:
		return
	if _cyber_band() != cyber_layout_band:
		cyber_resize_queued = true
		_cyber_reflow.call_deferred()

func _can_refresh_page() -> bool:
	# A live presence/layout refresh must not replace an unsaved LINK editor.
	if active_page=="SOCIAL" and social_tab=="LINK_PROFILE" and is_instance_valid(page_container):
		var editor:=page_container.find_child("LinkIdentityPanel",true,false)
		if is_instance_valid(editor) and bool(editor.get_meta("link_edit_dirty",false)):
			return false
	var focus: Control = get_viewport().gui_get_focus_owner()
	return not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not focus is LineEdit and not focus is TextEdit

func _cyber_reflow() -> void:
	cyber_resize_queued = false
	if not startup_complete or match_busy or activity_busy or active_page not in ["OVERVIEW","CAREER","SOCIAL","LIVE","PROFILE","STATS","TRAINING","AIM","CYBERSHOKE","CS_UPDATES","MARKET","SKIN_MARKET","DARKNET","TOURNAMENTS","AWARDS","CALENDAR","CLUBS","LADDER","SCENE","ROSTER","FACEIT_SEASON","FACEIT_MONTHLY","FACEIT","PRO_STATS","INBOX","NEWS"]:
		return
	if CyberDesign.enabled(active_page) and not _can_refresh_page():
		return
	if _cyber_band() != cyber_layout_band:
		_show_page(active_page)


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
